@echo off
setlocal EnableExtensions DisableDelayedExpansion
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\..\res\update\export_dolphindesk.ps1" -Edition lite -OutputDirectory "%~dp0."
set "exportExitCode=%ERRORLEVEL%"
echo.
if not "%exportExitCode%"=="0" echo Lite export failed. Check the error above and build.log.
pause
exit /b %exportExitCode%
