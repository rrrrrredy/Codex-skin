# 架构

Codex 2006 是一个轻量皮肤，不是 Codex 的替代客户端。

```text
install.ps1 / install.sh
        │  身份、签名、路径、版本与 release 校验
        ▼
platform launcher ──显式 start──> 官方 ChatGPT Desktop / Codex 视图
        │                                  │
        └──── core/cli.mjs + loopback CDP ─┘
                           │ 验证唯一原生 root
                           ▼
                   themes/qq-2006
                   ├─ renderer.js：只标注语义角色
                   ├─ skin.css：只改视觉与布局
                   └─ assets/*：原创装饰图片
```

## 纯皮肤不变量

1. 原生 Codex 是唯一交互层。主题 renderer 不创建 `button`、链接、输入框或菜单，也不注册点击事件。
2. renderer 只给现有原生控件增加 `data-codex-skin-*` 视觉标记；发送、审批、设置、终端、Browser 等动作仍由 Codex 自己处理。
3. QQ 标题、右侧角色卡和状态栏是 `aria-hidden`、`pointer-events:none` 的装饰层，不冒充窗口按钮或功能入口。
4. 系统最小化、最大化、关闭和原生弹窗继续由 Windows/macOS 与 Codex 管理。
5. 不能唯一识别受支持的 Codex root 时整套皮肤 fail closed，并移除已注入样式和装饰 DOM。
6. 正式 release 不包含 React 预览、后台服务、后端、数据库或独立账户系统；只包含启动所需的最小 core、主题、原创资产和平台启动器。

## 运行时分层

- `windows/`：Appx 发现、官方包身份、AUMID、用户级 release 和生命周期。
- `macos/`：bundle、Team ID、codesign、Gatekeeper、用户级 release 和生命周期。
- `core/`：零运行时依赖的 CDP 客户端、目标发现、DOM 指纹、主题加载、注入/移除和状态机。
- `themes/qq-2006/`：受约束的主题清单、语义标注 renderer、CSS 与原创资产。
- `src/`：独立 React/Vite 视觉预览；不参与正式注入，也不是功能证明。
- `tests/`：核心安全契约、平台 fixture、正式主题合成界面矩阵与预览测试。

## 原生控件映射

renderer 从原生 `button`、链接、输入框和 ARIA 控件读取可访问名称，将它们标为导航、设置、审批、附件、模型、终端、Review、Browser、Computer Use 等视觉角色。未识别控件仍保持原生行为与可见性，只使用通用 QQ 控件样式。

原生 `dialog`、menu、listbox 和 popover 只获得外观标记；皮肤不改写它们的定位或 z-index。MutationObserver 会重新验证 root、路由替换和可访问属性变化，同时忽略皮肤自身 DOM，避免刷新循环。

## 为什么不改 app.asar

修改应用包会破坏签名和可恢复性。项目只在用户目录部署可删除的 release，并用 `Page.addScriptToEvaluateOnNewDocument` 管理皮肤。`restore` 会移除当前页面标记和后续导航 hook；它不会替用户关闭或重启应用。

## 失败原则

身份、签名、端口、路径、主题哈希、release 所有权或 DOM 指纹不确定时一律停止。项目不会猜测根节点、扁平化原生 portal 层级、扩大监听地址或绕过平台安全检查。
