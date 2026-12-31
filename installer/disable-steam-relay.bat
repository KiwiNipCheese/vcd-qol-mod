@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0steam-relay.ps1" -Off %*
pause
