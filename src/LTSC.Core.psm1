Set-StrictMode -Version Latest

# ==============================================================================
# MODULE STATE
# ==============================================================================
$Script:SessionInitialized = $false
$Script:SessionTimestamp   = $null
$Script:BackupRoot         = $null
$Script:SessionDir         = $null
$Script:LogFile            = $null
$Script:ManifestFile       = $null
$Script:RollbackManifest   = $null
$Script:LogCallback        = $null

$Script:SessionCounters = [ordered]@{
    Applied          = 0
    AlreadyCompliant = 0
    Skipped          = 0
    Warnings         = 0
    Errors           = 0
}

# ==============================================================================
# CONFIGURATION CATALOGS (SINGLE SOURCE OF TRUTH FOR CLI & GUI)
# ==============================================================================

$Script:ProtectedAppxRegexPatterns = @(
    '^Microsoft\.WindowsStore$'
    '^Microsoft\.StorePurchaseApp$'
    '^Microsoft\.WindowsTerminal$'
    '^Microsoft\.WindowsCalculator$'
    '^Microsoft\.WindowsNotepad$'
    '^Microsoft\.Paint$'
    '^Microsoft\.Windows\.Photos$'
    '^Microsoft\.DesktopAppInstaller$'
    '^Microsoft\.ScreenSketch$'
    '^Microsoft\.SecHealthUI$'
    '^Microsoft\.ShellExperienceHost$'
    '^Microsoft\.StartMenuExperienceHost$'
    '^Microsoft\.AAD\.BrokerPlugin$'
    '^Microsoft\.AccountsControl$'
    '^Microsoft\.VCLibs(\.|$)'
    '^Microsoft\.UI\.Xaml(\.|$)'
    '^Microsoft\.NET\.Native(\.|$)'
    '^Microsoft\.WindowsAppRuntime(\.|$)'
    '^Microsoft\.HEIFImageExtension$'
    '^Microsoft\.WebpImageExtension$'
    '^Microsoft\.VP9VideoExtensions$'
    '^Microsoft\.AV1VideoExtension$'
)

$Script:TelemetryTasks = @(
    @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'Microsoft Compatibility Appraiser'; Description = 'Application compatibility telemetry evaluator' }
    @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'ProgramDataUpdater'; Description = 'Program compatibility data updater' }
    @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'StartupAppTask'; Description = 'Startup application telemetry scan' }
    @{ Path = '\Microsoft\Windows\Application Experience\'; Name = 'PcaPatchDbTask'; Description = 'Program Compatibility Assistant database task' }
    @{ Path = '\Microsoft\Windows\Autochk\'; Name = 'Proxy'; Description = 'Autochk SQM telemetry proxy' }
    @{ Path = '\Microsoft\Windows\Customer Experience Improvement Program\'; Name = 'Consolidator'; Description = 'CEIP data consolidator' }
    @{ Path = '\Microsoft\Windows\Customer Experience Improvement Program\'; Name = 'UsbCeip'; Description = 'USB Customer Experience Improvement Program' }
    @{ Path = '\Microsoft\Windows\DiskDiagnostic\'; Name = 'Microsoft-Windows-DiskDiagnosticDataCollector'; Description = 'Disk diagnostic telemetry collector' }
    @{ Path = '\Microsoft\Windows\Feedback\Siuf\'; Name = 'DmClient'; Description = 'System-initiated feedback client' }
    @{ Path = '\Microsoft\Windows\Feedback\Siuf\'; Name = 'DmClientOnScenarioDownload'; Description = 'Feedback scenario download trigger' }
    @{ Path = '\Microsoft\Windows\Windows Error Reporting\'; Name = 'QueueReporting'; Description = 'Queued Windows Error Reporting upload' }
)

$Script:ConsumerAppxPackages = @(
    'Microsoft.BingNews'
    'Microsoft.BingWeather'
    'Microsoft.MicrosoftSolitaireCollection'
    'Clipchamp.Clipchamp'
    'Microsoft.WindowsFeedbackHub'
    'Microsoft.Getstarted'
    'Microsoft.549981C3F5F10'
    'Microsoft.GetHelp'
    'Microsoft.Todos'
    'Microsoft.WindowsAlarms'
    'Microsoft.WindowsMaps'
    'Microsoft.People'
    'Microsoft.PowerAutomateDesktop'
    'Microsoft.OutlookForWindows'
    'Microsoft.MicrosoftOfficeHub'
    'Microsoft.ZuneMusic'
    'Microsoft.ZuneVideo'
    'Microsoft.YourPhone'
    'MicrosoftCorporationII.QuickAssist'
    'MicrosoftTeams'
    'Microsoft.Copilot'
)

$Script:XboxAppxPackages = @(
    'Microsoft.Xbox.TCUI'
    'Microsoft.XboxGameOverlay'
    'Microsoft.XboxGamingOverlay'
    'Microsoft.XboxIdentityProvider'
    'Microsoft.XboxSpeechToTextOverlay'
    'Microsoft.GamingApp'
)

$Script:ManualServices = @(
    'MapsBroker'
    'lfsvc'
    'RetailDemo'
    'WpcMonSvc'
    'PhoneSvc'
    'WalletService'
    'wisvc'
    'Fax'
    'WMPNetworkSvc'
    'icssvc'
    'WerSvc'
    'PcaSvc'
)

$Script:XboxServices = @(
    'XboxGipSvc'
    'XblAuthManager'
    'XblGameSave'
    'XboxNetApiSvc'
)

$Script:PerUserServices = @(
    'BcastDVRUserService'
)

$Script:BackupRegistryKeys = [ordered]@{
    'HKLM_DataCollection'         = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection'
    'HKCU_SiufRules'              = 'HKCU\Software\Microsoft\Siuf\Rules'
    'HKLM_WindowsSearch'          = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search'
    'HKCU_Search'                 = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Search'
    'HKCU_ExplorerPolicy'         = 'HKCU\Software\Policies\Microsoft\Windows\Explorer'
    'HKCU_ExplorerAdvanced'       = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    'HKLM_Dsh_Widgets'            = 'HKLM\SOFTWARE\Policies\Microsoft\Dsh'
    'HKLM_WindowsCopilot'         = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'
    'HKCU_WindowsCopilot'         = 'HKCU\Software\Policies\Microsoft\Windows\WindowsCopilot'
    'HKLM_WindowsAI'              = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'
    'HKCU_WindowsAI'              = 'HKCU\Software\Policies\Microsoft\Windows\WindowsAI'
    'HKCU_ContentDeliveryManager' = 'HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    'HKLM_CloudContent'           = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent'
    'HKCU_GameConfigStore'        = 'HKCU\System\GameConfigStore'
    'HKCU_GameDVR'                = 'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR'
    'HKLM_GameDVRPolicy'          = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR'
    'HKCU_GameBar'                = 'HKCU\Software\Microsoft\GameBar'
}

$Script:DefenderProfiles = @{
    Balanced = [ordered]@{
        EnableLowCpuPriority       = $true
        ScanAvgCPULoadFactor       = 15
        ScanOnlyIfIdleEnabled      = $true
        QuickScanIncludeExclusions = 'Disabled'
    }
    Minimal = [ordered]@{
        DisableArchiveScanning        = $true
        EnableLowCpuPriority          = $true
        ScanAvgCPULoadFactor          = 10
        DisableRemovableDriveScanning = $true
        DisableEmailScanning          = $true
        DisableQuicParsing            = $true
        ScanOnlyIfIdleEnabled         = $true
        QuickScanIncludeExclusions    = 'Disabled'
    }
}

$Script:DefenderDefaultSettings = [ordered]@{
    DisableArchiveScanning        = $false
    EnableLowCpuPriority          = $false
    ScanAvgCPULoadFactor          = 50
    DisableRemovableDriveScanning = $false
    DisableEmailScanning          = $false
    DisableQuicParsing            = $false
    ScanOnlyIfIdleEnabled         = $true
    QuickScanIncludeExclusions    = 'Disabled'
}

# ==============================================================================
# PUBLIC CONFIGURATION & CONTEXT FUNCTIONS
# ==============================================================================

function Get-LtscConfiguration {
    <#
    .SYNOPSIS
        Returns structured catalogs of protected packages, tasks, AppX targets, services, and Defender profiles.
    #>
    [CmdletBinding()]
    param()

    [PSCustomObject]@{
        ProtectedAppxRegexPatterns = @($Script:ProtectedAppxRegexPatterns)
        TelemetryTasks             = @($Script:TelemetryTasks)
        ConsumerAppxPackages       = @($Script:ConsumerAppxPackages)
        XboxAppxPackages           = @($Script:XboxAppxPackages)
        ManualServices             = @($Script:ManualServices)
        XboxServices               = @($Script:XboxServices)
        PerUserServices            = @($Script:PerUserServices)
        BackupRegistryKeys         = $Script:BackupRegistryKeys
        DefenderProfiles           = $Script:DefenderProfiles
        DefenderDefaultSettings    = $Script:DefenderDefaultSettings
    }
}

function Get-WindowsEditionContext {
    <#
    .SYNOPSIS
        Detects OS edition, Windows 11 build/version, PowerShell runtime, and elevation/user-profile context.
    #>
    [CmdletBinding()]
    param()

    $cvPath = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $cv = Get-ItemProperty -Path $cvPath -ErrorAction SilentlyContinue

    $productName    = if ($null -ne $cv -and $cv.PSObject.Properties['ProductName']) { [string]$cv.ProductName } else { 'Unknown' }
    $displayVersion = if ($null -ne $cv -and $cv.PSObject.Properties['DisplayVersion']) { [string]$cv.DisplayVersion } else { 'Unknown' }
    $editionId      = if ($null -ne $cv -and $cv.PSObject.Properties['EditionID']) { [string]$cv.EditionID } else { 'Unknown' }
    $buildNumber    = 0
    if ($null -ne $cv -and $cv.PSObject.Properties['CurrentBuildNumber']) {
        [void][int]::TryParse([string]$cv.CurrentBuildNumber, [ref]$buildNumber)
    }

    $identity  = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]$identity
    $isAdmin   = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

    $interactiveUser = $null
    try {
        $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction SilentlyContinue
        if ($null -ne $cs -and $cs.PSObject.Properties['UserName']) {
            $interactiveUser = [string]$cs.UserName
        }
    }
    catch {
        $interactiveUser = $null
    }

    $isSeparateAdmin = $false
    if (-not [string]::IsNullOrWhiteSpace($interactiveUser) -and -not [string]::IsNullOrWhiteSpace($identity.Name)) {
        $isSeparateAdmin = ($interactiveUser -ne $identity.Name)
    }

    [PSCustomObject]@{
        ProductName            = $productName
        DisplayVersion         = $displayVersion
        BuildNumber            = $buildNumber
        EditionId              = $editionId
        IsWindows11            = ($buildNumber -ge 22000)
        Is24H2OrLater          = ($buildNumber -ge 26100)
        IsProOrHome            = ($editionId -match '^(Professional|Core|Home)')
        IsEnterpriseOrLtsc     = ($editionId -match '(Enterprise|Education|LTSC|IoTEnterprise)')
        PowerShellVersion      = $PSVersionTable.PSVersion.ToString()
        PowerShellEdition      = $PSVersionTable.PSEdition
        IsAdmin                = $isAdmin
        CurrentUser            = $identity.Name
        InteractiveUser        = $interactiveUser
        IsSeparateAdminProfile = $isSeparateAdmin
    }
}

# ==============================================================================
# LOGGING & SESSION STATE
# ==============================================================================

function Set-EngineLogCallback {
    <#
    .SYNOPSIS
        Registers or clears an optional scriptblock callback for GUI or structured log sinks.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Modifies in-memory logging callback only.')]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $false)]
        [AllowNull()]
        [scriptblock]$Callback
    )

    $Script:LogCallback = $Callback
}

function Reset-EngineSessionState {
    <#
    .SYNOPSIS
        Resets module session state and counters (used between runs or in automated tests).
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Resets in-memory session variables only.')]
    [CmdletBinding()]
    param()

    $Script:SessionInitialized = $false
    $Script:SessionTimestamp   = $null
    $Script:BackupRoot         = $null
    $Script:SessionDir         = $null
    $Script:LogFile            = $null
    $Script:ManifestFile       = $null
    $Script:RollbackManifest   = $null

    $Script:SessionCounters = [ordered]@{
        Applied          = 0
        AlreadyCompliant = 0
        Skipped          = 0
        Warnings         = 0
        Errors           = 0
    }
}

function Get-EngineSessionSummary {
    <#
    .SYNOPSIS
        Returns current session paths, initialization state, and operation counters.
    #>
    [CmdletBinding()]
    param()

    [PSCustomObject]@{
        SessionInitialized = $Script:SessionInitialized
        SessionTimestamp   = $Script:SessionTimestamp
        BackupRoot         = $Script:BackupRoot
        SessionDir         = $Script:SessionDir
        LogFile            = $Script:LogFile
        ManifestFile       = $Script:ManifestFile
        Counters           = [PSCustomObject]$Script:SessionCounters
    }
}

function Write-EngineLog {
    <#
    .SYNOPSIS
        Writes a structured log entry to console, optional callback, and session log file.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Colored interactive console output.')]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,

        [Parameter(Mandatory = $false)]
        [ValidateSet('INFO', 'WARN', 'ERROR', 'SUCCESS', 'DRYRUN')]
        [string]$Level = 'INFO',

        [Parameter(Mandatory = $false)]
        [switch]$Quiet
    )

    $time = Get-Date -Format 'HH:mm:ss'
    $formatted = "[$time] [$Level] $Message"

    switch ($Level) {
        'WARN'  { $Script:SessionCounters.Warnings++ }
        'ERROR' { $Script:SessionCounters.Errors++ }
    }

    if (-not $Quiet) {
        $color = switch ($Level) {
            'INFO'    { 'Cyan' }
            'WARN'    { 'Yellow' }
            'ERROR'   { 'Red' }
            'SUCCESS' { 'Green' }
            'DRYRUN'  { 'Magenta' }
        }
        Write-Host -Object $formatted -ForegroundColor $color
    }

    if ($null -ne $Script:LogCallback) {
        try {
            & $Script:LogCallback $Level $Message $formatted
        }
        catch {
            Write-Verbose "Log callback error: $($_.Exception.Message)"
        }
    }

    if ($Script:SessionInitialized -and -not [string]::IsNullOrWhiteSpace($Script:SessionDir) -and (Test-Path -Path $Script:SessionDir)) {
        Add-Content -Path $Script:LogFile -Value $formatted -Encoding UTF8
    }
}

# ==============================================================================
# PRIVATE REGISTRY & ROLLBACK HELPERS
# ==============================================================================

function Resolve-RegistryPathInfo {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    $normalized = $Path.Trim()
    if ($normalized -match '^HKLM:\\(.+)$') {
        return [PSCustomObject]@{
            ProviderPath = "HKLM:\$($Matches[1])"
            RegExePath   = "HKLM\$($Matches[1])"
            Hive         = [Microsoft.Win32.RegistryHive]::LocalMachine
            SubKey       = $Matches[1]
        }
    }
    elseif ($normalized -match '^HKCU:\\(.+)$') {
        return [PSCustomObject]@{
            ProviderPath = "HKCU:\$($Matches[1])"
            RegExePath   = "HKCU\$($Matches[1])"
            Hive         = [Microsoft.Win32.RegistryHive]::CurrentUser
            SubKey       = $Matches[1]
        }
    }
    else {
        throw "Unsupported registry path format '$Path'. Expected HKLM:\... or HKCU:\..."
    }
}

function Get-RegistryEntrySnapshot {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [string]$Name
    )

    $info = Resolve-RegistryPathInfo -Path $Path
    $baseKey = [Microsoft.Win32.RegistryKey]::OpenBaseKey($info.Hive, [Microsoft.Win32.RegistryView]::Default)
    try {
        $subKey = $baseKey.OpenSubKey($info.SubKey, $false)
        if ($null -eq $subKey) {
            return [PSCustomObject]@{
                Info               = $info
                KeyExistedBefore   = $false
                ValueExistedBefore = $false
                PreviousValue      = $null
                PreviousType       = $null
            }
        }

        try {
            $valueNames = $subKey.GetValueNames()
            $exists = $false
            foreach ($vn in $valueNames) {
                if ($vn -eq $Name) {
                    $exists = $true
                    break
                }
            }

            if (-not $exists) {
                return [PSCustomObject]@{
                    Info               = $info
                    KeyExistedBefore   = $true
                    ValueExistedBefore = $false
                    PreviousValue      = $null
                    PreviousType       = $null
                }
            }

            $rawVal = $subKey.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            $kind   = $subKey.GetValueKind($Name).ToString()

            $serializedVal = $rawVal
            if ($kind -eq 'Binary' -and $null -ne $rawVal) {
                $serializedVal = [Convert]::ToBase64String([byte[]]$rawVal)
            }
            elseif ($kind -eq 'MultiString' -and $null -ne $rawVal) {
                $serializedVal = @($rawVal)
            }

            return [PSCustomObject]@{
                Info               = $info
                KeyExistedBefore   = $true
                ValueExistedBefore = $true
                PreviousValue      = $serializedVal
                PreviousType       = $kind
            }
        }
        finally {
            $subKey.Dispose()
        }
    }
    finally {
        $baseKey.Dispose()
    }
}

function Test-RegistryValueCompliant {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        $Snapshot,

        [Parameter(Mandatory = $true)]
        $TargetValue,

        [Parameter(Mandatory = $true)]
        [string]$TargetType
    )

    if (-not $Snapshot.ValueExistedBefore) {
        return $false
    }

    if ($Snapshot.PreviousType -ne $TargetType) {
        return $false
    }

    switch ($TargetType) {
        'DWord' { return ([int64]$Snapshot.PreviousValue -eq [int64]$TargetValue) }
        'QWord' { return ([int64]$Snapshot.PreviousValue -eq [int64]$TargetValue) }
        'Binary' {
            $targetB64 = [Convert]::ToBase64String([byte[]]$TargetValue)
            return ([string]$Snapshot.PreviousValue -eq $targetB64)
        }
        'MultiString' {
            $a = @($Snapshot.PreviousValue)
            $b = @($TargetValue)
            if ($a.Count -ne $b.Count) { return $false }
            for ($i = 0; $i -lt $a.Count; $i++) {
                if ([string]$a[$i] -cne [string]$b[$i]) { return $false }
            }
            return $true
        }
        default {
            return ([string]$Snapshot.PreviousValue -ceq [string]$TargetValue)
        }
    }
}

function ConvertTo-RegistryNativeValue {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $false)]
        $Value,

        [Parameter(Mandatory = $true)]
        [string]$Type
    )

    switch ($Type) {
        'DWord'       { return [int32]$Value }
        'QWord'       { return [int64]$Value }
        'Binary'      {
            if ($Value -is [string]) {
                return [Convert]::FromBase64String($Value)
            }
            return [byte[]]$Value
        }
        'MultiString' { return [string[]]@($Value) }
        default       { return [string]$Value }
    }
}

function Get-MissingRegistryKeyChain {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$ProviderPath
    )

    $missing = [System.Collections.Generic.List[string]]::new()
    $current = $ProviderPath
    while (-not [string]::IsNullOrWhiteSpace($current) -and ($current -match '^HK(LM|CU):\\.+$')) {
        if (Test-Path -Path $current) {
            break
        }
        $missing.Add($current)
        $parent = Split-Path -Path $current -Parent
        if ($parent -eq $current -or $parent -match '^HK(LM|CU):\\?$') {
            break
        }
        $current = $parent
    }

    $missing.Reverse()
    return @($missing)
}

function Add-ManifestRegistryChange {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$ProviderPath,

        [Parameter(Mandatory = $true)]
        [string]$Name,

        [Parameter(Mandatory = $true)]
        [bool]$KeyExistedBefore,

        [Parameter(Mandatory = $true)]
        [bool]$ValueExistedBefore,

        [Parameter(Mandatory = $false)]
        $PreviousValue,

        [Parameter(Mandatory = $false)]
        [string]$PreviousType,

        [Parameter(Mandatory = $true)]
        $NewValue,

        [Parameter(Mandatory = $true)]
        [string]$NewType,

        [Parameter(Mandatory = $false)]
        [string[]]$CreatedKeys = @()
    )

    if (-not $Script:SessionInitialized -or $null -eq $Script:RollbackManifest) {
        return
    }

    foreach ($existing in $Script:RollbackManifest.RegistryChanges) {
        if ($existing.Path -eq $ProviderPath -and $existing.Name -eq $Name) {
            return
        }
    }

    foreach ($ck in $CreatedKeys) {
        if ($Script:RollbackManifest.CreatedRegistryKeys -notcontains $ck) {
            $Script:RollbackManifest.CreatedRegistryKeys.Add($ck)
        }
    }

    $serializedNew = $NewValue
    if ($NewType -eq 'Binary' -and $null -ne $NewValue) {
        $serializedNew = [Convert]::ToBase64String([byte[]]$NewValue)
    }

    $entry = [ordered]@{
        Path               = $ProviderPath
        Name               = $Name
        KeyExistedBefore   = $KeyExistedBefore
        ValueExistedBefore = $ValueExistedBefore
        PreviousValue      = $PreviousValue
        PreviousType       = $PreviousType
        NewValue           = $serializedNew
        NewType            = $NewType
    }
    $Script:RollbackManifest.RegistryChanges.Add([PSCustomObject]$entry)
    Save-RollbackManifest -Confirm:$false
}

function Add-ManifestServiceChange {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$ServiceName,

        [Parameter(Mandatory = $true)]
        [string]$PreviousStartType,

        [Parameter(Mandatory = $true)]
        [bool]$PreviousDelayedAutoStart,

        [Parameter(Mandatory = $true)]
        [string]$PreviousStatus,

        [Parameter(Mandatory = $true)]
        [string]$NewStartType
    )

    if (-not $Script:SessionInitialized -or $null -eq $Script:RollbackManifest) {
        return
    }

    foreach ($existing in $Script:RollbackManifest.ServiceChanges) {
        if ($existing.ServiceName -eq $ServiceName) {
            return
        }
    }

    $entry = [ordered]@{
        ServiceName              = $ServiceName
        PreviousStartType        = $PreviousStartType
        PreviousDelayedAutoStart = $PreviousDelayedAutoStart
        PreviousStatus           = $PreviousStatus
        NewStartType             = $NewStartType
    }
    $Script:RollbackManifest.ServiceChanges.Add([PSCustomObject]$entry)
    Save-RollbackManifest -Confirm:$false
}

function Add-ManifestTaskChange {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$TaskPath,

        [Parameter(Mandatory = $true)]
        [string]$TaskName,

        [Parameter(Mandatory = $true)]
        [string]$PreviousState
    )

    if (-not $Script:SessionInitialized -or $null -eq $Script:RollbackManifest) {
        return
    }

    foreach ($existing in $Script:RollbackManifest.ScheduledTaskChanges) {
        if ($existing.TaskPath -eq $TaskPath -and $existing.TaskName -eq $TaskName) {
            return
        }
    }

    $entry = [ordered]@{
        TaskPath      = $TaskPath
        TaskName      = $TaskName
        PreviousState = $PreviousState
    }
    $Script:RollbackManifest.ScheduledTaskChanges.Add([PSCustomObject]$entry)
    Save-RollbackManifest -Confirm:$false
}

function Add-ManifestPackageRemoval {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name,

        [Parameter(Mandatory = $true)]
        [string]$FullName,

        [Parameter(Mandatory = $true)]
        [string]$Method
    )

    if (-not $Script:SessionInitialized -or $null -eq $Script:RollbackManifest) {
        return
    }

    $entry = [ordered]@{
        Name     = $Name
        FullName = $FullName
        Method   = $Method
    }
    $Script:RollbackManifest.RemovedPackages.Add([PSCustomObject]$entry)
    Save-RollbackManifest -Confirm:$false
}

function Add-ManifestDefenderChange {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$ParameterName,

        [Parameter(Mandatory = $false)]
        $PreviousValue,

        [Parameter(Mandatory = $true)]
        $NewValue
    )

    if (-not $Script:SessionInitialized -or $null -eq $Script:RollbackManifest) {
        return
    }

    foreach ($existing in $Script:RollbackManifest.DefenderChanges) {
        if ($existing.ParameterName -eq $ParameterName) {
            return
        }
    }

    $entry = [ordered]@{
        ParameterName = $ParameterName
        PreviousValue = $PreviousValue
        NewValue      = $NewValue
    }
    $Script:RollbackManifest.DefenderChanges.Add([PSCustomObject]$entry)
    Save-RollbackManifest -Confirm:$false
}

function Build-RollbackScriptText {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$ModuleManifestPath
    )

    $escapedModulePath = $ModuleManifestPath.Replace("'", "''")

    return @"
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Automated rollback script for this LTSC-Transform backup session.
.DESCRIPTION
    Replays rollback-manifest.json to delete newly created registry keys/values,
    restore modified registry values, restore exact original service startup modes
    and running states, re-enable disabled scheduled tasks, and restore Defender settings.
#>
[CmdletBinding(SupportsShouldProcess = `$true)]
param()

Set-StrictMode -Version Latest
`$ErrorActionPreference = 'Stop'

`$sessionDir   = `$PSScriptRoot
`$manifestPath = Join-Path -Path `$sessionDir -ChildPath 'rollback-manifest.json'
`$modulePath   = '$escapedModulePath'

if (-not (Test-Path -Path `$manifestPath)) {
    throw "Rollback manifest not found: `$manifestPath"
}

if (Test-Path -Path `$modulePath) {
    Import-Module -Name `$modulePath -Force
    Invoke-SessionRollback -SessionDir `$sessionDir -Confirm:`$false
    return
}

Write-Host "Core module not found at `$modulePath. Running standalone manifest replay..." -ForegroundColor Yellow
`$manifest = Get-Content -Path `$manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json

foreach (`$reg in @(`$manifest.RegistryChanges)) {
    if (`$reg.ValueExistedBefore) {
        if (-not (Test-Path -Path `$reg.Path)) {
            New-Item -Path `$reg.Path -Force | Out-Null
        }
        `$val = switch (`$reg.PreviousType) {
            'Binary'      { [Convert]::FromBase64String([string]`$reg.PreviousValue) }
            'QWord'       { [int64]`$reg.PreviousValue }
            'DWord'       { [int32]`$reg.PreviousValue }
            'MultiString' { [string[]]@(`$reg.PreviousValue) }
            default       { [string]`$reg.PreviousValue }
        }
        Set-ItemProperty -Path `$reg.Path -Name `$reg.Name -Value `$val -Type `$reg.PreviousType -Force
        Write-Host "[RESTORED] `$(`$reg.Path)\`$(`$reg.Name)" -ForegroundColor Green
    }
    elseif (Test-Path -Path `$reg.Path) {
        Remove-ItemProperty -Path `$reg.Path -Name `$reg.Name -ErrorAction SilentlyContinue
        Write-Host "[REMOVED VALUE] `$(`$reg.Path)\`$(`$reg.Name)" -ForegroundColor Cyan
    }
}

`$keysToPrune = @(`$manifest.CreatedRegistryKeys) | Sort-Object -Property Length -Descending
foreach (`$keyPath in `$keysToPrune) {
    if (Test-Path -Path `$keyPath) {
        `$item = Get-Item -Path `$keyPath -ErrorAction SilentlyContinue
        if (`$null -ne `$item -and `$item.ValueCount -eq 0 -and `$item.SubKeyCount -eq 0) {
            Remove-Item -Path `$keyPath -Force -ErrorAction SilentlyContinue
            Write-Host "[REMOVED EMPTY KEY] `$keyPath" -ForegroundColor Cyan
        }
    }
}

foreach (`$svc in @(`$manifest.ServiceChanges)) {
    try {
        Set-Service -Name `$svc.ServiceName -StartupType `$svc.PreviousStartType -ErrorAction Stop
        if (`$svc.PreviousStatus -eq 'Running') {
            Start-Service -Name `$svc.ServiceName -ErrorAction SilentlyContinue
        }
        Write-Host "[RESTORED SERVICE] `$(`$svc.ServiceName) -> `$(`$svc.PreviousStartType)" -ForegroundColor Green
    }
    catch {
        Write-Warning "Failed restoring service `$(`$svc.ServiceName): `$(`$_.Exception.Message)"
    }
}

foreach (`$task in @(`$manifest.ScheduledTaskChanges)) {
    try {
        Enable-ScheduledTask -TaskPath `$task.TaskPath -TaskName `$task.TaskName -ErrorAction Stop | Out-Null
        Write-Host "[ENABLED TASK] `$(`$task.TaskPath)`$(`$task.TaskName)" -ForegroundColor Green
    }
    catch {
        Write-Warning "Failed enabling task `$(`$task.TaskName): `$(`$_.Exception.Message)"
    }
}

foreach (`$def in @(`$manifest.DefenderChanges)) {
    try {
        `$params = @{ `$def.ParameterName = `$def.PreviousValue }
        Set-MpPreference @params -ErrorAction Stop
        Write-Host "[RESTORED DEFENDER] `$(`$def.ParameterName) -> `$(`$def.PreviousValue)" -ForegroundColor Green
    }
    catch {
        Write-Warning "Failed restoring Defender setting `$(`$def.ParameterName): `$(`$_.Exception.Message)"
    }
}

if (@(`$manifest.RemovedPackages).Count -gt 0) {
    Write-Host "`nNote: Removed AppX/DISM packages cannot be restored from local backups:" -ForegroundColor Yellow
    foreach (`$pkg in @(`$manifest.RemovedPackages)) {
        Write-Host "  - `$(`$pkg.Name) (`$(`$pkg.Method))" -ForegroundColor Yellow
    }
    Write-Host "Reinstall needed apps from Microsoft Store or 'winget install'." -ForegroundColor Yellow
}

Write-Host "`nRollback completed. A system reboot is recommended." -ForegroundColor Green
"@
}

# ==============================================================================
# PUBLIC ROLLBACK ENGINE
# ==============================================================================

function Initialize-RollbackSession {
    <#
    .SYNOPSIS
        Initializes the backup session directory, exports raw .reg baselines, and creates rollback-manifest.json.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $false)]
        [string]$BackupPath = "$env:SystemDrive\LTSC-Transform-Backups",

        [Parameter(Mandatory = $false)]
        [switch]$Force
    )

    if ($Script:SessionInitialized -and -not $Force) {
        return $Script:SessionDir
    }

    $ts = Get-Date -Format 'yyyyMMdd-HHmmss'
    $candidateDir = Join-Path -Path $BackupPath -ChildPath "Session-$ts"

    if (-not $PSCmdlet.ShouldProcess($candidateDir, 'Create backup directory and initialize rollback manifest')) {
        Write-EngineLog -Message "Dry-run active: skipping backup directory creation ($candidateDir)" -Level DRYRUN
        return $null
    }

    if (-not (Test-Path -Path $candidateDir)) {
        New-Item -Path $candidateDir -ItemType Directory -Force | Out-Null
    }

    $Script:SessionTimestamp   = $ts
    $Script:BackupRoot         = $BackupPath
    $Script:SessionDir         = $candidateDir
    $Script:LogFile            = Join-Path -Path $candidateDir -ChildPath "LTSC-Verification-$ts.log"
    $Script:ManifestFile       = Join-Path -Path $candidateDir -ChildPath 'rollback-manifest.json'
    $Script:SessionInitialized = $true

    $osCtx = Get-WindowsEditionContext

    $Script:RollbackManifest = [ordered]@{
        SchemaVersion        = '2.0'
        SessionId            = "Session-$ts"
        CreatedAt            = (Get-Date).ToString('o')
        OSContext            = $osCtx
        CreatedRegistryKeys  = [System.Collections.Generic.List[string]]::new()
        RegistryChanges      = [System.Collections.Generic.List[object]]::new()
        ServiceChanges       = [System.Collections.Generic.List[object]]::new()
        ScheduledTaskChanges = [System.Collections.Generic.List[object]]::new()
        RemovedPackages      = [System.Collections.Generic.List[object]]::new()
        DefenderChanges      = [System.Collections.Generic.List[object]]::new()
    }

    Write-EngineLog -Message "Initialized backup session: $candidateDir" -Level INFO

    foreach ($entry in $Script:BackupRegistryKeys.GetEnumerator()) {
        $regFile = Join-Path -Path $candidateDir -ChildPath "$($entry.Key).reg"
        $proc = Start-Process -FilePath 'reg.exe' -ArgumentList "export `"$($entry.Value)`" `"$regFile`" /y" -NoNewWindow -Wait -PassThru
        if ($proc.ExitCode -eq 0) {
            Write-EngineLog -Message "Exported baseline hive [$($entry.Value)] -> $($entry.Key).reg" -Level INFO
        }
    }

    Save-RollbackManifest -Confirm:$false

    $moduleManifestPath = Join-Path -Path $PSScriptRoot -ChildPath 'LTSC.Core.psd1'
    $rollbackScriptPath = Join-Path -Path $candidateDir -ChildPath 'Invoke-Rollback.ps1'
    $rollbackText = Build-RollbackScriptText -ModuleManifestPath $moduleManifestPath
    Set-Content -Path $rollbackScriptPath -Value $rollbackText -Encoding UTF8

    Write-EngineLog -Message "Generated rollback manifest and Invoke-Rollback.ps1" -Level SUCCESS
    return $candidateDir
}

function Save-RollbackManifest {
    <#
    .SYNOPSIS
        Persists the active rollback manifest to rollback-manifest.json.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    if (-not $Script:SessionInitialized -or $null -eq $Script:RollbackManifest -or [string]::IsNullOrWhiteSpace($Script:ManifestFile)) {
        return
    }

    if ($PSCmdlet.ShouldProcess($Script:ManifestFile, 'Write rollback-manifest.json')) {
        $json = $Script:RollbackManifest | ConvertTo-Json -Depth 8
        Set-Content -Path $Script:ManifestFile -Value $json -Encoding UTF8
    }
}

function Get-RollbackSessionList {
    <#
    .SYNOPSIS
        Lists available backup sessions containing rollback-manifest.json, newest first.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $false)]
        [string]$BackupPath = "$env:SystemDrive\LTSC-Transform-Backups"
    )

    if (-not (Test-Path -Path $BackupPath)) {
        return @()
    }

    $dirs = Get-ChildItem -Path $BackupPath -Directory -Filter 'Session-*' -ErrorAction SilentlyContinue | Sort-Object -Property Name -Descending
    $results = foreach ($d in $dirs) {
        $manifestPath = Join-Path -Path $d.FullName -ChildPath 'rollback-manifest.json'
        $hasManifest = Test-Path -Path $manifestPath
        $regCount = @(Get-ChildItem -Path $d.FullName -Filter '*.reg' -ErrorAction SilentlyContinue).Count
        [PSCustomObject]@{
            SessionId    = $d.Name
            SessionDir   = $d.FullName
            CreatedAt    = $d.CreationTime
            HasManifest  = $hasManifest
            RegFileCount = $regCount
        }
    }

    return @($results)
}

function Invoke-SessionRollback {
    <#
    .SYNOPSIS
        Restores registry, service, scheduled task, and Defender state from a session's rollback-manifest.json.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)]
        [string]$SessionDir
    )

    $manifestPath = Join-Path -Path $SessionDir -ChildPath 'rollback-manifest.json'
    if (-not (Test-Path -Path $manifestPath)) {
        throw "Rollback manifest not found at: $manifestPath"
    }

    $manifest = Get-Content -Path $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    Write-EngineLog -Message "Starting rollback from manifest: $manifestPath" -Level INFO

    foreach ($reg in @($manifest.RegistryChanges)) {
        if ($reg.ValueExistedBefore) {
            if ($PSCmdlet.ShouldProcess("$($reg.Path)\$($reg.Name)", "Restore value ($($reg.PreviousType))")) {
                if (-not (Test-Path -Path $reg.Path)) {
                    New-Item -Path $reg.Path -Force | Out-Null
                }
                $nativeVal = ConvertTo-RegistryNativeValue -Value $reg.PreviousValue -Type $reg.PreviousType
                Set-ItemProperty -Path $reg.Path -Name $reg.Name -Value $nativeVal -Type $reg.PreviousType -Force
                Write-EngineLog -Message "Restored registry value: $($reg.Path)\$($reg.Name)" -Level SUCCESS
            }
        }
        else {
            if (Test-Path -Path $reg.Path) {
                if ($PSCmdlet.ShouldProcess("$($reg.Path)\$($reg.Name)", 'Remove newly created registry value')) {
                    Remove-ItemProperty -Path $reg.Path -Name $reg.Name -ErrorAction SilentlyContinue
                    Write-EngineLog -Message "Removed added registry value: $($reg.Path)\$($reg.Name)" -Level SUCCESS
                }
            }
        }
    }

    $createdKeys = @($manifest.CreatedRegistryKeys) | Sort-Object -Property Length -Descending -Unique
    foreach ($keyPath in $createdKeys) {
        if (Test-Path -Path $keyPath) {
            $item = Get-Item -Path $keyPath -ErrorAction SilentlyContinue
            if ($null -ne $item -and $item.ValueCount -eq 0 -and $item.SubKeyCount -eq 0) {
                if ($PSCmdlet.ShouldProcess($keyPath, 'Remove empty newly created registry key')) {
                    Remove-Item -Path $keyPath -Force -ErrorAction SilentlyContinue
                    Write-EngineLog -Message "Removed empty registry key: $keyPath" -Level SUCCESS
                }
            }
        }
    }

    foreach ($svc in @($manifest.ServiceChanges)) {
        if ($PSCmdlet.ShouldProcess($svc.ServiceName, "Restore StartupType -> $($svc.PreviousStartType)")) {
            try {
                Set-Service -Name $svc.ServiceName -StartupType $svc.PreviousStartType -ErrorAction Stop
                $svcKey = "HKLM:\SYSTEM\CurrentControlSet\Services\$($svc.ServiceName)"
                if ($svc.PreviousStartType -eq 'Automatic' -and (Test-Path -Path $svcKey)) {
                    $delayedVal = if ($svc.PreviousDelayedAutoStart) { 1 } else { 0 }
                    Set-ItemProperty -Path $svcKey -Name 'DelayedAutostart' -Value $delayedVal -Type DWord -ErrorAction SilentlyContinue
                }
                if ($svc.PreviousStatus -eq 'Running') {
                    Start-Service -Name $svc.ServiceName -ErrorAction SilentlyContinue
                }
                Write-EngineLog -Message "Restored service [$($svc.ServiceName)] -> $($svc.PreviousStartType) ($($svc.PreviousStatus))" -Level SUCCESS
            }
            catch {
                Write-EngineLog -Message "Failed restoring service [$($svc.ServiceName)]: $($_.Exception.Message)" -Level WARN
            }
        }
    }

    foreach ($task in @($manifest.ScheduledTaskChanges)) {
        if ($PSCmdlet.ShouldProcess("$($task.TaskPath)$($task.TaskName)", 'Enable-ScheduledTask')) {
            try {
                Enable-ScheduledTask -TaskPath $task.TaskPath -TaskName $task.TaskName -ErrorAction Stop | Out-Null
                Write-EngineLog -Message "Re-enabled Scheduled Task: $($task.TaskPath)$($task.TaskName)" -Level SUCCESS
            }
            catch {
                Write-EngineLog -Message "Failed enabling task $($task.TaskName): $($_.Exception.Message)" -Level WARN
            }
        }
    }

    foreach ($def in @($manifest.DefenderChanges)) {
        if ($PSCmdlet.ShouldProcess($def.ParameterName, "Restore Defender preference -> $($def.PreviousValue)")) {
            try {
                $splat = @{ $def.ParameterName = $def.PreviousValue }
                Set-MpPreference @splat -ErrorAction Stop
                Write-EngineLog -Message "Restored Defender [$($def.ParameterName)] -> $($def.PreviousValue)" -Level SUCCESS
            }
            catch {
                Write-EngineLog -Message "Failed restoring Defender [$($def.ParameterName)]: $($_.Exception.Message)" -Level WARN
            }
        }
    }

    $removedPkgs = @($manifest.RemovedPackages)
    if ($removedPkgs.Count -gt 0) {
        Write-EngineLog -Message "Note: $($removedPkgs.Count) removed AppX/DISM package(s) cannot be automatically restored from local backups. Reinstall via Microsoft Store or winget if needed." -Level WARN
    }

    Write-EngineLog -Message 'Rollback replay completed. A system reboot is recommended.' -Level SUCCESS
}

# ==============================================================================
# PUBLIC IDEMPOTENT SYSTEM HELPERS
# ==============================================================================

function Test-ProtectedAppxPackage {
    <#
    .SYNOPSIS
        Checks whether an AppX package name matches the protected core OS regex whitelist.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PackageName
    )

    foreach ($pattern in $Script:ProtectedAppxRegexPatterns) {
        if ($PackageName -match $pattern) {
            return $true
        }
    }
    return $false
}

function Set-IdempotentRegistryValue {
    <#
    .SYNOPSIS
        Sets a registry value idempotently while recording exact pre-change state for rollback.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [string]$Name,

        [Parameter(Mandatory = $true)]
        $Value,

        [Parameter(Mandatory = $false)]
        [ValidateSet('DWord', 'QWord', 'String', 'ExpandString', 'Binary', 'MultiString')]
        [string]$Type = 'DWord',

        [Parameter(Mandatory = $false)]
        [string]$BackupPath = "$env:SystemDrive\LTSC-Transform-Backups"
    )

    try {
        $snapshot = Get-RegistryEntrySnapshot -Path $Path -Name $Name

        if (Test-RegistryValueCompliant -Snapshot $snapshot -TargetValue $Value -TargetType $Type) {
            $Script:SessionCounters.AlreadyCompliant++
            Write-EngineLog -Message "Registry already compliant: $Path\$Name = $Value ($Type)" -Level INFO
            return $true
        }

        if (-not $PSCmdlet.ShouldProcess("$Path\$Name -> $Value ($Type)", 'Set-ItemProperty')) {
            Write-EngineLog -Message "Would set registry: $Path\$Name -> $Value ($Type)" -Level DRYRUN
            return $true
        }

        [void](Initialize-RollbackSession -BackupPath $BackupPath)

        $missingChain = @()
        if (-not $snapshot.KeyExistedBefore) {
            $missingChain = @(Get-MissingRegistryKeyChain -ProviderPath $snapshot.Info.ProviderPath)
            New-Item -Path $snapshot.Info.ProviderPath -Force | Out-Null
            Write-EngineLog -Message "Created registry key: $($snapshot.Info.ProviderPath)" -Level INFO
        }

        $nativeVal = ConvertTo-RegistryNativeValue -Value $Value -Type $Type
        Set-ItemProperty -Path $snapshot.Info.ProviderPath -Name $Name -Value $nativeVal -Type $Type -Force

        Add-ManifestRegistryChange `
            -ProviderPath $snapshot.Info.ProviderPath `
            -Name $Name `
            -KeyExistedBefore $snapshot.KeyExistedBefore `
            -ValueExistedBefore $snapshot.ValueExistedBefore `
            -PreviousValue $snapshot.PreviousValue `
            -PreviousType $snapshot.PreviousType `
            -NewValue $Value `
            -NewType $Type `
            -CreatedKeys $missingChain

        $Script:SessionCounters.Applied++
        Write-EngineLog -Message "Configured registry: $($snapshot.Info.ProviderPath)\$Name -> $Value ($Type)" -Level SUCCESS
        return $true
    }
    catch {
        Write-EngineLog -Message "Failed setting registry $Path\$Name : $($_.Exception.Message)" -Level ERROR
        return $false
    }
}

function Disable-IdempotentScheduledTask {
    <#
    .SYNOPSIS
        Disables a scheduled task idempotently and records its prior state in the rollback manifest.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)]
        [string]$TaskPath,

        [Parameter(Mandatory = $true)]
        [string]$TaskName,

        [Parameter(Mandatory = $false)]
        [string]$BackupPath = "$env:SystemDrive\LTSC-Transform-Backups"
    )

    try {
        $task = Get-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction SilentlyContinue
        if ($null -eq $task) {
            $Script:SessionCounters.Skipped++
            Write-EngineLog -Message "Scheduled Task not present (Skipped): $TaskPath$TaskName" -Level INFO
            return
        }

        if ($task.State -eq 'Disabled') {
            $Script:SessionCounters.AlreadyCompliant++
            Write-EngineLog -Message "Scheduled Task already disabled: $TaskPath$TaskName" -Level INFO
            return
        }

        if (-not $PSCmdlet.ShouldProcess("$TaskPath$TaskName", 'Disable-ScheduledTask')) {
            Write-EngineLog -Message "Would disable Scheduled Task: $TaskPath$TaskName" -Level DRYRUN
            return
        }

        [void](Initialize-RollbackSession -BackupPath $BackupPath)
        $prevState = [string]$task.State
        Disable-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction Stop | Out-Null
        Add-ManifestTaskChange -TaskPath $TaskPath -TaskName $TaskName -PreviousState $prevState

        $Script:SessionCounters.Applied++
        Write-EngineLog -Message "Disabled Scheduled Task: $TaskPath$TaskName" -Level SUCCESS
    }
    catch {
        Write-EngineLog -Message "Could not disable task $TaskPath$TaskName : $($_.Exception.Message)" -Level WARN
    }
}

function Set-IdempotentServiceState {
    <#
    .SYNOPSIS
        Configures a Windows service startup mode and optionally stops it while recording original state for rollback.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)]
        [string]$ServiceName,

        [Parameter(Mandatory = $false)]
        [ValidateSet('Disabled', 'Manual', 'Automatic')]
        [string]$StartupType = 'Manual',

        [Parameter(Mandatory = $false)]
        [switch]$StopService,

        [Parameter(Mandatory = $false)]
        [string]$BackupPath = "$env:SystemDrive\LTSC-Transform-Backups"
    )

    try {
        $svc = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
        if ($null -eq $svc) {
            $Script:SessionCounters.Skipped++
            Write-EngineLog -Message "Service not installed (Skipped): $ServiceName" -Level INFO
            return
        }

        $prevStartType = [string]$svc.StartType
        $prevStatus    = [string]$svc.Status
        $prevDelayed   = $false

        $svcKey = "HKLM:\SYSTEM\CurrentControlSet\Services\$ServiceName"
        if (Test-Path -Path $svcKey) {
            $delayedProp = Get-ItemProperty -Path $svcKey -Name 'DelayedAutostart' -ErrorAction SilentlyContinue
            if ($null -ne $delayedProp -and $delayedProp.PSObject.Properties['DelayedAutostart'] -and [int]$delayedProp.DelayedAutostart -eq 1) {
                $prevDelayed = $true
            }
        }

        $needsStop      = ($StopService -and $svc.Status -eq 'Running')
        $needsStartType = ($prevStartType -ne $StartupType)

        if (-not $needsStop -and -not $needsStartType) {
            $Script:SessionCounters.AlreadyCompliant++
            Write-EngineLog -Message "Service [$ServiceName] already compliant ($StartupType, $($svc.Status))" -Level INFO
            return
        }

        if (-not $PSCmdlet.ShouldProcess($ServiceName, "Set StartupType -> $StartupType (Stop=$StopService)")) {
            Write-EngineLog -Message "Would configure service [$ServiceName] -> $StartupType (Stop=$needsStop)" -Level DRYRUN
            return
        }

        [void](Initialize-RollbackSession -BackupPath $BackupPath)
        Add-ManifestServiceChange `
            -ServiceName $ServiceName `
            -PreviousStartType $prevStartType `
            -PreviousDelayedAutoStart $prevDelayed `
            -PreviousStatus $prevStatus `
            -NewStartType $StartupType

        if ($needsStop) {
            Stop-Service -Name $ServiceName -Force -ErrorAction Stop
            Write-EngineLog -Message "Stopped running service: $ServiceName" -Level SUCCESS
        }

        if ($needsStartType) {
            Set-Service -Name $ServiceName -StartupType $StartupType -ErrorAction Stop
            Write-EngineLog -Message "Configured service [$ServiceName] StartupType -> $StartupType" -Level SUCCESS
        }

        $Script:SessionCounters.Applied++
    }
    catch {
        Write-EngineLog -Message "Service modification error on [$ServiceName]: $($_.Exception.Message)" -Level WARN
    }
}

function Set-PerUserServiceStartType {
    <#
    .SYNOPSIS
        Safely configures a Windows per-user template service via its registry Start value and stops active instances.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)]
        [string]$TemplateServiceName,

        [Parameter(Mandatory = $false)]
        [ValidateSet('Disabled', 'Manual', 'Automatic')]
        [string]$StartupType = 'Manual',

        [Parameter(Mandatory = $false)]
        [switch]$StopRunningInstances,

        [Parameter(Mandatory = $false)]
        [string]$BackupPath = "$env:SystemDrive\LTSC-Transform-Backups"
    )

    $startMap = @{
        Automatic = 2
        Manual    = 3
        Disabled  = 4
    }

    $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$TemplateServiceName"
    if (-not (Test-Path -Path $regPath)) {
        $Script:SessionCounters.Skipped++
        Write-EngineLog -Message "Per-user service template not found (Skipped): $TemplateServiceName" -Level INFO
        return
    }

    [void](Set-IdempotentRegistryValue -Path $regPath -Name 'Start' -Value $startMap[$StartupType] -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))

    if ($StopRunningInstances) {
        $instances = @(Get-Service -Name "${TemplateServiceName}*" -ErrorAction SilentlyContinue | Where-Object -FilterScript { $_.Status -eq 'Running' })
        foreach ($inst in $instances) {
            if ($PSCmdlet.ShouldProcess($inst.Name, 'Stop-Service (per-user instance)')) {
                try {
                    Stop-Service -Name $inst.Name -Force -ErrorAction Stop
                    Write-EngineLog -Message "Stopped per-user service instance: $($inst.Name)" -Level SUCCESS
                }
                catch {
                    Write-EngineLog -Message "Could not stop per-user instance $($inst.Name): $($_.Exception.Message)" -Level WARN
                }
            }
            else {
                Write-EngineLog -Message "Would stop per-user service instance: $($inst.Name)" -Level DRYRUN
            }
        }
    }
}

# ==============================================================================
# TRANSFORMATION STAGES (1 - 5) & DEFENDER ENGINE
# ==============================================================================

function Invoke-Stage1TelemetrySuppression {
    <#
    .SYNOPSIS
        Stage 1: Disables telemetry services, configures DataCollection policies, and disables diagnostic tasks.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Delegates ShouldProcess checks to idempotent helpers for per-item WhatIf reporting.')]
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $false)]
        [string]$BackupPath = "$env:SystemDrive\LTSC-Transform-Backups"
    )

    Write-EngineLog -Message '=== [STAGE 1: TELEMETRY & FEEDBACK SUPPRESSION] ===' -Level INFO
    $ctx = Get-WindowsEditionContext

    if ($ctx.IsProOrHome) {
        Write-EngineLog -Message "Detected $($ctx.EditionId): Windows enforces a minimum telemetry floor of 1 (Required) on Pro/Home editions; policies are still applied cleanly." -Level INFO
    }

    Set-IdempotentServiceState -ServiceName 'DiagTrack' -StartupType Disabled -StopService -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference)
    Set-IdempotentServiceState -ServiceName 'dmwappushservice' -StartupType Disabled -StopService -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference)

    $dataCollectionPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'
    [void](Set-IdempotentRegistryValue -Path $dataCollectionPath -Name 'AllowTelemetry' -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    [void](Set-IdempotentRegistryValue -Path $dataCollectionPath -Name 'MaxTelemetryAllowed' -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    [void](Set-IdempotentRegistryValue -Path $dataCollectionPath -Name 'DoNotShowFeedbackNotifications' -Value 1 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    [void](Set-IdempotentRegistryValue -Path $dataCollectionPath -Name 'AllowDeviceNameInTelemetry' -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))

    $siufPath = 'HKCU:\Software\Microsoft\Siuf\Rules'
    [void](Set-IdempotentRegistryValue -Path $siufPath -Name 'NumberOfSIUFInPeriod' -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    [void](Set-IdempotentRegistryValue -Path $siufPath -Name 'PeriodInNanoSeconds' -Value 0 -Type QWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))

    foreach ($task in $Script:TelemetryTasks) {
        Disable-IdempotentScheduledTask -TaskPath $task.Path -TaskName $task.Name -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference)
    }
}

function Invoke-Stage2ShellDecoupling {
    <#
    .SYNOPSIS
        Stage 2: Decouples Bing web search, Widgets, Copilot/Recall AI policies, and consumer content delivery.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Delegates ShouldProcess checks to idempotent helpers for per-item WhatIf reporting.')]
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $false)]
        [switch]$KeepWidgets,

        [Parameter(Mandatory = $false)]
        [switch]$KeepCopilot,

        [Parameter(Mandatory = $false)]
        [ValidateSet('Keep', 'Hidden', 'IconOnly', 'IconAndLabel', 'SearchBox')]
        [string]$TaskbarSearchMode = 'Keep',

        [Parameter(Mandatory = $false)]
        [string]$BackupPath = "$env:SystemDrive\LTSC-Transform-Backups"
    )

    Write-EngineLog -Message '=== [STAGE 2: SHELL & UX DECOUPLING (LTSC SHELL)] ===' -Level INFO

    $ctx = Get-WindowsEditionContext
    if ($ctx.IsSeparateAdminProfile) {
        Write-EngineLog -Message "Elevated session runs under '$($ctx.CurrentUser)' while desktop user is '$($ctx.InteractiveUser)'. HKCU settings target the elevated profile." -Level WARN
    }

    $searchPolicyPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'
    [void](Set-IdempotentRegistryValue -Path $searchPolicyPath -Name 'DisableWebSearch' -Value 1 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    [void](Set-IdempotentRegistryValue -Path $searchPolicyPath -Name 'ConnectedSearchUseWeb' -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    [void](Set-IdempotentRegistryValue -Path $searchPolicyPath -Name 'DisableSearchBoxSuggestions' -Value 1 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))

    $userSearchPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'
    [void](Set-IdempotentRegistryValue -Path $userSearchPath -Name 'BingSearchEnabled' -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    [void](Set-IdempotentRegistryValue -Path 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' -Name 'DisableSearchBoxSuggestions' -Value 1 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))

    if ($TaskbarSearchMode -ne 'Keep') {
        $searchModeMap = @{
            Hidden       = 0
            IconOnly     = 1
            SearchBox    = 2
            IconAndLabel = 3
        }
        [void](Set-IdempotentRegistryValue -Path $userSearchPath -Name 'SearchboxTaskbarMode' -Value $searchModeMap[$TaskbarSearchMode] -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    }

    if (-not $KeepWidgets) {
        [void](Set-IdempotentRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' -Name 'AllowNewsAndInterests' -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
        [void](Set-IdempotentRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'TaskbarDa' -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    }
    else {
        Write-EngineLog -Message 'Preserving Windows Widgets (-KeepWidgets active).' -Level INFO
    }

    if (-not $KeepCopilot) {
        [void](Set-IdempotentRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'ShowCopilotButton' -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
        [void](Set-IdempotentRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' -Name 'TurnOffWindowsCopilot' -Value 1 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
        [void](Set-IdempotentRegistryValue -Path 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' -Name 'TurnOffWindowsCopilot' -Value 1 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))

        # Windows 11 24H2+ Recall / AI Data Analysis suppression
        [void](Set-IdempotentRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name 'DisableAIDataAnalysis' -Value 1 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
        [void](Set-IdempotentRegistryValue -Path 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI' -Name 'DisableAIDataAnalysis' -Value 1 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
        [void](Set-IdempotentRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name 'AllowRecallEnablement' -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    }
    else {
        Write-EngineLog -Message 'Preserving Copilot and Windows AI policies (-KeepCopilot active).' -Level INFO
    }

    $cdmPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    $cdmKeys = @(
        'ContentDeliveryAllowed'
        'OemPreInstalledAppsEnabled'
        'PreInstalledAppsEnabled'
        'PreInstalledAppsEverEnabled'
        'SilentInstalledAppsEnabled'
        'SubscribedContent-310093Enabled'
        'SubscribedContent-338387Enabled'
        'SubscribedContent-338388Enabled'
        'SubscribedContent-338389Enabled'
        'SubscribedContent-338393Enabled'
        'SubscribedContent-353694Enabled'
        'SubscribedContent-353696Enabled'
        'SubscribedContent-353698Enabled'
        'SystemPaneSuggestionsEnabled'
        'SoftLandingEnabled'
        'RotatingLockScreenOverlayEnabled'
    )

    foreach ($key in $cdmKeys) {
        [void](Set-IdempotentRegistryValue -Path $cdmPath -Name $key -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    }

    [void](Set-IdempotentRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Name 'DisableWindowsConsumerFeatures' -Value 1 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    [void](Set-IdempotentRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Name 'DisableSoftLanding' -Value 1 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
}

function Invoke-Stage3UwpBloatRemoval {
    <#
    .SYNOPSIS
        Stage 3: Removes consumer AppX packages and DISM provisioned packages with regex protection on actual package names.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $false)]
        [switch]$KeepXbox,

        [Parameter(Mandatory = $false)]
        [switch]$KeepWidgets,

        [Parameter(Mandatory = $false)]
        [switch]$KeepCopilot,

        [Parameter(Mandatory = $false)]
        [switch]$SkipProvisionedRemoval,

        [Parameter(Mandatory = $false)]
        [string]$BackupPath = "$env:SystemDrive\LTSC-Transform-Backups"
    )

    Write-EngineLog -Message '=== [STAGE 3: UWP CONSUMER BLOATWARE REMOVAL] ===' -Level INFO

    if ($PSVersionTable.PSEdition -eq 'Core') {
        try {
            Import-Module -Name Appx -UseWindowsPowerShell -WarningAction SilentlyContinue -ErrorAction Stop
        }
        catch {
            Write-EngineLog -Message "Failed loading Appx module under PowerShell Core: $($_.Exception.Message)" -Level WARN
        }
    }

    $targets = [System.Collections.Generic.List[string]]::new()
    foreach ($pkgName in $Script:ConsumerAppxPackages) {
        if ($KeepCopilot -and $pkgName -eq 'Microsoft.Copilot') {
            continue
        }
        $targets.Add($pkgName)
    }

    if (-not $KeepXbox) {
        foreach ($xPkg in $Script:XboxAppxPackages) {
            $targets.Add($xPkg)
        }
    }
    else {
        Write-EngineLog -Message 'Preserving Xbox & Gaming AppX packages (-KeepXbox active).' -Level INFO
    }

    if (-not $KeepWidgets) {
        $targets.Add('MicrosoftWindows.Client.WebExperience')
    }

    Write-EngineLog -Message 'Querying installed AppX and provisioned DISM packages once...' -Level INFO
    $allInstalled   = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue)
    $allProvisioned = if ($SkipProvisionedRemoval) { @() } else { @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue) }

    $removedInstalledIds   = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $removedProvisionedIds = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

    foreach ($appPattern in $targets) {
        $matchedInstalled = @($allInstalled | Where-Object -FilterScript { $_.Name -like "*$appPattern*" })
        foreach ($pkg in $matchedInstalled) {
            if ($removedInstalledIds.Contains($pkg.PackageFullName)) {
                continue
            }

            if (Test-ProtectedAppxPackage -PackageName $pkg.Name) {
                $Script:SessionCounters.Skipped++
                Write-EngineLog -Message "SAFETY BLOCK: Installed package [$($pkg.Name)] matched protected whitelist. Skipping." -Level WARN
                continue
            }

            if ($PSCmdlet.ShouldProcess($pkg.PackageFullName, 'Remove-AppxPackage -AllUsers')) {
                try {
                    [void](Initialize-RollbackSession -BackupPath $BackupPath)
                    Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop
                    [void]$removedInstalledIds.Add($pkg.PackageFullName)
                    Add-ManifestPackageRemoval -Name $pkg.Name -FullName $pkg.PackageFullName -Method 'Remove-AppxPackage'
                    $Script:SessionCounters.Applied++
                    Write-EngineLog -Message "Removed installed AppX: $($pkg.Name)" -Level SUCCESS
                }
                catch {
                    Write-EngineLog -Message "Failed removing installed AppX $($pkg.Name): $($_.Exception.Message)" -Level WARN
                }
            }
            else {
                Write-EngineLog -Message "Would remove installed AppX: $($pkg.PackageFullName)" -Level DRYRUN
            }
        }

        if (-not $SkipProvisionedRemoval) {
            $matchedProv = @($allProvisioned | Where-Object -FilterScript { $_.DisplayName -like "*$appPattern*" })
            foreach ($provPkg in $matchedProv) {
                if ($removedProvisionedIds.Contains($provPkg.PackageName)) {
                    continue
                }

                if (Test-ProtectedAppxPackage -PackageName $provPkg.DisplayName) {
                    $Script:SessionCounters.Skipped++
                    Write-EngineLog -Message "SAFETY BLOCK: Provisioned package [$($provPkg.DisplayName)] matched protected whitelist. Skipping." -Level WARN
                    continue
                }

                if ($PSCmdlet.ShouldProcess($provPkg.PackageName, 'DISM Remove-ProvisionedAppxPackage')) {
                    try {
                        [void](Initialize-RollbackSession -BackupPath $BackupPath)
                        & dism.exe /Online /Remove-ProvisionedAppxPackage "/PackageName:$($provPkg.PackageName)" /Quiet /NoRestart | Out-Null
                        if ($LASTEXITCODE -eq 0) {
                            [void]$removedProvisionedIds.Add($provPkg.PackageName)
                            Add-ManifestPackageRemoval -Name $provPkg.DisplayName -FullName $provPkg.PackageName -Method 'DISM-Deprovision'
                            $Script:SessionCounters.Applied++
                            Write-EngineLog -Message "De-provisioned via DISM: $($provPkg.DisplayName)" -Level SUCCESS
                        }
                        else {
                            Write-EngineLog -Message "DISM returned exit code $LASTEXITCODE for $($provPkg.DisplayName)" -Level WARN
                        }
                    }
                    catch {
                        Write-EngineLog -Message "DISM exception on $($provPkg.DisplayName): $($_.Exception.Message)" -Level WARN
                    }
                }
                else {
                    Write-EngineLog -Message "Would de-provision via DISM: $($provPkg.PackageName)" -Level DRYRUN
                }
            }
        }
    }

    if (-not $KeepWidgets) {
        $webExpStillPresent = @(Get-AppxPackage -AllUsers -Name '*MicrosoftWindows.Client.WebExperience*' -ErrorAction SilentlyContinue)
        if ($webExpStillPresent.Count -gt 0) {
            $wingetCmd = Get-Command -Name 'winget.exe' -ErrorAction SilentlyContinue
            if ($null -ne $wingetCmd) {
                $pkgId = 'MicrosoftWindows.Client.WebExperience_cw5n1h2txyewy'
                if ($PSCmdlet.ShouldProcess($pkgId, 'winget uninstall')) {
                    [void](Initialize-RollbackSession -BackupPath $BackupPath)
                    $wingetArgs = "uninstall --id $pkgId --exact --silent --accept-source-agreements --accept-package-agreements"
                    $wingetProc = Start-Process -FilePath 'winget.exe' -ArgumentList $wingetArgs -NoNewWindow -Wait -PassThru
                    if ($wingetProc.ExitCode -eq 0) {
                        Add-ManifestPackageRemoval -Name 'MicrosoftWindows.Client.WebExperience' -FullName $pkgId -Method 'winget-uninstall'
                        $Script:SessionCounters.Applied++
                        Write-EngineLog -Message 'Uninstalled Windows Web Experience Pack via winget.' -Level SUCCESS
                    }
                    else {
                        Write-EngineLog -Message "Web Experience Pack winget exit code: $($wingetProc.ExitCode)." -Level INFO
                    }
                }
                else {
                    Write-EngineLog -Message "Would run winget uninstall for $pkgId" -Level DRYRUN
                }
            }
        }
    }
}

function Invoke-Stage4ServiceOptimization {
    <#
    .SYNOPSIS
        Stage 4: Disables GameDVR background recording while keeping AutoGameMode, and optimizes non-essential services.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Delegates ShouldProcess checks to idempotent helpers for per-item WhatIf reporting.')]
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $false)]
        [switch]$KeepXbox,

        [Parameter(Mandatory = $false)]
        [string]$BackupPath = "$env:SystemDrive\LTSC-Transform-Backups"
    )

    Write-EngineLog -Message '=== [STAGE 4: SERVICE & GAME DVR OPTIMIZATION] ===' -Level INFO

    [void](Set-IdempotentRegistryValue -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_Enabled' -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    [void](Set-IdempotentRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'AppCaptureEnabled' -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    [void](Set-IdempotentRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' -Name 'AllowGameDVR' -Value 0 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))

    [void](Set-IdempotentRegistryValue -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AllowAutoGameMode' -Value 1 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))
    [void](Set-IdempotentRegistryValue -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AutoGameModeEnabled' -Value 1 -Type DWord -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference))

    foreach ($svcName in $Script:ManualServices) {
        Set-IdempotentServiceState -ServiceName $svcName -StartupType Manual -StopService -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference)
    }

    if (-not $KeepXbox) {
        foreach ($xSvc in $Script:XboxServices) {
            Set-IdempotentServiceState -ServiceName $xSvc -StartupType Manual -StopService -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference)
        }
    }
    else {
        Write-EngineLog -Message 'Preserving Xbox services (-KeepXbox active).' -Level INFO
    }

    foreach ($perUserSvc in $Script:PerUserServices) {
        Set-PerUserServiceStartType -TemplateServiceName $perUserSvc -StartupType Manual -StopRunningInstances -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference)
    }

    Set-IdempotentServiceState -ServiceName 'RemoteRegistry' -StartupType Disabled -StopService -BackupPath $BackupPath -WhatIf:([bool]$WhatIfPreference)
}

# ==============================================================================
# DEFENDER TUNING & RESTORATION
# ==============================================================================

function Invoke-DefenderOptimization {
    <#
    .SYNOPSIS
        Applies Balanced or Minimal Windows Defender performance policies with Tamper Protection checks and rollback tracking.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $false)]
        [ValidateSet('Balanced', 'Minimal')]
        [string]$Profile = 'Balanced',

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
        [string]$BackupPath = "$env:SystemDrive\LTSC-Transform-Backups"
    )

    Write-EngineLog -Message "=== [DEFENDER PERFORMANCE OPTIMIZATION (Profile: $Profile)] ===" -Level INFO

    $setCmd = Get-Command -Name 'Set-MpPreference' -ErrorAction SilentlyContinue
    if ($null -eq $setCmd) {
        Write-EngineLog -Message 'Set-MpPreference cmdlet not available on this system.' -Level ERROR
        return [PSCustomObject]@{
            Profile                   = $Profile
            Success                   = $false
            Applied                   = @()
            Skipped                   = @()
            Failed                    = @('Set-MpPreference unavailable')
            TamperProtected           = $null
            RealTimeProtectionEnabled = $null
            BehaviorMonitorEnabled    = $null
        }
    }

    $mpStatus = $null
    $tamperProtected = $null
    $rtpEnabled = $null
    $bmEnabled = $null
    try {
        $mpStatus = Get-MpComputerStatus -ErrorAction Stop
        if ($null -ne $mpStatus) {
            if ($mpStatus.PSObject.Properties['IsTamperProtected']) {
                $tamperProtected = [bool]$mpStatus.IsTamperProtected
            }
            if ($mpStatus.PSObject.Properties['RealTimeProtectionEnabled']) {
                $rtpEnabled = [bool]$mpStatus.RealTimeProtectionEnabled
            }
            if ($mpStatus.PSObject.Properties['BehaviorMonitorEnabled']) {
                $bmEnabled = [bool]$mpStatus.BehaviorMonitorEnabled
            }
        }
    }
    catch {
        Write-EngineLog -Message "Could not query Get-MpComputerStatus: $($_.Exception.Message)" -Level WARN
    }

    if ($tamperProtected -eq $true) {
        Write-EngineLog -Message 'Windows Security Tamper Protection is ENABLED. Some Defender preferences may be rejected by the OS.' -Level WARN
    }

    $desired = [ordered]@{}
    foreach ($kv in $Script:DefenderProfiles[$Profile].GetEnumerator()) {
        $desired[$kv.Key] = $kv.Value
    }

    if ($CpuLoadFactor -gt 0) {
        $desired['ScanAvgCPULoadFactor'] = $CpuLoadFactor
    }
    if ($KeepArchiveScanning)        { [void]$desired.Remove('DisableArchiveScanning') }
    if ($KeepQuicParsing)            { [void]$desired.Remove('DisableQuicParsing') }
    if ($KeepRemovableDriveScanning) { [void]$desired.Remove('DisableRemovableDriveScanning') }
    if ($KeepEmailScanning)          { [void]$desired.Remove('DisableEmailScanning') }

    $currentPrefs = $null
    try {
        $currentPrefs = Get-MpPreference -ErrorAction Stop
    }
    catch {
        Write-EngineLog -Message "Could not read current Get-MpPreference baseline: $($_.Exception.Message)" -Level WARN
    }

    $availableParams = $setCmd.Parameters.Keys
    $applied = [System.Collections.Generic.List[string]]::new()
    $skipped = [System.Collections.Generic.List[string]]::new()
    $failed  = [System.Collections.Generic.List[string]]::new()

    foreach ($paramName in $desired.Keys) {
        $targetVal = $desired[$paramName]

        if ($availableParams -notcontains $paramName) {
            $skipped.Add($paramName)
            $Script:SessionCounters.Skipped++
            Write-EngineLog -Message "Defender parameter not supported on this OS build (Skipped): $paramName" -Level WARN
            continue
        }

        $prevVal = $null
        if ($null -ne $currentPrefs -and $currentPrefs.PSObject.Properties[$paramName]) {
            $prevVal = $currentPrefs.$paramName
            if ($null -ne $prevVal -and ([string]$prevVal -eq [string]$targetVal)) {
                $Script:SessionCounters.AlreadyCompliant++
                Write-EngineLog -Message "Defender already compliant: $paramName = $targetVal" -Level INFO
                continue
            }
        }

        if (-not $PSCmdlet.ShouldProcess("Defender::$paramName", "Set-MpPreference -> $targetVal")) {
            Write-EngineLog -Message "Would set Defender: $paramName -> $targetVal" -Level DRYRUN
            continue
        }

        try {
            [void](Initialize-RollbackSession -BackupPath $BackupPath)
            $splat = @{ $paramName = $targetVal }
            Set-MpPreference @splat -ErrorAction Stop
            if ($null -ne $prevVal) {
                Add-ManifestDefenderChange -ParameterName $paramName -PreviousValue $prevVal -NewValue $targetVal
            }
            $applied.Add($paramName)
            $Script:SessionCounters.Applied++
            Write-EngineLog -Message "Configured Defender: $paramName -> $targetVal" -Level SUCCESS
        }
        catch {
            $failed.Add("$paramName : $($_.Exception.Message)")
            Write-EngineLog -Message "Failed setting Defender [$paramName]: $($_.Exception.Message)" -Level ERROR
        }
    }

    if (-not $WhatIfPreference -and $applied.Count -gt 0) {
        $verifiedPrefs = $null
        try {
            $verifiedPrefs = Get-MpPreference -ErrorAction SilentlyContinue
            if ($null -ne $verifiedPrefs) {
                foreach ($p in $applied) {
                    if ($verifiedPrefs.PSObject.Properties[$p]) {
                        Write-EngineLog -Message "Verified Defender readback: $p = $($verifiedPrefs.$p)" -Level INFO
                    }
                }
            }
        }
        catch {
            Write-EngineLog -Message "Defender post-apply readback warning: $($_.Exception.Message)" -Level WARN
        }
    }

    return [PSCustomObject]@{
        Profile                   = $Profile
        Success                   = ($failed.Count -eq 0)
        Applied                   = @($applied)
        Skipped                   = @($skipped)
        Failed                    = @($failed)
        TamperProtected           = $tamperProtected
        RealTimeProtectionEnabled = $rtpEnabled
        BehaviorMonitorEnabled    = $bmEnabled
    }
}

function Restore-DefenderDefault {
    <#
    .SYNOPSIS
        Restores standard Microsoft default values for Defender scanning preferences.
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    Write-EngineLog -Message '=== [RESTORING MICROSOFT DEFAULT DEFENDER SETTINGS] ===' -Level INFO

    $setCmd = Get-Command -Name 'Set-MpPreference' -ErrorAction SilentlyContinue
    if ($null -eq $setCmd) {
        Write-EngineLog -Message 'Set-MpPreference cmdlet not available on this system.' -Level ERROR
        return $false
    }

    $availableParams = $setCmd.Parameters.Keys
    $allOk = $true

    foreach ($entry in $Script:DefenderDefaultSettings.GetEnumerator()) {
        if ($availableParams -notcontains $entry.Key) {
            Write-EngineLog -Message "Skipping unsupported parameter on this OS build: $($entry.Key)" -Level INFO
            continue
        }

        if (-not $PSCmdlet.ShouldProcess("Defender::$($entry.Key)", "Restore default -> $($entry.Value)")) {
            Write-EngineLog -Message "Would restore Defender: $($entry.Key) -> $($entry.Value)" -Level DRYRUN
            continue
        }

        try {
            $splat = @{ $entry.Key = $entry.Value }
            Set-MpPreference @splat -ErrorAction Stop
            Write-EngineLog -Message "Restored Defender default: $($entry.Key) -> $($entry.Value)" -Level SUCCESS
        }
        catch {
            $allOk = $false
            Write-EngineLog -Message "Failed restoring Defender [$($entry.Key)]: $($_.Exception.Message)" -Level ERROR
        }
    }

    return $allOk
}

# ==============================================================================
# STAGE 5: REAL VERIFICATION & AUDIT REPORT
# ==============================================================================

function Invoke-Stage5VerificationReport {
    <#
    .SYNOPSIS
        Stage 5: Audits critical OS security components, registry policy compliance, services, tasks, and Defender status.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $false)]
        [switch]$PassThru
    )

    Write-EngineLog -Message '=== [STAGE 5: SYSTEM VERIFICATION & AUDIT REPORT] ===' -Level INFO

    $osCtx = Get-WindowsEditionContext

    $criticalServices = @('wuauserv', 'WinDefend', 'mpssvc', 'SecurityHealthService')
    $protectedReport = foreach ($coreSvc in $criticalServices) {
        $obj = Get-Service -Name $coreSvc -ErrorAction SilentlyContinue
        [PSCustomObject]@{
            Component   = $coreSvc
            Status      = if ($null -ne $obj) { [string]$obj.Status } else { 'Missing' }
            StartupType = if ($null -ne $obj) { [string]$obj.StartType } else { 'N/A' }
            Integrity   = if ($null -ne $obj -and $obj.StartType -ne 'Disabled') { 'HEALTHY' } else { 'WARNING' }
        }
    }

    $policyChecks = @(
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Expected = 0; Type = 'DWord' }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'DisableWebSearch'; Expected = 1; Type = 'DWord' }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; Name = 'AllowNewsAndInterests'; Expected = 0; Type = 'DWord' }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot'; Expected = 1; Type = 'DWord' }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsConsumerFeatures'; Expected = 1; Type = 'DWord' }
        @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name = 'AllowGameDVR'; Expected = 0; Type = 'DWord' }
        @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AutoGameModeEnabled'; Expected = 1; Type = 'DWord' }
    )

    $policyCompliance = foreach ($pc in $policyChecks) {
        try {
            $snap = Get-RegistryEntrySnapshot -Path $pc.Path -Name $pc.Name
            $isCompliant = Test-RegistryValueCompliant -Snapshot $snap -TargetValue $pc.Expected -TargetType $pc.Type
            [PSCustomObject]@{
                Policy    = "$($pc.Path)\$($pc.Name)"
                Expected  = $pc.Expected
                Actual    = if ($snap.ValueExistedBefore) { $snap.PreviousValue } else { '<Not Set>' }
                Compliant = $isCompliant
            }
        }
        catch {
            [PSCustomObject]@{
                Policy    = "$($pc.Path)\$($pc.Name)"
                Expected  = $pc.Expected
                Actual    = '<Access Denied>'
                Compliant = $false
            }
        }
    }

    $auditedServices = @('DiagTrack', 'dmwappushservice', 'MapsBroker', 'WerSvc', 'RemoteRegistry', 'XblAuthManager')
    $serviceAudit = foreach ($svcName in $auditedServices) {
        $obj = Get-Service -Name $svcName -ErrorAction SilentlyContinue
        [PSCustomObject]@{
            ServiceName = $svcName
            Status      = if ($null -ne $obj) { [string]$obj.Status } else { 'Not Installed' }
            StartType   = if ($null -ne $obj) { [string]$obj.StartType } else { 'N/A' }
        }
    }

    $taskAudit = foreach ($t in $Script:TelemetryTasks) {
        $stateText = 'Not Present'
        try {
            $tObj = Get-ScheduledTask -TaskPath $t.Path -TaskName $t.Name -ErrorAction SilentlyContinue
            if ($null -ne $tObj) {
                $stateText = [string]$tObj.State
            }
        }
        catch {
            $stateText = 'Unavailable'
        }
        [PSCustomObject]@{
            TaskName = $t.Name
            State    = $stateText
        }
    }

    $defenderAudit = $null
    try {
        $mpStat = Get-MpComputerStatus -ErrorAction SilentlyContinue
        $mpPref = Get-MpPreference -ErrorAction SilentlyContinue
        if ($null -ne $mpStat -and $null -ne $mpPref) {
            $defenderAudit = [PSCustomObject]@{
                RealTimeProtectionEnabled = $mpStat.RealTimeProtectionEnabled
                BehaviorMonitorEnabled    = $mpStat.BehaviorMonitorEnabled
                IsTamperProtected         = if ($mpStat.PSObject.Properties['IsTamperProtected']) { $mpStat.IsTamperProtected } else { 'N/A' }
                EnableLowCpuPriority      = $mpPref.EnableLowCpuPriority
                ScanAvgCPULoadFactor      = $mpPref.ScanAvgCPULoadFactor
                DisableArchiveScanning    = $mpPref.DisableArchiveScanning
                ScanOnlyIfIdleEnabled     = $mpPref.ScanOnlyIfIdleEnabled
            }
        }
    }
    catch {
        $defenderAudit = $null
    }

    $report = [PSCustomObject]@{
        OSContext        = $osCtx
        ProtectedReport  = @($protectedReport)
        PolicyCompliance = @($policyCompliance)
        ServiceAudit     = @($serviceAudit)
        TaskAudit        = @($taskAudit)
        DefenderAudit    = $defenderAudit
        SessionSummary   = Get-EngineSessionSummary
    }

    Show-AuditReport -Report $report

    if ($PassThru) {
        return $report
    }
}

function Show-AuditReport {
    <#
    .SYNOPSIS
        Formats and prints the verification audit report to the console.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Colored interactive console output.')]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        $Report
    )

    Write-Host "`n--- [1. OS & RUNTIME CONTEXT] ---" -ForegroundColor Cyan
    $Report.OSContext | Format-List -Property ProductName, DisplayVersion, BuildNumber, EditionId, PowerShellVersion, CurrentUser | Out-String | Write-Host

    Write-Host '--- [2. CRITICAL OS INTEGRITY CHECK] ---' -ForegroundColor Green
    $Report.ProtectedReport | Format-Table -AutoSize | Out-String | Write-Host

    Write-Host '--- [3. POLICY COMPLIANCE CHECK] ---' -ForegroundColor Cyan
    $Report.PolicyCompliance | Format-Table -AutoSize | Out-String | Write-Host

    Write-Host '--- [4. TELEMETRY & BACKGROUND SERVICES] ---' -ForegroundColor Cyan
    $Report.ServiceAudit | Format-Table -AutoSize | Out-String | Write-Host

    Write-Host '--- [5. SCHEDULED TASK SUPPRESSION] ---' -ForegroundColor Cyan
    $Report.TaskAudit | Format-Table -AutoSize | Out-String | Write-Host

    if ($null -ne $Report.DefenderAudit) {
        Write-Host '--- [6. WINDOWS DEFENDER STATE] ---' -ForegroundColor Yellow
        $Report.DefenderAudit | Format-List | Out-String | Write-Host
    }

    Write-Host '--- [7. SESSION METRICS & BACKUP] ---' -ForegroundColor Yellow
    $Report.SessionSummary.Counters | Format-List | Out-String | Write-Host
    if ($Report.SessionSummary.SessionInitialized) {
        Write-Host "Backup Directory : $($Report.SessionSummary.SessionDir)" -ForegroundColor Gray
        Write-Host "Rollback Script  : $(Join-Path -Path $Report.SessionSummary.SessionDir -ChildPath 'Invoke-Rollback.ps1')" -ForegroundColor Gray
        Write-Host "Manifest File    : $($Report.SessionSummary.ManifestFile)" -ForegroundColor Gray
    }
    else {
        Write-Host 'Backup Directory : <None created (No changes committed / Dry-Run mode)>' -ForegroundColor Gray
    }
}
