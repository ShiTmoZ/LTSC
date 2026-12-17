<div align="center">

# Windows 11 to Enterprise LTSC Transformation Engine & Defender Suite

### Modular, Manifest-Reversible Debloat, Telemetry Suppression & Performance Tuning

[![CI](https://github.com/ShiTmoZ/LTSC/actions/workflows/ci.yml/badge.svg)](https://github.com/ShiTmoZ/LTSC/actions/workflows/ci.yml)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207%2B-blue?logo=powershell&logoColor=white)](https://microsoft.com/powershell)
[![Platform](https://img.shields.io/badge/Platform-Windows%2011%2022H2%20--%2024H2%2B-0078D6?logo=windows&logoColor=white)](https://microsoft.com/windows)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

*Turn consumer Windows 11 into a clean, distraction-free workstation using native Group Policy registry settings, an isolated manifest-based rollback engine, and configurable Windows Defender performance profiles.*

</div>

---

## Overview

This repository provides a modular PowerShell core engine and two CLI entrypoints designed to strip consumer clutter without breaking core Windows capabilities:

1. **`src/LTSC.Core.psd1` & `src/LTSC.Core.psm1`**: Reusable PowerShell engine containing all configuration catalogs, idempotent OS primitives, manifest rollback logic, audit reporting, and Defender tuning (structured for both CLI and upcoming GUI frontends).
2. **`LTSC-Transform.ps1`**: Interactive and flag-driven 5-stage transformation engine covering telemetry, shell decoupling (Bing Search, Widgets, Copilot/Recall AI, ContentDeliveryManager), consumer AppX removal, background service optimization, and policy compliance verification.
3. **`Set-MinimalDefender.ps1`**: Configurable Windows Defender performance tuner with `Balanced` and `Minimal` profiles, Tamper Protection checks, `-WhatIf` support, and `-RestoreDefaults`.

---

## Safety & Architecture Guarantees

- **Critical OS Components Preserved**: Windows Update (`wuauserv`), Windows Defender (`WinDefend`), Windows Firewall (`mpssvc`), `SecurityHealthService`, Microsoft Store, Terminal, Calculator, Notepad, Photos, `winget`, `VCLibs`, `UI.Xaml`, `WindowsAppRuntime`, and `AutoGameMode` remain intact.
- **Regex-Protected AppX Safety Guard**: Every matched installed and provisioned package name is tested against a strict regex allowlist before removal.
- **Lazy, Zero-Touch `-WhatIf` Dry-Run**: Running `-WhatIf` (or `[D]` in the interactive menu) makes zero registry/service edits and creates zero backup directories on disk.
- **Manifest-Based Rollback (`rollback-manifest.json` + `Invoke-Rollback.ps1`)**:
  - Automatically **deletes newly created registry keys/values** that did not exist before the run.
  - Restores exact original registry values and types (`DWord`, `QWord`, `String`, `Binary`, `MultiString`).
  - Restores exact original startup types (including `DelayedAutostart`) and running state for modified services.
  - Re-enables all disabled scheduled tasks and restores modified Defender preferences.
  - **Honest AppX limitation**: Removed/de-provisioned AppX packages (and `winget` removals) are logged in `rollback-manifest.json` for transparency, but cannot be automatically restored from local OS backups — reinstall any desired app via Microsoft Store or `winget install`.

---

## Transformation Stages (`LTSC-Transform.ps1`)

| Stage | Name | Scope |
| :--- | :--- | :--- |
| **Stage 1** | **Telemetry & Feedback Suppression** | Disables `DiagTrack` & `dmwappushservice`, sets `DataCollection` & `Siuf` policies, and disables 11 diagnostic/CEIP scheduled tasks. |
| **Stage 2** | **Shell & UX Decoupling** | Disables Bing web search, Widgets (`Dsh`, `TaskbarDa`), Copilot & Windows 11 24H2+ Recall/AI policies, and 16 `ContentDeliveryManager` ad/suggestion flags. |
| **Stage 3** | **Consumer AppX & DISM Removal** | Queries installed & provisioned packages once, strips consumer bloatware (including `Microsoft.Copilot`) with regex protection. Supports `-KeepXbox`, `-KeepWidgets`, `-KeepCopilot`, `-SkipProvisionedRemoval`. |
| **Stage 4** | **Service & GameDVR Optimization** | Disables background GameDVR capture while preserving `AutoGameMode`, sets non-essential services (and optionally Xbox services) to `Manual`, handles per-user `BcastDVRUserService` via template `Start` key, disables `RemoteRegistry`. |
| **Stage 5** | **Verification & Audit Report** | Audits protected security services, checks live registry policy compliance against expected values, and inspects tasks, services, Defender state, and session counters. |

> [!NOTE]
> **Windows 11 Pro vs Enterprise Behavior**: On Windows 11 Home and Pro editions, Windows internally enforces a minimum telemetry floor of `1` (*Required*) and ignores certain Enterprise-only `CloudContent` / `AllowTelemetry = 0` policies. The script still applies the standard policy keys cleanly and notes your edition in the Stage 1 log and Stage 5 audit.

### CLI Usage Examples

```powershell
# 1. Open PowerShell as Administrator and allow script execution for this process
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass

# 2. Preview everything without writing any files or changing OS state
.\LTSC-Transform.ps1 -WhatIf

# 3. Launch interactive menu (with live toggles for KeepXbox, KeepWidgets, KeepCopilot, DefenderProfile)
.\LTSC-Transform.ps1 -Interactive

# 4. Run full transform while keeping Xbox / PC Game Pass and applying Balanced Defender tuning
.\LTSC-Transform.ps1 -KeepXbox -IncludeDefender -DefenderProfile Balanced

# 5. Run only specific stages
.\LTSC-Transform.ps1 -Stages 1,2,5

# 6. Roll back a specific backup session
.\LTSC-Transform.ps1 -RollbackSession "C:\LTSC-Transform-Backups\Session-20261217-214500"
```

---

## Windows Defender Profiles (`Set-MinimalDefender.ps1`)

| Setting | `Balanced` (Zero Security Trade-off) | `Minimal` (Max CPU/IO Reduction) |
| :--- | :--- | :--- |
| `EnableLowCpuPriority` | `$true` | `$true` |
| `ScanAvgCPULoadFactor` | `15`% | `10`% |
| `ScanOnlyIfIdleEnabled` | `$true` | `$true` |
| `QuickScanIncludeExclusions` | `'Disabled'` | `'Disabled'` |
| `DisableArchiveScanning` | *Unchanged* (`$false`) | `$true` |
| `DisableRemovableDriveScanning` | *Unchanged* (`$false`) | `$true` |
| `DisableEmailScanning` | *Unchanged* (`$false`) | `$true` |
| `DisableQuicParsing` | *Unchanged* (`$false`) | `$true` |

> [!WARNING]
> **Security Trade-off**: The `Minimal` profile disables archive scanning (`ZIP`/`RAR`/`7z`), removable-drive background scanning, email scanning, and QUIC (HTTP/3) inspection to eliminate disk thrashing and micro-stutters. Use `-Profile Balanced` if you want zero reduction in Defender's scanning coverage, or selectively keep protections via `-KeepArchiveScanning` / `-KeepQuicParsing`. Note that **Tamper Protection** must be temporarily turned off in Windows Security if Windows blocks `Set-MpPreference` changes.

```powershell
# Preview Balanced profile
.\Set-MinimalDefender.ps1 -Profile Balanced -WhatIf

# Apply Minimal profile while keeping Archive and QUIC inspection active
.\Set-MinimalDefender.ps1 -Profile Minimal -KeepArchiveScanning -KeepQuicParsing

# Restore Microsoft default settings
.\Set-MinimalDefender.ps1 -RestoreDefaults
```

---

## Testing & CI

Every push and pull request to `main` runs GitHub Actions ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)) on `windows-latest`:
- **`PSScriptAnalyzer`** strict check (`Error` and `Warning` severities via `PSScriptAnalyzerSettings.psd1`)
- **`Pester v5`** test suite (`tests/LTSC.Core.Tests.ps1`) executed on **both Windows PowerShell 5.1 and PowerShell 7+**

```powershell
# Run locally (requires PSScriptAnalyzer and Pester >= 5.0.0)
Invoke-ScriptAnalyzer -Path . -Recurse -Settings ./PSScriptAnalyzerSettings.psd1
Invoke-Pester -Path ./tests/LTSC.Core.Tests.ps1 -Output Detailed
```

---

## License

Released under the [MIT License](LICENSE).
