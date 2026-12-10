@echo off
setlocal
cd /d "%~dp0"
if not exist ".venv\Scripts\python.exe" goto missing
set "HF_HUB_OFFLINE=1"
set "PYTHONUTF8=1"
set "HF_HOME=%CD%\models\.hub"
".venv\Scripts\python.exe" -u app.py %*
if errorlevel 1 pause
exit /b
:missing
echo Executer installer.bat avant le premier lancement.
pause
exit /b 1
