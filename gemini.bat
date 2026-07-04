@echo off
title Gemini Chrome Enabler
chcp 65001 >nul
echo.
echo ========================================
echo   Gemini in Chrome Enabler
echo   One-click launcher
echo ========================================
echo.

REM Check admin (needed to read Chrome install path)
REM We skip admin check -- most things work without it

echo [*] Launching Gemini enabler script...
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0gemini.ps1"

echo.
if %errorlevel% equ 0 (
    echo [OK]  Script completed successfully.
    echo.
    echo      Next step: Close Chrome and use "Chrome (Gemini)" desktop shortcut.
) else (
    echo [!!]  Script exited with error code %errorlevel%.
    echo       Try running this launcher as Administrator.
)

echo.
pause
