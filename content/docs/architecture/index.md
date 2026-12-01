---
title: 模型私有化部署架构
linkTitle: 部署架构
description: 从用户访问层、网关与数据层、容器编排、NVIDIA 容器运行时到宿主机驱动与 GPU 硬件的私有化部署分层总览。
weight: 10
icon: fa-solid fa-diagram-project
categories: [架构与方案]
tags: [私有化部署, 架构图, vLLM, Docker, Kubernetes]
search_keywords: [架构图, 私有化部署, nvidia-container-toolkit, DCGM, Prometheus, RAG, 网关]
---

## 私有化部署分层架构图 {#diagram}

点击下方架构图可放大查看完整细节；如需二次编辑，也可下载原始 [Excalidraw 源文件](/files/deployment-arch.excalidraw)。

![模型私有化部署架构图：涵盖用户访问层、安全边界网关、应用与数据服务层、容器与编排层、NVIDIA 容器运行时桥梁、操作系统与硬件驱动层及监控日志体系](images/deployment-arch.jpg)
{caption="模型私有化部署分层架构总览（点击可缩放查看）"}

## 各层职责与关键衔接点 {#layers}

| 层级 | 核心组件 | 关键关注点 |
| --- | --- | --- |
| **用户与访问层** | 客户端 / 业务系统、前端页面（Open WebUI / Chat UI） | 统一通过 OpenAI 兼容接口接入，区分流式输出、思考模式与工具调用字段 |
| **安全边界 / 防火墙** | 负载均衡与网关（Nginx / API Gateway） | 负责 TLS 终结、访问控制与反向代理；流式响应需关闭代理缓冲避免首字卡顿 |
| **应用与数据服务层** | API 服务（FastAPI / Go）、鉴权与路由、知识库向量库（Milvus / Chroma）、缓存（Redis） | 承担多模型路由、鉴权限流、RAG 检索增强与会话缓存 |
| **容器与编排层** | Docker / Kubernetes、推理服务（vLLM / Triton / Ollama）、共享存储模型挂载（NAS / 对象存储）、K8s NVIDIA Device Plugin | 权重目录以只读方式挂载进容器，多实例部署时需协调 GPU 显存与端口 |
| **NVIDIA 容器运行时桥梁** | `nvidia-container-toolkit` | 桥接容器与宿主机 GPU 的关键层；宿主机装完驱动后需单独安装并配置 Docker 运行时 |
| **操作系统与硬件驱动层** | Ubuntu / CentOS、NVIDIA GPU 驱动、CUDA Toolkit、GPU 硬件（H100 / A100 / RTX PRO 6000 等） | 驱动分支与内核模块类型（开放模块 / 专有模块）必须与 GPU 型号、镜像 CUDA 要求匹配 |
| **监控与日志** | Prometheus & Grafana、NVIDIA DCGM、日志采集 | 持续采集显存占用、GPU 利用率、温度功耗及推理延迟分位数（TTFT / TPOT / ITL） |
{.wide}

## 延伸阅读 {#related}

- [部署概念与实操速查](/docs/concepts/)：系统梳理权重文件、SM 架构与驱动安装、显存与 KV Cache 估算、vLLM 参数调优与排障。
- [NVIDIA RTX PRO 6000 部署案例](/docs/cases/rtx-pro-6000/)：4×98GB 宿主机上落地 DeepSeek-V4-Flash、Qwen3.8-Flash-Next-FP8 与 MiMo-V2.6-Flash-MOPD 的完整容器配置与运维脚本。
