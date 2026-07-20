import test from "node:test";
import assert from "node:assert/strict";
import {
  discoverCodexTarget,
  listCodexTargets,
} from "../../core/discovery.mjs";
import { startDiscoveryServer } from "./helpers.mjs";

test("discovery selects the Codex page and filters unsafe target types", async (t) => {
  let port;
  const local = await startDiscoveryServer((request, response) => {
    response.setHeader("content-type", "application/json");
    response.end(
      JSON.stringify([
        {
          id: "worker",
          type: "service_worker",
          webSocketDebuggerUrl: `ws://127.0.0.1:${port}/worker`,
        },
        {
          id: "other",
          type: "page",
          title: "Other",
          url: "file:///other",
          webSocketDebuggerUrl: `ws://127.0.0.1:${port}/devtools/page/other`,
        },
        {
          id: "codex",
          type: "page",
          title: "Codex",
          url: "file:///codex/app.html",
          webSocketDebuggerUrl: `ws://127.0.0.1:${port}/devtools/page/codex`,
        },
      ]),
    );
  });
  port = local.port;
  t.after(local.close);
  const target = await discoverCodexTarget({ port });
  assert.equal(target.id, "codex");
  assert.equal(Object.isFrozen(target), true);
  assert.deepEqual(
    (await listCodexTargets({ port })).map((item) => item.id),
    ["codex"],
  );
});

test("discovery rejects a target that redirects the WebSocket off loopback", async (t) => {
  const local = await startDiscoveryServer((_request, response) => {
    response.end(
      JSON.stringify([
        {
          id: "bad",
          type: "page",
          title: "Codex",
          url: "file:///codex",
          webSocketDebuggerUrl: "ws://example.com:9222/devtools/page/bad",
        },
      ]),
    );
  });
  t.after(local.close);
  await assert.rejects(discoverCodexTarget({ port: local.port }), {
    code: "E_NOT_LOOPBACK",
  });
});

test("discovery rejects a loopback target on a different port", async (t) => {
  const local = await startDiscoveryServer((_request, response) => {
    response.end(
      JSON.stringify([
        {
          id: "bad-port",
          type: "page",
          title: "Codex",
          url: "file:///codex",
          webSocketDebuggerUrl: "ws://127.0.0.1:1/devtools/page/bad",
        },
      ]),
    );
  });
  t.after(local.close);
  await assert.rejects(discoverCodexTarget({ port: local.port }), {
    code: "E_PORT_MISMATCH",
  });
});

test("discovery rejects a web page spoofing the Codex title", async (t) => {
  let port;
  const local = await startDiscoveryServer((_request, response) => {
    response.end(
      JSON.stringify([
        {
          id: "spoof",
          type: "page",
          title: "Codex",
          url: "https://example.com/codex",
          webSocketDebuggerUrl: `ws://127.0.0.1:${port}/devtools/page/spoof`,
        },
      ]),
    );
  });
  port = local.port;
  t.after(local.close);
  await assert.rejects(discoverCodexTarget({ port }), { code: "E_TARGET" });
});
