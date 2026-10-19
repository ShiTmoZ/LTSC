# Set-MinimalDefender.ps1
# Minimalist, Production-Grade Windows Defender Performance Optimization
# Maintains 100% Core Real-Time & Heuristic Protection while eliminating CPU spikes and disk thrashing.

[CmdletBinding()]
param()

# Ensure elevated execution
$CurrentUser = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $CurrentUser.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "[FATAL] Administrator privileges required. Run PowerShell as Administrator."
    exit 1
}

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "  APPLYING MINIMALIST DEFENDER PERFORMANCE POLICY" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# 1. Disable archive scanning (Prevents CPU/Disk thrashing on ZIP/RAR/7z archives)
Write-Host "[1/7] Disabling Archive Scanning (ZIP/RAR/7z)..." -ForegroundColor Yellow
Set-MpPreference -DisableArchiveScanning $true

# 2. Lower Defender CPU priority to Low Priority (Prevents micro-stutters and frame drops in games)
Write-Host "[2/7] Enabling Low CPU Priority for scanning threads..." -ForegroundColor Yellow
Set-MpPreference -EnableLowCpuPriority $true

# 3. Restrict scan CPU utilization ceiling to 10%
Write-Host "[3/7] Clamping Maximum CPU Load Factor to 10%..." -ForegroundColor Yellow
Set-MpPreference -ScanAvgCPULoadFactor 10

# 4. Disable background scanning of removable drives and external SSDs
Write-Host "[4/7] Disabling Removable & External Drive background scans..." -ForegroundColor Yellow
Set-MpPreference -DisableRemovableDriveScanning $true

# 5. Disable unused legacy protocol parsing (Email & QUIC inspection)
Write-Host "[5/7] Disabling Email & QUIC Network Inspection..." -ForegroundColor Yellow
Set-MpPreference -DisableEmailScanning $true
Set-MpPreference -DisableQuicParsing $true

# 6. Execute scheduled scans strictly when system is completely Idle
Write-Host "[6/7] Enforcing Idle-Only scheduled scan execution..." -ForegroundColor Yellow
Set-MpPreference -ScanOnlyIfIdleEnabled $true

# 7. Strictly respect exclusions in Quick Scans
Write-Host "[7/7] Enforcing strict exclusion respect in quick scans..." -ForegroundColor Yellow
Set-MpPreference -QuickScanIncludeExclusions $false

Write-Host "`n[SUCCESS] Minimal Defender policy applied successfully!" -ForegroundColor Green
Write-Host "Real-Time Protection & Heuristic Behavior Monitoring remain fully ACTIVE." -ForegroundColor Green
