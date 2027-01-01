@echo off
rem Builds build\QoLRouter.dll (goes in Binaries\Win64\UserCode). Static CRT.
setlocal
set NoDefaultCurrentDirectoryInExePath=
call "C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
cd /d "%~dp0"
if not exist build mkdir build
cl /nologo /O2 /MT /W3 /EHsc /D_CRT_SECURE_NO_WARNINGS /LD qolrouter.cpp /Fobuild\ /link /OUT:build\QoLRouter.dll /IMPLIB:build\QoLRouter.lib /MACHINE:X64 user32.lib shell32.lib || exit /b 1
echo built QoLRouter.dll
