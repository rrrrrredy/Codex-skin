(function qq2006Renderer(api) {
  let frame = null;
  let titleNode = null;
  let clockNode = null;
  let clockTimer = null;
  const mappedNodes = new Set();

  const CONTROL_ROLES = Object.freeze([
    "button",
    "link",
    "menuitem",
    "menuitemcheckbox",
    "menuitemradio",
    "tab",
    "switch",
    "checkbox",
    "radio",
    "combobox",
    "searchbox",
    "textbox",
    "option",
    "slider",
    "spinbutton",
    "treeitem",
  ]);
  const CONTENTEDITABLE_SELECTOR = [
    "[contenteditable='']",
    "[contenteditable='true']",
    "[contenteditable='plaintext-only']",
  ].join(",");
  const EDITOR_SELECTOR = ["textarea", CONTENTEDITABLE_SELECTOR].join(",");
  const COMPOSER_CONTAINER_SELECTOR = [
    ".composer-surface-chrome",
    "[data-testid='composer' i]",
    "[data-testid$='-composer' i]",
    "[data-testid*='composer-container' i]",
    "[aria-label='message composer' i]",
    "[aria-label='消息编辑器' i]",
  ].join(",");
  const COMPOSER_INPUT_PATTERN =
    /(?:message (?:composer|input)|send (?:a )?(?:message|prompt)|ask codex|给\s*(?:codex\s*)?发送消息|输入消息|消息输入|发送给\s*codex|向\s*codex\s*提问)/i;
  const CONTROL_SELECTOR = [
    "button",
    "a[href]",
    "input:not([type='hidden'])",
    "textarea",
    "select",
    "summary",
    "area[href]",
    CONTENTEDITABLE_SELECTOR,
    ...CONTROL_ROLES.map((role) => `[role='${role}']`),
    "[tabindex]:not([tabindex='-1'])",
  ].join(",");

  const ROLE_RULES = Object.freeze([
    ["nav-new", /(?:new (?:chat|task|thread)|新建(?:聊天|任务|会话))/i],
    ["nav-scheduled", /(?:scheduled|automation|已安排|定时任务)/i],
    ["nav-plugins", /(?:plugins?|插件)/i],
    ["nav-sites", /(?:sites?|站点)/i],
    ["nav-pull-requests", /(?:pull requests?|拉取请求)/i],
    ["nav-projects", /(?:projects?|项目)/i],
    ["nav-chats", /(?:chats?|threads?|会话|聊天)/i],
    ["settings", /(?:settings?|preferences?|设置|偏好)/i],
    ["browser", /(?:browser|chrome|浏览器)/i],
    ["computer-use", /(?:computer use|电脑操作|计算机使用)/i],
    ["terminal", /(?:terminal|shell|终端|命令行)/i],
    ["review", /(?:review|diff|code review|审查|代码评审)/i],
    ["approval-allow", /(?:allow|approve|run once|允许|批准|运行一次)/i],
    ["approval-deny", /(?:deny|reject|拒绝)/i],
    ["attachment", /(?:\b(?:attach|files?|folders?)\b|附件|文件|文件夹)/i],
    ["image", /(?:image|photo|picture|图片|图像)/i],
    ["context", /(?:context|上下文)/i],
    ["model", /(?:model|reasoning|模型|推理)/i],
    ["stop", /(?:stop|cancel generation|停止|取消生成)/i],
    ["send", /(?:send|submit|发送|提交)/i],
  ]);

  function append(parent, tag, className, text) {
    const node = api.create(tag, className, text);
    parent.appendChild(node);
    return node;
  }

  function appendImage(parent, className, source) {
    if (!source) return null;
    const image = append(parent, "img", className);
    image.src = source;
    image.alt = "";
    image.draggable = false;
    return image;
  }

  function buildFrame() {
    frame = api.create("div", "qq06-frame");
    frame.setAttribute("aria-hidden", "true");
    frame.setAttribute("role", "presentation");
    if (/Mac/i.test(navigator.platform || navigator.userAgent || "")) {
      frame.classList.add("qq06-platform-mac");
    }

    const titlebar = append(frame, "header", "qq06-titlebar");
    appendImage(titlebar, "qq06-appmark", api.assets.mascot);
    titleNode = append(titlebar, "div", "qq06-title", "Codex 2006");
    append(titlebar, "span", "qq06-native-controls-note", "原生窗口控件");

    const right = append(frame, "aside", "qq06-right");
    const profile = append(right, "section", "qq06-card qq06-profile-card");
    append(profile, "div", "qq06-card-head", "Codex 好友");
    const mascotStage = append(profile, "div", "qq06-mascot-stage");
    appendImage(mascotStage, "qq06-mascot-image", api.assets.mascot);
    const profileStatus = append(profile, "div", "qq06-profile-status");
    append(profileStatus, "i", "qq06-online-dot");
    append(profileStatus, "strong", "", "Codex 小蓝");
    append(profileStatus, "span", "qq06-level", "LV 07");
    const bio = append(profile, "div", "qq06-signature");
    append(bio, "strong", "", "代码有问题？找我！");
    append(bio, "span", "", "Codex 的真实功能都保留在左侧原生界面中。");

    const developer = append(right, "section", "qq06-card qq06-developer-card");
    append(developer, "div", "qq06-card-head", "我的好友 (2/8)");
    const developerStage = append(developer, "div", "qq06-developer-stage");
    appendImage(developerStage, "qq06-developer-image", api.assets.developer);

    const status = append(frame, "footer", "qq06-statusbar");
    appendImage(status, "qq06-status-avatar", api.assets.mascot);
    append(status, "strong", "qq06-user-name", "Song Luo");
    append(status, "i", "qq06-online-dot");
    append(status, "span", "qq06-online-copy", "在线");
    const system = append(status, "div", "qq06-system-status");
    append(system, "span", "qq06-security-dot");
    append(system, "strong", "", "安全");
    clockNode = append(system, "time", "qq06-clock");

    document.body.prepend(frame);
    updateClock();
    clockTimer = setInterval(updateClock, 30_000);
  }

  function updateClock() {
    if (!clockNode) return;
    const now = new Date();
    clockNode.textContent = `${String(now.getHours()).padStart(2, "0")}:${String(now.getMinutes()).padStart(2, "0")}`;
  }

  function accessibleCopy(node) {
    const labelledCopy = String(node.getAttribute("aria-labelledby") || "")
      .trim()
      .split(/\s+/)
      .filter(Boolean)
      .map((id) => document.getElementById(id)?.textContent || "")
      .filter(Boolean)
      .join(" ");
    return [
      node.getAttribute("aria-label"),
      labelledCopy,
      node.getAttribute("title"),
      node.getAttribute("data-testid"),
      node.getAttribute("name"),
      node.getAttribute("placeholder"),
      node.textContent,
    ]
      .filter(Boolean)
      .join(" ")
      .replace(/\s+/g, " ")
      .trim()
      .slice(0, 240);
  }

  function rememberAttribute(node, name, value) {
    node.setAttribute(name, value);
    mappedNodes.add(node);
  }

  function clearMapping() {
    for (const node of mappedNodes) {
      try {
        node.removeAttribute("data-codex-skin-control");
        node.removeAttribute("data-codex-skin-role");
        node.removeAttribute("data-codex-skin-native-nav");
        node.removeAttribute("data-codex-skin-toolbar");
        node.removeAttribute("data-codex-skin-overlay");
        node.removeAttribute("data-codex-skin-composer");
        node.removeAttribute("data-codex-skin-mapped-controls");
      } catch (_) {}
    }
    mappedNodes.clear();
  }

  function composerContainerFor(node, label) {
    if (!node.matches(EDITOR_SELECTOR)) return null;
    const explicit = node.closest(COMPOSER_CONTAINER_SELECTOR);
    if (explicit) {
      return explicit === node
        ? node.closest("form, [role='form']") || node.parentElement
        : explicit;
    }
    const semanticForm = node.closest("form, [role='form']");
    return semanticForm && COMPOSER_INPUT_PATTERN.test(label)
      ? semanticForm
      : null;
  }

  function classifyControl(node, label, composer) {
    if (node.matches(EDITOR_SELECTOR))
      return composer ? "composer-input" : "generic";
    if (node.matches("input[type='search'], [role='searchbox']"))
      return "search";
    if (node.matches("select, [role='combobox']")) return "select";
    for (const [role, pattern] of ROLE_RULES) {
      if (
        role.startsWith("nav-") &&
        !node.closest("nav, aside, [role='navigation']")
      )
        continue;
      if (pattern.test(label)) return role;
    }
    if (node.matches("button[type='submit'], input[type='submit']"))
      return "primary";
    return "generic";
  }

  function mapNativeControls(nativeRoot) {
    clearMapping();
    if (!nativeRoot) return;

    const navigationCounts = new Map();
    const overlays = Array.from(
      document.querySelectorAll(
        "dialog, [role='dialog'], [role='alertdialog'], [role='menu'], [role='listbox'], [popover]",
      ),
    ).filter((overlay) => !overlay.closest("[data-codex-skin-owned]"));
    for (const overlay of overlays) {
      rememberAttribute(overlay, "data-codex-skin-overlay", "true");
    }

    const controls = Array.from(
      new Set([
        ...nativeRoot.querySelectorAll(CONTROL_SELECTOR),
        ...overlays.flatMap((overlay) => [
          ...(overlay.matches(CONTROL_SELECTOR) ? [overlay] : []),
          ...overlay.querySelectorAll(CONTROL_SELECTOR),
        ]),
      ]),
    );
    for (const control of controls) {
      if (control.closest("[data-codex-skin-owned]")) continue;
      const label = accessibleCopy(control);
      const composer = composerContainerFor(control, label);
      const role = classifyControl(control, label, composer);
      rememberAttribute(control, "data-codex-skin-control", "true");
      rememberAttribute(control, "data-codex-skin-role", role);

      if (role.startsWith("nav-") || role === "settings") {
        const navigation = control.closest("nav, aside, [role='navigation']");
        if (navigation) {
          navigationCounts.set(
            navigation,
            (navigationCounts.get(navigation) || 0) + 1,
          );
        }
      }

      if (composer)
        rememberAttribute(composer, "data-codex-skin-composer", "true");
    }

    for (const [navigation, count] of navigationCounts) {
      if (count >= 2)
        rememberAttribute(navigation, "data-codex-skin-native-nav", "true");
    }

    const toolbar = Array.from(nativeRoot.querySelectorAll("header")).find(
      (candidate) =>
        !candidate.closest("article") &&
        candidate.querySelectorAll(CONTROL_SELECTOR).length >= 2,
    );
    if (toolbar) rememberAttribute(toolbar, "data-codex-skin-toolbar", "true");

    rememberAttribute(
      nativeRoot,
      "data-codex-skin-mapped-controls",
      String(controls.length),
    );
  }

  function taskNames(nativeRoot) {
    const selectors = [
      '[data-testid*="thread" i]',
      '[data-testid*="task" i]',
      "nav a",
      '[aria-label*="task" i]',
      '[aria-label*="thread" i]',
    ];
    const seen = new Set();
    const names = [];
    for (const node of nativeRoot?.querySelectorAll(selectors.join(",")) ||
      []) {
      const value = accessibleCopy(node);
      if (value.length < 2 || value.length > 72 || seen.has(value)) continue;
      seen.add(value);
      names.push(value);
      if (names.length === 6) break;
    }
    return names;
  }

  function normalizedPageTitle(nativeRoot) {
    const names = taskNames(nativeRoot);
    const heading = nativeRoot?.querySelector("h1, [data-testid*='title' i]");
    for (const candidate of [
      heading?.textContent || "",
      document.title || "",
      names[0] || "",
    ]) {
      const value = candidate
        .replace(/\s+/g, " ")
        .replace(/^\s*(?:Codex|ChatGPT)(?:\s*[-|:]\s*)?/i, "")
        .trim();
      if (value && !/^(?:Codex|ChatGPT)$/i.test(value) && value.length <= 72)
        return value;
    }
    return "";
  }

  function refresh() {
    if (api.isDisposed()) return;
    const nativeRoot = api.markNativeRoot();
    if (!nativeRoot) {
      clearMapping();
      frame?.remove();
      frame = null;
      return;
    }
    if (!frame || !frame.isConnected) buildFrame();
    mapNativeControls(nativeRoot);
    const pageTitle = normalizedPageTitle(nativeRoot);
    if (titleNode)
      titleNode.textContent = pageTitle
        ? `Codex 2006 - ${pageTitle}`
        : "Codex 2006";
  }

  function dispose() {
    if (clockTimer !== null) clearInterval(clockTimer);
    clockTimer = null;
    clearMapping();
    frame?.remove();
    frame = null;
  }

  refresh();
  return {
    refresh,
    dispose,
    // The harness reuses the production selector for its non-interactive
    // skin-owned DOM guard so new native control forms cannot drift past QA.
    nativeControlSelector: CONTROL_SELECTOR,
  };
});
