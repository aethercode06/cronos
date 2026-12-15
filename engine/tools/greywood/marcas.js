// ---------------------------------------------------------------------------------- marcas, pasajes, patrullas, zonas de la madre y loops
const marcasExt = new THREE.Group(); terreno.add(marcasExt);
function trazoC(lote, pts, y, grueso, guion, hueco, clave) {
  let acum = 0;
  for (let i = 0; i < pts.length - 1; i++) {
    const a = pts[i], b = pts[i + 1], L = Math.hypot(b[0] - a[0], b[1] - a[1]);
    for (let s = 0; s < L; s += 0.02) {
      if ((acum + s) % (guion + hueco) < 0.02) { const t0 = s / L, t1 = Math.min(1, (s + guion) / L); lote.muro(clave, [a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0], [a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1], y, y + 0.04, grueso); }
    }
    acum += L;
  }
}
function marcas() {
  for (const lv of ORDEN.concat(['ext'])) {
    const ext = lv === 'ext', y = ext ? 0.02 : NIVELES[lv].y, lote = new Lote(ext ? marcasExt : G[lv].marcas, false);
    for (const mk of MARCAS.filter(m => m.lv === lv)) {
      const sub = mk.s ? `<small>${mk.s}</small>` : '';
      if (mk.ruta) {
        const pat = mk.k === 'pat';
        trazoC(lote, mk.ruta, y + (pat ? 0.08 : 0.05), pat ? 0.13 : 0.1, pat ? 0.35 : 0.25, pat ? 0.22 : 0.15, pat ? 'rojo' : 'naranja');
        const c = mk.ruta[Math.floor(mk.ruta.length / 2)];
        etiqueta(lv, new THREE.Vector3(c[0], y + 0.5, c[1]), (pat ? '⚠ ' : '- - ') + mk.t + sub, pat ? 'pat' : 'sec');
        continue;
      }
      const c = mk.a;
      if (mk.k === 'esc') { lote.geo('naranja_suelo', anillo(c, y + 0.03, 0.45, 0.55)); etiqueta(lv, new THREE.Vector3(c[0], y + 1.1, c[1]), `<i>H</i>${mk.t}${sub}`, 'esc'); }
      if (mk.k === 'int') { lote.geo('naranja_suelo', anillo(c, y + 0.03, 0.3, 0.42)); etiqueta(lv, new THREE.Vector3(c[0], y + 0.9, c[1]), `✦ ${mk.t}${sub}`, 'int'); }
      if (mk.k === 'blq') { lote.geo('rojo', anillo(c, y + 0.03, 0.22, 0.32)); etiqueta(lv, new THREE.Vector3(c[0], y + 1.4, c[1]), `■ ${mk.t}${sub || '<small>cerrada</small>'}`, 'blq'); }
      if (mk.k === 'zona') {
        const g = new THREE.CircleGeometry(mk.r, 40); g.rotateX(-Math.PI / 2); g.translate(c[0], y + 0.035, c[1]); lote.geo('morado', g);
        lote.geo('morado_borde', anillo(c, y + 0.04, mk.r - 0.1, mk.r));
        etiqueta(lv, new THREE.Vector3(c[0] + mk.r * 0.6, y + 0.6, c[1] + mk.r * 0.6), `◉ ${mk.t}`, 'zona');
      }
    }
    for (const lp of LOOPS[lv] || []) {
      const curva = new THREE.CatmullRomCurve3(lp.map(q => new THREE.Vector3(q[0], y + 0.06, q[1])), false, 'centripetal');
      const muestras = curva.getSpacedPoints(Math.max(8, Math.round(curva.getLength() / 0.12)));
      trazoC(lote, muestras.map(v => [v.x, v.z]), y + 0.06, 0.16, 0.45, 0.25, 'naranja');
      const fin = muestras[muestras.length - 1], ant = muestras[muestras.length - 3];
      const flecha = new THREE.ConeGeometry(0.38, 0.8, 12); flecha.rotateZ(-Math.PI / 2);
      flecha.rotateY(-Math.atan2(fin.z - ant.z, fin.x - ant.x)); flecha.translate(fin.x, y + 0.08, fin.z);
      lote.geo('naranja', flecha);
    }
    lote.cerrar();
  }
}
function suelosExteriores() {
  const g = new THREE.PlaneGeometry(260, 260); g.rotateX(-Math.PI / 2);
  const mPlano = new THREE.MeshBasicMaterial({ map: TEX.rejilla, transparent: true, opacity: 0.55, depthWrite: false });
  TEX.rejilla.repeat.set(52, 52);
  const tierra = TEX.tierra.clone(); tierra.needsUpdate = true; tierra.repeat.set(70, 70);
  const mReal = new THREE.MeshStandardMaterial({ map: tierra, roughness: 1 });
  const m = new THREE.Mesh(g, mPlano); m.userData.suelos = { plano: mPlano, real: mReal }; m.position.y = -0.01; terreno.add(m);
}
