import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const THEME_ROOT = path.resolve(HERE, "..", "..", "themes", "qq-2006");

async function readThemeSources() {
  const [renderer, css] = await Promise.all([
    fs.readFile(path.join(THEME_ROOT, "renderer.js"), "utf8"),
    fs.readFile(path.join(THEME_ROOT, "skin.css"), "utf8"),
  ]);
  return { renderer, css };
}

test("QQ 2006 renderer locks the reference navigation and identity copy", async () => {
  const { renderer } = await readThemeSources();
  for (const label of [
    "新建任务",
    "已安排",
    "插件",
    "站点",
    "拉取请求",
    "聊天",
    "置顶",
    "项目",
    "展开显示",
    "任务",
    "Song Luo",
    "在线",
    "搜索...",
    "Codex 好友",
    "Codex 小蓝",
    "我的好友 (2/8)",
    "查找好友...",
    "安全",
  ]) {
    assert.match(
      renderer,
      new RegExp(label.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")),
    );
  }
});

test("QQ 2006 shell consumes both bundled original images and avoids system emoji", async () => {
  const { renderer, css } = await readThemeSources();
  assert.match(renderer, /api\.assets\.mascot/);
  assert.match(renderer, /api\.assets\.developer/);
  assert.doesNotMatch(renderer, /Object\.values\(api\.assets\)/);
  assert.doesNotMatch(`${renderer}\n${css}`, /\p{Extended_Pictographic}/u);
  assert.doesNotMatch(renderer, /\b(?:fetch|XMLHttpRequest|WebSocket)\b/);
  assert.doesNotMatch(renderer, /(?:addEventListener|onclick|innerHTML)/);
});

test("QQ 2006 desktop geometry preserves the live native Codex centre", async () => {
  const { css } = await readThemeSources();
  for (const token of [
    "--qq06-title-height: 48px",
    "--qq06-toolbar-height: 57px",
    "--qq06-top: 115px",
    "--qq06-left-panel-width: clamp(240px, 19vw, 320px)",
    "--qq06-right-panel-width: clamp(210px, 16vw, 270px)",
    "--qq06-left: calc(var(--qq06-left-panel-width) + 19px)",
    "--qq06-right: calc(var(--qq06-right-panel-width) + 22px)",
    "--qq06-bottom: 48px",
    "width: var(--qq06-left-panel-width)",
    "width: var(--qq06-right-panel-width)",
  ]) {
    assert.match(css, new RegExp(token.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")));
  }
  assert.match(
    css,
    /body > \[data-codex-skin-native-root="true"\][\s\S]*?inset: var\(--qq06-top\) var\(--qq06-right\) var\(--qq06-bottom\) var\(--qq06-left\) !important/,
  );
  assert.match(
    css,
    /body > \[data-codex-skin-native-root="true"\][\s\S]*?overflow: visible !important/,
  );
  assert.match(
    css,
    /@media \(max-width: 1100px\)[\s\S]*?--qq06-left: 8px[\s\S]*?\.qq06-left,[\s\S]*?\.qq06-right[\s\S]*?display: none/,
  );
  assert.doesNotMatch(
    css,
    /\[data-codex-skin-native-root="true"\][^{]*\{[^}]*display\s*:\s*none/is,
  );
  assert.match(css, /\.qq06-frame[\s\S]*?pointer-events: none/);
});
