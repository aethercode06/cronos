"""Mapa de lo ocupado en cada planta de GREYWOOD (muros, muebles, puertas, escaleras, rutas) para llenar.py."""
import json, math, re, os
import numpy as np, cv2
class Casa:
    P = 0.05
    def __init__(s, E):
        s.E = E; G = E + "/greywood/"; s.d = json.load(open(G + "datos.json")); s.a = json.load(open(G + "amueblado.json")); s.pu = json.load(open(G + "puertas.json"))["puertas"]; s.ve = json.load(open(G + "ventanas.json"))
        s.geo = json.load(open("/tmp/ll/geo.json")) if os.path.exists("/tmp/ll/geo.json") else json.load(open(E + "/tools/greywood/geo.json"))
        s.Y = {}
        for q in s.d["suelos"]:
            if not q.get("ext"): s.Y.setdefault(q["lv"], q["y"])
        X = [p[0] for q in s.d["suelos"] for p in q["p"]]; Z = [p[1] for q in s.d["suelos"] for p in q["p"]]
        s.x0, s.z0 = min(X) - 1, min(Z) - 1; s.w, s.h = int((max(X) + 1 - s.x0) / s.P), int((max(Z) + 1 - s.z0) / s.P)
        s.salas = {}
        for q in s.d["salas"]: s.salas[(q["lv"], q["n"])] = q["p"]
        s.muro, s.oc, s.paso = {}, {}, {}
        for lv in s.Y:
            m = np.zeros((s.h, s.w), np.uint8)
            for u in s.d["muros"]:
                if u[0] == lv: s.poli(m, s.rect_muro(u))
            s.muro[lv] = m; o = m.copy()
            for i, p in enumerate(s.a["piezas"]):
                if p["lv"] != lv: continue
                b = s.caja(p)
                if b is None: continue
                y0, y1, pol = b
                if y1 - s.Y[lv] > 0.12 and y0 - s.Y[lv] < 1.9 and not p["m"].split("/")[-1].startswith(("terr_cobw", "cortina", "alfombra", "fleco", "florón")): s.poli(o, pol)
            for c in s.a["choques"]:
                if s.Y[lv] - 0.2 < c[1] < s.Y[lv] + 2: s.poli(o, s.rect(c[0], c[2], c[3], c[5], c[6]))
            s.oc[lv] = o; g = np.zeros_like(m)
            for q in s.pu:   # delante y detrás de cada puerta, y el barrido de la hoja
                if q["lv"] != lv: continue
                (mx, mz), (nx, nz), w = q["m"], q["n"], q["w"]; r = max(h["ancho"] for h in q["hojas"]) if q["hojas"] else w
                s.poli(g, s.rect(mx, mz, w + 0.3, 2 * (r + 0.3), math.atan2(nx, nz)))
            for q in s.d["puertas"]:
                if q["lv"] == lv and not any(abs(t["m"][0] - q["a"][0]) + abs(t["m"][1] - q["a"][1]) < 0.2 for t in s.pu if t["lv"] == lv): cv2.circle(g, s.pix(*q["a"]), int((q["w"] / 2 + 0.35) / s.P), 255, -1)
            for r in s.d["rampas"]:
                if -0.3 < min(r["yA"], r["yB"]) - s.Y[lv] < 2.9 or -0.3 < max(r["yA"], r["yB"]) - s.Y[lv] < 0.4:
                    a, b = np.array(r["a"]), np.array(r["b"]); u = (b - a) / np.linalg.norm(b - a); a, b = a - u * 1.3, b + u * 1.3; n = np.array([-u[1], u[0]]) * (r["ancho"] / 2 + 0.1); s.poli(g, [a - n, b - n, b + n, a + n])
            for r in s.d["rellanos"]:
                if abs(r["y"] - s.Y[lv]) < 2.9: s.poli(g, [(r["a"][0], r["a"][1]), (r["b"][0], r["a"][1]), (r["b"][0], r["b"][1]), (r["a"][0], r["b"][1])])
            for q in s.d["suelos"]:
                for h in q.get("hue", []):
                    if q["lv"] == lv and isinstance(h, list) and len(h) >= 3 and isinstance(h[0], list): s.poli(g, h)
            for k in s.d["marcas"]:
                if k["lv"] == lv and "a" in k and k["k"] in ("esc", "int", "obj", "sus", "acertijo", "secreto"): cv2.circle(g, s.pix(*k["a"][:2]), int(0.5 / s.P), 255, -1)
                if k["lv"] == lv and "pts" in k:
                    for a, b in zip(k["pts"], k["pts"][1:]): cv2.line(g, s.pix(*a), s.pix(*b), 255, int(0.95 / s.P))
            s.paso[lv] = g
        t = open(E + "/greywood/escaleras.gd").read(); t = t[t.index("static func reservado"):]
        for m in re.findall(r"AABB\(Vector3\(([^)]*)\), Vector3\(([^)]*)\)\)", t[:3500]):
            p, z = [float(v) for v in m[0].split(",")], [float(v) for v in m[1].split(",")]
            for lv, y in s.Y.items():
                if p[1] < y + 0.5 < p[1] + z[1]: s.poli(s.paso[lv], [(p[0], p[2]), (p[0] + z[0], p[2]), (p[0] + z[0], p[2] + z[2]), (p[0], p[2] + z[2])])
        for f in ("rastros.gd", "historia.gd"):   # lo puesto a mano en el juego: un círculo libre alrededor
            for m in re.findall(r"Vector3\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)", open(E + "/greywood/" + f).read()):
                x, y, z = map(float, m)
                for lv, Y in s.Y.items():
                    if -0.15 < y - Y < 1.4 and abs(x) + abs(z) > 0.5 and 0 <= s.pix(x, z)[0] < s.w and 0 <= s.pix(x, z)[1] < s.h: cv2.circle(s.oc[lv], s.pix(x, z), int(0.22 / s.P), 255, -1)
    def pix(s, x, z): return int(round((x - s.x0) / s.P)), int(round((z - s.z0) / s.P))
    def poli(s, m, p): cv2.fillPoly(m, [np.array([s.pix(*q) for q in p], np.int32)], 255)
    def rect(s, x, z, sx, sz, r):
        c, n = math.cos(r), math.sin(r); return [(x + c * a * sx / 2 + n * b * sz / 2, z - n * a * sx / 2 + c * b * sz / 2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    def rect_muro(s, u):
        a, b = np.array(u[1:3], float), np.array(u[3:5], float); v = (b - a) / (np.linalg.norm(b - a) + 1e-9); n = np.array([-v[1], v[0]]) * u[5] / 2; return [a - n, b - n, b + n, a + n]
    def caja(s, p):
        g = s.geo.get(p["m"])
        if not g: return None
        b = g["b"]; k = p.get("s", 1); k = k if isinstance(k, list) else [k] * 3; r = p["r"]; r = r[1] if isinstance(r, list) else r; c, n = math.cos(r), math.sin(r)
        q = [(p["p"][0] + c * x * k[0] + n * z * k[2], p["p"][2] - n * x * k[0] + c * z * k[2]) for x, z in ((b[0][0], b[0][2]), (b[1][0], b[0][2]), (b[1][0], b[1][2]), (b[0][0], b[1][2]))]
        return p["p"][1] + b[0][1] * k[1], p["p"][1] + b[1][1] * k[1], q
    def dentro(s, lv, x, z):
        for (l, n), p in s.salas.items():
            if l == lv and cv2.pointPolygonTest(np.array(p, np.float32), (float(x), float(z)), False) >= 0: return n
        return ""
    def plano(s, f, lv, k=3, extra=None, rec=None):
        im = np.full((s.h, s.w, 3), 255, np.uint8); im[s.paso[lv] > 0] = (190, 225, 255); im[s.oc[lv] > 0] = (170, 170, 170); im[s.muro[lv] > 0] = (40, 40, 40)
        im = cv2.resize(im, None, fx=k, fy=k, interpolation=cv2.INTER_NEAREST); q = lambda x, z: (int((x - s.x0) / s.P * k), int((z - s.z0) / s.P * k))
        for x in range(int(s.x0), int(s.x0 + s.w * s.P) + 1): cv2.line(im, q(x, s.z0), q(x, 99), (225, 225, 200), 1); cv2.putText(im, str(x), (q(x, 0)[0], q(0, rec[1] if rec else s.z0)[1] + 12), 0, 0.42, (0, 0, 200), 1)
        for z in range(int(s.z0), int(s.z0 + s.h * s.P) + 1): cv2.line(im, q(s.x0, z), q(99, z), (225, 225, 200), 1); cv2.putText(im, str(z), (q(rec[0] if rec else s.x0, 0)[0] + 2, q(0, z)[1]), 0, 0.42, (0, 0, 200), 1)
        for w in s.ve if isinstance(s.ve, list) else []:
            if w.get("lv") == lv: cv2.circle(im, q(w["c"][0], w["c"][2]), 6, (255, 80, 0), -1)
        for p in s.a["piezas"]:
            if p["lv"] == lv:
                b = s.caja(p); n = p["m"].split("/")[-1]
                if b and b[0] < s.Y[lv] + 1.3 and b[1] > s.Y[lv] + 0.3 and not n.startswith(("cirio", "llama", "cortina")): cv2.polylines(im, [np.array([q(*t) for t in b[2]], np.int32)], True, (0, 130, 0), 1); cv2.putText(im, n.replace("painted_wooden", "pw").replace("vict_", "")[:15], (q(*b[2][0])[0], q(p["p"][0], p["p"][2])[1]), 0, 0.36, (0, 90, 0), 1)
        for (l, n), p in s.salas.items():
            if l == lv: c = np.mean(p, 0); cv2.putText(im, n.encode("ascii", "ignore").decode()[:26], q(c[0] - 1, c[1]), 0, 0.5, (180, 0, 120), 1)
        for pol, col in extra or []: cv2.polylines(im, [np.array([q(*t) for t in pol], np.int32)], True, col, 2)
        if rec: a, b = q(rec[0], rec[1]), q(rec[2], rec[3]); im = im[max(0, a[1]):b[1], max(0, a[0]):b[0]]
        cv2.imwrite(f, im)
from shapely.geometry import Polygon, LineString, Point
def prepara(s):
    """Lo puesto por rastros.gd y las caras de los muros exactas."""
    t = open(s.E + "/greywood/rastros.gd").read()
    for m in re.finditer(r'"(-?\d)", (-?[\d.]+), (-?[\d.]+), (?:-?[\d.]+|0\.0)', t):
        lv, x, z = m[1], float(m[2]), float(m[3]); r = 1.0 if "s_colchon" in t[m.start() - 40:m.start()] or "jergon" in t[m.start() - 40:m.start()] else 0.4
        if lv in s.oc: cv2.circle(s.oc[lv], s.pix(x, z), int(r / s.P), 255, -1)
    s.poli(s.oc["0"], [(0.6, 8.1), (2.4, 8.1), (2.4, 8.9), (0.6, 8.9)])
    s.mu = {lv: [Polygon(s.rect_muro(u)) for u in s.d["muros"] if u[0] == lv] for lv in s.Y}
    s.colg = {lv: [] for lv in s.Y}   # lo que cuelga: caja en planta y alturas
    for i, p in enumerate(s.a["piezas"]):
        b = s.caja(p)
        if b and p["lv"] in s.colg and not p["m"].endswith(("terr_cobwebs", "fleco", "alfombra_sala")): s.colg[p["lv"]].append((Polygon(b[2]).buffer(0.02), b[0], b[1], i))
    for q in s.a["interruptores"]: lv = q["c"].split("|")[0] if q["c"].split("|")[0] in s.colg else "0"; [s.colg[l].append((Point(q["p"][0], q["p"][2]).buffer(0.12), q["p"][1] - 0.12, q["p"][1] + 0.12, -1)) for l in s.colg if abs(q["p"][1] - s.Y[l] - 1.2) < 0.6]
Casa.prepara = prepara
def cara(s, lv, x, z, dx, dz):
    """Desde un punto de la sala hacia una pared: dónde está su cara."""
    n = math.hypot(dx, dz); dx, dz = dx / n, dz / n; l = LineString([(x, z), (x + dx * 14, z + dz * 14)]); d = 99
    for m in s.mu[lv]:
        i = l.intersection(m)
        if not i.is_empty: d = min(d, Point(x, z).distance(i))
    return x + dx * d, z + dz * d
Casa.cara = cara
