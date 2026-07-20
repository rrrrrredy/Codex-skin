# Security

## 安全模型

Codex 2006 是外置启动器，不是 ChatGPT Desktop/Codex 安装包补丁。它通过 Chromium DevTools Protocol（CDP）向一个新启动的 Codex 视图会话注入 CSS 和装饰性 DOM。

关键约束：

- 调试地址固定为 `127.0.0.1`，WebSocket 必须是同一显式端口上的 `ws://127.0.0.1`。
- 拒绝 `http(s)` 页面、DevTools 页面、远程主机、非页面目标及与 Codex 页面指纹不匹配的目标。
- Windows 校验已注册 Microsoft Store 包的名称、Package Family Name、Store 状态、manifest、AUMID 和包内可执行文件；不依赖 `ChatGPT.exe` 的独立 Authenticode 签名。
- macOS 校验 `ChatGPT.app`（兼容旧 `Codex.app`）的 bundle ID `com.openai.codex`、Team ID `2DC432GLL2`、Info.plist executable 与 `codesign --verify --deep --strict`。
- 主题入口和资产有路径包含检查、大小限制、magic-byte 检查和 SHA-256 摘要。
- 会话状态采用安装目录级独占锁、路径包含检查和原子写入；已有不受管理的运行时或元数据漂移会被拒绝。状态文件不被描述为内容寻址资产。
- `purge` 只处理安装器管理目录，并要求 `--yes --confirm PURGE-CODEX-QQ-SKIN`。

## 数据边界

皮肤脚本不发起网络请求，不读取剪贴板、凭据或文件系统，不导出对话内容。它只读取少量现有 DOM 文本以展示任务名称，并把中央原生界面保留为 Codex 自己的页面。详见 [PRIVACY.md](PRIVACY.md)。

## 已知风险

- CDP 是强能力接口。只在本机回环地址上短时使用；`restore` 会撤掉注入脚本，但不会终止 Codex 进程或 CDP listener。完成后应正常退出该 Codex 进程来关闭端口，且不要把端口暴露给其他用户或容器。
- Codex 的内部 DOM 没有稳定公开契约。更新后可能导致皮肤拒绝加载或布局退化。
- 本项目无法保证第三方 fork 或二次打包没有恶意修改；安装前应审查提交和校验 Release 摘要。
- 视觉层不能替代 Codex 自身的权限提示、沙箱与安全策略。

## 漏洞报告

请通过 GitHub Security Advisory 私下报告。报告应包含平台、Codex 版本、复现命令、脱敏日志和预期行为。不要在公开 issue 中提交访问令牌、WebSocket URL 或私密对话内容。
