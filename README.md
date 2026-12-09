# 真实地址生成器

[English README](README.en.md)

**macOS 原生桌面客户端** — 把开源地址生成器 `daimon3332/address` 装进独立窗口，实时从云端拉取 27 个国家与地区的真实地址，支持字段级复制、收藏与按 IP 归属定位到城市；地址数据不落本地。

[![Release](https://img.shields.io/github/v/release/Forest0622/real-address-generator?style=flat-square&color=0969da)](https://github.com/Forest0622/real-address-generator/releases)
![Platform](https://img.shields.io/badge/platform-macOS%2011%2B-555555?style=flat-square)
![Runtime](https://img.shields.io/badge/runtime-Swift%205-339933?style=flat-square)
![Dependencies](https://img.shields.io/badge/dependencies-0-2ea44f?style=flat-square)
[![Build](https://img.shields.io/github/actions/workflow/status/Forest0622/real-address-generator/build.yml?style=flat-square&label=build)](https://github.com/Forest0622/real-address-generator/actions/workflows/build.yml)
[![License](https://img.shields.io/badge/license-MIT-blue?style=flat-square)](LICENSE)

[核心特性](#核心特性) · [安装与快速开始](#安装与快速开始) · [IP 区域生成机制](#ip-区域生成机制) · [限制与安全](#限制与安全) · [常见问题](#常见问题)

---

![IP 区域预选与地址区](docs/preview-github.png)

IP 区域预选与地址区（v1.5.1 实机截图；公网 IP 为测试出口地址，会随网络变化）

## 核心特性

| 模块 | 实现与结果 |
| --- | --- |
| **独立窗口** | `NSWindow` + `WKWebView`，默认 1180×800，最小 900×600；界面不跳转外部浏览器 |
| **云端实时取址** | 27 个国家与地区；每次生成请求 `https://address.333186.xyz`，仓库与本地均不含地址数据集 |
| **IP 区域定位** | 经 `https://ipwho.is` 解析 IP 归属，把生成请求改写为 `region` / `city` 过滤；城市 → 州 → 国家三级降级，跨国自动切换页面后续跑 |
| **IP 实时刷新** | IP 面板内置「重新识别」按钮，点击后请求 `https://api.ipify.org` 取当前出口 IP，再按 IP 反查地理；页面重渲染后由 `MutationObserver` 自动贴回按钮与最新 IP |
| **地图内嵌** | Google Maps Embed iframe 在窗口内渲染；仅「位置预览」「地址搜索」「在 Google 地图中打开」交给系统浏览器 |
| **字段级操作** | 街道、城市、州、邮编、完整地址、邮寄地址、单行地址各自可复制；支持收藏与地址数量监控 |
| **可复现构建** | `swiftc` 单文件编译，零第三方 Swift 依赖；GitHub Actions `macos-latest` 构建通过，2026-12-09 六次运行 17~35 秒 |

## 安装与快速开始

### 方式一：下载 macOS 应用（推荐）

1. 前往 [Releases](https://github.com/Forest0622/real-address-generator/releases) 下载 `RealAddressGenerator-1.5.2-macos.zip`。
2. 解压后把 `真实地址生成器.app` 拖入 `/Applications`。
3. 双击运行；若被系统拦下，见下方提示。

> [!NOTE]
> **首次打开提示**：应用未做 Apple 公证，首次打开请使用「右键 → 打开」。若提示「已损坏」，执行
> ```bash
> xattr -dr com.apple.quarantine /Applications/真实地址生成器.app
> ```
> 发布包为 arm64；Intel Mac 需按方式二自行构建。

### 方式二：从源码运行

```bash
git clone https://github.com/Forest0622/real-address-generator.git
cd real-address-generator
cp config.example.json config.json
make run
```

> [!NOTE]
> 需要 Xcode Command Line Tools：`xcode-select --install`。`make run` 会先编译再启动 `dist/真实地址生成器.app`。

### 自行打包

```bash
make build
```

构建产物位于 `dist/真实地址生成器.app`，版本号读取自 `resources/Info.plist` 的 `CFBundleShortVersionString`。打包为可分发的 zip：

```bash
cd dist
ditto -c -k --sequesterRsrc --keepParent "真实地址生成器.app" "RealAddressGenerator-1.5.2-macos.zip"
```

## IP 区域生成机制

上游的 `mode=ip-region` 依赖服务端 GeoIP。公开实例没有配置地理库，该请求必然返回 `IP_REGION_NO_RESULT`，界面表现为「IP区域查询失败」。客户端在 `documentStart` 注入脚本，绕开服务端依赖：

| 步骤 | 实现 |
| --- | --- |
| **实时刷新** | `重新识别` 按钮插入 `.ip-region-controls` 首位；点击后先用 `api.ipify.org` 取当前 IP 回填显示与输入框，再后台请求 `ipwho.is/<ip>` 写入 `__IP_REGION_GEO` |
| **点击拦截** | 在 `document` 捕获阶段拦截「按IP区域生成」，`preventDefault` 后读取输入框 IP；仅在需要时用 `__ipRegionBypass` 标志重新派发点击，避免递归 |
| **归属解析** | 请求 `https://ipwho.is/<ip>`，取 `country_code`、`region`、`city` |
| **同国生成** | 写入 `__IP_REGION_GEO` 后重新派发点击，由站点发起正常生成请求 |
| **跨国续跑** | `sessionStorage` 暂存待处理 IP，跳转 `?country=xx`；页面载入后先回填 IP，再轮询等待按钮可用，最后派发点击 |
| **请求改写** | 包装 `window.fetch`，命中 `mode=ip-region` 时删除 `mode` / `ip`，写入 `country`、`region`、`city` |
| **响应补字段** | 把返回 JSON 的 `data.mode` 改回 `ip-region`，补 `ipMatchLevel` 与 `ipRegion`，用原始状态码与响应头构造新的 `Response` |

降级顺序与实测结果：

| 尝试 | 查询条件 | 实测结果 |
| --- | --- | --- |
| 1 | `region + city` | 日本 `region=Tokyo&city=Tokyo` 无结果，自动进入下一级 |
| 2 | `region` | `region=Tokyo` 返回东京都豊島区地址（〒170-0013） |
| 3 | `country` | 城市与州均无数据时全境随机 |

同一国家内的实测：`142.249.39.130`（美国加州）生成洛杉矶市内地址，邮编 `90015`，页面出现「地址匹配 城市地址池」标记。

## 限制与安全

> [!WARNING]
> **地址是真实住户地址**：数据来自 OpenStreetMap、Overture Maps 等公开数据源。仅可用于软件测试、表单校验与界面演示；不得用于收货、注册、身份验证、寄送或任何会打扰住户的用途。

- **平台限制**：仅支持 macOS 11 及以上；发布包为 arm64（`file` 显示 Mach-O thin arm64），Intel Mac 需从源码构建；没有 Windows 版本，因此没有 Windows 截图。
- **签名限制**：ad-hoc 签名，未公证。首次启动会被 Gatekeeper 拦截，需右键打开或执行 `xattr -dr com.apple.quarantine`。
- **后端依赖**：默认指向公开实例 `https://address.333186.xyz`，由上游作者维护，无可用性承诺；中国大陆地址需服务端单独同步并配置高德 Key，公开实例可能为空。
- **网络限制**：Google 域名在中国大陆网络下可能不可达，地图区域会空白；地址文本、坐标与三处地图外链仍可用。
- **IP 精度**：归属解析依赖第三方 `ipwho.is`，精度到城市级；解析失败时回落到站点原始行为并显示其错误提示。
- **隐私边界**：IP 会发送给 `ipwho.is`；应用不写入地址数据集，仅保留 `WKWebView` 的常规缓存。

## 目录结构

```text
real-address-generator/
├── src/main.swift              # 原生外壳：窗口、导航策略、IP 回退脚本
├── resources/Info.plist        # 应用元信息与版本号
├── assets/                     # 应用图标（.icns 与 1024px PNG）
├── scripts/build.sh            # 编译并组装 .app
├── scripts/install-devhub.sh   # 刷新个人工具箱里的 Finder 替身
├── deploy/docker-compose.yml   # 可选：自建后端（API + Postgres + worker）
├── docs/                       # 开发文档、构建、配置、验收、使用说明
├── config.example.json         # 配置模板
├── Makefile                    # build / run / alias / clean
└── .github/workflows/build.yml # macOS 构建工作流
```

## 常见问题

<details>
<summary><strong>展开查看常见问题排查</strong></summary>

**1. 窗口空白或停在「正在加载界面…」？**

先确认后端可达：在浏览器打开 `https://address.333186.xyz/zh-CN/`。若浏览器正常，使用 `⌘⌥R` 强制刷新绕过缓存；仍失败时用菜单「文件 → 在浏览器中打开当前页面」核对是应用还是后端的问题。

**2. 地图区域空白？**

Google 域名在当前网络不可达。地址、坐标与「在 Google 地图中打开」链接不受影响，属于网络问题而非应用故障。

**3. 「IP区域查询失败」？**

确认 `ipRegionFallback` 为 `true`，且能访问 `https://ipwho.is`。IP 格式错误会直接导致解析失败；跨国生成需要等待页面切换完成，通常 2~4 秒。

**4. 某个国家生成不出地址？**

后端未同步该国数据。中国大陆需要独立的同步流程与高德 Key；换国家或按 `docs/CONFIGURATION.md` 自建后端。

**5. 首次打开提示「已损坏」？**

应用未公证。右键 → 打开，或执行 `xattr -dr com.apple.quarantine "/Applications/真实地址生成器.app"`。详见 `docs/USAGE.zh-CN.md`。

</details>

## License

本项目基于 [MIT License](LICENSE) 开源。上游项目：[daimon3332/address](https://github.com/daimon3332/address)，MIT。
