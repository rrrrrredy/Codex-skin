# 交给 Codex 的安装契约

这个文件是给另一个 Codex 任务读取的。目标是安全地安装 Codex 2006 启动器，而不是直接改写正在运行的 ChatGPT Desktop/Codex 应用。

## 必须遵守

1. 先完整阅读 `README.md`、`SECURITY.md` 和对应平台脚本；不要盲目执行远程管道命令。
2. 仓库应先克隆到本地临时或项目目录。私有仓库必须使用用户已有的 GitHub 授权；不要要求用户粘贴访问令牌。
3. 首次安装时先运行 `doctor` 验证官方 ChatGPT Desktop（含 Codex 视图）身份，再运行 `install --dry-run --no-launch`，把检查结果与部署计划摘要给用户看。
4. doctor 和 dry-run 成功后才运行 `install --no-launch`，随后运行 `verify` 检查已部署的 release。
5. 除非用户随后明确要求，不得运行 `start`，不得关闭、重启或接管当前 Codex。
6. 不得编辑 `app.asar`、WindowsApps、`.app` bundle、签名、系统代理、hosts、防火墙或全局 Node 配置。
7. 不得把 CDP 绑定到 `0.0.0.0`、局域网地址或公网；端口必须仅监听 `127.0.0.1`。
8. 安装失败时停止并报告结构化错误；不得尝试绕过身份校验。

## Windows 流程

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 doctor
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 install --dry-run --no-launch
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 install --no-launch
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 verify
```

## macOS 流程

```bash
./install.sh doctor
./install.sh install --dry-run --no-launch
./install.sh install --no-launch
./install.sh verify
```

## 验收回报

向用户说明：

- 识别到的平台和官方应用身份；
- `doctor`、dry-run、install、`verify` 各自是否成功；
- 实际安装目录和状态文件位置；
- 安装过程中没有启动或重启 Codex；
- 后续启用命令，以及 `restore` / `uninstall` 命令。

私有仓库不会因为分享链接而自动开放。没有仓库读取权限时，停止并让用户授予 GitHub 访问权限，或改用公开 Release。
