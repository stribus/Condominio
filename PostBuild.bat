@echo off
REM ============================================================
REM Pos-build do pcondominios: copia a libpq (cliente PostgreSQL
REM x64) e as DLLs de que ela depende para a pasta de saida.
REM Uso: PostBuild.bat [Win64] [Debug|Release]
REM Origem: %PG_BIN% ou C:\Program Files\PostgreSQL\17\bin
REM O config.ini nao e copiado: em Debug o app usa o da raiz.
REM ============================================================

setlocal

set PLATFORM=%~1
set CONFIG=%~2
if "%PLATFORM%"=="" set PLATFORM=Win64
if "%CONFIG%"=="" set CONFIG=Debug
if "%PG_BIN%"=="" set PG_BIN=C:\Program Files\PostgreSQL\17\bin

set OUTPUT_DIR=%~dp0%PLATFORM%\%CONFIG%

if /I not "%PLATFORM%"=="Win64" (
    echo ERRO: so ha libpq x64; compile em Win64.
    exit /b 1
)

echo Pos-build: libpq de "%PG_BIN%" para "%OUTPUT_DIR%"
if not exist "%OUTPUT_DIR%" mkdir "%OUTPUT_DIR%"

set FALHOU=0
for %%F in (libpq.dll libssl-3-x64.dll libcrypto-3-x64.dll libintl-9.dll libiconv-2.dll zlib1.dll) do (
    copy /Y "%PG_BIN%\%%F" "%OUTPUT_DIR%" >nul 2>&1
    if errorlevel 1 (
        echo ERRO: %%F nao encontrado em %PG_BIN%
        set FALHOU=1
    )
)

endlocal & exit /b %FALHOU%
