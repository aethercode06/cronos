"""Reparte el bosque de Greywood: qué árbol va en cada sitio del plano y dónde va el sotobosque (helechos, matas,
troncos caídos, tocones, corteza, ramas secas, raíces, musgo, piedras, setas y hierba seca del claro).

Lee el plano exportado (greywood/datos.json y los GLB de la casa y del terreno), marca lo que no se puede pisar
(camino, casa, porche, verja, cobertizo, coches, ritual…) y escribe greywood/bosque.json:
  {"arboles": {especie: [[x, z, escala, giro], …]}, "plantas": {modelo: [[x, z, escala, giro], …]},
   "choques": [[x, z, radio], …]}
Uso: python3 bosque.py <carpeta engine>   (determinista: misma semilla, mismo bosque)
"""
import json, os, sys, math
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from limpiar_glb import Glb  # noqa: E402

ENG = sys.argv[1] if len(sys.argv) > 1 else "."
rng = np.random.default_rng(1874)
EXT = 215.0
RES = 0.5
N = int(2 * EXT / RES)


def tris(path, filtro):
    g = Glb(path)
    out = []
    for nodo in g.j["nodes"]:
        if "mesh" not in nodo:
            continue
        nombre = nodo.get("name", "")
        if not filtro(nombre):
            continue
        pr = g.j["meshes"][nodo["mesh"]]["primitives"][0]
        pos = g.vista(pr["attributes"]["POSITION"]).astype(np.float64)
        idx = g.vista(pr["indices"]).astype(np.int64).reshape(-1, 3)
        out.append(pos[idx])
    return np.concatenate(out) if out else np.zeros((0, 3, 3))


def a_celda(x):
    return ((np.asarray(x) + EXT) / RES).astype(int)


def rasterizar(mask, T, margen=0.0):
    """Marca la huella en planta (xz) de cada triángulo, con un margen."""
    for t in T:
        xs, zs = t[:, 0], t[:, 2]
        x0, x1 = a_celda(xs.min() - margen), a_celda(xs.max() + margen) + 1
        z0, z1 = a_celda(zs.min() - margen), a_celda(zs.max() + margen) + 1
        x0, z0 = max(x0, 0), max(z0, 0)
        x1, z1 = min(x1, N), min(z1, N)
        if x1 <= x0 or z1 <= z0:
            continue
        gx = (np.arange(x0, x1) + 0.5) * RES - EXT
        gz = (np.arange(z0, z1) + 0.5) * RES - EXT
        X, Z = np.meshgrid(gx, gz, indexing="ij")
        a, b, c = t[0, [0, 2]], t[1, [0, 2]], t[2, [0, 2]]
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9:
            # triángulo de canto (verjas, postes): basta con su caja
            mask[x0:x1, z0:z1] = True
            continue
        def lado(p, q, X, Z):
            return (q[0] - p[0]) * (Z - p[1]) - (q[1] - p[1]) * (X - p[0])
        s = np.sign(area)
        # distancia aproximada al triángulo: dentro de los tres semiplanos desplazados por el margen
        dentro = np.ones_like(X, dtype=bool)
        for p, q in ((a, b), (b, c), (c, a)):
            L = math.hypot(q[0] - p[0], q[1] - p[1]) or 1.0
            dentro &= s * lado(p, q, X, Z) / L >= -margen
        mask[x0:x1, z0:z1] |= dentro


def ruido(semilla, escala_m):
    """Ruido suave en la rejilla (manchas de unos «escala_m» metros), 0..1."""
    r = np.random.default_rng(semilla)
    w = r.standard_normal((N, N))
    F = np.fft.fft2(w)
    fx = np.fft.fftfreq(N)[:, None] / RES
    fz = np.fft.fftfreq(N)[None, :] / RES
    f = np.sqrt(fx ** 2 + fz ** 2)
    F *= np.exp(-(f * escala_m) ** 2 * 2.0)
    x = np.real(np.fft.ifft2(F))
    x = (x - x.mean()) / (x.std() + 1e-9)
    return 1.0 / (1.0 + np.exp(-x * 1.6))


datos = json.load(open(os.path.join(ENG, "greywood/datos.json")))
prohibido = np.zeros((N, N), dtype=bool)
INVIS = ("naranja", "rojo", "morado", "hiedra", "hojas", "pasto", "arbol")
# casa: todo lo que toca el suelo (muros, porche, escalinatas)
casa = tris(os.path.join(ENG, "greywood/modelos/casa.glb"), lambda n: not any(i in n for i in INVIS))
baja = casa[casa[:, :, 1].min(axis=1) < 1.3]
rasterizar(prohibido, baja, 1.0)
# camino y construcciones de fuera
camino = tris(os.path.join(ENG, "greywood/modelos/terreno.glb"), lambda n: n.endswith("_camino"))
mask_camino = np.zeros_like(prohibido)
rasterizar(mask_camino, camino, 0.0)
rasterizar(prohibido, camino, 0.7)
obras = tris(os.path.join(ENG, "greywood/modelos/terreno.glb"),
             lambda n: any(n.endswith("_" + k) for k in ("metal", "piedra", "madera", "techo", "oxido", "roca", "moldura", "mueble", "vidrio")))
rasterizar(prohibido, obras, 0.6)
# los escalones de piedra de las dos puertas del lavadero (los hace greywood/escaleras.gd) y el paso delante de ellos
for x0, z0, x1, z1 in ((12.0, -13.0, 16.8, -11.0), (7.9, -19.6, 10.3, -15.0)):
    prohibido |= (np.abs(((np.arange(N) + 0.5) * RES - EXT)[:, None] - (x0 + x1) / 2) <= (x1 - x0) / 2) & \
                 (np.abs(((np.arange(N) + 0.5) * RES - EXT)[None, :] - (z0 + z1) / 2) <= (z1 - z0) / 2)
claro = np.zeros_like(prohibido)
rasterizar(claro, tris(os.path.join(ENG, "greywood/modelos/terreno.glb"), lambda n: n.endswith("_hierba")), 0.0)
print("prohibido %.0f m² · camino %.0f m² · claro %.0f m²" % (prohibido.sum() * RES * RES, mask_camino.sum() * RES * RES, claro.sum() * RES * RES))

GX = (np.arange(N) + 0.5) * RES - EXT
R = np.sqrt(GX[:, None] ** 2 + GX[None, :] ** 2)
libre = ~prohibido & (R < 205.0)


def libre_en(x, z):
    i, k = a_celda(x), a_celda(z)
    return 0 <= i < N and 0 <= k < N and libre[i, k]


# ---------------------------------------------------------------- árboles
PINOS = ["pino_grande_1", "pino_grande_2", "pino_grande_3", "pino_mediano_1", "pino_mediano_2", "pino_joven"]
MUERTOS = ["muerto_roble", "muerto_roble_2", "muerto_fresno", "muerto_alamo", "muerto_joven"]
HOJA = ["fresno_mediano", "roble_mediano", "fresno_joven", "roble_joven", "alamo_joven"]
arboles = {}
choques = []
n_muertos = ruido(11, 25.0)   # arboledas muertas
pos_arboles = []
for e in datos["inst"]:
    if e["grupo"] != "bosque" or e["clave"] != "corteza":
        continue
    for it in e["items"]:
        x, z = float(it[0]), float(it[2])
        if not libre_en(x, z):
            continue
        d = math.hypot(x, z)
        i, k = a_celda(x), a_celda(z)
        pm = 0.28 + 0.4 * n_muertos[i, k] + (0.3 if d < 60 else 0.0)
        u = rng.random()
        if u < pm:
            esp = MUERTOS[rng.choice(len(MUERTOS), p=[0.3, 0.25, 0.2, 0.15, 0.1])]
        elif u < pm + (1 - pm) * 0.72:
            esp = PINOS[rng.choice(len(PINOS), p=[0.2, 0.2, 0.18, 0.16, 0.14, 0.12])]
        else:
            esp = HOJA[rng.choice(len(HOJA), p=[0.25, 0.25, 0.18, 0.17, 0.15])]
        s = float(rng.uniform(0.85, 1.15)) * (1.0 if esp != "muerto_joven" else 1.3)
        arboles.setdefault(esp, []).append([round(x, 2), round(z, 2), round(s, 3), round(float(rng.uniform(0, math.tau)), 3)])
        pos_arboles.append((x, z, esp, s))
        if d < 150:
            choques.append([round(x, 2), round(z, 2), round(0.28 * s if esp.startswith("pino_grande") or esp.endswith("mediano") or esp.endswith("roble") or esp.endswith("fresno") else 0.18 * s, 2)])
# los cinco árboles muertos grandes que rodean la casa (en el plano, hechos a mano)
for x, z, alto in [(-29.0, 7.0, 18.6), (-16.0, 24.0, 15.1), (-21.0, 35.0, 20.9), (12.0, -24.0, 13.3), (-27.0, -14.0, 19.6)]:
    esp = "muerto_roble" if alto > 16 else "muerto_fresno"
    s = alto / (10.9 if esp == "muerto_roble" else 12.0)
    arboles.setdefault(esp, []).append([x, z, round(s, 3), round(float(rng.uniform(0, math.tau)), 3)])
    pos_arboles.append((x, z, esp, s))
    choques.append([x, z, round(0.35 * s, 2)])
print("árboles", {k: len(v) for k, v in arboles.items()}, "total", len(pos_arboles))

# ---------------------------------------------------------------- sotobosque
plantas = {}


def poner(nombre, x, z, s0, s1, sep=0.0):
    if not libre_en(x, z):
        return False
    plantas.setdefault(nombre, []).append([round(float(x), 2), round(float(z), 2), round(float(rng.uniform(s0, s1)), 3), round(float(rng.uniform(0, math.tau)), 3)])
    return True


def repartir(nombre, por_100m2, s0, s1, campo=None, umbral=0.0, en_claro=False, solo_bosque=True, radio=205.0):
    area = libre.sum() * RES * RES if not en_claro else claro.sum() * RES * RES
    n = int(area / 100.0 * por_100m2)
    puestos = intentos = 0
    while puestos < n and intentos < n * 12:
        intentos += 1
        if en_claro:
            ii, kk = np.nonzero(claro)
            j = rng.integers(len(ii))
            x = GX[ii[j]] + rng.uniform(-RES / 2, RES / 2)
            z = GX[kk[j]] + rng.uniform(-RES / 2, RES / 2)
        else:
            rr = radio * math.sqrt(rng.random())
            a = rng.uniform(0, math.tau)
            x, z = rr * math.cos(a), rr * math.sin(a)
        i, k = a_celda(x), a_celda(z)
        if not (0 <= i < N and 0 <= k < N):
            continue
        if solo_bosque and not en_claro and claro[i, k]:
            continue
        if campo is not None and campo[i, k] < umbral + rng.random() * 0.25:
            continue
        # menos lejos (lo lejano casi no se ve: la niebla)
        if not en_claro and math.hypot(x, z) > 120 and rng.random() < 0.5:
            continue
        if poner(nombre, x, z, s0, s1):
            puestos += 1


helecho = ruido(21, 9.0)
matas = ruido(22, 14.0)
seco = ruido(23, 18.0)
repartir("fern_02", 1.6, 0.9, 1.7, helecho, 0.45)
repartir("shrub_01", 0.25, 0.8, 1.3, matas, 0.4)
repartir("shrub_02", 0.05, 0.6, 1.0, matas, 0.5)
repartir("shrub_03", 0.45, 0.8, 1.5, matas, 0.35)
repartir("shrub_04", 0.5, 0.9, 1.6, helecho, 0.3)
repartir("arbusto_1", 0.12, 0.7, 1.2, matas, 0.45)
repartir("arbusto_2", 0.12, 0.7, 1.2, matas, 0.45)
repartir("arbusto_3", 0.08, 0.7, 1.1, matas, 0.5)
repartir("bark_debris_01", 0.7, 0.9, 1.6, seco, 0.3)
repartir("dry_branches_medium_01", 0.9, 0.9, 1.6, seco, 0.25)
repartir("moss_01", 0.6, 1.5, 3.5, helecho, 0.35)
repartir("root_cluster_01", 0.05, 0.8, 1.3)
repartir("root_cluster_02", 0.05, 0.8, 1.3)
repartir("dead_tree_trunk", 0.05, 0.9, 1.4, seco, 0.35)
repartir("dead_tree_trunk_02", 0.05, 0.9, 1.4, seco, 0.35)
repartir("tree_stump_01", 0.07, 0.9, 1.5)
repartir("tree_stump_02", 0.07, 0.9, 1.5)
repartir("rock_moss_set_01", 0.012, 0.5, 0.9)
repartir("rock_moss_set_02", 0.012, 0.5, 0.9)
repartir("grass_medium_02", 0.35, 0.8, 1.4, seco, 0.5)
# el claro: hierba alta seca, ortigas, ramas y alguna mata
repartir("grass_medium_01", 3.5, 0.9, 1.5, en_claro=True)
repartir("grass_medium_02", 14.0, 0.8, 1.6, en_claro=True)
repartir("nettle_plant", 3.0, 0.8, 1.4, en_claro=True)
repartir("dry_branches_medium_01", 1.0, 0.8, 1.3, en_claro=True)
repartir("shrub_04", 1.5, 0.8, 1.4, en_claro=True)
repartir("fern_02", 0.8, 0.7, 1.2, en_claro=True)
# a los lados del camino (sin pisarlo): hierba seca y ortigas
ci, ck = np.nonzero(mask_camino)
for j in rng.choice(len(ci), size=min(len(ci), 2600), replace=False):
    x, z = GX[ci[j]], GX[ck[j]]
    a = rng.uniform(0, math.tau)
    d = rng.uniform(1.2, 3.0)
    nombre = rng.choice(["grass_medium_02", "grass_medium_02", "nettle_plant", "grass_medium_01", "fern_02"])
    poner(str(nombre), x + math.cos(a) * d, z + math.sin(a) * d, 0.8, 1.4)
# piedras del plano: rocas grandes con musgo
for e in datos["inst"]:
    if e["clave"] != "roca":
        continue
    for it in e["items"]:
        x, z, s = float(it[0]), float(it[2]), float(it[3])
        if poner("boulder_01", x, z, 0.7 * s, 1.1 * s):
            choques.append([round(x, 2), round(z, 2), round(0.55 * s, 2)])
# matorrales del plano (cerca de la casa): matas, helechos y arbustos
for e in datos["inst"]:
    if e["grupo"] != "vegetacion" or e["clave"] != "hojas":
        continue
    for it in e["items"]:
        x, z = float(it[0]), float(it[2])
        nombre = str(rng.choice(["shrub_03", "shrub_01", "fern_02", "arbusto_1", "arbusto_2", "shrub_04", "nettle_plant"], p=[0.22, 0.14, 0.22, 0.1, 0.1, 0.12, 0.1]))
        poner(nombre, x, z, 0.8, 1.3)
# al pie de los árboles: raíces de pino, setas y corteza caída
SETAS = ["veg_boletus_edulis_mushroom", "veg_chanterelle", "veg_tricholoma_murrillianum_", "veg_shaggy_parasol_mushroom_", "veg_mushroom"]
for (x, z, esp, s) in pos_arboles:
    if math.hypot(x, z) > 130:
        continue
    u = rng.random()
    if esp.startswith("pino") and u < 0.35:
        poner("pine_roots", x, z, 0.9 * s, 1.2 * s)
    if u < 0.12:
        sn = SETAS[rng.integers(len(SETAS))]
        a = rng.uniform(0, math.tau)
        c = (x + math.cos(a) * rng.uniform(0.5, 1.3), z + math.sin(a) * rng.uniform(0.5, 1.3))
        for _ in range(int(rng.integers(2, 7))):
            poner(sn, c[0] + rng.uniform(-0.3, 0.3), c[1] + rng.uniform(-0.3, 0.3), 0.7, 1.3)
    if esp.startswith("muerto") and rng.random() < 0.5:
        a = rng.uniform(0, math.tau)
        poner("bark_debris_01", x + math.cos(a) * 1.2, z + math.sin(a) * 1.2, 0.9, 1.4)
# troncos caídos y rocas: chocan
for nm, r in (("dead_tree_trunk", 0.0), ("dead_tree_trunk_02", 0.0), ("rock_moss_set_01", 2.6), ("rock_moss_set_02", 2.6)):
    for it in plantas.get(nm, []):
        if r > 0 and math.hypot(it[0], it[1]) < 150:
            choques.append([it[0], it[1], round(r * it[2], 2)])
print("plantas", {k: len(v) for k, v in plantas.items()}, "total", sum(len(v) for v in plantas.values()))
print("choques", len(choques))
json.dump({"arboles": arboles, "plantas": plantas, "choques": choques}, open(os.path.join(ENG, "greywood/bosque.json"), "w"), separators=(",", ":"))
print("bosque.json", os.path.getsize(os.path.join(ENG, "greywood/bosque.json")) // 1024, "KB")
