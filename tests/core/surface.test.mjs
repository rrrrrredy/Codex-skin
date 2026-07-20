import test from "node:test";
import assert from "node:assert/strict";
import {
  inspectThemeRuntime,
  waitForCodexSurface,
} from "../../core/surface.mjs";

test("surface verification waits for a supported Codex DOM marker", async () => {
  let calls = 0;
  const client = {
    async call() {
      calls += 1;
      return {
        result: {
          value: {
            ok: calls > 1,
            matched: calls > 1 ? ["main.main-surface"] : [],
            title: "Codex",
            url: "app://codex/",
          },
        },
      };
    },
  };
  const result = await waitForCodexSurface(client, {
    timeoutMs: 100,
    intervalMs: 1,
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
            ok: false,
            matched: [],
            title: "Codex",
            url: "app://codex/",
          },
        },
      };
    },
  };
  await assert.rejects(
    waitForCodexSurface(client, { timeoutMs: 2, intervalMs: 1 }),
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
