@echo off
rem Nakaniwa installer: double-click this file. It opens Nakaniwa Setup, the installer's window
rem (box\windows\Setup.cs, built here in a few seconds by build-setup.ps1), which runs
rem box\windows\install.ps1. With options (see the top of install.ps1), or if the window cannot be
rem built, install.ps1 runs in this console instead, as before.
if not "%~1"=="" goto console
echo Opening Nakaniwa Setup...
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0box\windows\build-setup.ps1" -Run
if not errorlevel 1 exit /b 0
echo.
echo Nakaniwa Setup could not be built: installing in this window instead.
:console
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0box\windows\install.ps1" %*
echo.
pause
