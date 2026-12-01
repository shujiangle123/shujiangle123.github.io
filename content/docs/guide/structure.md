---
title: 目录结构与日常写作
linkTitle: 目录与写作
description: 了解 d:\blog 的目录分工、文章 front matter 字段与本地预览命令。
weight: 10
search_keywords: [目录结构, filetree, front matter, hugo serve, 写作流程]
---

## 仓库目录结构 {#directory-layout}

OINK 主题本身通过 `go.mod` 作为 Hugo Module 引入，不进入站点源码树；你需要维护的只有配置、数据与内容文件：

```filetree {title="blog/"}
- blog/
  - hugo.yml                        # 站点唯一配置文件：站名、baseURL、菜单、Goldmark 与 UI 开关
  - go.mod                          # 固定 github.com/pgsty/oink@v1.8.0
  - go.sum                          # 模块校验和，与 go.mod 一同提交
  - .gitignore                      # 忽略 public/、resources/ 与 Hugo 缓存
  - data/
    - home/zh.yaml                  # 首页数据驱动分区（Hero、卡片、CTA）
    - footer/zh.yaml                # 页脚品牌说明与三列链接
  - assets/
    - icons/logo.svg                # 顶部导航栏与页脚 Logo
    - css/project.css               # 可选（按需创建）：站点自定义纯 CSS 覆盖
  - static/
    - favicon.svg                   # 浏览器标签页图标
  - content/
    - _index.md                     # 首页元数据
    - blog/                         # 博客栏目（type: blog，按日期倒序）
    - docs/                         # 知识库栏目（type: docs，按 weight 排序）
    - series/                       # 连载系列介绍页
    - about/                        # 关于页
```

## 常用页面参数 {#frontmatter-fields}

每篇 Markdown 文章顶部用 YAML front matter 声明元数据。文档页按 `weight`（建议取 10 的倍数）排序，博客页按 `date` 倒序排列：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `title` | 字符串（必填） | 页面主标题与浏览器标签页标题 |
| `linkTitle` | 字符串（可选） | 侧栏、面包屑与翻页器中显示的简短名称 |
| `description` | 字符串（建议） | 标题下方导语、卡片摘要与搜索结果摘录 |
| `date` | 日期（博客必填） | 文章发布日期，格式 `YYYY-MM-DD` |
| `weight` | 整数（文档建议） | 同级目录中的排序权重，数值越小越靠前 |
| `categories` | 字符串列表 | 所属分类，例如 `[随笔]` |
| `tags` | 字符串列表 | 主题标签，例如 `[Hugo, OINK]` |
| `series` | 字符串列表 | 所属连载系列，两篇及以上自动显示系列导航栏 |
| `search_keywords` | 字符串列表 | 补充同义词或英文原词，提升本地搜索命中率 |
{.fields meta="type"}

## 本地预览与生产验证 {#local-preview}

1. 在站点目录启动本地开发服务器，保存 Markdown 后浏览器会自动热刷新：

   ```bash {title="本地预览"}
   hugo serve
   ```

2. 发布前按生产模式完整构建一次，并检查输出中是否存在意外告警：

   ```bash {title="生产构建验证"}
   hugo --cleanDestinationDir --gc --minify --environment production --printPathWarnings
   ```
{.steps}

> [!NOTE] 标题锚点习惯
> 建议给每个二级、三级标题加上显式 `{#english-id}` 锚点，生成的 URL 片段简洁稳定，未来调整中文措辞也不会破坏外部引用链接。
