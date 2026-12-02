@echo off
setlocal EnableExtensions DisableDelayedExpansion
title AMD Radeon Driver Timeout workaround

if not exist "%~dp0config\amdPalSettings.cfg" goto missing_config
if not "%~2"=="" goto multiple_targets

rem Scope the override to this launcher and its new child processes.
set "AMD_CONFIG_DIR=%~dp0config"
set "AMD_WORKAROUND_TARGET=%~1"
echo Close the game and its official launcher completely before continuing.
echo Use the normal EXE or official launcher; do not bypass DRM or anti-cheat.

rem Read input as data, validate a literal filesystem path, and start the EXE.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -Command "$ErrorActionPreference='Stop'; try { $target=$env:AMD_WORKAROUND_TARGET; if ([string]::IsNullOrWhiteSpace($target)) { $target=Read-Host 'Paste the full path to the EXE' }; if ([string]::IsNullOrWhiteSpace($target)) { exit 0 }; $item=Get-Item -LiteralPath ($target.Trim().Trim([char]34)) -ErrorAction Stop; if ($item.PSProvider.Name -ne 'FileSystem' -or $item.PSIsContainer -or $item.Extension -ine '.exe') { throw 'Select an existing EXE file, not a shortcut or directory.' }; if (Get-Process -Name ([System.Management.Automation.WildcardPattern]::Escape($item.BaseName)) -ErrorAction SilentlyContinue) { throw 'A process with this executable name is already running. Close it completely and try again.' }; Remove-Item Env:\AMD_WORKAROUND_TARGET -ErrorAction SilentlyContinue; Write-Host ('Starting '+$item.FullName+' with the NGG workaround.'); Start-Process -FilePath $item.FullName -WorkingDirectory $item.DirectoryName -ErrorAction Stop; exit 0 } catch { Write-Host ('ERROR: '+$_.Exception.Message); exit 1 }"
if errorlevel 1 goto launch_failed
exit /b 0

:missing_config
echo ERROR: config\amdPalSettings.cfg was not found.
echo Extract the entire ZIP before running this launcher.
pause
exit /b 1

:multiple_targets
echo ERROR: Drop only one EXE at a time.
pause
exit /b 1

:launch_failed
echo See the README for the manual launch method.
pause
exit /b 1
