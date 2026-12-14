# neon-win - mantiene oculta la barra de tareas de Windows (principal y de otros monitores).
# Se lanza desde GlazeWM al arrancar. Con -Mostrar la devuelve y termina.
param([switch]$Mostrar)

Add-Type -Namespace Neon -Name Win -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr p, IntPtr a, string c, string t);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
'@

function Set-Barras([int]$modo) {   # 0 = ocultar, 5 = mostrar
    $h = [Neon.Win]::FindWindow('Shell_TrayWnd', $null)
    if ($h -ne [IntPtr]::Zero) { [void][Neon.Win]::ShowWindow($h, $modo) }
    $s = [IntPtr]::Zero
    while (($s = [Neon.Win]::FindWindowEx([IntPtr]::Zero, $s, 'Shell_SecondaryTrayWnd', $null)) -ne [IntPtr]::Zero) {
        [void][Neon.Win]::ShowWindow($s, $modo)
    }
}

if ($Mostrar) { Set-Barras 5; return }

# Una sola copia corriendo
$mutex = New-Object Threading.Mutex($false, 'Global\neon-win-barra-tareas')
if (-not $mutex.WaitOne(0)) { return }

try {
    while ($true) {              # explorer la vuelve a mostrar a veces (reinicio, Win+T...): se oculta de nuevo
        Set-Barras 0
        Start-Sleep -Milliseconds 2500
    }
} finally { Set-Barras 5 }
