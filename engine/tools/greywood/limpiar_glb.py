"""Quita el parpadeo de caras pegadas en los GLB de Greywood (exportados del plano en HTML).

Dos casos:
- Caras en contacto (dos caras en el mismo plano mirando en sentidos contrarios, como la espalda de una zanca contra la
  pared): la que queda tapada del todo por caras opacas del otro lado se borra (triángulo degenerado). Con la linterna,
  esas caras daban rayas de sombra.
- Caras en el mismo plano y mirando al mismo lado (un adorno al ras de la pared): el adorno se adelanta 3 mm.

Uso: python3 limpiar_glb.py casa.glb muebles.glb ... (los reescribe en su sitio; mira todos juntos).
     --comparar=salida.json: no escribe nada; guarda las caras que el criterio viejo (cuatro puntos sueltos) borraba
     y el nuevo no (huecos que se abrieron en suelos y paredes).

Una cara se borra solo si las caras del otro lado la tapan ENTERA (por área). Antes bastaba con que sus tres esquinas
y su centro cayeran cada uno dentro de alguna: con triángulos grandes (el suelo de una sala) las esquinas caían bajo
los pies de los muros y el centro bajo un mueble, y se borraba medio suelo (la zona de mantenimiento, el taller de
Damian y un trozo de la biblioteca tenían un agujero por el que se caía Evan).
Las mallas de los GLB no llevan transformación (vértices en coordenadas del mundo) y tienen una sola primitiva.
"""
import json, struct, sys, collections
import numpy as np
from shapely.geometry import Polygon
from shapely.ops import unary_union

TOL_D = 0.004          # distancia entre planos para contarlos como el mismo (m)
TOL_CONTACTO = 0.001   # caras en contacto: tienen que estar en el mismo plano de verdad (las láminas finas no)
EMPUJE = 0.003         # cuánto se adelanta un adorno al ras (m)
INVISIBLES = ("naranja", "rojo", "morado", "hiedra", "hojas", "pasto", "arbol")
TRANSPARENTES = ("vidrio",)
ESTRUCTURA = ("muroExt", "muroInt", "muroSot", "muroEsc", "muroGab", "suelo_", "techo", "roca", "hormigon")


class Glb:
    def __init__(self, path):
        self.path = path
        b = open(path, "rb").read()
        jl = struct.unpack("<I", b[12:16])[0]
        self.j = json.loads(b[20:20 + jl])
        off = 20 + jl
        bl = struct.unpack("<I", b[off:off + 4])[0]
        self.bin = bytearray(b[off + 8:off + 8 + bl])

    def vista(self, acc_i):
        a = self.j["accessors"][acc_i]
        bv = self.j["bufferViews"][a["bufferView"]]
        comp = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}[a["componentType"]]
        n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        assert bv.get("byteStride", 0) in (0, n * np.dtype(comp).itemsize)
        start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        # copia: con vistas vivas del búfer no se puede alargar (anadir)
        arr = np.frombuffer(self.bin, dtype=comp, count=a["count"] * n, offset=start).copy()
        return arr.reshape(a["count"], n) if n > 1 else arr

    def escribir(self, acc_i, arr):
        a = self.j["accessors"][acc_i]
        bv = self.j["bufferViews"][a["bufferView"]]
        start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        data = np.ascontiguousarray(arr).tobytes()
        self.bin[start:start + len(data)] = data

    def anadir(self, arr, comp, tipo, target, minmax=False):
        """Añade un accesor nuevo al final del búfer (devuelve su índice)."""
        datos_b = np.ascontiguousarray(arr).tobytes()
        while len(self.bin) % 4:
            self.bin.append(0)
        off = len(self.bin)
        self.bin.extend(datos_b)
        self.j["bufferViews"].append({"buffer": 0, "byteOffset": off, "byteLength": len(datos_b), "target": target})
        acc = {"bufferView": len(self.j["bufferViews"]) - 1, "componentType": comp, "count": int(len(arr)), "type": tipo}
        if minmax:
            acc["min"] = [float(v) for v in np.min(arr, axis=0)]
            acc["max"] = [float(v) for v in np.max(arr, axis=0)]
        self.j["accessors"].append(acc)
        self.j["buffers"][0]["byteLength"] = len(self.bin)
        return len(self.j["accessors"]) - 1

    def anadir_triangulos(self, pr, tris, normales):
        """Añade triángulos (lista de 3 puntos, ya en el orden que mira hacia fuera) a una primitiva: vértices e índices
        nuevos en accesores nuevos al final del búfer (los viejos quedan sin usar)."""
        atr = pr["attributes"]
        nv = np.array([p for t in tris for p in t], np.float32).reshape(-1, 3)
        nn = np.repeat(np.array(normales, np.float32).reshape(-1, 3), 3, axis=0)
        n_v0 = self.j["accessors"][atr["POSITION"]]["count"]
        nuevo = {"POSITION": self.anadir(np.vstack([self.vista(atr["POSITION"]).astype(np.float32), nv]), 5126, "VEC3", 34962, True)}
        for k, acc_i in atr.items():
            if k == "POSITION":
                continue
            viejo = self.vista(acc_i)
            if k == "NORMAL":
                extra = nn
            elif k.startswith("TEXCOORD"):
                extra = np.stack([nv[:, 0], nv[:, 2]], 1)
            elif k == "TANGENT":
                extra = np.tile(np.array([1, 0, 0, 1]), (len(nv), 1))
            else:
                extra = np.repeat(viejo[:1], len(nv), axis=0)
            extra = extra.astype(viejo.dtype)
            todo = np.vstack([viejo, extra]) if viejo.ndim > 1 else np.concatenate([viejo, extra])
            nuevo[k] = self.anadir(todo, self.j["accessors"][acc_i]["componentType"], self.j["accessors"][acc_i]["type"], 34962)
        idx = np.concatenate([self.vista(pr["indices"]).astype(np.uint32), np.arange(len(nv), dtype=np.uint32) + n_v0])
        pr["indices"] = self.anadir(idx, 5125, "SCALAR", 34963)
        pr["attributes"] = nuevo

    def guardar(self):
        js = json.dumps(self.j, separators=(",", ":")).encode()
        js += b" " * ((4 - len(js) % 4) % 4)
        bn = bytes(self.bin) + b"\0" * ((4 - len(self.bin) % 4) % 4)
        total = 12 + 8 + len(js) + 8 + len(bn)
        out = struct.pack("<III", 0x46546C67, 2, total) + struct.pack("<I", len(js)) + b"JSON" + js
        out += struct.pack("<I", len(bn)) + b"BIN\0" + bn
        open(self.path, "wb").write(out)


def clave(nombre):
    p = nombre.split("_", 2)
    return p[2] if len(p) >= 3 else nombre


def main(rutas):
    comparar = None
    for r in list(rutas):
        if r.startswith("--comparar="):
            comparar = r.split("=", 1)[1]
            rutas.remove(r)
    glbs = [Glb(r) for r in rutas]
    prims = []  # (glb, nodo, clave, acc_pos, acc_idx, pos, idx)
    for g in glbs:
        for nodo in g.j["nodes"]:
            if "mesh" not in nodo:
                continue
            pr = g.j["meshes"][nodo["mesh"]]["primitives"][0]
            pos = g.vista(pr["attributes"]["POSITION"]).astype(np.float64)
            idx = g.vista(pr["indices"]).astype(np.int64).reshape(-1, 3)
            prims.append([g, nodo.get("name", ""), clave(nodo.get("name", "")), pr["attributes"]["POSITION"], pr["indices"], pos, idx])
    # todos los triángulos
    T, P, L = [], [], []
    for pi, pr in enumerate(prims):
        if pr[2].startswith(INVISIBLES):
            continue
        T.append(pr[5][pr[6]]); P.append(np.full(len(pr[6]), pi)); L.append(np.arange(len(pr[6])))
    T = np.concatenate(T); P = np.concatenate(P); L = np.concatenate(L)
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
    area = np.linalg.norm(n, axis=1) / 2
    ok = area > 1e-6
    T, P, L, n, area = T[ok], P[ok], L[ok], n[ok], area[ok]
    n /= np.linalg.norm(n, axis=1)[:, None]
    # normal canónica (sentido fijo) y sentido de cada cara respecto a ella
    neg = (n[:, 0] < -1e-6) | ((abs(n[:, 0]) <= 1e-6) & (n[:, 1] < -1e-6)) | ((abs(n[:, 0]) <= 1e-6) & (abs(n[:, 1]) <= 1e-6) & (n[:, 2] < 0))
    s = np.where(neg, -1, 1)
    nc = n * s[:, None]
    d = np.einsum("ij,ij->i", nc, T[:, 0])
    eje = np.argmax(abs(nc), axis=1)
    cubos = collections.defaultdict(list)
    for i in range(len(T)):
        cubos[(round(nc[i, 0], 2), round(nc[i, 1], 2), round(nc[i, 2], 2), int(np.floor(d[i] / TOL_D)))].append(i)

    def proy(i, e):
        a = [0, 1, 2]; a.remove(e)
        return T[i][:, a]

    def dentro(pt, tri):
        a, b, c = tri
        def cr(p, q, r): return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
        d1, d2, d3 = cr(a, b, pt), cr(b, c, pt), cr(c, a, pt)
        tol = 1e-7
        return not (((d1 < -tol) or (d2 < -tol) or (d3 < -tol)) and ((d1 > tol) or (d2 > tol) or (d3 > tol)))

    def solapan(p, q):
        for A, B in ((p, q), (q, p)):
            for k in range(3):
                e = A[(k + 1) % 3] - A[k]; ax = np.array([-e[1], e[0]])
                a = A @ ax; b = B @ ax
                if a.max() <= b.min() + 1e-4 or b.max() <= a.min() + 1e-4:
                    return False
        return True

    cubre = collections.defaultdict(list)   # i -> triángulos opacos del otro lado que lo tocan
    alras = []                               # (i, j) caras al ras mirando al mismo lado
    hechos = set()
    for key, idxs in cubos.items():
        cand = list(idxs)
        for dk in (1,):
            cand += cubos.get((key[0], key[1], key[2], key[3] + dk), [])
        if len(cand) < 2:
            continue
        e = eje[idxs[0]]
        pr2 = {i: proy(i, e) for i in cand}
        bb = {i: (pr2[i].min(axis=0), pr2[i].max(axis=0)) for i in cand}
        orden = sorted(cand, key=lambda i: bb[i][0][0])
        act = []
        for i in orden:
            act = [j for j in act if bb[j][1][0] > bb[i][0][0] + 1e-4]
            for j in act:
                if (i, j) in hechos or (j, i) in hechos:
                    continue
                hechos.add((i, j))
                if abs(d[i] - d[j]) > TOL_D:
                    continue
                if bb[i][0][1] >= bb[j][1][1] - 1e-4 or bb[j][0][1] >= bb[i][1][1] - 1e-4:
                    continue
                if not solapan(pr2[i], pr2[j]):
                    continue
                if s[i] != s[j]:
                    if abs(d[i] - d[j]) > TOL_CONTACTO:
                        continue
                    if not prims[P[j]][2].startswith(TRANSPARENTES):
                        cubre[i].append(j)
                    if not prims[P[i]][2].startswith(TRANSPARENTES):
                        cubre[j].append(i)
                elif P[i] != P[j] or True:
                    alras.append((i, j))
            act.append(i)

    borrar = collections.defaultdict(set)   # prim -> triángulos locales
    n_borr = 0
    viejos = []   # los que el criterio viejo borraba y el nuevo no
    for i, js in cubre.items():
        e = eje[i]
        pi = proy(i, e)
        c = pi.mean(axis=0)
        pts = [c + (v - c) * 0.98 for v in pi] + [c]
        if not all(any(dentro(pt, proy(j, e)) for j in js) for pt in pts):
            continue
        # tapada entera: el área de la cara que cubren las del otro lado
        ti = Polygon(pi)
        if ti.area > 1e-9:
            tapa = unary_union([Polygon(proy(j, e)).buffer(0) for j in js]).buffer(1e-5)
            cub = ti.intersection(tapa).area
            if cub < ti.area * 0.995:
                viejos.append((i, ti.area - cub))
                continue
        borrar[P[i]].add(int(L[i])); n_borr += 1
    if comparar:
        sal = []
        for i, falta in viejos:
            pr = prims[P[i]]
            sal.append({"nodo": pr[1], "clave": pr[2], "glb": pr[0].path, "tri": [[float(v) for v in p] for p in T[i]],
                        "n": [float(v) for v in n[i]], "area": float(area[i]), "falta": float(falta), "local": int(L[i])})
        json.dump(sal, open(comparar, "w"))
        print("el criterio viejo borraba %d caras más (%.1f m², %.1f m² sin tapar): %s" % (len(viejos), sum(float(area[i]) for i, _ in viejos),
              sum(f for _, f in viejos), dict(collections.Counter(prims[P[i]][2] for i, _ in viejos).most_common(15))))
        return
    # al ras: se adelanta el adorno (o, si los dos son adorno o los dos estructura, el más pequeño)
    empujar = collections.defaultdict(dict)  # prim -> {vértice: normal}
    n_emp = 0
    for i, j in alras:
        if int(L[i]) in borrar[P[i]] or int(L[j]) in borrar[P[j]]:
            continue
        ei = prims[P[i]][2].startswith(ESTRUCTURA); ej = prims[P[j]][2].startswith(ESTRUCTURA)
        if P[i] == P[j] and prims[P[i]][2] == prims[P[j]][2]:
            continue   # misma malla y mismo material: no se nota
        if ei and not ej: k = j
        elif ej and not ei: k = i
        else: k = i if area[i] < area[j] else j
        for v in prims[P[k]][6][L[k]]:
            empujar[P[k]][int(v)] = n[k]
        n_emp += 1
    # escribir
    tocados = set()
    for pi, locs in borrar.items():
        pr = prims[pi]
        idx = pr[6].copy()
        for t in locs:
            idx[t] = idx[t][0]
        g = pr[0]
        comp = g.j["accessors"][pr[4]]["componentType"]
        g.escribir(pr[4], idx.reshape(-1).astype(np.uint16 if comp == 5123 else np.uint32))
        tocados.add(g.path)
    for pi, vs in empujar.items():
        pr = prims[pi]
        pos = pr[5].copy()
        for v, nn in vs.items():
            pos[v] += nn * EMPUJE
        g = pr[0]
        g.escribir(pr[3], pos.astype(np.float32))
        a = g.j["accessors"][pr[3]]
        a["min"] = pos.min(axis=0).astype(np.float32).tolist(); a["max"] = pos.max(axis=0).astype(np.float32).tolist()
        tocados.add(g.path)
    for g in glbs:
        if g.path in tocados:
            g.guardar()
    resumen = collections.Counter(prims[pi][2] for pi, locs in borrar.items() for _ in locs)
    print("caras tapadas borradas: %d · caras al ras adelantadas: %d" % (n_borr, n_emp))
    print("borradas por material:", dict(resumen.most_common(12)))


if __name__ == "__main__":
    main(sys.argv[1:])
