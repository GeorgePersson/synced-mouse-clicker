@echo off
cd /d "%~dp0"
if exist "%LocalAppData%\Programs\Python\Python313\python.exe" set "PYTHON=%LocalAppData%\Programs\Python\Python313\python.exe"
where py >nul 2>nul && set "PYTHON=py"
if not defined PYTHON where python >nul 2>nul && set "PYTHON=python"
if not defined PYTHON (
  echo Python is not installed. Run install.bat first.
  pause
  exit /b 1
)
echo Paste the shared UTC timestamp, for example 2026-07-22T10:30:00Z
set /p "START_TIME=Start time: "
if not defined START_TIME (
  echo No timestamp entered.
  pause
  exit /b 1
)
%PYTHON% synced_clicker.py --start "%START_TIME%" --interval 6
echo.
pause
