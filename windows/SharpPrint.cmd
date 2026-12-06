@echo off
rem Start SharpPrint without a console window.
powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0SharpPrint.ps1"
