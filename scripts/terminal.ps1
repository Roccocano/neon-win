# neon-win - aplica el estilo Synthwave (el de alacritty en Arch) a Windows Terminal + PowerShell 7.
# Respalda settings.json como settings.json.neon-respaldo. Con -Restaurar lo devuelve.
param([switch]$Restaurar)

$aparte = Join-Path $env:LOCALAPPDATA 'neon-win'
$wt = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe"
$nuevo = "$wt\LocalState\settings.json"

# Windows Terminal instalado pero nunca abierto: aun no tiene settings.json. Se crea uno minimo y Terminal
# completa el resto al abrirse. La marca .neon-creado indica que no habia uno original que restaurar.
if (-not $Restaurar -and (Test-Path $wt) -and -not (Test-Path $nuevo)) {
    New-Item -ItemType Directory "$wt\LocalState" -Force | Out-Null
    [IO.File]::WriteAllText($nuevo, '{ "profiles": { "defaults": {}, "list": [] } }', (New-Object Text.UTF8Encoding $false))
    New-Item -ItemType File "$nuevo.neon-creado" -Force | Out-Null
}

$rutas = @(
    "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json",
    "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json",
    "$env:LOCALAPPDATA\Microsoft\Windows Terminal\settings.json"
) | Where-Object { Test-Path $_ }

if (-not $rutas) { Write-Host '    Windows Terminal no esta instalado (Microsoft Store: "Terminal de Windows").' -ForegroundColor Yellow; return }

foreach ($ruta in $rutas) {
    $resp = "$ruta.neon-respaldo"
    if ($Restaurar) {
        if (Test-Path $resp) { Move-Item $resp $ruta -Force; Write-Host "    Restaurado: $ruta" }
        elseif (Test-Path "$ruta.neon-creado") {
            # No habia original: se guarda aparte y Terminal vuelve a crear el suyo
            New-Item -ItemType Directory $aparte -Force | Out-Null
            Move-Item $ruta (Join-Path $aparte 'terminal-settings.json') -Force
            Remove-Item "$ruta.neon-creado" -Force
            Write-Host "    Restaurado: $ruta"
        }
        continue
    }
    if (-not (Test-Path $resp) -and -not (Test-Path "$ruta.neon-creado")) { Copy-Item $ruta $resp }

    # settings.json admite comentarios y comas finales; PowerShell 5.1 no, asi que se limpian
    $txt = Get-Content $ruta -Raw -Encoding UTF8
    # (los textos entre comillas se conservan tal cual: pueden llevar // de una URL o comas)
    $txt = [regex]::Replace($txt, '("(?:\\.|[^"\\])*")|//[^\r\n]*|/\*[\s\S]*?\*/', '$1')
    $txt = [regex]::Replace($txt, '("(?:\\.|[^"\\])*")|,(?=\s*[}\]])', '$1')
    $cfg = $txt | ConvertFrom-Json

    function Poner($obj, $nombre, $valor) { $obj | Add-Member -NotePropertyName $nombre -NotePropertyValue $valor -Force }

    # --- Paleta Synthwave neon (igual que alacritty.toml) ---
    $esquema = [pscustomobject]@{
        name = 'Synthwave'
        background = '#14062e'; foreground = '#f5e6ff'
        cursorColor = '#ff2a6d'; selectionBackground = '#3d2a80'
        black = '#1a0b3d';  red = '#ff2a6d';  green = '#72f1b8';  yellow = '#fede5d'
        blue = '#6e8bff';   purple = '#ff7edb'; cyan = '#05d9e8';  white = '#e6d9f5'
        brightBlack = '#6b5a9e'; brightRed = '#ff5c8a'; brightGreen = '#9cffd0'; brightYellow = '#fff27a'
        brightBlue = '#94a8ff';  brightPurple = '#ffa3e6'; brightCyan = '#5ff1ff'; brightWhite = '#ffffff'
    }
    $otros = @(); if ($cfg.PSObject.Properties['schemes']) { $otros = @($cfg.schemes | Where-Object { $_.name -ne 'Synthwave' }) }
    Poner $cfg 'schemes' (@($otros) + $esquema)

    # --- Aspecto para todos los perfiles ---
    if (-not $cfg.PSObject.Properties['profiles']) { Poner $cfg 'profiles' ([pscustomobject]@{}) }
    if ($cfg.profiles -is [array]) { $cfg.profiles = [pscustomobject]@{ list = $cfg.profiles } }
    if (-not $cfg.profiles.PSObject.Properties['defaults']) { Poner $cfg.profiles 'defaults' ([pscustomobject]@{}) }
    $d = $cfg.profiles.defaults
    Poner $d 'colorScheme' 'Synthwave'
    Poner $d 'font' ([pscustomobject]@{ face = 'CaskaydiaMono Nerd Font'; size = 11 })
    Poner $d 'opacity' 80
    Poner $d 'useAcrylic' $false
    Poner $d 'padding' '12'
    Poner $d 'cursorShape' 'bar'
    Poner $d 'historySize' 20000
    Poner $d 'scrollbarState' 'hidden'
    Poner $cfg 'copyOnSelect' $true

    # --- PowerShell 7 como perfil por defecto ---
    $lista = if ($cfg.profiles.PSObject.Properties['list']) { @($cfg.profiles.list) } else { @() }
    $pwsh = $lista | Where-Object { $_.source -eq 'Windows.Terminal.PowershellCore' -or $_.commandline -match 'pwsh' } | Select-Object -First 1
    if ($pwsh -and $pwsh.guid) { Poner $cfg 'defaultProfile' $pwsh.guid }
    elseif ((Get-Command pwsh -ErrorAction SilentlyContinue) -or (Test-Path "$env:ProgramFiles\PowerShell\7\pwsh.exe")) {
        # Recien instalado: Terminal todavia no lo agrega a la lista, pero su guid siempre es este
        Poner $cfg 'defaultProfile' '{574e775e-4f2a-5b96-ac1e-a2962a402336}'
    }

    [IO.File]::WriteAllText($ruta, ($cfg | ConvertTo-Json -Depth 30), (New-Object Text.UTF8Encoding $false))
    Write-Host "    Terminal Synthwave aplicada: $ruta" -ForegroundColor Cyan
}
