import re
src = open('/tmp/p3d/mansion_plano_3d.html').read()
D = '/tmp/gw/'
rd = lambda f: open(D + f).read()
def idx(s, pat, start=0):
    i = s.find(pat, start); assert i >= 0, pat; return i
def bloque_ini(s, titulo):          # inicio de la línea «// ====» que precede a un título de bloque
    i = idx(s, titulo); return s.rfind('\n// =====', 0, i) + 1

iPlano = bloque_ini(src, '//  PLANO:')
iEscena = bloque_ini(src, '//  ESCENA')
iMuros = idx(src, 'function murosNivel(lv) {')
iPlaca = idx(src, 'const placa = ')
iPuerta = idx(src, 'function puertaPieza(')
iEsc = idx(src, 'function escaleras() {')
iMueb = idx(src, 'function mueblesNivel(lv) {')
iMarcas = idx(src, '// ---------------------------------------------------------------------------------- marcas, pasajes y loops')
iTrazo = idx(src, 'function trazo(')
iExtLib = bloque_ini(src, '//  EXTERIOR: zócalo')
iExterior = idx(src, 'function exterior() {')
iTerr = idx(src, 'const terreno = new THREE.Group(); raiz.add(terreno);')
iObra = bloque_ini(src, '//  OBRA BAJO TIERRA')
iPozos = idx(src, '// pozo vertical')
iInter = bloque_ini(src, '//  INTERFAZ')

cab = src[:iPlano]
escena = src[iEscena:iMuros]
ventanas = src[iPlaca:iPuerta]
puertas = src[iPuerta:iEsc]
muebles = src[iMueb:iMarcas]
libExt = src[iTrazo:iExterior]
obra = src[iObra:iPozos]
ui = src[iInter:]

def rep(s, a, b, n=1):
    assert s.count(a) == n, (a[:80], s.count(a)); return s.replace(a, b)

# --- cabecera
cab = rep(cab, '<title>Plano maestro 3D · Mansión gótica victoriana</title>', '<title>GREYWOOD · The Hollow House · plano 3D</title>')
cab = rep(cab, '<h1>Plano maestro · Mansión gótica victoriana</h1>\n  <p>3 plantas (baja, 1.º y 2.º) + sótano + búnker subterráneo · 28 × 18 m</p>',
          '<h1>GREYWOOD · The Hollow House</h1>\n  <p>Mansión victoriana Queen Anne · 3 plantas + sótano + cámaras · 26 × 18 m · todo el terreno</p>')
a = idx(cab, '<div id="leyenda">'); b = idx(cab, '</div>', a)
cab = cab[:a] + '''<div id="leyenda">
  <b>LEYENDA Y MECÁNICAS DE JUEGO</b><br>
  <span class="k" style="color:#f0a33a">[H]</span>Escondite<br>
  <span class="k" style="color:#f0a33a">- -</span>Atajo o pasaje (se abre al avanzar)<br>
  <span class="k" style="color:#bfe8ff">▲</span>Escalera<br>
  <span class="k" style="color:#e5574a">■</span>Puerta cerrada (y su razón)<br>
  <span class="k" style="color:#ffd27a">✦</span>Punto de interés / acertijo<br>
  <span class="k" style="color:#f0a33a">→</span>Loop de persecución<br>
  <span class="k" style="color:#ff5a4d">⚠</span>Patrulla de Damian<br>
  <span class="k" style="color:#c49bff">◉</span>Zona de la madre
''' + cab[b:]
cab = rep(cab, '  .et.nivel{', '  .et.pat{color:#ff7a6e;font-size:10px}\n  .et.zona{color:#c49bff;font-size:10px}\n  .et.nivel{')
cab = rep(cab, '<div id="carga">Construyendo la mansión…</div>', '<div id="carga">Construyendo Greywood…</div>')

# --- escena: texturas nuevas (escamas, ladrillo, vidriera, hierba seca), tejado con bandas
escena = rep(escena, "  rejilla: lienzoTex(512, 512,", """  escamas: lienzoTex(256, 256, (g, w, h) => {      // tejuelas en escama de pez (segunda planta, hastiales y torre)
    g.fillStyle = '#3a3a3a'; g.fillRect(0, 0, w, h);
    for (let y = -16, f = 0; y < h + 16; y += 16, f++) for (let x = (f % 2) * 12 - 24; x < w + 24; x += 24) {
      const v = 150 + rnd() * 50; g.fillStyle = `rgb(${v},${v},${v})`;
      g.beginPath(); g.moveTo(x, y); g.lineTo(x + 24, y); g.lineTo(x + 24, y + 10); g.arc(x + 12, y + 10, 12, 0, Math.PI); g.closePath(); g.fill();
      g.strokeStyle = 'rgba(0,0,0,.6)'; g.lineWidth = 1.5; g.stroke();
    }
  }),
  ladrillo: lienzoTex(256, 256, (g, w, h) => {
    g.fillStyle = '#4a3a33'; g.fillRect(0, 0, w, h);
    for (let y = 0, f = 0; y < h; y += 11, f++) for (let x = (f % 2) * 14 - 28; x < w; x += 28) { const v = rnd(); g.fillStyle = `rgb(${110 + v * 40},${48 + v * 20},${38 + v * 14})`; g.fillRect(x + 1, y + 1, 26, 9); }
  }),
  vitral: lienzoTex(256, 256, (g, w, h) => {        // vidriera emplomada
    const col = ['#8c1c1c', '#c2862a', '#2e5e3a', '#284a7a', '#7a2a5a', '#d8b24a'];
    for (let x = 0; x < w; x += 32) for (let y = 0; y < h; y += 32) {
      g.fillStyle = col[Math.floor(rnd() * col.length)]; g.fillRect(x, y, 32, 32);
      g.fillStyle = col[Math.floor(rnd() * col.length)]; g.beginPath(); g.moveTo(x + 16, y + 2); g.lineTo(x + 30, y + 16); g.lineTo(x + 16, y + 30); g.lineTo(x + 2, y + 16); g.closePath(); g.fill();
    }
    g.strokeStyle = '#151515'; g.lineWidth = 3;
    for (let x = 0; x <= w; x += 32) { g.beginPath(); g.moveTo(x, 0); g.lineTo(x, h); g.stroke(); g.beginPath(); g.moveTo(0, x); g.lineTo(w, x); g.stroke(); }
    for (let x = 0; x < w; x += 32) for (let y = 0; y < h; y += 32) { g.beginPath(); g.moveTo(x + 16, y + 2); g.lineTo(x + 30, y + 16); g.lineTo(x + 16, y + 30); g.lineTo(x + 2, y + 16); g.closePath(); g.stroke(); }
  }),
  hierba: lienzoTex(256, 256, (g, w, h) => {
    g.fillStyle = '#5b5238'; g.fillRect(0, 0, w, h);
    for (let i = 0; i < 5000; i++) { const v = rnd(); g.strokeStyle = v < .5 ? 'rgba(150,130,80,.45)' : 'rgba(40,36,22,.5)'; const x = rnd() * w, y = rnd() * h; g.beginPath(); g.moveTo(x, y); g.lineTo(x + (rnd() - .5) * 5, y - 3 - rnd() * 6); g.stroke(); }
  }),
  estuco: lienzoTex(512, 512, (g, w, h) => {     // revoque gris muy envejecido: manchas, chorreones, desconchones y grietas
    g.fillStyle = '#878784'; g.fillRect(0, 0, w, h);
    for (let i = 0; i < 9000; i++) { const v = 105 + rnd() * 70; g.fillStyle = `rgba(${v},${v},${v - 3},.22)`; g.fillRect(rnd() * w, rnd() * h, 2 + rnd() * 3, 2 + rnd() * 3); }
    for (let i = 0; i < 30; i++) { const x = rnd() * w, y = rnd() * h, r = 20 + rnd() * 100, gr = g.createRadialGradient(x, y, 0, x, y, r); gr.addColorStop(0, `rgba(38,38,36,${0.15 + rnd() * 0.3})`); gr.addColorStop(1, 'rgba(38,38,36,0)'); g.fillStyle = gr; g.fillRect(x - r, y - r, 2 * r, 2 * r); }
    for (let i = 0; i < 80; i++) { const x = rnd() * w, y0 = rnd() * h, L = 40 + rnd() * 240, gr = g.createLinearGradient(0, y0, 0, y0 + L); gr.addColorStop(0, `rgba(28,28,26,${0.25 + rnd() * 0.35})`); gr.addColorStop(1, 'rgba(28,28,26,0)'); g.fillStyle = gr; g.fillRect(x, y0, 1.5 + rnd() * 5, L); }
    for (let i = 0; i < 11; i++) {
      const x = rnd() * w, y = rnd() * h, ww = 30 + rnd() * 80, hh = 20 + rnd() * 60;
      g.save(); g.beginPath(); for (let k = 0; k < 12; k++) { const a = k / 12 * 6.283, rr = 0.65 + rnd() * 0.45; g.lineTo(x + Math.cos(a) * ww / 2 * rr, y + Math.sin(a) * hh / 2 * rr); } g.closePath();
      g.fillStyle = '#5a5956'; g.fill(); g.clip(); g.strokeStyle = 'rgba(28,28,28,.65)'; g.lineWidth = 2;
      for (let yy = y - hh; yy < y + hh; yy += 12) { g.beginPath(); g.moveTo(x - ww, yy); g.lineTo(x + ww, yy); g.stroke(); for (let xx = x - ww + (Math.round(yy / 12) % 2) * 14; xx < x + ww; xx += 28) { g.beginPath(); g.moveTo(xx, yy); g.lineTo(xx, yy + 12); g.stroke(); } }
      g.restore();
    }
    g.strokeStyle = 'rgba(22,22,22,.75)';
    for (let i = 0; i < 16; i++) { let x = rnd() * w, y = rnd() * h; g.lineWidth = 1 + rnd() * 1.6; g.beginPath(); g.moveTo(x, y); for (let k = 0; k < 9; k++) { x += (rnd() - 0.5) * 30; y += 8 + rnd() * 18; g.lineTo(x, y); } g.stroke(); }
  }),
  sucio: lienzoTex(256, 256, (g, w, h) => {       // gris sucio para molduras, columnas y barandas
    g.fillStyle = '#9d9d98'; g.fillRect(0, 0, w, h);
    for (let i = 0; i < 4000; i++) { const v = 90 + rnd() * 80; g.fillStyle = `rgba(${v},${v},${v},.3)`; g.fillRect(rnd() * w, rnd() * h, 2, 2); }
    for (let i = 0; i < 40; i++) { const x = rnd() * w, y0 = rnd() * h, L = 20 + rnd() * 120, gr = g.createLinearGradient(0, y0, 0, y0 + L); gr.addColorStop(0, 'rgba(35,35,33,.5)'); gr.addColorStop(1, 'rgba(35,35,33,0)'); g.fillStyle = gr; g.fillRect(x, y0, 1 + rnd() * 4, L); }
  }),
  pizarra: lienzoTex(256, 256, (g, w, h) => {     // pizarra gris con piezas que faltan y musgo
    g.fillStyle = '#141414'; g.fillRect(0, 0, w, h);
    for (let y = 0, f = 0; y < h; y += 18, f++) for (let x = (f % 2) * 14 - 14; x < w; x += 28) {
      if (rnd() < 0.05) continue;
      const v = 50 + rnd() * 30; g.fillStyle = `rgb(${v},${v},${v + 3})`; g.fillRect(x + 1, y + 1, 26, 16);
    }
    for (let i = 0; i < 16; i++) { const x = rnd() * w, y = rnd() * h, r = 10 + rnd() * 40, gr = g.createRadialGradient(x, y, 0, x, y, r); gr.addColorStop(0, 'rgba(78,86,66,.55)'); gr.addColorStop(1, 'rgba(78,86,66,0)'); g.fillStyle = gr; g.fillRect(x - r, y - r, 2 * r, 2 * r); }
  }),
  hiedra: lienzoTex(512, 512, (g, w, h) => {      // hiedra que trepa: tallos y hojas, densa abajo y con el borde de arriba irregular
    for (let i = 0; i < 10; i++) { let x = w * (0.1 + 0.8 * rnd()), y = h; g.strokeStyle = '#3b3a32'; g.lineWidth = 3; g.beginPath(); g.moveTo(x, y); while (y > h * (0.05 + 0.4 * rnd())) { x += (rnd() - 0.5) * 34; y -= 14 + rnd() * 22; g.lineTo(x, y); } g.stroke(); }
    for (let i = 0; i < 3200; i++) {
      const x = rnd() * w, y = h * (1 - Math.pow(rnd(), 1.5)), tope = h * (0.08 + 0.35 * (0.5 + 0.5 * Math.sin(x * 0.021 + 1.3)) * (0.6 + 0.4 * Math.sin(x * 0.057)));
      if (y < tope || x < w * 0.03 + rnd() * w * 0.08 || x > w * 0.97 - rnd() * w * 0.08) continue;
      const s2 = 6 + rnd() * 8, c = 38 + rnd() * 38;
      g.save(); g.translate(x, y); g.rotate(rnd() * 6.283);
      g.fillStyle = `rgb(${Math.round(c * 0.86)},${Math.round(c + 10)},${Math.round(c * 0.78)})`; g.beginPath(); g.ellipse(0, 0, s2, s2 * 0.72, 0, 0, 6.283); g.fill();
      g.fillStyle = 'rgba(0,0,0,.28)'; g.fillRect(-0.5, -s2 * 0.6, 1, s2 * 1.2); g.restore();
    }
  }),
  pasto: lienzoTex(128, 128, (g, w, h) => {      // matas de hierba seca
    for (let i = 0; i < 70; i++) {
      const x = 6 + rnd() * (w - 12), alto = h * (0.35 + rnd() * 0.6), c = 70 + rnd() * 60, inc = (rnd() - 0.5) * 30;
      g.strokeStyle = `rgb(${Math.round(c + 12)},${Math.round(c + 10)},${Math.round(c - 14)})`; g.lineWidth = 1 + rnd() * 1.5;
      g.beginPath(); g.moveTo(x, h); g.quadraticCurveTo(x + inc * 0.3, h - alto * 0.6, x + inc, h - alto); g.stroke();
    }
  }),
  rejilla: lienzoTex(512, 512,""")
escena = rep(escena, "      const v = 30 + rnd() * 22; g.fillStyle = `rgb(${v},${v + 3},${v + 9})`;",
  "      const banda = f % 7 === 3 || f % 7 === 4, v = (banda ? 44 : 30) + rnd() * 20; g.fillStyle = banda ? `rgb(${v + 34},${v + 6},${v - 2})` : `rgb(${v},${v + 3},${v + 9})`;")
# --- escena: tipos de suelo nuevos y materiales
escena = rep(escena, "biblioteca: 0x5a4a8a,\n};", "biblioteca: 0x5a4a8a,\n  taller: 0x7a5a3a, contencion: 0x8a2f4a, sello: 0x9a2a2a,\n};")
escena = rep(escena, "biblioteca: TEX.parquet }[t];", "biblioteca: TEX.parquet, taller: TEX.hormigon, contencion: TEX.hormigon, sello: TEX.piedra }[t];")
escena = rep(escena, "defMat('suelo_ext',", """defMat('corteza', azulPlano(0x3f78a8, 0.95), real({ color: 0x3a3430, roughness: 1 }));
defMat('arbol', azulPlano(0x2f5a6a, 0.8), real({ color: 0x3b3a2c, roughness: 1 }));
defMat('muroEsc', azulPlano(0x16365c, 0.9), real({ map: TEX.escamas, color: 0x8a4a42 }));
defMat('muroGab', azulPlano(0x16365c, 0.9), real({ map: TEX.escamas, color: 0xa08a56 }));
defMat('ladrillo', azulPlano(0x24445f, 0.95), real({ map: TEX.ladrillo, color: 0xffffff }));
defMat('vitral', azulPlano(0x8fd6ff, 0.75), real({ map: TEX.vitral, color: 0xffffff, emissive: 0x2a1a08, roughness: 0.25 }));
defMat('camino', azulPlano(0x24486a, 0.9), real({ map: TEX.tierra, color: 0xa89a7c, roughness: 1 }));
defMat('hierba', azulPlano(0x10283f, 0.75), real({ map: TEX.hierba, color: 0x8c8672, roughness: 1 }));
// una sola paleta para la casa: grises envejecidos (sin madera a la vista ni colores)
defMat('muroExt', azulPlano(0x16365c, 0.9), real({ map: TEX.estuco, color: 0xb4b4b0, roughness: 0.95 }));
defMat('muroEsc', azulPlano(0x16365c, 0.9), real({ map: TEX.estuco, color: 0xb4b4b0, roughness: 0.95 }));
defMat('muroGab', azulPlano(0x16365c, 0.9), real({ map: TEX.estuco, color: 0xa8a8a4, roughness: 0.95 }));
defMat('moldura', azulPlano(0x2c5f8f, 0.95), real({ map: TEX.sucio, color: 0xc2c2bd, roughness: 0.9 }));
defMat('balaustre', azulPlano(0x5d9bd0, 0.95), real({ map: TEX.sucio, color: 0xbdbdb8, roughness: 0.9 }));
defMat('techo', azulPlano(0x0f2b4a, 0.88), real({ map: TEX.pizarra, color: 0xc8c8c8, roughness: 0.85 }));
defMat('piedra', azulPlano(0x24445f, 0.95), real({ map: TEX.piedra, color: 0x8c8b88 }));
defMat('ladrillo', azulPlano(0x24445f, 0.95), real({ map: TEX.piedra, color: 0x7a7976 }));
defMat('madera', azulPlano(0x2a5179, 0.95), real({ map: TEX.sucio, color: 0x5c5b58, roughness: 0.9 }));
defMat('tabla', azulPlano(0x2a5179, 0.95), real({ map: TEX.sucio, color: 0x6e6c67, roughness: 0.95 }));
defMat('contraventana', azulPlano(0x24507a, 0.95), real({ map: TEX.sucio, color: 0x4a4b4d, roughness: 0.9 }));
defMat('metal', azulPlano(0x3a6a96, 0.95), real({ color: 0x2a2a2a, roughness: 0.6, metalness: 0.5 }));
defMat('vidrio', azulPlano(0x5fb7e8, 0.35), real({ color: 0x1d2328, transparent: true, opacity: 0.8, roughness: 0.2, metalness: 0.2 }));
defMat('vitral', azulPlano(0x5fb7e8, 0.5), real({ color: 0x2b2f33, roughness: 0.3 }));
defMat('negro', azulPlano(0x050d18, 0.95), new THREE.MeshBasicMaterial({ color: 0x08090a }));
defMat('corteza', azulPlano(0x3f78a8, 0.95), real({ color: 0x3b3936, roughness: 1 }));
defMat('hojas', azulPlano(0x1d4f5e, 0.75), real({ color: 0x323b31, roughness: 1 }));
defMat('hiedra', new THREE.MeshStandardMaterial({ map: TEX.hiedra, color: 0x9fe6d0, alphaTest: 0.45, side: THREE.DoubleSide, roughness: 1 }), new THREE.MeshStandardMaterial({ map: TEX.hiedra, color: 0xbfc8b8, alphaTest: 0.45, side: THREE.DoubleSide, roughness: 1 }));
defMat('pasto', new THREE.MeshStandardMaterial({ map: TEX.pasto, color: 0x9fd8ff, alphaTest: 0.4, side: THREE.DoubleSide, roughness: 1 }), new THREE.MeshStandardMaterial({ map: TEX.pasto, color: 0x8f8d7e, alphaTest: 0.4, side: THREE.DoubleSide, roughness: 1 }));
// los árboles que quedan entre la cámara y la casa no se dibujan (si no, el bosque tapa la vista de fuera)
const uCorte = { value: 0 }, uObj = { value: new THREE.Vector3() };
function cortarCerca(m) {
  m.onBeforeCompile = (sh) => {
    sh.uniforms.uCorte = uCorte; sh.uniforms.uObj = uObj;
    sh.vertexShader = 'varying vec3 vPm;\\n' + sh.vertexShader.replace('#include <project_vertex>', '#include <project_vertex>\\n#ifdef USE_INSTANCING\\n  vPm = (modelMatrix * instanceMatrix * vec4(0.0, 0.0, 0.0, 1.0)).xyz;\\n#else\\n  vPm = (modelMatrix * vec4(transformed, 1.0)).xyz;\\n#endif');
    sh.fragmentShader = 'varying vec3 vPm;\\nuniform float uCorte;\\nuniform vec3 uObj;\\n' + sh.fragmentShader.replace('void main() {', 'void main() {\\n  if (uCorte > 0.0) { vec3 cv = uObj - cameraPosition; float t = dot(vPm - cameraPosition, cv) / dot(cv, cv); vec3 pr = cameraPosition + cv * max(t, 0.0); if (t < 0.84 && length(vPm.xz - pr.xz) < uCorte) discard; }');
  };
}
for (const k of ['corteza', 'hojas']) { cortarCerca(MATS.plano[k]); cortarCerca(MATS.real[k]); }
defMat('oxido', azulPlano(0x3d5f80, 0.95), real({ color: 0x6a3f26, roughness: 0.9, metalness: 0.3 }));
defMat('rojo', new THREE.MeshBasicMaterial({ color: 0xff5a4d }), new THREE.MeshBasicMaterial({ color: 0xff5a4d }));
defMat('morado', new THREE.MeshBasicMaterial({ color: 0xa070ff, transparent: true, opacity: 0.22, depthWrite: false }), new THREE.MeshBasicMaterial({ color: 0xa070ff, transparent: true, opacity: 0.25, depthWrite: false }));
defMat('morado_borde', new THREE.MeshBasicMaterial({ color: 0xc49bff, transparent: true, opacity: 0.9 }), new THREE.MeshBasicMaterial({ color: 0xc49bff, transparent: true, opacity: 0.9 }));
defMat('suelo_ext',""")
escena = rep(escena, 'controls.maxDistance = 280;', 'controls.maxDistance = 420;')
escena = rep(escena, "uvMundo(geo, clave.startsWith('suelo') ? 0.25 : 0.5);", "uvMundo(geo, clave.startsWith('suelo') ? 0.25 : ['muroExt', 'muroEsc', 'muroGab'].includes(clave) ? 0.2 : 0.5);")

escena = rep(escena, "defMat('naranja', ", "defMat('suelo_porche', azulPlano(COL_TIPO.porche, 0.55), real({ map: TEX.sucio, color: 0x6f6d69 }));\ndefMat('naranja', ")
# --- puertas: cámaras de roca, puertas cerradas con llave
puertas = rep(puertas, "lv === '-2' ? 'hormigon' : 'muroExt') : (lv === '-1' ? 'muroSot' : lv === '-2' ? 'hormigon' : lv === '-3' ? 'roca' : 'muroInt'), d.m[0], (y0 + alto + y0 + N.h) / 2, d.m[1], w, N.h - alto, exterior ? 0.32 : 0.14, ang);",
               "'muroExt') : (lv === '-1' ? 'muroSot' : lv === '-2' ? 'roca' : 'muroInt'), d.m[0], (y0 + alto + y0 + N.h) / 2, d.m[1], w, N.h - alto, exterior ? 0.32 : (lv === '-2' ? 0.6 : 0.14), ang);")
puertas = rep(puertas, "const t = exterior ? 0.36 : 0.18;", "const t = exterior ? 0.36 : (lv === '-2' ? 0.62 : 0.18);")
puertas = rep(puertas, "const ap = d.k === 'blindada' ? 0 : 0.9;", "const ap = d.k === 'blindada' || d.k === 'cerrada' ? 0 : 0.9;")
puertas = rep(puertas, "} else if (lv === '-3') {", "} else if (lv === '-2') {")

# --- tejado: ladrillo en las chimeneas y escamas en los hastiales
libExt = rep(libExt, "  lote.caja('piedra', x, (y0 + y1) / 2, z, 0.95, y1 - y0, 0.7);", "  lote.caja('ladrillo', x, (y0 + y1) / 2, z, 0.95, y1 - y0, 0.7);")
libExt = rep(libExt, "g.translate(0, 0, z - 0.25 / 2 - s * 0.05);\n    lote.geo('muroExt', g);", "g.translate(0, 0, z - 0.25 / 2 - s * 0.05);\n    lote.geo('muroGab', g);")
puertas = rep(puertas, "      for (let k = 1; k < n; k++) { const t = k / n, g = GEO_BAL.clone();", "      for (let k = 1; k < n; k++) { const t = k / n; if (Math.abs(Math.sin((a[0] * 3.1 + a[1] * 7.7) + k * 78.233) * 43758.5453) % 1 < 0.13) continue; const g = GEO_BAL.clone();")
# --- muebles nuevos
muebles = rep(muebles, "      default:", rd('muebles_extra.js') + "      default:")

# --- túneles de roca
obra = rep(obra, "const roca = T.lv === '-3' || T.o.mina ? 'roca' : T.lv === '-2' ? 'hormigon' : 'muroSot';", "const roca = T.lv === '-2' || T.o.mina ? 'roca' : 'muroSot';")

# --- interfaz
ui = rep(ui, "const BOTONES_NIV = [['ext', 'Exterior'], ['2', '2.º piso'], ['1', '1.er piso'], ['0', 'Planta baja'], ['-1', 'Sótano'], ['-2', 'Búnker'], ['-3', 'Catacumbas'], ['todo', 'Todas']];",
         "const BOTONES_NIV = [['ext', 'Exterior'], ['mapa', 'Mapa'], ['2', '3.ª planta'], ['1', '2.ª planta'], ['0', '1.ª planta'], ['-1', 'Sótano'], ['-2', 'Cámaras'], ['todo', 'Todas']];")
a = idx(ui, 'function verNivel(k) {'); b = idx(ui, 'function cambiarEstilo() {')
ui = ui[:a] + '''const FUERA = (k) => k === 'ext' || k === 'mapa';
function verNivel(k) {
  estado.vista = k;
  if (estado.caminar && (FUERA(k) || k === 'todo')) ponerCaminar(false);
  let e;
  if (k === 'ext') e = encuadre(new THREE.Vector3(1, 6.5, 2), 16.5, 0.24, 0.62);
  else if (k === 'mapa') e = encuadre(new THREE.Vector3(0, 0, -12), 70, 1.22, 0.0);
  else if (k === 'todo') e = encuadre(new THREE.Vector3(-1, -3, -10), 34, 0.42, 0.7);
  else {
    const N = NIVELES[k], c = k === '-2' ? new THREE.Vector3(-0.5, N.y, -32) : new THREE.Vector3(0, N.y, 0);
    e = encuadre(c, k === '-2' ? 16 : k === '-1' ? 13.5 : 15.5, 1.0, 0.3);
    if (estado.caminar) colocarCaminante();
  }
  irCamara(e[0], e[1]);
  aplicar();
}
''' + ui[b:]
ui = rep(ui, "scene.fog = estilo === 'plano' ? null : new THREE.Fog(0x2a3340, 60, 170);", "scene.fog = estilo === 'plano' ? null : new THREE.Fog(0x2a3340, 70, 380);")
ui = rep(ui, "  if (estado.caminar) pasoCaminar(dt); else controls.update();", "  if (estado.caminar) pasoCaminar(dt); else controls.update();\n  if (scene.fog) { const d = estado.caminar ? 10 : camera.position.distanceTo(controls.target); scene.fog.near = d * 0.8; scene.fog.far = d * 0.8 + 150; }\n  uObj.value.copy(controls.target); uCorte.value = estado.caminar || estado.vista !== 'ext' ? 0 : camera.position.distanceTo(controls.target) * 0.21;")
a = idx(ui, 'const SEP = 7;'); b = idx(ui, '// ---------------------------------------------------------------------------------- etiquetas en pantalla')
ui = ui[:a] + '''const SEP = 7.5;   // separación de las plantas en la vista «Todas»
function aplicar() {
  const v = estado.vista, fuera = FUERA(v);
  for (const b of bNiv.children) b.classList.toggle('on', b.dataset.k === v);
  for (const b of bOpc.children) if (b.dataset.k in estado && b.dataset.k !== 'caminar') b.classList.toggle('off', !estado[b.dataset.k]);
  for (const b of bOpc.children) if (b.dataset.k === 'caminar') b.classList.toggle('on', estado.caminar);
  ORDEN.forEach((lv, i) => {
    const g = G[lv];
    g.base.visible = (fuera && Number(lv) >= 0) || v === 'todo' || v === lv;
    g.base.position.y = v === 'todo' ? (i - ORDEN.indexOf('0')) * SEP + (lv === '-2' ? -3 : 0) : 0;
    g.muebles.visible = estado.muebles;
    g.marcas.visible = estado.rutas && !fuera;
    g.ext.visible = true;
  });
  tejado.visible = estado.techo && (fuera || v === 'todo');
  terreno.visible = fuera || v === '0';
  terreno.position.y = 0;
  marcasExt.visible = estado.rutas && (v === 'mapa' || v === '0');
  bosque.visible = fuera; vegetacion.visible = fuera;
  document.getElementById('nivelTxt').textContent = v === 'ext' ? 'Vista exterior (360°) · gira con un dedo, acerca con dos' : v === 'mapa' ? 'Mapa del terreno: camino, jardín, cobertizo, coches, bosque y círculo de piedras' : v === 'todo' ? 'Todas las plantas separadas' : NIVELES[v].nombre;
  document.getElementById('ayuda').textContent = estado.caminar ? 'Mueve con el círculo · mira arrastrando a la derecha' : 'Toca una sala para ver sus datos';
}

''' + ui[b:]
ui = rep(ui, "const PRIORIDAD = { blq: 0, esc: 1, int: 1, sec: 2, nivel: 2, sala: 3, esca: 4 };", "const PRIORIDAD = { blq: 0, esc: 1, int: 1, pat: 2, zona: 2, sec: 2, nivel: 2, sala: 3, esca: 4 };")
ui = rep(ui, "    let ok = estado.vista !== 'ext' && !estado.caminar;", "    let ok = v !== 'ext' && !estado.caminar;")
ui = rep(ui, "      if (v === 'todo') ok = e.clase === 'nivel' || (e.clase === 'sala' && camera.position.distanceTo(controls.target) < 30);\n      else ok = e.lv === v && e.clase !== 'nivel';",
         "      if (v === 'todo') ok = e.lv !== 'ext' && (e.clase === 'nivel' || (e.clase === 'sala' && camera.position.distanceTo(controls.target) < 30));\n      else if (v === 'mapa') ok = e.lv === 'ext';\n      else ok = (e.lv === v || (v === '0' && e.lv === 'ext' && e.clase !== 'sala')) && e.clase !== 'nivel';")
ui = rep(ui, "      if ((e.clase === 'esc' || e.clase === 'sec' || e.clase === 'int' || e.clase === 'blq') && !estado.esc) ok = false;",
         "      if (['esc', 'sec', 'int', 'blq', 'pat', 'zona'].includes(e.clase) && !estado.esc) ok = false;\n      if ((e.clase === 'pat' || e.clase === 'zona' || e.clase === 'sec') && !estado.rutas) ok = false;")
ui = rep(ui, "    vtmp.copy(e.pos); vtmp.y += G[e.lv].base.position.y;", "    vtmp.copy(e.pos); vtmp.y += G[e.lv] ? G[e.lv].base.position.y : 0;")
ui = rep(ui, "(m.k === 'esc' ? '[H] ' : '✦ ')", "({ esc: '[H] ', zona: '◉ ', blq: '■ ' }[m.k] || '✦ ')")
a = idx(ui, 'function colocarCaminante() {'); b = idx(ui, 'function ponerCaminar(on) {')
ui = ui[:a] + '''function colocarCaminante() {
  const lv = FUERA(estado.vista) || estado.vista === 'todo' ? '0' : estado.vista;
  const N = NIVELES[lv];
  const ini = { '-2': [-0.5, -20], '-1': [-0.5, -3], '0': [-0.5, 7.5], '1': [2.2, 6], '2': [2.2, -3] }[lv];
  camera.position.set(ini[0], N.y + 1.65, ini[1]);
  andar.yaw = 0; andar.pitch = -0.05;
  andar.lv = lv;
}
''' + ui[b:]
ui = rep(ui, "    if (estado.vista === 'ext' || estado.vista === 'todo') { estado.vista = '0'; }", "    if (FUERA(estado.vista) || estado.vista === 'todo') { estado.vista = '0'; }")

out = (cab + rd('datos.js') + '\n' + escena + rd('muros.js') + '// ------------------------------------------------------------- ventanas con diseño\n' + ventanas + puertas
       + muebles + libExt + src[iTerr:src.index('\n', iTerr) + 1] + rd('marcas.js') + obra + rd('obra.js') + '\n' + ui)
open('/tmp/gw/greywood_plano_3d.html', 'w').write(out)
print('ok', len(out))
