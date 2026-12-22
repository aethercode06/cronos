"""Quita de casa.glb las hojas de puerta del plano que quedaron en las puertas cerradas y blindadas.
La exportación del plano saca todas las hojas abiertas (ap = 0.9), pero puertas.py buscaba las de «cerrada» y
«blindada» en su sitio (ap = 0): quedaba una hoja fantasma, sin choque, abierta dentro de la sala.
Uso: python3 tools/greywood/hojas_sobrantes.py engine [--ver]"""
import json, struct, sys, math
import numpy as np
raiz = sys.argv[1]; ver = "--ver" in sys.argv
f = raiz + "/greywood/modelos/casa.glb"
b = bytearray(open(f, "rb").read())
jl = struct.unpack("<I", b[12:16])[0]
j = json.loads(bytes(b[20:20 + jl])); o = 28 + jl
d = json.load(open(raiz + "/greywood/puertas.json"))
d = d if isinstance(d, list) else d["puertas"]
total = 0
for n in j["nodes"]:
    if "mesh" not in n:
        continue
    for pr in j["meshes"][n["mesh"]]["primitives"]:
        a = j["accessors"][pr["attributes"]["POSITION"]]; v = j["bufferViews"][a["bufferView"]]
        p = np.frombuffer(b, np.float32, a["count"] * 3, o + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, 3)
        ia = j["accessors"][pr["indices"]]; iv = j["bufferViews"][ia["bufferView"]]
        dt = {5123: np.uint16, 5125: np.uint32}[ia["componentType"]]
        ix = np.frombuffer(b, dt, ia["count"], o + iv.get("byteOffset", 0) + ia.get("byteOffset", 0)).reshape(-1, 3)
        T = p[ix]
        for x in d:
            if x["k"] not in ("cerrada", "blindada"):
                continue
            nn = np.array(x["n"], float)
            for h in x["hojas"]:
                di = np.array(h["dir"], float); pv = np.array(h["piv"], float)
                for s in (1, -1):
                    dh = di * math.cos(0.9) + nn * s * math.sin(0.9)
                    pe = np.array([-dh[1], dh[0]])
                    q = T[:, :, [0, 2]] - pv
                    al = q @ dh; tr = q @ pe
                    k = ((al > 0.0) & (al < h["ancho"] + 0.1) & (np.abs(tr) < 0.068)).all(1) & (T[:, :, 1] > x["y0"] - 0.02).all(1) & (T[:, :, 1] < x["y0"] + 2.4).all(1)
                    # solo si ahí hay una hoja de verdad: caras que llegan lejos de la bisagra
                    if not k.any() or al[k].max() < h["ancho"] * 0.7:
                        continue
                    print(n["name"], x["id"], x["lado_n"], "|", x["lado_menos_n"], int(k.sum()), "caras; largo", al[k].min().round(2), al[k].max().round(2), "grosor", tr[k].min().round(2), tr[k].max().round(2))
                    total += int(k.sum())
                    if not ver:
                        ix2 = ix.copy(); ix2[k] = ix2[k][:, :1]
                        ini = o + iv.get("byteOffset", 0) + ia.get("byteOffset", 0)
                        b[ini:ini + ix2.nbytes] = ix2.astype(dt).tobytes()
                        ix = ix2; T = p[ix].copy()
if not ver:
    open(f, "wb").write(b)
print(total, "caras")
