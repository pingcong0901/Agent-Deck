# Agent Deck

用手机指挥你自己的 AI Bot：派任务、看进度、批准操作、查看代码改动。
Bot 在用户自己的电脑或服务器上，用用户自己登录的命令行工具工作。Agent Deck 不出售 API。

**目前是 iOS 前端**：界面和操作完整可点，内容是演示数据，不联网，重开 App 会恢复初始状态。

## 运行
用 Xcode 26 或更新版本打开 `AgentDeck.xcodeproj`，选一台 iPhone 模拟器运行。
装到真机时，先在 Signing & Capabilities 里选择自己的 Team，必要时改 Bundle Identifier。

- 最低 iOS 26，SwiftUI，没有第三方依赖
- 语言：简体中文、English、Bahasa Melayu（`AgentDeck/Localizable.xcstrings`）
- 外观：跟随系统，浅色为纯白，深色为纯黑

## 结构
| 位置 | 内容 |
|---|---|
| `AgentDeck/Models` | 数据结构 |
| `AgentDeck/AppStore.swift` | 全部状态和操作 |
| `AgentDeck/Services/AgentService.swift` | **后端接入点**：实现 `AgentService` 即可替换演示服务 |
| `AgentDeck/Services/DemoData.swift` | 演示数据 |
| `AgentDeck/Views` | 界面 |
| `AgentDeckUITests` | 界面测试，同时产出三种语言的截图 |

每次推送到 `main`，GitHub Actions 会在浅色和深色模式下各跑一次测试，截图在该次运行的 Artifacts 里。

## 上传 TestFlight
在 GitHub 的 Actions 页手动运行 **TestFlight** 流程，会打包、签名并上传。需要先在仓库的 Settings → Secrets and variables → Actions 里添加：

| Secret | 内容 |
|---|---|
| `APP_STORE_CONNECT_KEY_ID` | App Store Connect API 密钥的 Key ID |
| `APP_STORE_CONNECT_ISSUE_ID` | 同一页面的 Issuer ID |
| `APP_STORE_CONNECT_P8` | `.p8` 文件的全部文字 |

密钥需要 Admin 权限。Team ID 会自动查到。
Bundle ID 默认是 `com.stellartechstudio.agentdeck`，要换就在同一页的 Variables 里添加 `BUNDLE_ID`。
