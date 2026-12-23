"""python3 cerilla.py <greywood/evan/cerilla.glb>: la cerilla encendida (4,3 cm; palito astillado que se quema, cabeza negra). La llama es la del kit"""
import bpy, sys, numpy as np, bmesh
rs = np.random.RandomState(3); bpy.ops.wm.read_factory_settings(use_empty=True); bm = bmesh.new(); co = bm.loops.layers.float_color.new('Color'); N_ = 22; Z = np.linspace(-.008, .0335, N_); an = []
def tono(z, v): q = np.clip((z-.019)/.008, 0, 1); q = q*q*(3-2*q); return tuple((np.array([.58, .40, .21])*(1-.25*v))*(1-q)+np.array([.012, .010, .009])*q)+(1,)
for i, z in enumerate(Z):
    q = max(0, (z-.020)/.0135); r = .00105*(1-.22*q); dx, dy = .0016*q**2, -.0010*q**1.5; k = [(-1, -1), (0, -1.03), (1, -1), (1.02, 0), (1, 1), (0, 1.03), (-1, 1), (-1.02, 0)]; an.append([bm.verts.new((dx+a*r*(1+rs.randn()*.05), dy+b*r*(1+rs.randn()*.05), z)) for a, b in k])
def cara(vs, v):
    f = bm.faces.new(vs)
    for l in f.loops: l[co] = tono(l.vert.co.z, v)
for i in range(N_-1):
    for j in range(8): cara([an[i][j], an[i][(j+1) % 8], an[i+1][(j+1) % 8], an[i+1][j]], .5*((j//2) % 2)+rs.rand()*.3)
cara(an[0][::-1], 0); cara(an[-1], 0)
b = bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1)['verts']
for v in b: p = np.array(v.co[:]); d = 1+.10*np.sin(p[0]*7+1)*np.cos(p[1]*6)+.06*np.sin(p[2]*13+p[0]*9); v.co = (.0014+p[0]*.0016*d, -.0009+p[1]*.0016*d, .0340+p[2]*.0023*d)
for f in {f for v in b for f in v.link_faces}:
    for l in f.loops: l[co] = (.011, .010, .010, 1)
me = bpy.data.meshes.new('cerilla'); bm.to_mesh(me); o = bpy.data.objects.new('cerilla', me); bpy.context.scene.collection.objects.link(o); me.shade_smooth(); m = bpy.data.materials.new('cerilla'); m.use_nodes = True; nt = m.node_tree; vc = nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name = 'Color'; bs = nt.nodes['Principled BSDF']; nt.links.new(vc.outputs[0], bs.inputs[0]); bs.inputs['Roughness'].default_value = .85; me.materials.append(m)
bpy.ops.export_scene.gltf(filepath=sys.argv[1], export_format='GLB', export_yup=True, export_vertex_color='MATERIAL')
