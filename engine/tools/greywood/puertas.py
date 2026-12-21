"""Puertas de GREYWOOD de verdad.

El plano dibuja las hojas de las puertas como cajas fundidas con el resto de la casa (abiertas a 0,9 rad, las
cerradas y blindadas en su sitio). Este script calcula dónde está cada hoja (igual que puertaPieza del plano),
borra sus triángulos de casa.glb y escribe greywood/puertas.json con todo lo que hace falta para poner en Godot
hojas de modelo real que se abren y se cierran.

Uso: python3 puertas.py <engine>   (es repetible: lo que ya se borró no vuelve a salir)
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from limpiar_glb import Glb  # noqa: E402

ENG = sys.argv[1] if len(sys.argv) > 1 else "."
D = json.load(open(os.path.join(ENG, "greywood/datos.json")))
NIV = D["niveles"]


def dist_seg(p, a, b):
    ax, az = a
    bx, bz = b
    dx, dz = bx - ax, bz - az
    L2 = dx * dx + dz * dz
    t = 0.0 if L2 < 1e-12 else max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - az) * dz) / L2))
    qx, qz = ax + dx * t, az + dz * t
    return math.hypot(p[0] - qx, p[1] - qz)


def dentro(p, poly):
    x, z = p
    ins = False
    n = len(poly)
    for i in range(n):
        x1, z1 = poly[i]
        x2, z2 = poly[(i + 1) % n]
        if (z1 > z) != (z2 > z) and x < (x2 - x1) * (z - z1) / (z2 - z1) + x1:
            ins = not ins
    return ins


def sala_en(lv, p):
    mejor = None
    area = 1e9
    for s in D["salas"]:
        if str(s["lv"]) != lv or not dentro(p, s["p"]):
            continue
        P = s["p"]
        a = abs(sum(P[i][0] * P[(i + 1) % len(P)][1] - P[(i + 1) % len(P)][0] * P[i][1] for i in range(len(P)))) / 2
        if a < area:
            area, mejor = a, s["n"]
    return mejor or ""


def segs_ext(lv):
    c = D["contorno"].get(lv, [])
    return [(c[i], c[(i + 1) % len(c)]) for i in range(len(c))]


def nombre_malla(lv):
    return "L" + lv.replace("-", "m")


salida = []
cajas = {}   # malla -> lista de cajas orientadas a borrar
for i, d in enumerate(D["puertas"]):
    lv, k, w = str(d["lv"]), d["k"], float(d["w"])
    if k == "hueco":
        continue
    m = d["a"]
    ext = segs_ext(lv)
    cand = list(ext)
    for s in D["salas"]:
        if str(s["lv"]) != lv:
            continue
        P = s["p"]
        for j in range(len(P)):
            cand.append((P[j], P[(j + 1) % len(P)]))
    a, b = min(cand, key=lambda ab: dist_seg(m, ab[0], ab[1]))
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    u = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
    n = (u[1], -u[0])
    alto = 2.6 if k == "principal" else (2.1 if lv == "-2" else 2.3)
    y0 = float(NIV[lv]["y"])
    exterior = any(dist_seg(m, s[0], s[1]) < 0.2 for s in ext)
    t = 0.36 if exterior else (0.62 if lv == "-2" else 0.18)
    hojas = 2 if k in ("doble", "principal") else 1
    ap = 0.0 if k in ("blindada", "cerrada") else 0.9
    hs = []
    for h in range(hojas):
        s = (1 if h else -1) if hojas == 2 else -1
        ancho = w / hojas
        piv = (m[0] + u[0] * s * (w / 2), m[1] + u[1] * s * (w / 2))
        # dirección de la hoja cerrada (de la bisagra hacia el centro del hueco)
        cerr = (-u[0] * s, -u[1] * s)
        hs.append({"piv": [round(piv[0], 4), round(piv[1], 4)], "dir": [round(cerr[0], 5), round(cerr[1], 5)], "ancho": round(ancho, 4)})
        if k == "secreta":
            continue
        dh = (-u[0] * s * math.cos(ap) + n[0] * math.sin(ap), -u[1] * s * math.cos(ap) + n[1] * math.sin(ap))
        gro = 0.12 if k == "blindada" else 0.05
        for mat in ("madera", "metal"):
            cajas.setdefault("casa_%s_%s" % (nombre_malla(lv), mat), []).append(
                (piv, dh, 0.05, ancho - 0.015, gro / 2 + 0.012, y0 + 0.01, y0 + alto - 0.01))
    if k == "secreta":
        # la franja naranja del suelo que marcaba el paso en el plano
        cajas.setdefault("casa_%s_naranja" % nombre_malla(lv), []).append(
            ((m[0] - u[0] * w / 2, m[1] - u[1] * w / 2), u, -0.05, w + 0.05, 0.08, y0 - 0.05, y0 + 0.1))
    lado_a = sala_en(lv, (m[0] + n[0] * 0.7, m[1] + n[1] * 0.7))
    lado_b = sala_en(lv, (m[0] - n[0] * 0.7, m[1] - n[1] * 0.7))
    salida.append({"id": "%s:%g:%g" % (lv, m[0], m[1]), "lv": lv, "k": k, "m": m, "w": w, "u": [u[0], u[1]], "n": [n[0], n[1]],
                   "y0": y0, "alto": alto, "muro": t, "exterior": exterior, "hojas": hs, "lado_n": lado_a, "lado_menos_n": lado_b})

g = Glb(os.path.join(ENG, "greywood/modelos/casa.glb"))
quitados = 0
for nodo in g.j["nodes"]:
    nm = nodo.get("name", "")
    if nm not in cajas or "mesh" not in nodo:
        continue
    for pr in g.j["meshes"][nodo["mesh"]]["primitives"]:
        pos = g.vista(pr["attributes"]["POSITION"]).astype(float)
        acc = g.j["accessors"][pr["indices"]]
        idx = g.vista(pr["indices"]).astype(np.int64).reshape(-1, 3)
        c = pos[idx].mean(1)
        quitar = np.zeros(len(idx), bool)
        for piv, dh, a0, a1, mt, y0, y1 in cajas[nm]:
            rx, rz = c[:, 0] - piv[0], c[:, 2] - piv[1]
            al = rx * dh[0] + rz * dh[1]
            tr = rx * (-dh[1]) + rz * dh[0]
            quitar |= (al > a0) & (al < a1) & (np.abs(tr) < mt) & (c[:, 1] > y0) & (c[:, 1] < y1)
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
        acc.pop("max", None)
        acc.pop("min", None)
g.guardar()
json.dump({"puertas": salida}, open(os.path.join(ENG, "greywood/puertas.json"), "w"), ensure_ascii=False, indent=0)
print("puertas: %d · triángulos de hojas quitados de casa.glb: %d" % (len(salida), quitados))
for p in salida:
    print(" ", p["id"], p["k"], "·", p["lado_n"] or "fuera", "|", p["lado_menos_n"] or "fuera")
