#!/usr/bin/env python3
"""Claros y sendas del bosque de Greywood para los sitios nuevos (lugares.gd): quita árboles y matas donde van el pozo,
el campamento, las tumbas y la salida del desagüe, y a lo largo de las sendas. Pasarlo después de bosque.py; repetible."""
import sys, json, math
E = sys.argv[1]; p = f"{E}/greywood/bosque.json"; d = json.load(open(p))
C = [(-40, 26, 8.6), (-20.6, 9.6, 1.6), (-39, -25, 4.2), (40, 34, 5.2), (23, -45, 6.5), (66, -47, 5.6), (40, -40, 2.4), (51, -40, 2.4), (15.5, -66, 4.0), (54.3, -38.6, 2.0), (57.5, -51.5, 2.0), (22, -8, 2.4), (60.6, -27, 2.2)]
S = [((-17, 7), (-21, 9)), ((-21, 9), (-33.5, 20.5)), ((-19, -9), (-39, -25)), ((32, 29), (40, 34)), ((4.5, -12.5), (1, -22)), ((1, -22), (8, -31)), ((8, -31), (17, -39)), ((17, -39), (23, -45)), ((23, -45), (33, -44)), ((33, -44), (40, -40)),
     ((50, -40), (57, -37)), ((57, -37), (61, -27)), ((61, -27), (66, -14)), ((57, -37), (57.5, -51)), ((57.5, -51), (66, -43)), ((61, -30), (66, -42)), ((1, -22), (-19, -24)), ((-19, -24), (-39, -25)), ((22, -8), (17, -39))]
import math as _m
def barranco(x, z):
    if not -67 < z < -11: return False
    c = 45.4 + _m.sin(z * .21) * 1.1 + _m.sin(z * .53 + 1) * .45; return abs(x - c) < 4.7
def seg(x, z, a, b):
    vx, vz = b[0] - a[0], b[1] - a[1]; t = max(0, min(1, ((x - a[0]) * vx + (z - a[1]) * vz) / (vx * vx + vz * vz)))
    return math.hypot(x - a[0] - t * vx, z - a[1] - t * vz)
def fuera(x, z, arbol):
    k = 1.0 if arbol else .75
    if barranco(x, z): return True
    return any(math.hypot(x - c[0], z - c[1]) < c[2] * (1 if arbol else .85) for c in C) or any(seg(x, z, a, b) < (1.15 if arbol else .6) for a, b in S)
BAJO = {"moss_01", "bark_debris_01", "grass_medium_02", "grass_medium_01"}
n = 0
for g, arb in (("arboles", True), ("plantas", False)):
    for k, v in d[g].items():
        if k in BAJO: d[g][k] = [t for t in v if not barranco(t[0], t[1]) and not (13 < t[0] < 18 and -67.2 < t[1] < -64.8)]; continue
        q = [t for t in v if not fuera(t[0], t[1], arb)]; n += len(v) - len(q); d[g][k] = q
q = [c for c in d["choques"] if not fuera(c[0], c[1], True)]; print("quitados", n, "y", len(d["choques"]) - len(q), "choques"); d["choques"] = q
json.dump(d, open(p, "w"), separators=(",", ":"))
