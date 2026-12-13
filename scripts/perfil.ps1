# Super+P - alterna el plan de energia: Equilibrado <-> Alto rendimiento (como perfil.sh)
$actual = (powercfg /getactivescheme) -join ' '
$equilibrado = '381b4222-f694-41f0-9685-ff5bb260df2e'
$alto        = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
if ($actual -match $equilibrado) {
    powercfg /setactive $alto 2>$null
    if ($LASTEXITCODE -ne 0) {
        # Algunos portatiles no traen "Alto rendimiento": se crea a partir de la plantilla
        $nuevo = (powercfg /duplicatescheme $alto) -replace '.*?([0-9a-f-]{36}).*', '$1'
        powercfg /setactive $nuevo
    }
    $msg = 'Perfil: RENDIMIENTO'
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
