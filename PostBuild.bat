@echo off
REM ============================================================
REM Script de Pos-Build para pcondominios
REM Copia artefatos do Firebird Embedded para pasta de saida
REM ============================================================

setlocal

REM Parametros passados pelo Delphi:
REM %1 = Plataforma (Win32, Win64)
REM %2 = Config (Debug, Release)

set PLATFORM=%~1
set CONFIG=%~2

if "%PLATFORM%"=="" set PLATFORM=Win32
if "%CONFIG%"=="" set CONFIG=Debug

set OUTPUT_DIR=%~dp0%PLATFORM%\%CONFIG%
set SOURCE_DIR=%~dp0
set EMBEDDED_DIR=%SOURCE_DIR%Fb3_0_embeded

echo.
echo ============================================================
echo Pos-Build: Copiando artefatos Firebird Embedded (Clean)
echo ============================================================
echo Plataforma: %PLATFORM%
echo Config: %CONFIG%
echo Destino: %OUTPUT_DIR%
echo.

REM Criar diretorio de destino se nao existir
if not exist "%OUTPUT_DIR%" (
    echo Criando diretorio: %OUTPUT_DIR%
    mkdir "%OUTPUT_DIR%"
)

REM Copiar DLLs essenciais da pasta embedded (x86)
echo Copiando DLLs...
copy /Y "%EMBEDDED_DIR%\fbclient.dll" "%OUTPUT_DIR%" >nul 2>&1
if errorlevel 1 echo AVISO: fbclient.dll nao encontrado em %EMBEDDED_DIR%
copy /Y "%EMBEDDED_DIR%\zlib1.dll" "%OUTPUT_DIR%" >nul 2>&1
if errorlevel 1 echo AVISO: zlib1.dll nao encontrado em %EMBEDDED_DIR%
copy /Y "%SOURCE_DIR%msvcp100.dll" "%OUTPUT_DIR%" >nul 2>&1
if errorlevel 1 echo AVISO: msvcp100.dll nao encontrado
copy /Y "%SOURCE_DIR%msvcr100.dll" "%OUTPUT_DIR%" >nul 2>&1
if errorlevel 1 echo AVISO: msvcr100.dll nao encontrado

REM Copiar arquivos de configuracao da pasta embedded
echo Copiando arquivos de configuracao...
copy /Y "%EMBEDDED_DIR%\firebird.conf" "%OUTPUT_DIR%" >nul 2>&1
if errorlevel 1 echo AVISO: firebird.conf nao encontrado em %EMBEDDED_DIR%
copy /Y "%EMBEDDED_DIR%\databases.conf" "%OUTPUT_DIR%" >nul 2>&1
if errorlevel 1 echo AVISO: databases.conf nao encontrado em %EMBEDDED_DIR%
copy /Y "%SOURCE_DIR%firebird.msg" "%OUTPUT_DIR%" >nul 2>&1
if errorlevel 1 echo AVISO: firebird.msg nao encontrado
copy /Y "%SOURCE_DIR%config.ini" "%OUTPUT_DIR%" >nul 2>&1
if errorlevel 1 echo AVISO: config.ini nao encontrado

REM Copiar pastas (intl, plugins, udf) da pasta embedded
echo Copiando pastas do Firebird...
if exist "%EMBEDDED_DIR%\intl" (
    xcopy /E /I /Y /Q "%EMBEDDED_DIR%\intl" "%OUTPUT_DIR%\intl" >nul 2>&1
    if errorlevel 1 echo AVISO: Erro ao copiar pasta intl
)

if exist "%EMBEDDED_DIR%\plugins" (
    xcopy /E /I /Y /Q "%EMBEDDED_DIR%\plugins" "%OUTPUT_DIR%\plugins" >nul 2>&1
    if errorlevel 1 echo AVISO: Erro ao copiar pasta plugins
)

if exist "%EMBEDDED_DIR%\udf" (
    xcopy /E /I /Y /Q "%EMBEDDED_DIR%\udf" "%OUTPUT_DIR%\udf" >nul 2>&1
    if errorlevel 1 echo AVISO: Erro ao copiar pasta udf
)

echo.
echo ============================================================
echo Pos-Build concluido com sucesso!
echo ============================================================
echo.

endlocal
exit /b 0
