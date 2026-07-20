import { CodexSkinError } from "./errors.mjs";

const FINGERPRINT_EXPRESSION = `(() => {
  const strongSelectors = [
    'main.main-surface',
    'aside.app-shell-left-panel',
    '.composer-surface-chrome'
  ];
  const matched = strongSelectors.filter((selector) => document.querySelector(selector));
  const titleOk = /\\b(?:Codex|ChatGPT)\\b/i.test(document.title || '');
  const compound = [
    '[role="main"]',
    'textarea, [contenteditable="true"]',
    'nav, aside'
  ].filter((selector) => document.querySelector(selector));
  return {
    ok: titleOk && (matched.length > 0 || compound.length === 3),
    matched: matched.concat(compound),
    title: document.title || '',
    url: location.href,
  };
})()`;

export async function inspectCodexSurface(client) {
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
    typeof value.ok !== "boolean" ||
    !Array.isArray(value.matched)
  ) {
    throw new CodexSkinError(
      "E_CODEX_FINGERPRINT",
      "Codex DOM fingerprint returned an invalid result.",
    );
  }
  return value;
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
    result = await inspectCodexSurface(client);
    if (result.ok) return result;
    if (Date.now() >= deadline) break;
    await delay(Math.min(intervalMs, Math.max(1, deadline - Date.now())));
  } while (Date.now() <= deadline);
  throw new CodexSkinError(
    "E_CODEX_FINGERPRINT",
    "The target does not expose a supported Codex DOM fingerprint.",
    {
      matched: result?.matched ?? [],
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
