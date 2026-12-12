@echo off
rem LibreTV tray launcher - start in system tray (no window)
cd /d "%~dp0"
wscript.exe "%~dp0tray-LibreTV.vbs"
exit /b 0