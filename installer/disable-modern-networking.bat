@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0modern-networking.ps1" -Off %*
pause
