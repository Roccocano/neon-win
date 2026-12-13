// Utilidades compartidas por las dos barras
import * as zebar from 'https://esm.sh/zebar@3';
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

export const esc = (s) =>
  String(s ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

export function etiquetaEscritorio(w) {
  const icono = ICONOS[w.name] ? ICONOS[w.name] + '  ' : '';
  const nom = w.displayName ? `<span class="nom">${esc(w.displayName)}</span>` : '';
  return `${esc(w.name)}: ${icono}${nom}`;
}

// Dibuja los botones de escritorios; clic = enfocar ese escritorio
export function pintarEscritorios(cont, glazewm, conClases) {
  if (!glazewm) { cont.innerHTML = ''; return; }
  cont.innerHTML = glazewm.currentWorkspaces
    .map((w) => {
      const clase = w.hasFocus ? 'activo' : (conClases && w.isDisplayed ? 'visible' : '');
      return `<div class="ws ${clase}" data-ws="${esc(w.name)}">${etiquetaEscritorio(w)}</div>`;
    })
    .join('');
  cont.querySelectorAll('.ws').forEach((el) =>
    el.addEventListener('click', () => glazewm.runCommand(`focus --workspace ${el.dataset.ws}`)),
  );
}

// "123.4 MB" a partir de un DataSizeMeasure de Zebar
export function tam(m, dec = 1) {
  if (!m) return '?';
  return `${Number(m.siValue).toFixed(dec)} ${m.siUnit}`;
}

export const dos = (n) => String(n).padStart(2, '0');
