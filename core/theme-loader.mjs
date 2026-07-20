import crypto from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";
import vm from "node:vm";
import { CodexSkinError } from "./errors.mjs";
import { assertContainedPath } from "./security.mjs";

const DEFAULT_MAX_FILE_BYTES = 2 * 1024 * 1024;
const DEFAULT_MAX_ASSET_BYTES = 4 * 1024 * 1024;
const DEFAULT_MAX_TOTAL_ASSET_BYTES = 8 * 1024 * 1024;
const ID_PATTERN = /^[a-z0-9](?:[a-z0-9._-]{0,62}[a-z0-9])?$/;
const VERSION_PATTERN = /^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$/;
const ASSET_NAME_PATTERN = /^[a-z][a-z0-9_-]{0,63}$/;
const ASSET_TYPES = Object.freeze({
  ".png": "image/png",
  ".webp": "image/webp",
  ".jpg": "image/jpeg",
});

function normalizeRendererExpression(source) {
  const trimmed = source.trim();
  return trimmed.endsWith(";") ? trimmed.slice(0, -1).trimEnd() : trimmed;
}

export class ThemeLoader {
  constructor(options = {}) {
    this.maxFileBytes = options.maxFileBytes ?? DEFAULT_MAX_FILE_BYTES;
    this.maxAssetBytes = options.maxAssetBytes ?? DEFAULT_MAX_ASSET_BYTES;
    this.maxTotalAssetBytes =
      options.maxTotalAssetBytes ?? DEFAULT_MAX_TOTAL_ASSET_BYTES;
    for (const [name, value] of Object.entries({
      maxFileBytes: this.maxFileBytes,
      maxAssetBytes: this.maxAssetBytes,
      maxTotalAssetBytes: this.maxTotalAssetBytes,
    })) {
      if (!Number.isSafeInteger(value) || value < 1) {
        throw new CodexSkinError(
          "E_THEME_LIMIT",
          `${name} must be a positive integer.`,
        );
      }
    }
  }

  async load(themeDirectory) {
    if (typeof themeDirectory !== "string" || themeDirectory.length === 0) {
      throw new CodexSkinError("E_THEME_PATH", "Theme directory is required.");
    }
    const requestedRoot = path.resolve(themeDirectory);
    let root;
    try {
      root = await fs.realpath(requestedRoot);
    } catch (error) {
      throw new CodexSkinError(
        "E_THEME_PATH",
        `Theme directory does not exist: ${requestedRoot}`,
        undefined,
        { cause: error },
      );
    }
    const rootStat = await fs.stat(root);
    if (!rootStat.isDirectory())
      throw new CodexSkinError(
        "E_THEME_PATH",
        "Theme path must be a directory.",
      );

    const manifestPath = await this.#resolveFile(
      root,
      "theme.json",
      "manifest",
    );
    const manifestText = await this.#readBounded(manifestPath, "manifest");
    let manifest;
    try {
      manifest = JSON.parse(manifestText);
    } catch (error) {
      throw new CodexSkinError(
        "E_THEME_JSON",
        "theme.json contains invalid JSON.",
        undefined,
        { cause: error },
      );
    }
    validateManifest(manifest);

    const stylePath = await this.#resolveFile(
      root,
      manifest.entrypoints.style,
      "style",
    );
    const rendererPath = await this.#resolveFile(
      root,
      manifest.entrypoints.renderer,
      "renderer",
    );
    const [css, rendererSource, assetEntries] = await Promise.all([
      this.#readBounded(stylePath, "style"),
      this.#readBounded(rendererPath, "renderer"),
      this.#loadAssets(root, manifest.assets ?? {}),
    ]);
    const renderer = normalizeRendererExpression(rendererSource);
    if (css.trim().length === 0)
      throw new CodexSkinError("E_THEME_CSS", "Theme CSS must not be empty.");
    try {
      new vm.Script(`(${renderer}\n)`, { filename: rendererPath });
    } catch (error) {
      throw new CodexSkinError(
        "E_THEME_RENDERER",
        "Theme renderer must be a valid JavaScript expression.",
        undefined,
        { cause: error },
      );
    }

    const hash = crypto.createHash("sha256");
    addHashEntry(hash, "theme.json", canonicalJson(manifest));
    addHashEntry(hash, manifest.entrypoints.style, css);
    addHashEntry(hash, manifest.entrypoints.renderer, rendererSource);
    for (const asset of assetEntries) {
      addHashEntry(
        hash,
        `asset:${asset.name}:${asset.relativeName}`,
        asset.data,
      );
    }
    const assets = Object.fromEntries(
      assetEntries.map((asset) => [
        asset.name,
        `data:${asset.mime};base64,${asset.data.toString("base64")}`,
      ]),
    );
    const assetFiles = Object.fromEntries(
      assetEntries.map((asset) => [asset.name, asset.filename]),
    );
    return deepFreeze({
      root,
      manifest,
      css,
      renderer,
      assets,
      sha256: hash.digest("hex"),
      files: Object.freeze({
        manifest: manifestPath,
        style: stylePath,
        renderer: rendererPath,
        assets: assetFiles,
      }),
    });
  }

  async #loadAssets(root, declaredAssets) {
    const entries = [];
    let totalBytes = 0;
    for (const name of Object.keys(declaredAssets).sort()) {
      const relativeName = declaredAssets[name];
      const extension = path.extname(relativeName).toLowerCase();
      const mime = ASSET_TYPES[extension];
      if (!mime) {
        throw new CodexSkinError(
          "E_THEME_ASSET_TYPE",
          `Theme asset ${name} must be a .png, .webp, or .jpg file.`,
        );
      }
      const filename = await this.#resolveFile(
        root,
        relativeName,
        `asset ${name}`,
        this.maxAssetBytes,
      );
      const data = await this.#readBufferBounded(
        filename,
        `asset ${name}`,
        this.maxAssetBytes,
      );
      validateImageSignature(data, extension, name);
      totalBytes += data.length;
      if (totalBytes > this.maxTotalAssetBytes) {
        throw new CodexSkinError(
          "E_THEME_ASSET_TOTAL",
          `Theme assets exceed ${this.maxTotalAssetBytes} bytes.`,
        );
      }
      entries.push({ name, relativeName, filename, mime, data });
    }
    return entries;
  }

  async #resolveFile(root, relativeName, label, limit = this.maxFileBytes) {
    if (
      typeof relativeName !== "string" ||
      relativeName.length === 0 ||
      relativeName.includes("\0")
    ) {
      throw new CodexSkinError(
        "E_THEME_ENTRY",
        `Theme ${label} entry must be a relative file path.`,
      );
    }
    if (path.isAbsolute(relativeName)) {
      throw new CodexSkinError(
        "E_PATH_ESCAPE",
        `Theme ${label} entry must be relative.`,
      );
    }
    const candidate = assertContainedPath(
      root,
      path.resolve(root, relativeName),
      label,
    );
    let real;
    try {
      real = await fs.realpath(candidate);
    } catch (error) {
      throw new CodexSkinError(
        "E_THEME_FILE",
        `Theme ${label} file is missing.`,
        { relativeName },
        { cause: error },
      );
    }
    assertContainedPath(root, real, label);
    const stat = await fs.stat(real);
    if (!stat.isFile())
      throw new CodexSkinError(
        "E_THEME_FILE",
        `Theme ${label} entry must resolve to a file.`,
      );
    if (stat.size > limit) {
      throw new CodexSkinError(
        "E_THEME_SIZE",
        `Theme ${label} exceeds ${limit} bytes.`,
      );
    }
    return real;
  }

  async #readBounded(filename, label) {
    const data = await this.#readBufferBounded(
      filename,
      label,
      this.maxFileBytes,
    );
    return data.toString("utf8");
  }

  async #readBufferBounded(filename, label, limit) {
    const data = await fs.readFile(filename);
    if (data.length > limit)
      throw new CodexSkinError(
        "E_THEME_SIZE",
        `Theme ${label} exceeds ${limit} bytes.`,
      );
    return data;
  }
}

export function validateManifest(manifest) {
  if (!manifest || typeof manifest !== "object" || Array.isArray(manifest)) {
    throw new CodexSkinError(
      "E_THEME_MANIFEST",
      "Theme manifest must be an object.",
    );
  }
  if (manifest.schemaVersion !== 1)
    throw new CodexSkinError(
      "E_THEME_SCHEMA",
      "Unsupported theme schemaVersion.",
    );
  assertKeys(
    manifest,
    [
      "schemaVersion",
      "id",
      "name",
      "version",
      "description",
      "entrypoints",
      "assets",
      "compatibility",
    ],
    "manifest",
  );
  if (typeof manifest.id !== "string" || !ID_PATTERN.test(manifest.id)) {
    throw new CodexSkinError(
      "E_THEME_ID",
      "Theme id must be a safe lowercase identifier.",
    );
  }
  if (
    typeof manifest.name !== "string" ||
    manifest.name.trim().length === 0 ||
    manifest.name.length > 80
  ) {
    throw new CodexSkinError(
      "E_THEME_NAME",
      "Theme name must contain 1 to 80 characters.",
    );
  }
  if (
    typeof manifest.version !== "string" ||
    !VERSION_PATTERN.test(manifest.version)
  ) {
    throw new CodexSkinError(
      "E_THEME_VERSION",
      "Theme version must use semantic version syntax.",
    );
  }
  if (
    manifest.description !== undefined &&
    (typeof manifest.description !== "string" ||
      manifest.description.length > 500)
  ) {
    throw new CodexSkinError(
      "E_THEME_DESCRIPTION",
      "Theme description must contain at most 500 characters.",
    );
  }
  if (!manifest.entrypoints || typeof manifest.entrypoints !== "object") {
    throw new CodexSkinError(
      "E_THEME_ENTRY",
      "Theme entrypoints are required.",
    );
  }
  assertKeys(manifest.entrypoints, ["style", "renderer"], "entrypoints");
  for (const key of ["style", "renderer"]) {
    if (
      typeof manifest.entrypoints[key] !== "string" ||
      manifest.entrypoints[key].length === 0
    ) {
      throw new CodexSkinError(
        "E_THEME_ENTRY",
        `Theme entrypoints.${key} is required.`,
      );
    }
  }
  if (manifest.assets !== undefined) {
    if (
      !manifest.assets ||
      typeof manifest.assets !== "object" ||
      Array.isArray(manifest.assets)
    ) {
      throw new CodexSkinError(
        "E_THEME_ASSETS",
        "Theme assets must be an object.",
      );
    }
    for (const [name, relativeName] of Object.entries(manifest.assets)) {
      if (!ASSET_NAME_PATTERN.test(name)) {
        throw new CodexSkinError(
          "E_THEME_ASSET_NAME",
          `Invalid theme asset name: ${name}`,
        );
      }
      if (typeof relativeName !== "string" || relativeName.length === 0) {
        throw new CodexSkinError(
          "E_THEME_ASSET_PATH",
          `Theme asset ${name} must use a relative path.`,
        );
      }
    }
  }
  if (!manifest.compatibility || typeof manifest.compatibility !== "object") {
    throw new CodexSkinError(
      "E_THEME_PLATFORM",
      "Theme compatibility is required.",
    );
  }
  assertKeys(manifest.compatibility, ["platforms", "codex"], "compatibility");
  if (manifest.compatibility.codex !== "desktop-cdp") {
    throw new CodexSkinError(
      "E_THEME_COMPATIBILITY",
      "Theme compatibility.codex must be desktop-cdp.",
    );
  }
  const platforms = manifest.compatibility.platforms;
  if (
    !Array.isArray(platforms) ||
    platforms.length === 0 ||
    platforms.some((item) => !["win32", "darwin"].includes(item))
  ) {
    throw new CodexSkinError(
      "E_THEME_PLATFORM",
      "Theme compatibility.platforms must contain win32 and/or darwin.",
    );
  }
  if (new Set(platforms).size !== platforms.length) {
    throw new CodexSkinError(
      "E_THEME_PLATFORM",
      "Theme compatibility.platforms must not contain duplicates.",
    );
  }
  return manifest;
}

function assertKeys(value, allowed, label) {
  const extras = Object.keys(value).filter((key) => !allowed.includes(key));
  if (extras.length > 0) {
    throw new CodexSkinError(
      "E_THEME_SCHEMA",
      `Unknown ${label} field: ${extras[0]}`,
    );
  }
}

function addHashEntry(hash, name, content) {
  const bytes = Buffer.isBuffer(content)
    ? content
    : Buffer.from(content, "utf8");
  hash.update(name, "utf8");
  hash.update("\0");
  hash.update(String(bytes.length), "ascii");
  hash.update("\0");
  hash.update(bytes);
  hash.update("\0");
}

function validateImageSignature(data, extension, name) {
  const valid =
    extension === ".png"
      ? data.length >= 8 &&
        data
          .subarray(0, 8)
          .equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))
      : extension === ".jpg"
        ? data.length >= 3 &&
          data[0] === 0xff &&
          data[1] === 0xd8 &&
          data[2] === 0xff
        : data.length >= 12 &&
          data.subarray(0, 4).toString("ascii") === "RIFF" &&
          data.subarray(8, 12).toString("ascii") === "WEBP";
  if (!valid)
    throw new CodexSkinError(
      "E_THEME_ASSET_MAGIC",
      `Theme asset ${name} does not match its file extension.`,
    );
}

function canonicalJson(value) {
  if (Array.isArray(value)) return `[${value.map(canonicalJson).join(",")}]`;
  if (value && typeof value === "object") {
    return `{${Object.keys(value)
      .sort()
      .map((key) => `${JSON.stringify(key)}:${canonicalJson(value[key])}`)
      .join(",")}}`;
  }
  return JSON.stringify(value);
}

function deepFreeze(value) {
  if (value && typeof value === "object" && !Object.isFrozen(value)) {
    Object.freeze(value);
    for (const child of Object.values(value)) deepFreeze(child);
  }
  return value;
}
