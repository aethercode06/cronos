"""La cáscara de la casa, por salas: cada pared, suelo y techo de dentro va con la sala a la que mira (30 dic 2026).

En casa.glb las paredes de una planta son una sola malla: en la cocina, mirando a un muro, se dibujaban (y se iluminaban,
con el sombreado más caro del juego) también las del vestíbulo, el salón y la oficina, que están detrás. Partida por salas,
greywood/salas.gd solo deja las de las que se ven.

    python3 tools/greywood/cascara.py <carpeta engine>   →  greywood/modelos/cascara.glb  (luego, importar)

Los cortes caen en el eje de los tabiques, dentro del muro: no se ve ninguno. De paso alarga los tabiques que acababan a
diez centímetros de la pared a la que llegan (dejaban una rendija de arriba abajo en cada rincón) y tapa las que había a los
lados del trozo de pared de encima de cada puerta.
Volver a pasarlo si cambia casa.glb o datos.json. En el juego: greywood.gd `_cascara`; GW_SIN=cascara lo quita.
"""
import json, os, struct, sys, collections
import numpy as np
from shapely.geometry import Polygon, LineString, MultiPolygon, GeometryCollection
from shapely.ops import triangulate, unary_union

ENG = sys.argv[1] if len(sys.argv) > 1 else "."
sys.path.insert(0, os.path.join(ENG, "tools/greywood"))
from limpiar_glb import Glb, clave  # noqa: E402

PAREDES = ("muroInt", "muroSot", "muroDentro")
SUELOS = ("suelo_",)
NO = {"casa_L2_suelo_pasillo"}          # las hace escaleras.gd
D = json.load(open(os.path.join(ENG, "greywood/datos.json")))
SALAS = [s for s in D["suelos"] if not s.get("ext") and not s.get("lugar")]
POL = [Polygon(s["p"]) for s in SALAS]
TECHO = {"-2": -4.4, "-1": 0.8, "0": 4.4, "1": 7.9, "2": 12.0}
g = Glb(os.path.join(ENG, "greywood/modelos/casa.glb"))


def rendijas(lv):
    """Lo que le falta a cada tabique para llegar a la pared (dos caras)."""
    mu = [m for m in D["muros"] if m[0] == lv]
    sale = []
    for m in mu:
        a, b = np.array(m[1:3], float), np.array(m[3:5], float)
        for e, o in ((a, b), (b, a)):
            u = (e - o) / np.linalg.norm(e - o)
            largo = 9.0
            for x in mu:
                if x is m:
                    continue
                c, d = np.array(x[1:3], float), np.array(x[3:5], float)
                w = d - c
                t = np.clip(np.dot(e - c, w) / max(1e-9, np.dot(w, w)), 0, 1)
                q = c + w * t - e
                l = float(np.dot(q, u))
                if np.linalg.norm(q) < 0.3 and abs(q[0] * u[1] - q[1] * u[0]) < 0.12 and l > -0.01:
                    # hasta la otra cara de esa pared (en una esquina, si solo llega al eje, queda abierta por fuera); si es el muro que
                    # sigue recto, hasta donde empieza
                    recto = abs(w[0] * u[1] - w[1] * u[0]) < 0.1 * np.linalg.norm(w)
                    largo = min(largo, max(l, 0.0) + (0.0 if recto else x[5] / 2 - 0.001))
            if largo > 0.5 or largo < 0.01:
                continue
            gr = np.array([-u[1], u[0]]) * m[5] * 0.5
            y0, y1 = m[6], m[6] + m[7]
            for s in (1.0, -1.0):
                p, r = e + gr * s, e + gr * s + u * largo
                v = [np.array([p[0], y0, p[1]]), np.array([r[0], y0, r[1]]), np.array([r[0], y1, r[1]]), np.array([p[0], y1, p[1]])]
                n = np.array([gr[0], 0, gr[1]]) * s
                for k in ((0, 1, 2), (0, 2, 3)):
                    t = [v[i] for i in k]
                    if np.dot(np.cross(t[1] - t[0], t[2] - t[0]), n) < 0:      # en glTF el frente es antihorario
                        t = [t[0], t[2], t[1]]
                    sale.append(np.array(t))
    return sale


def dinteles(lv, T):
    """El trozo de pared de encima de una puerta acaba a cinco centímetros del muro: otra rendija, hasta el techo."""
    sale = []
    for p in D["puertas"]:
        if p["lv"] != lv:
            continue
        m = np.array(p["a"], float)
        for u in (np.array([1.0, 0.0]), np.array([0.0, 1.0])):
            f = np.array([-u[1], u[0]])
            w = p["w"] / 2
            # las caras de los cantos del dintel: ahí están su altura y su grueso
            can = []
            for t in T:
                q = t[:, [0, 2]] - m
                a, d = q @ u, q @ f
                if abs(d).max() < 0.2 and np.ptp(a) < 1e-3 and abs(abs(a[0]) - w) < 0.02 and t[:, 1].min() > p["y"] + 1.5:
                    can.append((t[:, 1].min(), t[:, 1].max(), abs(d).max()))
            if not can:
                continue
            yb, yt, g = min(c[0] for c in can), max(c[1] for c in can), max(c[2] for c in can)
            for s in (1.0, -1.0):
                cerca = 9.0
                for x in D["muros"]:
                    if x[0] != lv:
                        continue
                    for e in (x[1:3], x[3:5]):
                        q = np.array(e, float) - m
                        o = np.array(x[3:5] if e == x[1:3] else x[1:3], float) - m
                        if abs(q @ f) < 0.05 and abs(o @ f) < 0.05 and (q @ u) * s > w - 0.01 and (o @ u) * s > (q @ u) * s:
                            cerca = min(cerca, (q @ u) * s)
                if not 0.004 < cerca - w < 0.25:
                    continue
                for lado in (1.0, -1.0):
                    a, b = m + u * s * w + f * g * lado, m + u * s * (cerca + 0.004) + f * g * lado
                    v = [np.array([a[0], yb, a[1]]), np.array([b[0], yb, b[1]]), np.array([b[0], yt, b[1]]), np.array([a[0], yt, a[1]])]
                    n = np.array([f[0], 0, f[1]]) * lado
                    for k in ((0, 1, 2), (0, 2, 3)):
                        t = [v[i] for i in k]
                        if np.dot(np.cross(t[1] - t[0], t[2] - t[0]), n) < 0:
                            t = [t[0], t[2], t[1]]
                        sale.append(np.array(t))
    return sale


def corta(tri, n, d):
    """El polígono (lista de puntos) a un lado del plano n·p <= d."""
    sale = []
    for i in range(len(tri)):
        a, b = tri[i], tri[(i + 1) % len(tri)]
        da, db = np.dot(n, a) - d, np.dot(n, b) - d
        if da <= 1e-7:
            sale.append(a)
        if (da < -1e-7 and db > 1e-7) or (da > 1e-7 and db < -1e-7):
            sale.append(a + (b - a) * (da / (da - db)))
    return sale


def abanico(p):
    return [np.array([p[0], p[i], p[i + 1]]) for i in range(1, len(p) - 1)
            if np.linalg.norm(np.cross(p[i] - p[0], p[i + 1] - p[0])) > 1e-9]


def en_sala(x, z, y):
    from shapely.geometry import Point
    for i, s in enumerate(SALAS):
        if s["y"] - 0.3 < y < TECHO[s["lv"]] - 0.3 and POL[i].covers(Point(x, z)):
            return i
    return -1


def pared(t, n):
    """Un triángulo de pie: cortado por las salas a las que mira."""
    d = np.array([-n[2], 0, n[0]])
    d /= np.linalg.norm(d)
    s = t @ d
    y = float(t[:, 1].min()), float(t[:, 1].max())
    ym = (y[0] + y[1]) * 0.5
    base = t[0] - d * s[0]
    f = n * 0.06
    ln = LineString([(base[0] + d[0] * (s.min() - 1e-3) + f[0], base[2] + d[2] * (s.min() - 1e-3) + f[2]), (base[0] + d[0] * (s.max() + 1e-3) + f[0], base[2] + d[2] * (s.max() + 1e-3) + f[2])])
    tr = []
    for i, sa in enumerate(SALAS):
        # una pared puede ser más alta que su sala (el hueco de la escalera): vale la sala de su mitad
        if not (sa["y"] - 0.35 < ym < TECHO[sa["lv"]] - 0.02):
            continue
        q = ln.intersection(POL[i])
        for k in (q.geoms if hasattr(q, "geoms") else [q]):
            if k.is_empty or k.length < 1e-4 or not hasattr(k, "coords"):
                continue
            c = [np.dot(np.array([p[0] - f[0], 0, p[1] - f[2]]), d) for p in k.coords]
            tr.append((min(c), max(c), i))
    tr.sort()
    if not tr:
        return [(-1, t)]
    sale = []
    # los cortes: a mitad de camino entre una sala y la siguiente
    lim = [-1e9]
    for a, b in zip(tr, tr[1:]):
        lim.append((a[1] + b[0]) * 0.5)
    lim.append(1e9)
    for (a, b, i), l0, l1 in zip(tr, lim, lim[1:]):
        p = [q for q in t]
        if l0 > -1e8:
            p = corta(p, -d, -l0)
        if l1 < 1e8 and len(p) > 2:
            p = corta(p, d, l1)
        if len(p) > 2:
            sale += [(i, x) for x in abanico(p)]
    return sale


def llano(t, n):
    """Suelo (mira arriba) o techo (mira abajo): cortado por el contorno de las salas."""
    y = float(t[:, 1].mean())
    p = Polygon([(q[0], q[2]) for q in t])
    if p.area < 1e-6:
        return []
    sale, resto = [], p
    for i, sa in enumerate(SALAS):
        if n[1] > 0 and abs(sa["y"] - y) > 0.35:
            continue
        if n[1] < 0 and not (sa["y"] + 2.0 < y < TECHO[sa["lv"]] + 0.1):
            continue
        q = p.intersection(POL[i])
        if q.is_empty or q.area < 1e-5:
            continue
        resto = resto.difference(POL[i])
        for k in (q.geoms if hasattr(q, "geoms") else [q]):
            if not isinstance(k, Polygon) or k.area < 1e-6:
                continue
            for tr in triangulate(k):
                if k.buffer(1e-7).contains(tr.representative_point()):
                    sale.append((i, [(a, y, b) for a, b in list(tr.exterior.coords)[:3]]))
    if not resto.is_empty and resto.area > 1e-4:
        for k in (resto.geoms if hasattr(resto, "geoms") else [resto]):
            if isinstance(k, Polygon) and k.area > 1e-4:
                for tr in triangulate(k):
                    if k.buffer(1e-7).contains(tr.representative_point()):
                        sale.append((-1, [(a, y, b) for a, b in list(tr.exterior.coords)[:3]]))
    r = []
    for i, tr in sale:
        tr = np.array(tr)
        if np.cross(tr[1] - tr[0], tr[2] - tr[0])[1] * n[1] < 0:
            tr = tr[[0, 2, 1]]
        r.append((i, tr))
    return r


piezas = collections.defaultdict(list)      # (malla, sala) -> triángulos
antes = 0
n_dint = 0
nuevas = {}
for nodo in g.j["nodes"]:
    nom = nodo.get("name", "")
    cl = clave(nom)
    if "mesh" not in nodo or nom in NO or not (cl.startswith(PAREDES) or cl.startswith(SUELOS)) or cl == "suelo_porche":
        continue
    lv = nom.split("_")[1][1:].replace("m", "-")
    pr = g.j["meshes"][nodo["mesh"]]["primitives"][0]
    V = g.vista(pr["attributes"]["POSITION"]).astype(np.float64)
    I = g.vista(pr["indices"]).astype(np.int64).reshape(-1, 3)
    T = [V[t] for t in I]
    if cl in ("muroInt", "muroSot"):
        T0 = list(T)
        T += rendijas(lv)
        q = dinteles(lv, T0)
        n_dint += len(q) // 4
        T += q
        nuevas[nom] = sum(np.linalg.norm(np.cross(t[1] - t[0], t[2] - t[0])) / 2 for t in T[len(T0):])
    antes += len(T)
    for t in T:
        n = np.cross(t[1] - t[0], t[2] - t[0])
        l = np.linalg.norm(n)
        if l < 1e-9:
            continue
        n /= l
        for i, x in (llano(t, n) if abs(n[1]) > 0.7 else pared(t, n)):
            piezas[(nom, i)].append((np.array(x), n))

# lo que no mira a ninguna sala (los cantos de los huecos, lo que queda dentro de un muro) es de las que tiene al lado
ABAJO = {"2": "1", "1": "0", "0": "-1", "-1": "-2"}
FUERA = {lv: unary_union([POL[k].buffer(0.01) for k in range(len(SALAS)) if SALAS[k]["lv"] == lv]).boundary for lv in TECHO}
for (nom, i) in [k for k in piezas if k[1] == -1]:
    lv = nom.split("_")[1][1:].replace("m", "-")
    for t, n in piezas.pop((nom, i)):
        # (todas las que toca el trozo, de punta a punta: la cara de fuera de un muro largo pasa por detrás de varias salas)
        c = LineString([(p[0], p[2]) for p in t] + [(t[0][0], t[0][2])])
        pl = [lv] if not clave(nom).startswith(SUELOS) else ([lv] if n[1] > 0.7 else ([ABAJO.get(lv)] if n[1] < -0.7 else [lv, ABAJO.get(lv)]))
        d = sorted((POL[k].distance(c), k) for k in range(len(SALAS)) if SALAS[k]["lv"] in pl)
        de = tuple(sorted(k for q, k in d if q < 0.55))
        if lv == "-1" and clave(nom).startswith(SUELOS) and n[1] < 0.7:      # desde las cámaras se ve por el hueco de la escalera
            de = ()
        if de and FUERA[lv].distance(c) < 0.6:      # la cara de fuera de la casa
            de += ("f",)
        piezas[(nom, de if len(de) > 1 else (de[0] if de else -1))].append((t, n))

# lo que ha perdido o ganado cada malla: el área tiene que ser la misma
a0 = collections.Counter()
for (nom, i), l in piezas.items():
    a0[nom] += sum(np.linalg.norm(np.cross(t[1] - t[0], t[2] - t[0])) / 2 for t, _ in l)
for nodo in g.j["nodes"]:
    nom = nodo.get("name", "")
    if nom not in a0:
        continue
    pr = g.j["meshes"][nodo["mesh"]]["primitives"][0]
    V = g.vista(pr["attributes"]["POSITION"]).astype(np.float64)
    I = g.vista(pr["indices"]).astype(np.int64).reshape(-1, 3)
    A = sum(np.linalg.norm(np.cross(V[t[1]] - V[t[0]], V[t[2]] - V[t[0]])) / 2 for t in I)
    A += nuevas.get(nom, 0.0)
    if abs(A - a0[nom]) > 0.02 * max(1.0, A) * 0.5:
        print("OJO %-28s %.2f m² → %.2f m²" % (nom, A, a0[nom]))

# el GLB: un nodo por malla y sala
js = {"asset": {"version": "2.0", "generator": "cascara.py"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "accessors": [], "bufferViews": [], "buffers": [{"byteLength": 0}]}
buf = bytearray()


def mete(a, comp, tipo, target, mm=False):
    while len(buf) % 4:
        buf.append(0)
    o = len(buf)
    b = np.ascontiguousarray(a).tobytes()
    buf.extend(b)
    js["bufferViews"].append({"buffer": 0, "byteOffset": o, "byteLength": len(b), "target": target})
    acc = {"bufferView": len(js["bufferViews"]) - 1, "componentType": comp, "count": len(a), "type": tipo}
    if mm:
        acc["min"] = [float(v) for v in a.min(0)]
        acc["max"] = [float(v) for v in a.max(0)]
    js["accessors"].append(acc)
    return len(js["accessors"]) - 1


tot = 0
for (nom, i), l in sorted(piezas.items(), key=str):
    ya, vs, ns, ix = {}, [], [], []
    for t, n in l:
        for p in t:
            k = tuple(np.round(p, 4)) + tuple(np.round(n, 3))
            if k not in ya:
                ya[k] = len(vs)
                vs.append(p)
                ns.append(n)
            ix.append(ya[k])
    # degenerados fuera
    ix = [x for t in np.array(ix).reshape(-1, 3) if len(set(t)) == 3 for x in t]
    if not ix:
        continue
    tot += len(ix) // 3
    pr = {"attributes": {"POSITION": mete(np.array(vs, np.float32), 5126, "VEC3", 34962, True), "NORMAL": mete(np.array(ns, np.float32), 5126, "VEC3", 34962)},
          "indices": mete(np.array(ix, np.uint32), 5125, "SCALAR", 34963)}
    de = "_".join(str(k) for k in i) if isinstance(i, tuple) else (str(i) if i >= 0 else "x")
    js["meshes"].append({"name": "%s__%s" % (nom, de), "primitives": [pr]})
    js["nodes"].append({"name": "%s__%s" % (nom, de), "mesh": len(js["meshes"]) - 1})
    js["scenes"][0]["nodes"].append(len(js["nodes"]) - 1)
js["buffers"][0]["byteLength"] = len(buf)
j = json.dumps(js, separators=(",", ":")).encode()
j += b" " * ((4 - len(j) % 4) % 4)
b = bytes(buf) + b"\0" * ((4 - len(buf) % 4) % 4)
sal = os.path.join(ENG, "greywood/modelos/cascara.glb")
open(sal, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(b)) + struct.pack("<I", len(j)) + b"JSON" + j + struct.pack("<I", len(b)) + b"BIN\0" + b)
print("%d mallas · %d → %d triángulos · %d KB" % (len(js["nodes"]), antes, tot, (len(j) + len(b)) // 1024))
print("rendijas junto a los dinteles:", n_dint)
print("entre dos salas:", sum(isinstance(i, tuple) for _, i in piezas), "mallas · sin sala:", {nom: len(l) for (nom, i), l in piezas.items() if i == -1})
