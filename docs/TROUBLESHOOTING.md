# Troubleshooting

## The window is blank or stuck on “正在加载界面…”

- Check network access to `baseURL` in a browser first.
- Use `⌘⌥R` (hard reload) to bypass stale cache.
- Menu **文件 → 在浏览器中打开当前页面** verifies whether the backend itself is healthy.
- If the backend is a local Docker stack, confirm `curl http://127.0.0.1:8787/api/v1/ready` returns `ready`.

## “随机生成” opens Chrome instead of showing the map

This was a navigation-policy bug fixed in 1.3.1. If you see it again:

- Confirm you are running the latest build (`plutil -p …/Info.plist | grep Version`).
- Embedded Maps iframes must stay in-app; only explicit link clicks go to the browser.
- A Google Maps embed opened **outside** an iframe always shows *“The Google Maps Embed API must be used in an iframe.”* — that message is expected when the URL is pasted into a browser.

## Map area is blank

Google domains may be unreachable from mainland China networks. The address text, coordinates and the three external map links still work. This is a network reachability issue, not an app failure.

## “IP区域查询失败，请检查地址或服务配置。”

- The public instance has no server-side GeoIP; this client normally compensates via `ipwho.is`.
- Ensure `ipRegionFallback` is `true` and the machine can reach `https://ipwho.is`.
- An invalid or malformed IP makes the lookup fail and falls back to the upstream error.
- Cross-country requests need a moment: the app navigates to the target country page, refills the IP and generates automatically.

## Address generation returns nothing for a country

Backend coverage differs per country. China mainland requires a separate sync path and an Amap key on the server; the public demo may have no CN data. Try another country or self-host with the country enabled.

## Build fails: `swiftc: command not found`

```bash
xcode-select --install
```

## App is “damaged” / cannot be opened

The bundle is ad-hoc signed. Either right-click → **Open**, or:

```bash
xattr -dr com.apple.quarantine "真实地址生成器.app"
```

For distribution, use Developer ID signing + notarization (see `docs/BUILDING.md`).

## DevHub alias points to a missing app

```bash
make alias
```

This rebuilds the app and refreshes the Finder alias.

## Debugging the IP fallback

```bash
RAG_DEBUG=1 "dist/真实地址生成器.app/Contents/MacOS/RealAddressGenerator"
tail -f /tmp/ipregion-debug.log
```

Log lines: `script-loaded`, `ip-click`, `geo-ok`, `country-switch`, `resume-set`, `resume-fire`, `fetch-ipgen`, `attempt1/2 ok`, `ui-addr`.
