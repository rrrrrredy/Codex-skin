#!/usr/bin/env node
import path from "node:path";
import { fileURLToPath } from "node:url";
import { CdpClient } from "./cdp-client.mjs";
import { discoverCodexTarget } from "./discovery.mjs";
import { CodexSkinError, asCodexSkinError } from "./errors.mjs";
import { RUNTIME_KEY, applyTheme, removeTheme } from "./injection.mjs";
import {
  SessionStore,
  createSession,
  errorSession,
  transitionSession,
} from "./session.mjs";
import { ThemeLoader } from "./theme-loader.mjs";
import { inspectThemeRuntime, waitForCodexSurface } from "./surface.mjs";

const CORE_DIRECTORY = path.dirname(fileURLToPath(import.meta.url));
export const DEFAULT_THEME_DIRECTORY = path.resolve(
  CORE_DIRECTORY,
  "..",
  "themes",
  "qq-2006",
);
const PUBLIC_ACTIONS = Object.freeze(["apply", "remove", "status", "discover"]);
const PUBLIC_STATES = Object.freeze([
  "idle",
  "discovering",
  "connected",
  "applied",
  "removed",
  "error",
]);
const PUBLIC_THEME_ID_PATTERN = /^[a-z0-9](?:[a-z0-9._-]{0,62}[a-z0-9])?$/;
const PUBLIC_THEME_VERSION_PATTERN = /^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$/;
const PUBLIC_SHA256_PATTERN = /^[a-f0-9]{64}$/;
const PUBLIC_ERROR_CODE_PATTERN = /^E_[A-Z][A-Z0-9_]{0,61}$/;

export async function executeCommand(options, dependencies = {}) {
  const deps = {
    discover: dependencies.discover ?? discoverCodexTarget,
    connect:
      dependencies.connect ?? ((url, config) => CdpClient.connect(url, config)),
    loadTheme:
      dependencies.loadTheme ??
      ((directory) => new ThemeLoader().load(directory)),
    verifySurface:
      dependencies.verifySurface ??
      ((client, config) => waitForCodexSurface(client, config)),
    inspectRuntime:
      dependencies.inspectRuntime ??
      ((client) => inspectThemeRuntime(client, RUNTIME_KEY)),
    now: dependencies.now ?? (() => new Date()),
    platform: dependencies.platform ?? process.platform,
  };
  const store = dependencies.store ?? new SessionStore(options.state);
  if (!dependencies.lockHeld && typeof store.withLock === "function") {
    try {
      return await store.withLock(
        () =>
          executeCommand(options, { ...dependencies, store, lockHeld: true }),
        { timeoutMs: Math.min(options.timeoutMs ?? 5_000, 30_000) },
      );
    } catch (error) {
      const normalized = asCodexSkinError(error, "E_STATE_LOCKED");
      const base = createSession({
        command: options.command,
        port: options.port,
        platform: dependencies.platform ?? process.platform,
      });
      return {
        ok: false,
        status: errorSession(base, normalized),
        error: normalized,
      };
    }
  }
  let previous = null;
  let status;
  let client;
  let sessionStarted = false;
  let stateLoaded = false;

  try {
    previous = await store.load();
    stateLoaded = true;
    if (previous?.injection && previous.port !== options.port) {
      throw new CodexSkinError(
        "E_STATE_PORT",
        "Saved injection belongs to a different CDP port; remove it before reusing this state file.",
      );
    }
    if (previous?.injection && previous.platform !== deps.platform) {
      throw new CodexSkinError(
        "E_STATE_PLATFORM",
        "Saved injection belongs to a different operating system.",
      );
    }
    const reusable =
      previous && previous.port === options.port ? previous : null;
    if (
      reusable?.injection &&
      options.targetId &&
      options.targetId !== reusable.target?.id
    ) {
      throw new CodexSkinError(
        "E_ACTIVE_TARGET",
        "Remove the active skin before applying it to a different target.",
      );
    }
    status = reusable
      ? transitionSession(
          reusable,
          "discovering",
          { command: options.command, port: options.port },
          deps.now(),
        )
      : transitionSession(
          createSession({
            command: options.command,
            port: options.port,
            platform: deps.platform,
            now: deps.now(),
          }),
          "discovering",
          {},
          deps.now(),
        );
    await store.save(status);
    sessionStarted = true;

    const rememberedTargetId = reusable?.injection?.scriptIdentifier
      ? reusable.target?.id
      : undefined;
    const target = await deps.discover({
      port: options.port,
      timeoutMs: options.timeoutMs,
      targetId: options.targetId ?? rememberedTargetId,
      trustedFileRoot: options.trustedFileRoot,
      cleanupOnly:
        options.command === "remove" &&
        Boolean(options.targetId ?? rememberedTargetId),
    });
    status = transitionSession(status, "connected", { target }, deps.now());
    await store.save(status);

    client = await deps.connect(target.webSocketDebuggerUrl, {
      timeoutMs: options.timeoutMs,
      commandTimeoutMs: options.timeoutMs,
    });
    if (options.command !== "remove") {
      await deps.verifySurface(client, {
        timeoutMs: options.timeoutMs,
        targetUrl: target.url,
        trustedFileRoot: options.trustedFileRoot,
      });
    }
    if (options.command === "discover") return { ok: true, status };
    if (options.command === "status") {
      const runtime = await deps.inspectRuntime(client);
      let rememberedState = "connected";
      if (runtime.active) {
        const expected = reusable?.theme;
        const actual = runtime.descriptor;
        if (!expected || !reusable?.injection) {
          throw new CodexSkinError(
            "E_UNMANAGED_RUNTIME",
            "A live theme runtime exists without matching saved state.",
          );
        }
        if (
          !actual ||
          actual.id !== expected.id ||
          actual.version !== expected.version ||
          actual.sha256 !== expected.sha256
        ) {
          throw new CodexSkinError(
            "E_RUNTIME_DRIFT",
            "Live theme metadata does not match the saved session.",
            { expected, actual },
          );
        }
        rememberedState = "applied";
      } else if (reusable?.state === "removed") {
        rememberedState = "removed";
      }
      status = transitionSession(
        status,
        rememberedState,
        { target },
        deps.now(),
      );
      await store.save(status);
      return { ok: true, status };
    }
    if (options.command === "apply") {
      const theme = await deps.loadTheme(
        options.theme ?? DEFAULT_THEME_DIRECTORY,
      );
      if (!theme.manifest.compatibility.platforms.includes(deps.platform)) {
        throw new CodexSkinError(
          "E_THEME_PLATFORM",
          `Theme does not support ${deps.platform}.`,
        );
      }
      if (
        reusable?.injection?.scriptIdentifier &&
        reusable?.target?.id === target.id
      ) {
        await removeTheme(client, {
          scriptIdentifier: reusable.injection.scriptIdentifier,
        });
        status = transitionSession(
          status,
          "connected",
          { injection: null },
          deps.now(),
        );
        await store.save(status);
      }
      const applied = await applyTheme(client, theme, {
        targetUrl: target.url,
        trustedFileRoot: options.trustedFileRoot,
      });
      const appliedAt = deps.now().toISOString();
      status = transitionSession(
        status,
        "applied",
        {
          target,
          theme: {
            id: theme.manifest.id,
            name: theme.manifest.name,
            version: theme.manifest.version,
            sha256: theme.sha256,
            root: theme.root,
          },
          injection: {
            scriptIdentifier: applied.scriptIdentifier,
            appliedAt,
          },
        },
        deps.now(),
      );
      try {
        await store.save(status);
      } catch (error) {
        try {
          await removeTheme(client, {
            scriptIdentifier: applied.scriptIdentifier,
          });
          status = transitionSession(
            status,
            "connected",
            { injection: null },
            deps.now(),
          );
        } catch (_) {
          // Do not expose the script identifier; the public result reports only
          // that an injection may remain so the platform can fail closed.
        }
        throw error;
      }
      return { ok: true, status };
    }

    if (options.command === "remove") {
      const scriptIdentifier =
        options.scriptIdentifier ?? reusable?.injection?.scriptIdentifier;
      if (!scriptIdentifier) {
        throw new CodexSkinError(
          "E_STATE_REQUIRED",
          "Removal requires the saved session state (or --script-id) so the reload hook can be removed.",
        );
      }
      await removeTheme(client, { scriptIdentifier });
      status = transitionSession(
        status,
        "removed",
        {
          target,
          injection: null,
        },
        deps.now(),
      );
      await store.save(status);
      return { ok: true, status };
    }

    throw new CodexSkinError(
      "E_COMMAND",
      `Unknown command: ${options.command}`,
    );
  } catch (error) {
    const normalized = asCodexSkinError(error);
    if (!status) {
      status = previous
        ? transitionSession(
            previous,
            previous.state,
            { command: options.command },
            deps.now(),
          )
        : createSession({
            command: options.command,
            port: options.port,
            platform: deps.platform,
            now: deps.now(),
          });
    }
    if (
      normalized.code === "E_THEME_APPLY_ROLLBACK" &&
      typeof normalized.details?.scriptIdentifier === "string" &&
      !status.injection
    ) {
      status = transitionSession(
        status,
        status.state,
        {
          injection: {
            scriptIdentifier: normalized.details.scriptIdentifier,
            appliedAt: deps.now().toISOString(),
          },
        },
        deps.now(),
      );
    }
    status = errorSession(status, normalized, deps.now());
    if (stateLoaded && (!previous || sessionStarted)) {
      try {
        await store.save(status);
      } catch (_) {}
    }
    return { ok: false, status, error: normalized };
  } finally {
    if (client) {
      try {
        await client.close();
      } catch (_) {}
    }
  }
}

export function parseArgs(argv) {
  if (!Array.isArray(argv)) throw new TypeError("argv must be an array.");
  const command = argv[0];
  if (
    !command ||
    command === "--help" ||
    command === "-h" ||
    command === "help"
  )
    return { help: true };
  if (!["discover", "apply", "remove", "status"].includes(command)) {
    throw new CodexSkinError("E_COMMAND", `Unknown command: ${command}`);
  }
  const options = { command, json: true, pretty: false, timeoutMs: 5_000 };
  const valueOptions = new Map([
    ["--port", "port"],
    ["-p", "port"],
    ["--theme", "theme"],
    ["-t", "theme"],
    ["--state", "state"],
    ["-s", "state"],
    ["--target-id", "targetId"],
    ["--script-id", "scriptIdentifier"],
    ["--timeout", "timeoutMs"],
    ["--trusted-file-root", "trustedFileRoot"],
  ]);
  for (let index = 1; index < argv.length; index += 1) {
    const token = argv[index];
    if (token === "--json") {
      options.json = true;
      continue;
    }
    if (token === "--pretty") {
      options.pretty = true;
      continue;
    }
    if (token === "--help" || token === "-h") return { help: true };
    const equals = token.indexOf("=");
    const flag = equals > 0 ? token.slice(0, equals) : token;
    const key = valueOptions.get(flag);
    if (!key)
      throw new CodexSkinError("E_ARGUMENT", `Unknown option: ${token}`);
    const value = equals > 0 ? token.slice(equals + 1) : argv[++index];
    if (value === undefined || value === "")
      throw new CodexSkinError("E_ARGUMENT", `Missing value for ${flag}.`);
    options[key] = value;
  }
  if (options.port === undefined)
    throw new CodexSkinError("E_PORT", `--port is required for ${command}.`);
  if (!/^\d+$/.test(String(options.port)))
    throw new CodexSkinError("E_PORT", "--port must be an integer.");
  options.port = Number(options.port);
  if (
    !Number.isSafeInteger(options.port) ||
    options.port < 1 ||
    options.port > 65_535
  ) {
    throw new CodexSkinError("E_PORT", "--port must be from 1 to 65535.");
  }
  if (
    !/^\d+$/.test(String(options.timeoutMs)) ||
    Number(options.timeoutMs) < 1 ||
    Number(options.timeoutMs) > 2_147_483_647
  ) {
    throw new CodexSkinError(
      "E_TIMEOUT_VALUE",
      "--timeout must be an integer from 1 to 2147483647 milliseconds.",
    );
  }
  options.timeoutMs = Number(options.timeoutMs);
  if (command === "apply" && !options.state) {
    throw new CodexSkinError(
      "E_STATE_REQUIRED",
      "--state is required for apply so the injection can be removed safely.",
    );
  }
  if (command === "remove" && !options.state && !options.scriptIdentifier) {
    throw new CodexSkinError(
      "E_STATE_REQUIRED",
      "--state (or --script-id) is required for remove.",
    );
  }
  return options;
}

export function createPublicSummary(result) {
  const status = result?.status;
  const action = allowPublicEnum(status?.command, PUBLIC_ACTIONS);
  const state = allowPublicEnum(status?.state, PUBLIC_STATES);
  const theme = isPlainRecord(status?.theme) ? status.theme : null;
  const error = isPlainRecord(status?.error) ? status.error : null;
  return {
    schema_version: 1,
    ok: result?.ok === true,
    action,
    state,
    port:
      Number.isSafeInteger(status?.port) &&
      status.port >= 1 &&
      status.port <= 65_535
        ? status.port
        : null,
    applied: state === "applied",
    removed: state === "removed",
    injection_present:
      status?.injection !== null && status?.injection !== undefined,
    theme:
      theme === null
        ? null
        : {
            id: allowPublicString(theme.id, 64, PUBLIC_THEME_ID_PATTERN),
            version: allowPublicString(
              theme.version,
              64,
              PUBLIC_THEME_VERSION_PATTERN,
            ),
            sha256: allowPublicString(theme.sha256, 64, PUBLIC_SHA256_PATTERN),
          },
    error:
      error === null
        ? null
        : {
            code:
              allowPublicString(error.code, 64, PUBLIC_ERROR_CODE_PATTERN) ??
              "E_INTERNAL",
          },
  };
}

function allowPublicEnum(value, allowed) {
  return typeof value === "string" && allowed.includes(value) ? value : null;
}

function allowPublicString(value, maxLength, pattern) {
  return typeof value === "string" &&
    value.length <= maxLength &&
    pattern.test(value)
    ? value
    : null;
}

function isPlainRecord(value) {
  if (value === null || typeof value !== "object" || Array.isArray(value)) {
    return false;
  }
  const prototype = Object.getPrototypeOf(value);
  return prototype === Object.prototype || prototype === null;
}

export async function main(
  argv = process.argv.slice(2),
  io = {},
  dependencies = {},
) {
  const stdout = io.stdout ?? process.stdout;
  const stderr = io.stderr ?? process.stderr;
  let options;
  try {
    options = parseArgs(argv);
    if (options.help) {
      stdout.write(`${usage()}\n`);
      return 0;
    }
  } catch (error) {
    stderr.write(`${error.message}\n\n${usage()}\n`);
    return 2;
  }
  const result = await executeCommand(options, dependencies);
  stdout.write(
    `${JSON.stringify(createPublicSummary(result), null, options.pretty ? 2 : 0)}\n`,
  );
  return result.ok ? 0 : 1;
}

export function usage() {
  return [
    "Codex Skin CDP client (Node.js 20+, no dependencies)",
    "",
    "Usage:",
    "  node core/cli.mjs discover --port <port> [--state <file>] [--json]",
    "  node core/cli.mjs apply    --port <port> --state <file> [--theme <dir>] [--json]",
    "  node core/cli.mjs remove   --port <port> --state <file> [--json]",
    "  node core/cli.mjs status   --port <port> [--state <file>] [--json]",
    "  Platform launchers may add --trusted-file-root <app.asar> for file:// targets.",
    "",
    "Safety: only ws://127.0.0.1:<port> targets are accepted.",
  ].join("\n");
}

const invokedPath = process.argv[1] ? path.resolve(process.argv[1]) : "";
if (invokedPath === fileURLToPath(import.meta.url)) {
  process.exitCode = await main();
}
