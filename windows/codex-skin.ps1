#Requires -Version 5.1
[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Position = 0)]
    [ValidateSet('install', 'start', 'status', 'doctor', 'verify', 'restore', 'uninstall', 'purge')]
    [string]$Command = 'install',

    [ValidateRange(1024, 65535)]
    [int]$Port = 9229,

    [string]$InstallRoot,
    [string]$SourceRoot = (Split-Path -Parent $PSScriptRoot),
    [string]$AppxManifestPath,
    [string]$PackageFamilyName,

    [switch]$Launch,
    [Alias('no-launch')]
    [switch]$NoLaunch,
    [Alias('dry-run')]
    [switch]$DryRun,
    [switch]$Yes,
    [string]$Confirm
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

try {
    Import-Module (Join-Path $PSScriptRoot 'CodexSkin.psm1') -Force
    $parameters = @{
        Command           = $Command
        Port              = $Port
        SourceRoot        = $SourceRoot
        Launch            = $Launch
        NoLaunch          = $NoLaunch
        DryRun            = $DryRun
        Yes               = $Yes
        Confirm           = $Confirm
        AppxManifestPath  = $AppxManifestPath
        PackageFamilyName = $PackageFamilyName
    }
    if ($InstallRoot) {
        $parameters.InstallRoot = $InstallRoot
    }

    $result = Invoke-CodexSkinCommand @parameters
    $result | ConvertTo-Json -Depth 16 -Compress
    if ($result.ok -eq $false) { exit 1 }
    exit 0
}
catch {
    $errorResult = [ordered]@{
        schema_version = 1
        ok             = $false
        command        = $Command
        error          = [ordered]@{
            code    = 'platform_error'
            message = $_.Exception.Message
        }
    }
    $errorResult | ConvertTo-Json -Depth 8 -Compress
    exit 1
}
