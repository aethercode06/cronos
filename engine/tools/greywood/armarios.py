#!/usr/bin/env python3
"""Armarios cerrados en pasillos y salones para echarlos encima de Damian (inventos.gd). Sitios sacados con
tests/gw_armarios.tscn. Se añaden a lleno.json (pasarlo después de llenar.py; se puede repetir). Uso: armarios.py <engine>
Después: rehacer camino.res (GW_TEST=1 GW_CAMINO=1)."""
import sys, json, math
E = sys.argv[1]
S = [("0", "Vestíbulo y escalera principal", -3.93, 7.05, 1, 0, 0), ("0", "Comedor", 3.70, 2.07, 0, 1, 1),
     ("2", "Pasillo de la tercera planta", 2.93, -1.8, -1, 0, 1), ("2", "Archivo", -3.93, 3.8, 1, 0, 0), ("-1", "Pasillo del sótano", 5.89, -1.05, -1, 0, 0), ("-1", "Pasillo del sótano", -3.89, 3.05, 1, 0, 1)]
Y = {"0": .8, "1": 4.4, "2": 7.9, "-1": -2.6}
M = [("zarek/objetos/vict_antique_wardrobe", .622, 2.1, 1.038, (.92, .93, .94)), ("zarek/objetos/vict_antique_wardrobe_free", .625, 2.1, 1.476, (.9, .93, .78))]
p = f"{E}/greywood/lleno.json"; d = json.load(open(p))
d["modelos"] = [m for m in d["modelos"] if not m.get("falso")]
d["choques"] = [c for c in d["choques"] if len(c) == 7]
for lv, sala, x, z, nx, nz, k in S:
    m, fx, h, fz, s = M[k]; r = math.atan2(-nz, nx); y = Y[lv]; q = fx * s[0] / 2 + .04
    px, pz = x + nx * q, z + nz * q
    d["modelos"].append({"m": m, "p": [round(px, 3), y, round(pz, 3)], "r": round(r, 4), "s": list(s), "lv": lv, "sala": sala, "falso": True})
    d["choques"].append([round(px, 3), round(y + h * s[1] / 2, 3), round(pz, 3), round(fx * s[0], 3), round(h * s[1], 3), round(fz * s[2], 3), round(r, 4), 1])
# lo que hubiera en ese sitio (cosas por el suelo, papeles en la pared), fuera
def dentro(x, y, z):
    for c in d["choques"]:
        if len(c) == 8:
            a, b = (c[3], c[5]) if abs(math.sin(c[6])) < .5 else (c[5], c[3])
            if abs(x - c[0]) < a / 2 + .12 and abs(z - c[2]) < b / 2 + .12 and abs(y - c[1]) < c[4] / 2 + .15: return True
if 577 not in d["quitar"]: d["quitar"].append(577)      # un cuadro del comedor que quedaría detrás
n0 = len(d["cosas"]); d["cosas"] = [c for c in d["cosas"] if not dentro(c[1], c[2], c[3])]
print(n0 - len(d["cosas"]), "cosas quitadas")
for i, q in enumerate(json.load(open(f"{E}/greywood/amueblado.json"))["piezas"]):
    if dentro(*q["p"]): print("OJO pieza", i, q["m"], q["p"], q.get("sala"))
json.dump(d, open(p, "w"), ensure_ascii=False, separators=(",", ":")); print(len(S), "armarios")
