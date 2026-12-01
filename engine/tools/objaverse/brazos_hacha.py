# Brazos con animaciones de animador («FPS Tomahawk Animation», ImageParSeconde, CC-BY) preparados para Zarek:
# más polígonos (subdivisión: codos y dedos redondos), manga de chaqueta desde la muñeca hasta el hombro (tela de
# ambientCG) y el hacha también suelta para dejarla en el suelo.
# Uso: python3 brazos_hacha.py -- a_tomahawk.glb tela_dir salida_brazos.glb salida_hacha.glb
import bpy, sys, os
a = sys.argv[sys.argv.index('--') + 1:]
src, tela, out_b, out_h = a[0], a[1], a[2], a[3]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
for o in list(bpy.data.objects):
    if o.name.startswith('Icosphere'):
        bpy.data.objects.remove(o)
brazos = bpy.data.objects['Object_8']
hacha = bpy.data.objects['Object_10']
# --- más polígonos (los grupos de vértices y las UV se conservan)
bpy.context.view_layer.objects.active = brazos
sub = brazos.modifiers.new('sub', 'SUBSURF')
sub.levels = 2; sub.render_levels = 2
while brazos.modifiers[0].name != 'sub':
    bpy.ops.object.modifier_move_up(modifier='sub')
bpy.ops.object.modifier_apply(modifier='sub')
print('VERTICES', len(brazos.data.vertices))
# --- la manga: todo lo que está del lado del codo pasada la muñeca (en la pose de reposo), igual en los dos brazos
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
def hueso_w(prefijo):
    for bn in arm.data.bones:
        if bn.name.startswith(prefijo) and 'scaleComp' not in bn.name:
            return arm.matrix_world @ bn.head_local
    raise KeyError(prefijo)
lados = {}
for L in 'LR':
    w = hueso_w('Hand_' + L); e = hueso_w('LowerArm_' + L)
    lados[L] = (w, (e - w).normalized(), (e - w).length)
MW = brazos.matrix_world
manga_v = []
for v in brazos.data.vertices:
    p = MW @ v.co
    L = 'L' if (p - lados['L'][0]).length < (p - lados['R'][0]).length else 'R'
    w, d, largo = lados[L]
    manga_v.append((p - w).dot(d) > largo * float(os.environ.get('PUNO', '0.1')))
mat_m = bpy.data.materials.new('Manga')
mat_m.use_nodes = True
nt = mat_m.node_tree
bsdf = nt.nodes['Principled BSDF']
def img(nombre, color=True):
    im = bpy.data.images.load(os.path.join(tela, nombre))
    if not color:
        im.colorspace_settings.name = 'Non-Color'
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = im
    return t
uv = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping')
mp.inputs['Scale'].default_value = (5, 5, 5)
nt.links.new(uv.outputs['UV'], mp.inputs['Vector'])
tc = img('color.jpg'); tr = img('rough.jpg', False); tn = img('normal.jpg', False)
for t in (tc, tr, tn):
    nt.links.new(mp.outputs['Vector'], t.inputs['Vector'])
# chaqueta oscura y gastada
mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
mix.inputs['Factor'].default_value = 1.0
mix.inputs['B'].default_value = (0.42, 0.4, 0.38, 1)
nt.links.new(tc.outputs['Color'], mix.inputs['A'])
nt.links.new(mix.outputs['Result'], bsdf.inputs['Base Color'])
nt.links.new(tr.outputs['Color'], bsdf.inputs['Roughness'])
nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tn.outputs['Color'], nm.inputs['Color'])
nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
brazos.data.materials.append(mat_m)
im_idx = len(brazos.data.materials) - 1
n_m = 0
for p in brazos.data.polygons:
    if sum(manga_v[i] for i in p.vertices) >= len(p.vertices) - 1:
        p.material_index = im_idx; n_m += 1
print('CARAS MANGA', n_m, 'de', len(brazos.data.polygons))
# la piel: algo menos de brillo
for m in brazos.data.materials:
    if m.name != 'Manga' and m.use_nodes:
        b = m.node_tree.nodes.get('Principled BSDF')
        if b:
            b.inputs['Roughness'].default_value = 0.6
# --- el hacha suelta (para el suelo): la malla tal cual, sin esqueleto
bpy.ops.object.select_all(action='DESELECT')
h2 = hacha.copy(); h2.data = hacha.data.copy(); bpy.context.collection.objects.link(h2)
for m in list(h2.modifiers):
    h2.modifiers.remove(m)
h2.parent = None; h2.matrix_world = hacha.matrix_world.copy()
h2.vertex_groups.clear()
h2.select_set(True); bpy.context.view_layer.objects.active = h2
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
from mathutils import Vector
pts = [v.co for v in h2.data.vertices]
mn = Vector(map(min, *pts)); mx = Vector(map(max, *pts))
k = 0.45 / max(mx - mn)   # un hacha de mano de 45 cm
for v in h2.data.vertices:
    v.co = (v.co - (mn + mx) / 2) * k
print('HACHA', tuple(round(x, 3) for x in (mx - mn) * k))
bpy.ops.export_scene.gltf(filepath=out_h, export_format='GLB', use_selection=True, export_animations=False)
bpy.data.objects.remove(h2)
# --- los brazos con todas las animaciones
bpy.ops.object.select_all(action='SELECT')
# sin animaciones: el exportador de Blender estropeaba las del brazo derecho; en el juego las animaciones salen del
# original (brazos_hacha_anim.glb) y de aquí solo la malla con la manga
bpy.ops.export_scene.gltf(filepath=out_b, export_format='GLB', export_animations=False, export_yup=True)
print('EXPORTADO', out_b, out_h)
