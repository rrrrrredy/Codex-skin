import path from "node:path";
import { CodexSkinError } from "./errors.mjs";

export const LOOPBACK_HOST = "127.0.0.1";

export function normalizePort(value) {
  const port =
    typeof value === "string" && /^\d+$/.test(value) ? Number(value) : value;
  if (!Number.isSafeInteger(port) || port < 1 || port > 65_535) {
    throw new CodexSkinError(
      "E_PORT",
      "CDP port must be an integer from 1 to 65535.",
    );
  }
  return port;
}

export function assertLoopbackUrl(value, protocols = ["http:", "ws:"]) {
  let parsed;
  try {
    parsed = value instanceof URL ? value : new URL(value);
  } catch {
    throw new CodexSkinError("E_URL", "Invalid CDP URL.", {
      value: String(value),
    });
  }
  if (!protocols.includes(parsed.protocol)) {
    throw new CodexSkinError(
      "E_PROTOCOL",
      `Unsupported CDP protocol: ${parsed.protocol}`,
    );
  }
  if (parsed.hostname !== LOOPBACK_HOST) {
    throw new CodexSkinError(
      "E_NOT_LOOPBACK",
      `Refusing non-loopback CDP endpoint: ${parsed.hostname || "(empty)"}`,
    );
  }
  if (parsed.username || parsed.password) {
    throw new CodexSkinError(
      "E_CREDENTIALS",
      "CDP URLs must not contain credentials.",
    );
  }
  normalizePort(parsed.port || defaultPort(parsed.protocol));
  return parsed;
}

export function assertContainedPath(root, candidate, label = "file") {
  const relative = path.relative(root, candidate);
  if (
    relative === "" ||
    (!relative.startsWith(`..${path.sep}`) &&
      relative !== ".." &&
      !path.isAbsolute(relative))
  ) {
    return candidate;
  }
  throw new CodexSkinError(
    "E_PATH_ESCAPE",
    `Theme ${label} escapes its directory.`,
    {
      root,
      candidate,
    },
  );
}

function defaultPort(protocol) {
  if (protocol === "http:" || protocol === "ws:") return 80;
  if (protocol === "https:" || protocol === "wss:") return 443;
  return 0;
}
