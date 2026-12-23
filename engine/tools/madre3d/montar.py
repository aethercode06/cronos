"""La madre, paso 7: esqueleto (Mixamo + cuello doble + mechones + 12 tiras de falda), pesos del vestido y del pelo, cabeza
con todos sus gestos en una malla, y fuera lo que no se ve. python3 montar.py <con todo.blend> <salida.blend>"""
import bpy, bmesh, sys, os, math, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
from scipy.spatial import cKDTree
src, out = sys.argv[1:3]; bpy.ops.wm.open_mainfile(filepath=src); M = 'mixamorig:'; hu = bpy.data.objects['Human']; rig = bpy.data.objects['Human.rig']; ve = bpy.data.objects['vestido']; pe = bpy.data.objects['pelo']; sc = bpy.context.scene
S = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
def activa(o, *mas):
    bpy.ops.object.select_all(action='DESELECT')
    for x in (o,)+mas: x.hide_set(False); x.select_set(True)
    bpy.context.view_layer.objects.active = o
for n in ('Human.eyebrow010',): bpy.data.objects.remove(bpy.data.objects[n])
H = {b.name: (np.array(b.head_local), np.array(b.tail_local)) for b in rig.data.bones}; hd = H[M+'Head'][0]
# ---------------------------------------------------------------- huesos
c = lambda *q: [Vector(x) for x in q]
GU = np.load(src.replace('.blend', '_guias.npy')); cz = GU[:, 0, 3] > .5; GU = GU[..., :3]; NJ = GU.shape[1]; US = [.20, .40, .60, .80, 1.]; en = lambda q, u: q[..., int(round(u*(NJ-1))), :]
# 12 cadenas de pelo: las guías que caen juntas, más una por cada mechón que cruza la cara
NPE = 12; fe = np.concatenate([en(GU, .35)*.6, en(GU, .6), en(GU, .9)], 1); ok = np.where(~cz)[0]; ce = [fe[ok[np.argmin(fe[ok][:, 4])]]]
while len(ce) < NPE: ce.append(fe[ok[np.min([np.linalg.norm(fe[ok]-q, axis=1) for q in ce], 0).argmax()]])
ce = np.array(ce)
for _ in range(40): k = np.linalg.norm(fe[ok][:, None]-ce[None], axis=2).argmin(1); ce = np.array([fe[ok][k == q].mean(0) if (k == q).any() else ce[q] for q in range(NPE)])
grup = np.full(len(GU), NPE); grup[ok] = k; PELO = {str(q): [tuple(en(GU[grup == q].mean(0), u)) for u in US] for q in range(NPE)}
for q in range(int(cz.sum())): PELO[f'c{q}'] = [tuple(en(GU[np.where(cz)[0][q]], u)) for u in US]; grup[np.where(cz)[0][q]] = NPE+q
print('cadenas de pelo', np.bincount(grup))
PV = np.array([v.co for v in ve.data.vertices]); zc = H[M+'Spine1'][0][2]-.005; ZF = [1.13, .99, .82, .61, .39, .175]; NF = 12; NB = len(ZF)-1     # 12 tiras de 5 huesos: las mueve tela.c en cada animación
def radio(a, z):
    m = np.abs(PV[:, 2]-z) < .03; d = np.arctan2(PV[m, 0], -(PV[m, 1]+.02)); k = np.abs((d-a+math.pi) % math.tau-math.pi) < .26; return np.hypot(PV[m, 0][k], PV[m, 1][k]+.02).mean()*.97
activa(rig); bpy.ops.object.mode_set(mode='EDIT'); eb = rig.data.edit_bones; r = eb.new('Root'); r.head = (0, 0, 0); r.tail = (0, 0, .12); eb[M+'Hips'].parent = r
nk = eb[M+'Neck']; n1 = eb.new(M+'Neck1'); med = nk.head.lerp(nk.tail, .52); n1.head = med; n1.tail = nk.tail; n1.roll = nk.roll; eb[M+'Head'].use_connect = False; eb[M+'Head'].parent = n1; nk.tail = med; n1.parent = nk
def cadena(pref, q, pad):
    for i in range(len(q)-1): e = eb.new(f'{pref}_{i+1}'); e.head = q[i]; e.tail = q[i+1]; e.parent = eb[pad]; e.align_roll(Vector((0, -1, 0))); pad = f'{pref}_{i+1}'
for k, q in PELO.items(): cadena('pelo_'+k, c(*q), M+'Head')
for k in range(NF): a = k*math.tau/NF; cadena(f'falda_{k}', c(*[(radio(a, z)*math.sin(a), -.02-radio(a, z)*math.cos(a), z) for z in ZF]), M+'Hips')
for s in ('Left', 'Right'):      # el antebrazo gira repartido (como el radio sobre el cúbito): sin esto la muñeca se retuerce como un trapo
    f_ = eb[M+s+'ForeArm']; h_ = eb[M+s+'Hand'].head.copy()
    for i, t in ((1, .33), (2, .66)): e = eb.new(f'{M}{s}ForeArmTwist{i}'); e.head = f_.head.lerp(h_, t); e.tail = f_.head.lerp(h_, t+.2); e.roll = f_.roll; e.parent = f_
bpy.ops.object.mode_set(mode='OBJECT'); print('huesos', len(rig.data.bones)); huesos = [b.name for b in rig.data.bones]; I = {n: i for i, n in enumerate(huesos)}
# ---------------------------------------------------------------- pesos del cuerpo
def lee(o):
    W = np.zeros((len(o.data.vertices), len(huesos))); g = {x.index: I.get(x.name) for x in o.vertex_groups}
    for v in o.data.vertices:
        for e in v.groups:
            if g.get(e.group) is not None: W[v.index, g[e.group]] += e.weight
    return W/np.maximum(W.sum(1, keepdims=True), 1e-6)
def pon(o, W):
    o.vertex_groups.clear(); o4 = np.argsort(-W, 1)[:, :4]; w4 = np.take_along_axis(W, o4, 1); w4[w4 < .012] = 0; t = w4.sum(1); assert (t > .3).all(), (o.name, (t <= .3).sum()); w4 /= t[:, None]; gr = {}
    for i in range(len(W)):
        for a, b in zip(o4[i], w4[i]):
            if b > 0:
                if a not in gr: gr[a] = o.vertex_groups.new(name=huesos[a])
                gr[a].add([i], float(b), 'REPLACE')
P = np.array([v.co for v in hu.data.vertices]); W = lee(hu); nk_, n1_ = I[M+'Neck'], I[M+'Neck1']; zm = (H[M+'Neck'][0][2]+H[M+'Neck'][1][2])/2; f = S(zm-.02, zm+.025, P[:, 2]+.25*(P[:, 1]+.05)); W[:, n1_] = W[:, nk_]*f; W[:, nk_] *= 1-f
for s in ('Left', 'Right'):
    a, b = H[M+s+'ForeArm'][0], H[M+s+'Hand'][0]; t = np.clip(((P-a)@(b-a))/((b-a)@(b-a)), 0, 1); w = W[:, I[M+s+'ForeArm']].copy(); x1 = np.clip(t*2, 0, 1); x2 = np.clip(t*2-1, 0, 1); W[:, I[M+s+'ForeArm']] = w*(1-x1); W[:, I[f'{M}{s}ForeArmTwist1']] = w*(x1-x2); W[:, I[f'{M}{s}ForeArmTwist2']] = w*x2
# vestido: el cuerpo, del cuerpo; la falda, de caderas y tiras
kd = cKDTree(P); d, ii = kd.query(PV, k=10); w = 1/np.maximum(d, .004)**2; w /= w.sum(1, keepdims=True); Wv = (W[ii]*w[..., None]).sum(1)
ed = np.array([e.vertices for e in ve.data.edges]); gr_ = np.bincount(ed.ravel(), minlength=len(PV))[:, None]
for _ in range(6): s = np.zeros_like(Wv); np.add.at(s, ed[:, 0], Wv[ed[:, 1]]); np.add.at(s, ed[:, 1], Wv[ed[:, 0]]); Wv = np.where(gr_ > 0, Wv*.5+.5*s/np.maximum(gr_, 1), Wv)
z = PV[:, 2]; fa = (z < zc+.02) & (np.abs(PV[:, 0]) < .55) & ~((np.abs(PV[:, 0]) > .22) & (z > 1.1)); ang = (np.arctan2(PV[:, 0], -(PV[:, 1]+.02)) % math.tau)/math.tau*NF; k0 = np.floor(ang).astype(int) % NF; fr = S(0, 1, ang-np.floor(ang)); hp = S(1.09, 1.16, z); cz_ = [(ZF[i]+ZF[i+1])/2 for i in range(NB)]; e_ = [S(cz_[i+1], cz_[i], z) for i in range(NB-1)]; wn = [e_[0]]+[e_[i]*(1-e_[i-1]) for i in range(1, NB-1)]+[1-e_[-1]]; Wf = np.zeros_like(Wv); Wf[:, I[M+'Hips']] = hp
for q, x in ((k0, 1-fr), ((k0+1) % NF, fr)):
    for i, v in enumerate(wn, 1): np.add.at(Wf, (np.arange(len(PV)), np.array([I[f'falda_{a}_{i}'] for a in q])), x*v*(1-hp))
mz = S(zc-.05, zc+.02, z)[:, None]; Wv = np.where(fa[:, None], Wf*(1-mz)+Wv*mz, Wv); pon(ve, Wv)
# pelo
Q = np.array([v.co for v in pe.data.vertices]); gi = np.array([d.value for d in pe.data.attributes['guia'].data]); from scipy.interpolate import interp1d
fi = interp1d(np.linspace(0, 1, NJ), GU, axis=1)(np.linspace(0, 1, 60)); uu = np.linalg.norm(fi[gi]-Q[:, None], axis=2).argmin(1)/59.; ks = list(PELO); ct = np.array([PELO[q][2] for q in ks]); mio = en(GU, .6)[gi]; dc = np.linalg.norm(mio[:, None]-ct[None], axis=2); dc[:, NPE:] = 9.; wa = np.exp(-(dc/.045)**2)+1e-9; m = grup[gi] >= NPE; wa[m] = 0; wa[m, grup[gi][m]] = 1
o2 = np.argsort(-wa, 1)[:, 2:]; np.put_along_axis(wa, o2, 0, 1); wa /= wa.sum(1, keepdims=True); cu = S(.12, .26, uu); Wp = np.zeros((len(Q), len(huesos))); Wp[:, I[M+'Head']] = 1-cu
for j_, q in enumerate(ks):
    e = [np.clip((uu-u+.115)/.23, 0, 1) for u in US[1:4]]      # se reparten en todo el tramo: el mechón se curva, no se dobla en esquina
    for i, v in ((1, 1-e[0]), (2, e[0]*(1-e[1])), (3, e[1]*(1-e[2])), (4, e[2])): Wp[:, I[f'pelo_{q}_{i}']] += cu*wa[:, j_]*v
pon(pe, Wp)
# ---------------------------------------------------------------- cuerpo: normales, fuera lo tapado, cabeza aparte
me = hu.data; nor = np.array([v.normal for v in me.vertices]); pon(hu, W); tv = BVHTree.FromPolygons([tuple(x) for x in PV], [tuple(p.vertices) for p in ve.data.polygons]); bo = cKDTree(np.array([(ve.data.vertices[e[0]].co+ve.data.vertices[e[1]].co)/2 for e in ve.data.edge_keys if True][:1]))
bm = bmesh.new(); bm.from_mesh(ve.data); be = np.array([(e.verts[0].co+e.verts[1].co)/2 for e in bm.edges if e.is_boundary]); bm.free(); be = be[(np.abs(be[:, 2]-zc) > .03)]; kb_ = cKDTree(be); oc = np.zeros(len(P), bool)
for i, (p, n) in enumerate(zip(P, nor)):
    if p[2] < .84 or kb_.query(p)[0] < .045: continue
    h = tv.ray_cast(Vector(p+n*.001), Vector(n), .16); oc[i] = h[0] is not None
ca_ = [m.name for m in me.materials]; ic = [i for i, n in enumerate(ca_) if 'cabeza' in n][0]
att = me.attributes.new('nor0', 'FLOAT_VECTOR', 'POINT'); att.data.foreach_set('vector', nor.astype(np.float32).ravel())
cab = hu.copy(); cab.data = me.copy(); cab.name = 'cabeza'; sc.collection.objects.link(cab); cue = hu; cue.name = 'cuerpo'
def quita(o, cond):
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[f for f in bm.faces if cond(f)], context='FACES'); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bm.to_mesh(o.data); bm.free()
quita(cab, lambda f: f.material_index != ic); cue.shape_key_clear(); quita(cue, lambda f: f.material_index == ic or all(oc[v.index] for v in f.verts))
for o in (cab, cue):
    k = np.zeros(len(o.data.vertices)*3, np.float32); o.data.attributes['nor0'].data.foreach_get('vector', k); o.data.attributes.remove(o.data.attributes['nor0'])
    for p in o.data.polygons: p.use_smooth = True
    o.data.normals_split_custom_set_from_vertices(k.reshape(-1, 3).tolist()); u = sorted({p.material_index for p in o.data.polygons}); mt = [o.data.materials[i] for i in u]; mi = [u.index(p.material_index) for p in o.data.polygons]; o.data.materials.clear(); [o.data.materials.append(m) for m in mt]; o.data.polygons.foreach_set('material_index', mi)
# ojos, dientes, lengua y pestañas: con la cabeza
def plano(n, c, r, img=None, alfa=False):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Roughness'].default_value = r
    if img:
        t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = img; m.node_tree.links.new(t.outputs[0], b.inputs['Base Color'])
        if alfa: m.node_tree.links.new(t.outputs[1], b.inputs['Alpha'])
    return m
ex = [o for o in bpy.data.objects if o.type == 'MESH' and o not in (cab, cue, ve, pe)]; print('extra', [(o.name, len(o.data.polygons)) for o in ex])
tex = os.path.join(os.path.dirname(src), 'dientes.png'); di = bpy.data.images.load(tex) if os.path.exists(tex) else None
for o in ex:
    n = o.name; mt = plano('madre_ojos', (.004, .003, .003), .06) if 'poly' in n else plano('madre_dientes', (.22, .15, .06), .32, di) if 'teeth' in n else plano('madre_lengua', (.06, .012, .014), .35) if 'tongue' in n else plano('madre_pestanas', (.01, .008, .008), .8)
    if 'poly' in n or 'teeth' in n: quita(o, lambda f, k=(.15 if 'poly' in n else .35): f.normal.y > k)      # lo que mira hacia dentro no se ve
    if 'lash' in n:
        im = [x.image for q in o.data.materials if q and q.use_nodes for x in q.node_tree.nodes if x.type == 'TEX_IMAGE' and x.image]
        if im: mt = plano('madre_pestanas', (.01, .008, .008), .8, im[0], True)
    o.data.materials.clear(); o.data.materials.append(mt); o.data.polygons.foreach_set('material_index', [0]*len(o.data.polygons)); w_ = np.zeros((len(o.data.vertices), len(huesos))); w_[:, I[M+'Head']] = 1; pon(o, w_)
    for m in list(o.modifiers): o.modifiers.remove(m)
    a, b = o.data.uv_layers.active, cab.data.uv_layers.active
    if a and b: a.name = b.name
activa(cab, *ex); bpy.ops.object.join()
activa(cue); md = cue.modifiers.new('d', 'DECIMATE'); md.ratio = 9800/sum(len(p.vertices)-2 for p in cue.data.polygons); bpy.ops.object.modifier_apply(modifier='d')
rig.name = 'Madre'
for o in (cab, cue, ve, pe):
    for m in list(o.modifiers): o.modifiers.remove(m)
    o.parent = rig; o.matrix_parent_inverse.identity(); m = o.modifiers.new('esqueleto', 'ARMATURE'); m.object = rig
for o in list(bpy.data.objects):
    if o not in (rig, cab, cue, ve, pe): bpy.data.objects.remove(o)
tr = lambda o: sum(len(p.vertices)-2 for p in o.data.polygons); print('triángulos', {o.name: tr(o) for o in (cab, cue, ve, pe)}, sum(tr(o) for o in (cab, cue, ve, pe)), 'gestos', [k.name for k in cab.data.shape_keys.key_blocks])
bpy.ops.wm.save_as_mainfile(filepath=out); print('MONTAR OK')
