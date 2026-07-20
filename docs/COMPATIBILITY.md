# 兼容性

| 平台                            | 目标                                                   | 身份校验                                                                                 | 开发验收状态                              |
| ------------------------------- | ------------------------------------------------------ | ---------------------------------------------------------------------------------------- | ----------------------------------------- |
| Windows 10 17763+ x64 / arm64   | Microsoft Store ChatGPT Desktop；包身份 `OpenAI.Codex` | Package name、PFN、Store 状态、Appx manifest、AUMID、包内 `app/ChatGPT.exe`              | Windows 主机契约测试通过；实际安装未执行  |
| macOS 14+ Apple Silicon / Intel | `ChatGPT.app`；兼容旧 `Codex.app`                      | bundle ID `com.openai.codex`、Team ID `2DC432GLL2`、Info.plist executable、严格 codesign | 静态和脚本契约测试；需 macOS 实机 dry-run |

## Codex 页面兼容层

目标必须是 `app://` 或受约束的包内 `file://` 页面，并至少命中一个受支持 DOM 指纹，例如原生 main surface、左侧 app shell 或 Composer。普通网页、远程 URL 与 DevTools 页会被拒绝。

ChatGPT Desktop/Codex 更新后建议依次执行：

1. `doctor`
2. `verify`
3. `start`

`doctor` 检查官方应用身份与本机前置条件，`verify` 只检查已经部署的受管 release 完整性；`start` 时才会验证 CDP 目标和页面 DOM 指纹。任何一步失败都不应关闭校验；请在 issue 中附上脱敏后的错误码与 Codex 版本。

当前桌面分发形态由 OpenAI 官方资料确认：新版 ChatGPT Desktop 在 Windows 与 macOS 中包含 Codex；macOS 最低版本为 14。安装器不固定应用版本或文件哈希，而在每次运行时重新验证平台身份与签名。

官方依据：[迁移到新版 ChatGPT Desktop](https://help.openai.com/en/articles/20001276/)、[macOS 下载与系统要求](https://help.openai.com/en/articles/9275200-downloading-the-chatgpt-macos-app)、[Windows 应用要求](https://help.openai.com/en/articles/9982051-using-the-chatgpt-windows-app)。
