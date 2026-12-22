#!/usr/bin/env python3
"""Amuebla GREYWOOD con los modelos reales de Zarek (zarek/muebles, zarek/objetos, zarek/kit).

    python3 tools/greywood/amueblar.py <carpeta engine> [--plano=/tmp/x.png]

- Cambia cada mueble del plano (cajas de datos.json) por un modelo de verdad del mismo tamaño, mirando hacia
  la sala (la espalda contra la pared más cercana), y borra de modelos/muebles.glb los triángulos de esa caja.
- Viste cada sala según lo que es: muebles contra las paredes libres, cuadros, espejos y relojes colgados, cosas
  encima de mesas y cómodas, trastos por el suelo y telarañas en los rincones del techo.
- Pone las luces de dentro: pocas y con sentido (la chimenea encendida, una vela, una bombilla que falla...) y el
  resto de la casa a oscuras; cada sala lleva cuánto ambiente le llega (para que la linterna haga falta).
Escribe greywood/amueblado.json, que carga greywood/interior.gd.
"""
import sys, json, math, random, struct, os
import numpy as np
from shapely.geometry import Polygon, Point, LineString, box, MultiPolygon
from shapely import affinity
from shapely.ops import unary_union

ENG = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else "."
OPC = {a.split("=")[0]: (a.split("=", 1)[1] if "=" in a else "1") for a in sys.argv[1:] if a.startswith("--")}
sys.path.insert(0, os.path.join(ENG, "tools/greywood"))
from limpiar_glb import Glb  # noqa: E402

D = json.load(open(os.path.join(ENG, "greywood/datos.json")))
NIV = D["niveles"]
rng = random.Random(1974)
PI = math.pi

# --------------------------------------------------------------------------------------------- catálogo de modelos
def _mat(n):
    if "matrix" in n:
        return np.array(n["matrix"]).reshape(4, 4).T
    T = np.eye(4); T[:3, 3] = n.get("translation", [0, 0, 0])
    x, y, z, w = n.get("rotation", [0, 0, 0, 1])
    R = np.eye(4)
    R[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                 [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                 [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    return T @ R @ np.diag(list(n.get("scale", [1, 1, 1])) + [1])


def caja_glb(path):
    b = open(path, "rb").read()
    jl = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + jl])
    mn = np.full(3, 1e9); mx = np.full(3, -1e9)

    def visit(i, P):
        nonlocal mn, mx
        n = j["nodes"][i]; M = P @ _mat(n)
        if "mesh" in n:
            for pr in j["meshes"][n["mesh"]]["primitives"]:
                a = j["accessors"][pr["attributes"]["POSITION"]]
                lo, hi = np.array(a["min"]), np.array(a["max"])
                for cx in (lo[0], hi[0]):
                    for cy in (lo[1], hi[1]):
                        for cz in (lo[2], hi[2]):
                            p = M @ np.array([cx, cy, cz, 1]); mn = np.minimum(mn, p[:3]); mx = np.maximum(mx, p[:3])
        for c in n.get("children", []):
            visit(c, M)
    for r in j["scenes"][j.get("scene", 0)]["nodes"]:
        visit(r, np.eye(4))
    return mx - mn, mn


_INFO = {}
def info(nombre):
    if nombre not in _INFO:
        for carpeta in ("zarek/muebles", "zarek/objetos", "zarek/kit", "greywood/objetos"):
            ruta = os.path.join(ENG, carpeta, nombre + ".glb")
            if os.path.exists(ruta):
                tam, mn = caja_glb(ruta)
                _INFO[nombre] = {"ruta": carpeta + "/" + nombre, "tam": tam, "mn": mn}
                break
        else:
            raise KeyError("no existe el modelo " + nombre)
    return _INFO[nombre]

# modelos que no miran a +Z: giro (alrededor de Y) para que su frente quede en +Z (revisado con fotos de Blender)
GIRO = {"vict_antique_wardrobe": -PI / 2, "vict_antique_wardrobe_free": -PI / 2, "vict_victorian_lounge_sofa": -PI / 2,
        "vict_victorian_two_seat_sofa": -PI / 2, "obj_candle_wall_lamp": PI / 2, "luz_aplique_antiguo": PI,
        "obj_pendulum_clock": -PI / 2, "obj_wooden_cuckoo_clock": -PI / 2, "obj_biblical_scene_from_nurember": PI / 2,
        "ropa_towel_rail": -PI / 2, "x_tortura_hanging_wall_chains": -PI / 2, "t_espejo_roto": -PI / 2,
        "luz_aplique_retro": -PI / 2, "luz_aplique_cristal": PI / 2}

def tam_girado(nombre):
    """Ancho (a lo largo del frente), alto y fondo del modelo ya mirando a +Z."""
    t = info(nombre)["tam"]
    if abs(math.sin(GIRO.get(nombre, 0.0))) > 0.7:
        return np.array([t[2], t[1], t[0]])
    return t.copy()

# superficie de encima utilizable: alto (en el modelo) y fracción útil del ancho/fondo
TAPA = {"mesa_carnicero": None, "dining_table": 0.877, "WoodenTable_03": None, "wooden_table_02": None, "vict_table": None, "painted_wooden_table": None,
        "WoodenTable_01": None, "s_escritorio": None, "vict_antique_desk": None, "side_table_01": None, "ClassicNightstand_01": None,
        "painted_wooden_nightstand": None, "round_wooden_table_02": None, "round_wooden_table_01": None, "small_wooden_table_01": None,
        "CoffeeTable_01": None, "gothic_coffee_table": None, "coffee_table_round_01": None, "s_comoda": None, "s_comoda2": None,
        "GothicCommode_01": None, "painted_wooden_cabinet": None, "ClassicConsole_01": None, "vintage_wooden_drawer_01": None,
        "pian_victorian_fire_place__free": None, "pian_dusty_piano": None, "s_baul_viaje": None, "wooden_crate_02": None,
        "cardboard_box_01": None, "vict_antique_iron_safe": None, "side_table_tall_01": None, "drawer_cabinet": None,
        "s_tocador": 0.8, "coci_old_gas_stove_and_oven": None}

# ---------------------------------------------------------------------------------------- geometría de la casa
def lv_y(lv):
    return float(NIV[lv]["y"])

MUROS = {}
for m in D["muros"]:
    lv, x0, z0, x1, z1, t, y, h = m
    MUROS.setdefault(lv, []).append((LineString([(x0, z0), (x1, z1)]).buffer(t / 2 + 0.015, cap_style=3, join_style=2), y, y + h))

def muros_en(lv, y0, y1):
    return unary_union([g for g, a, b in MUROS.get(lv, []) if a < y1 and b > y0])

SUELOS = {}
for s in D["suelos"]:
    p = Polygon(s["p"]).buffer(0)
    for h in s.get("hue", []):
        p = p.difference(box(h[0], h[1], h[2], h[3]))
    SUELOS[(s["lv"], s["n"])] = p

SALAS = {(s["lv"], s["n"]): s for s in D["salas"]}

def puertas_en(lv, extra=0.75):
    return [Point(p["a"]).buffer(float(p["w"]) / 2 + extra) for p in D["puertas"] if p["lv"] == lv]

def escaleras_en(lv):
    ly = lv_y(lv)
    zonas = []
    for r in D["rampas"]:
        y0, y1 = sorted([float(r["yA"]), float(r["yB"])])
        if y0 - 0.3 <= ly <= y1 + 0.3:
            a, b = np.array(r["a"], float), np.array(r["b"], float)
            u = (b - a) / max(1e-6, np.linalg.norm(b - a))
            # el pie y la llegada de cada escalera, libres (1,3 m más allá de cada punta)
            zonas.append(LineString([a - u * 1.3, b + u * 1.3]).buffer(float(r["ancho"]) / 2 + 0.3, cap_style=2))
    for r in D["rellanos"]:
        if abs(float(r["y"]) - ly) < 2.2:
            a, b = r["a"], r["b"]
            zonas.append(box(min(a[0], b[0]) - 0.3, min(a[1], b[1]) - 0.3, max(a[0], b[0]) + 0.3, max(a[1], b[1]) + 0.3))
    return zonas

def patrullas_en(lv):
    return [LineString(m["ruta"]).buffer(0.45) for m in D["marcas"] if m.get("k") == "pat" and m["lv"] == lv]

# ventanas: cajas del cristal de casa.glb
def ventanas():
    g = Glb(os.path.join(ENG, "greywood/modelos/casa.glb"))
    res = []
    for nodo in g.j["nodes"]:
        nm = nodo.get("name", "")
        if "mesh" not in nodo or not nm.endswith("_vidrio"):
            continue
        pr = g.j["meshes"][nodo["mesh"]]["primitives"][0]
        pos = g.vista(pr["attributes"]["POSITION"]).astype(float)
        idx = g.vista(pr["indices"]).astype(int).reshape(-1, 3)
        t = pos[idx]; c = t.mean(1)
        usado = np.zeros(len(t), bool)
        for i in range(len(t)):
            if usado[i]:
                continue
            cola = [i]; usado[i] = True; mi = []
            while cola:
                k = cola.pop(); mi.append(k)
                d = np.linalg.norm(c - c[k], axis=1)
                nb = np.where((d < 0.9) & ~usado)[0]; usado[nb] = True; cola.extend(nb.tolist())
            p = t[mi].reshape(-1, 3); mn, mx = p.min(0), p.max(0)
            if mx[1] - mn[1] < 0.3 or max(mx[0] - mn[0], mx[2] - mn[2]) < 0.3:
                continue
            res.append((mn, mx))
    return res
VENTANAS = ventanas()

def ventanas_en(lv):
    ly = lv_y(lv); h = float(NIV[lv]["h"])
    out = []
    for mn, mx in VENTANAS:
        if ly - 0.2 < mn[1] < ly + h:
            out.append({"poly": box(mn[0] - 0.2, mn[2] - 0.65, mx[0] + 0.2, mx[2] + 0.65), "alfeizar": mn[1] - ly,
                        "linea": box(mn[0] - 0.1, mn[2] - 0.12, mx[0] + 0.1, mx[2] + 0.12)})
    return out

# techos: caras que miran hacia abajo en casa.glb (el suelo de la planta de arriba, el tejado)
def _techos():
    g = Glb(os.path.join(ENG, "greywood/modelos/casa.glb"))
    T = []
    for nodo in g.j["nodes"]:
        if "mesh" not in nodo:
            continue
        pr = g.j["meshes"][nodo["mesh"]]["primitives"][0]
        pos = g.vista(pr["attributes"]["POSITION"]).astype(float)
        idx = g.vista(pr["indices"]).astype(int).reshape(-1, 3)
        t = pos[idx]
        n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        ln = np.linalg.norm(n, axis=1) + 1e-12
        T.append(t[(n[:, 1] / ln) < -0.6])
    return np.concatenate(T)
TECHOS = _techos()

def _suelos_glb():
    g = Glb(os.path.join(ENG, "greywood/modelos/casa.glb"))
    T = []
    for nodo in g.j["nodes"]:
        if "mesh" not in nodo:
            continue
        pr = g.j["meshes"][nodo["mesh"]]["primitives"][0]
        pos = g.vista(pr["attributes"]["POSITION"]).astype(float)
        idx = g.vista(pr["indices"]).astype(int).reshape(-1, 3)
        t = pos[idx]
        n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        ln = np.linalg.norm(n, axis=1) + 1e-12
        T.append(t[(n[:, 1] / ln) > 0.9])
    return np.concatenate(T)
SUELOS_T = _suelos_glb()

def suelo_en(x, z, ly):
    """Altura de la cara de arriba del suelo en (x, z) cerca de la planta ly (la tarima va algo por encima)."""
    t = SUELOS_T
    a, b, c = t[:, 0], t[:, 1], t[:, 2]
    v0 = c[:, [0, 2]] - a[:, [0, 2]]; v1 = b[:, [0, 2]] - a[:, [0, 2]]; v2 = np.array([x, z]) - a[:, [0, 2]]
    d00 = (v0 * v0).sum(1); d01 = (v0 * v1).sum(1); d11 = (v1 * v1).sum(1); d20 = (v2 * v0).sum(1); d21 = (v2 * v1).sum(1)
    den = d00 * d11 - d01 * d01 + 1e-12
    u = (d11 * d20 - d01 * d21) / den; v = (d00 * d21 - d01 * d20) / den
    ok = (u >= -1e-4) & (v >= -1e-4) & (u + v <= 1 + 1e-4)
    y = a[:, 1] + u * (c[:, 1] - a[:, 1]) + v * (b[:, 1] - a[:, 1])
    y = y[ok & (y > ly - 0.15) & (y < ly + 0.35)]
    return float(y.max()) if len(y) else ly

def techo_en(x, z, y_suelo, minimo=2.4):
    """Altura del techo sobre (x, z) para un suelo a y_suelo."""
    t = TECHOS
    a, b, c = t[:, 0], t[:, 1], t[:, 2]
    v0 = c[:, [0, 2]] - a[:, [0, 2]]; v1 = b[:, [0, 2]] - a[:, [0, 2]]; v2 = np.array([x, z]) - a[:, [0, 2]]
    d00 = (v0 * v0).sum(1); d01 = (v0 * v1).sum(1); d11 = (v1 * v1).sum(1); d20 = (v2 * v0).sum(1); d21 = (v2 * v1).sum(1)
    den = d00 * d11 - d01 * d01 + 1e-12
    u = (d11 * d20 - d01 * d21) / den; v = (d00 * d21 - d01 * d20) / den
    ok = (u >= -1e-4) & (v >= -1e-4) & (u + v <= 1 + 1e-4)
    y = a[:, 1] + u * (c[:, 1] - a[:, 1]) + v * (b[:, 1] - a[:, 1])
    y = y[ok & (y > y_suelo + minimo)]
    return float(y.min()) if len(y) else y_suelo + 3.0

# --------------------------------------------------------------------------------------------- piezas puestas
PIEZAS = []      # modelos: {m, p, r, s, lv, ...}
CHOQUES = []     # cajas: [cx, cy, cz, sx, sy, sz, giro]
LUCES = []
SONIDOS = []
OCUP = {}        # lv -> lista de huellas (polígonos) de lo que ya está en el suelo
TAPAS = []       # superficies donde se puede dejar algo: {lv, sala, centro, ancho, fondo, giro, y, ocupado:[]}
CORTE = []       # cajas del plano cuyos triángulos se borran de muebles.glb: [lv, x0, z0, x1, z1, y0, y1]

def rot(r, x, z):
    return x * math.cos(r) + z * math.sin(r), -x * math.sin(r) + z * math.cos(r)

def huella(cx, cz, ancho, fondo, r):
    b = box(-ancho / 2, -fondo / 2, ancho / 2, fondo / 2)
    # el giro de Godot alrededor de Y (x' = x cos + z sin, z' = -x sin + z cos) es un giro de -r en el plano (x, z)
    b = affinity.rotate(b, -r, origin=(0, 0), use_radians=True)
    return affinity.translate(b, cx, cz)

def poner(nombre, centro, y, frente, escala=(1, 1, 1), lv="0", sala="", choca=None, tag="", colgado=False, tapa=True, ocupa=True, ancla=None):
    """Pone un modelo con el centro de su caja en `centro` (x, z) y el frente mirando hacia `frente` (vector x, z o
    ángulo). La altura y es la de la base; si va colgado de una pared, la del centro; con ancla="techo", la de
    arriba; con ancla="origen", la del origen del modelo (el mantel, los cables)."""
    inf = info(nombre)
    tam, mn = inf["tam"], inf["mn"]
    if isinstance(frente, (int, float)):
        th = float(frente)
    else:
        th = math.atan2(frente[0], frente[1])
    r = th + GIRO.get(nombre, 0.0)
    s = np.array(escala, float)
    c0 = (mn + tam / 2) * s
    ox, oz = rot(r, c0[0], c0[2])
    if ancla == "origen":
        py = y
    elif ancla == "techo":
        py = y - (mn[1] + tam[1]) * s[1]
    elif colgado:
        py = y - c0[1]
    else:
        py = y - mn[1] * s[1]
    p = [centro[0] - ox, py, centro[1] - oz]
    pieza = {"m": inf["ruta"], "p": [round(v, 4) for v in p], "r": round(r, 4), "lv": lv}
    if np.any(np.abs(s - 1) > 1e-3):
        pieza["s"] = [round(float(v), 4) for v in s]
    if tag:
        pieza["t"] = tag
    if sala:
        pieza["sala"] = sala
    PIEZAS.append(pieza)
    tg = tam_girado(nombre)
    sg = np.array([s[2], s[1], s[0]]) if abs(math.sin(GIRO.get(nombre, 0.0))) > 0.7 else s
    ancho, alto, fondo = tg[0] * sg[0], tg[1] * sg[1], tg[2] * sg[2]
    hu = huella(centro[0], centro[1], ancho, fondo, th)
    base = py + mn[1] * s[1]
    if choca is None:
        choca = (not colgado) and alto >= 0.4 and ancho * fondo >= 0.12
    if choca:
        CHOQUES.append([round(centro[0], 3), round(base + alto / 2, 3), round(centro[1], 3), round(ancho * 0.96, 3), round(alto, 3), round(fondo * 0.96, 3), round(th, 4)])
    if ocupa and not colgado:
        OCUP.setdefault(lv, []).append((hu, base + alto))
    if tapa and nombre in TAPA and not colgado:
        ty = base + (TAPA[nombre] * s[1] if TAPA[nombre] is not None else alto)
        TAPAS.append({"lv": lv, "sala": sala, "c": centro, "ancho": ancho * 0.8, "fondo": fondo * 0.7, "th": th, "y": ty, "ocup": [], "m": nombre})
    return pieza, hu, alto

# ------------------------------------------------------------------------------------------- comprobaciones
def obstaculos(lv, y0=0.05, y1=1.9):
    ly = lv_y(lv)
    g = [muros_en(lv, ly + y0, ly + y1)]
    g += escaleras_en(lv)
    return unary_union(g)

_OBST = {}
def obst(lv):
    if lv not in _OBST:
        _OBST[lv] = obstaculos(lv)
    return _OBST[lv]

def tapa_en(lv, x, z):
    """La superficie (mesa, cómoda...) más cercana a (x, z)."""
    mejor = None
    for t in TAPAS:
        if t["lv"] != lv:
            continue
        d = math.dist(t["c"], (x, z))
        if mejor is None or d < mejor[0]:
            mejor = (d, t)
    return mejor[1] if mejor and mejor[0] < 1.5 else None

def ocupado(lv, hu, alto_min=0.0):
    for g, top in OCUP.get(lv, []):
        if top > alto_min and g.intersects(hu) and g.intersection(hu).area > 1e-4:
            return True
    return False

def suelo_de(lv, sala):
    return SUELOS.get((lv, sala))

# --------------------------------------------------------------------------------- 1) muebles del plano
# tipo -> (modelos posibles, modo) ; modo: 'pared' (espalda a la pared), 'libre' (por su eje largo), 'silla',
# 'sillon' (mira al centro de la sala o a la chimenea), 'cama' (cabecero a la pared)
PLANO = {
    "armario": (["vict_antique_wardrobe", "s_armario_alto", "GothicCabinet_01", "vintage_cabinet_01", "painted_wooden_cabinet_02"], "pared"),
    "armario_bajo": (["s_comoda", "GothicCommode_01", "painted_wooden_cabinet", "s_comoda2", "vintage_wooden_drawer_01"], "pared"),
    "estanteria": (["wooden_bookshelf_worn", "vict_antique_wooden_bookcase___ga", "Shelf_01"], "pared"),
    "mesita": (["side_table_01", "ClassicNightstand_01", "painted_wooden_nightstand", "round_wooden_table_02"], "libre"),
    "mesa_baja": (["CoffeeTable_01", "gothic_coffee_table", "coffee_table_round_01"], "libre"),
    "silla": (["dining_chair_02", "painted_wooden_chair_01", "vict_antique_chair"], "silla"),
    "sillon": (["vict_victorian_armchair", "vict_antique_chair", "Rockingchair_01"], "sillon"),
    "sofa": (["painted_wooden_sofa", "sofa_02"], "sillon"),
    "mesa": (["dining_table", "vict_table", "WoodenTable_03", "painted_wooden_table"], "libre"),
    "escritorio": (["s_escritorio", "vict_antique_desk"], "pared"),
    "cama": (["GothicBed_01", "old_bed_frame"], "cama"),
    "cama_dosel": (["GothicBed_01"], "cama"),
    "lavabo": (["s_aguamanil"], "pared"),
    "inodoro": (["s_inodoro"], "pared"),
    "banera": (["bano_classic_bathtub"], "pared"),
    "encimera": (["painted_wooden_cabinet", "s_comoda"], "pared"),
    "cocina_economica": (["coci_old_gas_stove_and_oven"], "pared"),
    "isla": (["painted_wooden_table"], "libre"),
    "piano": (["pian_old_wooden_grand_piano"], "piano"),
    "chimenea": (["pian_victorian_fire_place__free"], "pared"),
    "caja_fuerte": (["vict_antique_iron_safe"], "pared"),
    "baul": (["treasure_chest", "s_baul_viaje"], "pared"),
    "caja": (["terr_old_and_dusty_multi_crate_st", "wooden_crate_02", "cardboard_box_01"], "libre"),
    "maniqui": (["t_maniqui_1900"], "sillon"),
    "camastro": (["x_tortura_horror_bed"], "libre"),
    "cadenas": (["x_tortura_hanging_wall_chains"], "pared"),
    "cuadro_electrico": (["e_cuadro_vintage"], "pared"),
    "mesa_redonda": (["round_wooden_table_02"], "libre"),
    "banco": (["WoodenTable_03"], "pared"),
    "caldera": (["caldera"], "pared"),
    "maquina": (["caldera"], "pared"),
    "deposito": (["s_deposito"], "pared"),
    "tapado": (["terr_old_and_dusty_multi_crate_st"], "libre"),
    # lo que en el plano era de código (dic 2026): modelos de verdad
    "pedestal": (["pedestal_piedra"], "libre"),
    "altar": (["g_altar_piedra"], "libre"),
    "lapidas": (["g_piedras_tumba"], "pared"),
    "sierra": (["mesa_carnicero"], "pared"),
    "mascaras": (["WoodenTable_03"], "pared"),
    "ganchos": (["x_carnicero_sacrificial_hook"], "pared"),
}
# según la sala, otro modelo (sala, tipo) -> modelos
PLANO_SALA = {
    ("Vestíbulo y escalera principal", "armario"): ["drawer_cabinet", "vintage_grandfather_clock_01"],
    ("Oficina del padre", "armario"): ["painted_wooden_cabinet"],
    ("Oficina del padre", "silla"): ["vict_antique_chair"],
    ("Oficina del padre", "estanteria"): ["vict_antique_wooden_bookcase___ga"],
    ("Biblioteca", "estanteria"): ["vict_antique_wooden_bookcase___ga", "wooden_bookshelf_worn"],
    ("Biblioteca", "mesa"): ["dining_table"],
    ("Comedor", "mesa"): ["dining_table"],
    ("Comedor", "silla"): ["dining_chair_02"],
    ("Comedor", "encimera"): ["GothicCommode_01", "ClassicConsole_01"],
    ("Antecocina", "estanteria"): ["Shelf_01"],
    ("Despensa", "estanteria"): ["Shelf_01"],
    ("Cocina", "encimera"): ["painted_wooden_cabinet"],
    ("Lavadero", "lavabo"): ["s_fregadero_piedra"],
    ("Lavadero", "maquina"): ["painted_wooden_cabinet"],
    ("Habitación de los padres", "mesita"): ["ClassicNightstand_01"],
    ("Habitación de los padres", "mesa"): ["s_tocador"],
    ("Habitación de los padres", "sillon"): ["Rockingchair_01"],
    ("Vestidor", "armario"): ["vict_antique_wardrobe", "vict_antique_wardrobe_free"],
    ("Antigua habitación de Damian", "cama"): ["old_bed_frame"],
    ("Antigua habitación de Damian", "escritorio"): ["vict_antique_desk"],
    ("Antigua habitación de Damian", "estanteria"): ["Shelf_01"],
    ("Antigua habitación de Damian", "armario"): ["s_armario_alto"],
    ("Dormitorio de invitados", "armario"): ["GothicCommode_01"],
    ("Dormitorio de invitados", "silla"): ["painted_wooden_chair_02"],
    ("Dormitorio", "armario"): ["GothicCabinet_01", "s_comoda"],
    ("Ropero", "estanteria"): ["painted_wooden_cabinet_02"],
    ("Baño", "banera"): ["bano_old_bathtube"],
    ("Buhardilla", "cama"): ["old_bed_frame"],
    ("Habitación cerrada de la torre", "baul"): ["treasure_chest"],
    ("Archivo", "armario"): ["vintage_wooden_drawer_01", "drawer_cabinet"],
    ("Archivo", "mesa"): ["painted_wooden_table"],
    ("Archivo", "estanteria"): ["wooden_bookshelf_worn"],
    ("Almacenes", "estanteria"): ["Shelf_01"],
    ("Habitación cerrada", "cama"): ["old_bed_frame"],
    ("Habitación cerrada", "silla"): ["painted_wooden_chair_01"],
    ("Taller de Damian", "estanteria"): ["Shelf_01"],
    ("Almacén", "estanteria"): ["Shelf_01"],
    ("Almacén", "caja"): ["terr_old_and_dusty_multi_crate_st", "wooden_crate_02"],
    ("Zona de mantenimiento", "deposito"): None,   # se queda el del plano
}
NO_TOCAR = {"cortina", "alfombra"}
# tipos de mueble que tienen espalda: se arriman a la pared más cercana
CON_ESPALDA = {"pared", "cama", "piano"}

def sala_de(lv, x, z):
    for (l, n), s in SALAS.items():
        if l == lv and Polygon(s["p"]).buffer(0.05).contains(Point(x, z)):
            return n
    return ""

def pared_mas_cercana(lv, b, y):
    """De los cuatro lados de la caja b (x0, z0, x1, z1), cuál tiene una pared más cerca. Devuelve el vector
    hacia dentro (hacia donde mira el mueble) y la distancia. Se mide un poco por fuera de cada lado (si la caja
    toca la pared, todos los lados darían 0) y, a igualdad, gana el lado largo."""
    x0, z0, x1, z1 = b
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    mu = muros_en(lv, y + 0.3, y + 1.6)
    lados = [((0, 1), (cx, z0 - 0.12), x1 - x0), ((0, -1), (cx, z1 + 0.12), x1 - x0),
             ((1, 0), (x0 - 0.12, cz), z1 - z0), ((-1, 0), (x1 + 0.12, cz), z1 - z0)]
    mejor = None
    largo = max(x1 - x0, z1 - z0)
    for f, q, L in lados:
        d = Point(q).distance(mu) + (0.04 if L < largo - 0.05 else 0.0)
        if mejor is None or d < mejor[1] - 1e-6:
            mejor = (f, d)
    return mejor

def ajustar(nombre, ancho_obj, fondo_obj, alto_obj, libre_alto=True):
    """Escala para que el modelo ocupe ancho x fondo sin deformarse mucho."""
    tg = tam_girado(nombre)
    sw, sd = ancho_obj / tg[0], fondo_obj / tg[2]
    su = math.sqrt(sw * sd)
    su = min(max(su, 0.55), 1.6)
    sw = min(max(sw, su * 0.85), su * 1.18)
    sd = min(max(sd, su * 0.85), su * 1.18)
    sy = su
    if alto_obj and tg[1] * sy > alto_obj * 1.3 and not libre_alto:
        sy = alto_obj * 1.3 / tg[1]
    sy = min(max(sy, 0.75), 1.35)
    if libre_alto and alto_obj:
        # mesas, sillas, camas...: la altura de verdad del mueble (una mesa más ancha no es más alta)
        sy = min(max(alto_obj / tg[1], 0.85), 1.12)
    # (ancho, alto, fondo) del modelo girado -> escala en sus ejes propios
    if abs(math.sin(GIRO.get(nombre, 0.0))) > 0.7:
        return (sd, sy, sw)
    return (sw, sy, sd)

def muebles_del_plano():
    for i, m in enumerate(D["muebles"]):
        lv, y, x0, z0, x1, z1, h, tipo = m
        x0, x1 = sorted([x0, x1]); z0, z1 = sorted([z0, z1])
        sala = sala_de(lv, (x0 + x1) / 2, (z0 + z1) / 2)
        if tipo in NO_TOCAR:
            continue
        t2 = tipo
        if tipo == "armario" and h < 1.6:
            t2 = "armario_bajo"
        if tipo == "mesita" and h < 0.55:
            t2 = "mesa_baja"
        modelos = PLANO_SALA.get((sala, tipo), PLANO_SALA.get((sala, t2), PLANO.get(t2, (None,))[0]))
        if not modelos:
            continue
        modo = PLANO[t2][1] if t2 in PLANO else "pared"
        sx, sz = x1 - x0, z1 - z0
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        # hacia dónde mira
        if modo in CON_ESPALDA:
            f, dpar = pared_mas_cercana(lv, (x0, z0, x1, z1), y)
            if modo == "cama":
                # el cabecero va en un lado corto
                largo_x = sx > sz
                fx, dx_ = pared_mas_cercana(lv, (x0, z0, x1, z1), y)
                if largo_x and f[0] == 0:
                    f = (1, 0) if LineString([(x0, z0), (x0, z1)]).distance(muros_en(lv, y + .3, y + 1.6)) < LineString([(x1, z0), (x1, z1)]).distance(muros_en(lv, y + .3, y + 1.6)) else (-1, 0)
                if (not largo_x) and f[1] == 0:
                    f = (0, 1) if LineString([(x0, z0), (x1, z0)]).distance(muros_en(lv, y + .3, y + 1.6)) < LineString([(x0, z1), (x1, z1)]).distance(muros_en(lv, y + .3, y + 1.6)) else (0, -1)
            if modo == "piano":
                # cola del piano hacia la sala: frente (teclado) hacia el lado largo más libre
                f = (0, 1) if sx >= sz else (1, 0)
        elif modo == "silla":
            # mira a la mesa/escritorio más cercano
            mejor = None
            for o in D["muebles"]:
                if o[0] == lv and o[7] in ("mesa", "escritorio", "mesita", "mesa_redonda", "isla"):
                    ox, oz = (o[2] + o[4]) / 2, (o[3] + o[5]) / 2
                    ob = box(min(o[2], o[4]), min(o[3], o[5]), max(o[2], o[4]), max(o[3], o[5]))
                    d = ob.distance(Point(cx, cz))
                    if mejor is None or d < mejor[0]:
                        mejor = (d, ob)
            if mejor and mejor[0] < 1.2:
                ob = mejor[1]
                # hacia el lado de la mesa que tiene delante
                px, pz = cx, cz
                bx0, bz0, bx1, bz1 = ob.bounds
                if bx0 - 0.05 <= px <= bx1 + 0.05:
                    f = (0, 1 if pz < (bz0 + bz1) / 2 else -1)
                else:
                    f = (1 if px < (bx0 + bx1) / 2 else -1, 0)
            else:
                f = pared_mas_cercana(lv, (x0, z0, x1, z1), y)[0]
        elif modo == "sillon":
            # mira a la chimenea de la sala si hay; si no, al centro de la sala
            dest = None
            for o in D["muebles"]:
                if o[0] == lv and o[7] == "chimenea" and sala_de(lv, (o[2] + o[4]) / 2, (o[3] + o[5]) / 2) == sala:
                    dest = ((o[2] + o[4]) / 2, (o[3] + o[5]) / 2)
            if dest is None:
                c = Polygon(SALAS[(lv, sala)]["p"]).centroid if (lv, sala) in SALAS else Point(cx, cz)
                dest = (c.x, c.y)
            dx, dz = dest[0] - cx, dest[1] - cz
            # el sofá que está contra la pared, de espaldas a ella
            fw, dw = pared_mas_cercana(lv, (x0, z0, x1, z1), y)
            if dw < 0.3:
                f = fw
            else:
                f = (1 if dx > 0 else -1, 0) if abs(dx) > abs(dz) else (0, 1 if dz > 0 else -1)
            if tipo == "maniqui":
                f = (dx, dz)
        else:
            f = (0, 1)
        # ancho a lo largo del frente
        if abs(f[0]) > abs(f[1]):
            ancho, fondo = sz, sx
        else:
            ancho, fondo = sx, sz
        # mesas libres: el modelo a lo largo del eje largo
        if modo == "libre":
            if sx >= sz:
                f, ancho, fondo = (0, 1), sx, sz
            else:
                f, ancho, fondo = (1, 0), sz, sx
        nombre = modelos[i % len(modelos)] if tipo not in ("silla",) else modelos[0]
        tg = tam_girado(nombre)
        # muebles largos (estanterías de 8 m, encimeras): varios en fila
        n = 1
        if ancho > tg[0] * 1.45 and t2 in ("estanteria", "encimera", "armario", "armario_bajo", "cadenas", "caja", "ganchos"):
            n = max(1, round(ancho / tg[0]))
        if tipo == "mesa" and sala == "Comedor":
            n = 2
        cada = ancho / n
        esc = ajustar(nombre, cada * 0.97, fondo * 0.95, h, libre_alto=tipo not in ("armario", "estanteria"))
        if tipo in ("silla", "sillon", "maniqui"):
            esc = (1.0, 1.0, 1.0)   # las sillas, a su tamaño de verdad
        if tipo in ("caldera", "maquina") and nombre == "caldera":
            k = min(sx, sz) / 2.45
            esc = (k, k, k)
        ux, uz = (-f[1], f[0])   # a lo largo del frente
        alto_final = 0
        for k in range(n):
            t = -ancho / 2 + cada * (k + 0.5)
            c = (cx + ux * t, cz + uz * t)
            # lo que tiene espalda, pegado a la pared de su caja
            if modo in CON_ESPALDA:
                tgs = tg[2] * esc[2 if abs(math.sin(GIRO.get(nombre, 0))) < 0.7 else 0]
                atras = fondo / 2 - tgs / 2
                c = (c[0] - f[0] * atras, c[1] - f[1] * atras)
            pz, hu, alto_final = poner(nombre, c, y, f, esc, lv, sala, choca=False, tag="plano")
        CORTE.append([lv, x0 - 0.06, z0 - 0.06, x1 + 0.06, z1 + 0.06, y - 0.05, y + max(h, 2.5) + 0.05])

# ------------------------------------------------------------------------------- 2) lo que se añade en cada sala
# catálogos: pared (contra la pared), colgado (en la pared), encima (sobre mesas y cómodas), suelo (trastos),
# techo (lámpara), telas (telarañas en los rincones), n_* (cuántos)
COLG_CUADROS = ["fancy_picture_frame_01", "fancy_picture_frame_02", "obj_fancy_picture_frame_01_freep", "obj_fancy_picture_frame_02_freep",
                "obj_hanging_picture_frame_freepo", "obj_sir_isaac_newton_portrait_pa"]
LIBROS = ["coti_simple_bookstack", "obj_stack_of_old_books", "obj_old_book", "obj_old_book_3", "obj_old_book_5", "obj_museums_old_book_1767", "vict_old_books___free_download"]
VELAS = ["coti_three_candles_and_a_golden_c", "obj_candlestick", "wooden_candlestick", "obj_old_brass_candle_holder", "obj_old_candelabra"]
CAT = {
    "Vestíbulo y escalera principal": {"pared": ["ClassicConsole_01", "painted_wooden_bench", "obj_coat_rack_bowler_hat", "s_paraguero", "s_secreter", "vict_dusty_antique_mirror__free", "GothicCommode_01"],
        "colgado": COLG_CUADROS + ["obj_deerhead"], "encima": ["obj_flower_vase", "obj_antique_vase", "obj_letter_box", "mantel_clock_01", "obj_old_candelabra", "brass_vase_01"],
        "suelo": ["ropa_old_dirty_boots", "s_paraguero"], "n_pared": 5, "n_colg": 6, "n_suelo": 2},
    "Pasillo trasero": {"pared": ["painted_wooden_bench", "obj_coat_rack", "s_paraguero", "wooden_bucket_01"], "colgado": ["hanging_picture_frame_03", "wall_clock"],
        "suelo": ["ropa_old_dirty_boots", "wooden_broom", "obj_dry_firewood"], "n_pared": 3, "n_colg": 2, "n_suelo": 3},
    "Salón": {"pared": ["vict_antique_wooden_bookcase___ga", "vintage_grandfather_clock_01", "GothicCommode_01", "obj_floor_globe", "obj_harp", "vintage_cabinet_01", "obj_victorian_brass_oil_lamp"],
        "colgado": COLG_CUADROS + ["ornate_mirror_01", "wall_clock"], "encima": ["coci_old_teapot", "vict_cup___saucer", "obj_elegant_victorian_porcelan_t", "mantel_clock_01", "standing_picture_frame_01",
        "standing_picture_frame_02", "obj_floral_vase", "obj_old_candelabra"] + LIBROS[:3], "suelo": LIBROS[:2] + ["throw_pillows_01"],
        "n_pared": 4, "n_colg": 6, "n_suelo": 3, "techo": "Chandelier_01"},
    "Guardarropa": {"pared": ["obj_coat_rack"], "suelo": ["ropa_boots", "ropa_old_shoes", "s_paraguero"], "encima": ["ropa_bowler_hat", "ropa_sunday_hat"], "n_pared": 1, "n_suelo": 2},
    "Aseo": {"colgado": ["ornate_mirror_01", "ropa_towel_rail"], "suelo": ["wooden_bucket_01", "s_orinal"], "n_colg": 2, "n_suelo": 1},
    "Oficina del padre": {"pared": ["obj_floor_globe", "vintage_grandfather_clock_01", "s_secreter"], "colgado": ["obj_sir_isaac_newton_portrait_pa", "fancy_picture_frame_02", "wall_clock", "s_cabeza_ciervo"],
        "encima": ["obj_victorian_typewriter", "obj_inkwell_from_bell_rock_light", "obj_quill", "obj_seal_and_letter", "obj_envelope", "obj_old_map_3d_model",
        "magnifying_glass_01", "round_spectacles", "obj_hourglass"] + LIBROS, "suelo": LIBROS + ["cardboard_box_01"], "n_pared": 3, "n_colg": 4, "n_suelo": 3},
    "Biblioteca": {"pared": ["obj_floor_globe", "obj_telescope", "Rockingchair_01"], "colgado": COLG_CUADROS,
        "encima": LIBROS + ["obj_armillary_sphere", "magnifying_glass_01", "round_spectacles", "obj_globe", "obj_hourglass_2", "obj_scroll", "obj_museums_old_book_1767"],
        "suelo": LIBROS, "n_pared": 3, "n_colg": 3, "n_suelo": 6},
    "Comedor": {"pared": ["vintage_cabinet_01", "vintage_grandfather_clock_01", "pian_candelabra"], "colgado": COLG_CUADROS + ["obj_deerhead", "ornate_mirror_01"],
        "encima": ["obj_tea_set", "brass_goblets", "carved_wooden_plate", "coti_wine_bottle", "obj_antique_silver_goblets_type__2", "brass_vase_02", "obj_old_candelabra", "coci_samovar"],
        "n_pared": 3, "n_colg": 5, "techo": "Chandelier_02"},
    "Antecocina": {"pared": ["painted_wooden_cabinet_02", "vintage_wooden_drawer_01", "Barrel_01"], "encima": ["obj_jar", "coti_glass_bottle", "coci_basic_bowl", "s_olla_vieja", "coti_bread_in_basket", "wicker_basket_01", "obj_ancient_clay_pots"],
        "suelo": ["obj_sack_v1", "obj_sack_v2", "wicker_basket_02", "wooden_bucket_02"], "n_pared": 2, "n_suelo": 4},
    "Cocina": {"pared": ["s_fregadero_piedra", "s_estufa", "painted_wooden_cabinet_02", "Barrel_01"], "colgado": ["coci_old_kitchen_shelf", "wall_clock"],
        "encima": ["s_olla_vieja", "s_cazo_cobre", "coci_vintage_kettle", "coci_old_teapot", "coci_wooden_cutting_board", "obj_meat_cleaver", "coci_sliced_bread", "wooden_bowl_01",
        "metal_jug", "jug_01", "obj_wooden_rolling_pin", "obj_classic_coffee_grinder", "coti_glass_bottle", "food_apple_01", "yellow_onion", "obj_garlic"],
        "suelo": ["wooden_bucket_01", "obj_dry_firewood", "wooden_broom", "obj_sack_v1"], "n_pared": 3, "n_colg": 2, "n_suelo": 4, "techo": "luz_colgante_esmalte"},
    "Despensa": {"encima": ["obj_jar", "coti_glass_bottle", "coti_small_bottle", "coti_wine_bottle", "coci_basic_bowl", "obj_ancient_clay_pots", "obj_thai_jar_c_1000_bce"],
        "suelo": ["obj_sack_v1", "obj_sack_v2", "wooden_crate_02", "wicker_basket_02"], "n_suelo": 3},
    "Acceso al sótano": {"colgado": ["wooden_lantern_01"], "suelo": ["wooden_crate_01"], "n_colg": 1, "n_suelo": 1},
    "Lavadero": {"pared": ["painted_wooden_shelves", "ropa_hanger", "s_cesto_ropa"], "colgado": ["ropa_wooden_tool_hanger"],
        "encima": ["ropa_frosted_sheets", "ropa_towel", "obj_jar", "s_trapo"], "suelo": ["wooden_bucket_01", "wooden_bucket_02", "wicker_basket_02", "s_cesto_ropa"], "n_pared": 3, "n_colg": 1, "n_suelo": 4},
    "Porche": {"pared": ["Rockingchair_01", "painted_wooden_bench", "Barrel_01", "wooden_bucket_02"], "suelo": ["dry_branches_medium_01", "watering_can_metal_01", "t_macetas"], "n_pared": 4, "n_suelo": 3},
    "Porche trasero": {"pared": ["painted_wooden_bench", "obj_firewood"], "suelo": ["wooden_crate_01", "obj_dry_firewood"], "n_pared": 2, "n_suelo": 2},
    "Pasillo de la segunda planta": {"pared": ["ClassicConsole_01", "painted_wooden_bench", "pian_grandfather_clock", "t_angel_reza", "marble_bust_01", "terr_creepy_lady_bust_statue_scan", "vict_victorian_two_seat_sofa"],
        "colgado": COLG_CUADROS + ["hanging_picture_frame_03", "obj_deerhead"], "encima": ["obj_flower_vase", "obj_antique_vase", "obj_old_candelabra", "brass_vase_03"], "n_pared": 6, "n_colg": 9},
    "Habitación de los padres": {"pared": ["s_comoda", "s_biombo", "t_cuna_madera", "vict_dusty_antique_mirror__free"], "colgado": COLG_CUADROS + ["obj_withered_wooden_crucifix"],
        "encima": ["obj_jewelry_box_2", "obj_perfume_bottle", "obj_oriental_perfume_bottle", "obj_old_bible", "standing_picture_frame_01", "obj_old_jewelry_box", "coti_pocket_watch", "obj_porcelain_perfume_bottle"],
        "suelo": ["ropa_old_shoes", "ropa_photoscanned_female_ankle_bo", "s_orinal"], "n_pared": 4, "n_colg": 4, "n_suelo": 2, "techo": "Chandelier_02"},
    "Vestidor": {"pared": ["obj_coat_rack", "s_baul_viaje", "ropa_dress_plain2", "ropa_black_dress"], "suelo": ["ropa_old_shoes", "ropa_kirza_boots", "s_maleta_vieja", "ropa_hanger_pile"],
        "encima": ["ropa_sunday_hat", "ropa_bowler_hat"], "n_pared": 2, "n_suelo": 3},
    "Baño de los padres": {"colgado": ["ornate_mirror_01", "ropa_towel_rail"], "pared": ["s_cesto_ropa"], "suelo": ["s_toallas", "wooden_bucket_01"], "n_colg": 2, "n_pared": 1, "n_suelo": 1},
    "Antigua habitación de Damian": {"pared": ["jugu_rocking_horse", "obj_birdcage_3", "painted_wooden_chair_02", "wooden_crate_02"], "colgado": ["s_craneo_ciervo", "obj_empty_cross"],
        "encima": ["x_huesos_human_skull", "obj_jar", "obj_old_book", "t_jug_caja_payaso", "t_jug_soldado", "obj_wooden_toy_train", "obj_candlestick", "x_restos_formaldehyde_jar_asset_p"],
        "suelo": ["obj_wooden_toy_train", "t_mu_polly", "coti_simple_bookstack", "x_huesos_free_human_skull", "s_pajaro_muerto"], "n_pared": 3, "n_colg": 2, "n_suelo": 5},
    "Baño": {"colgado": ["ornate_mirror_01"], "suelo": ["wooden_bucket_01"], "n_colg": 1, "n_suelo": 1},
    "Pasillo este": {"pared": ["t_silla_ruedas_antigua", "painted_wooden_bench"], "colgado": COLG_CUADROS, "n_pared": 2, "n_colg": 3},
    "Dormitorio de invitados": {"pared": ["s_comoda2", "ropa_1900_dress_form", "s_baul_viaje", "painted_wooden_chair_02"], "colgado": ["fancy_picture_frame_01", "ornate_mirror_01"],
        "encima": ["obj_cup_and_plate", "jugu_music_box_prop", "obj_old_book", "ropa_leather_bag"], "suelo": ["wooden_bucket_01", "ropa_shoes", "x_tortura_rusted_chain_shackles"], "n_pared": 4, "n_colg": 2, "n_suelo": 3},
    "Dormitorio": {"pared": ["s_comoda2", "Rockingchair_01", "s_baul_viaje"], "colgado": COLG_CUADROS + ["ornate_mirror_01"], "encima": ["obj_candlestick", "obj_old_book_3", "obj_floral_vase", "standing_picture_frame_02"],
        "suelo": ["s_maleta_vieja", "ropa_old_shoes"], "n_pared": 4, "n_colg": 3, "n_suelo": 2},
    "Baño principal": {"colgado": ["ornate_mirror_01", "ropa_towel_rail"], "pared": ["s_cesto_ropa"], "suelo": ["s_toallas"], "n_colg": 2, "n_pared": 1, "n_suelo": 1},
    "Ropero": {"encima": ["ropa_frosted_sheets", "ropa_towel", "s_toallas"], "suelo": ["s_cesto_ropa", "wicker_basket_02"], "n_suelo": 2},
    "Balcón delantero": {"pared": ["painted_wooden_chair_01"], "suelo": ["t_macetas"], "n_pared": 1, "n_suelo": 1},
    "Balcón trasero": {"suelo": ["t_macetas", "dry_branches_medium_01"], "n_suelo": 2},
    "Pasillo de la tercera planta": {"pared": ["terr_old_and_dusty_multi_crate_st", "wooden_crate_02", "painted_wooden_chair_02", "s_baul_viaje"], "colgado": ["hanging_picture_frame_03"],
        "suelo": ["cardboard_box_01", "coti_simple_bookstack"], "n_pared": 4, "n_colg": 1, "n_suelo": 2},
    "Buhardilla": {"pared": ["jugu_dollhouse", "jugu_rocking_horse", "s_baul_viaje", "s_biombo", "ropa_wedding_dress", "wooden_ladder", "painted_wooden_chair_02", "obj_birdcage_3", "terr_old_and_dusty_multi_crate_st", "pian_old_piano"],
        "encima": ["t_mu_polly", "obj_craft_teddy_bear_photogramme", "jugu_music_box_prop", "obj_old_lantern", "obj_old_book"], "suelo": ["s_maleta_vieja", "cardboard_box_01", "coti_simple_bookstack", "t_mu_polly", "obj_loshadka_rocking_horse_woode"],
        "n_pared": 8, "n_suelo": 6},
    "Habitación cerrada de la torre": {"pared": ["t_altar_triptico", "terr_creepy_lady_bust_statue_scan", "s_biombo"], "colgado": ["obj_unending_torment", "obj_withered_wooden_crucifix"],
        "encima": ["d_fotos_familia", "obj_old_bible", "x_huesos_human_skull", "obj_scroll_2"], "suelo": ["coti_simple_bookstack"], "n_pared": 2, "n_colg": 2, "n_suelo": 1},
    "Archivo": {"pared": ["cardboard_box_01", "wooden_crate_02"], "colgado": ["wall_clock"], "encima": ["obj_victorian_typewriter", "obj_scroll", "obj_envelope", "obj_seal_and_letter", "cardboard_box_01"] + LIBROS,
        "suelo": ["cardboard_box_01", "coti_simple_bookstack", "obj_stack_of_old_books"], "n_pared": 3, "n_colg": 1, "n_suelo": 5},
    "Zona de mantenimiento": {"pared": ["wooden_ladder", "wooden_crate_02", "Barrel_01"], "suelo": ["obj_old_pickaxe", "wooden_bucket_02", "obj_round_nosed_shovel"], "n_pared": 3, "n_suelo": 2},
    "Almacenes": {"pared": ["terr_old_and_dusty_multi_crate_st", "s_baul_viaje", "painted_wooden_chair_01", "s_baul_viaje", "Barrel_01", "wooden_crate_02"], "suelo": ["cardboard_box_01", "wooden_crate_01"],
        "encima": ["cardboard_box_01", "obj_old_lantern", "obj_old_book"], "n_pared": 5, "n_suelo": 4},
    "Habitación cerrada": {"pared": ["wooden_bucket_01", "x_tortura_hanging_wall_chains"], "suelo": ["x_tortura_rusted_chain_shackles", "obj_cup_and_plate"], "n_pared": 2, "n_suelo": 2},
    "Pasillo del sótano": {"pared": ["terr_old_and_dusty_multi_crate_st", "Barrel_01", "wooden_crate_02", "wine_barrel_01"], "suelo": ["obj_sack_v1", "wooden_bucket_02", "cardboard_box_01"],
        "n_pared": 5, "n_suelo": 4},
    "Taller de Damian": {"pared": ["obj_asset02_medieval_anvil", "Barrel_01", "wooden_crate_02", "s_deposito"], "colgado": ["ropa_wooden_tool_hanger"],
        "encima": ["s_martillo_clavos", "hatchet", "x_carnicero_cleaver___butcher_s_best", "obj_jar", "x_restos_formaldehyde_jar_asset_p", "obj_old_lantern", "x_carnicero_knife_collection", "s_cuerda"],
        "suelo": ["obj_sack_v1", "wooden_bucket_01", "obj_old_shovel", "x_restos_severed_hand", "obj_dirty_shovel"], "n_pared": 3, "n_colg": 1, "n_suelo": 4},
    "Zona de contención": {"pared": ["x_tortura_witch_s_chair", "wooden_bucket_01"], "suelo": ["x_tortura_rusted_chain_shackles", "obj_cup_and_plate", "x_huesos_free_human_skull"], "n_pared": 2, "n_suelo": 3},
    "Almacén": {"pared": ["Barrel_01", "wine_barrel_01", "terr_old_and_dusty_multi_crate_st"], "encima": ["obj_jar", "coti_wine_bottle", "coti_glass_bottle", "cardboard_box_01", "obj_old_lantern"],
        "suelo": ["obj_sack_v2", "wooden_crate_01", "cardboard_box_01"], "n_pared": 4, "n_suelo": 4},
    "Instalaciones": {"pared": ["wooden_crate_02", "Barrel_01"], "suelo": ["obj_dirty_shovel", "obj_firewood", "wooden_bucket_02"], "n_pared": 2, "n_suelo": 3},
}
ALTURA_COLG = {"obj_deerhead": 2.1, "s_cabeza_ciervo": 2.1, "s_craneo_ciervo": 2.1, "wall_clock": 2.0, "ornate_mirror_01": 1.55, "ropa_towel_rail": 1.1,
               "coci_old_kitchen_shelf": 1.75, "ropa_wooden_tool_hanger": 1.6, "wooden_lantern_01": 1.9, "obj_withered_wooden_crucifix": 1.8, "obj_empty_cross": 1.8,
               "hanging_picture_frame_03": 1.6, "obj_sir_isaac_newton_portrait_pa": 1.75}

def esquinas_y_paredes(lv, sala):
    """Tramos de pared de la sala (línea, hacia dentro) y la superficie libre (suelo menos muros)."""
    s = SALAS[(lv, sala)]
    P = Polygon(s["p"]).buffer(0)
    pts = list(P.exterior.coords)
    if not P.exterior.is_ccw:
        pts = pts[::-1]
    tramos = []
    for a, b in zip(pts[:-1], pts[1:]):
        L = math.dist(a, b)
        if L < 0.6:
            continue
        ux, uz = (b[0] - a[0]) / L, (b[1] - a[1]) / L
        nx, nz = -uz, ux      # en un polígono antihorario, hacia dentro queda a la izquierda
        tramos.append((np.array(a), np.array([ux, uz]), np.array([nx, nz]), L))
    return P, tramos

def libre_para(lv, sala, hu, alto, reservas, ventanas_lv, dejar_ventanas=True):
    suelo = suelo_de(lv, sala)
    if suelo is None or not suelo.buffer(0.01).contains(hu):
        return False
    if hu.intersects(obst(lv)):
        return False
    for r in reservas:
        if hu.intersects(r):
            return False
    if dejar_ventanas:
        for v in ventanas_lv:
            if alto > v["alfeizar"] - 0.05 and hu.intersects(v["poly"]):
                return False
    if ocupado(lv, hu):
        return False
    return True

def contra_pared(nombre, lv, sala, tramos, reservas, ventanas_lv, escala=1.0):
    tg = tam_girado(nombre) * escala
    ancho, alto, fondo = tg
    opciones = []
    for a, u, n, L in tramos:
        if L < ancho + 0.2:
            continue
        for t in np.arange(ancho / 2 + 0.1, L - ancho / 2 - 0.1 + 1e-6, 0.3):
            opciones.append((a, u, n, t))
    rng.shuffle(opciones)
    for a, u, n, t in opciones[:220]:
        base = a + u * t
        for d in np.arange(0.05, 0.42, 0.03):
            c = base + n * (d + fondo / 2)
            hu = huella(c[0], c[1], ancho, fondo, math.atan2(n[0], n[1]))
            if hu.intersects(obst(lv)):
                continue
            if d > 0.35:
                break
            if libre_para(lv, sala, hu, alto, reservas, ventanas_lv):
                return (float(c[0]), float(c[1])), (float(n[0]), float(n[1]))
            break
    return None

def colgar(nombre, lv, sala, tramos, ventanas_lv, puertas, y_cent, escala=1.0):
    tg = tam_girado(nombre) * escala
    ancho, alto, fondo = tg
    ly = lv_y(lv)
    mu = muros_en(lv, ly + y_cent - 0.05, ly + y_cent + 0.05)
    opciones = []
    for a, u, n, L in tramos:
        if L < ancho + 0.4:
            continue
        for t in np.arange(ancho / 2 + 0.2, L - ancho / 2 - 0.2 + 1e-6, 0.25):
            opciones.append((a, u, n, t))
    rng.shuffle(opciones)
    for a, u, n, t in opciones[:260]:
        base = a + u * t
        # la cara de la pared
        d0 = None
        for d in np.arange(0.0, 0.45, 0.01):
            if not Point(base + n * d).buffer(0.02).intersects(mu):
                d0 = d
                break
        if d0 is None or d0 < 0.03:
            continue
        # tiene que haber pared detrás en todo el ancho
        tras = [base + u * k * ancho / 2 + n * (d0 - 0.04) for k in (-1, 0, 1)]
        if not all(mu.contains(Point(p)) for p in tras):
            continue
        c = base + n * (d0 + fondo / 2 + 0.005)
        franja = huella(c[0], c[1], ancho + 0.3, 0.8, math.atan2(n[0], n[1]))
        franja = affinity.translate(franja, n[0] * 0.3, n[1] * 0.3)
        if any(franja.intersects(p) for p in puertas):
            continue
        if any(franja.intersects(z) for z in escaleras_en(lv)):
            continue
        if any(huella(c[0], c[1], ancho + 0.2, 0.3, math.atan2(n[0], n[1])).intersects(v["linea"].buffer(0.15)) for v in ventanas_lv):
            continue
        # nada alto delante
        bajo = y_cent - alto / 2
        if any(g.intersects(franja) and top > ly + bajo - 0.05 for g, top in OCUP.get(lv, [])):
            continue
        # ni otro cuadro al lado
        if any(Point(c).distance(Point(q)) < ancho / 2 + 0.55 for q in COLGADOS.get(lv, [])):
            continue
        COLGADOS.setdefault(lv, []).append((float(c[0]), float(c[1])))
        return (float(c[0]), float(c[1])), (float(n[0]), float(n[1]))
    return None
COLGADOS = {}

def encima(nombre, tapa):
    tg = tam_girado(nombre)
    if tg[0] > tapa["ancho"] or tg[2] > tapa["fondo"] * 1.2 or tg[1] > 0.7:
        return None
    for _ in range(18):
        lx = rng.uniform(-tapa["ancho"] / 2 + tg[0] / 2, tapa["ancho"] / 2 - tg[0] / 2)
        lz = rng.uniform(-tapa["fondo"] / 2 + tg[2] / 2, tapa["fondo"] / 2 - tg[2] / 2)
        wx, wz = rot(tapa["th"], lx, lz)
        c = (tapa["c"][0] + wx, tapa["c"][1] + wz)
        hu = huella(c[0], c[1], tg[0] + 0.04, tg[2] + 0.04, tapa["th"])
        if any(hu.intersects(o) for o in tapa["ocup"]):
            continue
        tapa["ocup"].append(hu)
        return c
    return None

def reservas_de(lv):
    return puertas_en(lv) + patrullas_en(lv) + RESERVAS_ELEC.get(lv, [])
RESERVAS_ELEC = {}   # lv -> zonas delante de los interruptores (nada alto delante)

def vestir(lv, sala):
    cat = CAT.get(sala)
    if not cat or (lv, sala) not in SALAS:
        return
    P, tramos = esquinas_y_paredes(lv, sala)
    res = reservas_de(lv)
    vent = ventanas_en(lv)
    puertas = puertas_en(lv, 0.4)
    ly = lv_y(lv)
    antes = len(PIEZAS)
    # contra la pared
    lista = list(cat.get("pared", []))
    for k in range(cat.get("n_pared", 0)):
        if not lista:
            break
        nombre = lista[k % len(lista)]
        sitio = contra_pared(nombre, lv, sala, tramos, res, vent)
        if sitio:
            poner(nombre, sitio[0], ly, sitio[1], lv=lv, sala=sala)
    # colgado
    lista = list(cat.get("colgado", []))
    rng.shuffle(lista)
    for k in range(cat.get("n_colg", 0)):
        if not lista:
            break
        nombre = lista[k % len(lista)]
        yc = ALTURA_COLG.get(nombre, 1.65)
        sitio = colgar(nombre, lv, sala, tramos, vent, puertas, yc)
        if sitio:
            poner(nombre, sitio[0], ly + yc, sitio[1], lv=lv, sala=sala, colgado=True, choca=False)
    # trastos por el suelo, cerca de las paredes
    lista = list(cat.get("suelo", []))
    for k in range(cat.get("n_suelo", 0)):
        if not lista:
            break
        nombre = lista[rng.randrange(len(lista))]
        sitio = contra_pared(nombre, lv, sala, tramos, res, vent)
        if sitio:
            giro = rng.uniform(-0.6, 0.6)
            f = (math.sin(math.atan2(*sitio[1]) + giro), math.cos(math.atan2(*sitio[1]) + giro))
            poner(nombre, sitio[0], ly, f, lv=lv, sala=sala, choca=None)
    pedidas = cat.get("n_pared", 0) + cat.get("n_colg", 0) + cat.get("n_suelo", 0)
    if "--ver" in OPC:
        print("  %-34s %2d de %2d" % (sala, len(PIEZAS) - antes, pedidas))
    # techo
    # (la lámpara del techo la pone la instalación eléctrica: instalacion_luces)
    # telarañas en los rincones del techo
    telaranas(lv, sala, P)

def lampara_techo(lv, sala, nombre, encendida=None):
    s = SALAS[(lv, sala)]
    P = Polygon(s["p"]).buffer(0)
    c = P.centroid
    # que no caiga sobre la mesa: en salas con mesa, sobre su centro (como debe ser)
    for m in D["muebles"]:
        if m[0] == lv and m[7] in ("mesa", "isla", "mesa_redonda") and sala_de(lv, (m[2] + m[4]) / 2, (m[3] + m[5]) / 2) == sala:
            c = Point((m[2] + m[4]) / 2, (m[3] + m[5]) / 2)
            break
    y_t = techo_en(c.x, c.y, lv_y(lv))
    poner(nombre, (c.x, c.y), y_t, 0.0, lv=lv, sala=sala, choca=False, ocupa=False, tag="techo", ancla="techo", tapa=False)
    inf = info(nombre)
    return (c.x, y_t - inf["tam"][1] * 0.55, c.y)

def telaranas(lv, sala, P):
    pts = list(P.exterior.coords)[:-1]
    n = len(pts)
    puertas = puertas_en(lv, 0.3)
    for i in range(n):
        a, b, c = np.array(pts[i - 1]), np.array(pts[i]), np.array(pts[(i + 1) % n])
        v1, v2 = a - b, c - b
        l1, l2 = np.linalg.norm(v1), np.linalg.norm(v2)
        if l1 < 0.8 or l2 < 0.8:
            continue
        cosang = float(v1 @ v2 / (l1 * l2))
        if cosang < -0.3 or cosang > 0.5:     # solo rincones de verdad (~90°)
            continue
        bis = v1 / l1 + v2 / l2
        bis /= np.linalg.norm(bis)
        if not P.contains(Point(b + bis * 0.5)):
            continue
        if any(p.contains(Point(b)) for p in puertas):
            continue
        if rng.random() > 0.45:
            continue
        pos = b + bis * 0.45
        yt = min(techo_en(pos[0], pos[1], lv_y(lv)), lv_y(lv) + float(NIV[lv]["h"]))
        nombre = "terr_cobwebs"
        inf = info(nombre)
        poner(nombre, (float(pos[0]), float(pos[1])), yt - 0.22, (float(bis[0]), float(bis[1])), lv=lv, sala=sala, choca=False, ocupa=False, tag="tela", tapa=False)

def cosas_encima():
    for tapa in TAPAS:
        cat = CAT.get(tapa["sala"], {})
        lista = cat.get("encima", [])
        if not lista:
            continue
        area = tapa["ancho"] * tapa["fondo"]
        n = 1 if area < 0.3 else (2 if area < 0.9 else 3)
        n = rng.randint(max(0, n - 1), n)
        for _ in range(n):
            nombre = lista[rng.randrange(len(lista))]
            c = encima(nombre, tapa)
            if c:
                poner(nombre, c, tapa["y"] + 0.002, tapa["th"] + rng.uniform(-0.5, 0.5), lv=tapa["lv"], sala=tapa["sala"], choca=False, ocupa=False, tapa=False, tag="encima")

# ---------------------------------------------------------------------------------- 3) montajes a mano y luces
def luz(p, color, energia, alcance, lv, sala, tipo, halo=0.0, sombra=0):
    LUCES.append({"p": [round(v, 3) for v in p], "c": [round(v, 3) for v in color], "e": energia, "r": alcance, "lv": lv, "sala": sala,
                  "tipo": tipo, "halo": halo, "sombra": sombra})

def sonido(nombre, p, db, dist, lv):
    SONIDOS.append({"s": nombre, "p": [round(v, 3) for v in p], "db": db, "d": dist, "lv": lv})

def vela(p, lv, sala, n=1, encendida=True, sobre=None):
    """Velas de verdad (cirio del kit) con su llama; si n > 1 en grupo sobre una bandeja."""
    x, y, z = p
    if n > 1 and sobre:
        poner("bandeja", (x, z), y, 0.0, lv=lv, sala=sala, choca=False, ocupa=False, tapa=False)
        y += 0.02
    for k in range(n):
        a = k / max(1, n) * 2 * PI + 0.4
        dx, dz = (math.cos(a) * 0.07, math.sin(a) * 0.07) if n > 1 else (0, 0)
        alto = 1.0 - 0.18 * (k % 3) if n > 1 else 1.0
        poner("cirio", (x + dx, z + dz), y, 0.0, (1, alto, 1), lv=lv, sala=sala, choca=False, ocupa=False, tapa=False, tag="cirio")
        if encendida:
            poner("llama", (x + dx, z + dz), y + 0.226 * alto, 0.0, lv=lv, sala=sala, choca=False, ocupa=False, tapa=False, tag="llama")

def montajes():
    # salón: la chimenea encendida (alguien la mantiene viva) y su resplandor
    for m in D["muebles"]:
        lv, y, x0, z0, x1, z1, h, tipo = m
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        sala = sala_de(lv, cx, cz)
        if tipo == "chimenea":
            f, _ = pared_mas_cercana(lv, (min(x0, x1), min(z0, z1), max(x0, x1), max(z0, z1)), y)
            # la chimenea se ha puesto arrimada: el fuego en su hueco
            fondo = abs(x1 - x0) if f[0] else abs(z1 - z0)
            pc = (cx - f[0] * fondo / 2 + f[0] * 0.38, cz - f[1] * fondo / 2 + f[1] * 0.38)
            poner("fuego_hogar", pc, y + 0.04, f, (0.75, 0.75, 0.75), lv=lv, sala=sala, choca=False, ocupa=False, tapa=False, tag="fuego")
            luz((pc[0] + f[0] * 0.6, y + 0.6, pc[1] + f[1] * 0.6), (1.0, 0.45, 0.16), 4.5, 9.5, lv, sala, "fuego", halo=0.0, sombra=3)
        if tipo == "caldera":
            f, _ = pared_mas_cercana(lv, (min(x0, x1), min(z0, z1), max(x0, x1), max(z0, z1)), y)
            luz((cx + f[0] * 1.2, y + 0.6, cz + f[1] * 1.2), (1.0, 0.38, 0.12), 1.6, 5.0, lv, sala, "brasas", sombra=1)
            poner("monton_carbon", (cx + f[0] * 1.25 - f[1] * 1.2, cz + f[1] * 1.25 + f[0] * 1.2), y, f, lv=lv, sala=sala, choca=False)
            sonido("zumbido", (cx, y + 1.0, cz), -20, 9, lv)
    # salón: tres velas sobre la mesa baja, junto al sofá (alguien estuvo aquí sentado)
    for m in D["muebles"]:
        lv, y, x0, z0, x1, z1, h, tipo = m
        if tipo == "mesita" and h < 0.55 and sala_de(lv, (x0 + x1) / 2, (z0 + z1) / 2) == "Salón":
            cx, cz = (x0 + x1) / 2 + 0.25, (z0 + z1) / 2
            tp = tapa_en(lv, cx, cz)
            top = tp["y"] if tp else y + h
            if tp:
                tp["ocup"].append(Point(cx, cz).buffer(0.25))
            vela((cx, top, cz), lv, "Salón", n=3, sobre=True)
            luz((cx, top + 0.45, cz), (1.0, 0.58, 0.28), 1.3, 6.0, lv, "Salón", "vela", halo=0.3, sombra=2)
            break
    # comedor: la mesa puesta para una cena que no llegó; velas en el centro
    for m in D["muebles"]:
        lv, y, x0, z0, x1, z1, h, tipo = m
        if tipo == "mesa" and sala_de(lv, (x0 + x1) / 2, (z0 + z1) / 2) == "Comedor":
            cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
            largo, ancho = abs(x1 - x0), abs(z1 - z0)
            tp = tapa_en(lv, cx - largo / 4, cz)
            top = (tp["y"] if tp else y + 0.8) + 0.003
            for t in TAPAS:
                if t["lv"] == lv and abs(t["c"][1] - cz) < 0.3 and abs(t["c"][0] - cx) < largo / 2:
                    t["ocup"].append(box(t["c"][0] - 9, t["c"][1] - 9, t["c"][0] + 9, t["c"][1] + 9))   # nada más encima
            poner("mantel", (cx, cz), top, 0.0, (largo / 2.375 * 1.02, 1, ancho / 1.51 * 1.04), lv=lv, sala="Comedor", choca=False, ocupa=False, tapa=False, tag="mantel", ancla="origen")
            for o in D["muebles"]:
                if o[0] == lv and o[7] == "silla" and sala_de(lv, (o[2] + o[4]) / 2, (o[3] + o[5]) / 2) == "Comedor":
                    sx, sz = (o[2] + o[4]) / 2, (o[3] + o[5]) / 2
                    if x0 - 0.1 <= sx <= x1 + 0.1:
                        f = (0, -1 if sz > cz else 1)
                        p = (sx, cz + (ancho / 2 - 0.3) * (1 if sz > cz else -1))
                    else:
                        f = (-1 if sx > cx else 1, 0)
                        p = (cx + (largo / 2 - 0.3) * (1 if sx > cx else -1), sz)
                    # mirando hacia la silla
                    poner("cubierto", p, top + 0.01, (-f[0], -f[1]), lv=lv, sala="Comedor", choca=False, ocupa=False, tapa=False, tag="mesa_puesta")
                    poner("copa_vino", (p[0] - f[1] * 0.22 + f[0] * 0.12, p[1] + f[0] * 0.22 + f[1] * 0.12), top + 0.01, 0.0, lv=lv, sala="Comedor", choca=False, ocupa=False, tapa=False, tag="mesa_puesta")
            vela((cx, top + 0.01, cz), lv, "Comedor", n=3, sobre=True)
            luz((cx, top + 0.45, cz), (1.0, 0.6, 0.3), 1.6, 5.5, lv, "Comedor", "vela", halo=0.35, sombra=2)
            poner("obj_old_candelabra", (cx - largo * 0.28, cz), top + 0.01, 0.0, lv=lv, sala="Comedor", choca=False, ocupa=False, tapa=False)
            poner("obj_old_candelabra", (cx + largo * 0.28, cz), top + 0.01, 0.0, lv=lv, sala="Comedor", choca=False, ocupa=False, tapa=False)
            break
    # biblioteca: una lámpara de aceite encendida sobre la mesa de lectura
    for m in D["muebles"]:
        lv, y, x0, z0, x1, z1, h, tipo = m
        sala = sala_de(lv, (x0 + x1) / 2, (z0 + z1) / 2)
        if tipo == "mesa" and sala == "Biblioteca":
            cx, cz = (x0 + x1) / 2 + 0.55, (z0 + z1) / 2 + 0.2
            tp = tapa_en(lv, cx, cz)
            top = tp["y"] if tp else y + 0.8
            if tp:
                tp["ocup"].append(Point(cx, cz).buffer(0.2))
            poner("vintage_oil_lamp", (cx, cz), top, 0.0, lv=lv, sala=sala, choca=False, ocupa=False, tapa=False, tag="lampara")
            luz((cx, top + 0.42, cz), (1.0, 0.66, 0.36), 1.8, 6.0, lv, sala, "lampara", halo=0.25, sombra=2)
        if tipo == "escritorio" and sala == "Oficina del padre":
            cx, cz = (x0 + x1) / 2 + 0.6, (z0 + z1) / 2
            tp = tapa_en(lv, cx, cz)
            if tp:
                tp["ocup"].append(Point(cx, cz).buffer(0.18))
            poner("vintage_oil_lamp", (cx, cz), tp["y"] if tp else y + 0.8, 0.0, lv=lv, sala=sala, choca=False, ocupa=False, tapa=False)
        if tipo in ("mesita",) and sala == "Habitación de los padres" and not any(l["sala"] == sala for l in LUCES):
            cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
            tp = tapa_en(lv, cx, cz)
            top = tp["y"] if tp else y + 0.7
            if tp:
                tp["ocup"].append(Point(cx, cz).buffer(0.12))
            vela((cx, top, cz), lv, sala, n=1)
            luz((cx, top + 0.35, cz), (1.0, 0.55, 0.25), 1.2, 4.5, lv, sala, "vela", halo=0.25, sombra=2)
            sonido("caja_musica", (cx, top + 0.2, cz), -26, 6, lv)
    # cocina: la bombilla esmaltada sobre la isla, que falla
    # vestíbulo: la araña de cristal de la escalera, con una luz que va y viene
    lamparas_fijas()
    # dormitorio de invitados (Maya): una vela junto a la ventana (es la luz que se ve desde el camino)
    poner("small_wooden_table_01", (6.9, 9.75), 4.4, (0, -1), (0.8, 1.5, 0.9), lv="1", sala="Dormitorio de invitados", tapa=False)
    vela((6.9, 4.4 + 0.75, 9.75), "1", "Dormitorio de invitados", n=1)
    # pasillo del sótano: dos lámparas de jaula, una muerta y otra que falla
    for (x, z, tipo) in [(1.0, -2.0, "fallo"), (6.0, -7.4, "muerta")]:
        yt = techo_en(x, z, -2.6)
        pz, _, _ = poner("luz_colgante_jaula", (x, z), yt, 0.0, (1.3, 1.3, 1.3), ancla="techo", lv="-1", sala="Pasillo del sótano", choca=False, ocupa=False, tapa=False, tag="lampara_fallo" if tipo == "fallo" else "")
        luz((x, yt - 0.42, z), (1.0, 0.72, 0.42), 1.5, 6.0, "-1", "Pasillo del sótano", "fallo" if tipo == "fallo" else "electrica", halo=0.18, sombra=1)
        electrica("-1", "Pasillo del sótano", pz, fundida=tipo != "fallo")
        if tipo == "fallo":
            sonido("zumbido", (x, yt - 0.4, z), -22, 6, "-1")
            SONIDOS[-1]["circ"] = circuito("-1", "Pasillo del sótano")
    # taller de Damian: una bombilla desnuda sobre el banco
    for m in D["muebles"]:
        lv, y, x0, z0, x1, z1, h, tipo = m
        sala = sala_de(lv, (x0 + x1) / 2, (z0 + z1) / 2)
        if tipo == "banco" and sala == "Taller de Damian":
            cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
            bombilla(cx, cz, lv, sala, largo=1.0, tipo="bombilla", e=1.9)
        if tipo == "cama" and sala == "Buhardilla":
            pass
    # buhardilla: una bombilla colgada de un cable largo que se balancea
    b = SALAS[("2", "Buhardilla")]
    c = Polygon(b["p"]).centroid
    largo = min(7.0, max(0.8, techo_en(c.x, c.y, 7.9) - 7.9 - 2.3))
    bombilla(c.x, c.y, "2", "Buhardilla", largo=largo, tipo="pendulo", e=1.8)
    # torre cerrada: un círculo de velas en el suelo alrededor de algo
    t = D["torre"]
    for k in range(7):
        a = k / 7 * 2 * PI
        vela((t["cx"] + math.cos(a) * 1.1, 7.9, t["cz"] + math.sin(a) * 1.1), "2", "Habitación cerrada de la torre", n=1, encendida=k % 3 != 2)
    luz((t["cx"], 7.9 + 0.5, t["cz"]), (1.0, 0.52, 0.22), 1.3, 5.0, "2", "Habitación cerrada de la torre", "vela", halo=0.0, sombra=1)
    # cámaras: velas en el altar de las ofrendas y alrededor del sello
    for m in D["muebles"]:
        lv, y, x0, z0, x1, z1, h, tipo = m
        if tipo == "altar":
            cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
            for k, dz in enumerate([-0.7, -0.35, 0.4, 0.75]):
                vela((cx + 0.3 * (1 if k % 2 else -1), y + h + 0.01, cz + dz), lv, sala_de(lv, cx, cz), n=1, encendida=k != 2)
            luz((cx + 1.0, y + h + 0.5, cz), (1.0, 0.5, 0.2), 1.4, 5.0, lv, sala_de(lv, cx, cz), "vela", sombra=1)
    cx, cz = -0.5, -36.6
    for k in range(10):
        a = k / 10 * 2 * PI + 0.2
        vela((cx + math.cos(a) * 2.3, -8.0 + 0.0, cz + math.sin(a) * 2.3), "-2", "Cámara central del sello", n=1, encendida=k not in (3, 7))
    luz((cx, -8 + 0.6, cz + 1.3), (1.0, 0.5, 0.22), 1.6, 6.5, "-2", "Cámara central del sello", "vela", sombra=1)
    luz((cx, -8 + 0.6, cz - 1.3), (1.0, 0.5, 0.22), 1.3, 6.0, "-2", "Cámara central del sello", "vela", sombra=0)
    # sonidos de las salas
    for (lv, sala) in SALAS:
        s = SALAS[(lv, sala)]
        c = Polygon(s["p"]).centroid
        y = lv_y(lv) + 1.2
        if s["t"] == "bano":
            sonido("goteo_loop", (c.x, y - 0.6, c.y), -18, 7, lv)
    for p in PIEZAS:
        if "grandfather_clock" in p["m"]:
            sonido("tictac", (p["p"][0], p["p"][1] + 1.6, p["p"][2]), -16, 9, p["lv"])

def bombilla(x, z, lv, sala, largo=0.8, tipo="bombilla", e=1.6, alcance=7.0, fundida=False):
    yt = techo_en(x, z, lv_y(lv))
    poner("floron", (x, z), yt, 0.0, lv=lv, sala=sala, choca=False, ocupa=False, tapa=False, ancla="origen")
    poner("cable", (x, z), yt - 0.05, 0.0, (1, largo, 1), lv=lv, sala=sala, choca=False, ocupa=False, tapa=False, tag="cable" if tipo == "pendulo" else "", ancla="origen")
    pz, _, _ = poner("luz_bombilla_edison", (x, z), yt - 0.05 - largo - 0.12, 0.0, lv=lv, sala=sala, choca=False, ocupa=False, tapa=False, tag="bombilla" + ("_pendulo" if tipo == "pendulo" else ""))
    luz((x, yt - 0.06 - largo - 0.06, z), (1.0, 0.68, 0.4), e, alcance, lv, sala, tipo, halo=0.22, sombra=3)
    if tipo == "pendulo":
        LUCES[-1]["pivote"] = [x, yt - 0.03, z]
    electrica(lv, sala, pz, fundida=fundida)
    if not fundida:
        sonido("zumbido", (x, yt - largo, z), -26, 5, lv)
        SONIDOS[-1]["circ"] = circuito(lv, sala)

def lamparas_fijas():
    # cocina: colgante esmaltado sobre la isla
    for m in D["muebles"]:
        lv, y, x0, z0, x1, z1, h, tipo = m
        sala = sala_de(lv, (x0 + x1) / 2, (z0 + z1) / 2)
        if tipo == "isla" and sala == "Cocina":
            cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
            yt = techo_en(cx, cz, lv_y(lv))
            inf = info("luz_colgante_esmalte")
            pz, _, _ = poner("luz_colgante_esmalte", (cx, cz), yt, 0.0, (1.3, 2.4, 1.3), lv=lv, sala=sala, choca=False, ocupa=False, tapa=False, tag="lampara_fallo", ancla="techo")
            luz((cx, yt - inf["tam"][1] * 2.4 + 0.05, cz), (1.0, 0.72, 0.45), 1.8, 7.0, lv, sala, "fallo", halo=0.15, sombra=2)
            electrica(lv, sala, pz)
            sonido("zumbido", (cx, yt - 0.6, cz), -20, 6, lv)
            SONIDOS[-1]["circ"] = circuito(lv, sala)
    # vestíbulo: la lámpara del pilar de la escalera (el globo de casa.glb) aún da luz; una araña apagada en el centro
    luz((-2.0, 3.05, 1.37), (1.0, 0.72, 0.48), 1.6, 7.5, "0", "Vestíbulo y escalera principal", "lampara", halo=0.32, sombra=2)
    electrica("0", "Vestíbulo y escalera principal", None)
    x, z = -0.5, 5.0
    yt = techo_en(x, z, 0.8)
    pz, _, _ = poner("Chandelier_01", (x, z), yt, 0.0, (1.25, 1.25, 1.25), lv="0", sala="Vestíbulo y escalera principal", choca=False, ocupa=False, tapa=False, tag="arana", ancla="techo")
    luz_de_lampara("Chandelier_01", (x, yt, z), (1.25, 1.25, 1.25), "0", "Vestíbulo y escalera principal", pz)
    # la gran araña del hueco de la escalera (segunda planta), apagada y con telarañas
    x, z = -0.4, -0.8
    yt = techo_en(x, z, 4.4)
    pz, _, _ = poner("Chandelier_03", (x, z), yt, 0.0, (1.45, 1.45, 1.45), lv="1", sala="Pasillo de la segunda planta", choca=False, ocupa=False, tapa=False, tag="arana", ancla="techo")
    luz_de_lampara("Chandelier_03", (x, yt, z), (1.45, 1.45, 1.45), "1", "Pasillo de la segunda planta", pz)
    # pasillo de la segunda planta: un aplique que aún funciona, a medias
    s = SALAS[("1", "Pasillo de la segunda planta")]
    P, tramos = esquinas_y_paredes("1", "Pasillo de la segunda planta")
    sitio = colgar("obj_candle_wall_lamp", "1", "Pasillo de la segunda planta", tramos, ventanas_en("1"), puertas_en("1", 0.4), 1.75)
    if sitio:
        poner("obj_candle_wall_lamp", sitio[0], 4.4 + 1.75, sitio[1], lv="1", sala="Pasillo de la segunda planta", colgado=True, choca=False, tag="aplique")
        c, n = sitio
        luz((c[0] + n[0] * 0.25, 4.4 + 1.9, c[1] + n[1] * 0.25), (1.0, 0.58, 0.28), 1.1, 5.0, "1", "Pasillo de la segunda planta", "vela", halo=0.2, sombra=1)
    # porche: el farol de la puerta, que parpadea
    poner("Lantern_01", (2.2, 9.75), 0.8 + 2.35, (0, 1), (1.6, 1.6, 1.6), lv="0", sala="Porche", choca=False, ocupa=False, tapa=False, tag="farol")
    luz((2.2, 0.8 + 2.35 + 0.22, 9.85), (1.0, 0.62, 0.32), 1.6, 7.0, "0", "Porche", "vela", halo=0.3, sombra=2)


# ------------------------------------------------------------------------------- 4) instalación eléctrica
# Cada sala de la casa (no las cámaras, ni los porches, ni la torre del ritual) tiene su luz de techo de verdad y un
# interruptor junto a la puerta; algunas, apliques y lámparas de mesa o de pie (esas se encienden en la propia
# lámpara). Al empezar unas salas tienen la luz dada, otras apagada y algunas bombillas están fundidas o fallan.
# En el sótano (Instalaciones), junto al cuadro de fusibles, el interruptor general de cuchillas lo corta todo.
CALIDA = (1.0, 0.71, 0.45)
CIRCUITOS = {}      # id -> {lv, sala, on, lampara}
INTERRUPTORES = []  # {c, p, r}
CUADRO = {}
ELEC_TIPOS = ("electrica", "fallo", "bombilla", "pendulo", "lampara")
SIN_ELECTRICIDAD = {"Habitación cerrada de la torre", "Pasadizo oculto"}
# estado al empezar: on (la luz está dada), off (apagada, se puede encender), fundida (no hay bombilla que valga),
# falla (va y viene)
ESTADO = {
    "Vestíbulo y escalera principal": "on", "Pasillo trasero": "off", "Salón": "off", "Guardarropa": "off",
    "Aseo": "fundida", "Oficina del padre": "off", "Biblioteca": "off", "Comedor": "off", "Antecocina": "on",
    "Cocina": "falla", "Despensa": "fundida", "Acceso al sótano": "on", "Lavadero": "off",
    "Pasillo de la segunda planta": "on", "Habitación de los padres": "off", "Vestidor": "fundida",
    "Baño de los padres": "off", "Antigua habitación de Damian": "off", "Baño": "falla", "Pasillo este": "off",
    "Dormitorio de invitados": "off", "Dormitorio": "off", "Baño principal": "off", "Ropero": "off",
    "Pasillo de la tercera planta": "on", "Buhardilla": "on", "Archivo": "off", "Zona de mantenimiento": "falla",
    "Almacenes": "off", "Habitación cerrada": "fundida", "Pasillo del sótano": "falla", "Taller de Damian": "on",
    "Zona de contención": "off", "Almacén": "fundida", "Instalaciones": "on"}
# lámpara de techo según el tipo de sala: (modelo, escala, energía) ; None = bombilla desnuda con su cable
TECHO_TIPO = {"social": ("Chandelier_01", 1.2, 2.6), "biblioteca": ("lantern_chandelier_01", 1.15, 2.3),
              "dormitorio": ("Chandelier_02", 1.0, 2.2), "pasillo": ("lantern_chandelier_01", 1.0, 2.1),
              "cocina": ("luz_colgante_esmalte", (1.3, 2.4, 1.3), 2.0), "tecnico": ("luz_colgante_industrial", 1.4, 2.2),
              "tunel": ("luz_colgante_jaula", 1.3, 1.9), "contencion": ("luz_colgante_jaula", 1.3, 1.8)}
TECHO_SALA = {"Salón": ("Chandelier_01", 1.25, 2.7), "Comedor": ("Chandelier_02", 1.25, 2.6),
              "Habitación de los padres": ("Chandelier_02", 1.05, 2.3), "Oficina del padre": ("lantern_chandelier_01", 1.0, 2.1),
              "Antigua habitación de Damian": None, "Archivo": ("luz_colgante_industrial", 1.2, 2.0),
              "Almacenes": None, "Buhardilla": None, "Zona de mantenimiento": ("luz_colgante_industrial", 1.3, 2.0)}
# dónde cae la luz dentro de cada lámpara (fracción del alto desde arriba)
FOCO = {"Chandelier_01": 0.62, "Chandelier_02": 0.78, "Chandelier_03": 0.7, "lantern_chandelier_01": 0.62,
        "luz_colgante_esmalte": 0.95, "luz_colgante_industrial": 0.88, "luz_colgante_jaula": 0.8}
APLIQUES = {"Salón": ("luz_aplique_doble", 2), "Comedor": ("luz_aplique_doble", 2), "Vestíbulo y escalera principal": ("luz_aplique_doble", 2),
            "Pasillo de la segunda planta": ("luz_aplique_antiguo", 2), "Habitación de los padres": ("luz_aplique_antiguo", 2),
            "Dormitorio de invitados": ("luz_aplique_antiguo", 1), "Baño de los padres": ("luz_aplique_retro", 1),
            "Baño principal": ("luz_aplique_retro", 1), "Biblioteca": ("luz_aplique_doble", 1), "Pasillo este": ("luz_aplique_retro", 1)}

def circuito(lv, sala):
    cid = lv + "|" + sala
    if cid not in CIRCUITOS:
        CIRCUITOS[cid] = {"lv": lv, "sala": sala, "on": ESTADO.get(sala, "off") in ("on", "falla"), "lampara": False}
    return cid

def electrica(lv, sala, pieza, fundida=False):
    """La última luz puesta es eléctrica: va en el circuito de su sala (y la pieza es su lámpara)."""
    l = LUCES[-1]
    l["circ"] = circuito(lv, sala)
    l["at"] = 1.15
    if fundida or ESTADO.get(sala) == "fundida":
        l["fundida"] = True
    if ESTADO.get(sala) == "falla" and l["tipo"] in ("electrica", "bombilla", "lampara"):
        l["tipo"] = "fallo"
    if pieza is not None:
        pieza["li"] = len(LUCES) - 1

def luz_de_lampara(nombre, techo, escala, lv, sala, pieza, energia=2.3, fundida=False):
    """Luz de una lámpara colgada del techo en techo = (x, y del techo, z)."""
    x, yt, z = techo
    sy = escala[1] if isinstance(escala, (tuple, list)) else escala
    alto = float(info(nombre)["tam"][1]) * sy
    y = yt - alto * FOCO.get(nombre, 0.7)
    P = Polygon(SALAS[(lv, sala)]["p"]).buffer(0)
    b = P.bounds
    alcance = min(12.0, max(6.0, 0.55 * math.hypot(b[2] - b[0], b[3] - b[1])))
    luz((x, y, z), CALIDA, energia, round(alcance, 2), lv, sala, "electrica", halo=0.3, sombra=3)
    electrica(lv, sala, pieza, fundida)

def puntos_techo(lv, sala, n):
    """n puntos repartidos a lo largo del eje largo de la sala (dentro del suelo y lejos de escaleras)."""
    P = Polygon(SALAS[(lv, sala)]["p"]).buffer(0)
    R = P.minimum_rotated_rectangle
    q = list(R.exterior.coords)[:4]
    l1, l2 = math.dist(q[0], q[1]), math.dist(q[1], q[2])
    if l1 >= l2:
        a, b = np.array(q[0]) + (np.array(q[3]) - np.array(q[0])) / 2, np.array(q[1]) + (np.array(q[2]) - np.array(q[1])) / 2
    else:
        a, b = np.array(q[1]) + (np.array(q[0]) - np.array(q[1])) / 2, np.array(q[2]) + (np.array(q[3]) - np.array(q[2])) / 2
    esc = unary_union(escaleras_en(lv)) if escaleras_en(lv) else None
    out = []
    for k in range(n):
        t = (k + 0.5) / n
        c = a + (b - a) * t
        pt = Point(c)
        if not P.buffer(-0.8).contains(pt) or (esc is not None and esc.buffer(0.4).contains(pt)):
            # al punto libre más cercano del suelo
            libre = P.buffer(-0.8)
            if esc is not None:
                libre = libre.difference(esc.buffer(0.4))
            if libre.is_empty:
                continue
            from shapely.ops import nearest_points
            pt = nearest_points(libre, pt)[0]
        if all(pt.distance(Point(o)) > 2.5 for o in out):
            out.append((pt.x, pt.y))
    return out

def instalacion_luces():
    """Luz de techo (y apliques) en cada sala de la casa que aún no tenga una eléctrica."""
    hay = {}
    for l in LUCES:
        if l.get("circ"):
            hay[(l["lv"], l["sala"])] = hay.get((l["lv"], l["sala"]), 0) + 1
    for (lv, sala), s in SALAS.items():
        if lv not in ("-1", "0", "1", "2") or s["t"] == "porche" or sala in SIN_ELECTRICIDAD:
            continue
        circuito(lv, sala)
        P = Polygon(s["p"]).buffer(0)
        area = P.area
        if s["t"] == "pasillo":
            R = P.minimum_rotated_rectangle
            q = list(R.exterior.coords)
            largo = max(math.dist(q[0], q[1]), math.dist(q[1], q[2]))
            n = max(1, min(3, round(largo / 6.5)))
        else:
            n = 1 if area < 45 else (2 if area < 95 else 3)
        n -= hay.get((lv, sala), 0)
        # en el comedor y la cocina, sobre la mesa
        sitios = []
        for m in D["muebles"]:
            if m[0] == lv and m[7] in ("mesa",) and sala in ("Comedor",) and sala_de(lv, (m[2] + m[4]) / 2, (m[3] + m[5]) / 2) == sala:
                sitios = [((m[2] + m[4]) / 2, (m[3] + m[5]) / 2)]
        if n <= 0:
            continue
        if not sitios:
            sitios = puntos_techo(lv, sala, n)
        modelo = TECHO_SALA[sala] if sala in TECHO_SALA else TECHO_TIPO.get(s["t"])
        estado = ESTADO.get(sala, "off")
        for k, (x, z) in enumerate(sitios[:n]):
            fund = estado == "fundida" or (k == 1 and rng.random() < 0.35)
            yt = techo_en(x, z, lv_y(lv))
            if modelo is None:
                largo = 0.6 if yt - lv_y(lv) < 3.4 else min(2.5, yt - lv_y(lv) - 2.6)
                P0 = Polygon(SALAS[(lv, sala)]["p"]).buffer(0).bounds
                alc = min(11.0, max(6.0, 0.5 * math.hypot(P0[2] - P0[0], P0[3] - P0[1])))
                bombilla(x, z, lv, sala, largo=largo, tipo="electrica", e=2.1, alcance=round(alc, 2), fundida=fund)
                continue
            nombre, esc, e = modelo
            esc3 = tuple(esc) if isinstance(esc, (tuple, list)) else (esc, esc, esc)
            pz, _, _ = poner(nombre, (x, z), yt, 0.0, esc3, lv=lv, sala=sala, choca=False, ocupa=False, tapa=False, tag="techo", ancla="techo")
            # florón del techo de yeso encima de las arañas
            if nombre.startswith(("Chandelier", "lantern")):
                poner("roseton_techo", (x, z), yt - 0.004, 0.0, lv=lv, sala=sala, choca=False, ocupa=False, tapa=False, ancla="origen")
            luz_de_lampara(nombre, (x, yt, z), esc3, lv, sala, pz, energia=e, fundida=fund)
        # apliques en la pared
        if sala in APLIQUES:
            nombre, cuantos = APLIQUES[sala]
            P1, tramos = esquinas_y_paredes(lv, sala)
            for k in range(cuantos):
                sitio = colgar(nombre, lv, sala, tramos, ventanas_en(lv), puertas_en(lv, 0.4), 1.95)
                if not sitio:
                    continue
                (cx, cz), (nx, nz) = sitio
                pz, _, alto = poner(nombre, (cx, cz), lv_y(lv) + 1.95, (nx, nz), lv=lv, sala=sala, colgado=True, choca=False, tag="aplique")
                fondo = float(tam_girado(nombre)[2])
                luz((cx + nx * fondo * 0.45, lv_y(lv) + 1.95 + alto * 0.2, cz + nz * fondo * 0.45), CALIDA, 1.1, 4.5, lv, sala, "electrica", halo=0.22, sombra=0)
                electrica(lv, sala, pz, fundida=estado == "fundida" or rng.random() < 0.2)

def interruptores():
    """Un interruptor junto a la puerta de cada sala con luz (en los pasillos largos, dos)."""
    for cid, c in list(CIRCUITOS.items()):
        if c["lampara"]:
            continue
        lv, sala = c["lv"], c["sala"]
        sitios = sitios_interruptor(lv, sala)
        if not sitios:
            # (la bajada al sótano) el interruptor por fuera, al lado de su puerta, en la sala vecina
            P = Polygon(SALAS[(lv, sala)]["p"]).buffer(0)
            for pu in D["puertas"]:
                if pu["lv"] != lv or P.exterior.distance(Point(pu["a"])) > 0.35:
                    continue
                for (l2, otra) in SALAS:
                    if l2 == lv and otra != sala and Polygon(SALAS[(l2, otra)]["p"]).buffer(0).exterior.distance(Point(pu["a"])) < 0.35:
                        sitios += [st for st in sitios_interruptor(lv, otra) if math.dist(st[0], pu["a"]) < float(pu["w"]) / 2 + 0.6]
        if not sitios:
            print("  sin interruptor:", sala)
            continue
        elegidos = [sitios[0]]
        if SALAS[(lv, sala)]["t"] == "pasillo":
            for st in sitios[1:]:
                if all(math.dist(st[0], e[0]) > 6.0 for e in elegidos):
                    elegidos.append(st)
                    break
        for (x, z), (nx, nz), _ in elegidos:
            y = lv_y(lv) + 1.25
            INTERRUPTORES.append({"c": cid, "p": [round(x, 4), round(y, 4), round(z, 4)], "r": round(math.atan2(nx, nz), 4)})
            COLGADOS.setdefault(lv, []).append((x, z))
            RESERVAS_ELEC.setdefault(lv, []).append(huella(x + nx * 0.3, z + nz * 0.3, 0.5, 0.6, math.atan2(nx, nz)))

def escaleras_justas(lv):
    """Lo que ocupa de verdad cada escalera (sin el pie y la llegada libres de escaleras_en)."""
    ly = lv_y(lv)
    zonas = []
    for r in D["rampas"]:
        y0, y1 = sorted([float(r["yA"]), float(r["yB"])])
        if y0 - 0.3 <= ly + 1.25 <= y1 + 2.2:
            zonas.append(LineString([r["a"], r["b"]]).buffer(float(r["ancho"]) / 2 + 0.08, cap_style=2))
    for r in D["rellanos"]:
        if 0.3 < float(r["y"]) - ly < 2.6:
            a, b = r["a"], r["b"]
            zonas.append(box(min(a[0], b[0]) - 0.05, min(a[1], b[1]) - 0.05, max(a[0], b[0]) + 0.05, max(a[1], b[1]) + 0.05))
    return zonas

def sitios_interruptor(lv, sala):
    """Puntos de la pared al lado de cada puerta de la sala, por dentro, a la altura de la mano; primero los de la
    puerta que da a un pasillo."""
    P, tramos = esquinas_y_paredes(lv, sala)
    ly = lv_y(lv)
    mu = muros_en(lv, ly + 1.1, ly + 1.4)
    esc = escaleras_justas(lv)
    vent = ventanas_en(lv)
    puertas = [p for p in D["puertas"] if p["lv"] == lv]
    out = []
    for pu in puertas:
        a = np.array(pu["a"], float)
        w = float(pu["w"])
        if P.exterior.distance(Point(a)) > 0.35:
            continue
        a0, u, n, L = min(tramos, key=lambda t: LineString([t[0], t[0] + t[1] * t[3]]).distance(Point(a)))
        otro = sala_de(lv, *(a - n * 0.7))
        pri = 0 if otro and SALAS.get((lv, otro), {}).get("t") == "pasillo" else (1 if otro else 2)
        t0 = float(np.dot(a - a0, u))
        for lado in (1, -1):
            t = t0 + lado * (w / 2 + 0.3)
            if t < 0.2 or t > L - 0.2:
                continue
            base = a0 + u * t
            # la cara de la pared: desde la línea de la sala hacia dentro hasta salir del muro
            if not mu.intersects(Point(base).buffer(0.006)) and not mu.intersects(Point(base - n * 0.05).buffer(0.006)):
                continue
            d0 = None
            for d in np.arange(0.0, 0.5, 0.004):
                if not Point(base + n * d).buffer(0.004).intersects(mu):
                    d0 = d
                    break
            if d0 is None:
                _por(sala, "sin cara", t)
                continue
            tras = [base + u * k * 0.07 + n * (d0 - 0.03) for k in (-1, 0, 1)]
            if not all(mu.contains(Point(q)) for q in tras):
                _por(sala, "sin pared detrás", t)
                continue
            c = base + n * (d0 + 0.001)
            if any(Point(c).distance(Point(q["a"])) < float(q["w"]) / 2 + 0.15 for q in puertas if q is not pu):
                continue
            franja = huella(c[0] + n[0] * 0.3, c[1] + n[1] * 0.3, 0.45, 0.6, math.atan2(n[0], n[1]))
            if any(franja.intersects(z) for z in esc):
                _por(sala, "escalera", t)
                continue
            if any(v["linea"].buffer(0.2).intersects(Point(c).buffer(0.1)) for v in vent):
                _por(sala, "ventana", t)
                continue
            if any(g.intersects(franja) and top > ly + 0.95 for g, top in OCUP.get(lv, [])):
                _por(sala, "mueble delante", t)
                continue
            if not P.buffer(0.02).contains(Point(c + n * 0.1)):
                _por(sala, "fuera de la sala", t)
                continue
            out.append(((float(c[0]), float(c[1])), (float(n[0]), float(n[1])), pri))
    out.sort(key=lambda o: o[2])
    return out

def _por(sala, motivo, t):
    if "--ver-int" in OPC:
        print("    %s: t=%.2f %s" % (sala, t, motivo))

def cuadro_general():
    """El interruptor general de cuchillas, en la pared al lado del cuadro de fusibles del sótano."""
    for p in PIEZAS:
        if p["m"].endswith("e_cuadro_vintage"):
            lv, sala = p["lv"], p.get("sala", "Instalaciones")
            ly = lv_y(lv)
            fx, fz = math.sin(p["r"]), math.cos(p["r"])
            mu = muros_en(lv, ly + 1.3, ly + 1.6)
            # centro del cuadro: el de su caja
            cx, cz = p["p"][0], p["p"][2]
            for desp in (0.75, -0.75, 1.1, -1.1):
                base = np.array([cx - fz * desp, cz + fx * desp])
                # hacia atrás hasta la pared
                for d in np.arange(0.0, 1.5, 0.01):
                    q = base - np.array([fx, fz]) * d
                    if mu.contains(Point(q)):
                        cara = q + np.array([fx, fz]) * 0.012
                        CUADRO.update({"p": [round(float(cara[0]), 4), round(ly + 1.45, 4), round(float(cara[1]), 4)], "r": round(math.atan2(fx, fz), 4),
                                       "lv": lv, "sala": sala})
                        COLGADOS.setdefault(lv, []).append((float(cara[0]), float(cara[1])))
                        RESERVAS_ELEC.setdefault(lv, []).append(huella(cara[0] + fx * 0.35, cara[1] + fz * 0.35, 0.6, 0.7, p["r"]))
                        sonido("zumbido", (float(cara[0]), ly + 1.45, float(cara[1])), -22, 6, lv)
                        return
                    if d > 1.2:
                        break
    print("  sin cuadro general")

LAMPARAS_SUELTAS = {
    # sala: [(modelo, dónde, encendida)] ; dónde: "tapa" (sobre una mesilla, escritorio o cómoda) o "suelo"
    "Habitación de los padres": [("lampara_mesa", "tapa", False), ("lampara_pie", "suelo", False)],
    "Dormitorio": [("lampara_mesa", "tapa", True)],
    "Dormitorio de invitados": [("lampara_pie", "suelo", False)],
    "Biblioteca": [("lampara_pie", "suelo", False), ("lampara_mesa", "tapa", False)],
    "Oficina del padre": [("lampara_mesa", "tapa", False)],
    "Salón": [("lampara_pie", "suelo", False), ("lampara_mesa", "tapa", False)],
    "Antigua habitación de Damian": [("lampara_mesa", "tapa", False)],
    "Archivo": [("lampara_mesa", "tapa", True)],
}

def lamparas_sueltas():
    """Lámparas de mesa y de pie: cada una con su llave (se enciende en la propia lámpara)."""
    for sala, lista in LAMPARAS_SUELTAS.items():
        lv = next((l for (l, n) in SALAS if n == sala), None)
        if lv is None:
            continue
        P, tramos = esquinas_y_paredes(lv, sala)
        for nombre, donde, on in lista:
            c = None
            if donde == "tapa":
                tapas = [t for t in TAPAS if t["lv"] == lv and t["sala"] == sala and t["y"] - lv_y(lv) < 1.1]
                rng.shuffle(tapas)
                for t in tapas:
                    c = encima(nombre, t)
                    if c:
                        y = t["y"] + 0.002
                        break
            else:
                sitio = contra_pared(nombre, lv, sala, tramos, reservas_de(lv), ventanas_en(lv))
                if sitio:
                    c = sitio[0]
                    y = lv_y(lv)
            if not c:
                print("  sin sitio para", nombre, "en", sala)
                continue
            pz, _, _ = poner(nombre, c, y, rng.uniform(0, 2 * PI), lv=lv, sala=sala, choca=donde == "suelo", tapa=False, tag="lampara_e")
            cid = "lampara%d" % len([k for k in CIRCUITOS if k.startswith("lampara")])
            CIRCUITOS[cid] = {"lv": lv, "sala": sala, "on": on, "lampara": True, "p": [round(c[0], 3), round(y + (0.4 if nombre == "lampara_mesa" else 1.47), 3), round(c[1], 3)]}
            alto_b = 0.405 if nombre == "lampara_mesa" else 1.48
            luz((c[0], y + alto_b, c[1]), (1.0, 0.68, 0.42), 1.3 if nombre == "lampara_mesa" else 1.7, 5.5 if nombre == "lampara_mesa" else 7.0,
                lv, sala, "electrica", halo=0.0, sombra=2)
            LUCES[-1]["circ"] = cid
            LUCES[-1]["at"] = 1.2
            pz["li"] = len(LUCES) - 1


# ------------------------------------------------------------------------------- 5) vida en la casa
# El usuario: «le hace falta más vida a la casa» (eligió movimiento y sonidos, más objetos y detalle, que se note
# que alguien vive ahí y sucesos que asustan). Aquí lo que va en amueblado.json; lo que se mueve lo hace
# greywood/vida.gd.
VIDA = {"ratas": [], "cortinas": [], "goteras": [], "huellas": [], "vapor": [], "humo": [], "tapas": []}
ALFOMBRAS = {"Salón": "cuatro_c", "Comedor": "nana", "Biblioteca": "cuatro_a", "Oficina del padre": "cuatro_d",
             "Habitación de los padres": "cuatro_b", "Dormitorio de invitados": "nana", "Dormitorio": "gastada",
             "Antigua habitación de Damian": "gastada", "Vestíbulo y escalera principal": "cuatro_c",
             "Pasillo de la segunda planta": "cuatro_b", "Pasillo este": "gastada", "Archivo": "gastada"}

def alfombras():
    """Una alfombra con flecos en los salones, dormitorios, biblioteca y pasillos (de los pasillos, un pasillo
    largo). Bajo la mesa en el comedor. Nunca sobre una escalera, un hueco ni fuera del suelo."""
    for (lv, sala), s in SALAS.items():
        if sala not in ALFOMBRAS or lv not in ("0", "1", "2"):
            continue
        P = Polygon(s["p"]).buffer(0)
        suelo = suelo_de(lv, sala) or P
        R = P.minimum_rotated_rectangle
        q = list(R.exterior.coords)[:4]
        l1, l2 = math.dist(q[0], q[1]), math.dist(q[1], q[2])
        eje = np.array(q[1]) - np.array(q[0]) if l1 >= l2 else np.array(q[2]) - np.array(q[1])
        th = math.atan2(eje[1], eje[0])          # dirección del lado largo (en el plano x, z)
        largo, ancho = max(l1, l2), min(l1, l2)
        c = R.centroid
        cx, cz = c.x, c.y
        if s["t"] == "pasillo":
            sx, sz = largo * 0.62, min(1.15, ancho * 0.45)
        else:
            sx, sz = min(largo * 0.55, 4.2), min(ancho * 0.55, 3.0)
        for m in D["muebles"]:
            if m[0] == lv and m[7] == "mesa" and sala in ("Comedor",) and sala_de(lv, (m[2] + m[4]) / 2, (m[3] + m[5]) / 2) == sala:
                cx, cz = (m[2] + m[4]) / 2, (m[3] + m[5]) / 2
                mx, mz = abs(m[4] - m[2]), abs(m[5] - m[3])
                th = 0.0 if mx >= mz else PI / 2
                sx, sz = max(mx, mz) + 1.6, min(mx, mz) + 1.6
        esc = unary_union(escaleras_justas(lv)) if escaleras_justas(lv) else None
        puesto = False
        for _ in range(6):
            # en el plano: el lado largo (sx) va a lo largo de th
            hu = affinity.rotate(box(cx - sx / 2, cz - sz / 2, cx + sx / 2, cz + sz / 2), th, origin=(cx, cz), use_radians=True)
            if suelo.buffer(-0.15).contains(hu) and (esc is None or not hu.intersects(esc.buffer(0.2))):
                puesto = True
                break
            sx *= 0.85
            sz *= 0.88
        if not puesto or sx < 1.2 or sz < 0.7:
            print("  sin alfombra:", sala)
            continue
        y = lv_y(lv) + 0.002
        # el modelo: X = largo, Z = ancho; Godot gira -th en el plano (x, z)
        r = -th
        pz, _, _ = poner("alfombra_sala", (cx, cz), y, r, (sx, 1.0, sz), lv=lv, sala=sala, choca=False, ocupa=False, tapa=False, tag="alfombra")
        pz["tex"] = ALFOMBRAS[sala]
        ux, uz = math.cos(th), math.sin(th)
        for sg in (1, -1):
            # el fleco sale hacia su +Z: en el extremo +X de la alfombra, mirando hacia fuera
            ex, ez = cx + ux * sx / 2 * sg, cz + uz * sx / 2 * sg
            PIEZAS.append({"m": info("fleco")["ruta"], "p": [round(ex, 4), round(y + 0.0005, 4), round(ez, 4)],
                           "r": round(r + PI / 2 * sg, 4), "lv": lv, "s": [round(sz, 4), 1.0, 1.0], "t": "alfombra", "sala": sala})

PAPELES = ["obj_sheet_music", "ropa_folded_newspaper", "obj_old_book", "obj_old_book_3", "obj_stack_of_old_books"]
def mas_detalle():
    """Más objetos por las salas: papeles y libros por el suelo, cosas encima de lo que tiene tapa."""
    for sala, cat in CAT.items():
        if sala.startswith("Porche") or sala.startswith("Balcón"):
            continue
        cat.setdefault("suelo", [])
        cat["suelo"] = list(cat["suelo"]) + PAPELES[:3]
        cat["n_suelo"] = cat.get("n_suelo", 0) + 2
        cat["n_colg"] = cat.get("n_colg", 0) + (1 if cat.get("colgado") else 0)
        cat["n_pared"] = cat.get("n_pared", 0) + (1 if cat.get("pared") else 0)

def vive_aqui():
    """Que se note que alguien vive en la casa: la tetera en el fuego echando vapor, una taza humeante y el pan
    empezado en la cocina, platos sucios, el periódico y una taza en el salón, las botas embarradas en la puerta de
    atrás y sus huellas hasta la bajada al sótano, una vela recién apagada en la oficina."""
    def sobre(sala, preferidos, nombre, vapor=False, humo=False, giro=None, tag="vive"):
        tps = [t for t in TAPAS if t["sala"] == sala]
        tps.sort(key=lambda t: 0 if any(n in t.get("m", "") for n in preferidos) else 1)
        for t in tps:
            c = encima(nombre, t)
            if c:
                pz, _, alto = poner(nombre, c, t["y"] + 0.002, t["th"] + (rng.uniform(-0.6, 0.6) if giro is None else giro), lv=t["lv"], sala=sala,
                                    choca=False, ocupa=False, tapa=False, tag=tag)
                if vapor:
                    VIDA["vapor"].append([round(c[0], 3), round(t["y"] + alto + 0.02, 3), round(c[1], 3), t["lv"]])
                if humo:
                    VIDA["humo"].append([round(c[0], 3), round(t["y"] + alto + 0.01, 3), round(c[1], 3), t["lv"]])
                return True
        return False
    sobre("Cocina", ["stove"], "coci_vintage_kettle", vapor=True)
    for n in ["obj_cup_and_plate", "coci_sliced_bread", "food_apple_01", "food_apple_01", "obj_wooden_plate", "carved_wooden_plate", "coti_wine_bottle"]:
        sobre("Cocina", ["table"], n, vapor=n == "obj_cup_and_plate")
    for n in ["carved_wooden_plate", "obj_wooden_plate", "obj_wooden_plate"]:
        sobre("Antecocina", [], n)
    sobre("Salón", ["Coffee", "coffee"], "vict_cup___saucer", vapor=True)
    sobre("Salón", ["Coffee", "coffee", "side"], "ropa_folded_newspaper")
    sobre("Oficina del padre", ["desk", "escritorio"], "cirio", humo=True)
    sobre("Antigua habitación de Damian", ["desk"], "obj_cup_and_plate")
    # botas embarradas y un abrigo junto a la puerta de atrás
    P, tramos = esquinas_y_paredes("0", "Pasillo trasero")
    for nombre, esc in (("ropa_old_dirty_boots", 0.55), ("ropa_heavy_worn_jacket", 0.75)):
        sitio = contra_pared(nombre, "0", "Pasillo trasero", tramos, reservas_de("0"), ventanas_en("0"), escala=esc)
        if sitio:
            poner(nombre, sitio[0], lv_y("0"), sitio[1], (esc, esc, esc), lv="0", sala="Pasillo trasero", choca=False, tag="vive")
    huellas_barro()

def huellas_barro():
    """Pisadas de barro desde la puerta de atrás, por la despensa y la cocina, hasta la bajada al sótano: alguien
    entró del bosque y bajó. Cada vez más secas (más claras) a lo largo del camino."""
    ruta = [(-0.5, -8.7), (-0.5, -7.6), (1.6, -7.0), (3.0, -7.0), (4.5, -7.0), (6.0, -7.0), (7.6, -6.0), (9.5, -3.2),
            (9.5, -1.0), (9.3, 0.4), (6.2, 0.5), (4.5, 0.2), (4.5, -1.0), (4.5, -2.0)]
    ly = lv_y("0")
    lado = 1
    total = 0.0
    largo_total = sum(math.dist(a, b) for a, b in zip(ruta[:-1], ruta[1:]))
    paso = 0.36
    t_sig = 0.0
    for a, b in zip(ruta[:-1], ruta[1:]):
        L = math.dist(a, b)
        u = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
        while t_sig <= L:
            x = a[0] + u[0] * t_sig - u[1] * 0.1 * lado
            z = a[1] + u[1] * t_sig + u[0] * 0.1 * lado
            seca = (total + t_sig) / largo_total
            hu = Point(x, z).buffer(0.15)
            if not ocupado("0", hu, 0.02) and not hu.intersects(obst("0")):
                VIDA["huellas"].append([round(x, 3), round(suelo_en(x, z, ly) + 0.004, 3), round(z, 3), round(math.atan2(u[0], u[1]) + rng.uniform(-0.12, 0.12) + (0.08 * lado), 3),
                                        round(max(0.25, 1.0 - seca * 0.75), 2), "0", 1 if lado > 0 else 0])
            lado = -lado
            t_sig += paso
        t_sig -= L
        total += L

SALAS_RATAS = ["Cocina", "Despensa", "Antecocina", "Lavadero", "Biblioteca", "Comedor", "Pasillo trasero", "Buhardilla",
               "Almacenes", "Zona de mantenimiento", "Archivo", "Pasillo del sótano", "Taller de Damian", "Almacén",
               "Zona de contención", "Instalaciones", "Habitación cerrada"]
def rutas_ratas():
    """Tramos de pared libres (nada en el suelo pegado a la pared, sin puertas) por donde corren las ratas."""
    for (lv, sala), s in SALAS.items():
        if sala not in SALAS_RATAS:
            continue
        P, tramos = esquinas_y_paredes(lv, sala)
        puertas = puertas_en(lv, 0.2)
        ly = lv_y(lv)
        for a, u, n, L in tramos:
            if L < 2.5:
                continue
            # trozos libres de 0,5 m a lo largo de la pared
            libres = []
            t = 0.3
            while t < L - 0.3:
                c = a + u * t + n * 0.22
                hu = Point(c).buffer(0.12)
                ok = suelo_de(lv, sala) is not None and suelo_de(lv, sala).contains(hu) and not hu.intersects(obst(lv)) \
                    and not ocupado(lv, hu, 0.02) and not any(hu.intersects(p) for p in puertas)
                libres.append((t, ok))
                t += 0.25
            ini = None
            for t, ok in libres + [(L, False)]:
                if ok and ini is None:
                    ini = t
                if not ok and ini is not None:
                    if t - ini >= 2.2:
                        p0 = a + u * ini + n * 0.22
                        p1 = a + u * (t - 0.25) + n * 0.22
                        VIDA["ratas"].append([lv, round(float(p0[0]), 3), round(ly, 3), round(float(p0[1]), 3), round(float(p1[0]), 3), round(float(p1[1]), 3), sala])
                    ini = None

def cortinas_mov():
    """Visillos en las ventanas de los salones, dormitorios y la biblioteca que se mueven con la corriente
    (la casa tiene cristales rotos): uno a cada lado del cristal, por dentro, colgados de arriba."""
    SALAS_CORT = {"social", "dormitorio", "biblioteca"}
    for v in VENTANAS:
        mn, mx = v
        for lv in ("0", "1"):
            ly = lv_y(lv)
            if not (ly - 0.2 < mn[1] < ly + float(NIV[lv]["h"])):
                continue
            cx, cz = (mn[0] + mx[0]) / 2, (mn[2] + mx[2]) / 2
            ancho_x, ancho_z = mx[0] - mn[0], mx[2] - mn[2]
            # el cristal va a lo largo de x o de z; la sala está a uno de los lados
            if ancho_x >= ancho_z:
                u, normales = (1.0, 0.0), [(0.0, 1.0), (0.0, -1.0)]
                largo = ancho_x
            else:
                u, normales = (0.0, 1.0), [(1.0, 0.0), (-1.0, 0.0)]
                largo = ancho_z
            for n in normales:
                sala = sala_de(lv, cx + n[0] * 0.6, cz + n[1] * 0.6)
                if not sala or SALAS[(lv, sala)]["t"] not in SALAS_CORT:
                    continue
                mu = muros_en(lv, ly + 1.0, ly + 1.4)
                d0 = None
                for d in np.arange(0.0, 0.6, 0.01):
                    q = (cx + n[0] * d + u[0] * (largo / 2 + 0.15), cz + n[1] * d + u[1] * (largo / 2 + 0.15))
                    if not mu.intersects(Point(q).buffer(0.01)):
                        d0 = d
                        break
                if d0 is None:
                    continue
                arriba = mx[1] + 0.22
                ok = True
                for sg in (1, -1):
                    px = cx + n[0] * (d0 + 0.12) + u[0] * sg * (largo / 2 - 0.12)
                    pz = cz + n[1] * (d0 + 0.12) + u[1] * sg * (largo / 2 - 0.12)
                    if any(g.intersects(Point(px, pz).buffer(0.3)) and top > ly + 0.6 for g, top in OCUP.get(lv, [])):
                        ok = False
                if not ok:
                    continue
                for sg in (1, -1):
                    px = cx + n[0] * (d0 + 0.12) + u[0] * sg * (largo / 2 - 0.12)
                    pz = cz + n[1] * (d0 + 0.12) + u[1] * sg * (largo / 2 - 0.12)
                    alto_tul = 2.9
                    k = min(1.0, (arriba - ly - 0.02) / alto_tul)
                    pzz, _, _ = poner("cortina_tul", (px, pz), arriba, n, (0.9, k, 1.0), lv=lv, sala=sala, choca=False, ocupa=False, tapa=False, tag="cortina_mov", ancla="techo")
                    VIDA["cortinas"].append(len(PIEZAS) - 1)
                break

GOTERAS = ["Baño", "Baño principal", "Baño de los padres", "Aseo", "Buhardilla", "Almacenes", "Pasillo del sótano", "Almacén",
           "Zona de contención", "Lavadero", "Habitación cerrada"]
def goteras():
    """Goteras: una gota que cae del techo a un charco (con su sonido), en baños, el sótano y la buhardilla."""
    for (lv, sala), s in SALAS.items():
        if sala not in GOTERAS:
            continue
        P = Polygon(s["p"]).buffer(0)
        suelo = suelo_de(lv, sala) or P
        for _ in range(30):
            b = P.bounds
            x, z = rng.uniform(b[0] + 0.6, b[2] - 0.6), rng.uniform(b[1] + 0.6, b[3] - 0.6)
            hu = Point(x, z).buffer(0.45)
            if suelo.buffer(-0.2).contains(hu) and not ocupado(lv, hu, 0.02) and not hu.intersects(obst(lv)):
                yt = techo_en(x, z, lv_y(lv))
                VIDA["goteras"].append([round(x, 3), round(lv_y(lv), 3), round(z, 3), round(min(yt, lv_y(lv) + 5.0) - 0.02, 3), lv, sala])
                OCUP.setdefault(lv, []).append((Point(x, z).buffer(0.4), lv_y(lv) + 0.01))
                break

def tapas_vida():
    """Superficies con cosas encima (para que algo se caiga solo)."""
    for t in TAPAS:
        if t["y"] - lv_y(t["lv"]) > 1.6 or t["y"] - lv_y(t["lv"]) < 0.4:
            continue
        VIDA["tapas"].append([t["lv"], t["sala"], round(t["c"][0], 3), round(t["y"], 3), round(t["c"][1], 3), round(t["th"], 3), round(t["ancho"], 3), round(t["fondo"], 3)])

def radio_y_mecedoras():
    """La radio del salón (se enciende sola) y las mecedoras (se mecen solas)."""
    hecho = False
    for sala in ("Salón", "Biblioteca", "Oficina del padre", "Comedor", "Habitación de los padres", "Antigua habitación de Damian"):
        for t in TAPAS:
            if t["sala"] == sala and 0.4 < t["y"] - lv_y(t["lv"]) < 1.3:
                c = encima("d_radio_1937", t)
                if c:
                    poner("d_radio_1937", c, t["y"] + 0.002, t["th"], lv=t["lv"], sala=sala, choca=False, ocupa=False, tapa=False, tag="radio")
                    hecho = True
                    break
        if hecho:
            break
    for p in PIEZAS:
        if "Rockingchair" in p["m"]:
            p["t"] = "mecedora"

# ------------------------------------------------------------------------------- oclusores (lo que tapa la vista)
def oclusores():
    """Los muros (con los huecos de puertas y ventanas) y los suelos de cada planta como triángulos para el
    culling por oclusión de Godot: lo que hay detrás de una pared o debajo del suelo no se dibuja."""
    import shapely
    out = {}
    def quad(V, I, a, b, y0, y1):
        k = len(V) // 3
        V += [a[0], y0, a[1], b[0], y0, b[1], b[0], y1, b[1], a[0], y1, a[1]]
        I += [k, k + 1, k + 2, k, k + 2, k + 3]
    for m in D["muros"]:
        lv, x0, z0, x1, z1, t, y, h = m
        V, I = out.setdefault(lv, ([], []))
        a, b = np.array([x0, z0], float), np.array([x1, z1], float)
        L = np.linalg.norm(b - a)
        if L < 0.05:
            continue
        u = (b - a) / L
        n = np.array([-u[1], u[0]])
        huecos = []
        for mn, mx in VENTANAS:
            if mx[1] < y + 0.1 or mn[1] > y + h - 0.1:
                continue
            c = np.array([(mn[0] + mx[0]) / 2, (mn[2] + mx[2]) / 2])
            if abs((c - a) @ n) > t / 2 + 0.25:
                continue
            ps = [((np.array([px, pz]) - a) @ u) for px in (mn[0], mx[0]) for pz in (mn[2], mx[2])]
            s0, s1 = max(0.0, min(ps)), min(L, max(ps))
            if s1 - s0 < 0.2:
                continue
            huecos.append((s0, s1, mn[1], mx[1]))
        huecos.sort()
        cur = 0.0
        y1 = y + h
        for s0, s1, wy0, wy1 in huecos:
            if s0 > cur + 0.02:
                quad(V, I, a + u * cur, a + u * s0, y, y1)
            if wy0 > y + 0.05:
                quad(V, I, a + u * s0, a + u * s1, y, wy0)
            if wy1 < y1 - 0.05:
                quad(V, I, a + u * s0, a + u * s1, wy1, y1)
            cur = max(cur, s1)
        if L - cur > 0.02:
            quad(V, I, a + u * cur, a + u * L, y, y1)
    for s in D["suelos"]:
        if s.get("ext"):
            continue
        lv = s["lv"]
        V, I = out.setdefault(lv, ([], []))
        P = SUELOS[(lv, s["n"])]
        ys = float(s["y"]) - 0.06
        tris = shapely.constrained_delaunay_triangles(P)
        for tri in tris.geoms:
            c = list(tri.exterior.coords)[:3]
            k = len(V) // 3
            for q in c:
                V += [q[0], ys, q[1]]
            I += [k, k + 1, k + 2]
    return {lv: {"v": [round(x, 3) for x in V], "i": I} for lv, (V, I) in out.items()}

# ------------------------------------------------------------------------------- techos que faltaban
def techos_camaras():
    """Las cámaras (bajo el jardín) no tenían techo: desde dentro se veía el cielo y el bosque. Un techo de roca a
    la altura de lo alto de sus muros."""
    import shapely
    V, I = [], []
    for s in D["suelos"]:
        if s["lv"] != "-2":
            continue
        P = SUELOS[("-2", s["n"])]
        y = float(s["y"]) + float(NIV["-2"]["h"])
        if s["n"] == "Escalera antigua":
            P = P.intersection(box(-9, -18.6, 9, -16.3))
            y = -4.4
        if P.is_empty:
            continue
        P = P.buffer(0.15, join_style=2)
        for tri in shapely.constrained_delaunay_triangles(P).geoms:
            c = list(tri.exterior.coords)[:3]
            # que mire hacia abajo: orden horario visto desde arriba
            a, b, d = c
            cruz = (b[0] - a[0]) * (d[1] - a[1]) - (b[1] - a[1]) * (d[0] - a[0])
            if cruz < 0:
                c = [a, d, b]
            k = len(V) // 3
            for q in c:
                V += [round(q[0], 3), round(y, 3), round(q[1], 3)]
            I += [k, k + 1, k + 2]
    return {"v": V, "i": I}

# ------------------------------------------------------------------------------- ambiente de cada sala
def ambientes():
    """Cuánta luz de ambiente llega a cada sala con su luz apagada (con la luz dada, el juego sube a 0,85-1)."""
    out = {}
    con_luz = {l["sala"] for l in LUCES if not l.get("circ")}
    for (lv, sala), s in SALAS.items():
        if s["t"] == "porche":
            continue
        if sala in con_luz:
            k = 0.85
        elif lv in ("-1", "-2"):
            k = 0.3
        elif s["t"] in ("pasillo",):
            k = 0.55
        else:
            k = 0.42
        out[sala] = k
    return out

# ------------------------------------------------------------------------------- muebles.glb: borrar lo cambiado
def recortar_muebles():
    g = Glb(os.path.join(ENG, "greywood/modelos/muebles.glb"))
    quitados = 0
    for nodo in g.j["nodes"]:
        if "mesh" not in nodo:
            continue
        nm = nodo.get("name", "")
        partes = nm.split("_", 2)
        if len(partes) < 3:
            continue
        lv = partes[1][1:].replace("m", "-")
        pr = g.j["meshes"][nodo["mesh"]]["primitives"][0]
        pos = g.vista(pr["attributes"]["POSITION"]).astype(float)
        acc = g.j["accessors"][pr["indices"]]
        idx = g.vista(pr["indices"]).astype(np.int64).reshape(-1, 3)
        c = pos[idx].mean(1)
        quitar = np.zeros(len(idx), bool)
        for k in CORTE:
            if k[0] != lv:
                continue
            quitar |= (c[:, 0] > k[1]) & (c[:, 0] < k[3]) & (c[:, 2] > k[2]) & (c[:, 2] < k[4]) & (c[:, 1] > k[5]) & (c[:, 1] < k[6])
        if not quitar.any():
            continue
        quedan = idx[~quitar]
        quitados += int(quitar.sum())
        dtype = {5123: np.uint16, 5125: np.uint32}[acc["componentType"]]
        nuevo = quedan.astype(dtype).reshape(-1)
        if len(nuevo) == 0:
            nuevo = np.zeros(3, dtype)
        g.escribir(pr["indices"], nuevo)
        acc["count"] = int(len(nuevo))
        acc.pop("max", None); acc.pop("min", None)
    g.guardar()
    print("muebles.glb: %d triángulos del plano quitados" % quitados)

# ------------------------------------------------------------------------------------------------ 6. historia
# Lo que cuenta la historia: el reloj de pie y el retrato familiar del acertijo, el cuarto de Maya de cautiva, los
# tableros de fotos de la torre, los bocetos de la máscara, la celda de la habitación cerrada; y los sitios donde se
# dejan las llaves y las notas (greywood/historia.gd pone esos objetos y lo que se hace con ellos).
HISTORIA = {"sitios": {}, "cuadros": []}

def colgar_en(nombre, lv, sala, punto, hacia, y_cent, escala=(1, 1, 1), tag="", tex=""):
    """Cuelga un modelo en la pared que hay desde `punto` mirando `hacia` (vector x, z), centrado a y_cent de la
    planta. Devuelve la pieza o None si no hay pared a menos de 3 m."""
    ly = lv_y(lv)
    mu = muros_en(lv, ly + y_cent - 0.05, ly + y_cent + 0.05)
    d = np.array(hacia, float)
    d /= np.linalg.norm(d)
    p0 = np.array(punto, float)
    for k in np.arange(0.0, 3.0, 0.01):
        q = p0 + d * k
        if Point(q).buffer(0.015).intersects(mu):
            tg = tam_girado(nombre) * np.array([escala[0], escala[1], escala[2]])
            c = q - d * (tg[2] / 2 + 0.012)
            pz, _, _ = poner(nombre, (float(c[0]), float(c[1])), ly + y_cent, (float(-d[0]), float(-d[1])), escala=escala, lv=lv, sala=sala,
                             colgado=True, tag=tag, choca=False, tapa=False)
            if tex:
                pz["tex"] = tex
            COLGADOS.setdefault(lv, []).append((float(c[0]), float(c[1])))
            return pz
    print("  (historia) no hay pared para", nombre, "en", sala)
    return None

def arrimar(nombre, lv, sala, punto, hacia, escala=(1, 1, 1), tag="", choca=None):
    """Pone un mueble de pie con la espalda contra la pared que hay desde `punto` mirando `hacia`."""
    ly = lv_y(lv)
    mu = muros_en(lv, ly + 0.3, ly + 1.6)
    d = np.array(hacia, float)
    d /= np.linalg.norm(d)
    p0 = np.array(punto, float)
    for k in np.arange(0.0, 3.0, 0.01):
        q = p0 + d * k
        if Point(q).buffer(0.015).intersects(mu):
            tg = tam_girado(nombre) * np.array(escala, float)
            c = q - d * (tg[2] / 2 + 0.02)
            pz, hu, alto = poner(nombre, (float(c[0]), float(c[1])), ly, (float(-d[0]), float(-d[1])), escala=escala, lv=lv, sala=sala, tag=tag, choca=choca)
            return pz
    print("  (historia) no hay pared para", nombre, "en", sala)
    return None

def en_suelo(nombre, lv, sala, c, giro, escala=(1, 1, 1), tag="", choca=False):
    pz, hu, alto = poner(nombre, c, lv_y(lv), giro, escala=escala, lv=lv, sala=sala, tag=tag, choca=choca, tapa=False)
    return pz

def historia_muebles():
    # vestíbulo: el reloj de pie, parado (contra la pared este, frente a la escalera)
    arrimar("vintage_grandfather_clock_01", "0", "Vestíbulo y escalera principal", (2.2, 2.6), (1, 0), tag="reloj", choca=True)
    # salón: el retrato familiar, grande, en la pared del vestíbulo
    colgar_en("marco_cuadro", "0", "Salón", (-4.8, 3.0), (1, 0), 1.75, escala=(0.95, 1.27, 1), tag="retrato", tex="gw_retrato_familia")
    # el cuarto de Maya: un jergón en el suelo con su manta, la bandeja con la comida que no tocó, el cubo, una
    # argolla con cadena en la pared y la cámara (lo demás está en su coche)
    S, L = "Dormitorio de invitados", "1"
    en_suelo("jergon", L, S, (10.1, 7.1), 1.57, tag="maya")
    en_suelo("manta", L, S, (9.85, 7.15), 1.4, escala=(0.9, 1, 0.9), tag="maya")
    en_suelo("bandeja", L, S, (8.6, 6.1), 0.4, tag="maya")
    en_suelo("plato_lata", L, S, (8.6, 6.1), 0.9, escala=(0.55, 1, 0.55), tag="maya")
    en_suelo("wooden_bucket_01", L, S, (12.4, 8.5), 0.0, tag="maya")
    colgar_en("argolla", L, S, (11.8, 7.4), (1, 0), 0.45, tag="maya")
    en_suelo("x_tortura_rusted_chain_shackles", L, S, (12.3, 7.6), 2.6, tag="maya")
    # la torre: los dos tableros (las víctimas y Maya)
    colgar_en("marco_cuadro", "2", "Habitación cerrada de la torre", (-11.4, 4.5), (0, -1), 1.45, escala=(1.4, 1.05, 1), tag="fotos", tex="fotos_victimas")
    colgar_en("marco_cuadro", "2", "Habitación cerrada de la torre", (-5.6, 4.5), (0, -1), 1.45, escala=(1.3, 0.98, 1), tag="fotos_ines", tex="gw_fotos_maya")
    # el taller: la sierra sobre la mesa de carnicero y las máscaras en su mesa; en el cuarto de Damian, una en su
    # soporte y dos colgadas
    def sobre(modelo, sala, preferidos, tag, giro=0.0):
        tps = [t for t in TAPAS if t["sala"] == sala]
        tps.sort(key=lambda t: 0 if any(n in t.get("m", "") for n in preferidos) else 1)
        for t in tps:
            c = encima(modelo, t)
            if c:
                poner(modelo, c, t["y"] + 0.002, t["th"] + giro, lv=t["lv"], sala=sala, choca=False, ocupa=False, tapa=False, tag=tag)
                return True
        print("  (historia) sin sitio para", modelo, "en", sala)
        return False
    sobre("g_sierra", "Taller de Damian", ["mesa_carnicero"], "taller", 0.4)
    for mk in ["g_mascara_espantapajaros", "g_mascara_demonio", "g_mascara_espantapajaros"]:
        sobre(mk, "Taller de Damian", ["WoodenTable_03"], "mascaras", rng.uniform(-0.3, 0.3))
    sobre("g_mascara_tela", "Antigua habitación de Damian", ["WoodenTable_03"], "mascaras")
    colgar_en("g_mascara_demonio", "1", "Antigua habitación de Damian", (-10.5, -6.2), (-1, 0), 1.75, tag="mascaras")
    colgar_en("g_mascara_espantapajaros", "1", "Antigua habitación de Damian", (-10.5, -7.3), (-1, 0), 1.7, tag="mascaras")
    # el sello, en el centro de su cámara, con los signos de las guardianas
    pz, _, _ = poner("sello_piedra", (-0.5, -36.6), lv_y("-2"), 0.0, lv="-2", sala="Cámara central del sello", tag="sello", choca=False, tapa=False, ocupa=True)
    pz["tex"] = "simbolo_ritual"
    CORTE.append(["-2", -2.4, -38.5, 1.4, -34.7, -8.05, -6.3])   # el sello de código del plano
    # el cuarto de Damian: los bocetos de la máscara clavados sobre el escritorio
    colgar_en("marco_cuadro", "1", "Antigua habitación de Damian", (-8.2, -3.5), (0, 1), 1.55, escala=(1.1, 0.82, 1), tag="bocetos", tex="gw_bocetos_mascara")

def hsitio(id_, sala, preferidos=(), tam="obj_envelope", punto=None):
    """Un hueco libre sobre un mueble (o, si no hay, en el suelo) para dejar un objeto de la historia."""
    tps = [t for t in TAPAS if t["sala"] == sala]
    if punto is not None:
        tps.sort(key=lambda t: math.dist(t["c"], punto))
    tps.sort(key=lambda t: 0 if any(n in t.get("m", "") for n in preferidos) else 1)
    for t in tps:
        c = encima(tam, t)
        if c:
            HISTORIA["sitios"][id_] = {"p": [round(c[0], 3), round(t["y"] + 0.004, 3), round(c[1], 3)], "r": round(t["th"] + rng.uniform(-0.5, 0.5), 3),
                                       "lv": t["lv"], "sala": sala}
            return
    # en el suelo, junto al centro de la sala
    lv = next(l for (l, n) in SALAS if n == sala)
    P = Polygon(SALAS[(lv, sala)]["p"])
    c = P.representative_point() if punto is None else Point(punto)
    HISTORIA["sitios"][id_] = {"p": [round(c.x, 3), round(lv_y(lv) + 0.005, 3), round(c.y, 3)], "r": round(rng.uniform(-3, 3), 3), "lv": lv, "sala": sala}
    print("  (historia) %s en el suelo de %s" % (id_, sala))

def historia_sitios():
    hsitio("llave de la torre", "Oficina del padre", ["desk"])
    hsitio("documentos del padre", "Oficina del padre", ["desk", "secreter"])
    hsitio("llave del candado", "Taller de Damian", ["Table"])
    hsitio("llave oxidada", "Antigua habitación de Damian", ["desk"])
    hsitio("llave de la contención", "Habitación cerrada", [])
    hsitio("llave del cuarto", "Habitación cerrada de la torre", ["round"])
    hsitio("diario de la madre", "Habitación de los padres", ["side", "Commode", "night"])
    hsitio("registros antiguos", "Biblioteca", ["table", "desk"])
    hsitio("registros del sello", "Archivo", ["table"])
    # la nota de Abel, encima del jergón
    HISTORIA["sitios"]["nota de Abel"] = {"p": [9.7, round(lv_y("1") + 0.16, 3), 7.0], "r": 0.5, "lv": "1", "sala": "Dormitorio de invitados"}

# ------------------------------------------------------------------------------------------------ dibujo
def dibujar(ruta):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    niveles = ["-1", "0", "1", "2"]
    fig, axs = plt.subplots(2, 2, figsize=(26, 22))
    for ax, lv in zip(axs.flat, niveles):
        for (l, n), s in SALAS.items():
            if l != lv:
                continue
            P = Polygon(s["p"])
            ax.fill(*P.exterior.xy, color="#eeeeee", ec="#999999", lw=0.5)
            ax.text(P.centroid.x, P.centroid.y, n, fontsize=6, ha="center", color="#666")
        mu = muros_en(lv, lv_y(lv) + 0.3, lv_y(lv) + 1.6)
        for g in (mu.geoms if hasattr(mu, "geoms") else [mu]):
            ax.fill(*g.exterior.xy, color="#333")
            for hole in g.interiors:
                ax.fill(*hole.xy, color="#f6f6f6")
        for (l, n), s in SALAS.items():
            if l == lv:
                P = Polygon(s["p"])
                ax.text(P.centroid.x, P.centroid.y, n, fontsize=6, ha="center", color="#666")
        for g, top in OCUP.get(lv, []):
            ax.fill(*g.exterior.xy, color="#c96" if top - lv_y(lv) > 1.2 else "#e8c890", ec="#642", lw=0.4, alpha=0.85)
        for p in PIEZAS:
            if p["lv"] == lv:
                ax.plot(p["p"][0], p["p"][2], ".", ms=2, color="#036")
        for l in LUCES:
            if l["lv"] == lv:
                ax.plot(l["p"][0], l["p"][2], "o", ms=9, color="orange", mec="red")
        for v in ventanas_en(lv):
            ax.fill(*v["linea"].exterior.xy, color="#39f")
        for q in COLGADOS.get(lv, []):
            ax.plot(q[0], q[1], "s", ms=3, color="#a0a")
        ax.set_aspect("equal"); ax.set_title("planta " + lv); ax.invert_yaxis()
    plt.tight_layout(); plt.savefig(ruta, dpi=70)

# ------------------------------------------------------------------------------------------------------ main
def main():
    muebles_del_plano()
    montajes()
    historia_muebles()
    instalacion_luces()
    interruptores()
    cuadro_general()
    alfombras()
    cortinas_mov()
    goteras()
    mas_detalle()
    for (lv, sala) in SALAS:
        vestir(lv, sala)
    lamparas_sueltas()
    radio_y_mecedoras()
    historia_sitios()
    vive_aqui()
    cosas_encima()
    rutas_ratas()
    tapas_vida()
    amb = ambientes()
    oc = oclusores()
    tc = techos_camaras()
    V, I = oc["-2"]["v"], oc["-2"]["i"]
    k = len(V) // 3
    oc["-2"] = {"v": V + tc["v"], "i": I + [i + k for i in tc["i"]]}
    out = {"piezas": PIEZAS, "choques": CHOQUES, "luces": LUCES, "sonidos": SONIDOS, "ambiente": amb, "oclusores": oc, "techos": tc,
           "circuitos": CIRCUITOS, "interruptores": INTERRUPTORES, "cuadro": CUADRO, "vida": VIDA, "historia": HISTORIA}
    json.dump(out, open(os.path.join(ENG, "greywood/amueblado.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    if "--sin-recorte" not in OPC:
        recortar_muebles()
    from collections import Counter
    print("piezas %d · choques %d · luces %d (%s) · sonidos %d" % (len(PIEZAS), len(CHOQUES), len(LUCES),
          dict(Counter(l["lv"] for l in LUCES)), len(SONIDOS)))
    print("modelos distintos:", len({p["m"] for p in PIEZAS}))
    print("vida: %s" % {k: len(v) for k, v in VIDA.items()})
    print("circuitos %d (%d encendidos) · interruptores %d · luces eléctricas %d (%d fundidas) · cuadro %s" % (
        len(CIRCUITOS), sum(1 for c in CIRCUITOS.values() if c["on"]), len(INTERRUPTORES), sum(1 for l in LUCES if l.get("circ")),
        sum(1 for l in LUCES if l.get("fundida")), "sí" if CUADRO else "no"))
    if "--plano" in OPC:
        dibujar(OPC["--plano"])

if __name__ == "__main__":
    main()
