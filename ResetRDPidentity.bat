@echo off
setlocal enabledelayedexpansion

:: ------------------------------------------------------------
:: Reset-RDPIdentity.bat
:: Regenerates RDP client identity on a cloned Windows machine.
:: ------------------------------------------------------------

:: Timestamp
for /f "tokens=1-3 delims=/ " %%a in ("%date%") do (
    set mm=%%a
    set dd=%%b
    set yyyy=%%c
)
for /f "tokens=1-3 delims=:." %%a in ("%time%") do (
    set hh=%%a
    set nn=%%b
    set ss=%%c
)
set timestamp=%yyyy%%mm%%dd%-%hh%%nn%%ss%

:: Log file
set log=%ProgramData%\RDPIdentityReset-%timestamp%.log

echo === Starting RDP Identity Reset === > "%log%"
echo Log: %log%
echo.

:: Backup directory
set backup=%ProgramData%\RDPIdentityBackup-%timestamp%
mkdir "%backup%" >nul 2>&1

call :log "Backup directory: %backup%"

:: ------------------------------------------------------------
:: Backup registry keys
:: ------------------------------------------------------------

set keys=^
HKLM\SOFTWARE\Microsoft\Terminal Server Client ^
HKCU\Software\Microsoft\Terminal Server Client ^
HKLM\SOFTWARE\Microsoft\MSLicensing

for %%K in (%keys%) do (
    set safe=%%K
    set safe=!safe:\=_!
    set safe=!safe::=!
    reg export "%%K" "%backup%\!safe!.reg" /y >nul 2>&1
    if !errorlevel! equ 0 (
        call :log "Backed up: %%K"
    ) else (
        call :log "Key missing (no backup): %%K"
    )
)

:: ------------------------------------------------------------
:: Clear MachineKeys (RDP certificates)
:: ------------------------------------------------------------

set mk=C:\ProgramData\Microsoft\Crypto\RSA\MachineKeys

if exist "%mk%" (
    call :log "Clearing MachineKeys..."
    del /f /q "%mk%\*" >nul 2>&1
    call :log "MachineKeys cleared."
) else (
    call :log "MachineKeys folder not found — skipping."
)

:: ------------------------------------------------------------
:: Delete Terminal Services Client keys
:: ------------------------------------------------------------

reg delete "HKLM\SOFTWARE\Microsoft\Terminal Server Client" /f >nul 2>&1
if %errorlevel%==0 (call :log "Deleted HKLM TS Client key.") else (call :log "HKLM TS Client key missing.")

reg delete "HKCU\Software\Microsoft\Terminal Server Client" /f >nul 2>&1
if %errorlevel%==0 (call :log "Deleted HKCU TS Client key.") else (call :log "HKCU TS Client key missing.")

:: ------------------------------------------------------------
:: Delete MSLicensing GUID
:: ------------------------------------------------------------

reg delete "HKLM\SOFTWARE\Microsoft\MSLicensing" /f >nul 2>&1
if %errorlevel%==0 (call :log "Deleted MSLicensing GUID.") else (call :log "MSLicensing key missing.")

:: ------------------------------------------------------------
:: Completion
:: ------------------------------------------------------------

call :log "RDP identity reset complete."
call :log "A reboot is required for regeneration."

echo.
echo Log saved to: %log%
echo.

choice /m "Reboot now"
if errorlevel 2 (
    call :log "Reboot skipped by user."
    goto :eof
)

call :log "Rebooting system..."
shutdown /r /t 3
goto :eof

:: ------------------------------------------------------------
:: Logging function
:: ------------------------------------------------------------
:log
echo [%date% %time%] %~1 >> "%log%"
echo %~1
goto :eof
