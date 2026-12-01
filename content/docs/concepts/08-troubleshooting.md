---
title: 8. 按现象排障
linkTitle: 8. 按现象排障
description: 按启动、GPU 算子、显存 OOM、多卡通信、HTTP 报错、首字延迟与工具解析 10 类常见现象快速定位排障。
weight: 80
tags: [排障, OOM, NCCL, CUDA, vLLM]
search_keywords: [排障, 故障排查, OOM, no kernel image, NCCL, 404, 400, 首字慢, 停顿, tool_calls]
---

## 常见故障现象速查表 {#symptoms}

| 现象 | 第一项检查 | 如何根据结果缩小范围 |
| --- | --- | --- |
| 宿主机有 GPU，容器里设备列表为空 | 在同一容器检查 `nvidia-smi` 和 PyTorch 可见设备数 | 宿主机正常、容器异常时查 NVIDIA 容器运行时、设备声明及可见设备环境变量（见 [2.3 节](/docs/concepts/02-gpu-and-driver/#layered-verify)） |
| `no kernel image is available for execution on the device` | 记录首个失败扩展、GPU CC、镜像 digest 与精度 | 查该扩展是否含对应 cubin 或兼容 PTX；换用明确覆盖该模型、精度和架构的构建后复测同一请求（见 [2.2 节](/docs/concepts/02-gpu-and-driver/#cubin-ptx)） |
| 权重缺失、索引或 tokenizer 错误 | 对固定 revision 校验，并从容器内看挂载目录 | 若磁盘文件完整，再检查路径是否多套了一层、是否混用了另一个版本的配置（见 [第 4 章](/docs/concepts/04-download-verify/)） |
| 多卡初始化卡住或 NCCL 报错 | 核对每个 worker 的可见卡、TP 值、拓扑及最早报错的 rank | 若某个 worker 先因 OOM 或加载失败退出，其他 rank 的通信超时可能只是后果 |
| 载入权重时 OOM | 查单卡剩余显存、其他服务、权重格式与 TP | 模型本体放不下时，先处理常驻容量或分片方案；单改允许的上下文长度通常帮助有限（见 [第 3 章](/docs/concepts/03-memory-budget/)） |
| 权重已加载，建 KV 池或捕获 CUDA Graph 时 OOM | 分清报错发生在缓存分配还是图捕获，记录当时预算和并发设置 | 前者对照最低上下文需求；后者可用引擎支持的 eager 模式做对照，确认图相关开销后再评估性能 |
| HTTP 400 或模型名 404 | 保存响应正文，查 `/v1/models` 并计算模板化后的长度 | 按报错区分模型 ID、上下文超限、请求字段及不支持的接口 |
| 健康接口正常，却一直等首字 | 对比空载短请求与相同并发下长请求的 TTFT | 长输入明显拖慢首字时查 prefill；随并发升高才恶化时优先查排队；仅外部客户端慢时对照网关缓冲 |
| 首字快但中间有长停顿 | 对齐客户端 ITL、服务端负载与长输入到达时刻 | 区分解码带宽、批次竞争、缓存抢占和网络缓冲；每次调整后用同一流量重测 |
| 普通聊天正常，工具调用或推理字段异常 | 核对模板、parser、请求参数和原始流式事件 | 用同一模型分别复测纯文本、自动工具、推理模式，确定在哪种格式下首次失败 |
{.wide}

## 故障留档清单 {#incident-checklist}

> [!IMPORTANT] 记录一次故障时，最有价值的是最早的异常
> 排查或求助前，请优先保留以下六项事实，才能快速区分问题出在模型文件、GPU 算子、显存预算还是 API 层：
>
> 1. 完整 GPU 型号、卡数与驱动版本；
> 2. 实际镜像 digest（`仓库名@sha256:…`）与模型权重 revision；
> 3. `docker compose config` 展开后的实际生效参数；
> 4. **第一条**报错及其前后上下文日志；
> 5. 报错时的 `nvidia-smi` 显存与进程状态；
> 6. 一条可稳定复现问题的最小请求体。
