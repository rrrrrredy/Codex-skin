# QA 与发布门槛

发布前必须同时满足：

- `pnpm release:check`（聚合格式、构建、单元/平台和 E2E）
- `pnpm build`
- `pnpm test`（UI、core、Windows/macOS 平台契约）
- `pnpm test:e2e`（1448 × 1085 桌面与窄屏抽屉）
- Windows `doctor`、`install --dry-run --no-launch`、隔离 fixture 安装、`verify`
- macOS 对应流程（正式标记 macOS 实机支持前）
- 主题 assets 的 SHA-256 和 magic-byte 校验
- UI 与正式主题中锁定文案的自动化断言
- 最新 1448 × 1085 截图与概念图同轮人工检查

视觉比对点：标题栏高度与控件、六项工具栏、320/270 两侧栏、中栏代码块/Composer、右侧原创机器人与人物、底部安全状态栏。允许的差异只包括原创图形替换、当前 Codex 原生中栏 DOM 和不同平台窗口控制语义。
