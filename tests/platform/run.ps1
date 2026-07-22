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
    'CERTIFIED_APP_VERSIONS=()',
    'ELECTRON_RUN_AS_NODE=1',
    '--remote-debugging-address=127.0.0.1',
    '/usr/bin/codesign --verify --deep --strict',
    '/usr/sbin/spctl --assess --type execute --verbose=4',
    '/usr/bin/plutil -lint',
    'PURGE-CODEX-QQ-SKIN'
)) {
    Assert-True $macScript.Contains($required) "macOS contract: $required"
}
Assert-True (-not ($macScript -match '(?m)\b(cp|mv|rm)\b[^\r\n]*?/Applications/Codex\.app')) 'macOS never mutates Codex.app'
Assert-True (-not $macScript.Contains('Unsupported Codex app version')) 'macOS treats untested app versions as advisory'
Assert-True ($macScript.Contains('app_ambiguous')) 'macOS refuses to guess when multiple canonical app bundles exist'
Assert-True (-not $macScript.Contains('Refusing to guess compatibility')) 'macOS leaves runtime compatibility to fail-closed DOM verification'
Assert-True ($macScript.Contains('CDP_PROBE_STATE="ready"')) 'macOS reports the same ready/absent/untrusted CDP states as Windows'
Assert-True (-not $macScript.Contains('CDP_PROBE_STATE="trusted"')) 'macOS does not expose a platform-specific trusted CDP state name'

Import-Module $modulePath -Force
$module = Get-Module CodexSkin

function Invoke-FixtureDoctorWithAbsentCdp {
    param(
        [Parameter(Mandatory)][string]$InstallRoot,
        [Parameter(Mandatory)][string]$ManifestPath,
        [Parameter(Mandatory)][string]$PackageFamilyName,
        [int]$Port = 19238
    )
    & $module {
        param($FixtureRoot, $FixtureManifest, $FixtureFamily, $FixturePort)
        function Invoke-WebRequest {
            param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing)
            throw [System.Net.Sockets.SocketException]::new(10061)
        }
        function Get-NetTCPConnection { param($State, $LocalPort, $ErrorAction); @() }
        try {
            Invoke-CodexSkinCommand -Command doctor -InstallRoot $FixtureRoot -Port $FixturePort -DryRun -AppxManifestPath $FixtureManifest -PackageFamilyName $FixtureFamily
        }
        finally {
            Remove-Item Function:Invoke-WebRequest -Force
            Remove-Item Function:Get-NetTCPConnection -Force
        }
    } $InstallRoot $ManifestPath $PackageFamilyName $Port
}

function Invoke-FixtureStatusWithAbsentCdp {
    param(
        [Parameter(Mandatory)][string]$InstallRoot,
        [Parameter(Mandatory)][string]$ManifestPath,
        [Parameter(Mandatory)][string]$PackageFamilyName,
        [int]$Port = 19238
    )
    & $module {
        param($FixtureRoot, $FixtureManifest, $FixtureFamily, $FixturePort)
        function Invoke-WebRequest {
            param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing)
            throw [System.Net.Sockets.SocketException]::new(10061)
        }
        function Get-NetTCPConnection { param($State, $LocalPort, $ErrorAction); @() }
        try {
            Invoke-CodexSkinCommand -Command status -InstallRoot $FixtureRoot -Port $FixturePort -AppxManifestPath $FixtureManifest -PackageFamilyName $FixtureFamily
        }
        finally {
            Remove-Item Function:Invoke-WebRequest -Force
            Remove-Item Function:Get-NetTCPConnection -Force
        }
    } $InstallRoot $ManifestPath $PackageFamilyName $Port
}

function Invoke-FixtureCleanupWithAbsentCdp {
    param(
        [Parameter(Mandatory)][ValidateSet('restore', 'uninstall')][string]$Command,
        [Parameter(Mandatory)][string]$InstallRoot,
        [Parameter(Mandatory)][string]$ManifestPath,
        [Parameter(Mandatory)][string]$PackageFamilyName,
        [int]$Port = 9229,
        [switch]$DryRun
    )
    & $module {
        param($FixtureCommand, $FixtureRoot, $FixtureManifest, $FixtureFamily, $FixturePort, $FixtureDryRun)
        function Invoke-WebRequest {
            param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing)
            throw [System.Net.Sockets.SocketException]::new(10061)
        }
        function Get-NetTCPConnection { param($State, $LocalPort, $ErrorAction); @() }
        try {
            Invoke-CodexSkinCommand -Command $FixtureCommand -InstallRoot $FixtureRoot -Port $FixturePort -DryRun:$FixtureDryRun -AppxManifestPath $FixtureManifest -PackageFamilyName $FixtureFamily
        }
        finally {
            Remove-Item Function:Invoke-WebRequest -Force
            Remove-Item Function:Get-NetTCPConnection -Force
        }
    } $Command $InstallRoot $ManifestPath $PackageFamilyName $Port ([bool]$DryRun)
}

function Invoke-FixtureCleanupWithTrustedCdp {
    param(
        [Parameter(Mandatory)][ValidateSet('restore', 'uninstall')][string]$Command,
        [Parameter(Mandatory)][string]$InstallRoot,
        [Parameter(Mandatory)][string]$ManifestPath,
        [Parameter(Mandatory)][string]$PackageFamilyName,
        [int]$Port = 9229
    )
    & $module {
        param($FixtureCommand, $FixtureRoot, $FixtureManifest, $FixtureFamily, $FixturePort)
        $script:CodexSkinFixtureTrustedPort = $FixturePort
        $script:CodexSkinFixtureTrustedExecutable = Join-Path (Split-Path -Parent $FixtureManifest) 'Codex.exe'
        function Invoke-WebRequest {
            param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing)
            $body = [pscustomobject]@{
                webSocketDebuggerUrl = "ws://127.0.0.1:$script:CodexSkinFixtureTrustedPort/devtools/browser/fixture"
                Browser = 'fixture-browser'
            }
            [pscustomobject]@{ Content = ($body | ConvertTo-Json -Compress) }
        }
        function Get-NetTCPConnection {
            param($State, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $script:CodexSkinFixtureTrustedPort; OwningProcess = 4242 }
        }
        function Get-Process {
            param($Id, $ErrorAction)
            [pscustomobject]@{ Path = $script:CodexSkinFixtureTrustedExecutable }
        }
        try {
            Invoke-CodexSkinCommand -Command $FixtureCommand -InstallRoot $FixtureRoot -Port $FixturePort -AppxManifestPath $FixtureManifest -PackageFamilyName $FixtureFamily
        }
        finally {
            Remove-Item Function:Invoke-WebRequest -Force
            Remove-Item Function:Get-NetTCPConnection -Force
            Remove-Item Function:Get-Process -Force
            Remove-Variable CodexSkinFixtureTrustedPort -Scope Script -ErrorAction SilentlyContinue
            Remove-Variable CodexSkinFixtureTrustedExecutable -Scope Script -ErrorAction SilentlyContinue
        }
    } $Command $InstallRoot $ManifestPath $PackageFamilyName $Port
}

function Invoke-FixturePurgeWithCdpState {
    param(
        [Parameter(Mandatory)][ValidateSet('absent', 'ready', 'untrusted')][string]$CdpState,
        [Parameter(Mandatory)][string]$InstallRoot,
        [switch]$DryRun,
        [switch]$Yes,
        [string]$Confirm
    )
    & $module {
        param($FixtureCdpState, $FixtureRoot, $FixtureDryRun, $FixtureYes, $FixtureConfirm)
        $script:CodexSkinFixturePurgeCdpState = $FixtureCdpState
        $script:CodexSkinFixturePurgeRoot = $FixtureRoot
        function Invoke-WebRequest {
            param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing)
            if ($script:CodexSkinFixturePurgeCdpState -eq 'absent') {
                throw [System.Net.Sockets.SocketException]::new(10061)
            }
            [pscustomobject]@{ Content = '{"webSocketDebuggerUrl":"ws://127.0.0.1:9229/devtools/browser/fixture","Browser":"fixture-browser"}' }
        }
        function Get-NetTCPConnection {
            param($State, $ErrorAction)
            if ($script:CodexSkinFixturePurgeCdpState -eq 'absent') { return @() }
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = 9229; OwningProcess = 4242 }
        }
        function Get-Process {
            param($Id, $ErrorAction)
            $fixtureState = Get-InstallState -Layout (Get-CodexSkinLayout -InstallRoot $script:CodexSkinFixturePurgeRoot)
            $expected = if ($fixtureState -and $fixtureState.PSObject.Properties['executable']) { [string]$fixtureState.executable } else { 'C:\fixture\Codex.exe' }
            if ($script:CodexSkinFixturePurgeCdpState -eq 'ready') { return [pscustomobject]@{ Path = $expected } }
            return [pscustomobject]@{ Path = 'C:\fixture\NotCodex.exe' }
        }
        try {
            Invoke-CodexSkinCommand -Command purge -InstallRoot $FixtureRoot -DryRun:$FixtureDryRun -Yes:$FixtureYes -Confirm $FixtureConfirm
        }
        finally {
            Remove-Item Function:Invoke-WebRequest -Force
            Remove-Item Function:Get-NetTCPConnection -Force
            Remove-Item Function:Get-Process -Force
            Remove-Variable CodexSkinFixturePurgeCdpState -Scope Script -ErrorAction SilentlyContinue
            Remove-Variable CodexSkinFixturePurgeRoot -Scope Script -ErrorAction SilentlyContinue
        }
    } $CdpState $InstallRoot ([bool]$DryRun) ([bool]$Yes) $Confirm
}

function Write-FixtureActiveSession {
    param(
        [Parameter(Mandatory)][string]$Path,
        [int]$Port = 9229
    )
    $timestamp = '2026-07-22T00:00:00.000Z'
    $session = [ordered]@{
        schemaVersion = 1; sessionId = [Guid]::NewGuid().ToString(); command = 'apply'; state = 'applied'; platform = 'win32'; port = $Port
        target = [ordered]@{
            id = 'fixture-target'; type = 'page'; title = 'fixture'; url = 'https://chatgpt.com/codex'
            webSocketDebuggerUrl = "ws://127.0.0.1:$Port/devtools/page/fixture"
        }
        theme = [ordered]@{ id = 'qq-2006'; name = 'fixture'; version = '1.0.0'; sha256 = ('d' * 64); root = 'fixture-theme-root' }
        injection = [ordered]@{ scriptIdentifier = 'fixture-script'; appliedAt = $timestamp }
        error = $null; createdAt = $timestamp; updatedAt = $timestamp
    }
    [System.IO.File]::WriteAllText($Path, ($session | ConvertTo-Json -Depth 20), [System.Text.UTF8Encoding]::new($false))
}

[System.IO.Directory]::CreateDirectory($ScratchRoot) | Out-Null
$ScratchRoot = [System.IO.Path]::GetFullPath($ScratchRoot)
$testRoot = Join-Path $ScratchRoot ('codex-skin-platform-{0}' -f [Guid]::NewGuid().ToString('N'))
$source = Join-Path $testRoot 'source'
$installRoot = Join-Path $testRoot 'CodexQQSkin'
$dryRunRoot = Join-Path $testRoot 'dry-run\CodexQQSkin'
$unsafeRoot = Join-Path $testRoot 'unsafe\CodexQQSkin'
$invalidJsonStateRoot = Join-Path $testRoot 'invalid-json-state\CodexQQSkin'
$outsidePointerRoot = Join-Path $testRoot 'outside-pointer\CodexQQSkin'
$enabledMissingPointerRoot = Join-Path $testRoot 'enabled-missing-pointer\CodexQQSkin'
$missingStateRoot = Join-Path $testRoot 'missing-state\CodexQQSkin'
$cleanAbsentRoot = Join-Path $testRoot 'clean-absent\CodexQQSkin'
$enabledCorruptRoot = Join-Path $testRoot 'enabled-corrupt\CodexQQSkin'
$absentRestoreRoot = Join-Path $testRoot 'absent-restore\CodexQQSkin'
$readyMissingSessionRoot = Join-Path $testRoot 'ready-missing-session\CodexQQSkin'
$readyConnectedSessionRoot = Join-Path $testRoot 'ready-connected-session\CodexQQSkin'
$fixtureApp = Join-Path $testRoot 'fixture-appx'
$newVersionFixtureApp = Join-Path $testRoot 'new-version-fixture-appx'
$invalidVersionFixtureApp = Join-Path $testRoot 'invalid-version-fixture-appx'
$fakeIdentityFixtureApp = Join-Path $testRoot 'fake-identity-fixture-appx'
$oldPlatformTest = $env:CODEX_SKIN_PLATFORM_TEST
$oldPlatformTestRoot = $env:CODEX_SKIN_PLATFORM_TEST_ROOT
$oldTemp = $env:TEMP
$oldTmp = $env:TMP
$env:TEMP = $ScratchRoot
$env:TMP = $ScratchRoot
$env:CODEX_SKIN_PLATFORM_TEST = '1'
$env:CODEX_SKIN_PLATFORM_TEST_ROOT = $testRoot

try {
    $fixtureFiles = [ordered]@{
        'install.ps1' = 'Write-Output ''{"ok":true,"fixture_launcher":true}'''
        'windows\codex-skin.ps1' = '# fixture'
        'windows\CodexSkin.psm1' = '# fixture'
        'core\cdp-client.mjs' = 'export const fixture = true;'
        'core\cli.mjs' = 'console.log(JSON.stringify({ok:true}));'
        'core\discovery.mjs' = 'export const fixture = true;'
        'core\document-policy.mjs' = 'export const fixture = true;'
        'core\errors.mjs' = 'export class FixtureError extends Error {}'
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
    $excludedFixtureFiles = [ordered]@{
        'core\index.mjs' = 'export const previewOnly = true;'
        'docs\README.md' = '# not runtime'
        'docs\screenshots\preview.png' = 'not-runtime-image'
        'tests\platform.test.mjs' = 'not-runtime-test'
        'src\App.tsx' = 'not-runtime-preview'
        'package.json' = '{"private":true}'
    }
    foreach ($entry in $excludedFixtureFiles.GetEnumerator()) {
        $path = Join-Path $source $entry.Key
        [System.IO.Directory]::CreateDirectory((Split-Path -Parent $path)) | Out-Null
        [System.IO.File]::WriteAllText($path, $entry.Value, [System.Text.UTF8Encoding]::new($false))
    }

    [System.IO.Directory]::CreateDirectory($fixtureApp) | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'fixtures\AppxManifest.xml') -Destination (Join-Path $fixtureApp 'AppxManifest.xml')
    [System.IO.File]::WriteAllText((Join-Path $fixtureApp 'Codex.exe'), 'fixture', [System.Text.UTF8Encoding]::new($false))
    [System.IO.Directory]::CreateDirectory((Join-Path $fixtureApp 'resources')) | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $fixtureApp 'resources\app.asar'), 'fixture-asar', [System.Text.UTF8Encoding]::new($false))
    [System.IO.Directory]::CreateDirectory($newVersionFixtureApp) | Out-Null
    $newVersionManifest = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'fixtures\AppxManifest.xml') -Raw -Encoding UTF8).Replace('26.715.4045.0', '26.715.7063.0')
    [System.IO.File]::WriteAllText((Join-Path $newVersionFixtureApp 'AppxManifest.xml'), $newVersionManifest, [System.Text.UTF8Encoding]::new($false))
    [System.IO.File]::WriteAllText((Join-Path $newVersionFixtureApp 'Codex.exe'), 'fixture', [System.Text.UTF8Encoding]::new($false))
    [System.IO.Directory]::CreateDirectory($invalidVersionFixtureApp) | Out-Null
    $invalidVersionManifest = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'fixtures\AppxManifest.xml') -Raw -Encoding UTF8).Replace('26.715.4045.0', '26.715.70000.0')
    [System.IO.File]::WriteAllText((Join-Path $invalidVersionFixtureApp 'AppxManifest.xml'), $invalidVersionManifest, [System.Text.UTF8Encoding]::new($false))
    [System.IO.File]::WriteAllText((Join-Path $invalidVersionFixtureApp 'Codex.exe'), 'fixture', [System.Text.UTF8Encoding]::new($false))
    [System.IO.Directory]::CreateDirectory($fakeIdentityFixtureApp) | Out-Null
    $fakeIdentityManifest = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'fixtures\AppxManifest.xml') -Raw -Encoding UTF8).Replace('Name="OpenAI.Codex"', 'Name="OpenAI.NotCodex"')
    [System.IO.File]::WriteAllText((Join-Path $fakeIdentityFixtureApp 'AppxManifest.xml'), $fakeIdentityManifest, [System.Text.UTF8Encoding]::new($false))
    [System.IO.File]::WriteAllText((Join-Path $fakeIdentityFixtureApp 'Codex.exe'), 'fixture', [System.Text.UTF8Encoding]::new($false))

    $savedTestRoot = $env:CODEX_SKIN_PLATFORM_TEST_ROOT
    Remove-Item Env:CODEX_SKIN_PLATFORM_TEST_ROOT
    $missingTestRootRejected = $false
    try {
        Invoke-CodexSkinCommand -Command doctor -InstallRoot $dryRunRoot -DryRun -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null
    }
    catch { $missingTestRootRejected = $_.Exception.Message -match 'explicit absolute scratch root' }
    finally { $env:CODEX_SKIN_PLATFORM_TEST_ROOT = $savedTestRoot }
    Assert-True $missingTestRootRejected 'fixture mode rejects a missing explicit scratch root'

    $outsideLayoutRejected = $false
    try {
        Invoke-CodexSkinCommand -Command doctor -InstallRoot (Join-Path $ScratchRoot 'outside\CodexQQSkin') -DryRun -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null
    }
    catch { $outsideLayoutRejected = $_.Exception.Message -match 'install root must stay inside' }
    Assert-True $outsideLayoutRejected 'fixture mode rejects state and engine paths outside its exact scratch root'

    $outsideSourceRejected = $false
    try {
        Invoke-CodexSkinCommand -Command install -SourceRoot $repoRoot -InstallRoot $dryRunRoot -DryRun -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null
    }
    catch { $outsideSourceRejected = $_.Exception.Message -match 'source root must stay inside' }
    Assert-True $outsideSourceRejected 'fixture mode rejects a source outside its exact scratch root before release work'

    $outsideManifestRejected = $false
    try {
        Invoke-CodexSkinCommand -Command doctor -InstallRoot $dryRunRoot -DryRun -AppxManifestPath (Join-Path $PSScriptRoot 'fixtures\AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null
    }
    catch { $outsideManifestRejected = $_.Exception.Message -match 'Appx manifest must stay inside' }
    Assert-True $outsideManifestRejected 'fixture mode rejects an Appx manifest outside its exact scratch root'

    $realPackageFamilyDoctor = Invoke-CodexSkinCommand -Command doctor -InstallRoot $dryRunRoot -DryRun -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_2p2nqsd0c76g0'
    $realPackageFamilyCheck = @($realPackageFamilyDoctor.checks | Where-Object { $_.name -eq 'codex_appx' })[0]
    Assert-True (-not $realPackageFamilyDoctor.ok -and $realPackageFamilyCheck.detail -match 'real package families are forbidden') 'fixture mode cannot impersonate the real Codex package family'

    $liveFixtureStartRejected = $false
    try {
        Invoke-CodexSkinCommand -Command start -InstallRoot $dryRunRoot -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null
    }
    catch { $liveFixtureStartRejected = $_.Exception.Message -match 'forbids live start' }
    Assert-True $liveFixtureStartRejected 'fixture mode rejects start without --dry-run before any app activation'

    $fixtureLaunchInstallRejected = $false
    try {
        Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $dryRunRoot -Launch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null
    }
    catch { $fixtureLaunchInstallRejected = $_.Exception.Message -match 'Install never starts Codex' }
    Assert-True $fixtureLaunchInstallRejected 'module rejects install -Launch in fixture mode before writing managed state'

    $savedTestModeForLaunch = $env:CODEX_SKIN_PLATFORM_TEST
    $env:CODEX_SKIN_PLATFORM_TEST = '0'
    $productionLaunchInstallRejected = $false
    try {
        Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $dryRunRoot -Launch | Out-Null
    }
    catch { $productionLaunchInstallRejected = $_.Exception.Message -match 'Install never starts Codex' }
    finally { $env:CODEX_SKIN_PLATFORM_TEST = $savedTestModeForLaunch }
    Assert-True $productionLaunchInstallRejected 'module rejects install -Launch in production mode before package discovery or writes'

    $digest1 = Get-ManagedTreeDigest -SourceRoot $source
    $digest2 = Get-ManagedTreeDigest -SourceRoot $source
    Assert-True ($digest1.tree_sha256 -eq $digest2.tree_sha256) 'tree digest is deterministic'
    Assert-True ($digest1.files.Count -eq 19 -and $digest1.files.Count -eq $fixtureFiles.Count) 'tree digest contains only the 19-file runtime closure'
    $managedFixturePaths = @($digest1.files | ForEach-Object { ([string]$_.path).Replace('/', '\') })
    $excludedManagedCount = @($excludedFixtureFiles.Keys | Where-Object { $managedFixturePaths -contains $_ }).Count
    Assert-True ($excludedManagedCount -eq 0) 'tree digest excludes docs, tests, screenshots, preview source, package metadata and non-runtime core exports'

    $freshDoctor = Invoke-FixtureDoctorWithAbsentCdp -InstallRoot $dryRunRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True $freshDoctor.ok 'doctor treats a fresh managed release as optional when the Appx identity is verified'
    $baselineVersionCheck = @($freshDoctor.checks | Where-Object { $_.name -eq 'codex_version' })[0]
    Assert-True ($baselineVersionCheck.ok -and -not $baselineVersionCheck.certified -and $baselineVersionCheck.warning -match 'has not been certified') 'doctor records the fixture Appx version as uncertified'

    $newVersionDoctor = Invoke-FixtureDoctorWithAbsentCdp -InstallRoot $dryRunRoot -ManifestPath (Join-Path $newVersionFixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $newVersionCheck = @($newVersionDoctor.checks | Where-Object { $_.name -eq 'codex_version' })[0]
    Assert-True ($newVersionDoctor.ok -and $newVersionCheck.ok -and -not $newVersionCheck.certified) 'doctor accepts a new official Appx version as uncertified'
    Assert-True ($newVersionCheck.warning -match 'has not been certified' -and $newVersionCheck.warning -match 'fail-closed') 'doctor makes new-version status advisory and explicit'

    $invalidVersionDoctor = Invoke-CodexSkinCommand -Command doctor -InstallRoot $dryRunRoot -DryRun -AppxManifestPath (Join-Path $invalidVersionFixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $invalidVersionCheck = @($invalidVersionDoctor.checks | Where-Object { $_.name -eq 'codex_appx' })[0]
    Assert-True (-not $invalidVersionDoctor.ok -and $invalidVersionCheck.detail -match 'invalid or missing package version') 'doctor rejects an Appx version outside the strict four-part UInt16 format'

    $newVersionDry = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $dryRunRoot -DryRun -AppxManifestPath (Join-Path $newVersionFixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True ($newVersionDry.ok -and -not $newVersionDry.version_certified -and $newVersionDry.warning) 'install dry-run accepts and records an uncertified official Appx version'

    $fakeIdentityDoctor = Invoke-CodexSkinCommand -Command doctor -InstallRoot $dryRunRoot -DryRun -AppxManifestPath (Join-Path $fakeIdentityFixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True (-not $fakeIdentityDoctor.ok) 'doctor still rejects a fake Appx manifest identity'
    $fakeIdentityInstallRejected = $false
    try {
        Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $dryRunRoot -DryRun -AppxManifestPath (Join-Path $fakeIdentityFixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null
    }
    catch { $fakeIdentityInstallRejected = $_.Exception.Message -match 'Unexpected Appx package identity' }
    Assert-True $fakeIdentityInstallRejected 'install still rejects a fake Appx manifest identity'

    $dry = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $dryRunRoot -DryRun -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True ($dry.ok -and $dry.dry_run -and $dry.app_verified -and $dry.package_version -eq '26.715.4045.0') 'install dry-run returns an identity- and version-bound plan'
    Assert-True (-not (Test-Path -LiteralPath $dryRunRoot)) 'install dry-run performs zero writes'

    $hostExecutable = (Get-Process -Id $PID).Path
    function Invoke-WithOfficialStorePackage {
        param(
            [Parameter(Mandatory)][ValidateSet('resolve', 'doctor', 'install', 'start')][string]$Action,
            [Parameter(Mandatory)][string]$InstallLocation,
            [Parameter(Mandatory)][string]$Version,
            [string]$ManagedSource,
            [string]$TargetRoot
        )
        & $module {
            param($FixtureAction, $FixtureInstallLocation, $FixtureVersion, $FixtureSource, $FixtureRoot)
            $oldTestMode = $env:CODEX_SKIN_PLATFORM_TEST
            $env:CODEX_SKIN_PLATFORM_TEST = '0'
            $script:MockAppxInstallLocation = $FixtureInstallLocation
            $script:MockAppxVersion = $FixtureVersion
            function Get-AppxPackage {
                [pscustomobject]@{
                    InstallLocation = $script:MockAppxInstallLocation
                    PackageFamilyName = 'OpenAI.Codex_2p2nqsd0c76g0'
                    PackageFullName = "OpenAI.Codex_$($script:MockAppxVersion)_fixture"
                    SignatureKind = 'Store'
                    Status = 'Ok'
                    Version = $script:MockAppxVersion
                }
            }
            try {
                switch ($FixtureAction) {
                    'resolve' { Resolve-CodexPackageInfo }
                    'doctor' {
                        function Invoke-WebRequest {
                            param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing)
                            throw [System.Net.Sockets.SocketException]::new(10061)
                        }
                        function Get-NetTCPConnection { param($State, $LocalPort, $ErrorAction); @() }
                        try { Invoke-CodexSkinCommand -Command doctor -InstallRoot $FixtureRoot -Port 19238 -DryRun }
                        finally {
                            Remove-Item Function:Invoke-WebRequest -Force
                            Remove-Item Function:Get-NetTCPConnection -Force
                        }
                    }
                    'install' { Invoke-CodexSkinCommand -Command install -SourceRoot $FixtureSource -InstallRoot $FixtureRoot -NoLaunch }
                    'start' { Invoke-CodexSkinCommand -Command start -InstallRoot $FixtureRoot -DryRun }
                }
            }
            finally {
                Remove-Item Function:Get-AppxPackage -Force
                Remove-Variable MockAppxInstallLocation -Scope Script -ErrorAction SilentlyContinue
                Remove-Variable MockAppxVersion -Scope Script -ErrorAction SilentlyContinue
                if ($null -eq $oldTestMode) { Remove-Item Env:CODEX_SKIN_PLATFORM_TEST -ErrorAction SilentlyContinue }
                else { $env:CODEX_SKIN_PLATFORM_TEST = $oldTestMode }
            }
        } $Action $InstallLocation $Version $ManagedSource $TargetRoot
    }
    $newOfficialPackage = Invoke-WithOfficialStorePackage -Action resolve -InstallLocation $newVersionFixtureApp -Version '26.715.7063.0'
    Assert-True ($newOfficialPackage.signature_kind -eq 'Store' -and $newOfficialPackage.package_status -eq 'Ok' -and -not $newOfficialPackage.version_certified) 'strict production package discovery accepts a new official Store/Ok version as uncertified'
    $identityReceipt = & $module { param($Package) New-CodexIdentityReceipt -Package $Package -VerifiedAt '2026-07-21T00:00:00Z' } $newOfficialPackage
    $requiredReceiptFields = @('package_name', 'package_family_name', 'signature_kind', 'package_status', 'application_id', 'aumid', 'executable', 'install_location', 'manifest_path', 'package_version', 'version_certified', 'warning', 'verified_at')
    $missingReceiptFields = @($requiredReceiptFields | Where-Object { -not $identityReceipt.PSObject.Properties[$_] })
    Assert-True ($missingReceiptFields.Count -eq 0 -and $identityReceipt.verified_at -eq '2026-07-21T00:00:00Z') 'live identity receipt contains the complete timestamped package identity snapshot'
    $newOfficialDoctor = Invoke-WithOfficialStorePackage -Action doctor -InstallLocation $newVersionFixtureApp -Version '26.715.7063.0' -TargetRoot $dryRunRoot
    Assert-True ($newOfficialDoctor.ok -and -not (@($newOfficialDoctor.checks | Where-Object { $_.name -eq 'codex_version' })[0].certified)) 'production doctor accepts a new official Store/Ok version with an advisory'
    $badStoreSignature = & $module {
        param($InstallLocation)
        $script:MockAppxInstallLocation = $InstallLocation
        function Get-AppxPackage {
            [pscustomobject]@{
                InstallLocation = $script:MockAppxInstallLocation
                PackageFamilyName = 'OpenAI.Codex_2p2nqsd0c76g0'
                PackageFullName = 'OpenAI.Codex_fixture'
                SignatureKind = 'Developer'
                Status = 'Ok'
                Version = '26.715.7063.0'
            }
        }
        try { Resolve-CodexPackageInfo | Out-Null; return $null }
        catch { return $_.Exception.Message }
        finally { Remove-Item Function:Get-AppxPackage -Force; Remove-Variable MockAppxInstallLocation -Scope Script -ErrorAction SilentlyContinue }
    } $newVersionFixtureApp
    Assert-True ($badStoreSignature -match 'SignatureKind=Developer') 'package discovery rejects a non-Store signature even for a valid new version'
    $badStoreStatus = & $module {
        param($InstallLocation)
        $script:MockAppxInstallLocation = $InstallLocation
        function Get-AppxPackage {
            [pscustomobject]@{
                InstallLocation = $script:MockAppxInstallLocation
                PackageFamilyName = 'OpenAI.Codex_2p2nqsd0c76g0'
                PackageFullName = 'OpenAI.Codex_fixture'
                SignatureKind = 'Store'
                Status = 'Error'
                Version = '26.715.7063.0'
            }
        }
        try { Resolve-CodexPackageInfo | Out-Null; return $null }
        catch { return $_.Exception.Message }
        finally { Remove-Item Function:Get-AppxPackage -Force; Remove-Variable MockAppxInstallLocation -Scope Script -ErrorAction SilentlyContinue }
    } $newVersionFixtureApp
    Assert-True ($badStoreStatus -match 'Status=Error') 'package discovery rejects a non-Ok Store package even for a valid new version'
    $packageVersionMismatch = & $module {
        param($InstallLocation)
        $script:MockAppxInstallLocation = $InstallLocation
        function Get-AppxPackage {
            [pscustomobject]@{
                InstallLocation = $script:MockAppxInstallLocation
                PackageFamilyName = 'OpenAI.Codex_2p2nqsd0c76g0'
                PackageFullName = 'OpenAI.Codex_fixture'
                SignatureKind = 'Store'
                Status = 'Ok'
                Version = '26.715.7064.0'
            }
        }
        try { Resolve-CodexPackageInfo | Out-Null; return $null }
        catch { return $_.Exception.Message }
        finally { Remove-Item Function:Get-AppxPackage -Force; Remove-Variable MockAppxInstallLocation -Scope Script -ErrorAction SilentlyContinue }
    } $newVersionFixtureApp
    Assert-True ($packageVersionMismatch -match 'does not match manifest version') 'package discovery rejects a package-manager and manifest version mismatch'
    $badPackageFamily = & $module {
        param($InstallLocation)
        $script:MockAppxInstallLocation = $InstallLocation
        function Get-AppxPackage {
            [pscustomobject]@{
                InstallLocation = $script:MockAppxInstallLocation
                PackageFamilyName = 'OpenAI.Codex_impostor'
                PackageFullName = 'OpenAI.Codex_impostor'
                SignatureKind = 'Store'
                Status = 'Ok'
                Version = '26.715.7063.0'
            }
        }
        try { Resolve-CodexPackageInfo | Out-Null; return $null }
        catch { return $_.Exception.Message }
        finally { Remove-Item Function:Get-AppxPackage -Force; Remove-Variable MockAppxInstallLocation -Scope Script -ErrorAction SilentlyContinue }
    } $newVersionFixtureApp
    Assert-True ($badPackageFamily -match 'official OpenAI.Codex_2p2nqsd0c76g0') 'package discovery rejects an unapproved package family'
    $listenerOwned = & $module {
        param($FixturePort, $FixturePid, $ExpectedExecutable)
        $script:FixtureListenerPid = $FixturePid
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $FixturePort; OwningProcess = $script:FixtureListenerPid }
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
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $FixturePort; OwningProcess = $script:FixtureListenerPid }
        }
        try { Test-CdpLoopbackBinding -Port $FixturePort -ExpectedExecutable $UnexpectedExecutable }
        finally { Remove-Item Function:Get-NetTCPConnection -Force; Remove-Variable FixtureListenerPid -Scope Script -ErrorAction SilentlyContinue }
    } 19229 $PID (Join-Path $testRoot 'not-the-owner.exe')
    Assert-True (-not $listenerRejected.confirmed) 'listener reuse rejects a PID owned by another executable'
    $listenerWithoutIdentity = & $module {
        param($FixturePort)
        function Invoke-WebRequest {
            param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing)
            $body = [pscustomobject]@{ webSocketDebuggerUrl = "ws://127.0.0.1:$FixturePort/devtools/browser/fixture"; Browser = 'fixture' }
            [pscustomobject]@{ Content = ($body | ConvertTo-Json -Compress) }
        }
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $FixturePort; OwningProcess = $PID }
        }
        try { Test-CdpEndpoint -Port $FixturePort }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } 19230
    Assert-True ($listenerWithoutIdentity.endpoint_responding -and $listenerWithoutIdentity.listener_present -and -not $listenerWithoutIdentity.listener_absent -and -not $listenerWithoutIdentity.trusted -and -not $listenerWithoutIdentity.ready) 'a loopback CDP-shaped listener is observable but never trusted without the live Codex executable identity'
    Assert-True ($listenerWithoutIdentity.binding_error -match 'listener ownership cannot be verified') 'untrusted listener status explains the missing executable identity'

    $malformedEndpoint = & $module {
        param($FixturePort)
        function Invoke-WebRequest {
            param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing)
            [pscustomobject]@{ Content = '{"webSocketDebuggerUrl":"ws://example.invalid/devtools/browser/fixture","Browser":"fixture-http-responder"}' }
        }
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $FixturePort; OwningProcess = $PID }
        }
        try { Test-CdpEndpoint -Port $FixturePort }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } 19231
    Assert-True ($malformedEndpoint.http_responding -and $malformedEndpoint.listener_present -and -not $malformedEndpoint.listener_absent -and -not $malformedEndpoint.metadata_valid -and -not $malformedEndpoint.ready -and $malformedEndpoint.binding_error -match 'WebSocket debugger URL') 'malformed WebSocket metadata from an HTTP responder is present but untrusted, never absent'

    $invalidJsonEndpoint = & $module {
        param($FixturePort)
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); [pscustomobject]@{ Content = '{not-json' } }
        function Get-NetTCPConnection { param($State, $LocalPort, $ErrorAction); @() }
        try { Test-CdpEndpoint -Port $FixturePort }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } 19234
    Assert-True ($invalidJsonEndpoint.http_responding -and $invalidJsonEndpoint.listener_present -and -not $invalidJsonEndpoint.listener_absent -and -not $invalidJsonEndpoint.metadata_valid -and $invalidJsonEndpoint.binding_error -match 'metadata parsing failed') 'an HTTP response with invalid JSON overrides a contradictory stale no-listener snapshot and fails closed'

    $timeoutEndpoint = & $module {
        param($FixturePort)
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); throw [System.TimeoutException]::new('fixture timeout') }
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $FixturePort; OwningProcess = $PID }
        }
        try { Test-CdpEndpoint -Port $FixturePort }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } 19232
    Assert-True ($timeoutEndpoint.listener_present -and -not $timeoutEndpoint.listener_absent -and -not $timeoutEndpoint.http_responding -and $timeoutEndpoint.binding_error -match 'fixture timeout') 'a timed-out CDP probe with a visible listener remains present and untrusted'
    $timeoutState = & $module { param($Probe) Get-CdpProbeState -Probe $Probe } $timeoutEndpoint
    Assert-True ($timeoutState -eq 'untrusted') 'a visible but untrusted listener is reported as the untrusted CDP state'

    $freePortTimeoutEndpoint = & $module {
        param($FixturePort)
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); throw [System.TimeoutException]::new('fixture timeout') }
        function Get-NetTCPConnection { param($State, $LocalPort, $ErrorAction); @() }
        try { Test-CdpEndpoint -Port $FixturePort }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } 19235
    $freePortTimeoutState = & $module { param($Probe) Get-CdpProbeState -Probe $Probe } $freePortTimeoutEndpoint
    Assert-True (-not $freePortTimeoutEndpoint.listener_present -and $freePortTimeoutEndpoint.listener_absent -and $freePortTimeoutEndpoint.listener_inspection_succeeded -and -not $freePortTimeoutEndpoint.http_responding -and $freePortTimeoutState -eq 'absent') 'two authoritative empty listener snapshots prove a free port even when the loopback HTTP probe times out'

    $listenerRaceEndpoint = & $module {
        param($FixturePort)
        $script:FixtureBindingProbe = 0
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); throw [System.TimeoutException]::new('fixture timeout') }
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            $script:FixtureBindingProbe++
            if ($script:FixtureBindingProbe -eq 1) { return @() }
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $FixturePort; OwningProcess = $PID }
        }
        try { Test-CdpEndpoint -Port $FixturePort }
        finally {
            Remove-Item Function:Invoke-WebRequest -Force
            Remove-Item Function:Get-NetTCPConnection -Force
            Remove-Variable FixtureBindingProbe -Scope Script -ErrorAction SilentlyContinue
        }
    } 19240
    $listenerRaceState = & $module { param($Probe) Get-CdpProbeState -Probe $Probe } $listenerRaceEndpoint
    Assert-True ($listenerRaceEndpoint.listener_present -and -not $listenerRaceEndpoint.listener_absent -and $listenerRaceState -eq 'untrusted') 'a listener that appears between OS snapshots is present and untrusted, never absent'

    $ambiguousConnectFailureEndpoint = & $module {
        param($FixturePort)
        function Invoke-WebRequest {
            param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing)
            throw [System.Net.WebException]::new('fixture connect failure', [System.Net.WebExceptionStatus]::ConnectFailure)
        }
        function Get-NetTCPConnection { param($State, $LocalPort, $ErrorAction); throw [System.InvalidOperationException]::new('fixture inspection failure') }
        try { Test-CdpEndpoint -Port $FixturePort }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } 19239
    $ambiguousConnectFailureState = & $module { param($Probe) Get-CdpProbeState -Probe $Probe } $ambiguousConnectFailureEndpoint
    Assert-True (-not $ambiguousConnectFailureEndpoint.listener_absent -and -not $ambiguousConnectFailureEndpoint.listener_inspection_succeeded -and $ambiguousConnectFailureState -eq 'untrusted') 'a broad WebException connect failure cannot prove listener absence when OS inspection failed'

    $absentEndpoint = & $module {
        param($FixturePort)
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); throw [System.Net.Sockets.SocketException]::new(10061) }
        function Get-NetTCPConnection { param($State, $LocalPort, $ErrorAction); @() }
        try { Test-CdpEndpoint -Port $FixturePort }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } 19233
    Assert-True ($absentEndpoint.listener_absent -and -not $absentEndpoint.listener_present -and -not $absentEndpoint.http_responding) 'only explicit listener absence plus a failed HTTP probe is classified inactive'
    $absentState = & $module { param($Probe) Get-CdpProbeState -Probe $Probe } $absentEndpoint
    Assert-True ($absentState -eq 'absent') 'only proven listener absence is reported as the absent CDP state'

    $absentDoctor = & $module {
        param($FixtureRoot, $FixtureManifest, $FixturePort)
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); throw [System.Net.Sockets.SocketException]::new(10061) }
        function Get-NetTCPConnection { param($State, $LocalPort, $ErrorAction); @() }
        try {
            Invoke-CodexSkinCommand -Command doctor -InstallRoot $FixtureRoot -Port $FixturePort -DryRun -AppxManifestPath $FixtureManifest -PackageFamilyName 'OpenAI.Codex_fixture'
        }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } $dryRunRoot (Join-Path $fixtureApp 'AppxManifest.xml') 19238
    $absentDoctorCheck = @($absentDoctor.checks | Where-Object { $_.name -eq 'cdp_endpoint' })[0]
    Assert-True ($absentDoctor.ok -and -not $absentDoctorCheck.ok -and $absentDoctorCheck.optional -and $absentDoctorCheck.state -eq 'absent') 'doctor treats a proven-absent CDP port as a normal optional pre-start state'

    $untrustedDoctor = & $module {
        param($FixtureRoot, $FixtureManifest, $FixturePort)
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); throw [System.TimeoutException]::new('fixture timeout') }
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $FixturePort; OwningProcess = $PID }
        }
        try {
            Invoke-CodexSkinCommand -Command doctor -InstallRoot $FixtureRoot -Port $FixturePort -DryRun -AppxManifestPath $FixtureManifest -PackageFamilyName 'OpenAI.Codex_fixture'
        }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } $dryRunRoot (Join-Path $fixtureApp 'AppxManifest.xml') 19236
    $untrustedDoctorCheck = @($untrustedDoctor.checks | Where-Object { $_.name -eq 'cdp_endpoint' })[0]
    Assert-True (-not $untrustedDoctor.ok -and -not $untrustedDoctorCheck.ok -and -not $untrustedDoctorCheck.optional -and $untrustedDoctorCheck.state -eq 'untrusted') 'doctor makes an occupied or indeterminate CDP port a required failure'
    Assert-True ($untrustedDoctorCheck.detail -match 'fail closed' -and $untrustedDoctorCheck.detail -notmatch 'not running') 'doctor never describes an untrusted listener as an absent listener'

    $untrustedStatus = & $module {
        param($FixtureRoot, $FixtureManifest, $FixturePort)
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); throw [System.TimeoutException]::new('fixture timeout') }
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $FixturePort; OwningProcess = $PID }
        }
        try {
            Invoke-CodexSkinCommand -Command status -InstallRoot $FixtureRoot -Port $FixturePort -AppxManifestPath $FixtureManifest -PackageFamilyName 'OpenAI.Codex_fixture'
        }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } $dryRunRoot (Join-Path $fixtureApp 'AppxManifest.xml') 19237
    Assert-True ($untrustedStatus.ok -and $untrustedStatus.cdp_state -eq 'untrusted' -and $untrustedStatus.listener_present -and $untrustedStatus.listener_responding -and -not $untrustedStatus.http_responding -and -not $untrustedStatus.listener_absent) 'status preserves the schema-v1 listener_responding presence alias while reporting the explicit HTTP and untrusted states'

    $sessionFixture = Join-Path $testRoot 'session-active.json'
    [System.IO.File]::WriteAllText($sessionFixture, '{"schemaVersion":1,"state":"applied","port":9229,"injection":{"scriptIdentifier":"fixture"}}', [System.Text.UTF8Encoding]::new($false))
    $sessionActive = & $module { param($Path) Test-SessionMayBeApplied -Path $Path -Port 9229 } $sessionFixture
    Assert-True $sessionActive 'restore authority includes an applied core session even when platform enabled state is stale'

    $wrapperOutput = @(& $hostExecutable -NoProfile -File (Join-Path $repoRoot 'install.ps1') install --dry-run --no-launch --source-root $source --install-root $dryRunRoot --appx-manifest-path (Join-Path $fixtureApp 'AppxManifest.xml') --package-family-name OpenAI.Codex_fixture)
    $wrapperExit = $LASTEXITCODE
    $wrapperResult = ($wrapperOutput -join "`n") | ConvertFrom-Json
    Assert-True ($wrapperExit -eq 0 -and $wrapperResult.ok -and $wrapperResult.dry_run) 'Windows public entrypoint accepts portable double-dash flags'
    Assert-True (-not (Test-Path -LiteralPath $dryRunRoot)) 'Windows public entrypoint dry-run performs zero writes'

    $publicLaunchOutput = @(& $hostExecutable -NoProfile -File (Join-Path $repoRoot 'install.ps1') install --launch)
    $publicLaunchExit = $LASTEXITCODE
    $publicLaunchResult = ($publicLaunchOutput -join "`n") | ConvertFrom-Json
    Assert-True ($publicLaunchExit -eq 2 -and -not $publicLaunchResult.ok -and $publicLaunchResult.error.code -eq 'usage') 'public install --launch returns a structured usage error'
    $publicPowerShellLaunchOutput = @(& $hostExecutable -NoProfile -File (Join-Path $repoRoot 'install.ps1') install -Launch)
    $publicPowerShellLaunchExit = $LASTEXITCODE
    $publicPowerShellLaunchResult = ($publicPowerShellLaunchOutput -join "`n") | ConvertFrom-Json
    Assert-True ($publicPowerShellLaunchExit -eq 2 -and -not $publicPowerShellLaunchResult.ok -and $publicPowerShellLaunchResult.error.code -eq 'usage') 'public install -Launch returns a structured usage error'
    $directLaunchOutput = @(& $hostExecutable -NoProfile -File (Join-Path $repoRoot 'windows\codex-skin.ps1') -Command install -Launch)
    $directLaunchExit = $LASTEXITCODE
    $directLaunchResult = ($directLaunchOutput -join "`n") | ConvertFrom-Json
    Assert-True ($directLaunchExit -eq 2 -and -not $directLaunchResult.ok -and $directLaunchResult.error.code -eq 'usage') 'direct Windows entrypoint -Launch returns a structured usage error'

    $newVersionInstalled = Invoke-WithOfficialStorePackage -Action install -InstallLocation $newVersionFixtureApp -Version '26.715.7063.0' -ManagedSource $source -TargetRoot $installRoot
    $newVersionState = Get-Content -LiteralPath (Join-Path $installRoot 'install-state.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    Assert-True ($newVersionInstalled.ok -and -not $newVersionInstalled.launched -and $newVersionInstalled.package_version -eq '26.715.7063.0' -and -not $newVersionInstalled.version_certified) 'install accepts an uncertified official Appx version without launching Codex'
    Assert-True (-not $newVersionState.version_certified -and $newVersionState.version_warning -match 'has not been certified') 'install state records the uncertified version and advisory warning'
    Assert-True ($newVersionState.signature_kind -eq 'Store' -and $newVersionState.package_status -eq 'Ok') 'install state records the verified Store and package status snapshot'
    $newVersionStartPlan = Invoke-WithOfficialStorePackage -Action start -InstallLocation $newVersionFixtureApp -Version '26.715.7063.0' -TargetRoot $installRoot
    Assert-True ($newVersionStartPlan.ok -and -not $newVersionStartPlan.version_certified -and $newVersionStartPlan.warning) 'start dry-run accepts an uncertified official Appx version and preserves runtime fail-closed behavior'

    $installed1 = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $installRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $installed2 = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $installRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True ($installed1.release_path -eq $installed2.release_path) 'repeat install is idempotent'
    Assert-True (-not $installed1.launched -and -not $installed2.launched) 'install always reports launched=false'
    Assert-True ((Test-Path -LiteralPath $installed1.launcher -PathType Leaf) -and (Test-Path -LiteralPath $installed1.shortcut -PathType Leaf)) 'install creates owned Windows launcher entries'
    Assert-True ($installed1.tree_sha256 -eq $digest1.tree_sha256) 'install records the source tree digest'
    Assert-True ($installed1.package_version -eq '26.715.4045.0' -and -not $installed1.version_certified -and $installed1.warning) 'install records the fixture Appx version as uncertified'
    $verified = Invoke-CodexSkinCommand -Command verify -InstallRoot $installRoot
    Assert-True ($verified.ok -and $verified.checked_files -eq $fixtureFiles.Count) 'verify checks the installed release'
    $launcherResult = @(& $installed1.launcher verify) -join "`n"
    Assert-True (($launcherResult | ConvertFrom-Json).fixture_launcher) 'installed launcher verifies and executes its managed entrypoint'

    $readyMissingInstall = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $readyMissingSessionRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $readyMissingStatePath = Join-Path $readyMissingSessionRoot 'install-state.json'
    $readyMissingSessionPath = Join-Path $readyMissingSessionRoot 'session-status.json'
    $readyMissingStateBefore = [System.IO.File]::ReadAllText($readyMissingStatePath, [System.Text.Encoding]::UTF8)
    $readyMissingRestoreError = $null
    try { Invoke-FixtureCleanupWithTrustedCdp -Command restore -InstallRoot $readyMissingSessionRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null }
    catch { $readyMissingRestoreError = $_.Exception.Message }
    $readyMissingUninstallError = $null
    try { Invoke-FixtureCleanupWithTrustedCdp -Command uninstall -InstallRoot $readyMissingSessionRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null }
    catch { $readyMissingUninstallError = $_.Exception.Message }
    $readyMissingStateAfter = [System.IO.File]::ReadAllText($readyMissingStatePath, [System.Text.Encoding]::UTF8)
    Assert-True ($readyMissingRestoreError -match 'saved session lifecycle is unknown' -and $readyMissingUninstallError -match 'saved session lifecycle is unknown' -and
        $readyMissingStateAfter -ceq $readyMissingStateBefore -and -not (Test-Path -LiteralPath $readyMissingSessionPath) -and
        (Test-Path -LiteralPath $readyMissingInstall.release_path -PathType Container)) 'restore and uninstall reject enabled=false plus a missing session while trusted CDP is live, preserving state and engine'

    $readyConnectedInstall = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $readyConnectedSessionRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $readyConnectedStatePath = Join-Path $readyConnectedSessionRoot 'install-state.json'
    $readyConnectedSessionPath = Join-Path $readyConnectedSessionRoot 'session-status.json'
    $readyConnectedSession = [ordered]@{ schemaVersion = 1; state = 'connected'; port = 9229; injection = $null }
    [System.IO.File]::WriteAllText($readyConnectedSessionPath, ($readyConnectedSession | ConvertTo-Json -Depth 10), [System.Text.UTF8Encoding]::new($false))
    $readyConnectedStateBefore = [System.IO.File]::ReadAllText($readyConnectedStatePath, [System.Text.Encoding]::UTF8)
    $readyConnectedSessionBefore = [System.IO.File]::ReadAllText($readyConnectedSessionPath, [System.Text.Encoding]::UTF8)
    $readyConnectedRestoreError = $null
    try { Invoke-FixtureCleanupWithTrustedCdp -Command restore -InstallRoot $readyConnectedSessionRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null }
    catch { $readyConnectedRestoreError = $_.Exception.Message }
    $readyConnectedUninstallError = $null
    try { Invoke-FixtureCleanupWithTrustedCdp -Command uninstall -InstallRoot $readyConnectedSessionRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null }
    catch { $readyConnectedUninstallError = $_.Exception.Message }
    $readyConnectedStateAfter = [System.IO.File]::ReadAllText($readyConnectedStatePath, [System.Text.Encoding]::UTF8)
    $readyConnectedSessionAfter = [System.IO.File]::ReadAllText($readyConnectedSessionPath, [System.Text.Encoding]::UTF8)
    Assert-True ($readyConnectedRestoreError -match 'saved session lifecycle is unknown' -and $readyConnectedUninstallError -match 'saved session lifecycle is unknown' -and
        $readyConnectedStateAfter -ceq $readyConnectedStateBefore -and $readyConnectedSessionAfter -ceq $readyConnectedSessionBefore -and
        (Test-Path -LiteralPath $readyConnectedInstall.release_path -PathType Container)) 'restore and uninstall reject enabled=false plus a connected session while trusted CDP is live, preserving state, session and engine'

    $readyExplicitSession = [ordered]@{ schemaVersion = 1; state = 'removed'; port = 9229; injection = $null }
    [System.IO.File]::WriteAllText($readyConnectedSessionPath, ($readyExplicitSession | ConvertTo-Json -Depth 10), [System.Text.UTF8Encoding]::new($false))
    $readyEnabledState = Get-Content -LiteralPath $readyConnectedStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    $readyEnabledState.enabled = $true
    [System.IO.File]::WriteAllText($readyConnectedStatePath, ($readyEnabledState | ConvertTo-Json -Depth 20), [System.Text.UTF8Encoding]::new($false))
    $readyEnabledStateBefore = [System.IO.File]::ReadAllText($readyConnectedStatePath, [System.Text.Encoding]::UTF8)
    $readyExplicitSessionBefore = [System.IO.File]::ReadAllText($readyConnectedSessionPath, [System.Text.Encoding]::UTF8)
    $readyEnabledExplicitError = $null
    try { Invoke-FixtureCleanupWithTrustedCdp -Command restore -InstallRoot $readyConnectedSessionRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null }
    catch { $readyEnabledExplicitError = $_.Exception.Message }
    Assert-True ($readyEnabledExplicitError -match 'enabled state.*explicitly inactive' -and
        [System.IO.File]::ReadAllText($readyConnectedStatePath, [System.Text.Encoding]::UTF8) -ceq $readyEnabledStateBefore -and
        [System.IO.File]::ReadAllText($readyConnectedSessionPath, [System.Text.Encoding]::UTF8) -ceq $readyExplicitSessionBefore -and
        (Test-Path -LiteralPath $readyConnectedInstall.release_path -PathType Container)) 'restore rejects enabled=true plus an explicitly inactive session while trusted CDP is live and preserves recovery material'

    $unsafeInstalled = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $unsafeRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $unsafeStatePath = Join-Path $unsafeRoot 'install-state.json'
    $unsafeState = Get-Content -LiteralPath $unsafeStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    $unsafeState | Add-Member -MemberType NoteProperty -Name enabled -Value $true -Force
    [System.IO.File]::WriteAllText($unsafeStatePath, ($unsafeState | ConvertTo-Json -Depth 20), [System.Text.UTF8Encoding]::new($false))
    $unsafeSessionPath = Join-Path $unsafeRoot 'session-status.json'
    Write-FixtureActiveSession -Path $unsafeSessionPath
    $unsafeSessionBeforeRestore = [System.IO.File]::ReadAllText($unsafeSessionPath, [System.Text.Encoding]::UTF8)
    $malformedRestoreError = & $module {
        param($FixtureRoot, $FixtureManifest)
        function Invoke-WebRequest {
            param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing)
            [pscustomobject]@{ Content = '{"webSocketDebuggerUrl":"ws://example.invalid/devtools/browser/fixture","Browser":"fixture-http-responder"}' }
        }
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = 9229; OwningProcess = $PID }
        }
        try { Invoke-CodexSkinCommand -Command restore -InstallRoot $FixtureRoot -AppxManifestPath $FixtureManifest -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null; return $null }
        catch { return $_.Exception.Message }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } $unsafeRoot (Join-Path $fixtureApp 'AppxManifest.xml')
    $unsafeStateAfterRestore = Get-Content -LiteralPath $unsafeStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    $unsafeSessionAfterRestore = [System.IO.File]::ReadAllText($unsafeSessionPath, [System.Text.Encoding]::UTF8)
    Assert-True ($malformedRestoreError -match 'present or cannot be verified' -and $unsafeStateAfterRestore.enabled -and (Test-Path -LiteralPath (Join-Path $unsafeRoot 'engine')) -and $unsafeSessionAfterRestore -ceq $unsafeSessionBeforeRestore) 'restore fails closed on malformed HTTP/CDP metadata and preserves enabled state, session plus engine'

    $timeoutUninstallError = & $module {
        param($FixtureRoot, $FixtureManifest)
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); throw [System.TimeoutException]::new('fixture timeout') }
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = 9229; OwningProcess = $PID }
        }
        try { Invoke-CodexSkinCommand -Command uninstall -InstallRoot $FixtureRoot -AppxManifestPath $FixtureManifest -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null; return $null }
        catch { return $_.Exception.Message }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } $unsafeRoot (Join-Path $fixtureApp 'AppxManifest.xml')
    $unsafeStateAfterUninstall = Get-Content -LiteralPath $unsafeStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    $unsafeSessionAfterUninstall = [System.IO.File]::ReadAllText($unsafeSessionPath, [System.Text.Encoding]::UTF8)
    Assert-True ($timeoutUninstallError -match 'present or cannot be verified' -and $unsafeStateAfterUninstall.enabled -and (Test-Path -LiteralPath (Join-Path $unsafeRoot 'engine')) -and $unsafeSessionAfterUninstall -ceq $unsafeSessionBeforeRestore) 'uninstall fails closed on a timed-out visible listener and preserves enabled state, session plus engine'

    $activePurgeError = $null
    try { Invoke-CodexSkinCommand -Command purge -InstallRoot $unsafeRoot -Yes -Confirm 'PURGE-CODEX-QQ-SKIN' | Out-Null }
    catch { $activePurgeError = $_.Exception.Message }
    Assert-True ($activePurgeError -match 'Refusing to purge enabled' -and (Test-Path -LiteralPath (Join-Path $unsafeRoot 'engine'))) 'purge refuses enabled state even with confirmations and preserves the recovery engine'
    Remove-Item -LiteralPath $unsafeSessionPath -Force
    $unsafeStateAfterUninstall | Add-Member -MemberType NoteProperty -Name enabled -Value $false -Force
    [System.IO.File]::WriteAllText($unsafeStatePath, ($unsafeStateAfterUninstall | ConvertTo-Json -Depth 20), [System.Text.UTF8Encoding]::new($false))
    Invoke-FixturePurgeWithCdpState -CdpState absent -InstallRoot $unsafeRoot -Yes -Confirm 'PURGE-CODEX-QQ-SKIN' | Out-Null

    $tampered = Join-Path $installed1.release_path 'themes\qq-2006\skin.css'
    [System.IO.File]::AppendAllText($tampered, 'tampered', [System.Text.UTF8Encoding]::new($false))
    $tamperResult = Invoke-CodexSkinCommand -Command verify -InstallRoot $installRoot
    Assert-True (-not $tamperResult.ok) 'verify rejects a tampered managed file'
    $tamperStatus = Invoke-FixtureStatusWithAbsentCdp -InstallRoot $installRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True (-not $tamperStatus.ok -and $tamperStatus.state_classification -eq 'valid' -and -not $tamperStatus.verified -and @($tamperStatus.warnings) -contains 'managed_release_invalid') 'status reports a corrupt managed release as unhealthy without changing its valid contained pointer classification'
    $repaired = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $installRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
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
    Assert-True ($app.package_version -eq '26.715.4045.0' -and -not $app.version_certified -and $app.warning -match 'has not been certified') 'Appx manifest resolves the fixture version without certifying it'
    $expectedTrustedFileRoot = [System.IO.Path]::GetFullPath((Join-Path $fixtureApp 'resources\app.asar'))
    $corePlans = & $module {
        param($Package, $ReleasePath, $StatePath)
        @('apply', 'remove', 'status', 'discover') | ForEach-Object {
            Get-CoreCliInvocationPlan -Action $_ -Package $Package -ReleasePath $ReleasePath -SessionStatePath $StatePath -Port 9229
        }
    } $app $repaired.release_path (Join-Path $installRoot 'session-status.json')
    $trustedPlanCount = 0
    foreach ($corePlan in @($corePlans)) {
        $coreArguments = @($corePlan.arguments)
        $trustedIndex = [Array]::IndexOf([string[]]$coreArguments, '--trusted-file-root')
        if ($trustedIndex -ge 0 -and $trustedIndex + 1 -lt $coreArguments.Count -and $coreArguments[$trustedIndex + 1] -eq $expectedTrustedFileRoot -and $corePlan.trusted_file_root -eq $expectedTrustedFileRoot) {
            $trustedPlanCount++
        }
    }
    Assert-True ($trustedPlanCount -eq 4) 'every core action receives the canonical verified package app.asar as --trusted-file-root'
    $appWithoutAsar = Resolve-CodexManifestInfo -ManifestPath (Join-Path $newVersionFixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $planWithoutAsar = & $module {
        param($Package, $ReleasePath, $StatePath)
        Get-CoreCliInvocationPlan -Action status -Package $Package -ReleasePath $ReleasePath -SessionStatePath $StatePath -Port 9229
    } $appWithoutAsar $repaired.release_path (Join-Path $installRoot 'session-status.json')
    Assert-True (-not $planWithoutAsar.trusted_file_root -and -not (@($planWithoutAsar.arguments) -contains '--trusted-file-root')) 'missing app.asar omits the trust flag instead of widening file URL access'

    $sensitiveSentinel = 'SENSITIVE_CORE_TARGET_URL_AND_THEME_ROOT'
    $coreFixtureExecutable = Join-Path $fixtureApp 'core-output.cmd'
    $corePackage = $app | Select-Object *
    $corePackage.executable = $coreFixtureExecutable
    $coreSuccessPayload = [ordered]@{
        schema_version = 1; ok = $true; action = 'apply'; state = 'applied'; port = 9229
        applied = $true; removed = $false; injection_present = $true
        theme = [ordered]@{ id = 'qq-2006'; version = '1.0.0'; sha256 = ('a' * 64); root = $sensitiveSentinel }
        error = $null
        target = [ordered]@{ title = $sensitiveSentinel; url = "https://$sensitiveSentinel.invalid"; webSocketDebuggerUrl = "ws://127.0.0.1:9229/$sensitiveSentinel" }
    } | ConvertTo-Json -Depth 10 -Compress
    [System.IO.File]::WriteAllText($coreFixtureExecutable, "@echo off`r`necho $coreSuccessPayload`r`nexit /b 0`r`n", [System.Text.ASCIIEncoding]::new())
    $coreSummary = & $module {
        param($Package, $ReleasePath, $StatePath)
        Invoke-CoreCli -Action apply -Package $Package -ReleasePath $ReleasePath -SessionStatePath $StatePath -Port 9229
    } $corePackage $repaired.release_path (Join-Path $installRoot 'session-status.json')
    $expectedCoreSummaryKeys = @('schema_version', 'ok', 'action', 'state', 'port', 'applied', 'removed', 'injection_present', 'theme', 'error')
    $actualCoreSummaryKeys = @($coreSummary.PSObject.Properties.Name)
    $coreSummaryJson = $coreSummary | ConvertTo-Json -Depth 10 -Compress
    Assert-True ((($actualCoreSummaryKeys -join ',') -ceq ($expectedCoreSummaryKeys -join ',')) -and (($coreSummary.theme.PSObject.Properties.Name -join ',') -ceq 'id,version,sha256')) 'Windows projects core success output through the exact shared public allowlist'
    Assert-True (-not $coreSummaryJson.Contains($sensitiveSentinel)) 'Windows core success projection removes target URLs, titles, WebSocket metadata and theme roots'

    $missingInjectionPayload = $coreSuccessPayload | ConvertFrom-Json
    $missingInjectionPayload.PSObject.Properties.Remove('injection_present')
    $missingInjectionError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $missingInjectionPayload
    $stringInjectionPayload = $coreSuccessPayload | ConvertFrom-Json
    $stringInjectionPayload.injection_present = 'true'
    $stringInjectionError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $stringInjectionPayload
    Assert-True ($missingInjectionError -match 'invalid injection flag' -and $stringInjectionError -match 'invalid injection flag') 'Windows public core contract requires injection_present to exist and be boolean'

    $missingAppliedPayload = $coreSuccessPayload | ConvertFrom-Json
    $missingAppliedPayload.PSObject.Properties.Remove('applied')
    $missingAppliedError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $missingAppliedPayload
    $missingRemovedPayload = $coreSuccessPayload | ConvertFrom-Json
    $missingRemovedPayload.PSObject.Properties.Remove('removed')
    $missingRemovedError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $missingRemovedPayload
    Assert-True ($missingAppliedError -match 'invalid applied flag' -and $missingRemovedError -match 'invalid removed flag') 'Windows public core contract requires applied and removed to exist and be boolean'

    $stringSchemaPayload = $coreSuccessPayload | ConvertFrom-Json
    $stringSchemaPayload.schema_version = '1'
    $stringSchemaError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $stringSchemaPayload
    $numericActionPayload = $coreSuccessPayload | ConvertFrom-Json
    $numericActionPayload.action = 7
    $numericActionError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $numericActionPayload
    $numericStatePayload = $coreSuccessPayload | ConvertFrom-Json
    $numericStatePayload.state = 7
    $numericStateError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $numericStatePayload
    $stringPortPayload = $coreSuccessPayload | ConvertFrom-Json
    $stringPortPayload.port = '9229'
    $stringPortError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $stringPortPayload
    $stringOkPayload = $coreSuccessPayload | ConvertFrom-Json
    $stringOkPayload.ok = 'true'
    $stringOkError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $stringOkPayload
    Assert-True ($stringSchemaError -match 'unsupported schema' -and $numericActionError -match 'invalid action' -and
        $numericStateError -match 'invalid state' -and $stringPortError -match 'invalid port' -and $stringOkError -match 'invalid success flag') 'Windows public core contract requires exact scalar field types'

    $missingThemePayload = $coreSuccessPayload | ConvertFrom-Json
    $missingThemePayload.PSObject.Properties.Remove('theme')
    $missingThemeError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $missingThemePayload
    $numericThemeIdPayload = $coreSuccessPayload | ConvertFrom-Json
    $numericThemeIdPayload.theme.id = 7
    $numericThemeIdError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $numericThemeIdPayload
    $nullThemePayload = $coreSuccessPayload | ConvertFrom-Json
    $nullThemePayload.theme = $null
    $nullThemeError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $nullThemePayload
    Assert-True ($missingThemeError -match 'invalid theme' -and $numericThemeIdError -match 'invalid theme metadata' -and $nullThemeError -match 'successful terminal state for apply') 'Windows apply success requires a present, nonempty, exactly typed theme'

    $missingErrorPayload = $coreSuccessPayload | ConvertFrom-Json
    $missingErrorPayload.PSObject.Properties.Remove('error')
    $missingErrorFieldError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $missingErrorPayload
    $numericErrorCodePayload = $coreSuccessPayload | ConvertFrom-Json
    $numericErrorCodePayload.error = [pscustomobject]@{ code = 7 }
    $numericErrorCodeError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $numericErrorCodePayload
    $successfulApplyWithErrorPayload = $coreSuccessPayload | ConvertFrom-Json
    $successfulApplyWithErrorPayload.error = [pscustomobject]@{ code = 'E_INTERNAL' }
    $successfulApplyWithError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $successfulApplyWithErrorPayload
    Assert-True ($missingErrorFieldError -match 'invalid error field' -and $numericErrorCodeError -match 'invalid error field' -and $successfulApplyWithError -match 'successful terminal state for apply') 'Windows apply success requires a present error=null field with exact error-code typing'

    $nonTerminalApplyPayload = $coreSuccessPayload | ConvertFrom-Json
    $nonTerminalApplyPayload.state = 'connected'
    $nonTerminalApplyPayload.applied = $false
    $nonTerminalApplyPayload.removed = $false
    $nonTerminalApplyPayload.injection_present = $false
    $nonTerminalApplyJson = $nonTerminalApplyPayload | ConvertTo-Json -Depth 10 -Compress
    [System.IO.File]::WriteAllText($coreFixtureExecutable, "@echo off`r`necho $nonTerminalApplyJson`r`nexit /b 0`r`n", [System.Text.ASCIIEncoding]::new())
    $nonTerminalCoreError = & $module {
        param($Package, $ReleasePath, $StatePath)
        try { Invoke-CoreCli -Action apply -Package $Package -ReleasePath $ReleasePath -SessionStatePath $StatePath -Port 9229 | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $corePackage $repaired.release_path (Join-Path $installRoot 'session-status.json')
    Assert-True ($nonTerminalCoreError -match "Core CLI 'apply' returned an invalid public result") 'Windows rejects a fake core process that exits zero before the apply terminal state'

    $nonTerminalRemovePayload = $nonTerminalApplyPayload | Select-Object *
    $nonTerminalRemovePayload.action = 'remove'
    $nonTerminalRemoveError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction remove -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $nonTerminalRemovePayload
    $removeWithInjectionPayload = $coreSuccessPayload | ConvertFrom-Json
    $removeWithInjectionPayload.action = 'remove'
    $removeWithInjectionPayload.state = 'removed'
    $removeWithInjectionPayload.applied = $false
    $removeWithInjectionPayload.removed = $true
    $removeWithInjectionError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction remove -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $removeWithInjectionPayload
    $removeWithErrorPayload = $removeWithInjectionPayload | Select-Object *
    $removeWithErrorPayload.injection_present = $false
    $removeWithErrorPayload.error = [pscustomobject]@{ code = 'E_INTERNAL' }
    $removeWithError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction remove -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $removeWithErrorPayload
    Assert-True ($nonTerminalRemoveError -match 'successful terminal state for remove' -and $removeWithInjectionError -match 'successful terminal state for remove' -and
        $removeWithError -match 'successful terminal state for remove') 'Windows remove requires removed state, exact lifecycle flags, injection_present=false and error=null'

    $successWithErrorState = $coreSuccessPayload | ConvertFrom-Json
    $successWithErrorState.state = 'error'
    $successWithErrorState.applied = $false
    $successWithErrorState.error = [pscustomobject]@{ code = 'E_INTERNAL' }
    $successWithErrorStateError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $successWithErrorState
    $failureWithoutErrorState = $coreSuccessPayload | ConvertFrom-Json
    $failureWithoutErrorState.ok = $false
    $failureWithoutErrorState.error = [pscustomobject]@{ code = 'E_INTERNAL' }
    $failureWithoutErrorStateError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $failureWithoutErrorState
    Assert-True ($successWithErrorStateError -match 'success flag and state' -and $failureWithoutErrorStateError -match 'success flag and state') 'Windows rejects both ok=true/error and ok=false/non-error core summaries'

    $wrongAppliedPayload = $coreSuccessPayload | ConvertFrom-Json
    $wrongAppliedPayload.applied = $false
    $wrongAppliedError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $wrongAppliedPayload
    $stringRemovedPayload = $coreSuccessPayload | ConvertFrom-Json
    $stringRemovedPayload.removed = 'false'
    $stringRemovedError = & $module {
        param($Value)
        try { ConvertTo-CorePublicSummary -Value $Value -ExpectedAction apply -ExpectedPort 9229 -RequirePublicContract | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $stringRemovedPayload
    Assert-True ($wrongAppliedError -match 'inconsistent applied' -and $stringRemovedError -match 'invalid removed') 'Windows requires applied/removed booleans to match the projected core state'

    $errorCodePayload = [pscustomobject][ordered]@{
        schema_version = 1; ok = $false; action = 'status'; state = 'error'; port = 9229
        applied = $false; removed = $false; injection_present = $false; theme = $null
        error = [pscustomobject]@{ code = 'E__INVALID' }
    }
    $invalidErrorCodeSummary = & $module { param($Value) ConvertTo-CorePublicSummary -Value $Value -ExpectedAction status -ExpectedPort 9229 -RequirePublicContract } $errorCodePayload
    $errorCodePayload.error.code = 'E_A'
    $validErrorCodeSummary = & $module { param($Value) ConvertTo-CorePublicSummary -Value $Value -ExpectedAction status -ExpectedPort 9229 -RequirePublicContract } $errorCodePayload
    Assert-True ($invalidErrorCodeSummary.error.code -eq 'E_INTERNAL' -and $validErrorCodeSummary.error.code -eq 'E_A') 'Windows error-code projection matches the core E_ prefix grammar exactly'

    [System.IO.File]::WriteAllText($coreFixtureExecutable, "@echo off`r`necho $sensitiveSentinel`r`nexit /b 7`r`n", [System.Text.ASCIIEncoding]::new())
    $coreFailureMessage = & $module {
        param($Package, $ReleasePath, $StatePath)
        try { Invoke-CoreCli -Action apply -Package $Package -ReleasePath $ReleasePath -SessionStatePath $StatePath -Port 9229 | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $corePackage $repaired.release_path (Join-Path $installRoot 'session-status.json')
    Assert-True ($coreFailureMessage -match 'exit code 7' -and $coreFailureMessage -notmatch $sensitiveSentinel) 'Windows never echoes core stdout or sensitive fields on a nonzero exit'

    [System.IO.File]::WriteAllText($coreFixtureExecutable, "@echo off`r`necho not-json-$sensitiveSentinel`r`nexit /b 0`r`n", [System.Text.ASCIIEncoding]::new())
    $coreInvalidJsonMessage = & $module {
        param($Package, $ReleasePath, $StatePath)
        try { Invoke-CoreCli -Action apply -Package $Package -ReleasePath $ReleasePath -SessionStatePath $StatePath -Port 9229 | Out-Null; return $null }
        catch { return $_.Exception.Message }
    } $corePackage $repaired.release_path (Join-Path $installRoot 'session-status.json')
    Assert-True ($coreInvalidJsonMessage -match 'invalid JSON' -and $coreInvalidJsonMessage -notmatch $sensitiveSentinel) 'Windows never echoes invalid core JSON or sensitive fields'
    Remove-Item -LiteralPath $coreFixtureExecutable -Force

    $projectedSession = [ordered]@{
        schemaVersion = 1; sessionId = '00000000-0000-4000-8000-000000000001'; command = 'apply'; state = 'applied'; platform = 'win32'; port = 9229
        target = [ordered]@{ id = 'fixture'; type = 'page'; title = $sensitiveSentinel; url = "https://$sensitiveSentinel.invalid"; webSocketDebuggerUrl = "ws://127.0.0.1:9229/$sensitiveSentinel" }
        theme = [ordered]@{ id = 'qq-2006'; name = 'fixture'; version = '1.0.0'; sha256 = ('b' * 64); root = $sensitiveSentinel }
        injection = [ordered]@{ scriptIdentifier = $sensitiveSentinel; appliedAt = '2026-07-22T00:00:00Z' }
        error = $null; createdAt = '2026-07-22T00:00:00Z'; updatedAt = '2026-07-22T00:00:00Z'
    }
    [System.IO.File]::WriteAllText((Join-Path $installRoot 'session-status.json'), ($projectedSession | ConvertTo-Json -Depth 10), [System.Text.UTF8Encoding]::new($false))
    $projectedStatus = Invoke-FixtureStatusWithAbsentCdp -InstallRoot $installRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $projectedSessionKeys = @($projectedStatus.session.PSObject.Properties.Name)
    $projectedStatusJson = $projectedStatus | ConvertTo-Json -Depth 20 -Compress
    Assert-True ($projectedStatus.ok -and ($projectedSessionKeys -join ',') -ceq ($expectedCoreSummaryKeys -join ',')) 'Windows status.session uses the same exact core public allowlist'
    Assert-True (-not $projectedStatusJson.Contains($sensitiveSentinel)) 'Windows status never exposes saved target metadata, injection identifiers or theme roots'
    Remove-Item -LiteralPath (Join-Path $installRoot 'session-status.json') -Force

    $startPlan = Invoke-CodexSkinCommand -Command start -InstallRoot $installRoot -DryRun -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True ($startPlan.ok -and $startPlan.dry_run -and $startPlan.bind_address -eq '127.0.0.1') 'start dry-run uses loopback and does not activate'
    $doctor = Invoke-FixtureDoctorWithAbsentCdp -InstallRoot $installRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True $doctor.ok 'doctor accepts a verified Appx fixture and managed release'
    $inactivePurgeStatePath = Join-Path $installRoot 'install-state.json'
    $inactivePurgeState = Get-Content -LiteralPath $inactivePurgeStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    $inactivePurgeState | Add-Member -MemberType NoteProperty -Name executable -Value (Join-Path $fixtureApp 'Codex.exe') -Force
    [System.IO.File]::WriteAllText($inactivePurgeStatePath, ($inactivePurgeState | ConvertTo-Json -Depth 20), [System.Text.UTF8Encoding]::new($false))
    $inactivePurgeStateBefore = [System.IO.File]::ReadAllText($inactivePurgeStatePath, [System.Text.Encoding]::UTF8)
    $readyPurgeError = $null
    try { Invoke-FixturePurgeWithCdpState -CdpState ready -InstallRoot $installRoot -DryRun | Out-Null }
    catch { $readyPurgeError = $_.Exception.Message }
    $untrustedPurgeError = $null
    try { Invoke-FixturePurgeWithCdpState -CdpState untrusted -InstallRoot $installRoot -DryRun | Out-Null }
    catch { $untrustedPurgeError = $_.Exception.Message }
    $inactivePurgeStateAfter = [System.IO.File]::ReadAllText($inactivePurgeStatePath, [System.Text.Encoding]::UTF8)
    Assert-True ($readyPurgeError -match 'CDP port 9229 is ready' -and $untrustedPurgeError -match 'CDP port 9229 is untrusted' -and
        $inactivePurgeStateAfter -ceq $inactivePurgeStateBefore -and (Test-Path -LiteralPath $repaired.release_path -PathType Container)) 'purge fails closed on ready or untrusted CDP even when state and session are inactive, preserving state plus engine' "ready=$readyPurgeError; untrusted=$untrustedPurgeError"

    $purgePlan = Invoke-FixturePurgeWithCdpState -CdpState absent -InstallRoot $installRoot -DryRun
    Assert-True ($purgePlan.ok -and (Test-Path -LiteralPath $installRoot)) 'purge dry-run does not remove state'

    $confirmationRejected = $false
    try { Invoke-FixturePurgeWithCdpState -CdpState absent -InstallRoot $installRoot -Yes -Confirm 'wrong phrase' | Out-Null }
    catch { $confirmationRejected = $true }
    Assert-True $confirmationRejected 'purge rejects incomplete/non-matching confirmation'
    Assert-True (Test-Path -LiteralPath $installRoot) 'rejected purge leaves state intact'

    $corruptCleanupSessionPath = Join-Path $installRoot 'session-status.json'
    Write-FixtureActiveSession -Path $corruptCleanupSessionPath
    [System.IO.File]::AppendAllText((Join-Path $repaired.release_path 'core\errors.mjs'), 'corrupt-before-uninstall', [System.Text.UTF8Encoding]::new($false))
    $uninstalled = & $module {
        param($FixtureRoot, $FixtureManifest)
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); throw [System.Net.Sockets.SocketException]::new(10061) }
        function Get-NetTCPConnection { param($State, $LocalPort, $ErrorAction); @() }
        try { Invoke-CodexSkinCommand -Command uninstall -InstallRoot $FixtureRoot -AppxManifestPath $FixtureManifest -PackageFamilyName 'OpenAI.Codex_fixture' }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } $installRoot (Join-Path $fixtureApp 'AppxManifest.xml')
    Assert-True ($uninstalled.ok -and -not (Test-Path -LiteralPath (Join-Path $installRoot 'engine'))) 'uninstall removes only the managed engine'
    Assert-True $uninstalled.restore.skipped_corrupt_core 'uninstall never executes a corrupt core after confirming CDP is absent'
    $corruptCleanupSessionActive = & $module { param($Path) Test-SessionMayBeApplied -Path $Path -Port 9229 } $corruptCleanupSessionPath
    $corruptCleanupTombstone = Get-Content -LiteralPath $corruptCleanupSessionPath -Raw -Encoding UTF8 | ConvertFrom-Json
    Assert-True (-not $corruptCleanupSessionActive -and $corruptCleanupTombstone.state -eq 'removed' -and $null -eq $corruptCleanupTombstone.injection) 'corrupt-core restore writes an inactive session tombstone after CDP absence is proven'
    Assert-True ((-not (Test-Path -LiteralPath $installed1.launcher)) -and (-not (Test-Path -LiteralPath $installed1.shortcut))) 'uninstall removes owned Windows launcher entries'
    Assert-True (Test-Path -LiteralPath (Join-Path $installRoot 'install-state.json')) 'uninstall retains diagnostic state'
    $postUninstallDoctor = Invoke-FixtureDoctorWithAbsentCdp -InstallRoot $installRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True $postUninstallDoctor.ok 'doctor treats a valid installed:false diagnostic state as optional'
    $repeatUninstall = Invoke-FixtureCleanupWithAbsentCdp -Command uninstall -InstallRoot $installRoot -DryRun -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True ($repeatUninstall.ok -and $repeatUninstall.already_inactive -and $repeatUninstall.diagnostic_state_retained -and -not $repeatUninstall.PSObject.Properties['already_uninstalled']) 'an installed:false diagnostic state is inactive but never mislabeled already_uninstalled'
    $purged = Invoke-FixturePurgeWithCdpState -CdpState absent -InstallRoot $installRoot -Yes -Confirm 'PURGE-CODEX-QQ-SKIN'
    Assert-True ($purged.ok -and -not (Test-Path -LiteralPath $installRoot)) 'purge removes state after both confirmations'

    $invalidJsonInstall = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $invalidJsonStateRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $invalidJsonStatePath = Join-Path $invalidJsonStateRoot 'install-state.json'
    [System.IO.File]::WriteAllText($invalidJsonStatePath, '{not-json-SENSITIVE_STATE_CONTENT', [System.Text.UTF8Encoding]::new($false))
    $invalidJsonStatus = Invoke-FixtureStatusWithAbsentCdp -InstallRoot $invalidJsonStateRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True (-not $invalidJsonStatus.ok -and $invalidJsonStatus.state_classification -eq 'inconsistent' -and $invalidJsonStatus.state_issue -eq 'state_invalid_json' -and -not $invalidJsonStatus.release_path) 'status returns ok=false for corrupt install-state JSON without trusting a pointer'
    $invalidJsonUninstallError = $null
    try { Invoke-CodexSkinCommand -Command uninstall -InstallRoot $invalidJsonStateRoot -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null }
    catch { $invalidJsonUninstallError = $_.Exception.Message }
    Assert-True ($invalidJsonUninstallError -match 'inconsistent managed state' -and (Test-Path -LiteralPath $invalidJsonInstall.release_path -PathType Container)) 'uninstall fails closed on corrupt state JSON and preserves the engine'

    $outsidePointerInstall = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $outsidePointerRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $outsidePointerStatePath = Join-Path $outsidePointerRoot 'install-state.json'
    $outsidePointerState = Get-Content -LiteralPath $outsidePointerStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    $outsidePointerSentinel = Join-Path $testRoot ('outside-release-SENSITIVE-' + $outsidePointerState.tree_sha256)
    $outsidePointerState.release_path = $outsidePointerSentinel
    [System.IO.File]::WriteAllText($outsidePointerStatePath, ($outsidePointerState | ConvertTo-Json -Depth 20), [System.Text.UTF8Encoding]::new($false))
    $outsidePointerStatus = Invoke-FixtureStatusWithAbsentCdp -InstallRoot $outsidePointerRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $outsidePointerStatusJson = $outsidePointerStatus | ConvertTo-Json -Depth 20 -Compress
    Assert-True (-not $outsidePointerStatus.ok -and $outsidePointerStatus.state_issue -eq 'state_invalid_release_pointer' -and -not $outsidePointerStatus.release_path -and -not $outsidePointerStatus.verification) 'status rejects an out-of-root release pointer before managed-release scanning'
    Assert-True (-not $outsidePointerStatusJson.Contains($outsidePointerSentinel)) 'status never reflects an out-of-root active pointer back to public output'

    $enabledMissingPointerInstall = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $enabledMissingPointerRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $enabledMissingPointerStatePath = Join-Path $enabledMissingPointerRoot 'install-state.json'
    $enabledMissingPointerState = Get-Content -LiteralPath $enabledMissingPointerStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    $enabledMissingPointerState.enabled = $true
    $enabledMissingPointerState.PSObject.Properties.Remove('release_path')
    [System.IO.File]::WriteAllText($enabledMissingPointerStatePath, ($enabledMissingPointerState | ConvertTo-Json -Depth 20), [System.Text.UTF8Encoding]::new($false))
    $enabledMissingPointerStatus = Invoke-FixtureStatusWithAbsentCdp -InstallRoot $enabledMissingPointerRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True (-not $enabledMissingPointerStatus.ok -and $enabledMissingPointerStatus.state_issue -eq 'state_enabled_with_invalid_pointer') 'status returns ok=false when enabled state has no active release pointer'
    $enabledMissingPointerInstallError = $null
    try { Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $enabledMissingPointerRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null }
    catch { $enabledMissingPointerInstallError = $_.Exception.Message }
    Assert-True ($enabledMissingPointerInstallError -match 'state_enabled_with_invalid_pointer' -and (Test-Path -LiteralPath $enabledMissingPointerInstall.release_path -PathType Container)) 'install refuses enabled state with a missing active pointer and preserves the engine'

    $missingStateInstall = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $missingStateRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Remove-Item -LiteralPath (Join-Path $missingStateRoot 'install-state.json') -Force
    $missingStateUninstallError = $null
    try { Invoke-CodexSkinCommand -Command uninstall -InstallRoot $missingStateRoot -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null }
    catch { $missingStateUninstallError = $_.Exception.Message }
    Assert-True ($missingStateUninstallError -match 'state_missing_with_residue' -and (Test-Path -LiteralPath $missingStateInstall.release_path -PathType Container)) 'uninstall fails closed when state is missing but managed engine, launcher or shortcut residue remains'

    $cleanAbsentUninstall = Invoke-CodexSkinCommand -Command uninstall -InstallRoot $cleanAbsentRoot -DryRun -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True ($cleanAbsentUninstall.ok -and $cleanAbsentUninstall.already_uninstalled -and -not (Test-Path -LiteralPath $cleanAbsentRoot)) 'only a missing state with no managed residue is reported already_uninstalled'

    $enabledCorruptInstall = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $enabledCorruptRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $enabledCorruptStatePath = Join-Path $enabledCorruptRoot 'install-state.json'
    $enabledCorruptState = Get-Content -LiteralPath $enabledCorruptStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    $enabledCorruptState.enabled = $true
    [System.IO.File]::WriteAllText($enabledCorruptStatePath, ($enabledCorruptState | ConvertTo-Json -Depth 20), [System.Text.UTF8Encoding]::new($false))
    $enabledCorruptFile = Join-Path $enabledCorruptInstall.release_path 'themes\qq-2006\skin.css'
    [System.IO.File]::AppendAllText($enabledCorruptFile, 'enabled-active-corruption-sentinel', [System.Text.UTF8Encoding]::new($false))
    $enabledCorruptReleaseParent = Split-Path -Parent $enabledCorruptInstall.release_path
    $enabledCorruptQuarantineBefore = @(Get-ChildItem -LiteralPath $enabledCorruptReleaseParent -Directory -Filter '*.corrupt-*').Count
    $enabledCorruptStateBefore = [System.IO.File]::ReadAllText($enabledCorruptStatePath, [System.Text.Encoding]::UTF8)
    $enabledCorruptRetryError = $null
    try { Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $enabledCorruptRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null }
    catch { $enabledCorruptRetryError = $_.Exception.Message }
    $enabledCorruptQuarantineAfter = @(Get-ChildItem -LiteralPath $enabledCorruptReleaseParent -Directory -Filter '*.corrupt-*').Count
    $enabledCorruptStateAfter = [System.IO.File]::ReadAllText($enabledCorruptStatePath, [System.Text.Encoding]::UTF8)
    $enabledCorruptFileAfter = [System.IO.File]::ReadAllText($enabledCorruptFile, [System.Text.Encoding]::UTF8)
    Assert-True ($enabledCorruptRetryError -match '^restore_required:' -and $enabledCorruptRetryError -match 'Run restore before install' -and
        (Test-Path -LiteralPath $enabledCorruptInstall.release_path -PathType Container) -and $enabledCorruptFileAfter.Contains('enabled-active-corruption-sentinel') -and
        $enabledCorruptQuarantineAfter -eq $enabledCorruptQuarantineBefore -and $enabledCorruptStateAfter -ceq $enabledCorruptStateBefore) 'install refuses an enabled corrupt active release before quarantine, replacement or state writes'

    $absentRestoreInstall = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $absentRestoreRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $absentRestoreStatePath = Join-Path $absentRestoreRoot 'install-state.json'
    $absentRestoreState = Get-Content -LiteralPath $absentRestoreStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    $absentRestoreState.enabled = $true
    [System.IO.File]::WriteAllText($absentRestoreStatePath, ($absentRestoreState | ConvertTo-Json -Depth 20), [System.Text.UTF8Encoding]::new($false))
    $absentRestoreSessionPath = Join-Path $absentRestoreRoot 'session-status.json'
    Write-FixtureActiveSession -Path $absentRestoreSessionPath
    $absentRestoreResult = Invoke-FixtureCleanupWithAbsentCdp -Command restore -InstallRoot $absentRestoreRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $absentRestoreSessionActive = & $module { param($Path) Test-SessionMayBeApplied -Path $Path -Port 9229 } $absentRestoreSessionPath
    $absentRestoreTombstone = Get-Content -LiteralPath $absentRestoreSessionPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $absentRestoreStateAfter = Get-Content -LiteralPath $absentRestoreStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    $expectedTombstoneKeys = 'schemaVersion,sessionId,command,state,platform,port,target,theme,injection,error,createdAt,updatedAt'
    Assert-True ($absentRestoreResult.ok -and $absentRestoreResult.already_inactive -and -not $absentRestoreSessionActive -and -not $absentRestoreStateAfter.enabled -and
        (($absentRestoreTombstone.PSObject.Properties.Name -join ',') -ceq $expectedTombstoneKeys) -and $absentRestoreTombstone.command -eq 'remove' -and
        $absentRestoreTombstone.state -eq 'removed' -and $null -eq $absentRestoreTombstone.target -and $null -eq $absentRestoreTombstone.theme -and
        $null -eq $absentRestoreTombstone.injection -and $null -eq $absentRestoreTombstone.error) 'regular restore replaces stale applied session state with a complete inactive tombstone only after CDP absence is proven'
    $absentRestoreUninstall = Invoke-FixtureCleanupWithAbsentCdp -Command uninstall -InstallRoot $absentRestoreRoot -ManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $absentRestorePurge = Invoke-FixturePurgeWithCdpState -CdpState absent -InstallRoot $absentRestoreRoot -Yes -Confirm 'PURGE-CODEX-QQ-SKIN'
    Assert-True ($absentRestoreUninstall.ok -and $absentRestorePurge.ok -and -not (Test-Path -LiteralPath $absentRestoreRoot)) 'inactive tombstone allows subsequent uninstall and purge cleanup to complete'

    $ancestorTargetParent = Join-Path $testRoot 'reparse-ancestor-target'
    $ancestorTargetRoot = Join-Path $ancestorTargetParent 'CodexQQSkin'
    $ancestorJunction = Join-Path $testRoot 'reparse-ancestor-link'
    [System.IO.Directory]::CreateDirectory($ancestorTargetRoot) | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $ancestorTargetRoot 'install-state.json'), '{invalid-json-that-must-not-be-read', [System.Text.UTF8Encoding]::new($false))
    New-Item -ItemType Junction -Path $ancestorJunction -Target $ancestorTargetParent | Out-Null
    try {
        $ancestorLayout = Get-CodexSkinLayout -InstallRoot (Join-Path $ancestorJunction 'CodexQQSkin')
        $ancestorDisposition = & $module { param($Layout) Get-InstallStateDisposition -Layout $Layout } $ancestorLayout
        Assert-True ($ancestorDisposition.classification -eq 'inconsistent' -and $ancestorDisposition.code -eq 'state_path_reparse') 'state disposition rejects a junction ancestor before reading even invalid install-state JSON'
    }
    finally {
        if (Test-Path -LiteralPath $ancestorJunction) {
            $ancestorJunctionItem = Get-Item -LiteralPath $ancestorJunction -Force
            if (-not ($ancestorJunctionItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
                throw "Refusing fixture cleanup because the expected junction is a real directory: $ancestorJunction"
            }
            [System.IO.Directory]::Delete($ancestorJunction)
        }
    }

    $releaseReparseRoot = Join-Path $testRoot 'release-reparse\CodexQQSkin'
    $releaseReparseTarget = Join-Path $testRoot 'release-reparse-target'
    $releaseReparseLink = Join-Path $releaseReparseRoot 'engine\releases'
    $releaseReparseDigest = 'c' * 64
    [System.IO.Directory]::CreateDirectory((Split-Path -Parent $releaseReparseLink)) | Out-Null
    [System.IO.Directory]::CreateDirectory((Join-Path $releaseReparseTarget $releaseReparseDigest)) | Out-Null
    New-Item -ItemType Junction -Path $releaseReparseLink -Target $releaseReparseTarget | Out-Null
    try {
        $releaseReparseState = [ordered]@{
            schema_version = 1; product = 'CodexQQSkin'; installed = $true; enabled = $false
            release_path = Join-Path $releaseReparseLink $releaseReparseDigest; tree_sha256 = $releaseReparseDigest; port = 9229
        }
        [System.IO.File]::WriteAllText((Join-Path $releaseReparseRoot 'install-state.json'), ($releaseReparseState | ConvertTo-Json -Depth 10), [System.Text.UTF8Encoding]::new($false))
        $releaseReparseLayout = Get-CodexSkinLayout -InstallRoot $releaseReparseRoot
        $releaseReparseDisposition = & $module { param($Layout) Get-InstallStateDisposition -Layout $Layout } $releaseReparseLayout
        Assert-True ($releaseReparseDisposition.classification -eq 'inconsistent' -and $releaseReparseDisposition.code -eq 'state_invalid_release_pointer' -and -not $releaseReparseDisposition.release_path) 'release pointer validation rejects a releases-root junction before any managed-release recursion'
    }
    finally {
        if (Test-Path -LiteralPath $releaseReparseLink) {
            $releaseReparseLinkItem = Get-Item -LiteralPath $releaseReparseLink -Force
            if (-not ($releaseReparseLinkItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
                throw "Refusing fixture cleanup because the expected junction is a real directory: $releaseReparseLink"
            }
            [System.IO.Directory]::Delete($releaseReparseLink)
        }
    }
}
finally {
    if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
    if ($null -eq $oldPlatformTest) { Remove-Item Env:CODEX_SKIN_PLATFORM_TEST -ErrorAction SilentlyContinue }
    else { $env:CODEX_SKIN_PLATFORM_TEST = $oldPlatformTest }
    if ($null -eq $oldPlatformTestRoot) { Remove-Item Env:CODEX_SKIN_PLATFORM_TEST_ROOT -ErrorAction SilentlyContinue }
    else { $env:CODEX_SKIN_PLATFORM_TEST_ROOT = $oldPlatformTestRoot }
    if ($null -eq $oldTemp) { Remove-Item Env:TEMP -ErrorAction SilentlyContinue }
    else { $env:TEMP = $oldTemp }
    if ($null -eq $oldTmp) { Remove-Item Env:TMP -ErrorAction SilentlyContinue }
    else { $env:TMP = $oldTmp }
}

$result = [ordered]@{
    ok       = ($failures.Count -eq 0)
    passed   = $passes.Count
    failed   = $failures.Count
    failures = @($failures)
}
$result | ConvertTo-Json -Depth 5 -Compress
if ($failures.Count -gt 0) { exit 1 }
