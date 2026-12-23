# Agent Deck

用手机指挥你自己的 AI Bot：派任务、看进度、批准操作、查看代码改动。
Bot 在用户自己的电脑或服务器上，用用户自己登录的命令行工具工作。Agent Deck 不出售 API。

**目前是 iOS / iPadOS 前端**：Bot 的回复是演示内容，不联网。你写的设定和对话保存在本机。

## Bot 的设定文件
| 文件 | 用途 |
|---|---|
| `AGENT.md` | 职责、工作方式、禁止事项 |
| `SOUL.md` | 性格和语气 |
| `MEMORY.md` | 需要一直记住的事 |
| `TOOLS.md` | 工具的使用说明 |
| `USER.md` | 关于用户，所有 Bot 共用 |

也可以新建或导入自己的 `.md` 文件。后端负责把它们交给各家命令行工具。

## 运行
用 Xcode 26 或更新版本打开 `AgentDeck.xcodeproj`，选一台 iPhone 或 iPad 模拟器运行。
装到真机时，先在 Signing & Capabilities 里选择自己的 Team，必要时改工程设置里的 `APP_BUNDLE_ID`。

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
| `AgentDeck/Services/Storage.swift` | 本机保存 |
| `AgentDeck/Views` | 界面 |
| `AgentDeckLive`、`Shared` | 锁屏和灵动岛进度 |
| `AgentDeckUITests` | 界面测试，同时产出三种语言的截图 |

每次推送到 `main`，GitHub Actions 会在 iPhone 浅色、iPhone 深色和 iPad 上各跑一次测试，截图在该次运行的 Artifacts 里。

## 上传 TestFlight
在 GitHub 的 Actions 页手动运行 **TestFlight** 流程，会打包、签名并上传。需要先在仓库的 Settings → Secrets and variables → Actions 里添加：

| Secret | 内容 |
|---|---|
| `APP_STORE_CONNECT_KEY_ID` | App Store Connect API 密钥的 Key ID |
| `APP_STORE_CONNECT_ISSUE_ID` | 同一页面的 Issuer ID |
| `APP_STORE_CONNECT_P8` | `.p8` 文件的全部文字 |

密钥需要 Admin 权限。Team ID 会自动查到。
Bundle ID 默认是 `com.stellartechstudio.agentdeck`，要换就在同一页的 Variables 里添加 `BUNDLE_ID`。
