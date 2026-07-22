# 交给 Codex 的安装契约

这个文件是给另一个 Codex 任务读取的。目标是安全地安装 Codex 2006 启动器，而不是直接改写正在运行的 ChatGPT Desktop/Codex 应用。

## 必须遵守

1. 先完整阅读 `README.md`、`SECURITY.md` 和对应平台脚本；不要盲目执行远程管道命令。
2. 仓库应先克隆到本地临时或项目目录。私有仓库必须使用用户已有的 GitHub 授权；不要要求用户粘贴访问令牌。
3. 记录当前仓库 commit，确认工作树没有来源不明的修改。仓库不依赖 GitHub Actions；不能把 Actions 缺失当作跳过本机检查的理由。
4. 首次安装时先运行 `doctor` 验证官方 Codex/ChatGPT Desktop 身份并记录版本，再运行 `install --dry-run --no-launch`，把结构化检查结果、版本 warning（如有）与部署计划摘要给用户看。
5. doctor 和 dry-run 的硬检查都成功后才运行 `install --no-launch`，随后运行 `verify` 检查已部署的受管 release。任一步非零退出、`ok=false` 或 `app_verified=false` 都必须停止。`version_certified=false` 只表示该版本尚未完成兼容性实测，不能用来跳过后续身份、路径或运行时检查。
6. 如果 `doctor` 报告 `cdp_endpoint.state=untrusted`，不得继续、自动结束进程或复用该端口。先报告冲突；经用户确认后选择一个已验证没有 listener 的高位 TCP 端口，用同一个 `--port N` 重新执行 `doctor` 并贯穿后续 `install`、`start`、`status`、`restore` 与 `uninstall`。只有新的 `doctor` 返回 `ok=true` 才能继续。
7. 除非用户随后明确要求，不得运行 `start`，不得关闭、重启或接管当前 Codex。
8. 不得编辑 `app.asar`、WindowsApps、`.app` bundle、签名、系统代理、hosts、防火墙或全局 Node 配置。
9. 不得把 CDP 绑定到 `0.0.0.0`、局域网地址或公网；端口必须仅监听 `127.0.0.1`。
10. 安装失败时停止并报告结构化错误；不得设置 `CODEX_SKIN_PLATFORM_TEST`、传入测试 manifest，或以其他方式绕过身份、签名、Gatekeeper、路径、回环 listener、页面指纹和完整性校验。

## Windows 流程

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 doctor
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 install --dry-run --no-launch
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 install --no-launch
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 verify
```

## macOS 流程

若 `doctor` 返回 `app_ambiguous`，先向用户确认要使用的官方 `ChatGPT.app` 或 `Codex.app`，再给每条命令追加对应的 `--app-bundle PATH`；不得自行猜测。

```bash
./install.sh doctor
./install.sh install --dry-run --no-launch
./install.sh install --no-launch
./install.sh verify
```

## 验收回报

向用户说明：

- 仓库 URL、commit 与工作树状态；
- 识别到的平台、官方应用路径/包身份、应用版本，以及 Windows Store 状态或 macOS Team ID/Gatekeeper 结果；
- `doctor`、dry-run、install、`verify` 的退出状态与关键 JSON 字段；
- 受管 release 路径、tree SHA-256、文件数、安装目录和状态/receipt 文件位置；
- 安装过程中没有启动或重启 Codex；
- 后续启用命令，以及 `restore` / `uninstall` / 双确认 `purge` 命令；
- synthetic 预览或 fixture 不是实机兼容性证据；若还没有该平台真实生命周期证据，必须明确标记为“未经真实目标机验证”，不得声称该平台或客户端版本已经实测兼容。

本仓库当前公开，可直接从上述 URL 读取。若安装的是私有 fork，分享链接不会自动授予读取权限；此时应停止并让用户使用已有 GitHub 授权，不能索要明文访问令牌。
