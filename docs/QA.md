# QA 与发布门槛

本项目不依赖 GitHub Actions；所有自动化门槛都能在克隆后的工作区运行。

## 自动化门槛

- `pnpm release:check`：格式、构建、UI、core、当前宿主平台的完整 fixture 与 Playwright E2E；它不会把一台 Windows 机器冒充成真实 macOS 主机。
- `pnpm test:core`：真实执行注入 bootstrap，验证唯一 root、root 替换、未知或歧义页面 fail closed、清理与 portal 层级不被改写。
- `pnpm test:platform`：当前宿主平台执行完整隔离生命周期，另一平台执行静态合同检查。发布记录必须另存 Windows fixture 与 `tests/platform/run.sh` 的结果；稳定版仍要求真实双平台 smoke。
- `pnpm test:theme-harness`：正式 `theme.json + renderer.js + skin.css` 的合成原生界面合同。

合成合同覆盖导航、会话、编辑器、Composer、代码复制、模型、附件、审批、终端、Review、Browser、Computer Use、Settings、菜单、模态框、Escape/焦点恢复、窄窗、125% zoom 和 DPR 2。当前清单为 75 个控件（原有 56 个，加上 10 个能力入口和 9 个设置控件），每个控件都必须产生可观察状态变化，不能只检查“看得见”。

能力入口逐项覆盖 Commands、Slash commands、Goal、Plan mode、Attach Google Chrome、Visualizations、Web search、Image generation、Appshots 与 Codex Micro。设置新增覆盖 Theme 选择器、Invite、快捷键搜索、网站 allow/block、系统权限入口、Custom instructions、记忆管理和 Unarchive。测试同时要求 75 个 ID 的 `data-codex-skin-role` 全部显式匹配专门角色或 `generic`/`select`/`search`/`composer-input`，并最终全部带有 `data-interacted="true"`。

Playwright 固定使用 2 个 worker：75 控件的正式主题合同与预览共用同一台本地 Vite 服务时，更多并发会让页面加载争抢资源并制造与产品逻辑无关的超时。单测上限仍保持 30 秒，不通过放宽 timeout 掩盖慢交互。

## 皮肤不变性

对每个合同控件，启用皮肤后必须同时满足：

- 仍存在且可见；
- 可命中、可点击或可输入；
- 可访问名称和原生事件处理没有被皮肤替换；
- Tab/Shift+Tab、Enter 和 Escape 路径可用；
- menu、dialog、popover 不被裁切或压到装饰层后面；
- 窄窗与高缩放时主要任务仍能完成。

正式 renderer 自身不得创建交互控件或注册业务事件。这个静态约束与浏览器合同同时通过，才能证明“QQ 只是皮肤”。

## 证据等级

| 等级               | 能证明                                                             | 不能证明                                          |
| ------------------ | ------------------------------------------------------------------ | ------------------------------------------------- |
| 单元/合成浏览器    | 主题安全边界、语义映射、代表性原生控件不变性、响应式几何           | 当前官方 Codex 的完整 DOM、系统窗口和账号灰度能力 |
| 平台 fixture       | 安装器的路径、身份、恢复和清理逻辑                                 | Store/App bundle 的真实签名与桌面生命周期         |
| 真实 Windows/macOS | 官方应用身份、完整 install/start/restore/uninstall、系统窗口与截图 | 未来版本或所有账号功能开关                        |

因此合成测试通过只能发布 Beta，不能替代真实双平台 smoke。

## 稳定版门槛

1. 在独立 Windows 测试机完成 `doctor → dry-run → install --no-launch → verify → start → 原生功能 smoke → restore → uninstall`。
2. 在真实 macOS 14+ Apple Silicon 主机完成同一流程。
3. 记录应用版本、包/bundle 身份、脱敏日志、前后文件清单、端口状态和产品截图。
4. 对 Settings、审批、Composer、附件、模型、终端、Review、Browser 与 Computer Use 做真实交互抽样。
5. 三个独立子 agent 分别审查原生控件不变性、安装/恢复安全、视觉/无障碍；任何 P0/P1 或缺失证据都阻断稳定版。
6. 创建不可变 tag、GitHub Release 和 SHA-256 清单；Actions 恢复额度后只作为额外 CI。

当前执行证据和仍未闭环项见 [LOCAL-VERIFICATION.md](LOCAL-VERIFICATION.md)。
