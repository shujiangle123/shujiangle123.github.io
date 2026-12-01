---
title: 中文技术写作的排版节奏与原生组件实践
linkTitle: 写作与组件实践
date: 2026-12-01
lastmod: 2026-12-01
description: 在保持纯 Markdown 可读性的前提下，合理使用提示块、代码块、标签页、流程图与公式提升长文清晰度。
categories: [写作]
tags: [Markdown, OINK, 排版]
series: [建站手记]
series_weight: 20
search_keywords: [组件, 提示块, 公式, Mermaid, 排版规范]
---

## 保持源码可读的原则 {#readable-source}

技术文章和个人笔记往往会保存很多年。相比塞满自定义 HTML 或复杂模板语法，更稳妥的做法是**优先使用纯 Markdown 加属性行**——即使离开静态站点生成器，用任意编辑器直接打开源文件也一样清清爽爽。

> [!IMPORTANT] 克制地使用组件
> 组件应该服务于信息结构：确实存在先后顺序时才用步骤列表，确实存在多平台差异时才用标签页，不要为了展示效果把所有组件堆在同一篇文章里。

## 从写作到发布的数据流 {#workflow-diagram}

在 Hugo 与 OINK 的本地优先工作流里，一份 Markdown 源文件会在构建期同时产出网页、搜索索引、RSS 与纯文本副本：

```mermaid
flowchart LR
  A["Markdown 正文 + YAML 数据"] --> B["Hugo 0.171+ 构建"]
  B --> C["HTML 页面 + 本地 CSS/JS"]
  B --> D["中文离线搜索索引 JSON"]
  B --> E["RSS Feed 与打印视图"]
  B --> F["逐页 index.md 与 llms.txt"]
```

## 行内与块级公式 {#math-example}

站点已经在 `hugo.yml` 中配置好 Goldmark 的 `passthrough` 扩展，公式在构建期由 KaTeX 静态渲染，浏览器无需加载任何数学脚本。

行内公式使用 `\(...\)`，例如信息熵中的单条贡献 \(-p_i \log_2 p_i\)；由于刻意不把单个 `$` 当作公式分隔符，正文中直接写价格如 $12 也不会误触发公式解析。

块级公式使用 `$$...$$` 独占一行：

$$
H(X) = -\sum_{i=1}^{n} p_i \log_2 p_i
$$

## 延伸参考 {#see-also}

关于本站在知识库中整理好的全套组件写法（包含文件树、参数表、时间轴与多平台标签页），可以直接查阅[写作组件速查与中文排版约定](/docs/notes/markdown-syntax/)。
