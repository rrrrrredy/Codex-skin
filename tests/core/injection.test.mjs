import test from "node:test";
import assert from "node:assert/strict";
import {
  RUNTIME_KEY,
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

test("bootstrap owns its nodes, observes replacement DOM, and exposes cleanup", () => {
  const source = buildThemeBootstrap(theme);
  assert.match(source, new RegExp(RUNTIME_KEY));
  assert.match(source, /MutationObserver/);
  assert.match(source, /data-codex-skin-owned/);
  assert.match(source, /data-codex-skin-native-root/);
  assert.match(source, /removeAttribute\('data-codex-skin-native-root'\)/);
  assert.match(source, /previous\.dispose/);
});

test("apply registers future-document injection before immediate evaluation", async () => {
  const calls = [];
  const client = {
    async call(method, params) {
      calls.push([method, params]);
      if (method === "Page.addScriptToEvaluateOnNewDocument")
        return { identifier: "script-7" };
      if (method === "Runtime.evaluate")
        return { result: { value: { ok: true } } };
      return {};
    },
  };
  const result = await applyTheme(client, theme);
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
  await assert.rejects(applyTheme(client, theme), { code: "E_THEME_EVALUATE" });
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
    applyTheme(client, theme),
    (error) =>
      error.code === "E_THEME_APPLY_ROLLBACK" &&
      error.details.scriptIdentifier === "recover-this-script",
  );
});
