import { CodexSkinError } from "./errors.mjs";
import {
  createTrustedDocumentPolicy,
  hasTrustedCodexTitle,
  matchesTrustedDocumentUrl,
} from "./document-policy.mjs";

const FINGERPRINT_EXPRESSION = `(() => {
  const body = document.body;
  const hasVisibleGeometry = (node) => {
    let rect;
    try { rect = node.getBoundingClientRect(); } catch (_) { return false; }
    const width = Number(rect?.width);
    const height = Number(rect?.height);
    const left = Number(rect?.left);
    const right = Number(rect?.right);
    const top = Number(rect?.top);
    const bottom = Number(rect?.bottom);
    if (![width, height, left, right, top, bottom].every(Number.isFinite)) return false;
    if (width <= 0 || height <= 0) return false;
    const viewportWidth = Math.max(
      Number(document.documentElement?.clientWidth) || 0,
      Number(globalThis.innerWidth) || 0
    );
    const viewportHeight = Math.max(
      Number(document.documentElement?.clientHeight) || 0,
      Number(globalThis.innerHeight) || 0
    );
    if (viewportWidth <= 0 || viewportHeight <= 0) return false;
    return right > 0 && bottom > 0 && left < viewportWidth && top < viewportHeight;
  };
  const isRenderedSurfaceNode = (node) => {
    if (!node || node.nodeType !== 1) return false;
    for (let current = node; current; current = current.parentElement) {
      if (
        current.hidden ||
        String(current.getAttribute?.('aria-hidden') || '').trim().toLowerCase() === 'true'
      ) return false;
      let style;
      try { style = getComputedStyle(current); } catch (_) { return false; }
      if (!style) return false;
      const display = String(style.display || '').trim().toLowerCase();
      const visibility = String(style.visibility || '').trim().toLowerCase();
      const contentVisibility = String(
        style.contentVisibility || style.getPropertyValue?.('content-visibility') || ''
      ).trim().toLowerCase();
      const opacity = Number.parseFloat(style.opacity);
      if (
        display === 'none' ||
        visibility === 'hidden' ||
        visibility === 'collapse' ||
        contentVisibility === 'hidden' ||
        (Number.isFinite(opacity) && opacity <= 0)
      ) return false;
    }
    return hasVisibleGeometry(node);
  };
  const candidates = body
    ? Array.from(body.children).filter((node) =>
        !node.hasAttribute('data-codex-skin-owned') &&
        node.matches?.('#root, #app, [data-reactroot]') &&
        isRenderedSurfaceNode(node))
    : [];
  const root = candidates.length === 1 ? candidates[0] : null;
  const hasRenderedMatch = (selector) => {
    if (!root) return false;
    if (root.matches?.(selector) && isRenderedSurfaceNode(root)) return true;
    return Array.from(root.querySelectorAll?.(selector) || []).some(isRenderedSurfaceNode);
  };
  const strongSelectors = [
    'main.main-surface',
    'aside.app-shell-left-panel',
    '.composer-surface-chrome'
  ];
  const matched = strongSelectors.filter(hasRenderedMatch);
  return {
    domOk: candidates.length === 1 && matched.length > 0,
    matched,
    rootCount: candidates.length,
    title: document.title || '',
    url: location.href,
  };
})()`;

export async function inspectCodexSurface(client, options = {}) {
  const policy = createTrustedDocumentPolicy(options.targetUrl, {
    trustedFileRoot: options.trustedFileRoot,
  });
  if (!policy) {
    throw new CodexSkinError(
      "E_CODEX_DOCUMENT",
      "A trusted Codex target URL is required for surface verification.",
    );
  }
  const evaluation = await client.call("Runtime.evaluate", {
    expression: FINGERPRINT_EXPRESSION,
    returnByValue: true,
    awaitPromise: true,
  });
  if (evaluation?.exceptionDetails) {
    throw new CodexSkinError(
      "E_CODEX_FINGERPRINT",
      evaluation.exceptionDetails.exception?.description ||
        evaluation.exceptionDetails.text ||
        "Unable to inspect Codex DOM.",
    );
  }
  const value = evaluation?.result?.value;
  if (
    !value ||
    typeof value.domOk !== "boolean" ||
    !Array.isArray(value.matched)
  ) {
    throw new CodexSkinError(
      "E_CODEX_FINGERPRINT",
      "Codex DOM fingerprint returned an invalid result.",
    );
  }
  return {
    ...value,
    ok:
      value.domOk &&
      hasTrustedCodexTitle(value.title) &&
      matchesTrustedDocumentUrl(value.url, policy),
  };
}

export async function waitForCodexSurface(client, options = {}) {
  const timeoutMs = normalizeTimeout(options.timeoutMs ?? 5_000);
  const intervalMs = Math.min(
    normalizeTimeout(options.intervalMs ?? 100),
    timeoutMs,
  );
  const deadline = Date.now() + timeoutMs;
  let result;
  do {
    result = await inspectCodexSurface(client, options);
    if (result.ok) return result;
    if (Date.now() >= deadline) break;
    await delay(Math.min(intervalMs, Math.max(1, deadline - Date.now())));
  } while (Date.now() <= deadline);
  throw new CodexSkinError(
    "E_CODEX_FINGERPRINT",
    "The target does not expose a supported Codex DOM fingerprint.",
    {
      matched: result?.matched ?? [],
      rootCount: result?.rootCount ?? null,
      title: result?.title ?? "",
      url: result?.url ?? "",
    },
  );
}

export async function inspectThemeRuntime(client, runtimeKey) {
  const evaluation = await client.call("Runtime.evaluate", {
    expression: `(() => {
      const runtime = globalThis[${JSON.stringify(runtimeKey)}];
      return runtime && typeof runtime.dispose === 'function'
        ? { active: true, descriptor: runtime.descriptor || null }
        : { active: false, descriptor: null };
    })()`,
    returnByValue: true,
    awaitPromise: true,
  });
  if (evaluation?.exceptionDetails) {
    throw new CodexSkinError(
      "E_RUNTIME_STATUS",
      evaluation.exceptionDetails.text || "Unable to inspect theme runtime.",
    );
  }
  const value = evaluation?.result?.value;
  if (!value || typeof value.active !== "boolean") {
    throw new CodexSkinError(
      "E_RUNTIME_STATUS",
      "Theme runtime status returned an invalid result.",
    );
  }
  return value;
}

function normalizeTimeout(value) {
  if (!Number.isSafeInteger(value) || value < 1 || value > 2_147_483_647) {
    throw new CodexSkinError(
      "E_TIMEOUT_VALUE",
      "Timeout must be an integer from 1 to 2147483647 milliseconds.",
    );
  }
  return value;
}

function delay(milliseconds) {
  return new Promise((resolve) => setTimeout(resolve, milliseconds));
}
