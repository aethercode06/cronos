# Brazos más realistas para Zarek: la malla de «First Person arms» (bumstrum, CC-BY: chaqueta negra y guantes sin
# dedos) puesta sobre el esqueleto de «FPS Tomahawk Animation» (ImageParSeconde, CC-BY), para que la muevan las
# animaciones de animador del hacha y todo lo demás que ya funciona (linterna, armas).
# Cómo: se pone el esqueleto de bumstrum en la pose de reposo del del hacha (cada hueso apuntando igual, la mano
# girada con la misma línea de nudillos), se aplica a la malla, y sus grupos de vértices se renombran a los huesos
# del hacha.
# Uso: python3 brazos_reales.py -- a_tomahawk.glb b_bum2.glb salida.glb [ver=/tmp/carpeta]
import bpy, sys, os, math
from mathutils import Vector, Matrix, Quaternion
a = sys.argv[sys.argv.index('--') + 1:]
src_t, src_b, salida = a[0], a[1], a[2]
P = dict(x.split('=', 1) for x in a[3:])
bpy.ops.wm.read_factory_settings(use_empty=True)

def importar(f):
    antes = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f)
    nuevos = [o for o in bpy.data.objects if o not in antes]
    for o in list(nuevos):
        if o.name.startswith('Icosphere'):
            bpy.data.objects.remove(o); nuevos.remove(o)
    return nuevos
NT = importar(src_t)
AT = [o for o in NT if o.type == 'ARMATURE'][0]
NB = importar(src_b)
AB = [o for o in NB if o.type == 'ARMATURE'][0]
MB = max([o for o in NB if o.type == 'MESH'], key=lambda o: len(o.data.vertices))
for o in (AT, AB):
    if o.animation_data:
        o.animation_data.action = None
    for pb in o.pose.bones:
        pb.matrix_basis = Matrix()
bpy.context.view_layer.update()

def tb(prefijo):
    for b in AT.data.bones:
        if b.name.startswith(prefijo) and 'scaleComp' not in b.name:
            return b.name
    raise KeyError(prefijo)
def bb(nombre):
    for b in AB.data.bones:
        if b.name.startswith(nombre + '_'):
            return b.name
    return None
MAPA = {}
for L in 'LR':
    MAPA[bb(f'{L}_arm')] = tb(f'UpperArm_{L}')
    MAPA[bb(f'{L}_elbow')] = tb(f'LowerArm_{L}')
    MAPA[bb(f'{L}_wrist')] = tb(f'Hand_{L}')
    if bb(f'{L}_palm'):
        MAPA[bb(f'{L}_palm')] = tb(f'Hand_{L}')
    for b_, t_ in (('thumb', 'Thumb'), ('point', 'Index'), ('middle', 'Middle'), ('ring', 'Ring'), ('pink', 'Little')):
        for i, seg in ((1, 'Proximal'), (2, 'Intermediate'), (3, 'Distal'), (4, 'Distal')):
            n = bb(f'{L}_{b_}{i}')
            if n:
                MAPA[n] = tb(f'{t_}_{seg}_{L}')
if bb('chest'):
    MAPA[bb('chest')] = tb('pec')
print('MAPA', len(MAPA))

WT = AT.matrix_world
WB = AB.matrix_world
def t_head(n): return WT @ AT.data.bones[n].head_local
def t_tail(n): return WT @ AT.data.bones[n].tail_local
def t_pos(n): return WT @ AT.pose.bones[n].head
# --- escala y sitio: el largo del brazo (hombro → muñeca) igual en los dos
def largo_t(L): return (t_head(tb(f'Hand_{L}')) - t_head(tb(f'UpperArm_{L}'))).length
def largo_b(L): return ((WB @ AB.data.bones[bb(f'{L}_wrist')].head_local) - (WB @ AB.data.bones[bb(f'{L}_arm')].head_local)).length
k = (largo_t('L') + largo_t('R')) / (largo_b('L') + largo_b('R'))
AB.scale = AB.scale * k
bpy.context.view_layer.update()
WB = AB.matrix_world
print('ESCALA', k)

# --- pose: cada hueso de bumstrum apunta como su par del hacha (en reposo); la muñeca, además, con la misma
# línea de nudillos (del meñique al índice)
def nudillos_t(L):
    return (t_head(tb(f'Index_Proximal_{L}')) - t_head(tb(f'Little_Proximal_{L}'))).normalized()
def orden(b):
    d = 0
    while b.parent:
        d += 1; b = b.parent
    return d
bpy.context.view_layer.objects.active = AB
bpy.ops.object.mode_set(mode='POSE')
for b in sorted(AB.pose.bones, key=lambda p: orden(p.bone)):
    if b.name not in MAPA or b.name.split('_')[1].startswith(('palm',)) or b.name.split('_')[1][-1:] == '4':
        continue
    t = MAPA[b.name]
    bpy.context.view_layer.update()
    mw = WB @ b.matrix
    cab = mw.to_translation()
    dir_b = (mw.to_3x3() @ Vector((0, 1, 0))).normalized()
    dir_t = (t_tail(t) - t_head(t)).normalized()
    R = dir_b.rotation_difference(dir_t).to_matrix()
    if b.name.split('_')[1].startswith('wrist'):
        L = b.name[0]
        # la línea de nudillos de bumstrum tras girar
        bpy.context.view_layer.update()
        nb = ((WB @ AB.pose.bones[bb(f'{L}_point1')].head) - (WB @ AB.pose.bones[bb(f'{L}_pink1')].head)).normalized()
        nb = R @ nb
        nt = nudillos_t(L)
        # girar alrededor de la dirección del hueso para alinear las dos líneas
        ax = dir_t
        a1 = (nb - ax * nb.dot(ax)).normalized(); a2 = (nt - ax * nt.dot(ax)).normalized()
        ang = math.atan2(a1.cross(a2).dot(ax), a1.dot(a2))
        R = Matrix.Rotation(ang, 3, ax) @ R
    nueva = Matrix.Translation(cab) @ (R @ mw.to_3x3()).to_4x4()
    # los hombros en el mismo sitio
    if b.name.split('_')[1].startswith('arm'):
        nueva.translation = t_head(t)
    b.matrix = WB.inverted() @ nueva
bpy.ops.object.mode_set(mode='OBJECT')
bpy.context.view_layer.update()
# --- aplicar la pose a la malla y pasarla al esqueleto del hacha
bpy.context.view_layer.objects.active = MB
MB.select_set(True)
for m in MB.modifiers:
    if m.type == 'ARMATURE':
        bpy.ops.object.modifier_apply(modifier=m.name)
mw = MB.matrix_world.copy()
MB.parent = None
MB.matrix_world = mw
bpy.ops.object.select_all(action='DESELECT')
MB.select_set(True)
bpy.context.view_layer.objects.active = MB
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
# grupos de vértices renombrados (los que caen en el mismo hueso se suman)
for g in list(MB.vertex_groups):
    if g.name in MAPA:
        dst = MAPA[g.name]
        if dst in MB.vertex_groups and MB.vertex_groups[dst] != g:
            d = MB.vertex_groups[dst]
            for v in MB.data.vertices:
                for e in v.groups:
                    if e.group == g.index:
                        d.add([v.index], e.weight, 'ADD')
            MB.vertex_groups.remove(g)
        else:
            g.name = dst
# al esqueleto del hacha (su malla de brazos se quita; el hacha se queda)
for o in NT:
    if o.type == 'MESH' and o.name == 'Object_8':
        bpy.data.objects.remove(o)
for o in NB:
    if o != MB and o.name in bpy.data.objects:
        bpy.data.objects.remove(o)
# el espacio del esqueleto: la malla en coordenadas del mundo pasa a hija del esqueleto sin moverse
MB.parent = AT
MB.matrix_parent_inverse = AT.matrix_world.inverted()
mod = MB.modifiers.new('arm', 'ARMATURE'); mod.object = AT
MB.name = 'BrazosReales'
print('VERTICES', len(MB.data.vertices), 'GRUPOS', len(MB.vertex_groups))
ver = P.get('ver')
if ver:
    os.makedirs(ver, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'; sc.display.shading.light = 'STUDIO'; sc.display.shading.color_type = 'TEXTURE'
    sc.render.resolution_x = 585; sc.render.resolution_y = 270
    w = bpy.data.worlds.new('w'); sc.world = w; w.color = (0.25, 0.25, 0.27)
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.sensor_fit = 'HORIZONTAL'; cam.data.angle = math.radians(82); cam.data.clip_start = 0.01
    ojo = Vector((0, 0.45, 1.42)); z = -Vector((0, -1, 0)); up = Vector((0, 0, 1)); x = up.cross(z).normalized(); y = z.cross(x)
    M = Matrix((x, y, z)).transposed().to_4x4(); M.translation = ojo; cam.matrix_world = M
    if not AT.animation_data:
        AT.animation_data_create()
    for nombre in ('Tomahawk_IDLE', 'Tomahawk_ATK1(hit)'):
        act = bpy.data.actions[nombre]
        AT.animation_data.action = act
        try: AT.animation_data.action_slot = act.slots[0]
        except Exception: pass
        a0, a1 = act.frame_range
        for i, fr in enumerate((a0, a0 + (a1 - a0) * 0.35)):
            sc.frame_set(int(fr))
            sc.render.filepath = f'{ver}/{nombre}_{i}.png'
            bpy.ops.render.render(write_still=True)
    AT.animation_data.action = None
    for pb in AT.pose.bones:
        pb.matrix_basis = Matrix()
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=salida, export_format='GLB', export_animations=False, export_yup=True)
print('EXPORTADO', salida)
