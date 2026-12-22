#!/usr/bin/env python3
"""Claros y sendas del bosque de Greywood para los sitios nuevos (lugares.gd): quita árboles y matas donde van el pozo,
el campamento, las tumbas y la salida del desagüe, y a lo largo de las sendas. Pasarlo después de bosque.py; repetible."""
import sys, json, math
E = sys.argv[1]; p = f"{E}/greywood/bosque.json"; d = json.load(open(p))
C = [(-39, -25, 4.2), (40, 34, 5.2), (-48, 16, 4.8), (-41, -13, 2.6)]
S = [((-19, -9), (-39, -25)), ((-19, 8), (-48, 16)), ((32, 29), (40, 34)), ((-41, -13), (-48, 16))]
def seg(x, z, a, b):
    vx, vz = b[0] - a[0], b[1] - a[1]; t = max(0, min(1, ((x - a[0]) * vx + (z - a[1]) * vz) / (vx * vx + vz * vz)))
    return math.hypot(x - a[0] - t * vx, z - a[1] - t * vz)
def fuera(x, z, arbol):
    k = 1.0 if arbol else .75
    return any(math.hypot(x - c[0], z - c[1]) < c[2] * (1 if arbol else .85) for c in C) or any(seg(x, z, a, b) < (1.15 if arbol else .6) for a, b in S)
BAJO = {"moss_01", "bark_debris_01", "grass_medium_02", "grass_medium_01"}
n = 0
for g, arb in (("arboles", True), ("plantas", False)):
    for k, v in d[g].items():
        if k in BAJO: continue
        q = [t for t in v if not fuera(t[0], t[1], arb)]; n += len(v) - len(q); d[g][k] = q
q = [c for c in d["choques"] if not fuera(c[0], c[1], True)]; print("quitados", n, "y", len(d["choques"]) - len(q), "choques"); d["choques"] = q
json.dump(d, open(p, "w"), separators=(",", ":"))
