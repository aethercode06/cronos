"""Busca agujeros en los suelos de la casa: partes de una sala (datos.json «suelos», menos sus huecos de escalera)
que ningún triángulo de suelo («suelo_*», mirando arriba y a la altura de la planta) tapa. Por ahí se ve la planta de
abajo y el jugador se cae (al limpiar caras tapadas se perdió medio suelo de la zona de mantenimiento).

    python3 tools/greywood/huecos_suelo.py <carpeta engine> [--tapar]

Con --tapar añade a cada malla de suelo los triángulos que faltan (cara de arriba) y guarda casa.glb.
"""
import sys, os, json
import numpy as np
from shapely.geometry import Polygon, MultiPolygon
from shapely.ops import unary_union, triangulate

ENG = sys.argv[1] if len(sys.argv) > 1 else "."
TAPAR = "--tapar" in sys.argv
sys.path.insert(0, os.path.join(ENG, "tools/greywood"))
from limpiar_glb import Glb, clave  # noqa: E402

D = json.load(open(os.path.join(ENG, "greywood/datos.json")))
ruta = os.path.join(ENG, "greywood/modelos/casa.glb")
g = Glb(ruta)
j = g.j
# triángulos de suelo que miran arriba, por altura
arriba = {}   # y redondeada -> [Polygon]
mallas = {}   # nombre de nodo -> (primitiva)
for nodo in j["nodes"]:
    if "mesh" not in nodo:
        continue
    nombre = nodo.get("name", "")
    if not clave(nombre).startswith("suelo_"):
        continue
    for pr in j["meshes"][nodo["mesh"]]["primitives"]:
        V = g.vista(pr["attributes"]["POSITION"]).astype(np.float64)
        I = g.vista(pr["indices"]).astype(np.int64).reshape(-1, 3)
        mallas.setdefault(nombre, []).append(pr)
        for t in I:
            a, b, c = V[t]
            n = np.cross(b - a, c - a)
            ln = np.linalg.norm(n)
            if ln < 1e-9:
                continue
            n /= ln
            # en glTF el frente es antihorario; arriba = normal +Y
            if n[1] < 0.9:
                continue
            y = round(float((a[1] + b[1] + c[1]) / 3), 2)
            arriba.setdefault(y, []).append(Polygon([(a[0], a[2]), (b[0], b[2]), (c[0], c[2])]))
cubierto = {y: unary_union(ps) for y, ps in arriba.items()}

# el suelo del pasillo de la tercera planta lo hace greywood/escaleras.gd (con el hueco de la escalera nueva)
SUSTITUIDOS = {"Pasillo de la tercera planta"}
faltan = []
for s in D["suelos"]:
    if s["n"] in SUSTITUIDOS:
        continue
    y = float(s["y"])
    obj = Polygon(s["p"])
    for h in s.get("hue", []):
        x0, z0, x1, z1 = h
        obj = obj.difference(Polygon([(x0, z0), (x1, z0), (x1, z1), (x0, z1)]))
    tapa = unary_union([c for yy, c in cubierto.items() if abs(yy - y) < 0.03]) if cubierto else None
    resto = obj if tapa is None or tapa.is_empty else obj.difference(tapa.buffer(0.004))
    resto = resto.buffer(-0.01).buffer(0.01)
    if resto.area > 0.01:
        faltan.append((s, resto))
        print("AGUJERO %-3s %-34s %.2f m² · %s" % (s["lv"], s["n"], resto.area, [round(v, 2) for v in resto.bounds]))
print("salas con agujeros:", len(faltan))

if TAPAR and faltan:
    for s, resto in faltan:
        y = float(s["y"])
        # la malla de suelo de esa planta y tipo (casa_L<lv>_suelo_<t>); si no, cualquiera de esa planta
        lv = s["lv"]
        nombre = None
        for nm in mallas:
            if nm.startswith("casa_L%s_" % lv) and clave(nm) == "suelo_" + s.get("t", ""):
                nombre = nm
        if nombre is None:
            print("  sin malla para", s["n"])
            continue
        pr = mallas[nombre][0]
        geoms = resto.geoms if isinstance(resto, MultiPolygon) else [resto]
        nuevos_v, nuevos_i = [], []
        for pg in geoms:
            for tri in triangulate(pg):
                if not pg.buffer(1e-6).contains(tri.representative_point()):
                    continue
                pts = list(tri.exterior.coords)[:3]
                a, b, c = [np.array([p[0], y, p[1]]) for p in pts]
                if np.cross(b - a, c - a)[1] < 0:
                    b, c = c, b
                base = len(nuevos_v)
                nuevos_v += [a, b, c]
                nuevos_i += [base, base + 1, base + 2]
        tris = [[nuevos_v[k], nuevos_v[k + 1], nuevos_v[k + 2]] for k in range(0, len(nuevos_v), 3)]
        g.anadir_triangulos(pr, tris, [[0, 1, 0]] * len(tris))
        print("  tapado %-34s %d triángulos en %s" % (s["n"], len(tris), nombre))
    g.guardar()
    print("guardado", ruta)
