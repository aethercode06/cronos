"""Cucaracha y mosca para greywood/rastros.gd, modeladas en Blender (cuerpo, élitros, cabeza, patas y antenas).
Uso: python3 cucaracha.py <carpeta de salida>. Miran a −Y en Blender (+Z en Godot), a tamaño real."""
import bpy, math, sys
from mathutils import Vector
SAL = sys.argv[1]
def limpiar():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n, c, r):
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r
    return m
def bola(p, s, m, seg=10, an=6):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=an, location=p); o = bpy.context.object; o.scale = s
    bpy.ops.object.transform_apply(scale=True); o.data.materials.append(m); bpy.ops.object.shade_smooth(); return o
def tubo(pts, r, m):
    cu = bpy.data.curves.new("c", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = 0
    sp = cu.splines.new("POLY"); sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts): sp.points[i].co = (*p, 1)
    o = bpy.data.objects.new("t", cu); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.ops.object.convert(target="MESH"); o = bpy.context.object
    o.data.materials.append(m); return o
def juntar(nombre):
    bpy.ops.object.select_all(action="SELECT"); bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
    bpy.ops.object.join(); o = bpy.context.object; o.name = nombre
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.export_scene.gltf(filepath=SAL + "/" + nombre + ".glb", export_format="GLB", use_selection=True)
    print(nombre, len(o.data.polygons))
k = 0.001
limpiar(); c = mat("caparazon", (0.045, 0.014, 0.006), 0.28)
bola((0, 4*k, 4.2*k), (6.5*k, 15*k, 2.6*k), c, 12, 6)                       # élitros
bola((0, -10*k, 4.4*k), (5.8*k, 5*k, 2.4*k), c, 10, 5)                      # pronoto
bola((0, -15.5*k, 3.6*k), (2.6*k, 2.2*k, 1.8*k), c, 8, 4)                   # cabeza
for s in (-1, 1):
    for y0, y1, y2, l in ((-8, -14, -19, 12), (-3, -3, -1, 14), (3, 9, 17, 16)):
        tubo([Vector((s*4*k, y0*k, 3.4*k)), Vector((s*l*0.75*k, y1*k, 5.2*k)), Vector((s*l*k, y2*k, 0.2*k))], 0.45*k, c)
    tubo([Vector((s*1.4*k, -17*k, 4*k)), Vector((s*5*k, -27*k, 6.5*k)), Vector((s*11*k, -37*k, 4*k))], 0.22*k, c)
juntar("cucaracha")
limpiar(); c = mat("mosca", (0.012, 0.014, 0.016), 0.35); a = mat("ala", (0.16, 0.16, 0.17), 0.3)
bola((0, 0, 0), (1.7*k, 2.2*k, 1.6*k), c, 8, 5); bola((0, 3.6*k, -0.3*k), (1.8*k, 2.9*k, 1.6*k), c, 8, 5); bola((0, -2.9*k, 0), (1.6*k, 1.1*k, 1.3*k), c, 8, 4)
for s in (-1, 1):
    o = bola((s*3.2*k, 2.4*k, 1.2*k), (1.5*k, 3.6*k, 0.08*k), a, 8, 3); o.rotation_euler = (0, 0, s*0.55); 
juntar("mosca")
