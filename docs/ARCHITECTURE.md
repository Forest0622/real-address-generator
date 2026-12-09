# 真实地址生成器 开发文档

> 版本：2026-12-09（v1.5.2）
> 代码根：仓库根目录 `real-address-generator/`
> App：`真实地址生成器.app`，bundle id `com.xiaoyi.realaddressgenerator`，版本 `1.5.2`（build 9）
> 运行平台：macOS 11 及以上；发布包为 arm64，构建机为 macOS（Apple Silicon）
> 文档依据：按 v1.5.2 仓库代码重写。旧版 `docs/USAGE.zh-CN.md` 中「本地 Docker 自动导入数据」的描述已废弃，不再作为实现依据。

## 目录

1. 系统构成
2. 启动与状态机
3. 窗口与导航策略
4. IP 区域生成
5. 配置项
6. 构建与打包
7. 已知限制
8. 本轮变更

---

## 1. 系统构成

### 1.1 交付形态

| 层 | 文件 | 作用 |
| --- | --- | --- |
| 原生窗口壳 | `src/main.swift` | `NSWindow` + `WKWebView`，承载上游网页界面 |
| 网页界面 | 远程 `https://address.333186.xyz/zh-CN/` | 国家切换、地址生成、收藏、监控、地图 |
| 可选后端 | `deploy/docker-compose.yml` | 自建 API + Postgres + worker，端口 `8787` |

### 1.2 组件构成

| 组件 | 位置 | 职责 |
| --- | --- | --- |
| `AppDelegate` | `src/main.swift` | 窗口、菜单、配置加载、启动与错误重试 |
| `WKWebView` | `src/main.swift` | 加载上游界面，独立 `WKWebsiteDataStore` |
| `WKNavigationDelegate` | `src/main.swift` | 判定 iframe、外链与站内导航的去向 |
| `WKUIDelegate` | `src/main.swift` | 处理 `window.open` 与 `target=_blank` |
| IP 回退脚本 | `src/main.swift` 内原始字符串 | 拦截 IP 生成、改写请求与响应 |
| `IPDebugLogger` | `src/main.swift` | `RAG_DEBUG=1` 时写 `/tmp/ipregion-debug.log` |

### 1.3 当前实现状态

| 能力 | 状态 | 证据 |
| --- | --- | --- |
| 原生独立窗口 | 已实现并实机验证 | 窗口 1180×800；Retina 截图 2360×1664 |
| iframe 内嵌地图 | 已实现并实机验证 | 应用内 iframe URL `google.com/maps/embed?...34.038574,-118.26279` |
| 同国 IP 生成 | 已实现并实机验证 | `142.249.39.130` → 洛杉矶市内地址，邮编 `90015` |
| 跨国 IP 生成 | 已实现并实机验证 | `210.140.0.1` → 东京都豊島区地址，〒170-0013 |
| 字段级复制 | 已实现并实机验证 | `pbpaste` 回读到街道、邮编、完整地址内容 |
| 收藏与监控 | 已实现并实机验证 | 收藏页 1 条；监控页显示 27 国、12,689,930 条 |
| CI 构建 | 已实现并验证 | run `48249463276`，`macos-latest`，35 秒，结论 success |
| Intel Mac 构建 | **未验证** | 构建机与发布包均为 arm64 |
| macOS 11 实机 | **未验证** | 仅在当前 macOS 版本上运行过 |
| Windows 版本 | **不存在** | 无代码、无产物、无截图 |

## 2. 启动与状态机

### 2.1 启动流程

1. `applicationDidFinishLaunching` 调用 `loadConfig()`。
2. 按优先级解析配置：`RAG_CONFIG` 环境变量 → 应用同级 `config.json` → `Contents/Resources/config.json`。
3. 构建菜单：重新加载、强制刷新、缩放、在浏览器中打开当前页、编辑菜单。
4. 构建窗口：加载遮罩与进度指示，失败时显示错误页与重试按钮。
5. `baseURL` 为 `127.0.0.1` / `localhost` 时，执行 `deploy/docker-compose.yml` 并等待 `/api/v1/ready`。
6. 注入可选的 CSS（`hideIPRegion`）与 IP 回退脚本（`ipRegionFallback`）。
7. 加载 `baseURL + startPath`。

### 2.2 配置解析

| 优先级 | 来源 | 用途 |
| --- | --- | --- |
| 1 | `RAG_CONFIG` 环境变量 | 指定任意绝对路径的配置文件 |
| 2 | 应用同级 `config.json` | 分发后按机器覆盖，无需重签名 |
| 3 | 包内 `Resources/config.json` | 构建时写入的默认配置 |

### 2.3 错误与重试

| 场景 | 行为 |
| --- | --- |
| 首次加载失败 | 自动重试 2 次，仍失败则显示错误页 |
| 页面白屏 | 菜单「强制刷新」（`⌘⌥R`）绕过缓存重新拉取 |
| WebContent 进程崩溃 | 重建 `WKWebView` 并重新加载 |

## 3. 窗口与导航策略

| 导航类型 | 判定 | 去向 |
| --- | --- | --- |
| iframe 刷新 | `targetFrame` 存在且非主框架 | 窗口内放行 |
| 用户点击外部链接 | `navigationType == .linkActivated` 且 host 非本站 | `NSWorkspace.open` 打开系统浏览器 |
| 站内导航 | 主框架且 host 为本站 | 窗口内加载 |
| `window.open` 同源 | `createWebViewWith` 判定同源 | 当前窗口加载 |
| `window.open` 异源 | 非同源 | 系统浏览器 |
| API 文档路由 | path 为 `/api`、`/zh-CN/api`、`/en/api` | 拒绝加载 |

顶栏由 `chromePolishScript` 在 `documentEnd` 注入整理：移除「API文档」入口，把 `.github-link` 指向 `https://github.com/Forest0622/real-address-generator`，`MutationObserver` 在页面重渲染后重新执行。

关键点：iframe 不是导航。把所有非本站 URL 一律交给系统浏览器，会让每次地图刷新都弹出 Chrome，并在浏览器中显示 `The Google Maps Embed API must be used in an iframe.`。

## 4. IP 区域生成

### 4.1 注入时机

`ipRegionFallback` 为 `true` 时，脚本以 `WKUserScript` 注入，注入点为 `atDocumentStart`，仅主框架执行。`RAG_DEBUG=1` 时额外注册 `ipDebug` 消息处理器，写 `/tmp/ipregion-debug.log`。IP 面板的「重新识别」按钮与页面重渲染后的贴回逻辑也在同一脚本内实现。

### 4.2 流程

| 步骤 | 实现 |
| --- | --- |
| 实时刷新 | 在 `.ip-region-controls` 首位插入「重新识别」按钮；点击后 `fetchJson("https://api.ipify.org?format=json", 6000)` 取当前 IP，回填标题与输入框，再用 `ipwho.is/<ip>` 后台补地理；`MutationObserver` 在页面重渲染后重新贴回 |
| 点击拦截 | `document` 捕获阶段匹配「按IP区域生成」，`preventDefault` + `stopPropagation`，读取输入框 IP |
| 归属解析 | `fetch("https://ipwho.is/<ip>")`，取 `country_code`、`region`、`city` |
| 同国 | 写入 `__IP_REGION_GEO`，用 `__ipRegionBypass` 标志重新派发点击 |
| 跨国 | `sessionStorage` 写入 `__ipRegionPending`，`location.assign("?country=xx")` |
| 续跑 | 页面载入后先回填 IP，再轮询按钮是否可用，最后派发点击 |
| 请求改写 | 包装 `window.fetch`，命中 `mode=ip-region` 时删 `mode` / `ip`，写入 `country`、`region`、`city` |
| 响应补字段 | 将 `data.mode` 改回 `ip-region`，补 `ipMatchLevel` 与 `ipRegion`，用原始状态码与响应头构造 `Response` |

### 4.3 降级顺序

| 尝试 | 查询条件 | 说明 |
| --- | --- | --- |
| 1 | `region + city` | 城市级数据完整时命中 |
| 2 | `region` | 城市无数据时退回州/都道府县级 |
| 3 | `country` | 州与城市均无数据时全境随机 |

### 4.4 实测证据

| 测试 | 输入 | 结果 |
| --- | --- | --- |
| 同国 | `142.249.39.130`（US / California / Los Angeles） | 洛杉矶市内地址，邮编 `90015`，页面出现「地址匹配 城市地址池」 |
| 实时刷新 | 点击「重新识别」，出口 IP 由 `142.249.36.215` 变为 `103.151.173.219` | `ip-fast` 约 1 秒回填，`geo-store` 约 1 秒后返回 `JP / Tokyo`；随后「按IP区域生成」返回东京地址 |
| 跨国 | `210.140.0.1`（JP / Tokyo） | 页面自动切到日本，`region=Tokyo&city=Tokyo` 无结果后降级 `region=Tokyo`，返回东京都豊島区地址 |

### 4.5 失败处理

| 失败点 | 行为 |
| --- | --- |
| IP 格式错误 | `ipwho.is` 返回 `success:false`，脚本回落到站点原始处理，界面显示「IP区域查询失败」 |
| 地理接口不可达 | 先回填 IP，地理字段留空；`geoFor` 在下一次生成时再查，不阻塞其他功能 |
| `ipify` 超时（6 秒） | 回落到 `ipwho.is/` 自查询（超时 12 秒） |
| 续跑超时（约 12 秒） | 清理 `sessionStorage` 中的待处理项，保持当前页面可用 |

### 4.6 控件布局

注入 `rag-layout-style`，把 `.ip-region-controls` 覆盖为单行 flex：输入框 `flex:1` 自适应，`重新识别` 与 `使用当前IP` 各 148px，`按IP区域生成` 176px；四项统一 40px 高、10px 间距，窄窗口下输入框最小 180px。

## 5. 配置项

| 字段 | 类型 | 默认 | 说明 |
| --- | --- | --- | --- |
| `baseURL` | string | `https://address.333186.xyz` | 后端地址；本机地址会触发 Docker 启动 |
| `startPath` | string | `/zh-CN/` | 起始路径与界面语言 |
| `hideIPRegion` | bool | `false` | 隐藏上游 IP 面板 |
| `ipRegionFallback` | bool | `true` | 启用客户端 IP 回退 |

| 环境变量 | 作用 |
| --- | --- |
| `RAG_CONFIG` | 指定配置文件绝对路径 |
| `RAG_DEBUG` | `1` 时写 IP 调试日志 |
| `RAG_DEPLOY_DIR` | 覆盖 `docker-compose.yml` 所在目录 |

## 6. 构建与打包

| 步骤 | 命令 | 产物 |
| --- | --- | --- |
| 编译与组装 | `make build` | `dist/真实地址生成器.app` |
| 启动 | `make run` | 运行构建产物 |
| 刷新替身 | `make alias` | `~/Personal/DevHub/开发工具/真实地址生成器.app` |
| 清理 | `make clean` | 删除 `build/` 与 `dist/` |

Bundle 结构：

```text
真实地址生成器.app/Contents/
├── Info.plist
├── MacOS/RealAddressGenerator
└── Resources/
    ├── AppIcon.icns
    └── config.json
```

## 7. 已知限制

- **平台限制**：只支持 macOS 11 及以上；发布包 arm64，Intel Mac 需源码构建。
- **签名限制**：ad-hoc 签名，未公证，首次启动被 Gatekeeper 拦截。
- **覆盖限制**：中国大陆数据依赖服务端另行同步与高德 Key，公开实例可能为空。
- **网络限制**：Google 域名在中国大陆网络下可能不可达，地图空白。
- **版本源**：版本号只存在于 `resources/Info.plist`，没有独立的 `VERSION` 文件。
- **未实测**：Intel 构建、macOS 11 实机、Windows 版本均未验证或不存在。

## 8. 本轮变更

- 2026-12-09（v1.4.0）：重写本文档，补齐启动流程、导航判定、IP 回退步骤、实测证据与限制清单；同步重写 README、CHANGELOG、Release 正文与其余 `docs/` 文档。
- 2026-12-09（v1.5.0）：新增 IP 实时刷新链路（`api.ipify.org` → `ipwho.is/<ip>`）、按钮重贴回与「使用当前IP」拦截；补充实测证据与超时降级说明。
- 2026-12-09（v1.5.1）：IP 控件改为单行 flex，统一按钮宽度与高度，移除第二行空白；`重新识别` 复用「使用当前IP」按钮样式。
- 2026-12-09（v1.5.2）：移除顶栏「API文档」入口并拦截 `/api/` 文档路由；GitHub 图标改为个人仓库地址。
