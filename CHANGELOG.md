# Changelog

All notable changes to this project are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/); versions follow `MAJOR.MINOR.PATCH`.

## 1.4.0 — 2026-12-09

### Changed

- Repository restructured into a conventional layout: `src/`, `resources/`, `assets/`, `scripts/`, `deploy/`, `docs/`, `.github/`.
- New professional app icon (globe grid + location pin), regenerated as a full `.icns` set.
- Build is reproducible from scratch via `scripts/build.sh` / `make build`; output now lives in `dist/`.
- Config resolution is explicit: `RAG_CONFIG` → next to bundle → bundled.
- Local Docker mode resolves `deploy/docker-compose.yml` relative to the bundle instead of a hard-coded absolute path.

### Added

- Bilingual README, plus architecture, build, configuration and troubleshooting docs.
- MIT license with upstream attribution.
- GitHub Actions build workflow and issue templates.
- `make alias` / `scripts/install-devhub.sh` for a Finder alias in a personal toolbox folder.

### Removed

- Legacy AppleScript launcher, duplicate binaries, stale icon files and `.DS_Store` noise.
- Any bundled or downloaded address dataset (the app stays zero-local-data by design).

## 1.3.1 — 2026-12-09

### Fixed

- Clicking **随机生成** no longer opens Chrome. Embedded Google Maps iframes are allowed in-app (target-frame check); only explicit external link clicks reach the system browser.
- Cross-country IP generation no longer stalls after navigation (the “button disabled because the input is empty” deadlock). The resume phase now fills the IP first, then waits for the button to enable.

### Added

- Client-side IP-region fallback: `ipwho.is` lookup, request rewritten to `region`/`city`, three-level degradation, response patched back to `mode=ip-region`.
- In-app Maps embed with external “open in Maps” links.

## 1.2.0 — 2026-12-09

### Added

- Native `WKWebView` window (replaces the AppleScript applet), 1180×800, minimum 900×600.
- `⌘R` / `⌘⌥R` reload, zoom shortcuts, edit menu and a retry overlay.
- `hideIPRegion` switch to hide the upstream IP panel.

## 1.1.0 — 2026-12-09

### Changed

- Switched to pure cloud mode: no local PostgreSQL, no imported datasets, `baseURL` points at a public instance.
- Removed 5.2 GB of local data and the runtime volume.

## 1.0.0 — 2026-12-08

### Added

- Initial macOS wrapper around the self-hosted address generator.
