"""Cosas de una casa donde vive alguien, y las piezas de baño que faltaban, modeladas en Blender para GREYWOOD.
Uso: python3 hogar.py <engine> [solo=a,b]  → greywood/hogar/<pieza>.glb
Cada pieza es UNA malla con color por vértice y las UV en un atlas común (hogar_atlas.py): el juego junta todas las de
una sala en una sola malla (greywood/lleno.gd), así que llenar la casa apenas cuesta llamadas de dibujo. Los nombres de
material dicen el acabado: mate, brillo (loza, vidrio), metal.
Ejes de Blender: Z arriba, −Y hacia delante (+Z en Godot). El origen, en la base (o donde cuelga)."""
import bpy, bmesh, math, os, random, sys
from mathutils import Vector, Matrix, noise
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hogar_atlas import CELDAS
E = sys.argv[1]; SAL = E + "/greywood/hogar"; SOLO = next((a[5:].split(",") for a in sys.argv if a.startswith("solo=")), None)
R = random.Random(1); PI = math.pi; TAU = 2 * PI
BL = ((CELDAS["blanco"][0] + CELDAS["blanco"][2]) / 2, (CELDAS["blanco"][1] + CELDAS["blanco"][3]) / 2)
def mat(n):
    m = bpy.data.materials.get(n)
    if not m:
        m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Roughness"].default_value = {"mate": 0.9, "brillo": 0.22, "metal": 0.42}[n]; b.inputs["Metallic"].default_value = 0.85 if n == "metal" else 0.0
        at = m.node_tree.nodes.new("ShaderNodeVertexColor"); at.layer_name = "Col"; m.node_tree.links.new(at.outputs["Color"], b.inputs["Base Color"])
    return m
OBJ = []
def alta(me, col, m="mate", liso=True, var=0.06):
    """Malla nueva → objeto con su color (con algo de variación por vértice) y UV en lo blanco del atlas."""
    o = bpy.data.objects.new("p", me); bpy.context.collection.objects.link(o); me.materials.clear(); me.materials.append(mat(m))
    if not me.uv_layers:
        u = me.uv_layers.new(name="UVMap")
        for l in u.data: l.uv = (BL[0], 1 - BL[1])
    pinta(o, col, var)
    for p in me.polygons: p.use_smooth = liso
    OBJ.append(o); return o
def pinta(o, col, var=0.06):
    me = o.data; c = me.color_attributes.get("Col") or me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    f = col if callable(col) else (lambda v: col)
    vs = []
    for v in me.vertices:
        k = 1 + var * 2 * (noise.noise(v.co * 23.0) + 0.4 * noise.noise(v.co * 90.0)); q = f(v.co); vs.append((max(0, q[0] * k), max(0, q[1] * k), max(0, q[2] * k), 1))
    for i, l in enumerate(me.loops): c.data[i].color = vs[l.vertex_index]
def celda(o, n, ejes=(0, 2), caras=None):
    """UV planas de la cara hacia una celda del atlas (ejes: qué coordenadas son u y v)."""
    me = o.data; u0, v0, u1, v1 = CELDAS[n]; sel = [p for p in me.polygons if caras is None or caras(p)]
    a = [me.vertices[i].co[ejes[0]] for p in sel for i in p.vertices]; b = [me.vertices[i].co[ejes[1]] for p in sel for i in p.vertices]
    for p in sel:
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co; s = (co[ejes[0]] - min(a)) / (max(a) - min(a)); t = (co[ejes[1]] - min(b)) / (max(b) - min(b))
            me.uv_layers[0].data[li].uv = (u0 + (u1 - u0) * s, 1 - (v1 - (v1 - v0) * t))
def torno(perfil, col, m="brillo", n=14, et=None, x=0, y=0, z=0, var=0.05):
    """Pieza de revolución: perfil [(radio, z)]. et = (z0, z1, celda): etiqueta alrededor."""
    bm = bmesh.new(); an = []; ul = bm.loops.layers.uv.new("UVMap")
    for r, h in perfil: an.append([bm.verts.new((r * math.cos(TAU * i / n), r * math.sin(TAU * i / n), h)) for i in range(n)] if r > 1e-5 else [bm.verts.new((0, 0, h))])
    for k in range(len(an) - 1):
        a, b = an[k], an[k + 1]
        for i in range(n):
            j = (i + 1) % n
            vs = [a[0], b[j], b[i]] if len(a) == 1 else ([a[i], a[j], b[0]] if len(b) == 1 else [a[i], a[j], b[j], b[i]])
            if len(a) == 1 and len(b) == 1: continue
            f = bm.faces.new(vs); dentro = et and perfil[k][1] >= et[0] - 1e-6 and perfil[k + 1][1] <= et[1] + 1e-6 and len(a) > 1 and len(b) > 1
            for q, l in enumerate(f.loops):
                l[ul].uv = (BL[0], 1 - BL[1])
                if dentro:
                    u0, v0, u1, v1 = CELDAS[et[2]]; s = (i + (1 if q in (1, 2) else 0)) / n; t = 0 if q in (0, 1) else 1
                    l[ul].uv = (u0 + (u1 - u0) * s, 1 - (v1 - (v1 - v0) * t))
            if dentro: f.material_index = 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new("t"); bm.to_mesh(me); bm.free()
    et_i = [p.index for p in me.polygons if p.material_index == 1]
    o = alta(me, col, m, var=var)
    if et_i:
        c = me.color_attributes["Col"]
        for i in et_i:
            me.polygons[i].material_index = 0
            for l in me.polygons[i].loop_indices: c.data[l].color = (1, 1, 1, 1)
    # cantos vivos donde el perfil dobla mucho
    me.set_sharp_from_angle(angle=0.75); o.location = (x, y, z); return o
def caja(t, col, p=(0, 0, 0), r=(0, 0, 0), bis=0.004, m="mate", var=0.06):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=t, verts=bm.verts)
    if bis: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bis, min(t) * 0.45), segments=1, affect="EDGES")
    me = bpy.data.meshes.new("c"); bm.to_mesh(me); bm.free(); o = alta(me, col, m, False, var); o.location = p; o.rotation_euler = r; return o
def tubo(pts, r, col, m="metal", n=8, cerrado=False):
    cu = bpy.data.curves.new("c", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = max(0, n // 4 - 1); cu.use_fill_caps = True
    sp = cu.splines.new("POLY"); sp.points.add(len(pts) - 1); sp.use_cyclic_u = cerrado
    for i, q in enumerate(pts): sp.points[i].co = (*q, 1)
    o = bpy.data.objects.new("t", cu); bpy.context.collection.objects.link(o); dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); bpy.data.objects.remove(o)
    while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
    return alta(me, col, m)
def arco(c, r, a0, a1, n, plano="xz"):
    f = {"xz": lambda a: (c[0] + r * math.cos(a), c[1], c[2] + r * math.sin(a)), "yz": lambda a: (c[0], c[1] + r * math.cos(a), c[2] + r * math.sin(a)), "xy": lambda a: (c[0] + r * math.cos(a), c[1] + r * math.sin(a), c[2])}[plano]
    return [f(a0 + (a1 - a0) * i / n) for i in range(n + 1)]
def rejilla(nx, ny, f, col, m="mate", dos=True, var=0.08, cel=None):
    """Tela: f(s, t) → punto, s y t de 0 a 1."""
    vs = [f(i / nx, j / ny) for j in range(ny + 1) for i in range(nx + 1)]; fs = [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(ny) for i in range(nx)]
    me = bpy.data.meshes.new("r"); me.from_pydata(vs, [], fs); u = me.uv_layers.new(name="UVMap")
    for p in me.polygons:
        for li in p.loop_indices:
            i = me.loops[li].vertex_index; s, t = (i % (nx + 1)) / nx, (i // (nx + 1)) / ny
            if cel: c = CELDAS[cel]; u.data[li].uv = (c[0] + (c[2] - c[0]) * s, 1 - (c[3] - (c[3] - c[1]) * t))
            else: u.data[li].uv = (BL[0], 1 - BL[1])
    o = alta(me, col, m, var=var)
    if dos:
        mo = o.modifiers.new("s", "SOLIDIFY"); mo.thickness = 0.004 if cel is None else 0.0012; mo.offset = -1; aplica(o)
    return o
def aplica(o):
    dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data = me
def papel(cel, w, h, p=(0, 0, 0), giro=0.0, curva=0.004):
    """Hoja tumbada (mira hacia arriba) con su dibujo."""
    s0 = R.random() * 9; o = rejilla(4, 4, lambda s, t: ((s - 0.5) * w, (t - 0.5) * h, 0.0015 + curva * (noise.noise(Vector((s * 2 + s0, t * 2, 0))) + 0.6) + curva * 2 * max(0, abs(s - 0.5) + abs(t - 0.5) - 0.7)), (1, 1, 1), cel=cel, dos=False, var=0.02)
    o.location = p; o.rotation_euler = (0, 0, giro); return o
def tela(pts_x, pts_y, tx, ty, alto, choques, col, pasos=45, seed=0, var=0.1, final=1.0, clava=None, arruga=0.0):
    """Tela que cae de verdad (simulación de Blender) sobre unos choques."""
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=pts_x, y_subdivisions=pts_y, size=1); o = bpy.context.object; o.scale = (tx, ty, 1); bpy.ops.object.transform_apply(scale=True)
    for v in o.data.vertices:
        q = noise.noise_vector(v.co * 5 + Vector((seed * 7.3, 0, 0))); v.co.z = alto + 0.03 * q.z + arruga * abs(q.x); v.co.x += arruga * q.x; v.co.y += arruga * q.y
    if clava:
        g = o.vertex_groups.new(name="pin"); g.add([v.index for v in o.data.vertices if clava(v.co)], 1.0, "ADD")
    cl = o.modifiers.new("cl", "CLOTH"); s = cl.settings; s.quality = 6; s.mass = 0.4; s.tension_stiffness = 18; s.compression_stiffness = 12; s.bending_stiffness = 0.25; s.air_damping = 2
    if clava: s.vertex_group_mass = "pin"
    cl.collision_settings.use_self_collision = arruga > 0; cl.collision_settings.self_distance_min = 0.008; cl.collision_settings.distance_min = 0.008
    for c in choques:
        k = c.modifiers.new("k", "COLLISION"); c.collision.thickness_outer = 0.01; c.collision.cloth_friction = 25
    esc = bpy.context.scene; cl.point_cache.frame_end = pasos
    for i in range(1, pasos + 1): esc.frame_set(i)
    dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); bpy.data.objects.remove(o)
    for c in choques: bpy.data.objects.remove(c)
    esc.frame_set(1)
    while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
    while me.color_attributes: me.color_attributes.remove(me.color_attributes[0])
    for v in me.vertices: v.co.z = max(v.co.z, 0.003)
    return alta(me, col, var=var)
def bloque(t, p, bis=0.05):
    """Choque para la tela (se borra después)."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=t, verts=bm.verts); bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bis, min(t) * 0.4), segments=2, affect="EDGES")
    me = bpy.data.meshes.new("b"); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new("b", me); o.location = p; bpy.context.collection.objects.link(o); return o
def suelo(): return bloque((6, 6, 0.2), (0, 0, -0.1), 0.01)
def ladrido(f, k=0.02, e=6):
    return lambda v: f
# ----------------------------------------------------------------- colores
LOZA = (0.62, 0.58, 0.48); HUESO = (0.5, 0.45, 0.34); CAFE = (0.12, 0.05, 0.02); LATON = (0.42, 0.3, 0.12); HIERRO = (0.06, 0.055, 0.05); ZINC = (0.26, 0.27, 0.27)
MADERA = (0.16, 0.085, 0.04); PINO = (0.3, 0.19, 0.1); CARTON = (0.3, 0.2, 0.11); NEGRO = (0.012, 0.012, 0.014); VERDE = (0.035, 0.07, 0.035); AMBAR = (0.13, 0.05, 0.012); SABANA = (0.45, 0.42, 0.35)
def manchada(c, m=(0.14, 0.09, 0.04), esc=3.0, s=0):
    return lambda v: tuple(a + (b - a) * min(1, max(0, (noise.noise(v * esc + Vector((s, 0, 0))) - 0.08) * 2.6)) for a, b in zip(c, m))
P = {}
def pieza(f): P[f.__name__] = f; return f
# ================================================================= baño
def grifo(x, y, z, a=1):
    torno([(0.018, 0), (0.018, 0.03), (0.012, 0.035), (0.012, 0.06), (0, 0.062)], LATON, "metal", 10, x=x, y=y, z=z)
    tubo([(x - 0.032, y, z + 0.066), (x + 0.032, y, z + 0.066)], 0.006, LATON, n=6); tubo([(x, y - 0.032, z + 0.066), (x, y + 0.032, z + 0.066)], 0.006, LATON, n=6)
    torno([(0, 0), (0.011, 0), (0.011, 0.01), (0, 0.012)], LOZA, "brillo", 8, x=x, y=y, z=z + 0.068)
def oval(perfil, col, sx, sy, m="brillo", n=28, z=0):
    o = torno(perfil, col, m, n); o.scale = (sx, sy, 1); o.location.z = z; return o
def cal(v):  # loza con chorretes de óxido hacia el desagüe
    k = max(0, noise.noise(Vector((v.x * 9, v.y * 9, v.z * 1.5))) - 0.1) * 1.8
    return tuple(a + (b - a) * min(0.85, k) for a, b in zip(LOZA, (0.26, 0.13, 0.04)))
@pieza
def lavabo():
    torno([(0.13, 0), (0.135, 0.02), (0.12, 0.05), (0.085, 0.1), (0.07, 0.3), (0.075, 0.5), (0.1, 0.62), (0.12, 0.66)], cal, n=20)
    oval([(0.1, 0.62), (0.2, 0.66), (0.265, 0.74), (0.285, 0.8), (0.29, 0.83), (0.28, 0.84), (0.25, 0.83), (0.235, 0.79), (0.2, 0.735), (0.1, 0.705), (0.03, 0.7), (0, 0.7)], cal, 1.08, 0.84)
    caja((0.6, 0.14, 0.05), cal, (0, 0.2, 0.825), bis=0.018, m="brillo"); caja((0.56, 0.025, 0.12), cal, (0, 0.262, 0.89), bis=0.01, m="brillo")
    grifo(-0.16, 0.19, 0.85); grifo(0.16, 0.19, 0.85); torno([(0.02, 0), (0.02, 0.05), (0.014, 0.06)], LATON, "metal", 10, x=0, y=0.2, z=0.85)
    tubo([(0, 0.2, 0.9)] + [(0, 0.2 - 0.055 + 0.055 * math.cos(a), 0.93 + 0.055 * math.sin(a)) for a in [i * PI / 8 for i in range(9)]] + [(0, 0.09, 0.9)], 0.011, LATON)
    torno([(0, 0), (0.026, 0), (0.026, 0.004), (0, 0.004)], NEGRO, "metal", 12, z=0.7005)
    tubo([(0.02, 0.05, 0.62), (0.02, 0.05, 0.5), (0.02, 0.27, 0.46)], 0.018, HIERRO)
@pieza
def vater():
    """Váter antiguo de cisterna alta: la taza, la tapa de madera, el tubo, la cisterna de hierro y su cadena."""
    torno([(0.12, 0), (0.125, 0.03), (0.095, 0.09), (0.085, 0.18), (0.12, 0.27)], cal, n=20).scale = (1, 1.25, 1)
    o = oval([(0.1, 0.24), (0.15, 0.29), (0.175, 0.37), (0.18, 0.395), (0.165, 0.4), (0.14, 0.38), (0.11, 0.31), (0.06, 0.26), (0, 0.25)], cal, 1.05, 1.3); o.location.y = -0.03
    a = oval([(0.115, 0.4), (0.185, 0.4), (0.19, 0.41), (0.185, 0.422), (0.12, 0.422), (0.112, 0.41), (0.115, 0.4)], MADERA, 1.05, 1.3, "brillo"); a.location.y = -0.03
    t = oval([(0, 0), (0.185, 0), (0.19, 0.01), (0.18, 0.02), (0, 0.022)], MADERA, 1.05, 1.3, "brillo"); t.rotation_euler = (math.radians(98), 0, 0); t.location = (0, 0.215, 0.66)
    w = torno([(0, 0), (0.1, 0), (0, 0.001)], (0.1, 0.075, 0.03), "brillo", 16, z=0.29); w.scale = (1, 1.25, 1); w.location.y = -0.03
    tubo([(0, 0.12, 0.3), (0, 0.25, 0.32), (0, 0.27, 0.4), (0, 0.27, 1.62)], 0.022, LATON, n=12); [torno([(0.03, 0), (0.03, 0.03)], LATON, "metal", 10, x=0, y=0.27, z=z) for z in (0.5, 1.1, 1.58)]
    caja((0.5, 0.2, 0.28), manchada((0.09, 0.1, 0.09), (0.2, 0.08, 0.03), 9), (0, 0.24, 1.77), bis=0.02, m="metal"); caja((0.54, 0.24, 0.03), (0.09, 0.1, 0.09), (0, 0.24, 1.925), bis=0.01, m="metal")
    for s in (-1, 1): tubo([(s * 0.18, 0.33, 1.4), (s * 0.18, 0.33, 1.62), (s * 0.18, 0.15, 1.62)], 0.012, HIERRO)
    tubo([(0.2, 0.24, 1.94), (0.2, 0.24, 1.97), (0.3, 0.1, 1.97)], 0.008, HIERRO); tubo([(0.3, 0.1, 1.97), (0.3, 0.1, 1.1)], 0.0035, LATON, n=4); torno([(0, 0), (0.012, 0.005), (0.016, 0.05), (0.01, 0.1), (0, 0.105)], LOZA, "brillo", 10, x=0.3, y=0.1, z=1.0)
@pieza
def radiador():
    n = 9
    for i in range(n):
        x = (i - (n - 1) / 2) * 0.075
        for y in (-0.055, 0.055): o = torno([(0.018, 0.1), (0.026, 0.13), (0.022, 0.2), (0.022, 0.6), (0.026, 0.68), (0.018, 0.71)], manchada((0.3, 0.28, 0.23), (0.16, 0.06, 0.02), 8), "mate", 8, x=x, y=y)
        o = caja((0.05, 0.17, 0.05), manchada((0.3, 0.28, 0.23), (0.16, 0.06, 0.02), 8), (x, 0, 0.7), bis=0.022); o = caja((0.05, 0.17, 0.05), (0.26, 0.24, 0.2), (x, 0, 0.11), bis=0.022)
        if i in (0, n - 1):
            for y in (-0.055, 0.055): torno([(0.03, 0), (0.018, 0.04), (0.02, 0.1)], (0.26, 0.24, 0.2), "mate", 8, x=x, y=y)
    tubo([(0.33, 0, 0.12), (0.4, 0, 0.12), (0.4, 0, 0)], 0.013, HIERRO); torno([(0.02, 0), (0.024, 0.02), (0.01, 0.03)], LATON, "metal", 8, x=0.4, z=0.14)
@pieza
def botiquin():
    """Armarito de espejo, con la puerta entreabierta y frascos dentro. Espalda en Y = 0."""
    B = manchada((0.4, 0.37, 0.3), (0.2, 0.1, 0.04), 8)
    caja((0.44, 0.015, 0.56), B, (0, -0.0075, 0)); [caja((0.015, 0.13, 0.56), B, (s * 0.2125, -0.065, 0)) for s in (-1, 1)]; [caja((0.44, 0.13, 0.015), B, (0, -0.065, z)) for z in (-0.2725, -0.09, 0.09, 0.2725)]
    for z in (-0.265, -0.082, 0.098):
        x = -0.17
        while x < 0.17:
            r = R.uniform(0.013, 0.024); h = R.uniform(0.06, 0.13); torno([(0, 0), (r, 0), (r, h * 0.7), (r * 0.5, h * 0.82), (r * 0.5, h), (0, h)], R.choice([AMBAR, (0.5, 0.48, 0.4), VERDE, (0.05, 0.08, 0.14)]), "brillo", 9, (0, h * 0.71, R.choice(["pastillas", "botica"])) if R.random() < 0.7 else None, x=x + r, y=-0.06 + R.uniform(-0.03, 0.02), z=z); x += 2 * r + R.uniform(0.004, 0.03)
    a = 0.75; c, s = math.cos(a), math.sin(a); cx, cy = -0.22, -0.132
    caja((0.44, 0.018, 0.56), B, (cx + c * 0.22, cy - s * 0.22, 0), (0, 0, -a)); caja((0.38, 0.004, 0.5), (0.2, 0.235, 0.24), (cx + c * 0.22 - s * 0.0105, cy - s * 0.22 - c * 0.0105, 0), (0, 0, -a), 0, "brillo", 0.3)
@pieza
def espejo_bano():
    caja((0.5, 0.02, 0.7), manchada(MADERA, (0.05, 0.03, 0.02), 9), (0, -0.01, 0), bis=0.008); caja((0.42, 0.006, 0.62), lambda v: tuple(q * (1 - 0.8 * max(0, abs(v.x) / 0.21 * 0.5 + abs(v.z) / 0.31 * 0.5 - 0.55 + 0.6 * noise.noise(v * 11))) for q in (0.24, 0.275, 0.28)), (0, -0.022, 0), bis=0, m="brillo", var=0.2)
@pieza
def balda_bano():
    """Balda de cristal con lo de cada mañana: vaso con cepillos, jabón, navaja, brocha, frascos."""
    caja((0.6, 0.13, 0.012), (0.12, 0.15, 0.14), (0, -0.07, 0), m="brillo"); [tubo([(s * 0.25, 0, -0.05), (s * 0.25, -0.02, -0.012), (s * 0.25, -0.13, -0.012)], 0.007, LATON) for s in (-1, 1)]
    vaso(-0.2, -0.07, 0.006, True); jabonera(0.0 - 0.06, -0.075, 0.006); navaja_(0.07, -0.08, 0.006); brocha(0.15, -0.06, 0.006); torno([(0, 0), (0.02, 0), (0.022, 0.09), (0.008, 0.105), (0.008, 0.125), (0, 0.125)], AMBAR, "brillo", 10, (0, 0.09, "botica"), x=0.23, y=-0.065, z=0.006)
def vaso(x, y, z, cep=False, col=(0.3, 0.32, 0.3)):
    torno([(0, 0), (0.03, 0), (0.036, 0.095), (0.033, 0.095), (0.027, 0.008), (0, 0.008)], col, "brillo", 12, x=x, y=y, z=z)
    if cep:
        for i, c in enumerate(((0.35, 0.05, 0.04), (0.05, 0.16, 0.26), (0.4, 0.36, 0.2))):
            a = i * 2.1; p0 = Vector((x, y, z + 0.012)); p1 = Vector((x + 0.05 * math.cos(a), y + 0.03 * math.sin(a), z + 0.19)); tubo([p0, p1], 0.0042, c, "brillo", 6); d = (p1 - p0).normalized(); caja((0.011, 0.012, 0.03), (0.42, 0.38, 0.28), p1 + Vector((0, -0.008, -0.004)), bis=0.002)
def jabonera(x, y, z):
    o = torno([(0, 0), (0.045, 0.002), (0.055, 0.016), (0.05, 0.016), (0.042, 0.007), (0, 0.006)], cal, "brillo", 14, x=x, y=y, z=z); o.scale = (1.1, 0.75, 1); j = torno([(0, 0), (0.03, 0.002), (0.034, 0.011), (0.03, 0.02), (0, 0.022)], manchada((0.42, 0.33, 0.2), (0.12, 0.07, 0.04), 40), "brillo", 12, x=x, y=y, z=z + 0.006); j.scale = (1.15, 0.72, 1)
def navaja_(x, y, z):
    caja((0.13, 0.013, 0.009), HUESO, (x, y, z + 0.005), (0, 0, 0.2), 0.003, "brillo"); caja((0.12, 0.017, 0.0025), (0.4, 0.4, 0.4), (x + 0.045, y - 0.05, z + 0.003), (0, 0, -1.0), 0, "metal"); papel("blanco", 0.01, 0.01)
def brocha(x, y, z):
    torno([(0, 0), (0.017, 0), (0.019, 0.012), (0.011, 0.028), (0.014, 0.045), (0.012, 0.05)], HUESO, "brillo", 12, x=x, y=y, z=z); torno([(0.011, 0.05), (0.014, 0.07), (0.021, 0.098), (0.012, 0.108), (0, 0.11)], (0.2, 0.15, 0.09), "mate", 12, x=x, y=y, z=z, var=0.4)
@pieza
def cepillos(): vaso(0, 0, 0, True)
@pieza
def jabon(): jabonera(0, 0, 0)
@pieza
def navaja(): navaja_(0, 0, 0)
@pieza
def cepillo_pelo():
    """Cepillo de tocador con el pelo negro enredado."""
    o = torno([(0, 0.012), (0.034, 0.012), (0.038, 0.02), (0.032, 0.03), (0, 0.032)], (0.35, 0.28, 0.12), "metal", 14); o.scale = (0.9, 1.5, 1); tubo([(0, -0.05, 0.02), (0, -0.16, 0.02)], 0.009, (0.35, 0.28, 0.12))
    b = torno([(0, 0), (0.028, 0), (0.03, 0.014), (0, 0.014)], NEGRO, "mate", 12, var=0.6); b.scale = (0.9, 1.5, 1)
    for i in range(26):
        a = R.random() * TAU; p = Vector((R.uniform(-0.02, 0.02), R.uniform(-0.04, 0.04), 0.004)); q = [p]
        for k in range(5): a += R.uniform(-0.7, 0.7); p = p + Vector((math.cos(a) * 0.02, math.sin(a) * 0.02, 0)); p.z = 0.002 + 0.004 * R.random(); q.append(p)
        tubo(q, 0.0006, NEGRO, "brillo", 4)
@pieza
def pelo():
    """Mechón de pelo negro mojado (en el lavabo, en el desagüe de la bañera)."""
    for i in range(46):
        a = R.random() * TAU; p = Vector((R.gauss(0, 0.02), R.gauss(0, 0.02), 0.002)); q = [p]
        for k in range(7): a += R.uniform(-0.6, 0.6); p = p + Vector((math.cos(a) * 0.022, math.sin(a) * 0.022, 0)); p.z = 0.0015 + 0.003 * R.random(); q.append(p)
        tubo(q, 0.0008, NEGRO, "brillo", 4)
@pieza
def papel_higienico():
    """Portarrollos de latón en la pared (Y = 0) con el papel colgando."""
    [tubo([(s * 0.07, 0, 0.02), (s * 0.07, -0.07, 0)], 0.007, LATON) for s in (-1, 1)]; tubo([(-0.07, -0.07, 0), (0.07, -0.07, 0)], 0.007, MADERA, "mate"); o = torno([(0.02, -0.05), (0.052, -0.05), (0.052, 0.05), (0.02, 0.05)], (0.45, 0.42, 0.34), "mate", 18); o.rotation_euler = (0, PI / 2, 0); o.location = (0, -0.07, 0)
    rejilla(4, 8, lambda s, t: ((s - 0.5) * 0.1, -0.122 - 0.012 * math.sin(t * 5), -t * 0.3 - (0.02 * noise.noise(Vector((s * 6, 0, 3))) if t > 0.95 else 0)), (0.45, 0.42, 0.34), dos=False)
@pieza
def rollo(): torno([(0.02, 0), (0.055, 0), (0.055, 0.1), (0.02, 0.1), (0.02, 0)], (0.44, 0.41, 0.33), "mate", 18)
@pieza
def escobilla():
    torno([(0, 0), (0.05, 0), (0.055, 0.02), (0.045, 0.1), (0.05, 0.14), (0.044, 0.14), (0.038, 0.1)], cal, "brillo", 14); tubo([(0, 0, 0.1), (0.02, 0, 0.42)], 0.008, MADERA, "mate"); torno([(0.03, 0.06), (0.034, 0.13), (0.01, 0.15)], (0.2, 0.17, 0.1), "mate", 10, var=0.5)
@pieza
def desatascador(): torno([(0.055, 0), (0.062, 0.01), (0.05, 0.05), (0.018, 0.075), (0.016, 0.09), (0, 0.09)], (0.12, 0.03, 0.02), "mate", 16); tubo([(0, 0, 0.08), (0, 0, 0.5)], 0.011, PINO, "mate")
@pieza
def bascula():
    caja((0.29, 0.28, 0.045), manchada((0.3, 0.3, 0.27), (0.16, 0.08, 0.04), 9), (0, 0, 0.03), bis=0.014); caja((0.25, 0.24, 0.006), (0.03, 0.03, 0.03), (0, 0, 0.055), var=0.2); torno([(0, 0), (0.034, 0), (0.036, 0.004), (0, 0.005)], (0.45, 0.43, 0.36), "brillo", 14, x=0, y=0.08, z=0.057)
@pieza
def alfombrilla(): rejilla(16, 11, lambda s, t: ((s - 0.5) * 0.72, (t - 0.5) * 0.46, 0.012 + 0.008 * noise.noise(Vector((s * 5, t * 4, 2))) + 0.03 * max(0, noise.noise(Vector((s * 3, t * 2, 7))) - 0.2)), manchada((0.2, 0.22, 0.19), (0.05, 0.035, 0.02), 6), var=0.2).data
@pieza
def cortina_ducha():
    """Cortina de baño de plástico viejo: 1,3 m a lo largo de X, cuelga de su barra (Z = 0) 1,75 m; medio corrida."""
    n = 11
    def f(s, t):
        a = s * n * TAU * 0.5; amp = 0.045 + 0.02 * noise.noise(Vector((s * 5, 0, 1))); y = amp * math.sin(a) * (0.55 + 0.45 * t) + 0.02 * noise.noise(Vector((s * 4, t * 3, 4))); return ((s - 0.5) * 1.3 + 0.02 * math.sin(a * 2) * t, y, -0.03 - t * 1.72 - 0.03 * max(0, noise.noise(Vector((s * 9, 0, 5)))) * t)
    rejilla(n * 7, 14, f, lambda v: tuple(a + (b - a) * min(1, max(0, (-v.z - 1.15) * 1.4 + 0.9 * noise.noise(v * 5))) for a, b in zip((0.42, 0.4, 0.31), (0.1, 0.085, 0.05))), "brillo", var=0.1)
    for i in range(n + 1): tubo(arco(((i / n - 0.5) * 1.3, 0, -0.012), 0.017, 0, TAU, 8, "yz"), 0.002, LATON, n=4)
@pieza
def barra_ducha():
    """Barra de 1 m a lo largo de X (se estira); sus rosetas van en las puntas."""
    tubo([(0, 0, 0), (1, 0, 0)], 0.011, LATON, n=10)
@pieza
def ducha():
    """Alcachofa de latón con su tubo, en la pared (Y = 0): sube desde los grifos (Z = 0)."""
    tubo([(-0.08, -0.04, 0), (0.08, -0.04, 0)], 0.014, LATON); [grifo(s * 0.09, -0.05, -0.02) for s in (-1, 1)]; tubo([(0, -0.04, 0), (0, -0.04, 1.35)] + [(0, -0.04 - 0.14 + 0.14 * math.cos(a), 1.35 + 0.14 * math.sin(a)) for a in [i * PI / 2 / 5 for i in range(1, 6)]] + [(0, -0.36, 1.5), (0, -0.39, 1.46)], 0.01, LATON)
    o = torno([(0, 0), (0.075, 0), (0.08, 0.01), (0.03, 0.04), (0.012, 0.06)], LATON, "metal", 16); o.location = (0, -0.4, 1.4); o.rotation_euler = (0.25, 0, 0); tubo([(0, -0.02, 0), (0, -0.12, -0.03), (0, -0.14, -0.07)], 0.014, LATON)
@pieza
def tuberias():
    """Tuberías viejas de suelo a techo (3,3 m) para un rincón de baño."""
    for x, r in ((-0.06, 0.022), (0.0, 0.016), (0.05, 0.016)):
        tubo([(x, -0.05, 0), (x, -0.05, 3.3)], r, manchada((0.13, 0.12, 0.1), (0.2, 0.08, 0.03), 5), "metal"); [torno([(r + 0.008, 0), (r + 0.01, 0.015), (r + 0.008, 0.03)], HIERRO, "metal", 10, x=x, y=-0.05, z=z) for z in (0.5 + x, 1.5, 2.6 - x)]
    tubo([(0, -0.05, 0.75), (0.3, -0.05, 0.75), (0.3, -0.03, 0.7)], 0.014, HIERRO); o = torno([(0.028, 0), (0.028, 0.012)], (0.2, 0.03, 0.02), "metal", 10); o.location = (0.05, -0.08, 1.0); o.rotation_euler = (PI / 2, 0, 0)
@pieza
def toalla():
    """Toalla sucia colgada de su barra en la pared (Y = 0, barra en Z = 0)."""
    [tubo([(s * 0.27, 0, 0), (s * 0.27, -0.07, 0)], 0.008, LATON) for s in (-1, 1)]; tubo([(-0.29, -0.07, 0), (0.29, -0.07, 0)], 0.008, LATON)
    def f(s, t):
        u = t * 1.05 - 0.42; y = -0.07 + (0.013 if u < 0 else -0.013) * min(1, abs(u) * 30) + 0.012 * math.sin(s * 14 + u * 3) * min(1, abs(u) * 3); return ((s - 0.5) * 0.4 + 0.012 * noise.noise(Vector((u * 5, 0, 0))), y, 0.013 - abs(u) if abs(u) > 0.01 else 0.013)
    rejilla(22, 26, f, manchada((0.4, 0.36, 0.28), (0.16, 0.05, 0.03), 5, 3))
@pieza
def toalla_suelo(): tela(34, 30, 0.7, 0.5, 0.25, [suelo()], manchada((0.36, 0.32, 0.25), (0.13, 0.035, 0.025), 6), seed=4, arruga=0.09)
@pieza
def taburete_bano(): torno([(0, 0.44), (0.16, 0.44), (0.165, 0.455), (0.155, 0.47), (0, 0.472)], manchada((0.36, 0.34, 0.28), MADERA, 9), "mate", 18); [tubo([(0.1 * math.cos(a), 0.1 * math.sin(a), 0.44), (0.15 * math.cos(a), 0.15 * math.sin(a), 0)], 0.014, manchada((0.36, 0.34, 0.28), MADERA, 9), "mate") for a in (0.8, 2.37, 3.94, 5.5)]
# ================================================================= tarros, latas, loza
def _frasco(h, r, col, et=None, tapa=ZINC): torno([(0, 0), (r, 0), (r * 1.03, 0.006), (r * 1.03, h * 0.22), (r * 1.03, h * 0.72), (r * 0.8, h * 0.84), (r * 0.8, h * 0.88)], col, "brillo", 12, (h * 0.2, h * 0.73, et) if et else None, var=0.35); torno([(r * 0.86, h * 0.87), (r * 0.86, h * 0.99), (0, h)], tapa, "metal", 12)
@pieza
def frasco1(): _frasco(0.17, 0.045, (0.16, 0.03, 0.02), "tarro")
@pieza
def frasco2(): _frasco(0.2, 0.05, (0.13, 0.13, 0.035))
@pieza
def frasco3(): _frasco(0.14, 0.05, (0.24, 0.1, 0.02), "tarro", (0.25, 0.05, 0.03))
@pieza
def frasco4(): _frasco(0.23, 0.06, (0.2, 0.14, 0.08))
def _lata(et, h=0.11, r=0.038, ab=False):
    torno([(0, 0.002), (r, 0), (r, 0.004), (r * 0.98, 0.008), (r * 0.98, h - 0.008), (r, h - 0.004), (r, h), (r * 0.94, h - (0.05 if ab else 0.003)), (0, h - (0.05 if ab else 0.003))], ZINC, "metal", 14, (0.008, h - 0.008, et))
    if ab: o = torno([(0, 0), (r * 0.95, 0), (r * 0.95, 0.002), (0, 0.002)], ZINC, "metal", 14); o.rotation_euler = (1.25, 0, 0); o.location = (0, r + 0.004, h + r * 0.88)
@pieza
def lata1(): _lata("lata1")
@pieza
def lata2(): _lata("lata2", 0.12)
@pieza
def lata3(): _lata("lata3", 0.07, 0.045)
@pieza
def lata_abierta(): _lata("lata1", ab=True)
def _botella(col, et=None, h=0.3, r=0.037): torno([(0, 0.01), (r * 0.8, 0), (r, 0.008), (r, h * 0.2), (r, h * 0.52), (r * 0.9, h * 0.6), (r * 0.42, h * 0.74), (r * 0.38, h * 0.95), (r * 0.46, h * 0.955), (r * 0.44, h), (0, h * 0.99)], col, "brillo", 12, (h * 0.2, h * 0.52, et) if et else None)
@pieza
def botella1(): _botella((0.1, 0.045, 0.012), "licor", 0.27, 0.042)
@pieza
def botella2(): _botella(VERDE, None, 0.31)
@pieza
def botella3(): _botella((0.06, 0.03, 0.01), None, 0.23, 0.031)
@pieza
def botella4(): _botella((0.22, 0.25, 0.22), "botica", 0.2, 0.034)
@pieza
def botella_tumbada(): _botella(VERDE, None, 0.31); o = OBJ[-1]; o.rotation_euler = (PI / 2, 0, 0.5); o.location = (0, 0.12, 0.037)
@pieza
def pastillas():
    torno([(0, 0), (0.021, 0), (0.021, 0.055), (0.019, 0.06)], (0.3, 0.12, 0.02), "brillo", 12, (0, 0.055, "pastillas")); o = torno([(0, 0), (0.023, 0), (0.023, 0.014), (0, 0.014)], LOZA, "mate", 12, x=0.06, y=-0.02)
    for i in range(9): torno([(0, 0), (0.0045, 0), (0.0045, 0.003), (0, 0.003)], (0.5, 0.46, 0.38), "mate", 8, x=R.uniform(0.02, 0.1), y=R.uniform(-0.08, 0.05))
PLATO = [(0, 0.004), (0.05, 0.002), (0.06, 0.004), (0.085, 0.014), (0.12, 0.022), (0.12, 0.025), (0.084, 0.019), (0.055, 0.009), (0, 0.009)]
@pieza
def platos():
    for i in range(8): torno(PLATO, cal, "brillo", 18, x=R.uniform(-0.004, 0.004), y=R.uniform(-0.004, 0.004), z=i * 0.011)
def _comida(z=0.0):
    for i in range(7): o = torno([(0, 0), (0.02, 0.001), (0.018, 0.01), (0, 0.014)], R.choice([(0.12, 0.03, 0.015), (0.2, 0.11, 0.03), (0.07, 0.07, 0.03)]), "brillo", 7, x=R.uniform(-0.045, 0.045), y=R.uniform(-0.045, 0.045), z=z + 0.008, var=0.5); o.scale = (R.uniform(0.6, 1.5), R.uniform(0.6, 1.2), 1)
def _cubierto(x, y, z, a, ten=True):
    c, s = math.cos(a), math.sin(a); f = lambda l, h=0.0, w=0.0: (x + c * l - s * w, y + s * l + c * w, z + h); tubo([f(-0.09), f(0.04, 0.004)], 0.0035, (0.3, 0.29, 0.26), n=5)
    if ten: [tubo([f(0.04, 0.004, w * 0.4), f(0.055, 0.004, w), f(0.09, 0.008, w)], 0.0016, (0.3, 0.29, 0.26), n=4) for w in (-0.009, -0.003, 0.003, 0.009)]
    else: o = torno([(0, 0), (0.016, 0.002), (0.019, 0.007), (0.014, 0.004), (0, 0.003)], (0.3, 0.29, 0.26), "metal", 10); o.scale = (1.5, 1, 1); o.location = f(0.06, 0.001); o.rotation_euler = (0, 0, a)
@pieza
def plato_comido(): torno(PLATO, cal, "brillo", 18); _comida(); _cubierto(0.03, 0.0, 0.026, 0.6)
@pieza
def platos_sucios():
    """Torre de platos sucios torcida, con cubiertos y una taza."""
    z = 0
    for i in range(6): o = torno(PLATO, manchada(LOZA, (0.13, 0.06, 0.02), 20, i), "brillo", 18, x=R.uniform(-0.02, 0.02), y=R.uniform(-0.02, 0.02), z=z); o.rotation_euler = (R.uniform(-0.05, 0.05), R.uniform(-0.05, 0.05), 0); z += 0.02
    _comida(z - 0.012); _cubierto(0.02, 0.01, z + 0.012, 2.2); _cubierto(-0.02, -0.03, z + 0.01, 0.9, False); taza_(-0.03, 0.03, z + 0.0)
def taza_(x, y, z):
    torno([(0, 0.004), (0.024, 0), (0.028, 0.01), (0.038, 0.04), (0.041, 0.075), (0.038, 0.075), (0.034, 0.04), (0.02, 0.02), (0, 0.02)], cal, "brillo", 14, x=x, y=y, z=z); torno([(0, 0), (0.034, 0)], CAFE, "brillo", 14, x=x, y=y, z=z + 0.035); tubo([(x + q[0], y, z + q[2]) for q in arco((0.038, 0, 0.042), 0.021, -1.4, 1.4, 6)], 0.0045, LOZA, "brillo", 6)
@pieza
def taza(): taza_(0, 0, 0)
@pieza
def vaso_solo(): vaso(0, 0, 0); torno([(0, 0), (0.028, 0)], (0.12, 0.05, 0.015), "brillo", 12, z=0.03)
@pieza
def cuenco(): torno([(0, 0.004), (0.035, 0), (0.04, 0.01), (0.075, 0.045), (0.085, 0.07), (0.081, 0.07), (0.07, 0.044), (0.03, 0.014), (0, 0.012)], cal, "brillo", 16); torno([(0, 0), (0.06, 0.001)], (0.14, 0.08, 0.03), "brillo", 16, z=0.032, var=0.6); _cubierto(0.02, 0.02, 0.05, 0.9, False)
@pieza
def olla():
    torno([(0, 0.004), (0.12, 0), (0.13, 0.012), (0.13, 0.16), (0.137, 0.165), (0.126, 0.165), (0.122, 0.02), (0, 0.016)], manchada((0.09, 0.1, 0.11), (0.03, 0.02, 0.015), 12), "brillo", 20); torno([(0, 0), (0.122, 0)], (0.11, 0.055, 0.02), "brillo", 18, z=0.11, var=0.6)
    [tubo([(s * (0.13 + q[0]), q[1], 0.13) for q in arco((0, 0, 0), 0.035, -PI / 2, PI / 2, 6, "xy")], 0.007, HIERRO, n=6) for s in (-1, 1)]; h = tubo([(0.02, 0.02, 0.06), (0.1, 0.06, 0.2), (0.16, 0.09, 0.27)], 0.008, HUESO, "mate", 6)
@pieza
def sarten(): torno([(0, 0.004), (0.11, 0), (0.135, 0.035), (0.139, 0.036), (0.13, 0.034), (0.106, 0.008), (0, 0.009)], NEGRO, "metal", 20); tubo([(0.13, 0, 0.03), (0.2, 0, 0.045), (0.33, 0, 0.05)], 0.01, HIERRO, n=6); torno([(0, 0), (0.09, 0)], (0.12, 0.09, 0.03), "brillo", 16, z=0.0105, var=0.8)
@pieza
def cenicero():
    torno([(0, 0), (0.07, 0), (0.075, 0.03), (0.066, 0.03), (0.055, 0.01), (0, 0.009)], (0.12, 0.09, 0.05), "brillo", 16); torno([(0, 0.02), (0.05, 0.01)], (0.17, 0.165, 0.155), "mate", 12, var=0.6)
    for i in range(13): a = R.random() * TAU; r = R.uniform(0.005, 0.045); c = (r * math.cos(a), r * math.sin(a), 0.022); b = R.random() * TAU; tubo([c, (c[0] + 0.028 * math.cos(b), c[1] + 0.028 * math.sin(b), 0.028)], 0.004, R.choice([(0.5, 0.46, 0.38), (0.36, 0.2, 0.08)]), "mate", 6)
@pieza
def velas_gastadas():
    for x, y, h, r in ((0, 0, 0.09, 0.024), (0.06, 0.02, 0.045, 0.028), (0.02, -0.055, 0.13, 0.02), (-0.05, 0.03, 0.025, 0.032)): torno([(r * 1.9, 0), (r * 1.5, 0.006), (r * 1.05, 0.02), (r, h * 0.7), (r * 1.04, h), (r * 0.6, h - 0.008), (0, h - 0.01)], (0.4, 0.33, 0.21), "brillo", 12, x=x, y=y, var=0.15); tubo([(x, y, h - 0.012), (x + 0.003, y, h + 0.008)], 0.0014, NEGRO, "mate", 4)
@pieza
def carton_huevos(): caja((0.3, 0.1, 0.04), (0.26, 0.24, 0.2), (0, 0, 0.02), bis=0.012); [torno([(0, 0), (0.014, 0.004), (0.02, 0.02), (0.014, 0.04), (0, 0.048)], (0.4, 0.28, 0.18), "brillo", 10, x=(i % 6 - 2.5) * 0.047, y=(i // 6 - 0.5) * 0.045, z=0.022) for i in (0, 1, 3, 7, 10, 11)]
@pieza
def trapo(): tela(26, 26, 0.42, 0.42, 0.18, [suelo()], manchada((0.34, 0.3, 0.23), (0.14, 0.05, 0.03), 7), seed=9, arruga=0.07)
# ================================================================= papeles
@pieza
def cartas_correo():
    for i in range(9): papel(R.choice(["sobre", "sobre2"]), 0.2, 0.125, (R.uniform(-0.07, 0.07), R.uniform(-0.06, 0.06), i * 0.0035), R.uniform(-0.9, 0.9), 0.002)
@pieza
def carta_abierta(): papel("carta", 0.15, 0.21, (0, 0, 0)); papel("sobre", 0.2, 0.125, (0.14, 0.06, 0), 0.5)
@pieza
def naipes():
    """Una partida de cartas a medias."""
    for i in range(14): papel(R.choice(["naipe1", "naipe2", "naipe3", "naipe4", "dorso", "dorso"]), 0.062, 0.09, (R.uniform(-0.2, 0.2), R.uniform(-0.13, 0.13), i * 0.0012), R.uniform(0, TAU), 0.0006)
    for i in range(12): papel("dorso", 0.062, 0.09, (0.27, 0.02, i * 0.0014), 0.2 + R.uniform(-0.04, 0.04), 0.0004)
@pieza
def periodicos():
    for i in range(16): papel("periodico", 0.29, 0.38, (R.uniform(-0.015, 0.015), R.uniform(-0.015, 0.015), i * 0.011), R.uniform(-0.12, 0.12), 0.004); caja((0.28, 0.37, 0.009), (0.34, 0.32, 0.26), (R.uniform(-0.01, 0.01), 0, i * 0.011 - 0.004 if i else 0.004), (0, 0, R.uniform(-0.06, 0.06)), 0.002)
@pieza
def periodico(): papel("periodico", 0.29, 0.38, curva=0.012)
@pieza
def revistas(): [papel("revista", 0.21, 0.28, (R.uniform(-0.05, 0.05), R.uniform(-0.04, 0.04), i * 0.006), R.uniform(-0.8, 0.8), 0.003) for i in range(6)]
@pieza
def fotos(): [papel("foto%d" % (1 + i % 3), 0.14 if i % 3 != 1 else 0.1, 0.105 if i % 3 != 1 else 0.13, (R.uniform(-0.12, 0.12), R.uniform(-0.09, 0.09), i * 0.002), R.uniform(-1, 1), 0.003) for i in range(8)]
@pieza
def papeles_suelo(): [papel(R.choice(["carta", "lista", "receta", "carta", "dibujo"]), 0.15, 0.2, (R.uniform(-0.35, 0.35), R.uniform(-0.3, 0.3), i * 0.002), R.uniform(0, TAU), 0.01) for i in range(7)]
def _clavado(cels, W, H):  # papeles clavados en la pared: miran a −Y
    for i, (c, x, z, w, h) in enumerate(cels):
        g = R.uniform(-0.07, 0.07); o = rejilla(5, 6, lambda s, t: ((s - 0.5) * w, -0.004 - i * 0.0015 - 0.016 * (1 - t) ** 2 * R.uniform(0.7, 1.1), (t - 1) * h + h * 0.5), (1, 1, 1), cel=c, dos=False, var=0.02); o.location = (x, 0, z); o.rotation_euler = (0, g, 0); torno([(0, 0), (0.006, 0.002), (0, 0.006)], (0.3, 0.05, 0.03), "metal", 7, x=x, y=-0.01, z=z + h * 0.44).rotation_euler = (PI / 2, 0, 0)
@pieza
def pared_listas(): _clavado([("lista", -0.2, 0.1, 0.16, 0.22), ("lista2", 0.02, 0.05, 0.16, 0.22), ("receta", 0.25, 0.14, 0.2, 0.12), ("calendario", 0.25, -0.1, 0.17, 0.23), ("plano", -0.16, -0.2, 0.3, 0.26)], 0, 0)
@pieza
def pared_carteles(): _clavado([("cartel1", -0.32, 0.04, 0.26, 0.37), ("cartel2", 0.0, -0.03, 0.26, 0.37), ("cartel3", 0.32, 0.05, 0.26, 0.37), ("periodico", 0.15, -0.36, 0.24, 0.32), ("foto2", -0.17, -0.33, 0.1, 0.13)], 0, 0)
@pieza
def calendario(): _clavado([("calendario", 0, 0, 0.26, 0.36)], 0, 0)
def _libro(w, h, g, col): caja((g, w, h), col, (0, 0, h / 2), bis=0.002, var=0.12); caja((g * 0.8, w * 0.97, h * 0.97), (0.4, 0.36, 0.26), (0, 0.004, h / 2), bis=0)
COLS = [(0.12, 0.025, 0.02), (0.03, 0.055, 0.035), (0.03, 0.035, 0.07), (0.16, 0.1, 0.05), (0.05, 0.035, 0.025), (0.18, 0.13, 0.07), (0.09, 0.03, 0.045)]
def _fila(n, hu=0):
    x = 0
    while x < n:
        g = R.uniform(0.018, 0.05); h = R.uniform(0.17, 0.245); k = len(OBJ); _libro(R.uniform(0.13, 0.17), h, g, R.choice(COLS)); inc = 0.22 if R.random() < hu else 0
        for o in OBJ[k:]: o.location.x = x + g / 2 + (0.03 if inc else 0); o.rotation_euler = (0, inc, 0); o.location.z = h / 2 + (0.003 if inc else 0)
        x += g + 0.002 + (0.055 if inc else 0)
    for o in OBJ: o.location.x -= x / 2
@pieza
def libros1(): _fila(0.34, 0.1)
@pieza
def libros2(): _fila(0.24, 0.15)
@pieza
def libros3(): _fila(0.5, 0.06)
@pieza
def libros_tumbados():
    z = 0
    for i in range(6): g = R.uniform(0.02, 0.05); caja((R.uniform(0.15, 0.18), R.uniform(0.21, 0.26), g), R.choice(COLS), (R.uniform(-0.015, 0.015), R.uniform(-0.015, 0.015), z + g / 2), (0, 0, R.uniform(-0.35, 0.35)), 0.002, var=0.12); z += g
@pieza
def libro_abierto(): [rejilla(8, 3, lambda s, t, q=q: (q * s * 0.15, (t - 0.5) * 0.23, 0.012 + 0.022 * math.sin(s * PI) * (1 - s * 0.6)), (0.42, 0.37, 0.27) if q < 0 else (0.42, 0.37, 0.27)) for q in (-1, 1)]; caja((0.33, 0.25, 0.008), COLS[0], (0, 0, 0.004), bis=0.002)
# ================================================================= cajas, bolsas, ropa
def _carton(w, l, h, et=None, ab=False):
    c = manchada(CARTON, (0.13, 0.08, 0.045), 4, w * 50); e = 0.006
    if not ab:
        caja((w, l, h), c, (0, 0, h / 2), bis=0.005); caja((w * 1.002, 0.05, 0.002), (0.3, 0.25, 0.16), (0, 0, h + 0.001), bis=0, m="brillo")
    else:
        caja((w, l, e), c, (0, 0, e / 2)); [caja((w, e, h), c, (0, s * (l / 2 - e / 2), h / 2), bis=0) for s in (-1, 1)]; [caja((e, l, h), c, (s * (w / 2 - e / 2), 0, h / 2), bis=0) for s in (-1, 1)]
        for s in (-1, 1): caja((w * 0.5, l, 0.005), c, (s * (w * 0.5 + w * 0.21), 0, h - 0.06), (0, s * 0.55, 0), 0); caja((w, l * 0.34, 0.005), c, (0, s * (l * 0.5 + l * 0.12), h - 0.07), (-s * 0.9, 0, 0), 0)
    if et: o = rejilla(1, 1, lambda s, t: ((s - 0.5) * min(w * 0.8, 0.3), -l / 2 - 0.004, h * 0.5 + (t - 0.5) * 0.14), (1, 1, 1), cel=et, dos=False, var=0)
@pieza
def carton1(): _carton(0.46, 0.36, 0.32, "caja")
@pieza
def carton2(): _carton(0.38, 0.3, 0.26, "caja2")
@pieza
def carton3(): _carton(0.55, 0.42, 0.38)
@pieza
def carton_abierto():
    _carton(0.5, 0.4, 0.34, "caja2", True)
    for i in range(7): o = caja((0.24, 0.09, 0.07), R.choice([(0.05, 0.03, 0.02), (0.2, 0.05, 0.04), (0.1, 0.1, 0.11), (0.22, 0.17, 0.12)]), (R.uniform(-0.12, 0.12), R.uniform(-0.1, 0.1), 0.2 + 0.018 * i), (R.uniform(-0.4, 0.4), R.uniform(-0.4, 0.4), R.random() * 3), 0.03)
def _bolsa(s, r, h):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=26, ring_count=18, radius=1); o = bpy.context.object; me = o.data
    for v in me.vertices:
        a = math.atan2(v.co.y, v.co.x); z = v.co.z; q = noise.noise(v.co * 1.4 + Vector((s, 0, 0))) * 0.2 + noise.noise(v.co * 4 + Vector((s, 5, 0))) * 0.07
        if z > 0.62: k = (z - 0.62) / 0.38; w = (1 - k) * 0.78 * (1 + 0.2 * math.sin(a * 9 + s)) + 0.07; zz = 0.8 + k * 0.32
        else: w = math.sqrt(max(0, 1 - z * z)) * 0.2 + 0.86 if z > -0.7 else 0.86 * math.sqrt(max(0, 1 - z * z)) / 0.714; zz = max(0, (z + 0.8) / 1.42) * 0.82
        w *= 1 + q + 0.02 * math.sin(a * 17 + z * 5) * (0.4 + max(0, z)); v.co = Vector((r * w * math.cos(a), r * w * math.sin(a), h * zz * (1 + 0.1 * q)))
    m2 = me.copy(); bpy.data.objects.remove(o)
    while m2.uv_layers: m2.uv_layers.remove(m2.uv_layers[0])
    alta(m2, NEGRO, "brillo"); [rejilla(5, 3, lambda s, t, b=b: (0.03 * math.cos(b) + t * 0.1 * math.cos(b) - (s - 0.5) * 0.12 * t * math.sin(b), 0.03 * math.sin(b) + t * 0.1 * math.sin(b) + (s - 0.5) * 0.12 * t * math.cos(b), h * 0.9 + 0.07 * t + 0.015 * math.sin(s * 20)), NEGRO, "brillo") for b in (0.5, 2.4, 4.4)]
@pieza
def bolsa1(): _bolsa(1, 0.26, 0.5)
@pieza
def bolsa2(): _bolsa(7, 0.32, 0.42)
@pieza
def basura():
    """Cubo de zinc rebosando."""
    torno([(0, 0.005), (0.15, 0), (0.155, 0.01), (0.19, 0.42), (0.197, 0.425), (0.184, 0.425), (0.17, 0.2)], manchada(ZINC, (0.14, 0.07, 0.03), 9), "metal", 22); [tubo([(q[0], q[1], 0.36) for q in arco((s * 0.185, 0, 0), 0.03, -1.5 + (0 if s > 0 else PI), 1.5 + (0 if s > 0 else PI), 5, "xy")], 0.006, HIERRO, n=5) for s in (-1, 1)]
    k = len(OBJ); torno([(0, 0.44), (0.1, 0.42), (0.182, 0.36)], (0.1, 0.075, 0.045), "mate", 16, var=1.2)
    for f, p, r in ((lata_abierta, (0.05, 0.04, 0.42), (1.2, 0.3, 0)), (botella3, (-0.08, 0.03, 0.4), (0.9, 0.8, 0)), (lata2, (-0.02, -0.09, 0.42), (1.5, 0, 0.6)), (periodico, (0.06, -0.05, 0.46), (0.5, 0.4, 0.8))):
        k = len(OBJ); f(); M = Matrix.Translation(p) @ __import__("mathutils").Euler(r).to_matrix().to_4x4()
        bpy.context.view_layer.update()
        for o in OBJ[k:]: o.matrix_world = M @ o.matrix_world
ROPA = [(0.11, 0.03, 0.03), (0.05, 0.06, 0.09), (0.22, 0.19, 0.14), (0.08, 0.075, 0.06), (0.28, 0.24, 0.18)]
def _ropa(n, seed, esp=0.15):
    for i in range(n): o = tela(26, 26, R.uniform(0.6, 0.85), R.uniform(0.5, 0.7), 0.3 + 0.02 * i, [suelo()] + ([bloque((0.3, 0.3, 0.07 * i), (0, 0, 0.035 * i), 0.03)] if i else []), manchada(ROPA[(i + seed) % 5], (0.04, 0.03, 0.02), 5, i), seed=seed * 3 + i, arruga=0.1, pasos=38); o.location = (R.uniform(-esp, esp), R.uniform(-esp, esp), 0); o.rotation_euler = (0, 0, R.random() * 6)
@pieza
def ropa1(): _ropa(1, 1)
@pieza
def ropa2(): _ropa(3, 2)
@pieza
def ropa3(): _ropa(1, 4)
@pieza
def sabanas_dobladas(): [caja((0.4, 0.3, 0.035), manchada(SABANA, (0.2, 0.13, 0.07), 5, i), (R.uniform(-0.01, 0.01), R.uniform(-0.01, 0.01), 0.018 + i * 0.036), (0, 0, R.uniform(-0.05, 0.05)), 0.014) for i in range(5)]
@pieza
def manta_sillon(): tela(34, 40, 0.8, 1.15, 0.62, [suelo(), bloque((1.2, 0.5, 0.42), (0, -0.2, 0.21)), bloque((1.2, 0.2, 0.5), (0, 0.2, 0.25))], manchada((0.12, 0.05, 0.035), (0.05, 0.04, 0.03), 8), seed=2)
@pieza
def cama_deshecha():
    """Colchón, sábana revuelta, almohadas y manta medio caída para una cama de 1,4 × 1,9 (se escala). Base en Z = 0."""
    caja((1.36, 1.86, 0.17), manchada((0.36, 0.32, 0.25), (0.17, 0.1, 0.05), 3), (0, 0, 0.085), bis=0.05)
    [setattr(caja((0.55, 0.36, 0.13), manchada((0.42, 0.38, 0.3), (0.2, 0.13, 0.06), 5, s), (s * 0.33, 0.7, 0.24), (0.12, 0, s * 0.12), 0.06), "name", "a") for s in (-1, 1)]
    for o in OBJ[-2:]: mo = o.modifiers.new("s", "SUBSURF"); mo.levels = 2; aplica(o)
    for p in [p for o in OBJ[-2:] for p in o.data.polygons]: p.use_smooth = True
    t = tela(46, 46, 1.65, 1.3, 0.45, [bloque((1.36, 1.86, 0.17), (0, 0, 0.085)), bloque((0.5, 0.35, 0.12), (0.3, -0.1, 0.2), 0.05), bloque((8, 8, 0.1), (0, 0, -0.45))], manchada(SABANA, (0.2, 0.1, 0.05), 3, 8), seed=6, arruga=0.07); t.location.y = -0.25
@pieza
def cama_manta(): t = tela(44, 40, 1.3, 1.1, 0.5, [bloque((1.36, 1.86, 0.2), (0, 0, 0.1)), bloque((8, 8, 0.1), (0, 0, -0.45))], manchada((0.09, 0.04, 0.035), (0.04, 0.03, 0.02), 6), seed=11, arruga=0.08)
@pieza
def mueble_tapado1(): tela(56, 48, 2.7, 1.9, 1.15, [suelo(), bloque((1.6, 0.7, 0.45), (0, -0.05, 0.225)), bloque((1.6, 0.22, 0.9), (0, 0.28, 0.45)), bloque((0.22, 0.7, 0.62), (-0.75, -0.05, 0.31)), bloque((0.22, 0.7, 0.62), (0.75, -0.05, 0.31))], manchada(SABANA, (0.2, 0.14, 0.08), 2, 1), seed=1, pasos=55)
@pieza
def mueble_tapado2(): tela(44, 44, 1.75, 1.75, 1.3, [suelo(), bloque((0.6, 0.55, 0.45), (0, -0.05, 0.225)), bloque((0.6, 0.14, 1.1), (0, 0.24, 0.55))], manchada(SABANA, (0.2, 0.14, 0.08), 2, 5), seed=3, pasos=55)
@pieza
def mueble_tapado3(): tela(50, 50, 2.1, 1.9, 1.75, [suelo(), bloque((0.9, 0.45, 1.55), (0, 0, 0.775))], manchada(SABANA, (0.2, 0.14, 0.08), 2, 9), seed=5, pasos=55)
@pieza
def tendedero():
    """Cuerda de 3 m a lo largo de X (Z = 0) con sábanas y ropa tendidas."""
    comba = lambda x: -0.09 * (1 - (x / 1.5) ** 2); tubo([(x / 10, 0, comba(x / 10)) for x in range(-15, 16)], 0.004, (0.3, 0.25, 0.16), "mate", 5)
    for x, w, h, c in ((-0.95, 0.75, 1.2, SABANA), (-0.2, 0.5, 0.62, (0.3, 0.27, 0.22)), (0.42, 0.45, 0.72, (0.1, 0.09, 0.1)), (1.05, 0.6, 0.9, (0.38, 0.33, 0.26))):
        rejilla(20, 18, lambda s, t: (x + (s - 0.5) * w * (1 - 0.06 * math.sin(t * PI)), 0.035 * math.sin(s * 13 + x * 5) * t + 0.03 * noise.noise(Vector((s * 3, t * 2, x))), comba(x + (s - 0.5) * w) - t * h * (1 + 0.04 * noise.noise(Vector((s * 5, 0, x))))), manchada(c, (0.15, 0.05, 0.03), 3, x)); [caja((0.012, 0.02, 0.06), PINO, (x + s * w * 0.42, 0, comba(x + s * w * 0.42) + 0.005)) for s in (-1, 1)]
@pieza
def abrigo():
    """Abrigo viejo colgado de un gancho en la pared (gancho en Z = 0, pared en Y = 0)."""
    tubo([(0, 0, 0), (0, -0.05, -0.01), (0, -0.06, 0.03)], 0.007, HIERRO)
    c = R.choice([(0.05, 0.045, 0.04), (0.09, 0.06, 0.035)])
    def f(s, t):
        a = (s - 0.5) * 2; w = 0.05 + 0.17 * min(1, t * 6) + 0.07 * t; d = 0.09 * (1 - a * a) ** 0.5 if abs(a) < 1 else 0; return (a * w, -0.03 - d - 0.02 * math.sin(a * 11) * t, -t * 1.08 - 0.05 * abs(a) * (1 - t))
    rejilla(26, 22, f, manchada(c, (0.03, 0.025, 0.02), 6), var=0.2)
    for s in (-1, 1): rejilla(12, 14, lambda u, t: (s * (0.19 + 0.05 * t) + 0.055 * math.cos(u * TAU), -0.07 + 0.05 * math.sin(u * TAU), -0.1 - t * 0.62), manchada(c, (0.03, 0.025, 0.02), 6), dos=False, var=0.2)
@pieza
def cinturones():
    """Percha de tablas en la pared con cinturón, delantal manchado, cuerda y un farol. Pared en Y = 0."""
    caja((1.0, 0.025, 0.1), manchada(PINO, MADERA, 6), (0, -0.0125, 0)); [tubo([(x, -0.02, 0), (x, -0.09, -0.01), (x, -0.095, 0.03)], 0.007, HIERRO) for x in (-0.4, -0.13, 0.13, 0.4)]
    rejilla(16, 18, lambda s, t: (-0.13 + (s - 0.5) * (0.08 + 0.42 * min(1, t * 2.5)), -0.06 - 0.03 * math.sin(s * 9) * t, -0.02 - t * 0.85), manchada((0.3, 0.24, 0.17), (0.13, 0.02, 0.015), 5), var=0.2); [tubo([(0.4 + q[0] * (0.09 + i * 0.006), -0.05 - i * 0.008, -0.17 + q[2] * (0.17 + i * 0.008)) for q in arco((0, 0, 0), 1, 0, TAU, 18)], 0.009, (0.24, 0.19, 0.11), "mate", 6) for i in range(5)]
    tubo([(-0.4, -0.08, -0.01), (-0.43, -0.05, -0.3), (-0.4, -0.05, -0.62), (-0.36, -0.05, -0.3), (-0.4, -0.08, -0.01)], 0.012, (0.05, 0.025, 0.015), "mate", 4)
@pieza
def cacerolas():
    """Barra de cocina en la pared (Y = 0, barra en Z = 0) con cazos, sartenes, cucharón y espumadera."""
    [tubo([(s * 0.62, 0, 0), (s * 0.62, -0.06, 0)], 0.008, HIERRO) for s in (-1, 1)]; tubo([(-0.66, -0.06, 0), (0.66, -0.06, 0)], 0.008, HIERRO)
    for i, (x, r, h, c) in enumerate(((-0.5, 0.13, 0.04, NEGRO), (-0.2, 0.1, 0.1, (0.3, 0.13, 0.05)), (0.07, 0.115, 0.04, HIERRO), (0.3, 0.08, 0.08, (0.3, 0.13, 0.05)))):
        tubo([(x, -0.06, 0.012), (x, -0.07, -0.02), (x, -0.045, -0.05), (x, -0.045, -0.22)], 0.007, HIERRO, n=6); o = torno([(0, 0), (r * 0.9, 0), (r, h), (r * 0.96, h), (r * 0.86, 0.006), (0, 0.006)], manchada(c, NEGRO, 12, i), "metal", 18); o.rotation_euler = (PI / 2, 0, 0); o.location = (x, -0.02, -0.22 - r)
    for x, k in ((0.46, 0), (0.55, 1)): tubo([(x, -0.065, 0.01), (x, -0.05, -0.02), (x, -0.04, -0.3)], 0.005, ZINC, n=5); o = torno([(0, 0), (0.035, 0.008), (0.042, 0.03), (0.038, 0.03), (0, 0.008)] if k else [(0, 0), (0.045, 0), (0.045, 0.004), (0, 0.004)], ZINC, "metal", 12); o.rotation_euler = (PI / 2, 0, 0); o.location = (x, -0.03, -0.335)
# ================================================================= sótano y trastos
@pieza
def lena():
    for f in range(5):
        for i in range(9 - f % 2): o = torno([(0, 0), (R.uniform(0.045, 0.062), 0), (R.uniform(0.045, 0.062), 0.42), (0, 0.42)], lambda v: (0.24, 0.16, 0.09) if (v.z < 0.001 or v.z > 0.419) and math.hypot(v.x, v.y) < 0.03 else (0.06, 0.045, 0.03), "mate", 8, var=0.3); o.rotation_euler = (PI / 2, R.random() * 6, 0); o.location = ((i - 4 + 0.5 * (f % 2)) * 0.118, 0.21 + R.uniform(-0.03, 0.03), 0.06 + f * 0.104)
@pieza
def bicicleta():
    """Bicicleta de paseo oxidada, apoyada (inclinada hacia +Y)."""
    X = (0.09, 0.12, 0.1); k = len(OBJ); ra, rd = Vector((-0.52, 0, 0.34)), Vector((0.55, 0, 0.34))
    for c in (ra, rd): tubo(arco(c, 0.32, 0, TAU, 30)[:-1], 0.018, NEGRO, "mate", 8, True); tubo(arco(c, 0.298, 0, TAU, 30)[:-1], 0.008, ZINC, "metal", 6, True); [tubo([c + Vector((0, 0.02 * (-1) ** i, 0)), c + Vector((0.296 * math.cos(a), 0, 0.296 * math.sin(a)))], 0.0013, ZINC, "metal", 4) for i, a in enumerate([TAU * i / 20 for i in range(20)])]; tubo([c - Vector((0, 0.05, 0)), c + Vector((0, 0.05, 0))], 0.02, HIERRO)
    pe, si, di = Vector((-0.06, 0, 0.3)), Vector((-0.2, 0, 0.78)), Vector((0.36, 0, 0.82))
    for a, b in ((pe, si), (pe, di), (si + Vector((0.03, 0, -0.1)), di - Vector((0, 0, 0.05)))): tubo([a, b], 0.015, manchada(X, (0.18, 0.07, 0.03), 9), "metal")
    for s in (-1, 1): tubo([ra + Vector((0, 0.045 * s, 0)), si + Vector((0, 0.012 * s, -0.06))], 0.008, X); tubo([ra + Vector((0, 0.045 * s, 0)), pe], 0.008, X); tubo([rd + Vector((0, 0.045 * s, 0)), Vector((0.42, 0.04 * s, 0.62)), di + Vector((0.02, 0, -0.1))], 0.009, X)
    tubo([di + Vector((0.03, 0, -0.14)), Vector((0.32, 0, 0.98))], 0.013, ZINC); tubo([(0.2, -0.28, 0.97), (0.33, -0.2, 1.0), (0.33, 0, 0.98), (0.33, 0.2, 1.0), (0.2, 0.28, 0.97)], 0.011, ZINC); tubo([si, si + Vector((-0.03, 0, 0.12))], 0.013, ZINC); o = caja((0.27, 0.2, 0.07), (0.07, 0.035, 0.02), si + Vector((-0.05, 0, 0.15)), bis=0.03); torno([(0.09, -0.004), (0.095, 0), (0.09, 0.004)], HIERRO, "metal", 18).location = pe; OBJ[-1].rotation_euler = (PI / 2, 0, 0)
    for s in (-1, 1): tubo([pe, pe + Vector((0.1 * s, 0.06 * s, -0.13 * s)), pe + Vector((0.1 * s, 0.13 * s, -0.13 * s))], 0.008, HIERRO)
    tubo([(-0.8, 0, 0.5)] + arco(ra, 0.355, 2.6, 0.7, 10), 0.012, X); bpy.context.view_layer.update()
    for o in OBJ[k:]: o.matrix_world = Matrix.Rotation(-0.16, 4, "X") @ o.matrix_world
@pieza
def panel_herramientas():
    """Tablero de herramientas de 1,3 × 0,8 m en la pared (Y = 0)."""
    caja((1.3, 0.02, 0.8), manchada(PINO, (0.06, 0.04, 0.03), 4), (0, -0.01, 0))
    def martillo(x, z): tubo([(x, -0.04, z - 0.28), (x, -0.04, z)], 0.013, PINO, "mate"); caja((0.13, 0.03, 0.032), HIERRO, (x, -0.04, z), bis=0.008, m="metal")
    martillo(-0.55, 0.3); martillo(-0.38, 0.28)
    q = rejilla(20, 1, lambda s, t: (-0.2 + s * 0.45, -0.035, 0.18 - (0.06 + 0.07 * (1 - s)) * (1 - t) - (0.008 * (int(s * 20) % 2) if t < 0.5 else 0)), ZINC, "metal"); caja((0.12, 0.025, 0.14), MADERA, (-0.25, -0.035, 0.12), bis=0.02)
    for i in range(6): x = 0.1 + i * 0.085; h = 0.12 + i * 0.022; tubo([(x, -0.035, -0.06), (x, -0.035, -0.06 - h)], 0.007, ZINC); torno([(0.012, 0), (0.017, 0.012), (0.012, 0.024)], ZINC, "metal", 6, x=x, y=-0.035, z=-0.07)
    for x in (-0.5, -0.36, -0.22, -0.08): tubo([(x, -0.035, -0.02), (x, -0.035, -0.12)], 0.013, R.choice([(0.2, 0.04, 0.02), MADERA, (0.2, 0.15, 0.03)]), "brillo"); tubo([(x, -0.035, -0.12), (x, -0.035, -0.28)], 0.0045, ZINC, n=6)
    for s in (-1, 1): tubo([(0.42 + s * 0.05, -0.035, 0.02), (0.42 + s * 0.045, -0.035, 0.16), (0.42 - s * 0.012, -0.035, 0.24), (0.42 - s * 0.015, -0.035, 0.31)], 0.009, HIERRO, n=6)
    for i in range(3): tubo(arco((0.57, -0.035 - i * 0.012, 0.18), 0.09 + i * 0.004, 0, TAU, 16), 0.007, (0.2, 0.16, 0.1), "mate", 5)
@pieza
def cuerda_rollo(): [tubo([(q[0], q[1], 0.012 + i * 0.02) for q in arco((R.uniform(-0.01, 0.01), R.uniform(-0.01, 0.01), 0), 0.15 - (i % 2) * 0.02, 0, TAU, 20, "xy")], 0.011, (0.26, 0.2, 0.12), "mate", 6) for i in range(5)]
@pieza
def cubo_fregona(): torno([(0, 0.004), (0.12, 0), (0.15, 0.26), (0.155, 0.262), (0.145, 0.26), (0.13, 0.15), (0, 0.15)], manchada(ZINC, (0.12, 0.05, 0.03), 9), "metal", 18); torno([(0, 0), (0.135, 0)], (0.09, 0.02, 0.015), "brillo", 18, z=0.17); tubo([(0.02, 0.03, 0.12), (0.18, 0.12, 1.35)], 0.012, PINO, "mate"); torno([(0.02, 0.24), (0.07, 0.17), (0.06, 0.15)], (0.2, 0.15, 0.11), "mate", 10, x=0.03, y=0.03, var=0.6)
@pieza
def cestas(): [torno([(0, 0), (0.1 + i * 0.01, 0), (0.13 + i * 0.01, 0.12), (0.12 + i * 0.01, 0.12), (0.09, 0.01), (0, 0.01)], (0.24, 0.16, 0.08), "mate", 16, z=i * 0.035, var=0.4) for i in range(3)]
@pieza
def caja_madera():
    for z in (0.05, 0.14, 0.23): [caja((0.5, 0.012, 0.075), manchada(PINO, (0.08, 0.05, 0.03), 5), (0, s * 0.16, z)) for s in (-1, 1)]; [caja((0.012, 0.32, 0.075), manchada(PINO, (0.08, 0.05, 0.03), 5), (s * 0.244, 0, z)) for s in (-1, 1)]
    caja((0.5, 0.32, 0.012), PINO, (0, 0, 0.008))
@pieza
def trampas(): caja((0.1, 0.05, 0.012), PINO, (0, 0, 0.006)); tubo([(-0.02, -0.018, 0.014), (0.045, -0.018, 0.014), (0.045, 0.018, 0.014), (-0.02, 0.018, 0.014)], 0.0016, ZINC, n=4)
@pieza
def rueda(): o = tubo(arco((0, 0, 0), 0.25, 0, TAU, 28, "xy")[:-1], 0.075, NEGRO, "mate", 16, True); o.location.z = 0.075
@pieza
def pajaros_secos(): [tubo([(math.cos(a) * 0.02, math.sin(a) * 0.02, 0), (math.cos(a) * 0.06 + R.uniform(-0.02, 0.02), math.sin(a) * 0.06, -0.25), (math.cos(a) * 0.09, math.sin(a) * 0.09, -0.38)], 0.003, (0.16, 0.13, 0.06), "mate", 4) for a in [i * 0.42 for i in range(15)]]; [torno([(0, 0), (0.018, 0.01), (0.012, 0.035), (0, 0.045)], R.choice([(0.18, 0.08, 0.06), (0.17, 0.14, 0.06)]), "mate", 6, x=R.gauss(0, 0.05), y=R.gauss(0, 0.05), z=-0.4 + R.uniform(0, 0.1), var=0.5) for i in range(18)]
# ----------------------------------------------------------------- lo que se mueve solo (greywood/paranormal.gd)
# Cada parte va en su GLB con el origen en su eje de giro. Avanzan hacia +X; la rueda gira alrededor de Y (Z en Godot).
OXID = (0.17, 0.065, 0.025); ROJO = (0.2, 0.022, 0.014); VERDOSO = (0.05, 0.085, 0.06)
def _rueda(r, gr, n, goma=NEGRO, llanta=ZINC, buje=0.018, ancho=0.05, rad=0.0014):
    tubo(arco((0, 0, 0), r - gr, 0, TAU, 40)[:-1], gr, manchada(goma, (0.05, 0.045, 0.035), 14), "mate", 10, True)
    tubo(arco((0, 0, 0), r - gr * 2.25, 0, TAU, 40)[:-1], gr * 0.62, manchada(llanta, OXID, 12), "metal", 6, True)
    for i in range(n):
        a = TAU * i / n; s = 1 if i % 2 else -1; b = a + 0.5 * (1 if i % 4 < 2 else -1)
        tubo([(buje * math.cos(b), s * ancho * 0.42, buje * math.sin(b)), ((r - gr * 2.4) * math.cos(a), 0, (r - gr * 2.4) * math.sin(a))], rad, ZINC, "metal", 4)
    tubo([(0, -ancho / 2, 0), (0, ancho / 2, 0)], buje, manchada(HIERRO, OXID, 20), "metal", 10); tubo([(0, -ancho / 2 - 0.02, 0), (0, ancho / 2 + 0.02, 0)], 0.007, HIERRO)
def _asiento(c, l, w, col):
    """Sillín de cuero cuarteado: ancho atrás, estrecho delante, con sus muelles."""
    o = rejilla(12, 8, lambda s, t: (c[0] + (s - 0.5) * l, c[1] + (t - 0.5) * w * (1.0 - 0.72 * max(0, s - 0.3) / 0.7) , c[2] + 0.012 * math.cos((s - 0.4) * 5) - 0.055 * (abs(t - 0.5) * 2) ** 2.4 + 0.012 * max(0, 0.25 - s) * 4), manchada(col, (0.03, 0.018, 0.01), 22), "mate", var=0.25)
    for s in (-1, 1): tubo([(c[0] - l * 0.32 + 0.011 * math.cos(k * 1.1), c[1] + s * w * 0.27 + 0.011 * math.sin(k * 1.1), c[2] - 0.06 + k * 0.0022) for k in range(24)], 0.0025, HIERRO, "metal", 4)
    return o
@pieza
def an_bici_rueda(): _rueda(0.335, 0.018, 32); caja((0.022, 0.004, 0.012), (0.3, 0.12, 0.02), (0.2, 0.012, 0.0), m="brillo")
@pieza
def an_bici_cuadro():
    """Origen: el suelo, a mitad entre los dos ejes (ruedas en x = -0,52 y 0,55, a 0,335 de alto)."""
    X = manchada((0.03, 0.06, 0.055), OXID, 9); ra = Vector((-0.52, 0, 0.335)); pe, si, dt = Vector((-0.06, 0, 0.29)), Vector((-0.2, 0, 0.74)), Vector((0.345, 0, 0.72)); db = Vector((0.375, 0, 0.62))
    tubo([dt, db], 0.021, X); tubo([pe, si], 0.0155, X); tubo([si - Vector((-0.015, 0, 0.05)), dt - Vector((0, 0, 0.015))], 0.0155, X); tubo([pe, db + Vector((0, 0, 0.01))], 0.0175, X); tubo([pe - Vector((0, 0.035, 0)), pe + Vector((0, 0.035, 0))], 0.022, X)
    for s in (-1, 1): tubo([ra + Vector((0, 0.052 * s, 0)), si + Vector((0.0, 0.018 * s, -0.05))], 0.0075, X); tubo([ra + Vector((0, 0.052 * s, 0)), pe + Vector((-0.03, 0.028 * s, 0))], 0.0085, X)
    tubo([si, si + Vector((-0.035, 0, 0.11))], 0.0125, ZINC); _asiento(si + Vector((-0.03, 0, 0.165)), 0.26, 0.2, (0.075, 0.032, 0.016))
    # guardabarros de chapa, cadena con su cubrecadena, portabultos y pata de cabra
    g = [(ra.x + 0.365 * math.cos(a), 0, ra.z + 0.365 * math.sin(a)) for a in [0.35 + i * 0.17 for i in range(16)]]
    rejilla(15, 4, lambda s, t: (lambda q, k: (q[0] - k * (q[0] - ra.x) * 0.05, (t - 0.5) * 0.062, q[2] - k * (q[2] - ra.z) * 0.05))(g[min(15, int(round(s * 15)))], (abs(t - 0.5) * 2) ** 2), manchada((0.03, 0.06, 0.055), OXID, 11), "metal")
    tubo([(-0.06, 0.05, 0.38), (-0.51, 0.05, 0.372)], 0.004, HIERRO, "metal", 6); tubo([(-0.06, 0.05, 0.2), (-0.51, 0.05, 0.3)], 0.004, HIERRO, "metal", 6)
    caja((0.5, 0.004, 0.075), manchada((0.03, 0.06, 0.055), OXID, 8), (-0.27, 0.062, 0.375), (0, 0.02, 0), m="metal")
    for y in (-0.05, 0, 0.05): tubo([(-0.24, y, 0.73), (-0.74, y, 0.73)], 0.005, HIERRO)
    for x in (-0.3, -0.5, -0.72): tubo([(x, -0.055, 0.73), (x, 0.055, 0.73)], 0.005, HIERRO)
    for s in (-1, 1): tubo([(-0.7, 0.055 * s, 0.73), ra + Vector((0, 0.06 * s, 0.01))], 0.004, HIERRO)
    torno([(0, 0), (0.022, 0.002), (0.026, 0.02), (0, 0.022)], (0.25, 0.01, 0.006), "brillo", 14).matrix_world = Matrix.Translation((-0.745, 0, 0.7)) @ Matrix.Rotation(-PI / 2, 4, "Y")
@pieza
def an_bici_pedales():
    """Origen: el eje del pedalier. Plato en +Y."""
    o = torno([(0.085, -0.002), (0.096, -0.002), (0.096, 0.002), (0.085, 0.002), (0.085, -0.002)], manchada(ZINC, OXID, 16), "metal", 36); o.rotation_euler = (PI / 2, 0, 0); o.location = (0, 0.05, 0)
    for i in range(5): a = TAU * i / 5; tubo([(0, 0.05, 0), (0.088 * math.cos(a), 0.05, 0.088 * math.sin(a))], 0.006, ZINC, "metal", 6)
    for s in (-1, 1):
        tubo([(0, 0.06 * s, 0), (0.168 * s, 0.075 * s, 0)], 0.009, manchada(ZINC, OXID, 16)); tubo([(0.168 * s, 0.07 * s, 0), (0.168 * s, 0.185 * s, 0)], 0.006, HIERRO)
        for d in (-1, 1): caja((0.024, 0.088, 0.02), NEGRO, (0.168 * s + d * 0.028, 0.135 * s, 0), bis=0.006)
@pieza
def an_bici_manillar():
    """Origen: el eje de la dirección a la altura del eje de la rueda (x = 0,55, z = 0,335 del cuadro)."""
    X = manchada((0.03, 0.06, 0.055), OXID, 9); c = Vector((-0.2, 0, 0.36)); a = Vector((-0.225, 0, 0.5))
    for s in (-1, 1): tubo([(0, 0.055 * s, 0), (-0.035, 0.055 * s, 0.06), (-0.15, 0.05 * s, 0.3), (-0.165, 0.045 * s, 0.33)], 0.0095, X)
    tubo([(-0.165, -0.05, 0.33), (-0.165, 0.05, 0.33)], 0.013, X); tubo([(-0.165, 0, 0.33), a, (-0.24, 0, 0.6)], 0.0125, ZINC); tubo([(-0.24, 0, 0.6), (-0.19, 0, 0.625)], 0.013, ZINC)
    tubo([(-0.42, -0.27, 0.6), (-0.33, -0.275, 0.615), (-0.24, -0.25, 0.63), (-0.19, -0.14, 0.635), (-0.19, 0, 0.625), (-0.19, 0.14, 0.635), (-0.24, 0.25, 0.63), (-0.33, 0.275, 0.615), (-0.42, 0.27, 0.6)], 0.0105, manchada(ZINC, OXID, 14))
    for s in (-1, 1): tubo([(-0.44, 0.268 * s, 0.597), (-0.33, 0.276 * s, 0.615)], 0.016, (0.06, 0.03, 0.018), "mate", 10); tubo([(-0.31, 0.262 * s, 0.6), (-0.25, 0.21 * s, 0.585), (-0.34, 0.25 * s, 0.565)], 0.0045, ZINC)
    torno([(0.028, 0), (0.03, 0.006), (0.022, 0.024), (0.006, 0.031), (0, 0.031)], manchada((0.4, 0.38, 0.33), OXID, 30), "metal", 18).location = (-0.225, 0.19, 0.645)
    tubo([(-0.21, 0, 0.45), (-0.15, 0, 0.47)], 0.007, HIERRO)
    # faro y cesta de mimbre
    f = torno([(0, 0), (0.02, 0.004), (0.045, 0.05), (0.047, 0.056), (0.044, 0.06)], ZINC, "metal", 18); f.matrix_world = Matrix.Translation((-0.16, 0, 0.47)) @ Matrix.Rotation(PI / 2, 4, "Y"); f = torno([(0, 0.006), (0.044, 0)], (0.4, 0.38, 0.3), "brillo", 18); f.matrix_world = Matrix.Translation((-0.102, 0, 0.47)) @ Matrix.Rotation(PI / 2, 4, "Y")
    M = (0.2, 0.125, 0.055)
    for k in range(9): z = 0.56 + k * 0.021; w = 0.105 + k * 0.0045; l = 0.075 + k * 0.004; tubo([(-0.02 + l * (abs(math.cos(t)) ** 0.5) * math.copysign(1, math.cos(t)), w * (abs(math.sin(t)) ** 0.5) * math.copysign(1, math.sin(t)), z + 0.004 * math.sin(t * 9 + k * 3)) for t in [TAU * i / 28 for i in range(28)]], 0.0065, M, "mate", 5, True)
    caja((0.15, 0.21, 0.008), M, (-0.02, 0, 0.556)); [tubo([(-0.02 + 0.075 * cx, 0.105 * cy, 0.55), (-0.02 + 0.108 * cx, 0.142 * cy, 0.74)], 0.006, M, "mate", 5) for cx in (-1, 0, 1) for cy in (-1, 0, 1) if cx or cy]
    for s in (-1, 1): tubo([(-0.1, 0.07 * s, 0.68), (-0.19, 0.07 * s, 0.632)], 0.006, (0.07, 0.03, 0.015), "mate", 5)
@pieza
def an_trici_rueda(): _rueda(0.125, 0.012, 12, (0.03, 0.028, 0.026), ROJO, 0.014, 0.04, 0.003)
@pieza
def an_trici_rueda_g():
    """La grande de delante, con los pedales en su eje."""
    _rueda(0.215, 0.014, 18, (0.03, 0.028, 0.026), ROJO, 0.017, 0.05, 0.003)
    for s in (-1, 1): tubo([(0, 0.025 * s, 0), (0, 0.075 * s, 0), (0.085 * s, 0.085 * s, 0), (0.085 * s, 0.1 * s, 0)], 0.007, HIERRO); o = tubo([(0.085 * s, 0.1 * s, 0), (0.085 * s, 0.165 * s, 0)], 0.017, manchada(PINO, (0.05, 0.03, 0.02), 30), "mate", 10)
@pieza
def an_trici_cuadro():
    """Velocípedo de niño: espinazo de hierro curvado, asiento de madera y dos ruedas detrás (x = -0,3; la de delante en x = 0,24)."""
    X = manchada(ROJO, OXID, 13)
    esp = [Vector((0.165, 0, 0.5)), Vector((0.12, 0, 0.485)), Vector((0.05, 0, 0.42)), Vector((-0.03, 0, 0.345)), Vector((-0.13, 0, 0.29)), Vector((-0.22, 0, 0.235)), Vector((-0.28, 0, 0.17)), Vector((-0.3, 0, 0.128))]
    tubo(esp, 0.0165, X, "metal", 12); tubo([(0.158, 0, 0.535), (0.172, 0, 0.455)], 0.021, X, "metal", 12)
    tubo([(-0.3, -0.2, 0.125), (-0.3, 0.2, 0.125)], 0.0095, HIERRO); [tubo([(-0.24, 0, 0.222), (-0.27, 0.09 * s, 0.17), (-0.3, 0.16 * s, 0.128)], 0.008, X) for s in (-1, 1)]
    for s in (-1, 1): torno([(0, -0.012), (0.013, -0.01), (0.013, 0.01), (0, 0.012)], ZINC, "metal", 10).matrix_world = Matrix.Translation((-0.3, 0.205 * s, 0.125)) @ Matrix.Rotation(PI / 2, 4, "X")
    # muelle del asiento y asiento de madera con forma
    tubo([(-0.02, 0, 0.352), (-0.07, 0, 0.375), (-0.17, 0, 0.372), (-0.23, 0, 0.345), (-0.21, 0, 0.3)], 0.007, HIERRO)
    o = rejilla(12, 10, lambda s, t: (-0.225 + s * 0.235, (t - 0.5) * 0.2 * (1 - 0.62 * max(0, s - 0.35) ** 1.3 / 0.57), 0.392 + 0.02 * max(0, 0.3 - s) * 3.3 - 0.012 * math.sin(PI * t) * (1 - s)), manchada(PINO, (0.09, 0.045, 0.025), 12), "mate", False, 0.2); mo = o.modifiers.new("s", "SOLIDIFY"); mo.thickness = 0.02; mo.offset = 1; aplica(o)
    # escalón de atrás, donde otro niño iría de pie
    caja((0.09, 0.26, 0.014), manchada(PINO, (0.07, 0.04, 0.02), 14), (-0.375, 0, 0.13), bis=0.005); [tubo([(-0.3, 0.09 * s, 0.125), (-0.4, 0.09 * s, 0.122)], 0.006, HIERRO) for s in (-1, 1)]
@pieza
def an_trici_manillar():
    """Origen: el eje de la rueda de delante."""
    X = manchada(ROJO, OXID, 13)
    for s in (-1, 1): tubo([(0, 0.045 * s, 0), (-0.02, 0.045 * s, 0.1), (-0.05, 0.04 * s, 0.23), (-0.062, 0.012 * s, 0.255)], 0.0085, X)
    tubo([(-0.06, 0, 0.25), (-0.098, 0, 0.415)], 0.0115, X); tubo([(-0.2, -0.185, 0.405), (-0.15, -0.17, 0.432), (-0.1, -0.07, 0.422), (-0.098, 0, 0.412), (-0.1, 0.07, 0.422), (-0.15, 0.17, 0.432), (-0.2, 0.185, 0.405)], 0.009, manchada(ZINC, OXID, 18))
    col = [(0.25, 0.02, 0.015), (0.32, 0.29, 0.2), (0.05, 0.08, 0.11)]
    for s in (-1, 1):
        tubo([(-0.22, 0.192 * s, 0.394), (-0.148, 0.17 * s, 0.433)], 0.0145, (0.33, 0.3, 0.22), "mate", 10)
        for i in range(7): l = R.uniform(0.1, 0.19); w = R.uniform(-0.02, 0.02); tubo([(-0.22, 0.192 * s, 0.394), (-0.25, 0.2 * s + w * 0.4, 0.38), (-0.268 + w, 0.205 * s + w, 0.394 - l * 0.55), (-0.27 + w * 2, 0.205 * s + w * 1.6, 0.394 - l)], 0.0022, col[i % 3], "mate", 4)
    torno([(0.021, 0), (0.023, 0.005), (0.017, 0.018), (0.005, 0.024), (0, 0.024)], manchada((0.42, 0.33, 0.13), OXID, 30), "metal", 16).location = (-0.125, 0.115, 0.436); tubo([(-0.125, 0.115, 0.42), (-0.125, 0.115, 0.44)], 0.005, HIERRO)
@pieza
def an_pelota():
    """Pelota de goma de rayas, vieja. Origen en el centro."""
    n, m = 32, 20; vs = [(0.115 * math.sin(PI * j / m) * math.cos(TAU * i / n), 0.115 * math.sin(PI * j / m) * math.sin(TAU * i / n), 0.115 * math.cos(PI * j / m)) for j in range(m + 1) for i in range(n)]
    me = bpy.data.meshes.new("b"); me.from_pydata(vs, [], [(j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n) for j in range(m) for i in range(n)]); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    def c(v):
        h = v.z / 0.115; k = (0.3, 0.02, 0.015) if abs(h) < 0.24 or h > 0.9 or h < -0.9 else (0.42, 0.37, 0.26) if abs(h) < 0.42 else (0.03, 0.06, 0.13)
        return manchada(k, (0.06, 0.04, 0.025), 16)(v)
    alta(me, c, "mate", var=0.2)
# ----------------------------------------------------------------- la noche de Evan (relato.gd)
def _segueta(hasta):
    """Arco de sierra: la hoja a lo largo de X (0 = centro), los dientes hacia −Z, el mango en −X."""
    X = manchada((0.16, 0.03, 0.02), (0.07, 0.04, 0.03), 18)
    tubo([(-0.15, 0, 0.0), (-0.15, 0, 0.085), (-0.135, 0, 0.1), (0.145, 0, 0.1), (0.16, 0, 0.085), (0.16, 0, 0.0)], 0.0062, X, n=10)
    for x in (-0.15, 0.16): torno([(0, -0.009), (0.007, -0.009), (0.007, 0.009), (0, 0.009)], ZINC, "metal", 8).location = (x, 0, 0)
    n = 62; vs = []; fs = []
    for i in range(n + 1):
        x = -0.15 + (hasta + 0.15) * i / n; d = 0.0024 if i % 2 else 0.0
        vs += [(x, -0.0007, 0.006), (x, -0.0007, -0.006 - d), (x, 0.0007, -0.006 - d), (x, 0.0007, 0.006)]
        if i: a, b = 4 * i - 4, 4 * i; fs += [(a, a + 1, b + 1, b), (a + 1, a + 2, b + 2, b + 1), (a + 2, a + 3, b + 3, b + 2), (a + 3, a, b, b + 3)]
    fs += [(0, 3, 2, 1), (4 * n, 4 * n + 1, 4 * n + 2, 4 * n + 3)]
    me = bpy.data.meshes.new("hoja"); me.from_pydata(vs, [], fs); alta(me, manchada((0.36, 0.36, 0.35), (0.16, 0.07, 0.03), 40), "metal", False)
    # el mango, de madera, inclinado como en las de verdad
    tubo([(-0.153, 0, 0.012), (-0.185, 0, -0.012), (-0.2, 0, -0.055), (-0.198, 0, -0.098), (-0.182, 0, -0.112)], 0.0145, manchada(MADERA, (0.05, 0.02, 0.012), 22), "mate", 12)
    tubo([(-0.153, 0, 0.012), (-0.15, 0, -0.04), (-0.162, 0, -0.09), (-0.182, 0, -0.112)], 0.0065, manchada(MADERA, (0.05, 0.02, 0.012), 22), "mate", 8)
@pieza
def segueta(): _segueta(0.16)
@pieza
def segueta_rota(): _segueta(0.03)
@pieza
def hoja_segueta():
    vs = []; fs = []; n = 62
    for i in range(n + 1):
        x = -0.155 + 0.31 * i / n; d = 0.0024 if i % 2 else 0.0; vs += [(x, -0.006 - d, 0.0004), (x, 0.006, 0.0004), (x, 0.006, 0.0018), (x, -0.006 - d, 0.0018)]
        if i: a, b = 4 * i - 4, 4 * i; fs += [(a, b, b + 1, a + 1), (a + 1, b + 1, b + 2, a + 2), (a + 2, b + 2, b + 3, a + 3), (a + 3, b + 3, b, a)]
    me = bpy.data.meshes.new("hoja"); me.from_pydata(vs, [], fs); alta(me, manchada((0.4, 0.4, 0.39), (0.2, 0.12, 0.06), 30), "metal", False)
@pieza
def horquilla():
    """Horquilla de pelo medio estirada: una pata recta (la ganzúa, hacia +X) y la otra doblada para el dedo."""
    pt = [(0.0, 0, 0)] + [(0.004 + 0.056 * i / 8, 0.0006 * math.sin(i * 1.9), 0.0) for i in range(9)] + [(0.063, 0, 0.0025)]
    tubo([(-0.014, 0, -0.02), (-0.012, 0, -0.008), (-0.006, 0, -0.001)] + pt, 0.0009, (0.05, 0.045, 0.04), "metal", 6)
@pieza
def carrete():
    """Carrete de 35 mm, de pie, con la lengüeta de película asomando."""
    torno([(0, 0), (0.0125, 0), (0.0125, 0.002), (0.0118, 0.003), (0.0118, 0.044), (0.0125, 0.045), (0.0125, 0.047), (0.006, 0.047), (0.006, 0.052), (0, 0.052)], manchada((0.4, 0.3, 0.06), (0.05, 0.05, 0.05), 40), "metal", 18)
    caja((0.05, 0.0006, 0.035), (0.05, 0.03, 0.025), (0.034, -0.011, 0.0235), bis=0.0002, m="brillo")
@pieza
def radio_mano():
    """Radio de mano amarilla y negra, de excursión, gastada. De pie, el frente hacia −Y."""
    Y = manchada((0.42, 0.24, 0.02), (0.12, 0.07, 0.03), 22); caja((0.056, 0.03, 0.105), Y, (0, 0, 0.0525), bis=0.009); caja((0.058, 0.032, 0.02), NEGRO, (0, 0, 0.012), bis=0.006)
    for i in range(6): caja((0.034, 0.002, 0.0028), NEGRO, (0, -0.0155, 0.036 + i * 0.0056), bis=0.0008)
    caja((0.036, 0.003, 0.018), (0.02, 0.035, 0.022), (0, -0.0152, 0.083), bis=0.001, m="brillo")
    for x in (-0.012, 0, 0.012): torno([(0, 0), (0.0036, 0), (0.0036, 0.003), (0, 0.003)], NEGRO, "mate", 8).location = (x, -0.0135, 0.0265)
    caja((0.004, 0.014, 0.03), NEGRO, (-0.029, 0, 0.068), bis=0.0015)            # el botón de hablar
    torno([(0, 0), (0.0075, 0), (0.007, 0.012), (0, 0.012)], NEGRO, "mate", 14, x=0.014, z=0.104)
    tubo([(-0.016, 0, 0.1), (-0.016, 0, 0.125)], 0.0062, NEGRO, "mate", 10); tubo([(-0.016, 0, 0.12), (-0.0165, 0, 0.19), (-0.018, 0, 0.215)], 0.0042, NEGRO, "mate", 8)
    tubo([(0.024, 0.012, 0.098), (0.05, 0.03, 0.07), (0.062, 0.03, 0.02), (0.05, 0.025, 0.004), (0.034, 0.016, 0.03), (0.026, 0.012, 0.09)], 0.0016, (0.03, 0.03, 0.035), "mate", 6)
def _eslabon(corte):
    """Eslabón de cadena gruesa: 9 cm de alto (Z), plano en XZ. corte: hueco en el lado derecho."""
    r, l, g = 0.022, 0.024, 0.0068; X = manchada((0.13, 0.12, 0.11), (0.2, 0.08, 0.03), 26)
    ar = [(r * math.cos(a), 0, l + r * math.sin(a)) for a in [PI * i / 10 for i in range(11)]]; ab = [(r * math.cos(a), 0, -l + r * math.sin(a)) for a in [PI + PI * i / 10 for i in range(11)]]
    if corte: tubo([(r, 0, 0.0035)] + ar + ab + [(r, 0, -0.0035)], g, X, n=12)
    else: tubo(ar + ab, g, X, n=12, cerrado=True)
@pieza
def eslabon(): _eslabon(False)
@pieza
def eslabon_cortado(): _eslabon(True)
def _olla(baja=0., trozos=17):
    """La olla que llevaron ellos: esmalte rojo oscuro de acampada, con el cucharón dentro y el guiso casi hasta arriba."""
    ES = manchada((0.17, 0.02, 0.015), (0.03, 0.02, 0.018), 13); torno([(0, 0), (0.135, 0), (0.145, 0.012), (0.147, 0.17), (0.153, 0.176), (0.147, 0.18), (0.14, 0.172), (0.138, 0.13-baja), (0.137, 0.12-baja)], ES, "brillo", 32)
    GU = manchada((0.13, 0.045, 0.016), (0.05, 0.014, 0.008), 34); torno([(0, 0.139-baja), (0.05, 0.1395-baja), (0.09, 0.138-baja), (0.12, 0.139-baja), (0.14, 0.1375-baja)], GU, "brillo", 32, var=0.5)
    for i in range(trozos):
        a, d = R.uniform(0, TAU), R.uniform(0.01, 0.112); t = R.uniform(0.011, 0.021); caja((t * 1.3, t, t * 0.75), [(0.14, 0.05, 0.028), (0.2, 0.075, 0.045), (0.22, 0.08, 0.015), (0.24, 0.18, 0.08)][i % 4], (d * math.cos(a), d * math.sin(a), 0.139-baja), (R.uniform(-0.5, 0.5), R.uniform(-0.5, 0.5), a), bis=0.005, m="brillo", var=0.4)
    for s in (-1, 1): tubo([(0.143 * s, -0.035, 0.14), (0.178 * s, -0.035, 0.145), (0.185 * s, 0, 0.147), (0.178 * s, 0.035, 0.145), (0.143 * s, 0.035, 0.14)], 0.006, HIERRO, n=8)
    tubo([(0.03, 0.02, 0.115-baja), (0.075, 0.06, 0.18), (0.15, 0.13, 0.3), (0.165, 0.14, 0.315), (0.172, 0.146, 0.305)], 0.0045, ZINC, n=8)
@pieza
def olla_cena(): _olla()
@pieza
def olla_cena_1(): _olla(0.05, 12)
@pieza
def olla_cena_2(): _olla(0.098, 7)
@pieza
def plato_guiso():
    torno([(0, 0), (0.05, 0), (0.06, 0.006), (0.098, 0.028), (0.1, 0.03), (0.095, 0.03), (0.06, 0.011), (0, 0.008)], LOZA, "brillo", 26); torno([(0, 0.0125), (0.03, 0.0135), (0.058, 0.0125), (0.066, 0.0115)], manchada((0.12, 0.04, 0.015), (0.04, 0.012, 0.007), 40), "brillo", 20, var=0.5)
    for i in range(5): a = R.uniform(0, TAU); d = R.uniform(0, 0.045); caja((0.018, 0.013, 0.011), (0.17, 0.06, 0.035), (d * math.cos(a), d * math.sin(a), 0.015), (0.3, 0.2, a), bis=0.004, m="brillo", var=0.4)
    tubo([(0.05, -0.02, 0.018), (0.09, -0.045, 0.036), (0.16, -0.085, 0.012)], 0.0028, ZINC, n=6)
# ================================================================= exportar
if __name__ == "__main__":
    os.makedirs(SAL, exist_ok=True); tot = 0
    for n, f in P.items():
        if SOLO and n not in SOLO: continue
        bpy.ops.wm.read_factory_settings(use_empty=True); OBJ.clear(); R.seed(n); f()
        bpy.context.view_layer.update(); bpy.ops.object.select_all(action="DESELECT")
        for o in OBJ: o.select_set(True)
        bpy.context.view_layer.objects.active = OBJ[0]
        if len(OBJ) > 1: bpy.ops.object.join()
        o = bpy.context.object; o.name = n; o.data.name = n; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        # un solo material: el acabado (mate, loza, metal) va en el alfa del color de cada vértice
        ca = o.data.color_attributes["Col"]; ac = {"mate": 1.0, "brillo": 0.33, "metal": 0.5}; nm = [m.name for m in o.data.materials]
        for q in o.data.polygons:
            for l in q.loop_indices: ca.data[l].color[3] = ac[nm[q.material_index]]
        for q in o.data.polygons: q.material_index = 0
        o.data.materials.clear(); h = bpy.data.materials.new("hogar"); h.use_nodes = True; b = h.node_tree.nodes["Principled BSDF"]; at = h.node_tree.nodes.new("ShaderNodeVertexColor"); at.layer_name = "Col"; h.node_tree.links.new(at.outputs["Color"], b.inputs["Base Color"]); h.node_tree.links.new(at.outputs["Alpha"], b.inputs["Alpha"]); o.data.materials.append(h)
        o.data.color_attributes.active_color = o.data.color_attributes["Col"]; o.data.color_attributes.render_color_index = 0
        bpy.ops.export_scene.gltf(filepath=SAL + "/" + n + ".glb", export_format="GLB", use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False, export_yup=True)
        o.data.calc_loop_triangles(); t = len(o.data.loop_triangles); tot += t; d = o.dimensions; print("PIEZA %-20s %6d tri  %.2f×%.2f×%.2f mats %d" % (n, t, d.x, d.y, d.z, len(set(p.material_index for p in o.data.polygons))), flush=True)
    print("TOTAL", len(P), tot)
