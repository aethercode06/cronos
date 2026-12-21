"""Arreglos sobre lo que pone amueblar.py (pasarlo siempre después de amueblar.py, sobre su salida):

1. Los muebles del plano que amueblar.py puso girados (miraban a la pared corta en vez de a la larga): las dos filas
   de estanterías del almacén del sótano (un solo mueble atravesado delante de la puerta secreta), la estantería de la
   despensa y la bañera del baño (de través en medio del baño).
2. Lo de los porches que quedó metido en una columna o en la barandilla (el banco del porche delantero).
3. Los visillos de las ventanas en muros que no van a lo largo de x ni de z (los miradores del comedor y del
   dormitorio de invitados, la torre del salón y de la habitación de los padres): amueblar.py los ponía como si el
   muro fuera recto y la mitad quedaban metidos en la pared. Se vuelven a poner a lo largo de su muro de verdad.
4. La cortina del mirador de la biblioteca (el escondite «tras las cortinas»): en el plano era una tabla de 2,6 m
   metida 11 cm en el muro del fondo. Se quita de muebles.glb y se cuelga una cortina de verdad (cortina_gris) que
   cierra el mirador por delante: el escondite queda detrás.

    python3 tools/greywood/recolocar_plano.py <carpeta engine>      (reescribe greywood/amueblado.json)

Nunca cambia el número de cada pieza (vida.cortinas guarda números de pieza): lo que se quita deja su sitio a lo que
se pone y lo que sobra va al final; si hay que borrar alguna, se renumeran las listas que guardan números.
"""
import sys, os, json, math
ENG = sys.argv[1] if len(sys.argv) > 1 else "."
sys.argv = [sys.argv[0], ENG]
sys.path.insert(0, os.path.join(ENG, "tools/greywood"))
import amueblar as A  # noqa: E402
from shapely.geometry import box, Polygon, LineString, Point  # noqa: E402
from shapely.ops import unary_union  # noqa: E402

# planta, caja del plano (x0, z0, x1, z1), modelo, frente, tramos a lo largo del frente ((desde, hasta) en el eje
# largo) o "uno", alto del plano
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

# piezas sueltas que se mueven: modelo, cerca de (x, z), a (x, y, z, giro). El banco del porche delantero estaba en la
# esquina de la escalinata, metido en la última columna y en la barandilla: ahora entre dos columnas, con el respaldo
# junto a la barandilla y mirando a la casa.
MOVER = [
    ("painted_wooden_bench", (-2.38, 11.7), (-3.15, 0.8, 11.33, math.pi)),
]


def huella(p):
    inf = A.info(os.path.basename(p["m"]))
    tam, mn = inf["tam"], inf["mn"]
    s = p.get("s") or [1, 1, 1]
    r = p["r"]
    pts = []
    for x in (mn[0], mn[0] + tam[0]):
        for z in (mn[2], mn[2] + tam[2]):
            X, Z = x * s[0], z * s[2]
            pts.append((p["p"][0] + X * math.cos(r) + Z * math.sin(r), p["p"][2] - X * math.sin(r) + Z * math.cos(r)))
    return Polygon(pts).convex_hull


# cortina del plano que se quita de muebles.glb (planta, x0, z0, x1, z1, y0, y1) y la que la sustituye
CORTINA_PLANO = ("0", -14.2, -6.85, -13.9, -5.15, 0.75, 3.5)
CORTINA_MIRADOR = {"m": "zarek/objetos/cortina_gris", "p": [-12.58, 0.8, -6.0], "r": round(math.pi / 2, 4), "lv": "0",
                   "s": [0.99, 1.17, 1.0], "sala": "Biblioteca", "t": "cortina_mirador"}


def quitar_del_plano(caja):
    """Borra de muebles.glb los triángulos del plano que caen en la caja (como CORTE de amueblar.py)."""
    import numpy as np
    from limpiar_glb import Glb
    lvq, x0, z0, x1, z1, y0, y1 = caja
    ruta = os.path.join(ENG, "greywood/modelos/muebles.glb")
    g = Glb(ruta)
    quitados = 0
    for nodo in g.j["nodes"]:
        if "mesh" not in nodo:
            continue
        partes = nodo.get("name", "").split("_", 2)
        if len(partes) < 3 or partes[1][1:].replace("m", "-") != lvq:
            continue
        pr = g.j["meshes"][nodo["mesh"]]["primitives"][0]
        pos = g.vista(pr["attributes"]["POSITION"]).astype(float)
        acc = g.j["accessors"][pr["indices"]]
        idx = g.vista(pr["indices"]).astype(np.int64).reshape(-1, 3)
        c = pos[idx].mean(1)
        q = (c[:, 0] > x0) & (c[:, 0] < x1) & (c[:, 2] > z0) & (c[:, 2] < z1) & (c[:, 1] > y0) & (c[:, 1] < y1)
        if not q.any():
            continue
        quedan = idx[~q]
        quitados += int(q.sum())
        dtype = {5123: np.uint16, 5125: np.uint32}[acc["componentType"]]
        nuevo = quedan.astype(dtype).reshape(-1)
        if len(nuevo) == 0:
            nuevo = np.zeros(3, dtype)
        g.escribir(pr["indices"], nuevo)
        acc["count"] = int(len(nuevo))
        acc.pop("max", None)
        acc.pop("min", None)
    if quitados:
        g.guardar()
    print("muebles.glb: %d triángulos de la cortina del plano quitados" % quitados)


def cortina_mirador(piezas):
    if any(p.get("t") == "cortina_mirador" for p in piezas):
        return
    quitar_del_plano(CORTINA_PLANO)
    piezas.append(dict(CORTINA_MIRADOR))
    print("cortina del mirador de la biblioteca colgada")


def muros_planta(datos):
    out = {}
    for m in datos["muros"]:
        lv, x0, z0, x1, z1, gr = m[:6]
        out.setdefault(lv, []).append((LineString([(x0, z0), (x1, z1)]), float(gr)))
    return out


def arreglos_plano(piezas, quitar_al_final):
    y_de = {lv: v["y"] for lv, v in A.NIV.items()}
    for lv, caja, modelo, f, tramos, alto in ARREGLOS:
        b = box(*caja).buffer(0.2)
        viejos = [i for i, p in enumerate(piezas) if p.get("t") == "plano" and p["lv"] == lv and b.contains(huella(p).centroid)]
        x0, z0, x1, z1 = caja
        fondo = (x1 - x0) if f[0] != 0 else (z1 - z0)
        sala = A.sala_de(lv, (x0 + x1) / 2, (z0 + z1) / 2)
        tg = A.tam_girado(modelo)
        A.PIEZAS = []
        if tramos == "uno":
            ancho_c = (z1 - z0) if f[0] != 0 else (x1 - x0)
            esc = A.ajustar(modelo, ancho_c * 0.97, fondo * 0.95, alto, libre_alto=False)
            A.poner(modelo, ((x0 + x1) / 2, (z0 + z1) / 2), y_de[lv], f, esc, lv, sala, choca=False, tag="plano")
        else:
            for t0, t1 in tramos:
                ancho = t1 - t0
                n = max(1, round(ancho / tg[0])) if ancho > tg[0] * 1.45 else 1
                cada = ancho / n
                esc = A.ajustar(modelo, cada * 0.97, fondo * 0.95, alto, libre_alto=False)
                for k in range(n):
                    t = t0 + cada * (k + 0.5)
                    cx, cz = (t, (z0 + z1) / 2) if f[0] == 0 else ((x0 + x1) / 2, t)
                    tgs = tg[2] * esc[2]
                    atras = fondo / 2 - tgs / 2
                    A.poner(modelo, (cx - f[0] * atras, cz - f[1] * atras), y_de[lv], f, esc, lv, sala, choca=False, tag="plano")
        nuevos = [dict(p, p=[float(v) for v in p["p"]], r=float(p["r"]), s=[float(v) for v in p["s"]] if p.get("s") else None) for p in A.PIEZAS]
        for p in nuevos:
            if p.get("s") is None:
                p.pop("s", None)
        # cada nuevo ocupa el sitio de uno viejo; lo que sobra va al final; los viejos que sobran se borran al final
        for k, p in enumerate(nuevos):
            if k < len(viejos):
                piezas[viejos[k]] = p
            else:
                piezas.append(p)
        quitar_al_final.extend(viejos[len(nuevos):])
        print("plano %-18s %d → %d" % (modelo, len(viejos), len(nuevos)))


def mover(piezas, choques):
    for modelo, cerca, (x, y, z, r) in MOVER:
        for p in piezas:
            if os.path.basename(p["m"]) != modelo or math.hypot(p["p"][0] - cerca[0], p["p"][2] - cerca[1]) > 0.3:
                continue
            antes = huella(p).centroid
            p["p"] = [x, y, z]
            p["r"] = r
            despues = huella(p).centroid
            # su choque va con él
            for c in choques:
                if math.hypot(c[0] - antes.x, c[2] - antes.y) < 0.35:
                    c[0] = round(despues.x, 3)
                    c[2] = round(despues.y, 3)
                    c[6] = r
            print("muevo %s a (%.2f, %.2f)" % (modelo, x, z))


def visillos(piezas, cortinas, datos, ventanas, quitar_al_final):
    """Los visillos, a lo largo del muro de verdad de su ventana."""
    muros = muros_planta(datos)
    sueltos = {lv: unary_union([seg.buffer(gr / 2, cap_style=2) for seg, gr in lst]) for lv, lst in muros.items()}
    ANCHO = 0.855      # cortina_tul sin escalar
    FONDO = 0.095      # mitad de su grosor
    SEP = 0.13         # del muro a su centro: la espalda queda a 3,5 cm de la pared
    # amueblar.py los pone de dos en dos, uno a cada lado de la misma ventana
    for k0 in range(0, len(cortinas) - 1, 2):
        pareja = [cortinas[k0], cortinas[k0 + 1]]
        p = piezas[pareja[0]]
        q = piezas[pareja[1]]
        lv = p["lv"]
        mx, mz = (p["p"][0] + q["p"][0]) / 2, (p["p"][2] + q["p"][2]) / 2
        # la ventana de estas cortinas: la más cercana de su planta
        v = min((w for w in ventanas if w["lv"] == lv), key=lambda w: math.hypot(w["c"][0] - mx, w["c"][2] - mz))
        c = (v["c"][0], v["c"][2])
        # su muro: el tramo que pasa por el cristal
        seg, gr = min(muros[lv], key=lambda t: t[0].distance(Point(c)))
        (ax, az), (bx, bz) = seg.coords[0], seg.coords[-1]
        L = math.hypot(bx - ax, bz - az)
        u = ((bx - ax) / L, (bz - az) / L)
        t = (c[0] - ax) * u[0] + (c[1] - az) * u[1]
        cm = (ax + u[0] * t, az + u[1] * t)
        n_in = (-u[1], u[0])
        if A.sala_de(lv, cm[0] + n_in[0] * 0.8, cm[1] + n_in[1] * 0.8) != v["sala"]:
            n_in = (u[1], -u[0])
        r = math.atan2(n_in[0], n_in[1])
        w = v["w"]
        puestas = 0
        for k, j in enumerate(sorted(pareja, key=lambda j: (piezas[j]["p"][0] - c[0]) * u[0] + (piezas[j]["p"][2] - c[1]) * u[1])):
            sg = -1 if k == 0 else 1
            ok = None
            # más estrecha si la ventana es estrecha (no se montan en el medio) o si el muro se acaba pronto
            ws_max = min(0.9, max(0.3, (w / 2 + 0.13) / ANCHO))
            for fuera in (0.15, 0.08, 0.0):
                ws = ws_max
                while ws >= 0.3 and ok is None:
                    half = ANCHO * ws / 2
                    along = sg * (w / 2 + fuera - half)
                    cx = cm[0] + n_in[0] * (gr / 2 + SEP) + u[0] * along
                    cz = cm[1] + n_in[1] * (gr / 2 + SEP) + u[1] * along
                    esq = [(cx + u[0] * a + n_in[0] * b, cz + u[1] * a + n_in[1] * b) for a, b in
                           ((-half, -FONDO), (half, -FONDO), (half, FONDO), (-half, FONDO))]
                    if Polygon(esq).intersection(sueltos[lv]).area < 1e-4:
                        ok = (cx, cz, ws)
                    ws = round(ws - 0.05, 3)
                if ok:
                    break
            pj = piezas[j]
            if ok is None:
                quitar_al_final.append(j)
                print("visillo %d (%s) sin sitio: se quita" % (j, pj.get("sala")))
                continue
            cx, cz, ws = ok
            # el origen del modelo está en su centro (mn x = -ancho/2, z = -fondo): se pone en el centro calculado
            pj["p"] = [round(cx, 4), pj["p"][1], round(cz, 4)]
            pj["r"] = round(r, 4)
            s = pj.get("s") or [1, 1, 1]
            pj["s"] = [round(ws, 3), s[1], s[2]]
            puestas += 1
        if pareja:
            print("ventana %-26s (%5.2f, %5.2f) muro %4.0f° · %d visillos" % (v["sala"], c[0], c[1], math.degrees(math.atan2(u[1], u[0])), puestas))


def comprobar(piezas, cortinas, datos):
    muros = muros_planta(datos)
    sueltos = {lv: unary_union([seg.buffer(gr / 2, cap_style=2) for seg, gr in lst]) for lv, lst in muros.items()}
    mal = 0
    for i in cortinas:
        p = piezas[i]
        if p.get("t") != "cortina_mov":
            print("OJO: la pieza %d de vida.cortinas no es un visillo (%s)" % (i, p["m"]))
            mal += 1
            continue
        a = huella(p).intersection(sueltos[p["lv"]]).area
        if a > 1e-3:
            print("OJO: visillo %d metido en un muro (%.3f m²)" % (i, a))
            mal += 1
    for i, p in enumerate(piezas):
        if p.get("t") != "cortina_mirador":
            continue
        h = huella(p)
        a = h.intersection(sueltos[p["lv"]]).area
        if a > 1e-3:
            print("OJO: la cortina del mirador está metida en un muro (%.3f m²)" % a)
            mal += 1
        for j, q in enumerate(piezas):
            if j == i or q["lv"] != p["lv"] or q.get("t") in ("tela", "cortina_mov"):
                continue
            try:
                hq = huella(q)
            except Exception:
                continue
            if q["p"][1] < p["p"][1] + 3.2 and h.intersection(hq).area > 0.01:
                print("OJO: la cortina del mirador cruza %s (%.2f, %.2f)" % (q["m"], q["p"][0], q["p"][2]))
                mal += 1
    cols = datos.get("columnas", [])
    for i, p in enumerate(piezas):
        try:
            h = huella(p)
        except Exception:
            continue
        for c in cols:
            if p["p"][1] > c["y1"] or p["p"][1] + 0.3 < c["y0"] - 0.5:
                continue
            if p.get("t") == "tela":
                continue
            if h.intersection(Point(c["x"], c["z"]).buffer(0.2)).area > 0.003:
                print("OJO: %s metido en la columna (%.2f, %.2f)" % (p["m"], c["x"], c["z"]))
                mal += 1
    print("comprobación:", "bien" if mal == 0 else "%d cosas mal" % mal)


def main():
    ruta = os.path.join(ENG, "greywood/amueblado.json")
    a = json.load(open(ruta))
    datos = json.load(open(os.path.join(ENG, "greywood/datos.json")))
    ventanas = json.load(open(os.path.join(ENG, "greywood/ventanas.json")))
    piezas = a["piezas"]
    quitar = []
    arreglos_plano(piezas, quitar)
    mover(piezas, a["choques"])
    visillos(piezas, a["vida"]["cortinas"], datos, ventanas, quitar)
    cortina_mirador(piezas)
    # borrar lo que sobra y renumerar las listas que guardan números de pieza
    if quitar:
        quitar = set(quitar)
        nuevo_de = {}
        quedan = []
        for i, p in enumerate(piezas):
            if i in quitar:
                continue
            nuevo_de[i] = len(quedan)
            quedan.append(p)
        a["piezas"] = quedan
        a["vida"]["cortinas"] = [nuevo_de[i] for i in a["vida"]["cortinas"] if i in nuevo_de]
        piezas = quedan
    comprobar(piezas, a["vida"]["cortinas"], datos)
    json.dump(a, open(ruta, "w"), ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
