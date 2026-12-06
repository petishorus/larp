@echo off
rem LARP one-click installer (decision 0017, step 7): double-click this file.
rem It runs box\windows\install.ps1 (options: see the top of that file).
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0box\windows\install.ps1" %*
echo.
pause
