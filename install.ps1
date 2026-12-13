# neon-win - instalador
# Lleva el escritorio Synthwave de Arch (i3 + polybar + rofi + alacritty) a Windows:
#   GlazeWM (i3) - Zebar (barras arriba y abajo) - Flow Launcher (rofi) - Windows Terminal con PowerShell 7 (alacritty)
#
# Uso desde CMD (guarda el instalador en una carpeta nueva y lo ejecuta desde ese archivo):
#   powershell -NoProfile -ExecutionPolicy Bypass -Command "$d = Join-Path $env:TEMP ('neon-win-' + [IO.Path]::GetRandomFileName()); New-Item -ItemType Directory $d | Out-Null; $f = Join-Path $d 'install.ps1'; Invoke-WebRequest https://raw.githubusercontent.com/Roccocano/neon-win/main/install.ps1 -OutFile $f -UseBasicParsing; & $f"
# Para probar otra rama: descargar install.ps1 de esa rama y ejecutarlo con -Rama <nombre-de-la-rama>

param([string]$Rama = 'main')

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # descargas mucho mas rapidas
# Agrega TLS 1.2 sin quitar los que ya permite el sistema (TLS 1.3 incluido)
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

if ($Rama -notmatch '^[A-Za-z0-9._/-]+$') { throw "Nombre de rama no valido: $Rama" }
$Repo   = 'Roccocano/neon-win'
$RawUrl = "https://raw.githubusercontent.com/$Repo/$Rama/install.ps1"

# Si se ejecuto con "iex (irm ...)" no hay archivo: se guarda el instalador en una carpeta nueva y se
# corre desde ahi, para que la parte con permisos de administrador use exactamente ese mismo archivo.
if (-not $PSCommandPath) {
    $d = Join-Path $env:TEMP ('neon-win-' + [IO.Path]::GetRandomFileName())
    New-Item -ItemType Directory $d | Out-Null
    $f = Join-Path $d 'install.ps1'
    Invoke-WebRequest $RawUrl -OutFile $f -UseBasicParsing
    & $f -Rama $Rama
    return
}

# Registro para depurar: %LOCALAPPDATA%\neon-win\install.log
$logDir = Join-Path $env:LOCALAPPDATA 'neon-win'
New-Item -ItemType Directory $logDir -Force | Out-Null
try { Start-Transcript -Path (Join-Path $logDir 'install.log') -Force | Out-Null } catch {}

function Titulo($t) { Write-Host "`n==> $t" -ForegroundColor Magenta }
function Ok($t)     { Write-Host "    $t" -ForegroundColor Cyan }

# ---------------------------------------------------------------- 1. Administrador
$identidad = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
$esAdmin = $identidad.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $esAdmin) {
    Write-Host 'Pidiendo permisos de administrador (para instalar los programas)...' -ForegroundColor Yellow
    # Se relanza el MISMO archivo que se esta ejecutando (no se vuelve a descargar)
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Rama $Rama"
    return
}

Write-Host @'

   _ __   ___  ___  _ __      __      _(_)_ __
  | '_ \ / _ \/ _ \| '_ \ ____\ \ /\ / / | '_ \
  | | | |  __/ (_) | | | |_____\ V  V /| | | | |
  |_| |_|\___|\___/|_| |_|      \_/\_/ |_|_| |_|
        Synthwave neon - i3 para Windows
'@ -ForegroundColor Magenta

# Carpeta temporal privada para las descargas: nombre aleatorio dentro de C:\Windows\Temp y permisos
# solo para Administradores y SYSTEM. Asi ningun programa sin permisos de administrador puede cambiar
# un instalador entre que se descarga y se ejecuta, ni plantar enlaces (junctions) dentro.
function New-CarpetaPrivada {
    $ruta = Join-Path (Join-Path $env:SystemRoot 'Temp') ('neon-win-' + [IO.Path]::GetRandomFileName())
    $acl = New-Object Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in 'S-1-5-32-544', 'S-1-5-18') {   # Administradores, SYSTEM
        $id = New-Object Security.Principal.SecurityIdentifier $sid
        $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule $id, 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow'))
    }
    New-Item -ItemType Directory $ruta | Out-Null   # falla si ya existe
    Set-Acl -LiteralPath $ruta -AclObject $acl
    if (Get-ChildItem -LiteralPath $ruta -Force) { throw "La carpeta temporal $ruta no esta vacia; se cancela." }
    return $ruta
}
# Borra una carpeta sin seguir enlaces: si es un enlace (junction), se quita solo el enlace
function Remove-CarpetaSegura($ruta) {
    if (-not (Test-Path -LiteralPath $ruta)) { return }
    $item = Get-Item -LiteralPath $ruta -Force
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { $item.Delete(); return }
    [IO.Directory]::Delete($ruta, $true)   # .NET no entra en los enlaces de dentro
}
$tmp = New-CarpetaPrivada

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
# Versiones fijas con su SHA256; nada se ejecuta si el hash no coincide.
# Hashes de los manifiestos de winget (microsoft/winget-pkgs) y Scoop (ScoopInstaller/Extras).
# Para actualizar un programa: cambiar version, URL y hash juntos. Si cambias Zebar, actualiza
# tambien la copia de la libreria en zebar\synthwave (zebar-X.Y.Z.js y el import de comun.js).
$GlazeWM = @{ Url = 'https://github.com/glzr-io/glazewm/releases/download/v3.10.1/standalone-glazewm-v3.10.1-x64.msi'
              Sha256 = 'AD4122DD4420690E502E7DF3CE8D1E4772BF1246CC815DB0DD2AAAC0E4DC583F' }
$Zebar   = @{ Url = 'https://github.com/glzr-io/zebar/releases/download/v3.3.1/zebar-v3.3.1-opt1-x64.msi'
              Sha256 = '1D5584BE8DEF58F828D55ED09CEE52FE80FDD60EA118141F37963AA80E902C28' }
$Flow    = @{ Url = 'https://github.com/Flow-Launcher/Flow.Launcher/releases/download/v2.1.4/Flow-Launcher-Setup.exe'
              Sha256 = '0E7B4EA82192702A98A10F8EC257C3830F6591B80517D291A83854C0DF54FC20' }

function Get-Verificado($prog) {
    $nombre = Split-Path ([Uri]$prog.Url).AbsolutePath -Leaf
    $dest = Join-Path $tmp $nombre
    Ok "Descargando $nombre"
    Invoke-WebRequest $prog.Url -OutFile $dest -UseBasicParsing
    $hash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
    if ($hash -ne $prog.Sha256) {
        Remove-Item -LiteralPath $dest -Force
        throw "El SHA256 de $nombre no coincide (esperado $($prog.Sha256), obtenido $hash). No se instala."
    }
    Ok "SHA256 verificado"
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

if (-not (Find-Exe 'glazewm.exe')) { Ok 'GlazeWM (gestor de ventanas tipo i3)'; Install-Msi (Get-Verificado $GlazeWM) } else { Ok 'GlazeWM ya instalado' }
if (-not (Find-Exe 'zebar.exe'))   { Ok 'Zebar (barras)';                       Install-Msi (Get-Verificado $Zebar) }                          else { Ok 'Zebar ya instalado' }
if (-not (Test-Path "$env:LOCALAPPDATA\FlowLauncher\Flow.Launcher.exe")) {
    Ok 'Flow Launcher (lanzador tipo rofi)'
    $setup = Get-Verificado $Flow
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
Remove-CarpetaSegura "$glzr\zebar\synthwave"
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
Remove-CarpetaSegura $tmp   # descargas temporales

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
