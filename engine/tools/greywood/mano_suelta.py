"""La mano izquierda de la madre, suelta (del codo a los dedos, con sus huesos), para las misiones: sale de donde haga falta (acoso.gd).
python3 mano_suelta.py <engine>  → greywood/misiones/mano_ella.glb. Dedos hacia +Y, palma hacia +Z, origen en los nudillos."""
import bpy, sys, math
from mathutils import Matrix, Vector
EN = sys.argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=EN + '/greywood/madre/madre.glb')
ar = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
cu = bpy.data.objects['cuerpo']
for o in list(bpy.data.objects):
    if o not in (ar, cu): bpy.data.objects.remove(o)
ar.animation_data_clear()
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
ar.data.pose_position = 'REST'
bpy.context.view_layer.update()
P = 'mixamorig:Left'
vale = [b.name for b in ar.data.bones if b.name.startswith(P + 'Hand') or b.name.startswith(P + 'ForeArm')]
gi = {cu.vertex_groups[n].index for n in vale if n in cu.vertex_groups}
hb = lambda n: ar.matrix_world @ ar.data.bones[P + n].head_local
bpy.context.view_layer.objects.active = cu
import bmesh
bm = bmesh.new(); bm.from_mesh(cu.data); d = bm.verts.layers.deform.verify()
fu = [v for v in bm.verts if sum(w for g, w in v[d].items() if g in gi) < 0.6]
bmesh.ops.delete(bm, geom=fu, context='VERTS')
bm.to_mesh(cu.data); bm.free()
print('vertices', len(cu.data.vertices))
# ejes
k = (hb('HandIndex1') + hb('HandPinky1')) / 2
y = (hb('HandMiddle3') - hb('Hand')).normalized()
x = (hb('HandIndex1') - hb('HandPinky1')); x = (x - y * x.dot(y)).normalized()
z = x.cross(y)
# la palma: hacia donde queda el pulgar respecto al dorso
if (hb('HandThumb3') - k).dot(z) < 0: z = -z; x = -x
# en Blender: dedos +Z, palma −Y (en Godot +Y y +Z)
B = Matrix((x, -z, y)).to_4x4()
if B.to_3x3().determinant() < 0:
    x = -x; B = Matrix((x, -z, y)).to_4x4()
T = B @ Matrix.Translation(-k)
mw = ar.matrix_world.copy(); cw = cu.matrix_world.copy()
cu.parent = None
cu.data.transform(T @ cw); cu.matrix_world = Matrix.Identity(4)
ar.data.transform(T @ mw); ar.matrix_world = Matrix.Identity(4)
bpy.context.view_layer.objects.active = ar
bpy.ops.object.mode_set(mode='EDIT')
for b in list(ar.data.edit_bones):
    if b.name not in vale: ar.data.edit_bones.remove(b)
bpy.ops.object.mode_set(mode='OBJECT')
for g in list(cu.vertex_groups):
    if g.name not in vale: cu.vertex_groups.remove(g)
bpy.ops.object.select_all(action='DESELECT'); cu.select_set(True); bpy.context.view_layer.objects.active = cu
bpy.ops.object.vertex_group_normalize_all(lock_active=False)
cu.parent = ar
if not any(m.type == 'ARMATURE' for m in cu.modifiers): cu.modifiers.new('A', 'ARMATURE')
for m in cu.modifiers:
    if m.type == 'ARMATURE': m.object = ar
for n in ('Hand', 'HandThumb3', 'HandIndex3', 'HandMiddle3', 'HandPinky3', 'ForeArm'): print(n, [round(c, 3) for c in ar.data.bones[P + n].head_local])
ar.name = 'Mano'; cu.name = 'mano_ella'
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=EN + '/greywood/misiones/mano_ella.glb', export_format='GLB', export_image_format='NONE', export_animations=False, export_yup=True)
