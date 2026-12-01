---
title: 4. 模型下载与完整性校验
linkTitle: 4. 模型下载与校验
description: 使用官方 Hugging Face CLI 固定 revision 下载校验，结合 ModelScope 与 HF-Mirror 国内源，以及离线环境下的分片完整性检查脚本。
weight: 40
tags: [模型下载, HuggingFace, ModelScope, 校验]
search_keywords: [hf download, hf cache verify, HF-Mirror, HF_ENDPOINT, ModelScope, safetensors, 离线校验]
---

## 4.1 Hugging Face：固定版本、预估空间、下载、验收 {#huggingface}

以下示例固定 DeepSeek 官方仓库提交 `60d8d70770c6776ff598c94bb586a859a38244f1`（含 46 个权重分片、索引、配置与分词器，见 [固定版本文件清单](https://huggingface.co/deepseek-ai/DeepSeek-V4-Flash/tree/60d8d70770c6776ff598c94bb586a859a38244f1)）。选择其他模型时同步替换仓库名、提交 ID 与目标目录，并预留临时文件和容器镜像空间。

在已激活的 Python 虚拟环境中执行对应平台的命令：

```bash {tab="Bash (Linux / macOS / Git Bash)" group="shell" value="bash"}
python -m pip install -U huggingface_hub
repo=deepseek-ai/DeepSeek-V4-Flash
rev=60d8d70770c6776ff598c94bb586a859a38244f1
dest=./DeepSeek-V4-Flash

hf download "$repo" --revision "$rev" --local-dir "$dest" --dry-run
hf download "$repo" --revision "$rev" --local-dir "$dest"
hf cache verify "$repo" --revision "$rev" --local-dir "$dest" --fail-on-missing-files
```
```powershell {tab="Windows PowerShell" value="powershell"}
python -m pip install -U huggingface_hub
$repo = "deepseek-ai/DeepSeek-V4-Flash"
$rev = "60d8d70770c6776ff598c94bb586a859a38244f1"
$dest = ".\DeepSeek-V4-Flash"

hf download $repo --revision $rev --local-dir $dest --dry-run
hf download $repo --revision $rev --local-dir $dest
hf cache verify $repo --revision $rev --local-dir $dest --fail-on-missing-files
```

- `--dry-run` 列出待下载文件与预计传输量；下载中断时保留目标目录及其元数据，用相同 `--revision` 重跑即可续传。
- `hf cache verify ... --fail-on-missing-files` 将本地文件与 Hub 校验值逐一核对，缺文件即报错。
- 旧教程里的 `huggingface-cli`、`hf_transfer` 和 `HF_HUB_ENABLE_HF_TRANSFER` 属于较早工具链；新版已迁移至 `hf` 命令与 Xet 传输机制（参考 [Hugging Face CLI](https://huggingface.co/docs/huggingface_hub/en/guides/cli) · [版本迁移说明](https://huggingface.co/docs/huggingface_hub/en/concepts/migration)）。

## 4.2 国内访问：ModelScope 与 HF-Mirror {#china-mirrors}

### ModelScope 魔搭社区 {#modelscope}

ModelScope 提供独立仓库。先在魔搭模型页确认发布者、模型全名和版本再写入单独目录；两个平台的提交标识可能不同（参考 [ModelScope 模型页](https://modelscope.cn/models/deepseek-ai/DeepSeek-V4-Flash) · [ModelScope 下载工具](https://github.com/modelscope/modelscope/blob/master/modelscope/cli/download.py)）：

```bash {title="ModelScope 下载"}
python -m pip install -U modelscope
modelscope download --model deepseek-ai/DeepSeek-V4-Flash --local_dir ./DeepSeek-V4-Flash-ms
```

### HF-Mirror 镜像端点 {#hf-mirror}

通过 `HF_ENDPOINT` 临时切换客户端端点（适用于公开快照）。下载结束后务必恢复官方端点，再执行 [4.1 节](#huggingface) 的校验命令；私有或受限模型应使用发布方认可的认证入口（见 [HF-Mirror 说明](https://hf-mirror.com/)）：

```bash {tab="Bash (Linux / macOS / Git Bash)" group="shell" value="bash"}
# 只为本条命令指定镜像端点
HF_ENDPOINT=https://hf-mirror.com hf download "$repo" --revision "$rev" --local-dir "$dest"
```
```powershell {tab="Windows PowerShell" value="powershell"}
# 临时切换端点，结束后恢复原值
$previousEndpoint = $env:HF_ENDPOINT
try {
    $env:HF_ENDPOINT = "https://hf-mirror.com"
    hf download $repo --revision $rev --local-dir $dest
} finally {
    $env:HF_ENDPOINT = $previousEndpoint
}
```

## 4.3 离线服务器怎样查漏 {#offline-verify}

能连接官方 Hub 时优先做哈希校验。离线机器可先在模型目录执行以下纯标准库 Python 检查脚本，核对 `model.safetensors.index.json` 列出的所有分片是否存在且非空：

```python {title="离线分片完整性快速检查"}
import json
from pathlib import Path

root = Path.cwd()
index = json.loads((root / "model.safetensors.index.json").read_text(encoding="utf-8"))
shards = sorted(set(index["weight_map"].values()))
if not shards:
    raise SystemExit("索引未列出任何分片")
missing = [name for name in shards if not (root / name).is_file() or (root / name).stat().st_size == 0]
if missing:
    raise SystemExit("缺失或为空的分片：" + ", ".join(missing))
print(f"索引中的 {len(shards)} 个分片均存在且非空")
```

> [!WARNING] 结构检查不等同于内容哈希校验
> 上述脚本能发现漏拷分片，却识别不了同名分片内容损坏。跨机搬运时，应在联网且通过官方校验的源目录生成 SHA-256 清单，目标机重算比对。若权重完整仍无法加载，继续核对索引、配置、分词器和模板是否来自同一快照，以及容器内能否读取挂载目录。
