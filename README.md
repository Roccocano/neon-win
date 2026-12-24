# neon-win

El escritorio **Synthwave neón** de Arch (i3 + polybar + rofi + alacritty) llevado a Windows 10/11, con los mismos atajos de teclado usando la tecla **Super (Windows)**.

| En Arch      | En Windows        | Para qué                                      |
|--------------|-------------------|-----------------------------------------------|
| i3           | **GlazeWM**       | ventanas en mosaico, gaps, bordes neón, escritorios 1-6 |
| polybar      | **Zebar** (arriba)| escritorios · hora · batería, CPU, RAM, disco, red, volumen, bandeja |
| i3bar        | **Zebar** (abajo) | escritorios · modo · wifi, disco, CPU, GPU NVIDIA (uso y temperatura), temperatura |
| rofi         | **Flow Launcher** | lanzador de apps con `Super+D`                |
| alacritty    | **Windows Terminal + PowerShell 7** | la misma paleta, fuente y estilo |

## Instalar

Abre **CMD** y pega:

```cmd
powershell -NoProfile -ExecutionPolicy Bypass -Command "$d = Join-Path $env:TEMP ('neon-win-' + [IO.Path]::GetRandomFileName()); New-Item -ItemType Directory $d | Out-Null; $f = Join-Path $d 'install.ps1'; Invoke-WebRequest https://raw.githubusercontent.com/Roccocano/neon-win/main/install.ps1 -OutFile $f -UseBasicParsing; & $f"
```

O descarga [`install.cmd`](install.cmd) y dale doble clic.

Pide permisos de administrador una sola vez, instala los programas desde sus páginas oficiales de GitHub (versiones fijas, y solo si su SHA256 coincide), la fuente **CaskaydiaMono Nerd Font**, copia la configuración (respaldando la que hubiera como `*.neon-respaldo`; si reinstalas, tu versión editada queda en `%LOCALAPPDATA%\neon-win\anterior`), oculta la barra de tareas de Windows y deja todo arrancando al iniciar sesión.

> Tu usuario de Windows tiene que ser administrador (el de siempre en una PC personal).
> Si falta **PowerShell 7** o **Windows Terminal**, el instalador los pone con `winget`. La temperatura de GPU solo aparece con tarjeta NVIDIA (usa `nvidia-smi`); sin ella, esa parte de la barra se oculta sola. Con batería tampoco se consulta, para no gastar energía.

## Atajos

| Tecla                         | Acción                                  |
|-------------------------------|-----------------------------------------|
| `Super + Enter`               | terminal (PowerShell)                    |
| `Super + D`                   | lanzador de apps                        |
| `Super + J / K / Ñ`, flechas  | mover el foco ← ↓ →  (↑ = flecha)       |
| `Super + Shift + J / K / Ñ`, flechas | mover la ventana                 |
| `Super + 1…6`                 | ir al escritorio                        |
| `Super + Shift + 1…6`         | mandar la ventana a ese escritorio      |
| `Super + F`                   | pantalla completa                       |
| `Super + Shift + Space`       | flotante / mosaico                      |
| `Super + Shift + Q`           | cerrar ventana                          |
| `Super + R`                   | modo redimensionar (flechas, Esc sale)  |
| `Super + V`                   | cambiar dirección del mosaico           |
| `Super + Esc` / `Super + Shift + W` | menú: **a**pagar · **r**einiciar · **c**errar sesión · **b**loquear · **s**uspender |
| `Super + Shift + X`           | bloquear                                |
| `Super + P`                   | perfil de energía equilibrado ↔ rendimiento |
| `Shift + Impr Pant`           | captura de una región                   |
| `Super + Shift + R`           | recargar configuración                  |
| `Super + Shift + P`           | **pausar todos los atajos** (para jugar); la barra de abajo también deja de medir |
| `Super + Shift + E`           | salir de GlazeWM                        |

`Super + L` sigue siendo el bloqueo de Windows (el sistema no deja cambiarlo), por eso "arriba" es la flecha.

Barra superior: rueda del mouse sobre el volumen = ±5 %, botones `−` / `+`, clic en un escritorio = ir a él.

## Personalizar

| Archivo                                         | Qué cambia            |
|-------------------------------------------------|-----------------------|
| `%USERPROFILE%\.glzr\glazewm\config.yaml`       | atajos, gaps, colores de borde |
| `%USERPROFILE%\.glzr\zebar\synthwave\`          | las dos barras (HTML/CSS) |
| `settings.json` de Windows Terminal             | terminal (se respalda como `.neon-respaldo`) |
| `%APPDATA%\FlowLauncher\Themes\Synthwave.xaml`  | lanzador              |

Después de editar: `Super + Shift + R` (recarga GlazeWM y las barras). La terminal y Flow Launcher se recargan por su cuenta.

## Seguridad

- **GlazeWM 3.10.1**, **Zebar 3.3.1** y **Flow Launcher 2.1.4** se descargan en versiones fijas y no se ejecutan si su SHA256 no coincide con el de `install.ps1`. Lo mismo la fuente (Nerd Fonts 3.5.1). Para actualizar uno, cambia en `install.ps1` la versión, la URL y el hash juntos.
- La parte con permisos de administrador comprueba el SHA256 del instalador y lo ejecuta desde una carpeta en la que solo pueden escribir los administradores.
- Las barras usan una copia local de la librería de Zebar (`zebar/synthwave/zebar-3.3.1.js`, licencia GPL-3.0), no la descargan de internet.
- La barra inferior solo puede ejecutar el comando exacto de temperatura y `nvidia-smi` con sus argumentos fijos (`zpack.json`). Si cambias ese comando en `inferior.html`, cambia también su `argsRegex`.

## Si algo falla

- El instalador guarda su registro en `%LOCALAPPDATA%\neon-win\install.log`.
- "El SHA256 de ... no coincide": la descarga llegó alterada o incompleta. Vuelve a intentarlo; si se repite, no lo instales y revisa la página oficial del programa.
- Las barras no salen: `Get-Process glazewm,zebar` debe mostrar los dos. Si falta `zebar`: `& "$HOME\.glzr\neon\zebar.ps1"`.
- Aviso de atajo `Alt+Space` en Flow Launcher: otro programa (p. ej. la Paleta de comandos de PowerToys) lo usa; aquí Flow usa `Alt+F2`.
- Superposición de NVIDIA (FPS/GPU) encima de la barra: apágala en la app de NVIDIA, Configuración, Superposición.

## Desinstalar

```cmd
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ((irm https://raw.githubusercontent.com/Roccocano/neon-win/main/desinstalar.ps1) -join [char]10)"
```

Restaura las configuraciones anteriores (GlazeWM, Zebar, terminal y Flow Launcher) y la barra de tareas. Los programas quedan instalados; se quitan desde *Configuración › Aplicaciones*.

## Créditos

[GlazeWM](https://github.com/glzr-io/glazewm) y [Zebar](https://github.com/glzr-io/zebar) (glzr-io) · [Flow Launcher](https://github.com/Flow-Launcher/Flow.Launcher) (tema basado en *Darker*, MIT) · [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts).
