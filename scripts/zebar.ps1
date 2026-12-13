# neon-win - arranca Zebar (las barras). Lo llama GlazeWM al iniciar.
# Se lanza con "cmd /c start /min": queda independiente de cualquier terminal y sus barras si se ven
# (Start-Process -WindowStyle Hidden o el arranque directo dejaban las barras ocultas).
$exe = $null
foreach ($c in "$env:ProgramFiles\glzr.io\Zebar\zebar.exe", "${env:ProgramFiles(x86)}\glzr.io\Zebar\zebar.exe", "$env:LOCALAPPDATA\Programs\Zebar\zebar.exe") {
    if (Test-Path $c) { $exe = $c; break }
}
if (-not $exe) { $g = Get-Command zebar.exe -ErrorAction SilentlyContinue; if ($g) { $exe = $g.Source } }
if (-not $exe) { exit 1 }
if (-not (Get-Process zebar -ErrorAction SilentlyContinue)) {
    Start-Process cmd -ArgumentList "/c start `"`" /min `"$exe`"" -WindowStyle Hidden
}
