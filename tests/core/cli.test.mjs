import test from "node:test";
import assert from "node:assert/strict";
import { executeCommand, parseArgs } from "../../core/cli.mjs";
import { startCdpServer } from "./helpers.mjs";

const target = {
  id: "page-1",
  type: "page",
  title: "Codex",
  url: "file:///fixture/app.asar/index.html",
  webSocketDebuggerUrl: "ws://127.0.0.1:9222/devtools/page/page-1",
};
const trustedFileRoot = "file:///fixture/app.asar";

test("CLI parser keeps the platform contract and rejects unsafe ports", () => {
  assert.deepEqual(
    parseArgs(["status", "--port", "9222", "--state", "state.json", "--json"]),
    {
      command: "status",
      json: true,
      pretty: false,
      timeoutMs: 5000,
      port: 9222,
      state: "state.json",
    },
  );
  assert.throws(() => parseArgs(["apply", "--port", "0"]), { code: "E_PORT" });
  assert.throws(() => parseArgs(["apply", "--port", "9222", "--wat"]), {
    code: "E_ARGUMENT",
  });
  assert.throws(() => parseArgs(["apply", "--port", "9222"]), {
    code: "E_STATE_REQUIRED",
  });
});

test("apply and remove share a persisted script identifier", async () => {
  const store = new MemoryStore();
  const calls = [];
  const dependencies = {
    platform: "win32",
    now: () => new Date("2026-07-20T03:00:00.000Z"),
    store,
    discover: async () => target,
    loadTheme: async () => ({
      root: "D:\\Codex\\Codex-skin\\themes\\qq-2006",
      manifest: {
        id: "qq-2006",
        name: "Codex 2006",
        version: "1.0.0",
        compatibility: { platforms: ["win32", "darwin"] },
      },
      sha256: "a".repeat(64),
      css: "body{}",
      renderer: "(function () {})",
    }),
    verifySurface: async () => ({ ok: true, matched: ['[role="main"]'] }),
    connect: async () => ({
      async call(method, params) {
        calls.push([method, params]);
        if (method === "Page.addScriptToEvaluateOnNewDocument")
          return { identifier: "script-42" };
        if (
          method === "Runtime.evaluate" &&
          params.expression.includes("removed:")
        ) {
          return { result: { value: { removed: true } } };
        }
        if (method === "Runtime.evaluate") {
          return {
            result: { value: { ok: true, theme: { id: "qq-2006" } } },
          };
        }
        return {};
      },
      async close() {},
    }),
  };
  const applied = await executeCommand(
    {
      command: "apply",
      port: 9222,
      timeoutMs: 5000,
      trustedFileRoot,
    },
    dependencies,
  );
  assert.equal(applied.ok, true);
  assert.equal(applied.status.state, "applied");
  assert.equal(applied.status.injection.scriptIdentifier, "script-42");

  calls.length = 0;
  const reapplied = await executeCommand(
    {
      command: "apply",
      port: 9222,
      timeoutMs: 5000,
      trustedFileRoot,
    },
    dependencies,
  );
  assert.equal(reapplied.ok, true);
  assert.deepEqual(
    calls.map(([method]) => method),
    [
      "Page.enable",
      "Page.removeScriptToEvaluateOnNewDocument",
      "Runtime.evaluate",
      "Page.enable",
      "Page.addScriptToEvaluateOnNewDocument",
      "Runtime.evaluate",
    ],
  );

  calls.length = 0;
  const removed = await executeCommand(
    { command: "remove", port: 9222, timeoutMs: 5000 },
    dependencies,
  );
  assert.equal(removed.ok, true);
  assert.equal(removed.status.state, "removed");
  assert.equal(removed.status.injection, null);
  assert.deepEqual(
    calls.map(([method]) => method),
    [
      "Page.enable",
      "Page.removeScriptToEvaluateOnNewDocument",
      "Runtime.evaluate",
    ],
  );
});

test("remove fails safely when no saved reload-hook identifier exists", async () => {
  const result = await executeCommand(
    { command: "remove", port: 9222, timeoutMs: 5000 },
    {
      platform: "darwin",
      store: new MemoryStore(),
      discover: async () => target,
      connect: async () => ({
        async call() {
          return {};
        },
        async close() {},
      }),
    },
  );
  assert.equal(result.ok, false);
  assert.equal(result.status.state, "error");
  assert.equal(result.status.error.code, "E_STATE_REQUIRED");
});

test("remove reconnects to the remembered target for cleanup after navigation", async () => {
  const store = new MemoryStore();
  const discoverCalls = [];
  let navigated = false;
  const dependencies = {
    platform: "win32",
    store,
    discover: async (options) => {
      discoverCalls.push(options);
      return navigated
        ? { ...target, title: "Example", url: "https://example.com/" }
        : target;
    },
    loadTheme: async () => ({
      root: "D:\\Codex\\Codex-skin\\themes\\qq-2006",
      manifest: {
        id: "qq-2006",
        name: "Codex 2006",
        version: "1.0.0",
        compatibility: { platforms: ["win32", "darwin"] },
      },
      sha256: "a".repeat(64),
      css: "body{}",
      renderer: "(function () {})",
    }),
    verifySurface: async () => ({ ok: true, matched: ["main.main-surface"] }),
    connect: async () => ({
      async call(method, params) {
        if (method === "Page.addScriptToEvaluateOnNewDocument") {
          return { identifier: "cleanup-after-navigation" };
        }
        if (
          method === "Runtime.evaluate" &&
          params.expression.includes("removed:")
        ) {
          return { result: { value: { removed: true } } };
        }
        if (method === "Runtime.evaluate") {
          return {
            result: { value: { ok: true, theme: { id: "qq-2006" } } },
          };
        }
        return {};
      },
      async close() {},
    }),
  };

  const applied = await executeCommand(
    {
      command: "apply",
      port: 9222,
      timeoutMs: 5000,
      trustedFileRoot,
    },
    dependencies,
  );
  assert.equal(applied.ok, true);

  navigated = true;
  const removed = await executeCommand(
    { command: "remove", port: 9222, timeoutMs: 5000 },
    dependencies,
  );
  assert.equal(removed.ok, true);
  assert.equal(removed.status.state, "removed");
  assert.equal(discoverCalls.at(-1).cleanupOnly, true);
  assert.equal(discoverCalls.at(-1).targetId, target.id);
});

test("full core path discovers, upgrades WebSocket, loads the theme, and applies via CDP", async (t) => {
  let local;
  const methods = [];
  local = await startCdpServer(
    async (command) => {
      methods.push(command.method);
      if (command.method === "Page.addScriptToEvaluateOnNewDocument")
        return { identifier: "integration-script" };
      if (
        command.method === "Runtime.evaluate" &&
        command.params.expression.includes("domOk: candidates.length")
      ) {
        return {
          result: {
            value: {
              domOk: true,
              matched: ["main.main-surface"],
              rootCount: 1,
              title: "Codex",
              url: "file:///fixture/app.asar/index.html",
            },
          },
        };
      }
      if (command.method === "Runtime.evaluate") {
        return {
          result: { value: { ok: true, theme: { id: "qq-2006" } } },
        };
      }
      return {};
    },
    (_request, response) => {
      response.setHeader("content-type", "application/json");
      response.end(
        JSON.stringify([
          {
            id: "integration-page",
            type: "page",
            title: "Codex",
            url: "file:///fixture/app.asar/index.html",
            webSocketDebuggerUrl: `ws://127.0.0.1:${local.port}/devtools/page/integration-page`,
          },
        ]),
      );
    },
  );
  t.after(local.close);
  const result = await executeCommand(
    {
      command: "apply",
      port: local.port,
      timeoutMs: 5000,
      trustedFileRoot,
    },
    { platform: "win32", store: new MemoryStore() },
  );
  assert.equal(result.ok, true, result.status.error?.message);
  assert.equal(result.status.theme.id, "qq-2006");
  assert.equal(result.status.injection.scriptIdentifier, "integration-script");
  assert.deepEqual(methods, [
    "Runtime.evaluate",
    "Page.enable",
    "Page.addScriptToEvaluateOnNewDocument",
    "Runtime.evaluate",
  ]);
});

class MemoryStore {
  constructor() {
    this.value = null;
  }
  async load() {
    return this.value;
  }
  async save(value) {
    this.value = structuredClone(value);
    return value;
  }
}
