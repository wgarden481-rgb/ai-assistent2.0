@echo off
setlocal
cd /d "%~dp0"
title VANTA - Local Assistant
powershell.exe -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0server.ps1" %*
if errorlevel 1 (
  echo.
  echo VANTA could not start. See the message above.
  pause
)
