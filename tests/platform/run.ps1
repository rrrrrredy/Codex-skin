#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$ScratchRoot = 'D:\Codex\_tmp'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$modulePath = Join-Path $repoRoot 'windows\CodexSkin.psm1'
$failures = [System.Collections.Generic.List[string]]::new()
$passes = [System.Collections.Generic.List[string]]::new()

function Assert-True {
    param([bool]$Condition, [string]$Name, [string]$Detail = '')
    if ($Condition) { $passes.Add($Name) }
    else {
        $failure = if ($Detail) { "$Name`: $Detail" } else { $Name }
        $failures.Add($failure)
    }
}

function Parse-PowerShellFile {
    param([string]$Path)
    $tokens = $null
    $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tokens, [ref]$errors) | Out-Null
    @($errors)
}

foreach ($relative in @('install.ps1', 'windows\codex-skin.ps1', 'windows\CodexSkin.psm1')) {
    $path = Join-Path $repoRoot $relative
    $parseErrors = Parse-PowerShellFile -Path $path
    Assert-True ($parseErrors.Count -eq 0) "PowerShell syntax: $relative" (($parseErrors | ForEach-Object Message) -join '; ')
}

$macScript = Get-Content -LiteralPath (Join-Path $repoRoot 'macos\codex-skin') -Raw -Encoding UTF8
foreach ($required in @(
    'EXPECTED_BUNDLE_ID="com.openai.codex"',
    'EXPECTED_TEAM_ID="2DC432GLL2"',
    'ELECTRON_RUN_AS_NODE=1',
    '--remote-debugging-address=127.0.0.1',
    '/usr/bin/codesign --verify --deep --strict',
    'PURGE-CODEX-QQ-SKIN'
)) {
    Assert-True $macScript.Contains($required) "macOS contract: $required"
}
Assert-True (-not ($macScript -match '(?m)\b(cp|mv|rm)\b[^\r\n]*?/Applications/Codex\.app')) 'macOS never mutates Codex.app'

Import-Module $modulePath -Force
[System.IO.Directory]::CreateDirectory($ScratchRoot) | Out-Null
$testRoot = Join-Path $ScratchRoot ('codex-skin-platform-{0}' -f [Guid]::NewGuid().ToString('N'))
$source = Join-Path $testRoot 'source'
$installRoot = Join-Path $testRoot 'CodexQQSkin'
$dryRunRoot = Join-Path $testRoot 'dry-run\CodexQQSkin'
$fixtureApp = Join-Path $testRoot 'fixture-appx'

try {
    $fixtureFiles = [ordered]@{
        'install.ps1' = 'Write-Output ''{"ok":true,"fixture_launcher":true}'''
        'windows\codex-skin.ps1' = '# fixture'
        'windows\CodexSkin.psm1' = '# fixture'
        'core\cdp-client.mjs' = 'export const fixture = true;'
        'core\cli.mjs' = 'console.log(JSON.stringify({ok:true}));'
        'core\discovery.mjs' = 'export const fixture = true;'
        'core\errors.mjs' = 'export class FixtureError extends Error {}'
        'core\index.mjs' = 'export const fixture = true;'
        'core\injection.mjs' = 'export const fixture = true;'
        'core\security.mjs' = 'export const fixture = true;'
        'core\session.mjs' = 'export const fixture = true;'
        'core\surface.mjs' = 'export const fixture = true;'
        'core\theme-loader.mjs' = 'export const fixture = true;'
        'core\websocket.mjs' = 'export const fixture = true;'
        'themes\qq-2006\theme.json' = '{"id":"qq-2006"}'
        'themes\qq-2006\skin.css' = ':root { color: blue; }'
        'themes\qq-2006\renderer.js' = 'export const fixture = true;'
        'themes\qq-2006\assets\codex-blue.png' = 'fixture-blue'
        'themes\qq-2006\assets\developer-avatar.png' = 'fixture-avatar'
    }
    foreach ($entry in $fixtureFiles.GetEnumerator()) {
        $path = Join-Path $source $entry.Key
        [System.IO.Directory]::CreateDirectory((Split-Path -Parent $path)) | Out-Null
        [System.IO.File]::WriteAllText($path, $entry.Value, [System.Text.UTF8Encoding]::new($false))
    }

    [System.IO.Directory]::CreateDirectory($fixtureApp) | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures\AppxManifest.xml') -Destination (Join-Path $fixtureApp 'AppxManifest.xml')
    [System.IO.File]::WriteAllText((Join-Path $fixtureApp 'Codex.exe'), 'fixture', [System.Text.UTF8Encoding]::new($false))

    $digest1 = Get-ManagedTreeDigest -SourceRoot $source
    $digest2 = Get-ManagedTreeDigest -SourceRoot $source
    Assert-True ($digest1.tree_sha256 -eq $digest2.tree_sha256) 'tree digest is deterministic'
    Assert-True ($digest1.files.Count -eq $fixtureFiles.Count) 'tree digest covers all fixture files'

    $freshDoctor = Invoke-CodexSkinCommand -Command doctor -InstallRoot $dryRunRoot -DryRun -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True $freshDoctor.ok 'doctor treats a fresh managed release as optional when the Appx identity is verified'

    $dry = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $dryRunRoot -DryRun
    Assert-True ($dry.ok -and $dry.dry_run) 'install dry-run returns a plan'
    Assert-True (-not (Test-Path -LiteralPath $dryRunRoot)) 'install dry-run performs zero writes'

    $hostExecutable = (Get-Process -Id $PID).Path
    $module = Get-Module CodexSkin
    $listenerOwned = & $module {
        param($FixturePort, $FixturePid, $ExpectedExecutable)
        $script:FixtureListenerPid = $FixturePid
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $LocalPort; OwningProcess = $script:FixtureListenerPid }
        }
        try { Test-CdpLoopbackBinding -Port $FixturePort -ExpectedExecutable $ExpectedExecutable }
        finally { Remove-Item Function:Get-NetTCPConnection -Force; Remove-Variable FixtureListenerPid -Scope Script -ErrorAction SilentlyContinue }
    } 19229 $PID $hostExecutable
    Assert-True $listenerOwned.confirmed 'listener reuse requires loopback plus the expected executable owner'
    $listenerRejected = & $module {
        param($FixturePort, $FixturePid, $UnexpectedExecutable)
        $script:FixtureListenerPid = $FixturePid
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $LocalPort; OwningProcess = $script:FixtureListenerPid }
        }
        try { Test-CdpLoopbackBinding -Port $FixturePort -ExpectedExecutable $UnexpectedExecutable }
        finally { Remove-Item Function:Get-NetTCPConnection -Force; Remove-Variable FixtureListenerPid -Scope Script -ErrorAction SilentlyContinue }
    } 19229 $PID (Join-Path $testRoot 'not-the-owner.exe')
    Assert-True (-not $listenerRejected.confirmed) 'listener reuse rejects a PID owned by another executable'

    $sessionFixture = Join-Path $testRoot 'session-active.json'
    [System.IO.File]::WriteAllText($sessionFixture, '{"state":"applied","port":9229,"injection":{"scriptIdentifier":"fixture"}}', [System.Text.UTF8Encoding]::new($false))
    $sessionActive = & $module { param($Path) Test-SessionMayBeApplied -Path $Path -Port 9229 } $sessionFixture
    Assert-True $sessionActive 'restore authority includes an applied core session even when platform enabled state is stale'

    $wrapperOutput = @(& $hostExecutable -NoProfile -File (Join-Path $repoRoot 'install.ps1') install --dry-run --no-launch --source-root $source --install-root $dryRunRoot)
    $wrapperExit = $LASTEXITCODE
    $wrapperResult = ($wrapperOutput -join "`n") | ConvertFrom-Json
    Assert-True ($wrapperExit -eq 0 -and $wrapperResult.ok -and $wrapperResult.dry_run) 'Windows public entrypoint accepts portable double-dash flags'
    Assert-True (-not (Test-Path -LiteralPath $dryRunRoot)) 'Windows public entrypoint dry-run performs zero writes'

    $installed1 = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $installRoot -NoLaunch
    $installed2 = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $installRoot -NoLaunch
    Assert-True ($installed1.release_path -eq $installed2.release_path) 'repeat install is idempotent'
    Assert-True ((Test-Path -LiteralPath $installed1.launcher -PathType Leaf) -and (Test-Path -LiteralPath $installed1.shortcut -PathType Leaf)) 'install creates owned Windows launcher entries'
    Assert-True ($installed1.tree_sha256 -eq $digest1.tree_sha256) 'install records the source tree digest'
    $verified = Invoke-CodexSkinCommand -Command verify -InstallRoot $installRoot
    Assert-True ($verified.ok -and $verified.checked_files -eq $fixtureFiles.Count) 'verify checks the installed release'
    $launcherResult = @(& $installed1.launcher verify) -join "`n"
    Assert-True (($launcherResult | ConvertFrom-Json).fixture_launcher) 'installed launcher verifies and executes its managed entrypoint'

    $tampered = Join-Path $installed1.release_path 'themes\qq-2006\skin.css'
    [System.IO.File]::AppendAllText($tampered, 'tampered', [System.Text.UTF8Encoding]::new($false))
    $tamperResult = Invoke-CodexSkinCommand -Command verify -InstallRoot $installRoot
    Assert-True (-not $tamperResult.ok) 'verify rejects a tampered managed file'
    $repaired = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $installRoot -NoLaunch
    $repairVerify = Invoke-CodexSkinCommand -Command verify -InstallRoot $installRoot
    Assert-True ($repairVerify.ok -and $repaired.release_path -eq $installed1.release_path) 'install atomically repairs a corrupt release'
    $quarantineCount = @(Get-ChildItem -LiteralPath (Split-Path -Parent $installed1.release_path) -Directory -Filter '*.corrupt-*').Count
    Assert-True ($quarantineCount -eq 1) 'corrupt release is quarantined before replacement'
    [System.IO.File]::WriteAllText((Join-Path $repaired.release_path 'unexpected.txt'), 'unexpected', [System.Text.UTF8Encoding]::new($false))
    $extraResult = Invoke-CodexSkinCommand -Command verify -InstallRoot $installRoot
    Assert-True (-not $extraResult.ok) 'verify rejects unexpected unmanaged files'
    Remove-Item -LiteralPath (Join-Path $repaired.release_path 'unexpected.txt') -Force

    $app = Resolve-CodexManifestInfo -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True ($app.aumid -eq 'OpenAI.Codex_fixture!Codex') 'Appx manifest resolves the exact AUMID'
    Assert-True ($app.executable -eq (Join-Path $fixtureApp 'Codex.exe')) 'Appx manifest resolves the packaged executable'

    $startPlan = Invoke-CodexSkinCommand -Command start -InstallRoot $installRoot -DryRun -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True ($startPlan.ok -and $startPlan.dry_run -and $startPlan.bind_address -eq '127.0.0.1') 'start dry-run uses loopback and does not activate'
    $doctor = Invoke-CodexSkinCommand -Command doctor -InstallRoot $installRoot -DryRun -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True $doctor.ok 'doctor accepts a verified Appx fixture and managed release'
    $purgePlan = Invoke-CodexSkinCommand -Command purge -InstallRoot $installRoot -DryRun
    Assert-True ($purgePlan.ok -and (Test-Path -LiteralPath $installRoot)) 'purge dry-run does not remove state'

    $confirmationRejected = $false
    try { Invoke-CodexSkinCommand -Command purge -InstallRoot $installRoot -Yes -Confirm 'wrong phrase' | Out-Null }
    catch { $confirmationRejected = $true }
    Assert-True $confirmationRejected 'purge rejects incomplete/non-matching confirmation'
    Assert-True (Test-Path -LiteralPath $installRoot) 'rejected purge leaves state intact'

    [System.IO.File]::AppendAllText((Join-Path $repaired.release_path 'core\errors.mjs'), 'corrupt-before-uninstall', [System.Text.UTF8Encoding]::new($false))
    $uninstalled = Invoke-CodexSkinCommand -Command uninstall -InstallRoot $installRoot -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True ($uninstalled.ok -and -not (Test-Path -LiteralPath (Join-Path $installRoot 'engine'))) 'uninstall removes only the managed engine'
    Assert-True $uninstalled.restore.skipped_corrupt_core 'uninstall never executes a corrupt core after confirming CDP is absent'
    Assert-True ((-not (Test-Path -LiteralPath $installed1.launcher)) -and (-not (Test-Path -LiteralPath $installed1.shortcut))) 'uninstall removes owned Windows launcher entries'
    Assert-True (Test-Path -LiteralPath (Join-Path $installRoot 'install-state.json')) 'uninstall retains diagnostic state'
    $postUninstallDoctor = Invoke-CodexSkinCommand -Command doctor -InstallRoot $installRoot -DryRun -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True $postUninstallDoctor.ok 'doctor treats a valid installed:false diagnostic state as optional'
    $purged = Invoke-CodexSkinCommand -Command purge -InstallRoot $installRoot -Yes -Confirm 'PURGE-CODEX-QQ-SKIN'
    Assert-True ($purged.ok -and -not (Test-Path -LiteralPath $installRoot)) 'purge removes state after both confirmations'
}
finally {
    if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
}

$result = [ordered]@{
    ok       = ($failures.Count -eq 0)
    passed   = $passes.Count
    failed   = $failures.Count
    failures = @($failures)
}
$result | ConvertTo-Json -Depth 5 -Compress
if ($failures.Count -gt 0) { exit 1 }
