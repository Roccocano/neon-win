@echo off
rem neon-win: doble clic para instalar (descarga e instala todo)
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ((irm https://raw.githubusercontent.com/Roccocano/neon-win/main/install.ps1) -join [char]10)"
