// Utilidades compartidas por las dos barras
// Copia local fija de la libreria (antes se cargaba de https://esm.sh/zebar@3 sin version exacta)
import * as zebar from './zebar-3.3.1.js';
export { zebar };

// Iconos Nerd Font de cada escritorio (igual que $ws1..$ws6 de i3)
const ICONOS = {
  '1': '\uf120', // terminal
  '2': '\uf0ac', // web
  '3': '\uf121', // código
  '4': '\uf07b', // carpetas
  '5': '\uf001', // media
  '6': '\uf013', // config
};

// Nombres de escritorio y de modo que se pasan a comandos de GlazeWM: solo letras, numeros, _ y -
export const nombreSeguro = (s) => /^[\p{L}\p{N}_-]+$/u.test(String(s ?? ''));

export const esc = (s) =>
  String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

// Cambia el HTML solo si es distinto: menos trabajo y los clics no se pierden por redibujar
const ultimo = new WeakMap();
export function poner(el, html) {
  if (ultimo.get(el) === html) return;
  ultimo.set(el, html);
  el.innerHTML = html;
}

// Intervalos (ms) comunes. Zebar comparte una sola lectura entre barras y monitores SOLO si la
// configuracion es identica, asi que las dos barras deben usar estos mismos objetos.
export const DATOS = {
  glazewm: { type: 'glazewm' },
  cpu: { type: 'cpu', refreshInterval: 5000 },
  memory: { type: 'memory', refreshInterval: 5000 },
  battery: { type: 'battery', refreshInterval: 30000 },
  disk: { type: 'disk', refreshInterval: 60000 },
  network: { type: 'network', refreshInterval: 5000 },
};

export function etiquetaEscritorio(w) {
  const icono = ICONOS[w.name] ? ICONOS[w.name] + '  ' : '';
  const nom = w.displayName ? `<span class="nom">${esc(w.displayName)}</span>` : '';
  return `${esc(w.name)}: ${icono}${nom}`;
}

// Dibuja los botones de escritorios; clic = enfocar ese escritorio
export function pintarEscritorios(cont, glazewm, conClases) {
  if (!glazewm) { cont.onclick = null; poner(cont, ''); return; }
  poner(cont, glazewm.currentWorkspaces
    .map((w) => {
      const clase = w.hasFocus ? 'activo' : (conClases && w.isDisplayed ? 'visible' : '');
      return `<div class="ws ${clase}" data-ws="${esc(w.name)}">${etiquetaEscritorio(w)}</div>`;
    })
    .join(''));
  cont.onclick = (e) => {
    const ws = e.target.closest('.ws')?.dataset.ws;
    if (ws && nombreSeguro(ws)) glazewm.runCommand(`focus --workspace ${ws}`);
  };
}

// "123.4 MB" a partir de un DataSizeMeasure de Zebar
export function tam(m, dec = 1) {
  if (!m) return '?';
  return `${Number(m.siValue).toFixed(dec)} ${m.siUnit}`;
}

export const dos = (n) => String(n).padStart(2, '0');
