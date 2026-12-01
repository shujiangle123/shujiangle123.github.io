---
title: NVIDIA RTX PRO 6000 多模型部署案例
linkTitle: NVIDIA RTX PRO 6000
description: 在 4×98GB NVIDIA RTX PRO 6000 Blackwell 宿主机上通过 Docker Compose 部署 Qwen3.8-Flash-Next-FP8、MiMo-V2.6-Flash-MOPD 与 DeepSeek-V4-Flash 的完整配置与脚本。
weight: 10
tags: [RTX PRO 6000, Blackwell, vLLM, Docker Compose, DeepSeek, Qwen, MiMo]
search_keywords: [G5500V7, RTX PRO 6000, DeepSeek-V4-Flash, Qwen3.8-Flash-Next-FP8, MiMo-V2.6-Flash-MOPD, service.sh, test_api.sh, docker-compose]
---

本案例基于 **4×98GB NVIDIA RTX PRO 6000 Blackwell（`sm_120`）** 推理宿主机，使用 Docker Compose 与 vLLM 统一管理三个 MoE 大模型服务。关于镜像原理、参数拆解与排障说明，可配合阅读 [5. 镜像与本地 DeepSeek 案例](/docs/concepts/05-image-and-case/) 与 [模型私有化部署架构](/docs/architecture/)。

## 部署模型总览 {#overview}

三个服务分配不同宿主机端口（`8000` / `8001` / `8002`）避免端口冲突，但共用全部 4 张 GPU（4×98GB）。**建议同一时间只运行 1 个模型**；如需并跑，请按实际显存占用同步下调 `GPU_MEMORY_UTILIZATION` 与 `MAX_MODEL_LEN`。

| 服务名 / 脚本简写 | 模型 | 端口 | 默认镜像（`.env` 生效值） | 并行与精度 | 上下文 / 并发 | 显存预算 | 解析器（工具 / 推理） |
| --- | --- | --- | --- | --- | --- | ---: | --- |
| `qwen-vllm` (`qwen`) | Qwen3.8-Flash-Next-FP8（180B MoE） | `8000` | `vllm/vllm-openai:latest` | TP=4 + EP，FP8 | `32768` / `64` | `0.90` | `qwen3_coder` / `qwen3` |
| `mimo-vllm` (`mimo`) | MiMo-V2.6-Flash-MOPD（309B MoE） | `8001` | `vllm/vllm-openai:mimo-v26-x86_64-cu130` | TP=4 + EP，FP8 | `32768` / `64` | `0.95` | `mimo` / `mimo` |
| `deepseek-vllm` (`deepseek`) | DeepSeek-V4-Flash（MoE） | `8002` | `lovedheart/vllm-moet-sm120:v024` | TP=4 + EP，FP8 + KV FP8 | `16384` / `64` | `0.92` | `deepseek_v3` / `deepseek_v3` |
{.wide}

## 模型仓库与配套参考 {#references}

- **DeepSeek-V4-Flash**：[ModelScope（V4-Flash）](https://www.modelscope.cn/models/deepseek-ai/DeepSeek-V4-Flash) · [ModelScope（V4.1-Flash）](https://modelscope.ai/models/deepseek-ai/DeepSeek-V4.1-Flash)
- **Qwen3.8-Flash-Next-FP8**：[ModelScope 模型页](https://www.modelscope.cn/models/Qwen/Qwen3.8-Flash-Next-FP8)
- **MiMo-V2.6-Flash-MOPD**：[ModelScope API 地址](https://modelscope.cn/api/v1/models/XiaomiMiMo/MiMo-V2.6-Flash-MOPD)
- **服务器部署记录（腾讯文档）**：[G5500V7 模型部署](https://docs.qq.com/doc/DQk9URm1HTGxqT2hH) · [G5500V7 服务器资料](https://docs.qq.com/doc/DQnBUZGxMbEJCbWJI)

## 目录约定与快速启停 {#quickstart}

在推理服务器上保持如下同级目录结构，使 Compose 相对路径 `../models/<模型名>` 无需修改即可挂载：

```filetree {title="部署目录布局"}
- workspace/
  - models/
    - Qwen3.8-Flash-Next-FP8/      # 权重目录（以只读方式挂载进容器）
    - MiMo-V2.6-Flash-MOPD/
    - DeepSeek-V4-Flash/
  - modeldeploy/
    - .env                         # 环境变量与镜像/端口/上下文覆盖
    - docker-compose.yml           # 三个模型的容器编排定义
    - service.sh                   # 按容器名精确启停、查状态、看日志
    - test_api.sh                  # 健康检查、对话、流式、思考与工具调用测试
```

1. 下载下方四份配置文件到 `modeldeploy/`（将 `env.example` 重命名为 `.env`），并赋予脚本执行权限：

   ```bash {title="赋予脚本执行权限"}
   chmod +x service.sh test_api.sh
   ```

2. 启动目标模型并实时跟踪加载日志（以 DeepSeek 为例）：

   ```bash {title="启动与查看日志"}
   ./service.sh start deepseek
   ./service.sh logs deepseek
   ```

3. 模型就绪后运行六项自动化接口测试（健康检查、模型列表、非流式、流式、思考模式、工具调用）：

   ```bash {title="接口全项验收"}
   ./test_api.sh deepseek
   ```
{.steps}

## 完整配置文件与脚本 {#configs}

可直接点击右侧下载单文件：[env.example（重命名为 `.env`）](/files/rtx-pro-6000/env.example) · [docker-compose.yml](/files/rtx-pro-6000/docker-compose.yml) · [service.sh](/files/rtx-pro-6000/service.sh) · [test_api.sh](/files/rtx-pro-6000/test_api.sh)，或在下方展开查阅与一键复制。

### `.env` 环境变量配置 {#env-file}

```dotenv {title="modeldeploy/.env" collapse=30}
# ============================================================
# 模型部署统一环境变量配置
# 同时部署：Qwen3.8-Flash-Next-FP8 / MiMo-V2.6-Flash-MOPD / DeepSeek-V4-Flash
# 三个服务端口不同（8000/8001/8002），互不冲突，但显存共用 4×98GB
# 建议同时只跑 1 个；如需并跑，请下调 GPU_MEMORY_UTILIZATION 与 MAX_MODEL_LEN
# ============================================================

# ---------------- Qwen3.8-Flash-Next-FP8 (port 8000) ----------------
VLLM_IMAGE=vllm/vllm-openai:latest
HOST_PORT=8000
API_PORT=8000
LOCAL_MODEL_DIR=../models/Qwen3.8-Flash-Next-FP8
SHM_SIZE=16g
TENSOR_PARALLEL_SIZE=4
GPU_MEMORY_UTILIZATION=0.90
MAX_MODEL_LEN=32768
MAX_NUM_SEQS=64
DTYPE=auto
QUANTIZATION=fp8

# ---------------- MiMo-V2.6-Flash-MOPD (port 8001) ----------------
MIMO_VLLM_IMAGE=vllm/vllm-openai:mimo-v26-x86_64-cu130
MIMO_HOST_PORT=8001
MIMO_API_PORT=8001
MIMO_LOCAL_MODEL_DIR=../models/MiMo-V2.6-Flash-MOPD
MIMO_SHM_SIZE=32g
MIMO_SERVED_MODEL_NAME=mimo-v2.6-flash-mopd
MIMO_TENSOR_PARALLEL_SIZE=4
MIMO_GPU_MEMORY_UTILIZATION=0.95
MIMO_MAX_MODEL_LEN=32768
MIMO_MAX_NUM_SEQS=64
MIMO_DTYPE=auto
MIMO_QUANTIZATION=fp8

# ---------------- DeepSeek-V4-Flash (port 8002) ----------------
# 镜像：vLLM 为 DeepSeek V4 预编译的 CUDA 13.0 版本，对应本地 Driver 580 / CUDA 13.0
# 模型：https://modelscope.cn/models/deepseek-ai/DeepSeek-V4-Flash
DEEPSEEK_VLLM_IMAGE=lovedheart/vllm-moet-sm120:v024
DEEPSEEK_HOST_PORT=8002
DEEPSEEK_API_PORT=8002
DEEPSEEK_LOCAL_MODEL_DIR=../models/DeepSeek-V4-Flash
DEEPSEEK_SHM_SIZE=32g
DEEPSEEK_SERVED_MODEL_NAME=deepseek-v4-flash
DEEPSEEK_TENSOR_PARALLEL_SIZE=4
# V4-Flash 规模较大，4×98GB 显存下先保守一些；跑稳后再上调
DEEPSEEK_GPU_MEMORY_UTILIZATION=0.92
DEEPSEEK_MAX_MODEL_LEN=16384
DEEPSEEK_MAX_NUM_SEQS=64
DEEPSEEK_DTYPE=auto
DEEPSEEK_QUANTIZATION=fp8
DEEPSEEK_TOOL_CALL_PARSER=deepseek_v3
DEEPSEEK_REASONING_PARSER=deepseek_v3
```

### `docker-compose.yml` 容器编排 {#compose-file}

```yaml {title="modeldeploy/docker-compose.yml" collapse=35}
version: "3.8"

services:
  # ============================================================
  # Qwen3.8-Flash-Next-FP8（180B MoE）
  # ============================================================
  qwen-vllm:
    image: ${VLLM_IMAGE:-vllm/vllm-openai:latest}
    container_name: qwen3-flash-next-fp8
    restart: unless-stopped
    runtime: nvidia

    ports:
      - "${HOST_PORT:-8000}:${API_PORT:-8000}"

    volumes:
      # 挂载本地模型目录（只读）
      - ${LOCAL_MODEL_DIR:-../models/Qwen3.8-Flash-Next-FP8}:/models/Qwen3.8-Flash-Next-FP8:ro

    # 使用所有可用 GPU
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: all
              capabilities: [gpu]

    shm_size: ${SHM_SIZE:-16g}

    # vLLM 启动命令（使用本地模型路径）
    command: >
      --model /models/Qwen3.8-Flash-Next-FP8
      --served-model-name qwen3-flash-next-fp8
      --host 0.0.0.0
      --port ${API_PORT:-8000}
      --tensor-parallel-size ${TENSOR_PARALLEL_SIZE:-4}
      --enable-expert-parallel
      --gpu-memory-utilization ${GPU_MEMORY_UTILIZATION:-0.90}
      --max-model-len ${MAX_MODEL_LEN:-32768}
      --max-num-seqs ${MAX_NUM_SEQS:-64}
      --dtype ${DTYPE:-auto}
      --quantization ${QUANTIZATION:-fp8}
      --trust-remote-code
      --tool-call-parser qwen3_coder
      --enable-auto-tool-choice
      --reasoning-parser qwen3

    logging:
      driver: json-file
      options:
        max-size: "100m"
        max-file: "3"

  # ============================================================
  # MiMo-V2.6-Flash-MOPD（小米 309B MoE）
  # ============================================================
  mimo-vllm:
    image: ${MIMO_VLLM_IMAGE:-vllm/vllm-openai:mimo-v26-x86_64-cu130}
    container_name: mimo-v2.6-flash-mopd
    restart: unless-stopped
    runtime: nvidia

    ports:
      - "${MIMO_HOST_PORT:-8001}:${MIMO_API_PORT:-8001}"

    volumes:
      - ${MIMO_LOCAL_MODEL_DIR:-../models/MiMo-V2.6-Flash-MOPD}:/models/MiMo-V2.6-Flash-MOPD:ro

    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: all
              capabilities: [gpu]

    shm_size: ${MIMO_SHM_SIZE:-32g}

    command: >
      --model /models/MiMo-V2.6-Flash-MOPD
      --served-model-name ${MIMO_SERVED_MODEL_NAME:-mimo-v2.6-flash-mopd}
      --host 0.0.0.0
      --port ${MIMO_API_PORT:-8001}
      --tensor-parallel-size ${MIMO_TENSOR_PARALLEL_SIZE:-4}
      --enable-expert-parallel
      --trust-remote-code
      --gpu-memory-utilization ${MIMO_GPU_MEMORY_UTILIZATION:-0.95}
      --max-model-len ${MIMO_MAX_MODEL_LEN:-32768}
      --max-num-seqs ${MIMO_MAX_NUM_SEQS:-64}
      --dtype ${MIMO_DTYPE:-auto}
      --quantization ${MIMO_QUANTIZATION:-fp8}
      --tool-call-parser mimo
      --enable-auto-tool-choice
      --reasoning-parser mimo

    logging:
      driver: json-file
      options:
        max-size: "100m"
        max-file: "3"

  # ============================================================
  # DeepSeek-V4-Flash（MoE，CUDA 13.0 专用镜像）
  # ============================================================
  deepseek-vllm:
    image: ${DEEPSEEK_VLLM_IMAGE:-vllm/vllm-openai:deepseekv4-cu130}
    container_name: deepseek-v4-flash
    restart: unless-stopped
    runtime: nvidia

    ports:
      - "${DEEPSEEK_HOST_PORT:-8002}:${DEEPSEEK_API_PORT:-8002}"

    volumes:
      - ${DEEPSEEK_LOCAL_MODEL_DIR:-../models/DeepSeek-V4-Flash}:/models/DeepSeek-V4-Flash:ro

    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: all
              capabilities: [gpu]

    shm_size: ${DEEPSEEK_SHM_SIZE:-32g}

    command: >
      --model /models/DeepSeek-V4-Flash
      --served-model-name ${DEEPSEEK_SERVED_MODEL_NAME:-deepseek-v4-flash}
      --host 0.0.0.0
      --port ${DEEPSEEK_API_PORT:-8002}
      --tensor-parallel-size ${DEEPSEEK_TENSOR_PARALLEL_SIZE:-4}
      --enable-expert-parallel
      --trust-remote-code
      --gpu-memory-utilization ${DEEPSEEK_GPU_MEMORY_UTILIZATION:-0.95}
      --max-model-len ${DEEPSEEK_MAX_MODEL_LEN:-32768}
      --max-num-seqs ${DEEPSEEK_MAX_NUM_SEQS:-64}
      --dtype ${DEEPSEEK_DTYPE:-auto}
      --quantization ${DEEPSEEK_QUANTIZATION:-fp8}
      --tool-call-parser ${DEEPSEEK_TOOL_CALL_PARSER:-deepseek_v3}
      --enable-auto-tool-choice
      --reasoning-parser ${DEEPSEEK_REASONING_PARSER:-deepseek_v3}
      --kv-cache-dtype ${DEEPSEEK_KV_CACHE_DTYPE:-fp8}

    logging:
      driver: json-file
      options:
        max-size: "100m"
        max-file: "3"
```

### `service.sh` 精确启停管理脚本 {#service-sh}

使用 `docker-compose up -d` 集中启动，但停止、状态与日志全部按 `container_name` 直接调用 `docker` 命令，避免 `docker-compose stop` 误伤同机其他容器：

```bash {title="modeldeploy/service.sh" collapse=35}
#!/bin/bash
# ============================================================
# 模型服务管理脚本（Qwen3.8 + MiMo-V2.6 + DeepSeek-V4 共存部署）
# 用法: ./service.sh {start|stop|restart|status|logs} [qwen|mimo|deepseek|all]
# ============================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

source .env 2>/dev/null || true

# 模型注册表:
#   <key>:<compose_service>:<host_port_var>:<model_dir_var>:<display_name>:<default_port>:<container_name>
MODELS=(
  "qwen:qwen-vllm:HOST_PORT:LOCAL_MODEL_DIR:Qwen3.8-Flash-Next-FP8:8000:qwen3-flash-next-fp8"
  "mimo:mimo-vllm:MIMO_HOST_PORT:MIMO_LOCAL_MODEL_DIR:MiMo-V2.6-Flash-MOPD:8001:mimo-v2.6-flash-mopd"
  "deepseek:deepseek-vllm:DEEPSEEK_HOST_PORT:DEEPSEEK_LOCAL_MODEL_DIR:DeepSeek-V4-Flash:8002:deepseek-v4-flash"
)

get_field() {
  local key="$1" field="$2"
  for entry in "${MODELS[@]}"; do
    IFS=':' read -r k svc port_var dir_var name default_port container_name <<< "$entry"
    if [ "$k" == "$key" ]; then
      case "$field" in
        service)        echo "$svc" ;;
        port_var)       echo "$port_var" ;;
        dir_var)        echo "$dir_var" ;;
        name)           echo "$name" ;;
        default_port)   echo "$default_port" ;;
        container_name) echo "$container_name" ;;
      esac
      return
    fi
  done
}

all_keys() {
  for entry in "${MODELS[@]}"; do
    IFS=':' read -r k _ <<< "$entry"
    echo "$k"
  done
}

usage() {
  echo "用法: $0 {start|stop|restart|status|logs} [qwen|mimo|deepseek|all]"
  echo "  模型默认: qwen"
  exit 1
}

ACTION="${1:-}"
MODEL_ARG="${2:-qwen}"

case "$ACTION" in
  qwen|mimo|deepseek|all)
    SECOND="${2:-}"
    case "$SECOND" in
      start|stop|restart|status|logs)
        MODEL_ARG="$ACTION"
        ACTION="$SECOND"
        ;;
    esac
    ;;
esac

case "$ACTION" in
  start|stop|restart|status|logs) ;;
  *) usage ;;
esac

case "$MODEL_ARG" in
  qwen|mimo|deepseek|all) ;;
  *) usage ;;
esac

check_model() {
  local key="$1"
  local dir_var="$(get_field "$key" dir_var)"
  local name="$(get_field "$key" name)"
  local dir="${!dir_var:-}"
  if [ -z "$dir" ]; then
    case "$key" in
      qwen)     dir="../models/Qwen3.8-Flash-Next-FP8" ;;
      mimo)     dir="../models/MiMo-V2.6-Flash-MOPD" ;;
      deepseek) dir="../models/DeepSeek-V4-Flash" ;;
    esac
  fi
  if [ ! -d "$dir" ]; then
    echo "❌ [$name] 模型目录不存在: $dir"
    return 1
  fi
  echo "📂 [$name] 使用本地模型: $dir"
}

container_running() {
  local cname="$1"
  [ -n "$cname" ] && docker ps --format '{{.Names}}' 2>/dev/null | grep -qx "$cname"
}

container_exists() {
  local cname="$1"
  [ -n "$cname" ] && docker ps -a --format '{{.Names}}' 2>/dev/null | grep -qx "$cname"
}

container_status() {
  local cname="$1"
  if container_running "$cname"; then
    echo "running"
  elif container_exists "$cname"; then
    echo "stopped"
  else
    echo "absent"
  fi
}

do_start_one() {
  local key="$1"
  local svc="$(get_field "$key" service)"
  local name="$(get_field "$key" name)"
  local cname="$(get_field "$key" container_name)"
  local port_var="$(get_field "$key" port_var)"
  local port="${!port_var:-$(get_field "$key" default_port)}"

  check_model "$key" || return 1

  if container_running "$cname"; then
    echo "⚠️  [$name] 容器 $cname 已在运行"
    echo "   API 地址: http://localhost:${port}"
    return 0
  fi

  echo "🚀 [$name] 启动中 (compose service: $svc, container: $cname)..."
  docker-compose up -d "$svc"
  echo "✅ [$name] 服务已启动！API 地址: http://localhost:${port}"
}

do_stop_one() {
  local key="$1"
  local name="$(get_field "$key" name)"
  local cname="$(get_field "$key" container_name)"

  if [ -z "$cname" ]; then
    echo "❌ [$name] 未配置 container_name"
    return 1
  fi

  if ! container_exists "$cname"; then
    echo "⚠️  [$name] 容器 $cname 不存在，跳过停止"
    return 0
  fi

  if container_running "$cname"; then
    echo "🛑 [$name] docker stop $cname"
    docker stop "$cname" 2>/dev/null || true
  fi

  echo "🗑️  [$name] docker rm -f $cname"
  docker rm -f "$cname" 2>/dev/null || true
  echo "✅ [$name] 服务已停止。"
}

do_restart_one() {
  local key="$1"
  do_stop_one "$key"
  do_start_one "$key"
}

do_status_one() {
  local key="$1"
  local name="$(get_field "$key" name)"
  local cname="$(get_field "$key" container_name)"
  local port_var="$(get_field "$key" port_var)"
  local port="${!port_var:-$(get_field "$key" default_port)}"

  local state
  state="$(container_status "$cname")"
  case "$state" in
    running)
      local info
      info="$(docker ps --filter "name=^${cname}$" --format '{{.Status}}')"
      printf "  %-25s [RUNNING ]  容器=%-22s  端口=%s  %s\n" "$name" "$cname" "$port" "$info"
      ;;
    stopped)
      printf "  %-25s [STOPPED ]  容器=%-22s  端口=%s\n" "$name" "$cname" "$port"
      ;;
    absent)
      printf "  %-25s [ABSENT  ]  容器=%-22s  端口=%s\n" "$name" "$cname" "$port"
      ;;
  esac
}

do_logs_one() {
  local key="$1"
  local cname="$(get_field "$key" container_name)"
  if ! container_exists "$cname"; then
    echo "❌ 容器 $cname 不存在"
    return 1
  fi
  docker logs -f "$cname"
}

case "$ACTION" in
  start)
    if [ "$MODEL_ARG" == "all" ]; then
      for k in $(all_keys); do do_start_one "$k" || true; done
    else
      do_start_one "$MODEL_ARG"
    fi
    ;;
  stop)
    if [ "$MODEL_ARG" == "all" ]; then
      for k in $(all_keys); do do_stop_one "$k" || true; done
    else
      do_stop_one "$MODEL_ARG"
    fi
    ;;
  restart)
    if [ "$MODEL_ARG" == "all" ]; then
      for k in $(all_keys); do do_restart_one "$k" || true; done
    else
      do_restart_one "$MODEL_ARG"
    fi
    ;;
  status)
    echo "=========================================="
    echo "  模型服务状态"
    echo "=========================================="
    if [ "$MODEL_ARG" == "all" ]; then
      for k in $(all_keys); do do_status_one "$k"; done
    else
      do_status_one "$MODEL_ARG"
    fi
    echo ""
    echo "  (本机所有运行中容器)"
    docker ps --format '    {{.Names}}\t{{.Image}}\t{{.Status}}' 2>/dev/null || echo "    (无)"
    ;;
  logs)
    if [ "$MODEL_ARG" == "all" ]; then
      echo "请指定具体模型: qwen / mimo / deepseek"
      exit 1
    fi
    do_logs_one "$MODEL_ARG"
    ;;
esac
```

### `test_api.sh` 六项接口验收脚本 {#test-api-sh}

```bash {title="modeldeploy/test_api.sh" collapse=35}
#!/bin/bash
# ============================================================
# 模型 API 测试脚本
# 用法: ./test_api.sh [qwen|mimo|deepseek]
# ============================================================
set -e

MODEL_KEY="${1:-qwen}"

case "$MODEL_KEY" in
  qwen)
    API_BASE="${API_BASE:-http://localhost:8000}"
    MODEL_NAME="${MODEL_NAME:-qwen3-flash-next-fp8}"
    TITLE="Qwen3.8-Flash-Next-FP8"
    ;;
  mimo)
    API_BASE="${API_BASE:-http://localhost:8001}"
    MODEL_NAME="${MODEL_NAME:-mimo-v2.6-flash-mopd}"
    TITLE="MiMo-V2.6-Flash-MOPD"
    ;;
  deepseek)
    API_BASE="${API_BASE:-http://localhost:8002}"
    MODEL_NAME="${MODEL_NAME:-deepseek-v4-flash}"
    TITLE="DeepSeek-V4-Flash"
    ;;
  *)
    echo "用法: $0 [qwen|mimo|deepseek]"
    exit 1
    ;;
esac

echo "=== ${TITLE} API 测试 (${API_BASE} / ${MODEL_NAME}) ==="

echo "[1/6] 健康检查..."
curl -s "${API_BASE}/health" && echo " ✓ 服务正常" || { echo " ✗ 服务异常"; exit 1; }

echo "[2/6] 列出可用模型..."
curl -s "${API_BASE}/v1/models" | python3 -m json.tool 2>/dev/null || curl -s "${API_BASE}/v1/models"

echo "[3/6] 普通对话测试..."
curl -s "${API_BASE}/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "'"${MODEL_NAME}"'",
    "messages": [
      {"role": "system", "content": "你是一个专业的助手，请用中文简洁回答。"},
      {"role": "user", "content": "用一句话介绍一下你自己。"}
    ],
    "max_tokens": 512,
    "temperature": 0.7
  }' | python3 -m json.tool 2>/dev/null

echo "[4/6] 流式对话测试..."
curl -s -N "${API_BASE}/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "'"${MODEL_NAME}"'",
    "messages": [{"role": "user", "content": "写一首关于秋天的五言绝句。"}],
    "max_tokens": 256,
    "temperature": 0.7,
    "stream": true
  }'
echo ""

echo "[5/6] 思考模式测试..."
curl -s "${API_BASE}/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "'"${MODEL_NAME}"'",
    "messages": [
      {"role": "user", "content": "一个水池有两根管子，A管单独开 6 小时能注满水池，B管单独开 4 小时能注满。两管同时开，多少小时能注满？"}
    ],
    "max_tokens": 4096,
    "temperature": 0.6,
    "reasoning_effort": "medium"
  }' | python3 -m json.tool 2>/dev/null

echo "[6/6] 工具调用（Function Calling）测试..."
curl -s "${API_BASE}/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "'"${MODEL_NAME}"'",
    "messages": [{"role": "user", "content": "北京今天的天气怎么样？"}],
    "max_tokens": 512,
    "tools": [
      {
        "type": "function",
        "function": {
          "name": "get_weather",
          "description": "获取指定城市的天气信息",
          "parameters": {
            "type": "object",
            "properties": {
              "city": {"type": "string", "description": "城市名称，例如：北京、上海"},
              "unit": {"type": "string", "enum": ["celsius", "fahrenheit"]}
            },
            "required": ["city"]
          }
        }
      }
    ],
    "tool_choice": "auto"
  }' | python3 -m json.tool 2>/dev/null

echo "✅ 全部测试完成"
```
