#!/usr/bin/env python3
"""Quita de casa.glb los balaustres torneados del plano (gordos, de 8 lados y del color de las molduras) y
apunta dónde estaban en greywood/balaustres.json, para que el juego ponga en su sitio los balaustres
modelados en Blender (zarek/kit/balaustre.glb) en madera oscura.

Uso: python3 balaustres.py <engine>
Los triángulos quitados se aplastan (los tres vértices iguales): el GLB no cambia de tamaño. Se puede
repetir: si ya no queda ninguno, no toca el JSON. Copia de seguridad en /tmp/gw_bal/casa_antes.glb.
"""
import json
import os
import shutil
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from limpiar_glb import Glb  # noqa: E402


def componentes(tris, nv):
    padre = np.arange(nv)

    def raiz(a):
        while padre[a] != a:
            padre[a] = padre[padre[a]]
            a = padre[a]
        return a
    for t in tris:
        a, b, c = raiz(t[0]), raiz(t[1]), raiz(t[2])
        padre[b] = a
        padre[raiz(c)] = a
    grupos = {}
    for i, t in enumerate(tris):
        grupos.setdefault(raiz(t[0]), []).append(i)
    return list(grupos.values())


def main(engine):
    ruta = os.path.join(engine, "greywood/modelos/casa.glb")
    os.makedirs("/tmp/gw_bal", exist_ok=True)
    if not os.path.exists("/tmp/gw_bal/casa_antes.glb"):
        shutil.copy(ruta, "/tmp/gw_bal/casa_antes.glb")
    g = Glb(ruta)
    puestos = []
    for nd in g.j["nodes"]:
        nombre = nd.get("name", "")
        if not (nombre.startswith("casa_L") and nombre.endswith("_balaustre")) or "mesh" not in nd:
            continue
        t = np.array(nd.get("translation", [0.0, 0.0, 0.0]))
        assert "rotation" not in nd and "scale" not in nd, nombre
        for pr in g.j["meshes"][nd["mesh"]]["primitives"]:
            pos = g.vista(pr["attributes"]["POSITION"])
            idx = g.vista(pr["indices"]).reshape(-1, 3).copy()
            quitar = []
            for comp in componentes(idx, len(pos)):
                vs = np.unique(idx[comp].ravel())
                p = pos[vs]
                mn, mx = p.min(0), p.max(0)
                ex, ey, ez = mx - mn
                redondo = abs(ex - ez) < 0.35 * max(ex, ez)
                if 0.035 <= ex <= 0.15 and 0.035 <= ez <= 0.15 and 0.18 <= ey <= 1.15 and redondo and len(vs) >= 40:
                    quitar += comp
                    c = (mn + mx) / 2 + t
                    puestos.append([round(float(c[0]), 4), round(float(mn[1] + t[1]), 4), round(float(c[2]), 4),
                                    round(float(ey), 4), nombre])
            if quitar:
                idx[quitar] = idx[quitar][:, :1]
                g.escribir(pr["indices"], idx.astype(g.vista(pr["indices"]).dtype).ravel())
            print(nombre, "balaustres quitados", len([q for q in puestos if q[4] == nombre]))
    salida = os.path.join(engine, "greywood/balaustres.json")
    if not puestos and os.path.exists(salida):
        print("no queda ninguno: balaustres.json se queda como estaba")
        return
    g.guardar()
    json.dump({"balaustres": [p[:4] for p in puestos]}, open(salida, "w"))
    print("total", len(puestos), "→", salida)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
