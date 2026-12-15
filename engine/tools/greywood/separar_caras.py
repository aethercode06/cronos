"""Separa la cara de dentro de los muros de fuera de Greywood.

Los muros de fuera del plano son cajas con un solo material (muroExt, muroEsc, muroGab): por dentro de las salas se
veían igual que la fachada. Este paso mira cada triángulo: si delante de él (25 cm a lo largo de su normal) cae
dentro de la planta de la casa (el contorno de su piso en datos.json), es la cara de dentro y pasa a una malla nueva
«<grupo>_<planta>_muroDentro» (mismos vértices, índices nuevos al final del búfer); el resto sigue en su malla.

Uso: python3 separar_caras.py casa.glb datos.json   (reescribe casa.glb; pasarlo tras limpiar_glb.py)
"""
import json, os, struct, sys
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from limpiar_glb import Glb  # noqa: E402

MUROS = ("muroExt", "muroEsc", "muroGab")
PLANTA = {"L0": "0", "L1": "1", "L2": "2"}   # el tejado (Lt) no: sus muros están todos encima de la planta


def dentro_pol(px, pz, pol):
    """Punto en polígono (par-impar), vectorizado sobre px, pz."""
    res = np.zeros(px.shape, dtype=bool)
    n = len(pol)
    for i in range(n):
        x1, z1 = pol[i]
        x2, z2 = pol[(i + 1) % n]
        cruza = ((z1 > pz) != (z2 > pz)) & (px < (x2 - x1) * (pz - z1) / ((z2 - z1) if z2 != z1 else 1e-12) + x1)
        res ^= cruza
    return res


def main(ruta_glb, ruta_datos):
    datos = json.load(open(ruta_datos))
    contorno = {k: [(float(p[0]), float(p[1])) for p in v] for k, v in datos["contorno"].items()}
    g = Glb(ruta_glb)
    j = g.j
    nuevos = []
    for ni, nodo in enumerate(list(j["nodes"])):
        nombre = nodo.get("name", "")
        partes = nombre.split("_", 2)
        if "mesh" not in nodo or len(partes) < 3 or partes[2] not in MUROS or partes[1] not in PLANTA:
            continue
        pol = contorno.get(PLANTA[partes[1]])
        if not pol:
            continue
        pr = j["meshes"][nodo["mesh"]]["primitives"][0]
        pos = g.vista(pr["attributes"]["POSITION"]).astype(np.float64)
        idx_acc = pr["indices"]
        idx = g.vista(idx_acc).astype(np.int64).reshape(-1, 3)
        t = pos[idx]
        nrm = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        largo = np.linalg.norm(nrm, axis=1)
        ok = largo > 1e-9
        nrm[ok] /= largo[ok][:, None]
        c = t.mean(axis=1)
        q = c + nrm * 0.25
        horizontal = np.abs(nrm[:, 1]) > 0.7
        cara_dentro = ok & ~horizontal & dentro_pol(q[:, 0], q[:, 2], pol)
        n_in = int(cara_dentro.sum())
        if n_in == 0:
            continue
        ext = idx[~cara_dentro]
        inn = idx[cara_dentro]
        a = j["accessors"][idx_acc]
        comp = a["componentType"]
        dt = np.uint16 if comp == 5123 else np.uint32
        # los de fuera, en el mismo sitio (caben: son menos)
        g.escribir(idx_acc, ext.reshape(-1).astype(dt))
        a["count"] = int(ext.size)
        # los de dentro, al final del búfer
        datos_in = inn.reshape(-1).astype(dt).tobytes()
        while len(g.bin) % 4:
            g.bin += b"\0"
        off = len(g.bin)
        g.bin += datos_in
        j["bufferViews"].append({"buffer": 0, "byteOffset": off, "byteLength": len(datos_in), "target": 34963})
        j["accessors"].append({"bufferView": len(j["bufferViews"]) - 1, "componentType": comp, "count": int(inn.size), "type": "SCALAR"})
        prim = {k: v for k, v in pr.items() if k != "indices"}
        prim["attributes"] = dict(pr["attributes"])
        prim["indices"] = len(j["accessors"]) - 1
        j["meshes"].append({"name": nombre + "_dentro", "primitives": [prim]})
        nuevo_nombre = "%s_%s_muroDentro" % (partes[0], partes[1])
        # si ya hay uno para esta planta (de otro muro), se añade como otro nodo con sufijo
        usados = [n.get("name", "") for n in j["nodes"]] + [x["name"] for x in nuevos]
        k = 2
        base = nuevo_nombre
        while nuevo_nombre in usados:
            nuevo_nombre = "%s%d" % (base, k)
            k += 1
        nuevos.append({"name": nuevo_nombre, "mesh": len(j["meshes"]) - 1})
        print("%-22s fuera %5d · dentro %5d → %s" % (nombre, len(ext), n_in, nuevo_nombre))
    for nd in nuevos:
        j["nodes"].append(nd)
        j["scenes"][j.get("scene", 0)]["nodes"].append(len(j["nodes"]) - 1)
    j["buffers"][0]["byteLength"] = len(g.bin)
    g.guardar()


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
