# 真实地址生成器（macOS 原生客户端）

[English](README.md) · 简体中文

面向 [daimon3332/address](https://github.com/daimon3332/address) 的 macOS 原生桌面客户端：把开源的“真实地址生成器”网页装进独立窗口，补上公开实例缺失的 IP 区域解析，并且**本地不保存任何地址数据**。

![应用图标](assets/AppIcon.png)

`macOS 11+` · `Swift 5` · `MIT`

![应用内 Google 地图](assets/screenshots/app-map.jpg)

*Google 地图在窗口内渲染，不会被丢到浏览器。*

## 为什么做这个

上游项目是浏览器优先的 Web 应用。想要一个“像 App 而不是标签页”的桌面工具，就需要一层原生外壳。这个仓库就是那层外壳，外加公开实例缺少的几个补丁：

- **独立窗口，不再乱跳浏览器。** Google 地图 iframe 留在应用内，只有你主动点的外链才交给系统浏览器。
- **本地零数据。** 每次生成都实时请求后端，不下载、不导入、不落地地址库。
- **IP 区域生成真的可用。** 上游依赖服务端 GeoIP，很多公开实例没配；本客户端在客户端解析 IP，并把请求改写成“州/城市”查询，带三级降级。
- **可预期的配置。** 一个 JSON，优先级明确，支持环境变量覆盖。

## 功能

- 27 个国家和地区（含中国大陆、香港、台湾、日本、美国、欧洲等）。
- 街道、邮编、州/省、完整地址、标准邮寄地址、单行地址等多种格式。
- 每个字段独立复制，收藏地址、地址数量监控，上游 UI 的能力全部保留。
- 后端生成的人设/银行卡测试资料（仅供表单测试）。
- 应用内嵌 Google 地图，同时保留“在 Google 地图中打开”外链。
- 快捷键：`⌘R` 重新加载、`⌘⌥R` 强制刷新、`⌘+ / ⌘- / ⌘0` 缩放。
- 后端不可达时自动重试并显示可读的错误页。

## 环境要求

- macOS 11 Big Sur 及以上（Intel / Apple Silicon 均可）。
- 能访问所配置的后端。
- 自行构建需要 Xcode Command Line Tools（`xcode-select --install`）。

## 安装

### 直接下载

到 [Releases](../../releases) 下载最新的 `真实地址生成器.app.zip`，解压后拖进 `/Applications`。应用为 ad-hoc 签名，首次启动请右键 → **打开**。

### 从源码构建

```bash
git clone https://github.com/Forest0622/real-address-generator.git
cd real-address-generator
cp config.example.json config.json   # 可选：本地覆盖
make build                           # 产出 dist/真实地址生成器.app
make run
```

`make alias` 还会刷新 `~/Personal/DevHub/开发工具` 里的 Finder 替身（如果你有个人工具箱目录）。

## 配置

应用按以下顺序读取第一个可读文件：

1. 环境变量 `RAG_CONFIG`（绝对路径）
2. `.app` 同级的 `config.json`
3. `Contents/Resources` 内置的 `config.json`

```json
{
  "baseURL": "https://address.333186.xyz",
  "startPath": "/zh-CN/",
  "hideIPRegion": false,
  "ipRegionFallback": true
}
```

| 字段 | 类型 | 默认 | 说明 |
| --- | --- | --- | --- |
| `baseURL` | string | 公开演示实例 | 后端地址，如自建写 `http://127.0.0.1:8787` |
| `startPath` | string | `/zh-CN/` | 起始路径与界面语言（`/en/`、`/ja/` 等） |
| `hideIPRegion` | bool | `false` | 是否隐藏内置 IP 区域面板 |
| `ipRegionFallback` | bool | `true` | 是否启用客户端 IP 解析 |

当 `baseURL` 指向 `127.0.0.1`/`localhost` 时，应用会自动启动 `deploy/` 下的 Docker 栈。

细节见 [docs/CONFIGURATION.md](docs/CONFIGURATION.md)。

## IP 区域生成原理

上游的 `mode=ip-region` 依赖服务端 GeoIP，公开实例通常返回 `IP_REGION_NO_RESULT`。本客户端在文档开始注入脚本：

1. 通过 `https://ipwho.is/<ip>` 解析国家/州/城市；
2. 国家与当前页面不一致时，先跳到对应国家页面再续跑；
3. 把生成请求改写成 `region` + `city` 过滤，失败依次降级到 `region`、`country`；
4. 把响应补回 `mode=ip-region`，让上游 UI 正常渲染。

完整时序见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)。

## 目录结构

```
real-address-generator/
├── src/main.swift              # 原生外壳：窗口、导航策略、IP 回退
├── resources/Info.plist        # 应用元信息
├── assets/AppIcon.icns|png     # 应用图标
├── scripts/build.sh            # 编译并组装 .app
├── scripts/install-devhub.sh   # 可选：刷新 Finder 替身
├── deploy/docker-compose.yml   # 可选：自建后端
├── docs/                       # 架构、构建、配置、排障
├── config.example.json
└── Makefile
```

## 文档

- [构建与打包](docs/BUILDING.md)
- [配置说明](docs/CONFIGURATION.md)
- [架构与请求流程](docs/ARCHITECTURE.md)
- [常见问题](docs/TROUBLESHOOTING.md)
- [更新日志](CHANGELOG.md)

## 自建后端

```bash
cd deploy
docker compose up -d          # API :8787 + Postgres + worker
```

然后把 `baseURL` 指向 `http://127.0.0.1:8787`。数据导入由上游镜像负责，国家同步策略见上游 README。

## 免责声明

地址来自 OpenStreetMap、Overture Maps 等公开数据源，是真实存在的地址，仅用于软件测试、表单校验和界面演示。不要用于身份欺诈、寄送、收货或任何可能打扰当地住户的用途。人设与银行卡信息由后端合成，不是真实数据。

## 许可证

[MIT](LICENSE)。上游项目：[daimon3332/address](https://github.com/daimon3332/address)，MIT。
