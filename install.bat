@echo off
cd /d "%~dp0"
if exist "%LocalAppData%\Programs\Python\Python313\python.exe" set "PYTHON=%LocalAppData%\Programs\Python\Python313\python.exe"
where py >nul 2>nul && set "PYTHON=py"
if not defined PYTHON where python >nul 2>nul && set "PYTHON=python"
if not defined PYTHON (
  echo Python is not installed or is not on PATH.
  echo Install it from https://www.python.org/downloads/windows/
  echo During installation, select "Add python.exe to PATH".
  pause
  exit /b 1
)
%PYTHON% -m pip install -r requirements.txt
echo.
if errorlevel 1 (
  echo Installation failed. Review the message above.
) else (
  echo Installation complete.
)
pause
