@echo off
chcp 65001 >nul
setlocal EnableExtensions
cd /d "%~dp0"

echo ============================================================================
echo   INSTALADOR DE SINCRONIZACION AUTOMATICA DIARIA - WINDOWS TASK SCHEDULER
echo   Ejecuta la sincronizacion PNP automaticamente en 08:00, 14:00 y 20:00
echo   desde tu IP de Peru sin bloqueos del firewall del MININTER/PNP.
echo ============================================================================
echo.

set "SCRIPT_PATH=%~dp0sincronizar_pnp_ahora.bat"
set "TASK_CMD=cmd /c \"\"%SCRIPT_PATH%\" --silent\""

schtasks /create /tn "AlertaDesaparecidos_PNP_AutoSync_Manana" /tr "%TASK_CMD%" /sc daily /st 08:00 /f
if %ERRORLEVEL% NEQ 0 goto :err
schtasks /create /tn "AlertaDesaparecidos_PNP_AutoSync_Tarde"  /tr "%TASK_CMD%" /sc daily /st 14:00 /f
if %ERRORLEVEL% NEQ 0 goto :err
schtasks /create /tn "AlertaDesaparecidos_PNP_AutoSync_Noche"  /tr "%TASK_CMD%" /sc daily /st 20:00 /f
if %ERRORLEVEL% NEQ 0 goto :err

echo.
echo [EXITO] Se programaron las 3 sincronizaciones automaticas diarias: 08:00, 14:00 y 20:00.
echo Tu PC actualizara Firestore automaticamente en segundo plano sin abrir ventanas.
goto :done

:err
echo.
echo [AVISO] No se pudieron registrar todas las tareas programadas.

:done
if /I "%~1" NEQ "--silent" pause
