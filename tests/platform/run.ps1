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
    'CERTIFIED_APP_VERSIONS=("26.715.4045")',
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

Import-Module $modulePath -Force
[System.IO.Directory]::CreateDirectory($ScratchRoot) | Out-Null
$ScratchRoot = [System.IO.Path]::GetFullPath($ScratchRoot)
$testRoot = Join-Path $ScratchRoot ('codex-skin-platform-{0}' -f [Guid]::NewGuid().ToString('N'))
$source = Join-Path $testRoot 'source'
$installRoot = Join-Path $testRoot 'CodexQQSkin'
$dryRunRoot = Join-Path $testRoot 'dry-run\CodexQQSkin'
$unsafeRoot = Join-Path $testRoot 'unsafe\CodexQQSkin'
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

    $freshDoctor = Invoke-CodexSkinCommand -Command doctor -InstallRoot $dryRunRoot -DryRun -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    Assert-True $freshDoctor.ok 'doctor treats a fresh managed release as optional when the Appx identity is verified'
    $certifiedCheck = @($freshDoctor.checks | Where-Object { $_.name -eq 'codex_version' })[0]
    Assert-True ($certifiedCheck.ok -and $certifiedCheck.certified -and -not $certifiedCheck.warning) 'doctor records a certified Appx version without warning'

    $newVersionDoctor = Invoke-CodexSkinCommand -Command doctor -InstallRoot $dryRunRoot -DryRun -AppxManifestPath (Join-Path $newVersionFixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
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
    $module = Get-Module CodexSkin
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
                    'doctor' { Invoke-CodexSkinCommand -Command doctor -InstallRoot $FixtureRoot -DryRun }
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
    $listenerWithoutIdentity = & $module {
        param($FixturePort)
        function Invoke-WebRequest {
            param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing)
            $body = [pscustomobject]@{ webSocketDebuggerUrl = "ws://127.0.0.1:$FixturePort/devtools/browser/fixture"; Browser = 'fixture' }
            [pscustomobject]@{ Content = ($body | ConvertTo-Json -Compress) }
        }
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $LocalPort; OwningProcess = $PID }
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
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $LocalPort; OwningProcess = $PID }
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
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $LocalPort; OwningProcess = $PID }
        }
        try { Test-CdpEndpoint -Port $FixturePort }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } 19232
    Assert-True ($timeoutEndpoint.listener_present -and -not $timeoutEndpoint.listener_absent -and -not $timeoutEndpoint.http_responding -and $timeoutEndpoint.binding_error -match 'fixture timeout') 'a timed-out CDP probe with a visible listener remains present and untrusted'

    $ambiguousTimeoutEndpoint = & $module {
        param($FixturePort)
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); throw [System.TimeoutException]::new('fixture timeout') }
        function Get-NetTCPConnection { param($State, $LocalPort, $ErrorAction); @() }
        try { Test-CdpEndpoint -Port $FixturePort }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } 19235
    Assert-True (-not $ambiguousTimeoutEndpoint.listener_present -and -not $ambiguousTimeoutEndpoint.listener_absent -and -not $ambiguousTimeoutEndpoint.http_responding) 'a timeout is indeterminate rather than inactive even when a listener snapshot is empty'

    $absentEndpoint = & $module {
        param($FixturePort)
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); throw [System.Net.Sockets.SocketException]::new(10061) }
        function Get-NetTCPConnection { param($State, $LocalPort, $ErrorAction); @() }
        try { Test-CdpEndpoint -Port $FixturePort }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } 19233
    Assert-True ($absentEndpoint.listener_absent -and -not $absentEndpoint.listener_present -and -not $absentEndpoint.http_responding) 'only explicit listener absence plus a failed HTTP probe is classified inactive'

    $sessionFixture = Join-Path $testRoot 'session-active.json'
    [System.IO.File]::WriteAllText($sessionFixture, '{"state":"applied","port":9229,"injection":{"scriptIdentifier":"fixture"}}', [System.Text.UTF8Encoding]::new($false))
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
    Assert-True ($installed1.package_version -eq '26.715.4045.0' -and $installed1.version_certified) 'install records the certified Appx version'
    $verified = Invoke-CodexSkinCommand -Command verify -InstallRoot $installRoot
    Assert-True ($verified.ok -and $verified.checked_files -eq $fixtureFiles.Count) 'verify checks the installed release'
    $launcherResult = @(& $installed1.launcher verify) -join "`n"
    Assert-True (($launcherResult | ConvertFrom-Json).fixture_launcher) 'installed launcher verifies and executes its managed entrypoint'

    $unsafeInstalled = Invoke-CodexSkinCommand -Command install -SourceRoot $source -InstallRoot $unsafeRoot -NoLaunch -AppxManifestPath (Join-Path $fixtureApp 'AppxManifest.xml') -PackageFamilyName 'OpenAI.Codex_fixture'
    $unsafeStatePath = Join-Path $unsafeRoot 'install-state.json'
    $unsafeState = Get-Content -LiteralPath $unsafeStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    $unsafeState | Add-Member -MemberType NoteProperty -Name enabled -Value $true -Force
    [System.IO.File]::WriteAllText($unsafeStatePath, ($unsafeState | ConvertTo-Json -Depth 20), [System.Text.UTF8Encoding]::new($false))
    $malformedRestoreError = & $module {
        param($FixtureRoot, $FixtureManifest)
        function Invoke-WebRequest {
            param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing)
            [pscustomobject]@{ Content = '{"webSocketDebuggerUrl":"ws://example.invalid/devtools/browser/fixture","Browser":"fixture-http-responder"}' }
        }
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $LocalPort; OwningProcess = $PID }
        }
        try { Invoke-CodexSkinCommand -Command restore -InstallRoot $FixtureRoot -AppxManifestPath $FixtureManifest -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null; return $null }
        catch { return $_.Exception.Message }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } $unsafeRoot (Join-Path $fixtureApp 'AppxManifest.xml')
    $unsafeStateAfterRestore = Get-Content -LiteralPath $unsafeStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    Assert-True ($malformedRestoreError -match 'present or cannot be verified' -and $unsafeStateAfterRestore.enabled -and (Test-Path -LiteralPath (Join-Path $unsafeRoot 'engine'))) 'restore fails closed on malformed HTTP/CDP metadata and preserves enabled state plus engine'

    $timeoutUninstallError = & $module {
        param($FixtureRoot, $FixtureManifest)
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); throw [System.TimeoutException]::new('fixture timeout') }
        function Get-NetTCPConnection {
            param($State, $LocalPort, $ErrorAction)
            [pscustomobject]@{ LocalAddress = '127.0.0.1'; LocalPort = $LocalPort; OwningProcess = $PID }
        }
        try { Invoke-CodexSkinCommand -Command uninstall -InstallRoot $FixtureRoot -AppxManifestPath $FixtureManifest -PackageFamilyName 'OpenAI.Codex_fixture' | Out-Null; return $null }
        catch { return $_.Exception.Message }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } $unsafeRoot (Join-Path $fixtureApp 'AppxManifest.xml')
    $unsafeStateAfterUninstall = Get-Content -LiteralPath $unsafeStatePath -Raw -Encoding UTF8 | ConvertFrom-Json
    Assert-True ($timeoutUninstallError -match 'present or cannot be verified' -and $unsafeStateAfterUninstall.enabled -and (Test-Path -LiteralPath (Join-Path $unsafeRoot 'engine'))) 'uninstall fails closed on a timed-out visible listener and preserves enabled state plus engine'

    $activePurgeError = $null
    try { Invoke-CodexSkinCommand -Command purge -InstallRoot $unsafeRoot -Yes -Confirm 'PURGE-CODEX-QQ-SKIN' | Out-Null }
    catch { $activePurgeError = $_.Exception.Message }
    Assert-True ($activePurgeError -match 'Refusing to purge enabled' -and (Test-Path -LiteralPath (Join-Path $unsafeRoot 'engine'))) 'purge refuses enabled state even with confirmations and preserves the recovery engine'
    $unsafeStateAfterUninstall | Add-Member -MemberType NoteProperty -Name enabled -Value $false -Force
    [System.IO.File]::WriteAllText($unsafeStatePath, ($unsafeStateAfterUninstall | ConvertTo-Json -Depth 20), [System.Text.UTF8Encoding]::new($false))
    Invoke-CodexSkinCommand -Command purge -InstallRoot $unsafeRoot -Yes -Confirm 'PURGE-CODEX-QQ-SKIN' | Out-Null

    $tampered = Join-Path $installed1.release_path 'themes\qq-2006\skin.css'
    [System.IO.File]::AppendAllText($tampered, 'tampered', [System.Text.UTF8Encoding]::new($false))
    $tamperResult = Invoke-CodexSkinCommand -Command verify -InstallRoot $installRoot
    Assert-True (-not $tamperResult.ok) 'verify rejects a tampered managed file'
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
    Assert-True ($app.package_version -eq '26.715.4045.0' -and $app.version_certified -and -not $app.warning) 'Appx manifest resolves an explicitly certified version'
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
    $uninstalled = & $module {
        param($FixtureRoot, $FixtureManifest)
        function Invoke-WebRequest { param($Uri, $Method, $TimeoutSec, [switch]$UseBasicParsing); throw [System.Net.Sockets.SocketException]::new(10061) }
        function Get-NetTCPConnection { param($State, $LocalPort, $ErrorAction); @() }
        try { Invoke-CodexSkinCommand -Command uninstall -InstallRoot $FixtureRoot -AppxManifestPath $FixtureManifest -PackageFamilyName 'OpenAI.Codex_fixture' }
        finally { Remove-Item Function:Invoke-WebRequest -Force; Remove-Item Function:Get-NetTCPConnection -Force }
    } $installRoot (Join-Path $fixtureApp 'AppxManifest.xml')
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
