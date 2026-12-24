# neon-win - suspende el equipo. (rundll32 powrprof.dll,SetSuspendState hiberna si la hibernacion esta activa)
Add-Type -AssemblyName System.Windows.Forms
[void][System.Windows.Forms.Application]::SetSuspendState([System.Windows.Forms.PowerState]::Suspend, $false, $false)
