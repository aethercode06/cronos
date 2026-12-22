"""python3 exporta.py <montado.blend> <madre.glb>  (sin texturas: los materiales se ponen en Godot por nombre)"""
import bpy, sys, os
bpy.ops.wm.open_mainfile(filepath=sys.argv[1])
for m in bpy.data.materials: m.use_nodes = True; nt = m.node_tree; [nt.nodes.remove(n) for n in list(nt.nodes) if n.type not in ('BSDF_PRINCIPLED', 'OUTPUT_MATERIAL')]
o = bpy.data.objects['pelo'].data; o.color_attributes.active_color_index = 0; o.color_attributes.render_color_index = 0
bpy.context.scene.render.fps = 30; bpy.context.scene.render.fps_base = 1.0      # las claves van a 30 por segundo (a 24 todo iba lento)
for k in bpy.data.objects['cabeza'].data.shape_keys.key_blocks: k.value = 0
bpy.ops.export_scene.gltf(filepath=sys.argv[2], export_format='GLB', export_animations=True, export_animation_mode='ACTIONS', export_force_sampling=True, export_morph=True, export_morph_normal=True, export_morph_tangent=False, export_vertex_color='ACTIVE', export_attributes=False, export_skins=True, export_def_bones=False, export_yup=True, export_tangents=False, export_influence_nb=4)
print('GLB OK', os.path.getsize(sys.argv[2])//1024, 'KB')
