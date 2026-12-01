#!/bin/bash
# ============================================================
# 模型服务管理脚本（Qwen3.8 + MiMo-V2.6 + DeepSeek-V4 共存部署）
#
# 设计原则:
#   - start   : 仍使用 docker-compose（参数集中、配置可复用）
#   - stop    : 完全使用 docker stop/rm（按 container_name 精确操作，
#               避免 docker-compose stop 的"项目级副作用"误杀其他服务）
#   - status  : 直接 docker ps 查容器
#   - logs    : 直接 docker logs -f <container_name>
#
# 用法: ./service.sh {start|stop|restart|status|logs} [qwen|mimo|deepseek|all]
#   模型默认: qwen
#   ./service.sh start                # 启动 Qwen
#   ./service.sh start mimo           # 启动 MiMo
#   ./service.sh start deepseek       # 启动 DeepSeek
#   ./service.sh start all            # 同时启动所有（仅用于测试，硬件资源有限制）
#   ./service.sh stop deepseek        # 停止 DeepSeek（用 docker stop）
#   ./service.sh restart mimo         # 重启 MiMo
#   ./service.sh restart all          # 重启全部
#   ./service.sh status               # 查看所有服务
#   ./service.sh logs deepseek        # 查看 DeepSeek 日志（用 docker logs）
# ============================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

source .env 2>/dev/null || true

# 模型注册表:
#   <key>:<compose_service>:<host_port_var>:<model_dir_var>:<display_name>:<default_port>:<container_name>
#   ↑ container_name 用于 docker stop/rm/logs/ps 的精确目标
MODELS=(
  "qwen:qwen-vllm:HOST_PORT:LOCAL_MODEL_DIR:Qwen3.8-Flash-Next-FP8:8000:qwen3-flash-next-fp8"
  "mimo:mimo-vllm:MIMO_HOST_PORT:MIMO_LOCAL_MODEL_DIR:MiMo-V2.6-Flash-MOPD:8001:mimo-v2.6-flash-mopd"
  "deepseek:deepseek-vllm:DEEPSEEK_HOST_PORT:DEEPSEEK_LOCAL_MODEL_DIR:DeepSeek-V4-Flash:8002:deepseek-v4-flash"
)

# 通过 key 查找模型信息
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

# 遍历所有模型 key
all_keys() {
  for entry in "${MODELS[@]}"; do
    IFS=':' read -r k _ <<< "$entry"
    echo "$k"
  done
}

usage() {
  echo "用法: $0 {start|stop|restart|status|logs} [qwen|mimo|deepseek|all]"
  echo "  模型默认: qwen"
  echo ""
  echo "示例:"
  echo "  $0 start                # 启动 Qwen"
  echo "  $0 start mimo           # 启动 MiMo"
  echo "  $0 start deepseek       # 启动 DeepSeek"
  echo "  $0 start all            # 同时启动所有"
  echo "  $0 stop deepseek        # 停止 DeepSeek"
  echo "  $0 restart mimo         # 重启 MiMo"
  echo "  $0 restart all          # 重启全部"
  echo "  $0 status               # 查看所有服务状态"
  echo "  $0 logs deepseek        # 查看 DeepSeek 日志"
  exit 1
}

# ---------- 参数解析 ----------
# 支持两种风格:
#   ./service.sh {action} [model]      (推荐，action 在前)
#   ./service.sh {model} {action}      (兼容，model 在前)
ACTION="${1:-}"
MODEL_ARG="${2:-qwen}"

# 若第一个参数是模型名且第二个是 action，则交换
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

# 校验 action
case "$ACTION" in
  start|stop|restart|status|logs) ;;
  *) usage ;;
esac

# 校验 model
case "$MODEL_ARG" in
  qwen|mimo|deepseek|all) ;;
  *) usage ;;
esac

# ---------- 模型目录检查 ----------
check_model() {
  local key="$1"
  local dir_var="$(get_field "$key" dir_var)"
  local name="$(get_field "$key" name)"
  local dir="${!dir_var:-}"
  if [ -z "$dir" ]; then
    # fallback: 用相对路径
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

# ---------- 容器辅助函数 ----------
# 容器是否在运行
container_running() {
  local cname="$1"
  [ -n "$cname" ] && docker ps --format '{{.Names}}' 2>/dev/null | grep -qx "$cname"
}

# 容器是否存在（运行或停止）
container_exists() {
  local cname="$1"
  [ -n "$cname" ] && docker ps -a --format '{{.Names}}' 2>/dev/null | grep -qx "$cname"
}

# 容器状态: running / stopped / absent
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

# ---------- 操作函数 ----------
do_start_one() {
  local key="$1"
  local svc="$(get_field "$key" service)"
  local name="$(get_field "$key" name)"
  local cname="$(get_field "$key" container_name)"
  local port_var="$(get_field "$key" port_var)"
  local port="${!port_var:-$(get_field "$key" default_port)}"

  check_model "$key" || return 1

  # 如果已经运行，直接返回
  if container_running "$cname"; then
    echo "⚠️  [$name] 容器 $cname 已在运行"
    echo "   API 地址: http://localhost:${port}"
    return 0
  fi

  echo "🚀 [$name] 启动中 (compose service: $svc, container: $cname)..."
  docker-compose up -d "$svc"
  echo ""
  echo "✅ [$name] 服务已启动！"
  echo "   API 地址: http://localhost:${port}"
  echo "   健康检查: http://localhost:${port}/health"
  echo "   查看日志: ./service.sh logs $key"
}

# 关键改动: 完全用 docker stop/rm 按 container_name 操作
# 避开 docker-compose stop 的"项目级别副作用"问题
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

  # 仅停止这一个容器（按容器名精确匹配）
  if container_running "$cname"; then
    echo "🛑 [$name] docker stop $cname"
    docker stop "$cname" 2>/dev/null || true
  fi

  # 强制删除容器（无论是否停止）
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

# ---------- 主流程 ----------
case "$ACTION" in
  start)
    if [ "$MODEL_ARG" == "all" ]; then
      for k in $(all_keys); do
        do_start_one "$k" || true
      done
    else
      do_start_one "$MODEL_ARG"
    fi
    ;;
  stop)
    if [ "$MODEL_ARG" == "all" ]; then
      for k in $(all_keys); do
        do_stop_one "$k" || true
      done
    else
      do_stop_one "$MODEL_ARG"
    fi
    ;;
  restart)
    if [ "$MODEL_ARG" == "all" ]; then
      for k in $(all_keys); do
        do_restart_one "$k" || true
      done
    else
      do_restart_one "$MODEL_ARG"
    fi
    ;;
  status)
    echo "=========================================="
    echo "  模型服务状态"
    echo "=========================================="
    if [ "$MODEL_ARG" == "all" ]; then
      for k in $(all_keys); do
        do_status_one "$k"
      done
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
      echo "  示例: $0 logs deepseek"
      exit 1
    fi
    do_logs_one "$MODEL_ARG"
    ;;
esac
