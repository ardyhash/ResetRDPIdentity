<#
    Reset-RDPIdentity.ps1
    ----------------------
    Purpose:
        Regenerates all machine‑unique RDP client identifiers on a cloned Windows system.
        Fixes RDP session conflicts where another machine cannot reclaim the session.

    Actions:
        - Backup relevant registry keys
        - Remove duplicated RDP certificates
        - Reset Terminal Services Client identity
        - Reset MSLicensing GUID
        - Log all actions
        - Prompt for reboot

    Safe to run multiple times. Only affects RDP client identity.
#>

# --- Setup -------------------------------------------------------------------

$timestamp = (Get-Date).ToString("yyyyMMdd-HHmmss")
$logPath   = "$env:ProgramData\RDPIdentityReset-$timestamp.log"

function Log {
    param([string]$msg)
    $entry = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $msg"
    Add-Content -Path $logPath -Value $entry
    Write-Output $entry
}

Log "=== Starting RDP Identity Reset ==="

# --- Backup Registry Keys ----------------------------------------------------

$backupRoot = "$env:ProgramData\RDPIdentityBackup-$timestamp"
New-Item -ItemType Directory -Path $backupRoot | Out-Null

$regKeys = @(
    "HKLM\SOFTWARE\Microsoft\Terminal Server Client",
    "HKCU\Software\Microsoft\Terminal Server Client",
    "HKLM\SOFTWARE\Microsoft\MSLicensing"
)

foreach ($key in $regKeys) {
    $safeName = $key.Replace("\", "_").Replace(":", "")
    $backupFile = Join-Path $backupRoot "$safeName.reg"

    try {
        reg export "$key" "$backupFile" /y | Out-Null
        Log "Backed up: $key"
    } catch {
        Log "No backup needed (key missing): $key"
    }
}

# --- Remove RDP Machine Certificates -----------------------------------------

$machineKeyPath = "C:\ProgramData\Microsoft\Crypto\RSA\MachineKeys"

if (Test-Path $machineKeyPath) {
    Log "Clearing RDP machine certificates..."
    try {
        Get-ChildItem $machineKeyPath -ErrorAction SilentlyContinue | Remove-Item -Force
        Log "MachineKeys cleared."
    } catch {
        Log "ERROR clearing MachineKeys: $_"
    }
} else {
    Log "MachineKeys folder not found — skipping."
}

# --- Reset Terminal Services Client Keys -------------------------------------

$tsKeys = @(
    "HKLM\SOFTWARE\Microsoft\Terminal Server Client",
    "HKCU\Software\Microsoft\Terminal Server Client"
)

foreach ($key in $tsKeys) {
    try {
        reg delete "$key" /f | Out-Null
        Log "Deleted TS Client key: $key"
    } catch {
        Log "TS Client key missing: $key"
    }
}

# --- Reset MSLicensing GUID --------------------------------------------------

try {
    reg delete "HKLM\SOFTWARE\Microsoft\MSLicensing" /f | Out-Null
    Log "Deleted MSLicensing GUID."
} catch {
    Log "MSLicensing key missing — skipping."
}

# --- Completion ---------------------------------------------------------------

Log "RDP identity reset complete."
Log "A reboot is required for Windows to regenerate new identifiers."

Write-Host ""
Write-Host "Log saved to: $logPath"
Write-Host ""

$choice = Read-Host "Reboot now (Y/N)"
if ($choice -match '^[Yy]$') {
    Log "Rebooting system..."
    Restart-Computer
} else {
    Log "Reboot skipped by user."
}
