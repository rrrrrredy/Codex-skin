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

const platformVariants = [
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
] as const;

for (const platform of platformVariants) {
  test(`formal QQ 2006 theme preserves native Codex controls (${platform.label})`, async ({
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
        <style>
          html, body, #root { width: 100%; height: 100%; margin: 0; }
          body { color: #243449; background: #edf2f7; font: 13px/1.45 Inter, "Segoe UI", "PingFang SC", sans-serif; }
          button, textarea { font: inherit; }
          button { cursor: pointer; }
          .native-shell { position: relative; display: grid; grid-template-rows: 58px minmax(0, 1fr) 184px; height: 100%; overflow: visible; background: #f8fafc; }
          .native-header { display: flex; align-items: center; gap: 12px; padding: 0 18px; border-bottom: 1px solid #d9e1eb; background: rgba(255,255,255,.96); }
          .native-icon-button, .native-secondary, .native-tool-button, .native-approval button, .native-model-menu button { border: 1px solid #c8d3df; border-radius: 7px; color: #304156; background: #fff; box-shadow: 0 1px 1px rgba(20,45,75,.04); }
          .native-icon-button { width: 32px; height: 32px; padding: 0; }
          .native-header-copy { min-width: 0; flex: 1; }
          .native-kicker { display: block; color: #718096; font-size: 11px; }
          .native-header h1 { margin: 1px 0 0; overflow: hidden; font-size: 16px; text-overflow: ellipsis; white-space: nowrap; }
          .native-header-actions { display: flex; gap: 7px; }
          .native-secondary { min-height: 32px; padding: 0 11px; }
          .native-feed { min-height: 0; overflow: auto; padding: 20px 26px 12px; background: linear-gradient(#fbfcfe, #f5f8fc); }
          .native-message { max-width: 720px; margin: 0 auto; }
          .native-message-head { display: flex; align-items: center; gap: 8px; margin-bottom: 8px; color: #1e3450; }
          .native-avatar { display: grid; place-items: center; width: 28px; height: 28px; border-radius: 8px; color: #d9fbff; background: linear-gradient(#347dd3, #1a3f7e); font: 700 11px Consolas, monospace; }
          .native-message p { margin: 7px 0; }
          .native-code { margin-top: 10px; overflow: hidden; border: 1px solid #c9d5e2; border-radius: 8px; background: #f5f8fb; }
          .native-code-head { display: flex; align-items: center; justify-content: space-between; height: 32px; padding: 0 10px; border-bottom: 1px solid #d5dee8; color: #5d6c7e; background: #fff; }
          .native-code button { border: 0; color: #356a9c; background: transparent; }
          .native-code pre { margin: 0; padding: 11px 13px; overflow: auto; color: #16375d; background: #edf4fa; }
          .native-state-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 11px; max-width: 720px; margin: 12px auto 0; }
          .native-card { min-width: 0; padding: 11px 12px; border: 1px solid #cbd7e4; border-radius: 9px; background: #fff; box-shadow: 0 2px 8px rgba(28,62,96,.06); }
          .native-card-head { display: flex; align-items: center; gap: 8px; margin-bottom: 7px; }
          .native-card-head strong { flex: 1; }
          .native-running { width: 8px; height: 8px; border-radius: 50%; background: #2d8bda; box-shadow: 0 0 0 3px #dceeff; }
          .native-command { display: block; margin: 6px 0; overflow: hidden; color: #2f4e6f; text-overflow: ellipsis; white-space: nowrap; }
          .native-tool-button { padding: 4px 8px; }
          .native-approval p { min-height: 38px; margin: 5px 0 9px; color: #526275; }
          .native-approval-actions { display: flex; align-items: center; gap: 7px; }
          .native-approval button { padding: 5px 9px; }
          .native-approval .primary { border-color: #2770b9; color: #fff; background: #2f7dc8; }
          .native-approval output { margin-left: auto; color: #237448; font-size: 11px; }
          .native-composer { position: relative; margin: 0 18px 14px; padding: 10px 12px 9px; overflow: visible; border: 1px solid #b9c8d9; border-radius: 11px; background: #fff; box-shadow: 0 3px 12px rgba(31,61,91,.10); }
          .native-attachment-state { display: inline-flex; align-items: center; min-height: 22px; margin-bottom: 4px; padding: 0 7px; border-radius: 5px; color: #4e6175; background: #eef3f8; }
          .native-composer textarea { display: block; box-sizing: border-box; width: 100%; height: 62px; resize: none; border: 0; outline: 0; color: #243449; background: transparent; }
          .native-composer-tools { display: flex; align-items: center; gap: 7px; border-top: 1px solid #edf1f5; padding-top: 8px; }
          .native-tool-button { min-height: 29px; }
          .native-tool-spacer { flex: 1; }
          .native-stop { border-color: #b53b37; color: #fff; background: #c94a44; }
          .native-model-menu { position: fixed; right: 302px; bottom: 220px; z-index: 40; display: grid; width: 210px; gap: 4px; padding: 7px; border: 1px solid #aebdcd; border-radius: 9px; background: #fff; box-shadow: 0 12px 34px rgba(21,47,78,.24); }
          .native-model-menu[hidden] { display: none; }
          .native-model-menu button { padding: 8px 9px; text-align: left; }
          .native-model-menu button[aria-current="true"] { color: #155f9e; background: #e8f3fc; }
        </style>
      </head>
      <body>
        <div id="root">
          <main class="native-shell main-surface" role="main">
            <header class="native-header">
              <button aria-label="切换侧栏" class="native-icon-button" type="button">☰</button>
              <div class="native-header-copy">
                <span class="native-kicker">任务 · Codex-skin</span>
                <h1>优化 KV 读写成本</h1>
              </div>
              <div class="native-header-actions">
                <button class="native-secondary" type="button">在编辑器中打开</button>
                <button aria-label="更多操作" class="native-icon-button" type="button">•••</button>
              </div>
            </header>
            <section class="native-feed" aria-label="对话">
              <article class="native-message">
                <header class="native-message-head"><span class="native-avatar">&gt;_</span><strong>Codex</strong><span>刚刚</span></header>
                <p>结构确认没问题。QQ 外壳只负责视觉，原生任务、代码、审批与 Composer 保持在可交互中栏。</p>
                <p>现在补运行记录并保留所有原生操作入口：</p>
                <div class="native-code">
                  <div class="native-code-head"><span>powershell</span><button aria-label="复制代码" type="button">复制代码</button></div>
                  <pre><code>pnpm release:check
powershell -File .\install.ps1 verify</code></pre>
                </div>
              </article>
              <div class="native-state-grid">
                <section aria-label="工具运行" class="native-card">
                  <header class="native-card-head"><span class="native-running"></span><strong>终端正在运行</strong><button aria-label="停止工具" class="native-tool-button" type="button">停止</button></header>
                  <code class="native-command">pnpm release:check</code>
                  <span>构建、核心测试和界面检查进行中…</span>
                </section>
                <section aria-label="命令审批" class="native-card native-approval">
                  <header class="native-card-head"><strong>需要你的批准</strong><span>本机命令</span></header>
                  <p>Codex 请求执行只读状态检查，不会安装或启动应用。</p>
                  <div class="native-approval-actions">
                    <button class="primary" id="approve-once" type="button">允许一次</button>
                    <button id="deny-command" type="button">拒绝</button>
                    <output id="approval-status">等待选择</output>
                  </div>
                </section>
              </div>
            </section>
            <form class="native-composer composer-surface-chrome">
              <span class="native-attachment-state" id="attachment-state">未添加附件</span>
              <textarea aria-label="给 Codex 发送消息" placeholder="要求后续变更">继续完善皮肤，同时保留 Codex 的原生按钮和工作流。</textarea>
              <div class="native-composer-tools">
                <button aria-label="添加附件" aria-pressed="false" class="native-tool-button" id="attach-file" type="button">＋ 附件</button>
                <button aria-label="添加图片" class="native-tool-button" type="button">图片</button>
                <button aria-label="添加上下文" class="native-tool-button" type="button">上下文</button>
                <span class="native-tool-spacer"></span>
                <button aria-expanded="false" aria-haspopup="menu" class="native-tool-button" id="model-trigger" type="button">5.6 Sol 高</button>
                <button aria-label="停止生成" class="native-tool-button native-stop" type="button">■ 停止</button>
              </div>
            </form>
          </main>
        </div>
        <div aria-label="模型选择" class="native-model-menu" hidden id="model-menu" role="menu">
          <button aria-current="true" role="menuitem" type="button">5.6 Sol · 高</button>
          <button role="menuitem" type="button">5.6 Terra · 中</button>
        </div>
      </body>
    </html>`);
    await page.evaluate(() => {
      const approval =
        document.querySelector<HTMLButtonElement>("#approve-once");
      const approvalStatus =
        document.querySelector<HTMLOutputElement>("#approval-status");
      const attachment =
        document.querySelector<HTMLButtonElement>("#attach-file");
      const attachmentState =
        document.querySelector<HTMLElement>("#attachment-state");
      const modelTrigger =
        document.querySelector<HTMLButtonElement>("#model-trigger");
      const modelMenu = document.querySelector<HTMLElement>("#model-menu");
      approval?.addEventListener("click", () => {
        if (approvalStatus) approvalStatus.textContent = "已允许一次";
      });
      attachment?.addEventListener("click", () => {
        attachment.setAttribute("aria-pressed", "true");
        if (attachmentState)
          attachmentState.textContent = "已添加：验证记录.txt";
      });
      modelTrigger?.addEventListener("click", () => {
        if (!modelMenu) return;
        modelMenu.hidden = !modelMenu.hidden;
        modelTrigger.setAttribute("aria-expanded", String(!modelMenu.hidden));
      });
    });
    await page.addStyleTag({ content: theme.style });

    await page.evaluate(
      ({ assets, navigatorPlatform, renderer }) => {
        Object.defineProperty(navigator, "platform", {
          configurable: true,
          value: navigatorPlatform,
        });
        const nativeRoot = document.querySelector<HTMLElement>("body > #root");
        if (!nativeRoot) throw new Error("Mock native Codex root is missing");

        let disposed = false;
        const api = Object.freeze({
          assets: Object.freeze(assets),
          create(tagName: string, className = "", text?: string) {
            const element = document.createElement(tagName);
            element.dataset.codexSkinOwned = "qq-2006";
            if (className) element.className = className;
            if (text !== undefined) element.textContent = text;
            return element;
          },
          isDisposed() {
            return disposed;
          },
          markNativeRoot() {
            nativeRoot.dataset.codexSkinNativeRoot = "true";
            for (const node of Array.from(document.body.children)) {
              if (node.hasAttribute("data-codex-skin-owned")) continue;
              node.setAttribute("data-codex-skin-native-surface", "true");
            }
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
      {
        assets: theme.assets,
        navigatorPlatform: platform.navigatorPlatform,
        renderer: theme.renderer,
      },
    );

    await expect(page.locator(".qq06-frame")).toHaveCount(1);
    await expect(page.locator(".qq06-title")).toHaveText(
      "Codex 2006 - 优化 KV 读写成本",
    );
    await expect(page.locator("body > #root")).toHaveAttribute(
      "data-codex-skin-native-root",
      "true",
    );
    await expect(page.locator("#model-menu")).toHaveAttribute(
      "data-codex-skin-native-surface",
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

      const controls = Array.from(
        document.querySelectorAll<HTMLElement>(".qq06-window-control"),
      ).map((control) => ({
        className: control.className,
        ...rect(`.${control.classList[1]}`),
      }));
      return {
        controls,
        controlsGroup: rect(".qq06-window-controls"),
        framePointerEvents: getComputedStyle(
          document.querySelector<HTMLElement>(".qq06-frame")!,
        ).pointerEvents,
        left: rect(".qq06-left"),
        native: rect("body > #root"),
        nativeOverflow: getComputedStyle(
          document.querySelector<HTMLElement>("body > #root")!,
        ).overflow,
        nativePointerEvents: getComputedStyle(
          document.querySelector<HTMLElement>("body > #root")!,
        ).pointerEvents,
        right: rect(".qq06-right"),
        title: rect(".qq06-titlebar"),
        toolbar: rect(".qq06-toolbar"),
      };
    });

    expect(geometry.title.height).toBe(48);
    expect(geometry.toolbar.height).toBe(57);
    expect(geometry.left.width).toBeGreaterThan(274);
    expect(geometry.left.width).toBeLessThan(276);
    expect(geometry.right.width).toBeGreaterThan(231);
    expect(geometry.right.width).toBeLessThan(233);
    expect(geometry.native.width).toBeGreaterThanOrEqual(899);
    expect(geometry.native.left).toBeGreaterThan(293);
    expect(geometry.native.right).toBeGreaterThan(1193);
    expect(geometry.native.top).toBe(115);
    expect(geometry.framePointerEvents).toBe("none");
    expect(geometry.nativePointerEvents).toBe("auto");
    expect(geometry.nativeOverflow).toBe("visible");

    if (platform.label === "macOS") {
      await expect(page.locator(".qq06-frame")).toHaveClass(
        /qq06-platform-mac/,
      );
      expect(geometry.controlsGroup.left).toBeLessThan(60);
      expect(
        geometry.controls.map((control) => Math.round(control.width)),
      ).toEqual([14, 14, 14]);
      expect(
        [...geometry.controls]
          .sort((a, b) => a.left - b.left)
          .map((control) => control.className),
      ).toEqual([
        "qq06-window-control qq06-window-close",
        "qq06-window-control qq06-window-minimize",
        "qq06-window-control qq06-window-maximize",
      ]);
    } else {
      await expect(page.locator(".qq06-frame")).not.toHaveClass(
        /qq06-platform-mac/,
      );
      expect(geometry.controlsGroup.left).toBeGreaterThan(1300);
      expect(
        geometry.controls.map((control) => Math.round(control.width)),
      ).toEqual([37, 37, 37]);
      expect(
        geometry.controls.map((control) => Math.round(control.height)),
      ).toEqual([31, 31, 31]);
    }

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

    for (const name of [
      "切换侧栏",
      "在编辑器中打开",
      "更多操作",
      "复制代码",
      "停止工具",
      "允许一次",
      "拒绝",
      "添加附件",
      "添加图片",
      "添加上下文",
      "5.6 Sol 高",
      "停止生成",
    ]) {
      await expect(
        page.getByRole("button", { name, exact: true }),
      ).toBeVisible();
    }

    await page.getByRole("button", { name: "允许一次", exact: true }).click();
    await expect(page.locator("#approval-status")).toHaveText("已允许一次");
    await page.getByRole("button", { name: "添加附件", exact: true }).click();
    await expect(page.locator("#attachment-state")).toHaveText(
      "已添加：验证记录.txt",
    );
    await expect(
      page.getByRole("button", { name: "添加附件", exact: true }),
    ).toHaveAttribute("aria-pressed", "true");
    await page.getByRole("button", { name: "5.6 Sol 高", exact: true }).click();
    await expect(page.getByRole("menu", { name: "模型选择" })).toBeVisible();
    await expect(
      page.getByRole("menuitem", { name: "5.6 Terra · 中" }),
    ).toBeVisible();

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
