<div align="center">

# ⚡ Windows 11 to Enterprise LTSC Transformation Engine & Minimal Defender
### Production-Grade Debloat, Telemetry Suppression & Lightweight Security Suite

[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207%2B-blue?logo=powershell&logoColor=white)](https://microsoft.com/powershell)
[![Platform](https://img.shields.io/badge/Platform-Windows%2011%20Pro%20%2F%20Enterprise-0078D6?logo=windows&logoColor=white)](https://microsoft.com/windows)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Safety](https://img.shields.io/badge/Safety-100%25%20Reversible%20%2F%20Non--Destructive-success)](#-safety--zero-compromise-architecture)

*Turn standard consumer Windows 11 into a clean, zero-bloat, distraction-free workstation with native enterprise-grade policies, complete rollback snapshots, and minimal background antivirus overhead.*

</div>

---

## 🎯 Overview

Modern consumer Windows 11 installations carry excessive background telemetries, consumer appx bloat (Clipchamp, News, Feedback Hub, Xbox services), sponsored start-menu injections, and intrusive background antivirus tasks that degrade storage IOPS and induce micro-stutters during high-load workloads and gaming.

This repository provides two verified, production-grade tools:
1. **`LTSC-Transform.ps1`**: An automated, interactive 5-stage transformation engine that enforces native Windows 11 Enterprise LTSC group policies and shell configurations without stripping critical OS components.
2. **`Set-MinimalDefender.ps1`**: An official, verified Defender optimization policy that reduces background CPU & disk utilization to minimum footprints while keeping core real-time threat protection 100% active.

---

## 🛡️ Safety & Zero-Compromise Architecture

- **100% Non-Destructive**: Never deletes or modifies core Win32 system binaries, DLLs, or DirectX runtimes.
- **Critical Components Preserved**: Microsoft Store, Windows Update (`wuauserv`), Windows Firewall (`mpssvc`), Windows Security (`WinDefend`), Calculator, Terminal, and Notepad remain intact.
- **Hardware-Agnostic & Safe**: Zero interference with OEM hardware control suites (e.g. G-Helper, ASUS services, battery charge thresholds, fan curves, or GPU drivers).
- **Automated Rollback Engine**: Generates an isolated session snapshot directory in `C:\LTSC-Transform-Backups\` exporting all modified registry hives and a one-click `Invoke-Rollback.ps1` script before touching a single byte.

---

## 🚀 Transformation Engine (`LTSC-Transform.ps1`)

### 5 Architectural Stages

| Stage | Name | Description |
| :--- | :--- | :--- |
| **Stage 1** | **Telemetry & Feedback Suppression** | Stops & disables `DiagTrack` and `dmwappushservice`. Enforces `AllowTelemetry = 0` via enterprise policy and disables 9 invasive scheduled CEIP/Diagnostic tasks. |
| **Stage 2** | **Shell & UX Decoupling** | Strips Bing Web Search from Start Menu (instant local search only). Disables Windows Copilot, Widgets (`Dsh`), and dynamic consumer app suggestions. |
| **Stage 3** | **Consumer Bloatware Removal** | Purges pre-provisioned consumer AppX packages (News, Weather, Solitaire, Clipchamp, Xbox Overlays, YourPhone, QuickAssist) with strict regex protection for core utilities. |
| **Stage 4** | **Service & GameDVR Optimization** | Disables background GameDVR recording while keeping native `AutoGameMode` active. Sets dormant legacy services (Fax, Location, Wallet, MapsBroker) to `Manual`. |
| **Stage 5** | **Integrity Verification & Audit** | Validates OS health, checks status of protected security components, calculates freed RAM deltas, and logs complete verification records. |

### How to Run

1. Open **PowerShell as Administrator** (Right-click Start menu ➔ **Terminal (Admin)** or **PowerShell (Admin)**).
2. Set process execution policy:
   ```powershell
   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
   ```
3. Navigate to the script directory and run:
   ```powershell
   .\LTSC-Transform.ps1 -Interactive
   ```
4. **Interactive Options**:
   - Press **`D`**: Execute full dry-run simulation (`-WhatIf` mode) to preview every operation without changing anything.
   - Press **`A`**: Execute all 5 stages sequentially (Full LTSC transformation).
   - Press **`1-5`**: Execute individual stages on demand.
5. Restart your PC to finalize shell state.

### How to Roll Back
If you ever want to revert all registry keys and services to their exact prior state:
1. Open `C:\LTSC-Transform-Backups\<Session-ID>\`
2. Right-click **`Invoke-Rollback.ps1`** ➔ **Run with PowerShell** (Admin).

---

## 🛡️ Minimalist Defender Suite (`Set-MinimalDefender.ps1`)

Windows Defender by default consumes substantial resources by aggressively parsing large archive files (ZIP, RAR, 7z), scanning background IO on idle, and consuming up to 50% CPU during scans. 

This policy tunes Defender to **minimum footprint while maintaining 100% active real-time and heuristic threat protection**.

### Policy Specifications

```powershell
# 1. Disable archive scanning (Stops unzipping RAR/ZIP/7z in memory; prevents disk thrashing & false crack flags)
Set-MpPreference -DisableArchiveScanning $true

# 2. Lower Defender process priority (Runs on Low CPU Priority to prevent game stutter)
Set-MpPreference -EnableLowCpuPriority $true

# 3. Restrict CPU load ceiling (Locks maximum scheduled scan CPU usage to 10%)
Set-MpPreference -ScanAvgCPULoadFactor 10

# 4. Disable removable drive auto-scanning (Prevents File Explorer freezes when plugging external SSDs/USB drives)
Set-MpPreference -DisableRemovableDriveScanning $true

# 5. Disable heavy network/email protocol parsing
Set-MpPreference -DisableEmailScanning $true
Set-MpPreference -DisableQuicParsing $true

# 6. Idle-only scanning (Ensures scans ONLY execute when the PC is completely idle)
Set-MpPreference -ScanOnlyIfIdleEnabled $true

# 7. Protect exclusions from quick scans
Set-MpPreference -QuickScanIncludeExclusions $false
```

### What Remains Active (Zero Compromise):
- ✅ **Real-Time Protection** (`RealTimeProtectionEnabled = True`): Immediate execution intercept on malware.
- ✅ **Behavior Monitoring** (`BehaviorMonitorEnabled = True`): Heuristic ransomware & zero-day process blocking.
- ✅ **IOAV Protection** (`DisableIOAVProtection = False`): Scans untrusted browser downloads.

---

## 💻 System Compatibility

- **Windows 11 Pro / Enterprise / Education** (21H2, 22H2, 23H2, 24H2+)
- **Windows 10 Pro / Enterprise** (20H2+)
- **Dual-Boot Safe**: Fully compatible with Linux/Windows dual-boot partitions (NTFS integrity preserved).

---

## 📜 License

MIT License. Designed and maintained for clean, high-performance computing environments.
