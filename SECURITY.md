# Security

## 安全模型

Codex 2006 是外置启动器，不是 ChatGPT Desktop/Codex 安装包补丁。它通过 Chromium DevTools Protocol（CDP）向一个新启动的 Codex 视图会话注入 CSS 和装饰性 DOM。

关键约束：

- 调试地址固定为 `127.0.0.1`，WebSocket 必须是同一显式端口上的 `ws://127.0.0.1`。
- 每个新文档都重新校验 Codex/ChatGPT 标题、受约束的 `app://` host 或已验证的包内 `file://` 入口，以及唯一的 Codex 专属 DOM 锚点；拒绝 `http(s)`、DevTools、远程主机、非页面目标和通用网页结构。页面临时不满足时会撤下皮肤，恢复后再挂载。
- Windows 校验已注册 Microsoft Store 包的名称、Package Family Name、Store/Ok 状态、manifest 与包管理器版本一致性、AUMID 和包内可执行文件；不依赖 `ChatGPT.exe` 的独立 Authenticode 签名。
- macOS 对 `ChatGPT.app` 或 `Codex.app` 执行相同的 Info.plist、bundle 与签名 Identifier `com.openai.codex`、Team ID `2DC432GLL2`、非重定向 executable、`codesign --verify --deep --strict` 和 `spctl --assess --type execute` 检查；两个候选同时存在时拒绝猜测并要求 `--app-bundle PATH`。
- 应用版本只作为兼容性证据状态记录：命中当前 fixture 版本标记时 `version_certified=true`，未知官方版本为 `false` 并附 warning，但不会仅因版本号变化失败。fixture 标记本身不等于实机兼容。各命令只执行与自身阶段有关的硬检查：`doctor` 重查官方应用身份并只读报告 listener；`install` 重查官方身份、受管源码和最小 release，但不连接 listener 或页面；`start` 重查官方身份和受管 release，只有在 CDP 明确不存在时才启动应用，listener 存在时还要验证回环进程归属、受信任文档与唯一 Codex DOM，无法判定时失败关闭；`restore` 在 listener 明确存在时重查身份与进程归属并撤下 hook，允许在页面已导航后执行清理，但不把无法验证的响应当作“无 listener”。receipt 只是快照，不是授权。
- `install` 只部署受管文件，绝不启动 Codex；只有用户随后明确运行 `start` 才会启动并尝试应用皮肤。
- 主题入口和资产有路径包含检查、大小限制、magic-byte 检查和 SHA-256 摘要。
- 会话状态采用安装目录级独占锁、路径包含/重解析点或符号链接检查、所有权 marker 和原子写入；已有不受管理的运行时或元数据漂移会被拒绝。状态文件不被描述为内容寻址资产。
- `purge` 只处理安装器管理目录，并要求 `--yes --confirm PURGE-CODEX-QQ-SKIN`；即使双确认，皮肤仍处于 enabled/可能 applied、CDP 仍存在或状态无法验证时也会拒绝删除恢复路径。

## 数据边界

皮肤脚本不发起网络请求，不读取剪贴板、凭据或文件系统，不导出对话内容。它只读取少量现有 DOM 文本以展示任务名称，并把中央原生界面保留为 Codex 自己的页面。详见 [PRIVACY.md](PRIVACY.md)。

## 已知风险

- CDP 是强能力接口。只在本机回环地址上短时使用；`restore` 会撤掉注入脚本，但不会终止 Codex 进程或 CDP listener。完成后应正常退出该 Codex 进程来关闭端口，且不要把端口暴露给其他用户或容器。
- Codex 的内部 DOM 没有稳定公开契约。更新后可能导致皮肤拒绝加载或布局退化。
- 本项目无法保证第三方 fork 或二次打包没有恶意修改；安装前应记录仓库 URL 与 commit、确认工作树来源，并核对受管部署 manifest/tree SHA-256。仓库当前不以 GitHub Release 或 Actions 作为信任根。
- `CODEX_SKIN_PLATFORM_TEST`、测试 manifest 和 fixture 身份只用于隔离自动化测试；其输出会标记 Fixture/fixture-only，不能作为真实应用签名、Gatekeeper 或兼容性证据，也不得用于用户安装。
- 视觉层不能替代 Codex 自身的权限提示、沙箱与安全策略。

## 漏洞报告

请通过 GitHub Security Advisory 私下报告。报告应包含平台、Codex 版本、复现命令、脱敏日志和预期行为。不要在公开 issue 中提交访问令牌、WebSocket URL 或私密对话内容。
