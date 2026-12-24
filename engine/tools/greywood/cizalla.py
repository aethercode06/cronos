"""La cizalla de verdad (s_cizalla, Objaverse) partida en piezas que se mueven: python3 cizalla.py <engine> → greywood/objetos/cizalla.glb
Godot: la boca en el origen, los mangos hacia +Z y se abre en X. mango_a/b giran en Y alrededor del centro; boca_a/b, en los tornillos de las placas."""
import bpy, bmesh, sys; from mathutils import Matrix, Vector
E = sys.argv[1]; bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=E+'/zarek/objetos/s_cizalla.glb'); o = [x for x in bpy.data.objects if x.type == 'MESH'][0]; ESC = 1.25
CEN, TOR = (-.050, .300), (-.1635, .018)
def aqui(x, z): return Vector(((z-.300)*ESC, -(x+.205)*ESC, 0))
M = Matrix(((0, 0, ESC, -.300*ESC), (-ESC, 0, 0, -.205*ESC), (0, -ESC, 0, 0), (0, 0, 0, 1)))
bm = bmesh.new(); bm.from_mesh(o.data); bm.transform(o.matrix_world); uv = bm.loops.layers.uv.active; cla = {}
g = bm.copy(); bmesh.ops.remove_doubles(g, verts=g.verts, dist=1e-5); g.free()
# las costuras de la textura separan la malla: se juntan por posición
pos = {}; pa = list(range(len(bm.verts))); bm.verts.index_update()
def r(i):
    while pa[i] != i: pa[i] = pa[pa[i]]; i = pa[i]
    return i
for v in bm.verts:
    k = tuple(round(c, 5) for c in v.co); (pa.__setitem__(r(v.index), r(pos[k])) if k in pos else pos.__setitem__(k, v.index))
for e in bm.edges: pa[r(e.verts[0].index)] = r(e.verts[1].index)
isl = {}
for v in bm.verts: isl.setdefault(r(v.index), []).append(v)
for i, vs in isl.items():
    x0, x1 = min(v.co.x for v in vs), max(v.co.x for v in vs); z = sum(v.co.z for v in vs)/len(vs); s = 'a' if z > .3 else 'b'
    q = None if x1-x0 < .006 else 'placas' if x1 < -.12 else 'boca_'+s if x1 < -.05 and x1-x0 > .1 else 'placas' if x1 < -.13 else 'mango_'+s
    cla[i] = q; print('PIEZA', q, len(vs), round(x0, 3), round(x1, 3), round(z, 3))
bpy.context.scene.collection.objects.unlink(o) if o.name in bpy.context.scene.collection.objects else None; hechos = []
for n in ('mango_a', 'mango_b', 'boca_a', 'boca_b', 'placas'):
    b = bm.copy(); b.verts.ensure_lookup_table(); bmesh.ops.delete(b, geom=[v for v in b.verts if cla[r(v.index)] != n], context='VERTS'); b.transform(M); s = 1 if n.endswith('a') else -1
    p = aqui(*CEN) if 'mango' in n else aqui(TOR[0], .3+s*TOR[1]) if 'boca' in n else Vector(); b.transform(Matrix.Translation(-p)); me = bpy.data.meshes.new(n); b.to_mesh(me); b.free(); me.materials.append(o.data.materials[0]); x = bpy.data.objects.new(n, me); x.location = p; bpy.context.scene.collection.objects.link(x); hechos.append(x)
    if 'mango' in n: q = aqui(.150, .300+s*.225)-p; print('PUÑO', n, 'godot', [round(c, 4) for c in (q.x, q.z, -q.y)])
bpy.ops.object.select_all(action='DESELECT'); [x.select_set(True) for x in hechos]; bpy.ops.export_scene.gltf(filepath=E+'/greywood/objetos/cizalla.glb', use_selection=True, export_format='GLB', export_yup=True, export_image_format='WEBP')
