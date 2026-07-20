# QA 与发布门槛

发布前在受信任的开发机器本地执行以下门槛；本项目不要求 GitHub Actions：

- `pnpm release:check`（聚合格式、构建、单元/平台和 E2E）
- `pnpm build`
- `pnpm test`（UI、core、跨平台静态契约和当前主机的隔离生命周期）
- `pnpm test:e2e`（1448 × 1085 桌面与窄屏抽屉）
- Windows `doctor`、`install --dry-run --no-launch`、隔离 fixture 安装、`verify`
- macOS 对应流程（正式标记 macOS 实机支持前）
- 主题 assets 的 SHA-256 和 magic-byte 校验
- UI 与正式主题中锁定文案的自动化断言
- 最新 1448 × 1085 截图与概念图同轮人工检查

视觉比对点：标题栏高度与控件、六项工具栏、320/270 两侧栏、中栏代码块/Composer、右侧原创机器人与人物、底部安全状态栏。允许的差异只包括原创图形替换、当前 Codex 原生中栏 DOM 和不同平台窗口控制语义。

目标电脑仍是最终验收环境。安装代理必须遵循 `doctor → install --dry-run --no-launch → install --no-launch → verify`，任一步失败即停止，不得以本地测试记录代替目标机身份校验。当前执行结果见 [LOCAL-VERIFICATION.md](LOCAL-VERIFICATION.md)。
