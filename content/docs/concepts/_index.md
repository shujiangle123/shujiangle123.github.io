---
title: 大语言模型部署概念与实操速查
linkTitle: 概念与实操手册
description: 从模型文件、GPU 架构与驱动安装、显存与 KV Cache 估算，到下载校验、vLLM 调度、性能压测与按现象排障的完整手册。
weight: 20
icon: fa-solid fa-book
cascade:
  categories: [概念与实操]
---

在 RTX PRO 6000 Blackwell 上部署一个模型，要分别回答三个问题：**镜像里的算子能否在这张卡上执行**，**权重和目标负载能否装进显存**，**服务能否在真实请求下达到预期速度**。本手册以 [RTX PRO 6000 部署案例](/docs/cases/rtx-pro-6000/) 中的 DeepSeek-V4-Flash 为贯穿主线；下载命令可在工作站执行，容器、GPU 检查与服务命令按 Linux 推理服务器编写。

## 按问题快速定位章节 {#quick-route}

| 你正在解决的问题 | 从这里读起 |
| --- | --- |
| 看不懂模型名、FP8、MoE 或 token | [1. 从模型文件到一次回答](/docs/concepts/01-model-basics/) |
| 同是 Blackwell，为什么一个镜像能跑、另一个报错？ | [2. GPU 架构、CUDA 兼容与驱动安装](/docs/concepts/02-gpu-and-driver/#gpu-arch) |
| 这张卡该装哪种 NVIDIA 官方驱动？Windows、Linux、WSL2 分别怎么装？ | [2.3 按型号选驱动、官网 .run 安装与验收](/docs/concepts/02-gpu-and-driver/#nvidia-driver) |
| 权重有多大，能带多少并发？ | [3. 估算权重、KV Cache 与显存](/docs/concepts/03-memory-budget/) |
| 如何选择下载源，并确认每个分片都正确？ | [4. 模型下载与完整性校验](/docs/concepts/04-download-verify/) |
| v024 镜像做了什么？本地案例实际传了哪些值？ | [5. 镜像与本地 DeepSeek 案例](/docs/concepts/05-image-and-case/) |
| TP、EP、上下文和解析器该怎样配合？ | [6. vLLM 参数与并行调度](/docs/concepts/06-vllm-serve/) |
| 能否访问服务？首字慢和生成慢怎样区分？ | [7. 接口验收与性能测量](/docs/concepts/07-bench-and-verify/) |
| 服务启动失败或一加并发就变慢 | [8. 按现象排障](/docs/concepts/08-troubleshooting/) |
{.wide}
