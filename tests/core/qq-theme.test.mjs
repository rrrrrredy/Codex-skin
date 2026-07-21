import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { STANDARD_CONTROL_ROLES } from "../../core/injection.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const THEME_ROOT = path.resolve(HERE, "..", "..", "themes", "qq-2006");

async function readThemeSources() {
  const [renderer, css] = await Promise.all([
    fs.readFile(path.join(THEME_ROOT, "renderer.js"), "utf8"),
    fs.readFile(path.join(THEME_ROOT, "skin.css"), "utf8"),
  ]);
  return { renderer, css };
}

test("QQ 2006 renderer styles native controls instead of creating fake controls", async () => {
  const { renderer } = await readThemeSources();
  for (const role of [
    "nav-new",
    "nav-scheduled",
    "nav-plugins",
    "nav-sites",
    "nav-pull-requests",
    "nav-projects",
    "nav-chats",
    "settings",
    "browser",
    "computer-use",
    "terminal",
    "review",
    "approval-allow",
    "approval-deny",
    "attachment",
    "image",
    "context",
    "model",
    "stop",
    "send",
  ]) {
    assert.match(renderer, new RegExp(`\\[\"${role}\"`));
  }
  assert.match(renderer, /data-codex-skin-control/);
  assert.match(renderer, /data-codex-skin-native-nav/);
  assert.match(renderer, /data-codex-skin-toolbar/);
  assert.match(renderer, /data-codex-skin-overlay/);
  assert.match(renderer, /data-codex-skin-composer/);
  const rendererRoles = Function(
    `"use strict"; return ${renderer.match(/const CONTROL_ROLES = Object\.freeze\((\[[\s\S]*?\])\);/)?.[1]};`,
  )();
  assert.deepEqual(rendererRoles, STANDARD_CONTROL_ROLES);
  for (const selector of [
    "summary",
    "area[href]",
    "[contenteditable='']",
    "[contenteditable='true']",
    "[contenteditable='plaintext-only']",
  ]) {
    assert.ok(renderer.includes(`"${selector}"`), selector);
  }
  assert.doesNotMatch(renderer, /function build(?:Toolbar|LeftRail)/);
  assert.doesNotMatch(renderer, /qq06-window-control/);
  assert.doesNotMatch(
    renderer,
    /append\([^,\n]+,\s*["'](?:button|a|input|textarea|select)["']/,
  );
});

test("QQ 2006 shell is passive, local, and uses the bundled source artwork", async () => {
  const { renderer, css } = await readThemeSources();
  assert.match(renderer, /api\.assets\.mascot/);
  assert.match(renderer, /api\.assets\.developer/);
  assert.match(renderer, /Song Luo/);
  assert.match(renderer, /Codex 小蓝/);
  assert.match(renderer, /frame\.setAttribute\("aria-hidden", "true"\)/);
  assert.match(renderer, /frame\.setAttribute\("role", "presentation"\)/);
  assert.match(renderer, /document\.body\.prepend\(frame\)/);
  assert.doesNotMatch(`${renderer}\n${css}`, /\p{Extended_Pictographic}/u);
  assert.doesNotMatch(renderer, /\b(?:fetch|XMLHttpRequest|WebSocket)\b/);
  assert.doesNotMatch(renderer, /(?:addEventListener|onclick|innerHTML)/);
  assert.match(css, /\.qq06-frame[\s\S]*?pointer-events:\s*none/);
});

test("QQ 2006 geometry gives the native Codex app the primary workspace", async () => {
  const { css } = await readThemeSources();
  for (const token of [
    "--qq06-title-height: 48px",
    "--qq06-status-height: 48px",
    "--qq06-right-panel-width: clamp(210px, 16vw, 252px)",
    "--qq06-native-top: calc(var(--qq06-title-height) + 8px)",
    "--qq06-native-right: calc(var(--qq06-right-panel-width) + 22px)",
    "--qq06-native-bottom: calc(var(--qq06-status-height) + 8px)",
  ]) {
    assert.match(css, new RegExp(token.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")));
  }
  assert.match(
    css,
    /body > \[data-codex-skin-native-root="true"\][\s\S]*?inset: var\(--qq06-native-top\) var\(--qq06-native-right\)[\s\S]*?var\(--qq06-native-bottom\) 8px !important/,
  );
  assert.match(
    css,
    /body > \[data-codex-skin-native-root="true"\][\s\S]*?pointer-events: auto !important/,
  );
  const nativeRootRule = css.match(
    /body > \[data-codex-skin-native-root="true"\]\s*\{([\s\S]*?)\}/,
  )?.[1];
  assert.ok(nativeRootRule);
  assert.doesNotMatch(nativeRootRule, /z-index\s*:/);
  assert.match(css, /\.qq06-frame\s*\{[\s\S]*?z-index:\s*0/);
  assert.match(
    css,
    /@media \(max-width: 1100px\), \(max-height: 700px\)[\s\S]*?--qq06-native-right: 8px[\s\S]*?\.qq06-right[\s\S]*?display: none/,
  );
  assert.doesNotMatch(
    css,
    /\[data-codex-skin-(?:native-root|control)="true"\][^{]*\{[^}]*display\s*:\s*none/is,
  );
});

test("QQ 2006 CSS visually maps native feature roles and preserves focus", async () => {
  const { css } = await readThemeSources();
  for (const marker of [
    "data-codex-skin-native-nav",
    "data-codex-skin-toolbar",
    "data-codex-skin-control",
    'data-codex-skin-role="send"',
    'data-codex-skin-role="approval-allow"',
    'data-codex-skin-role="approval-deny"',
    "data-codex-skin-composer",
    "data-codex-skin-overlay",
  ]) {
    assert.match(
      css,
      new RegExp(marker.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")),
    );
  }
  assert.match(
    css,
    /\[data-codex-skin-control="true"\]:focus-visible[\s\S]*?outline:/,
  );
  assert.match(css, /@media \(forced-colors: active\)/);
  assert.match(css, /@media \(prefers-reduced-motion: reduce\)/);
});
