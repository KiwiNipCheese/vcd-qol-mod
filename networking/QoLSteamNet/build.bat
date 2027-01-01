@echo off
rem Builds build\steam_api64.dll (QoLSteamNet). Static CRT (/MT) so players need no extra runtime.
setlocal
set NoDefaultCurrentDirectoryInExePath=
call "C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
cd /d "%~dp0"
if not exist build mkdir build
cl /nologo /O2 /MT /EHsc /W4 /GS /DNDEBUG /D_CRT_SECURE_NO_WARNINGS /LD qolsteamnet.cpp /Fobuild\ /Fdbuild\ /link /DEF:steam_api64.def /OUT:build\steam_api64.dll /IMPLIB:build\steam_api64.lib /MACHINE:X64 || exit /b 1
echo built build\steam_api64.dll
