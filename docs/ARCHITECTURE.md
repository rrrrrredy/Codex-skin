# 架构

```text
install.ps1 / install.sh
        │  校验官方应用身份，部署不可变 release
        ▼
platform launcher ──启动──> ChatGPT Desktop / Codex view + loopback CDP
        │                          │
        └── core/cli.mjs ──────────┘
                  │ 发现并验证 Codex 页面
                  ▼
        themes/qq-2006
          ├─ skin.css
          ├─ renderer.js
          └─ assets/*
```

## 分层

- `windows/`：Appx 发现、AUMID 激活、官方包内 Node 选择、Windows 生命周期。
- `macos/`：bundle/signature 校验、`open -na --args` 启动、macOS 生命周期。
- `core/`：无依赖 Node CDP 客户端、目标发现、Codex DOM 指纹、主题加载、注入/移除和状态机。
- `themes/qq-2006/`：受约束的主题清单、CSS、renderer 和原创图片资产。
- `src/`：独立 React/Vite 视觉预览；它不参与实际注入。
- `tests/`：UI、核心安全契约、平台脚本和 Playwright 响应式验收。

## 为什么不改 app.asar

直接修改应用包会破坏可验证性，在 macOS 上会使签名失效，在 Microsoft Store 包上还会触碰受保护目录。当前架构把所有变更放在可删除的用户级目录，并用 `Page.addScriptToEvaluateOnNewDocument` 管理下一次导航的皮肤脚本。`restore` 同时移除当前页面标记和后续导航脚本；它不会关闭或重启应用，因此 CDP listener 会保留到用户正常退出该进程。

## 失败原则

系统在身份、端口、路径、主题哈希或 DOM 指纹不确定时 fail closed。它不会把“看起来像 Electron”当作 Codex，也不会自动扩大端口监听范围或绕过签名检查。
