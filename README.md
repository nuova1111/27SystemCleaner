# 27系统清理助手 · GitHub Actions 编译说明

本目录是整理好的“可直接推到 GitHub”的仓库结构：

```
.github/workflows/build-ipa.yml      ← GitHub Actions 工作流（macOS runner 上编出未签名 IPA）
27SystemCleaner.xcodeproj            ← Xcode 工程（已补 CURRENT_PROJECT_VERSION / MARKETING_VERSION）
27SystemCleaner/                     ← App.swift / Cleaner.swift / ContentView.swift（源码未改）
README.md
```

## 这个 App 到底能做什么（重要）

源码 `Cleaner.swift` 里只有三类操作，全部被 iOS 沙盒限制在**本应用自己**的范围内：

| 功能 | 实际作用 |
| --- | --- |
| 扫描 / 清理缓存与临时文件 | 只统计并删除 `SystemCleaner` 自己的 `Library/Caches` 和 `tmp`，别的 App 的数据碰不到 |
| 清理钥匙串 | `SecItemDelete` 的查询条件是 `kSecClassGenericPassword` + `kSecAttrService = 自己的 Bundle ID`，只会删自己写入的条目，删不了其它 App 或系统钥匙串 |
| 显示 IDFV | `UIDevice.current.identifierForVendor`，只读展示，普通 App 无法重置 / 伪造 |

也就是说：它是一个界面完整的**示例/骨架工程**，不能像 KCleaner 那样清别的 App 数据、删别的 App 钥匙串、改 IDFV/IDFA。这些能力普通签名 App 拿不到系统权限（需要私有 API / 越狱 / TrollStore 的 platform-application 等特殊 entitlements，且不一定成功）。如果只是要“验证 Xcode 工程、走通 GitHub 出包流程”，这个工程完全够用。

## 推到 GitHub 后怎么出包

1. 在 GitHub 新建一个空仓库（public 或 private 都行，public 不消耗 Actions 分钟数）。
2. 把本目录内容推到 `main` 分支（`git init && git add -A && git commit -m "init" && git push`）。
3. 打开仓库 **Actions → Build unsigned IPA → Run workflow**（或向 `main` 推送代码自动触发）。
4. 跑完（约 1~2 分钟）在该次运行页面底部 **Artifacts** 下载 `27SystemCleaner-unsigned-ipa`，解压得到 `27SystemCleaner-unsigned.ipa`。
5. 想直接拿 Release 附件：推一个 tag，例如 `git tag v1.0 && git push origin v1.0`，工作流会把 IPA 挂到同名 GitHub Release 上。

工作流做的事：

- `macos-15` 自带的 Xcode，`xcodebuild -target SystemCleaner -sdk iphoneos` 编译 Release 版 arm64 App，签名全部关闭（`CODE_SIGNING_ALLOWED=NO`）；如果仓库页面提示 macos-15 runner 不可用，把 workflow 里的 `runs-on: macos-15` 改成 `macos-latest` 即可；
- 把 `SystemCleaner.app` 放进 `Payload/` 打成标准 `ipa`（zip 结构）；
- 校验 `Info.plist`（Bundle ID / 版本 / 最低系统版本）并上传 artifact；tag 推送时自动附到 Release。

## 关于“签名 / 安装”

- 工作流产出的是**未签名 IPA**，iPhone 不能直接装，需要再签一次名：
  - Windows 上可用 **Sideloadly** / **爱思助手** 用你的 Apple ID 签名安装（免费账号 7 天需重签）；
  - 有 TrollStore 的设备（如你手上的 iOS 15.4.1 机器）可以直接装未签名 IPA，但注意下一节的系统版本问题。
- 想直接在 GitHub 上出**已签名 IPA** 也可以：在仓库 Secrets 里放 `p12` 证书（base64）、`mobileprovision`（base64）和密码，给工作流加一个“导入证书 → Archive → ExportArchive（development/ad-hoc）”的 job。建议把证书权限设为 development + 限定设备 UDID，不要用分发证书。

## 系统版本限制（要装上 iOS 15.4.1 的话注意）

原工程设置 `IPHONEOS_DEPLOYMENT_TARGET = 17.0`，且用了 iOS 17 的 `ToolbarItem(placement: .topBarTrailing)`、iOS 16 的 `NavigationStack`、`.contentTransition(.numericText())`，所以：

- iOS 17 及以上（包括你的 iOS 27 设备）：可直接用；
- iOS 15.4.1（TrollStore 那台）：装不上。要兼容 iOS 15，需要把 Deployment Target 降到 15.0 并改几处 API：
  - `NavigationStack` → `NavigationView`；
  - `.topBarTrailing` → `.navigationBarTrailing`；
  - 去掉 `.contentTransition(.numericText())`（iOS 16+）。

需要的话可以让 AI 顺手改一版 iOS 15 兼容的。

## 本地 Xcode 打开 / 构建（可选）

原样用 Xcode 15+ 打开 `27SystemCleaner.xcodeproj`，选 Team 直接 Run 到真机即可；本包只补了版本号字段（`CURRENT_PROJECT_VERSION = 1`、`MARKETING_VERSION = 1.0`，没有它生成的 Info.plist 缺 CFBundleVersion，安装时会报错）。