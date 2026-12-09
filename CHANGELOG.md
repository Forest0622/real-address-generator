# 更新日志

## v1.5.2 — 2026-12-09

### 变更

- 正常维护：移除顶栏「API文档」入口，并拒绝加载 `/api`、`/zh-CN/api`、`/en/api` 文档路由
- 顶栏 GitHub 图标改为个人仓库 `https://github.com/Forest0622/real-address-generator`
- 新增 `chromePolishScript`，在页面重渲染后重新执行移除与 GitHub 链接替换
- 版本升至 `1.5.2`，build `9`

### 安装包

- `RealAddressGenerator-1.5.2-macos.zip`，2,164,781 字节
- SHA-256 `c0e94a5fdc2d7cc833ea20d9d22984299e06442f757ae617c19c2912334f6cb3`
- `.app` 2,297,237 字节，arm64，ad-hoc 签名，未公证
- 完整性校验 `unzip -t` 通过（`No errors detected in compressed data`）

### 说明

- 仅支持 macOS 11 及以上；发布包为 arm64，Intel Mac 需从源码构建
- 首次打开会被 Gatekeeper 拦截，需右键 → 打开或执行 `xattr -dr com.apple.quarantine`

### 已知限制

- GitHub 图标的真实点击跳转未在 UI 中复核，只确认 `href` 写入
- API 路由拦截覆盖主框架导航，不覆盖站点内部的 iframe 请求
- 没有 Windows 版本，因此没有 Windows 截图

## v1.5.1 — 2026-12-09

### 重新设计

- IP 区域控件改为单行排列：输入框自适应占宽，`重新识别`、`使用当前IP` 各 148px，`按IP区域生成` 176px
- 四个控件统一 40px 高、10px 间距，去掉第二行约 300px 的空白区
- `重新识别` 复制「使用当前IP」按钮样式，两个次级操作视觉一致

### 变更

- 注入 `rag-layout-style`，以 `!important` 覆盖站点 `.ip-region-controls` 的原布局
- 版本升至 `1.5.1`，build `8`

### 安装包

- `RealAddressGenerator-1.5.1-macos.zip`，2,164,011 字节
- SHA-256 `dad0e394974b42d8ce19a8dd8102ba152467a8680464b2a36242310f2ccba957`
- `.app` 2,296,773 字节，arm64，ad-hoc 签名，未公证
- 完整性校验 `unzip -t` 通过（`No errors detected in compressed data`）

### 说明

- 仅支持 macOS 11 及以上；发布包为 arm64，Intel Mac 需从源码构建
- 首次打开会被 Gatekeeper 拦截，需右键 → 打开或执行 `xattr -dr com.apple.quarantine`

### 已知限制

- 小于窗口最小宽度 900px 的布局未验证
- 没有 Windows 版本，因此没有 Windows 截图

## v1.5.0 — 2026-12-09

### 新增

- 新增「重新识别」按钮，点击后识别本机当前公网 IP 并回填标题与输入框
- 新增 `api.ipify.org` 取 IP、`ipwho.is/<ip>` 反查地理的两段查询；实测 IP 回填约 1 秒，地理结果约 1 秒后写入 `__IP_REGION_GEO`
- 新增 `MutationObserver` 重贴回逻辑，页面重渲染后按钮与最新 IP 仍然保留

### 变更

- 「使用当前IP」不再直接点站点按钮，改为先拉取最新 IP 再走同一套地理查询，避免使用启动时的 `client-context`
- 版本升至 `1.5.0`，build `7`

### 修复

- 修复公网 IP 不随本机出口变化更新的问题：旧界面只读站点启动时注入的 `client-context`，出口 IP 从 `141.98.252.172` 变到 `142.249.36.12`、`103.151.173.219` 时界面仍显示旧值

### 安装包

- `RealAddressGenerator-1.5.0-macos.zip`，2,163,497 字节
- SHA-256 `1a3ee29ff6a06ddb50cbe277860e003887e3c0d5539ae2ef0890666246b2b374`
- `.app` 2,296,773 字节，arm64，ad-hoc 签名，未公证
- 完整性校验 `unzip -t` 通过（`No errors detected in compressed data`）

### 说明

- 仅支持 macOS 11 及以上；发布包为 arm64，Intel Mac 需从源码构建
- 首次打开会被 Gatekeeper 拦截，需右键 → 打开或执行 `xattr -dr com.apple.quarantine`
- 截图中的公网 IP 为测试出口地址，会随网络变化

### 已知限制

- `ipwho.is/` 自查询在部分网络下曾达 11.3 秒，现仅作为 `ipify` 失败后的兜底（超时 12 秒）
- 没有 Windows 版本，因此没有 Windows 截图

## v1.4.0 — 2026-12-09

### 新增

- 新增中英双语文档：`README.md`、`README.en.md`、`docs/` 下的开发、构建、配置、验收与使用说明
- 新增 GitHub Actions macOS 构建工作流，`macos-latest` 六次运行 17~35 秒
- 新增 Issue 模板、贡献指南与 MIT 许可证（含上游项目署名）
- 新增 `scripts/install-devhub.sh`，用书签方式刷新个人工具箱里的 Finder 替身

### 变更

- 重构目录为 `src/`、`resources/`、`assets/`、`scripts/`、`deploy/`、`docs/`、`.github/`，构建产物统一输出到 `dist/`
- 更换应用图标为地球经纬网格 + 定位图钉，重制 16~1024 全套 `.icns`
- 改用 `scripts/build.sh` 一键完成编译、组装与 ad-hoc 签名，不再依赖手工拷贝
- 调整配置优先级为 `RAG_CONFIG` 环境变量 → 应用同级 `config.json` → 包内默认配置
- 调整本地 Docker 模式为相对 `deploy/docker-compose.yml` 解析，移除硬编码绝对路径

### 移除

- 移除旧 AppleScript 启动器、重复二进制与旧图标文件
- 移除 `.DS_Store`、空的 `server/` 残留
- 移除任何地址数据集，继续保持零本地数据

### 安装包

- `RealAddressGenerator-1.4.0-macos.zip`，2,163,523 字节
- SHA-256 `09cb290552e3ecc97ea1ad96a3ad91f7bfaaf18d2321e9049f52d806f10e608f`
- `.app` 2,280,357 字节，arm64，ad-hoc 签名，未公证
- 完整性校验 `unzip -t` 通过（`No errors detected in compressed data`）

### 说明

- 仅支持 macOS 11 及以上；发布包为 arm64，Intel Mac 需从源码构建
- 首次打开会被 Gatekeeper 拦截，需右键 → 打开或执行 `xattr -dr com.apple.quarantine`

### 已知限制

- 没有 Windows 版本，因此没有 Windows 截图
- 默认后端为上游作者的公开实例，无可用性承诺
- Google 域名在中国大陆网络下可能不可达，地图区域会空白

## v1.3.1 — 2026-12-09

### 修复

- 修复点击「随机生成」跳转 Chrome：根因是导航策略把所有非本站 URL 交给系统浏览器，Google Maps Embed iframe 每次刷新都被当作外链；改为 `targetFrame` 非主框架一律放行，仅显式链接点击才打开浏览器
- 修复跨国 IP 生成无结果：根因是续跑逻辑等待按钮可用，而按钮在 IP 输入为空时保持置灰，形成死锁；改为先回填 IP，再轮询按钮状态后派发点击

### 新增

- 新增客户端 IP 区域回退：`ipwho.is` 解析归属，请求改写为 `region` / `city`，按城市 → 州 → 国家三级降级，响应补回 `mode=ip-region`

### 说明

- 当时未留存独立安装包与哈希，无法补录校验值

## v1.2.0 — 2026-12-09

### 新增

- 新增原生 `WKWebView` 窗口，替换 AppleScript 外壳，默认 1180×800，最小 900×600
- 新增 `⌘R` 重新加载、`⌘⌥R` 强制刷新、缩放快捷键与错误重试界面
- 新增 `hideIPRegion` 配置项

### 说明

- 当时未留存独立安装包与哈希，无法补录校验值

## v1.1.0 — 2026-12-09

### 变更

- 切换为纯云端模式：不启动本地 PostgreSQL，不导入数据集，`baseURL` 指向公开实例
- 删除 5.2 GB 本地数据与运行时目录

### 说明

- 当时未留存独立安装包与哈希，无法补录校验值

## v1.0.0 — 2026-12-08

### 新增

- 首个 macOS 外壳版本，封装自建地址生成器网页

### 说明

- 当时未留存独立安装包与哈希，无法补录校验值
