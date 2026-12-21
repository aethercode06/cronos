#!/usr/bin/env python3
"""Máscara del suelo de fuera: greywood/texturas/mascara_suelo.png.

  python3 mascara_suelo.py <engine>

Los caminos y el claro de la casa eran mallas planas encima del suelo del bosque, con bordes rectos y duros. Aquí se
pintan desde arriba (de las mallas terreno_Lx_camino y terreno_Lx_hierba de terreno.glb) como DISTANCIA AL BORDE en
metros: R = camino (±1,5 m: 0,5 = el borde de la malla), G = claro (±4 m). Las esquinas del camino se redondean un
poco. El suelo (greywood/suelo_mezcla.gdshader) decide con eso, con ruido y con la altura de cada textura dónde va
barro, tierra, hierba u hojas: bordes difuminados e irregulares. La caja que cubre va en CAJA (también en
greywood.gd, MASCARA_CAJA).
"""
import json
import os
import struct
import sys

import cv2
import numpy as np

CAJA = (-210.0, -85.0, 50.0, 160.0)   # x0, z0, x1, z1
N = 1024   # campo de distancias: con 25 cm por punto sigue saliendo liso (se interpola bien)
R_CAMINO = 1.5
R_CLARO = 4.0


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


def pintar(j, binario, sufijo):
    x0, z0, x1, z1 = CAJA
    sx = N / (x1 - x0)
    sz = N / (z1 - z0)
    m = np.zeros((N, N), np.uint8)
    for nd in j["nodes"]:
        if "mesh" not in nd or not nd.get("name", "").endswith(sufijo):
            continue
        for pr in j["meshes"][nd["mesh"]]["primitives"]:
            pos = vista(j, binario, pr["attributes"]["POSITION"]).astype(float)
            idx = vista(j, binario, pr["indices"]).astype(int).reshape(-1, 3)
            for t in pos[idx]:
                pts = np.array([[(p[0] - x0) * sx * 16, (p[2] - z0) * sz * 16] for p in t], np.int32)
                cv2.fillPoly(m, [pts], 255, lineType=cv2.LINE_8, shift=4)
    return m, (sx + sz) * 0.5


def distancia(m, px_m, rango, redondeo_m=0.0):
    """Distancia con signo al borde (m), >0 dentro, codificada en 0..255 con 128 = borde y ±rango."""
    if redondeo_m > 0:
        k = int(redondeo_m * px_m) * 2 + 1
        disco = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (k, k))
        m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, disco)
    dentro = cv2.distanceTransform((m > 0).astype(np.uint8), cv2.DIST_L2, 5) / px_m
    fuera = cv2.distanceTransform((m == 0).astype(np.uint8), cv2.DIST_L2, 5) / px_m
    d = np.where(m > 0, dentro - 0.5 / px_m, -(fuera - 0.5 / px_m))
    d = cv2.GaussianBlur(d.astype(np.float32), (0, 0), max(0.6, 0.15 * px_m))
    return np.clip(np.round(127.5 + d / rango * 127.5), 0, 255).astype(np.uint8)


def main():
    eng = sys.argv[1]
    j, binario = glb(os.path.join(eng, "greywood/modelos/terreno.glb"))
    cam, px_m = pintar(j, binario, "_camino")
    cla, _ = pintar(j, binario, "_hierba")
    r = distancia(cam, px_m, R_CAMINO, redondeo_m=0.9)
    g = distancia(cla, px_m, R_CLARO)
    out = os.path.join(eng, "greywood/texturas/mascara_suelo.png")
    # PNG en orden BGR de OpenCV: azul 0, verde = G, rojo = R
    cv2.imwrite(out, np.dstack([np.zeros_like(r), g, r]))
    print("mascara_suelo: %dx%d, %.1f cm por punto, camino %.1f %%, claro %.1f %% -> %s" % (
        N, N, 100.0 / px_m, (cam > 0).mean() * 100, (cla > 0).mean() * 100, out))


if __name__ == "__main__":
    main()
