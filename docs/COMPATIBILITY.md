# 兼容性

| 平台                            | fixture 版本标记        | 身份与路径硬检查                                                                                                                                                                            | 证据状态                                                                                                                                                      |
| ------------------------------- | ----------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Windows 10 17763+ x64 / arm64   | `26.715.4045.0` fixture | Package name `OpenAI.Codex`、PFN `OpenAI.Codex_2p2nqsd0c76g0`、Store/Ok 状态、Appx manifest 与包管理器版本一致、AUMID、包内 executable 与路径包含                                           | 隔离 fixture 139/139；`509d506` 在本机 `26.715.7063.0` 完成 19 文件零写入 dry-run；当前 `26.715.8383.0` 只有带摘要的只读 `app.asar` 合同；真实启用/恢复未闭环 |
| macOS 14+ Apple Silicon / Intel | `26.715.4045` fixture   | `Codex.app` 或 `ChatGPT.app`、Info.plist、bundle/签名 Identifier `com.openai.codex`、Team ID `2DC432GLL2`、codesign、Gatekeeper、非重定向 executable；多候选时拒绝猜测并要求 `--app-bundle` | Bash 语法、18 文件最小清单与完整隔离生命周期 fixture 通过；fixture 在 Windows Git Bash 的临时假应用上执行，仍无真实 macOS 应用、窗口或生命周期证据            |

fixture 版本标记只决定结构化输出中的 `version_certified` 与 warning，不是实机兼容证明或启动授权。未知版本如果仍来自通过上述硬检查的官方应用，可以继续 doctor、dry-run、install 和 start；真正应用皮肤前还必须通过 listener 进程归属和实时页面指纹。反之，即使版本号命中标记，身份、签名或运行时检查失败也会立即停止。

## Codex 页面兼容层

目标必须是受约束 host 的 `app://` 页面，或与首次验证入口相同的包内 `file://` 页面，并至少命中一个 Codex 专属 DOM 锚点，例如原生 main surface、左侧 app shell 或 Composer。每个新文档都会重新校验 URL、标题和唯一根节点；普通网页、远程 URL、DevTools 页和只有通用 `main + 输入框 + nav` 的页面会被拒绝。页面结构暂时消失时皮肤撤下，唯一可信根恢复后自动重挂。

每次 Codex Desktop 更新后依次执行：

1. `doctor`
2. `verify`
3. `start`

`doctor` 检查官方应用身份、签名/Gatekeeper、记录版本与本机前置条件；`verify` 只检查已经部署的受管 release 完整性；`start` 时还会验证 CDP listener 的回环绑定、进程 executable、文档 URL 和页面 DOM 指纹。任何硬检查失败都不得放宽；请在 issue 中附上脱敏后的错误码、应用版本和 build 版本。

## 更新与恢复策略

- 未知官方版本只产生 warning；不会仅因版本号变化阻断。它能否真正套用皮肤，由实时应用身份、listener、文档和 Codex DOM 硬检查决定。
- `restore` 在没有 listener 时只撤销受管状态；有 listener 时仍必须验证官方身份/签名、受管 release 与进程归属后才能撤下皮肤。它不会把版本标记为已实测。
- 将版本标记为已实测前，至少要在对应真实平台完成 doctor→dry-run→install(no launch)→verify→显式 start→原生控件 smoke→restore→正常退出并确认端口关闭→uninstall/purge。完整证据清单见 [LOCAL-VERIFICATION.md](LOCAL-VERIFICATION.md)。

当前桌面分发形态与 macOS 最低版本依据 OpenAI 官方资料；脚本仍会在每次运行时重新验证本机实际身份、版本与签名。fixture 中的 `CODEX_SKIN_PLATFORM_TEST` 只用于隔离测试，不属于兼容证据，也不得用于用户安装。

官方客户端依据：[macOS 系统要求](https://help.openai.com/en/articles/9395554-what-are-the-system-requirements-for-the-chatgpt-macos-app)、[Windows 应用要求](https://help.openai.com/en/articles/9982051-using-the-chatgpt-windows-app)。这些是 OpenAI 客户端的系统要求，不等于本皮肤已经完成对应平台的实机验收。
