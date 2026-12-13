@echo off
rem neon-win: doble clic para instalar
rem Guarda install.ps1 en una carpeta nueva de %TEMP% y lo ejecuta desde ese archivo (la parte de administrador usa ese mismo archivo)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$d = Join-Path $env:TEMP ('neon-win-' + [IO.Path]::GetRandomFileName()); New-Item -ItemType Directory $d | Out-Null; $f = Join-Path $d 'install.ps1'; Invoke-WebRequest https://raw.githubusercontent.com/Roccocano/neon-win/main/install.ps1 -OutFile $f -UseBasicParsing; & $f"
