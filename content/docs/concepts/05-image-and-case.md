---
title: 5. 镜像与本地 DeepSeek 案例
linkTitle: 5. 镜像与本地案例
description: 解析 SM120 社区镜像 lovedheart/vllm-moet-sm120:v024、本地 DeepSeek-V4-Flash Compose 配置静态展开对照，以及单模型检查启动流程。
weight: 50
tags: [vLLM, Docker, SM120, DeepSeek]
search_keywords: [vllm-moet-sm120, docker compose, deepseek-v4-flash, RepoDigests, 镜像摘要]
---

## 5.1 怎样理解 `lovedheart/vllm-moet-sm120:v024` {#v024-image}

这是面向 SM120 特定 MoE 推理路径的社区镜像。上游 vLLM-Moet 的 `Dockerfile.sm120-v024` 基于 vLLM v0.24.0，包含依赖调整、补丁及部分预构建内核；Docker Hub 发布者另列出了自己的 `load-and-quant` 分支及提交 `3e1e1e0`（见 [Docker Hub 发布说明](https://hub.docker.com/r/lovedheart/vllm-moet-sm120) · [上游 Dockerfile](https://github.com/kacper-daftcode/vLLM-Moet/blob/main/Dockerfile.sm120-v024) · [上游移植说明](https://github.com/kacper-daftcode/vLLM-Moet/blob/main/docs/v024-port.md)）。

这个镜像有两个容易混淆的作用：

1. 为特定模型补上 SM120 可用的算子和依赖组合；
2. 提供可选的低比特专家路径（发布者单卡示例显式设置 `VLLM_MOE_W2=1`，并用 `VLLM_MOE_W2_DELTA_GB` 配置精度恢复缓存预算）。

仅凭镜像标签无法判断运行时选中了哪个分支，比较实验时要同时记下环境变量、权重、启动日志和质量样本；预构建内核也只覆盖构建时包含的组合，其他形状或后端仍可能触发 JIT。复现实验前务必记录完整镜像 digest（`仓库名@sha256:…`）：

```bash {title="拉取镜像并记录不可变摘要"}
docker pull lovedheart/vllm-moet-sm120:v024
docker image inspect lovedheart/vllm-moet-sm120:v024 --format '{{json .RepoDigests}}'
```

## 5.2 一张表读懂本地 DeepSeek 配置 {#compose-expanded}

Compose 里的 `${变量:-回退值}` 表示变量未设置或为空时使用回退值。下表按 [RTX PRO 6000 案例的 Compose 与 `.env` 配置](/docs/cases/rtx-pro-6000/#configs) 静态展开（机器上最终生效值以 `docker compose config` 和已启动容器为准）：

| 项目 | Compose 回退值 | 随附 `.env` 展开值 | 对使用者的影响 |
| --- | --- | --- | --- |
| 镜像 | `vllm/vllm-openai:deepseekv4-cu130` | `lovedheart/vllm-moet-sm120:v024` | 复现报错或结果要使用实际镜像 |
| 外部 / 容器端口 | `8002` / `8002` | `8002` / `8002` | 客户端连宿主机端口 |
| API 模型名 | `deepseek-v4-flash` | `deepseek-v4-flash` | 请求的 `model` 填此名称 |
| TP / EP | `4` / 启用 | `4` / 启用 | 需有匹配的可见设备及专家并行实现 |
| 显存预算比例 | `0.95` | `0.92` | 实例按每卡预算规划缓存与执行空间 |
| 单请求上下文上限 | `32768` | `16384` | 预留输出后，用户能提供的输入更短 |
| 每调度步序列上限 | `64` | `64` | 同时支持多少条长请求还取决于 KV 容量 |
| dtype / 权重量化 / KV 格式 | `auto` / `fp8` / `fp8` | `auto` / `fp8` / `fp8` | 三项分别控制不同对象，需从加载日志确认实际后端 |
| 工具 / 推理解析器 | `deepseek_v3` / `deepseek_v3` | `deepseek_v3` / `deepseek_v3` | 本地配置值；发布者的 V4 示例使用另一工具解析器，迁移时应用真实工具请求验收 |
{.wide}

> [!WARNING] 同机多服务共享全部 GPU
> 本地案例中 Qwen、MiMo、DeepSeek 分别映射宿主机端口 `8000`、`8001`、`8002`，但三个 Compose 服务都声明可见全部 4 张 GPU 并各自设置了 `0.90`–`0.95` 的显存预算。端口不同只避免网络冲突；同时启动会争抢显存。复现单模型容量前请先检查现有容器和空闲显存。

## 5.3 在部署机检查并启动单个案例 {#start-single}

假设 Linux 推理机已安装 Docker Compose v2、NVIDIA 容器运行时且四张目标卡可用，并将 [第 4 章](/docs/concepts/04-download-verify/) 下载的快照放到配置路径（或通过 `DEEPSEEK_LOCAL_MODEL_DIR` 覆盖）：

```bash {title="展开配置、启动 DeepSeek 并跟踪日志"}
cd modeldeploy
docker compose config deepseek-vllm
docker compose up -d deepseek-vllm
docker compose logs --tail=100 -f deepseek-vllm
```

日志中依次确认：模型配置被识别 → 权重分片加载完成 → 分布式 worker 成功初始化 → 输出 KV 容量并开始监听请求。首次加载可能包含算子编译和 CUDA Graph 捕获；按 {{< kbd "Ctrl" "C" >}} 退出日志跟踪不会停止后台服务。完整管理脚本 `service.sh` 与 API 测试脚本 `test_api.sh` 见 [NVIDIA RTX PRO 6000 部署案例](/docs/cases/rtx-pro-6000/)。
