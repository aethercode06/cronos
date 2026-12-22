"""(Los JPEG de Blender no los lee Godot: volver a guardarlos con cv2 al copiarlos a greywood/acertijos/.)
Imágenes de los acertijos de GREYWOOD (caja fuerte, fusibles, laboratorio, máscaras, piano), hechas en Blender.
Uso: python3 acertijos_blender.py <engine> <salida> [solo=caja,dial,...] [muestras=48]
Todo está en el plano XY y la cámara mira desde +Z en ortográfica: 1 unidad = 100 píxeles, fondo 1400 × 646."""
import bpy, sys, math, os
E, OUT = sys.argv[1], sys.argv[2]
OP = dict(a.split("=") for a in sys.argv[3:])
SOLO = OP.get("solo", "").split(",") if OP.get("solo") else None
MU = int(OP.get("muestras", 48))
KL = 2.1
TX = E + "/zarek/texturas/"
PBR = E + "/greywood/texturas/pbr/"
FT = "/usr/share/texmf/fonts/opentype/public/tex-gyre/texgyrebonum-bold.otf"

def nueva():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"; s.cycles.samples = MU; s.cycles.use_denoising = True; s.cycles.device = "CPU"
    s.view_settings.view_transform = "AgX"; s.view_settings.look = "AgX - Medium High Contrast"
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.055, 0.065, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.5
    return s

def camara(ancho, px, py):
    s = bpy.context.scene
    c = bpy.data.cameras.new("c"); c.type = "ORTHO"; c.ortho_scale = ancho if px >= py else ancho
    o = bpy.data.objects.new("c", c); o.location = (0, 0, 20); s.collection.objects.link(o); s.camera = o
    c.sensor_fit = "HORIZONTAL"
    s.render.resolution_x, s.render.resolution_y = px, py

def luz(tipo, p, e, col=(1, 0.86, 0.68), tam=1.0, hacia=(0, 0, 0), ang=1.0):
    l = bpy.data.lights.new("l", tipo); l.energy = e * KL; l.color = col
    if tipo == "AREA": l.size = tam
    if tipo == "SPOT": l.spot_size = ang; l.spot_blend = 0.9; l.shadow_soft_size = tam
    if tipo == "POINT": l.shadow_soft_size = tam
    o = bpy.data.objects.new("l", l); o.location = p
    import mathutils
    d = mathutils.Vector(hacia) - mathutils.Vector(p)
    o.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)

def mat(nombre, color=(0.5, 0.5, 0.5), rug=0.5, metal=0.0, tex=None, esc=0.3, tinte=None, mancha=0.0, emis=None, trans=0.0, giro=0.0):
    m = bpy.data.materials.new(nombre); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Roughness"].default_value = rug; b.inputs["Metallic"].default_value = metal
    if trans:
        b.inputs["Transmission Weight"].default_value = trans; b.inputs["IOR"].default_value = 1.3
    if emis:
        b.inputs["Emission Color"].default_value = (*emis[0], 1); b.inputs["Emission Strength"].default_value = emis[1]
    salida = None
    co = nt.nodes.new("ShaderNodeTexCoord")
    if tex:
        mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (esc, esc, esc); mp.inputs["Rotation"].default_value = (0, 0, giro)
        nt.links.new(co.outputs["Object"], mp.inputs[0])
        im = {}
        for k in ("color", "normal", "rough"):
            for ext in ("jpg", "png"):
                f = f"{tex}/{k}.{ext}"
                if os.path.exists(f):
                    n = nt.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(f); n.projection = "BOX"; n.projection_blend = 0.2
                    if k != "color": n.image.colorspace_settings.name = "Non-Color"
                    nt.links.new(mp.outputs[0], n.inputs[0]); im[k] = n; break
        salida = im["color"].outputs[0]
        if tinte:
            mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1
            nt.links.new(salida, mx.inputs[6]); mx.inputs[7].default_value = (*tinte, 1); salida = mx.outputs[2]
        if "normal" in im:
            nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs[0].default_value = 0.8
            nt.links.new(im["normal"].outputs[0], nm.inputs[1]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
        if "rough" in im: nt.links.new(im["rough"].outputs[0], b.inputs["Roughness"])
    if mancha:
        no = nt.nodes.new("ShaderNodeTexNoise"); no.inputs["Scale"].default_value = 1.3; no.inputs["Detail"].default_value = 9; no.inputs["Roughness"].default_value = 0.68
        nt.links.new(co.outputs["Object"], no.inputs["Vector"])
        r = nt.nodes.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].position = 0.42; r.color_ramp.elements[1].position = 0.66
        nt.links.new(no.outputs[0], r.inputs[0])
        mx = nt.nodes.new("ShaderNodeMix"); mx.data_type = "RGBA"
        f = nt.nodes.new("ShaderNodeMath"); f.operation = "MULTIPLY"; f.inputs[1].default_value = mancha
        nt.links.new(r.outputs[0], f.inputs[0]); nt.links.new(f.outputs[0], mx.inputs[0])
        if salida: nt.links.new(salida, mx.inputs[6])
        else: mx.inputs[6].default_value = (*color, 1)
        mx.inputs[7].default_value = (0.05, 0.028, 0.015, 1); salida = mx.outputs[2]
        if not tex:
            mr = nt.nodes.new("ShaderNodeMapRange"); mr.inputs[3].default_value = rug; mr.inputs[4].default_value = min(1, rug + 0.45)
            nt.links.new(r.outputs[0], mr.inputs[0]); nt.links.new(mr.outputs[0], b.inputs["Roughness"])
            bu = nt.nodes.new("ShaderNodeBump"); bu.inputs[0].default_value = 0.25; bu.inputs[1].default_value = 0.02
            nt.links.new(no.outputs[0], bu.inputs[2]); nt.links.new(bu.outputs[0], b.inputs["Normal"])
    if salida: nt.links.new(salida, b.inputs["Base Color"])
    return m

def pon(o, m, bis=0.0, seg=3, suave=True):
    o.data.materials.clear(); o.data.materials.append(m)
    if bis:
        md = o.modifiers.new("b", "BEVEL"); md.width = bis; md.segments = seg; md.limit_method = "ANGLE"
    if suave and o.type == "MESH":
        for p in o.data.polygons: p.use_smooth = True
        md = o.modifiers.new("w", "WEIGHTED_NORMAL")
    return o

def caja(x, y, z, w, h, d, m, bis=0.03, rot=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z + d / 2), rotation=(0, 0, rot)); o = bpy.context.object
    o.scale = (w, h, d); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return pon(o, m, bis)

def cil(x, y, z, r, d, m, bis=0.02, v=96, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d, vertices=v, location=(x, y, z + d / 2), rotation=rot); return pon(bpy.context.object, m, bis)

def toro(x, y, z, r, g, m):
    bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=g, major_segments=128, minor_segments=20, location=(x, y, z)); return pon(bpy.context.object, m)

def texto(t, x, y, z, tam, m, rot=0.0, alto=0.012, al="CENTER"):
    c = bpy.data.curves.new("t", "FONT"); c.body = t; c.size = tam; c.align_x = al; c.align_y = "CENTER"; c.extrude = alto; c.bevel_depth = 0.004
    c.font = bpy.data.fonts.load(FT, check_existing=True)
    o = bpy.data.objects.new("t", c); o.location = (x, y, z); o.rotation_euler = (0, 0, rot); c.materials.append(m)
    bpy.context.scene.collection.objects.link(o); return o

def saca(nombre, trans=False):
    s = bpy.context.scene; s.render.film_transparent = trans
    s.render.image_settings.file_format = "PNG" if trans else "JPEG"; s.render.image_settings.quality = 90
    if trans: s.render.image_settings.color_mode = "RGBA"
    s.render.filepath = f"{OUT}/{nombre}." + ("png" if trans else "jpg"); bpy.ops.render.render(write_still=True); print("OK", nombre)

def quiero(n): return SOLO is None or n in SOLO

def remache(x, y, z, m, r=0.09):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=(x, y, z)); o = bpy.context.object; o.scale = (1, 1, 0.55); pon(o, m)

# ------------------------------------------------------------------ la caja fuerte
def lat(): return mat("laton", (0.62, 0.42, 0.16), 0.28, 1.0, mancha=0.55)
def hierro(): return mat("hierro", (0.055, 0.075, 0.062), 0.42, 0.55, mancha=0.55)
if quiero("caja"):
    nueva(); camara(14, 1400, 646); L, H = lat(), hierro()
    caja(0, 0, -0.6, 15, 7.2, 0.5, H, 0.02)
    caja(0, 0, -0.1, 12.6, 5.9, 0.22, H, 0.1)
    for (w, h) in ((12.0, 5.3),):
        for x, y, a, b in ((0, h / 2, w, 0.035), (0, -h / 2, w, 0.035), (w / 2, 0, 0.035, h), (-w / 2, 0, 0.035, h)): caja(x, y, 0.115, a, b, 0.02, L, 0.005)
    for i in range(13):
        for y in (-2.78, 2.78): remache(-6.12 + i * 1.02, y, 0.12, H)
    for i in range(1, 6):
        for x in (-6.12, 6.12): remache(x, -2.78 + i * 0.93, 0.12, H)
    # asiento del dial, a la izquierda del centro
    cil(-2.6, -0.1, 0.1, 2.35, 0.16, L, 0.05); cil(-2.6, -0.1, 0.24, 2.2, 0.04, H)
    bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.17, radius2=0.0, depth=0.12, location=(-2.6, 2.42, 0.3), rotation=(0, 0, math.pi)); pon(bpy.context.object, L)
    # la placa del fabricante y las tres ventanillas
    caja(3.2, 1.75, 0.1, 4.2, 0.95, 0.06, L, 0.03); N = mat("negro", (0.02, 0.018, 0.015), 0.6)
    texto("GREYWOOD", 3.2, 1.86, 0.17, 0.46, N); texto("HIJOS DE A. MERCER · CERRAJEROS", 3.2, 1.5, 0.17, 0.15, N)
    M = mat("marfil", (0.72, 0.64, 0.46), 0.5, mancha=0.25)
    for i in range(3):
        x = 1.75 + i * 1.45
        caja(x, 0.25, 0.1, 1.2, 1.2, 0.12, L, 0.05); caja(x, 0.25, 0.18, 0.96, 0.96, 0.05, M, 0.01)
    # manija
    cil(3.2, -1.65, 0.1, 0.5, 0.14, L, 0.04); caja(3.2, -1.65, 0.3, 3.0, 0.26, 0.2, L, 0.1); 
    for s in (-1, 1): bpy.ops.mesh.primitive_uv_sphere_add(radius=0.26, location=(3.2 + s * 1.55, -1.65, 0.42)); pon(bpy.context.object, L)
    luz("SPOT", (-4, 5, 9), 2600, tam=0.4, hacia=(-0.6, 0, 0), ang=1.15); luz("AREA", (6, -5, 7), 60, (0.5, 0.65, 0.8), 4, (2, 0, 0))
    saca("caja")
if quiero("dial"):
    nueva(); camara(4.6, 560, 560); L = lat(); H = mat("esmalte", (0.012, 0.012, 0.013), 0.3, 0.2, mancha=0.15); B = mat("blanco", (0.8, 0.76, 0.64), 0.5)
    cil(0, 0, 0, 2.15, 0.2, H, 0.05, 160)
    for i in range(40):
        a = math.pi / 2 - i * math.tau / 40
        g = 0.22 if i % 5 == 0 else 0.13
        caja(math.cos(a) * (2.06 - g / 2), math.sin(a) * (2.06 - g / 2), 0.195, g, 0.035 if i % 5 == 0 else 0.022, 0.012, B, 0.0, a)
        if i % 5 == 0: texto(str(i), math.cos(a) * 1.58, math.sin(a) * 1.58, 0.205, 0.36, B, a - math.pi / 2)
    cil(0, 0, 0.2, 1.12, 0.12, L, 0.04)
    k = cil(0, 0, 0.3, 0.92, 0.5, L, 0.05, 160)
    for i in range(56):
        a = i * math.tau / 56; caja(math.cos(a) * 0.92, math.sin(a) * 0.92, 0.36, 0.07, 0.045, 0.38, L, 0.012, a)
    cil(0, 0, 0.8, 0.6, 0.03, L, 0.01)
    luz("SPOT", (-3, 4, 9), 1500, tam=0.4, ang=0.9); luz("AREA", (4, -4, 6), 40, (0.5, 0.65, 0.8), 3)
    saca("dial", True)
# ------------------------------------------------------------------ los fusibles
def portafus(x, y, L, P, Z):
    caja(x, y, 0.0, 2.3, 3.0, 0.3, P, 0.12)
    for s in (-1, 1):
        caja(x, y + s * 1.05, 0.3, 0.8, 0.42, 0.1, L, 0.03)
        for q in (-1, 1): caja(x + q * 0.3, y + s * 1.05, 0.36, 0.08, 0.4, 0.34, L, 0.02)
        cil(x, y + s * 1.32, 0.3, 0.1, 0.14, L, 0.02, 24)
if quiero("fusibles"):
    nueva(); camara(14, 1400, 646); L = lat()
    T = mat("tabla", tex=TX + "Wood066", esc=0.12, tinte=(0.45, 0.38, 0.33)); P = mat("loza", (0.66, 0.6, 0.48), 0.25, mancha=0.4); Z = hierro(); N = mat("negro", (0.02, 0.018, 0.015), 0.6)
    caja(0, 0, -0.5, 15, 7.4, 0.4, T, 0.0)
    for x, y, a, b in ((0, 3.1, 14, 0.3), (0, -3.1, 14, 0.3), (6.9, 0, 0.3, 6.6), (-6.9, 0, 0.3, 6.6)): caja(x, y, -0.1, a, b, 0.5, Z, 0.06)
    for i, x in enumerate((-4.6, -1.9, 0.8)):
        portafus(x, 0.55, L, P, Z)
        caja(x, -1.45, -0.1, 2.3, 0.72, 0.06, L, 0.03)
        # hilos forrados que salen hacia arriba
        for s in (-1, 1):
            c = bpy.data.curves.new("h", "CURVE"); c.dimensions = "3D"; c.bevel_depth = 0.06; sp = c.splines.new("BEZIER"); sp.bezier_points.add(1)
            a, b = sp.bezier_points; a.co = (x + s * 0.12, 0.55 + 1.32, 0.42); b.co = (x + s * 0.4 + 0.2 * i, 3.3, 0.1)
            a.handle_right = (x + s * 0.2, 2.6, 0.7); b.handle_left = (x + s * 0.5, 2.7, 0.3); a.handle_left = a.co; b.handle_right = b.co
            o = bpy.data.objects.new("h", c); c.materials.append(mat("hilo", (0.05, 0.03, 0.02), 0.9)); bpy.context.scene.collection.objects.link(o)
    # la bandeja de los repuestos, a la derecha
    caja(4.5, 0.0, -0.1, 3.9, 5.2, 0.12, Z, 0.08); caja(4.5, 0.0, -0.02, 3.5, 4.8, 0.08, mat("fieltro", (0.035, 0.05, 0.035), 1.0), 0.02)
    luz("SPOT", (-3, 4.5, 9), 2600, tam=0.3, hacia=(-0.5, 0, 0), ang=1.2); luz("AREA", (6, -5, 7), 50, (0.5, 0.65, 0.8), 4, (2, 0, 0))
    saca("fusibles")
for amp, col in ((5, (0.55, 0.07, 0.04)), (10, (0.05, 0.16, 0.42)), (15, (0.62, 0.42, 0.04))):
    if quiero("fusible"):
        nueva(); camara(1.1, 110, 280); L = lat()
        V = mat("vidrio", (0.75, 0.72, 0.62), 0.22, mancha=0.2); C = mat("banda", col, 0.6, mancha=0.12); N = mat("negro", (0.02, 0.018, 0.015), 0.6)
        R = (math.pi / 2, 0, 0)
        cil(0, 0, -0.9, 0.3, 1.8, V, 0.03, 64, R)
        for s in (-1, 1): cil(0, s * 1.05, -0.25, 0.36, 0.5, L, 0.05, 64, R)
        cil(0, 0, -0.42, 0.312, 0.84, C, 0.0, 64, R)
        texto(str(amp), 0, 0.02, 0.36, 0.4 if amp < 10 else 0.34, mat("bl", (0.9, 0.86, 0.74), 0.6), 0, 0.02)
        luz("SPOT", (-3, 4.5, 9), 1100, tam=0.3, ang=0.8); luz("AREA", (4, -4, 6), 40, (0.5, 0.65, 0.8), 3)
        saca(f"fusible_{amp}", True)
# ------------------------------------------------------------------ el laboratorio, con luz roja
if quiero("laboratorio"):
    nueva(); camara(14, 1400, 646); bpy.context.scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.05
    T = mat("tabla", tex=TX + "Planks037A", esc=0.16, tinte=(0.7, 0.6, 0.55)); W = mat("esmalte", (0.72, 0.7, 0.64), 0.2, mancha=0.45)
    caja(0, 0, -0.5, 15, 7.4, 0.4, T, 0.0)
    liq = [(0.42, 0.16, 0.02), (0.05, 0.12, 0.3), (0.55, 0.55, 0.5)]
    for i, x in enumerate((-4.4, 0.0, 4.4)):
        caja(x, -0.55, -0.1, 3.7, 3.0, 0.08, W, 0.05)
        for a, b, c, d in ((x, 0.92, 3.9, 0.16), (x, -2.02, 3.9, 0.16), (x - 1.88, -0.55, 0.16, 3.1), (x + 1.88, -0.55, 0.16, 3.1)): caja(a, b, -0.1, c, d, 0.55, W, 0.07)
        caja(x, -0.55, -0.02, 3.6, 2.8, 0.22, mat("liq", liq[i], 0.03, 0.0, trans=0.35), 0.0)
        # la botella tumbada detrás, con su color
        V = mat("botella", liq[i], 0.08, trans=0.25)
        cil(x - 0.45, 2.25, 0.0, 0.42, 2.0, V, 0.12, 48, (0, math.pi / 2, 0)); cil(x + 0.95, 2.25, 0.27, 0.17, 0.6, V, 0.03, 32, (0, math.pi / 2, 0)); cil(x + 1.35, 2.25, 0.25, 0.19, 0.3, mat("corcho", (0.3, 0.18, 0.09), 0.9), 0.03, 24, (0, math.pi / 2, 0))
    PA = mat("papel", (0.8, 0.74, 0.6), 0.95, mancha=0.2)
    for i, x in enumerate((-4.4, 0.0, 4.4)): caja(x, -2.62, -0.1, 2.9, 0.66, 0.02, PA, 0.0, 0.02 * (i - 1))
    luz("POINT", (0.5, 1.5, 6.5), 620, (1.0, 0.09, 0.03), 0.35); luz("AREA", (-5, -4, 8), 26, (1.0, 0.12, 0.05), 3)
    saca("laboratorio")
# ------------------------------------------------------------------ las máscaras
if quiero("percha"):
    nueva(); camara(14, 1400, 646); L = lat(); Z = hierro()
    caja(0, 0, -0.5, 15, 7.4, 0.4, mat("muro", tex=TX + "Bricks097", esc=0.13, tinte=(0.45, 0.42, 0.4), giro=math.pi / 2), 0.0)
    T = mat("tabla", tex=TX + "Planks037A", esc=0.2, tinte=(0.6, 0.5, 0.42))
    caja(0, 1.95, -0.1, 12.6, 0.95, 0.3, T, 0.05); caja(0, -2.6, -0.1, 12.6, 0.7, 0.3, T, 0.05)
    for i, x in enumerate((-4.65, -1.55, 1.55, 4.65)):
        cil(x, 1.8, 0.2, 0.2, 0.08, Z, 0.02, 32); cil(x, 1.8, 0.24, 0.07, 0.5, Z, 0.03, 24); 
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.12, location=(x, 1.8, 0.78)); pon(bpy.context.object, Z)
        texto(("I", "II", "III", "IV")[i], x, -2.6, 0.21, 0.62, mat("tiza", (0.75, 0.72, 0.64), 1.0), 0, 0.004)
    for x in (-6.0, 6.0):
        for y in (1.95, -2.6): remache(x, y, 0.2, Z, 0.1)
    luz("SPOT", (-3, 5, 9), 2700, tam=0.3, hacia=(-0.4, 0, 0), ang=1.2); luz("AREA", (6, -5, 7), 45, (0.5, 0.65, 0.8), 4, (2, 0, 0))
    saca("percha")
MASC = {"espanta": "greywood/objetos/g_mascara_espantapajaros.glb", "demonio": "greywood/objetos/g_mascara_demonio.glb", "tela": "greywood/objetos/g_mascara_tela.glb", "ciervo": OP.get("ciervo", "zarek/objetos/s_craneo_ciervo.glb")}
for k, f in MASC.items():
    if not quiero("mascaras") or not os.path.exists(f"{E}/{f}"): continue
    import mathutils
    nueva(); bpy.ops.import_scene.gltf(filepath=f"{E}/{f}")
    ob = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    if k == "tela":     # es un busto: solo la cabeza, cortada por el cuello
        import bmesh
        for o in ob:
            zs = [(o.matrix_world @ v.co).z for v in o.data.vertices]; z0, z1 = min(zs), max(zs); co = z0 + (z1 - z0) * 0.60
            bm = bmesh.new(); bm.from_mesh(o.data)
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if (o.matrix_world @ v.co).z < co + 0.02 * (z1 - z0) * math.sin((o.matrix_world @ v.co).x * 90)], context="VERTS")
            bm.to_mesh(o.data); bm.free(); o.data.update()
        bpy.context.view_layer.update()
    ps = [o.matrix_world @ v.co for o in ob for v in o.data.vertices]
    mn = mathutils.Vector([min(p[i] for p in ps) for i in range(3)]); mx = mathutils.Vector([max(p[i] for p in ps) for i in range(3)]); c = (mn + mx) / 2
    s = 2.7 / max((mx.x - mn.x) * (0.62 if k == "ciervo" else 1), mx.z - mn.z)
    # el modelo mira a -Y (Blender): se tumba para que mire a +Z
    M = mathutils.Matrix.Rotation(-math.pi / 2, 4, "X") @ mathutils.Matrix.Scale(s, 4) @ mathutils.Matrix.Translation(-c)
    for o in bpy.context.scene.objects:
        if o.parent is None: o.matrix_world = M @ o.matrix_world
    camara(4.4, 484, 330)
    luz("SPOT", (-3, 4.5, 9), 1500, tam=0.3, ang=0.8); luz("AREA", (4, -4, 6), 45, (0.5, 0.65, 0.8), 3)
    saca("mascara_" + k, True)
# ------------------------------------------------------------------ el piano
if quiero("piano"):
    nueva(); camara(14, 1400, 646)
    M = mat("marfil", (0.74, 0.67, 0.5), 0.3, mancha=0.32); N = mat("ebano", (0.012, 0.01, 0.01), 0.28, mancha=0.12); T = mat("caja", tex=TX + "Wood094", esc=0.12, tinte=(0.28, 0.16, 0.1)); L = lat()
    caja(0, 0, -0.6, 15, 7.4, 0.3, T, 0.0); caja(0, 2.65, -0.3, 14.4, 1.5, 0.95, T, 0.08); caja(0, 1.86, 0.1, 13.6, 0.1, 0.18, mat("fieltro", (0.3, 0.02, 0.02), 1.0), 0.03)
    texto("Blüthner & Sohn", 0, 2.7, 0.66, 0.42, L, 0, 0.006)
    for i in range(10):
        x = -6.12 + i * 1.36
        caja(x, -0.62, -0.25 - (0.05 if i in (3, 8) else 0), 1.31, 4.9, 0.4, M, 0.06, 0.004 if i == 6 else 0)
    for i in (0, 1, 3, 4, 5, 7, 8):
        caja(-6.12 + (i + 0.5) * 1.36, 0.42, 0.1, 0.72, 2.8, 0.36, N, 0.09)
    caja(0, -3.2, -0.3, 14.4, 0.35, 0.5, T, 0.06)
    for x in (-7.0, 7.0): caja(x, -0.6, -0.3, 0.36, 5.2, 0.85, T, 0.08)
    luz("SPOT", (-4, 5, 9), 2500, tam=0.35, hacia=(-0.8, -0.4, 0), ang=1.15); luz("AREA", (6, -5, 7), 50, (0.5, 0.65, 0.8), 4, (2, 0, 0))
    saca("piano")
