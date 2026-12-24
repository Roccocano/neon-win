# neon-win - arranca Zebar (las barras). Lo llama GlazeWM al iniciar y, con -Reiniciar, al recargar (Super+Shift+R).
# Se lanza con "cmd /c start /min": queda independiente de cualquier terminal y sus barras si se ven
# (Start-Process -WindowStyle Hidden o el arranque directo dejaban las barras ocultas).
param([switch]$Reiniciar)

$exe = $null
foreach ($c in "$env:ProgramFiles\glzr.io\Zebar\zebar.exe", "${env:ProgramFiles(x86)}\glzr.io\Zebar\zebar.exe", "$env:LOCALAPPDATA\Programs\Zebar\zebar.exe") {
    if (Test-Path -LiteralPath $c) { $exe = $c; break }
}
if (-not $exe) { $g = Get-Command zebar.exe -ErrorAction SilentlyContinue; if ($g) { $exe = $g.Source } }
if (-not $exe) { exit 1 }

if ($Reiniciar) {
    $viejos = @(Get-Process zebar -ErrorAction SilentlyContinue)
    if ($viejos) {
        $viejos | Stop-Process -Force -ErrorAction SilentlyContinue
        $viejos | Wait-Process -Timeout 5 -ErrorAction SilentlyContinue
    }
}
if (-not (Get-Process zebar -ErrorAction SilentlyContinue)) {
    Start-Process "$env:SystemRoot\System32\cmd.exe" -ArgumentList "/c start `"`" /min `"$exe`"" -WindowStyle Hidden
}
