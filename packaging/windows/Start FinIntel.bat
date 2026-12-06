@echo off
setlocal
cd /d "%~dp0"
if not exist "data" mkdir "data"
if not exist "backups" mkdir "backups"
if not exist "logs" mkdir "logs"
title FinIntel - single user
echo Starting FinIntel...
echo.
runtime\python.exe scripts\run_offline.py %*
if errorlevel 1 (
  echo.
  echo FinIntel stopped with an error. The message above and logs\finintel.log
  echo contain the details. Press any key to close.
  pause >nul
)
