#!/usr/bin/env python3
"""Las ventanas de la casa para el sonido: greywood/ventanas.json.

  python3 ventanas.py <engine>

Cada cristal de casa.glb (mallas *_vidrio, agrupadas por cercanía como en amueblar.py) da una ventana:
centro, hacia dónde queda dentro (n, en x/z), ancho, alto, planta y sala de dentro. Ahí suenan la lluvia contra el
cristal, las gotas del alféizar y el viento que se cuela (greywood/ambiente.gd).
"""
import json
import os
import struct
import sys

import numpy as np
from shapely.geometry import Point, Polygon


def glb(path):
    b = open(path, "rb").read()
    jl = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + jl])
    off = 20 + jl
    bl = struct.unpack("<I", b[off:off + 4])[0]
    return j, b[off + 8:off + 8 + bl]


def vista(j, binario, i):
    a = j["accessors"][i]
    bv = j["bufferViews"][a["bufferView"]]
    comp = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}[a["componentType"]]
    n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    arr = np.frombuffer(binario, dtype=comp, count=a["count"] * n, offset=start)
    return arr.reshape(a["count"], n) if n > 1 else arr


def main():
    eng = sys.argv[1]
    d = json.load(open(os.path.join(eng, "greywood/datos.json")))
    j, binario = glb(os.path.join(eng, "greywood/modelos/casa.glb"))
    niv = d["niveles"]
    contorno = {lv: Polygon(p).buffer(0) for lv, p in d["contorno"].items() if len(p) >= 3}
    salas = [(s["lv"], s["n"], Polygon(s["p"]).buffer(0)) for s in d["salas"] if len(s["p"]) >= 3]
    vent = []
    for nodo in j["nodes"]:
        nm = nodo.get("name", "")
        if "mesh" not in nodo or not nm.endswith("_vidrio"):
            continue
        for pr in j["meshes"][nodo["mesh"]]["primitives"]:
            pos = vista(j, binario, pr["attributes"]["POSITION"]).astype(float)
            idx = vista(j, binario, pr["indices"]).astype(int).reshape(-1, 3)
            t = pos[idx]
            c = t.mean(1)
            usado = np.zeros(len(t), bool)
            for i in range(len(t)):
                if usado[i]:
                    continue
                cola = [i]
                usado[i] = True
                grupo = []
                while cola:
                    k = cola.pop()
                    grupo.append(k)
                    dd = np.linalg.norm(c - c[k], axis=1)
                    nb = np.where((dd < 0.9) & ~usado)[0]
                    usado[nb] = True
                    cola.extend(nb.tolist())
                p = t[grupo].reshape(-1, 3)
                mn, mx = p.min(0), p.max(0)
                if mx[1] - mn[1] < 0.3 or max(mx[0] - mn[0], mx[2] - mn[2]) < 0.3:
                    continue
                vent.append((mn, mx))
    res = []
    for mn, mx in vent:
        cx, cy, cz = (mn + mx) / 2
        # planta: la del suelo que queda justo por debajo
        lv = None
        for k, v in niv.items():
            if float(v["y"]) - 0.3 <= mn[1] < float(v["y"]) + float(v["h"]):
                lv = k
        if lv is None:
            continue
        ancho_x, ancho_z = mx[0] - mn[0], mx[2] - mn[2]
        normales = [(0.0, 1.0), (0.0, -1.0)] if ancho_x >= ancho_z else [(1.0, 0.0), (-1.0, 0.0)]
        ancho = max(ancho_x, ancho_z)
        dentro = None
        sala = ""
        for n in normales:
            q = Point(cx + n[0] * 0.7, cz + n[1] * 0.7)
            if lv in contorno and contorno[lv].contains(q):
                dentro = n
                for slv, sn, sp in salas:
                    if slv == lv and sp.contains(q):
                        sala = sn
                break
        if dentro is None:
            continue
        res.append({"c": [round(float(cx), 3), round(float(cy), 3), round(float(cz), 3)], "n": [dentro[0], dentro[1]],
                    "w": round(float(ancho), 2), "h": round(float(mx[1] - mn[1]), 2), "lv": lv, "sala": sala})
    res.sort(key=lambda v: (v["lv"], v["c"][0], v["c"][2]))
    out = os.path.join(eng, "greywood/ventanas.json")
    json.dump(res, open(out, "w"), ensure_ascii=False, separators=(",", ":"))
    por = {}
    for v in res:
        por[v["lv"]] = por.get(v["lv"], 0) + 1
    print("ventanas: %d %s · sin sala %d -> %s" % (len(res), por, sum(1 for v in res if not v["sala"]), out))


if __name__ == "__main__":
    main()
