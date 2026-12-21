"""Prepara en Blender los coches de GREYWOOD (modelos de Objaverse, CC-BY: ver greywood/objetos/creditos.json).

- Orientación común: el frente hacia +Y de Blender (= −Z en Godot), la izquierda hacia −X, el suelo en z = 0 y
  el centro en x = y = 0; el largo real del coche.
- Las piezas que se abren (puertas, capó, maletero o portón) salen como nodos propios con el origen en su
  bisagra. Las caras de todo lo que va con una puerta (chapa, panel de dentro, ventanilla, marco, tirador) se
  reparten a su puerta según dónde están, aunque en el modelo original vayan las dos puertas en una pieza.
- Menos caras donde sobran (bujes, asientos, motor) y texturas a 2048 como mucho.
- Coches abandonados (escaneos 3D de una pieza): se orientan, se escalan, se les quita el trozo de suelo del
  escaneo y se aligeran.
- Escribe <engine>/greywood/objetos/coches.json: para cada coche, sus piezas que se abren (nodo, tipo, eje y
  ángulo en coordenadas de Godot) y los sitios donde se registra (asiento, guantera, maletero).

Uso: python3 coches_prep.py <carpeta con los glb bajados> <engine> [solo=a,b] [ver=<carpeta de fotos>]
Luego: tools/objaverse/glb_jpeg.py sobre cada glb (Godot no lee los JPEG que saca Blender).
"""
import bpy, bmesh, sys, os, math, json, mathutils

V = mathutils.Vector
args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
SRC, ENGINE = args[0], args[1]
SOLO = None
VER = None
for a in args[2:]:
    if a.startswith('solo='):
        SOLO = a[5:].split(',')
    elif a.startswith('ver='):
        VER = a[4:]
OUT = os.path.join(ENGINE, 'greywood', 'objetos')

# piezas: tipo de cada pieza que se abre y qué piezas del modelo van con ella.
#   "panel": nombres (o parte del nombre) de la pieza principal; "con": lo que va con ella (sus caras se reparten
#   por cercanía a cada panel); "lado": si el panel tiene las dos puertas juntas, se parte por x = 0.
COCHES = {
    # el coche de Maya: cupé clásico azul (puertas, capó y maletero sueltos en el modelo)
    "g_coche_maya2": {
        "src": "c_int_2.glb", "giro": 180, "largo": 4.55, "polvo": True,
        "abren": [
            {"nodo": "puerta_i", "tipo": "lateral", "panel": ["puerta_L"], "con": ["ventana_side_2_L", "cromo_ventana_side_2_L", "picaporte_L", "picaporte_parte_L"]},
            {"nodo": "puerta_d", "tipo": "lateral", "panel": ["puerta_R"], "con": ["ventana_side_2_R", "cromo_ventana_side_2_R", "picaporte_R", "picaporte_parte_R"]},
            {"nodo": "capo", "tipo": "capo", "panel": ["capot"], "con": []},
            {"nodo": "maletero", "tipo": "maletero", "panel": ["cajuela_tapa"], "con": []},
        ],
        "diezmar": {"cubo_": 0.25, "asiento_": 0.5, "Motor_V8": 0.4, "tablero_cuero": 0.6, "volante_": 0.5},
        "sitios": {"asiento": ["asiento_delantero_cola_R"], "guantera": ["tablero_cuero"], "maletero": ["cajuela_tapa"]},
    },
    # el de Evan: todoterreno americano de 1977 (puertas de dos en dos en el modelo: se parten por lados)
    "g_coche_evan2": {
        "src": "c_camioneta_1.glb", "giro": -90, "largo": 4.75, "polvo": False,
        "abren": [
            {"nodo": "puerta_i", "tipo": "lateral", "panel": ["frontdoors_low"], "lado": -1,
             "con": ["frontinside_low", "frontrigthw_low", "doorhandle_low", "windowborder_low"]},
            {"nodo": "puerta_d", "tipo": "lateral", "panel": ["frontdoors_low"], "lado": 1,
             "con": ["frontinside_low", "frontrigthw_low", "doorhandle_low", "windowborder_low"]},
            {"nodo": "puerta_ti", "tipo": "lateral", "panel": ["passdoors_low"], "lado": -1,
             "con": ["passinside_low", "Passwindows_low", "doorhandle_low.001", "windowborder_low"]},
            {"nodo": "puerta_td", "tipo": "lateral", "panel": ["passdoors_low"], "lado": 1,
             "con": ["passinside_low", "Passwindows_low", "doorhandle_low.001", "windowborder_low"]},
            {"nodo": "capo", "tipo": "capo", "panel": ["hood_low"], "con": []},
            {"nodo": "trasera_i", "tipo": "trasera", "panel": ["backdoor_low"], "lado": -1, "con": ["backdoorwin_low", "doorhandle_low.002"]},
            {"nodo": "trasera_d", "tipo": "trasera", "panel": ["backdoor_low"], "lado": 1, "con": ["backdoorwin_low", "doorhandle_low.002"]},
        ],
        "diezmar": {},
        "sitios": {"asiento": ["seatcushon_low.001"], "guantera": ["dash_low"], "maletero": ["floor_low"]},
    },
}
# coches abandonados (escaneos de una pieza): orientación (se busca sola), largo y si llevan trozo de suelo
RUINAS = {
    "g_ruina_plymouth": {"src": "c_clasico_12.glb", "largo": 5.15, "suelo": True, "caras": 60000},
    "g_ruina_pickup": {"src": "c_camioneta_2.glb", "largo": 5.3, "suelo": True, "caras": 50000},
    "g_ruina_camion": {"src": "c_camioneta_20.glb", "largo": 5.1, "suelo": True, "caras": 50000},
}


def limpiar():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def importar(path):
    bpy.ops.import_scene.gltf(filepath=path)
    # nombres de las piezas: el del nodo padre (en estos modelos el nombre bueno va en el padre vacío)
    for o in list(bpy.context.scene.objects):
        if o.type == 'MESH':
            p = o.parent
            nombre = o.name
            while p is not None:
                if p.type == 'EMPTY' and not p.name.startswith(('Sketchfab', 'RootNode', 'root', 'GLTF', 'Object_', 'OSG')):
                    nombre = p.name + '|' + o.name
                    break
                p = p.parent
            o["pieza"] = nombre
    # sin padres y con las transformaciones aplicadas
    for o in list(bpy.context.scene.objects):
        if o.type == 'MESH':
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
    for o in list(bpy.context.scene.objects):
        if o.type != 'MESH':
            bpy.data.objects.remove(o, do_unlink=True)
    mallas = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    for o in mallas:
        if o.data.users > 1:
            o.data = o.data.copy()
    bpy.ops.object.select_all(action='DESELECT')
    for o in mallas:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mallas[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return mallas


def caja(obs):
    a = V((1e9,) * 3)
    b = V((-1e9,) * 3)
    for o in obs:
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            a = V(map(min, a, w))
            b = V(map(max, b, w))
    return a, b


def transformar(mallas, m):
    for o in mallas:
        o.data.transform(m)
        o.data.update()


def normalizar(mallas, giro, largo):
    transformar(mallas, mathutils.Matrix.Rotation(math.radians(giro), 4, 'Z'))
    a, b = caja(mallas)
    k = largo / (b.y - a.y)
    transformar(mallas, mathutils.Matrix.Scale(k, 4))
    a, b = caja(mallas)
    c = (a + b) / 2
    transformar(mallas, mathutils.Matrix.Translation(V((-c.x, -c.y, -a.z))))


def piezas_de(mallas, nombres):
    out = []
    for o in mallas:
        n = o.get("pieza", o.name)
        for x in nombres:
            if n == x or n.startswith(x + '|') or n.startswith(x + '_') or ('|' + x) in n or n.split('|')[0] == x:
                out.append(o)
                break
    return out


def separar_caras(o, sel_fn, nombre):
    """Saca de o las caras que cumplen sel_fn(centro) a un objeto nuevo; devuelve el nuevo (o None)."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    elegir = [f for f in bm.faces if sel_fn(o.matrix_world @ f.calc_center_median())]
    if not elegir:
        bm.free()
        return None
    nuevo = o.copy()
    nuevo.data = o.data.copy()
    nuevo.name = nombre
    bpy.context.scene.collection.objects.link(nuevo)
    ids = set(f.index for f in elegir)
    # en el nuevo quedan solo las elegidas; en el original, las demás
    bm2 = bmesh.new()
    bm2.from_mesh(nuevo.data)
    bm2.faces.ensure_lookup_table()
    bmesh.ops.delete(bm2, geom=[f for f in bm2.faces if f.index not in ids], context='FACES')
    bm2.to_mesh(nuevo.data)
    bm2.free()
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in ids], context='FACES')
    bm.to_mesh(o.data)
    bm.free()
    return nuevo


def unir(obs, nombre):
    obs = [o for o in obs if o is not None and len(o.data.polygons) > 0]
    if not obs:
        return None
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    r = bpy.context.view_layer.objects.active
    r.name = nombre
    r.data.name = nombre
    return r


def diezmar(mallas, reglas):
    for o in mallas:
        n = o.get("pieza", o.name)
        for clave, ratio in reglas.items():
            if clave in n and len(o.data.polygons) > 300:
                md = o.modifiers.new("dz", 'DECIMATE')
                md.ratio = ratio
                bpy.context.view_layer.objects.active = o
                bpy.ops.object.modifier_apply(modifier=md.name)
                break


def texturas_2k():
    for im in bpy.data.images:
        if im.size[0] > 2048 or im.size[1] > 2048:
            k = 2048.0 / max(im.size[0], im.size[1])
            im.scale(int(im.size[0] * k), int(im.size[1] * k))


def a_godot(p):
    return [round(p.x, 4), round(p.z, 4), round(-p.y, 4)]


def bisagra(o, tipo):
    a, b = caja([o])
    c = (a + b) / 2
    if tipo == "lateral":
        izq = c.x < 0
        h = V((a.x if izq else b.x, b.y - 0.03, c.z))
        return h, [0, 1, 0], (-1.15 if izq else 1.15)
    if tipo == "capo":
        return V((0, a.y + 0.03, b.z - 0.02)), [1, 0, 0], 0.95
    if tipo == "maletero":
        return V((0, b.y - 0.03, b.z - 0.01)), [1, 0, 0], -1.2
    if tipo == "trasera":
        # puertas traseras de granero: bisagra en el borde de fuera, se abren hacia atrás
        izq = c.x < 0
        return V((a.x if izq else b.x, a.y + 0.02, c.z)), [0, 1, 0], (-1.55 if izq else 1.55)
    if tipo == "porton":
        return V((0, b.y, b.z - 0.02)), [1, 0, 0], -1.45
    return c, [0, 1, 0], 1.0


def poner_origen(o, punto):
    bpy.context.scene.cursor.location = punto
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')


def exportar(nombre):
    texturas_2k()
    bpy.ops.object.select_all(action='SELECT')
    ruta = os.path.join(OUT, nombre + '.glb')
    bpy.ops.export_scene.gltf(filepath=ruta, export_format='GLB', use_selection=True, export_yup=True,
                              export_apply=True, export_extras=False, export_cameras=False, export_lights=False)
    return ruta


def foto(nombre, extra=""):
    if not VER:
        return
    os.makedirs(VER, exist_ok=True)
    obs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    a, b = caja(obs)
    c = (a + b) / 2
    r = (b - a).length
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_WORKBENCH'
    sc.display.shading.light = 'STUDIO'
    sc.display.shading.color_type = 'TEXTURE'
    sc.render.resolution_x = 640
    sc.render.resolution_y = 420
    cam = bpy.data.objects.get('cam') or bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
    if cam.name not in sc.collection.objects:
        sc.collection.objects.link(cam)
    sc.camera = cam
    for i, (az, el) in enumerate([(210, 16), (300, 22)]):
        aa = math.radians(az)
        e = math.radians(el)
        d = V((math.cos(aa) * math.cos(e), math.sin(aa) * math.cos(e), math.sin(e)))
        cam.location = c + d * r * 1.1
        cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler()
        cam.data.lens = 35
        sc.render.filepath = os.path.join(VER, f"{nombre}{extra}_{i}.png")
        bpy.ops.render.render(write_still=True)


def preparar_coche(nombre, cfg):
    limpiar()
    mallas = importar(os.path.join(SRC, cfg["src"]))
    normalizar(mallas, cfg["giro"], cfg["largo"])
    diezmar(mallas, cfg.get("diezmar", {}))
    a_tot, b_tot = caja(mallas)
    info = {"abren": [], "sitios": {}, "caja": [round(b_tot.x - a_tot.x, 3), round(b_tot.z - a_tot.z, 3), round(b_tot.y - a_tot.y, 3)]}
    # sitios para registrar (antes de mover nada)
    for clave, nombres in cfg.get("sitios", {}).items():
        obs = piezas_de(mallas, nombres)
        if not obs:
            continue
        a, b = caja(obs)
        c = (a + b) / 2
        if clave == "asiento":
            p = V((c.x, c.y, b.z + 0.08))
            if (b.x - a.x) > 1.0:
                p.x = b.x - (b.x - a.x) * 0.22   # banco corrido: el lado del acompañante (derecha, +X)
        elif clave == "guantera":
            p = V((b.x - (b.x - a.x) * 0.25, c.y, c.z))
        elif (b.y - a.y) > 2.5:
            p = V((0, a.y + 0.8, b.z + 0.1))     # suelo largo (todoterreno): la zona de carga de atrás
        else:
            p = V((0, c.y, c.z - 0.25))          # bajo la tapa del maletero
        info["sitios"][clave] = a_godot(p)
    # piezas que se abren
    usados = set()
    for ab in cfg["abren"]:
        mallas = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o.name not in usados]
        paneles = piezas_de(mallas, ab["panel"])
        con = piezas_de(mallas, ab.get("con", []))
        lado = ab.get("lado", 0)
        if not paneles:
            print("SIN PANEL", nombre, ab["nodo"])
            continue
        # la caja del panel de esta puerta (solo su lado si el panel trae las dos)
        pa, pb = caja(paneles)
        if lado != 0:
            if lado < 0:
                pb = V((min(pb.x, 0.0), pb.y, pb.z))
            else:
                pa = V((max(pa.x, 0.0), pa.y, pa.z))
        margen = 0.06

        def dentro(w, pa=pa, pb=pb, lado=lado):
            if lado < 0 and w.x > 0:
                return False
            if lado > 0 and w.x < 0:
                return False
            return pa.x - margen <= w.x <= pb.x + margen and pa.y - margen <= w.y <= pb.y + margen and pa.z - margen <= w.z <= pb.z + margen

        trozos = []
        for o in paneles + con:
            if o.name not in bpy.context.scene.objects:
                continue
            if lado == 0 and o in paneles:
                # el panel entero es esta pieza
                n2 = o.copy()
                n2.data = o.data.copy()
                bpy.context.scene.collection.objects.link(n2)
                bpy.data.objects.remove(o, do_unlink=True)
                trozos.append(n2)
                continue
            t = separar_caras(o, dentro, ab["nodo"] + "_t")
            if t:
                trozos.append(t)
        mallas = [o for o in bpy.context.scene.objects if o.type == 'MESH']
        pieza = unir(trozos, ab["nodo"])
        if pieza is None:
            continue
        h, eje, ang = bisagra(pieza, ab["tipo"])
        poner_origen(pieza, h)
        info["abren"].append({"nodo": ab["nodo"], "tipo": ab["tipo"], "bisagra": a_godot(h), "eje": eje, "abre": ang})
        usados.add(ab["nodo"])
    # el resto, una carrocería (de una pieza por material: menos nodos)
    resto = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o.name not in usados]
    unir(resto, "carroceria")
    for o in bpy.context.scene.objects:
        if o.type == 'MESH' and o.name != "carroceria":
            pass
    ruta = exportar(nombre)
    foto(nombre)
    tri = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == 'MESH')
    print("COCHE", nombre, "caras", tri, "abren", [x["nodo"] for x in info["abren"]], "sitios", list(info["sitios"].keys()), ruta, flush=True)
    return info


def preparar_ruina(nombre, cfg):
    limpiar()
    mallas = importar(os.path.join(SRC, cfg["src"]))
    o = unir(mallas, "ruina")
    if cfg.get("suelo"):
        a, b = caja([o])
        bm = bmesh.new()
        bm.from_mesh(o.data)
        # 1) el trozo de suelo del escaneo: caras casi planas y muy bajas
        quitar = [f for f in bm.faces if f.calc_center_median().z < a.z + 0.12 and abs(f.normal.z) > 0.55]
        bmesh.ops.delete(bm, geom=quitar, context='FACES')
        # 2) la huella del coche (lo que queda alto) y fuera de ella todo (hierbas, piedras, restos)
        altos = sorted([(v.co.x, v.co.y) for v in bm.verts if v.co.z > a.z + 0.35])
        if len(altos) > 100:
            xs = sorted(p[0] for p in altos)
            ys = sorted(p[1] for p in altos)
            n = len(xs)
            x0, x1 = xs[int(n * 0.01)] - 0.12, xs[int(n * 0.99)] + 0.12
            y0, y1 = ys[int(n * 0.01)] - 0.12, ys[int(n * 0.99)] + 0.12
            fuera = [f for f in bm.faces if not (x0 <= f.calc_center_median().x <= x1 and y0 <= f.calc_center_median().y <= y1)]
            bmesh.ops.delete(bm, geom=fuera, context='FACES')
        bm.to_mesh(o.data)
        bm.free()
    a, b = caja([o])
    t = b - a
    normalizar([o], 90 if t.x > t.y else 0, cfg["largo"])
    if len(o.data.polygons) > cfg["caras"]:
        md = o.modifiers.new("dz", 'DECIMATE')
        md.ratio = cfg["caras"] / len(o.data.polygons)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=md.name)
    a, b = caja([o])
    ruta = exportar(nombre)
    foto(nombre)
    print("RUINA", nombre, "caras", len(o.data.polygons), "tam", [round(x, 2) for x in (b - a)], ruta, flush=True)
    return {"abren": [], "sitios": {"dentro": a_godot(V((0, 0.2, (b.z - a.z) * 0.55)))}, "caja": [round(b.x - a.x, 3), round(b.z - a.z, 3), round(b.y - a.y, 3)]}


datos_path = os.path.join(OUT, 'coches.json')
datos = json.load(open(datos_path)) if os.path.exists(datos_path) else {}
for nombre, cfg in COCHES.items():
    if SOLO and nombre not in SOLO:
        continue
    datos[nombre] = preparar_coche(nombre, cfg)
for nombre, cfg in RUINAS.items():
    if SOLO and nombre not in SOLO:
        continue
    datos[nombre] = preparar_ruina(nombre, cfg)
json.dump(datos, open(datos_path, 'w'), indent=1, ensure_ascii=False)
print("HECHO", datos_path)
