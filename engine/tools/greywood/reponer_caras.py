"""Vuelve a poner en casa.glb las caras que limpiar_glb.py borraba sin estar tapadas del todo (el criterio viejo
miraba cuatro puntos sueltos: medio suelo de la zona de mantenimiento, del taller de Damian y de la biblioteca, y los
lados de muchas ventanas, por donde se veía el hueco del muro).

    python3 limpiar_glb.py casa_exportada.glb muebles_exportado.glb --comparar=viejos.json   (sobre la exportación
    sin limpiar del plano: dice qué caras borraba el criterio viejo y el nuevo no)
    python3 reponer_caras.py greywood/modelos/casa.glb viejos.json greywood/datos.json

Solo la estructura (muros, suelos, techos, roca) con más de 30 cm² sin tapar. Las caras de dentro de los muros de
fuera van a su malla «muroDentro», como hace separar_caras.py.
"""
import json, os, sys
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from limpiar_glb import Glb, ESTRUCTURA  # noqa: E402
from separar_caras import dentro_pol, MUROS, PLANTA  # noqa: E402


def main(ruta_glb, ruta_viejos, ruta_datos):
    datos = json.load(open(ruta_datos))
    contorno = {k: [(float(p[0]), float(p[1])) for p in v] for k, v in datos["contorno"].items()}
    g = Glb(ruta_glb)
    nodos = {n.get("name", ""): n for n in g.j["nodes"] if "mesh" in n}
    por_nodo = {}
    for c in json.load(open(ruta_viejos)):
        if not c["glb"].endswith("casa.glb") or not c["clave"].startswith(ESTRUCTURA) or c["falta"] < 0.003:
            continue
        destino = c["nodo"]
        t = np.array(c["tri"])
        nrm = np.array(c["n"])
        partes = destino.split("_", 2)
        if partes[2] in MUROS and partes[1] in PLANTA and abs(nrm[1]) <= 0.7:
            q = t.mean(axis=0) + nrm * 0.25
            if dentro_pol(np.array([q[0]]), np.array([q[2]]), contorno[PLANTA[partes[1]]])[0]:
                cand = sorted(n for n in nodos if n.startswith("%s_%s_muroDentro" % (partes[0], partes[1])))
                if cand:
                    destino = cand[0]
        if destino not in nodos:
            print("sin malla", destino)
            continue
        por_nodo.setdefault(destino, []).append((t, nrm))
    for nombre, caras in sorted(por_nodo.items()):
        pr = g.j["meshes"][nodos[nombre]["mesh"]]["primitives"][0]
        g.anadir_triangulos(pr, [c[0] for c in caras], [c[1] for c in caras])
        print("%-24s %3d caras" % (nombre, len(caras)))
    g.guardar()


if __name__ == "__main__":
    main(*sys.argv[1:4])
