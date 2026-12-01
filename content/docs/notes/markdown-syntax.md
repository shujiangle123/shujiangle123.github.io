---
title: 写作组件速查与中文排版约定
linkTitle: 写作组件速查
description: 汇总本站已就绪的 OINK 原生 Markdown 组件写法，便于写博客与笔记时随手查阅。
weight: 10
search_keywords: [Markdown, callout, 提示块, 代码块, 时间轴, 反链, 卡片, 写作速查]
---

本页整理日常写作最常用的几种 OINK 原生语法。更多组件（ECharts、Infographic、Draw.io、画廊、音视频与地图）可随时查阅 [OINK 组件总览](https://oink.pgsty.com/zh/docs/components/)。

## 提示块与折叠详情 {#callouts}

使用标准引用块加类型标记即可渲染带语义配色与图标的提示框：

> [!NOTE] 补充说明
> 适合放背景知识或与上下文相关的延伸提示。

> [!TIP] 实用建议
> 适合放更高效的做法、快捷操作或踩坑经验。

> [!WARNING] 注意事项
> 适合提醒可能带来破坏性后果或配置失效的边界条件。

> [!DETAILS] 展开查看可折叠补充内容
> 使用 `> [!DETAILS]` 可以把较长的参考片段默认折叠起来，不影响正文阅读节奏；按键盘 {{< kbd "O" >}} 可以一键展开或收起页面上的所有折叠块。

## 导航卡片 {#cards}

普通 Markdown 链接列表后紧跟 `{.cards}`，就会渲染成响应式卡片网格，适合在专题首页或文章末尾做延伸入口：

- [目录结构与日常写作](/docs/guide/structure/) — 查看仓库各目录职责、front matter 与本地预览命令。
- [定制站点信息](/docs/guide/customize/) — 替换站名、域名、首页数据、页脚与视觉预设。
- [构建检查与部署上线](/docs/guide/deploy/) — 生产验证与常见静态平台部署配置。
{.cards}

## 竖直时间轴 {#timeline}

Markdown 定义列表后紧贴 `{.timeline}` 即可生成一条纯 CSS 竖直时间轴，适合记录版本演进、项目里程碑或事件复盘：

第 1 步
: **搭好骨架**：配置 `hugo.yml`、固定 `github.com/pgsty/oink@v1.8.0` 模块标签，打通本地构建与中文检索。

第 2 步
: **完善品牌与栏目**：替换站名、Logo、首页 YAML 与页脚，建立自己的博客与知识库结构。

第 3 步
: **持续写作与发布**：按纯 Markdown 撰写文章与长期笔记，借助反链、标签与系列自然串联知识网络。
{.timeline}

## 反向链接与站内互链 {#backlinks}

本站已开启 `params.ui.backlinks: true`。当你在[博客文章](/blog/writing-workflow/)或任意笔记中用普通 Markdown 链接指向另一篇站内文章时，目标页面的右栏会自动列出「反链」分组，同时也会同步写入该页的 `index.md` 副本中。
