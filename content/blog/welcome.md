---
title: 使用 Hugo 与 OINK 搭建中文个人博客与知识库
linkTitle: 站点搭建说明
date: 2026-12-01
lastmod: 2026-12-01
description: 介绍这套单语中文 OINK 站点的栏目规划、内置阅读特性，以及日常发布新文章的基本流程。
categories: [随笔]
tags: [Hugo, OINK, 建站]
series: [建站手记]
series_weight: 10
search_keywords: [搭建, 初始化, 快捷键, 本地搜索, 个人博客]
---

## 为什么把博客与知识库放在一起 {#why-combined}

个人写作通常会自然分化成两种节奏：一种是**按时间流动的文章**（随笔、复盘、阶段性总结），适合按日期倒序浏览；另一种是**持续修订的长期笔记**（操作指南、概念梳理、速查参考），适合按目录树组织和检索。

OINK 在同一个 Hugo 仓库里同时提供 `blog` 和 `docs` 两种阅读外壳，两边的文章共用一套本地中文搜索、标签分类与反向链接系统：

- [博客栏目](/blog/)面向按日期发布的文章与连载系列，默认采用青绿色强调色与时间线索引，并自带 RSS Feed（`/blog/index.xml`）。
- [知识库栏目](/docs/)面向结构化笔记与指南，采用左侧目录树、右侧页内大纲、上一页 / 下一页翻页器与整栏打印视图。

## 已经开箱启用的 OINK 特性 {#enabled-features}

本站在 `hugo.yml` 中按需打开了 OINK 面向中文个人站的核心能力，所有运行时都随主题本地打包，无需外部 CDN：

- **本地中文全文搜索与命令面板**：按 {{< kbd "/" >}} 或 {{< kbd "Ctrl" "K" >}} 唤出搜索，支持无空格中文二字组检索、中英混排查询以及纯命令模式（按 {{< kbd "C" >}} 或输入 `>`）。
- **六套视觉预设与深浅色模式**：默认采用 `Paper` 纸感风格，顶栏和页脚的外观菜单提供 `Paper`、`Slate`、`GitHub`、`Ink`、`News`、`Terminal` 六套预设，以及浅色 / 深色 / 跟随系统切换。
- **反向链接与连载系列**：任意普通 Markdown 站内链接都会在构建期自动生成右栏「反链」列表；属于同一 `series` 的多篇文章会自动出现顶部连载导航条。
- **Markdown 与 Agent 输出**：每页均自动生成同路径 `index.md` 源码副本，根目录生成 `/llms.txt` 与 `/navigation.json`，知识库栏目额外生成 `/docs/llms-full.txt` 全文包。

## 发布下一篇博客 {#next-post}

1. 在 `content/blog/` 目录下新建一个 Markdown 文件，例如 `content/blog/my-first-post.md`。
2. 在文件顶部写好 front matter（`title`、`date`、`description`、`categories`、`tags`），使用普通 Markdown 编写正文。
3. 在站点根目录运行 `hugo serve`，打开 `http://localhost:1313/blog/` 实时预览并检查排版。
4. 确认无误后执行生产构建验证，再提交部署。
{.steps}

> [!TIP] 进一步了解目录与定制方式
> 完整的目录说明见[目录结构与写作流程](/docs/guide/structure/)；如果想修改站点名称、版权信息、首页内容或页脚链接，请直接查看[定制站点信息](/docs/guide/customize/)。
