"""Damian, paso 6a: foto de frente de la cara del modelo, para buscarle los mismos puntos que a la imagen (MediaPipe, ajuste/lm.py)."""
import bpy, sys, math
src, png = sys.argv[1:3]; bpy.ops.wm.open_mainfile(filepath=src); sc = bpy.context.scene
for o in bpy.data.objects: o.hide_render = not (o.type == 'MESH' and o.name.startswith('Human'))
sc.render.engine = 'CYCLES'; sc.cycles.samples = 12; cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = 'ORTHO'; cam.data.ortho_scale = .36; cam.location = (0, -3, 1.74); cam.rotation_euler = (math.pi/2, 0, 0)
l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); l.data.energy = 3; l.rotation_euler = (1.1, 0, .4); sc.collection.objects.link(l); sc.world = bpy.data.worlds.new('w2'); sc.world.use_nodes = True; sc.world.node_tree.nodes['Background'].inputs[0].default_value = (.5, .5, .5, 1)
sc.render.resolution_x = sc.render.resolution_y = 1024; sc.view_settings.view_transform = 'Standard'; sc.render.filepath = png; bpy.ops.render.render(write_still=True)
