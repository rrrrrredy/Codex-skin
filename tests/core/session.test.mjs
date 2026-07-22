import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import {
  SessionStore,
  createSession,
  errorSession,
  transitionSession,
  validateSessionStatus,
} from "../../core/session.mjs";
import { tempRoot } from "./helpers.mjs";

const NOW = new Date("2026-07-20T03:00:00.000Z");

test("session transitions validate an applied status", () => {
  let status = createSession({
    command: "apply",
    port: 9222,
    platform: "win32",
    now: NOW,
  });
  status = transitionSession(status, "discovering", {}, NOW);
  status = transitionSession(status, "connected", { target: target() }, NOW);
  status = transitionSession(
    status,
    "applied",
    {
      theme: theme(),
      injection: { scriptIdentifier: "7", appliedAt: NOW.toISOString() },
    },
    NOW,
  );
  assert.equal(validateSessionStatus(status), true);
  assert.equal(status.state, "applied");
});

test("applied status cannot omit injection metadata", () => {
  const base = createSession({
    command: "apply",
    port: 9222,
    platform: "darwin",
    now: NOW,
  });
  assert.throws(
    () =>
      transitionSession(
        base,
        "applied",
        { target: target(), theme: theme() },
        NOW,
      ),
    { code: "E_STATE_SCHEMA" },
  );
});

test("SessionStore writes and loads the same schema-valid JSON atomically", async (t) => {
  const directory = await fs.mkdtemp(
    path.join(tempRoot() || os.tmpdir(), "codex-skin-state-"),
  );
  t.after(() =>
    fs.rm(directory, {
      recursive: true,
      force: true,
      maxRetries: 5,
      retryDelay: 50,
    }),
  );
  const filename = path.join(directory, "nested", "session.json");
  const store = new SessionStore(filename);
  const status = createSession({
    command: "status",
    port: 9333,
    platform: "linux",
    now: NOW,
  });
  await store.save(status);
  await store.save(transitionSession(status, "discovering", {}, NOW));
  assert.equal((await store.load()).state, "discovering");
  assert.deepEqual(await fs.readdir(path.dirname(filename)), ["session.json"]);
});

test("error status exposes a stable code and no stack trace", () => {
  const base = createSession({
    command: "discover",
    port: 9222,
    platform: "win32",
    now: NOW,
  });
  const status = errorSession(
    base,
    Object.assign(new Error("no target"), {
      code: "E_TARGET",
      details: { count: 0 },
    }),
    NOW,
  );
  assert.deepEqual(status.error, {
    code: "E_TARGET",
    message: "no target",
    details: { count: 0 },
  });
  assert.equal("stack" in status.error, false);
});

test("runtime validation rejects fields excluded by the published schema", () => {
  const status = createSession({
    command: "status",
    port: 9222,
    platform: "win32",
    now: NOW,
  });
  assert.throws(() => validateSessionStatus({ ...status, secret: "nope" }), {
    code: "E_STATE_SCHEMA",
  });
  assert.throws(
    () =>
      validateSessionStatus({
        ...status,
        target: {
          id: "bad",
          type: "page",
          title: "Codex",
          url: "file:///codex",
          webSocketDebuggerUrl: "ws://127.0.0.1:9222@evil.example/x",
        },
      }),
    { code: "E_NOT_LOOPBACK" },
  );
});

test("SessionStore serializes concurrent operations with a process lock", async (t) => {
  const directory = await fs.mkdtemp(
    path.join(tempRoot() || os.tmpdir(), "codex-skin-lock-"),
  );
  t.after(() =>
    fs.rm(directory, {
      recursive: true,
      force: true,
      maxRetries: 5,
      retryDelay: 50,
    }),
  );
  const store = new SessionStore(path.join(directory, "session.json"));
  const events = [];
  let active = 0;
  let maximumActive = 0;
  const operation = async (name, milliseconds) => {
    active += 1;
    maximumActive = Math.max(maximumActive, active);
    events.push(`${name}:start`);
    await new Promise((resolve) => setTimeout(resolve, milliseconds));
    events.push(`${name}:end`);
    active -= 1;
  };
  await Promise.all([
    store.withLock(() => operation("first", 15)),
    store.withLock(() => operation("second", 1)),
  ]);
  assert.equal(maximumActive, 1);
  assert.equal(events.length, 4);
  assert.equal(events[0].split(":")[0], events[1].split(":")[0]);
  assert.equal(events[2].split(":")[0], events[3].split(":")[0]);
  assert.equal(
    await fs.access(`${store.filename}.lock`).then(
      () => true,
      () => false,
    ),
    false,
  );
});

function target() {
  return {
    id: "page-1",
    type: "page",
    title: "Codex",
    url: "file:///codex",
    webSocketDebuggerUrl: "ws://127.0.0.1:9222/devtools/page/page-1",
  };
}

function theme() {
  return {
    id: "qq-2006",
    name: "Codex 2006",
    version: "1.0.0",
    sha256: "a".repeat(64),
    root: "C:\\theme",
  };
}
