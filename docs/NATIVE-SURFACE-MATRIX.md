# Codex 原生功能面覆盖矩阵

本文件回答一个狭窄问题：QQ 2006 皮肤怎样在不复制 Codex 业务逻辑的前提下，让当前原生功能、设置和弹层继续显示并可操作。

清单于 2026-07-21 对照以下官方页面整理：

- [Features](https://learn.chatgpt.com/docs/features)
- [Settings](https://learn.chatgpt.com/docs/reference/settings)
- [Codex environments](https://learn.chatgpt.com/docs/environments/modes)
- [Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security)

这些页面会随产品更新。本矩阵是版本化审计记录，不是对未来界面的永久保证。

## 四层覆盖含义

| 标记     | 含义                                                                                                                                                 |
| -------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| 专门映射 | `renderer.js` 根据可访问名称和结构增加稳定的 `data-codex-skin-role`，只为需要差异化视觉语义的原生控件服务。                                          |
| 通用透传 | 受信任 Codex root 内被枚举到的可交互原生控件会获得 `data-codex-skin-control="true"` 和通用 QQ 控件外观；事件、状态、焦点与业务逻辑仍完全属于 Codex。 |
| 合成验证 | Playwright fixture 中有同名或明确的代表性交互，验证可点击、可聚焦、状态可变化且不会被装饰层遮挡。合成验证不是 Codex 实机证明。                       |
| 实机验证 | 真实 Windows/macOS Codex 宿主中的安装、启动和人工 smoke test。当前任务明确不在本机安装，因此所有逐项实机结论仍为待验。                               |

纯皮肤不变性是底线：皮肤不创建 `button`、链接、输入框或菜单，不监听原生控件事件，不重做任何 Codex 功能。没有专门角色的功能并非“未支持”，而是由通用透传保留，避免把易变化的产品文案写成业务路由。

## 主导航与 Add 菜单

| 官方入口                                    | 视觉映射                                         | 合成验证                     | 实机             |
| ------------------------------------------- | ------------------------------------------------ | ---------------------------- | ---------------- |
| New chat                                    | `nav-new` 专门映射                               | 新建会话入口                 | 待 Windows/macOS |
| Scheduled / Plugins / Sites / Pull requests | 对应 `nav-*` 专门映射                            | 四个导航入口逐项可点击       | 待 Windows/macOS |
| Pinned / Projects / Chats                   | Projects、Chats 专门映射；Pinned 内容通用透传    | 项目、会话、置顶与归档       | 待 Windows/macOS |
| Files and folders                           | `attachment` 专门映射                            | 文件附件入口                 | 待 Windows/macOS |
| Attach Google Chrome                        | `browser` 专门映射适用于明确 Chrome/Browser 动作 | 无同名 fixture               | 待 Windows/macOS |
| Goal                                        | 通用透传                                         | 无同名 fixture               | 待 Windows/macOS |
| Plan mode                                   | 通用透传                                         | 无同名 fixture               | 待 Windows/macOS |
| Plugins 列表中的具体插件                    | 通用透传；不把动态插件名写死在皮肤里             | Plugins 导航入口为代表性验证 | 待 Windows/macOS |

## 官方 Workflows

| 官方功能           | 视觉映射                             | 合成验证                                        | 实机             |
| ------------------ | ------------------------------------ | ----------------------------------------------- | ---------------- |
| Projects and chats | `nav-projects`、`nav-chats` 专门映射 | 项目、会话入口与置顶/归档状态                   | 待 Windows/macOS |
| Sites              | `nav-sites` 专门映射                 | Sites 导航入口                                  | 待 Windows/macOS |
| Visualizations     | 通用透传                             | 无同名 fixture；通用按钮/弹层契约覆盖布局与焦点 | 待 Windows/macOS |
| Scheduled tasks    | `nav-scheduled` 专门映射             | 定时任务导航入口                                | 待 Windows/macOS |
| Long-running work  | 通用透传；停止动作映射为 `stop`      | 工具运行、停止、长任务状态                      | 待 Windows/macOS |
| Notifications      | 通用透传                             | Notifications 设置开关                          | 待 Windows/macOS |
| Pets               | 通用透传                             | Pets 设置入口                                   | 待 Windows/macOS |
| Codex Micro        | 通用透传                             | 无同名 fixture                                  | 待 Windows/macOS |

## 官方 Capabilities

| 官方能力         | 视觉映射                                          | 合成验证                                       | 实机             |
| ---------------- | ------------------------------------------------- | ---------------------------------------------- | ---------------- |
| Browser          | `browser` 专门映射；原生 dialog/portal 透传       | 站点授权、截图、关闭、Escape                   | 待 Windows/macOS |
| Computer use     | `computer-use` 专门映射；原生 modal/backdrop 透传 | 本次授权、关闭、Escape                         | 待 Windows/macOS |
| Plugins          | `nav-plugins` 专门映射                            | Plugins 导航入口                               | 待 Windows/macOS |
| Web search       | 通用透传                                          | 无同名 fixture                                 | 待 Windows/macOS |
| Image generation | `image` 专门映射适用于明确图片动作                | 无同名生成 fixture；图片输入只验证同一视觉角色 | 待 Windows/macOS |
| Image inputs     | `image` 专门映射                                  | 添加图片、可见状态 chip                        | 待 Windows/macOS |
| Appshots         | 通用透传                                          | 无同名 fixture                                 | 待 Windows/macOS |
| Chrome extension | 通用透传；Browser 设置可使用 `browser` 角色       | Browser 设置入口为代表性验证                   | 待 Windows/macOS |
| Work with files  | `attachment` 专门映射                             | 文件、文件夹语义由附件入口代表性验证           | 待 Windows/macOS |

## 官方 Settings

设置面板本身由 `settings` 入口和原生 dialog/portal 专门标注。面板内部控件默认走通用透传；Browser 与 Computer Use 等可识别动作还会获得相应专门角色。皮肤不读取或修改任何偏好值。

| 官方设置                | 视觉映射                                       | 合成验证                             | 实机             |
| ----------------------- | ---------------------------------------------- | ------------------------------------ | ---------------- |
| General                 | 通用透传                                       | General 行可点击并更新合成状态       | 待 Windows/macOS |
| Profile                 | 通用透传                                       | Profile 行可点击                     | 待 Windows/macOS |
| Keyboard shortcuts      | 通用透传；搜索框/可编辑控件按原生结构标注      | Keyboard shortcuts 行可点击          | 待 Windows/macOS |
| Notifications           | 通用透传                                       | 通知开关可切换                       | 待 Windows/macOS |
| Appearance              | 通用透传                                       | 主题开关可切换，且是设置弹层初始焦点 | 待 Windows/macOS |
| Pets                    | 通用透传                                       | Pets 行可点击                        | 待 Windows/macOS |
| Browser                 | 可识别入口映射为 `browser`                     | Browser 权限行可点击                 | 待 Windows/macOS |
| Computer Use            | 可识别入口映射为 `computer-use`                | Computer Use 权限行可点击            | 待 Windows/macOS |
| Personalization         | 通用透传                                       | Personalization 行可点击             | 待 Windows/macOS |
| Suggested prompts       | 通用透传                                       | Suggested prompts 行可点击           | 待 Windows/macOS |
| Memories                | 通用透传                                       | Memories 行可点击                    | 待 Windows/macOS |
| Archived chats          | 通用透传；不会误标成侧栏 `nav-chats`           | Archived chats 行可点击              | 待 Windows/macOS |
| Pop out / Always on top | 原生窗口和系统窗口控件透传，皮肤不仿造窗口按钮 | Pop out / Always on top 行可点击     | 待 Windows/macOS |

## Codex 运行环境

| 模式     | 视觉映射                        | 合成验证                 | 实机             |
| -------- | ------------------------------- | ------------------------ | ---------------- |
| Local    | 原生 `select`/combobox 通用映射 | 运行环境选择器包含 Local | 待 Windows/macOS |
| Worktree | 原生 `select`/combobox 通用映射 | 选择 Worktree 并检查状态 | 待 Windows/macOS |
| Cloud    | 原生 `select`/combobox 通用映射 | 选择 Cloud 并检查状态    | 待 Windows/macOS |

## 审批与安全面

| 官方面                         | 视觉映射                           | 合成验证                                                  | 实机             |
| ------------------------------ | ---------------------------------- | --------------------------------------------------------- | ---------------- |
| 批准一次 / 允许                | `approval-allow` 专门映射为主操作  | 允许一次路径                                              | 待 Windows/macOS |
| 拒绝                           | `approval-deny` 专门映射为危险操作 | 拒绝路径                                                  | 待 Windows/macOS |
| Auto-review 状态               | 通用透传                           | Review 面板与状态变化是代表性验证，不冒充真实 Auto-review | 待 Windows/macOS |
| Sandbox mode / approval policy | 通用透传；皮肤不改变安全策略       | fixture 不执行真实命令或改配置                            | 待 Windows/macOS |
| Network controls               | 通用透传；皮肤不授予网络权限       | fixture 仅模拟 localhost 授权文案，不发网络请求           | 待 Windows/macOS |
| 系统权限窗                     | 系统原生；不注入、不重绘           | 不在浏览器 fixture 内伪造                                 | 待 Windows/macOS |

## 合成场景与强制断言

`tests/e2e/theme-harness.spec.ts` 加载正式 `qq-2006` 主题和 `tests/e2e/native-surface-fixture.ts`。fixture 中的 `native-*` 类名只表示“宿主拥有的合成面”，不是 OpenAI 的真实选择器或内部实现。

| 场景                      | 目的                                                      |
| ------------------------- | --------------------------------------------------------- |
| Windows 分支，1448 × 1085 | QQ 标题栏、右侧装饰、原生工作区和全量合成交互             |
| macOS 分支，1448 × 1085   | macOS 平台分支和相同的不变性契约                          |
| 720 × 760 窄窗            | 装饰栏收起、导航抽屉、portal/modal 边界和无横向溢出       |
| 125% CSS zoom，DPR 2      | 高像素密度下控件、环境/模型选择器和 Settings modal 可操作 |

强制规则：

- 每个合成交互元素声明唯一 `data-contract-control`，清单必须完全相等。
- 每个控件必须产生可观察状态变化，最终带有 `data-interacted="true"`。
- 主题只标注宿主控件和产品面；测试要求不存在皮肤创建的窗口、导航或 Composer 控件。
- 键盘覆盖 Tab、portal 初始焦点、Escape 关闭和焦点返还。
- body 级弹层必须高于 QQ 装饰、不被原生 root 裁切，并完整位于视口内。
- 控制台错误、页面错误、未识别/多重原生 root 都使契约失败。

## 明确不证明

- 不证明 fixture 文案、DOM 或选择器与某个 Codex 版本一一相同。
- 不证明真实 Electron、NSWindow、Windows App SDK、文件选择器或系统权限窗可用。
- 不执行真实命令、网络请求、Browser、Computer Use、Git 操作、安装或应用启动。
- 不把“合成通过”写成“Windows/macOS 实机通过”。
- 官方清单新增项目后，必须重新审查本矩阵；通用透传可降低失效范围，但不能替代版本化实机验收。
