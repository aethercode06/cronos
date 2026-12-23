"""Las armas de Damian, sueltas: cada una con el origen en el mango (donde cierra el puño derecho), +Y (Godot) a lo largo del arma y +Z
hacia el filo; así se cuelgan tal cual del hueso «arma_Right». python3 armas.py <carpeta con los glb> <carpeta de salida>"""
import bpy, sys, os, numpy as np
from mathutils import Matrix, Vector
ent, sal = sys.argv[1:3]
# nombre: (archivo, centro del mango, hacia la punta, hacia el filo)
A = {'hacha': ('w_hacha_vieja', (0, 0, .22), (0, 0, 1), (-1, 0, 0)), 'machete': ('w_machete', (.004, 0, .035), (0, 0, 1), (1, 0, 0)), 'motosierra': ('w_motosierra_vintage', (-.022, .012, .115), (0, 0, 1), (1, 0, 0))}
for n, (f, o, ar, fi) in A.items():
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f'{ent}/{f}.glb'); ob = [x for x in bpy.data.objects if x.type == 'MESH']
    y, z = Vector(ar), Vector(fi); x = y.cross(z); R = Matrix((x, -z, y)).to_4x4(); M = R@Matrix.Translation(-Vector(o))      # Blender: Z = arma, −Y = filo → Godot: +Y, +Z
    for q in ob: q.data = q.data.copy(); q.data.transform(M@q.matrix_world); q.parent = None; q.matrix_world.identity()
    for q in list(bpy.data.objects):
        if q not in ob: bpy.data.objects.remove(q)
    bpy.ops.object.select_all(action='DESELECT'); [q.select_set(True) for q in ob]; bpy.context.view_layer.objects.active = ob[0]; bpy.ops.object.join() if len(ob) > 1 else None; ob[0].name = n
    bpy.ops.export_scene.gltf(filepath=f'{sal}/arma_{n}.glb', export_format='GLB', export_yup=True, export_image_format='JPEG', export_image_quality=88); print('ARMA', n, os.path.getsize(f'{sal}/arma_{n}.glb')//1024, 'KB')
