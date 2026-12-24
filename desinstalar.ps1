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
    # Versiones antiguas del instalador podian "respaldar" la propia config de neon-win: esa no se restaura
    if ((Test-Path "$f.neon-respaldo") -and (Select-String -LiteralPath "$f.neon-respaldo" -Pattern 'neon-win|synthwave' -Quiet)) { Remove-Item "$f.neon-respaldo" -Force }
    if (Test-Path "$f.neon-respaldo") { Move-Item "$f.neon-respaldo" $f -Force } else { Remove-Item $f -ErrorAction SilentlyContinue }
}
Remove-Item "$HOME\.glzr\zebar\synthwave", "$HOME\.glzr\neon" -Recurse -Force -ErrorAction SilentlyContinue

# Flow Launcher: devolver solo los ajustes que cambio neon-win
$flowCfg = "$env:APPDATA\FlowLauncher\Settings\Settings.json"
if (Test-Path $flowCfg) {
    try {
        Stop-Process -Name 'Flow.Launcher' -Force -ErrorAction SilentlyContinue
        $cfg = Get-Content $flowCfg -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        $antes = if (Test-Path "$flowCfg.neon-respaldo") { Get-Content "$flowCfg.neon-respaldo" -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop } else { [pscustomobject]@{} }
        foreach ($k in 'Theme', 'QueryBoxFont', 'ResultFont', 'ResultSubFont', 'Hotkey', 'QueryBoxFontSize', 'ResultItemFontSize', 'MaxResultsToShow') {
            if ($antes.PSObject.Properties[$k]) { $cfg | Add-Member -NotePropertyName $k -NotePropertyValue $antes.$k -Force }
            else { $cfg.PSObject.Properties.Remove($k) }   # Flow usa su valor de fabrica
        }
        [IO.File]::WriteAllText($flowCfg, ($cfg | ConvertTo-Json -Depth 20), (New-Object Text.UTF8Encoding $false))
        Remove-Item "$flowCfg.neon-respaldo", "$env:APPDATA\FlowLauncher\Themes\Synthwave.xaml" -Force -ErrorAction SilentlyContinue
    } catch { Write-Host "No se pudo restaurar Flow Launcher: $_" -ForegroundColor Yellow }
}

# Plan de energia creado por Super+P (si existe)
$neon = '6e656f6e-2d77-4696-8e2d-706c616e3031'
if ((powercfg /list) -match $neon) {
    if ((powercfg /getactivescheme) -match $neon) { powercfg /setactive 381b4222-f694-41f0-9685-ff5bb260df2e }
    powercfg /delete $neon
}

# Volver a mostrar la barra de tareas de Windows
$sr = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3'
$v = (Get-ItemProperty $sr).Settings; $v[8] = 2
Set-ItemProperty $sr -Name Settings -Value $v
Stop-Process -Name explorer -Force

Write-Host 'neon-win desinstalado. Tus configuraciones anteriores se restauraron.' -ForegroundColor Cyan
