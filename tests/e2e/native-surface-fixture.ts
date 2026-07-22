import type { Page } from "@playwright/test";

export const contractControlIds = [
  "toggle-sidebar",
  "open-editor",
  "open-terminal",
  "open-review",
  "open-browser",
  "open-computer",
  "open-settings",
  "more-trigger",
  "nav-new",
  "nav-projects",
  "nav-chats",
  "nav-scheduled",
  "nav-plugins",
  "nav-sites",
  "nav-pull-requests",
  "copy-code",
  "stop-tool",
  "approve-once",
  "deny-command",
  "open-commands",
  "open-slash-commands",
  "add-goal",
  "toggle-plan-mode",
  "attach-chrome",
  "open-visualizations",
  "run-web-search",
  "generate-image",
  "open-appshots",
  "open-codex-micro",
  "composer-input",
  "attach-file",
  "attach-image",
  "attach-context",
  "environment-mode",
  "model-trigger",
  "generation-toggle",
  "model-sol",
  "model-terra",
  "more-pin",
  "more-archive",
  "terminal-run",
  "terminal-clear",
  "terminal-close",
  "review-scope",
  "review-comment",
  "review-stage",
  "review-close",
  "browser-allow",
  "browser-screenshot",
  "browser-close",
  "computer-allow",
  "computer-close",
  "settings-theme",
  "settings-appearance-theme",
  "settings-notifications",
  "settings-general",
  "settings-profile",
  "settings-invite",
  "settings-shortcuts",
  "settings-shortcut-search",
  "settings-pets",
  "settings-browser",
  "settings-site-allow",
  "settings-site-block",
  "settings-computer",
  "settings-system-permissions",
  "settings-personalization",
  "settings-custom-instructions",
  "settings-suggested",
  "settings-memories",
  "settings-memory-manage",
  "settings-archived",
  "settings-unarchive",
  "settings-popout",
  "settings-close",
] as const;

export const nativeSurfaceFixtureMarkup = `<!doctype html>
<html lang="zh-CN">
  <head>
    <meta charset="utf-8" />
    <title>Codex - 优化 KV 读写成本</title>
    <style>
      html, body, #root { width: 100%; height: 100%; margin: 0; }
      body { color: #243449; background: #edf2f7; font: 13px/1.45 Inter, "Segoe UI", "PingFang SC", sans-serif; }
      button, input, textarea, select { font: inherit; }
      button { cursor: pointer; }
      [hidden] { display: none !important; }
      :focus-visible { outline: 3px solid #f2a925; outline-offset: 2px; }
      .native-shell { position: relative; display: grid; grid-template-rows: 58px minmax(0, 1fr) 158px; height: 100%; overflow: hidden; background: #f8fafc; }
      .native-header { display: flex; align-items: center; gap: 10px; min-width: 0; padding: 0 12px; border-bottom: 1px solid #d9e1eb; background: rgba(255,255,255,.97); }
      .native-icon-button, .native-secondary, .native-tool-button, .native-nav-button, .native-menu button, .native-panel button, .native-modal button { min-height: 30px; border: 1px solid #c8d3df; border-radius: 7px; color: #304156; background: #fff; box-shadow: 0 1px 1px rgba(20,45,75,.04); }
      .native-icon-button { flex: 0 0 32px; width: 32px; padding: 0; }
      .native-header-copy { min-width: 118px; flex: 1 1 240px; }
      .native-kicker { display: block; overflow: hidden; color: #718096; font-size: 11px; text-overflow: ellipsis; white-space: nowrap; }
      .native-header h1 { margin: 1px 0 0; overflow: hidden; font-size: 16px; text-overflow: ellipsis; white-space: nowrap; }
      .native-header-actions { display: flex; flex: 0 1 auto; gap: 5px; min-width: 0; overflow-x: auto; padding: 4px 2px; scrollbar-width: thin; }
      .native-secondary { flex: 0 0 auto; padding: 0 9px; white-space: nowrap; }
      .native-workspace { position: relative; display: grid; grid-template-columns: 188px minmax(0, 1fr); min-height: 0; overflow: hidden; }
      .native-sidebar { z-index: 3; min-height: 0; overflow: auto; padding: 10px 8px; border-right: 1px solid #d5dee8; background: #f2f6fa; transition: transform .12s ease; }
      .native-sidebar h2 { margin: 3px 7px 8px; color: #64758a; font-size: 11px; letter-spacing: .05em; text-transform: uppercase; }
      .native-nav { display: grid; gap: 4px; }
      .native-nav-button { width: 100%; padding: 5px 9px; text-align: left; }
      .native-nav-button[aria-current="page"] { border-color: #75a9d7; color: #155f9e; background: #e5f2fd; }
      .native-main { min-width: 0; min-height: 0; overflow: auto; background: linear-gradient(#fbfcfe, #f5f8fc); }
      .native-statusbar { position: sticky; top: 0; z-index: 2; display: flex; flex-wrap: wrap; gap: 7px 14px; padding: 6px 14px; border-bottom: 1px solid #e1e8ef; color: #536579; background: rgba(255,255,255,.94); }
      .native-feed { padding: 14px 18px 18px; }
      .native-message, .native-state-grid { max-width: 760px; margin-inline: auto; }
      .native-message-head { display: flex; align-items: center; gap: 8px; margin-bottom: 7px; color: #1e3450; }
      .native-avatar { display: grid; place-items: center; width: 28px; height: 28px; border-radius: 8px; color: #d9fbff; background: linear-gradient(#347dd3, #1a3f7e); font: 700 11px Consolas, monospace; }
      .native-message p { margin: 6px 0; }
      .native-checklist { display: grid; gap: 6px; margin: 9px 0; padding-left: 20px; }
      .native-checklist li { padding-left: 2px; }
      .native-inline-code { padding: 1px 5px; border: 1px solid #b8cde0; border-radius: 5px; color: #173b67; background: #edf5fc; }
      .native-user-message { margin: 10px 0 0 auto !important; max-width: 78%; padding: 8px 10px; border-radius: 9px; color: #173b67; background: #ddecfa; }
      .native-code { margin-top: 9px; overflow: hidden; border: 1px solid #c9d5e2; border-radius: 8px; background: #f5f8fb; }
      .native-code-head { display: flex; align-items: center; justify-content: space-between; height: 32px; padding: 0 10px; border-bottom: 1px solid #d5dee8; color: #5d6c7e; background: #fff; }
      .native-code-head button { border: 0; color: #356a9c; background: transparent; }
      .native-code pre { margin: 0; padding: 10px 12px; overflow: auto; color: #16375d; background: #edf4fa; }
      .native-state-grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 10px; margin-top: 11px; }
      .native-card { min-width: 0; padding: 10px 11px; border: 1px solid #cbd7e4; border-radius: 9px; background: #fff; box-shadow: 0 2px 8px rgba(28,62,96,.06); }
      .native-card-head { display: flex; align-items: center; gap: 7px; margin-bottom: 6px; }
      .native-card-head strong { flex: 1; }
      .native-running { width: 8px; height: 8px; border-radius: 50%; background: #2d8bda; box-shadow: 0 0 0 3px #dceeff; }
      .native-command { display: block; margin: 5px 0; overflow: hidden; color: #2f4e6f; text-overflow: ellipsis; white-space: nowrap; }
      .native-tool-button { padding: 4px 8px; }
      .native-approval p { min-height: 36px; margin: 4px 0 8px; color: #526275; }
      .native-approval-actions { display: flex; align-items: center; flex-wrap: wrap; gap: 6px; }
      .native-approval .primary { border-color: #2770b9; color: #fff; background: #2f7dc8; }
      .native-approval output { margin-left: auto; color: #237448; font-size: 11px; }
      .native-capabilities { grid-column: 1 / -1; }
      .native-capability-grid { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 6px; }
      .native-capability-grid button { min-width: 0; padding: 6px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
      .native-capabilities output { display: block; margin-top: 8px; color: #237448; }
      .native-composer { position: relative; margin: 0 12px 11px; padding: 8px 10px; overflow: visible; border: 1px solid #b9c8d9; border-radius: 11px; background: #fff; box-shadow: 0 3px 12px rgba(31,61,91,.10); }
      .native-context-states { display: flex; min-height: 24px; gap: 5px; overflow-x: auto; }
      .native-chip { display: inline-flex; align-items: center; flex: 0 0 auto; min-height: 22px; padding: 0 7px; border-radius: 5px; color: #4e6175; background: #eef3f8; }
      .native-composer textarea { display: block; box-sizing: border-box; width: 100%; height: 58px; resize: none; border: 0; outline: 0; color: #243449; background: transparent; }
      .native-composer-tools { display: flex; align-items: center; gap: 6px; overflow-x: auto; border-top: 1px solid #edf1f5; padding-top: 7px; }
      .native-composer-tools button { flex: 0 0 auto; }
      .native-composer-tools select { flex: 0 0 auto; min-height: 30px; border: 1px solid #c8d3df; border-radius: 7px; color: #304156; background: #fff; }
      .native-tool-spacer { flex: 1 0 10px; }
      .native-stop { border-color: #b53b37; color: #fff; background: #c94a44; }
      .native-portal { position: fixed; box-sizing: border-box; color: #243449; background: #fff; box-shadow: 0 14px 38px rgba(21,47,78,.28); }
      .native-menu { right: 24px; bottom: 70px; display: grid; width: min(220px, calc(100vw - 32px)); gap: 4px; padding: 7px; border: 1px solid #aebdcd; border-radius: 9px; }
      .native-menu button { padding: 8px 9px; text-align: left; }
      .native-menu button[aria-current="true"] { color: #155f9e; background: #e8f3fc; }
      .native-panel { top: 128px; right: 18px; bottom: 58px; width: min(510px, calc(100vw - 36px)); overflow: auto; padding: 12px; border: 1px solid #8ea7c0; border-radius: 10px; }
      .native-panel header, .native-modal header { display: flex; align-items: center; gap: 8px; margin-bottom: 10px; }
      .native-panel header h2, .native-modal header h2 { flex: 1; margin: 0; font-size: 16px; }
      .native-panel-actions { display: flex; flex-wrap: wrap; gap: 7px; margin: 9px 0; }
      .native-terminal-output, .native-review-output, .native-browser-output { min-height: 74px; padding: 9px; border-radius: 7px; white-space: pre-wrap; background: #edf4fa; }
      .native-modal-backdrop { position: fixed; inset: 0; background: rgba(15,35,60,.28); }
      .native-modal { top: 50%; left: 50%; width: min(480px, calc(100vw - 32px)); max-height: min(680px, 68vh); overflow: auto; padding: 14px; border: 1px solid #8ea7c0; border-radius: 11px; transform: translate(-50%, -50%); }
      .native-setting-row { display: flex; align-items: center; gap: 10px; justify-content: space-between; margin: 8px 0; padding: 8px; border-radius: 7px; background: #f2f6fa; }
      .native-setting-row input, .native-setting-row select, .native-setting-row textarea { box-sizing: border-box; width: min(250px, 58%); min-height: 30px; border: 1px solid #c8d3df; border-radius: 7px; color: #304156; background: #fff; }
      .native-setting-row textarea { min-height: 52px; resize: vertical; }
      body[data-native-theme="dim"] .native-shell { filter: saturate(.88) brightness(.94); }
      @media (max-width: 1100px) {
        .native-workspace { grid-template-columns: minmax(0, 1fr); }
        .native-sidebar { position: absolute; inset: 0 auto 0 0; width: min(248px, calc(100% - 48px)); border-right: 1px solid #8ea7c0; box-shadow: 10px 0 28px rgba(21,47,78,.22); transform: translateX(-110%); }
        .native-sidebar[data-open="true"] { transform: translateX(0); }
        .native-header-copy { flex-basis: 155px; }
        .native-header-actions { max-width: 58%; }
      }
      @media (max-width: 760px) {
        .native-shell { grid-template-rows: 52px minmax(0, 1fr) 154px; }
        .native-header { padding-inline: 8px; }
        .native-header-copy { min-width: 94px; }
        .native-header-actions { max-width: 48%; }
        .native-state-grid { grid-template-columns: 1fr; }
        .native-capability-grid { grid-template-columns: repeat(2, minmax(0, 1fr)); }
        .native-feed { padding-inline: 10px; }
        .native-composer { margin-inline: 7px; }
        .native-secondary { padding-inline: 7px; }
        .native-panel { top: 104px; right: 8px; bottom: 52px; width: calc(100vw - 16px); }
      }
    </style>
  </head>
  <body>
    <div id="root">
      <main class="native-shell main-surface" role="main">
        <header class="native-header">
          <button aria-controls="native-sidebar" aria-expanded="true" aria-label="切换侧栏" class="native-icon-button" data-contract-control id="toggle-sidebar" type="button">侧栏</button>
          <div class="native-header-copy">
            <span class="native-kicker">任务 · Codex-skin</span>
            <h1>优化 KV 读写成本</h1>
          </div>
          <div class="native-header-actions">
            <button class="native-secondary" data-contract-control id="open-editor" type="button">在编辑器中打开</button>
            <button class="native-secondary" data-contract-control id="open-terminal" type="button">终端</button>
            <button class="native-secondary" data-contract-control id="open-review" type="button">Review</button>
            <button class="native-secondary" data-contract-control id="open-browser" type="button">Browser</button>
            <button class="native-secondary" data-contract-control id="open-computer" type="button">Computer Use</button>
            <button class="native-secondary" data-contract-control id="open-settings" type="button">设置</button>
            <button aria-expanded="false" aria-haspopup="menu" aria-label="更多操作" class="native-icon-button" data-contract-control id="more-trigger" type="button">更多</button>
          </div>
        </header>
        <div class="native-workspace">
          <aside class="native-sidebar" data-open="true" id="native-sidebar">
            <h2>Codex 导航</h2>
            <nav aria-label="Codex 功能" class="native-nav">
              <button class="native-nav-button" data-contract-control id="nav-new" type="button">新建会话</button>
              <button class="native-nav-button" data-contract-control id="nav-projects" type="button">项目</button>
              <button aria-current="page" class="native-nav-button" data-contract-control id="nav-chats" type="button">会话</button>
              <button class="native-nav-button" data-contract-control id="nav-scheduled" type="button">定时任务</button>
              <button class="native-nav-button" data-contract-control id="nav-plugins" type="button">插件</button>
              <button class="native-nav-button" data-contract-control id="nav-sites" type="button">Sites</button>
              <button class="native-nav-button" data-contract-control id="nav-pull-requests" type="button">拉取请求</button>
            </nav>
          </aside>
          <section aria-label="对话" class="native-main">
            <div class="native-statusbar">
              <output aria-live="polite" id="surface-status">会话：优化 KV 读写成本</output>
              <output id="editor-status">编辑器：未打开</output>
            </div>
            <div class="native-feed">
              <article class="native-message">
                <header class="native-message-head"><span class="native-avatar">&gt;_</span><strong>Codex</strong><span>刚刚</span></header>
                <p>结构确认没问题：QQ 外壳只负责视觉，Codex 原生工作流和弹层保持可用。</p>
                <ul class="native-checklist">
                  <li><code class="native-inline-code">Projects</code>、<code class="native-inline-code">Chats</code> 与 Scheduled 保留原生入口。</li>
                  <li><code class="native-inline-code">Browser</code>、Computer Use 与 Review 使用原生弹层。</li>
                  <li><code class="native-inline-code">Local</code>、Worktree 与 Cloud 仍由原生环境选择器控制。</li>
                </ul>
                <div class="native-code">
                  <div class="native-code-head"><span>powershell</span><button aria-label="复制代码" data-contract-control id="copy-code" type="button">复制代码</button></div>
                  <pre><code>pnpm test:theme-harness
powershell -File .\\install.ps1 verify</code></pre>
                </div>
                <p>皮肤不会接管发送、停止、审批或设置；这些动作继续由当前 Codex 处理。</p>
                <output aria-live="polite" id="copy-status">代码：未复制</output>
                <div id="sent-messages"></div>
              </article>
              <div class="native-state-grid">
                <section aria-label="工具运行" class="native-card">
                  <header class="native-card-head"><span class="native-running"></span><strong>终端正在运行</strong><button aria-label="停止工具" class="native-tool-button" data-contract-control id="stop-tool" type="button">停止</button></header>
                  <code class="native-command">pnpm test:theme-harness</code>
                  <output id="tool-status">工具：运行中</output>
                </section>
                <section aria-label="命令审批" class="native-card native-approval">
                  <header class="native-card-head"><strong>需要你的批准</strong><span>本机命令</span></header>
                  <p>代表性只读命令审批，不执行真实命令。</p>
                  <div class="native-approval-actions">
                    <button class="primary" data-contract-control id="approve-once" type="button">允许一次</button>
                    <button data-contract-control id="deny-command" type="button">拒绝</button>
                    <output id="approval-status">等待选择</output>
                  </div>
                </section>
                <section aria-label="原生能力入口" class="native-card native-capabilities">
                  <header class="native-card-head"><strong>原生能力入口</strong><span>合成状态面</span></header>
                  <div class="native-capability-grid">
                    <button data-contract-control id="open-commands" type="button">Commands</button>
                    <button data-contract-control id="open-slash-commands" type="button">Slash commands</button>
                    <button data-contract-control id="add-goal" type="button">Goal</button>
                    <button aria-pressed="false" data-contract-control id="toggle-plan-mode" type="button">Plan mode</button>
                    <button data-contract-control id="attach-chrome" type="button">Attach Google Chrome</button>
                    <button data-contract-control id="open-visualizations" type="button">Visualizations</button>
                    <button data-contract-control id="run-web-search" type="button">Web search</button>
                    <button data-contract-control id="generate-image" type="button">Image generation</button>
                    <button data-contract-control id="open-appshots" type="button">Appshots</button>
                    <button data-contract-control id="open-codex-micro" type="button">Codex Micro</button>
                  </div>
                  <output aria-live="polite" id="capability-status">能力：等待操作</output>
                </section>
              </div>
            </div>
          </section>
        </div>
        <form class="native-composer composer-surface-chrome">
          <div class="native-context-states">
            <span class="native-chip" id="attachment-state">附件：无</span>
            <span class="native-chip" id="image-state">图片：无</span>
            <span class="native-chip" id="context-state">上下文：无</span>
            <span class="native-chip" id="generation-status">生成：进行中</span>
          </div>
          <textarea aria-label="给 Codex 发送消息" data-contract-control id="composer-input" placeholder="要求后续变更">继续完善皮肤，同时保留 Codex 的原生按钮和工作流。</textarea>
          <div class="native-composer-tools">
            <button aria-label="添加附件" aria-pressed="false" class="native-tool-button" data-contract-control id="attach-file" type="button">附件</button>
            <button aria-label="添加图片" aria-pressed="false" class="native-tool-button" data-contract-control id="attach-image" type="button">图片</button>
            <button aria-label="添加上下文" aria-pressed="false" class="native-tool-button" data-contract-control id="attach-context" type="button">上下文</button>
            <span class="native-tool-spacer"></span>
            <select aria-label="运行环境" data-contract-control id="environment-mode">
              <option value="local">Local</option>
              <option value="worktree">Worktree</option>
              <option value="cloud">Cloud</option>
            </select>
            <button aria-expanded="false" aria-haspopup="menu" aria-label="选择模型" class="native-tool-button" data-contract-control id="model-trigger" type="button">5.6 Sol · 高</button>
            <button aria-label="停止生成" class="native-tool-button native-stop" data-contract-control id="generation-toggle" type="button">停止</button>
          </div>
        </form>
      </main>
    </div>

    <div aria-label="模型选择" class="native-menu native-portal" hidden id="model-menu" role="menu">
      <button aria-current="true" data-contract-control data-layer-initial id="model-sol" role="menuitem" type="button">5.6 Sol · 高</button>
      <button data-contract-control id="model-terra" role="menuitem" type="button">5.6 Terra · 中</button>
    </div>
    <div aria-label="更多操作" class="native-menu native-portal" hidden id="more-menu" role="menu">
      <button data-contract-control data-layer-initial id="more-pin" role="menuitem" type="button">置顶会话</button>
      <button data-contract-control id="more-archive" role="menuitem" type="button">归档会话</button>
    </div>
    <section aria-label="集成终端" class="native-panel native-portal" hidden id="terminal-panel" role="dialog">
      <header><h2>集成终端</h2><button aria-label="关闭终端" data-contract-control id="terminal-close" type="button">关闭</button></header>
      <div class="native-panel-actions">
        <button data-contract-control data-layer-initial id="terminal-run" type="button">运行验证命令</button>
        <button data-contract-control id="terminal-clear" type="button">清空输出</button>
      </div>
      <output class="native-terminal-output" id="terminal-status">终端：就绪</output>
    </section>
    <section aria-label="代码 Review" class="native-panel native-portal" hidden id="review-panel" role="dialog">
      <header><h2>Review</h2><button aria-label="关闭 Review" data-contract-control id="review-close" type="button">关闭</button></header>
      <div class="native-panel-actions">
        <button data-contract-control data-layer-initial id="review-scope" type="button">范围：Unstaged</button>
        <button data-contract-control id="review-comment" type="button">添加行内评论</button>
        <button data-contract-control id="review-stage" type="button">Stage 变更</button>
      </div>
      <output class="native-review-output" id="review-status">Review：等待操作</output>
    </section>
    <section aria-label="内置 Browser" class="native-panel native-portal" hidden id="browser-panel" role="dialog">
      <header><h2>Browser</h2><button aria-label="关闭 Browser" data-contract-control id="browser-close" type="button">关闭</button></header>
      <div class="native-panel-actions">
        <button data-contract-control data-layer-initial id="browser-allow" type="button">允许 localhost</button>
        <button data-contract-control id="browser-screenshot" type="button">截取页面</button>
      </div>
      <output class="native-browser-output" id="browser-status">Browser：等待站点授权</output>
    </section>
    <div class="native-modal-backdrop" hidden id="computer-backdrop"></div>
    <section aria-label="Computer Use 授权" aria-modal="true" class="native-modal native-portal" hidden id="computer-modal" role="dialog">
      <header><h2>Computer Use</h2><button aria-label="关闭 Computer Use" data-contract-control id="computer-close" type="button">关闭</button></header>
      <p>允许本次操作合成桌面界面；不会控制真实电脑。</p>
      <button data-contract-control data-layer-initial id="computer-allow" type="button">允许本次</button>
      <output id="computer-status">Computer Use：等待批准</output>
    </section>
    <div class="native-modal-backdrop" hidden id="settings-backdrop"></div>
    <section aria-label="设置" aria-modal="true" class="native-modal native-portal" hidden id="settings-modal" role="dialog">
      <header><h2>设置</h2><button aria-label="关闭设置" data-contract-control id="settings-close" type="button">关闭</button></header>
      <div class="native-setting-row"><span>Appearance</span><button aria-pressed="false" data-contract-control data-layer-initial id="settings-theme" type="button">切换原生主题</button></div>
      <div class="native-setting-row"><label for="settings-appearance-theme">Theme</label><select aria-label="Appearance theme" data-contract-control id="settings-appearance-theme"><option value="system">System</option><option value="light">Light</option><option value="dark">Dark</option></select></div>
      <div class="native-setting-row"><span>Notifications</span><button aria-pressed="false" data-contract-control id="settings-notifications" type="button">完成提醒</button></div>
      <div class="native-setting-row"><span>General</span><button data-contract-control id="settings-general" type="button">通用偏好</button></div>
      <div class="native-setting-row"><span>Profile</span><button data-contract-control id="settings-profile" type="button">查看资料</button></div>
      <div class="native-setting-row"><span>Invite</span><button data-contract-control id="settings-invite" type="button">Invite a friend</button></div>
      <div class="native-setting-row"><span>Keyboard shortcuts</span><button data-contract-control id="settings-shortcuts" type="button">快捷键</button></div>
      <div class="native-setting-row"><label for="settings-shortcut-search">Shortcut search</label><input aria-label="Search keyboard shortcuts" data-contract-control id="settings-shortcut-search" placeholder="Search shortcuts" type="search" /></div>
      <div class="native-setting-row"><span>Pets</span><button data-contract-control id="settings-pets" type="button">宠物</button></div>
      <div class="native-setting-row"><span>Browser</span><button data-contract-control id="settings-browser" type="button">浏览器权限</button></div>
      <div class="native-setting-row"><span>Website access</span><button data-contract-control id="settings-site-allow" type="button">Allow example.com</button></div>
      <div class="native-setting-row"><span>Website blocklist</span><button data-contract-control id="settings-site-block" type="button">Block blocked.example</button></div>
      <div class="native-setting-row"><span>Computer Use</span><button data-contract-control id="settings-computer" type="button">Computer Use 权限</button></div>
      <div class="native-setting-row"><span>System permissions</span><button data-contract-control id="settings-system-permissions" type="button">Open system permissions</button></div>
      <div class="native-setting-row"><span>Personalization</span><button data-contract-control id="settings-personalization" type="button">个性化</button></div>
      <div class="native-setting-row"><label for="settings-custom-instructions">Custom instructions</label><textarea aria-label="Custom instructions" data-contract-control id="settings-custom-instructions" placeholder="How should Codex respond?"></textarea></div>
      <div class="native-setting-row"><span>Suggested prompts</span><button data-contract-control id="settings-suggested" type="button">建议提示</button></div>
      <div class="native-setting-row"><span>Memories</span><button data-contract-control id="settings-memories" type="button">记忆</button></div>
      <div class="native-setting-row"><span>Memory management</span><button data-contract-control id="settings-memory-manage" type="button">Manage memories</button></div>
      <div class="native-setting-row"><span>Archived chats</span><button data-contract-control id="settings-archived" type="button">归档会话</button></div>
      <div class="native-setting-row"><span>Archived item</span><button data-contract-control id="settings-unarchive" type="button">Unarchive chat</button></div>
      <div class="native-setting-row"><span>Pop out / Always on top</span><button data-contract-control id="settings-popout" type="button">浮窗设置</button></div>
      <output id="settings-status">设置：未更改</output>
    </section>
  </body>
</html>`;

export async function installNativeSurfaceInteractions(page: Page) {
  await page.evaluate(() => {
    const element = <T extends HTMLElement>(id: string) => {
      const value = document.getElementById(id);
      if (!value) throw new Error(`Missing fixture element: ${id}`);
      return value as T;
    };
    const text = (id: string, value: string) => {
      element(id).textContent = value;
    };
    const sidebar = element<HTMLElement>("native-sidebar");
    const sidebarTrigger = element<HTMLButtonElement>("toggle-sidebar");
    const layerTriggers = new Map<string, string>([
      ["model-menu", "model-trigger"],
      ["more-menu", "more-trigger"],
      ["terminal-panel", "open-terminal"],
      ["review-panel", "open-review"],
      ["browser-panel", "open-browser"],
      ["computer-modal", "open-computer"],
      ["settings-modal", "open-settings"],
    ]);
    const backdropFor = new Map<string, string>([
      ["computer-modal", "computer-backdrop"],
      ["settings-modal", "settings-backdrop"],
    ]);

    document
      .querySelectorAll<HTMLElement>("[data-contract-control]")
      .forEach((control) => {
        const markInteracted = () => {
          control.dataset.interacted = "true";
        };
        control.addEventListener("click", markInteracted);
        control.addEventListener("input", markInteracted);
        control.addEventListener("change", markInteracted);
      });

    function setSidebarOpen(open: boolean) {
      sidebar.dataset.open = String(open);
      sidebarTrigger.setAttribute("aria-expanded", String(open));
    }

    function showLayer(layerId: string) {
      const layer = element<HTMLElement>(layerId);
      layer.hidden = false;
      const triggerId = layerTriggers.get(layerId);
      if (triggerId) {
        element<HTMLButtonElement>(triggerId).setAttribute(
          "aria-expanded",
          "true",
        );
      }
      const backdropId = backdropFor.get(layerId);
      if (backdropId) element(backdropId).hidden = false;
      queueMicrotask(() => {
        layer.querySelector<HTMLElement>("[data-layer-initial]")?.focus();
      });
    }

    function hideLayer(layerId: string, restoreFocus = true) {
      const layer = element<HTMLElement>(layerId);
      layer.hidden = true;
      const triggerId = layerTriggers.get(layerId);
      if (triggerId) {
        const trigger = element<HTMLButtonElement>(triggerId);
        trigger.setAttribute("aria-expanded", "false");
        if (restoreFocus) trigger.focus();
      }
      const backdropId = backdropFor.get(layerId);
      if (backdropId) element(backdropId).hidden = true;
    }

    if (matchMedia("(max-width: 1100px)").matches) {
      setSidebarOpen(false);
    }

    sidebarTrigger.addEventListener("click", () => {
      setSidebarOpen(sidebar.dataset.open !== "true");
    });

    const navigationStates: Record<string, string> = {
      "nav-new": "新建会话：已就绪",
      "nav-projects": "项目：Codex-skin",
      "nav-chats": "会话：优化 KV 读写成本",
      "nav-scheduled": "已排期：3 个代表性任务",
      "nav-plugins": "插件：目录已打开",
      "nav-sites": "Sites：项目列表已打开",
      "nav-pull-requests": "拉取请求：Review 队列",
    };
    for (const [id, state] of Object.entries(navigationStates)) {
      element<HTMLButtonElement>(id).addEventListener("click", () => {
        document
          .querySelectorAll<HTMLElement>(".native-nav-button")
          .forEach((button) => button.removeAttribute("aria-current"));
        element<HTMLButtonElement>(id).setAttribute("aria-current", "page");
        text("surface-status", state);
      });
    }

    element("open-editor").addEventListener("click", () => {
      text("editor-status", "编辑器：已请求打开当前文件");
    });
    element("copy-code").addEventListener("click", () => {
      text("copy-status", "代码：已复制到合成剪贴板");
    });
    element<HTMLButtonElement>("stop-tool").addEventListener(
      "click",
      (event) => {
        text("tool-status", "工具：已停止");
        (event.currentTarget as HTMLButtonElement).setAttribute(
          "aria-pressed",
          "true",
        );
      },
    );
    element("deny-command").addEventListener("click", () => {
      text("approval-status", "已拒绝");
    });
    element("approve-once").addEventListener("click", () => {
      text("approval-status", "已允许一次");
    });

    const capabilityStates: Record<string, string> = {
      "open-commands": "能力：Commands 已打开",
      "open-slash-commands": "能力：Slash commands 已打开",
      "add-goal": "能力：Goal 已添加",
      "toggle-plan-mode": "能力：Plan mode 已启用",
      "attach-chrome": "能力：Google Chrome 已附加",
      "open-visualizations": "能力：Visualizations 已打开",
      "run-web-search": "能力：Web search 已运行",
      "generate-image": "能力：Image generation 已启动",
      "open-appshots": "能力：Appshots 已打开",
      "open-codex-micro": "能力：Codex Micro 已打开",
    };
    for (const [id, state] of Object.entries(capabilityStates)) {
      element<HTMLButtonElement>(id).addEventListener("click", (event) => {
        if (id === "toggle-plan-mode") {
          (event.currentTarget as HTMLButtonElement).setAttribute(
            "aria-pressed",
            "true",
          );
        }
        text("capability-status", state);
      });
    }

    for (const [buttonId, stateId, stateText] of [
      ["attach-file", "attachment-state", "附件：验证记录.txt"],
      ["attach-image", "image-state", "图片：界面截图.png"],
      ["attach-context", "context-state", "上下文：Codex-skin"],
    ] as const) {
      element<HTMLButtonElement>(buttonId).addEventListener(
        "click",
        (event) => {
          (event.currentTarget as HTMLButtonElement).setAttribute(
            "aria-pressed",
            "true",
          );
          text(stateId, stateText);
        },
      );
    }

    element<HTMLSelectElement>("environment-mode").addEventListener(
      "change",
      (event) => {
        const select = event.currentTarget as HTMLSelectElement;
        text("context-state", `运行环境：${select.selectedOptions[0].text}`);
      },
    );

    const generationToggle = element<HTMLButtonElement>("generation-toggle");
    generationToggle.addEventListener("click", () => {
      const running =
        generationToggle.getAttribute("aria-label") === "停止生成";
      if (running) {
        generationToggle.setAttribute("aria-label", "发送消息");
        generationToggle.textContent = "▶ 发送";
        generationToggle.classList.remove("native-stop");
        text("generation-status", "生成：已停止");
        return;
      }
      const input = element<HTMLTextAreaElement>("composer-input");
      const message = document.createElement("p");
      message.className = "native-user-message";
      message.textContent = input.value;
      element("sent-messages").append(message);
      generationToggle.setAttribute("aria-label", "停止生成");
      generationToggle.textContent = "■ 停止";
      generationToggle.classList.add("native-stop");
      text("generation-status", "生成：进行中");
    });

    for (const layerId of layerTriggers.keys()) {
      const triggerId = layerTriggers.get(layerId)!;
      element(triggerId).addEventListener("click", () => showLayer(layerId));
    }

    element("model-sol").addEventListener("click", () => {
      text("model-trigger", "5.6 Sol · 高");
      element("model-sol").setAttribute("aria-current", "true");
      element("model-terra").removeAttribute("aria-current");
      hideLayer("model-menu");
    });
    element("model-terra").addEventListener("click", () => {
      text("model-trigger", "5.6 Terra · 中");
      element("model-terra").setAttribute("aria-current", "true");
      element("model-sol").removeAttribute("aria-current");
      hideLayer("model-menu");
    });
    element("more-pin").addEventListener("click", () => {
      text("surface-status", "会话：已置顶");
      hideLayer("more-menu");
    });
    element("more-archive").addEventListener("click", () => {
      text("surface-status", "会话：已归档到合成列表");
      hideLayer("more-menu");
    });

    element("terminal-run").addEventListener("click", () => {
      text(
        "terminal-status",
        "> pnpm test:theme-harness\\nPASS synthetic contract",
      );
    });
    element("terminal-clear").addEventListener("click", () => {
      text("terminal-status", "终端：输出已清空");
    });
    element("terminal-close").addEventListener("click", () => {
      hideLayer("terminal-panel");
    });

    element("review-scope").addEventListener("click", (event) => {
      (event.currentTarget as HTMLButtonElement).textContent =
        "范围：Last turn";
      text("review-status", "Review：范围切换为 Last turn");
    });
    element("review-comment").addEventListener("click", () => {
      text("review-status", "Review：已添加 1 条行内评论");
    });
    element("review-stage").addEventListener("click", () => {
      text("review-status", "Review：代表性变更已 Stage");
    });
    element("review-close").addEventListener("click", () => {
      hideLayer("review-panel");
    });

    element("browser-allow").addEventListener("click", () => {
      text("browser-status", "Browser：localhost 已允许");
    });
    element("browser-screenshot").addEventListener("click", () => {
      text("browser-status", "Browser：已截取合成页面");
    });
    element("browser-close").addEventListener("click", () => {
      hideLayer("browser-panel");
    });

    element("computer-allow").addEventListener("click", () => {
      text("computer-status", "Computer Use：已允许本次");
    });
    element("computer-close").addEventListener("click", () => {
      hideLayer("computer-modal");
    });

    element<HTMLButtonElement>("settings-theme").addEventListener(
      "click",
      (event) => {
        const button = event.currentTarget as HTMLButtonElement;
        const pressed = button.getAttribute("aria-pressed") !== "true";
        button.setAttribute("aria-pressed", String(pressed));
        document.body.dataset.nativeTheme = pressed ? "dim" : "light";
        text(
          "settings-status",
          `设置：Appearance ${pressed ? "dim" : "light"}`,
        );
      },
    );
    element<HTMLButtonElement>("settings-notifications").addEventListener(
      "click",
      (event) => {
        const button = event.currentTarget as HTMLButtonElement;
        const pressed = button.getAttribute("aria-pressed") !== "true";
        button.setAttribute("aria-pressed", String(pressed));
        text(
          "settings-status",
          `设置：Notifications ${pressed ? "on" : "off"}`,
        );
      },
    );
    element<HTMLSelectElement>("settings-appearance-theme").addEventListener(
      "change",
      (event) => {
        const value = (event.currentTarget as HTMLSelectElement).value;
        text("settings-status", `设置：Appearance ${value}`);
      },
    );
    element<HTMLInputElement>("settings-shortcut-search").addEventListener(
      "input",
      (event) => {
        const value = (event.currentTarget as HTMLInputElement).value;
        text("settings-status", `设置：Shortcut search ${value}`);
      },
    );
    element<HTMLTextAreaElement>(
      "settings-custom-instructions",
    ).addEventListener("input", () => {
      text("settings-status", "设置：Custom instructions saved");
    });
    const settingsActionStates: Record<string, string> = {
      "settings-invite": "设置：Invite ready",
      "settings-site-allow": "设置：example.com allowed",
      "settings-site-block": "设置：blocked.example blocked",
      "settings-system-permissions": "设置：System permissions opened",
      "settings-memory-manage": "设置：Memory manager opened",
      "settings-unarchive": "设置：Chat unarchived",
    };
    for (const [id, state] of Object.entries(settingsActionStates)) {
      element<HTMLButtonElement>(id).addEventListener("click", () => {
        text("settings-status", state);
      });
    }
    for (const id of [
      "settings-general",
      "settings-profile",
      "settings-shortcuts",
      "settings-pets",
      "settings-browser",
      "settings-computer",
      "settings-personalization",
      "settings-suggested",
      "settings-memories",
      "settings-archived",
      "settings-popout",
    ]) {
      element<HTMLButtonElement>(id).addEventListener("click", () => {
        text("settings-status", `设置：${id.replace("settings-", "")}`);
      });
    }
    element("settings-close").addEventListener("click", () => {
      hideLayer("settings-modal");
    });

    const escapeOrder = [
      "settings-modal",
      "computer-modal",
      "browser-panel",
      "review-panel",
      "terminal-panel",
      "more-menu",
      "model-menu",
    ];
    document.addEventListener("keydown", (event) => {
      if (event.key !== "Escape") return;
      for (const layerId of escapeOrder) {
        if (!element<HTMLElement>(layerId).hidden) {
          event.preventDefault();
          hideLayer(layerId);
          return;
        }
      }
      if (
        matchMedia("(max-width: 1100px)").matches &&
        sidebar.dataset.open === "true"
      ) {
        event.preventDefault();
        setSidebarOpen(false);
        sidebarTrigger.focus();
      }
    });
  });
}
