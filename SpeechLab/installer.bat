@echo off
setlocal
cd /d "%~dp0"
if exist ".venv\Scripts\python.exe" goto dependencies
py -3.11 -m venv .venv
if errorlevel 1 goto failed
:dependencies
".venv\Scripts\python.exe" -c "import sys, tkinter; assert sys.version_info[:2] == (3, 11), 'Python 3.11 requis'"
if errorlevel 1 goto failed
set "PIP_CACHE_DIR=%CD%\.uv-cache\pip"
set "PIP_DISABLE_PIP_VERSION_CHECK=1"
".venv\Scripts\python.exe" -m pip install -r requirements.txt
if errorlevel 1 goto failed
set "HF_HOME=%CD%\models\.hub"
".venv\Scripts\python.exe" app.py --download
if errorlevel 1 goto failed
echo Installation terminee. Lancer lancer.bat
pause
exit /b 0
:failed
echo Echec. Installer Python 3.11 x64 avec Tcl/Tk depuis python.org.
echo Si CTranslate2 le demande, installer le runtime Visual C++ x64.
pause
exit /b 1
