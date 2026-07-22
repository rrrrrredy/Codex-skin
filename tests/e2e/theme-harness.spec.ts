import { expect, test, type Page } from "@playwright/test";
import { mkdir, readFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

import {
  contractControlIds,
  installNativeSurfaceInteractions,
  nativeSurfaceFixtureMarkup,
} from "./native-surface-fixture";

type ThemeManifest = {
  id: string;
  entrypoints: {
    style: string;
    renderer: string;
  };
  assets: Record<string, string>;
};

type BrowserFailure = {
  message: string;
  source: "console" | "page";
};

type PlatformVariant = {
  label: "Windows" | "macOS";
  navigatorPlatform: "Win32" | "MacIntel";
  screenshotEnvironment: string;
};

type ExpectedContractRole =
  | "generic"
  | "select"
  | "search"
  | "composer-input"
  | "nav-new"
  | "nav-projects"
  | "nav-chats"
  | "nav-scheduled"
  | "nav-plugins"
  | "nav-sites"
  | "nav-pull-requests"
  | "terminal"
  | "review"
  | "browser"
  | "computer-use"
  | "settings"
  | "approval-allow"
  | "approval-deny"
  | "attachment"
  | "image"
  | "context"
  | "model"
  | "stop";

const testDirectory = path.dirname(fileURLToPath(import.meta.url));
const repositoryRoot = path.resolve(testDirectory, "../..");
const themeRoot = path.join(repositoryRoot, "themes", "qq-2006");
const portalSurfaceIds = [
  "model-menu",
  "more-menu",
  "terminal-panel",
  "review-panel",
  "browser-panel",
  "computer-backdrop",
  "computer-modal",
  "settings-backdrop",
  "settings-modal",
] as const;

const platformVariants: PlatformVariant[] = [
  {
    label: "Windows",
    navigatorPlatform: "Win32",
    screenshotEnvironment: "CODEX_SKIN_THEME_WINDOWS_SCREENSHOT_PATH",
  },
  {
    label: "macOS",
    navigatorPlatform: "MacIntel",
    screenshotEnvironment: "CODEX_SKIN_THEME_MACOS_SCREENSHOT_PATH",
  },
];

const expectedContractRoles = {
  "toggle-sidebar": "generic",
  "open-editor": "generic",
  "open-terminal": "terminal",
  "open-review": "review",
  "open-browser": "browser",
  "open-computer": "computer-use",
  "open-settings": "settings",
  "more-trigger": "generic",
  "nav-new": "nav-new",
  "nav-projects": "nav-projects",
  "nav-chats": "nav-chats",
  "nav-scheduled": "nav-scheduled",
  "nav-plugins": "nav-plugins",
  "nav-sites": "nav-sites",
  "nav-pull-requests": "nav-pull-requests",
  "copy-code": "generic",
  "stop-tool": "stop",
  "approve-once": "approval-allow",
  "deny-command": "approval-deny",
  "open-commands": "generic",
  "open-slash-commands": "generic",
  "add-goal": "generic",
  "toggle-plan-mode": "generic",
  "attach-chrome": "browser",
  "open-visualizations": "generic",
  "run-web-search": "generic",
  "generate-image": "image",
  "open-appshots": "generic",
  "open-codex-micro": "generic",
  "composer-input": "composer-input",
  "attach-file": "attachment",
  "attach-image": "image",
  "attach-context": "context",
  "environment-mode": "select",
  "model-trigger": "model",
  "generation-toggle": "stop",
  "model-sol": "generic",
  "model-terra": "generic",
  "more-pin": "generic",
  "more-archive": "generic",
  "terminal-run": "generic",
  "terminal-clear": "generic",
  "terminal-close": "terminal",
  "review-scope": "generic",
  "review-comment": "generic",
  "review-stage": "generic",
  "review-close": "review",
  "browser-allow": "approval-allow",
  "browser-screenshot": "generic",
  "browser-close": "browser",
  "computer-allow": "approval-allow",
  "computer-close": "computer-use",
  "settings-theme": "generic",
  "settings-appearance-theme": "select",
  "settings-notifications": "generic",
  "settings-general": "settings",
  "settings-profile": "generic",
  "settings-invite": "generic",
  "settings-shortcuts": "generic",
  "settings-shortcut-search": "search",
  "settings-pets": "generic",
  "settings-browser": "browser",
  "settings-site-allow": "approval-allow",
  "settings-site-block": "generic",
  "settings-computer": "computer-use",
  "settings-system-permissions": "generic",
  "settings-personalization": "generic",
  "settings-custom-instructions": "generic",
  "settings-suggested": "generic",
  "settings-memories": "generic",
  "settings-memory-manage": "generic",
  "settings-archived": "generic",
  "settings-unarchive": "generic",
  "settings-popout": "settings",
  "settings-close": "settings",
} as const satisfies Record<
  (typeof contractControlIds)[number],
  ExpectedContractRole
>;

const expectedRendererControlSelectors = [
  "button",
  "a[href]",
  "input:not([type='hidden'])",
  "textarea",
  "select",
  "summary",
  "area[href]",
  "[contenteditable='']",
  "[contenteditable='true']",
  "[contenteditable='plaintext-only']",
  "[role='button']",
  "[role='link']",
  "[role='menuitem']",
  "[role='menuitemcheckbox']",
  "[role='menuitemradio']",
  "[role='tab']",
  "[role='switch']",
  "[role='checkbox']",
  "[role='radio']",
  "[role='combobox']",
  "[role='searchbox']",
  "[role='textbox']",
  "[role='option']",
  "[role='slider']",
  "[role='spinbutton']",
  "[role='treeitem']",
  "[tabindex]:not([tabindex='-1'])",
] as const;

function containedThemePath(relativePath: string): string {
  const resolved = path.resolve(themeRoot, relativePath);
  const relative = path.relative(themeRoot, resolved);
  if (relative.startsWith("..") || path.isAbsolute(relative)) {
    throw new Error(`Theme path escapes its directory: ${relativePath}`);
  }
  return resolved;
}

function imageMimeType(assetPath: string): string {
  switch (path.extname(assetPath).toLowerCase()) {
    case ".png":
      return "image/png";
    case ".jpg":
    case ".jpeg":
      return "image/jpeg";
    case ".webp":
      return "image/webp";
    default:
      throw new Error(`Unsupported test asset type: ${assetPath}`);
  }
}

function normalizeRendererExpression(source: string): string {
  const trimmed = source.trim();
  return trimmed.endsWith(";") ? trimmed.slice(0, -1).trimEnd() : trimmed;
}

async function loadTheme() {
  const manifest = JSON.parse(
    await readFile(path.join(themeRoot, "theme.json"), "utf8"),
  ) as ThemeManifest;
  const style = await readFile(
    containedThemePath(manifest.entrypoints.style),
    "utf8",
  );
  const renderer = normalizeRendererExpression(
    await readFile(containedThemePath(manifest.entrypoints.renderer), "utf8"),
  );
  const assets: Record<string, string> = {};

  for (const [name, relativePath] of Object.entries(manifest.assets)) {
    const assetPath = containedThemePath(relativePath);
    const bytes = await readFile(assetPath);
    assets[name] =
      `data:${imageMimeType(assetPath)};base64,${bytes.toString("base64")}`;
  }

  return { assets, manifest, renderer, style };
}

function collectBrowserFailures(page: Page) {
  const failures: BrowserFailure[] = [];
  page.on("console", (message) => {
    if (message.type() === "error") {
      failures.push({ message: message.text(), source: "console" });
    }
  });
  page.on("pageerror", (error) => {
    failures.push({ message: error.message, source: "page" });
  });
  return failures;
}

async function mountFormalTheme(
  page: Page,
  navigatorPlatform: PlatformVariant["navigatorPlatform"],
  viewport = { width: 1448, height: 1085 },
) {
  const theme = await loadTheme();
  expect(theme.manifest.id).toBe("qq-2006");
  expect(Object.keys(theme.assets).sort()).toEqual(["developer", "mascot"]);

  await page.setViewportSize(viewport);
  await page.setContent(nativeSurfaceFixtureMarkup);
  await installNativeSurfaceInteractions(page);
  await page.addStyleTag({ content: theme.style });

  await page.evaluate(
    ({ assets, platform, renderer }) => {
      Object.defineProperty(navigator, "platform", {
        configurable: true,
        value: platform,
      });
      const nativeRoot = document.querySelector<HTMLElement>("body > #root");
      if (!nativeRoot) throw new Error("Mock native Codex root is missing");

      let disposed = false;
      const api = Object.freeze({
        assets: Object.freeze(assets),
        create(tagName: string, className = "", text?: string) {
          const created = document.createElement(tagName);
          created.dataset.codexSkinOwned = "qq-2006";
          if (className) created.className = className;
          if (text !== undefined) created.textContent = text;
          return created;
        },
        isDisposed() {
          return disposed;
        },
        markNativeRoot() {
          nativeRoot.dataset.codexSkinNativeRoot = "true";
          return nativeRoot;
        },
      });

      document.documentElement.dataset.codexSkin = "qq-2006";
      const rendererFactory = Function(
        `"use strict"; return (${renderer});`,
      )() as (themeApi: typeof api) => {
        dispose(): void;
        nativeControlSelector: string;
        refresh(): void;
      };
      const controller = rendererFactory(api);
      Object.defineProperty(window, "__CODEX_SKIN_THEME_HARNESS__", {
        configurable: true,
        value: Object.freeze({
          dispose() {
            disposed = true;
            controller.dispose();
          },
          nativeControlSelector: controller.nativeControlSelector,
          refresh: controller.refresh,
        }),
      });
    },
    {
      assets: theme.assets,
      platform: navigatorPlatform,
      renderer: theme.renderer,
    },
  );

  return theme;
}

async function expectPortalInsideViewport(page: Page, id: string) {
  const portal = page.locator(`#${id}`);
  await expect(portal).toBeVisible();
  const geometry = await portal.evaluate((node) => {
    const bounds = node.getBoundingClientRect();
    return {
      bottom: bounds.bottom,
      left: bounds.left,
      parent: node.parentElement?.tagName,
      right: bounds.right,
      top: bounds.top,
      viewportHeight: window.innerHeight,
      viewportWidth: window.innerWidth,
      receivesPointerAtCenter: (() => {
        const hit = document.elementFromPoint(
          bounds.left + bounds.width / 2,
          bounds.top + bounds.height / 2,
        );
        return hit === node || Boolean(hit && node.contains(hit));
      })(),
    };
  });
  expect(geometry.parent).toBe("BODY");
  expect(geometry.receivesPointerAtCenter).toBe(true);
  expect(geometry.left).toBeGreaterThanOrEqual(0);
  expect(geometry.top).toBeGreaterThanOrEqual(0);
  expect(geometry.right).toBeLessThanOrEqual(geometry.viewportWidth + 1);
  expect(geometry.bottom).toBeLessThanOrEqual(geometry.viewportHeight + 1);
}

async function expectContractControlInventory(page: Page) {
  const actualIds = await page
    .locator("[data-contract-control]")
    .evaluateAll((nodes) => nodes.map((node) => node.id).sort());
  expect(actualIds).toEqual([...contractControlIds].sort());
}

async function expectEveryContractControlExercised(page: Page) {
  for (const id of contractControlIds) {
    await expect(
      page.locator(`#${id}`),
      `${id} was not exercised`,
    ).toHaveAttribute("data-interacted", "true");
  }
}

function parseCssColor(value: string): [number, number, number] {
  const hex = value.trim().match(/^#([\da-f]{6})$/i)?.[1];
  if (hex) {
    return [
      Number.parseInt(hex.slice(0, 2), 16),
      Number.parseInt(hex.slice(2, 4), 16),
      Number.parseInt(hex.slice(4, 6), 16),
    ];
  }
  const channels = value
    .match(/\d+(?:\.\d+)?/g)
    ?.slice(0, 3)
    .map(Number);
  if (!channels || channels.length !== 3) {
    throw new Error(`Unsupported computed colour: ${value}`);
  }
  return channels as [number, number, number];
}

function contrastRatio(
  left: [number, number, number],
  right: [number, number, number],
) {
  const luminance = (colour: [number, number, number]) => {
    const linear = colour.map((channel) => {
      const normalized = channel / 255;
      return normalized <= 0.04045
        ? normalized / 12.92
        : ((normalized + 0.055) / 1.055) ** 2.4;
    });
    return linear[0] * 0.2126 + linear[1] * 0.7152 + linear[2] * 0.0722;
  };
  const brighter = Math.max(luminance(left), luminance(right));
  const darker = Math.min(luminance(left), luminance(right));
  return (brighter + 0.05) / (darker + 0.05);
}

async function expectAccessibleFocusIndicator(page: Page) {
  const representativeControl = page.locator("#toggle-sidebar");
  await representativeControl.focus();
  const normal = await representativeControl.evaluate((node) => {
    const style = getComputedStyle(node);
    const rootStyle = getComputedStyle(document.documentElement);
    return {
      focusDark: rootStyle.getPropertyValue("--qq06-focus-dark").trim(),
      focusLight: rootStyle.getPropertyValue("--qq06-focus-light").trim(),
      outlineColor: style.outlineColor,
      outlineOffset: style.outlineOffset,
      outlineStyle: style.outlineStyle,
      outlineWidth: style.outlineWidth,
      boxShadow: style.boxShadow,
      surfaces: [
        "#ffffff",
        rootStyle.getPropertyValue("--qq06-blue-1").trim(),
        rootStyle.getPropertyValue("--qq06-blue-5").trim(),
      ],
    };
  });

  expect(normal.outlineStyle).toBe("solid");
  expect(normal.outlineWidth).toBe("3px");
  expect(normal.outlineOffset).toBe("2px");
  expect(normal.boxShadow).not.toBe("none");
  const darkRing = parseCssColor(normal.outlineColor);
  const lightRing = parseCssColor(normal.boxShadow);
  expect(darkRing).toEqual(parseCssColor(normal.focusDark));
  expect(lightRing).toEqual(parseCssColor(normal.focusLight));
  expect(contrastRatio(darkRing, lightRing)).toBeGreaterThanOrEqual(3);
  for (const surface of normal.surfaces) {
    const surfaceColour = parseCssColor(surface);
    expect(
      Math.max(
        contrastRatio(darkRing, surfaceColour),
        contrastRatio(lightRing, surfaceColour),
      ),
      `dual focus ring must retain at least 3:1 contrast on ${surface}`,
    ).toBeGreaterThanOrEqual(3);
  }

  await page.emulateMedia({ forcedColors: "active" });
  await representativeControl.focus();
  const forced = await representativeControl.evaluate((node) => {
    const style = getComputedStyle(node);
    return {
      boxShadow: style.boxShadow,
      forcedColorAdjust: style.forcedColorAdjust,
      outlineColor: style.outlineColor,
      outlineOffset: style.outlineOffset,
      outlineStyle: style.outlineStyle,
      outlineWidth: style.outlineWidth,
    };
  });
  expect(forced.forcedColorAdjust).toBe("auto");
  expect(forced.outlineStyle).toBe("solid");
  expect(forced.outlineWidth).toBe("3px");
  expect(forced.outlineOffset).toBe("2px");
  expect(forced.outlineColor).not.toMatch(
    /rgba?\(0(?:,|\s)+0(?:,|\s)+0(?:,|\s)+0\)/,
  );
  expect(forced.boxShadow).toBe("none");
  await page.emulateMedia({ forcedColors: "none" });
}

async function expectSkinOwnedDomNonInteractive(page: Page) {
  const guard = await page.evaluate(() => {
    const harness = (
      window as typeof window & {
        __CODEX_SKIN_THEME_HARNESS__?: {
          nativeControlSelector: string;
        };
      }
    ).__CODEX_SKIN_THEME_HARNESS__;
    if (!harness?.nativeControlSelector) {
      throw new Error("Theme harness did not expose its native selector");
    }
    const nativeControlSelector = harness.nativeControlSelector;
    const ownedSelector =
      `[data-codex-skin-owned]:is(${nativeControlSelector}), ` +
      `[data-codex-skin-owned] :is(${nativeControlSelector})`;
    const shippedOwnedInteractiveCount =
      document.querySelectorAll(ownedSelector).length;

    const probe = document.createElement("div");
    probe.dataset.codexSkinOwned = "selector-contract-probe";
    const summary = document.createElement("summary");
    const map = document.createElement("map");
    const area = document.createElement("area");
    area.href = "#selector-contract-probe";
    map.append(area);
    const editable = document.createElement("div");
    editable.setAttribute("contenteditable", "plaintext-only");
    const ariaControl = document.createElement("div");
    ariaControl.setAttribute("role", "slider");
    const tabStop = document.createElement("div");
    tabStop.tabIndex = 0;
    probe.append(summary, map, editable, ariaControl, tabStop);
    document.body.append(probe);
    const probeMatches = document.querySelectorAll(ownedSelector).length;
    probe.remove();

    return {
      probeMatches,
      selectors: nativeControlSelector.split(","),
      shippedOwnedInteractiveCount,
    };
  });

  expect(guard.selectors).toEqual([...expectedRendererControlSelectors]);
  expect(guard.probeMatches).toBe(5);
  expect(
    guard.shippedOwnedInteractiveCount,
    "the shipped skin may decorate native controls but must not create a second interactive control layer",
  ).toBe(0);
}

async function exerciseEveryNativeSurface(
  page: Page,
  { narrow = false }: { narrow?: boolean } = {},
) {
  const sidebar = page.locator("#native-sidebar");
  const sidebarTrigger = page.locator("#toggle-sidebar");

  await sidebarTrigger.focus();
  await expect(sidebarTrigger).toBeFocused();
  await page.keyboard.press("Tab");
  await expect(page.locator("#open-editor")).toBeFocused();
  await page.keyboard.press("Shift+Tab");
  await expect(sidebarTrigger).toBeFocused();
  const initialSidebarState = await sidebar.getAttribute("data-open");
  await page.keyboard.press("Space");
  await expect(sidebar).toHaveAttribute(
    "data-open",
    initialSidebarState === "true" ? "false" : "true",
  );
  await page.keyboard.press("Space");
  await expect(sidebar).toHaveAttribute("data-open", initialSidebarState!);
  await page.keyboard.press("Tab");
  await expect(page.locator("#open-editor")).toBeFocused();
  await page.keyboard.press("Enter");
  await expect(page.locator("#editor-status")).toHaveText(
    "编辑器：已请求打开当前文件",
  );

  if (narrow) {
    await expect(sidebar).toHaveAttribute("data-open", "false");
    await sidebarTrigger.click();
    await expect(sidebar).toHaveAttribute("data-open", "true");
  } else {
    await expect(sidebar).toHaveAttribute("data-open", "true");
    await sidebarTrigger.click();
    await expect(sidebar).toHaveAttribute("data-open", "false");
    await sidebarTrigger.click();
    await expect(sidebar).toHaveAttribute("data-open", "true");
  }

  const navigationStates = [
    ["nav-new", "新建会话：已就绪"],
    ["nav-projects", "项目：Codex-skin"],
    ["nav-chats", "会话：优化 KV 读写成本"],
    ["nav-scheduled", "已排期：3 个代表性任务"],
    ["nav-plugins", "插件：目录已打开"],
    ["nav-sites", "Sites：项目列表已打开"],
    ["nav-pull-requests", "拉取请求：Review 队列"],
  ] as const;
  for (const [id, status] of navigationStates) {
    await page.locator(`#${id}`).click();
    await expect(page.locator(`#${id}`)).toHaveAttribute(
      "aria-current",
      "page",
    );
    await expect(page.locator("#surface-status")).toHaveText(status);
  }

  if (narrow) {
    await page.keyboard.press("Escape");
    await expect(sidebar).toHaveAttribute("data-open", "false");
    await expect(sidebarTrigger).toBeFocused();
  }

  await page.locator("#open-editor").click();
  await expect(page.locator("#editor-status")).toHaveText(
    "编辑器：已请求打开当前文件",
  );

  await page.locator("#copy-code").click();
  await expect(page.locator("#copy-status")).toHaveText(
    "代码：已复制到合成剪贴板",
  );
  await page.locator("#stop-tool").click();
  await expect(page.locator("#tool-status")).toHaveText("工具：已停止");
  await expect(page.locator("#stop-tool")).toHaveAttribute(
    "aria-pressed",
    "true",
  );

  await page.locator("#deny-command").click();
  await expect(page.locator("#approval-status")).toHaveText("已拒绝");
  await page.locator("#approve-once").click();
  await expect(page.locator("#approval-status")).toHaveText("已允许一次");

  const capabilityStates = [
    ["open-commands", "能力：Commands 已打开"],
    ["open-slash-commands", "能力：Slash commands 已打开"],
    ["add-goal", "能力：Goal 已添加"],
    ["toggle-plan-mode", "能力：Plan mode 已启用"],
    ["attach-chrome", "能力：Google Chrome 已附加"],
    ["open-visualizations", "能力：Visualizations 已打开"],
    ["run-web-search", "能力：Web search 已运行"],
    ["generate-image", "能力：Image generation 已启动"],
    ["open-appshots", "能力：Appshots 已打开"],
    ["open-codex-micro", "能力：Codex Micro 已打开"],
  ] as const;
  for (const [id, status] of capabilityStates) {
    await page.locator(`#${id}`).click();
    await expect(page.locator("#capability-status")).toHaveText(status);
  }
  await expect(page.locator("#toggle-plan-mode")).toHaveAttribute(
    "aria-pressed",
    "true",
  );

  const composer = page.locator("#composer-input");
  await composer.fill("验证合成原生面在 QQ 皮肤下仍可交互");
  await expect(composer).toHaveValue("验证合成原生面在 QQ 皮肤下仍可交互");
  for (const [id, stateId, stateText] of [
    ["attach-file", "attachment-state", "附件：验证记录.txt"],
    ["attach-image", "image-state", "图片：界面截图.png"],
    ["attach-context", "context-state", "上下文：Codex-skin"],
  ] as const) {
    await page.locator(`#${id}`).click();
    await expect(page.locator(`#${id}`)).toHaveAttribute(
      "aria-pressed",
      "true",
    );
    await expect(page.locator(`#${stateId}`)).toHaveText(stateText);
  }

  await page.locator("#environment-mode").selectOption("worktree");
  await expect(page.locator("#context-state")).toHaveText("运行环境：Worktree");
  await page.locator("#environment-mode").selectOption("cloud");
  await expect(page.locator("#context-state")).toHaveText("运行环境：Cloud");

  const modelTrigger = page.locator("#model-trigger");
  await modelTrigger.click();
  await expectPortalInsideViewport(page, "model-menu");
  await expect(page.locator("#model-sol")).toBeFocused();
  await page.keyboard.press("Escape");
  await expect(page.locator("#model-menu")).toBeHidden();
  await expect(modelTrigger).toBeFocused();
  await modelTrigger.click();
  await page.locator("#model-terra").click();
  await expect(modelTrigger).toHaveText("5.6 Terra · 中");
  await modelTrigger.click();
  await page.locator("#model-sol").click();
  await expect(modelTrigger).toHaveText("5.6 Sol · 高");

  const generationToggle = page.locator("#generation-toggle");
  await generationToggle.click();
  await expect(generationToggle).toHaveAttribute("aria-label", "发送消息");
  await expect(page.locator("#generation-status")).toHaveText("生成：已停止");
  await generationToggle.click();
  await expect(generationToggle).toHaveAttribute("aria-label", "停止生成");
  await expect(page.locator("#generation-status")).toHaveText("生成：进行中");
  await expect(
    page.locator(".native-user-message", {
      hasText: "验证合成原生面在 QQ 皮肤下仍可交互",
    }),
  ).toBeVisible();

  await page.locator("#more-trigger").click();
  await expectPortalInsideViewport(page, "more-menu");
  await page.locator("#more-pin").click();
  await expect(page.locator("#surface-status")).toHaveText("会话：已置顶");
  await page.locator("#more-trigger").click();
  await page.locator("#more-archive").click();
  await expect(page.locator("#surface-status")).toHaveText(
    "会话：已归档到合成列表",
  );

  await page.locator("#open-terminal").click();
  await expectPortalInsideViewport(page, "terminal-panel");
  await expect(page.locator("#terminal-run")).toBeFocused();
  await page.locator("#terminal-run").click();
  await expect(page.locator("#terminal-status")).toContainText(
    "PASS synthetic contract",
  );
  await page.locator("#terminal-clear").click();
  await expect(page.locator("#terminal-status")).toHaveText("终端：输出已清空");
  await page.locator("#terminal-close").click();
  await expect(page.locator("#terminal-panel")).toBeHidden();
  await expect(page.locator("#open-terminal")).toBeFocused();
  await page.locator("#open-terminal").click();
  await page.keyboard.press("Escape");
  await expect(page.locator("#terminal-panel")).toBeHidden();
  await expect(page.locator("#open-terminal")).toBeFocused();

  await page.locator("#open-review").click();
  await expectPortalInsideViewport(page, "review-panel");
  await expect(page.locator("#review-scope")).toBeFocused();
  await page.locator("#review-scope").click();
  await expect(page.locator("#review-status")).toHaveText(
    "Review：范围切换为 Last turn",
  );
  await page.locator("#review-comment").click();
  await expect(page.locator("#review-status")).toHaveText(
    "Review：已添加 1 条行内评论",
  );
  await page.locator("#review-stage").click();
  await expect(page.locator("#review-status")).toHaveText(
    "Review：代表性变更已 Stage",
  );
  await page.locator("#review-close").click();
  await expect(page.locator("#review-panel")).toBeHidden();
  await expect(page.locator("#open-review")).toBeFocused();
  await page.locator("#open-review").click();
  await page.keyboard.press("Escape");
  await expect(page.locator("#review-panel")).toBeHidden();
  await expect(page.locator("#open-review")).toBeFocused();

  await page.locator("#open-browser").click();
  await expectPortalInsideViewport(page, "browser-panel");
  await expect(page.locator("#browser-allow")).toBeFocused();
  await page.locator("#browser-allow").click();
  await expect(page.locator("#browser-status")).toHaveText(
    "Browser：localhost 已允许",
  );
  await page.locator("#browser-screenshot").click();
  await expect(page.locator("#browser-status")).toHaveText(
    "Browser：已截取合成页面",
  );
  await page.locator("#browser-close").click();
  await expect(page.locator("#browser-panel")).toBeHidden();
  await expect(page.locator("#open-browser")).toBeFocused();
  await page.locator("#open-browser").click();
  await page.keyboard.press("Escape");
  await expect(page.locator("#browser-panel")).toBeHidden();
  await expect(page.locator("#open-browser")).toBeFocused();

  await page.locator("#open-computer").click();
  await expectPortalInsideViewport(page, "computer-modal");
  await expect(page.locator("#computer-backdrop")).toBeVisible();
  await expect(page.locator("#computer-allow")).toBeFocused();
  await page.keyboard.press("Shift+Tab");
  await expect(page.locator("#computer-close")).toBeFocused();
  await page.keyboard.press("Tab");
  await expect(page.locator("#computer-allow")).toBeFocused();
  await page.locator("#computer-allow").click();
  await expect(page.locator("#computer-status")).toHaveText(
    "Computer Use：已允许本次",
  );
  await page.locator("#computer-close").click();
  await expect(page.locator("#computer-modal")).toBeHidden();
  await expect(page.locator("#computer-backdrop")).toBeHidden();
  await expect(page.locator("#open-computer")).toBeFocused();
  await page.locator("#open-computer").click();
  await page.keyboard.press("Escape");
  await expect(page.locator("#computer-modal")).toBeHidden();
  await expect(page.locator("#computer-backdrop")).toBeHidden();
  await expect(page.locator("#open-computer")).toBeFocused();

  const settingsTrigger = page.locator("#open-settings");
  await settingsTrigger.click();
  await expectPortalInsideViewport(page, "settings-modal");
  await expect(page.locator("#settings-backdrop")).toBeVisible();
  await expect(page.locator("#settings-theme")).toBeFocused();
  await page.keyboard.press("Shift+Tab");
  await expect(page.locator("#settings-close")).toBeFocused();
  await page.keyboard.press("Tab");
  await expect(page.locator("#settings-theme")).toBeFocused();
  await page.keyboard.press("Tab");
  await expect(page.locator("#settings-appearance-theme")).toBeFocused();
  await page.keyboard.press("Tab");
  await expect(page.locator("#settings-notifications")).toBeFocused();
  await page.keyboard.press("Shift+Tab");
  await expect(page.locator("#settings-appearance-theme")).toBeFocused();
  await page.keyboard.press("Shift+Tab");
  await expect(page.locator("#settings-theme")).toBeFocused();
  await page.locator("#settings-theme").click();
  await expect(page.locator("#settings-theme")).toHaveAttribute(
    "aria-pressed",
    "true",
  );
  await expect(page.locator("body")).toHaveAttribute(
    "data-native-theme",
    "dim",
  );
  await page.locator("#settings-notifications").click();
  await expect(page.locator("#settings-notifications")).toHaveAttribute(
    "aria-pressed",
    "true",
  );
  await page.locator("#settings-appearance-theme").selectOption("dark");
  await expect(page.locator("#settings-status")).toHaveText(
    "设置：Appearance dark",
  );
  await page.locator("#settings-shortcut-search").fill("terminal");
  await expect(page.locator("#settings-status")).toHaveText(
    "设置：Shortcut search terminal",
  );
  await page
    .locator("#settings-custom-instructions")
    .fill("保留 Codex 原生交互");
  await expect(page.locator("#settings-status")).toHaveText(
    "设置：Custom instructions saved",
  );
  for (const [id, status] of [
    ["settings-invite", "设置：Invite ready"],
    ["settings-site-allow", "设置：example.com allowed"],
    ["settings-site-block", "设置：blocked.example blocked"],
    ["settings-system-permissions", "设置：System permissions opened"],
    ["settings-memory-manage", "设置：Memory manager opened"],
    ["settings-unarchive", "设置：Chat unarchived"],
  ] as const) {
    await page.locator(`#${id}`).click();
    await expect(page.locator("#settings-status")).toHaveText(status);
  }
  for (const id of [
    "settings-general",
    "settings-profile",
    "settings-shortcuts",
    "settings-pets",
    "settings-browser",
    "settings-computer",
    "settings-personalization",
    "settings-suggested",
    "settings-memories",
    "settings-archived",
    "settings-popout",
  ]) {
    await page.locator(`#${id}`).click();
    await expect(page.locator("#settings-status")).toContainText(
      id.replace("settings-", ""),
    );
  }
  await page.locator("#settings-close").click();
  await expect(page.locator("#settings-modal")).toBeHidden();
  await expect(page.locator("#settings-backdrop")).toBeHidden();
  await settingsTrigger.click();
  await page.keyboard.press("Escape");
  await expect(page.locator("#settings-modal")).toBeHidden();
  await expect(settingsTrigger).toBeFocused();

  await expectEveryContractControlExercised(page);
}

async function expectCommonThemeContract(page: Page) {
  await expect(page.locator(".qq06-frame")).toHaveCount(1);
  await expectSkinOwnedDomNonInteractive(page);
  await expect(page.locator(".qq06-title")).toHaveText(
    "Codex 2006 - 优化 KV 读写成本",
  );
  await expect(page.locator("body > #root")).toHaveAttribute(
    "data-codex-skin-native-root",
    "true",
  );
  for (const id of portalSurfaceIds) {
    await expect(page.locator(`#${id}`)).not.toHaveAttribute(
      "data-codex-skin-native-surface",
      /.+/,
    );
  }

  const layering = await page.evaluate(() => {
    const frame = document.querySelector<HTMLElement>(".qq06-frame")!;
    const nativeRoot = document.querySelector<HTMLElement>("body > #root")!;
    const settingsPortal =
      document.querySelector<HTMLElement>("#settings-modal")!;
    const follows = (later: Node, earlier: Node) =>
      Boolean(
        earlier.compareDocumentPosition(later) &
        Node.DOCUMENT_POSITION_FOLLOWING,
      );
    return {
      frameBeforeNativeRoot: follows(nativeRoot, frame),
      framePointerEvents: getComputedStyle(frame).pointerEvents,
      frameZIndex: getComputedStyle(frame).zIndex,
      nativeOverflow: getComputedStyle(nativeRoot).overflow,
      nativePointerEvents: getComputedStyle(nativeRoot).pointerEvents,
      nativeRootBeforePortal: follows(settingsPortal, nativeRoot),
      nativeRootZIndex: getComputedStyle(nativeRoot).zIndex,
      portalZIndex: getComputedStyle(settingsPortal).zIndex,
    };
  });
  expect(layering.frameBeforeNativeRoot).toBe(true);
  expect(layering.framePointerEvents).toBe("none");
  expect(layering.frameZIndex).toBe("0");
  expect(layering.nativePointerEvents).toBe("auto");
  expect(layering.nativeOverflow).toBe("visible");
  expect(layering.nativeRootBeforePortal).toBe(true);
  expect(layering.nativeRootZIndex).toBe("auto");
  expect(layering.portalZIndex).toBe("auto");

  await expect(page.locator(".native-header")).toHaveAttribute(
    "data-codex-skin-toolbar",
    "true",
  );
  await expect(page.locator("#native-sidebar .native-nav")).toHaveAttribute(
    "data-codex-skin-native-nav",
    "true",
  );
  await expect(page.locator(".native-composer")).toHaveAttribute(
    "data-codex-skin-composer",
    "true",
  );
  for (const id of [
    "model-menu",
    "more-menu",
    "terminal-panel",
    "review-panel",
    "browser-panel",
    "computer-modal",
    "settings-modal",
  ]) {
    await expect(page.locator(`#${id}`)).toHaveAttribute(
      "data-codex-skin-overlay",
      "true",
    );
  }

  expect(Object.keys(expectedContractRoles).sort()).toEqual(
    [...contractControlIds].sort(),
  );
  for (const [id, role] of Object.entries(expectedContractRoles)) {
    await expect(page.locator(`#${id}`)).toHaveAttribute(
      "data-codex-skin-role",
      role,
    );
  }
}

async function expectDesktopGeometry(page: Page, platform: PlatformVariant) {
  const geometry = await page.evaluate(() => {
    function rect(selector: string) {
      const target = document.querySelector<HTMLElement>(selector);
      if (!target) throw new Error(`Missing geometry target: ${selector}`);
      const bounds = target.getBoundingClientRect();
      return {
        height: bounds.height,
        left: bounds.left,
        right: bounds.right,
        top: bounds.top,
        width: bounds.width,
      };
    }
    return {
      native: rect("body > #root"),
      right: rect(".qq06-right"),
      status: rect(".qq06-statusbar"),
      title: rect(".qq06-titlebar"),
    };
  });

  expect(geometry.title.height).toBe(48);
  expect(geometry.status.height).toBe(48);
  expect(geometry.right.width).toBeGreaterThan(231);
  expect(geometry.right.width).toBeLessThan(233);
  expect(geometry.native.width).toBeGreaterThanOrEqual(1185);
  expect(geometry.native.left).toBe(8);
  expect(geometry.native.right).toBeGreaterThan(1193);
  expect(geometry.native.top).toBe(56);

  await expect(
    page.locator(".qq06-window-control, .qq06-toolbar, .qq06-left"),
  ).toHaveCount(0);

  if (platform.label === "macOS") {
    await expect(page.locator(".qq06-frame")).toHaveClass(/qq06-platform-mac/);
  } else {
    await expect(page.locator(".qq06-frame")).not.toHaveClass(
      /qq06-platform-mac/,
    );
  }
}

async function expectThemeAssets(page: Page) {
  for (const selector of [".qq06-mascot-image", ".qq06-developer-image"]) {
    const image = page.locator(selector);
    await expect(image).toHaveAttribute("src", /^data:image\/png;base64,/);
    await expect
      .poll(() =>
        image.evaluate((node: HTMLImageElement) => ({
          complete: node.complete,
          naturalHeight: node.naturalHeight,
          naturalWidth: node.naturalWidth,
        })),
      )
      .toMatchObject({
        complete: true,
        naturalHeight: 1254,
        naturalWidth: 1254,
      });
  }
}

for (const platform of platformVariants) {
  test(`synthetic native-surface invariance contract (${platform.label})`, async ({
    page,
  }, testInfo) => {
    test.skip(
      testInfo.project.name !== "chromium-desktop",
      "formal synthetic contract runs once per platform branch",
    );
    const failures = collectBrowserFailures(page);

    await mountFormalTheme(page, platform.navigatorPlatform);
    await expectContractControlInventory(page);
    await expectCommonThemeContract(page);
    await expectAccessibleFocusIndicator(page);
    await expectDesktopGeometry(page, platform);
    await expectThemeAssets(page);
    await exerciseEveryNativeSurface(page);

    const screenshotPath =
      process.env[platform.screenshotEnvironment] ??
      (platform.label === "Windows"
        ? process.env.CODEX_SKIN_THEME_SCREENSHOT_PATH
        : undefined);
    if (screenshotPath) {
      await mkdir(path.dirname(path.resolve(screenshotPath)), {
        recursive: true,
      });
      await page.screenshot({
        path: path.resolve(screenshotPath),
        animations: "disabled",
      });
    }

    await page.locator("#root h1").evaluate((heading) => {
      heading.textContent = "正式主题刷新验证";
    });
    await page.evaluate(() => {
      const harness = (
        window as typeof window & {
          __CODEX_SKIN_THEME_HARNESS__?: { refresh(): void };
        }
      ).__CODEX_SKIN_THEME_HARNESS__;
      if (!harness) throw new Error("Theme harness controller is missing");
      harness.refresh();
    });
    await expect(page.locator(".qq06-title")).toHaveText(
      "Codex 2006 - 正式主题刷新验证",
    );
    await expect(page.locator(".qq06-frame")).toHaveCount(1);

    expect(
      failures,
      failures
        .map((failure) => `${failure.source}: ${failure.message}`)
        .join("\n"),
    ).toEqual([]);
  });
}

test("synthetic native surfaces remain usable in a narrow window", async ({
  page,
}, testInfo) => {
  test.skip(
    testInfo.project.name !== "chromium-desktop",
    "narrow scenario is driven explicitly from the desktop project",
  );
  const failures = collectBrowserFailures(page);

  await mountFormalTheme(page, "Win32", { width: 720, height: 760 });
  await expectContractControlInventory(page);
  await expectCommonThemeContract(page);
  await expect(page.locator(".qq06-left")).toBeHidden();
  await expect(page.locator(".qq06-right")).toBeHidden();

  const narrowGeometry = await page.evaluate(() => {
    const native = document
      .querySelector<HTMLElement>("body > #root")!
      .getBoundingClientRect();
    const shell = document.querySelector<HTMLElement>(".native-shell")!;
    return {
      documentScrollWidth: document.documentElement.scrollWidth,
      nativeLeft: native.left,
      nativeRight: native.right,
      nativeTop: native.top,
      shellClientWidth: shell.clientWidth,
      shellScrollWidth: shell.scrollWidth,
      viewportWidth: window.innerWidth,
    };
  });
  expect(narrowGeometry.nativeLeft).toBe(8);
  expect(narrowGeometry.nativeRight).toBe(712);
  expect(narrowGeometry.nativeTop).toBe(44);
  expect(narrowGeometry.shellScrollWidth).toBeLessThanOrEqual(
    narrowGeometry.shellClientWidth + 1,
  );
  expect(narrowGeometry.documentScrollWidth).toBeLessThanOrEqual(
    narrowGeometry.viewportWidth,
  );

  await exerciseEveryNativeSurface(page, { narrow: true });
  expect(
    failures,
    failures
      .map((failure) => `${failure.source}: ${failure.message}`)
      .join("\n"),
  ).toEqual([]);
});

test.describe("zoom and high-DPR synthetic contract", () => {
  test.use({ deviceScaleFactor: 2 });

  test("portals and primary actions survive 125% zoom at DPR 2", async ({
    page,
  }, testInfo) => {
    test.skip(
      testInfo.project.name !== "chromium-desktop",
      "high-DPR scenario runs once from the desktop project",
    );
    const failures = collectBrowserFailures(page);

    await mountFormalTheme(page, "Win32", { width: 1280, height: 900 });
    await page.evaluate(() => {
      document.documentElement.style.zoom = "1.25";
    });
    await expect
      .poll(() => page.evaluate(() => window.devicePixelRatio))
      .toBe(2);

    await page.locator("#environment-mode").selectOption("cloud");
    await expect(page.locator("#context-state")).toHaveText("运行环境：Cloud");

    await page.locator("#model-trigger").click();
    await expectPortalInsideViewport(page, "model-menu");
    await page.locator("#model-terra").click();
    await expect(page.locator("#model-trigger")).toHaveText("5.6 Terra · 中");

    await page.locator("#open-settings").click();
    await expectPortalInsideViewport(page, "settings-modal");
    await expect(page.locator("#settings-theme")).toBeFocused();
    await page.locator("#settings-theme").click();
    await expect(page.locator("body")).toHaveAttribute(
      "data-native-theme",
      "dim",
    );
    await page.keyboard.press("Escape");
    await expect(page.locator("#settings-modal")).toBeHidden();
    await expect(page.locator("#open-settings")).toBeFocused();

    const zoomGeometry = await page.evaluate(() => {
      const root = document
        .querySelector<HTMLElement>("body > #root")!
        .getBoundingClientRect();
      const trigger = document
        .querySelector<HTMLElement>("#model-trigger")!
        .getBoundingClientRect();
      return {
        rootBottom: root.bottom,
        rootRight: root.right,
        triggerHeight: trigger.height,
        triggerWidth: trigger.width,
        viewportHeight: window.innerHeight,
        viewportWidth: window.innerWidth,
      };
    });
    expect(zoomGeometry.rootRight).toBeLessThanOrEqual(
      zoomGeometry.viewportWidth + 1,
    );
    expect(zoomGeometry.rootBottom).toBeLessThanOrEqual(
      zoomGeometry.viewportHeight + 1,
    );
    expect(zoomGeometry.triggerWidth).toBeGreaterThan(30);
    expect(zoomGeometry.triggerHeight).toBeGreaterThan(24);
    expect(
      failures,
      failures
        .map((failure) => `${failure.source}: ${failure.message}`)
        .join("\n"),
    ).toEqual([]);
  });
});
