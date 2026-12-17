<#
.SYNOPSIS
    Set-MinimalDefender.ps1 - Windows Defender Performance Tuning & Restoration Utility.

.DESCRIPTION
    Applies either the Balanced (zero security trade-off) or Minimal (maximum IO/CPU reduction)
    Windows Defender performance policy, with Tamper Protection awareness, proper enum handling,
    -WhatIf simulation support, manifest rollback tracking, and -RestoreDefaults support.

.PARAMETER Profile
    Optimization profile:
    - Minimal (default): Disables archive, removable-drive, email, and QUIC scanning plus low-CPU idle scheduling.
    - Balanced: Keeps all scanning active while enforcing low CPU priority, 15% CPU cap, and idle-only scheduled scans.

.PARAMETER CpuLoadFactor
    Optional override for ScanAvgCPULoadFactor (5..100).

.PARAMETER KeepArchiveScanning
    Keeps ZIP/RAR/7z archive scanning enabled when using the Minimal profile.

.PARAMETER KeepQuicParsing
    Keeps QUIC (HTTP/3) protocol inspection enabled when using the Minimal profile.

.PARAMETER KeepRemovableDriveScanning
    Keeps removable/USB drive scanning enabled when using the Minimal profile.

.PARAMETER KeepEmailScanning
    Keeps email scanning enabled when using the Minimal profile.

.PARAMETER RestoreDefaults
    Restores standard Microsoft default values for the tuned Defender preferences.

.PARAMETER BackupPath
    Root directory where rollback snapshots and logs are saved when changes occur.

.EXAMPLE
    .\Set-MinimalDefender.ps1 -Profile Balanced -WhatIf
    Previews Balanced Defender settings without applying changes.

.EXAMPLE
    .\Set-MinimalDefender.ps1 -RestoreDefaults
    Restores Microsoft default Defender preferences.
#>

#Requires -RunAsAdministrator

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'CLI status banner and summary output.')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Delegates ShouldProcess checks to LTSC.Core Defender functions.')]
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory = $false)]
    [ValidateSet('Balanced', 'Minimal')]
    [string]$Profile = 'Minimal',

    [Parameter(Mandatory = $false)]
    [ValidateRange(5, 100)]
    [int]$CpuLoadFactor = 0,

    [Parameter(Mandatory = $false)]
    [switch]$KeepArchiveScanning,

    [Parameter(Mandatory = $false)]
    [switch]$KeepQuicParsing,

    [Parameter(Mandatory = $false)]
    [switch]$KeepRemovableDriveScanning,

    [Parameter(Mandatory = $false)]
    [switch]$KeepEmailScanning,

    [Parameter(Mandatory = $false)]
    [switch]$RestoreDefaults,

    [Parameter(Mandatory = $false)]
    [string]$BackupPath = "$env:SystemDrive\LTSC-Transform-Backups"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$coreManifest = Join-Path -Path $PSScriptRoot -ChildPath 'src\LTSC.Core.psd1'
if (-not (Test-Path -Path $coreManifest)) {
    throw "Required engine module not found at: $coreManifest"
}
Import-Module -Name $coreManifest -Force

if ($RestoreDefaults) {
    $restored = Restore-DefenderDefault -WhatIf:([bool]$WhatIfPreference)
    if (-not $restored) {
        Write-Host "`n[ERROR] One or more default Defender settings failed to restore." -ForegroundColor Red
        exit 1
    }
    if (-not $WhatIfPreference) {
        Write-Host "`n[SUCCESS] Default Windows Defender preferences restored." -ForegroundColor Green
    }
    exit 0
}

Write-Host '==========================================================' -ForegroundColor Cyan
Write-Host "  WINDOWS DEFENDER PERFORMANCE POLICY ($($Profile.ToUpperInvariant()))" -ForegroundColor Cyan
Write-Host '==========================================================' -ForegroundColor Cyan

$result = Invoke-DefenderOptimization `
    -Profile $Profile `
    -CpuLoadFactor $CpuLoadFactor `
    -KeepArchiveScanning:$KeepArchiveScanning `
    -KeepQuicParsing:$KeepQuicParsing `
    -KeepRemovableDriveScanning:$KeepRemovableDriveScanning `
    -KeepEmailScanning:$KeepEmailScanning `
    -BackupPath $BackupPath `
    -WhatIf:([bool]$WhatIfPreference)

if ($WhatIfPreference) {
    Write-Host "`n[DRY-RUN] Simulation completed. No Defender settings were modified." -ForegroundColor Magenta
    exit 0
}

if (-not $result.Success) {
    Write-Host "`n[ERROR] Defender optimization completed with errors:" -ForegroundColor Red
    foreach ($err in $result.Failed) {
        Write-Host "  - $err" -ForegroundColor Red
    }
    if ($result.TamperProtected -eq $true) {
        Write-Host 'Tip: Disable Tamper Protection temporarily in Windows Security -> Virus & threat protection settings, then re-run.' -ForegroundColor Yellow
    }
    exit 1
}

Write-Host "`n[SUCCESS] Defender '$Profile' policy applied ($($result.Applied.Count) updated, $($result.Skipped.Count) skipped)." -ForegroundColor Green
Write-Host "Real-Time Protection: $($result.RealTimeProtectionEnabled) | Behavior Monitoring: $($result.BehaviorMonitorEnabled)" -ForegroundColor Green
