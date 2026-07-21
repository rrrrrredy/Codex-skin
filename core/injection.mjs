import { CodexSkinError } from "./errors.mjs";
import { createTrustedDocumentPolicy } from "./document-policy.mjs";

export const RUNTIME_KEY = "__CODEX_SKIN_RUNTIME_V1__";

export const STANDARD_CONTROL_ROLES = Object.freeze([
  "button",
  "link",
  "menuitem",
  "menuitemcheckbox",
  "menuitemradio",
  "tab",
  "switch",
  "checkbox",
  "radio",
  "combobox",
  "searchbox",
  "textbox",
  "option",
  "slider",
  "spinbutton",
  "treeitem",
]);

export function buildThemeBootstrap(theme, options = {}) {
  assertThemeShape(theme);
  const documentPolicy = createTrustedDocumentPolicy(options.targetUrl, {
    trustedFileRoot: options.trustedFileRoot,
  });
  if (!documentPolicy) {
    throw new CodexSkinError(
      "E_THEME_TARGET",
      "A trusted Codex target URL is required to build the theme bootstrap.",
    );
  }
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
    const documentPolicy = Object.freeze(${safeJson(documentPolicy)});
    const assets = Object.freeze(${safeJson(assets)});
    const cssText = ${JSON.stringify(theme.css)};
    const renderTheme = (${theme.renderer}\n);
    const isTrustedDocument = () => {
      if (!/\\b(?:Codex|ChatGPT)\\b/i.test(document.title || '')) return false;
      let current;
      try { current = new URL(location.href); } catch (_) { return false; }
      if (current.username || current.password || current.port) return false;
      if (
        current.protocol !== documentPolicy.protocol ||
        current.hostname.toLowerCase() !== documentPolicy.hostname
      ) return false;
      if (documentPolicy.protocol === 'app:') {
        return /^app:\/\/\/(?!\/)/i.test(current.href);
      }
      let pathname;
      try {
        pathname = decodeURIComponent(current.pathname).replaceAll('\\\\', '/');
        if (/[\\u0000-\\u001f\\u007f]/.test(pathname)) return false;
        if (pathname.split('/').some((segment) => segment === '.' || segment === '..')) {
          return false;
        }
      }
      catch (_) { return false; }
      return documentPolicy.caseInsensitive
        ? pathname.toLowerCase() === documentPolicy.pathname.toLowerCase()
        : pathname === documentPolicy.pathname;
    };
    if (!isTrustedDocument()) {
      return { ok: true, skipped: 'untrusted-document' };
    }
    const previous = globalThis[KEY];
    if (previous && typeof previous.dispose === 'function') {
      try { previous.dispose(); } catch (_) {}
    }

    const state = {
      descriptor,
      disposed: false,
      owned: new Set(),
      nativeRoots: new Set(),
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
      for (const node of Array.from(document.body?.children || [])) {
        try { node.removeAttribute('data-codex-skin-native-surface'); } catch (_) {}
      }
    };

    const STRONG_SURFACE_SELECTORS = Object.freeze([
        'main.main-surface',
        'aside.app-shell-left-panel',
        '.composer-surface-chrome'
    ]);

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

    const hasRenderedMatch = (root, selector) => {
      if (root.matches?.(selector) && isRenderedSurfaceNode(root)) return true;
      return Array.from(root.querySelectorAll?.(selector) || []).some(isRenderedSurfaceNode);
    };

    const containsSupportedCodexSurface = (root) => {
      return STRONG_SURFACE_SELECTORS.some((selector) => hasRenderedMatch(root, selector));
    };

    const trustedNativeRoots = () => {
      const body = document.body;
      if (!body) return [];
      return Array.from(body.children).filter((node) => {
        if (node.hasAttribute('data-codex-skin-owned')) return false;
        if (!node.matches?.('#root, #app, [data-reactroot]')) return false;
        if (!isRenderedSurfaceNode(node)) return false;
        return containsSupportedCodexSurface(node);
      });
    };

    const findNativeRoot = () => {
      const candidates = trustedNativeRoots();
      return candidates.length === 1 ? candidates[0] : null;
    };

    const markNativeRoot = () => {
      const candidates = trustedNativeRoots();
      if (candidates.length !== 1) {
        clearNativeRoots();
        const error = new Error(
          candidates.length === 0
            ? 'No unique trusted Codex application root was found.'
            : 'Multiple trusted Codex application roots were found.'
        );
        error.name = 'CodexSkinSurfaceError';
        error.code = 'E_CODEX_NATIVE_ROOT';
        throw error;
      }
      const root = candidates[0];
      if (!state.nativeRoots.has(root)) {
        clearNativeRoots();
        root.setAttribute('data-codex-skin-native-root', 'true');
        state.nativeRoots.add(root);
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

    const STRONG_SURFACE_SELECTOR = STRONG_SURFACE_SELECTORS.join(',');
    const CONTENTEDITABLE_SELECTOR = [
      '[contenteditable=""]',
      '[contenteditable="true"]',
      '[contenteditable="plaintext-only"]'
    ].join(',');
    const NATIVE_CONTROL_ROLES = Object.freeze(${safeJson(STANDARD_CONTROL_ROLES)});
    const NATIVE_CONTROL_SELECTOR = [
      'button',
      'a[href]',
      'input:not([type="hidden"])',
      'textarea',
      'select',
      'summary',
      'area[href]',
      CONTENTEDITABLE_SELECTOR,
      ...NATIVE_CONTROL_ROLES.map((role) => '[role="' + role + '"]'),
      '[tabindex]:not([tabindex="-1"])'
    ].join(',');
    const NATIVE_COPY_SELECTOR = [
      'h1',
      '[data-testid*="title" i]',
      '[data-testid*="thread" i]',
      '[data-testid*="task" i]',
      'nav a',
      '[aria-label*="task" i]',
      '[aria-label*="thread" i]'
    ].join(',');
    const NATIVE_OVERLAY_ROLES = Object.freeze([
      'dialog',
      'alertdialog',
      'menu',
      'listbox'
    ]);
    const NATIVE_OVERLAY_SELECTOR = [
      'dialog',
      ...NATIVE_OVERLAY_ROLES.map((role) => '[role="' + role + '"]'),
      '[popover]'
    ].join(',');
    const SEMANTIC_CONTAINER_ROLES = Object.freeze(['main', 'navigation', 'form']);
    const REFRESH_ROLES = new Set([
      ...NATIVE_CONTROL_ROLES,
      ...NATIVE_OVERLAY_ROLES,
      ...SEMANTIC_CONTAINER_ROLES
    ]);
    const RELEVANT_NODE_SELECTOR = [
      '#root',
      '#app',
      '[data-reactroot]',
      'title',
      STRONG_SURFACE_SELECTOR,
      '[role="main"]',
      'nav',
      'aside',
      NATIVE_CONTROL_SELECTOR,
      NATIVE_COPY_SELECTOR,
      NATIVE_OVERLAY_SELECTOR
    ].join(',');

    const mount = () => {
      if (state.disposed || !document.documentElement || !document.body) return;
      if (!isTrustedDocument()) {
        const error = new Error('The current document is not the verified Codex document.');
        error.name = 'CodexSkinSurfaceError';
        error.code = 'E_CODEX_DOCUMENT';
        throw error;
      }
      markNativeRoot();
      document.documentElement.setAttribute('data-codex-skin', descriptor.id);
      let style = document.querySelector('style[data-codex-skin-style="' + descriptor.id + '"]');
      if (!style) {
        style = own(document.createElement('style'));
        style.setAttribute('data-codex-skin-style', descriptor.id);
        style.textContent = cssText;
        (document.head || document.documentElement).appendChild(style);
      }
      if (!state.controller) {
        const result = renderTheme(api);
        state.controller = typeof result === 'function' ? { dispose: result } : (result || {});
      }
      if (typeof state.controller.refresh === 'function') state.controller.refresh();
    };

    const deactivate = () => {
      try { state.controller?.dispose?.(); } catch (_) {}
      state.controller = null;
      clearNativeRoots();
      for (const node of Array.from(state.owned).reverse()) {
        try { node.remove(); } catch (_) {}
      }
      state.owned.clear();
      if (document.documentElement?.getAttribute('data-codex-skin') === descriptor.id) {
        document.documentElement.removeAttribute('data-codex-skin');
      }
    };

    const queueRefresh = () => {
      if (state.disposed || state.refreshTimer !== null) return;
      state.refreshTimer = setTimeout(() => {
        state.refreshTimer = null;
        try { mount(); } catch (_) { deactivate(); }
      }, 80);
    };

    const mutationElement = (node) =>
      node?.nodeType === 1 ? node : node?.parentElement;

    const isOwnedNode = (node) => {
      const element = mutationElement(node);
      if (!element) return false;
      if (element.getAttribute?.('data-codex-skin-owned') === descriptor.id) return true;
      const owner = element.closest?.('[data-codex-skin-owned]');
      return owner?.getAttribute('data-codex-skin-owned') === descriptor.id;
    };

    const matchesOrContains = (node, selector) => {
      const element = mutationElement(node);
      return Boolean(
        element &&
        (element.matches?.(selector) || element.querySelector?.(selector))
      );
    };

    const isAriaLabelReference = (node) => {
      const element = mutationElement(node)?.closest?.('[id]');
      const id = element?.id;
      if (!id) return false;
      return Array.from(document.querySelectorAll('[aria-labelledby]')).some((candidate) =>
        String(candidate.getAttribute('aria-labelledby') || '')
          .trim()
          .split(/\s+/)
          .includes(id)
      );
    };

    const isRelevantAttributeMutation = (mutation) => {
      const element = mutationElement(mutation.target);
      if (!element) return false;
      if (element.parentElement === document.body) return true;
      if (['href', 'tabindex', 'type'].includes(mutation.attributeName)) return true;
      if (
        ['aria-hidden', 'class', 'hidden', 'style'].includes(mutation.attributeName) &&
        matchesOrContains(element, STRONG_SURFACE_SELECTOR)
      ) return true;
      if (
        ['aria-labelledby', 'contenteditable', 'open', 'popover'].includes(
          mutation.attributeName
        )
      ) return true;
      if (
        element.matches?.(
          [
            STRONG_SURFACE_SELECTOR,
            NATIVE_CONTROL_SELECTOR,
            NATIVE_COPY_SELECTOR,
            NATIVE_OVERLAY_SELECTOR
          ].join(',')
        )
      ) return true;
      const previous = String(mutation.oldValue || '').toLowerCase();
      if (mutation.attributeName === 'class') {
        return [
          'main-surface',
          'app-shell-left-panel',
          'composer-surface-chrome'
        ].some((token) => previous.includes(token));
      }
      if (mutation.attributeName === 'role') {
        const current = String(element.getAttribute('role') || '').trim().toLowerCase();
        return REFRESH_ROLES.has(previous) || REFRESH_ROLES.has(current);
      }
      if (mutation.attributeName === 'aria-label' || mutation.attributeName === 'data-testid') {
        return ['task', 'thread', 'title'].some((token) => previous.includes(token));
      }
      return false;
    };

    const shouldRefreshMutation = (mutation) => {
      if (isOwnedNode(mutation.target)) return false;
      if (mutation.type === 'characterData') {
        return Boolean(
          isAriaLabelReference(mutation.target) ||
          mutation.target?.parentElement?.closest?.(
            ['title', NATIVE_CONTROL_SELECTOR, NATIVE_COPY_SELECTOR].join(',')
          )
        );
      }
      if (mutation.type === 'attributes') {
        return isRelevantAttributeMutation(mutation);
      }
      if (mutation.type !== 'childList') return false;
      const changed = [
        ...Array.from(mutation.addedNodes || []),
        ...Array.from(mutation.removedNodes || [])
      ];
      if (changed.length > 0 && changed.every(isOwnedNode)) return false;
      if (mutation.target === document.body) return true;
      if (changed.some((node) => matchesOrContains(node, RELEVANT_NODE_SELECTOR))) {
        return true;
      }
      if (isAriaLabelReference(mutation.target)) return true;
      return Boolean(
        mutationElement(mutation.target)?.closest?.(
          [NATIVE_CONTROL_SELECTOR, NATIVE_COPY_SELECTOR, NATIVE_OVERLAY_SELECTOR].join(',')
        )
      );
    };

    const dispose = () => {
      if (state.disposed) return;
      state.disposed = true;
      state.observer?.disconnect();
      if (state.refreshTimer !== null) clearTimeout(state.refreshTimer);
      state.refreshTimer = null;
      deactivate();
      if (globalThis[KEY]?.dispose === dispose) delete globalThis[KEY];
    };

    globalThis[KEY] = Object.freeze({ descriptor, dispose, refresh: queueRefresh });
    const start = () => {
      if (state.disposed) return;
      try {
        mount();
        state.observer = new MutationObserver((mutations) => {
          if (!mutations.some(shouldRefreshMutation)) return;
          if (!isTrustedDocument() || trustedNativeRoots().length !== 1) deactivate();
          else queueRefresh();
        });
        state.observer.observe(document, {
          attributes: true,
          attributeFilter: [
            'aria-hidden',
            'aria-label',
            'aria-labelledby',
            'class',
            'contenteditable',
            'data-reactroot',
            'data-testid',
            'hidden',
            'href',
            'id',
            'name',
            'open',
            'popover',
            'tabindex',
            'title',
            'type',
            'role',
            'style'
          ],
          attributeOldValue: true,
          characterData: true,
          childList: true,
          subtree: true
        });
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

export async function applyTheme(client, theme, options = {}) {
  const source = buildThemeBootstrap(theme, options);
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
    if (
      evaluation.result?.value?.ok !== true ||
      evaluation.result?.value?.theme?.id !== theme.manifest.id
    ) {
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
