Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$script:ProductName = 'CodexQQSkin'
$script:PurgePhrase = 'PURGE-CODEX-QQ-SKIN'
$script:OfficialPackageName = 'OpenAI.Codex'
$script:OfficialPackageFamilyName = 'OpenAI.Codex_2p2nqsd0c76g0'
$script:CertifiedPackageVersions = @('26.715.4045.0')
$script:RootMarkerName = '.codex-qq-skin-root'
$script:EngineMarkerName = '.codex-qq-skin-engine'
$script:RootMarkerContent = "CodexQQSkin managed state root v1`n"
$script:EngineMarkerContent = "CodexQQSkin managed engine root v1`n"
$script:ManagedRuntimeFiles = @(
    'install.ps1',
    'windows\codex-skin.ps1',
    'windows\CodexSkin.psm1',
    'core\cdp-client.mjs',
    'core\cli.mjs',
    'core\discovery.mjs',
    'core\document-policy.mjs',
    'core\errors.mjs',
    'core\injection.mjs',
    'core\security.mjs',
    'core\session.mjs',
    'core\surface.mjs',
    'core\theme-loader.mjs',
    'core\websocket.mjs',
    'themes\qq-2006\theme.json',
    'themes\qq-2006\skin.css',
    'themes\qq-2006\renderer.js',
    'themes\qq-2006\assets\codex-blue.png',
    'themes\qq-2006\assets\developer-avatar.png'
)

function Get-UtcTimestamp {
    [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
}

function Get-FullPath {
    param([Parameter(Mandatory)][string]$Path)
    [System.IO.Path]::GetFullPath($Path)
}

function Get-PlatformTestScratchRoot {
    if ([string]$env:CODEX_SKIN_PLATFORM_TEST -ne '1') { return $null }
    $rawRoot = [string]$env:CODEX_SKIN_PLATFORM_TEST_ROOT
    if (-not $rawRoot -or -not [System.IO.Path]::IsPathRooted($rawRoot)) {
        throw 'CODEX_SKIN_PLATFORM_TEST_ROOT must be an explicit absolute scratch root when fixture mode is enabled.'
    }
    $root = Get-FullPath $rawRoot
    if ($rawRoot.TrimEnd('\', '/') -ine $root.TrimEnd('\', '/')) {
        throw 'CODEX_SKIN_PLATFORM_TEST_ROOT must already be a normalized absolute path.'
    }
    if ((Split-Path -Leaf $root) -cnotmatch '^codex-skin-platform-[0-9a-f]{32}$') {
        throw 'CODEX_SKIN_PLATFORM_TEST_ROOT must be a unique codex-skin-platform-<guid> scratch directory.'
    }
    if (-not $env:TEMP -or -not [System.IO.Path]::IsPathRooted([string]$env:TEMP)) {
        throw 'Fixture mode requires an absolute current TEMP directory.'
    }
    $tempRoot = Get-FullPath ([string]$env:TEMP)
    $expectedParent = Get-FullPath (Split-Path -Parent $root)
    if ($expectedParent -ine $tempRoot) {
        throw "CODEX_SKIN_PLATFORM_TEST_ROOT must be a direct child of the current TEMP directory: $tempRoot"
    }
    if (-not (Test-Path -LiteralPath $root -PathType Container)) {
        throw "CODEX_SKIN_PLATFORM_TEST_ROOT does not exist: $root"
    }
    Assert-NoReparseAncestors -Path $tempRoot
    Assert-NoReparseAncestors -Path $root
    Assert-NoReparsePoints -Path $root
    return $root
}

function Assert-PlatformTestPath {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$ScratchRoot,
        [Parameter(Mandatory)][string]$Description
    )
    $full = Get-FullPath $Path
    $root = Get-FullPath $ScratchRoot
    $prefix = $root.TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
    if (-not $full.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Fixture $Description must stay inside CODEX_SKIN_PLATFORM_TEST_ROOT: $full"
    }
    Assert-NoReparseAncestors -Path $full
    return $full
}

function Assert-PlatformTestLayout {
    param(
        [Parameter(Mandatory)]$Layout,
        [Parameter(Mandatory)][string]$ScratchRoot
    )
    foreach ($entry in @(
            @{ path = $Layout.Root; description = 'install root' },
            @{ path = $Layout.EngineRoot; description = 'engine root' },
            @{ path = $Layout.InstallStatePath; description = 'state path' },
            @{ path = $Layout.SessionStatePath; description = 'session path' }
        )) {
        Assert-PlatformTestPath -Path $entry.path -ScratchRoot $ScratchRoot -Description $entry.description | Out-Null
    }
}

function Get-RelativePathCompat {
    param(
        [Parameter(Mandatory)][string]$BasePath,
        [Parameter(Mandatory)][string]$TargetPath
    )
    $base = Get-FullPath $BasePath
    if (-not $base.EndsWith([System.IO.Path]::DirectorySeparatorChar)) {
        $base += [System.IO.Path]::DirectorySeparatorChar
    }
    $baseUri = [Uri]$base
    $targetUri = [Uri](Get-FullPath $TargetPath)
    [Uri]::UnescapeDataString($baseUri.MakeRelativeUri($targetUri).ToString()).Replace('/', [System.IO.Path]::DirectorySeparatorChar)
}

function Get-CodexSkinLayout {
    [CmdletBinding()]
    param([string]$InstallRoot)

    if (-not $InstallRoot) {
        if (-not $env:LOCALAPPDATA) {
            throw 'LOCALAPPDATA is not set; pass -InstallRoot explicitly.'
        }
        $InstallRoot = Join-Path $env:LOCALAPPDATA $script:ProductName
    }
    $root = Get-FullPath $InstallRoot
    $defaultRoot = if ($env:LOCALAPPDATA) { Get-FullPath (Join-Path $env:LOCALAPPDATA $script:ProductName) } else { $null }
    $binRoot = Join-Path $root 'bin'
    $shortcutPath = if ($defaultRoot -and $root -ieq $defaultRoot -and $env:APPDATA) {
        Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Codex QQ Skin.lnk'
    }
    else { Join-Path $root 'shortcuts\Codex QQ Skin.lnk' }
    [pscustomobject]@{
        Root             = $root
        EngineRoot       = Join-Path $root 'engine'
        ReleasesRoot     = Join-Path $root 'engine\releases'
        InstallStatePath = Join-Path $root 'install-state.json'
        SessionStatePath = Join-Path $root 'session-status.json'
        LogRoot          = Join-Path $root 'logs'
        BinRoot          = $binRoot
        LauncherScript   = Join-Path $binRoot 'codex-qq-skin.ps1'
        LauncherCommand  = Join-Path $binRoot 'codex-qq-skin.cmd'
        ShortcutPath     = Get-FullPath $shortcutPath
    }
}

function Get-ManagedSourceFiles {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$SourceRoot)

    $root = Get-FullPath $SourceRoot
    if (-not (Test-Path -LiteralPath $root -PathType Container)) {
        throw "Source root does not exist: $root"
    }
    $rootPrefix = $root.TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
    $relativePaths = [string[]]@($script:ManagedRuntimeFiles)
    [Array]::Sort($relativePaths, [StringComparer]::Ordinal)
    $files = foreach ($relative in $relativePaths) {
        $path = Get-FullPath (Join-Path $root $relative)
        if (-not $path.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Managed runtime path escaped the source root: $relative"
        }
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
            throw "Required managed source file is missing: $relative"
        }
        Assert-NoReparseAncestors -Path $path
        $item = Get-Item -LiteralPath $path -Force
        if (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "Managed source files must not be reparse points: $path"
        }
        [System.IO.FileInfo]$item
    }
    @($files)
}

function Get-Sha256ForText {
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Text)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [System.Text.UTF8Encoding]::new($false).GetBytes($Text)
        ([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant()
    }
    finally {
        $sha.Dispose()
    }
}

function Get-FileSha256 {
    param([Parameter(Mandatory)][string]$Path)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $stream = $null
    try {
        $stream = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
        ([BitConverter]::ToString($sha.ComputeHash($stream))).Replace('-', '').ToLowerInvariant()
    }
    finally {
        if ($stream) { $stream.Dispose() }
        $sha.Dispose()
    }
}

function Get-ManagedTreeDigest {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$SourceRoot)

    $root = Get-FullPath $SourceRoot
    $entries = foreach ($file in (Get-ManagedSourceFiles -SourceRoot $root)) {
        $relative = (Get-RelativePathCompat -BasePath $root -TargetPath $file.FullName).Replace('\', '/')
        if ($relative.Contains("`n") -or $relative.Contains("`r") -or $relative.Contains("`t")) {
            throw "Managed filenames may not contain tabs or newlines: $relative"
        }
        [pscustomobject]@{
            path   = $relative
            size   = [int64]$file.Length
            sha256 = Get-FileSha256 -Path $file.FullName
        }
    }
    $canonical = (($entries | ForEach-Object { '{0}  {1}  {2}' -f $_.sha256, $_.size, $_.path }) -join "`n")
    if ($entries.Count -gt 0) { $canonical += "`n" }
    [pscustomobject]@{
        tree_sha256 = Get-Sha256ForText -Text $canonical
        files       = @($entries)
    }
}

function Write-Utf8NoBomFile {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][AllowEmptyString()][string]$Content
    )
    [System.IO.File]::WriteAllText($Path, $Content, [System.Text.UTF8Encoding]::new($false))
}

function Write-JsonAtomic {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)]$Value
    )
    $parent = Split-Path -Parent $Path
    [System.IO.Directory]::CreateDirectory($parent) | Out-Null
    $temporary = Join-Path $parent ('.tmp-{0}.json' -f [Guid]::NewGuid().ToString('N'))
    try {
        Write-Utf8NoBomFile -Path $temporary -Content ($Value | ConvertTo-Json -Depth 20)
        if (Test-Path -LiteralPath $Path -PathType Leaf) {
            try {
                [System.IO.File]::Replace($temporary, $Path, $null, $true)
            }
            catch {
                Move-Item -LiteralPath $temporary -Destination $Path -Force
            }
        }
        else {
            Move-Item -LiteralPath $temporary -Destination $Path
        }
    }
    finally {
        if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary -Force }
    }
}

function Write-TextAtomic {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Content
    )
    $parent = Split-Path -Parent $Path
    [System.IO.Directory]::CreateDirectory($parent) | Out-Null
    $temporary = Join-Path $parent ('.tmp-{0}' -f [Guid]::NewGuid().ToString('N'))
    try {
        Write-Utf8NoBomFile -Path $temporary -Content $Content
        if (Test-Path -LiteralPath $Path -PathType Leaf) {
            try { [System.IO.File]::Replace($temporary, $Path, $null, $true) }
            catch { Move-Item -LiteralPath $temporary -Destination $Path -Force }
        }
        else { Move-Item -LiteralPath $temporary -Destination $Path }
    }
    finally {
        if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary -Force }
    }
}

function Initialize-OwnedDirectory {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$MarkerName,
        [Parameter(Mandatory)][string]$MarkerContent
    )
    if (Test-Path -LiteralPath $Path) {
        $item = Get-Item -LiteralPath $Path -Force
        if (-not $item.PSIsContainer) { throw "Managed directory path is not a directory: $Path" }
        if (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "Managed directory must not be a reparse point: $Path"
        }
        $marker = Join-Path $Path $MarkerName
        if (Test-Path -LiteralPath $marker -PathType Leaf) {
            $actual = [System.IO.File]::ReadAllText($marker, [System.Text.Encoding]::UTF8)
            if ($actual -cne $MarkerContent) { throw "Ownership marker is invalid: $marker" }
            return
        }
        if (@(Get-ChildItem -LiteralPath $Path -Force).Count -gt 0) {
            throw "Refusing to adopt a non-empty directory without a valid ownership marker: $Path"
        }
    }
    else {
        [System.IO.Directory]::CreateDirectory($Path) | Out-Null
    }
    Write-TextAtomic -Path (Join-Path $Path $MarkerName) -Content $MarkerContent
}

function Initialize-ManagedOwnership {
    param([Parameter(Mandatory)]$Layout)
    Assert-NoReparseAncestors -Path $Layout.Root
    Initialize-OwnedDirectory -Path $Layout.Root -MarkerName $script:RootMarkerName -MarkerContent $script:RootMarkerContent
    Initialize-OwnedDirectory -Path $Layout.EngineRoot -MarkerName $script:EngineMarkerName -MarkerContent $script:EngineMarkerContent
    Assert-NoReparsePoints -Path $Layout.Root
}

function Assert-OwnedDirectory {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$MarkerName,
        [Parameter(Mandatory)][string]$MarkerContent
    )
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $item = Get-Item -LiteralPath $Path -Force
    if (-not $item.PSIsContainer -or (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)) {
        throw "Refusing destructive operation on an unowned or redirected path: $Path"
    }
    $marker = Join-Path $Path $MarkerName
    if (-not (Test-Path -LiteralPath $marker -PathType Leaf)) { throw "Ownership marker is missing: $marker" }
    $actual = [System.IO.File]::ReadAllText($marker, [System.Text.Encoding]::UTF8)
    if ($actual -cne $MarkerContent) { throw "Ownership marker is invalid: $marker" }
}

function Assert-NoReparsePoints {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $rootItem = Get-Item -LiteralPath $Path -Force
    if (($rootItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Reparse point is not allowed: $Path" }
    if (-not $rootItem.PSIsContainer) { return }
    $stack = [System.Collections.Generic.Stack[System.IO.DirectoryInfo]]::new()
    $stack.Push([System.IO.DirectoryInfo]$rootItem)
    while ($stack.Count -gt 0) {
        $directory = $stack.Pop()
        foreach ($child in @(Get-ChildItem -LiteralPath $directory.FullName -Force)) {
            if (($child.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Reparse point is not allowed: $($child.FullName)" }
            if ($child.PSIsContainer) { $stack.Push([System.IO.DirectoryInfo]$child) }
        }
    }
}

function Assert-NoReparseAncestors {
    param([Parameter(Mandatory)][string]$Path)
    $probe = Get-FullPath $Path
    while ($probe) {
        if (Test-Path -LiteralPath $probe) {
            $item = Get-Item -LiteralPath $probe -Force
            if (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Managed path ancestor must not be a reparse point: $probe" }
        }
        $parent = Split-Path -Parent $probe
        if (-not $parent -or $parent -eq $probe) { break }
        $probe = $parent
    }
}

function Get-WindowsPowerShellExecutable {
    if (-not $env:SystemRoot) { throw 'SystemRoot is not set.' }
    $path = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Windows PowerShell was not found: $path" }
    Get-FullPath $path
}

function Get-LauncherContents {
    param([Parameter(Mandatory)]$Layout)
    $stateLiteral = $Layout.InstallStatePath.Replace("'", "''")
    $rootLiteral = $Layout.Root.Replace("'", "''")
    $scriptContent = @'
$ErrorActionPreference = 'Stop'
$statePath = '__STATE_PATH__'
$managedRoot = '__MANAGED_ROOT__'
if (-not (Test-Path -LiteralPath $statePath -PathType Leaf)) { throw 'Codex QQ Skin is not installed.' }
$state = Get-Content -LiteralPath $statePath -Raw -Encoding UTF8 | ConvertFrom-Json
if (-not $state.installed -or -not $state.release_path) { throw 'Codex QQ Skin is not installed.' }
$release = [System.IO.Path]::GetFullPath([string]$state.release_path)
$releasesRoot = [System.IO.Path]::GetFullPath((Join-Path $managedRoot 'engine\releases'))
$digest = Split-Path -Leaf $release
if ($digest -notmatch '^[0-9a-f]{64}$' -or $release -ine (Join-Path $releasesRoot $digest) -or [string]$state.tree_sha256 -cne $digest) {
    throw 'Managed release pointer failed containment validation.'
}
foreach ($directoryPath in @($managedRoot, (Join-Path $managedRoot 'engine'), $releasesRoot, $release)) {
    $directoryItem = Get-Item -LiteralPath $directoryPath -Force
    if (-not $directoryItem.PSIsContainer -or (($directoryItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)) {
        throw "Managed path must not be a reparse point: $directoryPath"
    }
}
$directoryStack = [System.Collections.Generic.Stack[System.IO.DirectoryInfo]]::new()
$directoryStack.Push([System.IO.DirectoryInfo](Get-Item -LiteralPath $release -Force))
while ($directoryStack.Count -gt 0) {
    $currentDirectory = $directoryStack.Pop()
    foreach ($child in @(Get-ChildItem -LiteralPath $currentDirectory.FullName -Force)) {
        if (($child.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Managed release contains a reparse point: $($child.FullName)" }
        if ($child.PSIsContainer) { $directoryStack.Push([System.IO.DirectoryInfo]$child) }
    }
}
$manifestPath = Join-Path $release 'deployment-manifest.json'
$manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
$sha = [System.Security.Cryptography.SHA256]::Create()
try {
    $lines = [System.Collections.Generic.List[string]]::new()
    $paths = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $entrypointListed = $false
    foreach ($entry in @($manifest.files)) {
        $relative = ([string]$entry.path).Replace('\', '/')
        $hash = ([string]$entry.sha256).ToLowerInvariant()
        [int64]$size = 0
        if (-not $relative -or $relative -match '(^|/)\.\.(/|$)' -or $hash -notmatch '^[0-9a-f]{64}$' -or
            -not [int64]::TryParse([string]$entry.size, [ref]$size) -or $size -lt 0) { throw 'Managed manifest is invalid.' }
        if (-not $paths.Add($relative)) { throw "Duplicate managed manifest path: $relative" }
        if ($relative -ceq 'install.ps1') { $entrypointListed = $true }
        $candidate = [System.IO.Path]::GetFullPath((Join-Path $release $relative.Replace('/', '\')))
        if (-not $candidate.StartsWith($release + [System.IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw 'Managed manifest path escaped its release.' }
        $parent = Split-Path -Parent $candidate
        while ($parent.StartsWith($release, [StringComparison]::OrdinalIgnoreCase)) {
            $parentItem = Get-Item -LiteralPath $parent -Force
            if (($parentItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Managed directory is a reparse point: $parent" }
            if ($parent -ieq $release) { break }
            $parent = Split-Path -Parent $parent
        }
        $item = Get-Item -LiteralPath $candidate -Force
        if (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0 -or $item.Length -ne $size) { throw "Managed file metadata mismatch: $relative" }
        $stream = [System.IO.File]::OpenRead($candidate)
        try { $actual = ([BitConverter]::ToString($sha.ComputeHash($stream))).Replace('-', '').ToLowerInvariant() } finally { $stream.Dispose() }
        if ($actual -ne $hash) { throw "Managed file hash mismatch: $relative" }
        $lines.Add(('{0}  {1}  {2}' -f $hash, $size, $relative))
    }
    $canonical = (@($lines) -join "`n"); if ($lines.Count -gt 0) { $canonical += "`n" }
    $computed = ([BitConverter]::ToString($sha.ComputeHash([System.Text.UTF8Encoding]::new($false).GetBytes($canonical)))).Replace('-', '').ToLowerInvariant()
    if ($computed -ne $digest -or $computed -ne [string]$manifest.tree_sha256) { throw 'Managed tree digest mismatch.' }
    if (-not $entrypointListed) { throw 'Managed entrypoint is not covered by the manifest.' }
    foreach ($actualFile in @(Get-ChildItem -LiteralPath $release -File -Recurse -Force)) {
        $actualRelative = $actualFile.FullName.Substring($release.Length + 1).Replace('\', '/')
        if ($actualRelative -ne 'deployment-manifest.json' -and -not $paths.Contains($actualRelative)) { throw "Unexpected unmanaged file: $actualRelative" }
    }
} finally { $sha.Dispose() }
$entrypoint = Join-Path $release 'install.ps1'
if (-not (Test-Path -LiteralPath $entrypoint -PathType Leaf)) { throw "Managed entrypoint is missing: $entrypoint" }
$forward = @($args)
if ($forward.Count -eq 0) { $forward = @('start') }
& $entrypoint @forward --install-root $managedRoot
exit $LASTEXITCODE
'@
    $scriptContent = $scriptContent.Replace('__STATE_PATH__', $stateLiteral).Replace('__MANAGED_ROOT__', $rootLiteral)
    $commandContent = @'
@echo off
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0codex-qq-skin.ps1" %*
'@
    [pscustomobject]@{ Script = $scriptContent; Command = $commandContent }
}

function Install-WindowsLaunchers {
    param([Parameter(Mandatory)]$Layout)
    $contents = Get-LauncherContents -Layout $Layout
    [System.IO.Directory]::CreateDirectory($Layout.BinRoot) | Out-Null
    Write-TextAtomic -Path $Layout.LauncherScript -Content $contents.Script
    Write-TextAtomic -Path $Layout.LauncherCommand -Content $contents.Command

    $shortcutParent = Split-Path -Parent $Layout.ShortcutPath
    [System.IO.Directory]::CreateDirectory($shortcutParent) | Out-Null
    $temporary = Join-Path $shortcutParent ('.codex-qq-skin-{0}.lnk' -f [Guid]::NewGuid().ToString('N'))
    $shell = $null; $shortcut = $null; $existing = $null
    try {
        $shell = New-Object -ComObject WScript.Shell
        $expectedTarget = Get-WindowsPowerShellExecutable
        $expectedArguments = '-NoLogo -NoProfile -ExecutionPolicy Bypass -File "{0}" start' -f $Layout.LauncherScript
        if (Test-Path -LiteralPath $Layout.ShortcutPath -PathType Leaf) {
            $existing = $shell.CreateShortcut($Layout.ShortcutPath)
            if ($existing.Description -cne 'CodexQQSkin managed launcher v1' -or
                $existing.TargetPath -ine $expectedTarget -or $existing.Arguments -cne $expectedArguments) {
                throw "Refusing to overwrite an existing unowned shortcut: $($Layout.ShortcutPath)"
            }
            [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($existing)
            $existing = $null
        }
        $shortcut = $shell.CreateShortcut($temporary)
        $shortcut.TargetPath = $expectedTarget
        $shortcut.Arguments = $expectedArguments
        $shortcut.WorkingDirectory = $Layout.BinRoot
        $shortcut.Description = 'CodexQQSkin managed launcher v1'
        $shortcut.Save()
        [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($shortcut)
        $shortcut = $null
        [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($shell)
        $shell = $null
        [GC]::Collect(); [GC]::WaitForPendingFinalizers()
        for ($attempt = 0; $attempt -lt 30; $attempt++) {
            try { Move-Item -LiteralPath $temporary -Destination $Layout.ShortcutPath -Force; break }
            catch {
                if ($attempt -eq 29) { throw }
                Start-Sleep -Milliseconds 100
            }
        }
    }
    finally {
        foreach ($comObject in @($existing, $shortcut, $shell)) {
            if ($null -ne $comObject -and [Runtime.InteropServices.Marshal]::IsComObject($comObject)) {
                try { [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($comObject) } catch { }
            }
        }
        if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary -Force }
    }
}

function Remove-WindowsLaunchers {
    param([Parameter(Mandatory)]$Layout)
    Assert-OwnedDirectory -Path $Layout.Root -MarkerName $script:RootMarkerName -MarkerContent $script:RootMarkerContent
    $contents = Get-LauncherContents -Layout $Layout
    foreach ($spec in @(
        [pscustomobject]@{ Path = $Layout.LauncherScript; Expected = $contents.Script },
        [pscustomobject]@{ Path = $Layout.LauncherCommand; Expected = $contents.Command }
    )) {
        if (Test-Path -LiteralPath $spec.Path -PathType Leaf) {
            $actual = [System.IO.File]::ReadAllText($spec.Path, [System.Text.Encoding]::UTF8)
            if ($actual -cne $spec.Expected) { throw "Refusing to delete a modified launcher: $($spec.Path)" }
            Remove-Item -LiteralPath $spec.Path -Force
        }
    }
    if (Test-Path -LiteralPath $Layout.ShortcutPath -PathType Leaf) {
        $shell = New-Object -ComObject WScript.Shell
        $shortcut = $shell.CreateShortcut($Layout.ShortcutPath)
        $expectedArguments = '-NoLogo -NoProfile -ExecutionPolicy Bypass -File "{0}" start' -f $Layout.LauncherScript
        if ($shortcut.Description -cne 'CodexQQSkin managed launcher v1' -or
            $shortcut.TargetPath -ine (Get-WindowsPowerShellExecutable) -or $shortcut.Arguments -cne $expectedArguments) {
            throw "Refusing to delete an unrecognized shortcut: $($Layout.ShortcutPath)"
        }
        [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($shortcut)
        [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($shell)
        $shortcut = $null; $shell = $null
        [GC]::Collect(); [GC]::WaitForPendingFinalizers()
        Remove-Item -LiteralPath $Layout.ShortcutPath -Force
    }
    foreach ($directory in @($Layout.BinRoot, (Split-Path -Parent $Layout.ShortcutPath))) {
        if ($directory.StartsWith($Layout.Root, [StringComparison]::OrdinalIgnoreCase) -and
            (Test-Path -LiteralPath $directory -PathType Container) -and @(Get-ChildItem -LiteralPath $directory -Force).Count -eq 0) {
            Remove-Item -LiteralPath $directory -Force
        }
    }
}

function Read-JsonFile {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    try {
        Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    }
    catch {
        throw "Invalid JSON file '$Path': $($_.Exception.Message)"
    }
}

function Assert-ExpectedSourceLayout {
    param([Parameter(Mandatory)][string]$SourceRoot)
    foreach ($relative in $script:ManagedRuntimeFiles) {
        $path = Join-Path $SourceRoot $relative
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
            throw "Required managed source file is missing: $relative"
        }
    }
}

function New-ManagedRelease {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$SourceRoot,
        [Parameter(Mandatory)]$Digest,
        [Parameter(Mandatory)]$Layout
    )

    [System.IO.Directory]::CreateDirectory($Layout.ReleasesRoot) | Out-Null
    $releasePath = Join-Path $Layout.ReleasesRoot $Digest.tree_sha256
    if (Test-Path -LiteralPath $releasePath -PathType Container) {
        $verification = Test-ManagedRelease -ReleasePath $releasePath -ExpectedTreeSha256 $Digest.tree_sha256
        if ($verification.ok) { return $releasePath }
        $quarantine = '{0}.corrupt-{1}-{2}' -f $releasePath, [DateTime]::UtcNow.ToString('yyyyMMddHHmmss'), [Guid]::NewGuid().ToString('N')
        Move-Item -LiteralPath $releasePath -Destination $quarantine
    }

    $staging = Join-Path $Layout.ReleasesRoot ('.staging-{0}' -f [Guid]::NewGuid().ToString('N'))
    [System.IO.Directory]::CreateDirectory($staging) | Out-Null
    try {
        foreach ($entry in $Digest.files) {
            $source = Join-Path $SourceRoot ($entry.path.Replace('/', '\'))
            $destination = Join-Path $staging ($entry.path.Replace('/', '\'))
            [System.IO.Directory]::CreateDirectory((Split-Path -Parent $destination)) | Out-Null
            Copy-Item -LiteralPath $source -Destination $destination
            $copiedHash = Get-FileSha256 -Path $destination
            if ($copiedHash -ne $entry.sha256) {
                throw "Hash mismatch while copying '$($entry.path)'."
            }
        }

        $manifest = [ordered]@{
            schema_version = 1
            tree_sha256    = $Digest.tree_sha256
            created_at     = Get-UtcTimestamp
            files          = @($Digest.files)
        }
        Write-Utf8NoBomFile -Path (Join-Path $staging 'deployment-manifest.json') -Content ($manifest | ConvertTo-Json -Depth 10)
        Move-Item -LiteralPath $staging -Destination $releasePath
        return $releasePath
    }
    finally {
        if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging -Recurse -Force }
    }
}

function Test-ManagedRelease {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$ReleasePath,
        [string]$ExpectedTreeSha256
    )

    try { Assert-NoReparsePoints -Path $ReleasePath }
    catch { return [pscustomobject]@{ ok = $false; tree_sha256 = $null; checked_files = 0; errors = @($_.Exception.Message) } }
    $manifestPath = Join-Path $ReleasePath 'deployment-manifest.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        return [pscustomobject]@{ ok = $false; tree_sha256 = $null; checked_files = 0; errors = @('deployment-manifest.json is missing') }
    }
    try { $manifest = Read-JsonFile $manifestPath }
    catch { return [pscustomobject]@{ ok = $false; tree_sha256 = $null; checked_files = 0; errors = @($_.Exception.Message) } }

    $errors = [System.Collections.Generic.List[string]]::new()
    $expectedFiles = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $canonicalLines = [System.Collections.Generic.List[string]]::new()
    $checked = 0
    $releaseFull = Get-FullPath $ReleasePath
    foreach ($entry in @($manifest.files)) {
        $relative = ([string]$entry.path).Replace('\', '/')
        $entryHash = ([string]$entry.sha256).ToLowerInvariant()
        [int64]$entrySize = 0
        if ($entryHash -notmatch '^[0-9a-f]{64}$') { $errors.Add("Invalid manifest hash: $relative") }
        if (-not [int64]::TryParse([string]$entry.size, [ref]$entrySize) -or $entrySize -lt 0) {
            $errors.Add("Invalid manifest size: $relative")
        }
        if (-not $relative -or [System.IO.Path]::IsPathRooted($relative) -or $relative -match '(^|/)\.\.(/|$)') {
            $errors.Add("Unsafe manifest path: $relative")
            continue
        }
        $candidate = Get-FullPath (Join-Path $releaseFull ($relative.Replace('/', '\')))
        if (-not $candidate.StartsWith($releaseFull + [System.IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
            $errors.Add("Manifest path escapes the release: $relative")
            continue
        }
        if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            $errors.Add("Missing managed file: $relative")
            continue
        }
        if (-not $expectedFiles.Add($relative)) { $errors.Add("Duplicate manifest path: $relative") }
        $canonicalLines.Add(('{0}  {1}  {2}' -f $entryHash, $entrySize, $relative))
        $actual = Get-FileSha256 -Path $candidate
        if ($actual -ne $entryHash) { $errors.Add("Hash mismatch: $relative") }
        if ((Get-Item -LiteralPath $candidate).Length -ne $entrySize) { $errors.Add("Size mismatch: $relative") }
        $checked++
    }
    foreach ($actualFile in @(Get-ChildItem -LiteralPath $releaseFull -File -Recurse -Force)) {
        $actualRelative = (Get-RelativePathCompat -BasePath $releaseFull -TargetPath $actualFile.FullName).Replace('\', '/')
        if ($actualRelative -ne 'deployment-manifest.json' -and -not $expectedFiles.Contains($actualRelative)) {
            $errors.Add("Unexpected unmanaged file: $actualRelative")
        }
    }
    $canonical = (@($canonicalLines) -join "`n")
    if ($canonicalLines.Count -gt 0) { $canonical += "`n" }
    $computedTreeSha256 = Get-Sha256ForText -Text $canonical
    if ($computedTreeSha256 -ne [string]$manifest.tree_sha256) { $errors.Add('Manifest tree digest does not match its file entries.') }
    if ($ExpectedTreeSha256 -and $computedTreeSha256 -ne $ExpectedTreeSha256) { $errors.Add('Tree digest differs from install state.') }
    [pscustomobject]@{
        ok            = ($errors.Count -eq 0)
        tree_sha256   = $computedTreeSha256
        checked_files = $checked
        errors        = @($errors)
    }
}

function Get-ManifestApplicationNodes {
    param([Parameter(Mandatory)]$Manifest)
    @($Manifest.Package.Applications.Application)
}

function Test-AppxPackageVersion {
    param([Parameter(Mandatory)][string]$Version)
    if ($Version -cnotmatch '^\d+\.\d+\.\d+\.\d+$') { return $false }
    foreach ($component in $Version.Split('.')) {
        $value = 0
        if (-not [UInt16]::TryParse($component, [ref]$value)) { return $false }
    }
    return $true
}

function Get-PackageVersionWarning {
    param(
        [Parameter(Mandatory)][string]$Version,
        [Parameter(Mandatory)][bool]$Certified
    )
    if ($Certified) { return $null }
    return "Official Codex package version '$Version' has not been certified with this skin release. Runtime Codex DOM fingerprinting will decide compatibility, and injection remains fail-closed."
}

function Resolve-CodexManifestInfo {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$ManifestPath,
        [Parameter(Mandatory)][string]$PackageFamilyName,
        [string]$InstallLocation
    )

    $manifestFull = Get-FullPath $ManifestPath
    if (-not (Test-Path -LiteralPath $manifestFull -PathType Leaf)) { throw "Appx manifest not found: $manifestFull" }
    if (-not $InstallLocation) { $InstallLocation = Split-Path -Parent $manifestFull }
    $installFull = Get-FullPath $InstallLocation
    [xml]$manifest = Get-Content -LiteralPath $manifestFull -Raw -Encoding UTF8
    $identityName = [string]$manifest.Package.Identity.Name
    $packageVersion = [string]$manifest.Package.Identity.Version
    if (-not $identityName) { throw "Appx manifest has no package identity: $manifestFull" }
    if (-not (Test-AppxPackageVersion -Version $packageVersion)) {
        throw "Appx manifest has an invalid or missing package version: '$packageVersion'."
    }
    $versionCertified = $script:CertifiedPackageVersions -ccontains $packageVersion
    $apps = @(Get-ManifestApplicationNodes -Manifest $manifest)
    if ($apps.Count -eq 0) { throw "Appx manifest has no application entry: $manifestFull" }
    $app = @($apps | Where-Object { ([string]$_.Executable) -match '(?i)(^|\\|/)Codex\.exe$' } | Select-Object -First 1)
    if ($app.Count -eq 0) { $app = @($apps | Select-Object -First 1) }
    $app = $app[0]
    $applicationId = [string]$app.Id
    $executableRelative = ([string]$app.Executable).Replace('/', '\')
    if (-not $applicationId -or -not $executableRelative) { throw 'Codex Appx application entry is incomplete.' }
    if ([System.IO.Path]::IsPathRooted($executableRelative) -or $executableRelative -match '(^|\\)\.\.(\\|$)') {
        throw "Unsafe executable path in Appx manifest: $executableRelative"
    }
    $executable = Get-FullPath (Join-Path $installFull $executableRelative)
    if (-not $executable.StartsWith($installFull + [System.IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Appx executable resolves outside the package install location.'
    }
    if (-not (Test-Path -LiteralPath $executable -PathType Leaf)) { throw "Codex executable not found: $executable" }

    [pscustomobject]@{
        package_name        = $identityName
        package_version     = $packageVersion
        version_certified   = $versionCertified
        certified_versions  = @($script:CertifiedPackageVersions)
        warning             = Get-PackageVersionWarning -Version $packageVersion -Certified $versionCertified
        package_family_name = $PackageFamilyName
        application_id     = $applicationId
        aumid              = "$PackageFamilyName!$applicationId"
        install_location   = $installFull
        manifest_path      = $manifestFull
        executable         = $executable
    }
}

function Resolve-CodexPackageInfo {
    [CmdletBinding()]
    param(
        [string]$AppxManifestPath,
        [string]$PackageFamilyName,
        [switch]$AllowFixture
    )

    if ($AppxManifestPath) {
        if (-not $AllowFixture) { throw '-AppxManifestPath is accepted only inside isolated platform fixture mode.' }
        $testRoot = Get-PlatformTestScratchRoot
        if (-not $testRoot) { throw '-AppxManifestPath requires CODEX_SKIN_PLATFORM_TEST=1 and a guarded scratch root.' }
        if (-not $PackageFamilyName) { throw '-PackageFamilyName is required with -AppxManifestPath.' }
        if ($PackageFamilyName -cne 'OpenAI.Codex_fixture') {
            throw "Fixture package family must be exactly 'OpenAI.Codex_fixture'; real package families are forbidden in test mode."
        }
        $fixtureManifest = Assert-PlatformTestPath -Path $AppxManifestPath -ScratchRoot $testRoot -Description 'Appx manifest'
        $fixture = Resolve-CodexManifestInfo -ManifestPath $fixtureManifest -PackageFamilyName $PackageFamilyName
        Assert-PlatformTestPath -Path $fixture.install_location -ScratchRoot $testRoot -Description 'app root' | Out-Null
        Assert-PlatformTestPath -Path $fixture.executable -ScratchRoot $testRoot -Description 'app executable' | Out-Null
        if ($fixture.package_name -ine $script:OfficialPackageName) {
            throw "Unexpected Appx package identity '$($fixture.package_name)' (expected $script:OfficialPackageName)."
        }
        $fixture | Add-Member -MemberType NoteProperty -Name signature_kind -Value 'Fixture' -Force
        $fixture | Add-Member -MemberType NoteProperty -Name package_status -Value 'Fixture' -Force
        return $fixture
    }

    $getAppx = Get-Command Get-AppxPackage -ErrorAction SilentlyContinue
    if (-not $getAppx) { throw 'Get-AppxPackage is unavailable; the Windows Codex package cannot be resolved.' }
    $candidates = @(Get-AppxPackage | Where-Object {
        $_.InstallLocation -and $_.PackageFamilyName -ieq $script:OfficialPackageFamilyName
    })
    $matches = [System.Collections.Generic.List[object]]::new()
    $rejections = [System.Collections.Generic.List[string]]::new()
    foreach ($package in $candidates) {
        if ([string]$package.SignatureKind -ne 'Store' -or [string]$package.Status -ne 'Ok') {
            $rejections.Add("$($package.PackageFullName): SignatureKind=$($package.SignatureKind), Status=$($package.Status)")
            continue
        }
        $manifestPath = Join-Path $package.InstallLocation 'AppxManifest.xml'
        if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
            $rejections.Add("$($package.PackageFullName): AppxManifest.xml is missing")
            continue
        }
        try {
            $info = Resolve-CodexManifestInfo -ManifestPath $manifestPath -PackageFamilyName $package.PackageFamilyName -InstallLocation $package.InstallLocation
            $reportedVersion = [string]$package.Version
            if ($reportedVersion -and $reportedVersion -cne $info.package_version) {
                throw "Package manager version '$reportedVersion' does not match manifest version '$($info.package_version)'."
            }
            if ($info.package_name -ieq $script:OfficialPackageName -and $info.package_family_name -ieq $script:OfficialPackageFamilyName) {
                $info | Add-Member -MemberType NoteProperty -Name signature_kind -Value ([string]$package.SignatureKind) -Force
                $info | Add-Member -MemberType NoteProperty -Name package_status -Value ([string]$package.Status) -Force
                $matches.Add($info)
            }
            else {
                $rejections.Add("$($package.PackageFullName): package identity did not match the official Codex identity contract")
            }
        }
        catch { $rejections.Add("$($package.PackageFullName): $($_.Exception.Message)") }
    }
    if ($matches.Count -eq 0) {
        $detail = if ($rejections.Count -gt 0) { " Rejected candidates: $($rejections -join '; ')" } else { '' }
        throw "The official $script:OfficialPackageFamilyName Appx/MSIX package was not visible. If this command is running inside an app sandbox, approve an unsandboxed doctor/start retry.$detail"
    }
    if ($matches.Count -gt 1) {
        $exact = @($matches | Where-Object { $_.package_name -match '(?i)(^|\.)Codex$' })
        if ($exact.Count -eq 1) { return $exact[0] }
        throw "Multiple Codex-like Appx packages were found; refusing to guess: $((@($matches.package_name) -join ', '))"
    }
    return $matches[0]
}

function New-CodexIdentityReceipt {
    param(
        [Parameter(Mandatory)]$Package,
        [string]$VerifiedAt = (Get-UtcTimestamp)
    )
    [pscustomobject][ordered]@{
        package_name        = $Package.package_name
        package_family_name = $Package.package_family_name
        signature_kind      = $Package.signature_kind
        package_status      = $Package.package_status
        application_id      = $Package.application_id
        aumid               = $Package.aumid
        executable          = $Package.executable
        install_location    = $Package.install_location
        manifest_path       = $Package.manifest_path
        package_version     = $Package.package_version
        version_certified   = [bool]$Package.version_certified
        warning             = $Package.warning
        verified_at         = $VerifiedAt
    }
}

function Add-ActivationManagerType {
    if ('CodexQQSkin.Interop.ApplicationActivationManager' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace CodexQQSkin.Interop {
  [Flags]
  public enum ActivateOptions { None = 0, DesignMode = 1, NoErrorUI = 2, NoSplashScreen = 4 }
  [ComImport, Guid("2e941141-7f97-4756-ba1d-9decde894a3d"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  public interface IApplicationActivationManager {
    [PreserveSig] int ActivateApplication([MarshalAs(UnmanagedType.LPWStr)] string appUserModelId,
      [MarshalAs(UnmanagedType.LPWStr)] string arguments,
      ActivateOptions options, out UInt32 processId);
    [PreserveSig] int ActivateForFile(string appUserModelId, IntPtr itemArray, string verb, out UInt32 processId);
    [PreserveSig] int ActivateForProtocol(string appUserModelId, IntPtr itemArray, out UInt32 processId);
  }
  [ComImport, Guid("45BA127D-10A8-46EA-8AB7-56EA9078943C")]
  public class ApplicationActivationManager { }
}
'@
}

function Start-CodexAppxWithCdp {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Package,
        [Parameter(Mandatory)][ValidateRange(1024, 65535)][int]$Port
    )
    Add-ActivationManagerType
    $manager = New-Object CodexQQSkin.Interop.ApplicationActivationManager
    $interface = [CodexQQSkin.Interop.IApplicationActivationManager]$manager
    [uint32]$processId = 0
    $arguments = "--remote-debugging-address=127.0.0.1 --remote-debugging-port=$Port"
    $hr = $interface.ActivateApplication($Package.aumid, $arguments, [CodexQQSkin.Interop.ActivateOptions]::NoErrorUI, [ref]$processId)
    if ($hr -ne 0) { [Runtime.InteropServices.Marshal]::ThrowExceptionForHR($hr) }
    return [int]$processId
}

function Test-CdpLoopbackBinding {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateRange(1024, 65535)][int]$Port,
        [string]$ExpectedExecutable
    )
    $command = Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue
    if (-not $command) {
        return [pscustomobject]@{
            confirmed = $false; inspection_succeeded = $false; listener_present = $false; listener_absent = $false
            addresses = @(); processes = @(); error = 'Get-NetTCPConnection is unavailable.'
        }
    }
    try {
        $listeners = @(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction Stop)
        $addresses = @($listeners | ForEach-Object { [string]$_.LocalAddress } | Sort-Object -Unique)
        $unsafe = @($addresses | Where-Object { $_ -cne '127.0.0.1' })
        $processErrors = [System.Collections.Generic.List[string]]::new()
        $processes = [System.Collections.Generic.List[object]]::new()
        if (-not $ExpectedExecutable) {
            $processErrors.Add('Expected Codex executable is unavailable; listener ownership cannot be verified.')
        }
        else {
            $expectedPath = Get-FullPath $ExpectedExecutable
            foreach ($ownerPid in @($listeners | ForEach-Object { [int]$_.OwningProcess } | Sort-Object -Unique)) {
                try {
                    $process = Get-Process -Id $ownerPid -ErrorAction Stop
                    $actualPath = Get-FullPath ([string]$process.Path)
                    $processes.Add([pscustomobject]@{ pid = $ownerPid; executable = $actualPath })
                    if ($actualPath -ine $expectedPath) { $processErrors.Add("PID $ownerPid executable is '$actualPath', expected '$expectedPath'.") }
                }
                catch { $processErrors.Add("Cannot verify listener PID ${ownerPid}: $($_.Exception.Message)") }
            }
        }
        [pscustomobject]@{
            confirmed = ($listeners.Count -gt 0 -and $unsafe.Count -eq 0 -and $processErrors.Count -eq 0)
            inspection_succeeded = $true
            listener_present = ($listeners.Count -gt 0)
            listener_absent = ($listeners.Count -eq 0)
            addresses = $addresses
            processes = @($processes)
            error = if ($listeners.Count -eq 0) { 'No TCP listener was visible for the CDP port.' } elseif ($unsafe.Count -gt 0) { "CDP listener is not loopback-only: $($unsafe -join ', ')" } elseif ($processErrors.Count -gt 0) { $processErrors -join ' ' } else { $null }
        }
    }
    catch {
        [pscustomobject]@{
            confirmed = $false; inspection_succeeded = $false; listener_present = $false; listener_absent = $false
            addresses = @(); processes = @(); error = "Cannot inspect the CDP listener binding: $($_.Exception.Message)"
        }
    }
}

function Test-CdpConnectionRefused {
    [CmdletBinding()]
    param([Parameter(Mandatory)][System.Exception]$Exception)
    $current = $Exception
    for ($depth = 0; $current -and $depth -lt 12; $depth++) {
        if ($current -is [System.Net.Sockets.SocketException] -and
            $current.SocketErrorCode -eq [System.Net.Sockets.SocketError]::ConnectionRefused) {
            return $true
        }
        if ($current -is [System.Net.WebException] -and
            $current.Status -eq [System.Net.WebExceptionStatus]::ConnectFailure) {
            return $true
        }
        $current = $current.InnerException
    }
    return $false
}

function Test-CdpEndpoint {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateRange(1024, 65535)][int]$Port,
        [string]$ExpectedExecutable
    )
    $binding = Test-CdpLoopbackBinding -Port $Port -ExpectedExecutable $ExpectedExecutable
    try {
        $httpResponse = Invoke-WebRequest -Uri "http://127.0.0.1:$Port/json/version" -Method Get -TimeoutSec 1 -UseBasicParsing
        $response = $null
        $metadataError = $null
        $contentProperty = if ($httpResponse) { $httpResponse.PSObject.Properties['Content'] } else { $null }
        if ($contentProperty) {
            try { $response = ([string]$contentProperty.Value) | ConvertFrom-Json -ErrorAction Stop }
            catch { $metadataError = "CDP metadata parsing failed: $($_.Exception.Message)" }
        }
        else { $metadataError = 'CDP HTTP response did not contain a metadata body.' }
        $webSocketProperty = if ($response) { $response.PSObject.Properties['webSocketDebuggerUrl'] } else { $null }
        $browserProperty = if ($response) { $response.PSObject.Properties['Browser'] } else { $null }
        $webSocket = if ($webSocketProperty) { [string]$webSocketProperty.Value } else { $null }
        $validSocket = $webSocket -match ('^ws://127\.0\.0\.1:{0}/' -f $Port)
        if (-not $validSocket -and -not $metadataError) { $metadataError = 'Unexpected or missing WebSocket debugger URL.' }
        $errors = @($binding.error, $metadataError) | Where-Object { $_ }
        [pscustomobject]@{
            ready = [bool]($validSocket -and $binding.confirmed); trusted = [bool]($validSocket -and $binding.confirmed)
            endpoint_responding = $true; http_responding = $true; metadata_valid = [bool]$validSocket
            listener_present = $true; listener_absent = $false; listener_inspection_succeeded = [bool]$binding.inspection_succeeded
            websocket_url = $webSocket; browser = if ($browserProperty) { [string]$browserProperty.Value } else { $null }
            listener_addresses = @($binding.addresses); listener_processes = @($binding.processes); binding_error = $errors -join ' '
        }
    }
    catch {
        $errorResponseProperty = $_.Exception.PSObject.Properties['Response']
        $receivedHttpResponse = [bool]($errorResponseProperty -and $null -ne $errorResponseProperty.Value)
        $connectionRefused = Test-CdpConnectionRefused -Exception $_.Exception
        $listenerPresent = [bool]($binding.listener_present -or $receivedHttpResponse)
        $listenerAbsent = [bool]($connectionRefused -and -not $binding.listener_present)
        $errors = @($binding.error, "CDP HTTP probe failed: $($_.Exception.Message)") | Where-Object { $_ }
        [pscustomobject]@{
            ready = $false; trusted = $false; endpoint_responding = $receivedHttpResponse; http_responding = $receivedHttpResponse; metadata_valid = $false
            listener_present = $listenerPresent; listener_absent = $listenerAbsent
            listener_inspection_succeeded = [bool]$binding.inspection_succeeded
            websocket_url = $null; browser = $null; listener_addresses = @($binding.addresses); listener_processes = @($binding.processes)
            binding_error = $errors -join ' '
        }
    }
}

function Wait-CdpEndpoint {
    param(
        [Parameter(Mandatory)][int]$Port,
        [int]$TimeoutSeconds = 20,
        [string]$ExpectedExecutable
    )
    $deadline = [DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
    do {
        $probe = Test-CdpEndpoint -Port $Port -ExpectedExecutable $ExpectedExecutable
        if ($probe.ready) { return $probe }
        Start-Sleep -Milliseconds 250
    } while ([DateTime]::UtcNow -lt $deadline)
    throw "Codex did not expose a loopback CDP endpoint on 127.0.0.1:$Port within $TimeoutSeconds seconds. Close an already-running Codex instance and retry."
}

function Resolve-CodexTrustedFileRoot {
    param([Parameter(Mandatory)]$Package)
    $installRoot = Get-FullPath ([string]$Package.install_location)
    $executable = Get-FullPath ([string]$Package.executable)
    $installPrefix = $installRoot.TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
    if (-not (Test-Path -LiteralPath $executable -PathType Leaf) -or
        -not $executable.StartsWith($installPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Verified Codex executable is missing or outside the package install location.'
    }
    $candidatePaths = @(
        (Join-Path (Split-Path -Parent $executable) 'resources\app.asar'),
        (Join-Path $installRoot 'app\resources\app.asar')
    ) | ForEach-Object { Get-FullPath $_ } | Select-Object -Unique
    $matches = [System.Collections.Generic.List[string]]::new()
    foreach ($candidate in $candidatePaths) {
        if (-not $candidate.StartsWith($installPrefix, [StringComparison]::OrdinalIgnoreCase) -or
            (Split-Path -Leaf $candidate) -cne 'app.asar') {
            throw "Trusted file candidate escaped the verified Codex package: $candidate"
        }
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            Assert-NoReparseAncestors -Path $candidate
            Assert-NoReparsePoints -Path $candidate
            $matches.Add($candidate)
        }
    }
    if ($matches.Count -gt 1) {
        throw "Multiple canonical Codex app.asar files were found; refusing to guess: $($matches -join ', ')"
    }
    if ($matches.Count -eq 1) { return $matches[0] }
    return $null
}

function Get-CoreCliInvocationPlan {
    param(
        [Parameter(Mandatory)][ValidateSet('apply', 'remove', 'status', 'discover')][string]$Action,
        [Parameter(Mandatory)]$Package,
        [Parameter(Mandatory)][string]$ReleasePath,
        [Parameter(Mandatory)][string]$SessionStatePath,
        [Parameter(Mandatory)][int]$Port
    )
    $cli = Join-Path $ReleasePath 'core\cli.mjs'
    $theme = Join-Path $ReleasePath 'themes\qq-2006'
    if (-not (Test-Path -LiteralPath $cli -PathType Leaf)) { throw "Core CLI is missing: $cli" }
    if (-not (Test-Path -LiteralPath $theme -PathType Container)) { throw "Theme is missing: $theme" }
    $trustedFileRoot = Resolve-CodexTrustedFileRoot -Package $Package
    $arguments = @($cli, $Action, '--port', [string]$Port, '--state', $SessionStatePath, '--pretty')
    if ($trustedFileRoot) { $arguments += @('--trusted-file-root', $trustedFileRoot) }
    if ($Action -eq 'apply') { $arguments += @('--theme', $theme) }
    [pscustomobject]@{ arguments = @($arguments); trusted_file_root = $trustedFileRoot }
}

function Invoke-CoreCli {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateSet('apply', 'remove', 'status', 'discover')][string]$Action,
        [Parameter(Mandatory)]$Package,
        [Parameter(Mandatory)][string]$ReleasePath,
        [Parameter(Mandatory)][string]$SessionStatePath,
        [Parameter(Mandatory)][int]$Port
    )
    $plan = Get-CoreCliInvocationPlan -Action $Action -Package $Package -ReleasePath $ReleasePath -SessionStatePath $SessionStatePath -Port $Port
    $arguments = @($plan.arguments)
    $previous = $env:ELECTRON_RUN_AS_NODE
    try {
        $env:ELECTRON_RUN_AS_NODE = '1'
        $output = @(& $Package.executable @arguments 2>&1)
        $exitCode = $LASTEXITCODE
    }
    finally {
        if ($null -eq $previous) { Remove-Item Env:ELECTRON_RUN_AS_NODE -ErrorAction SilentlyContinue }
        else { $env:ELECTRON_RUN_AS_NODE = $previous }
    }
    $text = ($output | ForEach-Object { [string]$_ }) -join "`n"
    if ($exitCode -ne 0) { throw "Core CLI '$Action' failed with exit code ${exitCode}: $text" }
    try { return $text | ConvertFrom-Json }
    catch { throw "Core CLI returned invalid JSON: $text" }
}

function Get-InstallState {
    param([Parameter(Mandatory)]$Layout)
    Read-JsonFile -Path $Layout.InstallStatePath
}

function Test-SessionMayBeApplied {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][int]$Port
    )
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
    $session = Read-JsonFile -Path $Path
    $stateProperty = $session.PSObject.Properties['state']
    $injectionProperty = $session.PSObject.Properties['injection']
    $portProperty = $session.PSObject.Properties['port']
    if (-not $stateProperty -or -not $injectionProperty -or -not $portProperty) {
        throw "Session state is missing required lifecycle fields: $Path"
    }
    $active = ([string]$session.state -eq 'applied') -or ($null -ne $session.injection)
    if ($active -and [int]$session.port -ne $Port) {
        throw "Saved injection belongs to CDP port $($session.port), not requested port $Port."
    }
    return [bool]$active
}

function Assert-InstalledState {
    param([Parameter(Mandatory)]$Layout)
    $state = Get-InstallState -Layout $Layout
    if (-not $state -or -not $state.installed) { throw 'Codex QQ Skin is not installed. Run install first.' }
    if (-not $state.release_path -or -not $state.tree_sha256) { throw 'Install state has no active release fingerprint.' }
    $release = Get-FullPath ([string]$state.release_path)
    $releasesRoot = Get-FullPath $Layout.ReleasesRoot
    $digest = Split-Path -Leaf $release
    if ($digest -cnotmatch '^[0-9a-f]{64}$' -or
        $release -ine (Join-Path $releasesRoot $digest) -or
        [string]$state.tree_sha256 -cne $digest) {
        throw 'Install state release fingerprint failed containment validation.'
    }
    [pscustomobject]@{ state = $state; release_path = $release }
}

function Invoke-InstallCommand {
    param(
        [Parameter(Mandatory)]$Layout,
        [Parameter(Mandatory)][string]$SourceRoot,
        [switch]$DryRun,
        [int]$Port,
        [string]$AppxManifestPath,
        [string]$PackageFamilyName
    )
    $source = Get-FullPath $SourceRoot
    if ((Split-Path -Leaf $Layout.Root) -ne $script:ProductName) { throw "Install root leaf must be '$script:ProductName'." }
    Assert-NoReparseAncestors -Path $Layout.Root
    Assert-NoReparseAncestors -Path $Layout.EngineRoot
    $sourcePrefix = $source.TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
    $installPrefix = $Layout.Root.TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
    if ($Layout.Root -ieq $source -or
        $Layout.Root.StartsWith($sourcePrefix, [StringComparison]::OrdinalIgnoreCase) -or
        $source.StartsWith($installPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Source root and install root must not overlap.'
    }
    Assert-ExpectedSourceLayout -SourceRoot $source
    $digest = Get-ManagedTreeDigest -SourceRoot $source
    $releasePath = Join-Path $Layout.ReleasesRoot $digest.tree_sha256
    $previous = Get-InstallState -Layout $Layout
    $previousEnabled = [bool]($previous -and $previous.PSObject.Properties['enabled'] -and $previous.enabled)
    if ($previousEnabled -and $previous.release_path -and
        (Get-FullPath ([string]$previous.release_path)) -ine (Get-FullPath $releasePath)) {
        throw 'The active skin must be restored before installing a different release.'
    }
    $app = Resolve-CodexPackageInfo -AppxManifestPath $AppxManifestPath -PackageFamilyName $PackageFamilyName -AllowFixture:([bool]$AppxManifestPath)
    if ($DryRun) {
        return [pscustomobject][ordered]@{
            schema_version = 1; ok = $true; command = 'install'; dry_run = $true; launched = $false
            install_root = $Layout.Root; release_path = $releasePath; tree_sha256 = $digest.tree_sha256; file_count = $digest.files.Count
            launcher = $Layout.LauncherCommand; shortcut = $Layout.ShortcutPath; app_verified = $true
            aumid = $app.aumid; package_version = $app.package_version; version_certified = [bool]$app.version_certified
            certified_versions = @($app.certified_versions); warning = $app.warning
            signature_kind = $app.signature_kind; package_status = $app.package_status
        }
    }

    Initialize-ManagedOwnership -Layout $Layout
    $releasePath = New-ManagedRelease -SourceRoot $source -Digest $digest -Layout $Layout
    $installVerifiedAt = Get-UtcTimestamp
    $installIdentityReceipt = New-CodexIdentityReceipt -Package $app -VerifiedAt $installVerifiedAt
    $state = [ordered]@{
        schema_version = 1
        product        = $script:ProductName
        installed      = $true
        enabled        = $previousEnabled
        installed_at   = if ($previous -and $previous.installed -and $previous.PSObject.Properties['installed_at']) { $previous.installed_at } else { Get-UtcTimestamp }
        source_path    = $source
        release_path   = $releasePath
        tree_sha256    = $digest.tree_sha256
        file_count     = $digest.files.Count
        port           = if ($previousEnabled -and $previous.PSObject.Properties['port']) { [int]$previous.port } else { $Port }
        last_started_at  = if ($previous -and $previous.PSObject.Properties['last_started_at']) { $previous.last_started_at } else { $null }
        last_restored_at = if ($previous -and $previous.PSObject.Properties['last_restored_at']) { $previous.last_restored_at } else { $null }
        uninstalled_at   = $null
        aumid             = $app.aumid
        package_name      = $app.package_name
        package_family_name = $app.package_family_name
        package_version   = $app.package_version
        version_certified = [bool]$app.version_certified
        version_warning   = $app.warning
        signature_kind    = $app.signature_kind
        package_status    = $app.package_status
        app_verified_at   = $installVerifiedAt
        app_identity_receipt = $installIdentityReceipt
        launcher_path     = $Layout.LauncherCommand
        shortcut_path     = $Layout.ShortcutPath
    }
    Install-WindowsLaunchers -Layout $Layout
    Write-JsonAtomic -Path $Layout.InstallStatePath -Value $state

    [pscustomobject][ordered]@{
        schema_version = 1; ok = $true; command = 'install'; dry_run = $false; launched = $false
        install_root = $Layout.Root; release_path = $releasePath; tree_sha256 = $digest.tree_sha256; file_count = $digest.files.Count
        launcher = $Layout.LauncherCommand; shortcut = $Layout.ShortcutPath; aumid = $app.aumid; package_version = $app.package_version
        version_certified = [bool]$app.version_certified; warning = $app.warning
    }
}

function Invoke-StartCommand {
    param(
        [Parameter(Mandatory)]$Layout,
        [int]$Port,
        [string]$AppxManifestPath,
        [string]$PackageFamilyName,
        [switch]$DryRun
    )
    $installed = Assert-InstalledState -Layout $Layout
    $verification = Test-ManagedRelease -ReleasePath $installed.release_path -ExpectedTreeSha256 ([string]$installed.state.tree_sha256)
    if (-not $verification.ok) { throw "Managed release failed verification: $($verification.errors -join '; ')" }
    $package = Resolve-CodexPackageInfo -AppxManifestPath $AppxManifestPath -PackageFamilyName $PackageFamilyName -AllowFixture:([bool]$AppxManifestPath)
    $probe = Test-CdpEndpoint -Port $Port -ExpectedExecutable $package.executable
    if ($DryRun) {
        return [pscustomobject][ordered]@{
            schema_version = 1; ok = $true; command = 'start'; dry_run = $true; port = $Port
            bind_address = '127.0.0.1'; aumid = $package.aumid; package_version = $package.package_version; executable = $package.executable
            version_certified = [bool]$package.version_certified; warning = $package.warning
            release_path = $installed.release_path; would_activate = [bool]$probe.listener_absent; would_apply = [bool]$probe.ready
            blocked_by_listener = [bool](-not $probe.ready -and -not $probe.listener_absent); binding_error = $probe.binding_error
        }
    }
    if (-not $probe.ready -and -not $probe.listener_absent) {
        throw "Refusing to reuse an unverified CDP listener on port ${Port}: $($probe.binding_error)"
    }
    $processId = $null
    if (-not $probe.ready) {
        $processId = Start-CodexAppxWithCdp -Package $package -Port $Port
        $probe = Wait-CdpEndpoint -Port $Port -ExpectedExecutable $package.executable
    }
    $engine = Invoke-CoreCli -Action apply -Package $package -ReleasePath $installed.release_path -SessionStatePath $Layout.SessionStatePath -Port $Port
    $state = $installed.state
    $liveVerifiedAt = Get-UtcTimestamp
    $liveIdentityReceipt = New-CodexIdentityReceipt -Package $package -VerifiedAt $liveVerifiedAt
    $state | Add-Member -MemberType NoteProperty -Name enabled -Value $true -Force
    $state | Add-Member -MemberType NoteProperty -Name port -Value $Port -Force
    $state | Add-Member -MemberType NoteProperty -Name last_started_at -Value $liveVerifiedAt -Force
    $state | Add-Member -MemberType NoteProperty -Name package_name -Value $package.package_name -Force
    $state | Add-Member -MemberType NoteProperty -Name package_family_name -Value $package.package_family_name -Force
    $state | Add-Member -MemberType NoteProperty -Name signature_kind -Value $package.signature_kind -Force
    $state | Add-Member -MemberType NoteProperty -Name package_status -Value $package.package_status -Force
    $state | Add-Member -MemberType NoteProperty -Name application_id -Value $package.application_id -Force
    $state | Add-Member -MemberType NoteProperty -Name aumid -Value $package.aumid -Force
    $state | Add-Member -MemberType NoteProperty -Name executable -Value $package.executable -Force
    $state | Add-Member -MemberType NoteProperty -Name install_location -Value $package.install_location -Force
    $state | Add-Member -MemberType NoteProperty -Name manifest_path -Value $package.manifest_path -Force
    $state | Add-Member -MemberType NoteProperty -Name package_version -Value $package.package_version -Force
    $state | Add-Member -MemberType NoteProperty -Name version_certified -Value ([bool]$package.version_certified) -Force
    $state | Add-Member -MemberType NoteProperty -Name version_warning -Value $package.warning -Force
    $state | Add-Member -MemberType NoteProperty -Name app_verified_at -Value $liveVerifiedAt -Force
    $state | Add-Member -MemberType NoteProperty -Name live_identity_receipt -Value $liveIdentityReceipt -Force
    Write-JsonAtomic -Path $Layout.InstallStatePath -Value $state
    [pscustomobject][ordered]@{
        schema_version = 1; ok = $true; command = 'start'; dry_run = $false; port = $Port
        bind_address = '127.0.0.1'; activated_process_id = $processId; engine = $engine
        package_version = $package.package_version; version_certified = [bool]$package.version_certified; warning = $package.warning
        identity_receipt = $liveIdentityReceipt
    }
}

function Invoke-StatusCommand {
    param(
        [Parameter(Mandatory)]$Layout,
        [int]$Port,
        [string]$AppxManifestPath,
        [string]$PackageFamilyName
    )
    $stateError = $null
    try { $state = Get-InstallState -Layout $Layout } catch { $state = $null; $stateError = $_.Exception.Message }
    $verified = $false
    $verification = $null
    if ($state -and $state.installed -and $state.release_path) {
        $verification = Test-ManagedRelease -ReleasePath ([string]$state.release_path) -ExpectedTreeSha256 ([string]$state.tree_sha256)
        $verified = [bool]$verification.ok
        if ($state.port) { $Port = [int]$state.port }
    }
    $package = $null; $packageError = $null
    try { $package = Resolve-CodexPackageInfo -AppxManifestPath $AppxManifestPath -PackageFamilyName $PackageFamilyName -AllowFixture:([bool]$AppxManifestPath) }
    catch { $packageError = $_.Exception.Message }
    $probe = Test-CdpEndpoint -Port $Port -ExpectedExecutable $(if ($package) { $package.executable } else { $null })
    $session = $null
    try { $session = Read-JsonFile -Path $Layout.SessionStatePath } catch { }
    [pscustomobject][ordered]@{
        schema_version = 1; ok = $true; command = 'status'; installed = [bool]($state -and $state.installed)
        enabled = [bool]($state -and $state.enabled); verified = $verified; install_root = $Layout.Root
        release_path = if ($state) { $state.release_path } else { $null }; tree_sha256 = if ($state) { $state.tree_sha256 } else { $null }
        port = $Port; bind_address = '127.0.0.1'; listener_responding = [bool]$probe.listener_present
        listener_absent = [bool]$probe.listener_absent; http_responding = [bool]$probe.http_responding
        cdp_trusted = [bool]$probe.trusted; cdp_ready = [bool]$probe.ready
        app_found = [bool]$package; aumid = if ($package) { $package.aumid } else { $null }
        package_version = if ($package) { $package.package_version } else { $null }
        version_certified = [bool]($package -and $package.version_certified)
        warning = if ($package) { $package.warning } else { $null }
        session = $session; verification = $verification; warnings = @($stateError, $packageError | Where-Object { $_ })
    }
}

function Invoke-DoctorCommand {
    param(
        [Parameter(Mandatory)]$Layout,
        [int]$Port,
        [string]$AppxManifestPath,
        [string]$PackageFamilyName,
        [switch]$DryRun
    )
    $checks = [System.Collections.Generic.List[object]]::new()
    $windowsVersion = [Environment]::OSVersion.Version
    $architecture = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
    $checks.Add([pscustomobject]@{ name = 'windows_version'; ok = ($windowsVersion -ge [Version]'10.0.17763'); detail = [Environment]::OSVersion.VersionString })
    $checks.Add([pscustomobject]@{ name = 'windows_architecture'; ok = ($architecture -in @('X64', 'Arm64')); detail = $architecture })
    $checks.Add([pscustomobject]@{ name = 'powershell'; ok = ($PSVersionTable.PSVersion.Major -ge 5); detail = $PSVersionTable.PSVersion.ToString() })
    $checks.Add([pscustomobject]@{ name = 'loopback_only'; ok = $true; detail = "127.0.0.1:$Port" })
    $package = $null
    try {
        $package = Resolve-CodexPackageInfo -AppxManifestPath $AppxManifestPath -PackageFamilyName $PackageFamilyName -AllowFixture:([bool]$AppxManifestPath)
        $checks.Add([pscustomobject]@{ name = 'codex_appx'; ok = $true; detail = "$($package.aumid) / Store=$($package.signature_kind) / Status=$($package.package_status)" })
        $checks.Add([pscustomobject]@{
                name = 'codex_version'; ok = $true; certified = [bool]$package.version_certified
                detail = "$($package.package_version) (certified: $($package.certified_versions -join ', '))"
                warning = $package.warning
            })
        $checks.Add([pscustomobject]@{ name = 'codex_executable'; ok = (Test-Path -LiteralPath $package.executable -PathType Leaf); detail = $package.executable })
    }
    catch { $checks.Add([pscustomobject]@{ name = 'codex_appx'; ok = $false; detail = $_.Exception.Message }) }
    try {
        $installed = Assert-InstalledState -Layout $Layout
        $verification = Test-ManagedRelease -ReleasePath $installed.release_path -ExpectedTreeSha256 ([string]$installed.state.tree_sha256)
        $checks.Add([pscustomobject]@{ name = 'managed_release'; ok = [bool]$verification.ok; detail = if ($verification.ok) { "$($verification.checked_files) files verified" } else { $verification.errors -join '; ' } })
    }
    catch {
        $state = $null
        $stateReadable = $true
        try { $state = Get-InstallState -Layout $Layout } catch { $stateReadable = $false }
        $optional = (-not (Test-Path -LiteralPath $Layout.InstallStatePath -PathType Leaf)) -or
            ($stateReadable -and $state -and $state.PSObject.Properties['installed'] -and -not [bool]$state.installed)
        $checks.Add([pscustomobject]@{ name = 'managed_release'; ok = $false; optional = [bool]$optional; detail = $_.Exception.Message })
    }
    $probe = Test-CdpEndpoint -Port $Port -ExpectedExecutable $(if ($package) { $package.executable } else { $null })
    $checks.Add([pscustomobject]@{ name = 'cdp_endpoint'; ok = [bool]$probe.ready; optional = $true; detail = if ($probe.ready) { $probe.websocket_url } else { 'not running (normal before start)' } })
    $requiredFailures = @($checks | Where-Object {
        $optionalProperty = $_.PSObject.Properties['optional']
        -not $_.ok -and -not ($optionalProperty -and $_.optional)
    })
    [pscustomobject][ordered]@{ schema_version = 1; ok = ($requiredFailures.Count -eq 0); command = 'doctor'; dry_run = [bool]$DryRun; checks = @($checks) }
}

function Invoke-VerifyCommand {
    param([Parameter(Mandatory)]$Layout)
    $installed = Assert-InstalledState -Layout $Layout
    $verification = Test-ManagedRelease -ReleasePath $installed.release_path -ExpectedTreeSha256 ([string]$installed.state.tree_sha256)
    [pscustomobject][ordered]@{
        schema_version = 1; ok = [bool]$verification.ok; command = 'verify'; release_path = $installed.release_path
        tree_sha256 = $verification.tree_sha256; checked_files = $verification.checked_files; errors = @($verification.errors)
    }
}

function Invoke-RestoreCommand {
    param(
        [Parameter(Mandatory)]$Layout,
        [int]$Port,
        [string]$AppxManifestPath,
        [string]$PackageFamilyName,
        [switch]$DryRun
    )
    $installed = Assert-InstalledState -Layout $Layout
    $verification = Test-ManagedRelease -ReleasePath $installed.release_path -ExpectedTreeSha256 ([string]$installed.state.tree_sha256)
    if ($installed.state.port) { $Port = [int]$installed.state.port }
    $probe = Test-CdpEndpoint -Port $Port
    if (-not $verification.ok) {
        if (-not $probe.listener_absent) {
            throw "Managed release is corrupt and the CDP port is present or cannot be proven inactive. Quit Codex normally, confirm the listener is gone, then retry restore/uninstall. State and engine were preserved; the corrupt core was not executed. Probe: $($probe.binding_error) Verification: $($verification.errors -join '; ')"
        }
        if ($DryRun) {
            return [pscustomobject][ordered]@{
                schema_version = 1; ok = $true; command = 'restore'; dry_run = $true; port = $Port; would_remove = $false
                skipped_corrupt_core = $true; cdp_confirmed_absent = $true; normal_restart_performed = $false
                cdp_listener_retained = $false; restart_required = $false; warning = 'Managed release is corrupt; restore will only clear inactive state after confirming CDP is absent.'
            }
        }
        $corruptState = $installed.state
        $corruptState | Add-Member -MemberType NoteProperty -Name enabled -Value $false -Force
        $corruptState | Add-Member -MemberType NoteProperty -Name last_restored_at -Value (Get-UtcTimestamp) -Force
        Write-JsonAtomic -Path $Layout.InstallStatePath -Value $corruptState
        return [pscustomobject][ordered]@{
            schema_version = 1; ok = $true; command = 'restore'; dry_run = $false; already_inactive = $true
            skipped_corrupt_core = $true; cdp_confirmed_absent = $true; normal_restart_performed = $false
            cdp_listener_retained = $false; restart_required = $false; warning = 'Corrupt core was not executed; CDP was confirmed absent.'
        }
    }
    $package = $null
    if (-not $probe.listener_absent) {
        $package = Resolve-CodexPackageInfo -AppxManifestPath $AppxManifestPath -PackageFamilyName $PackageFamilyName -AllowFixture:([bool]$AppxManifestPath)
        $probe = Test-CdpEndpoint -Port $Port -ExpectedExecutable $package.executable
    }
    if (-not $probe.ready -and -not $probe.listener_absent) {
        throw "Refusing to alter restore state while CDP port ${Port} is present or cannot be verified: $($probe.binding_error) State and engine were preserved."
    }
    $sessionActive = Test-SessionMayBeApplied -Path $Layout.SessionStatePath -Port $Port
    $shouldRemove = ([bool]$installed.state.enabled -or $sessionActive) -and [bool]$probe.ready
    if ($DryRun) {
        return [pscustomobject][ordered]@{
            schema_version = 1; ok = $true; command = 'restore'; dry_run = $true; port = $Port; would_remove = $shouldRemove
            normal_restart_performed = $false; cdp_listener_retained = [bool]$probe.ready; restart_required = [bool]$probe.ready
            warning = if ($probe.ready) { 'The skin can be removed live, but Codex must be quit and reopened normally to close the CDP listener.' } else { $null }
        }
    }
    $engine = $null
    if ($shouldRemove) {
        if (-not $package) {
            $package = Resolve-CodexPackageInfo -AppxManifestPath $AppxManifestPath -PackageFamilyName $PackageFamilyName -AllowFixture:([bool]$AppxManifestPath)
        }
        $engine = Invoke-CoreCli -Action remove -Package $package -ReleasePath $installed.release_path -SessionStatePath $Layout.SessionStatePath -Port $Port
    }
    $state = $installed.state
    $state | Add-Member -MemberType NoteProperty -Name enabled -Value $false -Force
    $state | Add-Member -MemberType NoteProperty -Name last_restored_at -Value (Get-UtcTimestamp) -Force
    Write-JsonAtomic -Path $Layout.InstallStatePath -Value $state
    [pscustomobject][ordered]@{
        schema_version = 1; ok = $true; command = 'restore'; dry_run = $false; already_inactive = [bool]($probe.listener_absent -and -not $shouldRemove); engine = $engine
        normal_restart_performed = $false; cdp_listener_retained = [bool]$probe.ready; restart_required = [bool]$probe.ready
        warning = if ($probe.ready) { 'Quit Codex and reopen it normally to close the verified CDP listener.' } else { $null }
    }
}

function Assert-SafeManagedPath {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$ExpectedLeaf
    )
    $full = Get-FullPath $Path
    Assert-NoReparseAncestors -Path $full
    $leaf = Split-Path -Leaf $full
    if ($leaf -ne $ExpectedLeaf) { throw "Refusing destructive operation: expected leaf '$ExpectedLeaf', got '$leaf'." }
    $root = [System.IO.Path]::GetPathRoot($full)
    if ($full -eq $root -or $full.Length -lt ($root.Length + $ExpectedLeaf.Length + 2)) { throw "Refusing unsafe managed path: $full" }
    return $full
}

function Invoke-UninstallCommand {
    param(
        [Parameter(Mandatory)]$Layout,
        [int]$Port,
        [switch]$DryRun,
        [string]$AppxManifestPath,
        [string]$PackageFamilyName
    )
    $state = Get-InstallState -Layout $Layout
    if (-not $state -or -not $state.installed) {
        return [pscustomobject][ordered]@{ schema_version = 1; ok = $true; command = 'uninstall'; dry_run = [bool]$DryRun; already_uninstalled = $true }
    }
    $restore = Invoke-RestoreCommand -Layout $Layout -Port $Port -AppxManifestPath $AppxManifestPath -PackageFamilyName $PackageFamilyName -DryRun:$DryRun
    $engineRoot = Assert-SafeManagedPath -Path $Layout.EngineRoot -ExpectedLeaf 'engine'
    if ($DryRun) {
        return [pscustomobject][ordered]@{ schema_version = 1; ok = $true; command = 'uninstall'; dry_run = $true; would_remove = $engineRoot; restore = $restore }
    }
    Assert-OwnedDirectory -Path $Layout.Root -MarkerName $script:RootMarkerName -MarkerContent $script:RootMarkerContent
    Assert-OwnedDirectory -Path $engineRoot -MarkerName $script:EngineMarkerName -MarkerContent $script:EngineMarkerContent
    Assert-NoReparsePoints -Path $engineRoot
    Remove-WindowsLaunchers -Layout $Layout
    if (Test-Path -LiteralPath $engineRoot) { Remove-Item -LiteralPath $engineRoot -Recurse -Force }
    $state | Add-Member -MemberType NoteProperty -Name installed -Value $false -Force
    $state | Add-Member -MemberType NoteProperty -Name enabled -Value $false -Force
    $state | Add-Member -MemberType NoteProperty -Name release_path -Value $null -Force
    $state | Add-Member -MemberType NoteProperty -Name uninstalled_at -Value (Get-UtcTimestamp) -Force
    Write-JsonAtomic -Path $Layout.InstallStatePath -Value $state
    [pscustomobject][ordered]@{ schema_version = 1; ok = $true; command = 'uninstall'; dry_run = $false; removed = $engineRoot; restore = $restore }
}

function Confirm-Purge {
    param([switch]$Yes, [string]$Confirm)
    if ($Yes -and $Confirm -ceq $script:PurgePhrase) { return $true }
    if ($Yes -or $Confirm) { throw "Non-interactive purge requires both -Yes and -Confirm $script:PurgePhrase." }
    $first = Read-Host 'Purge removes all Codex QQ Skin state. Type YES to continue'
    if ($first -cne 'YES') { throw 'Purge cancelled at the first confirmation.' }
    $second = Read-Host "Type $script:PurgePhrase to confirm permanently"
    if ($second -cne $script:PurgePhrase) { throw 'Purge cancelled at the second confirmation.' }
    return $true
}

function Invoke-PurgeCommand {
    param(
        [Parameter(Mandatory)]$Layout,
        [switch]$DryRun,
        [switch]$Yes,
        [string]$Confirm
    )
    $root = Assert-SafeManagedPath -Path $Layout.Root -ExpectedLeaf $script:ProductName
    $state = Get-InstallState -Layout $Layout
    $port = if ($state -and $state.PSObject.Properties['port'] -and $state.port) { [int]$state.port } else { 9229 }
    $sessionActive = Test-SessionMayBeApplied -Path $Layout.SessionStatePath -Port $port
    if ([bool]($state -and $state.PSObject.Properties['enabled'] -and $state.enabled) -or $sessionActive) {
        throw 'Refusing to purge enabled or possibly applied skin state. Run restore (or uninstall) successfully before purge; state and engine were preserved.'
    }
    if ($DryRun) {
        return [pscustomobject][ordered]@{
            schema_version = 1; ok = $true; command = 'purge'; dry_run = $true; would_remove = $root
            confirmation_required = @('-Yes', "-Confirm $script:PurgePhrase")
        }
    }
    Confirm-Purge -Yes:$Yes -Confirm $Confirm | Out-Null
    Assert-OwnedDirectory -Path $root -MarkerName $script:RootMarkerName -MarkerContent $script:RootMarkerContent
    Assert-NoReparsePoints -Path $root
    Remove-WindowsLaunchers -Layout $Layout
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
    [pscustomobject][ordered]@{ schema_version = 1; ok = $true; command = 'purge'; dry_run = $false; removed = $root }
}

function Invoke-CodexSkinCommand {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateSet('install', 'start', 'status', 'doctor', 'verify', 'restore', 'uninstall', 'purge')][string]$Command,
        [ValidateRange(1024, 65535)][int]$Port = 9229,
        [string]$InstallRoot,
        [string]$SourceRoot = (Split-Path -Parent $PSScriptRoot),
        [switch]$Launch,
        [switch]$NoLaunch,
        [switch]$DryRun,
        [switch]$Yes,
        [string]$Confirm,
        [string]$AppxManifestPath,
        [string]$PackageFamilyName
    )
    if ($Launch) { throw 'Install never starts Codex. Run the separate start command after install and verify.' }
    if ($Command -ne 'install' -and $NoLaunch) { throw '-NoLaunch applies only to install.' }
    $layout = Get-CodexSkinLayout -InstallRoot $InstallRoot
    $platformTestRoot = Get-PlatformTestScratchRoot
    if ($platformTestRoot) {
        Assert-PlatformTestLayout -Layout $layout -ScratchRoot $platformTestRoot
        if ($Command -eq 'install') {
            Assert-PlatformTestPath -Path $SourceRoot -ScratchRoot $platformTestRoot -Description 'source root' | Out-Null
        }
        if ($AppxManifestPath) {
            Assert-PlatformTestPath -Path $AppxManifestPath -ScratchRoot $platformTestRoot -Description 'Appx manifest' | Out-Null
        }
        if (@('install', 'start', 'status', 'doctor', 'restore', 'uninstall') -contains $Command) {
            if (-not $AppxManifestPath -or -not $PackageFamilyName) {
                throw "Fixture command '$Command' requires explicit -AppxManifestPath and -PackageFamilyName inside the guarded scratch root."
            }
        }
        if ($Command -eq 'start' -and -not $DryRun) {
            throw 'Fixture mode forbids live start; only start --dry-run is permitted.'
        }
    }
    $mutex = $null
    $lockAcquired = $false
    try {
        if (@('install', 'start', 'restore', 'uninstall', 'purge') -contains $Command) {
            $lockKey = Get-Sha256ForText -Text $layout.Root.ToLowerInvariant()
            $mutex = [System.Threading.Mutex]::new($false, "Local\CodexQQSkin-$lockKey")
            try { $lockAcquired = $mutex.WaitOne(0) }
            catch [System.Threading.AbandonedMutexException] { $lockAcquired = $true }
            if (-not $lockAcquired) { throw "Another Codex QQ Skin lifecycle command is already running for '$($layout.Root)'." }
        }
        switch ($Command) {
            'install' { Invoke-InstallCommand -Layout $layout -SourceRoot $SourceRoot -DryRun:$DryRun -Port $Port -AppxManifestPath $AppxManifestPath -PackageFamilyName $PackageFamilyName }
            'start' { Invoke-StartCommand -Layout $layout -Port $Port -AppxManifestPath $AppxManifestPath -PackageFamilyName $PackageFamilyName -DryRun:$DryRun }
            'status' { Invoke-StatusCommand -Layout $layout -Port $Port -AppxManifestPath $AppxManifestPath -PackageFamilyName $PackageFamilyName }
            'doctor' { Invoke-DoctorCommand -Layout $layout -Port $Port -AppxManifestPath $AppxManifestPath -PackageFamilyName $PackageFamilyName -DryRun:$DryRun }
            'verify' { Invoke-VerifyCommand -Layout $layout }
            'restore' { Invoke-RestoreCommand -Layout $layout -Port $Port -AppxManifestPath $AppxManifestPath -PackageFamilyName $PackageFamilyName -DryRun:$DryRun }
            'uninstall' { Invoke-UninstallCommand -Layout $layout -Port $Port -DryRun:$DryRun -AppxManifestPath $AppxManifestPath -PackageFamilyName $PackageFamilyName }
            'purge' { Invoke-PurgeCommand -Layout $layout -DryRun:$DryRun -Yes:$Yes -Confirm $Confirm }
        }
    }
    finally {
        if ($mutex) {
            if ($lockAcquired) { $mutex.ReleaseMutex() }
            $mutex.Dispose()
        }
    }
}

Export-ModuleMember -Function @(
    'Get-CodexSkinLayout',
    'Get-ManagedTreeDigest',
    'Test-ManagedRelease',
    'Resolve-CodexManifestInfo',
    'Resolve-CodexPackageInfo',
    'Invoke-CodexSkinCommand'
)
