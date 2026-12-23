"""Las manos de Evan, paso 4: el brazo derecho (espejo), el esqueleto y los pesos. Cada articulación lleva un hueso «Medio» que dobla la mitad (sin
él los nudillos se hunden al cerrar el puño) y el antebrazo reparte el giro de la mano. python3 montar.py b3.blend b4.blend"""
import bpy, bmesh, sys, numpy as np
from mathutils import Vector
ent, sal = sys.argv[-2:]; bpy.ops.wm.open_mainfile(filepath=ent); V = np.array; M = 'mixamorig:'; O = bpy.data.objects; rg = O['Human.rig']; z = np.load(ent.replace('.blend', '.npz')); sua = lambda x: np.clip(x, 0, 1)**2*(3-2*np.clip(x, 0, 1)); DE = ['Index', 'Middle', 'Ring', 'Pinky', 'Thumb']
def activa(o): bpy.ops.object.select_all(action='DESELECT'); o.hide_set(False); o.select_set(True); bpy.context.view_layer.objects.active = o
activa(rg); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); rg.animation_data_clear()
bpy.ops.object.mode_set(mode='EDIT'); eb = rg.data.edit_bones
quita = [b for b in eb if not any(k in b.name for k in ('Hips', 'Spine', 'Shoulder', 'Arm', 'Hand'))]; [eb.remove(b) for b in quita]
r = eb.new('Root'); r.head = (0, 0, 0); r.tail = (0, 0, .12); eb[M+'Hips'].parent = r
for b in list(eb):      # el derecho, espejo exacto del izquierdo
    if b.name.startswith(M+'Left'): d = eb[b.name.replace('Left', 'Right')]; d.head = b.head*Vector((-1, 1, 1)); d.tail = b.tail*Vector((-1, 1, 1)); d.roll = -b.roll
for s in ('Left', 'Right'):
    f, h = eb[M+s+'ForeArm'], eb[M+s+'Hand']; h.use_connect = False; eb[M+s+'Arm'].use_connect = False
    for i, t in ((1, .33), (2, .66)): e = eb.new(f'{M}{s}ForeArmTwist{i}'); e.head = f.head.lerp(h.head, t); e.tail = f.head.lerp(h.head, t+.2); e.roll = f.roll; e.parent = f
    for q in ['ForeArm', 'Hand']+[f'Hand{d}{j}' for d in DE for j in (1, 2, 3)]: o_ = eb[M+s+q]; e = eb.new(f'{M}{s}{q}Medio'); e.head = o_.head; e.tail = o_.head.lerp(o_.tail, .4); e.roll = o_.roll; e.parent = o_.parent
    e = eb.new('objeto_'+s); m = eb[f'{M}{s}HandMiddle1']; e.head = h.head.lerp(m.head, .8); e.tail = e.head+Vector((0, 0, .05)); e.parent = h
bpy.ops.object.mode_set(mode='OBJECT'); hu = [b.name for b in rg.data.bones]; I = {n: i for i, n in enumerate(hu)}; B = {n: V(rg.data.bones[n].head_local) for n in hu}; print('huesos', len(hu))
def pon(o, W):
    o.vertex_groups.clear(); a = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, a, 1); w[w < .01] = 0; assert (w.sum(1) > .3).all(), o.name; w /= w.sum(1, keepdims=True); g = {}
    for i in range(len(W)):
        for x, y in zip(a[i], w[i]):
            if y > 0:
                if x not in g: g[x] = o.vertex_groups.new(name=hu[x])
                g[x].add([i], float(y), 'REPLACE')
# ---------------------------------------------------------------- pesos de la mano: los de MakeHuman, limpios, alisados y con las medias articulaciones
o = O['brazo']; me = o.data; n = len(me.vertices); W = np.zeros((n, len(hu))); gn = {g.index: g.name for g in o.vertex_groups}
for v in me.vertices:
    for g in v.groups:
        k = I.get(gn[g.group])
        if k is not None and 'Left' in gn[g.group]: W[v.index, k] += g.weight
ug = o.vertex_groups['fingernails'].index; UN = {}
for i, d in enumerate(DE):
    q = [v.index for v in me.vertices if any(g.group == ug and g.weight > .5 for g in v.groups) and W[v.index, I[f'{M}LeftHand{d}3']] > .5]; UN['una_'+d] = V([me.vertices[j].normal[:] for j in q]).mean(0); UN['punta_'+d] = V([me.vertices[j].co[:] for j in q]).mean(0)
W /= W.sum(1, keepdims=True); E = V([e.vertices[:] for e in me.edges]); P = V([v.co[:] for v in me.vertices]); el, wr = B[M+'LeftForeArm'], B[M+'LeftHand']; eje = (wr-el)/np.linalg.norm(wr-el); LA = np.linalg.norm(wr-el)
gr = np.maximum(np.bincount(E.ravel(), minlength=n), 1)[:, None]
for _ in range(3): S = np.zeros_like(W); np.add.at(S, E[:, 0], W[E[:, 1]]); np.add.at(S, E[:, 1], W[E[:, 0]]); W = W*.5+S/gr*.5
def medio(W, a, b, m, k=1.):      # lo que comparten dos huesos pasa al de en medio
    c = np.minimum(W[:, I[a]], W[:, I[b]])*k; W[:, I[a]] -= c; W[:, I[b]] -= c; W[:, I[m]] += 2*c
L = M+'Left'
for d in DE:
    medio(W, L+f'Hand{d}2', L+f'Hand{d}3', L+f'Hand{d}3Medio', .85); medio(W, L+f'Hand{d}1', L+f'Hand{d}2', L+f'Hand{d}2Medio', .85); medio(W, L+'Hand', L+f'Hand{d}1', L+f'Hand{d}1Medio', .85)
t = (P-el)@eje/LA; fa = W[:, I[L+'ForeArm']]+W[:, I[L+'Arm']]; W[:, I[L+'ForeArm']] = W[:, I[L+'Arm']] = 0; k = sua((t-.80)/.2); W[:, I[L+'ForeArmTwist2']] += fa*k; W[:, I[L+'ForeArmTwist1']] += fa*(1-k); medio(W, L+'Hand', L+'ForeArmTwist2', L+'HandMedio', .9); pon(o, W)
# ---------------------------------------------------------------- pesos de la manga: el puño gira con la muñeca; el codo dobla repartido
mg = O['manga']; S = int(z['S']); P2 = V([v.co[:] for v in mg.data.vertices]); nr = len(P2)//S; c = P2.reshape(nr, S, 3).mean(1); t = np.repeat((c-el)@eje, S); W2 = np.zeros((len(P2), len(hu))); q = lambda n: I[L+n]
co = sua((.045-t)/.09); W2[:, q('Arm')] = co; f = 1-co; u = t/LA; a = sua((u-.28)/.3); b = sua((u-.62)/.3); W2[:, q('ForeArm')] = f*(1-a); W2[:, q('ForeArmTwist1')] = f*a*(1-b); W2[:, q('ForeArmTwist2')] = f*b; medio(W2, L+'Arm', L+'ForeArm', L+'ForeArmMedio', .9); pon(mg, W2)
# ---------------------------------------------------------------- el derecho
for x in (o, mg):
    y = x.copy(); y.data = x.data.copy(); y.name = x.name+'_der'; bpy.context.scene.collection.objects.link(y); bm = bmesh.new(); bm.from_mesh(y.data)
    for v in bm.verts: v.co.x *= -1
    bmesh.ops.reverse_faces(bm, faces=bm.faces); bm.to_mesh(y.data); bm.free()
    for g in y.vertex_groups: g.name = g.name.replace('Left', 'Right')
    for w_ in (x, y): w_.parent = rg; m = w_.modifiers.new('esq', 'ARMATURE'); m.object = rg
    if x == o: x.name = 'brazo_izq'
    else: x.name = 'manga_izq'
for x in list(O):
    if x.type == 'MESH' and x.name.split('_')[0] not in ('brazo', 'manga'): O.remove(x)
for x in O:
    if x.type == 'MESH': x.data.shade_smooth(); print(x.name, len(x.data.polygons)*2)
np.savez(sal.replace('.blend', '.npz'), **{k_: z[k_] for k_ in z.files}, **UN); bpy.ops.wm.save_as_mainfile(filepath=sal); print('MONTAR OK')
