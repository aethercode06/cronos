"""Luz calculada de GREYWOOD. Orden: tests/gw_gi_dump.tscn (GI_SALE=/tmp/gi) → python3 hornea.py /tmp/gi <engine> [fotones] → greywood/luz/.
prepara: junta la casa con el color medio de cada material; hornea (C); guarda: capas por lámpara y puerta, recortadas y en media precisión."""
import sys, os, json, struct, subprocess, math
import numpy as np, cv2
G, E = sys.argv[1], sys.argv[2]; NF = int(sys.argv[3]) if len(sys.argv) > 3 else 200000; SOLO = os.environ.get('GI_SOLO', '')
PASO = 0.2; ALTO = 0.45
J = json.load(open(G + '/casa.json')); W = json.load(open(E + '/greywood/paredes.json'))
lin = lambda c: np.where(np.asarray(c, 'f8') <= .04045, np.asarray(c, 'f8') / 12.92, ((np.asarray(c, 'f8') + .055) / 1.055) ** 2.4)
# plantas: x0, y0, z0, x1, y1, z1
PL = [('-2', -11.6, -8.05, -32.2, 10.6, -4.2, -17.4), ('-1', -13.6, -2.65, -11.8, 13.8, 0.62, 9.6), ('0', -15.6, 0.75, -11.8, 13.8, 4.42, 11.8), ('1', -15.6, 4.35, -9.6, 13.8, 7.92, 11.8), ('2', -15.6, 7.85, -9.6, 13.8, 11.45, 11.8)]
P = []
for lv, x0, y0, z0, x1, y1, z1 in PL:
    ny = 8; P.append(dict(lv=lv, o=[x0, y0, z0], nx=int(math.ceil((x1 - x0) / PASO)), nz=int(math.ceil((z1 - z0) / PASO)), ny=ny, alto=(y1 - y0) / ny))

def media(ruta):
    r = ruta.replace('res://', E + '/'); a = cv2.imread(r, cv2.IMREAD_COLOR) if os.path.exists(r) else None
    if a is None: return np.array([.45, .42, .38])
    a = cv2.resize(a, (32, 32), interpolation=cv2.INTER_AREA)[:, :, ::-1] / 255.; return lin(a).reshape(-1, 3).mean(0)

def prepara():
    b = open(G + '/tri.bin', 'rb').read(); i = 0; V = []; K = []
    while i < len(b):
        k, nv, ni = struct.unpack_from('<III', b, i); i += 12
        v = np.frombuffer(b, 'f4', nv * 3, i).reshape(-1, 3); i += nv * 12; ix = np.frombuffer(b, 'i4', ni, i).reshape(-1, 3); i += ni * 4
        V.append(v[ix].reshape(-1, 9)); K.append(np.full(len(ix), k, 'i4'))
    V = np.concatenate(V); K = np.concatenate(K); al = np.zeros((len(K), 3)); cache = {}
    papel = cv2.imread(E + '/greywood/texturas/papeles_color.jpg')[:, :, ::-1]; hy, hx = papel.shape[:2]
    nh = SL[0]; nv = SL[1]; sx, sy = hx // nh, hy // nv
    capa = [lin(cv2.resize(papel[(c // nh) * sy:(c // nh + 1) * sy, (c % nh) * sx:(c % nh + 1) * sx], (16, 16), interpolation=cv2.INTER_AREA) / 255.).reshape(-1, 3).mean(0) for c in range(nh * nv)]
    aca = [(np.array(capa[a['capa']]) * lin(a['tinte']), np.array(capa[a['abajo']]) * lin(a['tinte_abajo']) if a['abajo'] >= 0 else None, a['corte']) for a in W['acabados']]
    mapa = cv2.imread(E + '/greywood/texturas/mapa_casa.png', cv2.IMREAD_UNCHANGED)[:, :, 0]      # azul: el acabado de la sala
    for k, m in enumerate(J['mats']):
        s = K == k
        if not s.any(): continue
        if m.get('sh') == 'paredes.gdshader':
            t = V[s].reshape(-1, 3, 3); c = t.mean(1); n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
            y = c[:, 1]; lv = np.select([y < -3.2, y < .6, y < 4.3, y < 7.8], [0, 1, 2, 3], 4); o = np.array([W['origen'][q] for q in W['plantas']])[lv]; su = np.array([W['suelos'][q] for q in W['plantas']])[lv]
            out = np.zeros((len(c), 3))
            for sg in (1, -1):
                px = np.clip(((c[:, [0, 2]] + sg * n[:, [0, 2]] * .2 - o) / W['px']).astype(int), 0, W['n'] - 1); a = np.clip(mapa[px[:, 1], px[:, 0] + lv * W['n']], 0, len(aca) - 1)
                A = np.array([q[0] for q in aca])[a]; B = np.array([q[1] if q[1] is not None else q[0] for q in aca])[a]; co = np.array([q[2] for q in aca])[a]
                out += np.where((y - su < co)[:, None], B, A) * .5
            al[s] = out * .75
            continue
        t = m['t']; c = cache.setdefault(t, media(t)) if t else np.array([1., 1, 1]); c = c * lin(m['c'])
        if m.get('sh') in ('mugre.gdshader',): c = c * .62
        if m.get('sh') == 'desgaste.gdshader': c = c * .8
        al[s] = c
    al = np.clip(al, .015, .8); print('casa', len(K), 'triángulos · color medio', al.mean(0).round(3))
    r = np.empty((len(K), 10), 'f4'); r[:, :9] = V; q = np.zeros((len(K), 4), 'u1'); q[:, :3] = (al * 255 + .5); r[:, 9] = q.view('f4')[:, 0]; r.tofile(G + '/tris.bin')
    # lámparas
    L = []; info = []
    for i, l in enumerate(J['luces']):
        t = l['tipo']; y = l['p'][1]; pl = next((p for p in reversed(P) if y >= p['o'][1]), P[0]); h = y - pl['o'][1]
        tipo = 0.; cono = 0.
        if l['elec']:
            tipo = 1. if h > 2.15 else (2. if (l['circ'].startswith('lampara') or h < 1.35) else 3.); cono = math.cos(math.radians(FOCO)) if tipo == 1. else 0.
        I = l['e'] * {'fuego': 1.5, 'vela': .8, 'brasas': .8, 'lampara': 1.}.get(t, 1.)
        if tipo == 2.: I *= 2.2      # las de mesa: un charco pequeño y vivo
        L.append([*l['p'], *lin(l['c']), I, 0, 0, 0, tipo, cono]); info.append(dict(i=i, clase='lampara', tipo=int(tipo)))
    v = json.load(open(E + '/greywood/ventanas.json')); v = v if isinstance(v, list) else v['ventanas']
    for clase, tipo, col in (('cielo', 4., [.55, .72, 1.]), ('luna', 5., [.6, .75, 1.])):
        for w in v:
            d = w['n']; c = w['c']; L.append([c[0] + d[0] * .12, c[1], c[2] + d[1] * .12, *lin(col), w['w'] * w['h'] * (math.pi if tipo == 4 else 1), d[0], 0, d[1], tipo, round(w['w'] * 100) + w['h'] / 10.]); info.append(dict(i=-1, clase=clase, tipo=int(tipo)))
    np.array(L, 'f4').tofile(G + '/luces.bin')
    D = json.load(open(E + '/greywood/puertas.json'))['puertas']
    np.array([[d['m'][0], d['y0'], d['m'][1], d['n'][0], d['n'][1], d['w'] + .1, d['y0'] - .05, d['y0'] + d['alto'] + .05] for d in D], 'f4').tofile(G + '/puertas.bin')
    with open(G + '/plantas.bin', 'wb') as f:
        for p in P: f.write(struct.pack('<5f4i', *p['o'], PASO, p['alto'], p['nx'], p['nz'], p['ny'], 0))
    # hacia dónde va la luz de la luna (la de greywood.gd: rotación −21°, 172°)
    a, b2 = math.radians(-21), math.radians(172); d = np.array([0, 0, -1.]); d = np.array([0, d[1] * math.cos(a) - d[2] * math.sin(a), d[1] * math.sin(a) + d[2] * math.cos(a)]); d = np.array([d[0] * math.cos(b2) + d[2] * math.sin(b2), d[1], -d[0] * math.sin(b2) + d[2] * math.cos(b2)])
    np.array([len(L), len(D), len(P), *d], 'f4').tofile(G + '/cab.bin'); json.dump(info, open(G + '/info.json', 'w')); print(len(L), 'luces ·', len(D), 'puertas · luna hacia', d.round(2), '· celdas', sum(p['nx'] * p['nz'] * p['ny'] for p in P))

imp = open(E + '/greywood/texturas/papeles_color.jpg.import').read(); SL = (int(imp.split('slices/horizontal=')[1].split()[0]), int(imp.split('slices/vertical=')[1].split()[0]))
FOCO = float(open(E + '/greywood/interior.gd').read().split('const FOCO_ANG := ')[1].split()[0])
if 'prepara' in sys.argv or not os.path.exists(G + '/tris.bin') : prepara()
if 'solo_prepara' in sys.argv: sys.exit()
subprocess.check_call(['gcc', '-O3', '-march=native', '-ffast-math', '-fopenmp', os.path.dirname(os.path.abspath(__file__)) + '/hornea.c', '-o', G + '/hornea', '-lm'])
subprocess.check_call([G + '/hornea', G, str(NF)] + SOLO.split())
