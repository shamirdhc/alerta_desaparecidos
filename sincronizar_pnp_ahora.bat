@echo off
chcp 65001 >nul
setlocal EnableExtensions
cd /d "%~dp0"

if not exist "tools\logs" mkdir "tools\logs"
set "LOG_FILE=%~dp0tools\logs\pnp_sync_last.log"

if /I "%~1" NEQ "--silent" (
    echo ============================================================================
    echo   SINCRONIZADOR OFICIAL PNP v7.0 - ALERTA DESAPARECIDOS
    echo   Delta-Sync + Auto-Remediation + Fotos HD + Notas de Alerta Storage
    echo ============================================================================
    echo.
)

if not exist "serviceAccountKey.json" (
    echo [AVISO] No se encontro serviceAccountKey.json. Usando tools\sync_incremental_pnp.py... > "%LOG_FILE%" 2>&1
    python tools\sync_incremental_pnp.py --origin=local_bat >> "%LOG_FILE%" 2>&1
    set "SYNC_RC=%ERRORLEVEL%"
) else (
    python scripts\sync_desaparecidos_pnp.py --mode=daily > "%LOG_FILE%" 2>&1
    set "SYNC_RC=%ERRORLEVEL%"
)

if /I "%~1" NEQ "--silent" (
    type "%LOG_FILE%"
    echo.
    if %SYNC_RC% EQU 0 (
        echo ============================================================================
        echo [EXITO] Base de datos y Notas de Alerta sincronizadas al 100%%.
        echo ============================================================================
    ) else (
        echo [ERROR] Hubo un problema al ejecutar la sincronizacion. Log en: %LOG_FILE%
    )
    pause
)

exit /b %SYNC_RC%
