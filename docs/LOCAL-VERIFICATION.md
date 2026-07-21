# 本地验证记录

记录日期：2026-07-21

本项目不把 GitHub Actions 作为安装或发布前提。质量证据由两层组成：

1. 开发机器上的确定性构建、测试和视觉检查。
2. 每台目标电脑安装前后的官方应用身份检查、dry-run 与完整性验证。

## 本轮已确认的开发机证据

开发主机：Windows

- `pnpm test:core`：66/66 通过（exit 0）。覆盖受信任文档策略、编码 traversal 与异常 app URL、Windows 路径大小写、唯一 Codex root、导航后的逐文档复核与完整 remove、应用/移除竞争、持久 hook 清理、原生 portal 层级、hidden/opacity/content-visibility/零尺寸/离屏 root 失效保护、动态 composer/control 降级清理、editable/label/overlay 重映射和正式主题静态边界。
- Windows 隔离安装器 fixture：92/92 通过。覆盖已标记/未知版本、doctor、零写入 dry-run、no-launch install、verify、篡改修复、restore/uninstall、双确认 purge、fixture 隔离、官方包内 `app.asar` 根绑定、最小受管 payload，以及 CDP absent/present/unknown 三态与异常时保留 enabled/engine 的 fail-closed 恢复；fixture 没有安装或启动本机 Codex。
- 当前 Windows 开发机上的 Node 平台入口：2/2 通过。这个数字只代表该入口自身；完整 macOS fixture 的结论单独记录，也不代表真实 macOS 主机通过。
- Windows 当前受管 release 是 19 个文件的明确清单：3 个平台 launcher/module、11 个 core CLI 实际 import 闭包文件、3 个正式主题文件和 2 个原创资产；不包含 React 预览、测试、研究文档或仓库其余文件。
- macOS 脚本当前定义 18 个文件的明确清单：2 个平台脚本、同一组 11 个 core CLI 实际 import 闭包文件、3 个正式主题文件和 2 个原创资产。Bash 语法、静态清单/非运行时文件排除断言和完整隔离生命周期 fixture 均通过（exit 0）；fixture 在 Windows Git Bash 的临时假应用上执行，覆盖 doctor、零写入 dry-run、no-launch install、verify、篡改修复、CDP absent/untrusted、restore、uninstall 与 purge。它不是在真实 macOS 上安装或启动 Codex 的证据。
- PowerShell 项目脚本语法检查为 0 个 parser error；`install.sh`、`macos/codex-skin`、`tests/platform/run.sh` 通过 `bash -n`。
- 正式主题的 synthetic harness 已覆盖 Windows 与 macOS 两个平台分支，检查：
  - 检查代码复制、工具停止、审批允许/拒绝、附件、图片、上下文、模型选择和停止生成可见。
  - 实际点击审批、附件和模型菜单并验证状态变化。
  - 检查装饰层 `pointer-events: none`、原生中栏可交互、body 级原生 portal 位于装饰层之上。
- 在 1448 px 合成布局中，宿主中栏由固定 817 px 改为约 900 px；窗口不超过 1100 px 时优先隐藏 QQ 装饰侧栏，为原生功能保留空间。
- 主题 CSS 不再对宿主根节点强制 `overflow: hidden`，避免嵌套审批、菜单和弹层被皮肤边界裁切；真实 Codex 窗口仍待 smoke test。
- `docs/screenshots/codex-2006-formal-windows.png`、`docs/screenshots/codex-2006-formal-macos.png` 与 preview 是 synthetic 合成/渲染证据，只用于视觉比对；它们不是运行中 Codex 截图，也不计入真实平台兼容证据。正式主题不提供假窗口、假导航或假交互控件，交互唯一来自原生 Codex DOM。
- QQ 2000–2010 研究 PDF 共 12 页，已完整渲染并抽查封面、中段表格和末页；它只作为较早的视觉研究快照，当前工程边界以更新后的 Markdown 和根目录合同为准。

上述自动化只证明代码、隔离 fixture 和 synthetic 宿主中的合同；它不证明当前官方 Codex 的完整 DOM、账号灰度功能或系统窗口已经通过实机操作。

## 当前官方 Windows 包的只读与零写入证据

本轮在开发机上只执行真实 `doctor`、真实包的只读静态检查和 `install --dry-run --no-launch`；没有安装、启动或注入皮肤。

- 已识别 Microsoft Store 包 `OpenAI.Codex_26.715.7063.0_x64__2p2nqsd0c76g0`，AUMID 为 `OpenAI.Codex_2p2nqsd0c76g0!App`，Store 类型与包状态均为 `Store / Ok`。
- `doctor` 返回 `ok=true`。应用版本为 `26.715.7063.0`，`version_certified=false`，表示该版本尚无皮肤实机兼容证据；它产生 warning，但官方包身份、状态、manifest/AUMID 和 executable 硬检查均通过。
- `doctor` 中 `managed_release` 与 `cdp_endpoint` 是可选未满足项：皮肤尚未安装，Codex 也未由皮肤启动。这两项不能被解读成已安装或已启用。
- 精简受管 payload 前执行的 `install --dry-run --no-launch` 返回 `ok=true`、`dry_run=true`、`launched=false`、`app_verified=true`。它证明当次检查没有启动应用且官方包身份通过，但旧部署计划已被 19 文件最小清单取代；旧 file count 与 tree 摘要不作为当前证据。发布 commit 仍需重新执行真实 dry-run，并在仓库外记录与该 commit 对应的摘要。
- 受管根 `%LOCALAPPDATA%\CodexQQSkin` 在 `doctor` 和 dry-run 前后都不存在，证明这两次检查没有部署 release、launcher、状态或日志。
- 对官方包 `app\resources\app.asar` 的只读字符串检查发现 `app-shell-left-panel` 7 次、`composer-surface-chrome` 9 次、`main-surface` 402 次。这只说明当前归档包含这些构建字符串，不证明运行时 DOM 一定出现、唯一或可注入。

## 尚未替代的真实平台证据

Windows 安装器已在隔离 fixture 中执行完整生命周期；当前机器只有上述真实 `doctor`、只读包检查和精简前 dry-run，没有执行真实 `install`、`verify`、`start`、CDP 注入、`restore`、`uninstall` 或 `purge`。因此现有 Windows 实机证据只证明“官方包身份可识别，较早 dry-run 零写入”；当前 19 文件计划仍须在发布 commit 上重新 dry-run，也不证明皮肤已成功套用或所有原生功能可用。

macOS 脚本已通过 Bash 语法、18 文件最小清单的静态契约和完整隔离生命周期 fixture；该 fixture 只返回整体 exit 0，不虚构逐条计数。当前版本仍未在真实 macOS 14+、真实窗口 traffic lights 与官方 `ChatGPT.app` 或 `Codex.app` 上执行生命周期或原生功能 smoke test；两个候选同时存在时脚本会拒绝猜测并要求 `--app-bundle PATH`。因此，首次 Mac 安装必须先运行：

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
2. 验证官方应用身份并记录平台与应用版本。
3. 先执行 `doctor`。
4. 再执行 `install --dry-run --no-launch` 并向用户报告计划。
5. 获得用户确认后执行 `install --no-launch`。
6. 执行 `verify`。
7. 除非用户另行要求，不运行 `start`，不关闭或重启 Codex。

任何硬检查失败都必须停止；`version_certified=false` 只表示该版本尚未完成兼容性实测，需向用户报告 warning，但不得借此绕过签名/Gatekeeper、路径、回环地址、listener 进程归属、受管 release 或页面指纹校验。

## 真实主机证据清单

每个平台、每个准备标记为“已实测”的版本都应保留一套脱敏证据包；建议文件名稳定为：

1. `00-source.txt`：仓库 URL、commit、tag（如有）、干净工作树状态与源码归档 SHA-256。
2. `10-doctor.json`：系统版本/架构、官方应用路径或 PFN/AUMID、应用与 build 版本、Windows Store/Ok 状态，或 macOS bundle/signature Identifier、Team ID、codesign 与 Gatekeeper 结果。
3. `20-install-dry-run.json`：`dry_run=true`、`launched=false`、受管根路径、release tree SHA-256 与文件数；同时保存“执行前无写入”的目录快照。
4. `30-install.json` 与 `40-verify.json`：`install --no-launch` 和 verify 结果、安装后目录/marker/launcher 快照；证明没有启动 Codex。
5. `50-start.json`：只在专用验收主机经明确授权后执行；保存 `127.0.0.1` listener、端口进程 executable 归属、页面指纹和 core 结果。WebSocket URL 必须脱敏。
6. `60-native-smoke.md` 与截图：真实窗口、当前账户/Codex 视图能力、原生导航、Composer、审批、附件、模型菜单、代码复制、停止工具/生成均可用；明确区分真实截图与 synthetic 合成图。
7. `70-restore.json`：皮肤与导航 hook 已撤下；随后正常退出 Codex，并用 `71-port-closed.txt` 证明 CDP listener 消失。脚本不代替用户结束进程。
8. `80-uninstall.json` / `90-purge.json`：仅受管 launcher/engine 被删除、诊断状态先保留、双确认 purge 后受管状态根消失；官方应用包和用户数据前后不变。

日志不得包含访问令牌、未脱敏 WebSocket URL、对话正文或其他用户内容。fixture 的 `Fixture`/`fixture-only` receipt、Chromium harness 和 synthetic 截图只能进入“开发证据”，不能替代上述真实主机证据。

## 稳定版门槛

当前结论：**Hold stable release；只可标记实验版候选。** 满足以下条件后才能建立稳定 tag/release：

- Windows 当前官方版本在真实 Microsoft Store 应用上完成上述全链路，至少覆盖 x64；arm64 若未实测必须在兼容表中明确未验。
- macOS 当前官方版本在真实、Gatekeeper 接受的官方应用上完成 Apple Silicon 全链路，并检查原生 traffic lights；Intel 若未实测必须明确未验。
- 至少一次桌面应用更新回归证明：未知官方版本会显示“未实测” warning，但仍完整执行身份、listener、文档和 DOM 硬检查；旧皮肤可安全 restore；只有真实 smoke 通过后才把该版本标记为已实测。
- 真实账户具备要展示的 Codex 原生视图/审批/附件/模型能力；没有该功能开关时，不用 synthetic 控件冒充。
- 发布 commit、源码归档摘要、双平台证据包和已知限制相互对应。GitHub Actions 不是门槛，也不能替代这些真实主机证据。
