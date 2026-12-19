@echo off
chcp 65001 >nul
REM ============================================================================
REM lanzar_windows.bat — Lanzador Dual Windows (PC del Profesor / Grupo 4)
REM Cat Detector (MATLAB/Simulink) — Catedra 3
REM Soporta:
REM   - Subir / elegir cualquier video del PC sin directorio fijo (opción [1])
REM   - Arrastrar un archivo de video directamente sobre lanzar_windows.bat
REM   - Modo Camara en Tiempo Real
REM ============================================================================
cd /d "%~dp0"

set "CMD_MATLAB=addpath(pwd); panel_catedra3;"
if not "%~1"=="" (
    set "VID_ARG=%~1"
    set "CMD_MATLAB=addpath(pwd); subir_y_detectar_video(getenv('VID_ARG'));"
)

echo =====================================================================
echo   Procesamiento Digital de Imagenes (Catedra 3)
echo   Cat Detector (MATLAB/Simulink)
echo   Iniciando MATLAB...
echo =====================================================================

where matlab >nul 2>nul
if %ERRORLEVEL% EQU 0 (
    start "" matlab -sd "%~dp0" -r "%CMD_MATLAB%"
    exit /b 0
)

set "MATLAB_EXE="
for /d %%D in ("C:\Program Files\MATLAB\R*") do (
    if exist "%%D\bin\matlab.exe" (
        set "MATLAB_EXE=%%D\bin\matlab.exe"
    )
)

if defined MATLAB_EXE (
    echo MATLAB encontrado en: "%MATLAB_EXE%"
    start "" "%MATLAB_EXE%" -sd "%~dp0" -r "%CMD_MATLAB%"
    exit /b 0
)

echo [AVISO] No se encontro matlab.exe automaticamente en el PATH ni en C:\Program Files\MATLAB.
echo Abre MATLAB manualmente, ubica esta carpeta y ejecuta: panel_catedra3  (o subir_y_detectar_video)
echo (O abre directamente CatDetector.slx y presiona Run).
pause
