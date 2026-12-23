"""Damian, paso 3: la ropa por capas, cada una su malla limpia (rejillas) y separada del cuerpo.
El volumen de cada capa se mide con rayos sobre la figura guía (datos/forma.glb) y sobre el cuerpo ya puesto como en la imagen; lo que
la guía tiene fundido (brazo contra costado) se rellena. Las mangas se miden con los brazos caídos y se guardan en postura de «A».
   python3 ropa.py <postura.blend> <salida.blend>"""
import bpy, bmesh, sys, os, math, numpy as np, cv2
D_ = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, D_); from comun import *
from mathutils.bvhtree import BVHTree
src, out = sys.argv[1:3]; bpy.ops.wm.open_mainfile(filepath=src); sc = bpy.context.scene; hu = bpy.data.objects['Human']; rig = rig_()
paso = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((np.asarray(x, float)-a)/(b-a), 0, 1)); rng = np.random.default_rng(4)
# --- la guía, a la escala del cuerpo
antes = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=D_+'/datos/forma.glb'); gs = [o for o in bpy.data.objects if o not in antes and o.type == 'MESH']; V, F = [], []
for o in gs: M = np.array(o.matrix_world); q = np.array([v.co for v in o.data.vertices]); F += [tuple(i+sum(len(x) for x in V) for i in p.vertices) for p in o.data.polygons]; V.append(q@M[:3, :3].T+M[:3, 3])
V = np.concatenate(V); a, b = V.min(0), V.max(0); s = 1.93/(b-a)[2]; V = (V-np.array([(a[0]+b[0])/2, (a[1]+b[1])/2, a[2]]))*s+np.array([0, -.42, 0]); print('guia', V.min(0), V.max(0))
for o in [o for o in bpy.data.objects if o not in antes]: bpy.data.objects.remove(o)
TG = BVHTree.FromPolygons([tuple(v) for v in V], F)
# --- el cuerpo, como en la imagen, sin brazos
rest = np.array([v.co for v in hu.data.vertices]); pose_imagen(rig); posed = puestos(hu); Mp = {b.name.replace('mixamorig:', ''): np.array(b.matrix) for b in rig.pose.bones}; descansa(rig); Mr = {b.name.replace('mixamorig:', ''): np.array(b.matrix_local) for b in rig.data.bones}
gn = [g.name.replace('mixamorig:', '') for g in hu.vertex_groups]; wb = np.array([sum(g.weight for g in v.groups if any(k in gn[g.group] for k in ('Arm', 'Hand'))) for v in hu.data.vertices]); wl = np.array([sum(g.weight for g in v.groups if 'Leg' in gn[g.group] or 'Foot' in gn[g.group]) for v in hu.data.vertices])
FB = [tuple(p.vertices) for p in hu.data.polygons]; TC = BVHTree.FromPolygons([tuple(v) for v in rest], [f for f in FB if max(wb[list(f)]) < .5 and max(abs(rest[i][0]) for i in f) < .30 and min(rest[i][2] for i in f) > .3]); TB = BVHTree.FromPolygons([tuple(v) for v in posed], FB)
def rayo(t, o, d, L): h = t.ray_cast(Vector(o)+Vector(d)*L, -Vector(d), L); return None if h[0] is None else L-h[3]
def rellena(R, ok, periodico=False):
    """rellena los huecos de un mapa resolviendo Laplace (liso) por las filas y columnas de alrededor"""
    R = R.copy(); R[~ok] = np.nan
    for r in range(R.shape[0]):
        g = ~np.isnan(R[r]); n = R.shape[1]
        if g.sum() > 2: x = np.arange(n); R[r] = np.interp(x, np.r_[x[g]-n, x[g], x[g]+n], np.tile(R[r][g], 3)) if periodico else np.interp(x, x[g], R[r][g])
    c = np.isnan(R[:, 0])
    if c.any(): g = np.flatnonzero(~c); R[c] = R[[g[np.argmin(abs(g-i))] for i in np.flatnonzero(c)]]
    for _ in range(300):
        q = np.pad(R, ((1, 1), (0, 0)), 'edge'); q = np.pad(q, ((0, 0), (1, 1)), 'wrap' if periodico else 'edge'); m = (q[:-2, 1:-1]+q[2:, 1:-1]+q[1:-1, :-2]+q[1:-1, 2:])/4; R[~ok] = m[~ok]
    return R
def suave(R, s, periodico=False):
    k = int(s*4)+1; q = np.pad(R, ((k, k), (0, 0)), 'edge'); q = np.pad(q, ((0, 0), (k, k)), 'wrap' if periodico else 'edge'); return cv2.GaussianBlur(q.astype(np.float32), (0, 0), s)[k:-k, k:-k]
def malla(nombre, G, cerrada=False, uv=(0, 0, 1, 1)):
    """rejilla [filas][columnas] de puntos → malla con su reparto de textura"""
    G = np.asarray(G, float); nr, nc = G.shape[:2]; bm = bmesh.new(); vs = [[bm.verts.new(p) for p in f] for f in G]; ul = bm.loops.layers.uv.new('UVMap'); m = nc if cerrada else nc-1
    for r in range(nr-1):
        for i in range(m):
            j = (i+1) % nc; f = bm.faces.new((vs[r][i], vs[r+1][i], vs[r+1][j], vs[r][j])); f.smooth = True
            for l, (c, q) in zip(f.loops, ((i, r), (i, r+1), (i+1, r+1), (i+1, r))): l[ul].uv = (uv[0]+(uv[2]-uv[0])*c/m, uv[3]-(uv[3]-uv[1])*q/(nr-1))
    bm.normal_update(); ej = [np.mean([v.co for v in f], axis=0) if cerrada else np.array([0, -.045, f[0].co.z]) for f in vs]; k = sum(f.normal.dot(Vector((np.array(f.calc_center_median())-ej[min(nr-1, i//m)])*(1 if cerrada else np.array([1, 1, .0])))) for i, f in enumerate(bm.faces))
    if k < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.normal_update(); me = bpy.data.meshes.new(nombre); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(nombre, me); sc.collection.objects.link(o); print(nombre, len(me.vertices)); return o
def dobladillo(G, lados, g=.007, h=.03):
    """grosor: una vuelta de tela hacia dentro en los bordes pedidos (abajo, izq, der)"""
    G = np.asarray(G, float); c = np.array([0, -.03, 0])
    def den(P): d = (P-c)*np.array([1, 1, 0]); return P-d/np.linalg.norm(d, axis=-1, keepdims=True)*g
    if 'abajo' in lados: e = den(G[-1]); G = np.concatenate([G, e[None], (den(G[-3])+0)[None]], 0)
    if 'izq' in lados: G = np.concatenate([den(G[:, 3])[:, None], den(G[:, 0])[:, None], G], 1)
    if 'der' in lados: G = np.concatenate([G, den(G[:, -1])[:, None], den(G[:, -4])[:, None]], 1)
    return G
# ========== ABRIGO: cuerpo y faldón
YC = -.045; NC, NZ1, NZ2 = 132, 62, 20; ZH, ZA = .478, 1.30
def borde(z, l): return float(np.interp(z, (.5, 1.0, 1.30, 1.50, 1.62), ((.172, .150, .132, .095, .062) if l < 0 else (.158, .130, .126, .098, .062))))
A = np.linspace(-math.pi, math.pi, 193)[:-1]; zs = np.linspace(ZA, ZH, NZ1); R = np.zeros((NZ1, 192)); ok = np.zeros_like(R, bool); RB = np.zeros_like(R)
for r, z in enumerate(zs):
    for i, a in enumerate(A):
        d = (math.sin(a), -math.cos(a), 0); q = None; h = TG.ray_cast(Vector((0, YC, max(z, .535)))+Vector(d)*.75, -Vector(d), .75)
        while h[0] is not None:                                           # el primer choque que no sea manga ni palo del hacha
            p = h[0]
            if not (abs(p.x) > .285 or (abs(p.x) > .20 and p.y < -.28)): q = math.hypot(p.x, p.y-YC); break
            h = TG.ray_cast(p-Vector(d)*.002, -Vector(d), .7)
        hue = abs(abs(a)-math.pi/2) < (.62 if z > .90 else .0) and z > .90                                 # costado, tapado por la manga
        R[r, i] = q or 0; ok[r, i] = q is not None and not hue and q > .1; k = rayo(TC, (0, YC, z), d, .5); RB[r, i] = (k or 0)+.022
R = rellena(R, ok, True); print('abrigo huecos', 1-ok.mean())
# la espalda alta de la guía lleva pegotes de pelo: ahí manda una versión lisa
Rl = suave(R, 5, True); k = paso(1.12, 1.22, zs)[:, None]*paso(1.9, 2.2, abs(A))[None]; R = R*(1-k)+Rl*k; R = suave(R, .8, True); Rl = suave(R, 3.2, True); k = paso(1.15, .8, abs(A))[None]; R = R*(1-k)+Rl*k
col = []
SUP = []
def fila(z, Rf, n=NC, arriba=None):
    """una vuelta del abrigo desde el borde izquierdo de la imagen, por detrás, hasta el derecho"""
    f = lambda a: float(np.interp((a+math.pi) % math.tau-math.pi, np.r_[A, math.pi], np.r_[Rf, Rf[0]])); an = []
    for l in (-1, 1):
        a = l*.3
        for _ in range(30): a = l*math.asin(min(.95, borde(z, l)/f(a)))
        an.append(a)
    t = np.linspace(0, 1, n); aa = an[0]-(an[0]-(an[1]-math.tau))*t; return [(f(a)*math.sin(a), YC-f(a)*math.cos(a), z) for a in aa]
G1 = [fila(z, np.maximum(R[r], RB[r])) for r, z in enumerate(zs)]
# de ahí para arriba: rayos en abanico desde el pecho sobre el cuerpo, con la hombrera del abrigo
C0 = np.array([0, YC, ZA]); el = np.linspace(0, 1, NZ2)[1:]; R2 = np.zeros((NZ2-1, 192)); ok2 = np.zeros_like(R2, bool); cuello = lambda a: math.atan2(1.615-ZA, .075) if True else 0
for r, t in enumerate(el):
    for i, a in enumerate(A):
        e = t*math.radians(74); d = Vector((math.sin(a)*math.cos(e), -math.cos(a)*math.cos(e), math.sin(e))); q = rayo(TC, C0, d, .7); 
        if q is not None: R2[r, i] = q+.030-.012*t; ok2[r, i] = q > .12
R2 = rellena(np.vstack([np.maximum(R[0], RB[0])[None], R2]), np.vstack([np.ones((1, 192), bool), ok2]), True); R2 = suave(np.vstack([R2[1:2], R2[1:]]), 1.6, True); R2 = R2+(np.maximum(R[0], RB[0])-R2[0])[None]*(1-paso(0, .62, np.r_[0, el]))[:, None]; G2 = []
for r, t in enumerate(el):
    e = t*math.radians(74); f = lambda a: float(np.interp((a+math.pi) % math.tau-math.pi, np.r_[A, math.pi], np.r_[R2[r+1], R2[r+1][0]])); an = []
    for l in (-1, 1):
        a = l*.3
        for _ in range(40): z = ZA+f(a)*math.sin(e); a = a*.5+.5*l*math.asin(min(.95, borde(z, l)/(f(a)*math.cos(e))))
        an.append(a)
    G2.append([(f(a)*math.sin(a)*math.cos(e), YC-f(a)*math.cos(a)*math.cos(e), ZA+f(a)*math.sin(e)) for a in an[0]-(an[0]-(an[1]-math.tau))*np.linspace(0, 1, NC)])
GA = np.array(G2[::-1]+G1); GA[:, :, 0] += 0; np.save(out.replace('.blend', '_abrigo.npy'), GA)
bajo = np.array([.010*math.sin(i*.31)+.007*math.sin(i*.83+1)+.004*rng.normal() for i in range(NC)]); GA[-1, :, 2] += bajo; malla('abrigo', dobladillo(GA, ('izq', 'der')))
# ========== MANGAS
def eje_guia(z, sg): o_ = np.interp(z, (.91, .95, 1.0, 1.05, 1.1, 1.15, 1.2, 1.25, 1.3, 1.35, 1.4, 1.45), (.385, .396, .400, .396, .393, .386, .379, .366, .353, .339, .325, .311)); y_ = np.interp(z, (.91, 1.0, 1.05, 1.1, 1.15, 1.2, 1.3, 1.45), (.335, .357, .375, .393, .402, .412, .415, .397)); return np.array([sg*(o_-.066), y_-.42, z])
NP, NT = 32, 58
def arrugas(ts, L1, L2, NP):
    """pliegues sueltos: cada uno cruza media manga en diagonal; más en el codo y sobre el puño"""
    R = np.zeros((len(ts), NP)); f = np.arange(NP)*math.tau/NP
    for k in range(26):
        c = rng.choice([L1, L1+L2*.72, L1*.45, L1+L2*.4], p=[.36, .34, .14, .16])+rng.normal()*.035; f0 = rng.uniform(0, math.tau); an = rng.uniform(.7, 1.3); q = c+rng.uniform(-.03, .03)*np.sin(f-f0)+rng.uniform(-.012, .012)*np.sin(2*(f-f0)); g = np.exp(-((ts[:, None]-q[None])/rng.uniform(.006, .010))**2)*np.exp(-(((f-f0+math.pi) % math.tau-math.pi)/an)**2)[None]; R += g*rng.uniform(.004, .0085)
    return R
for sg, s in ((1, 'Left'), (-1, 'Right')):
    hp, ep, wp = (Mp[s+k][:3, 3] for k in ('Arm', 'ForeArm', 'Hand')); hr, er, wr = (Mr[s+k][:3, 3] for k in ('Arm', 'ForeArm', 'Hand')); L1, L2 = np.linalg.norm(ep-hp), np.linalg.norm(wp-ep); ts = np.linspace(-.02, L1+L2*1.06, NT); R = np.zeros((NT, NP)); ok = np.zeros_like(R, bool); pr = []
    Dp = {k: Mp[s+k][:3, :3] for k in ('Arm', 'ForeArm')}; Dr = {k: Mr[s+k][:3, :3] for k in ('Arm', 'ForeArm')}; nrm = lambda M: M/np.linalg.norm(M, axis=0)
    for r, t in enumerate(ts):
        c = hp+(ep-hp)*t/L1 if t < L1 else ep+(wp-ep)*(t-L1)/L2; k = float(paso(L1-.05, L1+.05, t)); g = eje_guia(c[2], sg); cr = hr+(er-hr)*t/L1 if t < L1 else er+(wr-er)*(t-L1)/L2; fila_ = []
        for i in range(NP):
            f = math.tau*i/NP; v = np.array([math.cos(f), 0, math.sin(f)]); dp = nrm(Dp['Arm'])@v*(1-k)+nrm(Dp['ForeArm'])@v*k; dp /= np.linalg.norm(dp); dr = nrm(Dr['Arm'])@v*(1-k)+nrm(Dr['ForeArm'])@v*k; dr /= np.linalg.norm(dr); q = rayo(TG, g, dp, .16) if c[2] < 1.40 else None; qb = rayo(TB, c, dp, .10) or .04
            if q is not None and .045 < q < .098 and dp[0]*sg > -.25: R[r, i] = q; ok[r, i] = True
            fila_.append((cr, dr, qb))
        pr.append(fila_)
    R = rellena(R, ok, True); R = suave(R, .7, True); lib = np.array([[x[2] for x in f] for f in pr]); hol = np.interp(ts, (0, .06, .15, L1, L1+L2), (.012, .018, .022, .020, .018)); arr = suave(rng.normal(size=R.shape), 1.3, True); fr = np.exp(-((ts-L1)/.07)**2)+.7*np.exp(-((ts-L1-L2*.75)/.06)**2)+.25
    R = np.maximum(R, suave(np.minimum(lib, .075), 1.2, True)+hol[:, None]*.6)
    # anchos medidos en la imagen (brazo .078, codo .068, antebrazo .060, puño .054): se conserva la forma y se corrige el tamaño
    ob = np.interp(ts, (0, .10, L1*.7, L1, L1+L2*.5, L1+L2*.92, L1+L2*1.06), (.088, .086, .078, .069, .062, .053, .054)); R = np.maximum(suave(R*(ob/R.mean(1))[:, None], .8, True), suave(np.minimum(lib, .075), 1.2, True)+.006); R += .8*arrugas(ts, L1, L2, NP)+arr*.004
    R[-7:] = R[-8:-7].mean()*.3+R[-7:]*.7; R[-6:] += .004; R[:9] *= np.linspace(.74, 1, 9)[:, None]                        # puño y sisa (la tapa la esclavina)
    G = np.array([[pr[r][i][0]+pr[r][i][1]*R[r, i] for i in range(NP)] for r in range(NT)]); ej = np.array([pr[r][0][0] for r in range(NT)]); G = np.concatenate([G, (ej[-1]+(G[-1]-ej[-1])*.90)[None], (ej[-4]+(G[-4]-ej[-4])*.86)[None]], 0); malla('manga_'+s, G[:, ::(1 if sg > 0 else -1)], True)
# ========== DELANTAL (por dentro del abrigo) y camisa
NA, NZ = 60, 60; zs = np.linspace(1.425, .598, NZ); an = np.interp(zs, (.6, 1.0, 1.15, 1.32, 1.43), (88, 96, 94, 66, 46)); G = np.zeros((NZ, NA)); ok = np.zeros_like(G, bool); GB = np.zeros_like(G); aa = np.radians(an[:, None]*np.linspace(-1, 1, NA)[None])
for r, z in enumerate(zs):
    for i, a in enumerate(aa[r]):
        d = (math.sin(a), -math.cos(a), 0); q = rayo(TG, (0, YC, z), d, .42); x = (q or 0)*math.sin(a); G[r, i] = q or 0; ok[r, i] = q is not None and -borde(z, -1)+.02 < x < borde(z, 1)-.02 and z < 1.10; GB[r, i] = (rayo(TC, (0, YC, z), d, .5) or .1)+.017
for r in range(1, NZ): GB[r] = np.maximum(GB[r], GB[r-1]*.998) if zs[r] < 1.05 else GB[r]
GB = suave(GB, 1.5); m = ok & (G > .1); dif = np.where(m, G-GB, 0); dif = rellena(dif, m); G = GB+np.clip(dif, -.004, .05)*paso(1.14, 1.04, zs)[:, None]*paso(math.radians(75), math.radians(50), abs(aa)); G = suave(G, .7)
GD = np.stack([G*np.sin(aa), YC-G*np.cos(aa), np.repeat(zs[:, None], NA, 1)], -1); GD[-1, :, 2] += rng.normal(size=NA)*.004; malla('delantal', dobladillo(GD, ('izq', 'der'), .004))
NA = 56; G = []; aa = np.linspace(-1.5, 1.5, NA)
for z in np.linspace(1.12, 1.30, 7)[:-1]: G.append([np.array([0, YC, z])+np.array(d)*((rayo(TC, (0, YC, z), d, .5) or .1)+.009) for a in aa for d in ((math.sin(a), -math.cos(a), 0),)])
for t in np.linspace(0, 1, 22):
    e = t*math.radians(79); f = []
    for a in aa: d = (math.sin(a)*math.cos(e), -math.cos(a)*math.cos(e), math.sin(e)); p = C0+np.array(d)*((rayo(TC, C0, d, .7) or .15)+.010); p[2] = min(p[2], 1.575); f.append(p)
    G.append(f)
G = np.array(G)[::-1]; q = np.stack([suave(G[:, :, k], .9) for k in range(3)], -1); malla('camisa', q)
# ========== PANTALÓN: dos perneras que se pierden bajo el abrigo; abajo, embolsadas sobre la bota
NP, NT = 32, 40
for sg, s in ((1, 'Left'), (-1, 'Right')):
    a_, b_, c_ = (Mr[s+k][:3, 3] for k in ('UpLeg', 'Leg', 'Foot')); G = []; zz = np.linspace(1.0, .372, NT); R = np.zeros((NT, NP)); ce = []
    for r, z in enumerate(zz):
        c = a_+(b_-a_)*(a_[2]-z)/(a_[2]-b_[2]) if z > b_[2] else b_+(c_-b_)*(b_[2]-z)/(b_[2]-c_[2]); gx = c.copy()
        ce.append(gx)
        for i in range(NP):
            f = math.tau*i/NP; d = (math.cos(f), math.sin(f), 0); qb = rayo(TB, gx, d, .2) or .07; qg = rayo(TG, gx, d, .2) if .44 < z < .60 else None; R[r, i] = max(min(qb, .11)+.016, min(qg or 0, .115))
    R = suave(R, 1., True); ob = np.interp(zz, (.372, .42, .50, .60, .72, .85), (.070, .076, .078, .082, .100, .112)); R = R*np.minimum(1, ob/R.mean(1))[:, None]; f = np.arange(NP)*math.tau/NP; on = np.sin((zz[:, None]+.012*np.sin(f+sg)[None]+.006*np.sin(3*f)[None])*math.tau/.062); R += .006*on*(paso(.64, .54, zz)*paso(.372, .40, zz))[:, None]+(.005*paso(.60, .50, zz)*paso(.372, .395, zz))[:, None]; R[-2:] *= .92; R[-1] *= .9
    malla('pernera_'+s, [[ce[r]+np.array([math.cos(q), math.sin(q), 0])*R[r, i] for i, q in enumerate(f)] for r in range(NT)], True)
# ========== ESCLAVINA (capa corta de hombros, deshilachada), SOLAPAS, CUELLO y TAPAS DE BOLSILLO: encima del abrigo
def arbol(*n):
    P, F = [], []
    for k in n: o = bpy.data.objects[k]; b = len(P); P += [tuple(v.co) for v in o.data.vertices]; F += [tuple(i+b for i in p.vertices) for p in o.data.polygons]
    return BVHTree.FromPolygons(P, F)
TA = arbol('abrigo', 'manga_Left', 'manga_Right'); NA, NV = 88, 22; G = np.zeros((NV, NA, 3)); a0, a1 = math.radians(33), math.radians(327); C1 = np.array([0, -.035, 1.33])
for i in range(NA):
    a = a0+(a1-a0)*i/(NA-1); fr = max(0, math.cos(a)); at = max(0, -math.cos(a)); lado = abs(math.sin(a)); eb = math.radians(8+16*fr-2*at+3*math.sin(a*7)+2*math.sin(a*17+1)-6*lado**4)
    for r in range(NV):
        e = math.radians(70)+(eb-math.radians(70))*(r/(NV-1))**.9; d = np.array([math.sin(a)*math.cos(e), -math.cos(a)*math.cos(e), math.sin(e)]); q = rayo(TA, C1, d, .8) or .2; G[r, i] = C1+d*min(q, .345)+d*(.007+.012*(r/(NV-1))**2)
G = np.stack([suave(G[:, :, k], 1.1) for k in range(3)], -1); malla('esclavina', G)
TE = arbol('abrigo', 'esclavina')
def pega(x, z, sep):
    h = TE.ray_cast(Vector((x, -.9, z)), Vector((0, 1, 0)), 1.2); return np.array([x, (h[0].y if h[0] is not None and h[0].y < .02 else np.nan), z])-np.array([0, sep, 0])
def tapa(G):
    y = G[:, :, 1]; m = ~np.isnan(y); G[:, :, 1] = suave(rellena(np.where(m, y, 0), m), .8); return G
for l, n in ((-1, 'der'), (1, 'izq')):
    zz = np.linspace(1.575, 1.285, 26); an = np.interp(zz, (1.285, 1.33, 1.42, 1.505, 1.525, 1.545, 1.575), (.002, .022, .064, .104, .100, .062, .045)); G = np.array([[pega(borde(z, l)*l-l*.004+l*an[r]*u, z-.012*u*(z > 1.5), .009+.011*math.sin(math.pi*min(1, u*1.15))**.7*(1-.4*u)) for u in np.linspace(0, 1, 9)] for r, z in enumerate(zz)]); malla('solapa_'+n, tapa(G)[:, ::(1 if l > 0 else -1)])
    x0, x1 = (.196, .262) if l > 0 else (.205, .262); G = np.array([[pega(l*x, z, .010+.006*(1.10-z)/.07) for x in np.linspace(x0, x1, 7)] for z in np.linspace(1.103, 1.030, 6)]); malla('tapa_'+n, tapa(G)[:, ::(1 if l > 0 else -1)])
NA = 60; G = []; ce = np.array([0, -.012]); th = np.linspace(math.radians(24), math.radians(336), NA); per = [(1.572, .010, 0), (1.605, .012, 0), (1.632, .016, 0), (1.644, .022, 0), (1.640, .032, 0), (1.615, .050, 1), (1.590, .070, 1), (1.572, .088, 1)]
for k, (z, d, cae) in enumerate(per):
    f = []
    for a in th: u = np.array([math.sin(a), -math.cos(a)]); fr = max(0, math.cos(a)); zc = z-.020*fr-.006*(1-abs(math.sin(a)))*cae; q = min(rayo(TB, (*ce, min(zc, 1.60)), (*u, 0), .2) or .08, .098); f.append((ce[0]+u[0]*(q+d*(1+.25*fr*cae)), ce[1]+u[1]*(q+d*(1-.2*fr)), zc))
    G.append(f)
G = np.array(G); G = np.stack([np.stack([np.convolve(np.pad(G[r, :, k], 4, 'edge'), np.ones(9)/9, 'valid') for r in range(len(G))]) for k in range(3)], -1); malla('cuello', G)
# ========== BOTAS: piezas rígidas de la guía (por debajo del pantalón), rehechas en malla limpia
for sg, s in ((1, 'Left'), (-1, 'Right')):
    bm = bmesh.new(); vs = [bm.verts.new(v) for v in V]; [bm.faces.new([vs[i] for i in f]) for f in F if all(V[i][0]*sg > .02 and V[i][2] < .41 for i in f)]; bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces], plane_co=(0, 0, .392), plane_no=(0, 0, 1), clear_outer=True)
    me = bpy.data.meshes.new('bota_'+s); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new('bota_'+s, me); sc.collection.objects.link(o); print(o.name, len(me.vertices))
    for p in me.polygons: p.use_smooth = True
    # la caña, al ancho de la imagen (13 cm; la guía la da de 17,5): encoge alrededor de la pierna, y el pie se queda
    P = np.array([v.co for v in me.vertices]); c0, c1 = P[P[:, 2] > .33].mean(0), P[(P[:, 2] > .17) & (P[:, 2] < .22)].mean(0); tz = np.clip((P[:, 2]-c1[2])/(c0[2]-c1[2]), -.5, 1.3)[:, None]; ej = c1+(c0-c1)*tz; k = paso(.05, .20, P[:, 2]); P[:, 0] = ej[:, 0]+(P[:, 0]-ej[:, 0])*(1-.23*k); P[:, 1] = ej[:, 1]+(P[:, 1]-ej[:, 1])*(1-.17*k); me.vertices.foreach_set('co', P.astype(np.float32).ravel()); me.update()
bpy.ops.wm.save_as_mainfile(filepath=out); print('ROPA OK')
