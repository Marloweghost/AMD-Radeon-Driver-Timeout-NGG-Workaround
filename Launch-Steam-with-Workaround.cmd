@echo off
setlocal EnableExtensions DisableDelayedExpansion
title AMD RDNA 3 Driver Timeout workaround

if not exist "%~dp0config\amdPalSettings.cfg" goto missing_config

rem Read the location of the installed Steam client; do not write registry values.
set "STEAM_EXE="
for /f "tokens=1,2,*" %%A in ('reg.exe query "HKCU\Software\Valve\Steam" /v SteamExe 2^>nul') do if /i "%%A"=="SteamExe" set "STEAM_EXE=%%C"
if not defined STEAM_EXE goto fallback
set "STEAM_EXE=%STEAM_EXE:/=\%"
if exist "%STEAM_EXE%" goto check_steam

:fallback
set "STEAM_EXE=%ProgramFiles(x86)%\Steam\steam.exe"
if exist "%STEAM_EXE%" goto check_steam
set "STEAM_EXE=%ProgramFiles%\Steam\steam.exe"
if not exist "%STEAM_EXE%" goto no_steam

:check_steam
tasklist.exe /FI "IMAGENAME eq steam.exe" /NH | findstr.exe /I /B /C:"steam.exe" >nul
if errorlevel 1 goto launch
echo.
echo Steam is already running.
echo Close running games, then select Steam ^> Exit in the Steam client.
echo Press any key once Steam has closed, or close this window to cancel.
pause >nul
goto check_steam

:launch
rem This override is local to the launcher and inherited by the new Steam process.
set "AMD_CONFIG_DIR=%~dp0config"
echo.
echo Starting Steam with the NGG late-allocation workaround.
echo To undo: exit Steam and launch it normally.
rem Clear the exit code left by the Steam process check.
"%ComSpec%" /d /c exit 0
for %%I in ("%STEAM_EXE%") do set "STEAM_DIR=%%~dpI"
start "" /D "%STEAM_DIR%." "%STEAM_EXE%"
if errorlevel 1 goto launch_failed
exit /b 0

:missing_config
echo ERROR: config\amdPalSettings.cfg was not found.
echo Extract the entire ZIP before running this launcher.
pause
exit /b 1

:no_steam
echo ERROR: Steam could not be found in its registry entry or default folders.
echo See the README for the manual launch method.
pause
exit /b 1

:launch_failed
echo ERROR: Windows could not launch Steam.
pause
exit /b 1
