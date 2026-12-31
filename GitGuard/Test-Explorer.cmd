@echo off
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -File "%~dp0Session.ps1" -Mode Demo
if errorlevel 1 pause
