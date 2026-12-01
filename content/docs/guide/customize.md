---
title: 定制站点信息与视觉风格
linkTitle: 定制站点
description: 将站名、域名、首页文案、页脚链接与视觉预设替换为自己的配置。
weight: 20
search_keywords: [定制, preset, 预设, 主题色, Logo, 页脚, 首页]
---

## 上线前只需改这四处 {#four-files}

站点已经预置好合理的默认配置，上线前把占位信息换成你自己的内容即可：

| 文件 | 需要替换的内容 |
| --- | --- |
| `hugo.yml` | `title`、`baseURL`、`languages.zh.title`、`params.copyright.authors`、`params.github_repo` |
| `data/home/zh.yaml` | 首屏 `hero` 标题与简介、栏目 `cards` 文案、底部 `cta` 按钮 |
| `data/footer/zh.yaml` | 页脚品牌名 `brand.name`、简介 `tagline` 与三列链接 |
| `content/about/_index.md` | 作者或站点的真实简介、联系方式与社交链接 |

## 六套内置视觉预设 {#presets}

OINK 内置六套独立设计的视觉预设，每套预设都有各自独立的深色配色与中文系统字体编排。你可以在 `hugo.yml` 的 `params.ui.preset` 中更改默认风格，也可以直接点页面顶栏的「外观」菜单或按 {{< kbd "T" >}} 实时体验对比：

| 预设 | 适用气质 | 中文排版特点 | 状态 |
| --- | --- | --- | --- |
| `paper` | 暖白纸感，通用默认 | 通篇无衬线黑体，阅读舒展 | {{< badge text="当前默认" tone="info" >}} |
| `slate` | 冷灰蓝技术文档风 | 通篇无衬线黑体，偏工程感 | {{< badge text="稳定" tone="success" >}} |
| `github` | 类 GitHub README 观感 | 系统字体栈 + 清晰边框表格 | {{< badge text="实验" tone="neutral" >}} |
| `ink` | 暖纸墨韵与朱色点缀 | 楷体标题 + 仿宋/宋体正文 | {{< badge text="实验" tone="neutral" >}} |
| `news` | 报刊印刷版面 | 粗重宋体标题 + 衬线正文 | {{< badge text="实验" tone="neutral" >}} |
| `terminal` | 全等宽终端风 | 紧凑导航，深色为荧光绿屏 | {{< badge text="实验" tone="neutral" >}} |
{.wide}

## 替换 Logo 与强调色 {#logo-and-color}

- **Logo 与 Favicon**：替换 `assets/icons/logo.svg`（顶栏与页脚图标）和 `static/favicon.svg`（浏览器标签页图标）。SVG 请紧贴图形裁切并保留 `viewBox`。
- **全局与分区强调色**：在 `hugo.yml` 的 `params.ui` 下设置 `theme_color`（以及可选的 `theme_color_dark`）可更改全站强调色；也可以像本站 [博客栏目](/blog/) 一样，在分区 `_index.md` 的 `cascade` 中单独设置，让不同栏目一目了然。
- **自定义样式**：额外 CSS 规则写在 `assets/css/project.css` 中，不需要安装 Node 或 Sass。
