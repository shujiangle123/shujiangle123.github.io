---
title: 如何添加文档
linkTitle: 添加文档
description: 向模型知识库继续补充新章节、硬件部署案例或本地图片的操作说明。
weight: 90
icon: fa-solid fa-plus
tags: [使用说明]
search_keywords: [添加文档, 新建, 目录结构, Markdown, 发布]
---

## 放文档的目录位置 {#where-to-put}

把新的 `.md` 文档放入 `content/docs/` 对应目录即可自动进入侧栏、搜索索引与 `llms.txt`：

```filetree {title="content/docs/"}
- docs/
  - _index.md                   # 知识库总览页
  - architecture/index.md       # 模型私有化部署架构图与分层说明
  - concepts/                   # 大语言模型部署概念与实操手册（01–08）
  - cases/                      # 硬件部署案例库
    - rtx-pro-6000/index.md     # NVIDIA RTX PRO 6000 多模型部署案例
  - how-to-add.md               # 本说明页（熟悉后可随时删除）
```

## 单篇文档开头模板 {#page-template}

```markdown {title="示例：content/docs/cases/h20-8gpu/index.md"}
---
title: HGX H20 八卡部署案例
linkTitle: HGX H20 八卡
description: 记录 H20 八卡驱动、Fabric Manager 与 vLLM 部署参数。
weight: 20
tags: [H20, NVSwitch, vLLM]
---

## 环境与硬件基线 {#hardware}

正文中可直接使用表格、代码块、Mermaid 流程图、KaTeX 公式与本地图片。
```

> [!TIP] 带本地图片的文档
> 单页专用图片可直接和 `index.md` 放在同一文件夹下（页面包），正文中写 `![说明](图名.png)`；多页共用的图片放入 `assets/images/`，正文中写 `![说明](images/图名.jpg)`。

## 本地预览与自动发布 {#publish}

1. 本地预览：在 `d:\blog` 执行 `hugo serve`，打开 `http://localhost:1313/`。
2. 自动上线：提交新增或修改的文档并 `git push`，GitHub Actions 会自动重新构建并发布到 `https://shujiangle123.github.io/`。
{.steps}
