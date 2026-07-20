import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import { readFile } from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { spawnSync } from "node:child_process";
import test from "node:test";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const repository = path.resolve(here, "..", "..");

test("platform launchers preserve the signed app and use loopback CDP", async () => {
  const windows = await readFile(
    path.join(repository, "windows", "CodexSkin.psm1"),
    "utf8",
  );
  const macos = await readFile(
    path.join(repository, "macos", "codex-skin"),
    "utf8",
  );

  assert.match(windows, /Get-AppxPackage/);
  assert.match(windows, /OpenAI\.Codex_2p2nqsd0c76g0/);
  assert.match(windows, /IApplicationActivationManager/);
  assert.match(windows, /--remote-debugging-address=127\.0\.0\.1/);
  assert.match(macos, /EXPECTED_BUNDLE_ID="com\.openai\.codex"/);
  assert.match(macos, /EXPECTED_TEAM_ID="2DC432GLL2"/);
  assert.match(macos, /ELECTRON_RUN_AS_NODE=1/);
  assert.match(macos, /\/usr\/bin\/codesign --verify --deep --strict/);
  assert.doesNotMatch(
    macos,
    /\b(?:cp|mv|rm)\b[^\n]*\/Applications\/(?:ChatGPT|Codex)\.app/,
  );
});

test(
  "platform lifecycle passes isolated install and integrity fixtures",
  { timeout: 300_000 },
  () => {
    let result;
    if (process.platform === "win32") {
      const windowsScratch = existsSync("D:\\Codex\\_tmp")
        ? "D:\\Codex\\_tmp"
        : os.tmpdir();
      const systemRoot = process.env.SystemRoot ?? "C:\\Windows";
      const powershell = path.join(
        systemRoot,
        "System32",
        "WindowsPowerShell",
        "v1.0",
        "powershell.exe",
      );
      result = spawnSync(
        powershell,
        [
          "-NoLogo",
          "-NoProfile",
          "-NonInteractive",
          "-ExecutionPolicy",
          "Bypass",
          "-File",
          path.join(here, "run.ps1"),
          "-ScratchRoot",
          windowsScratch,
        ],
        { cwd: repository, encoding: "utf8", timeout: 280_000 },
      );
    } else {
      result = spawnSync("bash", [path.join(here, "run.sh")], {
        cwd: repository,
        encoding: "utf8",
        timeout: 280_000,
        env: {
          ...process.env,
          CODEX_SKIN_SCRATCH_ROOT: os.tmpdir(),
          CODEX_SKIN_PLATFORM_TEST: "1",
        },
      });
    }

    assert.equal(result.error, undefined, result.error?.stack);
    assert.equal(
      result.status,
      0,
      `stdout:\n${result.stdout}\nstderr:\n${result.stderr}`,
    );
    assert.match(result.stdout, /"ok":true/);
  },
);
