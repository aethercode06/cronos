"""python3 silla.py <greywood/evan>: silla_brazos.glb = la silla de madera gruesa donde Damian ata a Evan, y sus piernas (vaqueros) para cuando mira abajo.
Origen: el suelo debajo de los ojos; −y hacia delante. Los brazos, a la altura y al sitio de las manos de la animación «atado» (ojos a 1,17 m)"""
import bpy, sys, numpy as np, bmesh; from mathutils import Vector, noise
bpy.ops.wm.read_factory_settings(use_empty=True); rs = np.random.RandomState(2); sc = bpy.context.scene; piezas = []
def uv_caja(o, k=1.):
    me = o.data; u = me.uv_layers.new(name='UV').data; me.calc_loop_triangles()
    for p in me.polygons:
        n = np.abs(np.array(p.normal[:])); a = int(n.argmax()); i, j = [(1, 2), (0, 2), (0, 1)][a]
        for li in p.loop_indices: c = me.vertices[me.loops[li].vertex_index].co; u[li].uv = (c[i]*k, c[j]*k)
def viga(c, t, giro=(0, 0, 0), eje=2, gasto=.004):
    """una viga labrada a mano: cantos gastados, algo torcida, con golpes"""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=t, verts=bm.verts); L = max(t); n = max(3, int(L/.035)); ax = int(np.argmax(t))
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(t)*.13, segments=2, affect='EDGES', profile=.6); no = Vector([1. if k == ax else 0 for k in range(3)])
    for s in np.linspace(-L/2, L/2, n+2)[1:-1]: bmesh.ops.bisect_plane(bm, geom=list(bm.verts)+list(bm.edges)+list(bm.faces), plane_co=no*s, plane_no=no)
    de = Vector(rs.rand(3)*50)
    for v in bm.verts: q = v.co*9+de; v.co += Vector([noise.noise(q), noise.noise(q+Vector((7, 0, 0))), noise.noise(q+Vector((0, 9, 0)))])*gasto
    me = bpy.data.meshes.new('v'); bm.to_mesh(me); o = bpy.data.objects.new('v', me); sc.collection.objects.link(o); o.location = c; o.rotation_euler = giro; bpy.context.view_layer.update(); me.transform(o.matrix_world); o.matrix_world.identity(); me.transform; uv_caja(o, 1.1); piezas.append(o); return o
B = .605      # alto de la cara de arriba del brazo
for s in (-1, 1):
    x = .215*s; viga((x, -.135, B-.0225), (.082, .75, .045)); viga((x*1.0, -.44, (B-.045)/2), (.062, .062, B-.045)); viga((x*.98, .215, .62), (.062, .062, 1.24), (-.06, 0, 0)); viga((x*.96, -.12, .20), (.035, .64, .05)); viga((x*.96, -.12, .385), (.04, .64, .07))
viga((0, -.43, .385), (.40, .045, .075)); viga((0, .19, .385), (.40, .045, .075)); viga((0, -.43, .16), (.40, .04, .05))
for i, y in enumerate(np.linspace(-.41, .15, 5)): viga((0, y, .435), (.425, .128, .026), (0, 0, rs.uniform(-.01, .01)))
for z in (.72, .92, 1.12): viga((0, .222+(z-.62)*.06, z), (.40, .026, .115))
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in piezas]; bpy.context.view_layer.objects.active = piezas[0]; bpy.ops.object.join(); si = piezas[0]; si.name = 'silla'; m = bpy.data.materials.new('madera'); si.data.materials.clear(); si.data.materials.append(m)
bm = bmesh.new(); bm.from_mesh(si.data); bm.to_mesh(si.data); si.data.shade_smooth()
# ------------------------------------------------------------------ las piernas: vaquero con arrugas en la ingle, la rodilla y la corva
def pierna(s):
    P = np.array([(.085*s, .16, .545), (.095*s, .05, .548), (.108*s, -.10, .550), (.120*s, -.25, .552), (.128*s, -.36, .548), (.132*s, -.425, .515), (.134*s, -.445, .455), (.136*s, -.430, .36), (.138*s, -.415, .22), (.140*s, -.405, .06)]); R = np.array([.100, .098, .091, .083, .077, .075, .073, .070, .064, .062]); n, S = 150, 40; t = np.linspace(0, len(P)-1, n); from scipy.interpolate import CubicSpline as CS
    c = CS(range(len(P)), P)(t); r = CS(range(len(P)), R)(t); T = np.gradient(c, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); X = np.cross(T, [1., 0, 0]); X /= np.linalg.norm(X, axis=1, keepdims=True); Y = np.cross(T, X); V, U = [], []; lon = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]
    for i in range(n):
        for j in range(S):
            a = 2*np.pi*j/S; d = X[i]*np.cos(a)*(.94)+Y[i]*np.sin(a)*1.03; q = lon[i]; k = noise.noise(Vector((q*13+s*5+np.sin(a)*1.6, np.cos(a)*1.3, np.sin(a)*1.3)))*.6+noise.noise(Vector((q*30+s*9+np.cos(a)*2.4, np.cos(a)*2, np.sin(a)*2+3)))*.35
            am = .0035+.010*np.exp(-((t[i]-.4)/.8)**2)+.0085*np.exp(-((t[i]-5.4)/.9)**2)+.006*np.exp(-((t[i]-8.6)/.8)**2); arr = np.abs(k)**.8*np.sign(k)*am; V.append(c[i]+d*(r[i]+arr)); U.append((j/S*.55, q))
    F = [(i*S+j, i*S+(j+1) % S, (i+1)*S+(j+1) % S, (i+1)*S+j) for i in range(n-1) for j in range(S)]; me = bpy.data.meshes.new('p'); me.from_pydata([tuple(v) for v in V], [], F); u = me.uv_layers.new(name='UV').data
    for p in me.polygons:
        js = [me.loops[l].vertex_index % S for l in p.loop_indices]
        for l in p.loop_indices: v = me.loops[l].vertex_index; j = v % S; w = U[v][0]+(.55 if j == 0 and max(js) == S-1 else 0); u[l].uv = (w*3, U[v][1]*3)
    me.shade_smooth(); o = bpy.data.objects.new('p', me); sc.collection.objects.link(o); return o
ps = [pierna(-1), pierna(1)]; bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in ps]; bpy.context.view_layer.objects.active = ps[0]; bpy.ops.object.join(); ps[0].name = 'piernas'; ps[0].data.materials.append(bpy.data.materials.new('vaquero')); bm = bmesh.new(); bm.from_mesh(ps[0].data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ps[0].data)
bpy.ops.export_scene.gltf(filepath=sys.argv[1]+'/silla_brazos.glb', export_format='GLB', export_yup=True); print('SILLA OK', sum(len(o.data.polygons)*2 for o in sc.objects if o.type == 'MESH'))
