# Changelog

## 1.0.0 — 2026-07-22

- 冻结轻量级 Codex QQ 2006 视觉与布局合同；Codex 原生 DOM 继续作为唯一交互与业务层。
- 75 项合成原生控件合同全部具备明确角色与可观察交互，覆盖 10 项能力入口和 9 项 Settings 代表项。
- Windows 与 macOS 统一提供 `doctor / install / start / status / verify / restore / uninstall / purge`，安装默认不启动 Codex。
- 完成本地 `release:check`、Windows 与 macOS 隔离生命周期 fixture、Windows 官方包只读 `doctor`/零写入 dry-run，以及独立对抗性审查。
- 本版本没有在真实目标 Windows/macOS 电脑上执行安装、启动或原生 UI smoke；“1.0.0”表示源码、主题合同与安装器接口稳定，不表示任何 Codex 客户端版本已经实机认证。

## 0.1.0 — 2026-07-20

- 首个 clean-room QQ 2006 Classic Blue 主题。
- Windows 与 macOS 外置安装、启动、检查、恢复、卸载和清除流程；支持新版 ChatGPT Desktop 中的 Codex 视图。
- 仅回环 CDP 客户端、Codex 页面指纹、主题资源校验和原子会话状态。
- React/Vite 交互预览、响应式侧栏和跨层测试。
- QQ 2000–2010 横纵视觉研究报告与设计选择记录。
- 发布验收采用本地 `release:check` 与目标机 doctor/dry-run/verify，不依赖 GitHub Actions。
