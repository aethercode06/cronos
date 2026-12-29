"""Junta las capas de hornea.c en dos imágenes (color y dirección) + la lista de recortes → greywood/luz/capas.bin y luz.json."""
import sys, json, struct, math, zlib, os
import numpy as np
from scipy import ndimage as nd
G, E = sys.argv[1], sys.argv[2]; ANCHO = 2048; MIN = .012; MINC = .05
P = []; ini = 0
for b in [open(G + '/plantas.bin', 'rb').read()[i:i + 36] for i in range(0, os.path.getsize(G + '/plantas.bin'), 36)]:
    x, y, z, paso, alto, nx, nz, ny, _ = struct.unpack('<5f4i', b); P.append(dict(o=(x, y, z), paso=paso, alto=alto, nx=nx, nz=nz, ny=ny, ini=ini, n=nx * nz * ny)); ini += nx * nz * ny
NC = ini; LV = ['-2', '-1', '0', '1', '2']; info = json.load(open(G + '/info.json')); W = json.load(open(E + '/greywood/paredes.json')); D = json.load(open(E + '/greywood/datos.json'))
# cuánto de cada celda es aire
libre = np.zeros(NC, 'f4')
for lv, p in zip(LV, P):
    f = 4; X = p['o'][0] + (np.arange(p['nx'] * f) + .5) * p['paso'] / f; Z = p['o'][2] + (np.arange(p['nz'] * f) + .5) * p['paso'] / f; Y = p['o'][1] + (np.arange(p['ny'] * 2) + .5) * p['alto'] / 2
    v = np.ones((len(Y), len(Z), len(X)), bool); su = W['suelos'][lv]; te = su + W['techos'][lv]; v[(Y < su) | (Y > te)] = False
    for m in D['muros']:
        if m[0] != lv: continue
        a = np.array([m[1], m[2]]); b = np.array([m[3], m[4]]); L = np.linalg.norm(b - a)
        if L < .05: continue
        u = (b - a) / L; gx, gz = np.meshgrid(X - a[0], Z - a[1]); al = gx * u[0] + gz * u[1]; la = -gx * u[1] + gz * u[0]; s = (al > 0) & (al < L) & (abs(la) < max(m[5], .12) / 2)
        v[np.ix_((Y > m[6]) & (Y < m[6] + m[7]))] &= ~s
    libre[p['ini']:p['ini'] + p['n']] = v.reshape(p['ny'], 2, p['nz'], f, p['nx'], f).mean((1, 3, 5)).ravel()
vol = np.concatenate([np.full(p['n'], p['paso'] ** 2 * p['alto']) for p in P])
bien = libre > .3; fac = np.where(bien, 1 / (vol * np.maximum(libre, .3)), 0)[:, None]
def tapa(a):       # lo de dentro de los muros toma lo de al lado
    r = np.zeros_like(a)
    for p in P:
        q = a[p['ini']:p['ini'] + p['n']].reshape(p['ny'], p['nz'], p['nx'], -1); b = bien[p['ini']:p['ini'] + p['n']].reshape(p['ny'], p['nz'], p['nx']).astype('f4')
        if not q.any(): continue
        q = q * b[..., None]
        for _ in range(3):
            k = np.zeros((3, 3, 3)); k[1] = 1; k[0, 1, 1] = k[2, 1, 1] = .5; w = nd.convolve(b, k, mode='constant'); s = np.stack([nd.convolve(q[..., e], k, mode='constant') for e in range(q.shape[3])], -1); n = (b == 0) & (w > .01)
            q[n] = s[n] / w[n][:, None]; b[n] = 1
        r[p['ini']:p['ini'] + p['n']] = q.reshape(-1, q.shape[3])
    return r
def suave(a):      # quita el grano sin cruzar muros
    for p in P:
        sl = slice(p['ini'], p['ini'] + p['n']); q = a[sl].reshape(p['ny'], p['nz'], p['nx'], -1)
        if not q.any(): continue
        b = bien[sl].reshape(p['ny'], p['nz'], p['nx']).astype('f4'); k = np.zeros((3, 3, 3)); k[1, 1, 1] = 4; k[1, 1, 0] = k[1, 1, 2] = k[1, 0, 1] = k[1, 2, 1] = 1; k[0, 1, 1] = k[2, 1, 1] = .5
        w = nd.convolve(b, k, mode='constant'); a[sl] = (np.stack([nd.convolve(q[..., e] * b, k, mode='constant') for e in range(q.shape[3])], -1) / np.maximum(w, 1e-6)[..., None] * b[..., None]).reshape(-1, q.shape[3])
    return a
am = np.fromfile(G + '/amb.bin', 'f4').reshape(-1, 5)
rec = []; tot = 0
def anade(nom, puerta, a):
    global tot
    a = tapa(suave(a)); lu = a[:, :3] @ [.3, .59, .11]
    for pi, p in enumerate(P):
        q = a[p['ini']:p['ini'] + p['n']].reshape(p['ny'], p['nz'], p['nx'], 6); e = q[..., :3].max(-1) * .5
        if nom == 'amb': e = np.ones_like(e)
        if e.max() < MINC: continue
        k_ = np.clip((e - MIN) / (MIN * 3), 0, 1); q = q * (1 if nom == 'amb' else (k_ * k_ * (3 - 2 * k_))[..., None]); s = np.argwhere(e.max(0) > MIN); z0, x0 = s.min(0); z1, x1 = s.max(0) + 1; q = q[:, z0:z1, x0:x1]; rec.append(dict(k=nom, d=puerta, p=pi, x=int(x0), z=int(z0), w=int(x1 - x0), h=int(z1 - z0), a=q.astype('f2'))); tot += (x1 - x0) * (z1 - z0) * p['ny']
ventanas = {}; f = open(G + '/capas.bin', 'rb'); nc = 0
while True:
    h = f.read(12)
    if len(h) < 12: break
    l, c, n = struct.unpack('<3i', h); r = np.frombuffer(f.read(n * 28), dtype=[('i', 'i4'), ('v', 'f4', 6)]); i = info[l]; nc += 1
    if i['clase'] == 'lampara':      # c: 0 lo que rebota, 1 lo directo del cono (en el juego lo puede dar un foco con sombras), 2+ por una puerta
        a = np.zeros((NC, 6), 'f4'); a[r['i']] = r['v']; anade('luz%d' % i['i'] + ('d' if c == 1 else ''), c - 2 if c > 1 else -1, a * fac)
    else:
        a = ventanas.setdefault((i['clase'], c - 2 if c > 1 else -1), np.zeros((NC, 6), 'f2' if False else 'f4')); a[r['i']] += r['v']
        if len(ventanas) > 90: raise SystemExit('demasiadas')
print(nc, 'capas crudas ·', len(ventanas), 'de ventanas')
for (cl, d), a in ventanas.items(): anade(cl, d, a * fac)
b = np.zeros((NC, 6), 'f4'); b[:, :3] = (am[:, :1] * 4); b[:, 3:] = am[:, 1:4] * 4 ; b[~bien] = 0; anade('amb', -1, b)
# las rejillas: las 8 alturas de cada recorte, una al lado de otra; los recortes, en estantes
rec.sort(key=lambda r: -r['h']); x = y = al = 0
for r in rec:
    w = r['w'] * 8
    if x + w > ANCHO: x = 0; y += al; al = 0
    r['u'] = x; r['v'] = y; al = max(al, r['h']); x += w
H = y + al; col = np.zeros((H, ANCHO, 3), 'f4'); di = np.full((H, ANCHO, 4), 128, 'u1')
for r in rec:
    a = r.pop('a').astype('f4'); q = a.transpose(1, 0, 2, 3).reshape(r['h'], -1, 6); col[r['v']:r['v'] + r['h'], r['u']:r['u'] + r['w'] * 8] = q[..., :3]
    if r['k'] == 'amb':
        pl = P[r['p']]; m = 1 - np.clip(am[pl['ini']:pl['ini'] + pl['n'], 4].reshape(pl['ny'], pl['nz'], pl['nx']) * 5 - .6, 0, 1); di[r['v']:r['v'] + r['h'], r['u']:r['u'] + r['w'] * 8, 3] = (m[:, r['z']:r['z'] + r['h'], r['x']:r['x'] + r['w']].transpose(1, 0, 2).reshape(r['h'], -1) * 255)
    lu = np.maximum(q[..., :3] @ [.3, .59, .11], 1e-7); di[r["v"]:r["v"] + r["h"], r["u"]:r["u"] + r["w"] * 8, :3] = np.clip(np.round((q[..., 3:] / lu[..., None] * 127) / 6) * 6 + 128, 0, 255)
# RGB9E5
c = np.clip(col, 0, 65000); m = c.max(-1); ex = np.where(m > 1e-9, np.floor(np.log2(np.maximum(m, 1e-9))) + 1, -16); ex = np.clip(ex, -15, 16); esc = 2.0 ** (9 - ex); z = np.minimum(np.floor(c * esc[..., None] / 4 + .5) * 4, 511).astype('u4'); pk = z[..., 0] | (z[..., 1] << 9) | (z[..., 2] << 18) | ((ex + 15).astype('u4') << 27)
raw = pk.astype('<u4').tobytes() + di.tobytes(); os.makedirs(E + '/greywood/luz', exist_ok=True); open(E + '/greywood/luz/capas.bin', 'wb').write(zlib.compress(raw, 9))
json.dump(dict(ancho=ANCHO, alto=H, n=len(raw), plantas=[dict(o=[round(q, 3) for q in p['o']], paso=round(p['paso'], 4), alto=round(p['alto'], 4), nx=p['nx'], nz=p['nz'], ny=p['ny']) for p in P], capas=rec), open(E + '/greywood/luz/luz.json', 'w'), separators=(',', ':'))
from collections import Counter
print(len(rec), 'recortes ·', tot, 'celdas · atlas', ANCHO, 'x', H, '·', round(os.path.getsize(E + '/greywood/luz/capas.bin') / 1e6, 2), 'MB ·', Counter(r['p'] for r in rec))
# ---- las medidas, para los sombreados
j = json.load(open(E + '/greywood/luz/luz.json')); ps = j['plantas']; aw = max(p['nx'] * p['ny'] for p in ps); zs = []; z = 0
for p in ps: zs.append(z); z += p['nz'] + 1
fun = lambda n, v, c: 'vec4 gi_%s(int k) { return k < 2 ? (k == 0 ? %s : %s) : (k == 2 ? %s : (k == 3 ? %s : %s)); }      // %s\n' % (n, *v, c)
open(E + '/greywood/luz/gi_medidas.gdshaderinc', 'w').write('''// lo escribe tools/greywood/luz/guarda.py
// (Funciones y no tablas: una tabla constante que se mira con un índice que cambia en cada punto, las gráficas Adreno la copian entera a memoria
// para cada punto de la pantalla.)
''' + fun('o', ['vec4(%.3f, %.3f, %.3f, %.4f)' % (*p['o'], p['alto']) for p in ps], 'x, y, z del origen y alto de celda')
  + fun('n', ['vec4(%.1f, %.1f, %.1f, %.1f)' % (p['nx'], p['nz'], q, p['ny']) for p, q in zip(ps, zs)], 'celdas en x, celdas en z, fila donde empieza, celdas de alto')
  + 'const float GI_PASO = %.4f;\nconst vec2 GI_TAM = vec2(%.1f, %.1f);\n' % (ps[0]['paso'], aw, z * 2))
j['tam'] = [aw, z * 2]; j['filas'] = zs; json.dump(j, open(E + '/greywood/luz/luz.json', 'w'), separators=(',', ':'))
