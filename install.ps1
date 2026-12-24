# neon-win - instalador
# Lleva el escritorio Synthwave de Arch (i3 + polybar + rofi + alacritty) a Windows:
#   GlazeWM (i3) - Zebar (barras arriba y abajo) - Flow Launcher (rofi) - Windows Terminal con PowerShell 7 (alacritty)
#
# Uso desde CMD (guarda el instalador en una carpeta nueva y lo ejecuta desde ese archivo):
#   powershell -NoProfile -ExecutionPolicy Bypass -Command "$d = Join-Path $env:TEMP ('neon-win-' + [IO.Path]::GetRandomFileName()); New-Item -ItemType Directory $d | Out-Null; $f = Join-Path $d 'install.ps1'; Invoke-WebRequest https://raw.githubusercontent.com/Roccocano/neon-win/main/install.ps1 -OutFile $f -UseBasicParsing; & $f"
# Para probar otra rama: descargar install.ps1 de esa rama y ejecutarlo con -Rama <nombre-de-la-rama>

# -Origen y -Sid los usa el propio instalador al pedir permisos de administrador.
param([string]$Rama = 'main', [string]$Origen = '', [string]$Sid = '')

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

$logDir = Join-Path $env:LOCALAPPDATA 'neon-win'
$tmp = $null

# Cualquier error: se explica, se limpia y la ventana espera (antes se cerraba sin poder leerlo)
trap {
    Write-Host "`nLa instalacion NO termino: $_" -ForegroundColor Red
    Write-Host "Linea $($_.InvocationInfo.ScriptLineNumber). Registro: $logDir\install.log" -ForegroundColor Yellow
    try { Stop-Transcript | Out-Null } catch {}
    try { if ($tmp) { Remove-CarpetaSegura $tmp } } catch {}
    Read-Host 'Pulsa Enter para cerrar' | Out-Null
    exit 1
}

function Titulo($t) { Write-Host "`n==> $t" -ForegroundColor Magenta }
function Ok($t)     { Write-Host "    $t" -ForegroundColor Cyan }

# ---------------------------------------------------------------- 1. Administrador
$identidad = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
$esAdmin = $identidad.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $esAdmin) {
    Write-Host 'Pidiendo permisos de administrador (para instalar los programas)...' -ForegroundColor Yellow
    # %TEMP% lo puede escribir cualquier programa del usuario. Por eso la parte de administrador comprueba el
    # SHA256 de este archivo, lo copia a una carpeta solo para administradores y ejecuta esa copia.
    $comilla = { param($t) $t.Replace("'", "''") }
    $hashYo = (Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash
    $local = if (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'glazewm\config.yaml')) { $PSScriptRoot } else { '' }
    $orden = @'
try {
$ErrorActionPreference = 'Stop';
$b = [IO.File]::ReadAllBytes('@RUTA@');
$h = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($b)).Replace('-', '');
if ($h -ne '@HASH@') { throw 'El instalador cambio despues de abrirlo; se cancela.' };
$d = Join-Path $env:SystemRoot ('Temp\neon-win-' + [guid]::NewGuid());
[void](New-Item -ItemType Directory $d);
& (Join-Path $env:SystemRoot 'System32\icacls.exe') $d /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' | Out-Null;
if ($LASTEXITCODE -ne 0) { throw 'No se pudo proteger la carpeta temporal.' };
$f = Join-Path $d 'install.ps1';
[IO.File]::WriteAllBytes($f, $b);
& $f -Rama '@RAMA@' -Origen '@ORIGEN@' -Sid '@SID@'
} catch { Write-Host $_ -ForegroundColor Red; [void](Read-Host 'Pulsa Enter para cerrar') }
'@
    $orden = $orden.Replace('@RUTA@', (& $comilla $PSCommandPath)).Replace('@HASH@', $hashYo).Replace('@RAMA@', $Rama)
    $orden = $orden.Replace('@ORIGEN@', (& $comilla $local)).Replace('@SID@', $identidad.Identity.User.Value)
    $orden = $orden -replace '\r?\n', ' '
    Start-Process "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -Command `"$orden`""
    return
}
if ($Sid -and $Sid -ne $identidad.Identity.User.Value) {
    throw 'Los permisos se dieron con OTRA cuenta de Windows y la configuracion quedaria en ella. Tu usuario tiene que ser administrador.'
}

# Registro para depurar: %LOCALAPPDATA%\neon-win\install.log
New-Item -ItemType Directory $logDir -Force | Out-Null
try { Start-Transcript -Path (Join-Path $logDir 'install.log') -Force | Out-Null } catch {}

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
    if (-not $item.PSIsContainer) { $item.Delete(); return }
    [IO.Directory]::Delete($ruta, $true)   # .NET no entra en los enlaces de dentro
}
$tmp = New-CarpetaPrivada

# ---------------------------------------------------------------- 2. Archivos del repo
Titulo 'Descargando configuracion'
if (-not $Origen) { $Origen = $PSScriptRoot }
if (-not (Test-Path -LiteralPath (Join-Path $Origen 'glazewm\config.yaml'))) {
    $zip = Join-Path $tmp 'repo.zip'
    Invoke-WebRequest "https://github.com/$Repo/archive/refs/heads/$Rama.zip" -OutFile $zip -UseBasicParsing
    Expand-Archive $zip -DestinationPath "$tmp\repo" -Force
    $Origen = (Get-ChildItem "$tmp\repo" -Directory | Select-Object -First 1).FullName
}
Ok "Origen: $Origen"

# ---------------------------------------------------------------- 3. Programas
# Versiones fijas con su SHA256; nada se ejecuta si el hash no coincide.
# Hashes de los manifiestos de winget (microsoft/winget-pkgs) y Scoop (ScoopInstaller/Extras).
# Para actualizar un programa: cambiar version, URL y hash juntos. Si cambias Zebar, actualiza
# tambien la copia de la libreria en zebar\synthwave (zebar-X.Y.Z.js y el import de comun.js).
$GlazeWM = @{ Version = '3.10.1'
              Url = 'https://github.com/glzr-io/glazewm/releases/download/v3.10.1/standalone-glazewm-v3.10.1-x64.msi'
              Sha256 = 'AD4122DD4420690E502E7DF3CE8D1E4772BF1246CC815DB0DD2AAAC0E4DC583F' }
$Zebar   = @{ Version = '3.3.1'
              Url = 'https://github.com/glzr-io/zebar/releases/download/v3.3.1/zebar-v3.3.1-opt1-x64.msi'
              Sha256 = '1D5584BE8DEF58F828D55ED09CEE52FE80FDD60EA118141F37963AA80E902C28' }
$Flow    = @{ Url = 'https://github.com/Flow-Launcher/Flow.Launcher/releases/download/v2.1.4/Flow-Launcher-Setup.exe'
              Sha256 = '0E7B4EA82192702A98A10F8EC257C3830F6591B80517D291A83854C0DF54FC20' }
$Fuente  = @{ Url = 'https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/CascadiaMono.zip'
              Sha256 = 'DE0CF0969685720F958788400CCE5A065D6BB49FF1F865C964341A604B01CBD8' }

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

# Version instalada segun "Aplicaciones" de Windows ($null si no aparece). zebar.exe dice 0.0.0, no sirve mirarlo.
function Get-VersionInstalada($nombre) {
    $claves = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
              'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
              'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    Get-ItemProperty $claves -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq $nombre } |
        ForEach-Object { $_.DisplayVersion -as [version] } | Sort-Object -Descending | Select-Object -First 1
}
function Test-Falta($nombre, $exe, $prog) {   # falta, o es mas vieja que la fijada arriba
    if (-not (Find-Exe $exe)) { return $true }
    $v = Get-VersionInstalada $nombre
    if ($v -and $v -lt [version]$prog.Version) { Ok "$nombre $v es antiguo: se actualiza a $($prog.Version)"; return $true }
    Ok "$nombre ya instalado"
    return $false
}

Titulo 'Instalando programas'
# Primero se descarga y verifica todo; el escritorio solo se cierra cuando ya hay con que reemplazarlo
$msis = @()
if (Test-Falta 'GlazeWM' 'glazewm.exe' $GlazeWM) { $msis += Get-Verificado $GlazeWM }
if (Test-Falta 'Zebar' 'zebar.exe' $Zebar)       { $msis += Get-Verificado $Zebar }
$setupFlow = $null
if (-not (Test-Path "$env:LOCALAPPDATA\FlowLauncher\Flow.Launcher.exe")) { $setupFlow = Get-Verificado $Flow } else { Ok 'Flow Launcher ya instalado' }

Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match 'barra-tareas' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
'glazewm', 'zebar', 'Flow.Launcher' | ForEach-Object { Stop-Process -Name $_ -Force -ErrorAction SilentlyContinue }

foreach ($m in $msis) { Ok "Instalando $(Split-Path $m -Leaf)"; Install-Msi $m }
if ($setupFlow) {
    Ok 'Instalando Flow Launcher (lanzador tipo rofi)'
    Start-Process $setupFlow -ArgumentList '--silent' -Wait
    Start-Sleep -Seconds 5
    Stop-Process -Name 'Flow.Launcher' -Force -ErrorAction SilentlyContinue
}

# ---------------------------------------------------------------- 4. Fuente
Titulo 'Fuente CaskaydiaMono Nerd Font'
$dirFuentes = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts"
if (-not (Test-Path "$dirFuentes\CaskaydiaMonoNerdFont-Regular.ttf")) {
    $fz = Get-Verificado $Fuente
    Expand-Archive $fz -DestinationPath "$tmp\fuente" -Force
    New-Item -ItemType Directory $dirFuentes -Force | Out-Null
    $reg = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    Add-Type -Namespace Neon -Name Fuentes -MemberDefinition @'
[DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int AddFontResource(string f);
[DllImport("user32.dll")] public static extern IntPtr SendMessageTimeout(IntPtr h, uint m, IntPtr w, IntPtr l, uint o, uint t, out IntPtr r);
'@
    Get-ChildItem "$tmp\fuente" -Filter 'CaskaydiaMonoNerdFont-*.ttf' | ForEach-Object {
        Copy-Item $_.FullName $dirFuentes -Force
        $nombre = ($_.BaseName -replace 'CaskaydiaMonoNerdFont-', 'CaskaydiaMono Nerd Font ') + ' (TrueType)'
        New-ItemProperty $reg -Name $nombre -Value "$dirFuentes\$($_.Name)" -PropertyType String -Force | Out-Null
        [void][Neon.Fuentes]::AddFontResource("$dirFuentes\$($_.Name)")   # disponible ya, sin cerrar sesion
    }
    $r = [IntPtr]::Zero   # avisa a las ventanas abiertas (WM_FONTCHANGE)
    [void][Neon.Fuentes]::SendMessageTimeout([IntPtr]0xffff, 0x1D, [IntPtr]::Zero, [IntPtr]::Zero, 2, 1000, [ref]$r)
    Ok 'Instalada'
} else { Ok 'Ya estaba instalada' }

# ---------------------------------------------------------------- 5. Configuracion
Titulo 'Copiando configuracion Synthwave'
# Lo que habia antes de neon-win se respalda junto al archivo como .neon-respaldo (lo usa el desinstalador).
# Si lo que hay ya es de neon-win pero distinto (lo editaste, o es otra version), se guarda la ultima copia en
# %LOCALAPPDATA%\neon-win\anterior antes de reemplazarlo.
$anterior = Join-Path $logDir 'anterior'
function Get-Huella($ruta) {
    if (Test-Path -LiteralPath $ruta -PathType Leaf) { return (Get-FileHash -LiteralPath $ruta).Hash }
    $base = (Get-Item -LiteralPath $ruta).FullName.Length
    (Get-ChildItem -LiteralPath $ruta -Recurse -File | Sort-Object FullName |
        ForEach-Object { $_.FullName.Substring($base) + '=' + (Get-FileHash -LiteralPath $_.FullName).Hash }) -join '|'
}
function Test-EsNeon($ruta) {
    if (Test-Path -LiteralPath $ruta -PathType Container) { return $true }   # solo zebar\synthwave, que es nuestra
    return [bool](Select-String -LiteralPath $ruta -Pattern 'neon-win|synthwave' -Quiet)
}
function Copiar($desde, $hacia) {
    New-Item -ItemType Directory (Split-Path $hacia) -Force | Out-Null
    if (Test-Path -LiteralPath $hacia) {
        if ((Get-Huella $desde) -eq (Get-Huella $hacia)) { Ok "$hacia (sin cambios)"; return }
        if (Test-EsNeon $hacia) {
            New-Item -ItemType Directory $anterior -Force | Out-Null
            $copia = Join-Path $anterior (Split-Path $hacia -Leaf)
            Remove-CarpetaSegura $copia
            Copy-Item -LiteralPath $hacia $copia -Recurse -Force
            Ok "Tu version anterior quedo en $copia"
        } elseif (-not (Test-Path -LiteralPath "$hacia.neon-respaldo")) {
            Copy-Item -LiteralPath $hacia "$hacia.neon-respaldo" -Force
        }
        Remove-CarpetaSegura $hacia
    }
    Copy-Item -LiteralPath $desde $hacia -Recurse -Force
    Ok $hacia
}
$glzr = Join-Path $HOME '.glzr'
Copiar "$Origen\glazewm\config.yaml"     "$glzr\glazewm\config.yaml"
Copiar "$Origen\zebar\synthwave"         "$glzr\zebar\synthwave"
Copiar "$Origen\zebar\settings.json"     "$glzr\zebar\settings.json"
Copiar "$Origen\scripts\perfil.ps1"      "$glzr\neon\perfil.ps1"
Copiar "$Origen\scripts\barra-tareas.ps1" "$glzr\neon\barra-tareas.ps1"
Copiar "$Origen\scripts\terminal.ps1"     "$glzr\neon\terminal.ps1"
Copiar "$Origen\scripts\suspender.ps1"    "$glzr\neon\suspender.ps1"
Copiar "$Origen\scripts\zebar.ps1"        "$glzr\neon\zebar.ps1"
Copiar "$Origen\flow\Synthwave.xaml"     "$env:APPDATA\FlowLauncher\Themes\Synthwave.xaml"

# Flow Launcher: tema Synthwave + fuente
$flowCfg = "$env:APPDATA\FlowLauncher\Settings\Settings.json"
New-Item -ItemType Directory (Split-Path $flowCfg) -Force | Out-Null
$cfg = if (Test-Path $flowCfg) { Get-Content $flowCfg -Raw -Encoding UTF8 | ConvertFrom-Json } else { [pscustomobject]@{} }
if (-not $cfg) { $cfg = [pscustomobject]@{} }
# Respaldo de los ajustes previos (el desinstalador devuelve solo los que se cambian aqui)
if ((Test-Path $flowCfg) -and $cfg.Theme -ne 'Synthwave') { Copy-Item $flowCfg "$flowCfg.neon-respaldo" -Force }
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
        try { & winget install --id Microsoft.PowerShell -e --silent --accept-package-agreements --accept-source-agreements | Out-Null } catch {}
        if ($LASTEXITCODE -ne 0) { Ok 'No se pudo instalar PowerShell 7 (sigue con el de Windows)' }
    }
    if (-not (Get-AppxPackage Microsoft.WindowsTerminal -ErrorAction SilentlyContinue)) {
        Ok 'Instalando Windows Terminal'
        try { & winget install --id Microsoft.WindowsTerminal -e --silent --accept-package-agreements --accept-source-agreements | Out-Null } catch {}
        if ($LASTEXITCODE -ne 0) { Ok 'No se pudo instalar Windows Terminal' }
    }
}
try { & "$Origen\scripts\terminal.ps1" } catch { Ok "No se pudo aplicar el estilo a la terminal: $_" }   # no detiene el resto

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
# Se lanza sin permisos de admin (a traves de explorer) como cualquier app normal. Hay que esperar a que explorer
# vuelva: si no esta corriendo, el nuevo explorer (y todo lo que abra) quedaria con permisos de administrador.
$sesion = (Get-Process -Id $PID).SessionId
$listo = $false
foreach ($n in 1..30) {
    if (Get-Process explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sesion }) { $listo = $true; break }
    Start-Sleep -Milliseconds 500
}
if ($listo) {
    Start-Sleep -Seconds 2
    Start-Process explorer.exe -ArgumentList "`"$glazeExe`""
    Start-Process explorer.exe -ArgumentList "`"$env:LOCALAPPDATA\FlowLauncher\Flow.Launcher.exe`""
} else { Ok 'El escritorio de Windows no volvio a tiempo: cierra sesion y vuelve a entrar para arrancar neon-win.' }
Remove-CarpetaSegura $tmp   # descargas temporales
if ($PSScriptRoot -like "$env:SystemRoot\Temp\neon-win-*") { Remove-CarpetaSegura $PSScriptRoot }   # copia privada del instalador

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
try { Stop-Transcript | Out-Null } catch {}
