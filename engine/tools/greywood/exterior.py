"""Lo de fuera que en el plano era de código, con modelos de verdad (Objaverse, CC-BY; créditos en
greywood/objetos/creditos.json): los coches (el de Evan, el de Maya y los de otras víctimas), el cobertizo de
Damian y el círculo de piedras. Borra de terreno.glb las cajas del plano en esos sitios y escribe
greywood/exterior.json con las piezas y sus choques (lo pone greywood.gd con _exteriores).

Uso: python3 exterior.py <engine>   (repetible)
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from limpiar_glb import Glb  # noqa: E402

ENG = sys.argv[1] if len(sys.argv) > 1 else "."
CIRCULO = (-4.0, -78.0)

# los coches del plano: x, z, giro del plano (el largo va a lo largo de su X), modelo
# (coches_prep.py: los dos primeros se abren y se registran; los otros son escaneos de coches abandonados)
COCHES = [(5.5, 53.5, 0.25, "g_coche_evan2"), (28.0, 17.0, 0.4, "g_coche_maya2"), (33.5, 22.0, 2.0, "g_ruina_camion"),
          (35.0, 14.5, -1.1, "g_ruina_pickup"), (30.6, 27.0, 0.95, "g_ruina_plymouth")]

def caja_glb(ruta):
    """Caja de todas las mallas, con el desplazamiento de su nodo (las puertas de los coches llevan el origen en
    la bisagra)."""
    g = Glb(ruta)
    mn = np.array([1e9] * 3)
    mx = -mn
    for nd in g.j.get("nodes", []):
        if "mesh" not in nd:
            continue
        t = np.array(nd.get("translation", [0.0, 0.0, 0.0]))
        for pr in g.j["meshes"][nd["mesh"]]["primitives"]:
            a = g.j["accessors"][pr["attributes"]["POSITION"]]
            mn = np.minimum(mn, np.array(a["min"]) + t)
            mx = np.maximum(mx, np.array(a["max"]) + t)
    return mn, mx

piezas = []
choques = []   # [cx, cy, cz, sx, sy, sz, giro]
cortes = []    # (materiales, prueba(c) -> bool)

for x, z, yaw, m in COCHES:
    mn, mx = caja_glb(os.path.join(ENG, "greywood/objetos/%s.glb" % m))
    tam = mx - mn
    largo_z = tam[2] >= tam[0]
    # el largo del coche a lo largo de (cos yaw, sin yaw): giro de Godot θ con Basis(UP, θ)·eje_largo = esa dirección
    th = (math.pi / 2 - yaw) if largo_z else -yaw
    piezas.append({"m": "greywood/objetos/" + m, "p": [x, 0.0, z], "r": round(th, 4), "suelo": True, "polvo": m == "g_coche_maya2", "coche": True})
    largo = max(tam[0], tam[2])
    ancho = min(tam[0], tam[2])
    choques.append([x, tam[1] / 2, z, largo * 0.92, tam[1], ancho * 0.9, round(-yaw, 4)])
    def dentro(c, x=x, z=z, yaw=yaw):
        dx, dz = c[:, 0] - x, c[:, 2] - z
        al = dx * math.cos(yaw) + dz * math.sin(yaw)
        tr = -dx * math.sin(yaw) + dz * math.cos(yaw)
        return (np.abs(al) < 2.6) & (np.abs(tr) < 1.25) & (c[:, 1] < 2.2)
    cortes.append((("metal", "oxido", "vidrio"), dentro))

# el cobertizo: el plano era de 6 × 4,5 m (x 24-30, z -10,25 … -5,75) con la puerta al oeste
mn, mx = caja_glb(os.path.join(ENG, "greywood/objetos/g_cobertizo2.glb"))
tam = mx - mn
# el modelo tiene el lado abierto (sin puerta) en su −X: se gira para que dé al oeste y se estira al tamaño del plano
# el largo del modelo va en su Z (con los hastiales en los extremos): girado 90° queda de este a oeste
piezas.append({"m": "greywood/objetos/g_cobertizo2", "p": [27.0, 0.0, -8.0], "r": round(math.pi / 2, 4), "s": [round(4.5 / tam[0], 4), round(2.8 / tam[1], 4), round(6.0 / tam[2], 4)],
               "suelo": True, "madera": True})
cortes.append((("madera", "techo", "mueble"), lambda c: (c[:, 0] > 23.4) & (c[:, 0] < 30.4) & (c[:, 2] > -10.6) & (c[:, 2] < -5.4) & (c[:, 1] < 4.5)))

# el círculo de piedras: nueve piedras a 4,2 m y la losa del centro
for k in range(9):
    a = k / 9 * math.pi * 2
    x, z = CIRCULO[0] + math.cos(a) * 4.2, CIRCULO[1] + math.sin(a) * 4.2
    m = ["g_menhir", "g_megalito", "g_menhir"][k % 3]
    esc = [1.0, 0.9, 1.15][k % 3]
    piezas.append({"m": "greywood/objetos/" + m, "p": [round(x, 3), 0.0, round(z, 3)], "r": round(-a + 1.4 * k, 3), "s": [esc] * 3, "suelo": True})
    choques.append([round(x, 3), 1.2, round(z, 3), 0.9, 2.4, 0.9, round(-a, 3)])
piezas.append({"m": "greywood/objetos/g_altar_piedra", "p": [CIRCULO[0], 0.0, CIRCULO[1]], "r": 0.3, "suelo": True})
choques.append([CIRCULO[0], 0.3, CIRCULO[1], 2.0, 0.6, 1.05, -0.3])
cortes.append((("roca",), lambda c: np.hypot(c[:, 0] - CIRCULO[0], c[:, 2] - CIRCULO[1]) < 5.6))

g = Glb(os.path.join(ENG, "greywood/modelos/terreno.glb"))
quitados = 0
for nodo in g.j["nodes"]:
    nm = nodo.get("name", "")
    mat = nm.split("_", 2)[-1]
    if "mesh" not in nodo:
        continue
    pruebas = [f for (mats, f) in cortes if mat in mats]
    if not pruebas:
        continue
    for pr in g.j["meshes"][nodo["mesh"]]["primitives"]:
        pos = g.vista(pr["attributes"]["POSITION"]).astype(float)
        acc = g.j["accessors"][pr["indices"]]
        idx = g.vista(pr["indices"]).astype(np.int64).reshape(-1, 3)
        c = pos[idx].mean(1)
        quitar = np.zeros(len(idx), bool)
        for f in pruebas:
            quitar |= f(c)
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
json.dump({"piezas": piezas, "choques": choques}, open(os.path.join(ENG, "greywood/exterior.json"), "w"), ensure_ascii=False, indent=0)
print("exterior: %d piezas · %d choques · %d triángulos del plano quitados de terreno.glb" % (len(piezas), len(choques), quitados))
