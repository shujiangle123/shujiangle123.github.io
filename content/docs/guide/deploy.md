---
title: 构建检查与部署上线
linkTitle: 部署上线
description: 本地生产构建验证命令，以及部署到 GitHub Pages、Cloudflare Pages 或自有服务器的参考配置。
weight: 30
search_keywords: [部署, deploy, GitHub Pages, Cloudflare Pages, Nginx, CI]
---

## 上线前的本地生产检查 {#local-check}

在推送到托管平台之前，先用与 CI 相同的生产命令跑一遍构建，确保没有任何模块覆盖或路径冲突告警：

```bash {title="生产构建检查"}
hugo mod graph
hugo --cleanDestinationDir --gc --minify --environment production --printPathWarnings
```

> [!IMPORTANT] 确认 `baseURL` 一致
> 生产环境的绝对链接、RSS Feed、站点地图与离线搜索索引路径都依赖 `hugo.yml` 中的 `baseURL`。部署在域名根路径时写成 `https://your-domain.com/`；部署在 GitHub Pages 仓库子路径时写成 `https://your-name.github.io/repo-name/`。

## 常见托管平台配置 {#platforms}

OINK 站点是纯静态产物（默认输出在 `public/`），构建阶段只需 Go 与 Hugo，不需要安装 Node.js 或任何 npm 依赖：

```yaml {tab="GitHub Pages" group="deploy" value="gh-pages"}
# .github/workflows/github-pages.yaml（本站已内置）
name: Deploy to GitHub Pages
on:
  push:
    branches: [main]
  workflow_dispatch:
permissions:
  contents: read
  pages: write
  id-token: write
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
        with:
          fetch-depth: 0
      - uses: actions/setup-go@v7
        with:
          go-version: stable
          cache-dependency-path: go.sum
      - id: pages
        uses: actions/configure-pages@v6
      - uses: peaceiris/actions-hugo@v3
        with:
          hugo-version: latest
      - run: go mod download github.com/pgsty/oink
      - run: |
          hugo --cleanDestinationDir --gc --minify --environment production \
            --printPathWarnings \
            --baseURL "${{ steps.pages.outputs.base_url }}/"
      - uses: actions/upload-pages-artifact@v5
        with:
          path: public
  deploy:
    needs: build
    environment:
      name: github-pages
      url: ${{ steps.deployment.outputs.page_url }}
    runs-on: ubuntu-latest
    steps:
      - id: deployment
        uses: actions/deploy-pages@v5
```
```text {tab="Cloudflare Pages" value="cf-pages"}
构建命令（Build command）：
  hugo --cleanDestinationDir --gc --minify --environment production

输出目录（Build output directory）：
  public

环境变量（Environment variables）：
  HUGO_VERSION = 0.171.0
  GO_VERSION   = 1.27.4
```
```nginx {tab="自有 Nginx" value="nginx"}
server {
    listen 443 ssl http2;
    server_name blog.example.com;
    root /var/www/blog/public;
    index index.html;

    # 生产构建对 CSS/JS 与搜索索引带有内容指纹，可放心长缓存
    location ~* \.[a-f0-9]{16,}\.(css|js|json|woff2)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
    }
}
```

## 升级 OINK 主题版本 {#upgrade}

当 OINK 发布新版本标签时，固定新标签并重新跑一遍生产构建与本地预览即可：

```bash {title="升级 OINK 标签"}
hugo mod get github.com/pgsty/oink@vX.Y.Z
hugo mod tidy
hugo --cleanDestinationDir --gc --minify --environment production --printPathWarnings
```
