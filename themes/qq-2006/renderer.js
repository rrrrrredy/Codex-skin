(function qq2006Renderer(api) {
  let frame = null;
  let taskNode = null;
  let titleNode = null;
  let clockNode = null;
  let taskSignature = null;
  let clockTimer = null;

  const NAV_ITEMS = Object.freeze([
    ["new", "新建任务"],
    ["scheduled", "已安排"],
    ["plugin", "插件"],
    ["site", "站点"],
    ["pull", "拉取请求"],
    ["chat", "聊天"],
  ]);
  const PINNED = Object.freeze([
    "hn",
    "hma",
    "lingmo",
    "notepal-app",
    "imgcook",
  ]);
  const PROJECTS = Object.freeze([
    "showdex",
    "epubkit-electron",
    "anyicon",
    "prisma-schema",
    "image-agent",
  ]);

  function append(parent, tag, className, text) {
    const node = api.create(tag, className, text);
    parent.appendChild(node);
    return node;
  }

  function glyph(parent, name, extraClass = "") {
    return append(
      parent,
      "span",
      `qq06-glyph qq06-glyph-${name}${extraClass ? ` ${extraClass}` : ""}`,
    );
  }

  function section(parent, label, collapsed = false) {
    const head = append(parent, "div", "qq06-section-head");
    append(
      head,
      "span",
      `qq06-section-arrow${collapsed ? " is-collapsed" : ""}`,
    );
    append(head, "strong", "", label);
    return head;
  }

  function folderList(parent, names) {
    const list = append(parent, "ul", "qq06-folder-list");
    for (const name of names) {
      const item = append(list, "li", "qq06-folder-row");
      glyph(item, "folder");
      append(item, "span", "qq06-row-label", name);
    }
    return list;
  }

  function buildTitlebar() {
    const titlebar = append(frame, "header", "qq06-titlebar");
    const mark = append(titlebar, "span", "qq06-appmark");
    append(mark, "span", "", ">");
    append(mark, "span", "", "_");
    titleNode = append(titlebar, "div", "qq06-title", "Codex 2006");
    const controls = append(titlebar, "div", "qq06-window-controls");
    append(controls, "span", "qq06-window-control qq06-window-minimize");
    append(controls, "span", "qq06-window-control qq06-window-maximize");
    append(controls, "span", "qq06-window-control qq06-window-close");
  }

  function buildToolbar() {
    const toolbar = append(frame, "nav", "qq06-toolbar");
    for (const [iconName, label] of NAV_ITEMS) {
      const tool = append(toolbar, "div", "qq06-tool");
      glyph(tool, iconName, "qq06-tool-icon");
      append(tool, "span", "qq06-tool-label", label);
    }
  }

  function buildLeftRail() {
    const left = append(frame, "aside", "qq06-panel qq06-left");
    const leftHead = append(left, "div", "qq06-panel-head qq06-brand-head");
    const miniMark = append(leftHead, "span", "qq06-mini-mark");
    append(miniMark, "span", "", ">_");
    append(leftHead, "strong", "", "Codex");
    append(leftHead, "span", "qq06-head-chevron");

    const nav = append(left, "ul", "qq06-nav");
    for (const [iconName, label] of NAV_ITEMS) {
      const item = append(nav, "li", "qq06-nav-item");
      glyph(item, iconName);
      append(item, "span", "qq06-row-label", label);
    }

    const folders = append(left, "div", "qq06-folders-zone");
    section(folders, "置顶");
    folderList(folders, PINNED);
    section(folders, "项目");
    folderList(folders, PROJECTS);
    section(left, "展开显示", true);
    section(left, "任务");
    taskNode = append(left, "div", "qq06-current-task", "微信发送 hello world");

    const account = append(left, "div", "qq06-account");
    const accountMark = append(account, "span", "qq06-account-mark");
    append(accountMark, "span", "", ">_");
    const accountCopy = append(account, "span", "qq06-account-copy");
    append(accountCopy, "strong", "", "Song Luo");
    const accountState = append(accountCopy, "span", "qq06-account-state");
    append(accountState, "i", "qq06-online-dot");
    append(accountState, "span", "", "在线");
    append(accountState, "i", "qq06-small-caret");

    const search = append(left, "div", "qq06-search");
    glyph(search, "search");
    append(search, "span", "", "搜索...");
  }

  function addProfileActions(parent) {
    const actions = append(parent, "div", "qq06-profile-actions");
    for (const iconName of ["terminal", "star", "mail", "agents", "artifact"]) {
      const action = append(actions, "span", "qq06-profile-action");
      glyph(action, iconName);
    }
  }

  function buildRightRail() {
    const right = append(frame, "aside", "qq06-right");

    const profile = append(right, "section", "qq06-panel qq06-profile-card");
    const rightHead = append(
      profile,
      "div",
      "qq06-panel-head qq06-profile-head",
    );
    append(rightHead, "span", "qq06-circled-x", "x");
    append(rightHead, "strong", "", "Codex 好友");
    append(rightHead, "span", "qq06-expand-glyph");
    append(rightHead, "span", "qq06-head-chevron");

    const stage = append(profile, "div", "qq06-mascot-stage");
    append(stage, "span", "qq06-stage-sparkles");
    if (api.assets.mascot) {
      const image = append(stage, "img", "qq06-mascot-image");
      image.src = api.assets.mascot;
      image.alt = "";
      image.draggable = false;
    }

    const status = append(profile, "div", "qq06-profile-status");
    append(status, "i", "qq06-online-dot");
    append(status, "strong", "", "Codex 小蓝");
    append(status, "span", "qq06-level", "LV 07");
    const bio = append(profile, "div", "qq06-signature");
    append(bio, "span", "", "代码有问题？找我！");
    append(bio, "strong", "", "我是你的智能伙伴 Codex");
    append(bio, "span", "", "陪你写代码、改 Bug，");
    append(bio, "span", "", "查文档，超可靠哒！");
    addProfileActions(profile);

    const friends = append(right, "section", "qq06-panel qq06-friends-card");
    section(friends, "我的好友 (2/8)");
    const developerStage = append(friends, "div", "qq06-developer-stage");
    append(developerStage, "span", "qq06-stage-sparkles");
    if (api.assets.developer) {
      const developerImage = append(
        developerStage,
        "img",
        "qq06-developer-image",
      );
      developerImage.src = api.assets.developer;
      developerImage.alt = "";
      developerImage.draggable = false;
    }
    const friendSearch = append(friends, "div", "qq06-friend-search");
    append(friendSearch, "span", "", "查找好友...");
    glyph(friendSearch, "search");
  }

  function buildStatusbar() {
    const status = append(frame, "footer", "qq06-statusbar");
    const dock = append(status, "div", "qq06-status-dock");
    for (const iconName of [
      "terminal",
      "agents",
      "star",
      "mail",
      "artifact",
      "mini",
      "plugin",
      "grid",
    ]) {
      const item = append(dock, "span", "qq06-status-item");
      glyph(item, iconName);
    }
    const system = append(status, "div", "qq06-system-status");
    glyph(system, "shield");
    append(system, "strong", "", "安全");
    glyph(system, "signal");
    append(system, "span", "qq06-small-caret");
    glyph(system, "plugin");
    clockNode = append(system, "time", "qq06-clock");
  }

  function build() {
    if (clockTimer !== null) clearInterval(clockTimer);
    clockTimer = null;
    taskSignature = null;
    frame = api.create("div", "qq06-frame");
    frame.setAttribute("aria-hidden", "true");
    if (/Mac/i.test(navigator.platform || navigator.userAgent || "")) {
      frame.classList.add("qq06-platform-mac");
    }
    buildTitlebar();
    buildToolbar();
    buildLeftRail();
    buildRightRail();
    buildStatusbar();
    document.body.appendChild(frame);
    updateClock();
    clockTimer = setInterval(updateClock, 30_000);
  }

  function updateClock() {
    if (!clockNode) return;
    const now = new Date();
    clockNode.textContent = `${String(now.getHours()).padStart(2, "0")}:${String(now.getMinutes()).padStart(2, "0")}`;
  }

  function taskNames(nativeRoot) {
    if (!nativeRoot) return [];
    const selectors = [
      '[data-testid*="thread" i]',
      '[data-testid*="task" i]',
      "nav a",
      '[aria-label*="task" i]',
      '[aria-label*="thread" i]',
    ];
    const seen = new Set();
    const names = [];
    for (const node of nativeRoot.querySelectorAll(selectors.join(","))) {
      const value = (node.getAttribute("aria-label") || node.textContent || "")
        .replace(/\s+/g, " ")
        .trim();
      if (value.length < 2 || value.length > 48 || seen.has(value)) continue;
      seen.add(value);
      names.push(value);
      if (names.length === 6) break;
    }
    return names;
  }

  function normalizedPageTitle(nativeRoot, names) {
    const heading = nativeRoot?.querySelector('h1, [data-testid*="title" i]');
    const candidates = [
      heading?.textContent || "",
      document.title || "",
      names[0] || "",
    ];
    for (const candidate of candidates) {
      const value = candidate
        .replace(/\s+/g, " ")
        .replace(/^\s*(?:Codex|ChatGPT)(?:\s*[-|:]\s*)?/i, "")
        .trim();
      if (value && !/^(?:Codex|ChatGPT)$/i.test(value) && value.length <= 72)
        return value;
    }
    return "";
  }

  function refreshNativeCopy(nativeRoot) {
    const names = taskNames(nativeRoot);
    const nextSignature = names.join("\u0000");
    if (nextSignature !== taskSignature) {
      taskSignature = nextSignature;
      if (taskNode) taskNode.textContent = names[0] || "微信发送 hello world";
    }
    const pageTitle = normalizedPageTitle(nativeRoot, names);
    const nextTitle = pageTitle ? `Codex 2006 - ${pageTitle}` : "Codex 2006";
    if (titleNode && titleNode.textContent !== nextTitle)
      titleNode.textContent = nextTitle;
  }

  function refresh() {
    if (api.isDisposed()) return;
    const nativeRoot = api.markNativeRoot();
    if (!frame || !frame.isConnected) build();
    refreshNativeCopy(nativeRoot);
  }

  function dispose() {
    if (clockTimer !== null) clearInterval(clockTimer);
    clockTimer = null;
    frame?.remove();
    frame = null;
  }

  refresh();
  return { refresh, dispose };
});
