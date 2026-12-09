# 真实地址生成器 验收记录

> 测试对象均为打包产物 `dist/真实地址生成器.app`（第 1~4 轮 v1.4.0，build 6；第 5 轮 v1.5.0，build 7；第 6 轮 v1.5.1，build 8；第 7 轮 v1.5.2，build 9），不是仅源码运行。
> 测试环境：macOS（Apple Silicon），后端 `https://address.333186.xyz`。

## 第 1 轮验证记录（2026-12-09，界面功能）

| 项目 | 操作 | 结果 |
| --- | --- | --- |
| 国家切换 | 点击美国、日本 | 页面切换成功，地址与地图随之更新 |
| 随机生成 | 点击「随机生成」 | 返回完整地址卡片 |
| 字段复制 | 点击街道、邮编、完整地址的「复制」 | `pbpaste` 回读到对应内容 |
| 复制全部 | 点击「复制全部」 | 多行地址写入剪贴板 |
| 收藏 | 点击星标 | 收藏页显示 1 条 |
| 地址监控 | 打开「地址数量监控」 | 显示 27 个国家与地区、12,689,930 条 |
| 语言切换 | 切换界面语言 | 文案切换成功 |
| 州筛选 | 打开州下拉，选择加州 | 53 个州/省条目，生成 `UKIAH, CA 95482` |

第 1 轮发现的问题：

1. 页面缓存导致旧按钮全部失效 → 增加 `⌘⌥R` 强制刷新与缓存清理
2. 加载失败后界面卡死 → 增加错误页、自动重试 2 次
3. `WKWebView` WebContent 崩溃 → 重建视图并重新加载

## 第 2 轮验证记录（2026-12-09，浏览器跳转与 IP 回退）

| 项目 | 操作 | 结果 |
| --- | --- | --- |
| 地图 iframe | 生成地址后观察窗口 | iframe 在应用内加载，URL 为 `google.com/maps/embed?...34.038574,-118.26279`，Chrome 未被拉起 |
| 外链行为 | 点击「在 Google 地图中打开」 | 交给系统浏览器，符合预期 |
| 同国 IP 生成 | 填入 `142.249.39.130`，点「按IP区域生成」 | 洛杉矶市内地址，邮编 `90015`，出现「地址匹配 城市地址池」 |
| 跨国 IP 生成 | 填入 `210.140.0.1`，点「按IP区域生成」 | 自动切到日本页面，返回东京都豊島区地址（〒170-0013） |
| 降级链 | 观察调试日志 | `region=Tokyo&city=Tokyo` 无结果，`region=Tokyo` 成功 |
| 跨页续跑 | 观察调试日志 | `resume-set` → `resume-fire` → `fetch-ipgen` 全链路出现 |

第 2 轮修掉的问题：

1. 点「随机生成」跳 Chrome → 根因是导航策略把 iframe 当外链；改为 `targetFrame` 非主框架放行
2. 跨国续跑卡死 → 根因是等待按钮可用但 IP 为空时按钮永远置灰；改为先回填 IP 再轮询按钮

## 第 3 轮验证记录（2026-12-09，构建与发布）

| 项目 | 操作 | 结果 |
| --- | --- | --- |
| 源码构建 | `make build` | 产出 `dist/真实地址生成器.app`，版本 `1.4.0` |
| 应用体积 | `find … -type f -exec stat -f%z` | 2,280,357 字节，arm64 |
| 签名 | `codesign -dv` | `Signature=adhoc`，未公证 |
| 压缩包 | `ditto` 打包后 `stat -f%z` | 2,163,523 字节 |
| 哈希 | `shasum -a 256` | `09cb290552e3ecc97ea1ad96a3ad91f7bfaaf18d2321e9049f52d806f10e608f` |
| 完整性 | `unzip -t` | `No errors detected in compressed data` |
| CI | GitHub Actions `macos-latest` | run `48249463276`，success，35 秒 |
| DevHub 替身 | `open` 替身文件 | 解析到 `dist/真实地址生成器.app`，`stale: false`，应用正常启动 |

## 未验收 / 不能声称通过

- **Intel Mac 构建与运行**：无机器、无产物，未实测
- **macOS 11 实机**：仅在当前 macOS 版本运行，未做低版本验证
- **本地 Docker 模式（打包版）**：代码路径存在，就绪探测为 `/api/v1/ready`，本轮未启动容器验证
- **Windows 版本**：不存在，也没有 Windows 截图
- **长时间稳定性、并发生成、上游限流**：未做压测

说明：以上未验项目在 README、开发文档与 Release 中同样标注为限制，不声称通过。

## 第 4 轮验证记录（2026-12-09，文案与仓库门面）

| 项目 | 操作 | 结果 |
| --- | --- | --- |
| 仓库描述与 topics | `gh repo edit` | 已更新为统一句式，topics 10 个 |
| README 结构 | 对照 `github-project-writing` 规范 | 中文主版 + `README.en.md`，包含限制与常见问题 |
| Release 正文 | `gh release edit` | 补背景、改动、验证表、安装包哈希、单平台说明 |
| CHANGELOG | 对照模板 | 含安装包字节数、SHA-256、架构与签名状态 |
| CI（本次文案提交） | GitHub Actions `macos-latest` | run `48257208609` 33 秒、`48257399273` 29 秒、`48257613644` 31 秒、`48257802377` 17 秒，结论 success |

本轮未修改应用代码，未重新打包；安装包哈希仍为 `09cb…e608f`。

仍未验：

- topics 在 GitHub 页面上的实际展示顺序
- 英文版在 GitHub 移动端的换行效果


## 第 5 轮验证记录（2026-12-09，IP 实时刷新）

| 项目 | 操作 | 结果 |
| --- | --- | --- |
| 按钮注入 | 运行 v1.5.0 打包版并截图 | 「重新识别」位于 `.ip-region-controls` 首位，与「使用当前IP」同为浅蓝底描边按钮 |
| 刷新链路 | 调试注入触发按钮的 click 处理器 | `ip-fast 103.151.173.219` 与点击同一秒写入；`geo-store {"country":"JP","region":"Tokyo","city":"Tokyo"}` 约 1 秒后返回 |
| 刷新后生成 | 刷新完成后点「按IP区域生成」 | `country-switch JP`；`attempt1 ok=false`（`region=Tokyo&city=Tokyo`），`attempt2 ok=true`，返回东京地址 |
| 版本 | `PlistBuddy` 读取 `CFBundleShortVersionString` | `1.5.0`，build `7` |
| 安装包 | `ditto` 打包后 `stat` / `shasum` | 2,163,497 字节；SHA-256 `1a3ee29ff6a06ddb50cbe277860e003887e3c0d5539ae2ef0890666246b2b374` |
| 应用包 | `find … -exec stat -f%z` | 2,296,773 字节 |
| 签名与架构 | `codesign -dv` / `lipo -archs` | `Signature=adhoc`，未公证；`arm64` |
| 完整性 | `unzip -t` | `No errors detected in compressed data` |
| 调试残留 | `grep __RAG_DEBUG_TEST src/main.swift` | 无匹配，自动测试注入已移除 |

本轮仍未验：

- 「重新识别」按钮在真实鼠标点击下的视觉反馈录像：自动化点击已走同一 capture 处理器，未单独录制
- `api.ipify.org` 在全部网络环境下的可达性：当前网络实测成功，未做多网络对比
- `ipwho.is/` 自查询的长尾延迟：曾出现 11.3 秒，现仅作为 `ipify` 失败后的兜底


## 第 6 轮验证记录（2026-12-09，IP 控件布局）

| 项目 | 操作 | 结果 |
| --- | --- | --- |
| 单行布局 | 运行 v1.5.1 打包版并截图 | 输入框、`重新识别`、`使用当前IP`、`按IP区域生成` 同一行；输入框自适应，两个次级按钮各 148px，主按钮 176px |
| 控件高度 | 截图按 2x 换算 | 四项均为 40px，输入框与按钮顶部、底部对齐 |
| 最小窗口 | 将窗口设为 900×600 后截图 | 四个控件仍保持单行，无换行与重叠；控件位于首屏下方，需纵向滚动查看 |
| 版本 | `PlistBuddy` 读取 `CFBundleShortVersionString` | `1.5.1`，build `8` |
| 应用包 | `find … -exec stat -f%z` | 2,296,773 字节 |
| 安装包 | `ditto` / `stat` / `shasum` | 2,164,011 字节；SHA-256 `dad0e394974b42d8ce19a8dd8102ba152467a8680464b2a36242310f2ccba957` |
| 完整性 | `unzip -t` | `No errors detected in compressed data` |

本轮仍未验：

- 按钮 hover / focus 的视觉反馈：仅验证默认态与禁用态
- 900px 以下宽度：应用最小宽度为 900px，无法进入该区间


## 第 7 轮验证记录（2026-12-09，顶栏整理）

| 项目 | 操作 | 结果 |
| --- | --- | --- |
| API 文档入口 | 运行 v1.5.2 打包版并截图顶栏 | 「API文档」链接已移除，右侧不再占位；顶栏剩收藏、地址数量监控、语言选择与 GitHub 图标 |
| API 路由拦截 | 检查 `isApiDocsURL` | `/api`、`/api/...`、`/zh-CN/api...`、`/en/api...` 在主框架导航中返回 `cancel` |
| GitHub 图标 | 检查 `chromePolishScript` | `.github-link` 的 `href` 写入 `https://github.com/Forest0622/real-address-generator` |
| 版本 | `PlistBuddy` | `1.5.2`，build `9` |
| 应用包 | `find … -exec stat -f%z` | 2,297,237 字节 |
| 安装包 | `ditto` / `stat` / `shasum` | 2,164,781 字节；SHA-256 `c0e94a5fdc2d7cc833ea20d9d22984299e06442f757ae617c19c2912334f6cb3` |
| 完整性 | `unzip -t` | `No errors detected in compressed data` |

本轮仍未验：

- GitHub 图标真实点击后的浏览器跳转：已确认 `href` 写入路径，未在 UI 中点击复核
- 直接输入 `/api/` 地址访问：已加导航拒绝逻辑，未构造手动跳转用例
