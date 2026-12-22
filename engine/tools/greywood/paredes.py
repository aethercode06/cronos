"""Paredes de Greywood: el mapa de la casa para el shader de paredes y los papeles pintados de cada sala.

Uso: python3 paredes.py <engine>

Escribe:
- greywood/texturas/mapa_casa.png: un cuadro de 400×400 píxeles (10 cm cada uno) por planta, en el orden de PLANTAS:
    R = distancia al muro más cercano (cm), G = distancia al mueble más cercano (cm),
    B = acabado de la sala (índice de ACABADOS), A = alto del mueble más cercano (cm sobre el suelo).
  Con él, el shader de paredes (greywood/paredes.gdshader) sabe qué papel lleva cada cara de muro (la sala que tiene
  delante), y oscurece los rincones, el suelo junto a las paredes y alrededor de los muebles (oclusión ambiental).
- greywood/texturas/papeles_color.jpg: las capas de color (papeles pintados, yeso, azulejo, ladrillo, hormigón),
  4×4 cuadros de 1024 que Godot importa como Texture2DArray.
- greywood/texturas/papeles_normal.jpg: los relieves (5 capas en fila).
- greywood/paredes.json: los acabados (para el shader y para las molduras de greywood/paredes.gd) y dónde va cada planta.
"""
import json, math, os, sys
import numpy as np
from PIL import Image
from matplotlib.path import Path

ENGINE = sys.argv[1] if len(sys.argv) > 1 else "."
GW = os.path.join(ENGINE, "greywood")
ZT = os.path.join(ENGINE, "zarek", "texturas")
GT = os.path.join(GW, "texturas")

PLANTAS = ["-2", "-1", "0", "1", "2"]
ORIGEN = {"-2": (-17.0, -52.0), "-1": (-17.0, -17.0), "0": (-17.0, -17.0), "1": (-17.0, -17.0), "2": (-17.0, -17.0)}
N = 400          # píxeles por lado de cada cuadro
PX = 0.1         # metros por píxel

# capas de color (Texture2DArray): [nombre, archivo, cómo hacerla cuadrada]
CAPAS = [
    ("damasco_rojo", ZT + "/papeles/damasco_rojo.jpg", None),
    ("damasco_verde", ZT + "/papeles/damasco_verde.jpg", None),
    ("medallones_oro", ZT + "/papeles/medallones_oro.jpg", None),
    ("tartan", ZT + "/papeles/tartan.jpg", None),
    ("floral_rosa", ZT + "/papeles/floral_rosa.jpg", None),
    ("lirios_azul", ZT + "/papeles/lirios_azul.jpg", None),
    ("floral_palido", ZT + "/papeles/floral_palido.jpg", None),
    ("estrellas_ninos", ZT + "/papeles/estrellas_ninos.jpg", None),
    ("rombos_ocre", ZT + "/papeles/rombos_ocre.jpg", None),
    ("enredadera", ZT + "/papeles/enredadera.jpg", None),
    ("damasco_crema", ZT + "/papeles/damasco_crema.jpg", None),
    ("floral_azul", ZT + "/papeles/floral_azul.jpg", None),
    ("yeso", ZT + "/PaintedPlaster017/color.jpg", "doble_alto"),
    ("azulejo", ZT + "/Tiles141/color.jpg", None),
    ("ladrillo", ZT + "/Bricks097/color.jpg", "doble_alto"),
    ("hormigon", GT + "/pbr/Concrete036/color.jpg", None),
]
CAPA = {c[0]: i for i, c in enumerate(CAPAS)}
NORMALES = [
    ("papel", ZT + "/Wallpaper001C/normal.jpg", None),
    ("yeso", ZT + "/PaintedPlaster017/normal.jpg", "doble_alto"),
    ("azulejo", ZT + "/Tiles141/normal.jpg", None),
    ("ladrillo", ZT + "/Bricks097/normal.jpg", "doble_alto"),
    ("hormigon", GT + "/pbr/Concrete036/normal.jpg", None),
]
NORMAL = {c[0]: i for i, c in enumerate(NORMALES)}

# acabados: arriba (papel o lo que sea), abajo (azulejo, ladrillo…) hasta «corte» m sobre el suelo, tintes, metros por
# repetición, desgaste (papel que se cae, manchas), y qué molduras de madera lleva (paredes.gd)
def A(nombre, capa, esc=1.6, tinte=(1, 1, 1), abajo=None, corte=0.0, esc_abajo=1.0, tinte_abajo=(1, 1, 1),
      desgaste=0.5, molduras="todas"):
    nr = "papel" if capa not in ("yeso", "azulejo", "ladrillo", "hormigon") else capa
    na = "papel" if (abajo or capa) not in ("yeso", "azulejo", "ladrillo", "hormigon") else (abajo or capa)
    return {"nombre": nombre, "capa": CAPA[capa], "abajo": CAPA[abajo] if abajo else -1, "corte": corte,
            "tinte": list(tinte), "tinte_abajo": list(tinte_abajo), "esc": esc, "esc_abajo": esc_abajo,
            "desgaste": desgaste, "normal": NORMAL[nr], "normal_abajo": NORMAL[na], "molduras": molduras}

ACABADOS = [
    # 0: dentro de un muro (los cantos de las ventanas) y lo que no es de ninguna sala
    A("canto", "yeso", 1.4, (0.5, 0.48, 0.44), desgaste=0.6, molduras="ninguna"),
    # 1: el hueco de una puerta (sus cantos)
    A("hueco", "yeso", 1.4, (0.5, 0.47, 0.43), desgaste=0.4, molduras="ninguna"),
    A("salon_noble", "medallones_oro", 1.7, (0.82, 0.78, 0.7), desgaste=0.55, molduras="arrimadero"),
    A("vestibulo", "damasco_rojo", 1.8, (0.85, 0.8, 0.78), desgaste=0.6, molduras="arrimadero"),
    A("comedor", "damasco_rojo", 1.8, (0.78, 0.74, 0.72), desgaste=0.55, molduras="arrimadero"),
    A("biblioteca", "damasco_verde", 1.8, (0.85, 0.85, 0.82), desgaste=0.5, molduras="arrimadero"),
    A("oficina", "tartan", 1.4, (0.85, 0.82, 0.8), desgaste=0.5, molduras="arrimadero"),
    A("pasillo", "rombos_ocre", 1.5, (0.82, 0.78, 0.72), desgaste=0.7, molduras="arrimadero"),
    A("pasillo_alto", "damasco_crema", 1.8, (0.8, 0.76, 0.7), desgaste=0.65, molduras="arrimadero"),
    A("padres", "floral_rosa", 1.5, (0.82, 0.78, 0.76), desgaste=0.6, molduras="guardasilla"),
    A("invitados", "lirios_azul", 1.5, (0.82, 0.8, 0.8), desgaste=0.6, molduras="guardasilla"),
    A("dormitorio", "floral_palido", 1.5, (0.82, 0.78, 0.74), desgaste=0.65, molduras="guardasilla"),
    A("nino", "estrellas_ninos", 1.4, (0.8, 0.78, 0.76), desgaste=0.95, molduras="guardasilla"),
    A("ropero", "enredadera", 1.5, (0.8, 0.76, 0.7), desgaste=0.6, molduras="zocalo"),
    A("cerrada", "damasco_crema", 1.8, (0.72, 0.66, 0.58), desgaste=0.95, molduras="zocalo"),
    A("cerrada_azul", "floral_azul", 1.5, (0.72, 0.7, 0.68), desgaste=0.95, molduras="zocalo"),
    A("archivo", "damasco_verde", 1.8, (0.72, 0.72, 0.68), desgaste=0.8, molduras="zocalo"),
    A("cocina", "yeso", 1.4, (0.52, 0.47, 0.38), abajo="azulejo", corte=1.5, esc_abajo=1.2,
      tinte_abajo=(0.68, 0.64, 0.53), desgaste=0.7, molduras="ninguna"),
    A("bano", "yeso", 1.4, (0.55, 0.53, 0.46), abajo="azulejo", corte=1.35, esc_abajo=1.2,
      tinte_abajo=(0.72, 0.7, 0.62), desgaste=0.75, molduras="ninguna"),
    A("servicio", "yeso", 1.4, (0.55, 0.51, 0.44), desgaste=0.8, molduras="zocalo"),
    A("buhardilla", "yeso", 1.4, (0.48, 0.45, 0.4), desgaste=1.0, molduras="ninguna"),
    A("sotano", "ladrillo", 2.2, (0.62, 0.55, 0.5), desgaste=0.6, molduras="ninguna"),
    A("contencion", "hormigon", 2.5, (0.6, 0.6, 0.58), abajo="azulejo", corte=1.8, esc_abajo=1.2,
      tinte_abajo=(0.75, 0.74, 0.7), desgaste=0.8, molduras="ninguna"),
]
ACA = {a["nombre"]: i for i, a in enumerate(ACABADOS)}

SALAS = {
    "Vestíbulo y escalera principal": "vestibulo",
    "Pasillo trasero": "pasillo",
    "Salón": "salon_noble",
    "Guardarropa": "ropero",
    "Aseo": "bano",
    "Oficina del padre": "oficina",
    "Biblioteca": "biblioteca",
    "Comedor": "comedor",
    "Antecocina": "cocina",
    "Cocina": "cocina",
    "Despensa": "servicio",
    "Acceso al sótano": "servicio",
    "Lavadero": "bano",
    "Pasillo de la segunda planta": "pasillo_alto",
    "Habitación de los padres": "padres",
    "Vestidor": "ropero",
    "Baño de los padres": "bano",
    "Antigua habitación de Damian": "nino",
    "Baño": "bano",
    "Pasillo este": "pasillo_alto",
    "Dormitorio de invitados": "invitados",
    "Dormitorio": "dormitorio",
    "Baño principal": "bano",
    "Ropero": "ropero",
    "Pasillo de la tercera planta": "pasillo",
    "Buhardilla": "buhardilla",
    "Habitación cerrada de la torre": "cerrada",
    "Archivo": "archivo",
    "Zona de mantenimiento": "buhardilla",
    "Almacenes": "buhardilla",
    "Habitación cerrada": "cerrada_azul",
    "Pasillo del sótano": "sotano",
    "Taller de Damian": "sotano",
    "Zona de contención": "contencion",
    "Almacén": "sotano",
    "Instalaciones": "sotano",
    "Pasadizo oculto": "sotano",
}


def cuadrada(ruta, modo, lado=1024):
    im = Image.open(ruta).convert("RGB")
    if modo == "doble_alto":
        # textura 2:1 (más ancha que alta): dos copias una encima de otra, así no se deforma
        w, h = im.size
        d = Image.new("RGB", (w, h * 2))
        d.paste(im, (0, 0))
        d.paste(im, (0, h))
        im = d
    return im.resize((lado, lado), Image.LANCZOS)


def capas():
    lado = 1024
    col = Image.new("RGB", (lado * 4, lado * 4))
    for i, (nom, ruta, modo) in enumerate(CAPAS):
        col.paste(cuadrada(ruta, modo, lado), ((i % 4) * lado, (i // 4) * lado))
    col.save(os.path.join(GT, "papeles_color.jpg"), quality=90)
    nor = Image.new("RGB", (lado * len(NORMALES), lado))
    for i, (nom, ruta, modo) in enumerate(NORMALES):
        nor.paste(cuadrada(ruta, modo, lado), (i * lado, 0))
    nor.save(os.path.join(GT, "papeles_normal.jpg"), quality=92)


def dist_segmento(px, pz, a, b):
    ax, az = a
    bx, bz = b
    dx, dz = bx - ax, bz - az
    l2 = dx * dx + dz * dz
    if l2 < 1e-9:
        return np.hypot(px - ax, pz - az)
    t = np.clip(((px - ax) * dx + (pz - az) * dz) / l2, 0.0, 1.0)
    return np.hypot(px - (ax + t * dx), pz - (az + t * dz))


def main():
    datos = json.load(open(os.path.join(GW, "datos.json")))
    amu = json.load(open(os.path.join(GW, "amueblado.json")))
    niveles = datos["niveles"]
    mapa = np.zeros((N, N * len(PLANTAS), 4), np.uint8)
    for ti, lv in enumerate(PLANTAS):
        x0, z0 = ORIGEN[lv]
        suelo = float(niveles[lv]["y"])
        ii, jj = np.meshgrid(np.arange(N), np.arange(N))   # ii = columna (x), jj = fila (z)
        px = x0 + (ii + 0.5) * PX
        pz = z0 + (jj + 0.5) * PX
        # muros (y columnas): distancia a su cara
        dm = np.full((N, N), 99.0)
        for m in datos["muros"]:
            if m[0] != lv:
                continue
            d = dist_segmento(px, pz, (m[1], m[2]), (m[3], m[4])) - float(m[5]) * 0.5
            dm = np.minimum(dm, d)
        for c in datos.get("columnas", []):
            if abs(float(c["y0"]) - suelo) > 0.3:
                continue
            dm = np.minimum(dm, np.hypot(px - c["x"], pz - c["z"]) - float(c["r"]))
        # muebles: cajas de choque que salen del suelo (de amueblado y del plano)
        df = np.full((N, N), 99.0)
        alto = np.zeros((N, N))
        cajas = []
        for ch in amu["choques"]:
            x, y, z, sx, sy, sz, r = ch
            base = y - sy * 0.5
            if abs(base - suelo) > 0.3 or sy < 0.3:
                continue
            cajas.append((x, z, sx * 0.5, sz * 0.5, r, base + sy - suelo))
        for mb in datos["muebles"]:
            if mb[0] != lv or float(mb[6]) < 0.3 or abs(float(mb[1]) - suelo) > 0.3:
                continue
            cajas.append(((mb[2] + mb[4]) * 0.5, (mb[3] + mb[5]) * 0.5, abs(mb[4] - mb[2]) * 0.5, abs(mb[5] - mb[3]) * 0.5,
                          0.0, float(mb[6])))
        for (cx, cz, hx, hz, r, h) in cajas:
            dx, dz = px - cx, pz - cz
            lx = dx * math.cos(r) - dz * math.sin(r)
            lz = dx * math.sin(r) + dz * math.cos(r)
            qx, qz = np.abs(lx) - hx, np.abs(lz) - hz
            d = np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0)
            mas = d < df
            df = np.where(mas, d, df)
            alto = np.where(mas, h, alto)
        # acabado: porches primero (fuera), luego las salas; dentro de los muros, «canto»; los huecos de las puertas
        aca = np.zeros((N, N), np.uint8)
        pts = np.stack([px.ravel(), pz.ravel()], 1)
        salas = [s for s in datos["salas"] if s["lv"] == lv]
        salas.sort(key=lambda s: 0 if s["t"] == "porche" else 1)
        for s in salas:
            nom = SALAS.get(s["n"])
            if nom is None:
                continue
            dentro = Path(s["p"]).contains_points(pts).reshape(N, N)
            aca[dentro] = ACA[nom]
        aca[dm < 0.0] = ACA["canto"]
        for pu in datos["puertas"]:
            if pu["lv"] != lv:
                continue
            ax, az = pu["a"]
            # dirección: la del muro en cuya línea cae la puerta
            mejor = None
            for m in datos["muros"]:
                if m[0] != lv:
                    continue
                dx, dz = m[3] - m[1], m[4] - m[2]
                ln = math.hypot(dx, dz)
                if ln < 1e-6:
                    continue
                ux, uz = dx / ln, dz / ln
                off = abs((ax - m[1]) * uz - (az - m[2]) * ux)
                if off < 0.08 and (mejor is None or off < mejor[0]):
                    mejor = (off, ux, uz, float(m[5]))
            if mejor is None:
                continue
            _, ux, uz, g = mejor
            al = (px - ax) * ux + (pz - az) * uz
            tr = (px - ax) * -uz + (pz - az) * ux
            hueco = (np.abs(al) < float(pu["w"]) * 0.5 + 0.03) & (np.abs(tr) < g * 0.5 + 0.12)
            aca[hueco] = ACA["hueco"]
        sl = np.s_[:, ti * N:(ti + 1) * N]
        mapa[sl][..., 0] = np.clip(np.round(np.maximum(dm, 0.0) * 100.0), 0, 255).astype(np.uint8)
        mapa[sl][..., 1] = np.clip(np.round(np.maximum(df, 0.0) * 100.0), 0, 255).astype(np.uint8)
        mapa[sl][..., 2] = aca
        mapa[sl][..., 3] = np.clip(np.round(alto * 100.0), 0, 255).astype(np.uint8)
        print("planta %s: %d muebles, salas %s" % (lv, len(cajas), sorted(set(int(v) for v in np.unique(aca)))))
    Image.fromarray(mapa, "RGBA").save(os.path.join(GT, "mapa_casa.png"))
    capas()
    # techo visible de cada planta (m sobre su suelo): la cara de abajo del suelo de la planta de arriba (losas de 18 cm)
    techos = {}
    for i, lv in enumerate(PLANTAS):
        y = float(niveles[lv]["y"])
        arriba = [float(niveles[o]["y"]) for o in PLANTAS if float(niveles[o]["y"]) > y + 1.0]
        techos[lv] = round((min(arriba) - 0.18 - y) if arriba and lv != "-2" else float(niveles[lv]["h"]) - 0.18, 3)
    sal = {"plantas": PLANTAS, "origen": {k: list(v) for k, v in ORIGEN.items()}, "px": PX, "n": N, "techos": techos,
           "suelos": {lv: float(niveles[lv]["y"]) for lv in PLANTAS}, "altos": {lv: float(niveles[lv]["h"]) for lv in PLANTAS},
           "acabados": ACABADOS, "salas": SALAS, "capas": [c[0] for c in CAPAS], "normales": [c[0] for c in NORMALES]}
    json.dump(sal, open(os.path.join(GW, "paredes.json"), "w"), ensure_ascii=False, indent=1)
    print("mapa_casa.png, papeles_color.jpg, papeles_normal.jpg y paredes.json listos")


if __name__ == "__main__":
    main()
