# 构建与打包

> 版本：v1.4.0
> 适用平台：macOS 11 及以上，构建机为 Apple Silicon
> 构建依赖：`swiftc`、`codesign`、`iconutil`，均由 Xcode Command Line Tools 提供

## 1. 工具链

| 工具 | 来源 | 用途 |
| --- | --- | --- |
| `swiftc` | Xcode Command Line Tools | 编译 `src/main.swift` |
| `codesign` | 系统自带 | ad-hoc 签名 |
| `ditto` | 系统自带 | 生成可分发 zip |
| `iconutil` | 系统自带 | 生成 `.icns`（仅在更换图标时需要） |

安装命令行工具：

```bash
xcode-select --install
```

未安装时构建会直接失败，脚本不会自动安装依赖。

## 2. 一键构建

```bash
make build
```

等价于：

```bash
./scripts/build.sh
```

脚本执行顺序：

1. `swiftc -O -framework Cocoa -framework WebKit src/main.swift -o build/RealAddressGenerator`
2. 组装 `dist/真实地址生成器.app/Contents`：二进制、`Info.plist`、`AppIcon.icns`、`config.json`
3. `codesign --force --deep --sign -` 做 ad-hoc 签名
4. 输出构建结果与版本号

产物：

| 路径 | 内容 |
| --- | --- |
| `build/RealAddressGenerator` | 编译后的可执行文件 |
| `dist/真实地址生成器.app` | 完整应用包 |
| `dist/RealAddressGenerator-1.4.0-macos.zip` | 手工打包的可分发压缩包 |

配置来源：仓库根目录存在 `config.json` 时优先使用，否则使用 `config.example.json`。

## 3. 版本号

版本号只有一处来源：`resources/Info.plist`。

```bash
plutil -replace CFBundleShortVersionString -string 1.5.0 resources/Info.plist
plutil -replace CFBundleVersion -string 7 resources/Info.plist
```

构建脚本会把该文件原样复制进应用包，因此修改后必须重新 `make build`。当前版本为 `1.4.0`，build `6`。

## 4. 打包与校验

```bash
cd dist
ditto -c -k --sequesterRsrc --keepParent "真实地址生成器.app" "RealAddressGenerator-1.4.0-macos.zip"
unzip -t "RealAddressGenerator-1.4.0-macos.zip"
shasum -a 256 "RealAddressGenerator-1.4.0-macos.zip"
```

v1.4.0 实测值：

| 项 | 值 |
| --- | --- |
| zip 大小 | 2,163,523 字节 |
| SHA-256 | `09cb290552e3ecc97ea1ad96a3ad91f7bfaaf18d2321e9049f52d806f10e608f` |
| `.app` 大小 | 2,280,357 字节 |
| 架构 | arm64，Mach-O thin |
| 签名 | ad-hoc，未公证 |
| zip 完整性 | `unzip -t` 通过 |

## 5. 图标重建

`assets/AppIcon.icns` 由 1024px 母版生成：

```bash
mkdir -p AppIcon.iconset
for s in 16 32 128 256 512; do
  sips -z $s $s assets/AppIcon.png --out AppIcon.iconset/icon_${s}x${s}.png
  sips -z $((s*2)) $((s*2)) assets/AppIcon.png --out AppIcon.iconset/icon_${s}x${s}@2x.png
done
sips -z 512 512 assets/AppIcon.png --out AppIcon.iconset/icon_512x512.png
iconutil -c icns AppIcon.iconset -o assets/AppIcon.icns
```

## 6. 签名与分发

当前发布包为 ad-hoc 签名，未做 Apple 公证：

| 项 | 当前状态 |
| --- | --- |
| 签名 | `Signature=adhoc` |
| 公证 | 未公证 |
| 首次启动 | Gatekeeper 拦截，需右键 → 打开 |
| 清除隔离属性 | `xattr -dr com.apple.quarantine "/Applications/真实地址生成器.app"` |

如需正式分发，使用 Developer ID 证书并公证：

```bash
codesign --force --options runtime --sign "Developer ID Application: ..." "dist/真实地址生成器.app"
xcrun notarytool submit "dist/RealAddressGenerator-1.4.0-macos.zip" --keychain-profile AC_PASSWORD --wait
xcrun stapler staple "dist/真实地址生成器.app"
```

## 7. 持续集成

`.github/workflows/build.yml` 在 `macos-latest` 上执行：

1. `cp config.example.json config.json`
2. `bash scripts/build.sh`
3. `ditto` 生成 zip
4. 上传 artifact `real-address-generator-macos`

截至 2026-12-09 的三次运行：`48249463276`（35 秒）、`48257208609`（33 秒）、`48257399273`（29 秒），结论均为 success。

## 8. 已知限制

- 构建脚本不会安装 Xcode Command Line Tools，也不会处理 Apple 开发者证书
- 在 Intel Mac 上构建会得到 x86_64 产物，与发布包架构不同
- 修改 `Contents/Resources/config.json` 会破坏 ad-hoc 签名，覆盖配置请使用应用同级 `config.json`
