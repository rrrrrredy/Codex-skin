import http from "node:http";
import { CodexSkinError } from "./errors.mjs";
import {
  LOOPBACK_HOST,
  assertLoopbackUrl,
  normalizePort,
} from "./security.mjs";

const MAX_DISCOVERY_BYTES = 1024 * 1024;

export async function discoverCodexTarget(options = {}) {
  const port = normalizePort(options.port);
  const timeoutMs = positiveTimeout(options.timeoutMs, 3_000);
  const targets = await fetchTargetList({
    port,
    timeoutMs,
    signal: options.signal,
  });
  const candidates = [];

  for (const raw of targets) {
    const target = normalizeTarget(raw, port);
    if (!target) continue;
    if (options.targetId && target.id !== options.targetId) continue;
    candidates.push(target);
  }

  if (candidates.length === 0) {
    throw new CodexSkinError(
      options.targetId ? "E_TARGET_ID" : "E_TARGET",
      options.targetId
        ? `CDP target ${options.targetId} was not found.`
        : "No safe page-like Codex CDP target was found.",
      { port, targetCount: targets.length },
    );
  }

  candidates.sort(
    (a, b) => rankTarget(b) - rankTarget(a) || a.id.localeCompare(b.id),
  );
  return candidates[0];
}

export async function listCodexTargets(options = {}) {
  const port = normalizePort(options.port);
  const targets = await fetchTargetList({
    port,
    timeoutMs: positiveTimeout(options.timeoutMs, 3_000),
    signal: options.signal,
  });
  return targets.map((target) => normalizeTarget(target, port)).filter(Boolean);
}

async function fetchTargetList({ port, timeoutMs, signal }) {
  const paths = ["/json/list", "/json"];
  let lastError;
  for (const pathname of paths) {
    try {
      const value = await getJson(
        new URL(`http://${LOOPBACK_HOST}:${port}${pathname}`),
        { timeoutMs, signal },
      );
      if (!Array.isArray(value)) {
        throw new CodexSkinError(
          "E_DISCOVERY_SHAPE",
          "CDP discovery response must be an array.",
        );
      }
      return value;
    } catch (error) {
      lastError = error;
      if (error?.code !== "E_HTTP_STATUS" || error?.details?.statusCode !== 404)
        break;
    }
  }
  if (lastError instanceof CodexSkinError) throw lastError;
  throw new CodexSkinError(
    "E_DISCOVERY",
    "Unable to query the local CDP endpoint.",
    undefined,
    {
      cause: lastError,
    },
  );
}

function getJson(url, { timeoutMs, signal }) {
  assertLoopbackUrl(url, ["http:"]);
  return new Promise((resolve, reject) => {
    let settled = false;
    const finish = (fn, value) => {
      if (settled) return;
      settled = true;
      signal?.removeEventListener("abort", onAbort);
      fn(value);
    };
    const request = http.get(
      url,
      {
        headers: { accept: "application/json", connection: "close" },
        timeout: timeoutMs,
      },
      (response) => {
        if (response.statusCode !== 200) {
          response.resume();
          finish(
            reject,
            new CodexSkinError(
              "E_HTTP_STATUS",
              `CDP discovery returned HTTP ${response.statusCode}.`,
              { statusCode: response.statusCode },
            ),
          );
          return;
        }
        const chunks = [];
        let size = 0;
        response.on("data", (chunk) => {
          size += chunk.length;
          if (size > MAX_DISCOVERY_BYTES) {
            response.destroy(
              new CodexSkinError(
                "E_DISCOVERY_SIZE",
                "CDP discovery response is too large.",
              ),
            );
            return;
          }
          chunks.push(chunk);
        });
        response.on("end", () => {
          try {
            finish(resolve, JSON.parse(Buffer.concat(chunks).toString("utf8")));
          } catch (error) {
            finish(
              reject,
              new CodexSkinError(
                "E_DISCOVERY_JSON",
                "CDP discovery returned invalid JSON.",
                undefined,
                { cause: error },
              ),
            );
          }
        });
        response.on("error", (error) => finish(reject, error));
      },
    );
    const onAbort = () =>
      request.destroy(
        new CodexSkinError("E_ABORTED", "CDP discovery was aborted."),
      );
    signal?.addEventListener("abort", onAbort, { once: true });
    request.on("timeout", () =>
      request.destroy(
        new CodexSkinError("E_TIMEOUT", "CDP discovery timed out."),
      ),
    );
    request.on("error", (error) =>
      finish(
        reject,
        error instanceof CodexSkinError
          ? error
          : new CodexSkinError(
              "E_DISCOVERY",
              "Unable to query the local CDP endpoint.",
              undefined,
              { cause: error },
            ),
      ),
    );
    if (signal?.aborted) onAbort();
  });
}

function normalizeTarget(raw, expectedPort) {
  if (!raw || typeof raw !== "object") return null;
  if (!["page", "webview"].includes(raw.type)) return null;
  if (typeof raw.id !== "string" || raw.id.length === 0) return null;
  if (typeof raw.webSocketDebuggerUrl !== "string") return null;
  if (
    typeof raw.url === "string" &&
    /^(devtools|chrome-extension):/i.test(raw.url)
  )
    return null;
  if (
    !/\b(codex|chatgpt)\b/i.test(typeof raw.title === "string" ? raw.title : "")
  )
    return null;
  if (!hasSafeCodexDocumentUrl(raw.url)) return null;

  const webSocketUrl = assertLoopbackUrl(raw.webSocketDebuggerUrl, ["ws:"]);
  if (normalizePort(webSocketUrl.port || 80) !== expectedPort) {
    throw new CodexSkinError(
      "E_PORT_MISMATCH",
      "CDP target WebSocket uses an unexpected port.",
      {
        expectedPort,
        actualPort: Number(webSocketUrl.port || 80),
      },
    );
  }
  return Object.freeze({
    id: raw.id,
    type: raw.type,
    title: typeof raw.title === "string" ? raw.title : "",
    url: typeof raw.url === "string" ? raw.url : "",
    webSocketDebuggerUrl: webSocketUrl.href,
  });
}

function hasSafeCodexDocumentUrl(value) {
  if (typeof value !== "string") return false;
  let parsed;
  try {
    parsed = new URL(value);
  } catch {
    return false;
  }
  if (parsed.protocol === "app:") return true;
  if (parsed.protocol !== "file:") return false;
  return /(app\.asar|webview|codex|chatgpt)/i.test(
    `${parsed.hostname}${parsed.pathname}`,
  );
}

function rankTarget(target) {
  let score = target.type === "page" ? 20 : 10;
  if (/codex/i.test(target.title)) score += 100;
  if (/codex/i.test(target.url)) score += 60;
  if (/index|app|electron/i.test(target.url)) score += 5;
  return score;
}

function positiveTimeout(value, fallback) {
  if (value === undefined) return fallback;
  if (!Number.isSafeInteger(value) || value <= 0 || value > 2_147_483_647) {
    throw new CodexSkinError(
      "E_TIMEOUT_VALUE",
      "Timeout must be a positive 32-bit integer.",
    );
  }
  return value;
}
