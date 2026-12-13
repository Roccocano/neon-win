# neon-win - deshace los cambios (los programas se quedan; quitalos en "Aplicaciones" si quieres)
# Uso desde CMD:
#   powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ((irm https://raw.githubusercontent.com/Roccocano/neon-win/main/desinstalar.ps1) -join [char]10)"
'glazewm', 'zebar' | ForEach-Object { Stop-Process -Name $_ -Force -ErrorAction SilentlyContinue }

& "$HOME\.glzr\neon\barra-tareas.ps1" -Mostrar 2>$null
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match 'barra-tareas' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

# Quitar arranque automatico
Remove-Item "$([Environment]::GetFolderPath('Startup'))\neon-win (GlazeWM).lnk" -ErrorAction SilentlyContinue

# Restaurar la terminal
$t = Join-Path $HOME '.glzr\neon\terminal.ps1'
if (Test-Path $t) { & $t -Restaurar }

# Restaurar configuraciones respaldadas
$archivos = "$HOME\.glzr\glazewm\config.yaml", "$HOME\.glzr\zebar\settings.json"
foreach ($f in $archivos) {
    if (Test-Path "$f.neon-respaldo") { Move-Item "$f.neon-respaldo" $f -Force } else { Remove-Item $f -ErrorAction SilentlyContinue }
}
Remove-Item "$HOME\.glzr\zebar\synthwave", "$HOME\.glzr\neon" -Recurse -Force -ErrorAction SilentlyContinue

# Volver a mostrar la barra de tareas de Windows
$sr = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3'
$v = (Get-ItemProperty $sr).Settings; $v[8] = 2
Set-ItemProperty $sr -Name Settings -Value $v
Stop-Process -Name explorer -Force

Write-Host 'neon-win desinstalado. En Flow Launcher puedes volver al tema anterior en Ajustes > Tema.' -ForegroundColor Cyan
