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
function claro(x, z) { const a = Math.atan2(z - 8, x - 2), k = 1 + 0.12 * Math.sin(3 * a + 1) + 0.07 * Math.sin(7 * a + 2); return Math.hypot((x - 2) / 40, (z - 8) / 42) / k; }
const CIRCULO = [-4, -78];
function geoDe(f) {
  const partes = []; f({ geo: (k, g) => partes.push(g.index ? g.toNonIndexed() : g) });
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
  { const pts = []; for (let k = 0; k < 72; k++) { const a = k / 72 * Math.PI * 2, kk = 1 + 0.12 * Math.sin(3 * a + 1) + 0.07 * Math.sin(7 * a + 2); pts.push(new THREE.Vector2(2 + Math.cos(a) * 40 * kk * 1.02, -(8 + Math.sin(a) * 42 * kk * 1.02))); }
    const g = new THREE.ShapeGeometry(new THREE.Shape(pts)); g.rotateX(-Math.PI / 2); g.translate(0, 0.004, 0); lote.geo('hierba', g); }
  // camino de tierra que llega serpenteando por el bosque hasta la verja (no hay carretera: la casa está aislada)
  const carretera = [[-205, 150], [-160, 132], [-122, 120], [-92, 98], [-66, 86], [-40, 78], [-22, 66], [-9, 57], [-1, 52]];
  vetar(cinta(lote, 'camino', carretera, 4.2, 0.012, 1), 4);
  { const g = new THREE.CircleGeometry(6.5, 24); g.rotateX(-Math.PI / 2); g.translate(-0.5, 0.013, 51.5); lote.geo('camino', g); vetar([new THREE.Vector3(-0.5, 0, 51.5)], 8); }
  // senderos de tierra: alrededor de la casa por el borde del claro, al cobertizo, a los coches y al círculo de piedras
  const SENDEROS = [
    [[[-4, 41], [-22, 37], [-34, 21], [-37, 2], [-32, -17], [-18, -29], [-0.5, -33], [16, -29], [30, -19], [36, -3], [38, 13], [31, 29], [14, 40]], 1.5, true],
    [[[-0.5, -13.4], [-1.5, -22], [-0.5, -33], [-7, -46], [-2, -58], [-6, -69], CIRCULO], 1.3],
    [[[17.9, 0.4], [21, -3.5], [23.4, -8]], 1.2],
    [[[17.9, 0.6], [23, 7], [28.5, 14.5]], 1.2],
    [[[6, 52], [17, 49], [27, 40], [32, 27]], 2.4],                 // antiguo camino de los coches
  ];
  SENDEROS.forEach(([pts, w, cerr], i) => vetar(cinta(lote, 'camino', pts, w, 0.014 + i * 0.001, 3 + i, !!cerr), 2));
  vetar([new THREE.Vector3(CIRCULO[0], 0, CIRCULO[1])], 10);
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
  const arboles = [];
  for (let i = 0; i < 40000 && arboles.length < 2600; i++) {
    const x = (r2() * 2 - 1) * (MAPA_R - 5), z = (r2() * 2 - 1) * (MAPA_R - 5); if (!libre(x, z, 1)) continue;
    const d = claro(x, z); if (d > 1.5 && r2() < 0.25) continue;
    arboles.push([x, z, 0.65 + r2() * 0.8, r2() * 6.3]);
  }
  instancias(bosque, 'corteza', VAR, arboles);
  const ARB = []; for (let k = 0; k < 5; k++) ARB.push(geoDe(l => arbol(l, 0, 0, 2.4, 300 + k * 131)));
  const arbustos = []; for (let i = 0; i < 20000 && arbustos.length < 900; i++) { const x = (r2() * 2 - 1) * 160, z = (r2() * 2 - 1) * 160; if (libre(x, z, 0.9)) arbustos.push([x, z, 0.7 + r2() * 0.8, r2() * 6.3]); }
  instancias(bosque, 'corteza', ARB, arbustos);
  const ROC = []; for (let k = 0; k < 4; k++) ROC.push(geoDe(l => { const g = new THREE.DodecahedronGeometry(0.6, 0); g.scale(1.2, 0.6 + k * 0.1, 1); l.geo('roca', g); }));
  const rocas = []; for (let i = 0; i < 8000 && rocas.length < 320; i++) { const x = (r2() * 2 - 1) * 170, z = (r2() * 2 - 1) * 170; if (libre(x, z, 0.95)) rocas.push([x, z, 0.5 + r2() * 1.4, r2() * 6.3, 0.1]); }
  instancias(bosque, 'roca', ROC, rocas);
  const TRO = [geoDe(l => { const g = new THREE.CylinderGeometry(0.25, 0.35, 7, 7); g.rotateZ(Math.PI / 2); g.translate(0, 0.3, 0); l.geo('corteza', g); })];
  const troncos = []; for (let i = 0; i < 6000 && troncos.length < 140; i++) { const x = (r2() * 2 - 1) * 170, z = (r2() * 2 - 1) * 170; if (libre(x, z, 1.05)) troncos.push([x, z, 0.7 + r2() * 0.6, r2() * 6.3]); }
  instancias(bosque, 'corteza', TRO, troncos);
  for (const [x, z, t] of [[-0.5, 47, 'Verja y jardín'], [33, 25, 'Coches abandonados'], [27, -5, 'Cobertizo'], [CIRCULO[0], CIRCULO[1] - 4.5, 'Círculo de piedras'], [-37, 6, 'Sendero del claro'], [-12, 30, 'Jardín'], [-42, 82, 'Camino de tierra'], [-60, -40, 'Bosque de Greywood']])
    etiqueta('ext', new THREE.Vector3(x, 1.6, z), t, 'sala');
}
