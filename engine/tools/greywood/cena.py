"""Cosas de la cena para GREYWOOD (Blender como módulo): python3 cena.py <salida> [ver=<carpeta>]
guiso.glb (plato hondo con el guiso y la cuchara) y llave_inglesa.glb (la de Tomás)."""
import bpy, sys, math, random, bmesh
from mathutils import Vector, noise
OUT = sys.argv[1]
VER = [a[4:] for a in sys.argv if a.startswith("ver=")]
random.seed(7)

def limpia():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(n, col, rug, met=0.0, spec=0.5):
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rug
    b.inputs["Metallic"].default_value = met; b.inputs["Specular IOR Level"].default_value = spec
    return m

def torno(n, perfil, m, seg=40):
    """perfil: [(r, z)] de abajo arriba"""
    bm = bmesh.new(); an = []
    for r, z in perfil:
        an.append([bm.verts.new((r * math.cos(k * math.tau / seg), r * math.sin(k * math.tau / seg), z)) for k in range(seg)] if r > 1e-5 else [bm.verts.new((0, 0, z))])
    for a, b in zip(an, an[1:]):
        for k in range(seg):
            q = [a[k % len(a)], a[(k + 1) % len(a)], b[(k + 1) % len(b)], b[k % len(b)]]
            q2 = []
            [q2.append(v) for v in q if v not in q2]
            if len(q2) > 2: bm.faces.new(q2)
    me = bpy.data.meshes.new(n); bm.normal_update(); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new(n, me); bpy.context.collection.objects.link(o); me.materials.append(m)
    return o

def une(objs, n):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join()
    o = bpy.context.object; o.name = n
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o

def exporta(o, n):
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{n}.glb", export_format="GLB", use_selection=True, export_apply=True, export_materials="EXPORT")
    print(n, len(o.data.polygons))

def foto(o, n, d=0.34, cam=(0.6, -0.8, 0.75)):
    if not VER: return
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 48; sc.cycles.device = "CPU"
    sc.render.resolution_x = 760; sc.render.resolution_y = 560
    c = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", c); bpy.context.collection.objects.link(co)
    cen = sum((Vector(b) for b in o.bound_box), Vector()) / 8
    co.location = cen + Vector(cam).normalized() * d * 1.7; co.rotation_euler = (cen - co.location).to_track_quat("-Z", "Y").to_euler(); c.lens = 60
    sc.camera = co
    l = bpy.data.lights.new("l", "AREA"); l.energy = 4; l.size = 0.3; l.color = (1, .75, .5); lo = bpy.data.objects.new("l", l); lo.location = cen + Vector((-.4, .3, .6)); bpy.context.collection.objects.link(lo)
    lo.rotation_euler = (cen - lo.location).to_track_quat("-Z", "Y").to_euler()
    sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True; sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.05, .055, .06, 1)
    sc.render.filepath = f"{VER[0]}/{n}.png"; bpy.ops.render.render(write_still=True)

# ---------------------------------------------------------------- el guiso
limpia()
loza = mat("loza", (.62, .57, .47), .3)
borde = mat("borde", (.12, .2, .33), .32)
caldo = mat("caldo", (.21, .078, .026), .34, spec=.45)
carne = mat("carne", (.25, .115, .075), .62, spec=.35)
zana = mat("zanahoria", (.42, .13, .025), .35)
hueso = mat("hueso", (.58, .5, .38), .45)
hoja = mat("laurel", (.06, .075, .025), .5)
plata = mat("cuchara", (.45, .43, .39), .3, 1.0)
P = [(0.0, .004), (.062, .004), (.064, 0), (.07, 0), (.072, .006), (.096, .022), (.108, .036), (.131, .043), (.133, .046), (.13, .048), (.107, .041), (.094, .028), (.07, .012), (0, .01)]
plato = torno("plato", P, loza, 48)
fil = torno("filo", [(.1235, .0442), (.1245, .0474), (.1285, .0486), (.13, .0484)], borde, 48)
bm = bmesh.new(); an = [[bm.verts.new((0, 0, 0))]]
for i in range(1, 25):
    r = .1045 * i / 24
    an.append([bm.verts.new((r * math.cos(k * math.tau / 60), r * math.sin(k * math.tau / 60), 0)) for k in range(60)])
for a_, b_ in zip(an, an[1:]):
    for k in range(60):
        if len(a_) == 1: bm.faces.new([a_[0], b_[k], b_[(k + 1) % 60]])
        else: bm.faces.new([a_[k], b_[k], b_[(k + 1) % 60], a_[(k + 1) % 60]])
for v in bm.verts:
    r = v.co.length
    v.co.z = .0345 + .0009 * noise.noise(v.co * 45) + .0005 * noise.noise(v.co * 170) + .0016 * max(0, (r - .092) / .0125) ** 2
me = bpy.data.meshes.new("caldo"); bm.to_mesh(me); bm.free(); me.materials.append(caldo)
for p in me.polygons: p.use_smooth = True
cal = bpy.data.objects.new("caldo", me); bpy.context.collection.objects.link(cal)
partes = [plato, fil, cal]
def bulto(r, m, esc, amp, p, sub=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=(0, 0, 0)); o = bpy.context.object
    of = Vector((random.random() * 9, random.random() * 9, random.random() * 9))
    for v in o.data.vertices: v.co *= 1 + amp * noise.noise(v.co / r * 1.3 + of)
    o.scale = esc; o.rotation_euler = [random.random() * 6 for _ in range(3)]; o.location = p; o.data.materials.append(m)
    for q in o.data.polygons: q.use_smooth = True
    partes.append(o)
sit = []
def libre(rmax, d):
    for _ in range(200):
        a = random.random() * math.tau; r = rmax * math.sqrt(random.random()); q = (r * math.cos(a), r * math.sin(a))
        if all(math.dist(q, s) > d for s in sit): sit.append(q); return q
    return (0, 0)
for i in range(8):
    x, y = libre(.068, .026); bulto(random.uniform(.011, .017), carne, (1.35, .9, .7), .8, (x, y, .0345), 3)
for i in range(6):
    x, y = libre(.078, .018)
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=random.uniform(.007, .0095), depth=.0055, location=(x, y, .0375), rotation=(random.uniform(-.5, .5), random.uniform(-.5, .5), 0)); o = bpy.context.object
    bv = o.modifiers.new("b", "BEVEL"); bv.width = .0012; bv.segments = 2; bpy.ops.object.modifier_apply(modifier="b")
    o.data.materials.append(zana); [setattr(q, "use_smooth", True) for q in o.data.polygons]; partes.append(o)
# un huesecillo que asoma: demasiado fino para ser de cordero
bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=.0036, depth=.034, location=(.021, -.03, .041), rotation=(1.35, .1, .7)); o = bpy.context.object
for v in o.data.vertices:
    k = abs(v.co.z) / .017; v.co.x *= .8 + .75 * k ** 4; v.co.y *= .8 + .6 * k ** 4
o.data.materials.append(hueso); [setattr(q, "use_smooth", True) for q in o.data.polygons]; partes.append(o)
# laurel
bm = bmesh.new(); n = 9; ff = []
for i in range(n + 1):
    t = i / n; w = .0075 * math.sin(math.pi * t ** .85); z = .004 * math.sin(math.pi * t)
    ff.append([bm.verts.new((t * .046 - .023, -w, z + .0012)), bm.verts.new((t * .046 - .023, 0, z)), bm.verts.new((t * .046 - .023, w, z + .0012))])
for a, b in zip(ff, ff[1:]):
    for k in range(2):
        try: bm.faces.new([a[k], b[k], b[k + 1], a[k + 1]])
        except ValueError: pass
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
me = bpy.data.meshes.new("laurel"); bm.to_mesh(me); bm.free(); me.materials.append(hoja)
o = bpy.data.objects.new("laurel", me); bpy.context.collection.objects.link(o); o.location = (-.035, .034, .0385); o.rotation_euler = (0, .05, 2.2); s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = .0006
bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.modifier_apply(modifier="s"); partes.append(o)
# la cuchara, metida y apoyada en el borde
bm = bmesh.new(); N = 26; secc = []
for i in range(N + 1):
    t = i / N; x = t * .185
    if t < .27:
        u = t / .27; w = .0165 * math.sin(math.pi * min(1, u * .93 + .04)) ** .65; prof = -.0062 * math.sin(math.pi * u)
    else:
        u = (t - .27) / .73; w = .0036 + .0062 * u ** 2.6; prof = 0
    alza = 0 if t < .24 else .055 * ((t - .24) / .76) ** 1.0
    fila = []
    for j in range(7):
        k = j / 6 * 2 - 1
        fila.append(bm.verts.new((x, k * w, alza + (prof * (1 - k * k) if t < .27 else .0011 * (1 - k * k)))))
    secc.append(fila)
for a, b in zip(secc, secc[1:]):
    for j in range(6): bm.faces.new([a[j], b[j], b[j + 1], a[j + 1]])
me = bpy.data.meshes.new("cuchara"); bm.to_mesh(me); bm.free(); me.materials.append(plata); [setattr(q, "use_smooth", True) for q in me.polygons]
o = bpy.data.objects.new("cuchara", me); bpy.context.collection.objects.link(o); s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = .0011
bpy.ops.object.select_all(action="DESELECT"); bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.modifier_apply(modifier="s")
o.rotation_euler = (0, 0, -.75); o.location = (-.012, .02, .034); partes.append(o)
g = une(partes, "guiso"); exporta(g, "guiso"); foto(g, "guiso")

# ---------------------------------------------------------------- la llave inglesa
limpia()
ac = mat("acero", (.23, .22, .21), .38, 1.0); rojo = mat("mango", (.2, .02, .016), .45)
def extr(n, pts, g, m, bev=.0012, z=0):
    bm = bmesh.new(); vs = [bm.verts.new((x, y, -g / 2)) for x, y in pts]; f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f]); [setattr(v.co, "z", g / 2) for v in r["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new(n); bm.to_mesh(me); bm.free(); me.materials.append(m)
    o = bpy.data.objects.new(n, me); bpy.context.collection.objects.link(o); o.location.z = z
    b = o.modifiers.new("b", "BEVEL"); b.width = bev; b.segments = 3; b.limit_method = "ANGLE"
    bpy.ops.object.select_all(action="DESELECT"); bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.modifier_apply(modifier="b")
    return o
mango = extr("mango", [(-.013, -.12), (-.009, -.128), (.009, -.128), (.013, -.12), (.0105, -.04), (.009, .05), (-.009, .05), (-.0105, -.04)], .011, ac)
goma = extr("goma", [(-.0142, -.118), (-.010, -.13), (.010, -.13), (.0142, -.118), (.0122, -.045), (-.0122, -.045)], .0145, rojo, .003)
cab = extr("cabeza", [(-.009, .045), (.009, .045), (.019, .058), (.03, .075), (.034, .094), (.031, .116), (.024, .124), (.017, .12), (.0165, .094), (.004, .088), (-.0145, .088), (-.0225, .082), (-.022, .066)], .0165, ac, .002)
mov = extr("quijada", [(-.0245, .0885), (-.004, .0885), (-.0035, .1005), (-.009, .121), (-.0155, .124), (-.0225, .112)], .0145, ac, .0016)
bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=.0062, depth=.016, location=(-.010, .0775, 0), rotation=(0, math.pi / 2, 0)); tor = bpy.context.object; tor.data.materials.append(ac)
ll = une([cab, mango, goma, mov, tor], "llave_inglesa"); exporta(ll, "llave_inglesa"); foto(ll, "llave_inglesa", .3, (.4, -.5, 1))
