#!/usr/bin/env python3
"""De todos los modelos que aligera ligeros.cpp, cuáles merece la pena llevar en la actualización: lo que ahorran en pantalla y en las sombras por
cada KB. Deja /tmp/lig/van.json (y dice cuánto pesará). python3 elige.py /tmp/lig [parte del ahorro que se quiere, 0.95]"""
import json, struct, sys, zlib
import numpy as np
D = sys.argv[1]
QUIERO = float(sys.argv[2]) if len(sys.argv) > 2 else 0.95
U = 2.5 / 3088 * 1.8
FUERA = {"casa", "terreno", "muebles", "Evan"}      # la casa se parte en trozos al cargar (GwLigero); las manos, igual que estaban

PESA = {"Damian": 8.0, "Madre": 8.0, "Vida": 3.0, "Exterior": 0.6, "Lugares": 0.5, "Paranormal": 0.6, "Inventos": 0.7, "Trampas": 0.8}


def lee(f):
    b = np.fromfile(f, dtype=np.uint32)
    e = b.view(np.float32)
    p = 0

    def u():
        nonlocal p
        p += 1
        return int(b[p - 1])

    def ix():
        nonlocal p
        n = u()
        p += n
        return b[p - n:p]
    r = []
    for _ in range(u()):
        base = ix()
        L = []
        for k in range(u()):
            er = float(e[p])
            p += 1
            L.append((er, ix()))
        sb = ix()
        r.append((base, L, sb, [ix() for k in range(u())]))
    return r


van = []
for d in json.load(open(D + "/lista.json")):
    if set(d["donde"]) <= FUERA:
        continue
    N = lee(f"{D}/{d['f']}.lod")
    esc = d["escala"] * d.get("bias", 1)
    ahorro = 0.0
    for dist, w in ((1.5, 1.0), (3, 1.5), (6, 1.5), (10, 1.0)):
        for s, n in zip(d["sup"], N):
            t = s["t"]
            for x in s["lods"]:
                if x[0] * esc > dist * U:
                    break
                t = x[1]
            q, so = len(n[0]) / 3, len(n[2]) / 3
            for k, x in enumerate(n[1]):
                if x[0] * esc > dist * U:
                    break
                q = len(x[1]) / 3
                if n[3]:
                    so = len(n[3][k]) / 3
            ahorro += w * ((t - q) + 0.7 * (t - (so or q)))
    ahorro *= min(d["veces"], 4) ** 0.7
    # lo que sale en los peores momentos (ellos dos, con la sombra de dos o tres luces a la vez) cuenta más; lo de fuera, menos
    ahorro *= max(PESA.get(x, 1.0) for x in d["donde"])
    peso = 0
    for s, n in zip(d["sup"], N):
        nv = len(np.unique(np.concatenate([n[0]] + [x[1] for x in n[1]]))) if len(n[0]) else 0
        ns = len(np.unique(n[2])) if len(n[2]) else 0
        ni = len(n[0]) + sum(len(x[1]) for x in n[1]) + len(n[2]) + sum(len(x) for x in {id(q): q for q in n[3]}.values())
        peso += nv * (44 if d["piel"] else 18) * 0.8 + ns * 8 * 0.8 + ni * 2 * 0.55
    van.append((ahorro, peso, d))
van.sort(key=lambda x: -x[0] / max(x[1], 1))
tot = sum(max(0, x[0]) for x in van)
ac = pe = 0.0
sale = []
for a, p, d in van:
    if a <= 0 or ac > tot * QUIERO:
        continue
    ac += a
    pe += p
    sale.append(d)
    if len(sale) % 40 == 0:
        print(f"{len(sale):4d} modelos · {100 * ac / tot:5.1f} % del ahorro · {pe / 1e6:5.1f} MB")
print(f"{len(sale):4d} modelos de {len(van)} · {100 * ac / tot:5.1f} % del ahorro · {pe / 1e6:5.1f} MB")
json.dump(sale, open(D + "/van.json", "w"))
