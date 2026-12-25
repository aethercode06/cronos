"""El pelo de la madre y el de Damian, hecho de nuevo sobre el modelo ya montado (no toca huesos ni animaciones): 300 mechones que se peinan hacia
atrás, se sueltan y caen (peso, choques con la cabeza y la ropa, separación, memoria del peinado); cada uno lleva varias láminas de hebras finas
(hebras.py), y encima van los pelos sueltos, la pelusa del nacimiento y un casquete oscuro pegado al cráneo para que no se vea la piel.
python3 pelo.py <madre|damian> <carpeta engine> <salida.bin>   → luego tests/gw_pelo_malla.tscn lo guarda como malla de Godot"""
import sys, json, struct, math, numpy as np, bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy.spatial import cKDTree
from scipy.interpolate import CubicSpline
quien, eng, out = sys.argv[1:4]; DA = quien == 'damian'; rng = np.random.default_rng(5 if DA else 7)
NN = lambda v: v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9); sm = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((np.asarray(x, float)-a)/(b-a), 0, 1))
# ---------------------------------------------------------------- el modelo
b = open(f'{eng}/greywood/{quien}/{quien}.glb', 'rb').read(); l = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20+l]); B0 = 20+l+8
def acc(i):
    a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]; t = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a['componentType']]
    return np.frombuffer(b, t, a['count']*n, B0+v.get('byteOffset', 0)+a.get('byteOffset', 0)).reshape(-1, n)
aB = lambda P: np.stack([P[..., 0], -P[..., 2], P[..., 1]], -1)      # de los ejes de Godot a los de Blender (Z arriba, −Y delante)
aG = lambda P: np.stack([P[..., 0], P[..., 2], -P[..., 1]], -1)
KE = 1.15 if DA else 1.; CD = np.array([0, -.061, 1.795]) if DA else np.array([0, -.075, 1.735]); CM = np.array([0, -.075, 1.735]); ida = lambda P: (P-CD)/KE+CM; vuelta = lambda P: (P-CM)*KE+CD      # todo en la medida de la cabeza de ella
mats = [m['name'] for m in J['materials']]; prim = {}
for m in J['meshes']:
    for p in m['primitives']: prim.setdefault(mats[p['material']], []).append((ida(aB(acc(p['attributes']['POSITION']))), acc(p['indices']).reshape(-1, 3)))
def arbol(ns):
    P, F, o = [], [], 0
    for n in ns:
        for p, f in prim[n]: P.append(p); F.append(f+o); o += len(p)
    P, F = np.concatenate(P), np.concatenate(F); return P, F, BVHTree.FromPolygons(P.tolist(), F.tolist())
Pc, Fc, tb = arbol(['damian_piel'] if DA else ['madre_cabeza', 'madre_cuerpo']); _, _, tv = arbol(['damian_ropa_A'] if DA else ['madre_vestido'])
sk = J['skins'][0]; nom = [J['nodes'][i]['name'] for i in sk['joints']]; ibm = acc(sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1); pos = {n: ida(aB(np.linalg.inv(m)[:3, 3])) for n, m in zip(nom, ibm)}; NC = 3 if DA else 4
CAD = {n[5:-2]: np.array([pos[f'pelo_{n[5:-2]}_{i}'] for i in range(1, NC+1)]) for n in nom if n.startswith('pelo_') and n.endswith('_1')}
# ---------------------------------------------------------------- el nacimiento
ls = np.radians([0, 20, 40, 60, 78, 95, 120, 180]); lz = [1.790, 1.788, 1.776, 1.756, 1.733, 1.706, 1.655, 1.632] if DA else [1.783, 1.782, 1.774, 1.757, 1.731, 1.702, 1.655, 1.635]; C = Vector((0, -.075, 1.735))
azi = lambda p: np.arctan2(p[..., 0], -(p[..., 1]+.075)); liz = lambda p: np.interp(np.abs(azi(p)), ls, lz)+.0035*np.sin(azi(p)*13+1)+.002*np.sin(azi(p)*29)
def cabeza(d): h = tb.ray_cast(C+Vector(d)*.4, -Vector(d)); return h
def puntos(n, cond=lambda p: True, cand=14):
    r = []; k = []
    while len(r) < n:
        c_ = None; bd = -1
        for _ in range(cand):
            h = cabeza(NN(rng.normal(size=3)))
            if h[0] is None: continue
            p = np.array(h[0])
            if p[2] < liz(p) or not cond(p): continue
            m = np.linalg.norm(np.array(r)-p, axis=1).min() if r else 1
            if m > bd: bd = m; c_ = (p, np.array(h[1]))
        if c_: r.append(c_[0]); k.append(c_[1])
    return np.array(r), np.array(k)
radial = lambda P: NN(np.stack([P[..., 0], P[..., 1]+.07, np.maximum(0, P[..., 2]-1.735)], -1))
# ---------------------------------------------------------------- mapas de distancia (choques rápidos)
LO, HI, VX = np.array([-.24, -.26, 1.20]), np.array([.24, .20, 1.90]), .007; n_ = np.ceil((HI-LO)/VX).astype(int)+1; gx = np.stack(np.meshgrid(*[LO[i]+np.arange(n_[i])*VX for i in range(3)], indexing='ij'), -1)
def mapa(t, tope):
    D = np.full(n_, tope, np.float32); G = np.zeros((*n_, 3), np.float32)
    for i in np.ndindex(*n_):
        h = t.find_nearest(gx[i], tope)
        if h[0] is not None: v = Vector(gx[i])-h[0]; s = 1 if v.dot(h[1]) > 0 else -1; D[i] = s*h[3]; G[i] = h[1]
    return D, G
def mira(M, P):
    D, G = M; q = (P-LO)/VX; q = np.clip(q, 0, n_-1.001); i = q.astype(int); f = q-i; d = 0; g = 0
    for a in (0, 1):
        for e in (0, 1):
            for c in (0, 1): w = (f[..., 0] if a else 1-f[..., 0])*(f[..., 1] if e else 1-f[..., 1])*(f[..., 2] if c else 1-f[..., 2]); d = d+w*D[i[..., 0]+a, i[..., 1]+e, i[..., 2]+c]; g = g+w[..., None]*G[i[..., 0]+a, i[..., 1]+e, i[..., 2]+c]
    return d, NN(g)
if DA:
    Pr = np.concatenate([q[0] for q in prim['damian_ropa_A']]); ZC = np.arange(1.45, 1.66, .01); AC = np.linspace(-np.pi, np.pi, 37); rr = np.hypot(Pr[:, 0], Pr[:, 1]+.05); aa = np.arctan2(Pr[:, 0], -(Pr[:, 1]+.05)); RC = np.zeros((36, len(ZC)))
    for i in range(36):
        for j_, z in enumerate(ZC): m = (np.abs((aa-(AC[i]+AC[i+1])/2+np.pi) % (2*np.pi)-np.pi) < .16) & (Pr[:, 2] > z-.012) & (rr < .20); RC[i, j_] = rr[m].max() if m.any() else 0
    RC[np.abs((AC[1:]+AC[:-1])/2) < .9] = 0
ZCO = 1.475      # por debajo de aquí, el pelo de la espalda de Damian va metido en el abrigo: no se dibuja
if DA: print('cuello', [(round(float((AC[i]+AC[i+1])/2), 1), round(float(ZC[RC[i] > 0].max()), 3) if (RC[i] > 0).any() else 0, round(float(RC[i].max()), 3)) for i in range(0, 36, 3)])
def cuello(q, atr, m=.006):
    if not DA: return q
    r = np.hypot(q[..., 0], q[..., 1]+.05); a = np.arctan2(q[..., 0], -(q[..., 1]+.05)); o = RC[np.clip(((a+np.pi)/(2*np.pi)*36).astype(int), 0, 35), np.clip(((q[..., 2]-1.45)/.01).round().astype(int), 0, len(ZC)-1)]*((q[..., 2] > 1.445) & (q[..., 2] < 1.66))
    f = np.where((o > 0) & (r < o+m), (o+m)/np.maximum(r, .02), 1.); f = np.minimum(f, 1.5); dn = np.where((o > 0) & (r > o-.022), np.maximum(o-.022, .05)/np.maximum(r, .02), 1.); f = np.where(atr, dn, f); q = q.copy(); q[..., 0] *= f; q[..., 1] = (q[..., 1]+.05)*f-.05; return q
Mc, Mv = mapa(tb, .05), mapa(tv, .05); print('mapas', n_)
# ---------------------------------------------------------------- mechones: se peinan y se sueltan
NG, NJ = 300, 30; R0, N0 = puntos(NG); az = azi(R0); alto = sm(1.72, 1.80, R0[:, 2]); fre = sm(-.035, -.125, R0[:, 1])*sm(1.735, 1.775, R0[:, 2])*sm(1.0, .55, np.abs(az)); s0 = np.sign(R0[:, 0]+rng.normal(size=NG)*.016); s0[s0 == 0] = 1; sl = np.clip(R0[:, 0]/.052+rng.normal(size=NG)*.22, -1, 1)
ATR = (np.abs(sl) < .62) & (np.abs(az) > 0) & ((alto > .35) | (fre > .3)) | (np.abs(az) > 1.85)      # los que caen por la espalda; los demás, por delante del hombro
LG = rng.uniform(.33, .47, NG)*np.where(rng.random(NG) < .22, rng.uniform(.6, .85, NG), 1)*(1+.08*alto)
if DA: LG *= .93
sg = LG/(NJ-1); f_ = np.linspace(0, 1, NJ); s_ = f_[None]*LG[:, None]
# hacia dónde nace: delante, hacia atrás y arriba; arriba, hacia atrás y su lado; por los lados y detrás, hacia abajo
dl = np.stack([np.sin(az)*.35, np.full(NG, .30)+.25*sm(1.2, 1.7, np.abs(az))-.55*sm(1.7, 2.6, np.abs(az)), -.75+.35*alto], 1); df = np.stack([sl*(.55+.35*rng.random(NG)), .95-.20*rng.random(NG), np.full(NG, .30)], 1); dt_ = np.stack([sl*.80, .85-.45*np.abs(sl), .05*np.ones(NG)], 1); da = dl*(1-alto)[:, None]+dt_*alto[:, None]; D0 = NN(NN(da)*(1-fre)[:, None]+NN(df)*fre[:, None]+rng.normal(size=(NG, 3))*.16)
D0 = NN(D0-N0*(D0*N0).sum(1, keepdims=True)*.9+N0*((.08+.13*fre+.07*alto) if DA else (.05+.09*fre+.03*alto))[:, None]); ca = np.stack([sl*(.10+.45*alto+.25*fre), np.where(ATR, .55*(alto+fre).clip(0, 1)+.08, .04-.30*rng.random(NG)), np.full(NG, -1.)], 1)
gira = sm(0, 1, s_/(.050+(.050*alto+.040*fre)*np.where(ATR, 1.25, 1)+.02*rng.random(NG))[:, None]); DR = NN(D0[:, None]*(1-gira)[..., None]+NN(ca)[:, None]*gira[..., None])      # la forma peinada
x = np.zeros((NG, NJ, 3)); x[:, 0] = R0; x[:, 1:] = R0[:, None]+np.cumsum(DR[:, :-1]*sg[:, None, None], 1); v = np.zeros_like(x); g = np.array([0, 0, -9.8]); dt = 1/60; capa = .004+(.012 if DA else .008)*alto*rng.uniform(.4, 1.2, NG)+.010*fre*rng.random(NG)+.010*rng.random(NG)
if DA: capa *= .8
mem = (.50*np.exp(-(s_/.055)**2)+.016)[:, 2:, None]
def hombro(x):      # al llegar al hombro el pelo no se abre: cae por delante o por la espalda
    z = sm(1.64, 1.54, x[..., 2]); a = np.zeros_like(x); a[..., 0] = -(x[..., 0]-np.clip(x[..., 0], -.092, .092))*160*z; a[..., 1] = (np.where(ATR[:, None], .085, -.125)-x[..., 1])*45*z; return a
def choca(x):
    q = x[:, 1:]; of = capa[:, None]*np.minimum(1, np.arange(1, NJ)/3); d, n = mira(Mc, q); q = q+n*np.clip(of-d, 0, .03)[..., None]; d, n = mira(Mv, q); o = .004+of*.4; q = q+n*(np.clip(o-d, 0, .03)*(d > -.045)*(~ATR[:, None] if DA else 1))[..., None]; q = cuello(q, ATR[:, None])
    X, Y, Z = q[..., 0], q[..., 1], q[..., 2]; lim = np.interp(Z, [1.50, 1.56, 1.62, 1.70, 1.765, 1.785], [.030, .050, .061, .064, .056, 0]); m = (Y < -.095) & (Z > 1.50) & (Z < 1.785) & (np.abs(X) < lim); q[..., 0] = np.where(m, X+(np.where(np.abs(X) < .012, s0[:, None], np.sign(X))*lim-X)*.5, X); x[:, 1:] = q; return x      # la cara, libre
for it in range(300):
    y = x+v*dt*(.955 if it < 230 else .88)+g*dt*dt*.5+hombro(x)*dt*dt; y[:, 0] = R0; y[:, 1] = R0+DR[:, 0]*sg[:, None]
    for _ in range(12):
        ob = y[:, 1:-1]+DR[:, 1:-1]*sg[:, None, None]; y[:, 2:] += (ob-y[:, 2:])*mem*np.exp(-(s_/.12)**2)[:, 2:, None]; t = y[:, 1:]-y[:, :-1]; y[:, 2:] += (y[:, 1:-1]+t[:, :-1]-y[:, 2:])*.05
        e = y[:, 1:]-y[:, :-1]; q = np.linalg.norm(e, axis=2, keepdims=True); c = e*(1-sg[:, None, None]/np.maximum(q, 1e-6)); y[:, 1:] -= c*.5; y[:, 1:-1] += c[:, 1:]*.5; y[:, 0] = R0; y[:, 1] = R0+DR[:, 0]*sg[:, None]
    if it % 2 == 0:
        q = y[:, 2:].reshape(-1, 3); id_ = np.repeat(np.arange(NG), NJ-2); pr = cKDTree(q).query_pairs(.012, output_type='ndarray'); pr = pr[id_[pr[:, 0]] != id_[pr[:, 1]]]
        if len(pr): e = q[pr[:, 0]]-q[pr[:, 1]]; k = np.linalg.norm(e, axis=1, keepdims=True); e = e/np.maximum(k, 1e-6)*(.012-k)*.20; np.add.at(q, pr[:, 0], e); np.add.at(q, pr[:, 1], -e); y[:, 2:] = q.reshape(NG, NJ-2, 3)
    y = choca(y); v = np.clip((y-x)/dt, -2.5, 2.5); x = y
print('soltado', round(float(np.abs(v[:, 3:]).mean()), 3), 'm/s · punta más baja', round(float(x[..., 2].min()), 3))
# ondas: los mechones vecinos ondulan parecido, y cada uno a su manera
def marco(P): T = NN(np.gradient(P, axis=-2)); R = radial(P); S = NN(np.cross(T, R)); return T, S, np.cross(S, T)
G = x.copy(); T, S, N = marco(G); vec = lambda k: np.sin((R0*k).sum(1)*1.)
fa = 3*vec(np.array([31, 17, 23]))+rng.normal(size=NG)*.45; fb = 3*vec(np.array([-19, 29, 13]))+rng.normal(size=NG)*.45; om = 6.283/(.115+.03*vec(np.array([13, 9, 21]))+rng.normal(size=NG)*.010); am = rng.uniform(.004, .0125, NG)*(1.1 if DA else 1); q = sm(.04, .20, s_)*am[:, None]
G += S*((np.sin(fa[:, None]+s_*om[:, None])+.22*np.sin(fb[:, None]*2+s_*om[:, None]*2.1))*q)[..., None]+N*(np.cos(fb[:, None]+s_*om[:, None]*.9)*q*.75)[..., None]
def fuera(P, m=.0025, atr=False):
    d, n = mira(Mc, P); P = P+n*np.clip(m-d, 0, .02)[..., None]; d, n = mira(Mv, P); return cuello(P+n*(np.clip(m+.001-d, 0, .02)*(d > -.03)*(~np.asarray(atr) if DA else 1))[..., None], atr, .004)
G[:, 1:] = fuera(G[:, 1:], atr=ATR[:, None])
# los que cruzan la cara siguen a sus propios huesos
kc = [k for k in CAD if k.startswith('c')]; kn = [k for k in CAD if not k.startswith('c')]; CG = []
for k in kc:
    q = CAD[k]; r, n = puntos(1, lambda p: np.linalg.norm(p-q[0]) < .085 and p[2] < liz(p)+.028 and p[2] > min(q[0][2]+.006, 1.782) and abs(p[0]-q[0][0]) < .026, 6); fin = q[-1]+(q[-1]-q[-2])*1.1; W = np.concatenate([r, q, fin[None]]); u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(W, axis=0), axis=1))]); c = CubicSpline(u/u[-1], W)(f_); CG.append(fuera(c, .004))
# ---------------------------------------------------------------- láminas
V, NO, TA, UV, CO, FA, IDX, WU, WK, LAM = [], [], [], [], [], [], 0, [], [], []
def lamina(P, ancho, col, cana, tono, gir, cad, u0=0., u1=1., sL=None, uv1=1., abre=.55, alfa=1.):
    """P = eje; ancho en la raíz y su caída; gir = cuánto se tumba (raíz, punta); cad = cadena fija o None; u0-u1 = tramo del pelo que ocupa"""
    global IDX, WK; n = len(P); T, S, N = marco(P); u = np.linspace(0, 1, n); a = gir[0]+(gir[1]-gir[0])*u; W = S*np.cos(a)[:, None]+N*np.sin(a)[:, None]; w = ancho*(.70+.30*np.minimum(1, u*6))*(1-.30*sm(.55, 1, u)); nc = np.cross(W, T); R = radial(P); nc *= np.sign((nc*R).sum(1, keepdims=True)+1e-6); esp = rng.random() < .5
    for lado in (-1, 1): V.append(P+W*(w*lado/2)[:, None]); NO.append(NN(R*.38+nc*.70+W*lado*abre)); TA.append(T); UV.append(np.stack([np.full(n, (col+.5+.488*lado*(-1 if esp else 1))/8), .002+u*uv1*.996], 1)); CO.append(np.stack([np.ones(n), np.broadcast_to(cana, n), np.full(n, tono), np.full(n, alfa)], 1)); WU.append(u0+u*(u1-u0)); WK += [cad]*n
    i = np.arange(n-1); f = np.concatenate([np.stack([IDX+i, IDX+i+1, IDX+n+i+1], 1), np.stack([IDX+i, IDX+n+i+1, IDX+n+i], 1)]); FA.append(f); LAM.append((len(f), ancho*np.linalg.norm(np.diff(P, axis=0), axis=1).sum(), 2*n)); IDX += 2*n
esp_ = [CubicSpline(f_, q) for q in G]; tr = cKDTree(R0); FIN = NN(G[:, 14]-G[:, 0]); AT = [False]
def cana_de(p, u, gr):      # canas: sobre todo delante y en las sienes, desde la raíz; algún mechón entero
    d = float(sm(-.02, -.12, p[1])); return np.clip((.46+.10*d+gr if DA else .02+.20*d*(1-.65*sm(.10, .7, u))+gr), 0, .96)
def alisa(P, n=3):
    P = P.copy()
    for _ in range(n): P[1:-1] += (.5*(P[:-2]+P[2:])-P[1:-1])*.6; P[-1] += (2*P[-2]-P[-3]-P[-1])*.25
    return P
def nseg(L, cr=1.): return int(np.clip(round(L/.0160*cr), 6, 24))
def sigue(p, n, i, junta, radio, cola, ns, desde=0.):
    """Un eje que nace en p, cae como los mechones de alrededor y solo hacia la punta se junta con el suyo"""
    u = np.linspace(desde, 1, ns)*cola; dd, ii = tr.query(p, 6); q = (ATR[ii] == ATR[i]) & ((FIN[ii]*FIN[i]).sum(1) > .90) & (np.abs(FIN[ii]-FIN[i]).max(1) < .4); ii, dd = ii[q][:4], dd[q][:4]
    if len(ii) == 0: ii, dd = np.array([i]), np.array([.01])
    AT[0] = ATR[i]
    w = 1/np.maximum(dd, .005)**1.4; w /= w.sum(); D = sum(k*(esp_[m](u)-esp_[m](u[0])) for k, m in zip(w, ii)); c = esp_[i](u); prop = p-n*.0035+D; T, S, N = marco(c); th = rng.uniform(0, 6.28); r = radio*(1-.45*u)*(1+.8*sm(.8, 1, u)); c = c+S*(np.cos(th+u*1.8)*r)[:, None]+N*(abs(np.sin(th+u*1.8))*r*.8)[:, None]; k = (junta*sm(.22, .92, u))[:, None]; P = prop*(1-k)+c*k; z = rng.uniform(0, 6.28, 2); P = P+S*(np.sin(z[0]+u*rng.uniform(6, 13))*.0035*sm(.15, .6, u))[:, None]; P[1:] = fuera(P[1:], .002, AT[0]); return alisa(P)
def reparte(n, cond, ancho, cols, junta, radio, cola, gir, tono=(.35, .75), cr=1., abre=.55):
    q, m = puntos(n, cond, 10)
    for p, nn in zip(q, m):
        _, ii = tr.query(p, 4); i = int(rng.choice(ii[:3])); 
        co = rng.uniform(*cola); L = LG[i]*co; gr = rng.normal()*(.20 if DA else .09)+(rng.uniform(.15, .40) if not DA and ancho < .02 and rng.random() < .22 else 0); a = rng.normal()*gir; ns = nseg(L, cr); P = sigue(p, nn, i, rng.uniform(*junta), radio*rng.uniform(.4, 1.), co, ns); u = np.linspace(0, 1, ns); borde = p[2] < liz(p)+.009 and abs(azi(p)) < 1.8; zc = P[:, 2] < ZCO; ok = not (DA and ATR[i] and zc.any()); nk = ns if ok else max(4, int(np.argmax(zc))+1); P = P[:nk]; u = u[:nk]; co = co*(nk-1)/(ns-1); al = 1-(sm(rng.uniform(.025, .05), 0, u*L) if borde else 0)*1.;  lamina(P, ancho*rng.uniform(.75, 1.3)*(.55 if borde else 1), int(rng.choice([5, 7, 3] if borde else cols)), cana_de(p, u, gr), rng.uniform(*tono), (a*.25, a), None, 0, co, abre=abre, alfa=al, uv1=(nk-1)/(ns-1) if nk < ns else 1.)
# 1 · fondo: láminas anchas y tupidas pegadas a la cabeza   2 · mechones   3 · hebras sueltas por encima
reparte(215, lambda p: True, .024, [0, 0, 1], (.1, .4), .010, (.70, .92), .14, (.15, .45), .8)
reparte(300, lambda p: True, .0150, [1, 1, 2, 3], (.25, .75), .014, (.8, 1.), .45, (.30, .85), .95)
reparte(170, lambda p: p[1] < -.01, .0120, [2, 3, 4, 4, 5], (.25, .8), .015, (.8, 1.), .6, (.35, .95), .95)
reparte(120, lambda p: True, .014, [5, 5, 4], (.05, .5), .026, (.85, 1.), .9, (.5, 1.), .9)
reparte(64, lambda p: .85 < abs(azi(p)) < 1.9 and p[2] < liz(p)+.035, .013, [1, 2, 3], (.1, .4), .006, (.34, .62), .5, (.35, .8), 1.)      # sienes: que no quede hueco entre la cara y la melena
n1 = len(LAM)
# nacimiento: raíces cortas y tupidas en la línea del pelo, peinadas como su mechón
q, m = puntos(170, lambda p: p[2] < liz(p)+.014 and abs(azi(p)) < 1.75, 10)
for p, nn in zip(q, m):
    i = tr.query(p)[1]; L = rng.uniform(.035, .085); co = L/LG[i]; P = sigue(p-DR[i, 0]*.002, nn, i, .15, .004, co, 6); P += radial(P)*(rng.uniform(-.001, .004)*np.linspace(0, 1, 6)**2)[:, None]; a = rng.normal()*.35; lamina(P, rng.uniform(.010, .018), 7, cana_de(p, np.linspace(0, .2, 6), rng.normal()*.08), rng.uniform(.3, .8), (a, a), None, 0, co, abre=.4, alfa=.45+.55*np.linspace(0, 1, 6)*rng.uniform(.6, 1))
# pelos que se escapan: hacen la aureola. Nacen por toda la melena, se separan y se rizan
SU = np.arange(len(LAM), len(LAM)+150)
for _ in range(150):
    i = rng.integers(NG); u0 = rng.uniform(0, .34 if not (DA and ATR[i]) else .2); L = rng.uniform(.07, .20); ns = 11; t = np.linspace(0, 1, ns); c = esp_[i](np.minimum(1, u0+t*L/LG[i])); T, S, N = marco(c); R = radial(c); z = L*rng.uniform(.10, .42)*t**1.6; ph = rng.uniform(0, 6.28); w = L*rng.uniform(.04, .13)
    P = c+R*(z-.002)[:, None]+S*(np.sin(ph+t*rng.uniform(2, 6))*w*t+rng.normal()*L*.18*t**1.5)[:, None]+np.array([0, 0, 1.])*(rng.uniform(0, .25)*L*t**1.3)[:, None]; P = alisa(fuera(P, .004, ATR[i]), 4); a = rng.normal()*1.2; lamina(P, rng.uniform(.010, .022), 6, np.clip(rng.normal(.45, .2)+(.25 if DA else 0), 0, 1), rng.uniform(.5, 1.), (a, a+rng.normal()), None, u0, min(1, u0+L/LG[i]), abre=.2)
for c, k in zip(CG, kc):      # los que cruzan la cara: finos, de tres láminas
    cs = CubicSpline(f_, c); L = np.linalg.norm(np.diff(c, axis=0), axis=1).sum()
    for j in range(3): ns = nseg(L, 1.25); u = np.linspace(0, 1, ns)*(1-.13*j*rng.random()); P = cs(u); T, S, N = marco(P); th = rng.uniform(0, 6.28); P = P+(S*np.cos(th)+N*abs(np.sin(th)))*(.0022*np.sin(u*9+j*2)*sm(0, .2, u))[:, None]; a = rng.normal()*.5; lamina(P, [.008, .006, .010][j], [4, 3, 6][j], cana_de(P[0], u, rng.normal()*.1), .7, (a*.2, a), k)
print('láminas', len(LAM), 'triángulos', sum(q[0] for q in LAM))
# casquete: la piel de la cabeza dentro del nacimiento, un milímetro por fuera; se deshace en el borde
P, F = prim['damian_piel' if DA else 'madre_cabeza'][0]; e = P[:, 2]-liz(P); ce = (e > -.004) & (np.linalg.norm(P-CM, axis=1) < .16) & (P[:, 2] > 1.60); Fk = F[ce[F].all(1)]; us = np.unique(Fk); nP = np.zeros_like(P); t = np.cross(P[F[:, 1]]-P[F[:, 0]], P[F[:, 2]]-P[F[:, 0]]); [np.add.at(nP, F[:, i], t) for i in range(3)]
# solo la piel de fuera (hay orejas y pliegues por dentro)
nP = NN(nP); us = us[(nP[us]*radial(P[us])).sum(1) > .15]; mm = np.full(len(P), -1); mm[us] = np.arange(len(us)); Fk = mm[Fk]; Fk = Fk[(Fk >= 0).all(1)]; Pk = P[us]+nP[us]*.0011; i = tr.query(Pk)[1]; tk = NN(DR[i, 1]-nP[us]*(DR[i, 1]*nP[us]).sum(1, keepdims=True)); az_ = azi(Pk)
NCA = len(us); V.append(Pk); NO.append(NN(nP[us])); TA.append(tk); UV.append(np.stack([(.06+.88*((az_*1.7) % 1.))/8, .10+.25*((Pk[:, 2]*4) % 1.)], 1)); CO.append(np.stack([np.full(NCA, .55), np.full(NCA, .55 if DA else .12), np.full(NCA, .1), sm(.000, .018, e[us])], 1)); WU.append(np.zeros(NCA)); WK += [None]*NCA; FA.append(Fk+IDX); IDX += NCA; print('casquete', NCA, len(Fk))
V, NO, TA, UV, CO, WU = [np.concatenate(q).astype(np.float64) for q in (V, NO, TA, UV, CO, WU)]
# ---------------------------------------------------------------- sombra de unas láminas sobre otras (sin el casquete)
nl = len(V)-NCA; Fl = np.concatenate(FA[:-1]); t = BVHTree.FromPolygons(V[:nl].tolist(), Fl.tolist()); R = radial(V); som = np.ones(len(V))
for i in range(nl):
    s = 0.
    for d, k in ((R[i], 1.), (NN(R[i]+np.array([0, 0, .9])), .8), (NN(R[i]+TA[i]*.8), .5)):
        q = Vector(V[i]+d*.0025); d = Vector(d)
        for _ in range(7):
            h = t.ray_cast(q, d, .09)
            if h[0] is None: break
            s += k*.42; q = h[0]+d*.0015
    som[i] = .13+.87*math.exp(-s*.46)
for i in range(nl, len(V)): som[i] = .5
# se suaviza a lo largo de cada lámina
CO[:, 0] *= som
# ---------------------------------------------------------------- pesos: los mismos huesos de antes
hd = [i for i, n in enumerate(nom) if n.endswith('Head')][0]; US = [.22, .48, .74] if DA else [.20, .40, .60, .80]; mid = np.array([CAD[k][-2 if NC == 4 else -1] for k in kn]); full = {k: np.array([CAD[k][i] for i in range(NC)]) for k in CAD}; WG = np.zeros((len(V), 8)); JT = np.zeros((len(V), 8), int); WJ = np.zeros((len(V), len(nom)))
cu = sm(.20, .50, WU) if DA else sm(.24, .56, WU); DK = np.stack([np.linalg.norm(V[:, None]-full[k][None], axis=2).min(1) for k in kn], 1); DK = np.where(np.sign(V[:, :1])*np.array([full[k][:, 0].mean() for k in kn])[None] < -.02, DK+.05, DK); wa = np.exp(-(DK/.034)**2)+1e-9*np.exp(-DK); wa /= wa.sum(1, keepdims=True); lid = np.concatenate([np.full(q[2], i) for i, q in enumerate(LAM)]); pe = np.where(np.isin(lid, SU), np.concatenate([np.tile((np.arange(q[2]//2) < 2)*1., 2) for q in LAM]), sm(.12, .5, WU[:nl]))+1e-4; me = np.stack([np.bincount(lid, wa[:nl, j]*pe) for j in range(len(kn))], 1)/np.bincount(lid, pe)[:, None]; wa[:nl] = me[lid]      # cada lámina, siempre de los mismos huesos (si cambia a medio camino, se quiebra)
o = np.argsort(-wa, 1)[:, 2:]; np.put_along_axis(wa, o, 0, 1); wa /= wa.sum(1, keepdims=True); fij = np.array([k if k else '' for k in WK]); h2 = (US[1]-US[0])/2
tram = [np.clip((WU-q+h2)/(2*h2), 0, 1) for q in US[1:]]; tw = [1-tram[0]]+[tram[i]*(1-tram[i+1]) for i in range(len(tram)-1)]+[tram[-1]]
if NC == 4: tw = [1-tram[0], tram[0]*(1-tram[1]), tram[1]*(1-tram[2]), tram[2]]
WJ[:, hd] = 1-cu
for j, k in enumerate(kn):
    for i in range(NC): WJ[:, nom.index(f'pelo_{k}_{i+1}')] += cu*wa[:, j]*tw[i]*(fij == '')
for k in kc:
    for i in range(NC): WJ[:, nom.index(f'pelo_{k}_{i+1}')] += cu*tw[i]*(fij == k)
o = np.argsort(-WJ, 1)[:, :4]; w4 = np.take_along_axis(WJ, o, 1); w4 /= w4.sum(1, keepdims=True)
# ---------------------------------------------------------------- a Godot: tres niveles de detalle (de lejos, menos láminas y más anchas no hacen falta: se quitan las finas)
ini = np.cumsum([0]+[q[0] for q in LAM]); r = np.random.default_rng(1); area = np.array([q[1] for q in LAM]); todas = np.concatenate(FA)
def nivel(fr): k = np.argsort(-(area*r.uniform(.5, 1.5, len(area))))[:int(len(area)*fr)]; k.sort(); return np.concatenate([Fl[ini[i]:ini[i+1]] for i in k]+[FA[-1]])
F0, F1, F2 = todas, nivel(.52), nivel(.27); P = aG(vuelta(V)); N = aG(NN(NO)); Tn = aG(NN(TA)); Tn = NN(Tn-N*(Tn*N).sum(1, keepdims=True))
nombres = [n for n in nom]; cab = json.dumps({'nv': len(P), 'ni': [len(F0)*3, len(F1)*3, len(F2)*3], 'huesos': nombres}).encode(); cab += b' '*((4-len(cab) % 4) % 4)
with open(out, 'wb') as fo:
    fo.write(struct.pack('<I', len(cab))+cab)
    for a, t in ((P, 'f4'), (N, 'f4'), (np.concatenate([Tn, np.ones((len(P), 1))], 1), 'f4'), (UV, 'f4'), (np.clip(CO, 0, 1), 'f4'), (w4, 'f4'), (o, 'i4'), (F0[:, ::-1], 'i4'), (F1[:, ::-1], 'i4'), (F2[:, ::-1], 'i4')): fo.write(np.ascontiguousarray(a, '<'+t).tobytes())
print('PELO OK', quien, len(P), 'vértices', len(F0), len(F1), len(F2), 'triángulos')
