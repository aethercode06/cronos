"""Damian, paso 8: esqueleto (Mixamo + antebrazos repartidos + pelo + 12 tiras de abrigo + 4 de delantal + el hueso «arma» en cada mano),
pesos del faldón y del pelo, y todo junto en pocas mallas. python3 montar.py <con pelo.blend> <salida.blend>"""
import bpy, bmesh, sys, os, math, numpy as np
from mathutils import Vector
src, out = sys.argv[1:3]; bpy.ops.wm.open_mainfile(filepath=src); M = 'mixamorig:'; O = bpy.data.objects; rig = next(o for o in O if o.type == 'ARMATURE'); sc = bpy.context.scene; YC = -.045
S = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((np.asarray(x, float)-a)/(b-a), 0, 1))
def activa(o, *mas):
    bpy.ops.object.select_all(action='DESELECT')
    for x in (o,)+mas: x.hide_set(False); x.select_set(True)
    bpy.context.view_layer.objects.active = o
H = {b.name: (np.array(b.head_local), np.array(b.tail_local)) for b in rig.data.bones}; V = lambda n: np.array([v.co for v in O[n].data.vertices])
# --- pelo: cadenas de guías que caen juntas
GU = np.load(src.replace('.blend', '_guias.npy')); cz = GU[:, 0, 3] > .5; GU = GU[..., :3]; NJ = GU.shape[1]; US = [.22, .48, .74, 1.]; en = lambda q, u: q[..., int(round(u*(NJ-1))), :]; NPE = 14
fe = np.concatenate([en(GU, .35)*.6, en(GU, .6), en(GU, .9)], 1); ok = np.where(~cz)[0]; ce = [fe[ok[np.argmin(fe[ok][:, 4])]]]
while len(ce) < NPE: ce.append(fe[ok[np.min([np.linalg.norm(fe[ok]-q, axis=1) for q in ce], 0).argmax()]])
ce = np.array(ce)
for _ in range(40): k = np.linalg.norm(fe[ok][:, None]-ce[None], axis=2).argmin(1); ce = np.array([fe[ok][k == q].mean(0) if (k == q).any() else ce[q] for q in range(NPE)])
grup = np.full(len(GU), NPE); grup[ok] = k; PELO = {str(q): [tuple(en(GU[grup == q].mean(0), u)) for u in US] for q in range(NPE)}
for q in range(int(cz.sum())): PELO[f'c{q}'] = [tuple(en(GU[np.where(cz)[0][q]], u)) for u in US]; grup[np.where(cz)[0][q]] = NPE+q
# los costados del abrigo, pegados al cuerpo a la altura del codo: con el abrigo ancho los brazos no podían colgar y andaba con ellos abiertos
for n in ('abrigo', 'delantal', 'tapa_der', 'tapa_izq'):
    P = V(n); x = np.abs(P[:, 0]); z = P[:, 2]; mx = np.interp(z, (.50, .70, .85, 1.0, 1.2, 1.30, 1.40), (.26, .238, .222, .212, .212, .225, .30)); ini = .11; ti = np.interp(z, (.50, .70, .85, 1.0, 1.2, 1.30, 1.40), (.275, .275, .262, .256, .252, .250, .30)); k = np.clip((mx-ini)/(ti-ini), .3, 1); x2 = np.where(x > ini, ini+(x-ini)*k, x); P[:, 0] = np.sign(P[:, 0])*x2; O[n].data.vertices.foreach_set('co', P.astype(np.float32).ravel()); O[n].data.update()
# --- faldón del abrigo y delantal
PA, PD = V('abrigo'), V('delantal'); NF, ZF = 12, [1.05, .90, .76, .62, .49]; ND, ZD = 5, [1.02, .87, .73, .605]
az = lambda P: np.arctan2(P[:, 0], -(P[:, 1]-YC)) % math.tau
def radio(P, a, z, q=.10): d = az(P); m = (np.abs(P[:, 2]-z) < .035) & (np.abs((d-a+math.pi) % math.tau-math.pi) < q); return float(np.hypot(P[m, 0], P[m, 1]-YC).max()) if m.any() else None
A0, A1 = math.radians(33), math.radians(327); AF = np.linspace(A0, A1, NF); AD = np.radians([-80, -40, 0, 40, 80])
def punto(P, a, z): r = next(x for x in (radio(P, a, z, q) for q in (.10, .2, .4, .8)) if x); return (r*math.sin(a), YC-r*math.cos(a), z)
activa(rig); bpy.ops.object.mode_set(mode='EDIT'); eb = rig.data.edit_bones; r = eb.new('Root'); r.head = (0, 0, 0); r.tail = (0, 0, .12); eb[M+'Hips'].parent = r
def cadena(pref, q, pad):
    for i in range(len(q)-1): e = eb.new(f'{pref}_{i+1}'); e.head = q[i]; e.tail = q[i+1]; e.parent = eb[pad]; e.align_roll(Vector((0, -1, 0))); pad = f'{pref}_{i+1}'
for k, q in PELO.items(): cadena('pelo_'+k, q, M+'Head')
for k in range(NF): cadena(f'falda_{k}', [punto(PA, AF[k], z) for z in ZF], M+'Hips')
for k in range(ND): cadena(f'delan_{k}', [punto(PD, AD[k] % math.tau, z) for z in ZD], M+'Hips')
for s in ('Left', 'Right'):
    f_ = eb[M+s+'ForeArm']; h_ = eb[M+s+'Hand'].head.copy(); z = 1 if s == 'Left' else -1
    for i, t in ((1, .33), (2, .66)): e = eb.new(f'{M}{s}ForeArmTwist{i}'); e.head = f_.head.lerp(h_, t); e.tail = f_.head.lerp(h_, t+.2); e.roll = f_.roll; e.parent = f_
    # «arma»: el centro del puño; su eje largo va del meñique al índice (hacia la cabeza del arma) y su frente, hacia donde apuntan los nudillos
    a, b, m = (np.array(eb[f'{M}{s}Hand{d}1'].head) for d in ('Index', 'Pinky', 'Middle')); lar = m-np.array(h_); lar /= np.linalg.norm(lar); ax = a-b; ax -= lar*(ax@lar); ax /= np.linalg.norm(ax); d2 = np.array(eb[f'{M}{s}HandMiddle3'].tail)-m; pal = np.cross(lar, ax); pal *= np.sign(pal@(d2-lar*(d2@lar))); c = np.array(h_)*.22+m*.78+pal*.036
    e = eb.new('arma_'+s); e.head = c; e.tail = c+ax*.12; e.align_roll(Vector(lar)); e.parent = eb[M+s+'Hand']; print('arma', s, c.round(3), 'palma', pal.round(2), 'eje', ax.round(2))
# articulaciones a medias: un hueso que dobla la mitad en hombro, codo, cadera, rodilla y tobillo (sin él la ropa se aplasta al doblar) y dos
# que deshacen el giro del brazo (la sisa no se retuerce). Los mueve animar.py (medios)
for s in ('Left', 'Right'):
    for q in ('Arm', 'ForeArm', 'UpLeg', 'Leg', 'Foot'): o_ = eb[M+s+q]; e = eb.new(f'{M}{s}{q}Medio'); e.head = o_.head; e.tail = o_.head.lerp(o_.tail, .35); e.roll = o_.roll; e.parent = o_.parent
    o_ = eb[M+s+'Arm']; f_ = eb[M+s+'ForeArm']
    for i, t in ((1, 0.), (2, .45)): e = eb.new(f'{M}{s}ArmTwist{i}'); e.head = o_.head.lerp(f_.head, t); e.tail = o_.head.lerp(f_.head, t+.3); e.roll = o_.roll; e.parent = o_
bpy.ops.object.mode_set(mode='OBJECT'); huesos = [b.name for b in rig.data.bones]; I = {n: i for i, n in enumerate(huesos)}; print('huesos', len(huesos))
def lee(o):
    W = np.zeros((len(o.data.vertices), len(huesos))); g = {x.index: I.get(x.name) for x in o.vertex_groups}
    for v in o.data.vertices:
        for e in v.groups:
            if g.get(e.group) is not None: W[v.index, g[e.group]] += e.weight
    return W/np.maximum(W.sum(1, keepdims=True), 1e-6)
def pon(o, W):
    o.vertex_groups.clear(); o4 = np.argsort(-W, 1)[:, :4]; w4 = np.take_along_axis(W, o4, 1); w4[w4 < .012] = 0; t = w4.sum(1); assert (t > .3).all(), (o.name, int((t <= .3).sum())); w4 /= t[:, None]; gr = {}
    for i in range(len(W)):
        for a, b in zip(o4[i], w4[i]):
            if b > 0:
                if a not in gr: gr[a] = o.vertex_groups.new(name=huesos[a])
                gr[a].add([i], float(b), 'REPLACE')
def tiras(o, pref, ang, Zs, hp):
    """pesos por ángulo (dos tiras vecinas) y altura"""
    P = V(o.name); W = lee(o); n = len(ang); nb = len(Zs)-1; a = az(P); a = (a+math.pi) % math.tau-math.pi if ang[0] < 0 else a; f = np.interp(a, ang, np.arange(n)); k0 = np.minimum(np.floor(f).astype(int), n-2); fr = S(0, 1, f-k0); z = P[:, 2]; ce_ = [(Zs[i]+Zs[i+1])/2 for i in range(nb)]; e_ = [S(ce_[i+1], ce_[i], z) for i in range(nb-1)]; wn = [e_[0]]+[e_[i]*(1-e_[i-1]) for i in range(1, nb-1)]+[1-e_[-1]]; h = S(*hp, z); X = np.zeros_like(W)
    for q, x in ((k0, 1-fr), (k0+1, fr)):
        for i, v in enumerate(wn, 1): np.add.at(X, (np.arange(len(P)), np.array([I[f'{pref}_{b}_{i}'] for b in q])), x*v)
    pon(o, W*h[:, None]+X*(1-h)[:, None])
tiras(O['abrigo'], 'falda', AF, ZF, (1.00, 1.09)); tiras(O['delantal'], 'delan', AD, ZD, (.97, 1.06))
for n in ('tapa_der', 'tapa_izq'): tiras(O[n], 'falda', AF, ZF, (1.00, 1.09))
# articulaciones: reparto por prendas
def tubo(x, nudos):
    """x: por dónde va cada punto; nudos: (sitio, hueso) → pesos que pasan suaves de un hueso al siguiente"""
    X = np.zeros((len(x), len(huesos))); c = [q[0] for q in nudos]
    for i, (a, n) in enumerate(nudos):
        w = np.ones(len(x))
        if i: w = w*S(c[i-1], a, x)
        if i < len(nudos)-1: w = w*(1-S(a, c[i+1], x))
        X[:, I[n]] += w
    return X
def tr(s, k, P, k2): a, b = H[M+s+k][0], H[M+s+k2][0]; return ((P-a)@(b-a))/((b-a)@(b-a))
for s, l in (('Left', 1), ('Right', -1)):
    o = O['manga_'+s]; P = V(o.name); t, u = tr(s, 'Arm', P, 'ForeArm'), tr(s, 'ForeArm', P, 'Hand'); x = np.where((t < 1) | (u < 0), np.minimum(t, 1), 1+np.clip(u, 0, 2)); pon(o, tubo(x, [(-.30, M+s+'Shoulder'), (.02, M+s+'ArmMedio'), (.26, M+s+'ArmTwist1'), (.55, M+s+'ArmTwist2'), (.76, M+s+'Arm'), (1., M+s+'ForeArmMedio'), (1.24, M+s+'ForeArm')]))
    o = O['pernera_'+s]; P = V(o.name); z = -P[:, 2]; zc, zr = -H[M+s+'UpLeg'][0][2], -H[M+s+'Leg'][0][2]; pon(o, tubo(z, [(zc-.10, M+'Hips'), (zc+.01, M+s+'UpLegMedio'), (zc+.13, M+s+'UpLeg'), (zr-.10, M+s+'UpLeg'), (zr, M+s+'LegMedio'), (zr+.10, M+s+'Leg')]))
    o = O['bota_'+s]; P = V(o.name); z = -P[:, 2]; zt = -H[M+s+'Foot'][0][2]; W = tubo(z, [(zt-.15, M+s+'Leg'), (zt-.02, M+s+'FootMedio'), (zt+.055, M+s+'Foot')]); tb = H[M+s+'ToeBase'][0]; d = S(tb[1]+.025, tb[1]-.03, P[:, 1])*S(.13, .08, P[:, 2]); W *= (1-d)[:, None]; W[:, I[M+s+'ToeBase']] += d; pon(o, W)
for n in ('abrigo', 'esclavina'):
    o = O[n]; P = V(n); W = lee(o)
    for s, l in (('Left', 1), ('Right', -1)):
        a, b = H[M+s+'Arm'][0], H[M+s+'ForeArm'][0]; t = tr(s, 'Arm', P, 'ForeArm'); r = np.linalg.norm(P-a-np.clip(t, 0, 1)[:, None]*(b-a), axis=1); la = P[:, 0]*l > 0
        if n == 'abrigo': k = .62*S(.17, .06, r)*la*S(1.22, 1.34, P[:, 2]); W = W*(1-k)[:, None]; W[:, I[M+s+'ArmMedio']] += k
        else:
            W[:, I[M+s+'Shoulder']] += W[:, I[M+s+'Arm']]; W[:, I[M+s+'Arm']] = 0; k = S(-.42, .02, t)*la*S(.22, .12, r); X = tubo(t, [(.0, M+s+'ArmMedio'), (.42, M+s+'ArmTwist1')]); W = W*(1-k)[:, None]+X*k[:, None]
    pon(o, W)
def alisa(n, vueltas, m=None):
    """los pesos pasan suaves de un vértice a sus vecinos: la tela se reparte el estirón en vez de romperse en un sitio"""
    o = O[n]; W = lee(o); e = np.array([x.vertices[:] for x in o.data.edges]); gr = np.bincount(e.ravel(), minlength=len(W))[:, None]; m = np.ones(len(W)) if m is None else m(V(n))
    for _ in range(vueltas):
        S_ = np.zeros_like(W); np.add.at(S_, e[:, 0], W[e[:, 1]]); np.add.at(S_, e[:, 1], W[e[:, 0]]); W = W*(1-.6*m)[:, None]+S_/np.maximum(gr, 1)*(.6*m)[:, None]
    pon(o, W)
from scipy.spatial import cKDTree
def copia(n, de, k=6, mas=None):
    """la prenda de encima se mueve exactamente como la de debajo (si no, la manga la atravesaba)"""
    Q = np.concatenate([V(x) for x in de]); W = np.concatenate([lee(O[x]) for x in de]); d, i = cKDTree(Q).query(V(n), k); w = 1/np.maximum(d, .004)**2; w /= w.sum(1, keepdims=True); pon(O[n], np.einsum('vk,vkb->vb', w, W[i]))
alisa('manga_Left', 4); alisa('manga_Right', 4); alisa('abrigo', 30, lambda P: S(1.12, 1.25, P[:, 2])); copia('esclavina', ('abrigo', 'manga_Left', 'manga_Right')); alisa('esclavina', 6)
# alisa('abrigo', 30, lambda P: S(1.12, 1.25, P[:, 2]))
for n in ('pernera_Left', 'pernera_Right', 'bota_Left', 'bota_Right'): alisa(n, 4)
# antebrazos
def antebrazo(o):
    P = V(o.name); W = lee(o)
    for s in ('Left', 'Right'):
        a, b = H[M+s+'ForeArm'][0], H[M+s+'Hand'][0]; t = np.clip(((P-a)@(b-a))/((b-a)@(b-a)), 0, 1); w = W[:, I[M+s+'ForeArm']].copy(); x1 = np.clip(t*2, 0, 1); x2 = np.clip(t*2-1, 0, 1); W[:, I[M+s+'ForeArm']] = w*(1-x1); W[:, I[f'{M}{s}ForeArmTwist1']] = w*(x1-x2); W[:, I[f'{M}{s}ForeArmTwist2']] = w*x2
    pon(o, W)
for n in ('Human', 'manga_Left', 'manga_Right'): antebrazo(O[n])    # la manga, después de repartir codo y hombro
# pelo
pe = O['pelo']; Q = V('pelo'); gi = np.array([d.value for d in pe.data.attributes['guia'].data]); from scipy.interpolate import interp1d
fi = interp1d(np.linspace(0, 1, NJ), GU, axis=1)(np.linspace(0, 1, 60)); uu = np.linalg.norm(fi[gi]-Q[:, None], axis=2).argmin(1)/59.; ks = list(PELO); ct = np.array([PELO[q][2] for q in ks]); mio = en(GU, .6)[gi]; dc = np.linalg.norm(mio[:, None]-ct[None], axis=2); dc[:, NPE:] = 9.; wa = np.exp(-(dc/.05)**2)+1e-9; m = grup[gi] >= NPE; wa[m] = 0; wa[m, grup[gi][m]] = 1
o2 = np.argsort(-wa, 1)[:, 2:]; np.put_along_axis(wa, o2, 0, 1); wa /= wa.sum(1, keepdims=True); cu = S(.12, .28, uu); Wp = np.zeros((len(Q), len(huesos))); Wp[:, I[M+'Head']] = 1-cu
for j_, q in enumerate(ks):
    e = [np.clip((uu-u+.13)/.26, 0, 1) for u in US[1:3]]
    for i, v in ((1, 1-e[0]), (2, e[0]*(1-e[1])), (3, e[1])): Wp[:, I[f'pelo_{q}_{i}']] += cu*wa[:, j_]*v
pon(pe, Wp)
# la manga, aplastada por el lado del cuerpo (la tela cede entre el brazo y el costado; si no, asomaba por dentro del abrigo)
for s_, l in (('Left', 1), ('Right', -1)):
    o = O['manga_'+s_]; P = V(o.name); a, b = H[M+s_+'Arm'][0], H[M+s_+'ForeArm'][0]; t = ((P-a)@(b-a))/((b-a)@(b-a)); e = (b-a)/np.linalg.norm(b-a); d = P-a-t[:, None]*(b-a); r = np.linalg.norm(d, axis=1, keepdims=True); m = np.array([-l, 0, 0.]); m = m-e*(m@e); m /= np.linalg.norm(m); k = .48*S(.10, .35, t)*S(1.05, .80, t)*S(.0, .75, (d/r)@m); P = P-d*k[:, None]
    d = P-a-t[:, None]*(b-a); P = P-d*(.13*S(.52, .34, t))[:, None]                      # bajo la capa, más estrecha
    if len(P) == 60*32:                                                                 # las dos últimas vueltas: el puño entra y se cierra sobre la muñeca
        w0 = H[M+s_+'Hand'][0]; G_ = P.reshape(60, 32, 3); ce = G_[57].mean(0); eje_ = w0-H[M+s_+'ForeArm'][0]; eje_ /= np.linalg.norm(eje_); G_[58] = ce-eje_*.004+(G_[57]-ce)*.90; c2 = H[M+s_+'ForeArm'][0]+eje_*((ce-H[M+s_+'ForeArm'][0])@eje_); G_[59] = c2-eje_*.016+(G_[57]-ce)*.52; P = G_.reshape(-1, 3)
    else: print('OJO: manga con', len(P), 'vértices')
    o.data.vertices.foreach_set('co', P.astype(np.float32).ravel()); o.data.update()
# capas que se tocaban: bolsillos por fuera del abrigo y pegados a él, abrigo hundido bajo la capa, muñeca más fina dentro del puño
def nor(n): o = O[n]; o.data.update(); return np.array([v.normal for v in o.data.vertices])
def sube(n, P): O[n].data.vertices.foreach_set('co', P.astype(np.float32).ravel()); O[n].data.update()
def altura(P, Q, N_): d, i = cKDTree(Q).query(P, 4); w = 1/np.maximum(d, 1e-3); w /= w.sum(1, keepdims=True); m = (N_[i]*w[..., None]).sum(1); m /= np.linalg.norm(m, axis=1, keepdims=True); return (((P[:, None]-Q[i])*N_[i]).sum(-1)*w).sum(1), m, d[:, 0]
Q, N_ = V('abrigo'), nor('abrigo'); c_ = np.array([0, YC, 0]); N_ = N_ if ((Q-c_)*[1, 1, 0]*N_).sum(1).mean() > 0 else -N_
for n in ('tapa_der', 'tapa_izq'): P = V(n); h, m, _ = altura(P, Q, N_); print('   bolsillo', n, 'altura mm', np.percentile(h, [0, 50, 100])*1000 // 1); f = np.clip(h, -.02, None); f = .005+(f-f.min())*.5; sube(n, P+m*(f-h)[:, None]); copia(n, ('abrigo',), 3)
E_, NE = V('esclavina'), nor('esclavina'); NE = NE if ((E_-c_)*[1, 1, 0]*NE).sum(1).mean() > 0 else -NE; h, m, d = altura(Q, E_, NE); sube('abrigo', Q-m*(np.maximum(0, .012+h)*(d < .03)*S(.03, .015, d))[:, None])
P = V('Human')
for s_ in ('Left', 'Right'):
    a, w0 = H[M+s_+'ForeArm'][0], H[M+s_+'Hand'][0]; e = (w0-a)/np.linalg.norm(w0-a); fin = (V('manga_'+s_)-a)@e; fin = np.sort(fin)[-40:].mean(); t = (P-a)@e; r = P-a-t[:, None]*e; m = (np.linalg.norm(r, axis=1) < .07) & (t < fin+.004) & (t > 0) & (P[:, 0]*(1 if s_ == 'Left' else -1) > .1); print('   muñeca', s_, int(m.sum()), 'vértices dentro del puño'); P[m] -= (r*(.42*S(fin+.004, fin-.012, t))[:, None])[m]
sube('Human', P)
# --- aligerar: es para un teléfono
def ligera(n, k):
    o = O[n]; activa(o); m = o.modifiers.new('d', 'DECIMATE'); m.ratio = k; m.use_collapse_triangulate = True; bpy.ops.object.modifier_move_to_index(modifier='d', index=0); bpy.ops.object.modifier_apply(modifier='d')
for n, k in (('abrigo', .42), ('manga_Left', .5), ('manga_Right', .5), ('esclavina', .5), ('delantal', .42), ('camisa', .4), ('cuello', .7), ('Human', .42), ('costuras', .75), ('pelo', .72)): ligera(n, k)
# --- mallas juntas
rig.name = 'Damian'; oj = next(o for o in O if o.type == 'MESH' and o.name.startswith('Human.')); ligera(oj.name, .45); W = np.zeros((len(oj.data.vertices), len(huesos))); W[:, I[M+'Head']] = 1; pon(oj, W)
for m in oj.data.materials: m.name = 'damian_ojos'
def une(nombre, L, mat=None):
    for o in L:
        for m in list(o.modifiers): o.modifiers.remove(m)
        while len(o.data.uv_layers) > 1: o.data.uv_layers.remove(o.data.uv_layers[-1])
        if o.data.uv_layers: o.data.uv_layers[0].name = 'UVMap'
        if mat: o.data.materials.clear(); o.data.materials.append(mat); o.data.polygons.foreach_set('material_index', [0]*len(o.data.polygons))
        o.parent = None; o.matrix_world.identity()
    activa(L[0], *L[1:]); bpy.ops.object.join() if len(L) > 1 else None; o = L[0]; o.name = nombre; o.parent = rig; o.matrix_parent_inverse.identity(); m = o.modifiers.new('esqueleto', 'ARMATURE'); m.object = rig; print(nombre, sum(len(p.vertices)-2 for p in o.data.polygons)); return o
PIEZAS = [o.name for o in O if o.type == 'MESH']
for k, n in enumerate(PIEZAS): at = O[n].data.attributes.new('pieza', 'INT', 'POINT'); at.data.foreach_set('value', np.full(len(O[n].data.vertices), k, np.int32))
MA = {k: bpy.data.materials.new('damian_ropa_'+k) for k in 'AB'}
for m in MA.values(): m.use_nodes = True
A = [o for o in O if o.get('hoja') == 'A']; B = [o for o in O if o.get('hoja') == 'B']; une('ropa_A', A, MA['A']); une('ropa_B', B, MA['B']); une('cuerpo', [O['Human'], O['costuras'], oj]); une('pelo', [pe])
for o in list(O):
    if o is not rig and o.parent is not rig: O.remove(o)
np.savez(out.replace('.blend', '_tiras.npz'), AF=AF, ZF=ZF, AD=AD, ZD=ZD, piezas=np.array(PIEZAS)); bpy.ops.wm.save_as_mainfile(filepath=out); print('MONTAR OK')
