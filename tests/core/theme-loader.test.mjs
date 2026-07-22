import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { ThemeLoader } from "../../core/theme-loader.mjs";
import { tempRoot } from "./helpers.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const QQ_THEME = path.resolve(HERE, "..", "..", "themes", "qq-2006");

test("loads the QQ 2006 theme with a deterministic SHA-256 digest", async () => {
  const loader = new ThemeLoader();
  const first = await loader.load(QQ_THEME);
  const second = await loader.load(QQ_THEME);
  assert.equal(first.manifest.id, "qq-2006");
  assert.match(first.sha256, /^[a-f0-9]{64}$/);
  assert.equal(first.sha256, second.sha256);
  assert.match(first.css, /data-codex-skin-native-root/);
  assert.match(first.renderer, /qq2006Renderer/);
  assert.equal(Object.isFrozen(first), true);
});

test("digest changes with theme content", async (t) => {
  const directory = await makeTheme(t);
  const loader = new ThemeLoader();
  const first = await loader.load(directory);
  await fs.writeFile(path.join(directory, "skin.css"), "body { color: blue; }");
  const second = await loader.load(directory);
  assert.notEqual(first.sha256, second.sha256);
});

test("accepts one optional formatter-added renderer terminator", async (t) => {
  const directory = await makeTheme(t);
  const rendererPath = path.join(directory, "renderer.js");
  await fs.appendFile(rendererPath, ";\n");
  const theme = await new ThemeLoader().load(directory);
  assert.match(theme.renderer, /^\(function renderer/);
  assert.doesNotMatch(theme.renderer, /;\s*$/);
});

test("rejects lexical traversal before reading an entrypoint", async (t) => {
  const parent = await fs.mkdtemp(
    path.join(tempRoot() || os.tmpdir(), "codex-skin-theme-"),
  );
  t.after(() =>
    fs.rm(parent, {
      recursive: true,
      force: true,
      maxRetries: 5,
      retryDelay: 50,
    }),
  );
  const directory = path.join(parent, "theme");
  await fs.mkdir(directory);
  await fs.writeFile(path.join(parent, "outside.css"), "body{}");
  await fs.writeFile(path.join(directory, "renderer.js"), "(function () {})");
  await fs.writeFile(
    path.join(directory, "theme.json"),
    JSON.stringify(manifest({ style: "../outside.css" })),
  );
  await assert.rejects(new ThemeLoader().load(directory), {
    code: "E_PATH_ESCAPE",
  });
});

test("rejects a renderer that is not a JavaScript expression", async (t) => {
  const directory = await makeTheme(t);
  await fs.writeFile(path.join(directory, "renderer.js"), "function (");
  await assert.rejects(new ThemeLoader().load(directory), {
    code: "E_THEME_RENDERER",
  });
});

test("runtime validation matches the closed manifest schema", async (t) => {
  const directory = await makeTheme(t);
  const value = manifest();
  value.unexpected = true;
  await fs.writeFile(path.join(directory, "theme.json"), JSON.stringify(value));
  await assert.rejects(new ThemeLoader().load(directory), {
    code: "E_THEME_SCHEMA",
  });
});

test("loads bounded image assets as data URLs and includes bytes in the digest", async (t) => {
  const directory = await makeTheme(t);
  const value = manifest();
  value.assets = { mascot: "mascot.png" };
  await fs.writeFile(path.join(directory, "theme.json"), JSON.stringify(value));
  const firstBytes = Buffer.from([
    0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 1,
  ]);
  await fs.writeFile(path.join(directory, "mascot.png"), firstBytes);
  const loader = new ThemeLoader();
  const first = await loader.load(directory);
  assert.equal(
    first.assets.mascot,
    `data:image/png;base64,${firstBytes.toString("base64")}`,
  );
  await fs.writeFile(
    path.join(directory, "mascot.png"),
    Buffer.concat([firstBytes, Buffer.from([2])]),
  );
  const second = await loader.load(directory);
  assert.notEqual(first.sha256, second.sha256);
});

test("rejects image assets with mismatched magic bytes or excessive totals", async (t) => {
  const directory = await makeTheme(t);
  const value = manifest();
  value.assets = { mascot: "mascot.png" };
  await fs.writeFile(path.join(directory, "theme.json"), JSON.stringify(value));
  await fs.writeFile(path.join(directory, "mascot.png"), "not a png");
  await assert.rejects(new ThemeLoader().load(directory), {
    code: "E_THEME_ASSET_MAGIC",
  });
  await fs.writeFile(
    path.join(directory, "mascot.png"),
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 1]),
  );
  await assert.rejects(
    new ThemeLoader({ maxTotalAssetBytes: 8 }).load(directory),
    { code: "E_THEME_ASSET_TOTAL" },
  );
});

async function makeTheme(t) {
  const directory = await fs.mkdtemp(
    path.join(tempRoot() || os.tmpdir(), "codex-skin-theme-"),
  );
  t.after(() =>
    fs.rm(directory, {
      recursive: true,
      force: true,
      maxRetries: 5,
      retryDelay: 50,
    }),
  );
  await fs.writeFile(
    path.join(directory, "theme.json"),
    JSON.stringify(manifest()),
  );
  await fs.writeFile(path.join(directory, "skin.css"), "body { color: red; }");
  await fs.writeFile(
    path.join(directory, "renderer.js"),
    "(function renderer() { return { refresh() {}, dispose() {} }; })",
  );
  return directory;
}

function manifest(entries = {}) {
  return {
    schemaVersion: 1,
    id: "test-theme",
    name: "Test Theme",
    version: "1.0.0",
    entrypoints: { style: "skin.css", renderer: "renderer.js", ...entries },
    compatibility: { platforms: ["win32", "darwin"], codex: "desktop-cdp" },
  };
}
