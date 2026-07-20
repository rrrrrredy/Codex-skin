import test from "node:test";
import assert from "node:assert/strict";
import { CdpClient } from "../../core/cdp-client.mjs";
import { startCdpServer } from "./helpers.mjs";

test("zero-dependency WebSocket transports CDP calls, events, errors, and large payloads", async (t) => {
  let eventSocket;
  const local = await startCdpServer((command, socket) => {
    eventSocket = socket;
    if (command.method === "Bad.method") throw new Error("expected failure");
    return { echoed: command.params, padding: "x".repeat(70_000) };
  });
  t.after(local.close);
  const client = await CdpClient.connect(
    `ws://127.0.0.1:${local.port}/devtools/page/test`,
  );
  t.after(() => client.close());
  const result = await client.call("Runtime.evaluate", { expression: "1 + 1" });
  assert.deepEqual(result.echoed, { expression: "1 + 1" });
  assert.equal(result.padding.length, 70_000);
  await assert.rejects(client.call("Bad.method"), { code: "E_CDP_COMMAND" });
  const event = new Promise((resolve) =>
    client.once("event", (...args) => resolve(args)),
  );
  local.sendEvent(eventSocket, "Runtime.consoleAPICalled", { type: "log" });
  assert.deepEqual(await event, ["Runtime.consoleAPICalled", { type: "log" }]);
});
