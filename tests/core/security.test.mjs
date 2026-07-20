import test from "node:test";
import assert from "node:assert/strict";
import path from "node:path";
import {
  assertContainedPath,
  assertLoopbackUrl,
  normalizePort,
} from "../../core/security.mjs";

test("normalizePort accepts only the valid integer range", () => {
  assert.equal(normalizePort("9222"), 9222);
  for (const value of [0, 65_536, -1, 1.5, "9x", undefined]) {
    assert.throws(() => normalizePort(value), { code: "E_PORT" });
  }
});

test("CDP URLs require exact IPv4 loopback and an allowed protocol", () => {
  assert.equal(
    assertLoopbackUrl("ws://127.0.0.1:9222/devtools/page/a", ["ws:"]).hostname,
    "127.0.0.1",
  );
  assert.throws(() => assertLoopbackUrl("ws://localhost:9222/x", ["ws:"]), {
    code: "E_NOT_LOOPBACK",
  });
  assert.throws(() => assertLoopbackUrl("ws://192.168.1.8:9222/x", ["ws:"]), {
    code: "E_NOT_LOOPBACK",
  });
  assert.throws(
    () => assertLoopbackUrl("https://127.0.0.1:9222/x", ["http:"]),
    { code: "E_PROTOCOL" },
  );
  assert.throws(
    () => assertLoopbackUrl("ws://user:pass@127.0.0.1:9222/x", ["ws:"]),
    { code: "E_CREDENTIALS" },
  );
});

test("path containment accepts descendants and rejects traversal", () => {
  const root = path.resolve("themes", "safe");
  assert.equal(
    assertContainedPath(root, path.join(root, "skin.css")),
    path.join(root, "skin.css"),
  );
  assert.throws(
    () => assertContainedPath(root, path.resolve(root, "..", "outside.css")),
    { code: "E_PATH_ESCAPE" },
  );
});
