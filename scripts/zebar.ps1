# neon-win - arranca Zebar. Lo llama GlazeWM (en una powershell oculta). Sin -WindowStyle Hidden: ocultaria tambien las barras.
$exe = $null
foreach ($c in "$env:ProgramFiles\glzr.io\Zebar\zebar.exe", "${env:ProgramFiles(x86)}\glzr.io\Zebar\zebar.exe", "$env:LOCALAPPDATA\Programs\Zebar\zebar.exe") {
    if (Test-Path $c) { $exe = $c; break }
}
if (-not $exe) { $g = Get-Command zebar.exe -ErrorAction SilentlyContinue; if ($g) { $exe = $g.Source } }
if (-not $exe) { exit 1 }
if (-not (Get-Process zebar -ErrorAction SilentlyContinue)) { Start-Process $exe }
