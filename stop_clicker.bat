@echo off
cd /d "%~dp0"
type nul > stop.flag
echo Stop signal sent. The clicker will stop before the next click.
timeout /t 2 /nobreak >nul
