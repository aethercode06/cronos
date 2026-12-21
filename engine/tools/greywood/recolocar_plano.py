"""Recoloca los muebles del plano que amueblar.py puso girados (miraban a la pared corta en vez de a la larga):
las dos filas de estanterías del almacén del sótano (un solo mueble atravesado delante de la puerta secreta), la
estantería de la despensa y la bañera del baño (de través en medio del baño).

    python3 tools/greywood/recolocar_plano.py <carpeta engine>      (reescribe greywood/amueblado.json)

Se puede repetir: quita los muebles del plano que haya en cada caja y los vuelve a poner.
"""
import sys, os, json, math
ENG = sys.argv[1] if len(sys.argv) > 1 else "."
sys.argv = [sys.argv[0], ENG]
sys.path.insert(0, os.path.join(ENG, "tools/greywood"))
import amueblar as A  # noqa: E402
from shapely.geometry import box, Polygon  # noqa: E402

# planta, caja del plano (x0, z0, x1, z1), modelo, frente, tramos a lo largo del frente ((desde, hasta) en el eje
# largo), alto del plano
ARREGLOS = [
    # almacén: dos filas de estanterías mirando al pasillo entre ellas; libre delante de la puerta secreta (su hoja
    # barre hasta x = -11,8)
    ("-1", (-12.0, -6.6, -6.0, -6.2), "Shelf_01", (0, 1), [(-11.4, -6.0)], 2.2),
    ("-1", (-12.0, -3.6, -6.0, -3.2), "Shelf_01", (0, -1), [(-11.4, -6.0)], 2.2),
    # despensa: contra la pared de la cocina, sin tapar la puerta
    ("0", (5.5, -8.4, 5.9, -5.2), "Shelf_01", (-1, 0), [(-6.4, -5.3)], 2.2),
    # baño: la bañera a lo largo de la pared del fondo (el modelo es largo en su eje de frente: va de lado)
    ("1", (-5.9, -8.9, -4.2, -8.1), "bano_old_bathtube", (1, 0), "uno", 0.65),
]


def huella(p):
    inf = A.info(os.path.basename(p["m"]))
    tam, mn = inf["tam"], inf["mn"]
    s = p.get("s", [1, 1, 1])
    r = p["r"]
    pts = []
    for x in (mn[0], mn[0] + tam[0]):
        for z in (mn[2], mn[2] + tam[2]):
            X, Z = x * s[0], z * s[2]
            pts.append((p["p"][0] + X * math.cos(r) + Z * math.sin(r), p["p"][2] - X * math.sin(r) + Z * math.cos(r)))
    return Polygon(pts).convex_hull


def main():
    ruta = os.path.join(ENG, "greywood/amueblado.json")
    a = json.load(open(ruta))
    piezas = a["piezas"]
    y_de = {lv: v["y"] for lv, v in A.NIV.items()}
    for lv, caja, modelo, f, tramos, alto in ARREGLOS:
        b = box(*caja).buffer(0.2)
        quitar = [i for i, p in enumerate(piezas) if p.get("t") == "plano" and p["lv"] == lv and b.contains(huella(p).centroid)]
        for i in reversed(quitar):
            print("quito ", piezas[i]["m"].split("/")[-1], piezas[i]["p"])
            del piezas[i]
        x0, z0, x1, z1 = caja
        fondo = (x1 - x0) if f[0] != 0 else (z1 - z0)
        sala = A.sala_de(lv, (x0 + x1) / 2, (z0 + z1) / 2)
        tg = A.tam_girado(modelo)
        if tramos == "uno":
            # un solo mueble en el centro de la caja, mirando a f (su ancho a lo ancho de la caja y su fondo a lo largo)
            ancho_c = (z1 - z0) if f[0] != 0 else (x1 - x0)
            esc = A.ajustar(modelo, ancho_c * 0.97, fondo * 0.95, alto, libre_alto=False)
            A.PIEZAS = []
            A.poner(modelo, ((x0 + x1) / 2, (z0 + z1) / 2), y_de[lv], f, esc, lv, sala, choca=False, tag="plano")
            for p in A.PIEZAS:
                print("pongo ", p["m"].split("/")[-1], p["p"], "giro", p["r"], "escala", p.get("s"))
                piezas.append(p)
            continue
        for t0, t1 in tramos:
            ancho = t1 - t0
            n = max(1, round(ancho / tg[0])) if ancho > tg[0] * 1.45 else 1
            cada = ancho / n
            esc = A.ajustar(modelo, cada * 0.97, fondo * 0.95, alto, libre_alto=False)
            A.PIEZAS = []
            for k in range(n):
                t = t0 + cada * (k + 0.5)
                # a lo largo del frente: x si mira en z, z si mira en x; pegado a la espalda de su caja
                if f[0] == 0:
                    cx, cz = t, (z0 + z1) / 2
                else:
                    cx, cz = (x0 + x1) / 2, t
                tgs = tg[2] * esc[2]
                atras = fondo / 2 - tgs / 2
                c = (cx - f[0] * atras, cz - f[1] * atras)
                A.poner(modelo, c, y_de[lv], f, esc, lv, sala, choca=False, tag="plano")
            for p in A.PIEZAS:
                print("pongo ", p["m"].split("/")[-1], p["p"], "giro", p["r"], "escala", p.get("s"))
                piezas.append(p)
    json.dump(a, open(ruta, "w"), ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
