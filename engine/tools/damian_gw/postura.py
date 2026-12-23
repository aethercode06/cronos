"""Damian, paso 2: medidas de la imagen. Cabeza algo más grande (como en referencia.jpg), 1,89 m descalzo + 3,5 cm de tacón,
piernas abiertas; queda en postura de «A» (brazos a 45°, la de unir la ropa al esqueleto) y guarda los giros que la llevan a la de la imagen.
   python3 postura.py <cuerpo.blend> <salida.blend>"""
import bpy, sys, math, json, numpy as np
from mathutils import Vector, Matrix, Euler
src, out = sys.argv[1:3]; bpy.ops.wm.open_mainfile(filepath=src); sc = bpy.context.scene
hu = bpy.data.objects['Human']; rig = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); ojos = next(o for o in bpy.data.objects if o.type == 'MESH' and o is not hu)
# las formas de MakeHuman, fijas; fuera las piezas de ayuda
for o in (hu, ojos):
    bpy.context.view_layer.objects.active = o
    if o.data.shape_keys: o.shape_key_add(name='todo', from_mix=True); [o.shape_key_remove(k) for k in list(o.data.shape_keys.key_blocks)[:-1]]; o.shape_key_remove(o.data.shape_keys.key_blocks[0])
    for m in [m for m in o.modifiers if m.type == 'MASK']: bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.modifier_apply(modifier=m.name)
def cabeza(o, k, c):                                                        # escala suave de la cabeza alrededor de la nuca
    g = {x.index: x.name for x in o.vertex_groups}
    for v in o.data.vertices:
        w = 1. if o is ojos else min(1., sum(q.weight*(1. if g[q.group].endswith('Head') else .35 if g[q.group].endswith('Neck') else 0) for q in v.groups)); v.co = v.co+(v.co-c)*(k-1)*w
nk = rig.data.bones['mixamorig:Head'].head_local.copy(); K = 1.16; cabeza(hu, K, nk); cabeza(ojos, K, nk)
for o in (hu, ojos): o.data.update()
z0 = min(v.co.z for v in hu.data.vertices); z1 = max(v.co.z for v in hu.data.vertices); s = 1.86/(z1-z0); M = Matrix.Translation((0, 0, .035))@Matrix.Scale(s, 4)@Matrix.Translation((0, 0, -z0))
for o in (hu, ojos): o.parent = None; o.matrix_world.identity(); o.data.transform(M)
rig.matrix_world.identity(); rig.data.transform(M)
# hombros caídos y brazos un poco más largos, como en la imagen
paso = lambda a, b, x: (lambda t: t*t*(3-2*t))(min(1., max(0., (x-a)/(b-a))))
g = {x.index: x.name.replace('mixamorig:', '') for x in hu.vertex_groups}; BAJA = .055; MET = .036; SEP = {s: rig.data.bones['mixamorig:'+s+'Arm'].head_local.copy() for s in ('Left', 'Right')}; LAR = 1.07
es_brazo = lambda n: any(n.endswith(q) for q in ('Arm', 'ForeArm', 'Hand')) or 'Hand' in n
for v in hu.data.vertices:
    b = min(1., sum(q.weight for q in v.groups if es_brazo(g[q.group]))); cz = min(1., sum(q.weight for q in v.groups if g[q.group].endswith('Head'))); c = SEP['Left' if v.co.x > 0 else 'Right']; v.co = v.co+(v.co-c)*(LAR-1)*b; h = max(b, paso(.045, .17, abs(v.co.x))*paso(1.33, 1.50, v.co.z)*(1-cz)); v.co.z -= BAJA*h; v.co.x -= math.copysign(MET, v.co.x)*h
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
for b in rig.data.edit_bones: b.use_connect = False
co = {b.name: (b.head.copy(), b.tail.copy()) for b in rig.data.edit_bones}
for b in rig.data.edit_bones:
    n = b.name.replace('mixamorig:', ''); s_ = 'Left' if n.startswith('Left') else 'Right'; dl = Vector((-MET if s_ == 'Left' else MET, 0, -BAJA))
    if es_brazo(n): f = lambda p: SEP[s_]+(p-SEP[s_])*LAR+dl; b.head, b.tail = f(co[b.name][0]), f(co[b.name][1])
    elif n.endswith('Shoulder'): b.tail = SEP[s_]+dl
bpy.ops.object.mode_set(mode='OBJECT')
# manos a la medida de la imagen (salían un 30 % grandes): encogen desde la muñeca, malla y huesos
KM = .86; MU = {s_: rig.data.bones['mixamorig:'+s_+'Hand'].head_local.copy() for s_ in ('Left', 'Right')}
for v in hu.data.vertices:
    m = min(1., sum(q.weight for q in v.groups if 'Hand' in g[q.group]))
    if m > 0: c = MU['Left' if v.co.x > 0 else 'Right']; v.co = c+(v.co-c)*(1+(KM-1)*m)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
for b in rig.data.edit_bones:
    n = b.name.replace('mixamorig:', '')
    if 'Hand' in n: c = MU['Left' if n.startswith('Left') else 'Right']; h, t = b.head.copy(), b.tail.copy(); b.head, b.tail = c+(h-c)*KM, c+(t-c)*KM
bpy.ops.object.mode_set(mode='OBJECT')
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT'); hb = rig.data.edit_bones['mixamorig:Head']; hb.tail = hb.head+(hb.tail-hb.head)*K; bpy.ops.object.mode_set(mode='OBJECT')
for o in (hu, ojos):
    for m in [m for m in o.modifiers if m.type == 'ARMATURE']: m.object = rig
B = {b.name.replace('mixamorig:', ''): b for b in rig.data.bones}
for k in ('LeftArm', 'LeftForeArm', 'LeftHand', 'LeftUpLeg', 'LeftLeg', 'LeftFoot', 'Neck', 'Head', 'Hips', 'Spine', 'Spine1', 'Spine2'): print(k, [round(x, 3) for x in B[k].head_local], [round(x, 3) for x in B[k].tail_local])
bpy.ops.wm.save_as_mainfile(filepath=out); print('POSTURA OK', s)
