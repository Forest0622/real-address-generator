# Real Address Generator

[中文说明](README.md)

A native macOS client for the self-hosted [daimon3332/address](https://github.com/daimon3332/address) generator. It opens the upstream UI in its own window, fetches addresses from a remote instance on every request, and keeps no address dataset on disk.

[![Release](https://img.shields.io/github/v/release/Forest0622/real-address-generator?style=flat-square&color=0969da)](https://github.com/Forest0622/real-address-generator/releases)
![Platform](https://img.shields.io/badge/platform-macOS%2011%2B-555555?style=flat-square)
![Runtime](https://img.shields.io/badge/runtime-Swift%205-339933?style=flat-square)

[Download](#download) · [Screenshots](#screenshots) · [Features](#features) · [How it works](#how-it-works) · [Requirements](#requirements) · [Known limitations](#known-limitations) · [Layout](#layout)

---

## Download

1. Get `RealAddressGenerator-1.5.1-macos.zip` from [Releases](https://github.com/Forest0622/real-address-generator/releases).
2. Unzip and move `真实地址生成器.app` to `/Applications`.
3. On first launch, right-click the app and choose **Open**.

The bundle is ad-hoc signed and not notarized. If macOS reports it as damaged:

```bash
xattr -dr com.apple.quarantine "/Applications/真实地址生成器.app"
```

The published build is arm64. Intel Macs need to build from source.

```bash
git clone https://github.com/Forest0622/real-address-generator.git
cd real-address-generator
cp config.example.json config.json
make run
```

`make build` produces `dist/真实地址生成器.app`. Requires Xcode Command Line Tools.

## Screenshots

![IP region panel and address section](docs/preview-github.png)

macOS (v1.5.1, captured on the build machine; the egress IP is dynamic and shown as measured).

This project supports macOS only, so there is no Windows screenshot and no Windows build.

## Features

| Area | Implementation |
| --- | --- |
| **Native window** | `NSWindow` + `WKWebView`, 1180×800 default, 900×600 minimum. The UI never opens in a browser tab. |
| **Remote data only** | 27 countries and regions. Every request goes to `https://address.333186.xyz`; the repository and the local disk hold no address dataset. |
| **IP-region generation** | Resolves the IP through `https://ipwho.is`, rewrites the request into `region` / `city` filters, degrades city → region → country, and resumes automatically after a cross-country page switch. |
| **Live IP refresh** | A client-injected *重新识别* button requests `https://api.ipify.org`, fills the current egress IP into the heading and the input, then resolves its geo in the background via `ipwho.is/<ip>`. A `MutationObserver` restores the button and the latest IP after the upstream page re-renders. |
| **Embedded map** | The Google Maps Embed iframe renders inside the window. Only explicit link clicks (preview, address search, open in Maps) reach the system browser. |
| **Field-level controls** | Street, city, state, postal code, full address, mailing address and single-line formats each have a copy button; favourites and the address counter are preserved from the upstream UI. |
| **Reproducible build** | One `swiftc` invocation, zero third-party Swift dependencies. GitHub Actions on `macos-latest` completes in 17-35 seconds across six runs on 2026-12-09. |

## How it works

The upstream `mode=ip-region` request depends on server-side GeoIP. The public instance has no geo database, so that request always returns `IP_REGION_NO_RESULT`. The client injects a script at document start:

| Step | Implementation |
| --- | --- |
| **Click capture** | A document-level capture listener intercepts *按IP区域生成*, reads the IP field and stops the original handler. A `__ipRegionBypass` flag re-dispatches the click once, without recursion. |
| **Geolocation** | `https://ipwho.is/<ip>` returns `country_code`, `region` and `city`. |
| **Same country** | Store the geo result, re-dispatch the click, and let the site issue its normal request. |
| **Cross-country** | Keep the pending IP in `sessionStorage`, navigate to `?country=xx`, fill the IP field, wait until the button is enabled, then re-dispatch. |
| **Request rewrite** | A `window.fetch` wrapper removes `mode` / `ip` and adds `country`, `region`, `city`. |
| **Response patch** | The JSON response gets `data.mode = "ip-region"`, `ipMatchLevel` and `ipRegion`, then is returned as a new `Response` with the original status and headers. |

Degradation order, as measured:

| Attempt | Filter | Result |
| --- | --- | --- |
| 1 | `region + city` | Japan `region=Tokyo&city=Tokyo` returns nothing; the client falls through |
| 2 | `region` | `region=Tokyo` returns an address in 豊島区, Tokyo (〒170-0013) |
| 3 | `country` | Random address within the country when both city and region data are missing |

Same-country check: `142.249.39.130` (California) produced a Los Angeles address with postal code `90015`, and the UI displayed its “address matches the city pool” badge.

## Requirements

- macOS 11 or later. The published binary is arm64; Intel Macs build from source.
- Network access to the configured backend.
- Xcode Command Line Tools for building.

## Known limitations

- **Platform**: macOS only. No Windows build and no Windows screenshot.
- **Signing**: ad-hoc signed, not notarized. Gatekeeper blocks the first launch until right-click → Open or the `xattr` command above.
- **Backend availability**: the default public instance `https://address.333186.xyz` is run by the upstream author with no availability guarantee. China mainland data requires a separate server-side sync and an Amap key; the public instance may return nothing for CN.
- **Network**: Google domains may be unreachable from mainland China. The map area stays blank; address text, coordinates and external map links still work.
- **IP accuracy**: `ipwho.is` is a third-party service with city-level accuracy. When the lookup fails, the app falls back to the upstream handler and shows its error.
- **Version source**: the bundle version lives in `resources/Info.plist`; there is no separate `VERSION` file.

## Security notes

Addresses are real household records from OpenStreetMap, Overture Maps and similar sources. Use them for form testing, UI prototyping and software validation only. Do not use them for deliveries, registrations, identity checks or anything that could disturb the residents.

The IP address is sent to `ipwho.is` during IP-region generation. The app writes no address dataset; only the regular `WKWebView` cache is kept.

## Layout

```text
real-address-generator/
├── src/main.swift              # native shell: window, navigation policy, IP fallback
├── resources/Info.plist        # bundle metadata and version
├── assets/                     # app icon (.icns and 1024px PNG)
├── scripts/build.sh            # compile and assemble the .app
├── scripts/install-devhub.sh   # refresh a Finder alias in a personal toolbox
├── deploy/docker-compose.yml   # optional self-hosted backend
├── docs/                       # architecture, build, configuration, acceptance, usage
├── config.example.json
├── Makefile
└── .github/workflows/build.yml
```

## License

MIT. Upstream project: [daimon3332/address](https://github.com/daimon3332/address), MIT.
