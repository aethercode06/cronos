function murosNivel(lv) {
  const N = NIVELES[lv], lote = new Lote(G[lv].base), puertas = puertasDe(lv);
  const y0 = N.y, y1 = N.y + N.h;
  const contorno = (CONTORNO[lv] || []).map(q => N.map(q[0], q[1]));
  const segsExt = [];
  for (let i = 0; i < contorno.length; i++) segsExt.push([contorno[i], contorno[(i + 1) % contorno.length]]);
  const claveInt = lv === '-2' ? 'roca' : lv === '-1' ? 'muroSot' : 'muroInt';
  const tInt = lv === '-2' ? 0.6 : lv === '-1' ? 0.22 : 0.14;
  const salasLv = SALAS.filter(s => s.lv === lv && !s.ext && !s.sinMuros);
  // --- interiores
  const hechos = [];
  for (const sala of salasLv) {
    const pts = sala.p.map(q => N.map(q[0], q[1]));
    for (let i = 0; i < pts.length; i++) {
      const a = pts[i], b = pts[(i + 1) % pts.length];
      const quitar = (p) => segsExt.some(s => dist2Seg(p, s[0], s[1]) < 0.22) || hechos.some(s => dist2Seg(p, s[0], s[1]) < 0.09) || !!enPuerta(p, puertas);
      for (const [p, q] of tramos(a, b, quitar)) { lote.muro(claveInt, p, q, y0, y1, tInt); hechos.push([p, q]); G[lv].muros.push([p, q, tInt]); }
      hechos.push([a, b]);
    }
  }
  // --- exteriores, con ventanas centradas en cada sala
  const vertices = salasLv.flatMap(s => s.p);
  for (const [a, b] of segsExt) {
    for (const [p, q] of tramos(a, b, (pt) => !!enPuerta(pt, puertas))) {
      const t = lv === '-1' ? 0.45 : 0.32, clave = lv === '-1' ? 'muroSot' : lv === '1' ? 'muroEsc' : 'muroExt';
      const L = Math.hypot(q[0] - p[0], q[1] - p[1]); if (L < 0.05) continue;
      const dir = [(q[0] - p[0]) / L, (q[1] - p[1]) / L], at = (s) => [p[0] + dir[0] * s, p[1] + dir[1] * s], nExt = [dir[1], -dir[0]];
      let plan = [];
      if (lv !== '-1') {
        const cortes = [0];
        for (const v of vertices) if (dist2Seg(v, p, q) < 0.05) { const s = (v[0] - p[0]) * dir[0] + (v[1] - p[1]) * dir[1]; if (s > 0.3 && s < L - 0.3) cortes.push(s); }
        cortes.push(L); cortes.sort((x, y) => x - y);
        for (let k = 0; k < cortes.length - 1; k++) {
          const s0 = cortes[k], s1 = cortes[k + 1]; if (s1 - s0 < 0.2) continue;
          for (const [c, w, tipo] of planVentanasG(lv, at(s0), at(s1), s1 - s0)) plan.push([s0 + c, w, tipo]);
        }
      }
      const [ys, yh] = ALTURA_VENT[lv] || [0.9, 2.75];
      let s0 = 0;
      for (const [c, w, tipo] of plan) {
        const h0 = c - w / 2, h1 = c + w / 2;
        lote.muro(clave, at(s0), at(h0), y0, y1, t);
        lote.muro(clave, at(h0), at(h1), y0, y0 + ys, t);
        lote.muro(clave, at(h0), at(h1), y0 + yh, y1, t);
        ventanaDeco(lote, at(h0), at(h1), dir, nExt, y0 + ys, y0 + yh, t, tipo, lv);
        { const m = at(c), ang = -Math.atan2(dir[1], dir[0]), hv = Math.abs(Math.sin(m[0] * 12.9898 + (m[1] + y0) * 78.233) * 43758.5453) % 1;
          if (hv < 0.24 && tipo !== 'palladiana') {        // tapiada con tablas
            for (let k2 = 0; k2 < 3; k2++) lote.caja('tabla', m[0] + nExt[0] * (t / 2 + 0.07), y0 + ys + (yh - ys) * (0.2 + 0.3 * k2), m[1] + nExt[1] * (t / 2 + 0.07), w + 0.3, 0.2, 0.04, ang, 0, (k2 - 1) * 0.1 + (hv - 0.12));
          } else if (hv < 0.42) lote.caja('negro', m[0] + nExt[0] * 0.02, y0 + (ys + yh) / 2, m[1] + nExt[1] * 0.02, w - 0.1, yh - ys - 0.1, 0.01, ang);   // cristal roto
          else if (lv !== '2') lote.caja('vitral', m[0] + nExt[0] * 0.03, y0 + yh - 0.2, m[1] + nExt[1] * 0.03, w - 0.14, 0.3, 0.012, ang); }
        s0 = h1;
      }
      lote.muro(clave, at(s0), q, y0, y1, t);
      G[lv].muros.push([p, q, t]);
      if (lv === '0' || lv === '1' || lv === '2') {
        const off = (pt, d) => [pt[0] + nExt[0] * d, pt[1] + nExt[1] * d];
        if (lv !== '0') {
          lote.muro('moldura', off(p, 0.2), off(q, 0.2), y0 - 0.05, y0 + 0.12, 0.12);
          lote.muro('moldura', off(p, 0.17), off(q, 0.17), y0 - 0.12, y0 - 0.05, 0.06);
          for (let k = 0.15; k < L - 0.1; k += 0.3) { const d = at(k); lote.caja('moldura', d[0] + nExt[0] * 0.2, y0 - 0.2, d[1] + nExt[1] * 0.2, 0.12, 0.12, 0.1, -Math.atan2(dir[1], dir[0])); }
        } else { lote.muro('piedra', off(p, 0.04), off(q, 0.04), 0, y0, t + 0.12); lote.muro('moldura', off(p, 0.1), off(q, 0.1), y0 - 0.04, y0 + 0.08, t); }
      }
    }
  }
  // esquineras de madera en las esquinas salientes
  if (lv === '0' || lv === '1' || lv === '2') for (let i = 0; i < contorno.length; i++) {
    const a = contorno[(i + contorno.length - 1) % contorno.length], v = contorno[i], b = contorno[(i + 1) % contorno.length];
    const d1 = [v[0] - a[0], v[1] - a[1]], d2 = [b[0] - v[0], b[1] - v[1]], l1 = Math.hypot(...d1), l2 = Math.hypot(...d2);
    if (l1 < 0.5 || l2 < 0.5 || Math.abs((d1[0] * d2[0] + d1[1] * d2[1]) / l1 / l2) > 0.2) continue;
    const p = [v[0] + (d1[1] / l1 + d2[1] / l2) * 0.13, v[1] + (-d1[0] / l1 - d2[0] / l2) * 0.13];
    if (dentroPol(p, contorno)) continue;
    lote.caja('moldura', p[0], y0 + N.h / 2, p[1], 0.22, N.h, 0.22);
  }
  for (const d of puertas) puertaPieza(lote, lv, d, segsExt);
  lote.cerrar();
}
// ventanas: una por cada sala que da a la fachada (dos si el muro es largo); la torre, solo en tres de sus caras
const ALTURA_VENT = { '0': [0.75, 2.75], '1': [0.8, 2.55], '2': [0.8, 2.05] };
const TIPO_PLANTA = { '0': 'fronton', '1': 'segmental', '2': 'medio_punto' };
function planVentanasG(lv, p, q, L) {
  if (L < 1.4) return [];
  const enTorre = (r) => Math.abs(Math.hypot(r[0] - TORRE.cx, r[1] - TORRE.cz) - TORRE.r) < 0.06;
  if (enTorre(p) && enTorre(q)) {
    const a = (Math.atan2((p[1] + q[1]) / 2 - TORRE.cz, (p[0] + q[0]) / 2 - TORRE.cx) * 180 / Math.PI + 360) % 360;
    return [60, 135, 205].some(t => Math.abs(a - t) < 18) ? [[L / 2, Math.min(0.95, L - 0.6), 'mirador']] : [];
  }
  const inclinado = Math.abs(q[0] - p[0]) > 0.05 && Math.abs(q[1] - p[1]) > 0.05;
  const tipo = inclinado ? 'mirador' : TIPO_PLANTA[lv];
  if (L < 3.3) return [[L / 2, Math.min(1.05, L - 0.7), tipo]];
  const n = Math.max(1, Math.round(L / 5.2)), out = [];
  if (n === 1 && L >= 6.5) return [[L / 2, lv === '2' ? 2.4 : 1.9, lv === '2' ? 'palladiana' : 'pareada']];
  for (let k = 0; k < n; k++) out.push([L * (k + 0.5) / n, 1.1, tipo]);
  return out;
}
