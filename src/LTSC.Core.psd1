@{
    RootModule        = 'LTSC.Core.psm1'
    ModuleVersion     = '2.0.0'
    GUID              = '7f4f1d2a-8b93-4e21-9c6d-123456789abc'
    Author            = 'ShiTmoZ'
    CompanyName       = 'ShiTmoZ'
    Copyright         = '(c) 2026 ShiTmoZ. Released under the MIT License.'
    Description       = 'Modular Windows 11 to Enterprise LTSC transformation, manifest-based rollback, and Defender performance optimization engine.'
    PowerShellVersion = '5.1'
    CompatiblePSEditions = @('Desktop', 'Core')

    FunctionsToExport = @(
        'Get-LtscConfiguration',
        'Get-WindowsEditionContext',
        'Set-EngineLogCallback',
        'Reset-EngineSessionState',
        'Get-EngineSessionSummary',
        'Write-EngineLog',
        'Initialize-RollbackSession',
        'Save-RollbackManifest',
        'Invoke-SessionRollback',
        'Get-RollbackSessionList',
        'Test-ProtectedAppxPackage',
        'Set-IdempotentRegistryValue',
        'Disable-IdempotentScheduledTask',
        'Set-IdempotentServiceState',
        'Set-PerUserServiceStartType',
        'Invoke-Stage1TelemetrySuppression',
        'Invoke-Stage2ShellDecoupling',
        'Invoke-Stage3UwpBloatRemoval',
        'Invoke-Stage4ServiceOptimization',
        'Invoke-Stage5VerificationReport',
        'Show-AuditReport',
        'Invoke-DefenderOptimization',
        'Restore-DefenderDefault'
    )

    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()

    PrivateData       = @{
        PSData = @{
            Tags       = @('Windows11', 'LTSC', 'Debloat', 'Privacy', 'Defender', 'Optimization')
            LicenseUri = 'https://github.com/ShiTmoZ/LTSC/blob/main/LICENSE'
            ProjectUri = 'https://github.com/ShiTmoZ/LTSC'
        }
    }
}
