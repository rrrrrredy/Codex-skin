#Requires -Version 5.1
# Public Windows entrypoint. It intentionally parses both PowerShell-style
# (-DryRun) and portable GNU-style (--dry-run) flags so a Codex task can use the
# same lifecycle vocabulary on Windows and macOS.
$ErrorActionPreference = 'Stop'

# The Appx module and IApplicationActivationManager are Windows PowerShell
# surfaces. PowerShell 7 can discover the module but cannot load it, so keep the
# public command portable by handing off to the inbox Windows PowerShell host.
if ($PSVersionTable.PSEdition -eq 'Core') {
    $windowsPowerShell = if ($env:SystemRoot) {
        Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    } else { $null }
    if (-not $windowsPowerShell -or -not (Test-Path -LiteralPath $windowsPowerShell -PathType Leaf)) {
        throw 'Windows PowerShell 5.1 is required to query and activate the Codex Appx package.'
    }
    & $windowsPowerShell -NoLogo -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath @args
    exit $LASTEXITCODE
}

$command = 'install'
$port = 9229
$sourceRoot = $PSScriptRoot
$installRoot = $null
$appxManifestPath = $null
$packageFamilyName = $null
$launch = $false
$noLaunch = $false
$dryRun = $false
$yes = $false
$confirm = $null
$raw = @($args)
$index = 0
$commands = @('install', 'start', 'status', 'doctor', 'verify', 'restore', 'uninstall', 'purge')

function Write-UsageError {
    param([string]$Message)
    [ordered]@{
        schema_version = 1
        ok = $false
        command = $command
        error = [ordered]@{ code = 'usage'; message = $Message }
    } | ConvertTo-Json -Depth 5 -Compress
    exit 2
}

function Get-OptionValue {
    param([string]$Option)
    $script:index++
    if ($script:index -ge $script:raw.Count) { Write-UsageError "$Option requires a value." }
    $value = [string]$script:raw[$script:index]
    $script:index++
    return $value
}

if ($raw.Count -gt 0 -and -not ([string]$raw[0]).StartsWith('-')) {
    $command = [string]$raw[0]
    $index = 1
}
if ($commands -notcontains $command) { Write-UsageError "Unknown command: $command" }

while ($index -lt $raw.Count) {
    $token = [string]$raw[$index]
    switch -CaseSensitive ($token) {
        { $_ -in @('--port', '-Port') } { $portText = Get-OptionValue $token; if (-not [int]::TryParse($portText, [ref]$port)) { Write-UsageError 'Port must be an integer.' }; continue }
        { $_ -in @('--source-root', '-SourceRoot') } { $sourceRoot = Get-OptionValue $token; continue }
        { $_ -in @('--install-root', '-InstallRoot') } { $installRoot = Get-OptionValue $token; continue }
        { $_ -in @('--appx-manifest', '--appx-manifest-path', '-AppxManifestPath') } { $appxManifestPath = Get-OptionValue $token; continue }
        { $_ -in @('--package-family-name', '-PackageFamilyName') } { $packageFamilyName = Get-OptionValue $token; continue }
        { $_ -in @('--launch', '-Launch') } { $launch = $true; $index++; continue }
        { $_ -in @('--no-launch', '-NoLaunch') } { $noLaunch = $true; $index++; continue }
        { $_ -in @('--dry-run', '-DryRun') } { $dryRun = $true; $index++; continue }
        { $_ -in @('--yes', '-Yes') } { $yes = $true; $index++; continue }
        { $_ -in @('--confirm', '-Confirm') } { $confirm = Get-OptionValue $token; continue }
        { $_ -in @('--help', '-Help', '-h') } {
            @'
Usage: .\install.ps1 [install|start|status|doctor|verify|restore|uninstall|purge] [options]
Default: install --no-launch

Options: --port N --source-root PATH --install-root PATH --launch --no-launch
         --dry-run --yes --confirm PURGE-CODEX-QQ-SKIN
'@
            exit 0
        }
        default { Write-UsageError "Unknown option: $token" }
    }
}

if ($port -lt 1024 -or $port -gt 65535) { Write-UsageError 'Port must be between 1024 and 65535.' }
if ($launch -and $noLaunch) { Write-UsageError '--launch and --no-launch cannot be combined.' }
if ($command -ne 'install' -and ($launch -or $noLaunch)) { Write-UsageError '--launch/--no-launch apply only to install.' }

$entrypoint = Join-Path $PSScriptRoot 'windows\codex-skin.ps1'
if (-not (Test-Path -LiteralPath $entrypoint -PathType Leaf)) {
    throw "Windows entrypoint not found: $entrypoint"
}
$parameters = @{
    Command = $command
    Port = $port
    SourceRoot = $sourceRoot
    Launch = $launch
    NoLaunch = $noLaunch
    DryRun = $dryRun
    Yes = $yes
    Confirm = $confirm
    AppxManifestPath = $appxManifestPath
    PackageFamilyName = $packageFamilyName
}
if ($installRoot) { $parameters.InstallRoot = $installRoot }
& $entrypoint @parameters
exit $LASTEXITCODE
