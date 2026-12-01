---
title: 3. 估算权重、KV Cache 与显存
linkTitle: 3. 显存与 KV Cache 估算
description: 从模型权重下限、单卡预算拆解、标准注意力 KV Cache 公式，到将显存换算成实际并发与上下文业务容量。
weight: 30
tags: [显存估算, KV Cache, 量化, 并发容量]
search_keywords: [VRAM, KV Cache, GQA, max-model-len, max-num-seqs, GiB, BF16, FP8]
---

## 3.1 先算权重下限，再看每张卡 {#weight-floor}

同一种精度的理想权重字节数约为 \(\text{参数个数} \times \text{每参数位数} \div 8\)。十进制 \(1\text{ GB} = 10^9\) 字节，二进制 \(1\text{ GiB} = 2^{30}\) 字节。下面以假设的 **27B 稠密模型**演算（量化元数据、未量化层、工作区和缓存另计）：

| 理想存储格式 | 每参数字节 | 27B 权重 | 若理想均分到 4 张卡，每卡权重 |
| --- | ---: | ---: | ---: |
| BF16 / FP16 | 2 | 54 GB ≈ 50.29 GiB | 12.57 GiB |
| 8 位 | 1 | 27 GB ≈ 25.15 GiB | 6.29 GiB |
| 4 位打包 | 0.5 | 13.5 GB ≈ 12.57 GiB | 3.14 GiB |

> [!NOTE] 上机预算必须按单卡核对
> 从单卡显存预算中扣除本卡权重、激活峰值、通信缓冲区、CUDA Graph 和运行时开销，剩余空间才可用于 KV Cache。部分层可能复制，各卡分配也可能不均。例如一张 80 GiB 卡按 `0.90` 做实例预算（约 72 GiB），若 profiling 后非 KV 部分占 50 GiB，粗算只剩 22 GiB 给缓存。实际可分配块数以启动日志为准，同机其他进程占用需另行检查。

## 3.2 KV Cache 为什么随上下文和并发增长 {#kv-cache}

注意力层会保存已有 token 的 Key 和 Value，以便解码时复用。对**标准全注意力、各层结构相同、未做缓存压缩**的模型，整个模型每个 token 的 KV 字节数与在途请求 KV 总量可按以下公式估算（使用 GQA 分组查询注意力的模型需代入 KV 头数而非查询头数）：

$$
\text{Bytes}_{\text{KV/token}} \approx 2 \times N_{\text{layers}} \times N_{\text{kv\_heads}} \times d_{\text{head}} \times b_{\text{elem}}
$$

$$
\text{KV}_{\text{total}} \approx \text{Bytes}_{\text{KV/token}} \times \sum_{i} L_{\text{cached}, i}
$$

**算例**：32 层、8 个 KV 头、每头 128 维、KV 使用 BF16（2 字节）时：

- 每 token 约占 \(2 \times 32 \times 8 \times 128 \times 2 = 131072\) 字节（即 **128 KiB**）；
- 1 条已缓存 8192 token 的序列约占 **1 GiB**；
- 16 条同样长且没有共享前缀的序列约占 **16 GiB**。

这是整组设备上的逻辑总量。TP 下是否分片或复制 KV 头、缓存块取整、前缀复用和不同层的注意力方式，都会改变单卡实际占用。DeepSeek-V4-Flash 配置含滑动窗口和分层压缩，不能直接套用标准全注意力算例（见 [DeepSeek 注意力配置](https://huggingface.co/deepseek-ai/DeepSeek-V4-Flash/blob/60d8d70770c6776ff598c94bb586a859a38244f1/config.json)）。

## 3.3 把显存换算成业务容量 {#business-capacity}

假设启动日志给出可缓存 **131072 token**，且负载符合标准全注意力假设：

- 一条请求若用到 8192 token，理想条件下可同时容纳约 **16 条**同等长度请求；
- 若每条都增长到 16384 token，则只剩约 **8 条**。

真实流量同时包含刚进入的短请求和即将结束的长请求，调度器会随进度动态调整批次。调参时务必区分三个概念：

| 参数 / 指标 | 控制什么 | 容易混淆的地方 |
| --- | --- | --- |
| `max-model-len` | 单条请求输入 + 输出的总 token 上限 | 调低它有助于通过“至少容纳一条最大长度序列”的启动检查，但在固定显存预算下，引擎仍会建立近似大小的缓存池 |
| `max-num-seqs` | 一个调度迭代步最多处理的序列数上限 | 并不等于一定能并发这么多条超长请求，实际并发仍受 KV 池总量约束 |
| 启动日志 KV 容量 | 当前实例在显存池中可保存的总 token 状态数 | 判断新配置是否改善并发，要结合 KV 容量、请求长度分布、排队和抢占次数综合比较 |
{.wide}
