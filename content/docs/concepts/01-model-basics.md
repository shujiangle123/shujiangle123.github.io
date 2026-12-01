---
title: 1. 从模型文件到一次回答
linkTitle: 1. 模型文件与推理流程
description: 读懂磁盘上的模型权重与配置文件、参数量与量化、MoE 激活参数，以及一次流式对话经历的四个阶段。
weight: 10
tags: [模型基础, MoE, FP8, 量化, Token]
search_keywords: [safetensors, config.json, tokenizer, prefill, decode, 激活参数, 量化]
---

## 1.1 磁盘上的模型包含什么 {#checkpoint-files}

一个可部署的检查点（checkpoint）包含训练得到的参数及解释这些参数所需的配置。以 DeepSeek-V4-Flash 为例，下载后可先顺着下表读一遍目录（参考 [DeepSeek-V4-Flash 模型文件清单](https://huggingface.co/deepseek-ai/DeepSeek-V4-Flash/tree/60d8d70770c6776ff598c94bb586a859a38244f1)）：

| 文件 | 保存什么 | 部署时怎样用 |
| --- | --- | --- |
| `config.json` | 模型类型、层数、注意力结构、专家路由、量化配置 | 确认推理引擎支持该模型结构和权重格式 |
| `model-…safetensors` | 以张量形式保存的权重，通常拆为多个分片 | 引擎按索引加载。分片编号描述磁盘文件布局，和 GPU 序号无关 |
| `model.safetensors.index.json` | `weight_map` 把张量名映射到所在分片 | 报某个张量或文件缺失时，可反查对应分片 |
| `tokenizer.json`、`tokenizer_config.json` | 分词规则、词表或特殊 token 配置 | 同一段文本换分词器可能得到不同的 token 数，容量和测速需使用对应版本 |
| `generation_config.json`、模板或仓库附带的编码实现 | 生成设置，以及组织对话消息所需的约定 | 工具调用、角色边界和终止标记都可能依赖这些约定；具体采用哪套要看引擎与模型说明 |
{.wide}

> [!IMPORTANT] 权重路径、镜像名与 API 模型名各有用途
> 在 [RTX PRO 6000 部署案例](/docs/cases/rtx-pro-6000/) 中，宿主机的 `../models/DeepSeek-V4-Flash` 保存权重，Docker 把它挂载到容器的 `/models/DeepSeek-V4-Flash`，客户端在请求里填写 `deepseek-v4-flash`。下载成功后若 API 报模型不存在，应先查询 `/v1/models` 确认服务公开的名称；更改磁盘目录名通常解决不了这个问题。

## 1.2 参数量、激活参数与量化 {#params-and-quant}

- **参数量**中的 B 代表十亿。27B 表示约 270 亿个参数。估算权重容量时，需要知道每组参数以多少位存储。
- **稠密模型（Dense）**通常会对每个 token 执行各层的主要计算。**混合专家模型（MoE）**的路由器只把该 token 发给选中的专家，其他 token 可能选择另一组。每 token 激活参数量有助于判断计算量；配置常驻显存时仍要计入所有驻留专家。
- **量化**用更少位数和配套的缩放因子表示张量。权重格式、计算精度、KV Cache 精度可以分别设置。模型名称中的 FP8 描述不了每个张量，也不能单独决定吞吐。
- **读一份真实配置**：DeepSeek-V4-Flash 同时声明了 `quant_method: fp8`、`expert_dtype: fp4` 和 `torch_dtype: bfloat16`。配置还有 256 个路由专家，每个 token 选择其中 6 个，另有共享专家。拿 `6/256` 去乘整个模型的磁盘体积，会漏算未选专家的存储、共享层和不同张量的精度（见 [DeepSeek 模型配置](https://huggingface.co/deepseek-ai/DeepSeek-V4-Flash/blob/60d8d70770c6776ff598c94bb586a859a38244f1/config.json)）。

## 1.3 一次流式对话经历什么 {#streaming-lifecycle}

1. **编码与排队**：客户端提交消息。服务根据对话模板组织系统提示、历史、用户问题及工具定义，再编码为 token。中文字符、英文单词和 token 没有固定换算关系。
2. **预填充（prefill）**：引擎处理输入，为后续生成建立注意力缓存。长文档问答常在这一步花费较多时间。多个请求共享相同前缀且前缀缓存命中时，部分计算可以复用。
3. **逐步解码（decode）**：常规自回归解码利用已有缓存生成后续 token，并把新状态加入缓存。单请求每步处理的数据少，读取权重、访问缓存和跨卡同步都可能占用可观时间。
4. **流式返回与结束**：服务把增量结果发送给客户端，直到遇到结束标记、停止条件或输出上限。一个网络数据块可能只含角色信息，也可能携带多个 token；测首字延迟时要说明从哪里开始、以什么事件结束。
{.steps}
