@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0pinned-probe.ps1" -Action ListCaptures %*
exit /b %ERRORLEVEL%
