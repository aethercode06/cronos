"""Ver y medir a Damian sin Blender ni Godot: mueve la malla con numpy y la pinta con un rasterizador en C (milésimas por fotograma).
  cu = Cuerpo(p, 'm7_tiras.npz', '/tmp/dg/tx')     (con el .blend montado abierto)
  cu.hoja(clip, 'x.jpg', n=8, vistas=(20, -90))    hoja de fotogramas (en rojo, lo que se mete en el cuerpo)
  cu.mide(clip)                                     cuánto se meten los brazos, cuánto se estira la tela, cuánto patinan los pies"""
import numpy as np, bpy, ctypes, os, subprocess, cv2
from scipy.spatial import cKDTree
AQ = os.path.dirname(os.path.abspath(__file__)); SO = '/tmp/da/pinta_c.so'
if not os.path.exists(SO) or os.path.getmtime(SO) < os.path.getmtime(AQ+'/pinta_c.c'): subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-shared', '-fPIC', AQ+'/pinta_c.c', '-o', SO, '-lm'], check=True)
_c = ctypes.CDLL(SO).pinta; _q = ctypes.CDLL(SO).quien; FP = ctypes.POINTER(ctypes.c_float); IP = ctypes.POINTER(ctypes.c_int); UP = ctypes.POINTER(ctypes.c_ubyte)
def normales(V, T):
    n = np.cross(V[T[:, 1]]-V[T[:, 0]], V[T[:, 2]]-V[T[:, 0]]); N = np.zeros_like(V)
    for k in range(3): N += np.stack([np.bincount(T[:, k], n[:, j], len(V)) for j in range(3)], 1)
    return N/np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
class Cuerpo:
    def __init__(s, p, npz, tx):
        s.p = p; s.piezas = list(np.load(npz, allow_pickle=True)['piezas']); V, T, I, W, C, Q = [], [], [], [], [], []; b = 0
        for o in bpy.data.objects:
            if o.type != 'MESH': continue
            d = o.data; n = len(d.vertices); v = np.empty(n*3, np.float32); d.vertices.foreach_get('co', v); d.calc_loop_triangles(); t = np.empty(len(d.loop_triangles)*3, np.int32); d.loop_triangles.foreach_get('vertices', t); g = {x.index: p.i.get(x.name, 0) for x in o.vertex_groups}; ii = np.zeros((n, 4), int); ww = np.zeros((n, 4))
            for q in d.vertices:
                for k, e in enumerate(sorted(q.groups, key=lambda e: -e.weight)[:4]): ii[q.index, k] = g[e.group]; ww[q.index, k] = e.weight
            pz = np.empty(n, np.int32); d.attributes['pieza'].data.foreach_get('value', pz); c = np.full((n, 3), 60.); f = {'ropa_A': 'ropa_A.png', 'ropa_B': 'ropa_B.png', 'cuerpo': 'cabeza.png', 'pelo': None}.get(o.name)
            if f and os.path.exists(f'{tx}/{f}'):
                im = cv2.GaussianBlur(cv2.imread(f'{tx}/{f}')[:, :, :3], (0, 0), 4); uv = np.empty(len(d.loops)*2, np.float32); d.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); lv = np.empty(len(d.loops), np.int32); d.loops.foreach_get('vertex_index', lv); c[lv] = im[np.clip(((1-uv[:, 1])*im.shape[0]).astype(int), 0, im.shape[0]-1), np.clip((uv[:, 0]*im.shape[1]).astype(int), 0, im.shape[1]-1)]
            V.append(v.reshape(-1, 3)); T.append(t.reshape(-1, 3)+b); I.append(ii); W.append(ww/np.maximum(ww.sum(1, keepdims=True), 1e-6)); C.append(c); Q.append(pz); b += n
        s.V, s.T, s.I, s.W, s.C, s.Q = (np.concatenate(x) for x in (V, T, I, W, C, Q)); s.V = s.V.astype(float); e = np.sort(np.concatenate([s.T[:, [0, 1]], s.T[:, [1, 2]], s.T[:, [2, 0]]]), 1); s.E = np.unique(e, axis=0); s.L0 = np.linalg.norm(s.V[s.E[:, 0]]-s.V[s.E[:, 1]], axis=1); s.fuera = np.array([n.startswith('pelo') for n in s.piezas])[s.Q]
        f = lambda *n: np.isin(s.Q, [i for i, x in enumerate(s.piezas) if any(x.startswith(q) for q in n)]); s.es = f; s.tronco = np.flatnonzero(f('abrigo', 'delantal', 'camisa', 'tapa')); N0 = normales(s.V, s.T); s.N0 = N0; s.sig = -1
        s.brazo = {}
        for l, z in (('Left', 1), ('Right', -1)):
            m = f('manga_'+l) | (f('Human') & (s.V[:, 0]*z > .3)); a, b_ = p.H[p.b(l+'Arm')], p.H[p.b(l+'ForeArm')]; t = ((s.V-a)@(b_-a))/((b_-a)@(b_-a)); s.brazo[l] = np.flatnonzero(m & (t > .45))
    def arma(s, nom):
        """añade el arma (rígida, en la mano derecha) para verla y medir el agarre"""
        d = np.load(AQ+'/datos/armas_mallas.npz'); k = s.p.b('arma_Right'); v = s.p.H[k]+d[nom+'_V']@s.p.R0[k].T; n = len(v); b = len(s.V); s.piezas = s.piezas+['arma']; I = np.zeros((n, 4), int); I[:, 0] = k; W = np.zeros((n, 4)); W[:, 0] = 1; C = np.tile((60., 110., 215.) if nom == 'motosierra' else (120., 125., 130.), (n, 1)); s.V = np.concatenate([s.V, v]); s.T = np.concatenate([s.T, d[nom+'_T'].astype(np.int32)+b]); s.I = np.concatenate([s.I, I]); s.W = np.concatenate([s.W, W]); s.C = np.concatenate([s.C, C]); s.Q = np.concatenate([s.Q, np.full(n, len(s.piezas)-1)]); s.fuera = np.concatenate([s.fuera, np.ones(n, bool)]); s.N0 = normales(s.V, s.T); return s
    def huecos(s, P, vistas=(0, 45, 90, 135, 180, 225, 270, 315), W=420, H=640, alto=2.2):
        """desde cada lado, píxeles donde se ve el interior de una manga o del abrigo por encima de la cintura (costura abierta, puño hueco)"""
        mg, ab = s.es('manga'), s.es('abrigo', 'esclavina'); r = {}; k = H/alto; tq = s.Q[s.T[:, 0]]; zt = s.V[s.T].mean(1)[:, 2]; xt = np.abs(s.V[s.T].mean(1)[:, 0]); esm, esa = mg[s.T[:, 0]], ab[s.T[:, 0]] & (zt > 1.02) & (xt > .13); t = np.ascontiguousarray(s.T, np.int32); m = {}
        for a_ in vistas:
            a = np.radians(a_); R = np.array([[np.cos(a), np.sin(a), 0], [-np.sin(a), np.cos(a), 0], [0, 0, 1]]); Q = P@R.T; v = np.ascontiguousarray(np.stack([W/2+Q[:, 0]*k, H*.94-Q[:, 2]*k, Q[:, 1]*k], 1), np.float32); i = np.zeros((H, W), np.int32); zb = np.full((H, W), 1e9, np.float32); _q(W, H, len(t), t.ctypes.data_as(IP), v.ctypes.data_as(FP), i.ctypes.data_as(IP), zb.ctypes.data_as(FP)); j = np.abs(i)-1; rev = i*s.sig < 0; r[a_] = (int((rev & esm[j] & (i != 0)).sum()), int((rev & esa[j] & (i != 0)).sum())); m[a_] = i
        return r
    def pon(s, c, f=None, G=None, X=None, v=None):
        """vértices movidos en el fotograma f"""
        if G is None: G, X = c.fk()
        p = s.p; A = np.einsum('kij,klj->kil', G[f], p.R0); t = X[f]-np.einsum('kij,kj->ki', A, p.H); I, W, V = (s.I, s.W, s.V) if v is None else (s.I[v], s.W[v], s.V[v]); B = np.einsum('vk,vkij->vij', W, A[I]); return np.einsum('vij,vj->vi', B, V)+np.einsum('vk,vki->vi', W, t[I])
    def dentro(s, P, N, l):
        """cuánto se mete cada vértice del brazo en el tronco vestido (metros)"""
        b = s.brazo[l]; tr = s.tronco; k = cKDTree(P[tr]); d, i = k.query(P[b], 6); q = P[b][:, None]-P[tr][i]; h = (q*N[tr][i]).sum(-1); w = 1/np.maximum(d, 1e-3); sd = (h*w).sum(1)/w.sum(1); sd[d[:, 0] > .16] = 1.; return np.maximum(-sd, 0)
    def foto(s, P, ang, W=300, H=460, cen=(0, 0, .96), alto=2.25, rojo=None):
        a = np.radians(ang); R = np.array([[np.cos(a), np.sin(a), 0], [-np.sin(a), np.cos(a), 0], [0, 0, 1]]); Q = (P-np.array(cen))@R.T; k = H/alto; N = normales(P, s.T)@R.T; v = np.stack([W/2+Q[:, 0]*k, H/2-Q[:, 2]*k, Q[:, 1]*k], 1).astype(np.float32); L = np.array([-.45, -.7, .55]); L /= np.linalg.norm(L); u = np.abs(N@L)*.95+.28; C = s.C*u[:, None]*1.5+8
        if rojo is not None: C[rojo] = (40, 40, 255)
        im = np.full((H, W, 3), 120, np.uint8); zb = np.full((H, W), 1e9, np.float32); C = np.ascontiguousarray(C, np.float32); t = np.ascontiguousarray(s.T, np.int32); y = H/2+cen[2]*k; im[int(min(H-1, y)):] = 96; _c(W, H, len(t), t.ctypes.data_as(IP), v.ctypes.data_as(FP), C.ctypes.data_as(FP), im.ctypes.data_as(UP), zb.ctypes.data_as(FP)); return im
    def hoja(s, c, f, n=8, vistas=(20, -90), a=0, b=None, W=300, H=460, cen=(0, 0, .96), alto=2.25):
        G, X = c.fk(); b = len(c) if b is None else b; F = np.linspace(a, b, n, endpoint=False).astype(int); fil = [[] for _ in vistas]
        for q in F:
            P = s.pon(c, q, G, X); N = normales(P, s.T); r = np.zeros(len(P), bool)
            for l in s.brazo: x = s.dentro(P, N, l); r[s.brazo[l][x > .006]] = True
            for k, v in enumerate(vistas): im = s.foto(P, v, W, H, (X[q, s.p.b('Hips'), 0]*.0+cen[0], cen[1], cen[2]), alto, r); cv2.putText(im, str(q), (6, 18), 0, .5, (255, 255, 255), 1); fil[k].append(im)
        cv2.imwrite(f, np.vstack([np.hstack(x) for x in fil]), [1, 90])
    def mide(s, c, nom='', paso=3):
        G, X = c.fk(); m = {l: [] for l in s.brazo}; st = []; e = ~s.fuera[s.E[:, 0]]; E, L0 = s.E[e], s.L0[e]; ok = L0 > .004; E, L0 = E[ok], L0[ok]; pq = s.Q[E[:, 0]]
        for f in range(0, len(c), paso):
            P = s.pon(c, f, G, X); N = normales(P, s.T)
            for l in s.brazo: x = s.dentro(P, N, l); m[l].append((x.max(), (x > .006).mean()))
            st.append(np.linalg.norm(P[E[:, 0]]-P[E[:, 1]], axis=1)/L0)
        st = np.array(st); r = {}
        print(f'MIDE {nom:13s}', ' '.join(f'{l[0]}: {max(q[0] for q in v)*100:4.1f} cm {np.mean([q[1] for q in v])*100:4.1f}%' for l, v in m.items()), '| estira', ' '.join(f'{s.piezas[k][:9]} {np.percentile(st[:, pq == k].max(0), 98):.2f}/{np.percentile(st[:, pq == k].min(0), 2):.2f}' for k in np.unique(pq) if s.piezas[k].split('_')[0] in ('abrigo', 'manga', 'pernera', 'bota', 'esclavina', 'delantal') and not s.piezas[k].endswith('Right')), flush=True)
        # pies: los apoyados, cuánto se mueven respecto al suelo que pasa
        v = getattr(c, 'vel', 0.) or 0.
        for l in s.brazo:
            q = X[:, s.p.b(l+'ToeBase')]; h = q[:, 2]-s.p.H[s.p.b(l+'ToeBase')][2]; d = np.gradient(q[:, :2], axis=0)*30-np.array([0, v]); ap = h < .025; r[l] = np.linalg.norm(d[ap], axis=1).mean() if ap.any() else 0
        if v: print('      patina', {k: round(float(x), 2) for k, x in r.items()}, 'm/s de', round(v, 2), '· hunde', round(float(min(X[:, s.p.b(l+q)][:, 2].min()-s.p.H[s.p.b(l+q)][2] for l in s.brazo for q in ('Foot', 'ToeBase')))*100, 1), 'cm')
