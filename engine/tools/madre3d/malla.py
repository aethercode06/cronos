"""La madre, paso 1: malla limpia y más ligera a partir de zarek/modelos/elena.glb.
   python3 malla.py <elena.glb> <salida.blend> [triángulos]
Suelda los vértices repetidos (la exportación los partía por las costuras: sombreado a facetas), quita las esquirlas
invisibles, y aligera sin tocar cara, manos ni pies. Guarda en la malla las capas «zona» (0 cuerpo, 1 pelo)."""
import bpy, bmesh, sys, numpy as np
src, out = sys.argv[1:3]; meta = int(sys.argv[3]) if len(sys.argv) > 3 else 46000
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = [o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.vertices) > 1000][0]
for a in bpy.data.objects:
    if a.type == 'ARMATURE': a.data.pose_position = 'REST'
bpy.context.view_layer.update()
M = o.matrix_world.copy(); o.parent = None; o.matrix_world = M
o.modifiers.clear(); o.vertex_groups.clear()
for q in list(bpy.data.objects):
    if q is not o: bpy.data.objects.remove(q)
bpy.context.view_layer.objects.active = o; o.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
if o.data.has_custom_normals: bpy.ops.mesh.customdata_custom_splitnormals_clear()
bm = bmesh.new(); bm.from_mesh(o.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=6e-4)
bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
bm.verts.ensure_lookup_table(); bm.verts.index_update()
# piezas
comp = {}; tam = []; caja = []
for v in bm.verts:
    if v in comp: continue
    c = len(tam); comp[v] = c; st = [v]; n = 0; lo = np.full(3, 9.); hi = -lo
    while st:
        a = st.pop(); n += 1; p = np.array(a.co); lo = np.minimum(lo, p); hi = np.maximum(hi, p)
        for e in a.link_edges:
            b = e.other_vert(a)
            if b not in comp: comp[b] = c; st.append(b)
    tam.append(n); caja.append((lo, hi))
g = int(np.argmax(tam))
# color medio por vértice
im = [i for i in bpy.data.images if i.size[0] > 512][0]
for m in o.data.materials:
    for nd in m.node_tree.nodes:
        if nd.type == 'BSDF_PRINCIPLED' and nd.inputs['Base Color'].links:
            q = nd.inputs['Base Color'].links[0].from_node
            while q.type != 'TEX_IMAGE': q = q.inputs[0].links[0].from_node
            im = q.image
W, H = im.size; px = np.array(im.pixels[:]).reshape(H, W, 4)[:, :, :3]; uv = bm.loops.layers.uv.active
def color(v):
    c = np.zeros(3); n = 0
    for l in v.link_loops:
        u = l[uv].uv; c += px[min(H-1, int((u.y % 1)*H)), min(W-1, int((u.x % 1)*W))]; n += 1
    return c/max(n, 1)
print('piezas', len(tam), 'grande', tam[g])
fuera = [v for v in bm.verts if comp[v] != g and tam[comp[v]] < 4]
bmesh.ops.delete(bm, geom=fuera, context='VERTS'); print('esquirlas quitadas', len(fuera))
zona = bm.verts.layers.int.new('pelo'); prot = bm.verts.layers.deform.verify()
bm.to_mesh(o.data)
gp = o.vertex_groups.new(name='_aligera')
bm.free(); bm = bmesh.new(); bm.from_mesh(o.data); zona = bm.verts.layers.int['pelo']; dl = bm.verts.layers.deform.verify()
bm.verts.ensure_lookup_table(); np_ = 0
# de nuevo las piezas (cambiaron los índices)
vis = set(); piezas = []
for v in bm.verts:
    if v in vis: continue
    st = [v]; vis.add(v); q = []
    while st:
        a = st.pop(); q.append(a)
        for e in a.link_edges:
            b = e.other_vert(a)
            if b not in vis: vis.add(b); st.append(b)
    piezas.append(q)
gr = max(piezas, key=len)
for q in piezas:
    suelto = q is not gr
    for v in q:
        x, y, z = v.co; ax = abs(x)
        c = color(v); osc = c.max() < .16 and (c.max()-c.min()) < .05
        cara = z > 1.52 and ax < .085 and y < -.02
        pelo = z > 1.08 and not (z < 1.36 and ax > .17 and not suelto) and (suelto or (osc and not cara and not (z < 1.56 and y < .1 and ax < .1)))
        v[zona] = int(pelo); np_ += pelo
        mano = ax > .19 and .6 < z < .97 and not suelto
        k = 1.0
        if mano or cara: k = 0.0
        elif z < .13 and y < .13 and ax < .14: k = .25
        elif pelo: k = .75
        v[dl][gp.index] = k
print('vértices de pelo', np_, 'de', len(bm.verts))
bm.to_mesh(o.data); bm.free()
n0 = len(o.data.polygons)
d = o.modifiers.new('d', 'DECIMATE'); d.ratio = min(1., meta/n0); d.vertex_group = '_aligera'; d.vertex_group_factor = 1.0; d.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier='d')
o.vertex_groups.clear()
for p in o.data.polygons: p.use_smooth = True
print('triángulos', n0, '->', len(o.data.polygons))
o.name = 'madre'; o.data.name = 'madre'
bpy.ops.file.pack_all(); bpy.ops.wm.save_as_mainfile(filepath=out)
