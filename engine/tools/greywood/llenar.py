"""Llena la casa de GREYWOOD: estanterías llenas, mesas con sus cosas, baños de verdad, el rastro de quien vive ahí y
del que mata. Uso: python3 tools/greywood/llenar.py <engine> [--plano=<carpeta>] → greywood/lleno.json
Se puede repetir. Las piezas de greywood/hogar/ (hogar.py) las junta greywood/lleno.gd por sala en una malla."""
import sys, os, json, math, random, glob
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from llenar_base import *
import trimesh
E = sys.argv[1]; C = Casa(E); C.prepara(); R = random.Random(86); PI = math.pi
B = {}
for f in glob.glob(E + "/greywood/hogar/*.glb"): B[os.path.basename(f)[:-4]] = trimesh.load(f, force="mesh").bounds
COSAS, CHOQ, MOD, QUITAR, ARRIBA = [], [], [], set(), []
HECHO = {}
BAJO = {}   # lo menudo del suelo, para no encimarlo
def Y(lv): return C.Y[lv]
def med(n, s=1): b = B[n]; s = s if isinstance(s, list) else [s] * 3; return [(b[1][i] - b[0][i]) * s[i] for i in range(3)]
def huella(n, x, z, r, s=1, m=0.0):
    b = B[n]; s = s if isinstance(s, list) else [s] * 3; c, q = math.cos(r), math.sin(r)
    return [(x + c * a * s[0] + q * o * s[2], z - q * a * s[0] + c * o * s[2]) for a, o in ((b[0][0] - m, b[0][2] - m), (b[1][0] + m, b[0][2] - m), (b[1][0] + m, b[1][2] + m), (b[0][0] - m, b[1][2] + m))]
def pon(n, lv, x, z, r=0.0, y=0.0, s=1, choque=None, marca=True, sala=None):
    """Una pieza a mano: y desde el suelo de la planta."""
    sala = sala or C.dentro(lv, x, z); COSAS.append([n, round(x, 4), round(Y(lv) + y, 4), round(z, 4), round(r, 4), s, lv, sala]); HECHO[sala] = HECHO.get(sala, 0) + 1
    t = med(n, s); pol = huella(n, x, z, r, s)
    if y < 1.2 and marca and t[1] + y > 0.1: C.poli(C.oc[lv], pol)
    if y < 0.05: C.poli(BAJO.setdefault(lv, np.zeros_like(C.oc[lv])), pol)
    if choque or (choque is None and y < 0.05 and t[1] > 0.4 and max(t[0], t[2]) > 0.3):
        c = Polygon(pol).centroid; CHOQ.append([round(c.x, 3), round(Y(lv) + y + t[1] / 2, 3), round(c.y, 3), round(max(0.08, t[0] - 0.06), 3), round(t[1], 3), round(max(0.08, t[2] - 0.06), 3), round(r, 4)])
def modelo(m, lv, x, z, r=0.0, y=0.0, s=1, choque=True):
    b = C.geo[m]["b"]; MOD.append({"m": m, "p": [round(x, 4), round(Y(lv) + y, 4), round(z, 4)], "r": round(r, 4), "s": s if isinstance(s, list) else [s] * 3, "lv": lv, "sala": C.dentro(lv, x, z)}); p = MOD[-1]; q = C.caja(p); C.poli(C.oc[lv], q[2])
    if choque: k = p["s"]; c = Polygon(q[2]).centroid; CHOQ.append([round(c.x, 3), round((q[0] + q[1]) / 2, 3), round(c.y, 3), round((b[1][0] - b[0][0]) * k[0] - 0.08, 3), round(q[1] - q[0], 3), round((b[1][2] - b[0][2]) * k[2] - 0.08, 3), round(r, 4)])
def pared(n, lv, x, z, dx, dz, h, sep=0.004, s=1, **k):
    """Contra la pared que se ve desde (x, z) mirando hacia (dx, dz): la espalda de la pieza (Z local = 0) en su cara."""
    px, pz = C.cara(lv, x, z, dx, dz); l = math.hypot(dx, dz); b = B[n]; e = sep - min(0, b[0][2]) * (s if not isinstance(s, list) else s[2]); pon(n, lv, px - dx / l * e, pz - dz / l * e, math.atan2(-dx, -dz), h, s, marca=h < 0.5, sala=C.dentro(lv, x, z), **k); C.colg[lv].append((Polygon(huella(n, px - dx / l * e, pz - dz / l * e, math.atan2(-dx, -dz), s)), Y(lv) + h + b[0][1], Y(lv) + h + b[1][1], -2))
def quita(nombre, lv, x, z):
    for i, p in enumerate(C.a["piezas"]):
        if p["lv"] == lv and p["m"].endswith(nombre) and math.hypot(p["p"][0] - x, p["p"][2] - z) < 0.25:
            QUITAR.add(i); b = C.caja(p)
            m = np.zeros_like(C.oc[lv]); C.poli(m, b[2]); C.oc[lv][(m > 0) & (C.muro[lv] == 0)] = 0; C.colg[lv] = [q for q in C.colg[lv] if q[3] != i]; return
    print("NO ESTABA", nombre, lv, x, z)
# ============================================================ baños (a mano)
def bano_aseo():
    L = "0"
    for q in (("s_inodoro", -6.55, -2.64), ("s_aguamanil", -4.35, -2.66), ("ornate_mirror_01", -4.81, -2.89), ("ornate_mirror_01", -6.56, -2.89), ("wooden_bucket_01", -4.43, -2.12)): quita(q[0], L, q[1], q[2])
    c = (-5.5, -1.6)
    pared("vater", L, -6.5, -1.6, 0, -1, 0, 0.03); pared("lavabo", L, -4.55, -1.6, 0, -1, 0, 0.03); pared("espejo_bano", L, -4.55, -1.6, 0, -1, 1.62); pared("balda_bano", L, -4.55, -1.6, 0, -1, 1.12)
    pon("pelo", L, -4.55, -2.68, 0.4, 0.705, 0.55); pared("papel_higienico", L, -5.5, -2.3, -1, 0, 0.75); pon("escobilla", L, -5.98, -2.76); pon("desatascador", L, -6.86, -2.2); pared("radiador", L, -5.5, -1.45, 1, 0, 0, 0.05); pon("toalla_suelo", L, -5.3, -2.2, 0.7, 0, 0.8); pon("cubo_fregona", L, -6.6, -0.85, 0.4)
    pon("periodicos", L, -6.05, -2.2, 0.3, 0, 0.8); pon("rollo", L, -5.95, -1.85, 0); pared("tuberias", L, -5.5, -0.72, 1, 0, 0, 0.0); pon("alfombrilla", L, -4.75, -1.95, 0.1)
def bano_medio():
    L = "1"; quita("s_aguamanil", L, -5.7, -6.29); quita("ornate_mirror_01", L, -5.89, -6.44)
    pared("lavabo", L, -5, -7.35, -1, 0, 0, 0.03); pared("botiquin", L, -5, -7.35, -1, 0, 1.68); pared("balda_bano", L, -5, -7.35, -1, 0, 1.12); pon("pelo", L, -5.68, -7.35, 1, 0.705, 0.55); pared("vater", L, -5.3, -7, 0, 1, 0, 0.03); pared("papel_higienico", L, -5, -6.45, -1, 0, 0.75); pon("escobilla", L, -5.78, -6.2)
    pared("radiador", L, -5, -7.55, 1, 0, 0, 0.05, s=[0.8, 1, 1]); cortina(L, -5.91, -4.09, -8.02, None, -5.05); pared("ducha", L, -5, -8.52, -1, 0, 0.92); pon("alfombrilla", L, -4.95, -7.72, 0.08); pon("toalla_suelo", L, -4.85, -6.95, 2, 0, 0.7); pared("tuberias", L, -5, -6.2, 1, 0, 0, 0); pon("pelo", L, -4.75, -7.4, 0, 0.004); pon("rollo", L, -4.95, -6.2)
    pass
def cortina(L, x0, x1, z, vuelta, xc, h=2.02):
    pon("barra_ducha", L, x0, z, 0, h, [x1 - x0, 1, 1], False, False)
    if vuelta: pon("barra_ducha", L, x1, z, PI / 2, h, [vuelta, 1, 1], False, False)
    pon("cortina_ducha", L, xc, z, 0, h, 1, False, False)
def bano_padres():
    L = "1"
    for q in (("s_aguamanil", -8.75, 1.66), ("s_inodoro", -12.55, 1.54), ("ornate_mirror_01", -8.44, 1.89), ("wooden_bucket_01", -9.18, 1.72), ("ropa_towel_rail", -12.75, -1.25), ("wooden_bucket_01", -12.63, -0.38)): quita(q[0], L, q[1], q[2])
    pared("lavabo", L, -8.75, 0.5, 0, 1, 0, 0.03); pared("espejo_bano", L, -8.75, 0.5, 0, 1, 1.62); pared("balda_bano", L, -8.75, 0.5, 0, 1, 1.12); pon("pelo", L, -8.75, 1.6, 2, 0.705, 0.55); pared("vater", L, -12.5, 0.5, 0, 1, 0, 0.03); pared("papel_higienico", L, -12, 1.25, -1, 0, 0.75); pon("escobilla", L, -12.05, 1.76)
    cortina(L, -12.82, -11.05, -1.1, 0.78, -11.75); pared("ducha", L, -11.5, -1.5, -1, 0, 0.95); pared("radiador", L, -9.9, 0, 0, -1, 0, 0.05); pared("botiquin", L, -9.4, 0.5, 0, 1, 1.62); pared("tuberias", L, -11.35, 0.5, 0, 1, 0, 0)
    pon("alfombrilla", L, -11.9, -0.72, 0.05); pon("bascula", L, -10.35, 1.5, 0.3 + PI); pon("taburete_bano", L, -10.7, -1.55); pon("sabanas_dobladas", L, -10.7, -1.55, 0.3, 0.472, [0.75, 0.6, 0.8]); pon("toalla_suelo", L, -10.75, -0.35, 0.4); pon("ropa3", L, -9.9, 0.55, 1.1, 0, 0.8); pon("desatascador", L, -12.78, 0.95); pon("pelo", L, -11.6, -0.2, 1, 0.004)
    modelo("zarek/muebles/painted_wooden_shelves", L, -9.35, -1.9, 0.0, 0, [1.3, 1.2, 1]); pared("toalla", L, -12.0, -0.75, -1, 0, 1.45); pon("velas_gastadas", L, -10.85, -1.05, 0.5); pon("velas_gastadas", L, -12.6, 0.55, 2)
def bano_principal():
    L = "1"
    for q in (("s_inodoro", 5.55, -8.64), ("s_aguamanil", 3.34, -4.7), ("ornate_mirror_01", 3.11, -5.19), ("s_cesto_ropa", 5.66, -8.08)): quita(q[0], L, q[1], q[2])
    pared("vater", L, 5.5, -7.5, 0, -1, 0, 0.03); pared("lavabo", L, 4.5, -4.85, -1, 0, 0, 0.03); pared("botiquin", L, 4.5, -4.85, -1, 0, 1.68); pared("balda_bano", L, 4.5, -4.85, -1, 0, 1.12); pon("pelo", L, 3.38, -4.85, 1.3, 0.705, 0.55); pared("lavabo", L, 4.5, -5.6, -1, 0, 0, 0.03); pared("espejo_bano", L, 4.5, -5.6, -1, 0, 1.62)
    cortina(L, 3.1, 4.95, -8.08, 0.8, 4.25); pared("ducha", L, 4.2, -8.5, -1, 0, 0.95); pared("papel_higienico", L, 5.2, -8.3, 1, 0, 0.75); pon("escobilla", L, 5.82, -8.72); pared("radiador", L, 5, -5.35, 1, 0, 0, 0.05); pon("alfombrilla", L, 4.1, -7.72, -0.06); pon("bascula", L, 5.72, -7.55, -0.3); pared("tuberias", L, 5, -4.25, 1, 0, 0, 0)
    pon("taburete_bano", L, 4.15, -4.42); pon("rollo", L, 4.1, -4.4, 0, 0.472); pon("pastillas", L, 4.22, -4.47, 1, 0.472); pon("toalla_suelo", L, 4.5, -5.5, 1); pon("desatascador", L, 5.15, -8.76); pared("toalla", L, 5.2, -7.9, 1, 0, 1.5); pon("pelo", L, 4.7, -7.4, 1, 0.004); pon("cubo_fregona", L, 5.75, -4.7, 2.3); pon("ropa1", L, 5.0, -4.8, 0, 0, 0.75)
# ============================================================ estanterías
def local(p, x, z):
    r = p["r"]; k = p.get("s", 1); k = k if isinstance(k, list) else [k] * 3; c, s = math.cos(r), math.sin(r); return p["p"][0] + c * x * k[0] + s * z * k[2], p["p"][2] - s * x * k[0] + c * z * k[2]
TEMA = {
 "conserva": [("frasco1", 5), ("frasco2", 4), ("frasco3", 5), ("frasco4", 2), ("lata1", 5), ("lata2", 5), ("lata3", 4), ("cuenco", 1), ("botella2", 1), ("cestas", .4)],
 "loza": [("platos", 5), ("cuenco", 4), ("taza", 6), ("vaso_solo", 3), ("frasco3", 1), ("olla", 1.4), ("cestas", .6), ("botella1", 1)],
 "libro": [("libros1", 5), ("libros2", 4), ("libros3", 3), ("libros_tumbados", 2), ("velas_gastadas", .4), ("frasco4", .15)],
 "papel": [("carton2", 2), ("libros1", 3), ("libros2", 2), ("periodicos", 2.4), ("libros_tumbados", 2), ("revistas", 1), ("cartas_correo", 1)],
 "taller": [("frasco4", 2), ("lata2", 3), ("lata_abierta", 2), ("botella3", 2), ("botella4", 2), ("cuerda_rollo", .8), ("carton2", 1.2), ("trapo", 1), ("frasco2", 2), ("velas_gastadas", .6)],
 "sotano": [("frasco1", 4), ("frasco2", 5), ("frasco4", 4), ("lata1", 3), ("lata3", 3), ("botella1", 2), ("botella2", 3), ("carton2", 2.2), ("cuerda_rollo", .5), ("periodicos", 1), ("trapo", .7), ("ropa1", .6)],
 "ropa": [("sabanas_dobladas", 5), ("ropa1", 1.4), ("cestas", .7), ("carton2", 1)],
 "bano": [("sabanas_dobladas", 1.6), ("botella4", 4), ("pastillas", 2), ("rollo", 3), ("frasco3", 1), ("jabon", 1.4), ("toalla_suelo", .5)],
 "nino": [("libros2", 3), ("libros_tumbados", 2), ("frasco4", 1), ("carton2", 1), ("velas_gastadas", 1), ("lata3", 1), ("revistas", 1), ("fotos", 1)]}
def elige(t, n=0): q = TEMA[t]; return R.choices([a for a, _ in q], [b for _, b in q])[0]
def llena_nivel(p, y, x0, x1, zc, prof, libre, tema, dens, zf):
    """Una balda: de izquierda a derecha. zf = hacia dónde mira el mueble (1 = +Z local)."""
    k = p.get("s", 1); k = k if isinstance(k, list) else [k] * 3; oc = []; Yl = p["p"][1] + y * k[1]
    for q in C.a["piezas"]:
        if q is not p and q["lv"] == p["lv"] and abs(q["p"][1] - Yl) < 0.12 and math.hypot(q["p"][0] - p["p"][0], q["p"][2] - p["p"][2]) < 1.3:
            c, s = math.cos(-p["r"]), math.sin(-p["r"]); dx, dz = q["p"][0] - p["p"][0], q["p"][2] - p["p"][2]; lx, lz = (c * dx + s * dz) / k[0], (-s * dx + c * dz) / k[2]; b = C.caja(q)
            if b: w = max(math.dist(b[2][0], b[2][1]), math.dist(b[2][1], b[2][2])) / 2 / k[0]; oc.append((lx - w, lx + w))
    x = x0; ult = None; rep = 0; fallos = 0
    while x < x1 - 0.05 and fallos < 12:
        if rep <= 0 or ult is None: ult = elige(tema); rep = R.choice([1, 2, 3, 4]) if ult.startswith(("frasco", "lata", "botella", "taza", "vaso", "rollo")) else 1
        n = ult; rep -= 1; w, h, d = med(n); w /= k[0]; esc = 1.0
        if h > libre * k[1] - 0.015: esc = (libre * k[1] - 0.015) / h
        if d * esc > prof * k[2] + 0.02: esc = min(esc, (prof * k[2] + 0.02) / d)
        if esc < 0.62: ult = None; fallos += 1; continue
        w *= esc
        if x + w > x1 + 0.005: ult = None; fallos += 1; continue
        if any(x < b and x + w > a for a, b in oc): x = max(b for a, b in oc if x < b and x + w > a) + 0.01; continue
        if R.random() < dens:
            b = B[n]; cx = x + w / 2 - (b[0][0] + b[1][0]) / 2 * esc / k[0]; hueco = max(0, prof * k[2] - d * esc); gi = R.uniform(-0.25, 0.25) if n.startswith(("frasco", "lata", "botella", "taza")) else (0 if n.startswith("libros") and n != "libros_tumbados" else R.uniform(-0.04, 0.04)); zl = zc + zf * (prof / 2 - (d * esc) / 2 / k[2] - R.uniform(0.1, 0.5) * hueco / k[2]) - (b[0][2] + b[1][2]) / 2 * esc / k[2]
            X, Z = local(p, cx, zl); COSAS.append([n, round(X, 4), round(Yl + 0.002, 4), round(Z, 4), round(p["r"] + gi, 4), round(esc, 3), p["lv"], p["sala"]]); HECHO[p["sala"]] = HECHO.get(p["sala"], 0) + 1
        fallos = 0; x += w + (0.004 if n.startswith("libros") else R.uniform(0.006, 0.045)) / k[0]
        if R.random() < 0.07: x += R.uniform(0.05, 0.16) / k[0]
def tema_de(sala, m):
    for a, t in (("Despensa", "conserva"), ("Cocina", "loza"), ("Antecocina", "loza"), ("Comedor", "loza"), ("Biblioteca", "libro"), ("Oficina", "libro"), ("Archivo", "papel"), ("Pasillo trasero", "libro"), ("Taller", "taller"), ("Almacén", "sotano"), ("Almacenes", "papel"), ("Ropero", "ropa"), ("Vestidor", "ropa"), ("Guardarropa", "ropa"), ("Lavadero", "ropa"), ("Baño", "bano"), ("Antigua", "nino"), ("mantenimiento", "taller")):
        if a in sala: return t
    return "papel"
EST = {"Shelf_01": 1, "wooden_bookshelf_worn": 1, "painted_wooden_shelves": 1, "coci_old_kitchen_shelf": 1, "painted_wooden_cabinet_02": 1, "drawer_cabinet": 1}
def estanterias():
    for p in C.a["piezas"] + MOD:
        m = p["m"].split("/")[-1]
        if m not in EST or p["lv"] not in C.Y: continue
        ni = C.geo[p["m"]]["n"]; t = tema_de(p["sala"], m); k = p.get("s", 1); k = k if isinstance(k, list) else [k] * 3
        if m == "painted_wooden_cabinet_02": ni = [[1.166, -0.44, -0.285, 0.44, 0.0], [1.579, -0.44, -0.285, 0.44, -0.01], [1.893, -0.44, -0.285, 0.44, -0.01], [2.188, -0.44, -0.285, 0.44, -0.01]]; techo = 2.43
        elif m == "drawer_cabinet": ni = [[1.103, -0.5, -0.2, 0.5, 0.2], [1.432, -0.5, -0.2, 0.5, 0.2], [1.736, -0.5, -0.2, 0.5, 0.2]]; techo = 2.05
        elif m == "wooden_bookshelf_worn": ni = [[q[0], -0.6, -0.24, 0.6, 0.24] for q in ni[1:]]; techo = 2.35
        elif m == "coci_old_kitchen_shelf": ni = [[0.039, -0.57, -0.17, 0.57, 0.17]]; techo = 0.36
        elif m == "Shelf_01": techo = 2.34
        else: techo = 1.0
        for i, q in enumerate(ni):
            sig = ni[i + 1][0] - 0.03 if i + 1 < len(ni) else techo
            cima = m in ("Shelf_01", "wooden_bookshelf_worn") and i == len(ni) - 1
            llena_nivel(p, q[0], q[1] + 0.01, q[3] - 0.01, (q[2] + q[4]) / 2, q[4] - q[2], sig - q[0], ("papel" if t in ("libro", "papel", "nino") else t), 0.55, 1) if cima else llena_nivel(p, q[0], q[1] + 0.01, q[3] - 0.01, (q[2] + q[4]) / 2, q[4] - q[2], sig - q[0], t, 0.93 if m != "drawer_cabinet" else 0.7, 1)
# ============================================================ encima de los muebles
SOBRE = [("Cocina", ["platos_sucios", "botella1", "taza", "sarten", "lata_abierta", "cuenco", "trapo", "carton_huevos", "botella_tumbada", "cartas_correo", "plato_comido"]), ("Antecocina", ["platos_sucios", "vaso_solo", "platos", "frasco1", "trapo", "botella2", "cuenco"]), ("Despensa", ["frasco2", "lata1", "cestas"]), ("Comedor", ["plato_comido", "botella1", "botella_tumbada", "velas_gastadas", "platos", "vaso_solo", "cartas_correo"]), ("Salón", ["cenicero", "botella1", "vaso_solo", "revistas", "periodico", "fotos", "velas_gastadas", "taza"]),
 ("Biblioteca", ["libros_tumbados", "libro_abierto", "velas_gastadas", "carta_abierta", "taza", "cenicero"]), ("Oficina", ["cartas_correo", "cenicero", "libro_abierto", "carta_abierta", "vaso_solo", "botella1"]), ("Vestíbulo", ["cartas_correo", "velas_gastadas", "periodico", "fotos"]), ("Pasillo trasero", ["cartas_correo", "trapo"]), ("padres", ["cepillo_pelo", "pastillas", "vaso_solo", "velas_gastadas", "fotos", "carta_abierta", "botella4"]), ("Antigua", ["velas_gastadas", "fotos", "revistas", "taza", "pastillas"]), ("Dormitorio", ["pastillas", "vaso_solo", "revistas", "velas_gastadas", "cepillo_pelo", "botella4", "cenicero", "fotos"]),
 ("Pasillo de la segunda", ["velas_gastadas", "fotos", "cartas_correo", "taza"]), ("Pasillo este", ["fotos", "velas_gastadas"]), ("Archivo", ["periodicos", "libro_abierto", "taza", "cenicero", "carta_abierta", "velas_gastadas"]), ("Buhardilla", ["fotos", "velas_gastadas", "libros_tumbados"]), ("Almacenes", ["lata3", "trapo", "periodico"]), ("torre", ["velas_gastadas", "fotos", "carta_abierta"]), ("Taller", ["trapo", "lata_abierta", "botella3", "cenicero", "taza"]), ("Almacén", ["trapo", "lata_abierta", "botella2", "velas_gastadas"]), ("Ropero", ["sabanas_dobladas", "trapo"]), ("Lavadero", ["sabanas_dobladas", "jabon", "trapo"])]
MESAS = ("dining_table", "WoodenTable", "vict_table", "painted_wooden_table", "escritorio", "antique_desk", "side_table", "Nightstand", "nightstand", "round_wooden_table", "small_wooden_table", "CoffeeTable", "gothic_coffee", "coffee_table", "s_comoda", "GothicCommode", "painted_wooden_cabinet", "ClassicConsole", "vintage_wooden_drawer", "s_tocador", "gas_stove", "wooden_crate_02", "s_baul", "mesa_carnicero", "painted_wooden_bench", "s_estufa")
def encima():
    for p in C.a["piezas"] + MOD:
        m = p["m"].split("/")[-1]
        if not m.startswith(MESAS) and not any(k in m for k in MESAS) or m == "painted_wooden_cabinet_02" or p["lv"] not in C.Y: continue
        ni = C.geo.get(p["m"], {}).get("n", []); k = p.get("s", 1); k = k if isinstance(k, list) else [k] * 3
        ni = [q for q in ni if (q[3] - q[1]) * k[0] > 0.3 and (q[4] - q[2]) * k[2] > 0.2]
        if not ni: continue
        q = ni[-1]
        if m == "s_tocador" or "bench" in m: q = ni[0] if m == "s_tocador" else ni[-1]
        Yl = p["p"][1] + q[0] * k[1]; h = Yl - Y(p["lv"])
        if not 0.25 < h < 1.35: continue
        cat = next((c for a, c in SOBRE if a in p["sala"]), None)
        if not cat: continue
        tapa = [local(p, a, b) for a, b in ((q[1], q[2]), (q[3], q[2]), (q[3], q[4]), (q[1], q[4]))]; T = Polygon(tapa).buffer(-0.015); oc = [Polygon(b[2]).buffer(0.01) for r in C.a["piezas"] if r is not p and r["lv"] == p["lv"] and abs(r["p"][1] - Yl) < 0.2 and (b := C.caja(r))] + [Polygon(huella(c[0], c[1], c[3], c[4], c[5], 0.01)) for c in COSAS if c[6] == p["lv"] and abs(c[2] - Yl) < 0.12]
        ar = T.area; n = max(1, min(11, int(ar / (0.1 if any(a in p["sala"] for a in ("ocina", "Taller", "Comedor")) else 0.13) + 0.6))); hechas = 0; usados = set()
        for it in range(90):
            if hechas >= n: break
            c = R.choice(cat)
            if c in usados and len(usados) < len(cat) - 1: continue
            u, v = R.random(), R.random(); x, z = local(p, q[1] + (q[3] - q[1]) * u, q[2] + (q[4] - q[2]) * v); r = p["r"] + R.uniform(-0.8, 0.8); H = Polygon(huella(c, x, z, r, 1, 0.005))
            if not T.contains(H) or any(H.intersects(o) for o in oc): continue
            pon(c, p["lv"], x, z, r, Yl - Y(p["lv"]) + 0.002, 1, False, False, p["sala"]); ARRIBA.append([round(x, 2), round(Yl, 2), round(z, 2), round(max(med(c)[0], med(c)[2]) / 2 + 0.05, 2)]); oc.append(H); usados.add(c); hechas += 1
# ============================================================ por el suelo: contra las paredes, sin cerrar el paso
def camino_libre(lv, extra=None, d=0.36):
    o = (C.oc[lv] > 0).astype(np.uint8)
    if extra is not None: cv2.fillPoly(o, [np.array([C.pix(*q) for q in extra], np.int32)], 1)
    dist = cv2.distanceTransform(1 - o, cv2.DIST_L2, 5) * C.P; return cv2.connectedComponents((dist > d).astype(np.uint8))
def claves(lv, sala):
    """Puntos de la sala a los que se tiene que poder llegar: sus puertas y lo que se usa."""
    r = [(q["m"][0] + s * q["n"][0] * 0.62, q["m"][1] + s * q["n"][1] * 0.62) for q in C.pu if q["lv"] == lv for s in (1, -1)]
    r = [q for q in r if C.dentro(lv, *q) == sala]; p = np.array(C.salas[(lv, sala)]); return r, p
def cabe(n, lv, x, z, r, s, sala, base, ps):
    pol = huella(n, x, z, r, s, 0.02); m = np.zeros_like(C.oc[lv]); C.poli(m, pol)
    if (C.oc[lv][m > 0] > 0).any() or (C.paso[lv][m > 0] > 0).any() or (lv in BAJO and (BAJO[lv][m > 0] > 0).any()) or any(C.dentro(lv, *q) != sala for q in huella(n, x, z, r, s, -0.03)): return False
    if med(n, s)[1] < 0.12: return True
    num, l = camino_libre(lv, pol); ids = {l[C.pix(*q)[1], C.pix(*q)[0]] for q in ps}
    return len(ids - {0}) <= base
def suelo(lv, sala, cat, cuantas, s=1, junto=True):
    """Reparte cosas de cat contra las paredes (o en un rincón libre) de una sala."""
    ps, pl = claves(lv, sala); num, l = camino_libre(lv); base = len({l[C.pix(*q)[1], C.pix(*q)[0]] for q in ps} - {0}); lados = [(pl[i], pl[(i + 1) % len(pl)]) for i in range(len(pl)) if math.dist(pl[i], pl[(i + 1) % len(pl)]) > 0.6]; L = [math.dist(a, b) for a, b in lados]; c = Polygon(pl).representative_point(); A = Polygon(pl).exterior.is_ccw; hechas = 0; pend = [R.choice(cat) for _ in range(cuantas)]
    for n in pend:
        for it in range(60):
            a, b = R.choices(lados, L)[0]; u = R.random(); x, z = a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u; d = math.dist(a, b); nx, nz = -(b[1] - a[1]) / d, (b[0] - a[0]) / d
            if not Polygon(pl).contains(Point(x + nx * 0.2, z + nz * 0.2)): nx, nz = -nx, -nz
            r = math.atan2(nx, nz); px, pz = C.cara(lv, x + nx * 0.9, z + nz * 0.9, -nx, -nz)
            if math.hypot(px - x, pz - z) > 0.6: continue
            sep = 0.05 - B[n][0][2] * s + (0 if junto and R.random() < 0.75 else R.uniform(0.1, 0.6)); gi = R.uniform(-0.12, 0.12) if n not in ("lena", "bicicleta") else 0
            if n.startswith(("ropa", "bolsa", "papeles", "botella", "toalla")): gi = R.random() * 6.28; sep = 0.06 + max(abs(B[n][0][2]), abs(B[n][1][2]), abs(B[n][0][0]), abs(B[n][1][0])) * s + (0 if n[0] == "b" else R.uniform(0, 0.9))
            x, z = px + nx * sep, pz + nz * sep
            if cabe(n, lv, x, z, r + gi, s, sala, base, ps): pon(n, lv, x, z, r + gi, 0, s); hechas += 1; break
    return hechas
def centro(lv, sala, cat, cuantas):
    """Cosas en mitad de la sala, dejando siempre pasar entre ellas."""
    ps, pl = claves(lv, sala); num, l = camino_libre(lv); base = len({l[C.pix(*q)[1], C.pix(*q)[0]] for q in ps} - {0}); G = Polygon(pl).buffer(-1.0); hechas = 0
    if G.is_empty: return 0
    a, b, c, d = G.bounds
    for i in range(cuantas):
        n = cat[i % len(cat)]
        for it in range(60):
            x, z, r = R.uniform(a, c), R.uniform(b, d), R.random() * 6.28
            if G.contains(Point(x, z)) and cabe(n, lv, x, z, r, 1, sala, base, ps): pon(n, lv, x, z, r); hechas += 1; break
    return hechas
def libre(m, lv, x, z, r=0.0, s=1, y=0.0):
    """Un mueble en mitad de la sala, solo si no pisa nada ni un paso."""
    k = s if isinstance(s, list) else [s] * 3; pol = C.caja({"m": m, "p": [x, 0, z], "r": r, "s": k})[2]; q = np.zeros_like(C.oc[lv]); C.poli(q, pol)
    if (C.oc[lv][q > 0] > 0).any() or (C.paso[lv][q > 0] > 0).any(): print("NO CABE", m, lv, x, z); return False
    modelo(m, lv, x, z, r, y, s); return True
def grupos():
    M, O = "zarek/muebles/", "zarek/objetos/"
    if libre(M + "round_wooden_table_02", "1", 7.0, 5.7, 0.3, [1.15, 1, 1.15]): libre(M + "painted_wooden_chair_01", "1", 6.95, 6.65, PI - 0.2); libre(M + "painted_wooden_chair_01", "1", 6.1, 5.4, 1.4)
    libre(M + "Ottoman_01", "1", 9.6, -6.6, 0.5); libre(O + "coti_willoughsby_sewing_machine", "1", 8.6, -3.9, 0.35); libre(M + "painted_wooden_stool", "1", 8.95, -3.05, 0.2)
    if libre(M + "ArmChair_01", "0", -6.3, -6.7, -2.0): libre(M + "small_wooden_table_01", "0", -6.6, -5.75, -0.3, [0.8, 1.1, 1])
    libre(M + "ArmChair_01", "0", -11.6, -8.0 + 0.9, 1.1)
    if libre(M + "spinning_wheel_01", "1", -7.7, 6.6, 0.8): libre(M + "painted_wooden_stool", "1", -7.0, 7.1, 0.2)
    libre(O + "jugu_dollhouse", "1", -10.2, -5.6, 0.6); libre(O + "x_tortura_medieval_asset_19__cage", "-1", 8.6, 4.6, 0.4)
    libre(O + "ropa_mannequin_1900s_m_size", "2", -8.4, -6.0, 0.8); libre(O + "ropa_mannequin_1900s_m_size", "2", 6.3, -4.6, 2.0) or libre(O + "ropa_mannequin_1900s_m_size", "2", 5.2, -6.6, 2.0)
    libre(M + "round_wooden_table_01", "2", 10.4, 2.6, 0, 0.9)
def apila(lv, sala, n=2):
    """Otra caja encima de algunas cajas cerradas."""
    for c in [c for c in COSAS if c[7] == sala and c[0] in ("carton1", "carton3") and abs(c[2] - Y(lv)) < 0.05][:n]: pon("carton2" if R.random() < 0.6 else "carton1", lv, c[1] + R.uniform(-0.03, 0.03), c[3] + R.uniform(-0.03, 0.03), c[4] + R.uniform(-0.25, 0.25), med(c[0], c[5])[1] + 0.003, 0.9, True, False, sala)
def muro(lv, sala, cat, cuantas, h):
    """Cuelga cosas donde la pared está limpia (sin ventanas, puertas, cuadros ni muebles altos)."""
    pl = np.array(C.salas[(lv, sala)]); lados = [(pl[i], pl[(i + 1) % len(pl)]) for i in range(len(pl)) if math.dist(pl[i], pl[(i + 1) % len(pl)]) > 1]; hechas = 0
    for n in [cat[i % len(cat)] for i in range(cuantas)]:
        for it in range(80):
            a, b = R.choices(lados, [math.dist(*q) for q in lados])[0]; u = R.random(); x, z = a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u; d = math.dist(a, b); nx, nz = -(b[1] - a[1]) / d, (b[0] - a[0]) / d
            if not Polygon(pl).contains(Point(x + nx * 0.2, z + nz * 0.2)): nx, nz = -nx, -nz
            px, pz = C.cara(lv, x + nx * 0.7, z + nz * 0.7, -nx, -nz); w = med(n)[0] / 2 + 0.08
            if math.hypot(px - x, pz - z) > 0.4: continue
            H = Polygon([(px - nz * w, pz + nx * w), (px + nz * w, pz - nx * w), (px + nz * w + nx * 0.3, pz - nx * w + nz * 0.3), (px - nz * w + nx * 0.3, pz + nx * w + nz * 0.3)]); y0, y1 = Y(lv) + h + B[n][0][1], Y(lv) + h + B[n][1][1]
            if any(H.intersects(q[0]) and q[1] < y1 + 0.04 and q[2] > y0 - 0.04 for q in C.colg[lv]): continue
            if any(H.distance(Point(w2["c"][0], w2["c"][2])) < w2["w"] / 2 + 0.28 for w2 in C.ve if w2["lv"] == lv) or any(H.distance(Point(*q["m"])) < q["w"] / 2 + 0.22 for q in C.pu if q["lv"] == lv): continue
            if any(q["lv"] == lv and H.distance(Point(*q["a"])) < q["w"] / 2 + 0.2 for q in C.d["puertas"]) or GW_reservado(lv, px + nx * 0.3, y0, pz + nz * 0.3): continue
            # las dos esquinas también tienen pared detrás
            if any(math.hypot(*(np.array(C.cara(lv, px + s * nz * w + nx * 0.4, pz - s * nx * w + nz * 0.4, -nx, -nz)) - (px + s * nz * w, pz - s * nx * w))) > 0.03 for s in (-1, 1)): continue
            pared(n, lv, px + nx * 0.7, pz + nz * 0.7, -nx, -nz, h, 0.006 if n.startswith(("pared", "calend")) else 0.004); hechas += 1; break
    return hechas
def GW_reservado(lv, x, y, z): i, j = C.pix(x, z); return "scalera" in C.dentro(lv, x, z) and C.paso[lv][j, i] > 0 and x < -1.7 or (lv == "2" and z < -7 and x < 1.2 and x > -4) or (lv == "1" and z < -6.9 and -4 < x < 3)
# ============================================================ grupos a mano
def camas():
    for p in C.a["piezas"]:
        m = p["m"].split("/")[-1]; k = p.get("s", 1); k = k if isinstance(k, list) else [k] * 3
        if m == "old_bed_frame": n = "cama_deshecha"; x, z = local(p, 0.0, 0.03); pon(n, p["lv"], x, z, p["r"], 0.46 * k[1], [round(k[0] * 0.8 / 1.4, 3), 1, round(k[2] * 1.86 / 1.88, 3)], False, False, p["sala"])
        if m == "GothicBed_01": x, z = local(p, 0.04, 0.25); pon("cama_manta", p["lv"], x, z, p["r"], 0.45 * k[1], [round(k[0] * 0.98, 3), 1, 1.1], False, False, p["sala"]); x, z = local(p, -0.2, 0.45); pon("ropa1", p["lv"], x, z, 1.0, 0.5 * k[1], 0.8, False, False, p["sala"])
def salon():
    L = "0"; M = "zarek/muebles/"; O = "zarek/objetos/"
    # el rincón de la tele, donde pasa las noches: butaca hundida, mesita con la partida de cartas, cenicero y botellas
    modelo(M + "CoffeeTable_01", L, -10.9, 6.6, 0.12, 0, [0.85, 0.95, 0.8]); modelo(M + "ArmChair_01", L, -11.0, 7.95, PI - 0.15)
    modelo(O + "d_tele_patas", L, -11.1, 4.3, 0.08, 0, 0.92)
    y = 0.522 * 0.95 + 0.003; pon("naipes", L, -11.05, 6.55, 0.3, y, 1, False, False); pon("cenicero", L, -10.5, 6.75, 0, y, 1, False, False); pon("botella1", L, -10.45, 6.45, 0, y, 1, False, False); pon("vaso_solo", L, -10.62, 6.35, 0, y, 1, False, False); pon("vaso_solo", L, -11.38, 6.85, 0, y, 1, False, False)
    pon("botella2", L, -11.75, 7.75); pon("botella_tumbada", L, -10.2, 7.3, 1.2); pon("botella3", L, -11.62, 8.15); pon("plato_comido", L, -10.35, 7.85, 1); pon("periodico", L, -11.7, 7.2, 0.5); pon("revistas", L, -10.0, 6.1, 0.8)
    x, z = local(next(p for p in C.a["piezas"] if p["m"].endswith("painted_wooden_sofa")), 0.75, 0.0); pon("ropa3", L, x - 0.05, z, 0.4, 0.62 * 0.85, 0.75, False, False); x, z = local(next(p for p in C.a["piezas"] if p["m"].endswith("painted_wooden_sofa")), -0.6, 0.05); pon("trapo", L, x, z, 1.0, 0.62 * 0.85, 1.1, False, False)
def comedor():
    L = "0"
def cocina():
    L = "0"; f = next(p for p in C.a["piezas"] if p["m"].endswith("s_fregadero_piedra") and p["sala"] == "Cocina"); y = 0.37
    for n, a, b, h, r in (("platos_sucios", -0.42, 0.02, y, 0.3), ("platos_sucios", 0.25, 0.1, y, 2), ("sarten", 0.1, -0.12, y + 0.12, 1.1), ("olla", 0.48, 0.0, y, 0.6), ("cuenco", -0.12, -0.18, y, 0)): x, z = local(f, a, b); pon(n, L, x, z, r, h, 0.95, False, False)
    e = next(p for p in C.a["piezas"] if p["m"].endswith("s_estufa")); x, z = local(e, 0, 0.02); pon("olla", L, x, z, 0.8, 0.953, 1, False, False)
    g = next(p for p in C.a["piezas"] if p["m"].endswith("coci_old_gas_stove_and_oven")); x, z = local(g, 0.13, 0.0); pon("olla", L, x, z, 2.4, 0.715, 1, False, False)
    pon("basura", L, 6.5, -5.72); pon("bolsa1", L, 12.4, -1.75, 0.4); pon("botella2", L, 8.6, -1.5); pon("botella3", L, 8.75, -1.45); pon("botella2", L, 8.72, -1.68)
    K = "zarek/objetos/coci_old_kitchen_shelf"
    for x, z, dx, dz, h in ((11.5, -5.0, 1, 0, 1.55), (11.5, -5.0, 1, 0, 1.95), (7.35, -3, 0, 1, 1.62), (7.35, -3, 0, 1, 2.02), (8, -3.75, -1, 0, 9), (7.0, -7, 0, -1, 1.75)):
        if h > 5: continue
        a, b = C.cara(L, x, z, dx, dz); l = 0.2; modelo(K, L, a - dx * l, b - dz * l, math.atan2(-dx, -dz), h, 1, False)
    pared("cacerolas", L, 8.0, -5.55, -1, 0, 2.05); pared("cacerolas", L, 9.4 + 1.5, -3, 0, 1, 2.0)
def lavadero():
    L = "0"
    for z, r in ((-13.3, 0), (-12.0, PI), (-10.7, 0)): pon("tendedero", L, 9.0, z, r, 2.22, [1.98, 1, 1], False, False)
def sotano():
    L = "-1"
    for x, z in ((8.2, 8.62), (9.0, 8.6)): pass
    # las cosas de las víctimas, en cajas con su nombre, junto a la zona de contención
    for i, x in enumerate((5.4, 6.0, 6.6, 7.2, 7.8)): pon("carton2" if i % 2 else "carton1", L, x, 8.55, PI + R.uniform(-0.1, 0.1)); pon("carton2", L, x + 0.02, 8.55, PI + R.uniform(-0.15, 0.15), med("carton2" if i % 2 else "carton1")[1] + 0.003, 0.95, True, False) if i != 2 else None
    pon("carton_abierto", L, 8.6, 8.45, PI - 0.2); pon("lena", L, -11.0, 1.45, 0); pon("lena", L, -9.85, 1.45, 0); pon("lena", L, -10.4, 1.45, 0.02, 0.52, 0.95, True, False)
def tercera():
    L = "2"; pon("mueble_tapado1", L, 10.6, 0.2, 0.2); pon("mueble_tapado2", L, 9.4, 7.6, 2.2)
def nursery():
    pass
if __name__ == "__main__":
    bano_aseo(); bano_medio(); bano_padres(); bano_principal(); salon(); cocina(); lavadero(); sotano(); tercera(); camas(); grupos(); estanterias(); encima()
    # planta, sala, [grandes], n, [menudas], n, [colgadas], n, altura
    PLAN = [("0", "Vestíbulo y escalera principal", ["carton1", "carton3", "carton2", "periodicos", "bicicleta"], 6, ["papeles_suelo", "cartas_correo", "botella_tumbada"], 4, [("abrigo", 3, 1.75), ("fotos_p", 0, 0)]),
     ("0", "Pasillo trasero", ["bolsa1", "bolsa2", "carton1"], 4, ["papeles_suelo", "trapo"], 2, [("abrigo", 3, 1.75), ("cinturones", 1, 1.7)]), ("0", "Salón", ["periodicos", "carton1", "libros_tumbados", "periodicos"], 5, ["revistas", "botella_tumbada", "taza", "ropa1", "papeles_suelo", "botella2"], 8, []),
     ("0", "Guardarropa", ["carton1", "bolsa1", "carton_abierto"], 3, ["ropa2", "ropa1"], 2, [("abrigo", 3, 1.75)]), ("0", "Oficina del padre", ["carton1", "carton2", "libros_tumbados", "periodicos"], 5, ["papeles_suelo", "libro_abierto"], 4, [("calendario", 1, 1.55)]), ("0", "Biblioteca", ["libros_tumbados", "libros_tumbados", "carton2", "mueble_tapado2", "periodicos"], 9, ["libro_abierto", "papeles_suelo", "libros_tumbados"], 6, []),
     ("0", "Comedor", ["carton1", "mueble_tapado2", "bolsa1"], 4, ["botella_tumbada", "trapo", "papeles_suelo", "botella2"], 5, []), ("0", "Antecocina", ["caja_madera", "basura", "bolsa1", "bolsa2"], 5, ["botella2", "trapo", "botella_tumbada", "lata_abierta"], 6, [("cinturones", 1, 1.7), ("calendario", 1, 1.55)]),
     ("0", "Cocina", ["bolsa1", "bolsa2", "caja_madera", "cubo_fregona"], 4, ["lata_abierta", "trapo", "botella_tumbada", "papeles_suelo"], 6, [("pared_listas", 1, 1.55), ("calendario", 1, 1.55), ("cinturones", 1, 1.75)]), ("0", "Despensa", ["caja_madera", "caja_madera", "cestas"], 3, ["lata1", "trampas"], 3, []), ("0", "Acceso al sótano", ["bolsa2", "carton1"], 2, ["trapo"], 1, [("cinturones", 1, 1.7)]),
     ("0", "Lavadero", ["cestas", "bolsa1", "cubo_fregona", "caja_madera"], 4, ["ropa2", "ropa1", "ropa3", "toalla_suelo"], 6, []),
     ("1", "Pasillo de la segunda planta", ["carton1", "carton3", "mueble_tapado2", "libros_tumbados", "periodicos", "carton_abierto"], 8, ["papeles_suelo", "velas_gastadas", "trapo", "ropa1", "botella_tumbada"], 7, []), ("1", "Habitación de los padres", ["mueble_tapado2", "carton1", "libros_tumbados"], 4, ["velas_gastadas", "ropa3", "ropa1", "pelo", "cepillo_pelo", "papeles_suelo", "fotos"], 11, []),
     ("1", "Vestidor", ["carton1", "carton2", "carton_abierto"], 3, ["ropa2", "ropa3", "ropa1"], 4, []), ("1", "Antigua habitación de Damian", ["carton_abierto", "libros_tumbados", "revistas", "bolsa1"], 5, ["ropa1", "papeles_suelo", "lata_abierta", "plato_comido", "botella3", "velas_gastadas", "ropa3"], 9, [("pared_carteles", 1, 1.6), ("pared_listas", 1, 1.55)]),
     ("1", "Pasillo este", ["carton1", "carton3", "carton2", "mueble_tapado2"], 5, ["papeles_suelo", "trapo", "fotos"], 4, []), ("1", "Dormitorio de invitados", ["carton1", "mueble_tapado2", "bolsa1", "mueble_tapado3"], 5, ["ropa1", "ropa3", "papeles_suelo", "botella_tumbada", "plato_comido", "vaso_solo"], 9, []), ("1", "Dormitorio", ["carton_abierto", "carton1", "libros_tumbados", "mueble_tapado2"], 5, ["ropa2", "ropa1", "ropa3", "revistas", "botella_tumbada", "vaso_solo", "papeles_suelo"], 10, []), ("1", "Ropero", ["carton1", "carton2"], 2, ["ropa2", "ropa1"], 2, []),
     ("2", "Pasillo de la tercera planta", ["carton1", "carton3", "mueble_tapado2", "caja_madera", "periodicos", "mueble_tapado3"], 8, ["papeles_suelo", "trapo", "velas_gastadas"], 4, []), ("2", "Buhardilla", ["mueble_tapado1", "mueble_tapado2", "mueble_tapado3", "carton1", "carton3", "carton_abierto", "bicicleta", "caja_madera", "libros_tumbados"], 15, ["papeles_suelo", "fotos", "ropa1", "libro_abierto"], 7, []),
     ("2", "Habitación cerrada de la torre", ["libros_tumbados", "carton2", "periodicos"], 5, ["velas_gastadas", "papeles_suelo", "libro_abierto", "velas_gastadas"], 10, [("pared_carteles", 1, 1.6)]), ("2", "Archivo", ["carton1", "carton2", "periodicos", "libros_tumbados", "carton_abierto", "carton3"], 11, ["papeles_suelo", "libro_abierto", "papeles_suelo"], 7, [("pared_listas", 1, 1.55)]),
     ("2", "Zona de mantenimiento", ["caja_madera", "carton3", "rueda", "bolsa2", "cubo_fregona", "lena"], 10, ["cuerda_rollo", "lata_abierta", "trapo", "botella3"], 7, [("panel_herramientas", 1, 1.55), ("cinturones", 1, 1.65)]), ("2", "Almacenes", ["carton1", "carton3", "caja_madera", "mueble_tapado3", "carton_abierto", "mueble_tapado1", "periodicos", "bicicleta"], 13, ["cuerda_rollo", "papeles_suelo", "trapo"], 5, []), ("2", "Habitación cerrada", ["mueble_tapado2", "carton1", "mueble_tapado3", "libros_tumbados"], 6, ["ropa1", "papeles_suelo", "fotos", "plato_comido", "vaso_solo"], 7, []),
     ("-1", "Pasillo del sótano", ["lena", "bicicleta", "caja_madera", "carton3", "bolsa1", "bolsa2", "rueda", "mueble_tapado3", "carton1", "mueble_tapado1"], 20, ["cuerda_rollo", "trapo", "botella_tumbada", "lata_abierta", "trampas"], 11, [("cinturones", 2, 1.65), ("abrigo", 2, 1.7)]), ("-1", "Taller de Damian", ["bolsa1", "bolsa2", "caja_madera", "cubo_fregona", "bolsa1"], 8, ["cuerda_rollo", "trapo", "botella3", "lata_abierta"], 6, [("panel_herramientas", 1, 1.5), ("cinturones", 2, 1.65), ("pared_listas", 1, 1.55)]),
     ("-1", "Zona de contención", ["carton1", "bolsa1", "bolsa2", "cubo_fregona", "carton_abierto"], 9, ["ropa2", "ropa1", "ropa3", "cuerda_rollo", "trapo", "plato_comido"], 11, [("pared_carteles", 1, 1.55), ("cinturones", 1, 1.65)]), ("-1", "Almacén", ["caja_madera", "caja_madera", "carton3", "carton1", "bolsa1", "rueda"], 10, ["trampas", "botella_tumbada", "lata1", "trapo", "botella2"], 8, []), ("-1", "Instalaciones", ["caja_madera", "bicicleta", "rueda", "bolsa2", "carton3", "basura"], 10, ["cuerda_rollo", "trapo", "botella3", "lata_abierta"], 6, [("panel_herramientas", 1, 1.55), ("cinturones", 1, 1.65)])]
    for lv, sala, g, ng, m, nm, col in PLAN:
        a = suelo(lv, sala, g, ng); apila(lv, sala, 3); b = suelo(lv, sala, m, nm, junto=False); ce = 0 if sala.startswith(("Vest", "Come", "Coci", "Sal", "Guar", "Acce", "Ofi", "Desp", "Ropero")) else centro(lv, sala, [v for q in zip(g, m * 9) for v in q if v not in ("lena", "bicicleta")], int(Polygon(C.salas[(lv, sala)]).area / 9)); c = sum(muro(lv, sala, [n], k, h) for n, k, h in col if k); print("%-34s %2d/%2d grandes %2d/%2d menudas %d centro %d colgadas · total %d" % (sala, a, ng, b, nm, ce, c, HECHO.get(sala, 0)))
    # el techo de la cocina y la despensa: ramas secas
    pass
    nom = sorted({c[0] for c in COSAS}); json.dump({"hogar": nom, "cosas": [[nom.index(c[0])] + c[1:] for c in COSAS], "choques": CHOQ, "modelos": MOD, "quitar": sorted(QUITAR | {914}), "arriba": ARRIBA}, open(E + "/greywood/lleno.json", "w"), separators=(",", ":"), ensure_ascii=False)
    print("COSAS", len(COSAS), "choques", len(CHOQ), "modelos", len(MOD), "quitados", len(QUITAR), "KB", os.path.getsize(E + "/greywood/lleno.json") // 1024)
    f = next((a[8:] for a in sys.argv if a.startswith("--plano=")), None)
    if f:
        for lv, rec in (("0", (-15.5, -15.5, 14, 13)), ("1", (-15.5, -10, 14, 11.5)), ("2", (-15.5, -10, 14, 11.5)), ("-1", (-14, -10, 14, 10))): C.plano(f + "/l%s.png" % lv, lv, 3, [(huella(c[0], c[1], c[3], c[4], c[5]), (200, 60, 0) if c[2] - Y(lv) < 0.1 else (0, 0, 220)) for c in COSAS if c[6] == lv], rec)
