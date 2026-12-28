@echo off
set "OPT_PS1=%~dp0scripts\opt.ps1"
powershell.exe -NoProfile -Command "$p = $env:OPT_PS1; Start-Process powershell.exe -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File \"' + $p + '\"')"