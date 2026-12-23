"""Damian, paso 7: melena larga, gris y sucia (mismo método que la de la madre; la escena se lleva a la medida de su cabeza y luego se devuelve): 128 guías se sueltan y caen (choques con cabeza y
vestido, separación), y ~645 tiras las siguen. Guarda las guías en <salida>_guias.npy para los huesos. python3 pelo.py <con vestido.blend> <salida.blend> <carpeta de texturas>"""
import bpy, bmesh, sys, math, os, numpy as np, cairocffi as cairo, cv2
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
src, out, tx = sys.argv[1:4]; rng = np.random.default_rng(33); H, W = 2048, 1024; NC = 8; w = W//NC
# ---------------------------------------------------------------- textura: pelos sueltos dibujados uno a uno (los del fondo, más oscuros)
#            pelos ancho  canas (raíz, punta)
TIPO = [(62, .47, .10, .12), (50, .47, .34, .30), (42, .47, .55, .42), (36, .47, .85, .75), (27, .46, .30, .35), (23, .46, .70, .65), (12, .42, .55, .55), (6, .38, .7, .6)]
def columna(k):
    n, a, g0, g1 = TIPO[k]; n = int(n*1.7); a *= w; su = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, H); c = cairo.Context(su); c.set_line_cap(cairo.LINE_CAP_BUTT); ng = 6 if k < 6 else 3; gx = rng.uniform(-.8, .8, (ng, 3))*a; T = np.linspace(0, 1, 40)
    for i in range(n):
        g = gx[rng.integers(ng)]; x0 = rng.uniform(-a, a); f = i/n; ini = abs(rng.normal())*.07*H; fin = H*(1-abs(rng.normal())*.13) if rng.random() < .8 else H*rng.uniform(.5, .85); am = rng.uniform(2, 9); fq = rng.uniform(1.5, 5); ph = rng.uniform(0, 6.28); pull = rng.uniform(.45, .95); sal = rng.normal()*a*.5*(rng.random() < .25)
        cana = rng.random(); gr = 1. if cana < g0 else 0.; gp = 1. if cana < g1 else 0.; luz = (.35+.75*f)*np.clip(rng.normal(1, .5), .25, 2.2); lw = rng.uniform(2.4, 5.4) if rng.random() < .78 else rng.uniform(1.8, 3.0)*(1.15 if k >= 6 else 1); br = rng.uniform(0, 6.28); X = []
        for t in T:
            q = min(1, t*2.2); q = q*q*(3-2*q); cen = np.interp(t, [0, .5, 1], g); X.append((w/2+np.clip(x0*(1-pull*q)+cen*pull*q+am*math.sin(ph+t*fq*6.28)*(.25+t)+sal*max(0, t-.6)*2, -a, a), ini+t*(fin-ini)))
        for (xa, ya), (xb, yb), t in zip(X, X[1:], T):
            m = gr*(1-t)**.8+gp*(1-(1-t)**.8); m = max(0, min(1, m)); L = luz*(.82+.22*math.sin(br+t*11)+.10*math.sin(br*3+t*31)); col = np.array([.115, .105, .100])*(1-m)*L+np.array([.40, .385, .37])*m*(.30+.70*L); c.set_source_rgba(*np.clip(col[::1], 0, 1), 1); c.set_line_width(max(.55, lw*(1-.65*max(0, t-.4)/.6)*min(1, .4+t*8))); c.move_to(xa, ya-.7); c.line_to(xb, yb+.7); c.stroke()
    return np.frombuffer(su.get_data(), np.uint8).reshape(H, su.get_stride()//4, 4)[:, :w].copy()
im = np.concatenate([columna(k) for k in range(NC)], 1); al = im[:, :, 3:4].astype(np.float32)/255; col = np.where(al > .02, im[:, :, :3]/np.maximum(al, .02), 0).clip(0, 255); m = (al[:, :, 0] > .3).astype(np.float32); bl = cv2.GaussianBlur(col*m[..., None], (0, 0), 5)/np.maximum(cv2.GaussianBlur(m, (0, 0), 5), 1e-3)[..., None]
col = np.where(al > .3, col, bl); os.makedirs(tx, exist_ok=True); cv2.imwrite(tx+'/pelo.png', np.concatenate([col, al*255], 2).astype(np.uint8)); print('cobertura', [round(float(al[:, i*w:(i+1)*w].mean()), 2) for i in range(NC)])
# ---------------------------------------------------------------- guías: se peinan y se sueltan (peso, choques, separación)
from scipy.spatial import cKDTree
from scipy.interpolate import CubicSpline
bpy.ops.wm.open_mainfile(filepath=src); hu = bpy.data.objects['Human']; KE = 1.15; CD, CM_ = np.array([0, -.061, 1.795]), np.array([0, -.075, 1.735]); ida = lambda P: (P-CD)/KE+CM_; vuelta = lambda P: (P-CM_)*KE+CD
def arbol(os_):
    P, F = [], []
    for o in os_: b = len(P); P += [tuple(ida(np.array(v.co))) for v in o.data.vertices]; F += [tuple(i+b for i in p.vertices) for p in o.data.polygons]
    return BVHTree.FromPolygons(P, F)
tb = arbol([hu]); tv = arbol([o for o in bpy.data.objects if 'hoja' in o.keys() and o.name.split('_')[0] in ('abrigo', 'esclavina', 'cuello', 'solapa', 'camisa', 'delantal')])
C = Vector((0, -.075, 1.735)); ls = np.radians([0, 35, 60, 78, 95, 120, 180]); lz = [1.797, 1.791, 1.774, 1.746, 1.712, 1.655, 1.630]
azi = lambda p: math.atan2(p.x, -(p.y+.075)); liz = lambda p: np.interp(abs(azi(p)), ls, lz); rad = lambda p: Vector((p.x, p.y+.07, max(0, p.z-1.735))).normalized()
def cabeza(d): h = tb.ray_cast(C+d*.4, -d); return h[0], h[1]
NN = lambda v: v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9); sm = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
def puntos(n, cond=lambda p: True):
    r = []
    while len(r) < n:
        c_ = None; bd = -1
        for _ in range(16):
            p, nn = cabeza(Vector(rng.normal(size=3)).normalized())
            if p is None or p.z < liz(p) or not cond(p): continue
            m_ = min([(p-x[0]).length for x in r] or [1])
            if m_ > bd: bd = m_; c_ = (p, nn)
        if c_: r.append(c_)
    return r
NG, NJ = 128, 19; CR = 3; raiz = puntos(NG-CR)+puntos(CR, lambda p: p.z < liz(p)+.018 and .15 < abs(azi(p)) < .8); R0 = np.array([p for p, n in raiz]); N0 = np.array([n for p, n in raiz]); cruza = np.arange(NG) >= NG-CR
az = np.arctan2(R0[:, 0], -(R0[:, 1]+.075)); lado = np.where(R0[:, 0] > .010+rng.normal(size=NG)*.012, 1., -1.); arriba = sm(1.70, 1.80, R0[:, 2]); fre = sm(-.085, -.125, R0[:, 1])*sm(1.74, 1.765, R0[:, 2]); fre[cruza] = 0
LG = rng.uniform(.24, .36, NG)*(1+.10*arriba); LG[cruza] = rng.uniform(.22, .32, CR); sg = LG/(NJ-1); capa = .009+.022*arriba*rng.uniform(.7, 1.2, NG)+.005*rng.random(NG); capa[cruza] = .004
# peinado de salida: la frente hacia los lados y atrás; el resto cae por su lado
az2 = np.where(np.abs(az) < .35, lado*.5, az); D0 = np.stack([np.sin(az2)*1.0, -np.cos(az2)*.55, np.full(NG, -.55)], 1); D0 = D0*(1-fre)[:, None]+np.stack([lado*1.0, np.full(NG, .55), np.full(NG, .10)], 1)*fre[:, None]; D0 = NN(D0-N0*(D0*N0).sum(1, keepdims=True)*.8+N0*(.04+.10*fre)[:, None])
ini = np.zeros((NG, NJ, 3)); ini[:, 0] = R0; dd = D0.copy()
for j_ in range(1, NJ): ini[:, j_] = ini[:, j_-1]+dd*sg[:, None]; dd = NN(dd*.80+np.stack([np.sin(az2)*.10, -np.cos(az2)*.10*(np.abs(az2) < 1.9), np.full(NG, -1.)], 1)*.20)
x = ini.copy(); v = np.zeros_like(x); g = np.array([0, 0, -9.8]); dt = 1/60; f_ = np.linspace(0, 1, NJ)
def choca(x):
    q = x[:, 1:].reshape(-1, 3); of = (capa[:, None]*np.minimum(1, np.arange(1, NJ)/3)).reshape(-1)
    for k in range(len(q)):
        p = Vector(q[k]); m = False
        h = tb.find_nearest(p, .09)
        if h[0] is not None:
            s = (p-h[0]).dot(h[1])
            if s < of[k]: p = p+h[1]*(of[k]-s); m = True
        h = tv.find_nearest(p, .05)
        if h[0] is not None:
            s = (p-h[0]).dot(h[1]); o_ = .004+of[k]*.35
            if -.045 < s < o_: p = p+h[1]*(o_-s); m = True
        if m: q[k] = p
    q = q.reshape(NG, NJ-1, 3); X, Y, Z = q[..., 0], q[..., 1], q[..., 2]      # la cara queda libre, salvo los mechones que la cruzan
    lim = np.interp(Z, [1.50, 1.56, 1.62, 1.70, 1.780, 1.800], [.036, .060, .072, .073, .066, 0]); m = (Y < -.10) & (Z > 1.50) & (Z < 1.800) & (np.abs(X) < lim) & ~cruza[:, None]; q[..., 0] = np.where(m, X+(np.sign(np.where(np.abs(X) < .01, lado[:, None], X))*lim-X)*.5, X); x[:, 1:] = q; return x
for it in range(260):
    fr_ = .965 if it < 200 else .90; y = x+v*dt*fr_+g*dt*dt*.5; y[:, :1] = R0[:, None]; y[:, 1] = R0+D0*sg[:, None]
    for _ in range(10):
        t = y[:, 1:]-y[:, :-1]; ob = y[:, 1:-1]+t[:, :-1]; k = (.11*(1-f_[2:])**6+.010)[None, :, None]; y[:, 2:] += (ob-y[:, 2:])*k      # rigidez cerca de la raíz
        e = y[:, 1:]-y[:, :-1]; l = np.linalg.norm(e, axis=2, keepdims=True); c_ = e*(1-sg[:, None, None]/np.maximum(l, 1e-6)); y[:, 1:] -= c_*.5; y[:, 1:-1] += c_[:, 1:]*.5; y[:, 0] = R0; y[:, 1] = R0+D0*sg[:, None]
    if it % 2 == 0:      # los mechones no ocupan el mismo sitio
        q = y[:, 2:].reshape(-1, 3); id_ = np.repeat(np.arange(NG), NJ-2); pr = cKDTree(q).query_pairs(.013, output_type='ndarray'); pr = pr[id_[pr[:, 0]] != id_[pr[:, 1]]]
        if len(pr): e = q[pr[:, 0]]-q[pr[:, 1]]; l = np.linalg.norm(e, axis=1, keepdims=True); e = e/np.maximum(l, 1e-6)*(.013-l)*.22; np.add.at(q, pr[:, 0], e); np.add.at(q, pr[:, 1], -e); y[:, 2:] = q.reshape(NG, NJ-2, 3)
    y = choca(y); v = (y-x)/dt; v = np.clip(v, -2.5, 2.5); x = y
print('soltado: queda a', float(np.abs(v[:, 3:]).mean()), 'm/s; punta más baja', x[..., 2].min())
# ondas del pelo mojado y sin peinar
G = x.copy(); T = NN(np.gradient(G, axis=1)); RA = NN(np.stack([G[..., 0], G[..., 1]+.07, np.maximum(0, G[..., 2]-1.735)], 2)); A = NN(np.cross(T, RA)); B = np.cross(T, A); s = f_[None]*LG[:, None]; ph = rng.uniform(0, 6.28, (NG, 3)); om = rng.uniform(22, 40, NG)[:, None]; am = rng.uniform(.007, .017, NG)[:, None]*sm(.12, .5, f_)[None]
G = G+A*((np.sin(ph[:, :1]+s*om)+.45*np.sin(ph[:, 2:]+s*om*2.3))*am)[..., None]+B*(np.cos(ph[:, 1:2]+s*om*.83)*am*.8)[..., None]
np.save(out.replace('.blend', '_guias.npy'), np.concatenate([vuelta(G), np.repeat(cruza[:, None, None], NJ, 1)*1.], 2))
# ---------------------------------------------------------------- tiras: cada una nace en su sitio y sigue a las guías vecinas
bm = bmesh.new(); uvl = bm.loops.layers.uv.new('UVMap'); cl = bm.loops.layers.float_color.new('Color'); gl = bm.verts.layers.int.new('guia'); CNT = 0
esp_ = [CubicSpline(f_, G[i]) for i in range(NG)]
def tira(P, ancho, colu, osc, gir, gui):
    global CNT; CNT += 1; N = len(P); P = np.asarray(P); T = NN(np.gradient(P, axis=0)); R_ = NN(np.stack([P[:, 0], P[:, 1]+.07, np.maximum(0, P[:, 2]-1.735)], 1)); S_ = NN(np.cross(T, R_)); B_ = np.cross(T, S_); u = np.linspace(0, 1, N)**1.3; a = gir[0]+(gir[1]-gir[0])*u; W_ = S_*np.cos(a)[:, None]+B_*np.sin(a)[:, None]; w_ = ancho*(.75+.25*np.minimum(1, u*5))*(1-.45*sm(.5, 1, u)); row = []
    for i in range(N):
        q = [bm.verts.new(P[i]-W_[i]*w_[i]/2), bm.verts.new(P[i]+W_[i]*w_[i]/2)]
        for z_ in q: z_[gl] = gui
        row.append(q)
    esp = rng.random() < .5
    for i in range(N-1):
        fa = bm.faces.new((row[i][0], row[i+1][0], row[i+1][1], row[i][1])); fa.smooth = True
        for l, (b_, j_) in zip(fa.loops, ((0, i), (0, i+1), (1, i+1), (1, i))): l[uvl].uv = ((colu+.01+.98*(1-b_ if esp else b_))/NC, 1-(j_/(N-1))**1.3*.998); l[cl] = (osc, osc, osc, 1)
NS_ = 20; u = np.linspace(0, 1, NS_)**1.15
def sigue(p, n, junta, radio, cola, vec=3, cual=None):
    d = np.linalg.norm(R0-np.array(p), axis=1)+cruza*9; ii = np.argsort(d)[:vec] if cual is None else np.array([cual]); ii = ii[lado[ii] == lado[ii[0]]]; w_ = 1/np.maximum(d[ii], .004)**1.5; w_ /= w_.sum(); uu = u*cola; D = sum(k*(esp_[i](uu)-R0[i]) for k, i in zip(w_, ii)); m = ii[0]; own = np.array(p)-np.array(n)*.003+D; cl_ = esp_[m](uu); T = NN(np.gradient(cl_, axis=0)); a = NN(np.cross(T, NN(cl_-np.array([0, -.07, 1.70])))); b = np.cross(T, a); th = rng.uniform(0, 6.28); r = radio*(.35+.65*rng.random())*(1-.35*u)*(1+.9*sm(.75, 1, u)); cl_ = cl_+a*(np.cos(th+u*2.6)*r)[:, None]+b*(np.sin(th+u*2.6)*r)[:, None]; k = (junta*sm(.10, .62, u))[:, None]; fz = rng.uniform(0, 6.28); return own*(1-k)+cl_*k+a*(np.sin(fz+u*15)*.0022*sm(.1, .4, u))[:, None], int(m)
def limpia(P):
    for i in range(1, len(P)):
        p = Vector(P[i]); h = tb.find_nearest(p, .05)
        if h[0] is not None:
            s_ = (p-h[0]).dot(h[1])
            if s_ < .003: p = p+h[1]*(.003-s_)
        h = tv.find_nearest(p, .04)
        if h[0] is not None:
            s_ = (p-h[0]).dot(h[1])
            if -.04 < s_ < .004: p = p+h[1]*(.004-s_)
        P[i] = p
    return P
def grupo(n, cond, cols, ancho, junta, radio, gir, cola=(.82, 1.), osc=(.6, 1.25)):
    for p, nn in puntos(n, cond): P, m = sigue(p, nn, rng.uniform(*junta), radio, rng.uniform(*cola)); c_ = cols(p) if callable(cols) else cols; tira(limpia(P), ancho*rng.uniform(.7, 1.35), int(rng.choice(c_)), rng.uniform(*osc), (rng.normal()*gir*.3, rng.normal()*gir), m)
al_ = lambda p: float(sm(-.075, -.12, p.y)*sm(1.735, 1.765, p.z))
grupo(130, lambda p: True, [0, 0, 1], .024, (.25, .6), .010, .25, (.70, .95), (.40, .7))                                              # fondo tupido
grupo(330, lambda p: True, lambda p: [0, 1, 1, 2, 3, 5] if al_(p) > .5 else [0, 0, 1, 1, 4, 2], .0105, (.45, .9), .011, .9)         # mechones
grupo(60, lambda p: p.z < liz(p)+.012 and abs(azi(p)) < 1.4, [1, 2, 5, 5], .009, (.35, .85), .008, .6, (.8, 1.))                     # nacimiento de la frente
grupo(95, lambda p: p.z > 1.70, [6, 7, 6, 5], .013, (.0, .35), .026, 1.2, (.85, 1.), (.8, 1.3))                                      # sueltos
grupo(95, lambda p: abs(p.x-.01) < .034 and p.z > 1.792, [0, 0, 1, 2], .019, (.0, .45), .006, .15, (.8, 1.), (.7, 1.1))                # la raya
for i in np.where(cruza)[0]:
    for _ in range(3): P, m = sigue(Vector(R0[i]), Vector(N0[i]), 1., .004, rng.uniform(.8, 1), 1, i); tira(limpia(P), rng.uniform(.006, .010), int(rng.choice([4, 6, 6])), 1., (0, rng.normal()*.5), int(i))
me = bpy.data.meshes.new('pelo'); bm.normal_update(); bm.to_mesh(me); print('tiras', CNT); bm.free(); ob = bpy.data.objects.new('pelo', me); bpy.context.scene.collection.objects.link(ob); print('tiras', CNT, 'triángulos', sum(len(p.vertices)-2 for p in me.polygons))
# sombra de unos mechones sobre otros y normales de melena
co = np.array([v.co for v in me.vertices]); t = BVHTree.FromPolygons([tuple(x) for x in co], [tuple(p.vertices) for p in me.polygons]); som = np.ones(len(co))
for i, p in enumerate(co):
    p = Vector(p); s = 0
    for d in (rad(p), (rad(p)+Vector((0, 0, .8))).normalized()):
        q = p+d*.003
        for _ in range(6):
            h = t.ray_cast(q, d, .12)
            if h[0] is None: break
            s += 1; q = h[0]+d*.002
    som[i] = .45+.55/(1+.20*s)
ca = me.color_attributes['Color']; vi = np.zeros(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', vi); k = np.zeros(len(vi)*4, np.float32); ca.data.foreach_get('color', k); k = k.reshape(-1, 4); k[:, :3] *= som[vi][:, None]; ca.data.foreach_set('color', np.clip(k, 0, 1).ravel())
gi_ = np.array([p.normal.dot(rad(p.center)) < 0 for p in me.polygons]); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.reverse_faces(bm, faces=[f for f, g in zip(bm.faces, gi_) if g]); bm.to_mesh(me); bm.free()      # la cara buena, siempre hacia fuera
nn = np.array([v.normal for v in me.vertices]); ra = np.array([rad(Vector(x)) for x in co]); nn *= np.sign((nn*ra).sum(1, keepdims=True)+1e-9); nn = ra*.55+nn*.6; nn /= np.linalg.norm(nn, axis=1, keepdims=True); me.normals_split_custom_set_from_vertices(nn.tolist())
me.vertices.foreach_set('co', vuelta(co).astype(np.float32).ravel()); me.normals_split_custom_set_from_vertices(nn.tolist()); me.update(); gv = ob.vertex_groups.new(name='mixamorig:Head'); gv.add(range(len(me.vertices)), 1., 'REPLACE'); md_ = ob.modifiers.new('esq', 'ARMATURE'); md_.object = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); m = bpy.data.materials.new('damian_pelo'); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(tx+'/pelo.png'); a = nt.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Color'; x = nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1
nt.links.new(t.outputs[0], x.inputs[6]); nt.links.new(a.outputs[0], x.inputs[7]); nt.links.new(x.outputs[2], b.inputs['Base Color']); nt.links.new(t.outputs[1], b.inputs['Alpha']); b.inputs['Roughness'].default_value = .62; b.inputs['Specular IOR Level'].default_value = .2; me.materials.append(m)
bpy.ops.file.pack_all(); bpy.ops.wm.save_as_mainfile(filepath=out); print('PELO OK')
