BeforeAll {
    $repoRoot = Split-Path -Path $PSScriptRoot -Parent
    $manifestPath = Join-Path -Path $repoRoot -ChildPath 'src\LTSC.Core.psd1'
    Import-Module -Name $manifestPath -Force
}

Describe 'Repository Syntax & Module Manifest' {
    It 'Has zero PowerShell AST syntax errors across all scripts and modules' {
        $repoRoot = Split-Path -Path $PSScriptRoot -Parent
        $files = Get-ChildItem -Path $repoRoot -Include '*.ps1', '*.psm1', '*.psd1' -Recurse
        $files.Count | Should -BeGreaterThan 0

        foreach ($file in $files) {
            $tokens = $null
            $errors = $null
            [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
            $errors.Count | Should -Be 0 -Because "File '$($file.Name)' should parse cleanly"
        }
    }

    It 'Validates LTSC.Core.psd1 module manifest' {
        $repoRoot = Split-Path -Path $PSScriptRoot -Parent
        $manifestPath = Join-Path -Path $repoRoot -ChildPath 'src\LTSC.Core.psd1'
        $manifest = Test-ModuleManifest -Path $manifestPath
        $manifest.Name | Should -Be 'LTSC.Core'
        $manifest.Version | Should -Be ([version]'2.0.0')
    }

    It 'Exports structured GUI-ready catalogs from Get-LtscConfiguration' {
        $cfg = Get-LtscConfiguration
        $cfg.ProtectedAppxRegexPatterns.Count | Should -BeGreaterThan 10
        $cfg.TelemetryTasks.Count | Should -Be 11
        $cfg.ConsumerAppxPackages | Should -Contain 'Microsoft.Copilot'
        $cfg.XboxAppxPackages | Should -Contain 'Microsoft.GamingApp'
        $cfg.DefenderProfiles.ContainsKey('Balanced') | Should -BeTrue
        $cfg.DefenderProfiles.ContainsKey('Minimal') | Should -BeTrue
        $cfg.DefenderProfiles.Minimal.QuickScanIncludeExclusions | Should -Be 'Disabled'
    }
}

Describe 'Test-ProtectedAppxPackage Safety Guard' {
    It 'Protects core Microsoft Store, Terminal, and runtime packages' {
        Test-ProtectedAppxPackage -PackageName 'Microsoft.WindowsStore' | Should -BeTrue
        Test-ProtectedAppxPackage -PackageName 'Microsoft.WindowsTerminal' | Should -BeTrue
        Test-ProtectedAppxPackage -PackageName 'Microsoft.VCLibs.140.00' | Should -BeTrue
        Test-ProtectedAppxPackage -PackageName 'Microsoft.UI.Xaml.2.8' | Should -BeTrue
        Test-ProtectedAppxPackage -PackageName 'Microsoft.WindowsAppRuntime.1.5' | Should -BeTrue
        Test-ProtectedAppxPackage -PackageName 'Microsoft.DesktopAppInstaller' | Should -BeTrue
    }

    It 'Allows consumer bloatware packages to be targeted' {
        Test-ProtectedAppxPackage -PackageName 'Microsoft.BingNews' | Should -BeFalse
        Test-ProtectedAppxPackage -PackageName 'Clipchamp.Clipchamp' | Should -BeFalse
        Test-ProtectedAppxPackage -PackageName 'Microsoft.Copilot' | Should -BeFalse
        Test-ProtectedAppxPackage -PackageName 'MicrosoftTeams' | Should -BeFalse
    }
}

Describe 'Idempotent Registry & Manifest-Based Rollback (Isolated HKCU)' {
    BeforeEach {
        Reset-EngineSessionState
        $script:testGuid   = [guid]::NewGuid().ToString('N')
        $script:testRoot   = "HKCU:\Software\LTSC-Pester-$($script:testGuid)"
        $script:backupRoot = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath "LTSC-Pester-$($script:testGuid)"
    }

    AfterEach {
        Reset-EngineSessionState
        if (Test-Path -Path $script:testRoot) {
            Remove-Item -Path $script:testRoot -Recurse -Force -ErrorAction SilentlyContinue
        }
        if (Test-Path -Path $script:backupRoot) {
            Remove-Item -Path $script:backupRoot -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    It 'Does not create registry keys or backup directories during -WhatIf' {
        $subKey = Join-Path -Path $script:testRoot -ChildPath 'DryRunSubKey'
        $ok = Set-IdempotentRegistryValue -Path $subKey -Name 'AllowTelemetry' -Value 0 -Type DWord -BackupPath $script:backupRoot -WhatIf
        $ok | Should -BeTrue
        Test-Path -Path $subKey | Should -BeFalse
        Test-Path -Path $script:backupRoot | Should -BeFalse
        (Get-EngineSessionSummary).SessionInitialized | Should -BeFalse
    }

    It 'Creates new keys, updates existing values, and performs 100% accurate rollback' {
        $existingKey = Join-Path -Path $script:testRoot -ChildPath 'Existing'
        $newKey      = Join-Path -Path $script:testRoot -ChildPath 'NewPolicy\Nested'

        New-Item -Path $existingKey -Force | Out-Null
        Set-ItemProperty -Path $existingKey -Name 'PreExistingDWord' -Value 42 -Type DWord -Force

        # 1. Modify pre-existing value and add a new value to an existing key
        Set-IdempotentRegistryValue -Path $existingKey -Name 'PreExistingDWord' -Value 0 -Type DWord -BackupPath $script:backupRoot | Should -BeTrue
        Set-IdempotentRegistryValue -Path $existingKey -Name 'AddedValue' -Value 1 -Type DWord -BackupPath $script:backupRoot | Should -BeTrue

        # 2. Create brand-new nested key + QWord value
        Set-IdempotentRegistryValue -Path $newKey -Name 'NewQWord' -Value 99999 -Type QWord -BackupPath $script:backupRoot | Should -BeTrue

        # 3. Re-running same value is idempotent
        $beforeApplied = (Get-EngineSessionSummary).Counters.Applied
        Set-IdempotentRegistryValue -Path $newKey -Name 'NewQWord' -Value 99999 -Type QWord -BackupPath $script:backupRoot | Should -BeTrue
        (Get-EngineSessionSummary).Counters.Applied | Should -Be $beforeApplied
        (Get-EngineSessionSummary).Counters.AlreadyCompliant | Should -Be 1

        $summary = Get-EngineSessionSummary
        $summary.SessionInitialized | Should -BeTrue
        $summary.ManifestFile | Should -Exist
        (Join-Path -Path $summary.SessionDir -ChildPath 'Invoke-Rollback.ps1') | Should -Exist

        # 4. Execute rollback and verify complete state restoration
        Invoke-SessionRollback -SessionDir $summary.SessionDir -Confirm:$false

        (Get-ItemProperty -Path $existingKey -Name 'PreExistingDWord').PreExistingDWord | Should -Be 42
        (Get-ItemProperty -Path $existingKey -Name 'AddedValue' -ErrorAction SilentlyContinue) | Should -BeNullOrEmpty
        Test-Path -Path $newKey | Should -BeFalse
        Test-Path -Path (Join-Path -Path $script:testRoot -ChildPath 'NewPolicy') | Should -BeFalse
    }
}

Describe 'Mocked Defender, Service, and Scheduled Task Engines' {
    BeforeEach {
        Reset-EngineSessionState
        $script:mockBackup = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath ("LTSC-Mock-" + [guid]::NewGuid().ToString('N'))
    }

    AfterEach {
        Reset-EngineSessionState
        if (Test-Path -Path $script:mockBackup) {
            Remove-Item -Path $script:mockBackup -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    It 'Passes QuickScanIncludeExclusions=Disabled (not boolean) and succeeds when mocked' {
        $fakeSetCmd = [PSCustomObject]@{
            Parameters = @{
                DisableArchiveScanning        = $true
                EnableLowCpuPriority          = $true
                ScanAvgCPULoadFactor          = $true
                DisableRemovableDriveScanning = $true
                DisableEmailScanning          = $true
                DisableQuicParsing            = $true
                ScanOnlyIfIdleEnabled         = $true
                QuickScanIncludeExclusions    = $true
            }
        }

        Mock -ModuleName 'LTSC.Core' -CommandName 'Get-Command' -ParameterFilter { $Name -eq 'Set-MpPreference' } -MockWith { $fakeSetCmd }
        Mock -ModuleName 'LTSC.Core' -CommandName 'Get-MpComputerStatus' -MockWith {
            [PSCustomObject]@{
                IsTamperProtected         = $false
                RealTimeProtectionEnabled = $true
                BehaviorMonitorEnabled    = $true
            }
        }
        Mock -ModuleName 'LTSC.Core' -CommandName 'Get-MpPreference' -MockWith {
            [PSCustomObject]@{
                DisableArchiveScanning        = $false
                EnableLowCpuPriority          = $false
                ScanAvgCPULoadFactor          = 50
                DisableRemovableDriveScanning = $false
                DisableEmailScanning          = $false
                DisableQuicParsing            = $false
                ScanOnlyIfIdleEnabled         = $true
                QuickScanIncludeExclusions    = 'ScanRtpExclusions'
            }
        }
        Mock -ModuleName 'LTSC.Core' -CommandName 'Set-MpPreference' -MockWith { }
        Mock -ModuleName 'LTSC.Core' -CommandName 'Initialize-RollbackSession' -MockWith { $script:mockBackup }

        $res = Invoke-DefenderOptimization -Profile 'Minimal' -BackupPath $script:mockBackup
        $res.Success | Should -BeTrue
        $res.Failed.Count | Should -Be 0

        Should -Invoke -ModuleName 'LTSC.Core' -CommandName 'Set-MpPreference' -Times 1 -ParameterFilter {
            $QuickScanIncludeExclusions -eq 'Disabled'
        }
    }

    It 'Reports Success=$false when Set-MpPreference throws (e.g. Tamper Protection)' {
        $fakeSetCmd = [PSCustomObject]@{
            Parameters = @{
                EnableLowCpuPriority       = $true
                ScanAvgCPULoadFactor       = $true
                ScanOnlyIfIdleEnabled      = $true
                QuickScanIncludeExclusions = $true
            }
        }

        Mock -ModuleName 'LTSC.Core' -CommandName 'Get-Command' -ParameterFilter { $Name -eq 'Set-MpPreference' } -MockWith { $fakeSetCmd }
        Mock -ModuleName 'LTSC.Core' -CommandName 'Get-MpComputerStatus' -MockWith {
            [PSCustomObject]@{
                IsTamperProtected         = $true
                RealTimeProtectionEnabled = $true
                BehaviorMonitorEnabled    = $true
            }
        }
        Mock -ModuleName 'LTSC.Core' -CommandName 'Get-MpPreference' -MockWith {
            [PSCustomObject]@{
                EnableLowCpuPriority       = $false
                ScanAvgCPULoadFactor       = 50
                ScanOnlyIfIdleEnabled      = $false
                QuickScanIncludeExclusions = 'ScanRtpExclusions'
            }
        }
        Mock -ModuleName 'LTSC.Core' -CommandName 'Set-MpPreference' -MockWith { throw 'Access denied due to Tamper Protection' }
        Mock -ModuleName 'LTSC.Core' -CommandName 'Initialize-RollbackSession' -MockWith { $script:mockBackup }

        $res = Invoke-DefenderOptimization -Profile 'Balanced' -BackupPath $script:mockBackup
        $res.Success | Should -BeFalse
        $res.TamperProtected | Should -BeTrue
        $res.Failed.Count | Should -BeGreaterThan 0
    }

    It 'Skips non-existent services and scheduled tasks cleanly' {
        Mock -ModuleName 'LTSC.Core' -CommandName 'Get-Service' -MockWith { $null }
        Mock -ModuleName 'LTSC.Core' -CommandName 'Get-ScheduledTask' -MockWith { $null }

        Set-IdempotentServiceState -ServiceName 'FakeService123' -StartupType Manual -StopService -BackupPath $script:mockBackup
        Disable-IdempotentScheduledTask -TaskPath '\Fake\' -TaskName 'FakeTask' -BackupPath $script:mockBackup

        $summary = Get-EngineSessionSummary
        $summary.Counters.Skipped | Should -Be 2
        $summary.SessionInitialized | Should -BeFalse
    }
}
