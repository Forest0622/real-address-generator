# 常见问题排查

> 版本：v1.4.0
> 适用对象：使用打包版或源码版遇到异常时

## 1. 窗口空白或停在「正在加载界面…」

先判断是应用问题还是后端问题：

1. 在浏览器打开 `https://address.333186.xyz/zh-CN/`。若浏览器也打不开，后端不可达，应用行为正常。
2. 浏览器正常时，在应用内按 `⌘⌥R` 强制刷新，绕过 `WKWebView` 缓存。
3. 仍失败时使用菜单「文件 → 在浏览器中打开当前页面」，对比同一 URL 在两个环境的表现。
4. 自建后端时确认容器就绪：`curl http://127.0.0.1:8787/api/v1/health`。

错误页出现后可直接点「重试」，应用也会自动重试 2 次。

## 2. 点「随机生成」弹出 Chrome

v1.3.1 已修复。修复前根因是导航策略把所有非本站 URL 交给系统浏览器，Google Maps iframe 每次刷新都被当作外链。确认版本：

```bash
/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" \
  "/Applications/真实地址生成器.app/Contents/Info.plist"
```

输出应为 `1.4.0` 或更高。若仍跳转，检查是否运行的是旧目录里的副本。

浏览器里直接粘贴地图 URL 会显示 `The Google Maps Embed API must be used in an iframe.`，这是 Google 的预期提示，不代表应用故障。

## 3. 地图区域空白

Google 域名在中国大陆网络下可能不可达。地址文本、坐标和「在 Google 地图中打开」链接不受影响。属于网络可达性问题，不是应用故障。

## 4. 「IP区域查询失败，请检查地址或服务配置。」

| 可能原因 | 处理 |
| --- | --- |
| `ipRegionFallback` 为 `false` | 改为 `true` 后重启应用 |
| 无法访问 `https://ipwho.is` | 在浏览器打开 `https://ipwho.is/142.249.39.130` 验证连通性 |
| IP 格式错误 | 填入完整 IPv4，如 `142.249.39.130`，不要带空格或端口 |
| 跨国生成等待不足 | 页面切换后需 2~4 秒，应用会自动续跑；期间不要重复点击 |

调试日志：

```bash
RAG_DEBUG=1 "dist/真实地址生成器.app/Contents/MacOS/RealAddressGenerator"
tail -f /tmp/ipregion-debug.log
```

日志关键字：`script-loaded`、`ip-click`、`geo-ok`、`country-switch`、`resume-set`、`resume-fire`、`fetch-ipgen`、`attempt1/2 ok`、`ui-addr`。

## 5. 某个国家生成不出地址

后端未同步该国数据。中国大陆需要独立的同步流程与高德 Key；公开实例可能为空。换国家，或按 `docs/CONFIGURATION.md` 自建后端。

## 6. 首次打开提示「已损坏」或「无法验证开发者」

应用为 ad-hoc 签名，未公证。处理方式：

```bash
xattr -dr com.apple.quarantine "/Applications/真实地址生成器.app"
```

或在 Finder 中右键 → 打开 → 再次确认「打开」。

## 7. 构建失败：`swiftc: command not found`

```bash
xcode-select --install
```

安装后重新执行 `make build`。

## 8. DevHub 替身指向不存在的应用

```bash
make alias
```

该命令会重新构建并刷新 `~/Personal/DevHub/开发工具/真实地址生成器.app`。

## 9. 已知未验证项

- Intel Mac 构建与运行：未实测
- macOS 11 实机：未实测
- 本地 Docker 模式在打包版上的完整链路：未实测
- Windows：不存在
