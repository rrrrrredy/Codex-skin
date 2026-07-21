import test from "node:test";
import assert from "node:assert/strict";
import { JSDOM } from "jsdom";
import {
  inspectCodexSurface,
  inspectThemeRuntime,
  waitForCodexSurface,
} from "../../core/surface.mjs";

function clientForDom(dom) {
  return {
    async call(method, params) {
      assert.equal(method, "Runtime.evaluate");
      return { result: { value: dom.window.eval(params.expression) } };
    },
  };
}

const DEFAULT_TEST_RECT = Object.freeze({
  bottom: 620,
  height: 600,
  left: 20,
  right: 820,
  top: 20,
  width: 800,
});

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

function createSurfaceDom(body) {
  const dom = new JSDOM(
    `<!doctype html><html><head><title>Codex</title></head><body>${body}</body></html>`,
    { runScripts: "dangerously", url: "file:///fixture/app.asar/index.html" },
  );
  installSyntheticLayout(dom.window);
  return dom;
}

const targetUrl = "file:///fixture/app.asar/index.html";
const trustedFileRoot = "file:///fixture/app.asar";

test("surface inspection accepts exactly one trusted root", async (t) => {
  const dom = createSurfaceDom(
    '<div id="root"><main class="main-surface" role="main"><nav></nav><textarea></textarea></main></div>',
  );
  t.after(() => dom.window.close());
  const result = await inspectCodexSurface(clientForDom(dom), {
    targetUrl,
    trustedFileRoot,
  });
  assert.equal(result.ok, true);
  assert.equal(result.rootCount, 1);
  assert.deepEqual(Array.from(result.matched), ["main.main-surface"]);
});

test("surface inspection rejects hidden roots and hidden strong anchors", async (t) => {
  const cases = [
    {
      label: "root hidden attribute",
      markup: '<div id="root" hidden><main class="main-surface"></main></div>',
    },
    {
      label: "root aria-hidden",
      markup:
        '<div id="root" aria-hidden="true"><main class="main-surface"></main></div>',
    },
    {
      label: "root display none",
      markup:
        '<div id="root" style="display:none"><main class="main-surface"></main></div>',
    },
    {
      label: "root visibility hidden",
      markup:
        '<div id="root" style="visibility:hidden"><main class="main-surface"></main></div>',
    },
    {
      label: "root visibility collapse",
      markup:
        '<div id="root" style="visibility:collapse"><main class="main-surface"></main></div>',
    },
    {
      label: "root opacity zero",
      markup:
        '<div id="root" style="opacity:0"><main class="main-surface"></main></div>',
    },
    {
      label: "root content visibility hidden",
      markup:
        '<div id="root" style="content-visibility:hidden"><main class="main-surface"></main></div>',
    },
    {
      label: "anchor hidden attribute",
      markup: '<div id="root"><main class="main-surface" hidden></main></div>',
    },
    {
      label: "anchor aria-hidden ancestor",
      markup:
        '<div id="root"><section aria-hidden="true"><main class="main-surface"></main></section></div>',
    },
    {
      label: "anchor display none",
      markup:
        '<div id="root"><main class="main-surface" style="display:none"></main></div>',
    },
    {
      label: "anchor visibility hidden",
      markup:
        '<div id="root"><main class="main-surface" style="visibility:hidden"></main></div>',
    },
    {
      label: "anchor visibility collapse",
      markup:
        '<div id="root"><main class="main-surface" style="visibility:collapse"></main></div>',
    },
    {
      label: "anchor opacity zero",
      markup:
        '<div id="root"><main class="main-surface" style="opacity:0"></main></div>',
    },
    {
      label: "anchor content visibility hidden",
      markup:
        '<div id="root"><main class="main-surface" style="content-visibility:hidden"></main></div>',
    },
  ];

  for (const entry of cases) {
    const dom = createSurfaceDom(entry.markup);
    t.after(() => dom.window.close());
    const result = await inspectCodexSurface(clientForDom(dom), {
      targetUrl,
      trustedFileRoot,
    });
    assert.equal(result.ok, false, entry.label);
    assert.deepEqual(Array.from(result.matched), [], entry.label);
  }
});

test("surface inspection rejects zero-size and completely offscreen geometry", async (t) => {
  const cases = [
    {
      label: "zero-width root",
      selector: "#root",
      rect: { right: 20, width: 0 },
    },
    {
      label: "zero-height anchor",
      selector: "main.main-surface",
      rect: { bottom: 20, height: 0 },
    },
    {
      label: "root completely right of viewport",
      selector: "#root",
      rect: { left: 1100, right: 1900 },
    },
    {
      label: "anchor completely above viewport",
      selector: "main.main-surface",
      rect: { bottom: -20, top: -620 },
    },
  ];

  for (const entry of cases) {
    const dom = createSurfaceDom(
      '<div id="root"><main class="main-surface"></main></div>',
    );
    t.after(() => dom.window.close());
    setSyntheticRect(
      dom.window.document.querySelector(entry.selector),
      entry.rect,
    );
    const result = await inspectCodexSurface(clientForDom(dom), {
      targetUrl,
      trustedFileRoot,
    });
    assert.equal(result.ok, false, entry.label);
    assert.deepEqual(Array.from(result.matched), [], entry.label);
  }
});

test("surface inspection rejects generic and ambiguous document structures", async (t) => {
  const generic = createSurfaceDom(
    '<div id="root"><main role="main"><nav></nav><textarea></textarea></main></div>',
  );
  const ambiguous = createSurfaceDom(
    '<div id="root"><main class="main-surface"></main></div><div id="app"><main class="main-surface"></main></div>',
  );
  t.after(() => {
    generic.window.close();
    ambiguous.window.close();
  });

  const genericResult = await inspectCodexSurface(clientForDom(generic), {
    targetUrl,
    trustedFileRoot,
  });
  assert.equal(genericResult.ok, false);
  assert.equal(genericResult.rootCount, 1);

  const ambiguousResult = await inspectCodexSurface(clientForDom(ambiguous), {
    targetUrl,
    trustedFileRoot,
  });
  assert.equal(ambiguousResult.ok, false);
  assert.equal(ambiguousResult.rootCount, 2);
});

test("surface verification waits for a supported Codex DOM marker", async () => {
  let calls = 0;
  const client = {
    async call() {
      calls += 1;
      return {
        result: {
          value: {
            domOk: calls > 1,
            matched: calls > 1 ? ["main.main-surface"] : [],
            title: "Codex",
            url: targetUrl,
            rootCount: calls > 1 ? 1 : 0,
          },
        },
      };
    },
  };
  const result = await waitForCodexSurface(client, {
    timeoutMs: 100,
    intervalMs: 1,
    targetUrl,
    trustedFileRoot,
  });
  assert.equal(result.ok, true);
  assert.equal(calls, 2);
});

test("surface verification rejects a page without a Codex DOM marker", async () => {
  const client = {
    async call() {
      return {
        result: {
          value: {
            domOk: false,
            matched: [],
            title: "Codex",
            url: targetUrl,
            rootCount: 0,
          },
        },
      };
    },
  };
  await assert.rejects(
    waitForCodexSurface(client, {
      timeoutMs: 2,
      intervalMs: 1,
      targetUrl,
      trustedFileRoot,
    }),
    { code: "E_CODEX_FINGERPRINT" },
  );
});

test("runtime inspection returns the live descriptor", async () => {
  const descriptor = {
    id: "qq-2006",
    version: "1.0.0",
    sha256: "a".repeat(64),
  };
  const client = {
    async call() {
      return { result: { value: { active: true, descriptor } } };
    },
  };
  assert.deepEqual(await inspectThemeRuntime(client, "__KEY__"), {
    active: true,
    descriptor,
  });
});
