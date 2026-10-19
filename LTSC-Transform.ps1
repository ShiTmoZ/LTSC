<#
.SYNOPSIS
    LTSC-Transform.ps1 - Production-Grade Windows 11 Pro to LTSC-Standard Optimization Script.

.DESCRIPTION
    Transitions a retail Windows 11 Pro installation into a minimalist, zero-bloat work environment 
    matching Windows 11 Enterprise LTSC operational standards. 
    
    Strictly preserves:
    - Windows Update (wuauserv, UsoSvc, WaaSMedicSvc)
    - Security Core (WinDefend, mpssvc, SmartScreen, SecurityHealthService)
    - Store & Runtimes (WindowsStore, VCLibs, UI.Xaml, DirectX, GameMode low-latency hooks)

.PARAMETER Interactive
    Launches an interactive console menu to execute individual stages or a full transformation.

.PARAMETER BackupPath
    Directory where Registry backups (.reg) and execution verification logs are stored.
    Defaults to "$env:SystemDrive\LTSC-Transform-Backups".

.EXAMPLE
    .\LTSC-Transform.ps1 -WhatIf
    Executes a complete dry-run across all 5 stages without committing any system changes.

.EXAMPLE
    .\LTSC-Transform.ps1 -Interactive
    Launches the interactive operator menu.

.NOTES
    Author: Principal Windows Systems & OS Performance Engineer
    Compatibility: Windows 11 Pro (22H2 / 23H2 / 24H2+)
    Privileges: Requires Elevation (Run as Administrator)
#>

#Requires -RunAsAdministrator

[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param (
    [Parameter(Mandatory = $false)]
    [switch]$Interactive,

    [Parameter(Mandatory = $false)]
    [string]$BackupPath = "$env:SystemDrive\LTSC-Transform-Backups"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ==============================================================================
# GLOBAL CONFIGURATION & BASELINE METRICS
# ==============================================================================
$Script:Timestamp       = Get-Date -Format "yyyyMMdd-HHmmss"
$Script:SessionDir      = Join-Path -Path $BackupPath -ChildPath "Session-$Script:Timestamp"
$Script:LogFile         = Join-Path -Path $Script:SessionDir -ChildPath "LTSC-Verification-$Script:Timestamp.log"
$Script:InitialFreeMemMB = [math]::Round(((Get-CimInstance -ClassName Win32_OperatingSystem).FreePhysicalMemory / 1024), 2)
    

# Strictly Protected AppX Whitelist (Never touched even if matched by broad filters)
$Script:ProtectedAppxPatterns = @(
    'Microsoft.WindowsStore',
    'Microsoft.StorePurchaseApp',
    'Microsoft.WindowsTerminal',
    'Microsoft.WindowsCalculator',
    'Microsoft.WindowsNotepad',
    'Microsoft.Paint',
    'Microsoft.Windows.Photos',
    'Microsoft.DesktopAppInstaller', # winget core
    'Microsoft.VCLibs*',
    'Microsoft.UI.Xaml*',
    'Microsoft.NET.Native*'
)

# ==============================================================================
# HELPER FUNCTIONS (LOGGING, REGISTRY, STATE MANAGEMENT)
# ==============================================================================

function Write-EngineLog {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)][string]$Message,
        [ValidateSet('INFO', 'WARN', 'ERROR', 'SUCCESS', 'DRYRUN')][string]$Level = 'INFO'
    )
    $Time = Get-Date -Format "HH:mm:ss"
    $FormattedMsg = "[$Time] [$Level]$Message"
    
    $Color = switch ($Level) {
        'INFO'    { 'Cyan' }
        'WARN'    { 'Yellow' }
        'ERROR'   { 'Red' }
        'SUCCESS' { 'Green' }
        'DRYRUN'  { 'Magenta' }
    }
    Write-Host $FormattedMsg -ForegroundColor $Color

    if (Test-Path -Path $Script:SessionDir) {
        Add-Content -Path $Script:LogFile -Value $FormattedMsg -Encoding UTF8
    }
}

function Set-IdempotentRegistryValue {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param (
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)]$Value,
        [ValidateSet('DWord', 'QWord', 'String', 'ExpandString', 'Binary', 'MultiString')]
        [string]$Type = 'DWord'
    )

    try {
        if (-not (Test-Path -Path $Path)) {
            if ($PSCmdlet.ShouldProcess($Path, "Create Registry Key")) {
                New-Item -Path $Path -Force | Out-Null
                Write-EngineLog "Created registry key: $Path" -Level INFO
            } else {
                Write-EngineLog "Would create registry key: $Path" -Level DRYRUN
            }
        }

        $CurrentVal =$null
        if (Test-Path -Path $Path) {$Prop = Get-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue
            if ($null -ne $Prop) {$CurrentVal = $Prop.$Name
            }
        }

        if ($CurrentVal -eq $Value) {
            Write-EngineLog "Registry value already compliant: $Path\$Name =$Value" -Level INFO
            return
        }

        if ($PSCmdlet.ShouldProcess("$Path [$Name = $Value]", "Set-ItemProperty ($Type)")) {
            Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type $Type -Force
            Write-EngineLog "Configured registry: $Path\$Name -> $Value ($Type)" -Level SUCCESS
        } else {
            Write-EngineLog "Would configure registry: $Path\$Name -> $Value ($Type)" -Level DRYRUN
        }
    }
    catch {
        Write-EngineLog "Failed setting registry $Path\$Name : $($_.Exception.Message)" -Level ERROR
    }
}

function Disable-IdempotentScheduledTask {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param (
        [Parameter(Mandatory = $true)][string]$TaskPath,
        [Parameter(Mandatory = $true)][string]$TaskName
    )

    try {
        $Task = Get-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction SilentlyContinue
        if ($null -eq $Task) {
            Write-EngineLog "Scheduled Task not present (Skipped): $TaskPath$TaskName" -Level INFO
            return
        }

        if ($Task.State -eq 'Disabled') {
            Write-EngineLog "Scheduled Task already disabled: $TaskPath$TaskName" -Level INFO
            return
        }

        if ($PSCmdlet.ShouldProcess("$TaskPath$TaskName", "Disable-ScheduledTask")) {
            Disable-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction Stop | Out-Null
            Write-EngineLog "Disabled Scheduled Task: $TaskPath$TaskName" -Level SUCCESS
        } else {
            Write-EngineLog "Would disable Scheduled Task: $TaskPath$TaskName" -Level DRYRUN
        }
    }
    catch {
        Write-EngineLog "Could not disable task $TaskPath$TaskName : $($_.Exception.Message)" -Level WARN
    }
}

function Set-IdempotentServiceState {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param (
        [Parameter(Mandatory = $true)][string]$ServiceName,
        [ValidateSet('Disabled', 'Manual', 'Automatic')][string]$StartupType = 'Manual',
        [switch]$StopService
    )

    try {
        $Svc = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
        if ($null -eq $Svc) {
            Write-EngineLog "Service not installed (Skipped): $ServiceName" -Level INFO
            return
        }

        if ($StopService -and $Svc.Status -eq 'Running') {
            if ($PSCmdlet.ShouldProcess($ServiceName, "Stop-Service")) {
                Stop-Service -Name $ServiceName -Force -ErrorAction Stop
                Write-EngineLog "Stopped running service: $ServiceName" -Level SUCCESS
            } else {
                Write-EngineLog "Would stop running service: $ServiceName" -Level DRYRUN
            }
        }

        if ($Svc.StartType -ne $StartupType) {
            if ($PSCmdlet.ShouldProcess("$ServiceName (StartType ->$StartupType)", "Set-Service")) {
                Set-Service -Name $ServiceName -StartupType $StartupType -ErrorAction Stop
                Write-EngineLog "Configured service [$ServiceName] StartupType ->$StartupType" -Level SUCCESS
            } else {
                Write-EngineLog "Would configure service [$ServiceName] StartupType ->$StartupType" -Level DRYRUN
            }
        } else {
            Write-EngineLog "Service [$ServiceName] already set to$StartupType" -Level INFO
        }
    }
    catch {
        Write-EngineLog "Service modification error on [$ServiceName]: $($_.Exception.Message)" -Level WARN
    }
}

# ==============================================================================
# STAGE 5 (PRE-EXECUTION PART): REGISTRY SNAPSHOT & ROLLBACK INITIALIZATION
# ==============================================================================

function Initialize-RollbackSnapshot {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Host "`n================ [PRE-FLIGHT: INITIALIZING ROLLBACK SNAPSHOT] ================" -ForegroundColor White

    if ($PSCmdlet.ShouldProcess($Script:SessionDir, "Create Backup Directory & Export Registry Hives")) {
        if (-not (Test-Path -Path $Script:SessionDir)) {
            New-Item -Path $Script:SessionDir -ItemType Directory -Force | Out-Null
        }
        Write-EngineLog "Initialized session directory: $Script:SessionDir" -Level INFO
    } else {
        Write-EngineLog "Dry-Run Mode active. Backup directory creation simulated: $Script:SessionDir" -Level DRYRUN
        return
    }

    $KeysToBackup = @{
        "HKLM_DataCollection"         = "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection"
        "HKLM_WindowsSearch"          = "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search"
        "HKLM_Dsh_Widgets"            = "HKLM\SOFTWARE\Policies\Microsoft\Dsh"
        "HKLM_WindowsCopilot"         = "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot"
        "HKCU_WindowsCopilot"         = "HKCU\Software\Policies\Microsoft\Windows\WindowsCopilot"
        "HKCU_ContentDeliveryManager" = "HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
        "HKCU_Search"                 = "HKCU\Software\Microsoft\Windows\CurrentVersion\Search"
        "HKCU_ExplorerAdvanced"       = "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        "HKCU_GameDVR"                = "HKCU\System\GameConfigStore"
        "HKLM_GameDVRPolicy"          = "HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR"
    }

    foreach ($Entry in $KeysToBackup.GetEnumerator()) {
        $RegFile = Join-Path -Path $Script:SessionDir -ChildPath "$($Entry.Key).reg"
        $Proc = Start-Process -FilePath "reg.exe" -ArgumentList "export `"$($Entry.Value)`" `"$RegFile`" /y" -NoNewWindow -Wait -PassThru
        if ($Proc.ExitCode -eq 0) {
            Write-EngineLog "Backed up [$($Entry.Value)] -> $($Entry.Key).reg" -Level SUCCESS
        } else {
            Write-EngineLog "Key [$($Entry.Value)] did not exist prior to run (No .reg export needed)." -Level INFO
        }
    }

    # Generate automated Rollback Script inside session directory
    $RollbackScriptPath = Join-Path -Path $Script:SessionDir -ChildPath "Invoke-Rollback.ps1"
    $RollbackContent = @"
#Requires -RunAsAdministrator
Write-Host "Restoring registry snapshots from $Script:SessionDir..." -ForegroundColor Cyan
Get-ChildItem -Path "$Script:SessionDir" -Filter "*.reg" | ForEach-Object {
    Write-Host "Importing `$(`$_.Name)..."
    Start-Process -FilePath "reg.exe" -ArgumentList "import `"`$(`$_.FullName)`"" -NoNewWindow -Wait
}
Set-Service -Name 'DiagTrack' -StartupType Automatic -ErrorAction SilentlyContinue
Set-Service -Name 'SysMain' -StartupType Automatic -ErrorAction SilentlyContinue
Start-Service -Name 'SysMain' -ErrorAction SilentlyContinue
Write-Host "Rollback complete. Please reboot the workstation." -ForegroundColor Green
"@
    Set-Content -Path $RollbackScriptPath -Value $RollbackContent -Encoding UTF8
    Write-EngineLog "Generated automated rollback script: $RollbackScriptPath" -Level SUCCESS
}

# ==============================================================================
# STAGE 1: NATIVE TELEMETRY & FEEDBACK SUPPRESSION
# ==============================================================================

function Invoke-Stage1TelemetrySuppression {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Host "`n================ [STAGE 1: TELEMETRY & FEEDBACK SUPPRESSION] ================" -ForegroundColor White

    # 1. Disable Connected User Experiences and Telemetry (DiagTrack) & WAP Push (dmwappushservice)
    Set-IdempotentServiceState -ServiceName 'DiagTrack' -StartupType Disabled -StopService
    Set-IdempotentServiceState -ServiceName 'dmwappushservice' -StartupType Disabled -StopService

    # 2. Configure DataCollection Group Policies (0 = Security/Enterprise, 1 = Basic on Pro)
    $DataCollectionPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"
    Set-IdempotentRegistryValue -Path $DataCollectionPath -Name "AllowTelemetry" -Value 0 -Type DWord
    Set-IdempotentRegistryValue -Path $DataCollectionPath -Name "MaxTelemetryAllowed" -Value 0 -Type DWord
    Set-IdempotentRegistryValue -Path $DataCollectionPath -Name "DoNotShowFeedbackNotifications" -Value 1 -Type DWord
    Set-IdempotentRegistryValue -Path $DataCollectionPath -Name "AllowDeviceNameInTelemetry" -Value 0 -Type DWord

    # Suppress Siuf (System Initiated User Feedback) prompts
    $SiufPath = "HKCU:\Software\Microsoft\Siuf\Rules"
    Set-IdempotentRegistryValue -Path $SiufPath -Name "NumberOfSIUFInPeriod" -Value 0 -Type DWord
    Set-IdempotentRegistryValue -Path $SiufPath -Name "PeriodInNanoSeconds" -Value 0 -Type QWord

    # 3. Disable Compatibility Appraiser, CEIP, and Customer Experience Scheduled Tasks
    $TelemetryTasks = @(
        @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'Microsoft Compatibility Appraiser' },
        @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'ProgramDataUpdater' },
        @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'StartupAppTask' },
        @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'PcaPatchDbTask' },
        @{ Path = '\Microsoft\Windows\Autochk\';                Name = 'Proxy' },
        @{ Path = '\Microsoft\Windows\Customer Experience Improvement Program\'; Name = 'Consolidator' },
        @{ Path = '\Microsoft\Windows\Customer Experience Improvement Program\'; Name = 'UsbCeip' },
        @{ Path = '\Microsoft\Windows\DiskDiagnostic\';         Name = 'Microsoft-Windows-DiskDiagnosticDataCollector' },
        @{ Path = '\Microsoft\Windows\Feedback\Siuf\';          Name = 'DmClient' },
        @{ Path = '\Microsoft\Windows\Feedback\Siuf\';          Name = 'DmClientOnScenarioDownload' },
        @{ Path = '\Microsoft\Windows\Windows Error Reporting\'; Name = 'QueueReporting' }
    )

    foreach ($Task in $TelemetryTasks) {
        Disable-IdempotentScheduledTask -TaskPath $Task.Path -TaskName $Task.Name
    }
}

# ==============================================================================
# STAGE 2: SHELL & UX DECOUPLING (LTSC CLEAN DESKTOP)
# ==============================================================================

function Invoke-Stage2ShellDecoupling {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Host "`n================ [STAGE 2: SHELL & UX DECOUPLING (LTSC SHELL)] ================" -ForegroundColor White

    # 1. Disable Bing Web Search in Start Menu & Search Box
    $SearchPolicyPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"
    Set-IdempotentRegistryValue -Path $SearchPolicyPath -Name "DisableWebSearch" -Value 1 -Type DWord
    Set-IdempotentRegistryValue -Path $SearchPolicyPath -Name "ConnectedSearchUseWeb" -Value 0 -Type DWord
    Set-IdempotentRegistryValue -Path $SearchPolicyPath -Name "DisableSearchBoxSuggestions" -Value 1 -Type DWord

    $UserSearchPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search"
    Set-IdempotentRegistryValue -Path $UserSearchPath -Name "BingSearchEnabled" -Value 0 -Type DWord
    Set-IdempotentRegistryValue -Path $UserSearchPath -Name "SearchboxTaskbarMode" -Value 1 -Type DWord # Icon Only
    Set-IdempotentRegistryValue -Path "HKCU:\Software\Policies\Microsoft\Windows\Explorer" -Name "DisableSearchBoxSuggestions" -Value 1 -Type DWord

    # 2. Disable Windows 11 Widgets (Web Experience Pack tray daemon)
    Set-IdempotentRegistryValue -Path "HKLM:\SOFTWARE\Policies\Microsoft\Dsh" -Name "AllowNewsAndInterests" -Value 0 -Type DWord
    Set-IdempotentRegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name "TaskbarDa" -Value 0 -Type DWord
    Set-IdempotentRegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name "ShowCopilotButton" -Value 0 -Type DWord

    # 3. Disable Windows Copilot across Machine and User Policies
    Set-IdempotentRegistryValue -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot" -Name "TurnOffWindowsCopilot" -Value 1 -Type DWord
    Set-IdempotentRegistryValue -Path "HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot" -Name "TurnOffWindowsCopilot" -Value 1 -Type DWord

    # 4. Neutralize ContentDeliveryManager (Lockscreen ads, Start Menu suggestions, silent OEM app installs)
    $CdmPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
    $CdmKeys = @(
        "ContentDeliveryAllowed",
        "OemPreInstalledAppsEnabled",
        "PreInstalledAppsEnabled",
        "PreInstalledAppsEverEnabled",
        "SilentInstalledAppsEnabled",
        "SubscribedContent-310093Enabled", # Windows Welcome Experience
        "SubscribedContent-338387Enabled", # Lockscreen Spotlight Suggestions
        "SubscribedContent-338388Enabled", # Start Menu App Suggestions
        "SubscribedContent-338389Enabled", # Tips and Tricks
        "SubscribedContent-338393Enabled", # Settings Suggested Content
        "SubscribedContent-353694Enabled", # Suggested Content in Settings
        "SubscribedContent-353696Enabled",
        "SubscribedContent-353698Enabled",
        "SystemPaneSuggestionsEnabled",
        "SoftLandingEnabled",
        "RotatingLockScreenOverlayEnabled"
    )

    foreach ($Key in $CdmKeys) {
        Set-IdempotentRegistryValue -Path $CdmPath -Name $Key -Value 0 -Type DWord
    }

    # Disable Cloud Consumer Account State Content
    Set-IdempotentRegistryValue -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent" -Name "DisableWindowsConsumerFeatures" -Value 1 -Type DWord
    Set-IdempotentRegistryValue -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent" -Name "DisableSoftLanding" -Value 1 -Type DWord
}

# ==============================================================================
# STAGE 3: UWP BLOATWARE REMOVAL (PROVISIONED & INSTALLED)
# ==============================================================================

function Invoke-Stage3UwpBloatRemoval {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Host "`n================ [STAGE 3: UWP CONSUMER BLOATWARE REMOVAL] ================" -ForegroundColor White

    # Target Consumer AppX Matrix
    $TargetBloatPackages = @(
        'Microsoft.BingNews',
        'Microsoft.BingWeather',
        'Microsoft.MicrosoftSolitaireCollection',
        'Clipchamp.Clipchamp',
        'Microsoft.WindowsFeedbackHub',
        'Microsoft.Getstarted',              # Tips App
        'Microsoft.549981C3F5F10',           # Cortana
        'Microsoft.GetHelp',
        'Microsoft.Todos',
        'Microsoft.WindowsAlarms',
        'Microsoft.WindowsMaps',
        'Microsoft.People',
        'Microsoft.PowerAutomateDesktop',
        'Microsoft.OutlookForWindows',       # New consumer Outlook wrapper
        'Microsoft.MicrosoftOfficeHub',
        'Microsoft.Xbox.TCUI',
        'Microsoft.XboxGameOverlay',
        'Microsoft.XboxGamingOverlay',
        'Microsoft.XboxIdentityProvider',
        'Microsoft.XboxSpeechToTextOverlay',
        'Microsoft.GamingApp',
        'Microsoft.ZuneMusic',
        'Microsoft.ZuneVideo',
        'Microsoft.YourPhone',
        'MicrosoftCorporationII.QuickAssist',
        'MicrosoftTeams'                     # Consumer Personal Teams
    )

    foreach ($AppPattern in $TargetBloatPackages) {
        # Safety Barrier: Verify target is not on the Protected Whitelist
        $IsProtected =$false
        foreach ($Protected in $Script:ProtectedAppxPatterns) {
            if ($AppPattern -like $Protected) {
                $IsProtected =$true
                break
            }
        }
        if ($IsProtected) {
            Write-EngineLog "SAFETY BLOCK: Package [$AppPattern] matched Protected Whitelist. Skipping." -Level WARN
            continue
        }

        # 1. Remove Installed AppX Package for All Users
        $InstalledPkgs = Get-AppxPackage -AllUsers -Name "*$AppPattern*" -ErrorAction SilentlyContinue
        foreach ($Pkg in $InstalledPkgs) {
            if ($PSCmdlet.ShouldProcess($Pkg.PackageFullName, "Remove-AppxPackage -AllUsers")) {
                try {
                    Remove-AppxPackage -Package $Pkg.PackageFullName -AllUsers -ErrorAction Stop
                    Write-EngineLog "Removed installed AppX: $($Pkg.Name)" -Level SUCCESS
                }
                catch {
                    Write-EngineLog "Failed removing installed AppX $($Pkg.Name): $($_.Exception.Message)" -Level WARN
                }
            } else {
                Write-EngineLog "Would remove installed AppX: $($Pkg.PackageFullName)" -Level DRYRUN
            }
        }

        # 2. De-provision via DISM (Prevents re-installation for new user profiles or feature updates)
        $ProvisionedPkgs = Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -like "*$AppPattern*" }
        foreach ($ProvPkg in $ProvisionedPkgs) {
            if ($PSCmdlet.ShouldProcess($ProvPkg.PackageName, "DISM /Online /Remove-ProvisionedAppxPackage")) {
                try {
                    $DismOut = & dism.exe /Online /Remove-ProvisionedAppxPackage /PackageName:$($ProvPkg.PackageName) /Quiet /NoRestart
                    if ($LASTEXITCODE -eq 0) {
                        Write-EngineLog "De-provisioned image package via DISM: $($ProvPkg.DisplayName)" -Level SUCCESS
                    } else {
                        Write-EngineLog "DISM returned exit code $LASTEXITCODE for $($ProvPkg.DisplayName)" -Level WARN
                    }
                }
                catch {
                    Write-EngineLog "DISM exception on $($ProvPkg.DisplayName): $($_.Exception.Message)" -Level WARN
                }
            } else {
                Write-EngineLog "Would de-provision via DISM: $($ProvPkg.PackageName)" -Level DRYRUN
            }
        }
    }

    # 3. Clean up Web Experience Pack (Widgets Backend) via Winget if present
    $WingetCmd = Get-Command -Name "winget.exe" -ErrorAction SilentlyContinue
    if ($null -ne $WingetCmd) {
        if ($PSCmdlet.ShouldProcess("MicrosoftWindows.Client.WebExperience_cw5n1h2txyewy", "winget uninstall --silent")) {
            Write-EngineLog "Checking Windows Web Experience Pack via winget..." -Level INFO
            $WingetProc = Start-Process -FilePath "winget.exe" -ArgumentList "uninstall --id MicrosoftWindows.Client.WebExperience_cw5n1h2txyewy --silent --accept-source-agreements" -NoNewWindow -Wait -PassThru
            if ($WingetProc.ExitCode -eq 0) {
                Write-EngineLog "Uninstalled Windows Web Experience Pack via winget." -Level SUCCESS
            } else {
                Write-EngineLog "Web Experience Pack already absent or managed by policy (Code: $($WingetProc.ExitCode))." -Level INFO
            }
        } else {
            Write-EngineLog "Would execute: winget uninstall --id MicrosoftWindows.Client.WebExperience_cw5n1h2txyewy --silent" -Level DRYRUN
        }
    }
}

# ==============================================================================
# STAGE 4: BACKGROUND SERVICE & STARTUP OPTIMIZATION
# ==============================================================================

function Invoke-Stage4ServiceOptimization {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-Host "`n================ [STAGE 4: SERVICE & GAME DVR OPTIMIZATION] ================" -ForegroundColor White

    # 1. Disable Windows Game Bar Background DVR Recording while PRESERVING DirectX Low-Latency Hooks & GameMode
    # Note: Setting AllowGameDVR=0 & AppCaptureEnabled=0 stops background encoder buffers without breaking DirectX 12 Flip Model or GameMode.
    Set-IdempotentRegistryValue -Path "HKCU:\System\GameConfigStore" -Name "GameDVR_Enabled" -Value 0 -Type DWord
    Set-IdempotentRegistryValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR" -Name "AppCaptureEnabled" -Value 0 -Type DWord
    Set-IdempotentRegistryValue -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR" -Name "AllowGameDVR" -Value 0 -Type DWord

    # Explicitly verify GameMode (DirectX scheduler prioritization) stays enabled
    Set-IdempotentRegistryValue -Path "HKCU:\Software\Microsoft\GameBar" -Name "AllowAutoGameMode" -Value 1 -Type DWord
    Set-IdempotentRegistryValue -Path "HKCU:\Software\Microsoft\GameBar" -Name "AutoGameModeEnabled" -Value 1 -Type DWord

    # 2. Reconfigure Non-Essential Background Services to Demand-Start (Manual)
    $ManualServices = @(
        'MapsBroker',        # Downloaded Maps Manager
        'lfsvc',             # Geolocation Service
        'RetailDemo',        # Retail Demo Service
        'WpcMonSvc',         # Parental Controls
        'PhoneSvc',          # Phone Service
        'WalletService',     # Microsoft Wallet
        'wisvc',             # Windows Insider Service
        'Fax',               # Windows Fax and Scan
        'WMPNetworkSvc',     # Windows Media Player Network Sharing
        'icssvc',            # Windows Mobile Hotspot Service
        'WerSvc',            # Windows Error Reporting Service
        'PcaSvc',            # Program Compatibility Assistant
        'BcastDVRUserService', # GameDVR Broadcast Service
        'XboxGipSvc',        # Xbox Accessory Management Service
        'XblAuthManager',    # Xbox Live Auth Manager
        'XblGameSave',       # Xbox Live Game Save
        'XboxNetApiSvc'      # Xbox Live Networking Service
    )

    foreach ($SvcName in $ManualServices) {
        Set-IdempotentServiceState -ServiceName $SvcName -StartupType Manual -StopService
    }

    # Disable Remote Registry for security hygiene
    Set-IdempotentServiceState -ServiceName 'RemoteRegistry' -StartupType Disabled -StopService
}

# ==============================================================================
# STAGE 5 (POST-EXECUTION PART): VERIFICATION & AUDIT REPORT
# ==============================================================================

function Invoke-Stage5VerificationReport {
    [CmdletBinding()]
    param()

    Write-Host "`n================ [STAGE 5: SYSTEM VERIFICATION & AUDIT REPORT] ================" -ForegroundColor White

    # Force garbage collection to get an accurate post-script memory measurement
    [System.GC]::Collect()
    [System.GC]::WaitForPendingFinalizers()

    $FinalFreeMemMB = [math]::Round(((Get-CimInstance -ClassName Win32_OperatingSystem).FreePhysicalMemory / 1024), 2)
    $FreedMemDelta  = [math]::Round(($FinalFreeMemMB -$Script:InitialFreeMemMB), 2)

    # 1. Verify Core Security & Update Services Integrity
    $CriticalProtectedServices = @('wuauserv', 'WinDefend', 'mpssvc', 'SecurityHealthService')
    $ProtectedReport = foreach ($CoreSvc in $CriticalProtectedServices) {
        $Obj = Get-Service -Name $CoreSvc -ErrorAction SilentlyContinue
        [PSCustomObject]@{
            Component   = $CoreSvc
            Status      = if ($Obj) {$Obj.Status } else { 'Missing' }
            StartupType = if ($Obj) {$Obj.StartType } else { 'N/A' }
            Integrity   = if ($Obj -and $Obj.StartType -ne 'Disabled') { 'HEALTHY (Preserved)' } else { 'WARNING' }
        }
    }

    # 2. Verify Telemetry & Target Services State
    $AuditedServices = @('DiagTrack', 'dmwappushservice', 'MapsBroker', 'WerSvc', 'RemoteRegistry', 'XblAuthManager')
    $ServiceAudit = foreach ($AuditedSvc in $AuditedServices) {
        $Obj = Get-Service -Name $AuditedSvc -ErrorAction SilentlyContinue
        [PSCustomObject]@{
            ServiceName = $AuditedSvc
            Status      = if ($Obj) {$Obj.Status } else { 'Not Installed' }
            StartType   = if ($Obj) {$Obj.StartType } else { 'N/A' }
        }
    }

    # 3. Verify Telemetry Tasks State
    $AuditedTasks = @( 'Microsoft Compatibility Appraiser', 'ProgramDataUpdater', 'Consolidator', 'UsbCeip', 'QueueReporting' )
    $TaskAudit = foreach ($TName in $AuditedTasks) {
        $TObj = Get-ScheduledTask -TaskName $TName -ErrorAction SilentlyContinue | Select-Object -First 1
        [PSCustomObject]@{
            TaskName = $TName
            State    = if ($TObj) {$TObj.State } else { 'Not Present' }
        }
    }

    # Output Formatted Summary Tables
    Write-Host "`n--- [1. CRITICAL OS INTEGRITY CHECK (PROTECTED SERVICES)] ---" -ForegroundColor Green
    $ProtectedReport | Format-Table -AutoSize | Out-String | Write-Host

    Write-Host "--- [2. OPTIMIZED TELEMETRY & BACKGROUND SERVICES] ---" -ForegroundColor Cyan
    $ServiceAudit | Format-Table -AutoSize | Out-String | Write-Host

    Write-Host "--- [3. SCHEDULED TASK SUPPRESSION STATUS] ---" -ForegroundColor Cyan
    $TaskAudit | Format-Table -AutoSize | Out-String | Write-Host

    Write-Host "--- [4. MEMORY & ROLLBACK METRICS] ---" -ForegroundColor Yellow
    $SummaryMetrics = [PSCustomObject]@{
        BaselineFreeRAM_MB = $Script:InitialFreeMemMB
        CurrentFreeRAM_MB  = $FinalFreeMemMB
        ImmediateDelta_MB  = $FreedMemDelta
        BackupLocation     = $Script:SessionDir
        VerificationLog    = $Script:LogFile
    }
    $SummaryMetrics | Format-List | Out-String | Write-Host

    Write-EngineLog "Verification Completed. Baseline Free RAM: $($Script:InitialFreeMemMB)MB | Final Free RAM: $($FinalFreeMemMB)MB | Delta: $($FreedMemDelta)MB" -Level SUCCESS
}

# ==============================================================================
# EXECUTION CONTROLLER & INTERACTIVE MENU
# ==============================================================================

function Invoke-FullTransformation {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Initialize-RollbackSnapshot
    Invoke-Stage1TelemetrySuppression
    Invoke-Stage2ShellDecoupling
    Invoke-Stage3UwpBloatRemoval
    Invoke-Stage4ServiceOptimization
    Invoke-Stage5VerificationReport

    Write-Host "`n[COMPLETE] LTSC Transformation finished. A system reboot is recommended to finalize shell and service unloading." -ForegroundColor Green
}

function Show-InteractiveMenu {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Initialize-RollbackSnapshot

    do {
        Write-Host "`n==================================================================" -ForegroundColor Cyan
        Write-Host "   WINDOWS 11 PRO -> ENTERPRISE LTSC TRANSFORMATION ENGINE" -ForegroundColor White
        Write-Host "==================================================================" -ForegroundColor Cyan
        Write-Host "  [1] Run Stage 1: Native Telemetry & Feedback Suppression"
        Write-Host "  [2] Run Stage 2: Shell & UX Decoupling (Clean Desktop)"
        Write-Host "  [3] Run Stage 3: UWP Consumer Bloatware Removal (AppX + DISM)"
        Write-Host "  [4] Run Stage 4: Background Service & GameDVR Optimization"
        Write-Host "  [5] Run Stage 5: Generate Verification & Memory Audit Report"
        Write-Host "  [A] Execute ALL Stages Sequentially (Full LTSC Transform)"
        Write-Host "  [D] Execute Full Dry-Run Simulation (-WhatIf Mode)"
        Write-Host "  [Q] Quit"
        Write-Host "==================================================================" -ForegroundColor Cyan

        $Choice = Read-Host "Select an operation"

        switch ($Choice.ToUpper()) {
            '1' { Invoke-Stage1TelemetrySuppression }
            '2' { Invoke-Stage2ShellDecoupling }
            '3' { Invoke-Stage3UwpBloatRemoval }
            '4' { Invoke-Stage4ServiceOptimization }
            '5' { Invoke-Stage5VerificationReport }
            'A' {
                Invoke-Stage1TelemetrySuppression
                Invoke-Stage2ShellDecoupling
                Invoke-Stage3UwpBloatRemoval
                Invoke-Stage4ServiceOptimization
                Invoke-Stage5VerificationReport
            }
            'D' {
                Write-Host "`n[SIMULATION] Executing full dry-run with -WhatIf..." -ForegroundColor Magenta
                Invoke-Stage1TelemetrySuppression -WhatIf
                Invoke-Stage2ShellDecoupling -WhatIf
                Invoke-Stage3UwpBloatRemoval -WhatIf
                Invoke-Stage4ServiceOptimization -WhatIf
                Invoke-Stage5VerificationReport
            }
            'Q' { Write-Host "Exiting LTSC-Transform Engine." -ForegroundColor Gray }
            default { Write-Host "Invalid selection. Please choose 1-5, A, D, or Q." -ForegroundColor Yellow }
        }
    } while ($Choice.ToUpper() -ne 'Q')
}

# Entry Point Routing
if ($Interactive) {
    Show-InteractiveMenu
} else {
    Invoke-FullTransformation
}