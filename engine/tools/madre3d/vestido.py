"""La madre, paso 4: vestido crema de 1924 (cuerpo ceñido, media manga, cintura fruncida, falda larga) con simulación de
tela sobre su cuerpo. python3 vestido.py <piel.blend> <salida.blend>"""
import bpy, bmesh, sys, math, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0, __file__.rsplit('/', 1)[0]+'/../damian3d')
src, out = sys.argv[1:3]; bpy.ops.wm.open_mainfile(filepath=src)
o = bpy.data.objects['Human']; rig = bpy.data.objects['Human.rig']; me = o.data
B = {b.name.replace('mixamorig:', ''): (np.array(b.head_local), np.array(b.tail_local)) for b in rig.data.bones}
P = np.array([v.co for v in me.vertices]); n = len(P); gn = [g.name for g in o.vertex_groups]
W = {}
for v in me.vertices:
    for g in v.groups: W.setdefault(gn[g.group], np.zeros(n))[v.index] = g.weight
w = lambda *k: sum(W.get('mixamorig:'+q, np.zeros(n)) for q in k)
torso = w('Spine', 'Spine1', 'Spine2', 'LeftShoulder', 'RightShoulder', 'Hips'); X, Y, Z = P.T
zc = B['Spine1'][0][2]-.005; tr = np.arctan2(X, -(Y+.02))
# escote redondo: baja por delante
cu = B['Neck'][0]; esc = cu[2]+.008-.062*np.clip(np.cos(tr), 0, 1)**1.5-.10*np.maximum(0, np.hypot(X, Y-cu[1])-.10)*0
atras = np.clip(-np.cos(tr), 0, 1)**.6; esc = esc+.040*atras      # por detrás sube hasta la nuca: encorvada no enseña la espalda
rc = np.hypot(X/(.105-.040*atras), (Y-cu[1]+.02)/.098)
sel = (Z > zc) & (torso+w('LeftArm', 'RightArm')+w('Neck') > .5); sel &= ~((rc < 1) & (Z > esc-.01)); sel &= Z < cu[2]+.03+.03*atras
for s in ('Left', 'Right'):
    a, b = B[s+'Arm'][0], B[s+'ForeArm'][0]; t = ((P-a)@(b-a))/((b-a)@(b-a)); sel &= ~((w(s+'Arm', s+'ForeArm') > .3) & (t > .96))
bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); uvl = bm.loops.layers.uv.active; dl = bm.verts.layers.deform.active
bmesh.ops.delete(bm, geom=[f for f in bm.faces if not all(sel[v.index] for v in f.verts)], context='FACES'); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
# solo la pieza grande
vis = set(); pz = []
for v in bm.verts:
    if v in vis: continue
    st = [v]; vis.add(v); q = []
    while st:
        a = st.pop(); q.append(a)
        for e in a.link_edges:
            c = e.other_vert(a)
            if c not in vis: vis.add(c); st.append(c)
    pz.append(q)
g = max(pz, key=len); bmesh.ops.delete(bm, geom=[v for q in pz if q is not g for v in q], context='VERTS')
for _ in range(6): bmesh.ops.smooth_vert(bm, verts=[v for v in bm.verts if v.co.z < B['Spine2'][1][2]-.02 and abs(v.co.x) < .16], factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=False)
bm.normal_update(); mv = {}
for v in bm.verts:
    d = .011
    for s in ('Left', 'Right'):
        a, b = Vector(B[s+'Arm'][0]), Vector(B[s+'ForeArm'][0]); t = (v.co-a).dot(b-a)/(b-a).length_squared; ej = a+(b-a)*max(0, min(1, t)); rr = (v.co-ej).length
        if t > .10 and rr < .085: d = .011+.027*max(0, math.sin(min(1, (t-.10)/.83)*math.pi))**.8
    if v.co.z < B['Spine2'][0][2]+.03 and abs(v.co.x) < .17: d += .012*min(1, max(0, (B['Spine2'][0][2]+.03-v.co.z)/.06))*min(1, max(0, (v.co.z-zc)/.03))
    mv[v] = v.normal*d
for v, d in mv.items(): v.co += d
bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=1, use_grid_fill=True, smooth=.6)
# bucle de la cintura: el borde más bajo
bor = [e for e in bm.edges if e.is_boundary]; cad = []; pend = set(bor)
while pend:
    e = pend.pop(); L = [e.verts[0], e.verts[1]]
    while True:
        q = [x for x in L[-1].link_edges if x in pend]
        if not q: break
        pend.discard(q[0]); L.append(q[0].other_vert(L[-1]))
    cad.append(L)
cint = min(cad, key=lambda L: sum(v.co.z for v in L)/len(L)); cint = cint[:-1] if cint[0] is cint[-1] else cint
for v in cint: v.co.z = zc
print('bordes', [(len(L), round(sum(v.co.z for v in L)/len(L), 3)) for L in cad])
# falda: anillos desde la cintura, con mucho vuelo fruncido
ang = [math.atan2(v.co.x, -(v.co.y+.0)) for v in cint]; ordn = sorted(range(len(cint)), key=lambda i: ang[i]); cint = [cint[i] for i in ordn]
me2 = bpy.data.meshes.new('vestido'); 
NS = 224; NR = 46; zh = .20; rng = np.random.default_rng(5); A = np.linspace(-math.pi, math.pi, NS, endpoint=False)
ca = np.array([math.atan2(v.co.x, -v.co.y) for v in cint]); cp = np.array([v.co for v in cint]); ex = np.r_[ca-2*math.pi, ca, ca+2*math.pi]; cxyz = np.stack([np.interp(A, ex, np.tile(cp[:, k], 3)) for k in range(3)], 1)
fa = sum(np.sin(A*k+rng.uniform(0, 6.28))*a for k, a in ((23, 1.), (31, .7), (17, .6), (41, .35))); fa /= abs(fa).max()
uv = bm.loops.layers.uv.active; ring = []
for r in range(NR):
    t = r/(NR-1); z = zc+(zh-zc)*t; row = []
    R_ = .001+.100*t**.8
    for i in range(NS):
        c = cxyz[i]; u = Vector((math.sin(A[i]), -math.cos(A[i]), 0)); cad_ = .040*math.exp(-((t-.19)/.13)**2)*(1.1 if abs(A[i]) > 1.7 else .5)
        q = Vector((c[0], c[1], 0))+u*(R_+cad_+fa[i]*(.004+.021*t**.6)); q.z = z-.05*t*max(0, math.cos(A[i]*3+1.)*.3+rng.normal()*.12) if r == NR-1 else z; row.append(bm.verts.new(q))
    ring.append(row)
for r in range(NR-1):
    for i in range(NS):
        j = (i+1) % NS; f_ = bm.faces.new((ring[r][i], ring[r+1][i], ring[r+1][j], ring[r][j]))
        for l, (a, b) in zip(f_.loops, ((i, r), (i, r+1), (i+1, r+1), (i+1, r))): l[uv].uv = (a/NS, .47*(1-b/(NR-1)))
        f_.material_index = 1
# el cuerpo del vestido usa el UV del torso, llevado a la mitad de arriba
for f_ in bm.faces:
    if f_.material_index != 1 or f_.verts[0] not in set():
        pass
for f_ in list(bm.faces)[:len(bm.faces)-(NR-1)*NS]:
    for l in f_.loops: q = l[uv].uv; l[uv].uv = (q.x/.77, .50+.5*min(1, max(0, (q.y-.55)/.45)))
bm.verts.index_update(); bm.normal_update(); bm.to_mesh(me2); nb = len(bm.verts)-NR*NS; anc = [[v.index for v in r] for r in ring]; bm.free()
ob = bpy.data.objects.new('vestido', me2); bpy.context.scene.collection.objects.link(ob); print('vestido', len(me2.vertices), 'cuerpo', nb)
# simulación
Pv = np.array([v.co for v in me2.vertices]); pin = np.zeros(len(Pv)); pin[:nb] = 1.0
zz = Pv[:nb, 2]; b2 = B['Spine2'][0][2]+.05; pin[:nb] = np.where(zz > b2, .97, np.where(zz > zc+.012, .30, 1.0)); pin[:nb] = np.where((zz > b2-.05) & (zz <= b2), .30+.67*(zz-b2+.05)/.05, pin[:nb])
for s in ('Left', 'Right'):
    a, b = B[s+'Arm'][0], B[s+'ForeArm'][0]; t = ((Pv[:nb]-a)@(b-a))/((b-a)@(b-a)); m = (t > .2) & (np.linalg.norm(Pv[:nb]-a-np.clip(t, 0, 1)[:, None]*(b-a), axis=1) < .11); pin[:nb][m] = np.maximum(np.clip(.95-(t[m]-.2)/.14, 0, 1), np.clip((t[m]-.90)/.03, 0, 1))
for i in anc[0]+anc[1]: pin[i] = 1
vg = ob.vertex_groups.new(name='pin')
for i, x in enumerate(pin):
    if x > 0: vg.add([i], float(x), 'REPLACE')
bpy.context.view_layer.objects.active = o; co = o.modifiers.new('choca', 'COLLISION'); o.collision.thickness_outer = .006; o.collision.cloth_friction = 12
cl = ob.modifiers.new('tela', 'CLOTH'); st = cl.settings; st.quality = 7; st.mass = .5; st.tension_stiffness = 18; st.compression_stiffness = 14; st.shear_stiffness = 6; st.bending_stiffness = .12; st.air_damping = 2; st.vertex_group_mass = 'pin'
cl.collision_settings.distance_min = .005; cl.collision_settings.use_self_collision = True; cl.collision_settings.self_distance_min = .004; cl.collision_settings.collision_quality = 3
sc = bpy.context.scene; sc.frame_start = 1; sc.frame_end = 60; cl.point_cache.frame_end = 60
import time; t0 = time.time()
for f in range(1, 61): sc.frame_set(f)
print('tela', round(time.time()-t0), 's'); dg = bpy.context.evaluated_depsgraph_get(); ev = ob.evaluated_get(dg); co2 = np.array([v.co for v in ev.data.vertices]); ob.modifiers.clear(); o.modifiers.remove(o.modifiers['choca']); me2.vertices.foreach_set('co', co2.astype(np.float32).ravel())
for p in me2.polygons: p.use_smooth = True
me2.update(); np.save(out.replace('.blend', '_anillos.npy'), np.array(anc)); bpy.ops.wm.save_as_mainfile(filepath=out); print('VESTIDO OK', co2.min(0), co2.max(0))
