#!/bin/bash
# ============================================================
# 模型 API 测试脚本
# 用法: ./test_api.sh [qwen|mimo]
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
    echo "  qwen     (默认): 测试 Qwen3.8-Flash-Next-FP8  (端口 8000)"
    echo "  mimo            : 测试 MiMo-V2.6-Flash-MOPD    (端口 8001)"
    echo "  deepseek        : 测试 DeepSeek-V4-Flash         (端口 8002)"
    exit 1
    ;;
esac

echo "=========================================="
echo "  ${TITLE} API 测试"
echo "  API: ${API_BASE}"
echo "  Model: ${MODEL_NAME}"
echo "=========================================="
echo ""

# -----------------------------------------
# 1. 健康检查
# -----------------------------------------
echo "[1/6] 健康检查..."
curl -s "${API_BASE}/health" && echo " ✓ 服务正常" || { echo " ✗ 服务异常"; exit 1; }
echo ""

# -----------------------------------------
# 2. 列出可用模型
# -----------------------------------------
echo "[2/6] 列出可用模型..."
curl -s "${API_BASE}/v1/models" | python3 -m json.tool 2>/dev/null || curl -s "${API_BASE}/v1/models"
echo ""

# -----------------------------------------
# 3. 普通对话（非流式）
# -----------------------------------------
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
  }' | python3 -m json.tool 2>/dev/null || curl -s "${API_BASE}/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "'"${MODEL_NAME}"'",
    "messages": [{"role": "user", "content": "你好"}],
    "max_tokens": 256
  }'
echo ""

# -----------------------------------------
# 4. 流式对话
# -----------------------------------------
echo "[4/6] 流式对话测试..."
curl -s -N "${API_BASE}/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "'"${MODEL_NAME}"'",
    "messages": [
      {"role": "user", "content": "写一首关于秋天的五言绝句。"}
    ],
    "max_tokens": 256,
    "temperature": 0.7,
    "stream": true
  }'
echo ""
echo ""

# -----------------------------------------
# 5. 思考模式测试
# -----------------------------------------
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
echo ""

# -----------------------------------------
# 6. 工具调用（Function Calling）
# -----------------------------------------
echo "[6/6] 工具调用测试..."
curl -s "${API_BASE}/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -d '{
    "model": "'"${MODEL_NAME}"'",
    "messages": [
      {"role": "user", "content": "北京今天的天气怎么样？"}
    ],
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
echo ""

echo "=========================================="
echo "  ✅ 全部测试完成"
echo "=========================================="

