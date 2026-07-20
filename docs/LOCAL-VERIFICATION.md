# 本地验证记录

记录日期：2026-07-20

本项目不把 GitHub Actions 作为安装或发布前提。质量证据由两层组成：

1. 开发机器上的确定性构建、测试和视觉检查。
2. 每台目标电脑安装前后的官方应用身份检查、dry-run 与完整性验证。

## 已完成的开发机验证

开发主机：Windows

- 当前源码分别执行 `pnpm format:check`、`pnpm build`、`pnpm test` 和 `pnpm test:e2e`：
  - Prettier 格式检查通过。
  - TypeScript 与 Vite 生产构建通过。
  - Vitest UI：4/4 通过。
  - Node core/platform：41/41 通过。
  - Playwright：7 通过，3 项按视口契约跳过。
- 正式主题 harness 在 Windows 与 macOS 两个平台分支均通过，且：
  - 检查代码复制、工具停止、审批允许/拒绝、附件、图片、上下文、模型选择和停止生成可见。
  - 实际点击审批、附件和模型菜单并验证状态变化。
  - 检查装饰层 `pointer-events: none`、原生中栏可交互、body 级原生 portal 位于装饰层之上。
- 1448 px 宽度下原生 Codex 中栏由固定 817 px 改为约 900 px；窗口不超过 1100 px 时优先隐藏 QQ 装饰侧栏，为原生功能保留空间。
- 原生根节点不再强制 `overflow: hidden`，避免嵌套审批、菜单和弹层被皮肤边界裁切。
- Windows 隔离安装器 fixture：42/42 通过。
- PowerShell 项目脚本 parser：4/4 通过。
- `install.sh`、`macos/codex-skin`、`tests/platform/run.sh` 均通过 `bash -n`。
- 1448 × 1085 概念图、交互预览和正式主题截图完成同轮人工比对，账户名为 `Song Luo`。
- QQ 2000–2010 研究 PDF 共 12 页，已完整渲染并抽查封面、中段表格和末页。
- 本机真实执行 `install.ps1 doctor` 通过，识别 Windows 10.0.19045 x64、Windows PowerShell 5.1、官方 AUMID `OpenAI.Codex_2p2nqsd0c76g0!App` 和 ChatGPT 26.715.4045.0。
- 本机真实执行 `install.ps1 install --dry-run --no-launch` 通过，计划部署 91 个文件；`dry_run=true`、`launched=false`，没有安装、启动、关闭或修改本机 ChatGPT Desktop/Codex。

## 尚未替代的真实平台证据

Windows 安装器已在 Windows 隔离 fixture 中执行完整生命周期；当前机器只完成真实 `doctor` 和 dry-run，没有执行 `install`、`verify`、`start`、CDP 注入、`restore` 或 `uninstall`。因此这仍是“当前环境与部署计划可行”的证据，不是真实应用已经成功套用皮肤的证据。

macOS 脚本已完成静态检查、路径/签名契约和合成 fixture 设计，主题的 macOS 视觉分支也已通过 Chromium harness；当前版本仍未在真实 macOS 14+、真实窗口 traffic lights 与官方 `ChatGPT.app` 上执行完整 smoke test。因此，首次 Mac 安装必须先运行：

```bash
./install.sh doctor
./install.sh install --dry-run --no-launch
```

只有两步都成功且用户确认后，安装代理才可继续：

```bash
./install.sh install --no-launch
./install.sh verify
```

## 每台目标电脑的最终门槛

无论开发机测试是否通过，安装代理都必须：

1. 克隆并阅读仓库，不执行远程管道脚本。
2. 验证官方应用身份与平台版本。
3. 先执行 `doctor`。
4. 再执行 `install --dry-run --no-launch` 并向用户报告计划。
5. 获得用户确认后执行 `install --no-launch`。
6. 执行 `verify`。
7. 除非用户另行要求，不运行 `start`，不关闭或重启 Codex。

任何一步失败都必须停止；不得绕过签名、路径、回环地址、受管 release 或页面指纹校验。
