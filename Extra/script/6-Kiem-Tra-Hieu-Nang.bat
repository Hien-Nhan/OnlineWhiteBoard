@echo off
setlocal
chcp 65001 >nul
title Whiteboard - Kiem tra hieu nang
call :check_dotnet || exit /b 1

for %%I in ("%~dp0..\..\code\WhiteboardStressTest") do set "ST=%%~fI"
for %%I in ("%~dp0..\..") do set "ROOT=%%~fI"
set "CSV=%ROOT%\Extra\stress-results.csv"

:menu
cls
echo ============================================================
echo   KIEM TRA HIEU NANG (Stress test)
echo ============================================================
echo   Server PHAI dang chay (Whiteboard.bat muc 1).
echo   Dong cac Client khac va chay Server ban Release de so lieu dung.
echo.
echo   1. PT_01  Do tre co ban        : 2 client x 10 goi/giay x 60 giay
echo   2. PT_02  Tai vua              : 5 client x 30 goi/giay x 60 giay
echo   3. PT_03  Tai cao              : 20 client x 30 goi/giay x 60 giay
echo   4. PT_04  Tim nguong chiu tai  : 10 den 100 client, moi muc 30 giay
echo   5. PT_05  Phat lai lich su lon : nap 5000 net vao phong PERF5000
echo   6. PT_06  Chay lien tuc        : 5 client x 10 goi/giay x 30 PHUT
echo   7. PT_07  Vao/ra lien tuc      : 100 lan
echo   8. PT_08  Tai nen cho Client that (nhap ma phong cua ban)
echo   9. Tu nhap tham so
echo   0. Thoat
echo.
set "C="
set /p C=Chon (0-9):
if "%C%"=="0" exit /b 0
set "ARGS="
if "%C%"=="1" set "ARGS=--scenario load --clients 2 --rate 10 --duration 60"
if "%C%"=="2" set "ARGS=--scenario load --clients 5 --rate 30 --duration 60"
if "%C%"=="3" set "ARGS=--scenario load --clients 20 --rate 30 --duration 60 --p95 500 --max-loss 0.5"
if "%C%"=="4" set "ARGS=SWEEP"
if "%C%"=="5" set "ARGS=--scenario history --count 5000 --room PERF5000 --keep"
if "%C%"=="6" set "ARGS=--scenario load --clients 5 --rate 10 --duration 1800 --p95 500"
if "%C%"=="7" set "ARGS=--scenario churn --cycles 100"
if "%C%"=="8" goto custom_room
if "%C%"=="9" goto custom
if not defined ARGS goto menu
goto ask

:custom_room
set "ROOM="
set /p ROOM=Nhap ma phong ma Client that dang o trong:
if not defined ROOM goto menu
set "ARGS=--scenario load --clients 4 --rate 30 --duration 60 --room %ROOM%"
goto ask

:custom
echo Vi du: --scenario load --clients 10 --rate 30 --duration 30
set "ARGS="
set /p ARGS=Nhap tham so:
if not defined ARGS goto menu
goto ask

:ask
set "HOST="
set /p HOST=Dia chi Server (Enter = 127.0.0.1):
if not defined HOST set "HOST=127.0.0.1"
set "PORT="
set /p PORT=Cong (Enter = 8888):
if not defined PORT set "PORT=8888"

rem Neu Server chay cung may thi tu tim PID de do CPU/RAM cua Server
set "SPID="
if "%HOST%"=="127.0.0.1" (
  for /f "tokens=2" %%p in ('tasklist /fi "imagename eq WhiteboardServer.exe" /nh 2^>nul ^| findstr /i "WhiteboardServer"') do set "SPID=%%p"
)
set "EXTRA="
if defined SPID (
  set "EXTRA=--server-pid %SPID%"
  echo Phat hien Server dang chay, PID %SPID%: se do CPU va RAM cua Server.
)
echo.
echo Dang chay... Nhan Ctrl+C de dung. Lan dau co the mat vai chuc giay de bien dich.
echo.

if "%ARGS%"=="SWEEP" goto sweep
dotnet run -c Release --project "%ST%" -- %ARGS% --host %HOST% --port %PORT% %EXTRA% --csv "%CSV%"
goto done

:sweep
for %%N in (10 20 40 60 80 100) do (
  echo.
  echo ===== %%N client =====
  dotnet run -c Release --project "%ST%" -- --scenario load --clients %%N --rate 30 --duration 30 --p95 500 --max-loss 0.5 --host %HOST% --port %PORT% %EXTRA% --csv "%CSV%"
)

:done
echo.
echo Ket qua duoc ghi them vao: %CSV%
echo Chep cac so lieu vao sheet Hieu_Nang trong Extra\Whiteboard_System_Test_Cases.xlsx
echo.
pause
goto menu

:check_dotnet
where dotnet >nul 2>&1
if errorlevel 1 (
  echo.
  echo [LOI] Chua cai .NET SDK. Hay cai .NET SDK 10 tai: https://dotnet.microsoft.com/download
  pause
  exit /b 1
)
exit /b 0
