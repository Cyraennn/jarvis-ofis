@echo off
title Jarvis Ofis
cd /d "%~dp0"
chcp 65001 >nul
where node >nul 2>nul
if errorlevel 1 (
  echo Node.js bulunamadi. https://nodejs.org adresinden kur.
  pause
  exit /b 1
)
node server.js --ac
if errorlevel 1 pause
