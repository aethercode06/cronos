// ===== exportación a Godot (solo en la copia de exportación) =====
const REG = { rampas: [], rellanos: [], barandas: [], columnas: [], inst: [] };
{ const o = tramo; tramo = function (lote, a, b, ancho, yA, yB) { REG.rampas.push({ a, b, ancho, yA, yB }); return o.apply(this, arguments); }; }
{ const o = tramoLujo; tramoLujo = function (lote, a, b, ancho, yA, yB) { REG.rampas.push({ a, b, ancho, yA, yB }); return o.apply(this, arguments); }; }
{ const o = rellanoLujo; rellanoLujo = function (lote, a, b, y) { REG.rellanos.push({ a, b, y }); return o.apply(this, arguments); }; }
{ const o = barandilla; barandilla = function (lote, pts, y) { REG.barandas.push({ pts, y }); return o.apply(this, arguments); }; }
{ const o = barandillaLujo; barandillaLujo = function (lote, pts, y) { REG.barandas.push({ pts, y }); return o.apply(this, arguments); }; }
{ const o = columna; columna = function (lote, x, z, y0, y1, r) { REG.columnas.push({ x, z, y0, y1, r: r ?? 0.13 }); return o.apply(this, arguments); }; }
{ const o = instancias; instancias = function (grupo, clave, variantes, lista) { REG.inst.push({ grupo: grupo === bosque ? 'bosque' : 'vegetacion', clave, variantes, lista }); return o.apply(this, arguments); }; }
window.__exportar = async () => {
  const LV = { '-2': 'Lm2', '-1': 'Lm1', '0': 'L0', '1': 'L1', '2': 'L2' };
  const sin = new Set(); for (const lv of ORDEN) sin.add(G[lv].marcas); sin.add(marcasExt);
  const cat = (o) => { let c = 'casa', lv = 'Lx'; for (let p = o; p; p = p.parent) { if (sin.has(p)) return null; if (p === bosque) return null; if (p === vegetacion) c = 'veg'; if (p === tejado) lv = 'Lt'; for (const k of ORDEN) { if (p === G[k].muebles) c = 'muebles'; if (p === G[k].base && lv === 'Lx') lv = LV[k]; } if (p === terreno && c === 'casa') c = 'terreno'; } return [c, lv]; };
  const escenas = { casa: new THREE.Scene(), muebles: new THREE.Scene(), terreno: new THREE.Scene(), veg: new THREE.Scene() };
  const mats = {};
  raiz.updateMatrixWorld(true);
  const lotes = {};
  raiz.traverse(o => {
    if (!o.isMesh || o.isInstancedMesh || !o.userData.mat || o.userData.suelos) return;
    const c = cat(o); if (!c) return;
    const g = o.geometry.clone(); g.applyMatrix4(o.matrixWorld);
    const clave = c[0] + '|' + c[1] + '|' + o.userData.mat;
    (lotes[clave] ||= []).push(g);
  });
  for (const k in lotes) {
    const [c, lv, m] = k.split('|');
    let geos = lotes[k].map(g => { g = g.index ? g.toNonIndexed() : g; for (const a of Object.keys(g.attributes)) if (!['position', 'normal', 'uv'].includes(a)) g.deleteAttribute(a); if (m !== 'hiedra' && g.attributes.uv) g.deleteAttribute('uv'); return g; });
    let geo = mergeGeometries(geos, false); if (!geo) continue;
    geo = mergeVertices(geo, 1e-4);
    const mt = mats[m] ||= new THREE.MeshStandardMaterial({ name: m });
    const me = new THREE.Mesh(geo, mt); me.name = c + '_' + lv + '_' + m; escenas[c].add(me);
  }
  // variantes de árboles, matorrales, hierba, rocas y troncos (mallas) + dónde va cada copia
  const instScene = new THREE.Scene(), inst = [];
  REG.inst.forEach((r, i) => r.variantes.forEach((geo, k) => {
    const items = r.lista.filter((_, j) => j % r.variantes.length === k).map(v => [+v[0].toFixed(2), +(v[4] || 0).toFixed(2), +v[1].toFixed(2), +v[2].toFixed(3), +v[3].toFixed(3)]);
    if (!items.length) return;
    let g = geo.clone(); if (r.clave !== 'pasto') g.deleteAttribute('uv'); g = mergeVertices(g, 1e-4);
    const nombre = `i${i}v${k}_${r.clave}`; const me = new THREE.Mesh(g, mats[r.clave] ||= new THREE.MeshStandardMaterial({ name: r.clave })); me.name = nombre; instScene.add(me);
    inst.push({ nombre, clave: r.clave, grupo: r.grupo, items });
  }));
  const exp = new GLTFExporter(), out = {};
  const b64 = (buf) => { let s = ''; const u = new Uint8Array(buf); for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode.apply(null, u.subarray(i, i + 32768)); return btoa(s); };
  for (const k in escenas) out[k + '.glb'] = b64(await exp.parseAsync(escenas[k], { binary: true, onlyVisible: false }));
  out['instancias.glb'] = b64(await exp.parseAsync(instScene, { binary: true, onlyVisible: false }));
  // datos para los choques y el juego
  const muros = []; for (const lv of ORDEN) { const N = NIVELES[lv]; for (const [p, q, t] of G[lv].muros) muros.push([lv, +p[0].toFixed(3), +p[1].toFixed(3), +q[0].toFixed(3), +q[1].toFixed(3), t, N.y, N.h]); }
  const suelos = SALAS.map(s => ({ lv: s.lv, n: s.n, t: s.t, ext: !!s.ext, y: NIVELES[s.lv].y, p: s.p, hue: s.hue || [] }));
  const muebles = []; for (const lv of ORDEN) for (const m of MUEBLES[lv] || []) muebles.push([lv, NIVELES[lv].y, ...m]);
  const puertas = PUERTAS.map(d => ({ lv: d.lv, a: d.a, w: d.w, k: d.k, y: NIVELES[d.lv].y, h: NIVELES[d.lv].h }));
  const datos = { niveles: NIVELES, muros, suelos, muebles, puertas, rampas: REG.rampas, rellanos: REG.rellanos, barandas: REG.barandas, columnas: REG.columnas, inst, torre: TORRE, salas: SALAS.map(s => ({ lv: s.lv, n: s.n, s: s.s || '', t: s.t, p: s.p, d: s.d })), marcas: MARCAS };
  out['datos.json'] = btoa(unescape(encodeURIComponent(JSON.stringify(datos))));
  const png = (t) => t.image.toDataURL('image/png').split(',')[1];
  out['pasto.png'] = png(TEX.pasto); out['hiedra_plano.png'] = png(TEX.hiedra);
  return out;
};
