@echo off
rem AIE210006.02 CPU project: run the public tests (double-click or run from cmd)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_tests.ps1" %*
set RC=%ERRORLEVEL%
echo.
pause
exit /b %RC%
