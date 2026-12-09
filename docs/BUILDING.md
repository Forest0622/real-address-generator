# Building & Packaging

## Toolchain

- macOS 11+
- Xcode Command Line Tools (`xcode-select --install`) — provides `swiftc`, `codesign`, `iconutil`
- No third-party dependencies

## One command

```bash
make build
```

Produces `dist/真实地址生成器.app`.

## What `scripts/build.sh` does

1. `swiftc -O -framework Cocoa -framework WebKit src/main.swift -o build/RealAddressGenerator`
2. Assembles `dist/真实地址生成器.app/Contents`:
   - `MacOS/RealAddressGenerator` — binary
   - `Info.plist` — from `resources/Info.plist`
   - `Resources/AppIcon.icns`
   - `Resources/config.json` — from `config.json` if present, otherwise `config.example.json`
3. Ad-hoc signs the bundle (`codesign --force --deep --sign -`).

## Bundle layout

```
真实地址生成器.app/
└── Contents/
    ├── Info.plist
    ├── MacOS/RealAddressGenerator
    └── Resources/
        ├── AppIcon.icns
        └── config.json
```

## Version bumps

Edit `resources/Info.plist`:

```bash
plutil -replace CFBundleShortVersionString -string 1.5.0 resources/Info.plist
plutil -replace CFBundleVersion -string 7 resources/Info.plist
```

Keep `CHANGELOG.md` in sync.

## Icon regeneration

`assets/AppIcon.icns` is built from a 1024×1024 master:

```bash
mkdir AppIcon.iconset
for s in 16 32 128 256 512; do
  sips -z $s $s assets/AppIcon.png --out AppIcon.iconset/icon_${s}x${s}.png
  sips -z $((s*2)) $((s*2)) assets/AppIcon.png --out AppIcon.iconset/icon_${s}x${s}@2x.png
done
sips -z 512 512 assets/AppIcon.png --out AppIcon.iconset/icon_512x512.png
iconutil -c icns AppIcon.iconset -o assets/AppIcon.icns
```

## Distribution notes

- The current bundle is **ad-hoc signed**. Users must right-click → Open on first launch, or clear quarantine: `xattr -dr com.apple.quarantine 真实地址生成器.app`.
- For real distribution, sign with a Developer ID certificate, harden runtime, then notarize:

```bash
codesign --force --options runtime --sign "Developer ID Application: ..." dist/真实地址生成器.app
xcrun notarytool submit dist/真实地址生成器.zip --keychain-profile AC_PASSWORD --wait
xcrun stapler staple dist/真实地址生成器.app
```

- `scripts/build.sh` does not touch the user's `config.json`; shipping config is embedded at build time.

## CI

`.github/workflows/build.yml` compiles the app on `macos-14` for every push and uploads a zipped artifact. Releases can be produced from that artifact.
