import { expect, test } from "@playwright/test";
import { mkdir, readFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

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

const testDirectory = path.dirname(fileURLToPath(import.meta.url));
const repositoryRoot = path.resolve(testDirectory, "../..");
const themeRoot = path.join(repositoryRoot, "themes", "qq-2006");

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

test("formal QQ 2006 theme renders against an isolated native Codex centre", async ({
  page,
}, testInfo) => {
  test.skip(
    testInfo.project.name !== "chromium-desktop",
    "exact native-size geometry contract",
  );

  const failures: BrowserFailure[] = [];
  page.on("console", (message) => {
    if (message.type() === "error") {
      failures.push({ message: message.text(), source: "console" });
    }
  });
  page.on("pageerror", (error) => {
    failures.push({ message: error.message, source: "page" });
  });

  const theme = await loadTheme();
  expect(theme.manifest.id).toBe("qq-2006");
  expect(Object.keys(theme.assets).sort()).toEqual(["developer", "mascot"]);

  await page.setViewportSize({ width: 1448, height: 1085 });
  await page.setContent(`<!doctype html>
    <html lang="zh-CN">
      <head>
        <meta charset="utf-8" />
        <title>Codex - 优化 KV 读写成本</title>
      </head>
      <body>
        <div id="root">
          <main class="main-surface" role="main">
            <header><h1>优化 KV 读写成本</h1></header>
            <nav aria-label="任务">
              <a data-testid="thread-row" href="#active">优化 KV 读写成本</a>
            </nav>
            <article>
              <p>结构确认没问题：现在补记录。</p>
              <pre><code>pnpm test:theme-harness</code></pre>
            </article>
            <form class="composer-surface-chrome">
              <textarea aria-label="给 Codex 发送消息" placeholder="要求后续变更"></textarea>
              <button type="button">发送(S)</button>
            </form>
          </main>
        </div>
      </body>
    </html>`);
  await page.addStyleTag({ content: theme.style });

  await page.evaluate(
    ({ assets, renderer }) => {
      const nativeRoot = document.querySelector<HTMLElement>("body > #root");
      if (!nativeRoot) throw new Error("Mock native Codex root is missing");

      let disposed = false;
      const api = Object.freeze({
        assets: Object.freeze(assets),
        create(tagName: string, className = "", text?: string) {
          const element = document.createElement(tagName);
          if (className) element.className = className;
          if (text !== undefined) element.textContent = text;
          return element;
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
          refresh: controller.refresh,
        }),
      });
    },
    { assets: theme.assets, renderer: theme.renderer },
  );

  await expect(page.locator(".qq06-frame")).toHaveCount(1);
  await expect(page.locator(".qq06-title")).toHaveText(
    "Codex 2006 - 优化 KV 读写成本",
  );
  await expect(page.locator("body > #root")).toHaveAttribute(
    "data-codex-skin-native-root",
    "true",
  );

  const geometry = await page.evaluate(() => {
    function rect(selector: string) {
      const element = document.querySelector<HTMLElement>(selector);
      if (!element) throw new Error(`Missing geometry target: ${selector}`);
      const bounds = element.getBoundingClientRect();
      return {
        bottom: bounds.bottom,
        height: bounds.height,
        left: bounds.left,
        right: bounds.right,
        top: bounds.top,
        width: bounds.width,
      };
    }

    return {
      left: rect(".qq06-left"),
      native: rect("body > #root"),
      right: rect(".qq06-right"),
      title: rect(".qq06-titlebar"),
      toolbar: rect(".qq06-toolbar"),
    };
  });

  expect(geometry.title.height).toBe(48);
  expect(geometry.toolbar.height).toBe(57);
  expect(geometry.left.width).toBe(320);
  expect(geometry.right.width).toBe(270);
  expect(geometry.native.width).toBe(817);
  expect(geometry.native).toMatchObject({ left: 339, right: 1156, top: 115 });

  for (const selector of [".qq06-mascot-image", ".qq06-developer-image"]) {
    const image = page.locator(selector);
    await expect(image).toHaveAttribute("src", /^data:image\/png;base64,/);
    await expect
      .poll(() =>
        image.evaluate((element: HTMLImageElement) => ({
          complete: element.complete,
          naturalHeight: element.naturalHeight,
          naturalWidth: element.naturalWidth,
        })),
      )
      .toMatchObject({
        complete: true,
        naturalHeight: 1254,
        naturalWidth: 1254,
      });
  }

  const screenshotPath = process.env.CODEX_SKIN_THEME_SCREENSHOT_PATH;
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
