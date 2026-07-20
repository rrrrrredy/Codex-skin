import crypto from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";
import { CodexSkinError } from "./errors.mjs";
import { assertLoopbackUrl, normalizePort } from "./security.mjs";

export const SESSION_SCHEMA_VERSION = 1;
export const SESSION_STATES = Object.freeze([
  "idle",
  "discovering",
  "connected",
  "applied",
  "removed",
  "error",
]);

export class SessionStore {
  constructor(filename) {
    if (
      filename !== undefined &&
      (typeof filename !== "string" || filename.length === 0)
    ) {
      throw new CodexSkinError(
        "E_STATE_PATH",
        "State path must be a non-empty string.",
      );
    }
    this.filename = filename ? path.resolve(filename) : null;
  }

  async load() {
    if (!this.filename) return null;
    let text;
    try {
      text = await fs.readFile(this.filename, "utf8");
    } catch (error) {
      if (error?.code === "ENOENT") return null;
      throw new CodexSkinError(
        "E_STATE_READ",
        "Unable to read session state.",
        { filename: this.filename },
        { cause: error },
      );
    }
    let value;
    try {
      value = JSON.parse(text);
    } catch (error) {
      throw new CodexSkinError(
        "E_STATE_JSON",
        "Session state contains invalid JSON.",
        { filename: this.filename },
        { cause: error },
      );
    }
    validateSessionStatus(value);
    return value;
  }

  async save(status) {
    validateSessionStatus(status);
    if (!this.filename) return status;
    const directory = path.dirname(this.filename);
    await fs.mkdir(directory, { recursive: true });
    const temporary = path.join(
      directory,
      `.${path.basename(this.filename)}.${process.pid}.${crypto.randomBytes(6).toString("hex")}.tmp`,
    );
    try {
      await fs.writeFile(temporary, `${JSON.stringify(status, null, 2)}\n`, {
        encoding: "utf8",
        mode: 0o600,
        flag: "wx",
      });
      await fs.rename(temporary, this.filename);
    } catch (error) {
      try {
        await fs.unlink(temporary);
      } catch (_) {}
      throw new CodexSkinError(
        "E_STATE_WRITE",
        "Unable to persist session state.",
        { filename: this.filename },
        { cause: error },
      );
    }
    return status;
  }

  async withLock(callback, options = {}) {
    if (typeof callback !== "function")
      throw new TypeError("Session lock callback is required.");
    if (!this.filename) return callback();
    const timeoutMs = options.timeoutMs ?? 5_000;
    if (
      !Number.isSafeInteger(timeoutMs) ||
      timeoutMs < 1 ||
      timeoutMs > 2_147_483_647
    ) {
      throw new CodexSkinError(
        "E_TIMEOUT_VALUE",
        "Lock timeout must be a positive 32-bit integer.",
      );
    }
    const directory = path.dirname(this.filename);
    const lockPath = `${this.filename}.lock`;
    await fs.mkdir(directory, { recursive: true });
    const deadline = Date.now() + timeoutMs;
    let handle;
    while (!handle) {
      try {
        handle = await fs.open(lockPath, "wx", 0o600);
      } catch (error) {
        if (error?.code !== "EEXIST")
          throw new CodexSkinError(
            "E_STATE_LOCK",
            "Unable to acquire the session lock.",
            { lockPath },
            { cause: error },
          );
        if (await clearDeadProcessLock(lockPath)) continue;
        if (Date.now() >= deadline) {
          throw new CodexSkinError(
            "E_STATE_LOCKED",
            "Another Codex Skin operation owns the session lock.",
            { lockPath },
          );
        }
        await delay(Math.min(50, Math.max(1, deadline - Date.now())));
      }
    }
    try {
      await handle.writeFile(
        `${JSON.stringify({ pid: process.pid, createdAt: new Date().toISOString() })}\n`,
        "utf8",
      );
    } catch (error) {
      try {
        await handle.close();
      } catch (_) {}
      try {
        await fs.unlink(lockPath);
      } catch (_) {}
      throw new CodexSkinError(
        "E_STATE_LOCK",
        "Unable to initialize the session lock.",
        { lockPath },
        { cause: error },
      );
    }
    try {
      return await callback();
    } finally {
      try {
        await handle.close();
      } catch (_) {}
      try {
        await fs.unlink(lockPath);
      } catch (_) {}
    }
  }
}

export function createSession({
  command,
  port,
  platform = process.platform,
  now = new Date(),
  sessionId = crypto.randomUUID(),
}) {
  const timestamp = toIso(now);
  const status = {
    schemaVersion: SESSION_SCHEMA_VERSION,
    sessionId,
    command,
    state: "idle",
    platform,
    port: normalizePort(port),
    target: null,
    theme: null,
    injection: null,
    error: null,
    createdAt: timestamp,
    updatedAt: timestamp,
  };
  validateSessionStatus(status);
  return status;
}

export function transitionSession(
  previous,
  state,
  patch = {},
  now = new Date(),
) {
  validateSessionStatus(previous);
  if (!SESSION_STATES.includes(state))
    throw new CodexSkinError(
      "E_STATE_VALUE",
      `Unknown session state: ${state}`,
    );
  const next = {
    ...previous,
    ...patch,
    schemaVersion: SESSION_SCHEMA_VERSION,
    sessionId: previous.sessionId,
    state,
    updatedAt: toIso(now),
  };
  if (state !== "error" && !Object.hasOwn(patch, "error")) next.error = null;
  validateSessionStatus(next);
  return next;
}

export function errorSession(previous, error, now = new Date()) {
  const safeError = {
    code: typeof error?.code === "string" ? error.code : "E_INTERNAL",
    message: error instanceof Error ? error.message : String(error),
  };
  const details = jsonSafe(error?.details);
  if (details !== undefined) safeError.details = details;
  return transitionSession(previous, "error", { error: safeError }, now);
}

export function validateSessionStatus(value) {
  if (!value || typeof value !== "object" || Array.isArray(value))
    return invalid("Session status must be an object.");
  assertExactKeys(
    value,
    [
      "schemaVersion",
      "sessionId",
      "command",
      "state",
      "platform",
      "port",
      "target",
      "theme",
      "injection",
      "error",
      "createdAt",
      "updatedAt",
    ],
    "session",
  );
  if (value.schemaVersion !== SESSION_SCHEMA_VERSION)
    return invalid("Unsupported session schemaVersion.");
  if (
    typeof value.sessionId !== "string" ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(
      value.sessionId,
    )
  )
    return invalid("Invalid sessionId.");
  if (!["discover", "apply", "remove", "status"].includes(value.command))
    return invalid("Invalid session command.");
  if (!SESSION_STATES.includes(value.state))
    return invalid("Invalid session state.");
  if (!["win32", "darwin", "linux"].includes(value.platform))
    return invalid("Invalid session platform.");
  const port = normalizePort(value.port);
  validateNullableTarget(value.target, port);
  validateNullableTheme(value.theme);
  validateNullableInjection(value.injection);
  validateNullableError(value.error);
  if (!isIso(value.createdAt) || !isIso(value.updatedAt))
    return invalid("Session timestamps must be ISO-8601 strings.");
  if (
    value.state === "applied" &&
    (!value.target || !value.theme || !value.injection)
  ) {
    return invalid(
      "Applied sessions require target, theme, and injection details.",
    );
  }
  if (value.state === "error" && !value.error)
    return invalid("Error sessions require error details.");
  return true;
}

function validateNullableTarget(target, expectedPort) {
  if (target === null) return;
  if (!target || typeof target !== "object") return invalid("Invalid target.");
  assertExactKeys(
    target,
    ["id", "type", "title", "url", "webSocketDebuggerUrl"],
    "target",
  );
  for (const key of ["id", "type", "title", "url", "webSocketDebuggerUrl"]) {
    if (typeof target[key] !== "string")
      return invalid(`Invalid target.${key}.`);
  }
  if (target.id.length === 0 || !["page", "webview"].includes(target.type))
    return invalid("Invalid target identity or type.");
  const targetUrl = assertLoopbackUrl(target.webSocketDebuggerUrl, ["ws:"]);
  if (normalizePort(targetUrl.port || 80) !== expectedPort)
    return invalid("Target WebSocket port does not match session port.");
}

function validateNullableTheme(theme) {
  if (theme === null) return;
  if (!theme || typeof theme !== "object") return invalid("Invalid theme.");
  assertExactKeys(theme, ["id", "name", "version", "sha256", "root"], "theme");
  for (const key of ["id", "name", "version", "sha256", "root"]) {
    if (typeof theme[key] !== "string") return invalid(`Invalid theme.${key}.`);
  }
  if (!/^[a-f0-9]{64}$/.test(theme.sha256))
    return invalid("Invalid theme.sha256.");
}

function validateNullableInjection(injection) {
  if (injection === null) return;
  if (!injection || typeof injection !== "object")
    return invalid("Invalid injection.");
  assertExactKeys(injection, ["scriptIdentifier", "appliedAt"], "injection");
  if (
    typeof injection.scriptIdentifier !== "string" ||
    injection.scriptIdentifier.length === 0
  )
    return invalid("Invalid injection.scriptIdentifier.");
  if (!isIso(injection.appliedAt))
    return invalid("Invalid injection.appliedAt.");
}

function validateNullableError(error) {
  if (error === null) return;
  if (!error || typeof error !== "object") return invalid("Invalid error.");
  assertExactKeys(error, ["code", "message", "details"], "error");
  if (typeof error.code !== "string" || typeof error.message !== "string")
    return invalid("Invalid error details.");
}

function invalid(message) {
  throw new CodexSkinError("E_STATE_SCHEMA", message);
}

function assertExactKeys(value, allowed, label) {
  const extras = Object.keys(value).filter((key) => !allowed.includes(key));
  if (extras.length > 0) invalid(`Unknown ${label} field: ${extras[0]}`);
}

function toIso(value) {
  const date = value instanceof Date ? value : new Date(value);
  if (Number.isNaN(date.valueOf()))
    throw new CodexSkinError("E_DATE", "Invalid session timestamp.");
  return date.toISOString();
}

function isIso(value) {
  return (
    typeof value === "string" &&
    !Number.isNaN(Date.parse(value)) &&
    new Date(value).toISOString() === value
  );
}

function jsonSafe(value) {
  if (value === undefined) return undefined;
  try {
    return JSON.parse(JSON.stringify(value));
  } catch {
    return undefined;
  }
}

async function clearDeadProcessLock(lockPath) {
  let value;
  try {
    value = JSON.parse(await fs.readFile(lockPath, "utf8"));
  } catch {
    return false;
  }
  if (
    !Number.isSafeInteger(value?.pid) ||
    value.pid < 1 ||
    processIsAlive(value.pid)
  )
    return false;
  try {
    await fs.unlink(lockPath);
    return true;
  } catch (error) {
    if (error?.code === "ENOENT") return true;
    return false;
  }
}

function processIsAlive(pid) {
  try {
    process.kill(pid, 0);
    return true;
  } catch (error) {
    return error?.code !== "ESRCH";
  }
}

function delay(milliseconds) {
  return new Promise((resolve) => setTimeout(resolve, milliseconds));
}
