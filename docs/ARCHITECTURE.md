# Architecture

The app is a single Swift file (`src/main.swift`, ~700 lines) that wraps a `WKWebView` around the upstream web UI and patches two behaviors the public deployment cannot provide: proper iframe handling and client-side IP-region resolution.

## Components

| Component | Responsibility |
| --- | --- |
| `AppDelegate` | Window, menu, config loading, startup, error overlay |
| `WKWebView` | Loads the upstream UI, keeps cookies/cache in the app's data store |
| `WKNavigationDelegate` | Decides what stays in-app vs. what opens in the system browser |
| `WKUIDelegate` | Handles `window.open` / `target=_blank` |
| `IPDebugLogger` | Opt-in (`RAG_DEBUG=1`) script message logger to `/tmp/ipregion-debug.log` |
| Injected JS (IP fallback) | Resolves IP, rewrites requests, resumes cross-country navigation |

## Startup sequence

1. `applicationDidFinishLaunching` → `loadConfig()`.
2. Config resolution order: `RAG_CONFIG` env → `config.json` next to the bundle → bundled `config.json`.
3. Build menu (reload, hard reload, zoom, open-in-browser, edit actions).
4. Build window (1180×800, resizable, minimum 900×600) with:
   - loading overlay + spinner
   - retry button after failures
5. If `baseURL` is local (`127.0.0.1` / `localhost`), run `deploy/docker-compose.yml` via Docker Desktop and wait for `/api/v1/ready`.
6. Configure `WKWebView`:
   - `hideIPRegion` → inject CSS `.ip-region-panel{display:none}`
   - `ipRegionFallback` → inject the resolver script at `documentStart` (main frame only)
7. Load `baseURL + startPath`.

## Navigation policy

The important rule: **an embedded iframe is not a navigation**.

```
decidePolicyFor(navigationAction):
  if targetFrame exists and targetFrame != webView.mainFrame:
      allow                      # Google Maps embed etc.
  if navigationType == .linkActivated and host != baseHost:
      NSWorkspace.open(url)      # explicit user click -> browser
      cancel
  otherwise:
      allow
```

Without this branch, every Google Maps iframe refresh was treated as an external link and pushed into Chrome, which then complained: *“The Google Maps Embed API must be used in an iframe.”*

`createWebViewWith` mirrors the rule: same-origin `window.open` loads in the current window; cross-origin opens in the browser.

## IP-region fallback

Upstream sends `POST/GET /web-api/v1/generate?mode=ip-region&ip=...` and validates that the response echoes `mode` and `ipRegion`. Public instances without GeoIP return `IP_REGION_NO_RESULT`, and the UI shows a generic failure.

The injected script works around this without touching the server:

1. **Click capture.** A document-level capture listener intercepts `按IP区域生成 / Generate by IP`, calls `preventDefault` + `stopPropagation`, and reads the IP field. The site's own handler is only re-dispatched through `bypassClick()` when needed, using a `__ipRegionBypass` flag to avoid recursion.
2. **Geo lookup.** `fetch("https://ipwho.is/<ip>")` returns `country_code`, `region`, `city`.
3. **Same country.** Store `__IP_REGION_GEO`, re-dispatch the click, and let the site issue its normal request.
4. **Different country.** Write the pending geo into `sessionStorage`, navigate to `?country=xx`, then `resumePending()` fills the IP field, waits for the button to become enabled, and re-dispatches the click.
5. **Request rewrite.** A `window.fetch` wrapper matching `mode=ip-region` removes `mode`/`ip`, adds `country` + `region` + `city`, and degrades:
   - `region + city` → `region` → `country`
6. **Response patch.** The JSON is rewritten so `data.mode = "ip-region"`, `ipMatchLevel` and `ipRegion` are present; a new `Response` object is returned with the original status and headers.
7. **UI hint.** The site then renders its own “address matches city pool” badge and the address card.

Failure modes are handled by `geo-fail` → fall back to the site's original behavior, which surfaces its own error message.

## State & privacy

- No address dataset is stored locally. The web view cache holds responses only as normal browser cache.
- The app never writes files except the optional debug log (`RAG_DEBUG=1`).
- Cookies/localStorage belong to the app's `WKWebsiteDataStore`, isolated from Safari.

## Why not Electron / AppleScript

- AppleScript applets cannot control navigation policy, so Maps iframes and `target=_blank` misbehave.
- Electron adds ~100 MB and a second runtime for a UI that already exists as a web app.
- `WKWebView` gives native menus, window behavior and a ~150 KB binary.
