"""Plano de la mansión Varela (La Sombra de Zarek).
Cada celda = 3 m. Genera plano.json (para construir el juego) y las imágenes del plano.
Uso: python3 plano.py <carpeta_salida>"""
import json, sys, os
from PIL import Image, ImageDraw, ImageFont

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
os.makedirs(OUT, exist_ok=True)

# tipo -> color de relleno
COL = {
    "pasillo": (58, 52, 46), "sala": (92, 70, 52), "dormitorio": (88, 60, 66), "servicio": (70, 72, 62),
    "epicentro": (120, 24, 28), "sotano": (60, 58, 66), "tunel": (44, 44, 52), "roca": (70, 20, 24),
    "bosque": (24, 46, 30), "cementerio": (52, 58, 48), "jardin": (40, 68, 40), "camino": (98, 84, 62), "edificio": (78, 70, 60), "agua": (40, 60, 80),
}

# (nombre, tipo, x, y, ancho, alto)
PLANTAS = {
"exterior": {
    "titulo": "EXTERIOR · La mansión en medio del bosque", "w": 90, "h": 104,
    "zonas": [
        ("Bosque de pinos", "bosque", 0, 0, 90, 104),
        ("Terrenos de la mansión (jardines salvajes, muro de piedra)", "jardin", 20, 12, 50, 56),
        ("Jardín trasero", "jardin", 22, 14, 46, 14),
        ("Laberinto de setos", "bosque", 48, 15, 14, 11),
        ("Caseta del jardinero", "edificio", 24, 16, 5, 4),
        ("Estanque", "agua", 32, 17, 9, 5),
        ("MANSIÓN VICTORIANA", "edificio", 35, 30, 18, 12),
        ("Porche", "camino", 36, 42, 16, 2),
        ("Invernadero", "edificio", 57, 29, 8, 8),
        ("Cochera", "edificio", 57, 38, 8, 7),
        ("Salida del túnel", "edificio", 56, 46, 4, 2),
        ("Pozo (aljibe)", "agua", 29, 35, 3, 3),
        ("Huerto seco", "camino", 23, 40, 9, 6),
        ("Jardín delantero", "jardin", 22, 46, 46, 20),
        ("Fuente", "agua", 41, 51, 6, 4),
        ("Camino de entrada", "camino", 43, 44, 2, 24),
        ("Portón", "camino", 41, 68, 6, 1),
        ("Camino del bosque", "camino", 43, 69, 2, 8),
        ("Camino del bosque", "camino", 30, 76, 15, 2),
        ("Camino del bosque", "camino", 30, 77, 2, 11),
        ("Camino del bosque", "camino", 30, 87, 20, 2),
        ("Camino del bosque", "camino", 48, 88, 2, 16),
        ("Arroyo", "agua", 0, 82, 90, 2),
        ("Puente viejo", "camino", 29, 81, 4, 4),
        ("Sendero", "camino", 45, 77, 22, 2),
        ("Cabaña del cazador", "edificio", 66, 73, 8, 6),
        ("Claro del columpio", "camino", 9, 58, 6, 6),
        ("Sendero", "camino", 5, 60, 4, 2),
        ("Sendero", "camino", 5, 60, 2, 18),
        ("Sendero", "camino", 5, 76, 25, 2),
        ("Árbol de los cuervos", "camino", 76, 18, 6, 6),
        ("Sendero", "camino", 70, 20, 6, 2),
    ],
    "marcas": [("inicio", 49, 101, "INICIO: el coche averiado en la carretera"), ("sello", 61, 33, "Sello 4"),
               ("armario", 26.5, 18.5, ""), ("armario", 70, 76, ""), ("susto", 12, 63.5, "Columpio que se mueve solo"),
               ("susto", 79, 24.5, ""), ("susto", 33.5, 84.5, "Algo cruza el puente"),
               ("puerta", 44, 42, "Entrada principal"), ("puerta", 45, 30, "Puerta trasera"),
               ("tunel", 30.5, 36.5, ""), ("tunel", 58, 47, ""), ("nota", 70, 78, "Nota del cazador")],
},
"baja": {
    "titulo": "PLANTA BAJA", "w": 18, "h": 12,
    # medidas de casa real (celda 2,4 m): salones de 35-70 m², la gran escalera en su propio vestíbulo,
    # pasillos con quiebros y piezas de servicio pequeñas (aseo, ropero, despacho del mayordomo...)
    "zonas": [
        ("Pasillo principal", "pasillo", 0, 4, 7, 1),
        ("Biblioteca", "sala", 0, 0, 3, 2),
        ("Estudio del padre", "sala", 3, 0, 3, 3),
        ("Sala de fumar y billar", "sala", 0, 2, 3, 2),
        ("Sala de armas", "sala", 3, 3, 2, 1),
        ("Aseo de invitados", "servicio", 5, 3, 1, 1),
        ("Ropero de los abrigos", "servicio", 6, 3, 1, 1),
        ("Salón de baile", "sala", 6, 0, 5, 3),
        ("Galería del vestíbulo", "pasillo", 7, 3, 4, 2),
        ("Comedor formal", "sala", 11, 0, 4, 3),
        ("Antecomedor", "servicio", 11, 3, 2, 1),
        ("Despacho del mayordomo", "servicio", 13, 3, 2, 1),
        ("Cuarto de servicio", "servicio", 15, 0, 3, 3),
        ("Cuarto de las lámparas", "servicio", 15, 3, 3, 1),
        ("Pasillo de servicio", "pasillo", 11, 4, 7, 1),
        ("Salón con chimenea", "sala", 0, 5, 3, 4),
        ("Sala de las mañanas", "sala", 3, 5, 2, 3),
        ("Salita de té", "sala", 5, 5, 2, 3),
        ("Pasillo de la torre", "pasillo", 3, 8, 4, 1),
        ("Torre", "sala", 0, 9, 3, 3),
        ("Sala de música", "sala", 3, 9, 3, 3),
        ("Guardarropa", "servicio", 6, 9, 1, 3),
        ("Vestíbulo y gran escalera", "sala", 7, 5, 4, 5),
        ("Recibidor", "sala", 7, 10, 4, 2),
        ("Antecocina", "servicio", 11, 5, 2, 4),
        ("Cocina", "servicio", 13, 5, 3, 4),
        ("Escalera de servicio", "servicio", 16, 5, 2, 4),
        ("Despensa", "servicio", 11, 9, 2, 3),
        ("Fregadero", "servicio", 13, 9, 2, 3),
        ("Despensa de la carne", "servicio", 15, 9, 1, 3),
        ("Bajada al sótano", "servicio", 16, 9, 2, 3),
    ],
    "puertas": [("h", 9, 12), ("h", 9, 0),
                ("h", 1, 2), ("h", 1, 4), ("h", 4, 3), ("h", 3, 4), ("h", 5, 4), ("h", 6, 4), ("v", 6, 1),
                ("h", 8, 3), ("h", 10, 3), ("v", 7, 4), ("v", 11, 4), ("h", 8, 5), ("h", 10, 5),
                ("h", 11, 3), ("h", 12, 4), ("h", 14, 4), ("h", 16, 3), ("h", 17, 4),
                ("h", 1, 5), ("v", 3, 6), ("h", 1, 9), ("v", 3, 8), ("h", 4, 5), ("v", 5, 6), ("h", 6, 5), ("v", 7, 6),
                ("v", 7, 8), ("h", 4, 9), ("h", 6, 9), ("v", 7, 10), ("h", 9, 10),
                ("h", 11, 5), ("v", 13, 6), ("v", 11, 7), ("h", 14, 5), ("h", 17, 5),
                ("h", 11, 9), ("h", 14, 9), ("v", 13, 10), ("v", 15, 10), ("h", 17, 9)],
    "marcas": [("escalera", 9, 8.2, "Gran escalera"), ("escalera", 16.5, 6.8, "Servicio ↑"), ("escalera", 16.5, 10.8, "Sótano ↓"),
               ("escalera", 1.5, 10.5, ""), ("pasadizo", 5.6, 1.5, "Pasadizo secreto"),
               ("sello", 9, 1.5, "Sello 1"), ("piano", 7.5, 1.0, "Piano"), ("piano", 4.5, 10.5, ""),
               ("armario", 0.5, 3.0, ""), ("armario", 14.5, 0.6, ""), ("armario", 3.4, 11.5, ""), ("armario", 11.5, 11.5, ""),
               ("armario", 17.5, 1.5, ""), ("lampara", 1.5, 7.0, ""), ("lampara", 8.5, 1.5, ""), ("lampara", 14.5, 7.0, ""),
               ("lampara", 9.0, 5.8, ""), ("lampara", 1.5, 3.0, ""),
               ("radio", 4.0, 6.0, "Radio"), ("chimenea", 0.4, 6.5, "Chimenea"), ("chimenea", 1.5, 0.35, "Chimenea"),
               ("chimenea", 12.5, 0.35, "Chimenea"), ("chimenea", 8.5, 0.35, "")],
},
"alta": {
    "titulo": "PRIMER PISO", "w": 18, "h": 12,
    # dormitorios de 23-52 m² con vestidor, baño o armario de trofeos detrás; la galería da a la gran escalera
    "zonas": [
        ("Pasillo", "pasillo", 0, 4, 7, 1),
        ("Pasillo", "pasillo", 11, 4, 7, 1),
        ("Vestidor de los padres", "dormitorio", 0, 0, 3, 1),
        ("Dormitorio de los padres", "dormitorio", 0, 1, 3, 3),
        ("Tocador de la madre", "dormitorio", 3, 0, 2, 2),
        ("Baño de los padres", "servicio", 3, 2, 2, 2),
        ("Trofeos de Damián", "epicentro", 5, 0, 3, 1),
        ("Cuarto de Damián", "epicentro", 5, 1, 3, 3),
        ("Vestidor del hermano", "dormitorio", 8, 0, 2, 1),
        ("Cuarto del hermano", "dormitorio", 8, 1, 2, 3),
        ("Cuarto de niños", "dormitorio", 10, 0, 3, 4),
        ("Aseo de la institutriz", "servicio", 13, 0, 2, 1),
        ("Cuarto de la institutriz", "dormitorio", 13, 1, 2, 3),
        ("Baño", "servicio", 15, 0, 1, 4),
        ("Cuarto de la ropa blanca", "servicio", 16, 0, 2, 2),
        ("Cuarto de la doncella", "dormitorio", 16, 2, 2, 2),
        ("Cuarto de huéspedes azul", "dormitorio", 0, 5, 3, 3),
        ("Cuarto de huéspedes", "dormitorio", 3, 5, 2, 3),
        ("Aseo de huéspedes", "servicio", 5, 5, 1, 3),
        ("Cuarto de las maletas", "servicio", 6, 5, 1, 3),
        ("Pasillo de la torre", "pasillo", 0, 8, 7, 1),
        ("Torre", "sala", 0, 9, 3, 3),
        ("Cuarto de lectura", "sala", 3, 9, 3, 3),
        ("Armario de la limpieza", "servicio", 6, 9, 1, 3),
        ("Galería de retratos", "sala", 7, 4, 4, 6),
        ("Balcón", "jardin", 7, 10, 4, 2),
        ("Cuarto de plancha", "servicio", 11, 5, 3, 2),
        ("Sala de costura", "sala", 11, 7, 3, 2),
        ("Armario de servicio", "servicio", 14, 5, 1, 4),
        ("Escalera de servicio", "servicio", 15, 5, 3, 4),
        ("Cuarto de la cocinera", "dormitorio", 11, 9, 3, 3),
        ("Habitación del mayordomo", "dormitorio", 14, 9, 2, 3),
        ("Cuarto de las criadas", "dormitorio", 16, 9, 2, 3),
    ],
    "puertas": [("h", 1, 4), ("h", 1, 1), ("v", 3, 1), ("v", 3, 2), ("h", 6, 4), ("h", 6, 1), ("h", 8, 4), ("h", 8, 1),
                ("h", 11, 4), ("v", 13, 2), ("h", 13, 1), ("h", 14, 4), ("h", 15, 4), ("h", 17, 4), ("h", 16, 2),
                ("v", 7, 4), ("v", 11, 4), ("h", 9, 10),
                ("h", 1, 5), ("h", 4, 5), ("h", 5, 5), ("h", 6, 5), ("h", 1, 8), ("v", 7, 8), ("h", 1, 9), ("h", 4, 9), ("h", 6, 9),
                ("h", 12, 5), ("v", 11, 7), ("h", 14, 5), ("h", 16, 5), ("h", 12, 9), ("h", 15, 9), ("v", 16, 10)],
    "marcas": [("escalera", 9, 6.2, "Gran escalera"), ("escalera", 16.5, 6.8, "Ático ↑"), ("escalera", 1.5, 10.5, ""),
               ("sello", 1.5, 2.0, "Sello 2"), ("circulo", 6.5, 2.2, ""),
               ("armario", 2.5, 3.5, ""), ("armario", 12.5, 0.5, ""), ("armario", 14.5, 3.5, ""), ("armario", 0.5, 6.0, ""),
               ("armario", 14.5, 11.5, ""), ("armario", 5.5, 11.5, ""), ("lampara", 4.0, 6.5, ""), ("lampara", 12.5, 6.0, ""),
               ("lampara", 9.0, 5.0, ""), ("lampara", 1.5, 2.5, ""), ("espejo", 4.0, 0.4, "Espejo"),
               ("caja", 11.5, 1.5, "Caja de música"), ("chimenea", 0.4, 2.5, "Chimenea")],
},
"atico": {
    "titulo": "ÁTICO Y MIRADOR DE LA TORRE", "w": 18, "h": 12,
    # bajo el tejado: cuartos de criados y trasteros a los lados de un pasillo, no una nave vacía
    "zonas": [
        ("Ático (vigas, baúles, muñecos tapados)", "servicio", 3, 1, 5, 4),
        ("Escondite de Damián niño", "epicentro", 4, 2, 3, 2),
        ("Dormitorio de los criados", "servicio", 8, 1, 2, 4),
        ("Trastero de los muebles", "servicio", 10, 1, 3, 4),
        ("Cuarto de los baúles", "servicio", 13, 1, 2, 4),
        ("Depósito del agua", "servicio", 15, 1, 3, 4),
        ("Pasillo del ático", "pasillo", 3, 5, 15, 1),
        ("Cuarto del mozo", "servicio", 3, 6, 4, 2),
        ("Trastero de los juguetes", "servicio", 3, 8, 4, 3),
        ("Ropero viejo", "servicio", 7, 6, 4, 3),
        ("Cuarto de las sábanas", "servicio", 7, 9, 4, 2),
        ("Desván de los cuadros", "servicio", 11, 6, 2, 5),
        ("Cuarto de la criada vieja", "servicio", 13, 6, 2, 5),
        ("Rellano del ático", "servicio", 15, 6, 3, 3),
        ("Palomar", "servicio", 15, 9, 3, 2),
        ("Mirador de la torre", "sala", 0, 9, 3, 3),
    ],
    "puertas": [("v", 3, 10), ("h", 5, 5), ("h", 9, 5), ("h", 11, 5), ("h", 14, 5), ("h", 16, 5),
                ("h", 5, 6), ("h", 5, 8), ("h", 9, 6), ("h", 9, 9), ("h", 12, 6), ("h", 13, 6), ("h", 15, 6), ("h", 16, 9)],
    "marcas": [("escalera", 15.5, 7.5, "Escalera de servicio"), ("armario", 9, 10.5, ""), ("armario", 16.5, 2, ""),
               ("nota", 5.5, 3, "Diario de Elena (1974)"), ("escalera", 1.5, 10.5, "")],
},
"sotano": {
    "titulo": "SÓTANO Y TÚNELES", "w": 32, "h": 24,
    "zonas": [
        ("Pasillo del sótano", "sotano", 9, 6, 15, 2),
        ("Galería de servicio", "sotano", 11, 1, 6, 5),
        ("Archivo", "sotano", 9, 8, 5, 5),
        ("Sala de calderas", "sotano", 14, 8, 5, 5),
        ("Cava de vinos", "sotano", 19, 8, 5, 6),
        ("Túnel oeste", "tunel", 3, 6, 6, 2),
        ("Pozo (sale al jardín)", "agua", 0, 5, 3, 4),
        ("Túnel este", "tunel", 24, 6, 6, 2),
        ("Túnel este", "tunel", 28, 8, 2, 8),
        ("Salida a la cochera", "tunel", 27, 16, 4, 2),
        ("Túnel profundo", "tunel", 11, 13, 2, 4),
        ("Cámara de la roca madre", "roca", 7, 17, 10, 5),
        ("Capilla de la madre", "sotano", 21, 14, 6, 5),
    ],
    "puertas": [("h", 14, 6), ("h", 11, 8), ("h", 16, 8), ("h", 21, 8), ("v", 9, 6), ("v", 24, 6),
                ("h", 11, 13), ("h", 11, 17), ("v", 3, 6)],
    "marcas": [("escalera", 21.5, 11.2, "Despensa ↑"), ("pasadizo", 13, 2.5, "Pasadizo al estudio del padre"),
               ("sello", 20.5, 9.5, "Sello 3"), ("armario", 9.5, 12, ""), ("armario", 16.5, 1.5, ""), ("armario", 18, 12.5, ""),
               ("lampara", 16.5, 10.5, ""), ("roca", 12, 20, "Cerrada (próximas noches)"),
               ("tunel", 1.5, 6.5, ""), ("tunel", 29, 17, "")],
},
}

# zonas añadidas después (al final, para no cambiar el orden de las salas)
PLANTAS["exterior"]["zonas"].append(("Cementerio familiar", "cementerio", 21, 29, 7, 5))
PLANTAS["sotano"]["puertas"].append(("h", 22, 14))

# ---- circuitos (nov 2026): puertas entre salas vecinas para poder dar vueltas, gateras (agachada pasas tú,
# Damián no cabe), atajos con cerrojo (se descorre solo desde el lado de la letra: N, S, E, O) y el conducto de la ropa
PLANTAS["baja"]["puertas"] += [("v", 3, 0, "E"), ("v", 11, 1, "E"), ("v", 15, 2), ("v", 3, 9), ("v", 15, 3)]
PLANTAS["baja"]["gateras"] = [("v", 7, 9), ("v", 16, 11)]
PLANTAS["alta"]["puertas"] += [("h", 4, 2), ("h", 3, 4), ("v", 3, 0), ("v", 10, 2, "E"), ("v", 16, 1), ("v", 3, 10), ("v", 14, 6), ("v", 14, 10, "E"), ("h", 17, 9)]
PLANTAS["alta"]["gateras"] = [("v", 6, 7), ("v", 6, 10), ("v", 15, 8)]
# el escondite de Damián niño no tenía puerta (dentro pueden salir la cuerda y su diario)
PLANTAS["atico"]["puertas"] += [("h", 5, 4)]
PLANTAS["atico"]["puertas"] += [("v", 8, 2), ("v", 13, 3), ("v", 11, 7), ("v", 15, 6, "E"), ("v", 15, 10), ("v", 7, 10)]
PLANTAS["atico"]["gateras"] = [("v", 15, 3), ("v", 13, 8), ("v", 7, 6)]
PLANTAS["alta"]["marcas"].append(("conducto", 16.5, 0.5, "Conducto de la ropa ↓"))
PLANTAS["baja"]["marcas"].append(("conducto", 16.5, 0.5, "Sale el conducto"))

# ==== CASA PEQUEÑA (dic 2026) ======================================================================================
# El usuario: «se siente muy cerrado, no hay sitio para correr y esconderse, las cosas no tienen lógica». La casa
# pasa de 93 zonas a unas 45: cada sala tiene un papel en la historia y se amuebla a mano (muebles.json). Misma
# planta del edificio, mismas escaleras; las salas pequeñas se juntan en piezas con sentido.
def _conectar(zonas, pares, extra=()):
    """Puerta en el medio del tramo de pared que comparten dos salas (por nombre)."""
    R = {z[0]: z for z in zonas}
    out = []
    for par in pares:
        a, b = R[par[0]], R[par[1]]
        ax0, ay0, ax1, ay1 = a[2], a[3], a[2] + a[4], a[3] + a[5]
        bx0, by0, bx1, by1 = b[2], b[3], b[2] + b[4], b[3] + b[5]
        lado = par[2] if len(par) > 2 else None
        if ay1 == by0 or by1 == ay0:          # pared horizontal
            y = ay1 if ay1 == by0 else ay0
            x0, x1 = max(ax0, bx0), min(ax1, bx1)
            assert x1 > x0, par
            x = (x0 + x1 - 1) // 2 if lado is None else lado
            out.append(("h", x, y) + ((par[3],) if len(par) > 3 else ()))
        elif ax1 == bx0 or bx1 == ax0:        # pared vertical
            x = ax1 if ax1 == bx0 else ax0
            y0, y1 = max(ay0, by0), min(ay1, by1)
            assert y1 > y0, par
            y = (y0 + y1 - 1) // 2 if lado is None else lado
            out.append(("v", x, y) + ((par[3],) if len(par) > 3 else ()))
        else:
            raise SystemExit("no son vecinas: %s" % (par,))
    return out + list(extra)

Z = [
    ("Pasillo principal", "pasillo", 0, 4, 7, 1),
    ("Pasillo de servicio", "pasillo", 11, 4, 7, 1),
    ("Biblioteca", "sala", 0, 0, 3, 4),
    ("Estudio del padre", "sala", 3, 0, 3, 4),
    ("Salón de baile", "sala", 6, 0, 5, 4),
    ("Comedor formal", "sala", 11, 0, 4, 4),
    ("Cuarto de servicio", "servicio", 15, 0, 3, 4),
    ("Vestíbulo y gran escalera", "sala", 7, 4, 4, 8),
    ("Salón con chimenea", "sala", 0, 5, 3, 4),
    ("Sala de música", "sala", 3, 5, 4, 3),
    ("Pasillo de la torre", "pasillo", 3, 8, 4, 1),
    ("Torre", "sala", 0, 9, 3, 3),
    ("Sala de las mañanas", "sala", 3, 9, 4, 3),
    ("Cocina", "servicio", 11, 5, 3, 4),
    ("Antecocina", "servicio", 14, 5, 2, 4),
    ("Escalera de servicio", "servicio", 16, 5, 2, 4),
    ("Despensa", "servicio", 11, 9, 3, 3),
    ("Despensa de la carne", "servicio", 14, 9, 2, 3),
    ("Bajada al sótano", "servicio", 16, 9, 2, 3),
]
PLANTAS["baja"]["zonas"] = Z
PLANTAS["baja"]["puertas"] = _conectar(Z, [
    ("Pasillo principal", "Biblioteca"), ("Pasillo principal", "Estudio del padre"), ("Pasillo principal", "Salón con chimenea"),
    ("Pasillo principal", "Sala de música"), ("Pasillo principal", "Vestíbulo y gran escalera"),
    ("Biblioteca", "Estudio del padre", None, "O"), ("Estudio del padre", "Salón de baile", None), ("Salón de baile", "Comedor formal"),
    ("Salón de baile", "Vestíbulo y gran escalera"), ("Comedor formal", "Cuarto de servicio", None, "E"), ("Comedor formal", "Pasillo de servicio"),
    ("Pasillo de servicio", "Vestíbulo y gran escalera"), ("Pasillo de servicio", "Cocina"), ("Pasillo de servicio", "Cuarto de servicio"), ("Pasillo de servicio", "Antecocina"),
    ("Pasillo de servicio", "Escalera de servicio"),
    ("Salón con chimenea", "Sala de música"), ("Salón con chimenea", "Torre"), ("Sala de música", "Pasillo de la torre"),
    ("Pasillo de la torre", "Sala de las mañanas"), ("Pasillo de la torre", "Vestíbulo y gran escalera"), ("Torre", "Sala de las mañanas", None, "O"),
    ("Cocina", "Antecocina"), ("Antecocina", "Escalera de servicio"), ("Cocina", "Despensa"), ("Despensa", "Despensa de la carne"),
    ("Antecocina", "Despensa de la carne", 14), ("Escalera de servicio", "Bajada al sótano"),
    ("Despensa", "Vestíbulo y gran escalera"),
], extra=[("h", 9, 12), ("h", 8, 0)])
PLANTAS["baja"]["gateras"] = [("v", 7, 10), ("v", 3, 7), ("h", 15, 9)]
PLANTAS["baja"]["marcas"] = [("escalera", 9, 8.2, "Gran escalera"), ("escalera", 16.5, 6.8, "Servicio ↑"), ("escalera", 16.5, 10.8, "Sótano ↓"),
    ("escalera", 1.5, 10.5, ""), ("pasadizo", 5.6, 1.5, "Pasadizo secreto"), ("sello", 9, 1.5, "Sello 1"),
    ("piano", 8.5, 1.2, "Piano"), ("armario", 0.5, 2.5, ""), ("armario", 17.5, 1.5, ""), ("armario", 3.5, 11.5, ""),
    ("armario", 15.5, 11.5, ""), ("lampara", 1.5, 7.0, ""), ("lampara", 8.5, 2.0, ""), ("lampara", 12.5, 7.0, ""), ("lampara", 15.0, 7.0, ""), ("lampara", 12.5, 10.5, ""), ("lampara", 9.0, 5.8, ""),
    ("lampara", 1.5, 2.0, ""), ("lampara", 13.0, 2.0, ""), ("radio", 5.0, 10.5, "Radio"), ("chimenea", 0.4, 6.5, "Chimenea"),
    ("chimenea", 1.5, 0.35, "Chimenea"), ("chimenea", 13.0, 0.35, "Chimenea"), ("conducto", 16.5, 0.5, "Sale el conducto")]

Z = [
    ("Pasillo", "pasillo", 0, 4, 7, 1),
    ("Pasillo", "pasillo", 11, 4, 7, 1),
    ("Galería de retratos", "sala", 7, 4, 4, 8),
    ("Dormitorio de los padres", "dormitorio", 0, 0, 3, 4),
    ("Tocador de la madre", "dormitorio", 3, 0, 2, 4),
    ("Trofeos de Damián", "epicentro", 5, 0, 3, 1),
    ("Cuarto de Damián", "epicentro", 5, 1, 3, 3),
    ("Cuarto de niños", "dormitorio", 8, 0, 3, 4),
    ("Cuarto del hermano", "dormitorio", 11, 0, 2, 4),
    ("Baño", "servicio", 13, 0, 2, 4),
    ("Cuarto de la ropa blanca", "servicio", 15, 0, 3, 4),
    ("Cuarto de huéspedes", "dormitorio", 0, 5, 3, 3),
    ("Sala de costura", "sala", 3, 5, 4, 3),
    ("Pasillo de la torre", "pasillo", 0, 8, 7, 1),
    ("Torre", "sala", 0, 9, 3, 3),
    ("Cuarto de lectura", "sala", 3, 9, 4, 3),
    ("Cuarto de plancha", "servicio", 11, 5, 4, 4),
    ("Escalera de servicio", "servicio", 15, 5, 3, 4),
    ("Cuarto de la institutriz", "dormitorio", 11, 9, 4, 3),
    ("Cuarto de las criadas", "dormitorio", 15, 9, 3, 3),
]
# los dos pasillos se llaman igual: _conectar necesita nombres únicos
_ZA = [(z[0] + (" O" if z[0] == "Pasillo" and z[2] == 0 else (" E" if z[0] == "Pasillo" else "")),) + tuple(z[1:]) for z in Z]
PLANTAS["alta"]["zonas"] = Z
PLANTAS["alta"]["puertas"] = _conectar(_ZA, [
    ("Pasillo O", "Dormitorio de los padres"), ("Pasillo O", "Tocador de la madre"), ("Pasillo O", "Cuarto de Damián"),
    ("Pasillo O", "Cuarto de huéspedes"), ("Pasillo O", "Sala de costura"), ("Pasillo O", "Galería de retratos"),
    ("Dormitorio de los padres", "Tocador de la madre"), ("Cuarto de Damián", "Trofeos de Damián"),
    ("Galería de retratos", "Cuarto de niños"), ("Galería de retratos", "Pasillo E"),
    ("Pasillo E", "Cuarto del hermano"), ("Pasillo E", "Baño"), ("Cuarto de niños", "Cuarto del hermano"), ("Pasillo E", "Cuarto de la ropa blanca"), ("Pasillo E", "Cuarto de plancha"),
    ("Pasillo E", "Escalera de servicio"), ("Cuarto del hermano", "Baño", None, "E"),
    ("Sala de costura", "Pasillo de la torre"), ("Pasillo de la torre", "Torre"), ("Pasillo de la torre", "Cuarto de lectura"),
    ("Pasillo de la torre", "Galería de retratos"), ("Cuarto de huéspedes", "Sala de costura"),
    ("Cuarto de plancha", "Cuarto de la institutriz"), ("Cuarto de la institutriz", "Cuarto de las criadas", None, "E"),
    ("Escalera de servicio", "Cuarto de las criadas"), ("Cuarto de plancha", "Escalera de servicio"),
])
PLANTAS["alta"]["gateras"] = [("v", 3, 7), ("v", 15, 2), ("h", 17, 9)]
PLANTAS["alta"]["marcas"] = [("escalera", 9, 6.2, "Gran escalera"), ("escalera", 16.5, 6.8, "Ático ↑"), ("escalera", 1.5, 10.5, ""),
    ("sello", 1.5, 2.0, "Sello 2"), ("circulo", 6.5, 2.4, ""), ("armario", 2.5, 3.5, ""), ("armario", 12.5, 0.5, ""),
    ("armario", 0.5, 6.0, ""), ("armario", 14.5, 11.5, ""), ("armario", 6.5, 11.5, ""), ("lampara", 4.5, 6.5, ""),
    ("lampara", 13.0, 7.0, ""), ("lampara", 9.0, 5.0, ""), ("lampara", 1.5, 2.0, ""), ("lampara", 10.5, 2.0, ""),
    ("espejo", 4.0, 0.4, "Espejo"), ("caja", 9.5, 1.0, "Caja de música"), ("lampara", 12.0, 2.0, ""), ("chimenea", 0.4, 2.0, "Chimenea"),
    ("conducto", 16.5, 0.5, "Conducto de la ropa ↓")]

Z = [
    ("Pasillo del ático", "pasillo", 3, 5, 15, 1),
    ("Ático (vigas, baúles, muñecos tapados)", "servicio", 3, 1, 8, 4),
    ("Escondite de Damián niño", "epicentro", 4, 2, 3, 2),
    ("Trastero de los muebles", "servicio", 11, 1, 7, 4),
    ("Trastero de los juguetes", "servicio", 3, 6, 8, 5),
    ("Cuarto de la criada vieja", "servicio", 11, 6, 4, 5),
    ("Rellano del ático", "servicio", 15, 6, 3, 3),
    ("Palomar", "servicio", 15, 9, 3, 2),
    ("Mirador de la torre", "sala", 0, 9, 3, 3),
]
PLANTAS["atico"]["zonas"] = Z
PLANTAS["atico"]["puertas"] = _conectar(Z, [
    ("Pasillo del ático", "Ático (vigas, baúles, muñecos tapados)"), ("Pasillo del ático", "Trastero de los muebles"),
    ("Pasillo del ático", "Trastero de los juguetes"), ("Pasillo del ático", "Cuarto de la criada vieja"),
    ("Pasillo del ático", "Rellano del ático"), ("Rellano del ático", "Palomar"), ("Trastero de los juguetes", "Mirador de la torre"),
    ("Ático (vigas, baúles, muñecos tapados)", "Trastero de los muebles"),
], extra=[("h", 5, 4)])
PLANTAS["atico"]["gateras"] = [("v", 15, 10), ("v", 11, 3)]
PLANTAS["atico"]["marcas"] = [("escalera", 15.5, 7.5, "Escalera de servicio"), ("armario", 9, 10.5, ""), ("armario", 16.5, 2, ""),
    ("nota", 5.5, 3, "Diario de Elena (1974)"), ("escalera", 1.5, 10.5, "")]

# ==== CASA A TAMAÑO REAL (dic 2026) =================================================================================
# El usuario: «¿todo tiene sus medidas correctas?». La casa pequeña mantenía la planta de 43 × 29 m con la mitad de
# salas: dormitorios de 46-69 m², un baño de 46, un ropero de 69, el vestíbulo de 184. Eligió la opción B: la casa
# más pequeña por fuera (14 × 11 casillas = 34 × 26 m), centrada donde estaba, con la fachada sur en el mismo sitio
# (el porche y el camino de entrada no se mueven) y las mismas salas a tamaño de juego (algo más grandes que las
# reales). Se mueven la torre, las escaleras, el conducto de la ropa, el pasadizo y la bajada al sótano.
Z = [
    ("Pasillo principal", "pasillo", 0, 3, 5, 1),
    ("Pasillo de servicio", "pasillo", 9, 3, 5, 1),
    ("Biblioteca", "sala", 0, 0, 3, 3),
    ("Estudio del padre", "sala", 3, 0, 2, 3),
    ("Salón de baile", "sala", 5, 0, 4, 3),
    ("Comedor formal", "sala", 9, 0, 3, 3),
    ("Cuarto de servicio", "servicio", 12, 0, 2, 3),
    ("Vestíbulo y gran escalera", "sala", 5, 3, 4, 6),
    ("Salón con chimenea", "sala", 0, 4, 3, 3),
    ("Sala de música", "sala", 3, 4, 2, 3),
    ("Pasillo de la torre", "pasillo", 0, 7, 5, 1),
    ("Torre", "sala", 0, 8, 3, 3),
    ("Sala de las mañanas", "sala", 3, 8, 2, 3),
    ("Cocina", "servicio", 9, 4, 3, 3),
    ("Antecocina", "servicio", 9, 7, 3, 1),
    ("Escalera de servicio", "servicio", 12, 4, 2, 4),
    ("Despensa", "servicio", 9, 8, 2, 3),
    ("Despensa de la carne", "servicio", 11, 8, 1, 3),
    ("Bajada al sótano", "servicio", 12, 8, 2, 3),
    ("Recibidor", "sala", 5, 9, 4, 2),
]
PLANTAS["baja"]["zonas"] = Z
PLANTAS["baja"]["w"] = 14; PLANTAS["baja"]["h"] = 11
PLANTAS["baja"]["puertas"] = _conectar(Z, [
    ("Pasillo principal", "Biblioteca"), ("Pasillo principal", "Estudio del padre"), ("Pasillo principal", "Salón con chimenea"),
    ("Pasillo principal", "Sala de música"), ("Pasillo principal", "Vestíbulo y gran escalera"),
    # el comedor con las tres puertas en su mitad sur: el camino que las une no pasa por el centro y cabe la mesa
    # delante de la chimenea (con las puertas en medio de cada pared, la mesa no cabía y el comedor salía sin mesa)
    ("Biblioteca", "Estudio del padre", None, "O"), ("Estudio del padre", "Salón de baile"), ("Salón de baile", "Comedor formal", 2),
    ("Salón de baile", "Vestíbulo y gran escalera"), ("Comedor formal", "Cuarto de servicio", 2, "E"), ("Comedor formal", "Pasillo de servicio", 9),
    # la cocina con las puertas en su lado este: el paso va por ahí y queda sitio para la mesa, el fregadero y los
    # armarios (con las puertas en medio, el camino reservado cruzaba la sala y la cocina salía vacía)
    ("Pasillo de servicio", "Vestíbulo y gran escalera"), ("Pasillo de servicio", "Cocina", 11), ("Pasillo de servicio", "Cuarto de servicio", 13),
    ("Pasillo de servicio", "Escalera de servicio"),
    ("Salón con chimenea", "Sala de música"), ("Salón con chimenea", "Pasillo de la torre"), ("Sala de música", "Pasillo de la torre"),
    ("Pasillo de la torre", "Torre"), ("Pasillo de la torre", "Sala de las mañanas"), ("Pasillo de la torre", "Vestíbulo y gran escalera"),
    ("Torre", "Sala de las mañanas", None, "O"), ("Sala de las mañanas", "Recibidor"), ("Vestíbulo y gran escalera", "Recibidor"),
    # (sin puerta antecocina-despensa: quedaba en la misma esquina que la del vestíbulo y las hojas se chocaban)
    # (sin paso antecocina-escalera: caía en la esquina de la puerta de la carne y de la bajada)
    ("Cocina", "Antecocina", 11), ("Cocina", "Escalera de servicio"), ("Antecocina", "Despensa de la carne"),
    ("Escalera de servicio", "Bajada al sótano"), ("Despensa", "Despensa de la carne"),
    ("Despensa", "Vestíbulo y gran escalera"),
], extra=[("h", 7, 11), ("h", 8, 0)])
PLANTAS["baja"]["gateras"] = [("v", 5, 5), ("v", 9, 6)]
PLANTAS["baja"]["marcas"] = [("escalera", 7, 6.8, "Gran escalera"), ("escalera", 13.5, 6.0, "Servicio ↑"), ("escalera", 13.5, 10.0, "Sótano ↓"),
    ("escalera", 1.5, 9.5, ""), ("pasadizo", 4.6, 2.5, "Pasadizo secreto"), ("sello", 8.2, 2.3, "Sello 1"),
    ("piano", 6.0, 1.1, "Piano"), ("armario", 0.5, 1.5, ""), ("armario", 13.5, 1.5, ""), ("armario", 3.5, 10.5, ""),
    ("armario", 11.5, 10.5, ""), ("lampara", 1.5, 5.5, ""), ("lampara", 7.0, 1.5, ""), ("lampara", 10.5, 5.5, ""), ("lampara", 10.5, 7.5, ""),
    ("lampara", 10.0, 9.5, ""), ("lampara", 7.0, 4.2, ""), ("lampara", 1.5, 1.5, ""), ("lampara", 10.5, 1.5, ""), ("lampara", 7.0, 10.0, ""),
    ("radio", 4.0, 9.5, "Radio"), ("chimenea", 0.4, 5.5, "Chimenea"), ("chimenea", 1.5, 0.35, "Chimenea"), ("chimenea", 10.5, 0.35, "Chimenea"),
    ("conducto", 12.5, 0.5, "Sale el conducto")]

Z = [
    ("Pasillo", "pasillo", 0, 3, 5, 1),
    ("Pasillo", "pasillo", 9, 3, 5, 1),
    ("Galería de retratos", "sala", 5, 3, 4, 6),
    ("Dormitorio de los padres", "dormitorio", 0, 0, 3, 3),
    ("Tocador de la madre", "dormitorio", 3, 0, 2, 3),
    ("Trofeos de Damián", "epicentro", 5, 0, 3, 1),
    ("Cuarto de Damián", "epicentro", 5, 1, 3, 2),
    ("Cuarto de niños", "dormitorio", 8, 0, 2, 3),
    ("Cuarto del hermano", "dormitorio", 10, 0, 2, 3),
    ("Cuarto de la ropa blanca", "servicio", 12, 0, 2, 1),
    ("Baño", "servicio", 12, 1, 2, 2),
    ("Cuarto de huéspedes", "dormitorio", 0, 4, 3, 3),
    ("Sala de costura", "sala", 3, 4, 2, 3),
    ("Pasillo de la torre", "pasillo", 0, 7, 5, 1),
    ("Torre", "sala", 0, 8, 3, 3),
    ("Cuarto de lectura", "sala", 3, 8, 2, 3),
    ("Cuarto de la institutriz", "dormitorio", 5, 9, 4, 2),
    ("Cuarto de plancha", "servicio", 9, 4, 3, 3),
    ("Pasillo de las criadas", "pasillo", 9, 7, 3, 1),
    ("Escalera de servicio", "servicio", 12, 4, 2, 4),
    ("Cuarto de las criadas", "dormitorio", 9, 8, 3, 3),
    ("Cuarto de la doncella", "dormitorio", 12, 8, 2, 3),
]
_ZA = [(z[0] + (" O" if z[0] == "Pasillo" and z[2] == 0 else (" E" if z[0] == "Pasillo" else "")),) + tuple(z[1:]) for z in Z]
PLANTAS["alta"]["zonas"] = Z
PLANTAS["alta"]["w"] = 14; PLANTAS["alta"]["h"] = 11
PLANTAS["alta"]["puertas"] = _conectar(_ZA, [
    ("Pasillo O", "Dormitorio de los padres"), ("Pasillo O", "Tocador de la madre"), ("Pasillo O", "Cuarto de huéspedes"),
    ("Pasillo O", "Sala de costura"), ("Pasillo O", "Galería de retratos"),
    # (ninguna puerta en la misma esquina que otra: las hojas abiertas se chocaban y tapaban el paso; lo vio el bot)
    ("Dormitorio de los padres", "Tocador de la madre"), ("Cuarto de Damián", "Trofeos de Damián"),
    ("Galería de retratos", "Cuarto de Damián"), ("Pasillo E", "Cuarto de niños"), ("Galería de retratos", "Pasillo E"),
    ("Galería de retratos", "Pasillo de la torre"), ("Galería de retratos", "Cuarto de la institutriz"), ("Galería de retratos", "Pasillo de las criadas"),
    ("Pasillo E", "Cuarto del hermano"), ("Pasillo E", "Baño", 13), ("Pasillo E", "Cuarto de plancha"), ("Pasillo E", "Escalera de servicio"),
    ("Cuarto de niños", "Cuarto del hermano"), ("Cuarto del hermano", "Baño", 2, "E"), ("Baño", "Cuarto de la ropa blanca"),
    ("Cuarto de huéspedes", "Sala de costura"), ("Sala de costura", "Pasillo de la torre"), ("Pasillo de la torre", "Torre"),
    ("Pasillo de la torre", "Cuarto de lectura"), ("Torre", "Cuarto de lectura", None, "E"), ("Cuarto de lectura", "Cuarto de la institutriz"),
    ("Cuarto de plancha", "Pasillo de las criadas"), ("Cuarto de plancha", "Escalera de servicio"), ("Pasillo de las criadas", "Escalera de servicio"),
    ("Pasillo de las criadas", "Cuarto de las criadas"), ("Cuarto de las criadas", "Cuarto de la doncella"),
])
PLANTAS["alta"]["gateras"] = [("v", 5, 5), ("v", 9, 5)]
PLANTAS["alta"]["marcas"] = [("escalera", 7, 6.8, "Gran escalera"), ("escalera", 13.5, 4.4, "Ático ↑"), ("escalera", 1.5, 9.5, ""),
    ("sello", 1.5, 1.5, "Sello 2"), ("circulo", 6.5, 2.0, ""), ("armario", 2.5, 2.5, ""), ("armario", 0.5, 5.5, ""),
    ("armario", 13.5, 10.5, ""), ("armario", 6.5, 10.5, ""), ("armario", 9.5, 10.5, ""), ("lampara", 4.0, 5.5, ""), ("lampara", 10.5, 5.5, ""),
    ("lampara", 7.0, 4.2, ""), ("lampara", 1.5, 1.5, ""), ("lampara", 9.0, 1.5, ""), ("lampara", 11.0, 1.5, ""),
    ("espejo", 4.0, 0.4, "Espejo"), ("caja", 9.0, 1.0, "Caja de música"), ("chimenea", 0.4, 1.5, "Chimenea"),
    ("conducto", 12.5, 0.5, "Conducto de la ropa ↓")]

Z = [
    ("Pasillo del ático", "pasillo", 3, 4, 8, 1),
    ("Ático (vigas, baúles, muñecos tapados)", "servicio", 3, 0, 6, 4),
    ("Escondite de Damián niño", "epicentro", 4, 1, 3, 2),
    ("Trastero de los muebles", "servicio", 9, 0, 5, 4),
    ("Trastero de los juguetes", "servicio", 3, 5, 4, 6),
    ("Cuarto de la criada vieja", "servicio", 7, 5, 4, 6),
    ("Rellano del ático", "servicio", 11, 4, 3, 4),
    ("Palomar", "servicio", 11, 8, 3, 3),
    ("Mirador de la torre", "sala", 0, 8, 3, 3),
]
PLANTAS["atico"]["zonas"] = Z
PLANTAS["atico"]["w"] = 14; PLANTAS["atico"]["h"] = 11
PLANTAS["atico"]["puertas"] = _conectar(Z, [
    ("Pasillo del ático", "Ático (vigas, baúles, muñecos tapados)"), ("Pasillo del ático", "Trastero de los muebles"),
    ("Pasillo del ático", "Trastero de los juguetes"), ("Pasillo del ático", "Cuarto de la criada vieja"),
    ("Pasillo del ático", "Rellano del ático"), ("Rellano del ático", "Palomar"), ("Trastero de los juguetes", "Mirador de la torre"),
    ("Ático (vigas, baúles, muñecos tapados)", "Trastero de los muebles"), ("Trastero de los juguetes", "Cuarto de la criada vieja"),
    ("Cuarto de la criada vieja", "Palomar", None, "E"),
], extra=[("h", 5, 3)])
PLANTAS["atico"]["gateras"] = [("v", 7, 9), ("v", 11, 6)]
PLANTAS["atico"]["marcas"] = [("escalera", 13.5, 4.6, "Escalera de mano"), ("armario", 8, 10.5, ""), ("armario", 13.5, 1.5, ""),
    ("nota", 5.5, 2.0, "Diario de Elena (1974)"), ("escalera", 1.5, 9.5, "")]

# el sótano no se mueve: solo llegan a otro sitio la escalera de la despensa (ahora junto a la pared oeste de la
# cava) y el pasadizo del estudio (bajo el estudio nuevo); el sello 3 deja libre el pie de la escalera
PLANTAS["sotano"]["marcas"] = [m for m in PLANTAS["sotano"]["marcas"] if m[0] not in ("escalera", "pasadizo", "sello")] + [
    ("escalera", 20.5, 11.0, "Despensa ↑"), ("pasadizo", 11.5, 3.5, "Pasadizo al estudio del padre"), ("sello", 22.5, 9.5, "Sello 3")]
# por fuera: la casa ocupa 14 × 11 casillas centrada en su sitio de antes; el porche sigue en la fachada sur
PLANTAS["exterior"]["zonas"] = [(("MANSIÓN VICTORIANA", "edificio", 37, 31, 14, 11) if z[0] == "MANSIÓN VICTORIANA" else
    (("Porche", "camino", 37, 42, 14, 2) if z[0] == "Porche" else z)) for z in PLANTAS["exterior"]["zonas"]]
PLANTAS["exterior"]["marcas"] = [(("puerta", 45.5, 31, "Puerta trasera") if (m[0] == "puerta" and "trasera" in m[3]) else m) for m in PLANTAS["exterior"]["marcas"]]

PLANTAS["baja"]["origen"] = [37, 31]; PLANTAS["baja"]["nivel"] = 0
PLANTAS["alta"]["origen"] = [37, 31]; PLANTAS["alta"]["nivel"] = 1
PLANTAS["atico"]["origen"] = [37, 31]; PLANTAS["atico"]["nivel"] = 2
PLANTAS["sotano"]["origen"] = [30, 30]; PLANTAS["sotano"]["nivel"] = -1
json.dump(PLANTAS, open(os.path.join(OUT, "plano.json"), "w"), ensure_ascii=False, indent=1)

F = "/usr/share/fonts/truetype/dejavu/"
def font(sz, bold=False):
    return ImageFont.truetype(F + ("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"), sz)

ICON = {"conducto": (90, 200, 230), "inicio": (80, 220, 120), "sello": (255, 200, 60), "armario": (150, 110, 70), "escalera": (230, 230, 230),
        "lampara": (255, 220, 140), "pasadizo": (180, 120, 255), "circulo": (240, 240, 230), "tunel": (120, 170, 255),
        "susto": (220, 60, 60), "puerta": (210, 170, 110), "radio": (200, 200, 200), "piano": (200, 200, 200),
        "espejo": (170, 200, 230), "caja": (230, 180, 200), "nota": (230, 220, 180), "roca": (230, 70, 70), "chimenea": (230, 110, 50)}

def draw(key, C):
    p = PLANTAS[key]
    W, H = p["w"] * C + 300, p["h"] * C + 140
    im = Image.new("RGB", (W, H), (14, 12, 12))
    d = ImageDraw.Draw(im)
    ox, oy = 40, 90
    d.text((40, 24), p["titulo"], fill=(220, 60, 50), font=font(34, True))
    d.text((40, 64), "1 cuadro = 3 m", fill=(140, 130, 120), font=font(16))
    # cuadrícula
    for x in range(p["w"] + 1):
        d.line([(ox + x * C, oy), (ox + x * C, oy + p["h"] * C)], fill=(26, 24, 24))
    for y in range(p["h"] + 1):
        d.line([(ox, oy + y * C), (ox + p["w"] * C, oy + y * C)], fill=(26, 24, 24))
    for (n, t, x, y, w, h) in p["zonas"]:
        r = [ox + x * C, oy + y * C, ox + (x + w) * C, oy + (y + h) * C]
        wall = (20, 16, 14) if t not in ("bosque",) else (24, 46, 30)
        d.rectangle(r, fill=COL[t], outline=wall if t != "bosque" else None, width=4)
        if t == "bosque":
            import random
            rnd = random.Random(3)
            for i in range(int(900 * (r[2] - r[0]) * (r[3] - r[1]) / 1.2e6) + 200):
                tx, ty = rnd.uniform(r[0], r[2]), rnd.uniform(r[1], r[3])
                d.ellipse([tx - 5, ty - 5, tx + 5, ty + 5], fill=(14, 34, 20))
    for (n, t, x, y, w, h) in p["zonas"]:
        if (t == "bosque" and n != "Laberinto de setos") or n in ("Camino del bosque", "Sendero", "Camino de entrada", "Arroyo"):
            continue
        fs = 17 if w * C > 170 else 13
        if C < 20:
            fs = 15 if w * C > 150 else 12
        if n.startswith("MANSIÓN"):
            fs = 30
        cx, cy = ox + (x + w / 2) * C, oy + (y + h / 2) * C
        if h >= 4 and not n.startswith("MANSIÓN"):
            cy = oy + y * C + 14 + fs * 1.2
        lines = []
        cur = ""
        for word in n.split(" "):
            if d.textlength(cur + " " + word, font=font(fs, True)) > w * C - 8 and cur:
                lines.append(cur); cur = word
            else:
                cur = (cur + " " + word).strip()
        lines.append(cur)
        ty = cy - len(lines) * (fs + 2) / 2
        for ln in lines:
            tw = d.textlength(ln, font=font(fs, True))
            d.text((cx - tw / 2, ty), ln, fill=(235, 225, 210), font=font(fs, True))
            ty += fs + 2
    for pu in p.get("gateras", []):
        k, x, y = pu[:3]
        if k == "h":
            d.rectangle([ox + x * C + 12, oy + y * C - 4, ox + (x + 1) * C - 12, oy + y * C + 4], fill=(90, 200, 230))
        else:
            d.rectangle([ox + x * C - 4, oy + y * C + 12, ox + x * C + 4, oy + (y + 1) * C - 12], fill=(90, 200, 230))
    for pu in p.get("puertas", []):
        k, x, y = pu[:3]
        if len(pu) > 3:
            if k == "h":
                d.rectangle([ox + x * C + 4, oy + y * C - 5, ox + (x + 1) * C - 4, oy + y * C + 5], fill=(220, 70, 60))
            else:
                d.rectangle([ox + x * C - 5, oy + y * C + 4, ox + x * C + 5, oy + (y + 1) * C - 4], fill=(220, 70, 60))
            continue
        if k == "h":
            d.rectangle([ox + x * C + 4, oy + y * C - 5, ox + (x + 1) * C - 4, oy + y * C + 5], fill=(190, 140, 80))
        else:
            d.rectangle([ox + x * C - 5, oy + y * C + 4, ox + x * C + 5, oy + (y + 1) * C - 4], fill=(190, 140, 80))
    if key == "exterior":
        # el camino también entra al claro
        pass
    for (k, x, y, txt) in p.get("marcas", []):
        px, py = ox + x * C, oy + y * C
        c = ICON[k]
        if k == "sello":
            d.regular_polygon((px, py, 13), 5, fill=c, outline=(80, 50, 0))
        elif k == "inicio":
            d.polygon([(px - 12, py + 10), (px + 12, py + 10), (px, py - 14)], fill=c)
        elif k == "armario":
            d.rectangle([px - 8, py - 11, px + 8, py + 11], fill=c, outline=(40, 25, 15), width=2)
            d.line([(px, py - 9), (px, py + 9)], fill=(40, 25, 15), width=2)
        elif k == "escalera":
            for i in range(5):
                d.line([(px - 13, py - 12 + i * 6), (px + 13, py - 12 + i * 6)], fill=c, width=3)
        elif k == "lampara":
            d.ellipse([px - 8, py - 8, px + 8, py + 8], fill=c)
        elif k == "circulo":
            d.ellipse([px - 40, py - 40, px + 40, py + 40], outline=c, width=5)
            d.regular_polygon((px, py, 34), 5, outline=c)
        else:
            d.ellipse([px - 9, py - 9, px + 9, py + 9], fill=c, outline=(0, 0, 0), width=2)
        if txt:
            d.text((px + 16, py - 9), txt, fill=c, font=font(15, True))
    return im

def legend(Wd):
    items = [("inicio", "Inicio"), ("sello", "Sello"), ("armario", "Armario (esconderse)"), ("escalera", "Escalera"),
             ("lampara", "Lámpara"), ("pasadizo", "Pasadizo secreto"), ("tunel", "Túnel / conexión"), ("circulo", "Ritual")]
    im = Image.new("RGB", (Wd, 120), (14, 12, 12))
    d = ImageDraw.Draw(im)
    x, y = 40, 20
    for k, t in items:
        c = ICON[k]
        d.ellipse([x, y, x + 18, y + 18], fill=c)
        d.text((x + 26, y - 1), t, fill=(220, 210, 195), font=font(17))
        x += 60 + d.textlength(t, font=font(17))
        if x > Wd - 260:
            x, y = 40, y + 40
    return im

imgs = {k: draw(k, 34 if k in ("baja", "alta", "atico") else (13 if k == "exterior" else 24)) for k in PLANTAS}
for k, im in imgs.items():
    im.save(os.path.join(OUT, f"plano_{k}.png"))
print("PLANO OK", {k: im.size for k, im in imgs.items()})
