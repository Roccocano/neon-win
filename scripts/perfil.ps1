# Super+P - alterna el plan de energia: Equilibrado <-> Alto rendimiento (como perfil.sh)
$actual = (powercfg /getactivescheme) -join ' '
$equilibrado = '381b4222-f694-41f0-9685-ff5bb260df2e'
$alto        = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
$neon        = '6e656f6e-2d77-4696-8e2d-706c616e3031'   # copia propia (id fijo: se crea una sola vez)
if ($actual -match $equilibrado) {
    powercfg /setactive $alto 2>$null
    if ($LASTEXITCODE -ne 0) {
        # Algunos portatiles no traen "Alto rendimiento": se crea a partir de la plantilla
        powercfg /setactive $neon 2>$null
        if ($LASTEXITCODE -ne 0) {
            powercfg /duplicatescheme $alto $neon 2>$null | Out-Null
            powercfg /setactive $neon 2>$null
        }
    }
    $msg = if ($LASTEXITCODE -eq 0) { 'Perfil: RENDIMIENTO' } else { 'Este equipo no permite Alto rendimiento' }
} else {
    powercfg /setactive $equilibrado
    $msg = 'Perfil: EQUILIBRADO'
}
# Aviso corto en pantalla
Add-Type -AssemblyName System.Windows.Forms
$n = New-Object System.Windows.Forms.NotifyIcon
$n.Icon = [System.Drawing.SystemIcons]::Information
$n.Visible = $true
$n.ShowBalloonTip(2000, 'neon-win', $msg, 'Info')
Start-Sleep -Seconds 3
$n.Dispose()
