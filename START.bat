@echo off
cd /d "%~dp0"
pwsh.exe -NoProfile -File "%~dp0scripts\launch.ps1" -Mode UPLOAD
set "EXITCODE=%ERRORLEVEL%"
echo Exitcode: %EXITCODE%
pause
exit /b %EXITCODE%
