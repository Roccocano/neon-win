# neon-win - mantiene oculta la barra de tareas de Windows (principal y de otros monitores).
# Se lanza desde GlazeWM al arrancar. Con -Mostrar termina la copia que la oculta y la devuelve.
# Si GlazeWM se cierra o falla, la barra de tareas vuelve sola.
param([switch]$Mostrar)

Add-Type -Namespace Neon -Name Win -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr p, IntPtr a, string c, string t);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
'@

function Set-Barra([IntPtr]$h, [bool]$ver) {   # solo toca la ventana si hace falta
    if ([Neon.Win]::IsWindowVisible($h) -ne $ver) { [void][Neon.Win]::ShowWindow($h, $(if ($ver) { 5 } else { 0 })) }
}
function Set-Barras([bool]$ver) {
    $h = [Neon.Win]::FindWindow('Shell_TrayWnd', $null)
    if ($h -ne [IntPtr]::Zero) { Set-Barra $h $ver }
    $s = [IntPtr]::Zero
    while (($s = [Neon.Win]::FindWindowEx([IntPtr]::Zero, $s, 'Shell_SecondaryTrayWnd', $null)) -ne [IntPtr]::Zero) {
        Set-Barra $s $ver
    }
}
function Wait-Turno($mutex, [int]$ms) {
    # Si la copia anterior murio sin soltar el mutex, el turno pasa a esta
    try { return $mutex.WaitOne($ms) } catch [Threading.AbandonedMutexException] { return $true }
}

$mutex = New-Object Threading.Mutex($false, 'Local\neon-win-barra-tareas')   # una sola copia corriendo
$parar = New-Object Threading.EventWaitHandle($false, [Threading.EventResetMode]::ManualReset, 'Local\neon-win-barra-tareas-parar')

if ($Mostrar) {
    [void]$parar.Set()                      # avisa a la copia que la oculta para que termine
    $turno = Wait-Turno $mutex 5000
    Set-Barras $true
    if ($turno) { $mutex.ReleaseMutex() }
    return
}

if (-not (Wait-Turno $mutex 5000)) { return }
try {
    [void]$parar.Reset()
    $wm = $null
    while ($true) {              # explorer la vuelve a mostrar a veces (reinicio, Win+T...): se oculta de nuevo
        if (-not $wm -or $wm.HasExited) {
            $wm = Get-Process glazewm -ErrorAction SilentlyContinue | Select-Object -First 1
            if (-not $wm) { break }
        }
        Set-Barras $false
        if ($parar.WaitOne(2500)) { break }
    }
} finally {
    Set-Barras $true
    $mutex.ReleaseMutex()
}
