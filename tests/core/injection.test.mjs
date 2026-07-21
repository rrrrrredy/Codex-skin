import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { JSDOM } from "jsdom";
import {
  RUNTIME_KEY,
  STANDARD_CONTROL_ROLES,
  applyTheme,
  buildThemeBootstrap,
  removeTheme,
} from "../../core/injection.mjs";

const theme = {
  manifest: { id: "test", name: "Test", version: "1.0.0" },
  sha256: "a".repeat(64),
  css: "body { color: red; }",
  renderer:
    "(function (api) { return { refresh() { api.markNativeRoot(); }, dispose() {} }; })",
};

const targetUrl = "file:///fixture/app.asar/index.html";
const trustedFileRoot = "file:///fixture/app.asar";
const DEFAULT_TEST_RECT = Object.freeze({
  bottom: 620,
  height: 600,
  left: 20,
  right: 820,
  top: 20,
  width: 800,
});
const here = path.dirname(fileURLToPath(import.meta.url));
const qqRenderer = (
  await fs.readFile(
    path.resolve(here, "../../themes/qq-2006/renderer.js"),
    "utf8",
  )
)
  .trim()
  .replace(/;$/, "");

function themeBootstrap(value) {
  return buildThemeBootstrap(value, { targetUrl, trustedFileRoot });
}

const executableTheme = {
  ...theme,
  css: `
    body > [data-codex-skin-native-root="true"] { position: fixed !important; }
  `,
  renderer: `(function (api) {
    const frame = api.create('div', 'test-skin-frame');
    document.body.appendChild(frame);
    let refreshCount = 0;
    return {
      refresh() {
        refreshCount += 1;
        frame.setAttribute('data-refresh-count', String(refreshCount));
        api.markNativeRoot();
      },
      dispose() { frame.remove(); }
    };
  })`,
};

const semanticTheme = {
  ...theme,
  manifest: { id: "qq-2006", name: "QQ 2006", version: "1.0.0" },
  renderer: `(function (api) {
    const controller = (${qqRenderer})(api);
    let refreshCount = 0;
    return {
      refresh() {
        refreshCount += 1;
        document.documentElement.setAttribute('data-semantic-refresh-count', String(refreshCount));
        controller.refresh();
      },
      dispose() { controller.dispose(); }
    };
  })`,
};

function trustedRootMarkup(id = "root") {
  return `<div id="${id}"><main class="main-surface" role="main"><nav></nav><textarea></textarea></main></div>`;
}

function installSyntheticLayout(window) {
  Object.defineProperty(window.HTMLElement.prototype, "getBoundingClientRect", {
    configurable: true,
    value() {
      return this.__codexSkinTestRect || DEFAULT_TEST_RECT;
    },
  });
}

function setSyntheticRect(node, overrides = {}) {
  const rect = { ...DEFAULT_TEST_RECT, ...overrides };
  if (!("right" in overrides)) rect.right = rect.left + rect.width;
  if (!("bottom" in overrides)) rect.bottom = rect.top + rect.height;
  node.__codexSkinTestRect = rect;
}

async function createDom(body, url = targetUrl) {
  const dom = new JSDOM(
    `<!doctype html><html><head><title>Codex</title></head><body>${body}</body></html>`,
    { runScripts: "dangerously", url },
  );
  installSyntheticLayout(dom.window);
  if (dom.window.document.readyState === "loading") {
    await new Promise((resolve) =>
      dom.window.addEventListener("DOMContentLoaded", resolve, { once: true }),
    );
  }
  return dom;
}

function waitForRefresh() {
  return new Promise((resolve) => setTimeout(resolve, 300));
}

test("bootstrap owns its nodes, observes replacement DOM, and exposes cleanup", () => {
  const source = themeBootstrap(theme);
  assert.match(source, new RegExp(RUNTIME_KEY));
  assert.match(source, /MutationObserver/);
  assert.match(source, /data-codex-skin-owned/);
  assert.match(source, /data-codex-skin-native-root/);
  assert.match(source, /removeAttribute\('data-codex-skin-native-root'\)/);
  assert.match(source, /previous\.dispose/);
  assert.match(source, /getBoundingClientRect/);
  assert.doesNotMatch(source, /setAttribute\('data-codex-skin-native-surface'/);
  for (const attribute of [
    "aria-labelledby",
    "contenteditable",
    "href",
    "open",
    "popover",
    "style",
    "tabindex",
    "type",
  ]) {
    assert.match(source, new RegExp(`['"]${attribute}['"]`));
  }
  for (const role of STANDARD_CONTROL_ROLES) {
    assert.match(source, new RegExp(`['"]${role}['"]`));
  }
});

test("bootstrap executes against one trusted root without rewriting portal stacking", async (t) => {
  const dom = await createDom(trustedRootMarkup());
  t.after(() => {
    dom.window[RUNTIME_KEY]?.dispose?.();
    dom.window.close();
  });

  const result = dom.window.eval(themeBootstrap(executableTheme));
  assert.equal(result.ok, true);
  const root = dom.window.document.querySelector("#root");
  assert.equal(root?.getAttribute("data-codex-skin-native-root"), "true");

  const portal = dom.window.document.createElement("div");
  portal.id = "native-portal";
  portal.style.position = "fixed";
  portal.style.zIndex = "731";
  dom.window.document.body.appendChild(portal);
  await waitForRefresh();

  assert.equal(portal.hasAttribute("data-codex-skin-native-surface"), false);
  assert.equal(dom.window.getComputedStyle(portal).zIndex, "731");
  assert.ok(
    Number(
      dom.window.document
        .querySelector(".test-skin-frame")
        ?.getAttribute("data-refresh-count"),
    ) >= 2,
  );
});

test("persisted bootstrap skips a later ordinary web document", async (t) => {
  const source = themeBootstrap(executableTheme);
  const ordinary = await createDom(trustedRootMarkup(), "https://example.com/");
  t.after(() => ordinary.window.close());

  const result = ordinary.window.eval(source);
  assert.equal(result.ok, true);
  assert.equal(result.skipped, "untrusted-document");
  assert.equal(ordinary.window[RUNTIME_KEY], undefined);
  assert.equal(
    ordinary.window.document.documentElement.hasAttribute("data-codex-skin"),
    false,
  );
  assert.equal(
    ordinary.window.document.querySelector("[data-codex-skin-owned]"),
    null,
  );
});

test("bootstrap treats verified Windows file paths as case-insensitive", async (t) => {
  const dom = await createDom(
    trustedRootMarkup(),
    "file:///c:/fixture/app.asar/index.html",
  );
  t.after(() => {
    dom.window[RUNTIME_KEY]?.dispose?.();
    dom.window.close();
  });

  const source = buildThemeBootstrap(executableTheme, {
    targetUrl: "file:///C:/Fixture/app.asar/index.html",
    trustedFileRoot: "file:///C:/Fixture/app.asar",
  });
  const result = dom.window.eval(source);
  assert.equal(result.ok, true);
  assert.equal(result.theme.id, executableTheme.manifest.id);
});

test("bootstrap suspends when the Codex title disappears and remounts when it returns", async (t) => {
  const dom = await createDom(trustedRootMarkup());
  t.after(() => {
    dom.window[RUNTIME_KEY]?.dispose?.();
    dom.window.close();
  });
  dom.window.eval(themeBootstrap(executableTheme));
  const runtime = dom.window[RUNTIME_KEY];

  dom.window.document.title = "Other page";
  await waitForRefresh();
  assert.equal(dom.window[RUNTIME_KEY], runtime);
  assert.equal(
    dom.window.document.documentElement.hasAttribute("data-codex-skin"),
    false,
  );

  dom.window.document.title = "Codex — Task";
  await waitForRefresh();
  assert.equal(dom.window[RUNTIME_KEY], runtime);
  assert.equal(
    dom.window.document.documentElement.getAttribute("data-codex-skin"),
    "test",
  );
});

test("bootstrap rejects a generic app-shaped root without a Codex anchor", async (t) => {
  const generic = await createDom(
    '<div id="root"><main role="main"><nav></nav><textarea></textarea></main></div>',
  );
  t.after(() => generic.window.close());

  assert.throws(
    () => generic.window.eval(themeBootstrap(executableTheme)),
    /No unique trusted Codex application root/,
  );
  assert.equal(generic.window[RUNTIME_KEY], undefined);
});

test("bootstrap revalidates root replacement and trusted root attributes", async (t) => {
  const dom = await createDom(trustedRootMarkup());
  t.after(() => {
    dom.window[RUNTIME_KEY]?.dispose?.();
    dom.window.close();
  });
  dom.window.eval(themeBootstrap(executableTheme));

  const previous = dom.window.document.querySelector("#root");
  const replacement = dom.window.document.createElement("div");
  replacement.id = "root";
  replacement.innerHTML =
    '<main class="main-surface" role="main"><nav></nav><textarea></textarea></main>';
  previous.replaceWith(replacement);
  await waitForRefresh();

  assert.equal(previous.hasAttribute("data-codex-skin-native-root"), false);
  assert.equal(replacement.getAttribute("data-codex-skin-native-root"), "true");

  const beforeAttributeRefresh = Number(
    dom.window.document
      .querySelector(".test-skin-frame")
      ?.getAttribute("data-refresh-count"),
  );
  replacement.id = "app";
  await waitForRefresh();
  assert.equal(replacement.getAttribute("data-codex-skin-native-root"), "true");
  assert.ok(
    Number(
      dom.window.document
        .querySelector(".test-skin-frame")
        ?.getAttribute("data-refresh-count"),
    ) > beforeAttributeRefresh,
  );
});

test("bootstrap fails closed when the root or its strong anchor becomes non-rendered", async (t) => {
  const dom = await createDom(trustedRootMarkup());
  t.after(() => {
    dom.window[RUNTIME_KEY]?.dispose?.();
    dom.window.close();
  });
  dom.window.eval(themeBootstrap(executableTheme));
  const root = dom.window.document.querySelector("#root");
  const anchor = dom.window.document.querySelector("main.main-surface");

  root.style.display = "none";
  await waitForRefresh();
  assert.equal(
    dom.window.document.documentElement.hasAttribute("data-codex-skin"),
    false,
  );
  assert.equal(root.hasAttribute("data-codex-skin-native-root"), false);

  root.style.removeProperty("display");
  await waitForRefresh();
  assert.equal(
    dom.window.document.documentElement.getAttribute("data-codex-skin"),
    "test",
  );

  root.style.opacity = "0";
  await waitForRefresh();
  assert.equal(
    dom.window.document.documentElement.hasAttribute("data-codex-skin"),
    false,
  );

  root.style.removeProperty("opacity");
  await waitForRefresh();
  assert.equal(
    dom.window.document.documentElement.getAttribute("data-codex-skin"),
    "test",
  );

  anchor.style.setProperty("content-visibility", "hidden");
  await waitForRefresh();
  assert.equal(
    dom.window.document.documentElement.hasAttribute("data-codex-skin"),
    false,
  );

  anchor.style.removeProperty("content-visibility");
  await waitForRefresh();
  assert.equal(
    dom.window.document.documentElement.getAttribute("data-codex-skin"),
    "test",
  );

  anchor.setAttribute("aria-hidden", "true");
  await waitForRefresh();
  assert.equal(
    dom.window.document.documentElement.hasAttribute("data-codex-skin"),
    false,
  );

  anchor.removeAttribute("aria-hidden");
  await waitForRefresh();
  assert.equal(
    dom.window.document.documentElement.getAttribute("data-codex-skin"),
    "test",
  );
});

test("bootstrap fails closed for zero-size and completely offscreen trusted surfaces", async (t) => {
  const dom = await createDom(trustedRootMarkup());
  t.after(() => {
    dom.window[RUNTIME_KEY]?.dispose?.();
    dom.window.close();
  });
  dom.window.eval(themeBootstrap(executableTheme));
  const document = dom.window.document;
  const root = document.querySelector("#root");
  const anchor = document.querySelector("main.main-surface");

  setSyntheticRect(root, { right: 20, width: 0 });
  root.style.width = "0px";
  await waitForRefresh();
  assert.equal(document.documentElement.hasAttribute("data-codex-skin"), false);

  setSyntheticRect(root);
  root.style.removeProperty("width");
  await waitForRefresh();
  assert.equal(
    document.documentElement.getAttribute("data-codex-skin"),
    "test",
  );

  setSyntheticRect(anchor, { left: 1100, right: 1900 });
  anchor.style.transform = "translateX(1100px)";
  await waitForRefresh();
  assert.equal(document.documentElement.hasAttribute("data-codex-skin"), false);

  setSyntheticRect(anchor);
  anchor.style.removeProperty("transform");
  await waitForRefresh();
  assert.equal(
    document.documentElement.getAttribute("data-codex-skin"),
    "test",
  );
});

test("bootstrap suspends while the trusted root is absent and remounts when it returns", async (t) => {
  const dom = await createDom(trustedRootMarkup());
  t.after(() => {
    dom.window[RUNTIME_KEY]?.dispose?.();
    dom.window.close();
  });
  dom.window.eval(themeBootstrap(executableTheme));
  const runtime = dom.window[RUNTIME_KEY];
  const root = dom.window.document.querySelector("#root");

  root.remove();
  await waitForRefresh();
  assert.equal(dom.window[RUNTIME_KEY], runtime);
  assert.equal(root.hasAttribute("data-codex-skin-native-root"), false);
  assert.equal(
    dom.window.document.documentElement.hasAttribute("data-codex-skin"),
    false,
  );
  assert.equal(dom.window.document.querySelector(".test-skin-frame"), null);
  assert.equal(
    dom.window.document.querySelector('style[data-codex-skin-style="test"]'),
    null,
  );

  dom.window.document.body.appendChild(root);
  await waitForRefresh();
  assert.equal(dom.window[RUNTIME_KEY], runtime);
  assert.equal(root.getAttribute("data-codex-skin-native-root"), "true");
  assert.equal(
    dom.window.document.documentElement.getAttribute("data-codex-skin"),
    "test",
  );
  assert.ok(dom.window.document.querySelector(".test-skin-frame"));
});

test("bootstrap suspends for temporary root ambiguity and recovers automatically", async (t) => {
  const dom = await createDom(trustedRootMarkup());
  t.after(() => {
    dom.window[RUNTIME_KEY]?.dispose?.();
    dom.window.close();
  });
  dom.window.eval(themeBootstrap(executableTheme));
  const runtime = dom.window[RUNTIME_KEY];
  const root = dom.window.document.querySelector("#root");
  const competingRoot = dom.window.document.createElement("div");
  competingRoot.id = "app";
  competingRoot.innerHTML =
    '<main class="main-surface" role="main"><nav></nav><textarea></textarea></main>';

  dom.window.document.body.appendChild(competingRoot);
  await waitForRefresh();
  assert.equal(dom.window[RUNTIME_KEY], runtime);
  assert.equal(root.hasAttribute("data-codex-skin-native-root"), false);
  assert.equal(
    competingRoot.hasAttribute("data-codex-skin-native-root"),
    false,
  );
  assert.equal(dom.window.document.querySelector(".test-skin-frame"), null);
  assert.equal(
    dom.window.document.documentElement.hasAttribute("data-codex-skin"),
    false,
  );

  competingRoot.remove();
  await waitForRefresh();
  assert.equal(dom.window[RUNTIME_KEY], runtime);
  assert.equal(root.getAttribute("data-codex-skin-native-root"), "true");
  assert.ok(dom.window.document.querySelector(".test-skin-frame"));
});

test("bootstrap ignores streaming message text but refreshes control copy", async (t) => {
  const dom = await createDom(
    trustedRootMarkup().replace(
      "</main>",
      '<article><p id="stream-copy">start</p><button id="control-copy">Run</button></article></main>',
    ),
  );
  t.after(() => {
    dom.window[RUNTIME_KEY]?.dispose?.();
    dom.window.close();
  });
  dom.window.eval(themeBootstrap(executableTheme));
  const frame = () => dom.window.document.querySelector(".test-skin-frame");
  const refreshCount = () =>
    Number(frame()?.getAttribute("data-refresh-count"));
  const initialCount = refreshCount();
  const streamText =
    dom.window.document.querySelector("#stream-copy").firstChild;

  for (const value of ["one", "two", "three", "four"]) {
    streamText.data = value;
  }
  await waitForRefresh();
  assert.equal(refreshCount(), initialCount);

  dom.window.document.querySelector("#control-copy").firstChild.data = "Stop";
  await waitForRefresh();
  assert.ok(refreshCount() > initialCount);
});

test("observer remaps semantic composers and clears controls that lose interactivity", async (t) => {
  const dom = await createDom(
    trustedRootMarkup().replace(
      "</main>",
      [
        '<form class="composer-surface-chrome" id="dynamic-form"><div id="dynamic-editable">Draft</div></form>',
        '<section aria-label="Review"><textarea aria-label="Review comment" id="review-editor"></textarea></section>',
        '<section aria-label="Settings"><div aria-label="Custom instructions" contenteditable="true" id="settings-editor">Draft</div></section>',
        '<span id="send-label">Send</span>',
        '<span id="stop-label">Stop</span>',
        '<button id="labelled-control" type="button"></button>',
        '<div id="old-role-control" role="menuitemcheckbox">Toggle</div>',
        '<input id="dynamic-type-control" type="text">',
        '<a href="#target" id="dynamic-href-control">Target</a>',
        '<div id="dynamic-tabindex-control" tabindex="0">Focusable</div>',
        "</main>",
      ].join(""),
    ) +
      '<section id="dynamic-overlay"><button type="button">Overlay action</button></section>',
  );
  t.after(() => {
    dom.window[RUNTIME_KEY]?.dispose?.();
    dom.window.close();
  });
  dom.window.eval(themeBootstrap(semanticTheme));
  const document = dom.window.document;
  const composerForm = document.querySelector("#dynamic-form");
  const editable = document.querySelector("#dynamic-editable");
  const reviewEditor = document.querySelector("#review-editor");
  const settingsEditor = document.querySelector("#settings-editor");
  const labelled = document.querySelector("#labelled-control");
  const oldRole = document.querySelector("#old-role-control");
  const typeControl = document.querySelector("#dynamic-type-control");
  const hrefControl = document.querySelector("#dynamic-href-control");
  const tabindexControl = document.querySelector("#dynamic-tabindex-control");
  const overlay = document.querySelector("#dynamic-overlay");
  const refreshCount = () =>
    Number(
      document.documentElement.getAttribute("data-semantic-refresh-count"),
    );

  assert.equal(editable.hasAttribute("data-codex-skin-control"), false);
  assert.equal(reviewEditor.getAttribute("data-codex-skin-role"), "generic");
  assert.equal(settingsEditor.getAttribute("data-codex-skin-role"), "generic");
  assert.equal(
    reviewEditor.parentElement.hasAttribute("data-codex-skin-composer"),
    false,
  );
  assert.equal(
    settingsEditor.parentElement.hasAttribute("data-codex-skin-composer"),
    false,
  );
  editable.setAttribute("contenteditable", "plaintext-only");
  await waitForRefresh();
  assert.equal(editable.getAttribute("data-codex-skin-control"), "true");
  assert.equal(editable.getAttribute("data-codex-skin-role"), "composer-input");
  assert.equal(composerForm.getAttribute("data-codex-skin-composer"), "true");

  editable.setAttribute("contenteditable", "false");
  await waitForRefresh();
  assert.equal(editable.hasAttribute("data-codex-skin-control"), false);
  assert.equal(composerForm.hasAttribute("data-codex-skin-composer"), false);

  labelled.setAttribute("aria-labelledby", "send-label");
  await waitForRefresh();
  assert.equal(labelled.getAttribute("data-codex-skin-role"), "send");
  labelled.setAttribute("aria-labelledby", "stop-label");
  await waitForRefresh();
  assert.equal(labelled.getAttribute("data-codex-skin-role"), "stop");

  overlay.setAttribute("popover", "manual");
  await waitForRefresh();
  assert.equal(overlay.getAttribute("data-codex-skin-overlay"), "true");
  const beforeOpen = refreshCount();
  overlay.setAttribute("open", "");
  await waitForRefresh();
  assert.ok(refreshCount() > beforeOpen);
  overlay.removeAttribute("popover");
  await waitForRefresh();
  assert.equal(overlay.hasAttribute("data-codex-skin-overlay"), false);

  assert.equal(oldRole.getAttribute("data-codex-skin-control"), "true");
  oldRole.removeAttribute("role");
  await waitForRefresh();
  assert.equal(oldRole.hasAttribute("data-codex-skin-control"), false);

  for (const control of [typeControl, hrefControl, tabindexControl]) {
    assert.equal(control.getAttribute("data-codex-skin-control"), "true");
    assert.equal(control.getAttribute("data-codex-skin-role"), "generic");
  }
  typeControl.setAttribute("type", "hidden");
  hrefControl.removeAttribute("href");
  tabindexControl.setAttribute("tabindex", "-1");
  await waitForRefresh();
  for (const control of [typeControl, hrefControl, tabindexControl]) {
    assert.equal(control.hasAttribute("data-codex-skin-control"), false);
    assert.equal(control.hasAttribute("data-codex-skin-role"), false);
  }
});

test("bootstrap fails closed for unknown or ambiguous application roots", async (t) => {
  const unknown = await createDom(
    '<section><main role="main"><nav></nav><textarea></textarea></main></section>',
  );
  const ambiguous = await createDom(
    `${trustedRootMarkup("root")}${trustedRootMarkup("app")}`,
  );
  t.after(() => {
    unknown.window.close();
    ambiguous.window.close();
  });

  assert.throws(
    () => unknown.window.eval(themeBootstrap(executableTheme)),
    /No unique trusted Codex application root/,
  );
  assert.equal(
    unknown.window.document.documentElement.hasAttribute("data-codex-skin"),
    false,
  );
  assert.equal(
    unknown.window.document.querySelector("[data-codex-skin-owned]"),
    null,
  );

  assert.throws(
    () => ambiguous.window.eval(themeBootstrap(executableTheme)),
    /Multiple trusted Codex application roots/,
  );
  assert.equal(
    ambiguous.window.document.documentElement.hasAttribute("data-codex-skin"),
    false,
  );
  assert.equal(unknown.window[RUNTIME_KEY], undefined);
  assert.equal(ambiguous.window[RUNTIME_KEY], undefined);
});

test("apply registers future-document injection before immediate evaluation", async () => {
  const calls = [];
  const client = {
    async call(method, params) {
      calls.push([method, params]);
      if (method === "Page.addScriptToEvaluateOnNewDocument")
        return { identifier: "script-7" };
      if (method === "Runtime.evaluate") {
        return { result: { value: { ok: true, theme: { id: "test" } } } };
      }
      return {};
    },
  };
  const result = await applyTheme(client, theme, {
    targetUrl,
    trustedFileRoot,
  });
  assert.equal(result.scriptIdentifier, "script-7");
  assert.deepEqual(
    calls.map(([method]) => method),
    [
      "Page.enable",
      "Page.addScriptToEvaluateOnNewDocument",
      "Runtime.evaluate",
    ],
  );
  assert.equal(calls[1][1].source, calls[2][1].expression);
});

test("apply rolls back its reload hook when immediate evaluation fails", async () => {
  const calls = [];
  let evaluations = 0;
  const client = {
    async call(method) {
      calls.push(method);
      if (method === "Page.addScriptToEvaluateOnNewDocument")
        return { identifier: "rollback-me" };
      if (method === "Runtime.evaluate" && evaluations++ === 0)
        return { exceptionDetails: { text: "boom" } };
      if (method === "Runtime.evaluate")
        return { result: { value: { removed: true } } };
      return {};
    },
  };
  await assert.rejects(
    applyTheme(client, theme, { targetUrl, trustedFileRoot }),
    {
      code: "E_THEME_EVALUATE",
    },
  );
  assert.deepEqual(calls, [
    "Page.enable",
    "Page.addScriptToEvaluateOnNewDocument",
    "Runtime.evaluate",
    "Page.enable",
    "Page.removeScriptToEvaluateOnNewDocument",
    "Runtime.evaluate",
  ]);
});

test("apply rolls back when the verified document changes before evaluation", async () => {
  const calls = [];
  let evaluations = 0;
  const client = {
    async call(method) {
      calls.push(method);
      if (method === "Page.addScriptToEvaluateOnNewDocument") {
        return { identifier: "document-race" };
      }
      if (method === "Runtime.evaluate" && evaluations++ === 0) {
        return {
          result: { value: { ok: true, skipped: "untrusted-document" } },
        };
      }
      if (method === "Runtime.evaluate") {
        return { result: { value: { removed: false } } };
      }
      return {};
    },
  };

  await assert.rejects(
    applyTheme(client, theme, { targetUrl, trustedFileRoot }),
    { code: "E_THEME_RESULT" },
  );
  assert.deepEqual(calls, [
    "Page.enable",
    "Page.addScriptToEvaluateOnNewDocument",
    "Runtime.evaluate",
    "Page.enable",
    "Page.removeScriptToEvaluateOnNewDocument",
    "Runtime.evaluate",
  ]);
});

test("remove unregisters the reload hook and disposes the live renderer", async () => {
  const calls = [];
  const client = {
    async call(method, params) {
      calls.push([method, params]);
      if (method === "Runtime.evaluate")
        return { result: { value: { removed: true } } };
      return {};
    },
  };
  const result = await removeTheme(client, { scriptIdentifier: "script-7" });
  assert.equal(result.registrationRemoved, true);
  assert.match(calls.at(-1)[1].expression, new RegExp(RUNTIME_KEY));
  assert.deepEqual(
    calls.map(([method]) => method),
    [
      "Page.enable",
      "Page.removeScriptToEvaluateOnNewDocument",
      "Runtime.evaluate",
    ],
  );
});

test("remove still disposes the live runtime if hook removal fails", async () => {
  const calls = [];
  const client = {
    async call(method) {
      calls.push(method);
      if (method === "Page.removeScriptToEvaluateOnNewDocument")
        throw Object.assign(new Error("missing"), { code: "E_CDP_COMMAND" });
      if (method === "Runtime.evaluate")
        return { result: { value: { removed: true } } };
      return {};
    },
  };
  await assert.rejects(
    removeTheme(client, { scriptIdentifier: "stale" }),
    (error) =>
      error.code === "E_THEME_REMOVE_PARTIAL" &&
      error.details.registrationRemoved === false &&
      error.details.runtimeDisposed === true,
  );
  assert.deepEqual(calls, [
    "Page.enable",
    "Page.removeScriptToEvaluateOnNewDocument",
    "Runtime.evaluate",
  ]);
});

test("apply reports the script identifier when automatic rollback is incomplete", async () => {
  const client = {
    async call(method) {
      if (method === "Page.addScriptToEvaluateOnNewDocument")
        return { identifier: "recover-this-script" };
      if (method === "Page.removeScriptToEvaluateOnNewDocument")
        throw Object.assign(new Error("cannot remove hook"), {
          code: "E_CDP_COMMAND",
        });
      if (method === "Runtime.evaluate")
        return { exceptionDetails: { text: "renderer failed" } };
      return {};
    },
  };
  await assert.rejects(
    applyTheme(client, theme, { targetUrl, trustedFileRoot }),
    (error) =>
      error.code === "E_THEME_APPLY_ROLLBACK" &&
      error.details.scriptIdentifier === "recover-this-script",
  );
});
