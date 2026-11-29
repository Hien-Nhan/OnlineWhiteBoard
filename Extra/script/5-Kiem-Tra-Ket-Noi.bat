@echo off
setlocal
chcp 65001 >nul
title Whiteboard - Kiem tra ket noi

:menu
cls
echo ============================================================
echo   KIEM TRA KET NOI (khi may khac khong vao duoc Server)
echo ============================================================
echo.
echo   1. Kiem tra tren may SERVER
echo   2. Kiem tra tu may CLIENT
echo   0. Thoat
echo.
set "C="
set /p C=Chon (0-2):
if "%C%"=="1" goto server
if "%C%"=="2" goto client
if "%C%"=="0" exit /b 0
goto menu

:server
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Kiem-Tra-Ket-Noi.ps1" -Mode Server
echo.
pause
goto menu

:client
set "IP="
set /p IP=Nhap IP cua may Server (vi du 192.168.1.25):
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Kiem-Tra-Ket-Noi.ps1" -Mode Client -ServerIP "%IP%"
echo.
pause
goto menu
