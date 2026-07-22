# 本地验证记录

记录日期：2026-07-22

本项目不把 GitHub Actions 作为安装或发布前提。质量证据由两层组成：

1. 开发机器上的确定性构建、测试和视觉检查。
2. 每台目标电脑安装前后的官方应用身份检查、dry-run 与完整性验证。

## 本轮已确认的开发机证据

开发主机：Windows

- `pnpm test:core`：69/69 通过（exit 0）。覆盖受信任文档策略、编码 traversal 与异常 app URL、Windows 路径大小写、唯一 Codex root、导航后的逐文档复核与完整 remove、应用/移除竞争、持久 hook 清理、原生 portal 层级、hidden/opacity/content-visibility/零尺寸/离屏 root 失效保护、动态 composer/control 降级清理、editable/label/overlay 重映射、正式主题静态边界，以及 core stdout 的严格公开摘要与敏感值脱敏。
- Windows 隔离安装器 fixture：139/139 通过。覆盖已标记/未知版本、doctor、零写入 dry-run、no-launch install、verify、篡改修复、restore/uninstall、双确认 purge、fixture 隔离、官方包内 `app.asar` 根绑定、最小受管 payload、损坏/缺失状态和 reparse point 失败关闭、启用中的 release 禁止在线替换、core 成功终态与精确公共字段、purge 前 CDP 缺席证明、active / explicitly inactive / unknown 会话三态、stale applied session 在明确无 listener 后写入 inactive tombstone，以及 CDP `ready` / `absent` / `untrusted` 三态、端口占用诊断、`listener_present` 与 HTTP 响应状态分离、模糊网络错误下的两次 OS listener 快照；fixture 没有安装或启动本机 Codex。
- 当前 Windows 开发机上的 Node 平台入口：2/2 通过。这个数字只代表该入口自身；完整 macOS fixture 的结论单独记录，也不代表真实 macOS 主机通过。
- Windows 当前受管 release 是 19 个文件的明确清单：3 个平台 launcher/module、11 个 core CLI 实际 import 闭包文件、3 个正式主题文件和 2 个原创资产；不包含 React 预览、测试、研究文档或仓库其余文件。
- macOS 脚本当前定义 18 个文件的明确清单：2 个平台脚本、同一组 11 个 core CLI 实际 import 闭包文件、3 个正式主题文件和 2 个原创资产。Bash 语法、静态清单/非运行时文件排除断言和完整隔离生命周期 fixture 均通过（exit 0）；fixture 在 Windows Git Bash 的临时假应用上执行，覆盖 doctor、零写入 dry-run、no-launch install、verify、篡改修复、损坏/缺失状态和 symlink 失败关闭、启用中的 release 禁止在线替换、CDP absent/untrusted、stale applied session 安全落 tombstone、restore、uninstall 与 purge。它不是在真实 macOS 上安装或启动 Codex 的证据。
- PowerShell 项目脚本语法检查为 0 个 parser error；`install.sh`、`macos/codex-skin`、`tests/platform/run.sh` 通过 `bash -n`。
- `pnpm test:theme-harness`：4/4 通过（exit 0）。正式主题的 synthetic harness 已覆盖 Windows、macOS、窄窗和 125% zoom/DPR 2 场景，检查：
  - 合同清单包含 75 个控件（原有 56 个、10 个能力入口、9 个设置控件），ID 清单必须完全相等。
  - 逐个操作全部 75 个控件并检查可观察状态，最终逐项断言 `data-interacted="true"`；不是只检查可见性。
  - 逐个断言全部 75 个控件的专门角色或 `generic`/`select`/`search`/`composer-input`，不存在未列明的默认期望。
  - 能力入口覆盖 Commands、Slash commands、Goal、Plan mode、Attach Google Chrome、Visualizations、Web search、Image generation、Appshots 和 Codex Micro。
  - Settings 覆盖 Appearance/Theme、Notifications、General、Profile、Invite、Keyboard shortcuts/search、Pets、Browser、website allow/block、Computer Use、system permissions、Personalization、Custom instructions、Suggested prompts、Memories/manage、Archived chats/Unarchive 和 Pop out。
  - 检查装饰层 `pointer-events: none`、原生中栏可交互、body 级原生 portal 位于装饰层之上。
- `pnpm test:e2e`：9 项通过、5 项按 Playwright 项目配置跳过（exit 0）；跳过项是窄屏项目中不重复运行的桌面主题合同，不是运行失败。
- 在 1448 px 合成布局中，宿主中栏由固定 817 px 改为约 900 px；窗口不超过 1100 px 时优先隐藏 QQ 装饰侧栏，为原生功能保留空间。
- 主题 CSS 不再对宿主根节点强制 `overflow: hidden`，避免嵌套审批、菜单和弹层被皮肤边界裁切；真实 Codex 窗口仍待 smoke test。
- `docs/screenshots/codex-2006-formal-windows.png` 与 `docs/screenshots/codex-2006-formal-macos.png` 是 synthetic 合成/渲染证据，只用于视觉比对；它们不是运行中 Codex 截图，也不计入真实平台兼容证据。正式主题不提供假窗口、假导航或假交互控件，交互唯一来自原生 Codex DOM。
- QQ 2000–2010 研究 PDF 共 12 页，已完整渲染并抽查封面、中段表格和末页；它只作为较早的视觉研究快照，当前工程边界以更新后的 Markdown 和根目录合同为准。

上述自动化只证明代码、隔离 fixture 和 synthetic 宿主中的合同；它不证明当前官方 Codex 的完整 DOM、账号灰度功能或系统窗口已经通过实机操作。

## 当前官方 Windows 包的只读与零写入证据

本轮在开发机上只执行真实 `doctor`、真实包的只读静态检查和 `install --dry-run --no-launch`；没有安装、启动或注入皮肤。

- 开发机上的 Microsoft Store 包在已记录的 `26.715.7063.0` dry-run 后自动更新为 `OpenAI.Codex_26.715.8383.0_x64__2p2nqsd0c76g0`；AUMID 仍为 `OpenAI.Codex_2p2nqsd0c76g0!App`，Store 类型与包状态均为 `Store / Ok`。
- 当前 `26.715.8383.0` 的带摘要只读 `app.asar` 合同已保存；它不包含安装或运行时结论。冻结实现 commit `d5f992428a159f8f2fc6f05c65ae78799fe36b4d` 已在同一官方包上完成真实 `doctor` 与零写入 dry-run，脱敏结构化记录见 [`evidence/windows-d5f9924-doctor-dry-run.json`](evidence/windows-d5f9924-doctor-dry-run.json)。
- 当前默认端口 `127.0.0.1:9229` 已有非 Codex listener，因此候选实测没有使用或接管该端口；它先由 OS 分配并释放 `127.0.0.1:64490`，确认 listener 缺席后再完成 `doctor` 与 dry-run，执行后再次确认 listener 缺席。隔离 fixture 另已证明双平台 `doctor` 会把 `untrusted` 作为必需失败并阻止继续。
- 在冻结实现 commit `d5f992428a159f8f2fc6f05c65ae78799fe36b4d` 上执行真实 `doctor --port 64490`，exit 0，官方 Store 包、版本、架构、PowerShell、可执行入口和 loopback-only 约束均通过；未安装受管 release 与 CDP `absent` 都按 pre-start 可选状态报告。随后执行真实 `install --dry-run --no-launch --port 64490`，返回 `ok=true`、`dry_run=true`、`launched=false`、`app_verified=true`、`file_count=19`，计划 tree SHA-256 为 `83bfbf4294a6978ebf5243682336d135ac6e6550ab9f5050552595b6fd91d126`。受管根在前后均不存在，官方包 PFN 前后未变化。
- 在发布 commit `509d5064cc10e3ed3986160b63eb32f5fa2414b9` 上重新执行真实 `install --dry-run --no-launch`，返回 `ok=true`、`dry_run=true`、`launched=false`、`app_verified=true`、`file_count=19`，计划 tree SHA-256 为 `d3ec83d8f4ac2c4aff9deee8ad7806227b1b53bddd2e65552bc41f401879759f`。应用版本仍为 `26.715.7063.0`，因尚无启用后的真实 DOM smoke，`version_certified=false` 是正确结果。脱敏结构化记录见 [`evidence/windows-509d506-dry-run.json`](evidence/windows-509d506-dry-run.json)。
- 同一 commit 通过 `git archive --format=tar --prefix=Codex-skin-509d506/` 生成 3,665,920 字节源码归档，SHA-256 为 `DCE0218B1BC3A809139297B3D849A8E8E2F1B4678C170E99D2BD980FCB3720C4`；归档保留在开发机临时目录，不进入仓库。该摘要只绑定 `509d506` 的源码，不替代运行时 payload 摘要或平台实机证据。
- 受管根 `%LOCALAPPDATA%\CodexQQSkin` 在上述 `509d506` dry-run 前后都不存在，且输出 `launched=false`，证明该次检查没有部署 release、launcher、状态或日志，也没有启动或注入 Codex。
- 对当前 `26.715.8383.0` 官方包 `app\resources\app.asar` 的只读检查记录了归档的字节数、SHA-256、22 个命中字面量和 11 个未命中的精确拼写；其中 `app-shell-left-panel` 7 次、`composer-surface-chrome` 9 次、`main-surface` 402 次。脱敏记录见 [`evidence/windows-26.715.8383-static-ui-contract.json`](evidence/windows-26.715.8383-static-ui-contract.json)。这只证明带摘要的归档字节包含对应字符串，不证明运行时 DOM 一定出现、唯一、可点击或可注入。

## 尚未替代的真实平台证据

Windows 安装器已在隔离 fixture 中执行完整生命周期；当前机器另有冻结实现 commit `d5f9924` + 官方包 `26.715.8383.0` 的真实 `doctor`、只读包检查和零写入 dry-run，但没有执行真实 `install`、`verify`、`start`、CDP 注入、`restore`、`uninstall` 或 `purge`。这些证据仍不证明皮肤已在真实 Codex 上成功套用或所有原生功能可用。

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

## v1.0.0 发布边界

`v1.0.0` 的稳定范围是源码、主题合同与安装器接口。项目明确取消把真实目标机验证作为本次发布前置条件，因此可以建立稳定 tag/release，但必须同时公开以下限制：

- Windows 当前官方版本尚未在真实 Microsoft Store 应用上完成全生命周期或原生 UI smoke；x64/arm64 均不得标记为已实测兼容。
- macOS 当前官方版本尚未在真实、Gatekeeper 接受的官方应用上完成 Apple Silicon/Intel 全生命周期，也没有真实 traffic lights 证据。
- 桌面应用更新回归、真实账户灰度能力、真实 DOM/AX/portal 和所有原生设置仍未经过目标机验证；synthetic 控件不得冒充这些证据。
- `version_certified=false` 必须继续保留；每台目标电脑仍需执行 `doctor`、dry-run、身份/签名、listener、文档和 DOM 硬检查，任何失败都必须停止。
- 发布 commit、现有 fixture/只读证据和已知限制必须相互对应。GitHub Actions 不是门槛，也没有被使用。

因此，`v1.0.0` 可以称为稳定分发版本，但不能称为“Windows/macOS 实机认证版”或承诺任意 Codex 版本必然可用。
