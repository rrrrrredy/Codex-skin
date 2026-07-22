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
  const publicWindowsEntrypoint = await readFile(
    path.join(repository, "install.ps1"),
    "utf8",
  );
  const directWindowsEntrypoint = await readFile(
    path.join(repository, "windows", "codex-skin.ps1"),
    "utf8",
  );
  const installFunction = windows.slice(
    windows.indexOf("function Invoke-InstallCommand"),
    windows.indexOf("function Invoke-StartCommand"),
  );

  assert.match(windows, /Get-AppxPackage/);
  assert.match(windows, /OpenAI\.Codex_2p2nqsd0c76g0/);
  assert.match(windows, /CertifiedPackageVersions = @\('26\.715\.4045\.0'\)/);
  assert.match(windows, /version_certified/);
  assert.match(windows, /Runtime Codex DOM fingerprinting/);
  assert.match(windows, /live_identity_receipt/);
  assert.match(windows, /listener_responding/);
  assert.match(windows, /listener_present/);
  assert.match(windows, /Get-NetTCPConnection -State Listen -ErrorAction Stop/);
  assert.doesNotMatch(windows, /Get-NetTCPConnection -State Listen -LocalPort/);
  assert.match(windows, /\$postBinding = Test-CdpLoopbackBinding/);
  assert.match(windows, /cdp_state/);
  assert.match(
    windows,
    /port is occupied or cannot be proven inactive; start will fail closed/,
  );
  assert.match(windows, /cdp_trusted/);
  assert.match(windows, /resources\\app\.asar/);
  assert.match(windows, /--trusted-file-root/);
  assert.match(windows, /outside the package install location/);
  assert.match(windows, /ManagedRuntimeFiles/);
  assert.match(windows, /core\\document-policy\.mjs/);
  assert.doesNotMatch(windows, /core\\index\.mjs/);
  assert.doesNotMatch(windows, /Unsupported Codex package version/);
  assert.match(windows, /CODEX_SKIN_PLATFORM_TEST_ROOT/);
  assert.match(windows, /Fixture mode forbids live start/);
  assert.match(windows, /real package families are forbidden in test mode/);
  assert.match(windows, /IApplicationActivationManager/);
  assert.match(windows, /--remote-debugging-address=127\.0\.0\.1/);
  assert.match(windows, /Install never starts Codex/);
  assert.match(installFunction, /launched = \$false/);
  assert.doesNotMatch(installFunction, /\$Launch|Invoke-StartCommand/);
  assert.match(
    publicWindowsEntrypoint,
    /Write-UsageError 'install never starts Codex/,
  );
  assert.match(directWindowsEntrypoint, /code\s*=\s*'usage'/);
  assert.doesNotMatch(windows, /launched = \$true/);
  assert.match(macos, /EXPECTED_BUNDLE_ID="com\.openai\.codex"/);
  assert.match(macos, /EXPECTED_TEAM_ID="2DC432GLL2"/);
  assert.match(macos, /CERTIFIED_APP_VERSIONS=\("26\.715\.4045"\)/);
  assert.match(macos, /ELECTRON_RUN_AS_NODE=1/);
  assert.match(macos, /\/usr\/bin\/codesign --verify --deep --strict/);
  assert.match(macos, /\/usr\/sbin\/spctl --assess --type execute --verbose=4/);
  assert.match(macos, /\/usr\/bin\/plutil -lint/);
  assert.match(macos, /version_certified/);
  assert.match(macos, /--trusted-file-root/);
  assert.match(macos, /Contents\/Resources\/app\.asar/);
  assert.doesNotMatch(macos, /Unsupported Codex app version/);
  assert.doesNotMatch(macos, /Refusing to guess compatibility/);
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
