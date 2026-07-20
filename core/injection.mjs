import { CodexSkinError } from "./errors.mjs";

export const RUNTIME_KEY = "__CODEX_SKIN_RUNTIME_V1__";

export function buildThemeBootstrap(theme) {
  assertThemeShape(theme);
  const descriptor = {
    id: theme.manifest.id,
    name: theme.manifest.name,
    version: theme.manifest.version,
    sha256: theme.sha256,
  };
  const assets = Object.freeze({ ...(theme.assets ?? {}) });
  return `(() => {
    'use strict';
    if (typeof window !== 'undefined' && window.top !== window) {
      return { ok: true, skipped: 'subframe' };
    }
    const KEY = ${JSON.stringify(RUNTIME_KEY)};
    const descriptor = ${safeJson(descriptor)};
    const assets = Object.freeze(${safeJson(assets)});
    const cssText = ${JSON.stringify(theme.css)};
    const renderTheme = (${theme.renderer}\n);
    const previous = globalThis[KEY];
    if (previous && typeof previous.dispose === 'function') {
      try { previous.dispose(); } catch (_) {}
    }

    const state = {
      descriptor,
      disposed: false,
      owned: new Set(),
      nativeRoots: new Set(),
      nativeSurfaces: new Set(),
      observer: null,
      controller: null,
      refreshTimer: null,
    };

    const own = (node) => {
      if (!node || typeof node.setAttribute !== 'function') return node;
      node.setAttribute('data-codex-skin-owned', descriptor.id);
      state.owned.add(node);
      return node;
    };

    const clearNativeRoots = () => {
      for (const node of state.nativeRoots) {
        try { node.removeAttribute('data-codex-skin-native-root'); } catch (_) {}
      }
      state.nativeRoots.clear();
      for (const node of state.nativeSurfaces) {
        try { node.removeAttribute('data-codex-skin-native-surface'); } catch (_) {}
      }
      state.nativeSurfaces.clear();
    };

    const findNativeRoot = () => {
      const body = document.body;
      if (!body) return null;
      const current = state.nativeRoots.values().next().value;
      if (current?.isConnected && current.parentElement === body) return current;
      const preferred = body.querySelector(':scope > #root, :scope > #app, :scope > [data-reactroot]');
      if (preferred && !preferred.hasAttribute('data-codex-skin-owned')) return preferred;
      const candidates = Array.from(body.children).filter((node) => {
        if (node.hasAttribute('data-codex-skin-owned')) return false;
        return !['SCRIPT', 'STYLE', 'LINK'].includes(node.tagName);
      });
      return candidates.sort((a, b) => {
        const ar = a.getBoundingClientRect();
        const br = b.getBoundingClientRect();
        return (br.width * br.height) - (ar.width * ar.height);
      })[0] || null;
    };

    const markNativeRoot = () => {
      const root = findNativeRoot();
      if (!root) return null;
      if (!state.nativeRoots.has(root)) {
        clearNativeRoots();
        root.setAttribute('data-codex-skin-native-root', 'true');
        state.nativeRoots.add(root);
      }
      for (const node of Array.from(document.body?.children || [])) {
        if (node.hasAttribute('data-codex-skin-owned')) continue;
        node.setAttribute('data-codex-skin-native-surface', 'true');
        state.nativeSurfaces.add(node);
      }
      return root;
    };

    const api = Object.freeze({
      descriptor,
      assets,
      own,
      markNativeRoot,
      getNativeRoot: findNativeRoot,
      isDisposed: () => state.disposed,
      create(tagName, className, text) {
        const node = own(document.createElement(tagName));
        if (className) node.className = className;
        if (text !== undefined) node.textContent = text;
        return node;
      },
    });

    const mount = () => {
      if (state.disposed || !document.documentElement || !document.body) return;
      document.documentElement.setAttribute('data-codex-skin', descriptor.id);
      let style = document.querySelector('style[data-codex-skin-style="' + descriptor.id + '"]');
      if (!style) {
        style = own(document.createElement('style'));
        style.setAttribute('data-codex-skin-style', descriptor.id);
        style.textContent = cssText;
        (document.head || document.documentElement).appendChild(style);
      }
      markNativeRoot();
      if (!state.controller) {
        const result = renderTheme(api);
        state.controller = typeof result === 'function' ? { dispose: result } : (result || {});
      }
      if (typeof state.controller.refresh === 'function') state.controller.refresh();
    };

    const queueRefresh = () => {
      if (state.disposed || state.refreshTimer !== null) return;
      state.refreshTimer = setTimeout(() => {
        state.refreshTimer = null;
        try { mount(); } catch (error) {
          dispose();
          setTimeout(() => { throw error; }, 0);
        }
      }, 80);
    };

    const dispose = () => {
      if (state.disposed) return;
      state.disposed = true;
      state.observer?.disconnect();
      if (state.refreshTimer !== null) clearTimeout(state.refreshTimer);
      state.refreshTimer = null;
      try { state.controller?.dispose?.(); } catch (_) {}
      clearNativeRoots();
      for (const node of Array.from(state.owned).reverse()) {
        try { node.remove(); } catch (_) {}
      }
      state.owned.clear();
      if (document.documentElement?.getAttribute('data-codex-skin') === descriptor.id) {
        document.documentElement.removeAttribute('data-codex-skin');
      }
      if (globalThis[KEY]?.dispose === dispose) delete globalThis[KEY];
    };

    globalThis[KEY] = Object.freeze({ descriptor, dispose, refresh: queueRefresh });
    const start = () => {
      if (state.disposed) return;
      try {
        mount();
        state.observer = new MutationObserver(queueRefresh);
        state.observer.observe(document, { childList: true, subtree: true });
      } catch (error) {
        dispose();
        throw error;
      }
    };
    if (document.readyState === 'loading') {
      document.addEventListener('DOMContentLoaded', start, { once: true });
    } else {
      start();
    }
    return { ok: true, theme: descriptor };
  })()`;
}

export async function applyTheme(client, theme) {
  const source = buildThemeBootstrap(theme);
  await client.call("Page.enable");
  const registration = await client.call(
    "Page.addScriptToEvaluateOnNewDocument",
    { source },
  );
  if (
    typeof registration.identifier !== "string" ||
    registration.identifier.length === 0
  ) {
    throw new CodexSkinError(
      "E_CDP_SCRIPT_ID",
      "CDP did not return a script identifier.",
    );
  }
  try {
    const evaluation = await client.call("Runtime.evaluate", {
      expression: source,
      awaitPromise: true,
      returnByValue: true,
      userGesture: false,
    });
    assertEvaluation(evaluation);
    if (evaluation.result?.value?.ok !== true) {
      throw new CodexSkinError(
        "E_THEME_RESULT",
        "Theme bootstrap did not confirm a successful application.",
      );
    }
    return {
      scriptIdentifier: registration.identifier,
      runtime: evaluation.result?.value ?? null,
    };
  } catch (error) {
    try {
      await removeTheme(client, { scriptIdentifier: registration.identifier });
    } catch (cleanupError) {
      throw new CodexSkinError(
        "E_THEME_APPLY_ROLLBACK",
        "Theme application failed and automatic rollback was incomplete.",
        {
          scriptIdentifier: registration.identifier,
          applyError: summarizeError(error),
          cleanupError: summarizeError(cleanupError),
        },
        { cause: error },
      );
    }
    throw error;
  }
}

export async function removeTheme(client, options = {}) {
  let registrationRemoved = false;
  let registrationError = null;
  if (options.scriptIdentifier) {
    try {
      await client.call("Page.enable");
      await client.call("Page.removeScriptToEvaluateOnNewDocument", {
        identifier: options.scriptIdentifier,
      });
      registrationRemoved = true;
    } catch (error) {
      registrationError = error;
    }
  }
  const expression = `(() => {
    const runtime = globalThis[${JSON.stringify(RUNTIME_KEY)}];
    if (!runtime || typeof runtime.dispose !== 'function') return { removed: false };
    const theme = runtime.descriptor || null;
    runtime.dispose();
    return { removed: true, theme };
  })()`;
  let evaluation;
  let runtimeError = null;
  try {
    evaluation = await client.call("Runtime.evaluate", {
      expression,
      awaitPromise: true,
      returnByValue: true,
    });
    assertEvaluation(evaluation);
    if (typeof evaluation.result?.value?.removed !== "boolean") {
      throw new CodexSkinError(
        "E_THEME_RESULT",
        "Theme cleanup did not return a valid result.",
      );
    }
  } catch (error) {
    runtimeError = error;
  }
  if (registrationError || runtimeError) {
    throw new CodexSkinError(
      "E_THEME_REMOVE_PARTIAL",
      "Theme removal could not complete every cleanup step.",
      {
        registrationRemoved,
        runtimeDisposed: !runtimeError,
        registrationError: summarizeError(registrationError),
        runtimeError: summarizeError(runtimeError),
      },
      { cause: registrationError || runtimeError },
    );
  }
  return {
    registrationRemoved,
    runtime: evaluation.result?.value ?? { removed: false },
  };
}

function summarizeError(error) {
  if (!error) return null;
  return {
    code: error.code || "E_INTERNAL",
    message: error.message || String(error),
  };
}

function assertEvaluation(evaluation) {
  if (evaluation?.exceptionDetails) {
    const description =
      evaluation.exceptionDetails.exception?.description ||
      evaluation.exceptionDetails.text ||
      "Theme evaluation failed.";
    throw new CodexSkinError("E_THEME_EVALUATE", description, {
      lineNumber: evaluation.exceptionDetails.lineNumber,
      columnNumber: evaluation.exceptionDetails.columnNumber,
    });
  }
}

function assertThemeShape(theme) {
  if (
    !theme?.manifest ||
    typeof theme.css !== "string" ||
    typeof theme.renderer !== "string" ||
    typeof theme.sha256 !== "string"
  ) {
    throw new CodexSkinError(
      "E_THEME_OBJECT",
      "A loaded theme object is required.",
    );
  }
}

function safeJson(value) {
  return JSON.stringify(value)
    .replaceAll("<", "\\u003c")
    .replaceAll("\u2028", "\\u2028")
    .replaceAll("\u2029", "\\u2029");
}
