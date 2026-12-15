
// =====================================================================================================
//  OBRA DE GREYWOOD
// =====================================================================================================
// ---------------------------------------------------------------------------------- escaleras
function escalerasG() {
  // escalera principal de lujo: primer tramo hacia el norte junto al muro oeste del vestíbulo, rellano y segundo
  // tramo hacia el este junto al muro del pasillo trasero
  let lote = new Lote(G['0'].base);
  const y0 = 0.8, ym = 2.6, y1 = 4.4;
  tramoLujo(lote, [-3.1, 1.6], [-3.1, -2.4], 1.6, y0, ym, { abiertos: [-1], muro: 1, arranque: true, lampara: true });
  rellanoLujo(lote, [-3.93, -4.93], [-2.3, -2.4], ym);
  tramoLujo(lote, [-2.3, -4.15], [1.5, -4.15], 1.55, ym, y1, { abiertos: [-1], muro: 1, pilarFin: true });
  pilarEsc(lote, -2.36, ym, -2.46, 1.1, 'bola_colgante');
  cuadro(lote, -3.93, ym + 1.7, -3.6, 1, 0, 0.9, 1.2);
  // bajada al sótano: escalera de madera con barandilla alrededor del hueco
  tramo(lote, [4.5, -6.3], [4.5, -1.3], 1.8, -2.6, y0, { pasamanos: true, lados: [-1] });
  barandilla(lote, [[3.6, -1.6], [3.6, -4.85], [5.4, -4.85]], y0);
  lote.cerrar();
  // segunda planta: balaustrada del hueco, araña y escalera a la tercera planta
  lote = new Lote(G['1'].base);
  barandillaLujo(lote, [[-3.85, 1.8], [1.5, 1.8], [1.5, -3.3]], y1);
  arana(lote, -0.4, 7.75, -0.8);
  tramoLujo(lote, [1.8, -8.2], [-3.4, -8.2], 1.45, y1, 7.9, { abiertos: [1], muro: -1, pilarIni: true, pilarFin: true });   // sube hacia el oeste: el pie queda libre junto al pasillo
  lote.cerrar();
  lote = new Lote(G['2'].base);
  barandillaLujo(lote, [[-0.2, -8.9], [-0.2, -7.45], [-2.2, -7.45]], 7.9);
  escalaMano(lote, 7.2, 8.4, 7.9, 10.9, 0);
  lote.cerrar();
  // escalera antigua de piedra: del sótano a las cámaras, entre muros de roca
  lote = new Lote(G['-2'].base);
  tramo(lote, [-0.5, -18.0], [-0.5, -11.2], 1.6, -8.0, -2.6, { pasamanos: true, lados: [1], alfombra: false, clave: 'piedra' });
  for (const s of [-1, 1]) lote.caja('roca', -0.5 + s * 1.05, -4.6, -14.6, 0.5, 7.0, 6.9);
  lote.cerrar();
  // trampilla exterior del almacén del sótano: escalones de piedra que suben al jardín oeste
  lote = new Lote(G['-1'].base);
  tramo(lote, [-13.6, -6.0], [-16.8, -6.0], 1.4, -2.6, 0.0, { pasamanos: false, alfombra: false, clave: 'piedra' });
  for (const s of [-1, 1]) lote.caja('piedra', -15.2, -1.3, -6 + s * 0.85, 3.4, 2.6, 0.3);
  lote.cerrar();
  etiqueta('0', new THREE.Vector3(-1.6, 2.0, 2.8), '▲ Escalera principal', 'esca');
  etiqueta('0', new THREE.Vector3(4.5, 1.6, -3.2), '▲ Al sótano', 'esca');
  etiqueta('1', new THREE.Vector3(-0.8, 5.8, -8.2), '▲ A la tercera planta', 'esca');
  etiqueta('-1', new THREE.Vector3(4.5, -1.2, -5.0), '▲ A la primera planta', 'esca');
  etiqueta('-2', new THREE.Vector3(-0.5, -6.0, -14.6), '▲ Escalera antigua', 'esca');
}

// ---------------------------------------------------------------------------------- porches y balcones
function porcheG() {
  const lote = new Lote(G['0'].ext);
  const yP = 0.8, ySup = 3.85;
  // basamento de piedra bajo el porche y celosía de madera (rota junto a la escalera del este: escondite)
  for (const [a, b] of [[[-9.6, 12], [16, 12]], [[16, 12], [16, -2]]]) {
    lote.muro('piedra', a, b, 0, 0.12, 0.34);
    const L = Math.hypot(b[0] - a[0], b[1] - a[1]), ang = -Math.atan2(b[1] - a[1], b[0] - a[0]);
    for (let s2 = 0.25; s2 < L; s2 += 0.5) {
      const p = [a[0] + (b[0] - a[0]) * s2 / L, a[1] + (b[1] - a[1]) * s2 / L];
      if (Math.abs(p[0] + 0.5) < 2.0 && p[1] > 11.9) continue;                 // escalinata
      if (p[0] > 15.9 && p[1] > -1.2 && p[1] < 2.2) continue;                  // escalones del este
      if (p[0] > 15.9 && p[1] > 4.8 && p[1] < 6.8) continue;                   // la celosía rota
      if (Math.hypot(p[0] - 15.0, p[1] - 11.2) < 2.5) continue;               // bajo la glorieta
      for (const d of [1, -1]) lote.caja('madera', p[0], 0.36, p[1], 0.04, 0.72, 0.04, ang, 0, d * 0.7);
    }
    lote.muro('madera', a, b, 0.6, 0.66, 0.08);
  }
  // columnas torneadas, viga, friso de husillos y ménsulas curvas a los dos lados de cada columna
  const GZ = { cx: 15.0, cz: 11.2, r: 2.3 };            // glorieta redonda en la esquina del porche
  const cols = [];
  for (const x of [-9.2, -6.7, -4.2, -2.1, 1.1, 3.3, 5.8, 8.3, 10.8]) cols.push([x, 11.75, [1, 0]]);
  for (const z of [6.5, 3.9, 1.5, -1.75]) cols.push([15.75, z, [0, 1]]);
  const mensula = (x, z, u, sgn) => {
    const sh = new THREE.Shape(); sh.moveTo(0, 0); sh.lineTo(0.5, 0); sh.quadraticCurveTo(0.12, -0.1, 0, -0.5); sh.lineTo(0, 0);
    const g = new THREE.ExtrudeGeometry(sh, { depth: 0.06, bevelEnabled: false }); g.translate(0, 0, -0.03); g.scale(sgn, 1, 1);
    g.rotateY(-Math.atan2(u[1], u[0])); g.translate(x, ySup - 0.36, z); lote.geo('moldura', g);
  };
  for (const [x, z, u] of cols) { columna(lote, x, z, yP, ySup, 0.1); mensula(x, z, u, 1); mensula(x, z, u, -1); }
  const vigas = [[[-9.6, 11.75], [12.9, 11.75]], [[15.75, 8.9], [15.75, -2]]];
  for (const [a, b] of vigas) {
    lote.muro('moldura', a, b, ySup - 0.02, ySup + 0.2, 0.22);
    const L = Math.hypot(b[0] - a[0], b[1] - a[1]);
    for (let s = 0.12; s < L; s += 0.16) { const g = GEO_BAL.clone(); g.scale(0.55, 0.4, 0.55); g.translate(a[0] + (b[0] - a[0]) * s / L, ySup - 0.33, a[1] + (b[1] - a[1]) * s / L); lote.geo('moldura', g); }
    lote.muro('moldura', a, b, ySup - 0.36, ySup - 0.32, 0.1);
  }
  // balaustrada entre columnas (menos en las escaleras y en la entrada de la glorieta)
  barandilla(lote, [[-9.4, 11.75], [-2.3, 11.75]], yP, 'moldura');
  barandilla(lote, [[1.3, 11.75], [12.8, 11.75]], yP, 'moldura');
  barandilla(lote, [[15.75, 8.8], [15.75, 1.4]], yP, 'moldura');
  barandilla(lote, [[15.75, -0.6], [15.75, -1.9], [13.1, -1.9]], yP, 'moldura');
  // glorieta: suelo redondo, ocho columnas, friso de husillos, barandilla curva y cúpula baja
  { const { cx, cz, r } = GZ;
    lote.cil('piedra', cx, 0, cz, r - 0.05, yP - 0.2, 28); lote.cil('suelo_porche', cx, yP - 0.2, cz, r + 0.05, 0.2, 28);
    const ang = (k) => k / 8 * Math.PI * 2 + Math.PI / 8, P = (k, rr = r - 0.15) => [cx + Math.cos(ang(k)) * rr, cz + Math.sin(ang(k)) * rr];
    for (let k = 0; k < 8; k++) { const [x, z] = P(k); columna(lote, x, z, yP, ySup, 0.09); }
    for (const [yy, tt] of [[ySup + 0.08, 0.12], [ySup - 0.34, 0.04]]) { const g = new THREE.TorusGeometry(r - 0.15, tt, 6, 40); g.rotateX(Math.PI / 2); g.translate(cx, yy, cz); lote.geo('moldura', g); }
    for (let k = 0; k < 64; k++) { const a = k / 64 * Math.PI * 2, g = GEO_BAL.clone(); g.scale(0.55, 0.4, 0.55); g.translate(cx + Math.cos(a) * (r - 0.15), ySup - 0.33, cz + Math.sin(a) * (r - 0.15)); lote.geo('moldura', g); }
    for (let k = 0; k < 8; k++) {                       // barandilla entre columnas, salvo hacia el porche (oeste y norte)
      const a0 = ang(k), a1 = ang(k + 1), am = (a0 + a1) / 2; if (Math.cos(am) < -0.3 || Math.sin(am) < -0.3) continue;
      for (let j = 1; j < 6; j++) { const a = a0 + (a1 - a0) * j / 6, g = GEO_BAL.clone(); g.translate(cx + Math.cos(a) * (r - 0.15), yP + 0.13, cz + Math.sin(a) * (r - 0.15)); lote.geo('moldura', g); }
      for (const yy of [yP + 0.1, yP + 0.95]) { const g = new THREE.TorusGeometry(r - 0.15, 0.05, 4, 8, a1 - a0); g.rotateX(Math.PI / 2); g.rotateY(-a0); g.translate(cx, yy, cz); lote.geo('moldura', g); }
    }
    const cup = new THREE.SphereGeometry(r + 0.3, 28, 8, 0, Math.PI * 2, 0, Math.PI / 2); cup.scale(1, 0.62, 1); cup.translate(cx, ySup + 0.18, cz); lote.geo('techo', cup);
    { const g = new THREE.SphereGeometry(0.16, 10, 8); g.translate(cx, ySup + 0.18 + (r + 0.3) * 0.62 + 0.2, cz); lote.geo('metal', g); }
    for (let k = 0; k < 4; k++) { const top = yP - 0.16 * (k + 1); lote.caja('piedra', cx + 0.0, top / 2, cz + r + 0.16 + k * 0.32, 1.6, top, 0.32); }
  }
  // escalinata de la entrada y escalones de servicio al este
  const pelda = (cx, cz, ancho, k, dx, dz) => { const top = yP - 0.16 * (k + 1); lote.caja('piedra', cx + dx * k * 0.32, top / 2, cz + dz * k * 0.32, dx ? 0.32 : ancho, top, dz ? 0.32 : ancho); };
  for (let k = 0; k < 5; k++) pelda(-0.5, 12.16, 3.2 + k * 0.1, k, 0, 1);
  for (const s of [-1, 1]) { pedestal(lote, -0.5 + s * 1.9, 0, 13.8, 1.0, 0.45); }
  for (let k = 0; k < 5; k++) pelda(16.16, 0.0, 1.8, k, 1, 0);
  // tejadillo del porche (a un agua, cae hacia fuera); sobre la entrada y el lado este hay balcones planos
  for (const [x0, x1] of [[-9.8, -4], [3, 5.1], [10.9, 13.0]]) lote.caja('techo', (x0 + x1) / 2, 4.05, 10.6, x1 - x0, 0.12, 3.6, 0, 0.11);
  lote.caja('techo', 8, 3.95, 11.7, 5.8, 0.12, 1.5, 0, 0.11);
  lote.caja('techo', 14.6, 4.05, 5.6, 3.4, 0.12, 6.4, 0, 0, -0.11);
  // porche trasero: dos columnas, tejadillo y escalones al patio
  for (const x of [-3.6, 2.6]) columna(lote, x, -11.2, yP, 3.7, 0.1);
  lote.caja('techo', -0.5, 3.85, -10.3, 7.6, 0.12, 2.9, 0, -0.1);
  for (let k = 0; k < 5; k++) pelda(-0.5, -11.66, 2.2, k, 0, -1);
  lote.caja('piedra', -0.5, (yP - 0.2) / 2, -10.25, 7.0, yP - 0.2, 2.5);
  lote.cerrar();
  // balcones de la segunda planta
  const l2 = new Lote(G['1'].ext);
  barandilla(l2, [[-3.9, 9.1], [-3.9, 11.85], [2.9, 11.85], [2.9, 9.1]], 4.4, 'moldura', true);
  barandilla(l2, [[13.1, 3.9], [15.9, 3.9], [15.9, -1.9], [13.1, -1.9]], 4.4, 'moldura');
  barandilla(l2, [[6.1, -9.1], [6.1, -14.9], [11.9, -14.9], [11.9, -9.1]], 4.4, 'moldura');
  l2.cerrar();
}

// ---------------------------------------------------------------------------------- tejados, torre y chimeneas
const ARCO_COMPLETO = (() => { const p = []; for (let k = 0; k < 12; k++) { const a = k / 12 * Math.PI * 2; p.push([TORRE.cx + Math.cos(a) * TORRE.r, TORRE.cz + Math.sin(a) * TORRE.r]); } return p; })();
function tejadosG() {
  const lote = new Lote(tejado);
  const alero = 10.9;
  // antepecho bajo el alero y gran cornisa con modillones
  for (const [a, b] of [[[-13, -9], [13, -9]], [[13, -9], [13, 9]], [[13, 9], [-9.665, 9]], [[-13, 5.665], [-13, -9]]]) {
    lote.muro('muroExt', a, b, alero, alero + 0.35, 0.32);
    cornisa(lote, a, b, alero, 0.16, 0.7, true);
  }
  // cuatro aguas del cuerpo principal y dos hastiales hacia la fachada (el del archivo y el del cuarto de Maya)
  cuatroAguas(lote, -13, 13, -9, 9, alero + 0.35, 19.0, 0.5);
  for (let x = -3.9; x <= 3.9; x += 0.3) { lote.caja('metal', x, 19.28, 0, 0.025, 0.4, 0.025); const g = new THREE.TorusGeometry(0.1, 0.014, 4, 12); g.translate(x + 0.15, 19.36, 0); lote.geo('metal', g); }
  dosAguasZ(lote, -4.6, 3.6, -1, 9, alero + 0.35, 16.8, 0.5, [false, true]);
  feston(lote, -4.6, 3.6, 9, alero + 0.35, 16.8, 0.5); feston(lote, 4, 12, 9, alero + 0.35, 16.6, 0.5);
  dosAguasZ(lote, 4, 12, 0, 9, alero + 0.35, 16.6, 0.5, [false, true]);
  // buhardillas en los faldones norte, oeste y este
  buhardilla(lote, -7, -8.0, 12.0, 1.4, -1); buhardilla(lote, 10, -8.0, 12.0, 1.4, -1);
  buhardilla(lote, -12.2, -3, 12.0, 1.4, 'o'); buhardilla(lote, 12.2, -5, 12.0, 1.4, 'e');
  // torre: cornisa y chapitel cónico con su remate
  { const t = new THREE.TorusGeometry(TORRE.r + 0.18, 0.14, 6, 24); t.rotateX(Math.PI / 2); t.translate(TORRE.cx, alero + 0.1, TORRE.cz); lote.geo('moldura', t);
    const cx = TORRE.cx, cz = TORRE.cz, r = TORRE.r, y0 = alero + 0.3;
    const tambor = new THREE.CylinderGeometry(r - 0.06, r - 0.06, 2.0, 28, 1, true); tambor.translate(cx, y0 + 1.0, cz); lote.geo('muroEsc', tambor);
    for (const [yy, rr, tt] of [[y0 + 2.0, r + 0.22, 0.12], [y0 + 2.15, r + 0.32, 0.09]]) { const g = new THREE.TorusGeometry(rr, tt, 6, 32); g.rotateX(Math.PI / 2); g.translate(cx, yy, cz); lote.geo('moldura', g); }
    for (let k = 0; k < 6; k++) { const a = k / 6 * Math.PI * 2 + 0.3, nx = Math.cos(a), nz = Math.sin(a);
      const o = new THREE.CircleGeometry(0.34, 18); o.rotateY(Math.atan2(nx, nz)); o.translate(cx + nx * (r - 0.02), y0 + 1.05, cz + nz * (r - 0.02)); lote.geo('vitral', o);
      const m = new THREE.RingGeometry(0.34, 0.48, 18); m.rotateY(Math.atan2(nx, nz)); m.translate(cx + nx * (r + 0.0), y0 + 1.05, cz + nz * (r + 0.0)); lote.geo('moldura', m); }
    const cup = new THREE.SphereGeometry(r + 0.28, 28, 10, 0, Math.PI * 2, 0, Math.PI / 2); cup.scale(1, 0.78, 1); cup.translate(cx, y0 + 2.2, cz); lote.geo('techo', cup);
    for (let k = 0; k < 4; k++) { const g = new THREE.TorusGeometry(r + 0.3, 0.05, 4, 24, Math.PI); g.scale(1, 0.78, 1); g.rotateY(k * Math.PI / 4); g.translate(cx, y0 + 2.2, cz); lote.geo('metal', g); }
    lote.cil('metal', cx, y0 + 2.2 + (r + 0.28) * 0.78 - 0.05, cz, 0.12, 0.35, 10, 0.06);
    { const g = new THREE.SphereGeometry(0.2, 12, 8); g.translate(cx, y0 + 2.2 + (r + 0.28) * 0.78 + 0.45, cz); lote.geo('metal', g); } }
  // tejadillos de los miradores (el del comedor, de dos plantas; el de la biblioteca, de una)
  piramide(lote, BAHIA_COMEDOR, 7.9, [8, 8.9, 9.0], 0.35);
  piramide(lote, BAHIA_BIBLIO, 4.4, [-13, 5.4, -6], 0.3);
  // chimeneas: la del salón por fuera del muro oeste, la de la cocina y la de la caldera
  chimenea(lote, -13.62, 4.6, 0.0, 14.4);
  chimenea(lote, 7.0, -8.2, alero, 14.0);
  chimenea(lote, -1.0, -6.4, alero, 15.2);
  // cornisa en lo alto de los miradores
  for (let i = 0; i < BAHIA_COMEDOR.length - 1; i++) cornisa(lote, BAHIA_COMEDOR[i], BAHIA_COMEDOR[i + 1], 7.9, 0.18, 0.55);
  lote.cerrar();
}

// borde festoneado bajo las tablas del hastial
function feston(lote, x0, x1, z, alero, cumbre, vuelo) {
  const xm = (x0 + x1) / 2, sem = (x1 - x0) / 2 + vuelo, pend = (cumbre - alero) / ((x1 - x0) / 2), ye = alero - vuelo * pend, zf = z + vuelo - 0.04;
  for (const lado of [-1, 1]) {
    const L = Math.hypot(sem, cumbre - ye), n = Math.floor(L / 0.24);
    for (let k = 0; k < n; k++) { const t = (k + 0.5) / n, g = new THREE.CircleGeometry(0.11, 10, Math.PI, Math.PI); g.translate(xm + lado * sem * (1 - t), ye + (cumbre - ye) * t - 0.3, zf); lote.geo('moldura', g); }
  }
}
// ---------------------------------------------------------------------------------- detalles de las salas
function interioresG() {
  // cámaras: columnas de la galería, nichos, el sello con sus tres mecanismos y el derrumbe
  const lote = new Lote(G['-2'].muebles), y = NIVELES['-2'].y;
  for (const z of [-24, -27]) for (const x of [-2.4, 1.4]) columna(lote, x, z, y, y + 3.6, 0.2);
  for (const z of [-25.5, -28.5]) for (const s of [-1, 1]) lote.caja('roca', -0.5 + s * 2.35, y + 1.4, z, 0.3, 1.6, 1.0);
  { const cx = -0.5, cz = -36.6;
    for (const [r0, r1] of [[4.6, 4.8], [3.0, 3.15], [1.2, 1.32]]) { const g = new THREE.RingGeometry(r0, r1, 48); g.rotateX(-Math.PI / 2); g.translate(cx, y + 0.03, cz); lote.geo('sangre', g); }
    for (let k = 0; k < 8; k++) { const a = k / 8 * Math.PI * 2; const g = new THREE.BoxGeometry(3.4, 0.01, 0.06); g.translate(1.7 + 1.32, 0, 0); g.rotateY(a); g.translate(cx, y + 0.03, cz); lote.geo('sangre', g); }
    lote.cil('piedra', cx, y, cz, 1.0, 0.3, 24);
    for (let k = 0; k < 3; k++) { const a = Math.PI / 2 + k / 3 * Math.PI * 2, x = cx + Math.cos(a) * 3.8, z = cz + Math.sin(a) * 3.8; pedestal(lote, x, y, z, 1.1, 0.6); lote.cil('metal', x, y + 1.1, z, 0.22, 0.25, 12); }
    for (let k = 0; k < 8; k++) { const a = k / 8 * Math.PI * 2 + Math.PI / 8; columna(lote, cx + Math.cos(a) * 5.6, cz + Math.sin(a) * 5.6, y, y + 3.6, 0.22); }
    for (let k = 0; k < 4; k++) { const a = k / 4 * Math.PI * 2 + 0.4; lote.cil('metal', cx + Math.cos(a) * 1.5, y, cz + Math.sin(a) * 1.5, 0.05, 0.6, 6); }
  }
  for (let k = 0; k < 14; k++) { const g = new THREE.DodecahedronGeometry(0.3 + (k % 4) * 0.15); g.translate(-0.5 + ((k * 37) % 17) / 10 - 0.8, y + 0.25 + (k % 3) * 0.35, -47.5 - (k % 5) * 0.4); lote.geo('roca', g); }
  // altar de las ofrendas y lápidas de los nombres
  lote.cerrar();
}

// ---------------------------------------------------------------------------------- el terreno: camino, verja, jardín, cobertizo, coches, sendero, bosque y círculo de piedras
function coche(lote, x, z, yaw, mat = 'oxido', vuelco = 0) {
  const c = Math.cos(yaw), s = Math.sin(yaw), p = (dx, dz) => [x + dx * c - dz * s, z + dx * s + dz * c];
  lote.caja(mat, x, 0.62, z, 4.4, 0.7, 1.8, -yaw, 0, vuelco);
  const q = p(-0.3, 0); lote.caja(mat, q[0], 1.2, q[1], 2.3, 0.55, 1.6, -yaw, 0, vuelco);
  lote.caja('vidrio', q[0], 1.2, q[1], 2.32, 0.4, 1.62, -yaw);
  for (const [dx, dz] of [[1.4, 0.9], [1.4, -0.9], [-1.4, 0.9], [-1.4, -0.9]]) { const w = p(dx, dz); const g = new THREE.CylinderGeometry(0.33, 0.33, 0.22, 12); g.rotateX(Math.PI / 2); g.rotateY(-yaw); g.translate(w[0], 0.33, w[1]); lote.geo('metal', g); }
}
// árbol seco y retorcido: tronco en tres trozos que se tuercen, ramas que se abren y ramillas
// bulto irregular de hojas (esfera abollada)
function bulto(r, sem) {
  const g = new THREE.IcosahedronGeometry(r, 2), a = g.attributes.position;
  for (let j = 0; j < a.count; j++) { const x = a.getX(j), y = a.getY(j), z = a.getZ(j), f = 1 + 0.3 * Math.sin((x * 4.1 + sem) / r + y * 2.3 / r) * Math.cos((z * 3.7 - sem) / r - y * 1.9 / r); a.setXYZ(j, x * f, y * f, z * f); }
  g.computeVertexNormals(); return g;
}
function arbol(lote, x, z, h, semilla, hojas = false) {
  let r = semilla; const rnd2 = () => (r = (r * 16807) % 2147483647) / 2147483647;
  const seg = (p, q, r0, r1) => {
    const d = new THREE.Vector3().subVectors(q, p), L = d.length();
    const g = new THREE.CylinderGeometry(r1, r0, L, 6); g.translate(0, L / 2, 0);
    g.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.normalize())); g.translate(p.x, p.y, p.z);
    lote.geo('corteza', g);
  };
  const pts = [new THREE.Vector3(x, 0, z)], r0 = 0.18 + h * 0.018;
  let dx = (rnd2() - 0.5) * 0.5, dz = (rnd2() - 0.5) * 0.5;
  for (let k = 1; k <= 3; k++) { dx = -dx * 0.6 + (rnd2() - 0.5) * 0.9; dz = -dz * 0.6 + (rnd2() - 0.5) * 0.9; const p = pts[k - 1]; pts.push(new THREE.Vector3(p.x + dx, h * k / 3, p.z + dz)); }
  for (let k = 0; k < 3; k++) seg(pts[k], pts[k + 1], r0 * (1 - k * 0.3), r0 * (0.7 - k * 0.22));
  const nr = 4 + Math.floor(rnd2() * 3);
  for (let k = 0; k < nr; k++) {
    const t = 0.35 + rnd2() * 0.6, i = Math.min(2, Math.floor(t * 3)), f = t * 3 - i;
    const b = new THREE.Vector3().lerpVectors(pts[i], pts[i + 1], f);
    const a = rnd2() * Math.PI * 2, l = h * (0.18 + rnd2() * 0.22), sube = 0.3 + rnd2() * 0.7;
    const e = new THREE.Vector3(b.x + Math.cos(a) * l, b.y + l * sube, b.z + Math.sin(a) * l);
    seg(b, e, r0 * 0.32, 0.02);
    if (hojas) for (let j = 0; j < 4; j++) { const g = bulto(h * (0.035 + rnd2() * 0.04), j + k * 3); g.scale(1, 0.62, 1); g.translate(e.x + (rnd2() - 0.5) * 2.2, e.y + (rnd2() - 0.4) * 1.4, e.z + (rnd2() - 0.5) * 2.2); lote.geo('hojas', g); }
    for (let j = 0; j < 2; j++) { const a2 = a + (rnd2() - 0.5) * 1.6, l2 = l * 0.45; seg(e, new THREE.Vector3(e.x + Math.cos(a2) * l2, e.y + l2 * (rnd2() - 0.2), e.z + Math.sin(a2) * l2), 0.03, 0.01); }
  }
}
const bosque = new THREE.Group(); terreno.add(bosque);
// cinta de camino o sendero que sigue una curva, con el ancho un poco irregular
function cinta(lote, clave, pts, ancho, y, semilla, cerrado = false) {
  const curva = new THREE.CatmullRomCurve3(pts.map(p => new THREE.Vector3(p[0], 0, p[1])), cerrado, 'centripetal');
  const n = Math.max(8, Math.round(curva.getLength() / 0.8)), s = curva.getSpacedPoints(n), pos = [];
  const borde = s.map((p, i) => {
    const a = s[Math.max(0, i - 1)], b = s[Math.min(s.length - 1, i + 1)], t = new THREE.Vector3().subVectors(b, a).normalize();
    const w = ancho / 2 * (1 + 0.16 * Math.sin(i * 0.37 + semilla) + 0.08 * Math.sin(i * 1.31 + semilla * 2));
    return [[p.x + t.z * w, p.z - t.x * w], [p.x - t.z * w, p.z + t.x * w]];
  });
  for (let i = 0; i < borde.length - 1; i++) {
    const [l0, r0] = borde[i], [l1, r1] = borde[i + 1];
    pos.push(l0[0], y, l0[1], r0[0], y, r0[1], r1[0], y, r1[1], l0[0], y, l0[1], r1[0], y, r1[1], l1[0], y, l1[1]);
  }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.computeVertexNormals();
  g.setAttribute('uv', new THREE.Float32BufferAttribute(new Float32Array(pos.length / 3 * 2), 2));
  lote.geo(clave, g);
  return s;
}
// rejilla de 1 m que marca dónde no puede haber árboles (caminos, senderos, claros)
const MAPA_R = 210, MASK = new Uint8Array((MAPA_R * 2) * (MAPA_R * 2));
const celda = (x, z) => { const i = Math.floor(x) + MAPA_R, j = Math.floor(z) + MAPA_R; return i < 0 || j < 0 || i >= MAPA_R * 2 || j >= MAPA_R * 2 ? -1 : j * MAPA_R * 2 + i; };
function vetar(muestras, r) { for (const p of muestras) for (let dx = -r; dx <= r; dx++) for (let dz = -r; dz <= r; dz++) if (dx * dx + dz * dz <= r * r) { const c = celda(p.x + dx, p.z + dz); if (c >= 0) MASK[c] = 1; } }
// el claro de la casa: una elipse con el borde irregular (dentro, jardín y patio; fuera, el bosque)
function claro(x, z) { const a = Math.atan2(z, x - 1), k = 1 + 0.1 * Math.sin(3 * a + 1) + 0.06 * Math.sin(7 * a + 2); return Math.hypot((x - 1) / 25, z / 21) / k; }
const CIRCULO = [-4, -78];
function geoDe(f, clave = null) {
  const partes = []; f({ geo: (k, g) => { if (!clave || k === clave) partes.push(g.index ? g.toNonIndexed() : g); } });
  partes.forEach(g => { for (const k of Object.keys(g.attributes)) if (!['position', 'normal', 'uv'].includes(k)) g.deleteAttribute(k); if (!g.attributes.uv) g.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(g.attributes.position.count * 2), 2)); });
  return mergeGeometries(partes, false);
}
function instancias(grupo, clave, variantes, lista) {
  variantes.forEach((geo, k) => {
    const mias = lista.filter((_, i) => i % variantes.length === k); if (!mias.length) return;
    const im = new THREE.InstancedMesh(geo, MATS[estilo][clave], mias.length), m = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Vector3();
    mias.forEach(([x, z, esc, rot, y = 0, inc = 0], i) => { q.setFromEuler(new THREE.Euler(inc, rot, 0)); e.set(esc, esc, esc); m.compose(new THREE.Vector3(x, y, z), q, e); im.setMatrixAt(i, m); });
    im.userData.mat = clave; im.frustumCulled = false; grupo.add(im);
  });
}
function mapaG() {
  const lote = new Lote(terreno);
  // suelo del claro: hierba seca, con el borde irregular
  { const pts = []; for (let k = 0; k < 72; k++) { const a = k / 72 * Math.PI * 2, kk = 1 + 0.12 * Math.sin(3 * a + 1) + 0.07 * Math.sin(7 * a + 2); pts.push(new THREE.Vector2(1 + Math.cos(a) * 25 * kk * 1.3, -(Math.sin(a) * 21 * kk * 1.3))); }
    const g = new THREE.ShapeGeometry(new THREE.Shape(pts)); g.rotateX(-Math.PI / 2); g.translate(0, 0.004, 0); lote.geo('hierba', g); }
  // camino de tierra que llega serpenteando por el bosque hasta la verja (no hay carretera: la casa está aislada)
  const carretera = [[-205, 150], [-160, 132], [-122, 120], [-92, 98], [-66, 86], [-40, 78], [-22, 66], [-9, 57], [-1, 52]];
  vetar(cinta(lote, 'camino', carretera, 4.2, 0.012, 1), 4);
  { const g = new THREE.CircleGeometry(6.5, 24); g.rotateX(-Math.PI / 2); g.translate(-0.5, 0.013, 51.5); lote.geo('camino', g); vetar([new THREE.Vector3(-0.5, 0, 51.5)], 8); }
  // senderos de tierra: alrededor de la casa por el borde del claro, al cobertizo, a los coches y al círculo de piedras
  const SENDEROS = [
    [(() => { const p = []; for (let k = 0; k <= 26; k++) { const t = Math.PI * (0.68 + 1.54 * k / 26), r = 37 + 3 * Math.sin(k * 1.7) + 2.5 * Math.sin(k * 0.6 + 1); p.push([2 + Math.cos(t) * r, 6 + Math.sin(t) * r]); } return p; })(), 1.4],
    [[[-0.5, -13.4], [-1.5, -22], [-0.5, -33], [-7, -46], [-2, -58], [-6, -69], CIRCULO], 1.3],
    [[[17.9, 0.4], [21, -3.5], [23.4, -8]], 1.2],
    [[[17.9, 0.6], [23, 7], [28.5, 14.5]], 1.2],
    [[[6, 52], [17, 49], [27, 40], [32, 27]], 2.4],                 // antiguo camino de los coches
  ];
  SENDEROS.forEach(([pts, w, cerr], i) => vetar(cinta(lote, 'camino', pts, w, 0.014 + i * 0.001, 3 + i, !!cerr), 2));
  vetar([new THREE.Vector3(CIRCULO[0], 0, CIRCULO[1])], 10);
  vetar(Array.from({ length: 34 }, (_, i) => new THREE.Vector3(-0.5, 0, 13 + i)), 2);
  vetar([new THREE.Vector3(31.5, 0, 18.5)], 8); vetar([new THREE.Vector3(27, 0, -8)], 5);
  // camino de losas irregulares de la verja a la escalinata, con setos muertos a los lados
  let ss = 77; const r1 = () => (ss = (ss * 16807) % 2147483647) / 2147483647;
  for (let z = 14; z < 45.6; z += 0.62) for (const dx of [-0.42, 0.42]) { const w = 0.62 + r1() * 0.2; lote.caja('piedra', -0.5 + dx + (r1() - 0.5) * 0.08, 0.02, z + (r1() - 0.5) * 0.08, w, 0.05, 0.52 + r1() * 0.08, (r1() - 0.5) * 0.2); }
  for (let z = 17; z < 43; z += 1.5) for (const s of [-1, 1]) if (r1() > 0.3) lote.caja('arbol', -0.5 + s * 2.2, 0.32 + r1() * 0.2, z, 0.6, 0.64 + r1() * 0.4, 1.2);
  // verja de hierro del jardín (frente y costados), con la cancela y trozos caídos
  const barrotes = (a, b, huecos = []) => {
    const L = Math.hypot(b[0] - a[0], b[1] - a[1]), u = [(b[0] - a[0]) / L, (b[1] - a[1]) / L], ang = -Math.atan2(u[1], u[0]);
    for (let s2 = 0; s2 <= L; s2 += 0.25) {
      const x = a[0] + u[0] * s2, z = a[1] + u[1] * s2; if (huecos.some(([h0, h1]) => s2 > h0 && s2 < h1)) continue;
      const roto = Math.sin(s2 * 0.9 + a[0]) > 0.93; lote.cil('metal', x, 0, z, 0.014, roto ? 0.6 : 2.0, 5);
      if (!roto) { const g = new THREE.ConeGeometry(0.03, 0.12, 4); g.translate(x, 2.06, z); lote.geo('metal', g); }
    }
    for (const yb of [0.25, 1.8]) lote.caja('metal', (a[0] + b[0]) / 2, yb, (a[1] + b[1]) / 2, L, 0.05, 0.05, ang);
  };
  barrotes([-24, 46], [-3.05, 46]); barrotes([2.05, 46], [24, 46], [[6, 8.5]]);
  barrotes([-24, 46], [-24, 24], [[9, 12]]); barrotes([24, 46], [24, 24]);
  for (const x of [-24, 24]) { lote.caja('piedra', x, 1.2, 46, 0.6, 2.4, 0.6); urna(lote, x, 2.4, 46, 0.5); }
  for (const s of [-1, 1]) { const x = -0.5 + s * 2.2; lote.caja('piedra', x, 1.3, 46, 0.7, 2.6, 0.7); lote.caja('moldura', x, 2.68, 46, 0.86, 0.16, 0.86); urna(lote, x, 2.76, 46, 0.6); }
  for (let k = 0; k <= 8; k++) lote.cil('metal', -2.55 + k * 0.24, 0.05, 46, 0.016, 2.1, 5);
  lote.caja('metal', -1.6, 0.3, 46, 2.0, 0.05, 0.05); lote.caja('metal', -1.6, 1.9, 46, 2.0, 0.05, 0.05);
  { const a2 = 1.15, hx = 1.55; for (let k = 0; k <= 8; k++) lote.cil('metal', hx - Math.cos(a2) * k * 0.24, 0.05, 46 - Math.sin(a2) * k * 0.24, 0.016, 2.1, 5);
    for (const yb of [0.3, 1.9]) lote.caja('metal', hx - Math.cos(a2) * 0.96, yb, 46 - Math.sin(a2) * 0.96, 1.95, 0.05, 0.05, a2); }
  // el coche de Evan, parado delante de la verja
  coche(lote, 5.5, 53.5, 0.25, 'metal');
  // coches abandonados al final del antiguo camino (el de Maya entre los de otras víctimas)
  coche(lote, 28, 17, 0.4, 'oxido'); coche(lote, 33.5, 22, 2.0, 'oxido'); coche(lote, 35, 14.5, -1.1, 'oxido', 0.12);
  // cobertizo de Damian (puerta al oeste)
  { const x0 = 24, x1 = 30, z0 = -10.25, z1 = -5.75, h = 2.6;
    lote.muro('madera', [x0, z0], [x1, z0], 0, h, 0.12); lote.muro('madera', [x1, z0], [x1, z1], 0, h, 0.12); lote.muro('madera', [x1, z1], [x0, z1], 0, h, 0.12);
    lote.muro('madera', [x0, z1], [x0, -7.4], 0, h, 0.12); lote.muro('madera', [x0, -8.6], [x0, z0], 0, h, 0.12); lote.muro('madera', [x0, -8.6], [x0, -7.4], 2.1, h, 0.12);
    lote.caja('madera', 23.6, 1.05, -8.6 + 0.55, 0.05, 2.1, 1.1, 0.9);
    for (const s of [-1, 1]) lote.caja('techo', 27, h + 0.55, -8 + s * 1.2, 6.6, 0.1, 2.7, 0, s * 0.42);
    lote.caja('mueble', 29.4, 0.45, -8, 0.8, 0.9, 3.4); lote.cil('madera', 25, 0, -9.7, 0.25, 0.6, 10); }
  // trampilla exterior del sótano
  lote.caja('madera', -15.3, 0.55, -6.4, 3.4, 0.08, 0.9, 0, 0, 0.32); lote.caja('madera', -15.3, 0.55, -5.6, 3.4, 0.08, 0.9, 0, 0, 0.32);
  // círculo de piedras, en un claro pequeño en lo hondo del bosque
  for (let k = 0; k < 9; k++) { const a = k / 9 * Math.PI * 2, x = CIRCULO[0] + Math.cos(a) * 4.2, z = CIRCULO[1] + Math.sin(a) * 4.2; lote.caja('roca', x, 1.1, z, 0.7, 2.2 + (k % 3) * 0.3, 0.45, -a); }
  lote.caja('roca', CIRCULO[0], 0.35, CIRCULO[1], 2.0, 0.7, 1.2, 0.3);
  // unos pocos árboles secos dentro del claro, a los lados (no tapan la casa)
  for (const [x, z, h] of [[-16, 24, 14], [-21, 35, 17], [-29, 7, 15], [-27, -14, 16], [12, -24, 13]]) arbol(lote, x, z, h, Math.abs(x * 31 + z * 7));
  lote.cerrar();
  // el bosque: miles de árboles secos y retorcidos alrededor de todo (más densos en el borde del claro), arbustos muertos, troncos caídos y rocas
  let sb = 4471; const r2 = () => (sb = (sb * 16807) % 2147483647) / 2147483647;
  const libre = (x, z, d) => { const c = celda(x, z); return c >= 0 && !MASK[c] && claro(x, z) > d && Math.hypot(x - CIRCULO[0], z - CIRCULO[1]) > 9; };
  const VAR = []; for (let k = 0; k < 14; k++) VAR.push(geoDe(l => arbol(l, 0, 0, 16, 7001 + k * 977)));
  const VTR = [], VHO = []; for (let k = 0; k < 8; k++) { const f = l => arbol(l, 0, 0, 15, 9101 + k * 613, true); VTR.push(geoDe(f, 'corteza')); VHO.push(geoDe(f, 'hojas')); }
  const arboles = [], frondosos = [];
  for (let i = 0; i < 60000 && arboles.length + frondosos.length < 3300; i++) {
    const x = (r2() * 2 - 1) * (MAPA_R - 5), z = (r2() * 2 - 1) * (MAPA_R - 5); if (!libre(x, z, 1)) continue;
    const d = claro(x, z); if (d > 2.6 && r2() < 0.35) continue;
    (r2() < 0.32 ? frondosos : arboles).push([x, z, 0.65 + r2() * 0.8, r2() * 6.3]);
  }
  instancias(bosque, 'corteza', VAR, arboles);
  instancias(bosque, 'corteza', VTR, frondosos); instancias(bosque, 'hojas', VHO, frondosos);
  const ARB = []; for (let k = 0; k < 5; k++) ARB.push(geoDe(l => arbol(l, 0, 0, 2.4, 300 + k * 131)));
  const arbustos = []; for (let i = 0; i < 20000 && arbustos.length < 900; i++) { const x = (r2() * 2 - 1) * 160, z = (r2() * 2 - 1) * 160; if (libre(x, z, 0.9)) arbustos.push([x, z, 0.7 + r2() * 0.8, r2() * 6.3]); }
  instancias(bosque, 'corteza', ARB, arbustos);
  const ROC = []; for (let k = 0; k < 4; k++) ROC.push(geoDe(l => { const g = new THREE.DodecahedronGeometry(0.6, 0); g.scale(1.2, 0.6 + k * 0.1, 1); l.geo('roca', g); }));
  const rocas = []; for (let i = 0; i < 8000 && rocas.length < 320; i++) { const x = (r2() * 2 - 1) * 170, z = (r2() * 2 - 1) * 170; if (libre(x, z, 0.95)) rocas.push([x, z, 0.5 + r2() * 1.4, r2() * 6.3, 0.1]); }
  instancias(bosque, 'roca', ROC, rocas);
  const TRO = [geoDe(l => { const g = new THREE.CylinderGeometry(0.25, 0.35, 7, 7); g.rotateZ(Math.PI / 2); g.translate(0, 0.3, 0); l.geo('corteza', g); })];
  const troncos = []; for (let i = 0; i < 6000 && troncos.length < 140; i++) { const x = (r2() * 2 - 1) * 170, z = (r2() * 2 - 1) * 170; if (libre(x, z, 1.05)) troncos.push([x, z, 0.7 + r2() * 0.6, r2() * 6.3]); }
  instancias(bosque, 'corteza', TRO, troncos);
  for (const [x, z, t] of [[-0.5, 47, 'Verja'], [33, 25, 'Coches abandonados'], [27, -5, 'Cobertizo'], [CIRCULO[0], CIRCULO[1] - 4.5, 'Círculo de piedras'], [-37, 6, 'Sendero del claro'], [-12, 30, 'Jardín invadido por el bosque'], [-42, 82, 'Camino de tierra'], [-60, -40, 'Bosque de Greywood']])
    etiqueta('ext', new THREE.Vector3(x, 1.6, z), t, 'sala');
}

const vegetacion = new THREE.Group(); raiz.add(vegetacion);
function vegetacionG() {
  let sv = 9241; const r3 = () => (sv = (sv * 16807) % 2147483647) / 2147483647;
  const casa = CONTORNO['0'], porche = SALAS.find(s => s.n === 'Porche').p;
  const enLado = (m, lv) => { const c = CONTORNO[lv]; for (let i = 0; i < c.length; i++) if (dist2Seg(m, c[i], c[(i + 1) % c.length]) < 0.06) return true; return false; };
  const puertaExt = (m) => PUERTAS.some(d => d.lv === '0' && d.k === 'principal' && Math.hypot(d.a[0] - m[0], d.a[1] - m[1]) < 2.2);
  // hiedra: placas que trepan desde el suelo por cada muro de fuera (hasta la altura que tenga ese muro)
  const pos = [], uv = [];
  for (let i = 0; i < casa.length; i++) {
    const p = casa[i], q = casa[(i + 1) % casa.length], L = Math.hypot(q[0] - p[0], q[1] - p[1]); if (L < 0.6) continue;
    const u = [(q[0] - p[0]) / L, (q[1] - p[1]) / L], n = [u[1], -u[0]], mid = [(p[0] + q[0]) / 2, (p[1] + q[1]) / 2];
    const hmax = enLado(mid, '2') ? 10.9 : enLado(mid, '1') ? 7.9 : 4.4;
    const nPl = Math.max(1, Math.round(L / 2.4));
    for (let k = 0; k < nPl; k++) {
      if (r3() < 0.1) continue;
      const w = Math.min(L + 0.3, 2.4 + r3() * 3.4), c = L * (k + 0.5) / nPl + (r3() - 0.5) * 1.2, s0 = Math.max(-0.15, c - w / 2), s1 = Math.min(L + 0.15, c + w / 2);
      const m = [p[0] + u[0] * c, p[1] + u[1] * c]; if (puertaExt(m)) continue;
      const h = hmax * (0.55 + r3() * 0.5), off = 0.36 + r3() * 0.1, fl = r3() < 0.5;
      const A = [p[0] + u[0] * s0 + n[0] * off, p[1] + u[1] * s0 + n[1] * off], B = [p[0] + u[0] * s1 + n[0] * off, p[1] + u[1] * s1 + n[1] * off];
      const y0 = -0.1;
      pos.push(A[0], y0, A[1], B[0], y0, B[1], B[0], h, B[1], A[0], y0, A[1], B[0], h, B[1], A[0], h, A[1]);
      const u0 = fl ? 1 : 0, u1 = fl ? 0 : 1; uv.push(u0, 0, u1, 0, u1, 1, u0, 0, u1, 1, u0, 1);
    }
  }
  // hiedra también por la chimenea del salón
  { const x = -14.1, y1 = 11.5; pos.push(x, 0, 4.0, x, 0, 5.2, x, y1, 5.2, x, 0, 4.0, x, y1, 5.2, x, y1, 4.0); uv.push(0, 0, 1, 0, 1, 1, 0, 0, 1, 1, 0, 1); }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); g.computeVertexNormals();
  const hi = new THREE.Mesh(g, MATS[estilo].hiedra); hi.userData.mat = 'hiedra'; vegetacion.add(hi);
  // matorrales crecidos pegados a los cimientos y al porche, y otros por el claro y el bosque
  const VMA = []; for (let k = 0; k < 4; k++) VMA.push(geoDe(l => { const g2 = new THREE.IcosahedronGeometry(1, 2), a = g2.attributes.position;
    for (let j = 0; j < a.count; j++) { const x = a.getX(j), y = a.getY(j), z = a.getZ(j), f = 1 + 0.28 * Math.sin(x * 5.1 + k + y * 3.7) * Math.cos(z * 4.3 - y * 2.1); a.setXYZ(j, x * f, y * f, z * f); }
    g2.computeVertexNormals(); g2.scale(1.3, 0.85, 1.3); g2.translate(0, 0.55, 0); l.geo('hojas', g2); }));
  const vetos = [[-0.5, 13.2, 2.8], [16.9, 0.4, 2.2], [-0.5, -12.6, 2.6], [12.3, -12, 1.5], [9, -15.4, 1.6], [-15.3, -6, 2.4], [15, 13.9, 1.6]];
  const fuera = (x, z) => !dentroPol([x, z], casa) && !dentroPol([x, z], porche) && Math.hypot(x - 15, z - 11.2) > 2.5 && !vetos.some(([vx, vz, vr]) => Math.hypot(x - vx, z - vz) < vr);
  const cerca = (x, z) => { let d = 1e9; for (const pol of [casa, porche]) for (let i = 0; i < pol.length; i++) d = Math.min(d, dist2Seg([x, z], pol[i], pol[(i + 1) % pol.length])); return d; };
  const mat = [];
  for (let i = 0; i < 20000 && mat.length < 340; i++) { const x = -20 + r3() * 42, z = -21 + r3() * 39; if (!fuera(x, z)) continue; const d = cerca(x, z); if (d > 0.45 && d < 3.2) mat.push([x, z, 0.6 + r3() * 0.9, r3() * 6.3]); }
  for (let i = 0; i < 30000 && mat.length < 1300; i++) { const x = (r3() * 2 - 1) * 90, z = (r3() * 2 - 1) * 90, c = celda(x, z); if (c < 0 || MASK[c] || !fuera(x, z) || cerca(x, z) < 3) continue; mat.push([x, z, 0.5 + r3() * 1.1, r3() * 6.3]); }
  instancias(vegetacion, 'hojas', VMA, mat);
  // hierba alta y seca por todas partes, menos en los caminos
  const VPA = [geoDe(l => { for (let k = 0; k < 3; k++) { const g2 = new THREE.PlaneGeometry(1.4, 0.9); g2.translate(0, 0.45, 0); g2.rotateY(k * Math.PI / 3); l.geo('pasto', g2); } })];
  const pasto = [];
  for (let i = 0; i < 60000 && pasto.length < 6500; i++) { const x = (r3() * 2 - 1) * 75, z = (r3() * 2 - 1) * 75, c = celda(x, z); if (c < 0 || MASK[c] || !fuera(x, z) || cerca(x, z) < 0.3) continue; pasto.push([x, z, 0.6 + r3() * 0.9, r3() * 6.3]); }
  instancias(vegetacion, 'pasto', VPA, pasto);
}
// =====================================================================================================
//  ARMAR
// =====================================================================================================
function construir() {
  for (const s of SALAS) suelo(s.lv, s);
  for (const lv of ORDEN) murosNivel(lv);
  obraTuneles();
  escalerasG();
  porcheG();
  tejadosG();
  interioresG();
  for (const lv of ORDEN) mueblesNivel(lv);
  marcas();
  suelosExteriores();
  mapaG();
  vegetacionG();
  for (const lv of ORDEN) {
    const N = NIVELES[lv], c = lv === '-2' ? [-12, -36] : [-17.5, -11];
    etiqueta(lv, new THREE.Vector3(c[0], N.y + 0.4, c[1]), N.nombre.split(' · ')[0], 'nivel');
  }
}
