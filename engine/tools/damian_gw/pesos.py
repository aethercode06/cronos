"""Damian, paso 4: une cada prenda al esqueleto, le da su sitio en las dos texturas de ropa, aligera las botas y quita el cuerpo tapado.
   python3 pesos.py <ropa.blend> <salida.blend>"""
import bpy, bmesh, sys, os, math, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from comun import *
src, out = sys.argv[1:3]; bpy.ops.wm.open_mainfile(filepath=src); hu = bpy.data.objects['Human']; rig = rig_(); O = bpy.data.objects
paso = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((np.asarray(x, float)-a)/(b-a), 0, 1)); B = {b.name.replace('mixamorig:', ''): (np.array(b.head_local), np.array(b.tail_local)) for b in rig.data.bones}
def pon(o, W):
    s = sum(W.values()); o.vertex_groups.clear()
    for k, w in W.items():
        g = o.vertex_groups.new(name='mixamorig:'+k)
        for i in np.flatnonzero(w/s > .002): g.add([int(i)], float(w[i]/s[i]), 'REPLACE')
    for m in list(o.modifiers): o.modifiers.remove(m)
    m = o.modifiers.new('esq', 'ARMATURE'); m.object = rig
def tronco(Z):
    e = [('Hips', 1.17), ('Spine', 1.28), ('Spine1', 1.42), ('Spine2', 9)]; W = {}; ant = np.zeros_like(Z)
    for k, z in e: c = paso(z+.05, z-.05, Z) if z < 9 else np.ones_like(Z); W[k] = np.clip(c-ant, 0, 1); ant = np.maximum(ant, c)
    return W
def tr(s, k, P): a, b = B[s+k]; return ((P-a)@(b-a))/((b-a)@(b-a))
def dist(s, P):
    a, b = B[s+'Arm']; t = np.clip(tr(s, 'Arm', P), 0, 1)[:, None]; return np.linalg.norm(P-a-t*(b-a), axis=1)
for o in [o for o in O if o.type == 'MESH' and o is not hu and '.' not in o.name]:
    P = np.array([v.co for v in o.data.vertices]); n = o.name; X, Y, Z = P.T
    if n in ('abrigo', 'camisa', 'delantal') or n[:4] in ('sola', 'tapa'):
        W = tronco(Z)
        if n == 'abrigo' or n[:4] == 'sola':
            for s, l in (('Left', 1), ('Right', -1)): k = .55*paso(.09, .19, X*l)*paso(1.36, 1.46, Z); W = {q: w*(1-k) for q, w in W.items()}; W[s+'Shoulder'] = k
    elif n == 'cuello': W = tronco(Z); k = .35*paso(1.58, 1.64, Z); W = {q: w*(1-k) for q, w in W.items()}; W['Neck'] = k
    elif n == 'esclavina':
        W = tronco(Z); T = 0
        for s, l in (('Left', 1), ('Right', -1)):
            h = paso(.07, .17, X*l); a = paso(-.10, .30, tr(s, 'Arm', P))*(X*l > 0)*paso(.20, .10, dist(s, P)); W = {q: w*(1-h*.8)*(1-a) for q, w in W.items()}; W[s+'Shoulder'] = h*.8*(1-a); W[s+'Arm'] = a
    elif n[:5] == 'manga': s = n[6:]; t = tr(s, 'Arm', P); f = paso(.86, 1.14, t); h = .5*paso(.16, -.10, t); W = {s+'Shoulder': h*(1-f), s+'Arm': (1-h)*(1-f), s+'ForeArm': f}
    elif n[:7] == 'pernera': s = n[8:]; h = paso(.90, 1.02, Z); c = paso(.63, .50, Z); W = {'Hips': h, s+'UpLeg': (1-h)*(1-c), s+'Leg': (1-h)*c}
    elif n[:4] == 'bota': s = n[5:]; f = paso(.17, .09, Z); d = paso(-.175, -.215, Y)*f; W = {s+'Leg': 1-f, s+'Foot': f-d, s+'ToeBase': d}
    else: continue
    pon(o, {k: w for k, w in W.items() if np.any(w > 0)})
# botas ligeras y con reparto de textura
for n in ('bota_Left', 'bota_Right'):
    o = O[n]; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; m = o.modifiers.new('d', 'DECIMATE'); m.ratio = 1700/(2*len(o.data.polygons)) if len(o.data.polygons[0].vertices) == 4 else 1700/len(o.data.polygons); bpy.ops.object.modifier_move_to_index(modifier='d', index=0); bpy.ops.object.modifier_apply(modifier='d')
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.uv.smart_project(angle_limit=1.2, island_margin=.01, area_weight=.4); bpy.ops.object.mode_set(mode='OBJECT'); print(n, len(o.data.polygons))
SITIO = {'abrigo': ('A', 0, 0, .78, .56), 'manga_Left': ('A', .787, 0, .998, .28), 'manga_Right': ('A', .787, .286, .998, .56), 'esclavina': ('A', 0, .568, .78, .755), 'cuello': ('A', 0, .763, .42, .85), 'solapa_der': ('A', .43, .763, .51, .93), 'solapa_izq': ('A', .52, .763, .60, .93), 'tapa_der': ('A', .61, .763, .67, .82), 'tapa_izq': ('A', .68, .763, .74, .82),
 'delantal': ('B', 0, 0, .52, .48), 'camisa': ('B', 0, .487, .40, .72), 'pernera_Left': ('B', .527, 0, .76, .28), 'pernera_Right': ('B', .767, 0, .998, .28), 'bota_Left': ('B', .527, .287, .76, .72), 'bota_Right': ('B', .767, .287, .998, .72)}
for n, (t, u0, v0, u1, v1) in SITIO.items():
    d = O[n].data; q = np.empty(len(d.loops)*2, np.float32); d.uv_layers.active.data.foreach_get('uv', q); q = q.reshape(-1, 2); q = (q-q.min(0))/(q.max(0)-q.min(0)); m_ = .002; q = np.array([u0+m_, v0+m_])+q*np.array([u1-u0-2*m_, v1-v0-2*m_]); d.uv_layers.active.data.foreach_set('uv', q.astype(np.float32).ravel()); d.uv_layers.active.name = 'UVMap'; O[n]['hoja'] = t
# del cuerpo se queda lo que se ve: cabeza, cuello y manos
gn = [g.name.replace('mixamorig:', '') for g in hu.vertex_groups]; ver = np.zeros(len(hu.data.vertices), bool)
for v in hu.data.vertices:
    w = {gn[g.group]: g.weight for g in v.groups}; m = sum(x for k, x in w.items() if 'Hand' in k); f = 0
    for s in ('Left', 'Right'):
        if w.get(s+'ForeArm', 0) > .3: f = max(f, float(tr(s, 'ForeArm', np.array(v.co)[None])[0]))
    ver[v.index] = m > .02 or f > .78 or (v.co.z > 1.43 and abs(v.co.x) < (9 if v.co.z > 1.645 else .10 if v.co.z > 1.60 else .072 if v.co.z > 1.555 else .052) and (v.co.z > 1.55 or v.co.y < -.05))
bm = bmesh.new(); bm.from_mesh(hu.data); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not ver[v.index]], context='VERTS'); bm.to_mesh(hu.data); bm.free(); print('cuerpo', len(hu.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=out); print('PESOS OK')
