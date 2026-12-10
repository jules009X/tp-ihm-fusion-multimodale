@echo off
setlocal
cd /d "%~dp0"
set "PYTHONUTF8=1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0installation\bootstrap.ps1" %*
set "IHM_EXIT=%ERRORLEVEL%"
if not "%IHM_EXIT%"=="0" pause
exit /b %IHM_EXIT%
