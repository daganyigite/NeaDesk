@echo off
rem NEADESK : installe le serveur. Clic droit > Executer en tant qu administrateur.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0installer-windows-server.ps1" %*
pause
