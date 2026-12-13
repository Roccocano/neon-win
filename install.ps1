# neon-win - instalador
# Lleva el escritorio Synthwave de Arch (i3 + polybar + rofi + alacritty) a Windows:
#   GlazeWM (i3) - Zebar (barras arriba y abajo) - Flow Launcher (rofi) - Windows Terminal con PowerShell 7 (alacritty)
#
# Uso desde CMD:
#   powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ((irm https://raw.githubusercontent.com/Roccocano/neon-win/main/install.ps1) -join [char]10)"

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # descargas mucho mas rapidas
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# Registro para depurar: %LOCALAPPDATA%\neon-win\install.log
$logDir = Join-Path $env:LOCALAPPDATA 'neon-win'
New-Item -ItemType Directory $logDir -Force | Out-Null
try { Start-Transcript -Path (Join-Path $logDir 'install.log') -Force | Out-Null } catch {}

$Repo   = 'Roccocano/neon-win'
$Rama   = 'main'
$RawUrl = "https://raw.githubusercontent.com/$Repo/$Rama/install.ps1"

function Titulo($t) { Write-Host "`n==> $t" -ForegroundColor Magenta }
function Ok($t)     { Write-Host "    $t" -ForegroundColor Cyan }

# ---------------------------------------------------------------- 1. Administrador
$identidad = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
$esAdmin = $identidad.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $esAdmin) {
    Write-Host 'Pidiendo permisos de administrador (para instalar los programas)...' -ForegroundColor Yellow
    if ($PSCommandPath) {
        Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    } else {
        Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -Command `"iex ((irm $RawUrl) -join [char]10)`""
    }
    return
}

Write-Host @'

   _ __   ___  ___  _ __      __      _(_)_ __
  | '_ \ / _ \/ _ \| '_ \ ____\ \ /\ / / | '_ \
  | | | |  __/ (_) | | | |_____\ V  V /| | | | |
  |_| |_|\___|\___/|_| |_|      \_/\_/ |_|_| |_|
        Synthwave neon - i3 para Windows
'@ -ForegroundColor Magenta

$tmp = Join-Path $env:TEMP 'neon-win'
if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
New-Item -ItemType Directory $tmp | Out-Null

# ---------------------------------------------------------------- 2. Archivos del repo
Titulo 'Descargando configuracion'
$origen = $PSScriptRoot
if (-not $origen -or -not (Test-Path (Join-Path $origen 'glazewm\config.yaml'))) {
    $zip = Join-Path $tmp 'repo.zip'
    Invoke-WebRequest "https://github.com/$Repo/archive/refs/heads/$Rama.zip" -OutFile $zip -UseBasicParsing
    Expand-Archive $zip -DestinationPath $tmp -Force
    $origen = (Get-ChildItem $tmp -Directory | Select-Object -First 1).FullName
}
Ok "Origen: $origen"

# ---------------------------------------------------------------- 3. Programas
function Get-UltimoAsset($repo, $patron) {
    $rel = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent' = 'neon-win' }
    $a = $rel.assets | Where-Object { $_.name -match $patron -and $_.name -notmatch 'arm64' } | Select-Object -First 1
    if (-not $a) { throw "No encontre instalador '$patron' en $repo" }
    $dest = Join-Path $tmp $a.name
    Ok "Descargando $($a.name)"
    Invoke-WebRequest $a.browser_download_url -OutFile $dest -UseBasicParsing
    return $dest
}
function Install-Msi($ruta) {
    $p = Start-Process msiexec.exe -ArgumentList "/i `"$ruta`" /qn /norestart" -Wait -PassThru
    if ($p.ExitCode -notin 0, 3010, 1638) { throw "msiexec fallo ($($p.ExitCode)) con $ruta" }
}
function Find-Exe($nombre) {
    $c = Get-Command $nombre -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    foreach ($base in $env:ProgramFiles, ${env:ProgramFiles(x86)}, "$env:LOCALAPPDATA\Programs") {
        if ($base -and (Test-Path $base)) {
            $f = Get-ChildItem $base -Filter $nombre -Recurse -ErrorAction SilentlyContinue -Depth 3 | Select-Object -First 1
            if ($f) { return $f.FullName }
        }
    }
    return $null
}

Titulo 'Instalando programas'
# Se cierran si ya estaban abiertos (para poder actualizar)
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match 'barra-tareas' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
'glazewm', 'zebar', 'Flow.Launcher' | ForEach-Object { Stop-Process -Name $_ -Force -ErrorAction SilentlyContinue }

if (-not (Find-Exe 'glazewm.exe')) { Ok 'GlazeWM (gestor de ventanas tipo i3)'; Install-Msi (Get-UltimoAsset 'glzr-io/glazewm' '^standalone-glazewm-.*x64\.msi$') } else { Ok 'GlazeWM ya instalado' }
if (-not (Find-Exe 'zebar.exe'))   { Ok 'Zebar (barras)';                       Install-Msi (Get-UltimoAsset 'glzr-io/zebar' 'x64\.msi$') }                          else { Ok 'Zebar ya instalado' }
if (-not (Test-Path "$env:LOCALAPPDATA\FlowLauncher\Flow.Launcher.exe")) {
    Ok 'Flow Launcher (lanzador tipo rofi)'
    $setup = Get-UltimoAsset 'Flow-Launcher/Flow.Launcher' 'Setup\.exe$'
    Start-Process $setup -ArgumentList '--silent' -Wait
    Start-Sleep -Seconds 5
    Stop-Process -Name 'Flow.Launcher' -Force -ErrorAction SilentlyContinue
} else { Ok 'Flow Launcher ya instalado' }

# ---------------------------------------------------------------- 4. Fuente
Titulo 'Fuente CaskaydiaMono Nerd Font'
$dirFuentes = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts"
if (-not (Test-Path "$dirFuentes\CaskaydiaMonoNerdFont-Regular.ttf")) {
    $fz = Join-Path $tmp 'CascadiaMono.zip'
    Invoke-WebRequest 'https://github.com/ryanoasis/nerd-fonts/releases/latest/download/CascadiaMono.zip' -OutFile $fz -UseBasicParsing
    Expand-Archive $fz -DestinationPath "$tmp\fuente" -Force
    New-Item -ItemType Directory $dirFuentes -Force | Out-Null
    $reg = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    Get-ChildItem "$tmp\fuente" -Filter 'CaskaydiaMonoNerdFont-*.ttf' | ForEach-Object {
        Copy-Item $_.FullName $dirFuentes -Force
        $nombre = ($_.BaseName -replace 'CaskaydiaMonoNerdFont-', 'CaskaydiaMono Nerd Font ') + ' (TrueType)'
        New-ItemProperty $reg -Name $nombre -Value "$dirFuentes\$($_.Name)" -PropertyType String -Force | Out-Null
    }
    Ok 'Instalada'
} else { Ok 'Ya estaba instalada' }

# ---------------------------------------------------------------- 5. Configuracion
Titulo 'Copiando configuracion Synthwave'
function Copiar($desde, $hacia) {
    $dir = Split-Path $hacia
    New-Item -ItemType Directory $dir -Force | Out-Null
    if ((Test-Path $hacia) -and -not (Test-Path "$hacia.neon-respaldo")) {
        Copy-Item $hacia "$hacia.neon-respaldo" -Recurse -Force   # respaldo de lo que habia
    }
    Copy-Item $desde $hacia -Recurse -Force
    Ok $hacia
}
$glzr = Join-Path $HOME '.glzr'
Copiar "$origen\glazewm\config.yaml"     "$glzr\glazewm\config.yaml"
if (Test-Path "$glzr\zebar\synthwave") { Remove-Item "$glzr\zebar\synthwave" -Recurse -Force }
Copiar "$origen\zebar\synthwave"         "$glzr\zebar\synthwave"
Copiar "$origen\zebar\settings.json"     "$glzr\zebar\settings.json"
Copiar "$origen\scripts\perfil.ps1"      "$glzr\neon\perfil.ps1"
Copiar "$origen\scripts\barra-tareas.ps1" "$glzr\neon\barra-tareas.ps1"
Copiar "$origen\scripts\terminal.ps1"     "$glzr\neon\terminal.ps1"
Copiar "$origen\scripts\zebar.ps1"        "$glzr\neon\zebar.ps1"
Copiar "$origen\flow\Synthwave.xaml"     "$env:APPDATA\FlowLauncher\Themes\Synthwave.xaml"

# Flow Launcher: tema Synthwave + fuente
$flowCfg = "$env:APPDATA\FlowLauncher\Settings\Settings.json"
New-Item -ItemType Directory (Split-Path $flowCfg) -Force | Out-Null
$cfg = if (Test-Path $flowCfg) { Get-Content $flowCfg -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
$valores = @{
    Theme = 'Synthwave'; QueryBoxFont = 'CaskaydiaMono Nerd Font'; ResultFont = 'CaskaydiaMono Nerd Font'
    ResultSubFont = 'CaskaydiaMono Nerd Font'; Hotkey = 'Alt + F2'; QueryBoxFontSize = 18; ResultItemFontSize = 14; MaxResultsToShow = 8
}
foreach ($k in $valores.Keys) { $cfg | Add-Member -NotePropertyName $k -NotePropertyValue $valores[$k] -Force }
[IO.File]::WriteAllText($flowCfg, ($cfg | ConvertTo-Json -Depth 20), (New-Object Text.UTF8Encoding $false))
Ok 'Flow Launcher con tema Synthwave'

# Terminal: mismo estilo que alacritty en Arch, aplicado a Windows Terminal + PowerShell 7
Titulo 'Terminal (PowerShell) con estilo Synthwave'
# Si falta PowerShell 7 o Windows Terminal, se instalan con winget (Windows 10/11 recientes lo traen)
$winget = Get-Command winget -ErrorAction SilentlyContinue
if ($winget) {
    if (-not (Get-Command pwsh -ErrorAction SilentlyContinue)) {
        Ok 'Instalando PowerShell 7'
        try { & winget install --id Microsoft.PowerShell -e --silent --accept-package-agreements --accept-source-agreements | Out-Null } catch { Ok 'No se pudo instalar PowerShell 7 (sigue con el de Windows)' }
    }
    if (-not (Get-AppxPackage Microsoft.WindowsTerminal -ErrorAction SilentlyContinue)) {
        Ok 'Instalando Windows Terminal'
        try { & winget install --id Microsoft.WindowsTerminal -e --silent --accept-package-agreements --accept-source-agreements | Out-Null } catch { Ok 'No se pudo instalar Windows Terminal' }
    }
}
& "$origen\scripts\terminal.ps1"

# ---------------------------------------------------------------- 6. Barra de tareas de Windows
Titulo 'Ocultando la barra de tareas de Windows (las barras neon la reemplazan)'
$sr = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3'
try {
    $v = (Get-ItemProperty $sr).Settings
    $v[8] = 3   # 3 = ocultar automaticamente - 2 = normal
    Set-ItemProperty $sr -Name Settings -Value $v
    Stop-Process -Name explorer -Force
    Ok 'Listo: autoocultar + GlazeWM la mantiene oculta del todo'
} catch { Ok 'No se pudo; ocultala a mano: Configuracion > Barra de tareas > Ocultar automaticamente' }

# ---------------------------------------------------------------- 7. Inicio automatico
Titulo 'Arranque automatico al iniciar sesion'
$glazeExe = Find-Exe 'glazewm.exe'
# Find-Exe puede devolver el CLI (...\GlazeWM\cli\glazewm.exe); el programa real esta una carpeta arriba
if ($glazeExe -and (Split-Path $glazeExe -Parent) -match '[\\/]cli$') {
    $real = Join-Path (Split-Path (Split-Path $glazeExe -Parent) -Parent) 'glazewm.exe'
    if (Test-Path $real) { $glazeExe = $real }
}
if (-not $glazeExe) { throw 'No encuentro glazewm.exe despues de instalar.' }
$inicio = [Environment]::GetFolderPath('Startup')
$ws = New-Object -ComObject WScript.Shell
$lnk = $ws.CreateShortcut("$inicio\neon-win (GlazeWM).lnk")
$lnk.TargetPath = $glazeExe
$lnk.Save()
Ok $glazeExe

# ---------------------------------------------------------------- 8. Arrancar
Titulo 'Arrancando'
Start-Sleep -Seconds 2
# Se lanza sin permisos de admin (a traves de explorer) como cualquier app normal
Start-Process explorer.exe -ArgumentList "`"$glazeExe`""
Start-Process explorer.exe -ArgumentList "`"$env:LOCALAPPDATA\FlowLauncher\Flow.Launcher.exe`""

Write-Host @'

  Listo. Atajos principales:
    Super+Enter        terminal (PowerShell)
    Super+D            lanzador de apps
    Super+1..6         escritorios        Super+Shift+1..6  mover ventana
    Super+J/K/flechas  mover el foco      Super+Shift+Q     cerrar ventana
    Super+F            pantalla completa  Super+Shift+Space flotante
    Super+Esc          menu de apagado    Super+Shift+X     bloquear
    Super+Shift+P      pausar atajos (para jugar)
'@ -ForegroundColor Cyan
Read-Host 'Pulsa Enter para cerrar'
