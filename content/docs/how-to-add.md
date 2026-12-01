---
title: 如何添加文档
linkTitle: 添加文档
description: 向模型知识库放入自己的 Markdown 文档、图片与新建专题目录的操作说明。
weight: 90
icon: fa-solid fa-plus
tags: [使用说明]
search_keywords: [添加文档, 新建, 目录结构, Markdown, 发布]
---

## 放文档的目录位置 {#where-to-put}

把你自己的 `.md` 文档放到 `content/docs/` 下对应的专题目录即可；也可以随时新建子目录：

```filetree {title="content/docs/"}
- docs/
  - _index.md             # 知识库总览页
  - models/               # 模型与架构（放模型调研、架构原理文档）
  - inference/            # 推理与部署（放 vLLM、量化、部署文档）
  - training/             # 训练与微调（放数据、LoRA、评测文档）
  - applications/         # 应用与工程（放 RAG、Agent、Prompt 文档）
  - how-to-add.md         # 本说明页（熟悉后可直接删除）
```

## 单篇文档的开头模板 {#page-template}

每篇 `.md` 文档顶部加上 YAML front matter，其余正文写标准 Markdown：

```markdown {title="示例：content/docs/models/qwen-notes.md"}
---
title: Qwen 模型选型与架构笔记
linkTitle: Qwen 笔记
description: 记录常用尺寸、上下文窗口与本地部署建议。
weight: 10
tags: [Qwen, 架构]
---

## 模型规格 {#specs}

这里写正文内容，支持表格、代码块、Mermaid 流程图、以及 KaTeX 数学公式。
```

> [!TIP] 带图片的文档用文件夹（页面包）
> 如果一篇文档包含本地图片，可以建一个文件夹，把正文命名为 `index.md`，图片放在同一文件夹下（例如 `content/docs/models/my-note/index.md` 和 `arch.png`），正文中直接写 `![架构图](arch.png)` 即可。

## 新建自己的专题目录 {#new-section}

如果想按自己的习惯增加或重命名专题，在 `content/docs/` 下新建目录并放一个 `_index.md` 即可自动进入侧栏：

```markdown {title="content/docs/papers/_index.md"}
---
title: 论文精读
linkTitle: 论文精读
description: 重要模型论文的阅读笔记与公式推导。
weight: 50
icon: fa-solid fa-file-lines
cascade:
  categories: [论文精读]
---
```

## 本地预览与自动发布 {#publish}

1. 本地查看效果：在 `d:\blog` 运行 `hugo serve`，打开 `http://localhost:1313/`。
2. 推送自动上线：提交新增或修改的 `.md` 文档并 `git push`，GitHub Actions 会自动重新构建并更新到 `https://shujiangle123.github.io/`。
{.steps}
