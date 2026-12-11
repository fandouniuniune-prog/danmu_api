# 弹幕 API 部署指南（中文 · 国内可用）

本仓库是上游 [huangxd-/danmu_api](https://github.com/huangxd-/danmu_api) 的 fork。代码版权归上游（AGPL-3.0），本文件只补充**我们自己的部署方式、实测结论和踩坑记录**。

- 上游在持续更新，本仓库的 `.github/workflows/sync_fork.yml` 会自动把上游 main 合并进来
- 想改代码请另开分支，别直接改 main，否则同步时容易冲突
- fork 仓库的 Actions 默认是关的，需要在 Actions 页面手动点一次 Enable

## 它到底是什么

一个 JS/Node 写的弹幕 API 服务器，兼容**弹弹play 的接口规范**，给播放器提供三件事：

1. 搜番：`GET /api/v2/search/anime?keyword=剧名`
2. 匹配：`POST /api/v2/match`（播放器传文件名，服务返回对应剧集）
3. 取弹幕：`GET /api/v2/comment/:commentId`

- 默认端口 `9321`，默认 token `87654321`
- token 用默认值时地址里可以不带；改过 token 就必须写成 `/{TOKEN}/api/v2/...`
- 自带管理 UI，浏览器直接打开根地址即可查看配置、日志、接口调试

## 一、选型对照

| 方案 | 花钱 | 国内能不能直连 | 稳定性 | 适合场景 |
| --- | --- | --- | --- | --- |
| 本机 Node | 0 | 局域网可以，外网要穿透 | ★★★★★ | 家里电视 / 盒子 / 手机 |
| Cloudflare Workers | 0 | `*.workers.dev` 不通，要绑域名 | ★★★ | 出门在外、多设备 |
| 腾讯 EdgeOne Makers | 0 | 国内节点，快 | ★★ | 手机流量 |
| Vercel | 0 | 被墙，要绑域名 | ★★★★ | 有海外线路 |
| Netlify | 0 | 可以 | ★★★ | 备用 |
| Docker / VPS | 付费 | 看机房 | ★★★★★ | 长期主力 |

作者在 README 里的原话：**最稳是自己本地 Docker，其次 Vercel / Netlify，Cloudflare 和 EdgeOne 属于“不稳定”那档。**

serverless 平台（Cloudflare / EdgeOne / Vercel / Netlify / HF）有三个共同限制，选之前先认：

- 「收藏定时刷新」不可用，接口直接返回 `501`，只有 Node / Docker 部署才有调度器
- 收藏想持久化必须配 Upstash Redis（`UPSTASH_REDIS_REST_URL` / `UPSTASH_REDIS_REST_TOKEN`），否则 UI 里收藏功能是灰的
- 改环境变量要重新部署才生效；本机 Node 改 `config/.env` 是热加载，不用重启

## 二、方案 A：本机跑（推荐先落地这个）

前提：Node.js 18 以上（本机已是 v22）。

```powershell
git clone https://github.com/fandouniuniune-prog/danmu_api.git
cd danmu_api
npm install
Copy-Item config\.env.example config\.env
node .\danmu_api\server.js
```

或者直接运行仓库根目录的 `start-windows.ps1`，它会自动装依赖、补 `.env`、把局域网地址打印出来：

```powershell
powershell -ExecutionPolicy Bypass -File .\start-windows.ps1
```

启动后访问：

- 本机：`http://127.0.0.1:9321/87654321`
- 局域网：`http://<本机内网IP>:9321/87654321`（脚本会打印）

播放器里就填这个局域网地址。想开机自动跑，用「任务计划程序」加一条「登录时运行」的触发器，命令指向 `start-windows.ps1` 即可。

**要在外面也能用又不想买服务器**：装 Cloudflare Tunnel（`cloudflared`），把 `http://127.0.0.1:9321` 映射到自己域名上，免费、不需要公网 IP。代价是电脑得一直开着。

## 三、方案 B：Cloudflare Workers

一键部署入口（已指向本仓库）：

```
https://deploy.workers.cloudflare.com/?url=https://github.com/fandouniuniune-prog/danmu_api
```

步骤：

1. 打开上面的链接，登录 Cloudflare，授权 GitHub
2. 建好 Worker 后进 Workers → 你的项目 → Settings → Variables，新增 `TOKEN`，**换成你自己的值**
3. 绑自己的域名：Worker → Settings → Domains & Routes → Add custom domain
4. 强烈建议再建一个 Upstash Redis 免费库，把 `UPSTASH_REDIS_REST_URL` 和 `UPSTASH_REDIS_REST_TOKEN` 也加进 Variables，收藏功能才能用

验证：`https://<你的域名>/<TOKEN>/api/v2/search/anime?keyword=子夜归`

已知问题：

- `*.workers.dev` 默认域名在国内基本连不上，**必须绑自己的域名**才有实用价值
- B 站源在 Cloudflare 上大概率被风控，取不到弹幕；其他源一般正常
- 免费版每天 10 万次请求，被外人白嫖会打满，**TOKEN 一定要改**

## 四、方案 C：腾讯云 EdgeOne Makers

一键部署（已指向本仓库）：

```
https://console.cloud.tencent.com/edgeone/pages/new?template=https://github.com/fandouniuniune-prog/danmu_api&project-name=danmu-api&root-directory=.%2F&env=TOKEN
```

- 加速区域选「全球可用区（不含中国大陆）」，否则不绑域名只给 3 小时预览链接
- 同样建议配 Upstash Redis，否则请求可能落到新实例、拿不到缓存，表现为随机 404

## 五、方案 D / E：Vercel / Netlify

Vercel 一键：

```
https://vercel.com/new/clone?repository-url=https://github.com/fandouniuniune-prog/danmu_api&project-name=danmu_api&repository-name=danmu_api
```

- Vercel 在国内被墙，务必绑自定义域名再用
- Netlify 能用，但它对「API 代理 / 弹幕转发」这类用途容忍度低，可能限速甚至封号，别把长期服务押在上面

## 六、方案 F：Hugging Face Spaces

用仓库里的 `Dockerfile` 建一个 Docker Space，把 `README.hf.md` 的内容当作 Space 的 README。免费实例长时间无人访问会休眠，冷启动比较慢。

## 七、方案 G：Docker / 有服务器时

```bash
docker run -d --name danmu-api -p 9321:9321 \
  -e TOKEN=换成你自己的 \
  -v $(pwd)/.cache:/app/.cache \
  logvar/danmu-api:latest
```

- 必须把 `-v` 挂到 `.cache`，否则重启后收藏丢失
- 想跟上游一起更新，可以在本仓库 Actions 里加一条 workflow，把镜像构建后推到 `ghcr.io/fandouniuniune-prog/danmu-api`，再在服务器上拉镜像

## 八、播放器怎么接

- **弹弹play / 通用播放器**：填 `http://<地址>:9321/<TOKEN>`；token 是默认值时可以直接用根地址
- **FongMi / 影视**：自定义弹幕接口填根地址即可，也兼容末尾带 `/danmaku` 的写法
- **FongMi 专用接口**：`GET|POST /api/v2/fongmi/danmaku?name=剧名&episode=1`
- **ArtPlayer 等网页播放器**：加 `?format=json`，或直接请求 `/api/v2/comment?url=<视频链接>&format=json`

## 九、常用环境变量速查

| 变量 | 作用 |
| --- | --- |
| `TOKEN` | 访问令牌，默认 `87654321`，**对外一定要改** |
| `DANMU_API_PORT` | 服务端口，默认 `9321` |
| `UPSTASH_REDIS_REST_URL` / `UPSTASH_REDIS_REST_TOKEN` | serverless 平台上持久化收藏必需 |
| `SOURCE_ORDER` | 弹幕源优先级，如 `bilibili,tencent,iqiyi` |
| `DANMU_OUTPUT_FORMAT` | 默认输出格式：`json` / `xml` / `ass` / `danuni.json` 等 |
| `OTHER_SERVER` | 兜底第三方弹幕服务器 |
| `DANMU_OFFSET` | 弹幕时间偏移，如 `剧名/S01:90` |
| `TITLE_TO_CHINESE` | 外语标题先翻成中文再匹配 |
| `TMDB_API_KEY` | 用 TMDB 做标题翻译 / 匹配时要填 |

完整列表见上游 README 的「环境变量列表」。

## 十、排错

| 现象 | 原因 |
| --- | --- |
| 401 Unauthorized | token 不对，或自定义 token 没加 `/{TOKEN}/` 前缀 |
| EdgeOne 上随机 404 | 请求落到新实例没缓存，配 Upstash Redis |
| 搜得到番但没弹幕 | B 站风控或源被限流，换 `SOURCE_ORDER` 里的其他源 |
| 收藏按钮是灰的 | serverless 平台没配 Upstash Redis |
| 定时刷新返回 501 | 正常现象，serverless 不支持调度器 |

## 十一、公共实例实测（2026-12-11）

想直接用别人部署好的：实测下来现在没有能直接填的，记录一下省得再试。

| 地址 | 结果 |
| --- | --- |
| `https://danmu.autos` | 活着，但一律 401，token 被藏起来了 |
| `https://danmuapi1-eight.vercel.app` | 404，已下掉 |
| `https://api.danmu.icu` | TLS 握手失败，基本废弃 |

公共实例都是别人拿自己的免费额度跑的，被白嫖到爆量就加 token、只在小圈子发。真要用去作者 TG 群（`t.me/logvar_danmu_group`）碰运气，别当长期方案。

## 十二、注意事项

- 上游作者明确写了「请不要在国内媒体平台宣传本项目」，自己用就好
- 对外提供地址前一定要改 `TOKEN`，否则任何人都能白嫖你的额度
- 项目抓的是各平台公开弹幕，版权归原平台所有，仅建议个人学习使用
