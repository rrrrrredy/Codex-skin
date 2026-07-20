# Codex 2006

把 Codex Desktop 装进一扇 2006 年的蓝色 QQ 窗口里。

![Codex 2006 preview](docs/screenshots/codex-2006-preview.png)

上图是与正式主题共享视觉合同和原创资产的 1448 × 1085 交互预览；安装后中栏由当前版本的原生 Codex DOM 渲染，具体文本、控件密度和内部布局会随 Codex 版本变化。

Codex 2006 是一个 clean-room 实现的桌面皮肤与外置启动器。它以 QQ 2006 的经典蓝、双层描边、密集工具栏和分组列表为视觉母版，沿用参考图里 QQ 2007 成熟的三栏结构，并把 2009–2010 的简化思想放在窄屏折叠规则里。中央区域仍然是原生 Codex；任务、代码块、Composer、审批和停止按钮不会被仿制层替换。

> [!IMPORTANT]
> 本项目不是腾讯或 OpenAI 的官方产品，也不包含从 QQ 客户端提取的原图、图标、提示音或其他专有资源。仓库中的正式主题资产均为原创或代码绘制。皮肤依赖 Codex Desktop 的内部 DOM，Codex 更新后可能需要同步适配。

## 能做什么

- 复刻 1448 × 1085 参考画面的 48 px 标题栏、57 px 主工具栏、320 / 自适应 / 270 px 三栏和 48 px 状态栏。
- 把现有 Codex 主界面嵌入中栏；只读取页面标题和少量任务导航文本，不读取或上传会话正文。
- Windows 与 macOS 使用相同的 `install / start / status / doctor / verify / restore / uninstall / purge` 生命周期。
- 安装默认 `--no-launch`；不会在安装时关闭或重启你正在使用的 Codex。
- 只连接 `127.0.0.1`，拒绝远程 WebSocket、普通网页、DevTools 页和不符合 Codex 指纹的页面。
- 不修改 `app.asar`、WindowsApps、macOS `.app` 包、代码签名或系统完整性保护。

## 一句话交给 Codex 安装

把以下文字和仓库链接发给 Codex：

```text
请阅读这个仓库的 INSTALL_WITH_CODEX.md，确认当前系统和官方 ChatGPT Desktop（Codex 视图）身份，
先执行 doctor 和安装 dry-run；结果通过后再执行 install --no-launch，最后 verify。
不要修改 app.asar 或应用签名，不要替我启动或重启 Codex。
仓库：https://github.com/rrrrrredy/Codex-skin
```

当前仓库是公开仓库，任何人都可以读取、审查和克隆。公开链接只解决源码获取，不会绕过目标电脑上的 `doctor`、dry-run、用户确认、应用身份校验或签名检查。

完整代理安装契约见 [INSTALL_WITH_CODEX.md](INSTALL_WITH_CODEX.md)。

## 手动安装

先克隆仓库。以下命令部署受管 release、状态和启动器，但不启动 Codex，也不应用皮肤。

### Windows 10/11

要求：Windows 10 17763+（x64/arm64）、Microsoft Store 版官方 ChatGPT Desktop（包身份仍为 `OpenAI.Codex`，包含 Codex 视图）和 Windows PowerShell 5.1。运行时使用官方应用随附的可执行文件作为 Node，不要求全局安装 Node。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 doctor
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 install --dry-run --no-launch
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 install --no-launch
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 verify
```

需要启用时：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 start
```

### macOS 14+

要求：安装在 `/Applications/ChatGPT.app` 或 `~/Applications/ChatGPT.app` 的官方签名 ChatGPT Desktop；旧版 `/Applications/Codex.app` 与 `~/Applications/Codex.app` 继续作为兼容候选。安装器检查 bundle ID `com.openai.codex`、Team ID `2DC432GLL2` 和严格代码签名，并使用 Info.plist 指定的应用可执行文件运行 Node 入口。

```bash
./install.sh doctor
./install.sh install --dry-run --no-launch
./install.sh install --no-launch
./install.sh verify
```

需要启用时：

```bash
./install.sh start
```

## 恢复和卸载

`restore` 只移除当前页面的皮肤和后续导航 hook，不关闭或重启 Codex；现有本机 CDP listener 会保留到你正常退出该 Codex 进程。`uninstall` 先恢复，再移除启动器和受管引擎；`purge` 还会删除本项目管理的状态与日志，需要双重确认。

```powershell
# Windows
.\install.ps1 status
.\install.ps1 restore
.\install.ps1 uninstall
.\install.ps1 purge --yes --confirm PURGE-CODEX-QQ-SKIN
```

```bash
# macOS
./install.sh status
./install.sh restore
./install.sh uninstall
./install.sh purge --yes --confirm PURGE-CODEX-QQ-SKIN
```

## 本地视觉预览

预览应用不会连接或修改 Codex，适合审查皮肤结构和交互。

```bash
corepack enable
pnpm install --frozen-lockfile
pnpm dev
```

质量检查：

```bash
pnpm release:check
```

本仓库不依赖 GitHub Actions。发布检查在开发机器本地执行；实际安装时，目标电脑上的 Codex 仍必须依次运行 `doctor`、`install --dry-run --no-launch`、`install --no-launch` 和 `verify`。这样验证的是目标电脑上的真实官方应用身份与安装结果，而不是云端 Runner 的模拟环境。

正式主题的双平台渲染夹具还会逐项点击审批、附件和模型菜单，并检查代码复制、工具停止、图片、上下文和停止生成等代表性原生控件可见。该夹具证明 QQ 装饰层不会遮挡这些控件，但不能代替真实 Codex 版本和真实 macOS 窗口的最终 smoke test。当前证据与未闭环边界见 [本地验证记录](docs/LOCAL-VERIFICATION.md)。研究依据见 [QQ 2000–2010 视觉谱系报告](docs/research/QQ-2000-2010-visual-research.pdf)，安全边界见 [SECURITY.md](SECURITY.md)，实现结构见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)。

## 当前兼容策略

外置注入比修改安装包更容易恢复，但它仍然依赖 ChatGPT Desktop 中 Codex 视图的页面结构。每次桌面应用更新后先运行 `doctor` 和 `verify`；识别失败时启动器会拒绝注入，而不是猜测目标。macOS 安装器已经对当前官方 `ChatGPT.app` 身份建立严格 allowlist 并通过静态与契约测试，但当前版本是在 Windows 主机上开发，首次 macOS 实机执行仍应先使用 `--dry-run`。

## License

代码和原创资产使用 [MIT License](LICENSE)。产品名称和商标归各自权利人所有。
