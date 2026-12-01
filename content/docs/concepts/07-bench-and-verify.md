---
title: 7. 接口验收与性能测量
linkTitle: 7. 接口验收与性能压测
description: 用 curl 完成健康检查与流式对话验收，厘清 TTFT/ITL/TPOT/E2E 与吞吐指标，并执行可复现的 vllm bench serve 压测。
weight: 70
tags: [性能压测, API验收, vLLM, TTFT, TPOT]
search_keywords: [vllm bench serve, TTFT, TPOT, ITL, E2E, 吞吐, health, chat/completions, stream]
---

## 7.1 先验收一次完整的回答 {#api-smoke}

以下命令假设本地 DeepSeek 案例已在 `8002` 端口启动（按实际宿主机端口调整），依次检查健康状态、对外模型 ID 与流式对话返回：

```bash {title="接口三步验收"}
base=http://127.0.0.1:8002
curl -fsS "$base/health"
curl -fsS "$base/v1/models"
curl -fsS -N "$base/v1/chat/completions" \
  -H 'Content-Type: application/json' \
  -d '{"model":"deepseek-v4-flash","messages":[{"role":"user","content":"用一句话解释显存。"}],"max_tokens":128,"stream":true}'
```

- `/health` 返回 HTTP 200 即可（正文可为空）；`/v1/models` 应包含请求中的模型 ID；流式接口应连续返回 `data:` 事件并正常结束。
- 若只收到推理片段就因长度截断结束，请提高 `max_tokens` 并核对模型的思考模式与正文解析字段。
- 需要自动工具调用时，分别准备一个参数明确的测试函数和一个无需调用工具的问题，验证结构化 `tool_calls` 与普通回答均正常。完整六项自动化测试见 [RTX PRO 6000 案例的 `test_api.sh`](/docs/cases/rtx-pro-6000/#test-api-sh)。

## 7.2 用一笔账分清 TTFT、TPOT 和吞吐 {#metrics}

| 指标 | 如何测量 | 用它回答什么问题 |
| --- | --- | --- |
| **TTFT**（首 token 延迟） | 请求发出到收到首个有效生成 token（常以 ms 计） | 多久开始输出？包含排队、prefill 与网络传输时间 |
| **ITL**（输出间隔） | 相邻生成 token 或流式事件之间的间隔，需注明粒度 | 输出是否卡顿？平均值容易掩盖间歇性停顿 |
| **TPOT**（每输出 token 平均耗时） | 逐请求计算（输出至少 2 个 token） | 开始输出后有多快？倒数近似单请求解码速度（token/s） |
| **E2E**（端到端延迟） | 从发送请求到收到完整响应的总时间 | 用户多久拿到完整结果？需结合实际输出长度解读 |
| **输出吞吐** | 统一测量窗口内所有成功请求生成 token 总数 ÷ 总墙钟秒数 | 整机每秒产出多少 token？需同时报告成功率与失败数 |
| **总 token / 请求吞吐** | 前者同时计入输入与输出；后者为完成请求数 ÷ 秒数 | 对比实验时必须确认输入/输出长度分布一致 |
{.wide}

$$
\text{TPOT} = \frac{t_{\text{last}} - t_{\text{first}}}{N_{\text{out}} - 1} \quad (N_{\text{out}} \ge 2)
$$

- **单请求算例**：发出请求后 0.8 s 收到第 1 个 token，第 4.8 s 收到第 101 个（末）token：
  - \(\text{TTFT} = 800\text{ ms}\)；
  - 首末间有 100 个间隔，\(\text{TPOT} = (4.8 - 0.8) / 100 = 40\text{ ms}\)，对应解码速度 **25 token/s**；
  - 若用 \(101 / 4.8 \approx 21\text{ token/s}\)，衡量的是含首字等待的全程平均速度。
- **多请求算例**：10 秒窗口内 4 条请求各生成 200 token 且全部成功，整机输出吞吐为 **80 token/s**，但无法反推出单请求的 TTFT。交互场景务必同时记录 **p50 / p95** 与样本数；含思考过程的模型需分别记录首个生成 token 与首个可见正文的等待时间（参考 [vLLM 基准指标定义](https://docs.vllm.ai/en/latest/benchmarking/cli/)）。

## 7.3 可复现的压测步骤 {#benchmark}

1. **固定环境**：记录完整显卡型号与数量、驱动版本、镜像 digest、权重 revision、TP/EP、精度、长度上限、KV 容量、前缀缓存状态，以及是否存在其他模型共卡。
2. **准备两类输入**：先用定长随机 token 隔离调度差异，再用脱敏后的真实问答覆盖中文、长文档、历史对话和工具定义；记录实际输入/输出 token 数与终止原因。
3. **先预热，再分级加压**：先跑数条真实生成完成首次编译，再依次测并发 1、4、16 或目标档位，每次只改一个变量并重复测量。
4. **同时读速度与成功率**：保留 TTFT、TPOT、ITL、E2E 分位数、输出吞吐、成功/失败数、排队与抢占次数；大量超时时只看成功请求会严重高估性能。
{.steps}

下面在运行中的本地 DeepSeek 容器内执行压测（复用容器内 tokenizer，走回环地址排除外部网关干扰，参数参考 [vLLM v0.24.0 bench serve](https://docs.vllm.ai/en/v0.24.0/cli/bench/serve/)）：

```bash {title="容器内执行 vllm bench serve 短测"}
docker exec deepseek-v4-flash vllm bench serve \
  --backend vllm --base-url http://127.0.0.1:8002 --endpoint /v1/completions \
  --model /models/DeepSeek-V4-Flash --served-model-name deepseek-v4-flash \
  --dataset-name random --random-input-len 512 --random-output-len 128 \
  --ignore-eos --num-prompts 64 --max-concurrency 1 --seed 42 \
  --percentile-metrics ttft,tpot,itl,e2el --metric-percentiles 50,95,99
```

`--ignore-eos` 用于尽量固定输出工作量；64 条适合验证流程，若要解释 p99 需扩大样本并记录波动。后续实测结果可直接填入下表归档：

| 镜像 / 权重版本 | GPU / 并行 | 输入 / 输出 token | 并发 / 完成 / 失败 | TTFT p95 (ms) | TPOT p95 (ms) | E2E p95 (s) | 输出吞吐 (token/s) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: |
| 待测 | 待测 | 待测 | 待测 | — | — | — | — |
{.wide}
