@echo off
rem Builds build\QoLNetStats.dll (goes in Binaries\Win64\UserCode). Static CRT.
setlocal
set NoDefaultCurrentDirectoryInExePath=
call "C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
cd /d "%~dp0"
if not exist build mkdir build
cl /nologo /O2 /MT /W4 /GS /DNDEBUG /D_CRT_SECURE_NO_WARNINGS /LD qolnetstats.cpp /Fobuild\ /link /OUT:build\QoLNetStats.dll /IMPLIB:build\QoLNetStats.lib /MACHINE:X64 shell32.lib || exit /b 1
echo built build\QoLNetStats.dll
