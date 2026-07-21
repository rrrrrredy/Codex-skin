import path from "node:path";
import { pathToFileURL } from "node:url";

const TRUSTED_APP_HOST = "";
const TRUSTED_FILE_SEGMENT = "app.asar";

export function createTrustedDocumentPolicy(value, options = {}) {
  if (typeof value !== "string" || value.length === 0) return null;
  let parsed;
  try {
    parsed = new URL(value);
  } catch {
    return null;
  }
  if (parsed.username || parsed.password || parsed.port) return null;

  if (parsed.protocol === "app:") {
    if (!isCanonicalAppUrl(value)) return null;
    const hostname = parsed.hostname.toLowerCase();
    if (hostname !== TRUSTED_APP_HOST) return null;
    return Object.freeze({ protocol: "app:", hostname });
  }

  if (parsed.protocol !== "file:") return null;
  const trustedRoot = normalizeTrustedFileRoot(options.trustedFileRoot);
  if (!trustedRoot) return null;
  const hostname = parsed.hostname.toLowerCase();
  if (hostname !== trustedRoot.hostname) return null;
  const pathname = normalizePathname(parsed.pathname);
  if (!pathname) return null;
  if (
    !isPathWithin(pathname, trustedRoot.pathname, trustedRoot.caseInsensitive)
  ) {
    return null;
  }
  return Object.freeze({
    protocol: "file:",
    hostname,
    pathname,
    fileRoot: trustedRoot.pathname,
    caseInsensitive: trustedRoot.caseInsensitive,
  });
}

export function matchesTrustedDocumentUrl(value, policy) {
  if (!policy || typeof value !== "string") return false;
  let parsed;
  try {
    parsed = new URL(value);
  } catch {
    return false;
  }
  if (parsed.username || parsed.password || parsed.port) return false;
  if (
    parsed.protocol !== policy.protocol ||
    parsed.hostname.toLowerCase() !== policy.hostname
  ) {
    return false;
  }
  if (policy.protocol === "app:") return isCanonicalAppUrl(value);
  const pathname = normalizePathname(parsed.pathname);
  return (
    equalPath(pathname, policy.pathname, policy.caseInsensitive) &&
    isPathWithin(pathname, policy.fileRoot, policy.caseInsensitive)
  );
}

export function hasTrustedCodexTitle(value) {
  return /\b(?:Codex|ChatGPT)\b/i.test(typeof value === "string" ? value : "");
}

function normalizePathname(value) {
  try {
    const decoded = decodeURIComponent(value).replaceAll("\\", "/");
    if (/[\u0000-\u001f\u007f]/.test(decoded)) return "";
    if (
      decoded.split("/").some((segment) => segment === "." || segment === "..")
    ) {
      return "";
    }
    return decoded;
  } catch {
    return "";
  }
}

function isCanonicalAppUrl(value) {
  return /^app:\/\/\/(?!\/)/i.test(value);
}

function normalizeTrustedFileRoot(value) {
  if (typeof value !== "string" || value.length === 0) return null;
  let parsed;
  try {
    parsed = value.startsWith("file:")
      ? new URL(value)
      : pathToFileURL(path.resolve(value));
  } catch {
    return null;
  }
  if (
    parsed.protocol !== "file:" ||
    parsed.username ||
    parsed.password ||
    parsed.port
  ) {
    return null;
  }
  const pathname = normalizePathname(parsed.pathname).replace(/\/+$/, "");
  if (
    !pathname ||
    pathname.split("/").at(-1)?.toLowerCase() !== TRUSTED_FILE_SEGMENT
  ) {
    return null;
  }
  return {
    hostname: parsed.hostname.toLowerCase(),
    pathname,
    caseInsensitive: /^\/[a-z]:\//i.test(pathname),
  };
}

function isPathWithin(candidate, root, caseInsensitive) {
  if (!candidate || !root) return false;
  const actual = caseInsensitive ? candidate.toLowerCase() : candidate;
  const expected = caseInsensitive ? root.toLowerCase() : root;
  return actual === expected || actual.startsWith(`${expected}/`);
}

function equalPath(left, right, caseInsensitive) {
  if (typeof left !== "string" || typeof right !== "string") return false;
  return caseInsensitive
    ? left.toLowerCase() === right.toLowerCase()
    : left === right;
}
