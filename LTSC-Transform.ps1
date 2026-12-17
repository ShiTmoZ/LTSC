<#
.SYNOPSIS
    LTSC-Transform.ps1 - Modular Windows 11 Pro to Enterprise LTSC Optimization Engine.

.DESCRIPTION
    Transitions a standard Windows 11 installation into a clean, low-bloat LTSC-style
    environment using native policies, reversible manifest-based rollback snapshots,
    and optional Windows Defender performance tuning.

    Strictly preserves:
    - Windows Update (wuauserv, UsoSvc, WaaSMedicSvc)
    - Security Core (WinDefend, mpssvc, SmartScreen, SecurityHealthService)
    - Store & Runtimes (WindowsStore, VCLibs, UI.Xaml, DirectX, GameMode)

.PARAMETER Interactive
    Launches an interactive console menu with live option toggles, stage selection,
    true dry-run simulation (-WhatIf), and one-click rollback.

.PARAMETER Stages
    One or more stages (1..5) to run in non-interactive mode. Defaults to @(1,2,3,4,5).

.PARAMETER KeepXbox
    Preserves Xbox AppX packages and Xbox Live / Game Pass services.

.PARAMETER KeepWidgets
    Preserves Windows Widgets policy, taskbar button, and Web Experience Pack.

.PARAMETER KeepCopilot
    Preserves Windows Copilot, Windows AI / Recall policies, and Microsoft.Copilot AppX.

.PARAMETER SkipProvisionedRemoval
    Removes AppX packages for installed users without DISM de-provisioning.

.PARAMETER TaskbarSearchMode
    Controls taskbar search icon state: Keep (default), Hidden, IconOnly, IconAndLabel, or SearchBox.

.PARAMETER IncludeDefender
    Also applies Windows Defender optimization profile after transformation stages.

.PARAMETER DefenderProfile
    Defender tuning profile when -IncludeDefender is set: Balanced (default) or Minimal.

.PARAMETER RollbackSession
    Path to an existing backup session directory to roll back immediately.

.PARAMETER BackupPath
    Root directory for session backups and rollback manifests.
    Defaults to "$env:SystemDrive\LTSC-Transform-Backups".

.EXAMPLE
    .\LTSC-Transform.ps1 -WhatIf
    Executes a complete dry-run across all 5 stages without writing any files or changing OS state.

.EXAMPLE
    .\LTSC-Transform.ps1 -Interactive
    Launches the interactive console operator menu.

.EXAMPLE
    .\LTSC-Transform.ps1 -KeepXbox -Stages 1,2,3,4,5 -IncludeDefender -DefenderProfile Balanced
    Runs full transformation while preserving Xbox / Game Pass and applying Balanced Defender tuning.
#>

#Requires -RunAsAdministrator

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Interactive CLI output and menu rendering.')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Delegates ShouldProcess checks to LTSC.Core functions.')]
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory = $false)]
    [switch]$Interactive,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 5)]
    [int[]]$Stages = @(1, 2, 3, 4, 5),

    [Parameter(Mandatory = $false)]
    [switch]$KeepXbox,

    [Parameter(Mandatory = $false)]
    [switch]$KeepWidgets,

    [Parameter(Mandatory = $false)]
    [switch]$KeepCopilot,

    [Parameter(Mandatory = $false)]
    [switch]$SkipProvisionedRemoval,

    [Parameter(Mandatory = $false)]
    [ValidateSet('Keep', 'Hidden', 'IconOnly', 'IconAndLabel', 'SearchBox')]
    [string]$TaskbarSearchMode = 'Keep',

    [Parameter(Mandatory = $false)]
    [switch]$IncludeDefender,

    [Parameter(Mandatory = $false)]
    [ValidateSet('Balanced', 'Minimal')]
    [string]$DefenderProfile = 'Balanced',

    [Parameter(Mandatory = $false)]
    [string]$RollbackSession,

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

function Invoke-SelectedStages {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Delegates ShouldProcess to LTSC.Core stage functions.')]
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)]
        [int[]]$StageList,

        [Parameter(Mandatory = $true)]
        [bool]$OptKeepXbox,

        [Parameter(Mandatory = $true)]
        [bool]$OptKeepWidgets,

        [Parameter(Mandatory = $true)]
        [bool]$OptKeepCopilot,

        [Parameter(Mandatory = $true)]
        [bool]$OptSkipProvisioned,

        [Parameter(Mandatory = $true)]
        [string]$OptSearchMode,

        [Parameter(Mandatory = $true)]
        [bool]$OptIncludeDefender,

        [Parameter(Mandatory = $true)]
        [string]$OptDefenderProfile,

        [Parameter(Mandatory = $true)]
        [string]$OptBackupPath
    )

    $isDryRun = [bool]$WhatIfPreference
    $uniqueStages = @($StageList | Sort-Object -Unique)

    foreach ($stage in $uniqueStages) {
        switch ($stage) {
            1 {
                Invoke-Stage1TelemetrySuppression -BackupPath $OptBackupPath -WhatIf:$isDryRun
            }
            2 {
                Invoke-Stage2ShellDecoupling `
                    -KeepWidgets:$OptKeepWidgets `
                    -KeepCopilot:$OptKeepCopilot `
                    -TaskbarSearchMode $OptSearchMode `
                    -BackupPath $OptBackupPath `
                    -WhatIf:$isDryRun
            }
            3 {
                Invoke-Stage3UwpBloatRemoval `
                    -KeepXbox:$OptKeepXbox `
                    -KeepWidgets:$OptKeepWidgets `
                    -KeepCopilot:$OptKeepCopilot `
                    -SkipProvisionedRemoval:$OptSkipProvisioned `
                    -BackupPath $OptBackupPath `
                    -WhatIf:$isDryRun
            }
            4 {
                Invoke-Stage4ServiceOptimization `
                    -KeepXbox:$OptKeepXbox `
                    -BackupPath $OptBackupPath `
                    -WhatIf:$isDryRun
            }
            5 {
                Invoke-Stage5VerificationReport
            }
        }
    }

    if ($OptIncludeDefender) {
        $defResult = Invoke-DefenderOptimization -Profile $OptDefenderProfile -BackupPath $OptBackupPath -WhatIf:$isDryRun
        if (-not $isDryRun -and -not $defResult.Success) {
            Write-EngineLog -Message 'One or more Defender settings failed to apply. Review warnings/errors above.' -Level WARN
        }
    }
}

function Show-InteractiveMenu {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Interactive CLI menu rendering.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Interactive menu delegates ShouldProcess to stage calls.')]
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    $optKeepXbox        = [bool]$KeepXbox
    $optKeepWidgets     = [bool]$KeepWidgets
    $optKeepCopilot     = [bool]$KeepCopilot
    $optSkipProvisioned = [bool]$SkipProvisionedRemoval
    $optIncludeDefender = [bool]$IncludeDefender
    $optDefenderProfile = $DefenderProfile
    $optSearchMode      = $TaskbarSearchMode

    do {
        Write-Host "`n==================================================================" -ForegroundColor Cyan
        Write-Host '   WINDOWS 11 -> ENTERPRISE LTSC TRANSFORMATION ENGINE (v2.0)' -ForegroundColor White
        Write-Host '==================================================================' -ForegroundColor Cyan
        Write-Host "  Options: KeepXbox=$optKeepXbox | KeepWidgets=$optKeepWidgets | KeepCopilot=$optKeepCopilot" -ForegroundColor Gray
        Write-Host "           SearchMode=$optSearchMode | IncludeDefender=$optIncludeDefender ($optDefenderProfile)" -ForegroundColor Gray
        Write-Host '------------------------------------------------------------------' -ForegroundColor DarkCyan
        Write-Host '  [1] Run Stage 1: Native Telemetry & Feedback Suppression'
        Write-Host '  [2] Run Stage 2: Shell, Widgets, Copilot/Recall & UX Decoupling'
        Write-Host '  [3] Run Stage 3: UWP Consumer Bloatware Removal (AppX + DISM)'
        Write-Host '  [4] Run Stage 4: Background Service & GameDVR Optimization'
        Write-Host '  [5] Run Stage 5: Verification & Policy Compliance Audit Report'
        Write-Host "  [6] Run Defender Optimization ($optDefenderProfile Profile)"
        Write-Host '  [A] Execute ALL Stages Sequentially (Full LTSC Transform)'
        Write-Host '  [D] Execute Full Dry-Run Simulation (-WhatIf, Zero Disk Writes)'
        Write-Host '  [X] Toggle KeepXbox        [W] Toggle KeepWidgets'
        Write-Host '  [C] Toggle KeepCopilot     [P] Switch Defender Profile'
        Write-Host '  [R] Rollback Latest Backup Session'
        Write-Host '  [Q] Quit'
        Write-Host '==================================================================' -ForegroundColor Cyan

        $choice = (Read-Host -Prompt 'Select an operation').Trim().ToUpperInvariant()

        switch ($choice) {
            '1' { Invoke-SelectedStages -StageList @(1) -OptKeepXbox $optKeepXbox -OptKeepWidgets $optKeepWidgets -OptKeepCopilot $optKeepCopilot -OptSkipProvisioned $optSkipProvisioned -OptSearchMode $optSearchMode -OptIncludeDefender $false -OptDefenderProfile $optDefenderProfile -OptBackupPath $BackupPath }
            '2' { Invoke-SelectedStages -StageList @(2) -OptKeepXbox $optKeepXbox -OptKeepWidgets $optKeepWidgets -OptKeepCopilot $optKeepCopilot -OptSkipProvisioned $optSkipProvisioned -OptSearchMode $optSearchMode -OptIncludeDefender $false -OptDefenderProfile $optDefenderProfile -OptBackupPath $BackupPath }
            '3' { Invoke-SelectedStages -StageList @(3) -OptKeepXbox $optKeepXbox -OptKeepWidgets $optKeepWidgets -OptKeepCopilot $optKeepCopilot -OptSkipProvisioned $optSkipProvisioned -OptSearchMode $optSearchMode -OptIncludeDefender $false -OptDefenderProfile $optDefenderProfile -OptBackupPath $BackupPath }
            '4' { Invoke-SelectedStages -StageList @(4) -OptKeepXbox $optKeepXbox -OptKeepWidgets $optKeepWidgets -OptKeepCopilot $optKeepCopilot -OptSkipProvisioned $optSkipProvisioned -OptSearchMode $optSearchMode -OptIncludeDefender $false -OptDefenderProfile $optDefenderProfile -OptBackupPath $BackupPath }
            '5' { Invoke-SelectedStages -StageList @(5) -OptKeepXbox $optKeepXbox -OptKeepWidgets $optKeepWidgets -OptKeepCopilot $optKeepCopilot -OptSkipProvisioned $optSkipProvisioned -OptSearchMode $optSearchMode -OptIncludeDefender $false -OptDefenderProfile $optDefenderProfile -OptBackupPath $BackupPath }
            '6' {
                [void](Invoke-DefenderOptimization -Profile $optDefenderProfile -BackupPath $BackupPath)
            }
            'A' {
                Invoke-SelectedStages -StageList @(1, 2, 3, 4, 5) -OptKeepXbox $optKeepXbox -OptKeepWidgets $optKeepWidgets -OptKeepCopilot $optKeepCopilot -OptSkipProvisioned $optSkipProvisioned -OptSearchMode $optSearchMode -OptIncludeDefender $optIncludeDefender -OptDefenderProfile $optDefenderProfile -OptBackupPath $BackupPath
                Write-Host "`n[COMPLETE] LTSC Transformation finished. Reboot recommended to finalize shell changes." -ForegroundColor Green
            }
            'D' {
                Write-Host "`n[SIMULATION] Executing full dry-run with -WhatIf (no backup directories created)..." -ForegroundColor Magenta
                Invoke-SelectedStages -StageList @(1, 2, 3, 4, 5) -OptKeepXbox $optKeepXbox -OptKeepWidgets $optKeepWidgets -OptKeepCopilot $optKeepCopilot -OptSkipProvisioned $optSkipProvisioned -OptSearchMode $optSearchMode -OptIncludeDefender $optIncludeDefender -OptDefenderProfile $optDefenderProfile -OptBackupPath $BackupPath -WhatIf
            }
            'X' { $optKeepXbox = -not $optKeepXbox }
            'W' { $optKeepWidgets = -not $optKeepWidgets }
            'C' { $optKeepCopilot = -not $optKeepCopilot }
            'P' {
                $optDefenderProfile = if ($optDefenderProfile -eq 'Balanced') { 'Minimal' } else { 'Balanced' }
            }
            'R' {
                $sessions = @(Get-RollbackSessionList -BackupPath $BackupPath | Where-Object -FilterScript { $_.HasManifest })
                if ($sessions.Count -eq 0) {
                    Write-Host "No rollback sessions found under $BackupPath" -ForegroundColor Yellow
                }
                else {
                    $latest = $sessions[0]
                    $confirm = (Read-Host -Prompt "Roll back session '$($latest.SessionId)'? (Y/N)").Trim().ToUpperInvariant()
                    if ($confirm -eq 'Y') {
                        Invoke-SessionRollback -SessionDir $latest.SessionDir -Confirm:$false
                    }
                }
            }
            'Q' { Write-Host 'Exiting LTSC-Transform Engine.' -ForegroundColor Gray }
            default { Write-Host 'Invalid selection. Choose 1-6, A, D, X, W, C, P, R, or Q.' -ForegroundColor Yellow }
        }
    } while ($choice -ne 'Q')
}

# ==============================================================================
# ENTRY POINT ROUTING
# ==============================================================================

if (-not [string]::IsNullOrWhiteSpace($RollbackSession)) {
    Invoke-SessionRollback -SessionDir $RollbackSession -WhatIf:([bool]$WhatIfPreference)
    exit 0
}

if ($Interactive) {
    Show-InteractiveMenu
}
else {
    Invoke-SelectedStages `
        -StageList $Stages `
        -OptKeepXbox ([bool]$KeepXbox) `
        -OptKeepWidgets ([bool]$KeepWidgets) `
        -OptKeepCopilot ([bool]$KeepCopilot) `
        -OptSkipProvisioned ([bool]$SkipProvisionedRemoval) `
        -OptSearchMode $TaskbarSearchMode `
        -OptIncludeDefender ([bool]$IncludeDefender) `
        -OptDefenderProfile $DefenderProfile `
        -OptBackupPath $BackupPath `
        -WhatIf:([bool]$WhatIfPreference)

    if (-not $WhatIfPreference) {
        Write-Host "`n[COMPLETE] LTSC Transformation finished. A system reboot is recommended." -ForegroundColor Green
    }
}
