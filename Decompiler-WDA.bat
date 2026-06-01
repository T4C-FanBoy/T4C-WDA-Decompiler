@echo off
REM ============================================================
REM  Drag a .WDA file onto this .bat to decompile it.
REM  Output: <file>.decompiled.txt  (next to the .wda)
REM ============================================================
setlocal

if "%~1"=="" (
    echo Glissez-deposez un fichier .WDA sur ce .bat
    echo   ou:  Decompiler-WDA.bat chemin\fichier.wda
    pause
    exit /b 1
)

set "PS=powershell"
where pwsh >nul 2>nul && set "PS=pwsh"

"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0wda-decompile.ps1" "%~1"

echo.
echo Termine. Appuyez sur une touche pour fermer.
pause >nul
endlocal
