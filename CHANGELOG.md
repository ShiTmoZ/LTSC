# Changelog

All notable changes to this project are documented in this file.

## [2.0.0] - 2026-12-17

### Added
- **Modular Core Engine (`src/LTSC.Core.psd1` / `src/LTSC.Core.psm1`)**: Extracted all transformation, rollback, verification, and Defender logic into a reusable PowerShell module ready for both CLI and upcoming GUI integration.
- **Manifest-Based Rollback (`rollback-manifest.json`)**: Tracks newly created registry keys/values (to delete them cleanly on rollback), exact prior registry types/values, original service startup types (including `DelayedAutostart` and running state), disabled scheduled tasks, Defender baseline values, and removed AppX packages.
- **Granular CLI Options**: Added `-Stages`, `-KeepXbox`, `-KeepWidgets`, `-KeepCopilot`, `-SkipProvisionedRemoval`, `-TaskbarSearchMode`, `-IncludeDefender`, `-DefenderProfile`, and `-RollbackSession` to `LTSC-Transform.ps1`.
- **Defender Profiles & Restoration**: Added `Balanced` (zero security reduction) and `Minimal` profiles, Tamper Protection detection, parameter availability checks, post-apply readback verification, and `-RestoreDefaults` in `Set-MinimalDefender.ps1`.
- **Windows 11 24H2+ Support**: Added `Microsoft.Copilot` AppX removal (unless `-KeepCopilot`) and `WindowsAI` / Recall policy suppression.
- **Quality & CI**: Added `LICENSE` (MIT), `PSScriptAnalyzerSettings.psd1`, Pester v5 test suite (`tests/LTSC.Core.Tests.ps1`), and GitHub Actions CI running on both Windows PowerShell 5.1 and PowerShell 7+.

### Fixed
- Fixed `Set-MpPreference -QuickScanIncludeExclusions $false` type cast failure by passing `'Disabled'` (`QuickScanIncludeExclusionsType` enum).
- Fixed false `[SUCCESS]` exit in `Set-MinimalDefender.ps1` when `Set-MpPreference` failed.
- Fixed lazy backup initialization so `-WhatIf` dry-runs and quitting the interactive menu create zero backup folders or files.
- Fixed `Invoke-Rollback.ps1` hardcoded `SysMain` bug and added the 5 previously unbacked registry paths.
- Fixed Stage 3 protected AppX check to validate actual matched package names via regex, and cached `Get-AppxPackage` / `Get-AppxProvisionedPackage` queries once outside the loop.
- Fixed `BcastDVRUserService` per-user template service handling via registry `Start` value + instance stop.
- Replaced misleading `[System.GC]::Collect()` RAM delta check in Stage 5 with real policy compliance verification.

## [1.0.0] - 2026-10-19

### Added
- Initial release of `LTSC-Transform.ps1`, `Set-MinimalDefender.ps1`, and `README.md`.
