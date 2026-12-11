@echo off
rem Kuruma MC client: install/update + launch (Minecraft 26.4 + Fabric + voice chat)
set "PS1=%~dp0kuruma-client.ps1"
if exist "%PS1%" goto run
set "PS1=%TEMP%\kuruma-client.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol='Tls12'; Invoke-WebRequest 'https://chatmdgus.github.io/kuruma-downloads/files/mc/kuruma-client.ps1' -OutFile $env:TEMP\kuruma-client.ps1 -UseBasicParsing"
:run
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" %*
if errorlevel 1 pause
