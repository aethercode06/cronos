"""Rocas de verdad (malla cerrada, con caras partidas). python3 rocas.py <engine>
La boulder_01 que traía el juego tenía la malla rota (triángulos sueltos: de cerca parecían hojas de papel)."""
import bpy, sys, math, random, os
import numpy as np
from mathutils import Vector, noise
E = sys.argv[1]

def mat(nombre):
    m = bpy.data.materials.new(nombre); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = .95
    c = nt.nodes.new('ShaderNodeTexImage'); c.image = bpy.data.images.load(E + '/zarek/texturas/Rock030/color.jpg')
    n = nt.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(E + '/zarek/texturas/Rock030/normal.jpg'); n.image.colorspace_settings.name = 'Non-Color'
    nm = nt.nodes.new('ShaderNodeNormalMap')
    nt.links.new(c.outputs['Color'], b.inputs['Base Color']); nt.links.new(n.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], b.inputs['Normal'])
    return m

def roca(nombre, sem, caja, tris, cortes=16, mat_=None, base=True):
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete()
    rnd = random.Random(sem)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=6, radius=1)
    o = bpy.context.object; me = o.data
    P = np.array([v.co for v in me.vertices])
    # caras partidas: planos al azar que recortan la bola, con el canto gastado
    r = np.full(len(P), 9.0)
    for i in range(cortes):
        z = rnd.uniform(-1, 1); a = rnd.uniform(0, math.tau); s = math.sqrt(1 - z * z)
        n = np.array([s * math.cos(a), s * math.sin(a), z]); d = rnd.uniform(.72, 1.0)
        c = P @ n; q = np.where(c > .05, d / np.maximum(c, .05), 9.0)
        k = 22.0; r = -np.log(np.exp(-k * np.minimum(r, 3)) + np.exp(-k * np.minimum(q, 3))) / k
    r = np.minimum(r, 1.25)
    des = Vector((sem * 7.3, sem * 1.7, 0))
    for i, p in enumerate(P):
        v = Vector(p)
        r[i] += .10 * noise.fractal(v * 1.5 + des, 1.0, 2.0, 3) + .035 * (abs(noise.noise(v * 5 + des)) - .2) + .012 * noise.noise(v * 14 + des)
    P = P * r[:, None]
    lo, hi = P.min(0), P.max(0); P = (P - (lo + hi) / 2) / (hi - lo) * np.array(caja)
    if base: P[:, 2] += caja[2] / 2 - caja[2] * .08
    me.vertices.foreach_set('co', P.astype(np.float32).ravel())
    m = o.modifiers.new('d', 'DECIMATE'); m.ratio = tris / len(me.polygons); bpy.ops.object.modifier_apply(modifier='d')
    for p in me.polygons: p.use_smooth = True
    if hasattr(me, 'set_sharp_from_angle'): me.set_sharp_from_angle(angle=math.radians(42))
    # textura en caja: 1,2 m por vuelta
    uv = me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name='UVMap')
    for p in me.polygons:
        k = max(range(3), key=lambda i: abs(p.normal[i])); u, w = [(1, 2), (0, 2), (0, 1)][k]
        for li in p.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co; uv.data[li].uv = (c[u] / 1.2 + k * .37, c[w] / 1.2)
    o.name = nombre; me.name = nombre; me.materials.clear(); me.materials.append(mat_ or mat('roca'))
    return o

def saca(o, f, tex=True):
    bpy.ops.export_scene.gltf(filepath=f, export_format='GLB', use_selection=False, export_image_format='WEBP' if tex else 'NONE', export_image_quality=78, export_tangents=False)
    print(os.path.basename(f), len(o.data.polygons), 'tri', os.path.getsize(f) // 1024, 'KB')

if __name__ == '__main__':
    o = roca('boulder_01', 3, (1.27, 1.85, 1.0), 1500); saca(o, E + '/zarek/muebles/boulder_01.glb')
    for i, (c, s) in enumerate([((.62, .5, .42), 11), ((.5, .44, .5), 12), ((.7, .46, .36), 13), ((.42, .4, .34), 14)]):
        o = roca('roca_%d' % (i + 1), s, c, 700, cortes=11 + i, base=False); saca(o, E + '/greywood/misiones/roca_%d.glb' % (i + 1), False)
