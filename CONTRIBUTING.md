# 贡献指南

> 适用版本：v1.4.0
> 提交信息：英文 conventional commits，描述小写开头，不加句号

## 1. 本地开发

```bash
git clone https://github.com/Forest0622/real-address-generator.git
cd real-address-generator
cp config.example.json config.json
make run
```

依赖：macOS 11+ 与 Xcode Command Line Tools（`xcode-select --install`）。项目零第三方 Swift 依赖。

## 2. 代码约定

- 保持 `src/main.swift` 单文件结构，应用整体只有一个 Swift 源文件
- 配置字段只增不改；修改默认值必须在 `CHANGELOG.md` 与文档中同步说明
- 不得引入本地地址数据集；应用只做云端请求
- 文案与实现必须同一次提交修订，不允许出现文档叫「IP 区域生成」而代码叫别的名称

## 3. 提交前检查

1. `make build` 通过，`dist/真实地址生成器.app` 能启动
2. 在打包版上手动验证：国家切换、随机生成、字段复制、收藏、监控、同国 IP 生成、跨国 IP 生成、地图 iframe 不跳浏览器
3. `CHANGELOG.md` 增加对应版本条目；条目动词开头、句末不加句号
4. 描述用户可感知的变化，不只写改动文件

## 4. 版本与发布

版本号只存在于 `resources/Info.plist`。发布流程：

1. 修 bug 递增 `CFBundleShortVersionString` 的 patch，新增功能递增 minor
2. `make build` 重新打包，记录 zip 字节数与 SHA-256
3. 更新 `CHANGELOG.md` 的安装包小节
4. 生成实机截图；单平台项目必须写明没有另一平台截图
5. 提交、打标签、创建 Release，正文按 `docs/BUILDING.md` 的产物数据填写

## 5. 问题反馈

提交 Issue 时请附：

- macOS 版本与芯片类型（Intel / Apple Silicon）
- 应用版本：`plutil -p "真实地址生成器.app/Contents/Info.plist" | grep Version`
- `config.json`（可隐去敏感字段）
- 复现步骤、预期结果与实际结果
- 涉及界面时附截图

不要在 Issue 中粘贴完整生成地址；写国家与城市即可。

## 6. 安全边界

地址是真实住户记录。仓库不接受任何用于骚扰、寄送、身份冒用或批量采集的改动与用途说明。
