# Cloudflare 部署记录（Pages 路线）

本仓库已实际部署成功，以下为可复现步骤与结论。

## 结论：Worker 不行，Pages 可以

2026-12-11 实测，本账号的 `*.workers.dev` 子域下**所有** Worker 都返回 `HTTP 500 / error code: 1101`，包括一个只有 4 行、直接 `return new Response('ok')` 的 hello worker。同一套代码 `wrangler dev` 本地跑完全正常，Observability 已禁用故无堆栈，仪表盘调用数、CPU、错误曲线全是 0，说明请求根本没进业务代码。

这是 Cloudflare 平台侧问题（社区从 2026-11 起有多起同类反馈：workers.dev 全挂、自定义域正常），不是本项目代码问题。

同一账号的 Pages（`*.pages.dev`）访问正常，因此改用 **Cloudflare Pages + Pages Functions** 部署，功能完全等价。

## 线上地址

- 主地址：https://danmu-api-5lq.pages.dev
- 默认 TOKEN：`87654321`，带前缀写法：`https://danmu-api-5lq.pages.dev/87654321/api/v2/search/anime?keyword=关键词`
- 不带前缀也能访问（公开模式），不想公开就在环境变量里改 `TOKEN`

## 目录结构

```
cf-pages/
├── wrangler.toml              # Pages 项目配置（nodejs_compat）
├── public/                    # 静态资源目录，留空即可
└── functions/
    └── [[path]].js            # 捕获全部路径，转交给 danmu_api/worker.js
```

`functions/[[path]].js` 只是把 Pages 的 `onRequest` 适配成 Worker 的 `fetch(request, env, ctx)`，业务代码一行没改，所以上游更新时只需合并 `danmu_api/` 目录。

## 部署步骤

```powershell
# 1. 装依赖（首次）
npm install

# 2. 登录（会打印 OAuth 链接，浏览器点 Authorize）
npx wrangler@latest login --browser=false

# 3. 首次创建 Pages 项目（只需一次）
npx wrangler@latest pages project create danmu-api --production-branch main

# 4. 部署
cd cf-pages
npx wrangler@latest pages deploy
```

部署后会返回 `https://<hash>.danmu-api-5lq.pages.dev`，生产地址固定为 `https://danmu-api-5lq.pages.dev`。

## 环境变量

在 Cloudflare 控制台 → Workers 和 Pages → danmu-api → 设置 → 变量与机密 里加，常用项：

| 变量 | 作用 |
| --- | --- |
| `TOKEN` | 接口访问前缀，默认 `87654321`，建议改掉 |
| `SOURCE_ORDER` | 弹幕源顺序，如 `bilibili,tencent,youku` |
| `UPSTASH_REDIS_REST_URL` / `UPSTASH_REDIS_REST_TOKEN` | 想让收藏、定时任务持久化才需要 |

改完变量需要在 Pages 里重新部署一次才生效。

## 已知限制

- Serverless 平台不启内置调度器，`/api/v2/favorite/schedule` 返回 501，属预期。
- 收藏等持久化数据需要 Upstash Redis，否则重启即丢。
- 上游 README 自己写了「cloudflare 貌似被哔风控了」「cloudflare/edgeone 不稳定」，实际取流时若有部分源失败，优先怀疑此点。
- 想恢复正常 workers.dev 域名，等 Cloudflare 修复平台问题后，把 `wrangler.toml` 的 Worker 重新 `npx wrangler deploy` 即可，两套可共存。
