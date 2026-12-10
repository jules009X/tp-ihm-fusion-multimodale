@echo off
setlocal
cd /d "%~dp0.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%CD%\installation\bootstrap.ps1" --tp6 %*
set "TP6_EXIT=%ERRORLEVEL%"
if not "%TP6_EXIT%"=="0" pause
exit /b %TP6_EXIT%
