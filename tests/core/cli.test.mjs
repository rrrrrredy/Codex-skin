import test from "node:test";
import assert from "node:assert/strict";
import {
  createPublicSummary,
  executeCommand,
  main,
  parseArgs,
} from "../../core/cli.mjs";
import { CodexSkinError } from "../../core/errors.mjs";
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

test("main emits only a safe lifecycle summary while persisted state keeps cleanup data", async () => {
  const sensitive = {
    title: "PRIVATE_TITLE_SENTINEL",
    url: "file:///C:/Users/PRIVATE_URL_SENTINEL/app.asar/index.html",
    websocket: "ws://127.0.0.1:9222/devtools/page/PRIVATE_WEBSOCKET_SENTINEL",
    themeRoot: "C:\\Users\\PRIVATE_THEME_ROOT_SENTINEL\\qq-2006",
    scriptIdentifier: "PRIVATE_SCRIPT_IDENTIFIER_SENTINEL",
    trustedRoot: "file:///C:/Users/PRIVATE_URL_SENTINEL/app.asar",
  };
  const privateTarget = {
    ...target,
    title: sensitive.title,
    url: sensitive.url,
    webSocketDebuggerUrl: sensitive.websocket,
  };
  const store = new MemoryStore();
  const theme = {
    root: sensitive.themeRoot,
    manifest: {
      id: "qq-2006",
      name: "Codex 2006",
      version: "1.0.0",
      compatibility: { platforms: ["win32", "darwin"] },
    },
    sha256: "b".repeat(64),
    css: "body{}",
    renderer: "(function () {})",
  };
  const dependencies = {
    platform: "win32",
    now: () => new Date("2026-07-20T04:00:00.000Z"),
    store,
    discover: async () => privateTarget,
    loadTheme: async () => theme,
    verifySurface: async () => ({ ok: true, matched: ["main"] }),
    inspectRuntime: async () => ({
      active: true,
      descriptor: {
        id: theme.manifest.id,
        version: theme.manifest.version,
        sha256: theme.sha256,
      },
    }),
    connect: async () => ({
      async call(method, params) {
        if (method === "Page.addScriptToEvaluateOnNewDocument") {
          return { identifier: sensitive.scriptIdentifier };
        }
        if (
          method === "Runtime.evaluate" &&
          params.expression.includes("removed:")
        ) {
          return { result: { value: { removed: true } } };
        }
        if (method === "Runtime.evaluate") {
          return {
            result: { value: { ok: true, theme: { id: theme.manifest.id } } },
          };
        }
        return {};
      },
      async close() {},
    }),
  };

  const applied = await invokeMainForTest(
    [
      "apply",
      "--port",
      "9222",
      "--state",
      "private-state.json",
      "--trusted-file-root",
      sensitive.trustedRoot,
    ],
    dependencies,
  );
  assert.equal(applied.exitCode, 0);
  assert.deepEqual(applied.value, {
    schema_version: 1,
    ok: true,
    action: "apply",
    state: "applied",
    port: 9222,
    applied: true,
    removed: false,
    injection_present: true,
    theme: {
      id: "qq-2006",
      version: "1.0.0",
      sha256: "b".repeat(64),
    },
    error: null,
  });
  assertPublicOutputIsRedacted(applied.stdout, Object.values(sensitive));
  assert.equal(store.value.target.title, sensitive.title);
  assert.equal(store.value.target.url, sensitive.url);
  assert.equal(store.value.target.webSocketDebuggerUrl, sensitive.websocket);
  assert.equal(store.value.theme.root, sensitive.themeRoot);
  assert.equal(
    store.value.injection.scriptIdentifier,
    sensitive.scriptIdentifier,
  );

  const status = await invokeMainForTest(
    ["status", "--port", "9222", "--state", "private-state.json"],
    dependencies,
  );
  assert.equal(status.exitCode, 0);
  assert.equal(status.value.action, "status");
  assert.equal(status.value.state, "applied");
  assert.equal(status.value.applied, true);
  assert.equal(status.value.injection_present, true);
  assertPublicOutputIsRedacted(status.stdout, Object.values(sensitive));

  const removed = await invokeMainForTest(
    ["remove", "--port", "9222", "--state", "private-state.json"],
    dependencies,
  );
  assert.equal(removed.exitCode, 0);
  assert.equal(removed.value.action, "remove");
  assert.equal(removed.value.state, "removed");
  assert.equal(removed.value.applied, false);
  assert.equal(removed.value.removed, true);
  assert.equal(removed.value.injection_present, false);
  assertPublicOutputIsRedacted(removed.stdout, Object.values(sensitive));
});

test("main exposes only an error code and preserves a nonzero failure exit", async () => {
  const sensitiveMessage =
    "PRIVATE_ERROR_MESSAGE_SENTINEL at https://private.example/secret-title";
  const sensitiveDetails = "PRIVATE_ERROR_DETAILS_SENTINEL";
  const store = new MemoryStore();
  const result = await invokeMainForTest(
    ["status", "--port", "9222", "--state", "private-state.json"],
    {
      platform: "win32",
      store,
      discover: async () => {
        throw new CodexSkinError("E_PRIVATE_TEST", sensitiveMessage, {
          details: sensitiveDetails,
          url: "https://private.example/details",
        });
      },
    },
  );

  assert.equal(result.exitCode, 1);
  assert.deepEqual(result.value.error, { code: "E_PRIVATE_TEST" });
  assert.equal(result.value.ok, false);
  assert.equal(result.value.state, "error");
  assert.equal(result.value.injection_present, false);
  assertPublicOutputIsRedacted(result.stdout, [
    sensitiveMessage,
    sensitiveDetails,
    "https://private.example/details",
    "private-title",
  ]);
  assert.equal(store.value.error.message, sensitiveMessage);
  assert.equal(store.value.error.details.details, sensitiveDetails);
});

test("public summary bounds every value and remains parseable for malicious objects", () => {
  const pathSentinel =
    "C:\\Users\\PRIVATE_PATH_SENTINEL\\Codex\\secret-title.txt";
  const urlSentinel = "https://private.example/PRIVATE_URL_SENTINEL";
  const longSentinel = `PRIVATE_LONG_SENTINEL_${"x".repeat(512)}`;
  const controlSentinel = "PRIVATE_CONTROL_SENTINEL\u0000\n\r\t";
  const stdout = `${JSON.stringify(
    createPublicSummary({
      ok: true,
      status: {
        command: `apply:${pathSentinel}`,
        state: longSentinel,
        port: -9222,
        target: {
          title: controlSentinel,
          url: urlSentinel,
          webSocketDebuggerUrl: `ws://127.0.0.1:9222/${pathSentinel}`,
        },
        theme: {
          id: pathSentinel,
          version: controlSentinel,
          sha256: "f".repeat(63) + urlSentinel,
          root: pathSentinel,
        },
        injection: { scriptIdentifier: longSentinel },
        error: {
          code: `E_PRIVATE\n${urlSentinel}`,
          message: controlSentinel,
          details: { path: pathSentinel, oversized: longSentinel },
        },
      },
    }),
  )}\n`;

  const parsed = JSON.parse(stdout);
  assert.deepEqual(parsed, {
    schema_version: 1,
    ok: true,
    action: null,
    state: null,
    port: null,
    applied: false,
    removed: false,
    injection_present: true,
    theme: { id: null, version: null, sha256: null },
    error: { code: "E_INTERNAL" },
  });
  assertPublicOutputIsRedacted(stdout, [
    pathSentinel,
    urlSentinel,
    longSentinel,
    controlSentinel,
    "PRIVATE_PATH_SENTINEL",
    "PRIVATE_URL_SENTINEL",
    "PRIVATE_LONG_SENTINEL",
    "PRIVATE_CONTROL_SENTINEL",
  ]);
});

async function invokeMainForTest(argv, dependencies) {
  let stdout = "";
  let stderr = "";
  const exitCode = await main(
    argv,
    {
      stdout: { write: (chunk) => (stdout += String(chunk)) },
      stderr: { write: (chunk) => (stderr += String(chunk)) },
    },
    dependencies,
  );
  assert.equal(stderr, "");
  return { exitCode, stdout, value: JSON.parse(stdout) };
}

function assertPublicOutputIsRedacted(stdout, sentinels) {
  for (const sentinel of sentinels) {
    assert.equal(
      stdout.includes(sentinel),
      false,
      `public stdout leaked sensitive sentinel: ${sentinel}`,
    );
  }
}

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
