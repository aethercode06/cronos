#!/usr/bin/env python3
"""Kit de la casa de Zarek modelado en Blender (bpy): lo que antes eran cajas hechas por código.

  molduras con perfil de verdad (zócalo, guardasilla, riel de cuadros, cornisa), arrimadero de cuarterones,
  marco de puerta (tabla de jamba, moldura acanalada, plinto y roseta) y el armario-escondite (cuerpo, dos puertas
  con su bisagra en el origen, bisagras, pomos y cerradura de latón).

uso: python3 kit_casa.py <carpeta_salida> [ver=<carpeta_fotos>] [solo=pieza1,pieza2]

Orientación de las piezas de perfil: Blender X = a lo largo (0 → 1 m), Z = arriba, −Y = hacia fuera de la pared.
En Godot (glTF): +X a lo largo, +Y arriba, +Z hacia fuera. El código las coloca y las estira solo a lo largo.
Los materiales llevan nombre (madera, revestimiento, moldura, laton, interior): Godot les pone los suyos."""
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix

ARGS = [a for a in sys.argv[1:]]
OUT = next((a for a in ARGS if '=' not in a), '/tmp/kit')
VER = next((a[4:] for a in ARGS if a.startswith('ver=')), '')
SOLO = next((a[5:].split(',') for a in ARGS if a.startswith('solo=')), None)
os.makedirs(OUT, exist_ok=True)

COLORES = {
    'madera': ((0.33, 0.2, 0.12), 0.55, 0.0),
    'revestimiento': ((0.4, 0.27, 0.17), 0.6, 0.0),
    'moldura': ((0.78, 0.74, 0.66), 0.7, 0.0),
    'laton': ((0.78, 0.6, 0.3), 0.3, 1.0),
    'interior': ((0.18, 0.12, 0.08), 0.8, 0.0),
    'marco': ((0.72, 0.7, 0.64), 0.55, 0.0),
    'cristal': ((0.12, 0.16, 0.18), 0.05, 0.0),
    'piedra': ((0.7, 0.66, 0.58), 0.85, 0.0),
    'contraventana': ((0.2, 0.26, 0.22), 0.7, 0.0),
    'madera_vieja': ((0.35, 0.3, 0.24), 0.9, 0.0),
    'hierro': ((0.15, 0.13, 0.12), 0.5, 0.8),
    'madera_clara': ((0.45, 0.3, 0.18), 0.5, 0.0),
    'alfombra': ((0.35, 0.06, 0.07), 0.9, 0.0),
    'llama': ((1.0, 0.7, 0.35), 0.5, 0.0),
    'baquelita': ((0.06, 0.04, 0.03), 0.35, 0.0),
    'cable': ((0.12, 0.1, 0.08), 0.8, 0.0),
    'porcelana': ((0.86, 0.84, 0.78), 0.25, 0.0),
    'oro': ((0.8, 0.62, 0.3), 0.3, 1.0),
    'plata': ((0.75, 0.75, 0.74), 0.25, 1.0),
    'tela': ((0.85, 0.82, 0.74), 0.9, 0.0),
    'corteza': ((0.18, 0.13, 0.09), 0.95, 0.0),
    'corte': ((0.42, 0.3, 0.18), 0.9, 0.0),
    'brasas': ((1.0, 0.35, 0.08), 0.8, 0.0),
    'ceniza': ((0.32, 0.3, 0.28), 1.0, 0.0),
    'negro': ((0.02, 0.02, 0.02), 0.35, 0.0),
    'fieltro': ((0.12, 0.2, 0.1), 1.0, 0.0),
    'etiqueta': ((0.55, 0.08, 0.06), 0.7, 0.0),
}

def escena_nueva():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def material(nombre):
    m = bpy.data.materials.get(nombre)
    if m:
        return m
    col, rough, metal = COLORES[nombre]
    m = bpy.data.materials.new(nombre)
    m.use_nodes = True
    p = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    p.inputs['Base Color'].default_value = (col[0], col[1], col[2], 1.0)
    p.inputs['Roughness'].default_value = rough
    p.inputs['Metallic'].default_value = metal
    m.diffuse_color = (col[0], col[1], col[2], 1.0)
    return m

# ---------------------------------------------------------------- utilidades de malla
class Malla:
    """Junta trozos (bmesh) con su material y sale como un objeto con aristas vivas y curvas suaves."""
    def __init__(self, mats):
        self.bm = bmesh.new()
        self.mats = mats

    def poner(self, t, mat):
        bmesh.ops.recalc_face_normals(t, faces=t.faces)
        for f in t.faces:
            f.material_index = self.mats.index(mat)
        me = bpy.data.meshes.new('_t')
        t.to_mesh(me)
        t.free()
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)

    def objeto(self, nombre, angulo=32.0, origen=(0.0, 0.0, 0.0)):
        bm = self.bm
        if origen != (0.0, 0.0, 0.0):
            bmesh.ops.translate(bm, verts=bm.verts, vec=-Vector(origen))
        bm.normal_update()
        lim = math.radians(angulo)
        for f in bm.faces:
            f.smooth = True
        for e in bm.edges:
            lf = e.link_faces
            e.smooth = len(lf) == 2 and lf[0].normal.angle(lf[1].normal, 0.0) < lim
        me = bpy.data.meshes.new(nombre)
        bm.to_mesh(me)
        bm.free()
        for m in self.mats:
            me.materials.append(material(m))
        ob = bpy.data.objects.new(nombre, me)
        bpy.context.scene.collection.objects.link(ob)
        if origen != (0.0, 0.0, 0.0):
            ob.location = Vector(origen)
        return ob

def caja(x0, x1, y0, y1, z0, z1, bisel=0.0, seg=1):
    t = bmesh.new()
    bmesh.ops.create_cube(t, size=1.0)
    for v in t.verts:
        v.co = Vector((x0 + (v.co.x + 0.5) * (x1 - x0), y0 + (v.co.y + 0.5) * (y1 - y0), z0 + (v.co.z + 0.5) * (z1 - z0)))
    if bisel > 0.0:
        bmesh.ops.bevel(t, geom=list(t.edges), offset=bisel, segments=seg, affect='EDGES', profile=0.5, clamp_overlap=True)
    return t

def arco(cx, cy, r, a0, a1, n=6):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * k / n)), cy + r * math.sin(math.radians(a0 + (a1 - a0) * k / n))) for k in range(n + 1)]

def unir(*partes):
    out = []
    for p in partes:
        for q in p:
            if not out or abs(out[-1][0] - q[0]) > 1e-6 or abs(out[-1][1] - q[1]) > 1e-6:
                out.append((q[0], q[1]))
    if len(out) > 2 and abs(out[0][0] - out[-1][0]) < 1e-6 and abs(out[0][1] - out[-1][1]) < 1e-6:
        out.pop()
    return out

def extruir(pts, largo=1.0):
    """Prisma de perfil pts = [(fuera, arriba), …] (de la pared a la pared) a lo largo de X."""
    t = bmesh.new()
    A = [t.verts.new((0.0, -o, u)) for (o, u) in pts]
    B = [t.verts.new((largo, -o, u)) for (o, u) in pts]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        t.faces.new((A[i], A[j], B[j], B[i]))
    t.faces.new(A[::-1])
    t.faces.new(B)
    return t

def barrer(pts, camino, normales, z0=0.0):
    """Barre el perfil pts = [(fuera, arriba), …] por un camino horizontal (lista de (x, y)) con esquinas a inglete:
    normales[i] = hacia fuera del tramo i (de camino[i] a camino[i+1]). Abierto: tapas en los dos extremos."""
    t = bmesh.new()
    nv = len(camino)
    anillos = []
    for i in range(nv):
        if i == 0:
            m = Vector(normales[0])
        elif i == nv - 1:
            m = Vector(normales[-1])
        else:
            a, b = Vector(normales[i - 1]), Vector(normales[i])
            bis = (a + b)
            m = bis / (1.0 + a.dot(b))   # inglete: el perfil mantiene su grueso en los dos tramos
        c = Vector((camino[i][0], camino[i][1], 0.0))
        m3 = Vector((m.x, m.y, 0.0))
        anillos.append([t.verts.new(c + m3 * o + Vector((0, 0, z0 + u))) for (o, u) in pts])
    n = len(pts)
    for i in range(nv - 1):
        A, B = anillos[i], anillos[i + 1]
        for k in range(n):
            k2 = (k + 1) % n
            t.faces.new((A[k], A[k2], B[k2], B[k]))
    t.faces.new(anillos[0][::-1])
    t.faces.new(anillos[-1])
    return t

def torno(perfil, n=28):
    """Sólido de revolución alrededor de Z: perfil = [(radio, altura), …] de abajo arriba (radios > 0)."""
    t = bmesh.new()
    anillos = []
    for (r, h) in perfil:
        anillos.append([t.verts.new((r * math.cos(2 * math.pi * k / n), r * math.sin(2 * math.pi * k / n), h)) for k in range(n)])
    for i in range(len(anillos) - 1):
        a, b = anillos[i], anillos[i + 1]
        for k in range(n):
            k2 = (k + 1) % n
            t.faces.new((a[k], a[k2], b[k2], b[k]))
    t.faces.new(anillos[0][::-1])
    t.faces.new(anillos[-1])
    return t

def mover(t, m):
    bmesh.ops.transform(t, matrix=m, verts=t.verts)
    return t

def panel_elevado(u0, u1, v0, v1, y_atras, alto, chaflan, borde=0.003):
    """Cuarterón: tabla con el centro en relieve y los bordes en chaflán (como los de las puertas antiguas).
    u = X, v = Z; sobresale hacia −Y desde y_atras hasta y_atras − alto."""
    t = bmesh.new()
    def anillo(y, d):
        return [t.verts.new((u0 + d, y, v0 + d)), t.verts.new((u1 - d, y, v0 + d)), t.verts.new((u1 - d, y, v1 - d)), t.verts.new((u0 + d, y, v1 - d))]
    a = anillo(y_atras, 0.0)
    b = anillo(y_atras - borde, 0.0)
    c = anillo(y_atras - alto, chaflan)
    t.faces.new(a[::-1])
    for r0, r1 in ((a, b), (b, c)):
        for i in range(4):
            j = (i + 1) % 4
            t.faces.new((r0[i], r0[j], r1[j], r1[i]))
    t.faces.new(c)
    return t

# ---------------------------------------------------------------- perfiles de las molduras
def perfil_zocalo():
    return unir([(0.0, 0.0), (0.031, 0.0)], arco(0.018, 0.0, 0.013, 0, 90), [(0.018, 0.166), (0.022, 0.168)],
                arco(0.022, 0.178, 0.010, -90, 90), arco(0.022, 0.205, 0.017, 270, 180), [(0.005, 0.212), (0.0, 0.212)])

def perfil_guardasilla():
    return unir([(0.0, 0.0), (0.008, 0.0)], arco(0.018, 0.0, 0.010, 180, 90), arco(0.018, 0.03, 0.02, -90, 90, 8),
                arco(0.018, 0.06, 0.010, 270, 180), [(0.008, 0.07), (0.0, 0.07)])

def perfil_riel():
    return unir([(0.0, 0.0), (0.008, 0.0), (0.02, 0.012), (0.0229, 0.026)], arco(0.016, 0.03, 0.008, -30, 120),
                [(0.006, 0.04), (0.006, 0.045), (0.0, 0.045)])

def perfil_cornisa():
    return unir([(0.0, -0.26), (0.010, -0.26)], arco(0.010, -0.252, 0.008, -90, 90), [(0.014, -0.238)],
                arco(0.08, -0.238, 0.066, 180, 90, 8), arco(0.08, -0.106, 0.066, 270, 360, 8),
                [(0.146, -0.096), (0.158, -0.096), (0.158, -0.07), (0.17, -0.068), (0.17, -0.03)],
                arco(0.19, -0.03, 0.02, 180, 90), [(0.2, -0.01), (0.2, 0.0), (0.0, 0.0)])

def perfil_marco():
    """Moldura acanalada del marco: (fuera, ancho) con el ancho de 0 (lado del hueco) a 0,11 m."""
    pts = [(0.0, 0.0), (0.016, 0.0)] + arco(0.016, 0.008, 0.008, -90, 90) + [(0.021, 0.018)]
    for c in (0.034, 0.052, 0.07):
        pts += [(0.021, c - 0.006)] + arco(0.021, c, 0.006, 270, 90, 6)
    pts += [(0.021, 0.084), (0.028, 0.086)] + arco(0.024, 0.098, 0.006, 0, 90) + [(0.018, 0.104), (0.018, 0.11), (0.0, 0.11)]
    return unir(pts)

def perfil_tabla():
    """Tabla de jamba (forro del canto del muro): 1,8 cm de grueso y 1 m de ancho (se estira al fondo del muro)."""
    return [(0.0, 0.0), (0.016, 0.0), (0.018, 0.002), (0.018, 0.998), (0.016, 1.0), (0.0, 1.0)]

def perfil_simple(nombre, pts, mat):
    escena_nueva()
    m = Malla([mat])
    m.poner(extruir(pts), mat)
    return [m.objeto(nombre)]

# ---------------------------------------------------------------- arrimadero de cuarterones
def arrimadero(nombre, H):
    """Módulo de 0,8 m de ancho: tabla de fondo, medio montante a cada lado (juntos hacen uno de 9 cm), travesaños y
    cuarterón en relieve. Sobresale 2,2 cm; el zócalo tapa los primeros 21 cm y la guardasilla el remate."""
    escena_nueva()
    m = Malla(['revestimiento', 'madera'])
    W = 0.8
    m.poner(caja(0.0, W, -0.008, 0.0, 0.0, H), 'revestimiento')
    b = 0.0025
    for (x0, x1) in ((0.0, 0.045), (W - 0.045, W)):
        m.poner(caja(x0, x1, -0.022, -0.004, 0.0, H, b), 'madera')
    m.poner(caja(0.045, W - 0.045, -0.022, -0.004, 0.2, 0.32, b), 'madera')
    m.poner(caja(0.045, W - 0.045, -0.022, -0.004, H - 0.11, H, b), 'madera')
    # junquillo alrededor del cuarterón (cuarto de bocel) y el cuarterón
    u0, u1, v0, v1 = 0.045, W - 0.045, 0.32, H - 0.11
    r = 0.009
    for (a0, a1, eje, fijo, signo) in ((u0, u1, 'u', v0, 1), (u0, u1, 'u', v1, -1), (v0, v1, 'v', u0, 1), (v0, v1, 'v', u1, -1)):
        pts = unir([(0.0, 0.0), (r, 0.0)], arco(0.0, 0.0, r, 0, 90), [(0.0, r)])
        t = extruir([(o + 0.004, u) for (o, u) in pts], largo=1.0)
        # el perfil sale con X a lo largo; se coloca a lo largo del borde del hueco del marco
        if eje == 'u':
            mt = Matrix.Translation((a0, 0.0, fijo)) @ Matrix.Diagonal((a1 - a0, 1.0, signo, 1.0))
        else:
            mt = Matrix.Translation((fijo, 0.0, a0)) @ Matrix.Rotation(math.radians(-90 if signo > 0 else 90), 4, 'Y') @ Matrix.Diagonal((a1 - a0, 1.0, 1.0, 1.0))
            if signo < 0:
                mt = Matrix.Translation((fijo, 0.0, a1)) @ Matrix.Rotation(math.radians(90), 4, 'Y') @ Matrix.Diagonal((a1 - a0, 1.0, 1.0, 1.0))
        m.poner(mover(t, mt), 'madera')
    m.poner(panel_elevado(u0 + 0.012, u1 - 0.012, v0 + 0.012, v1 - 0.012, -0.008, 0.014, 0.04), 'revestimiento')
    return [m.objeto(nombre)]

RAMPA = (0.52, 0.38, 0.88)   # dos peldaños (huella 0,26, contrahuella 0,19) y alto del arrimadero de la escalera

def arrimadero_rampa(nombre, baja):
    """Arrimadero inclinado de la pared de una escalera: el mismo cuarterón que el de las salas, con los montantes
    verticales y los travesaños siguiendo la escalera. Módulo de dos peldaños (0,52 m en planta, sube 0,38 m) y
    0,88 m de alto sobre la línea de la zanca. baja = la versión que baja hacia +X (para la otra mano)."""
    escena_nueva()
    m = Malla(['revestimiento', 'madera'])
    W, H, alto = RAMPA
    k = -H / W if baja else H / W
    sh = Matrix(((1, 0, 0, 0), (0, 1, 0, 0), (k, 0, 1, 0), (0, 0, 0, 1)))
    def pon(t, mat):
        m.poner(mover(t, sh), mat)
    pon(caja(0.0, W, -0.008, 0.0, 0.0, alto), 'revestimiento')
    b = 0.0025
    for (x0, x1) in ((0.0, 0.04), (W - 0.04, W)):
        pon(caja(x0, x1, -0.022, -0.004, 0.0, alto, b), 'madera')
    pon(caja(0.04, W - 0.04, -0.022, -0.004, 0.0, 0.1, b), 'madera')
    pon(caja(0.04, W - 0.04, -0.022, -0.004, alto - 0.1, alto, b), 'madera')
    u0, u1, v0, v1 = 0.04, W - 0.04, 0.1, alto - 0.1
    r = 0.009
    for (a0, a1, eje, fijo, signo) in ((u0, u1, 'u', v0, 1), (u0, u1, 'u', v1, -1), (v0, v1, 'v', u0, 1), (v0, v1, 'v', u1, -1)):
        pts = unir([(0.0, 0.0), (r, 0.0)], arco(0.0, 0.0, r, 0, 90), [(0.0, r)])
        t = extruir([(o + 0.004, u) for (o, u) in pts], largo=1.0)
        if eje == 'u':
            mt = Matrix.Translation((a0, 0.0, fijo)) @ Matrix.Diagonal((a1 - a0, 1.0, signo, 1.0))
        else:
            mt = Matrix.Translation((fijo, 0.0, a0)) @ Matrix.Rotation(math.radians(-90 if signo > 0 else 90), 4, 'Y') @ Matrix.Diagonal((a1 - a0, 1.0, 1.0, 1.0))
            if signo < 0:
                mt = Matrix.Translation((fijo, 0.0, a1)) @ Matrix.Rotation(math.radians(90), 4, 'Y') @ Matrix.Diagonal((a1 - a0, 1.0, 1.0, 1.0))
        pon(mover(t, mt), 'madera')
    pon(panel_elevado(u0 + 0.012, u1 - 0.012, v0 + 0.012, v1 - 0.012, -0.008, 0.014, 0.035), 'revestimiento')
    return [m.objeto(nombre)]

# ---------------------------------------------------------------- marco de puerta: plinto y roseta
def plinto():
    escena_nueva()
    m = Malla(['madera'])
    m.poner(caja(0.0, 0.12, -0.036, 0.0, 0.0, 0.26, 0.005, 2), 'madera')
    # remate: un bocel bajo el canto de arriba
    m.poner(caja(-0.004, 0.124, -0.04, 0.0, 0.215, 0.235, 0.006, 2), 'madera')
    return [m.objeto('marco_plinto')]

def roseta():
    """Taco de esquina del marco con una roseta de anillos (ojo de buey) tallada."""
    escena_nueva()
    m = Malla(['madera'])
    m.poner(caja(0.0, 0.13, -0.032, 0.0, 0.0, 0.13, 0.004, 2), 'madera')
    perfil = [(0.052, 0.0), (0.052, 0.002), (0.049, 0.006), (0.043, 0.008), (0.039, 0.005), (0.035, 0.004), (0.032, 0.009),
              (0.027, 0.011), (0.022, 0.008), (0.018, 0.006), (0.014, 0.011), (0.009, 0.015), (0.004, 0.0165), (0.001, 0.017)]
    t = torno(perfil, 32)
    # el eje del torno (Z) pasa a ser −Y (hacia fuera) y se centra en la cara del taco
    mover(t, Matrix.Translation((0.065, -0.032, 0.065)) @ Matrix.Rotation(math.radians(90), 4, 'X'))
    m.poner(t, 'madera')
    return [m.objeto('marco_roseta')]

# ---------------------------------------------------------------- armario-escondite
def armario():
    """Armario ropero victoriano de 1,6 × 0,85 × 2,5 m (el hueco del escondite de siempre), hueco por dentro.
    Frente hacia −Y (Godot +Z). Puertas aparte con el origen en su bisagra."""
    escena_nueva()
    W, D, H = 1.6, 0.85, 2.5
    x0, x1, yf, yb = -W / 2, W / 2, -D / 2, D / 2
    c = Malla(['madera', 'interior', 'laton'])
    g = 0.03
    # costados, fondo, suelo y techo (por dentro oscuros)
    for sx in (-1, 1):
        xa = x1 - g if sx > 0 else x0
        c.poner(caja(xa, xa + g, yf, yb, 0.1, 2.36, 0.003), 'madera')
    c.poner(caja(x0 + g, x1 - g, yb - 0.02, yb, 0.1, 2.36), 'interior')
    c.poner(caja(x0 + g, x1 - g, yf + 0.02, yb - 0.02, 0.1, 0.14), 'interior')
    c.poner(caja(x0 + g, x1 - g, yf + 0.02, yb - 0.02, 2.33, 2.36), 'interior')
    # frente: montantes y travesaños del marco
    c.poner(caja(x0, x0 + 0.05, yf - 0.006, yf + 0.02, 0.1, 2.36, 0.003), 'madera')
    c.poner(caja(x1 - 0.05, x1, yf - 0.006, yf + 0.02, 0.1, 2.36, 0.003), 'madera')
    c.poner(caja(x0, x1, yf - 0.006, yf + 0.02, 2.26, 2.36, 0.003), 'madera')
    c.poner(caja(x0, x1, yf - 0.006, yf + 0.02, 0.1, 0.2, 0.003), 'madera')
    # zócalo con moldura y patas de bollo
    # el camino da la vuelta por el costado izquierdo, el frente y el costado derecho, con las esquinas a inglete
    camino = [(x0, yb), (x0, yf), (x1, yf), (x1, yb)]
    normales = [(-1, 0), (0, -1), (1, 0)]
    zo = unir([(0.0, 0.0), (0.03, 0.0), (0.03, 0.07)], arco(0.022, 0.08, 0.012, -45, 90), [(0.0, 0.092)])
    c.poner(barrer(zo, camino, normales, 0.1), 'madera')
    for px in (x0 + 0.07, x1 - 0.07):
        for py in (yf + 0.07, yb - 0.07):
            t = torno([(0.035, 0.0), (0.05, 0.012), (0.058, 0.035), (0.055, 0.06), (0.045, 0.08), (0.04, 0.1)], 20)
            c.poner(mover(t, Matrix.Translation((px, py, 0.0))), 'madera')
    # cornisa de arriba (perfil de corona) por delante y por los lados, y el copete
    co = unir([(0.0, 0.0), (0.012, 0.0)], arco(0.012, 0.008, 0.008, -90, 90), arco(0.06, 0.016, 0.044, 180, 90, 8),
              arco(0.06, 0.104, 0.044, 270, 360, 8), [(0.104, 0.112), (0.11, 0.112), (0.11, 0.14), (0.0, 0.14)])
    c.poner(barrer(co, camino, normales, 2.36), 'madera')
    c.poner(caja(x0 - 0.115, x1 + 0.115, yf - 0.115, yb, 2.5, 2.53, 0.004), 'madera')
    # tapa del techo del armario por encima de la cornisa (no se ve el hueco de dentro)
    c.poner(caja(x0, x1, yf, yb, 2.36, 2.5), 'madera')
    # copete: tabla recortada en arco con un florón
    t = bmesh.new()
    n = 20
    base = []
    for k in range(n + 1):
        u = -0.5 + k / n
        z = 2.53 + 0.05 + 0.2 * math.cos(u * math.pi) ** 1.5
        base.append((u * 0.95, z))
    fr = [t.verts.new((x, yf - 0.09, z)) for (x, z) in base] + [t.verts.new((0.475, yf - 0.09, 2.53)), t.verts.new((-0.475, yf - 0.09, 2.53))]
    bk = [t.verts.new((v.co.x, yf - 0.06, v.co.z)) for v in fr]
    t.faces.new(fr[::-1])
    t.faces.new(bk)
    m2 = len(fr)
    for i in range(m2):
        j = (i + 1) % m2
        t.faces.new((fr[i], fr[j], bk[j], bk[i]))
    c.poner(t, 'madera')
    t = torno([(0.03, 0.0), (0.04, 0.02), (0.03, 0.05), (0.012, 0.07), (0.004, 0.09)], 16)
    c.poner(mover(t, Matrix.Translation((0.0, yf - 0.075, 2.8))), 'madera')
    # barra de colgar y balda de los sombreros
    t = torno([(0.012, 0.0), (0.012, W - 2 * g)], 12)
    c.poner(mover(t, Matrix.Translation((x0 + g, 0.0, 1.98)) @ Matrix.Rotation(math.radians(90), 4, 'Y')), 'laton')
    c.poner(caja(x0 + g, x1 - g, 0.05, yb - 0.02, 2.13, 2.155), 'interior')
    cuerpo = c.objeto('cuerpo')

    # puertas: marco con dos cuarterones (el de arriba más alto), junquillo, bisagras y la cerradura en la derecha
    puertas = []
    for lado in (-1, 1):
        p = Malla(['madera', 'laton', 'interior'])
        xa, xb = (x0 + 0.02, -0.004) if lado < 0 else (0.004, x1 - 0.02)
        za, zb = 0.21, 2.27
        yfr, ybk = yf - 0.034, yf - 0.006
        p.poner(caja(xa, xb, ybk - 0.012, ybk, za, zb), 'interior')
        e = 0.07
        p.poner(caja(xa, xa + e, yfr, ybk - 0.006, za, zb, 0.003), 'madera')
        p.poner(caja(xb - e, xb, yfr, ybk - 0.006, za, zb, 0.003), 'madera')
        for (z0, z1) in ((za, za + 0.12), (0.98, 1.08), (zb - 0.1, zb)):
            p.poner(caja(xa + e, xb - e, yfr, ybk - 0.006, z0, z1, 0.003), 'madera')
        for (z0, z1) in ((za + 0.12, 0.98), (1.08, zb - 0.1)):
            p.poner(panel_elevado(xa + e + 0.008, xb - e - 0.008, z0 + 0.008, z1 - 0.008, ybk - 0.006, 0.018, 0.045), 'madera')
        # bisagras de latón en el canto de fuera
        xh = xa - 0.004 if lado < 0 else xb + 0.004
        for zh in (0.45, 1.25, 2.05):
            t = torno([(0.009, 0.0), (0.009, 0.07)], 12)
            p.poner(mover(t, Matrix.Translation((xh, yfr + 0.004, zh - 0.035))), 'laton')
        # pomo (cerca del canto de dentro) y, en la de la derecha, la bocallave con su ojo
        xp = xb - 0.04 if lado < 0 else xa + 0.04
        t = torno([(0.012, 0.0), (0.008, 0.012), (0.009, 0.022), (0.02, 0.032), (0.022, 0.042), (0.016, 0.05), (0.004, 0.052)], 18)
        p.poner(mover(t, Matrix.Translation((xp, yfr, 1.36)) @ Matrix.Rotation(math.radians(90), 4, 'X')), 'laton')
        if lado > 0:
            bo = caja(xp - 0.018, xp + 0.018, yfr - 0.003, yfr, 1.12, 1.2, 0.0015)
            p.poner(bo, 'laton')
            ojo = torno([(0.006, 0.0), (0.006, 0.004)], 12)
            p.poner(mover(ojo, Matrix.Translation((xp, yfr - 0.0035, 1.17)) @ Matrix.Rotation(math.radians(90), 4, 'X')), 'interior')
            p.poner(caja(xp - 0.0025, xp + 0.0025, yfr - 0.0045, yfr - 0.003, 1.138, 1.165), 'interior')
        bis = (x0 + 0.02, yf - 0.02, 0.0) if lado < 0 else (x1 - 0.02, yf - 0.02, 0.0)
        ob = p.objeto('puerta_izq' if lado < 0 else 'puerta_der', origen=bis)
        puertas.append(ob)
    return [cuerpo] + puertas

# ---------------------------------------------------------------- ventanas
def ventana_hojas():
    """Ventana de guillotina para el hueco de 1,6 × 2,0 m: cerco, alféizar exterior inclinado y dos hojas de seis
    cristales (la de abajo por dentro, la de arriba por fuera). Origen: centro de abajo del hueco, en el plano del
    cristal; −Y = hacia dentro de la casa (Godot +Z)."""
    escena_nueva()
    m = Malla(['marco', 'cristal'])
    W, H = 1.6, 2.0
    x0, x1 = -W / 2, W / 2
    b = 0.002
    # cerco: jambas, cabecero y vierteaguas (inclinado hacia fuera)
    m.poner(caja(x0, x0 + 0.07, -0.07, 0.07, 0.0, H, b), 'marco')
    m.poner(caja(x1 - 0.07, x1, -0.07, 0.07, 0.0, H, b), 'marco')
    m.poner(caja(x0, x1, -0.07, 0.07, H - 0.08, H, b), 'marco')
    t = bmesh.new()
    pts = [(x0, -0.07, 0.0), (x1, -0.07, 0.0), (x1, 0.11, 0.0), (x0, 0.11, 0.0),
           (x0, -0.07, 0.07), (x1, -0.07, 0.07), (x1, 0.11, 0.035), (x0, 0.11, 0.035)]
    v = [t.verts.new(p) for p in pts]
    for f in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        t.faces.new([v[i] for i in f])
    m.poner(t, 'marco')
    # dos hojas: cada una con su marco, dos montantes finos y un travesaño (seis cristales)
    xa, xb = x0 + 0.07, x1 - 0.07
    zm = (0.07 + H - 0.08) / 2
    for (za, zb, y0, y1) in ((0.07, zm + 0.02, -0.045, -0.005), (zm - 0.02, H - 0.08, 0.005, 0.045)):
        e = 0.055
        m.poner(caja(xa, xa + e, y0, y1, za, zb, b), 'marco')
        m.poner(caja(xb - e, xb, y0, y1, za, zb, b), 'marco')
        m.poner(caja(xa + e, xb - e, y0, y1, za, za + 0.07, b), 'marco')
        m.poner(caja(xa + e, xb - e, y0, y1, zb - 0.05, zb, b), 'marco')
        ya, yb = (y0 + y1) / 2 - 0.012, (y0 + y1) / 2 + 0.012
        ancho = (xb - xa - 2 * e)
        for k in (1, 2):
            xm = xa + e + ancho * k / 3
            m.poner(caja(xm - 0.011, xm + 0.011, ya, yb, za + 0.07, zb - 0.05, 0.001), 'marco')
        zmid = (za + 0.07 + zb - 0.05) / 2
        m.poner(caja(xa + e, xb - e, ya, yb, zmid - 0.011, zmid + 0.011, 0.001), 'marco')
        yc = (y0 + y1) / 2
        m.poner(caja(xa + e, xb - e, yc - 0.002, yc + 0.002, za + 0.07, zb - 0.05), 'cristal')
    return [m.objeto('ventana_hojas')]

def mensula(t_dest, x, y0, z_arriba, ancho, vuelo, alto, mat_malla, mat):
    """Ménsula de voluta: perfil de S que sale del muro (y0) hacia fuera (−Y) bajo una losa."""
    pts = unir([(0.0, -alto), (0.03, -alto)], arco(0.03, -alto + 0.05, 0.05, -90, 0, 5),
               arco(0.12 * vuelo / 0.2, -0.04, (0.12 * vuelo / 0.2) - 0.08, 180, 90, 6), [(vuelo, 0.0), (0.0, 0.0)])
    t = extruir(pts, ancho)
    mover(t, Matrix.Translation((x - ancho / 2, y0, z_arriba)))
    mat_malla.poner(t, mat)

def ventana_piedra(nombre, alta):
    """Recerco de piedra por fuera: jambas con chaflán, dintel con clave, alféizar con dos ménsulas y, arriba, un
    frontón (planta baja) o una cornisa recta sobre ménsulas (pisos altos). Origen: centro de abajo del hueco en la
    cara de la fachada; −Y = hacia fuera de la casa (Godot +Z)."""
    escena_nueva()
    m = Malla(['piedra'])
    W, H = 1.6, 2.0
    for sx in (-1, 1):
        xa = sx * (W / 2 + 0.01)
        xb = sx * (W / 2 + 0.25)
        m.poner(caja(min(xa, xb), max(xa, xb), -0.12, 0.0, -0.06, H + 0.24, 0.012, 2), 'piedra')
    # dintel con clave
    m.poner(caja(-W / 2 - 0.3, W / 2 + 0.3, -0.13, 0.0, H, H + 0.26, 0.012, 2), 'piedra')
    t = bmesh.new()
    kz0, kz1 = H - 0.06, H + 0.36
    pts = [(-0.11, kz0), (0.11, kz0), (0.15, kz1), (-0.15, kz1)]
    fr = [t.verts.new((x, -0.18, z)) for (x, z) in pts]
    bk = [t.verts.new((x, 0.0, z)) for (x, z) in pts]
    t.faces.new(fr)
    t.faces.new(bk[::-1])
    for i in range(4):
        j = (i + 1) % 4
        t.faces.new((fr[j], fr[i], bk[i], bk[j]))
    m.poner(t, 'piedra')
    # alféizar con su goterón y dos ménsulas
    al = unir([(0.0, -0.1), (0.27, -0.1), (0.29, -0.08), (0.29, -0.02), (0.27, 0.0), (0.0, 0.02)])
    t = extruir(al, W + 0.6)
    mover(t, Matrix.Translation((-W / 2 - 0.3, 0.0, -0.02)))
    m.poner(t, 'piedra')
    for sx in (-0.62, 0.62):
        mensula(None, sx, 0.0, -0.12, 0.14, 0.2, 0.26, m, 'piedra')
    if not alta:
        # frontón triangular con su cornisa inclinada
        base, cima = H + 0.3, H + 0.78
        t = bmesh.new()
        tri = [(-1.2, base), (1.2, base), (0.0, cima)]
        fr = [t.verts.new((x, -0.16, z)) for (x, z) in tri]
        bk = [t.verts.new((x, 0.0, z)) for (x, z) in tri]
        t.faces.new(fr)
        t.faces.new(bk[::-1])
        for i in range(3):
            j = (i + 1) % 3
            t.faces.new((fr[j], fr[i], bk[i], bk[j]))
        m.poner(t, 'piedra')
        co = unir([(0.0, 0.0), (0.2, 0.0), (0.22, 0.02), (0.22, 0.06), (0.18, 0.08), (0.0, 0.08)])
        largo = math.hypot(1.25, cima - base + 0.04)
        ang = math.atan2(cima - base + 0.04, 1.25)
        # cornisas inclinadas: la izquierda sube de la esquina al vértice y la derecha baja del vértice a su esquina
        t = extruir(co, largo)
        mover(t, Matrix.Translation((-1.25, 0.0, base - 0.04)) @ Matrix.Rotation(-ang, 4, 'Y'))
        m.poner(t, 'piedra')
        t = extruir(co, largo)
        mover(t, Matrix.Translation((0.0, 0.0, cima)) @ Matrix.Rotation(ang, 4, 'Y'))
        m.poner(t, 'piedra')
        m.poner(caja(-1.25, 1.25, -0.2, 0.0, base - 0.05, base + 0.02, 0.008), 'piedra')
    else:
        co = unir([(0.0, 0.0), (0.18, 0.0), (0.24, 0.04), (0.26, 0.09), (0.3, 0.1), (0.3, 0.14), (0.0, 0.14)])
        t = extruir(co, 2.5)
        mover(t, Matrix.Translation((-1.25, 0.0, H + 0.27)))
        m.poner(t, 'piedra')
        for sx in (-1.05, 1.05):
            mensula(None, sx, 0.0, H + 0.27, 0.12, 0.18, 0.3, m, 'piedra')
    return [m.objeto(nombre)]

def contraventana():
    """Contraventana de lamas de 0,82 × 2,15 m (centro en el origen; −Y = su cara de fuera)."""
    escena_nueva()
    m = Malla(['contraventana'])
    W, H = 0.82, 2.15
    x0, x1, z0, z1 = -W / 2, W / 2, -H / 2, H / 2
    b = 0.002
    m.poner(caja(x0, x0 + 0.07, -0.025, 0.025, z0, z1, b), 'contraventana')
    m.poner(caja(x1 - 0.07, x1, -0.025, 0.025, z0, z1, b), 'contraventana')
    for (za, zb) in ((z0, z0 + 0.1), (-0.04, 0.04), (z1 - 0.1, z1)):
        m.poner(caja(x0 + 0.07, x1 - 0.07, -0.025, 0.025, za, zb, b), 'contraventana')
    # lamas inclinadas
    for (za, zb) in ((z0 + 0.1, -0.04), (0.04, z1 - 0.1)):
        n = int((zb - za) / 0.07)
        for k in range(n):
            zc = za + (k + 0.5) * (zb - za) / n
            t = caja(x0 + 0.07, x1 - 0.07, -0.006, 0.006, -0.032, 0.032, 0.001)
            mover(t, Matrix.Translation((0.0, 0.0, zc)) @ Matrix.Rotation(math.radians(40), 4, 'X'))
            m.poner(t, 'contraventana')
    return [m.objeto('contraventana')]

def tabla_vieja():
    """Tabla vieja de 2,0 × 0,22 × 0,035 m con los extremos rotos y dos clavos en cada punta (centro en el origen)."""
    escena_nueva()
    m = Malla(['madera_vieja', 'hierro'])
    t = bmesh.new()
    perfil = [(-1.0, -0.11), (-0.97, -0.11), (0.95, -0.11), (1.0, -0.06), (0.98, 0.0), (1.0, 0.04), (0.96, 0.11), (-0.99, 0.11), (-1.0, 0.03), (-0.98, -0.02)]
    fr = [t.verts.new((x, -0.0175, z)) for (x, z) in perfil]
    bk = [t.verts.new((x, 0.0175, z)) for (x, z) in perfil]
    t.faces.new(fr)
    t.faces.new(bk[::-1])
    n = len(perfil)
    for i in range(n):
        j = (i + 1) % n
        t.faces.new((fr[j], fr[i], bk[i], bk[j]))
    m.poner(t, 'madera_vieja')
    for x in (-0.9, 0.9):
        for z in (-0.05, 0.05):
            cl = torno([(0.009, 0.0), (0.009, 0.004), (0.004, 0.006)], 8)
            m.poner(mover(cl, Matrix.Translation((x, -0.0175, z)) @ Matrix.Rotation(math.radians(90), 4, 'X')), 'hierro')
    return [m.objeto('tabla_vieja')]

def alfeizar_dentro():
    """Repisa de dentro de la ventana con su canto redondo y la moldura de debajo (2,0 m a lo largo; −Y = hacia la
    sala). Origen: en la cara del muro, a la altura de la repisa (arriba de la tabla)."""
    escena_nueva()
    m = Malla(['madera'])
    pts = unir([(0.0, -0.035), (0.05, -0.035)], arco(0.05, -0.0175, 0.0175, -90, 90), [(0.0, 0.0)])
    # la repisa entra en el hueco 0,3 m (por dentro del muro) y sale 6,7 cm hacia la sala
    t = extruir([(o - 0.3 if False else o, u) for (o, u) in pts], 1.0)
    m.poner(t, 'madera')
    t = extruir([(-0.3, -0.035), (0.0, -0.035), (0.0, 0.0), (-0.3, 0.0)], 1.0)
    m.poner(t, 'madera')
    ap = unir([(0.0, -0.13), (0.012, -0.13)], arco(0.012, -0.12, 0.01, -90, 90), [(0.018, -0.1), (0.018, -0.05)],
              arco(0.018, -0.04, 0.01, -90, 90), [(0.0, -0.035)])
    m.poner(extruir(ap, 1.0), 'madera')
    return [m.objeto('alfeizar_dentro')]

# ---------------------------------------------------------------- escaleras
def peldano():
    """Peldaño de 1 m de ancho (X), 0,19 de tabica y 0,26 de huella, con la huella de madera clara y su vuelo de
    canto redondo. −Y = hacia delante (el que sube lo tiene enfrente); origen: abajo de la tabica. Se estira al ancho,
    a la contrahuella y a la huella de cada escalera."""
    escena_nueva()
    m = Malla(['madera', 'madera_clara'])
    R, T = 0.19, 0.26
    cuerpo = [(0.0, 0.0), (0.0, R - 0.03), (-T, R - 0.03), (-T, 0.0)]
    m.poner(extruir(cuerpo, 1.0), 'madera')
    huella = unir([(-T, R - 0.03), (0.012, R - 0.03)], arco(0.012, R - 0.015, 0.015, -90, 90, 8), [(-T, R)])
    m.poner(extruir(huella, 1.0), 'madera_clara')
    # moldura bajo el vuelo
    m.poner(extruir(unir([(0.0, R - 0.03), (0.0, R - 0.048)], arco(0.0, R - 0.03, 0.018, 270, 360, 4)), 1.0), 'madera_clara')
    return [m.objeto('peldano')]

def alfombra_peldano():
    """Alfombra de escalera sobre un peldaño (huella y tabica, 1 m de ancho) con su varilla de latón y las dos
    abrazaderas, en el pliegue de abajo de la tabica. Mismo origen y ejes que el peldaño."""
    escena_nueva()
    m = Malla(['alfombra', 'laton'])
    R, T, g = 0.19, 0.26, 0.006
    pts = unir([(0.03, 0.0), (0.03, R - 0.012)], arco(0.012, R - 0.012, 0.018 + g, 0, 90, 6),
               [(-T + 0.02, R + g), (-T + 0.02, R), (0.012, R)], arco(0.012, R - 0.012, 0.012, 90, 0, 6),
               [(0.024, 0.0)])
    t = extruir(pts, 0.94)
    mover(t, Matrix.Translation((0.03, 0.0, 0.0)))
    m.poner(t, 'alfombra')
    v = torno([(0.007, 0.0), (0.007, 1.0)], 10)
    mover(v, Matrix.Translation((0.0, -0.036, 0.022)) @ Matrix.Rotation(math.radians(90), 4, 'Y'))
    m.poner(v, 'laton')
    for x in (0.008, 0.992):
        ab = torno([(0.012, 0.0), (0.012, 0.03), (0.006, 0.04)], 10)
        mover(ab, Matrix.Translation((x, -0.025, 0.022)) @ Matrix.Rotation(math.radians(90), 4, 'X'))
        m.poner(ab, 'laton')
    return [m.objeto('alfombra_peldano')]

def balaustre():
    """Balaustre torneado de 1 m (dado de 12 cm abajo y taco arriba); se estira al alto de cada uno."""
    escena_nueva()
    m = Malla(['madera'])
    m.poner(caja(-0.024, 0.024, -0.024, 0.024, 0.0, 0.12, 0.003), 'madera')
    m.poner(caja(-0.02, 0.02, -0.02, 0.02, 0.95, 1.0, 0.002), 'madera')
    perfil = [(0.022, 0.12), (0.024, 0.135), (0.018, 0.15), (0.022, 0.2), (0.03, 0.3), (0.031, 0.36), (0.022, 0.43),
              (0.016, 0.5), (0.02, 0.53), (0.016, 0.56), (0.014, 0.75), (0.018, 0.86), (0.014, 0.9), (0.02, 0.93), (0.02, 0.95)]
    m.poner(torno(perfil, 12), 'madera')
    return [m.objeto('balaustre')]

def perfil_pasamanos():
    """Pasamanos victoriano (seta): 7,5 cm de ancho y 7 de alto, centrado en X=0 del perfil (fuera = ±)."""
    pts = unir([(-0.022, 0.0), (0.022, 0.0), (0.022, 0.025), (0.035, 0.03)], arco(0.022, 0.045, 0.02, -45, 90, 6),
               arco(-0.022, 0.045, 0.02, 90, 225, 6), [(-0.035, 0.03), (-0.022, 0.025)])
    return pts

def pasamanos():
    escena_nueva()
    m = Malla(['madera'])
    m.poner(extruir(perfil_pasamanos(), 1.0), 'madera')
    return [m.objeto('pasamanos')]

def zanca():
    """Zanca vista: tabla de 7 × 40 cm con junquillo arriba y abajo (fuera = el canto de fuera, −Y)."""
    escena_nueva()
    m = Malla(['madera'])
    pts = unir([(0.0, 0.0), (0.06, 0.0)], arco(0.06, 0.012, 0.012, -90, 90, 4), [(0.07, 0.03), (0.07, 0.37)],
               arco(0.06, 0.385, 0.012, -90, 90, 4), [(0.06, 0.4), (0.0, 0.4)])
    m.poner(extruir(pts, 1.0), 'madera')
    return [m.objeto('zanca')]

def poste():
    """Poste de escalera: fuste cuadrado de 14 cm con chaflanes y cuarterones (1 m, se estira), aparte el remate
    (sombrerete moldurado y bola torneada) y la perilla que cuelga bajo los postes del piso de arriba."""
    escena_nueva()
    m = Malla(['madera'])
    m.poner(caja(-0.07, 0.07, -0.07, 0.07, 0.0, 1.0, 0.012, 2), 'madera')
    for sx, sy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        if sx:
            t = caja(sx * 0.07 - 0.006 * sx - 0.003, sx * 0.07 - 0.006 * sx + 0.003, -0.045, 0.045, 0.2, 0.8, 0.002)
        else:
            t = caja(-0.045, 0.045, sy * 0.07 - 0.006 * sy - 0.003, sy * 0.07 - 0.006 * sy + 0.003, 0.2, 0.8, 0.002)
        m.poner(t, 'madera')
    fuste = m.objeto('poste_fuste')
    exportar('poste_fuste', [fuste])
    escena_nueva()
    m = Malla(['madera'])
    m.poner(caja(-0.1, 0.1, -0.1, 0.1, 0.0, 0.05, 0.008, 2), 'madera')
    m.poner(caja(-0.082, 0.082, -0.082, 0.082, -0.03, 0.0, 0.004), 'madera')
    m.poner(torno([(0.04, 0.05), (0.05, 0.065), (0.035, 0.08), (0.03, 0.09), (0.055, 0.12), (0.06, 0.145), (0.05, 0.17),
                   (0.025, 0.185), (0.012, 0.195), (0.004, 0.2)], 16), 'madera')
    remate = m.objeto('poste_remate')
    exportar('poste_remate', [remate])
    escena_nueva()
    m = Malla(['madera'])
    m.poner(torno([(0.004, -0.17), (0.02, -0.15), (0.045, -0.11), (0.05, -0.08), (0.035, -0.05), (0.03, -0.02), (0.05, 0.0)], 16), 'madera')
    return [m.objeto('poste_colgante')]

def zocalo_barandilla():
    """Larguero de abajo de la barandilla del piso de arriba (12 × 6 cm con junquillos)."""
    escena_nueva()
    m = Malla(['madera'])
    pts = unir([(-0.06, 0.0), (0.06, 0.0), (0.06, 0.035)], arco(0.05, 0.045, 0.01, 0, 90, 4), [(0.03, 0.06), (-0.03, 0.06)],
               arco(-0.05, 0.045, 0.01, 90, 180, 4), [(-0.06, 0.035)])
    m.poner(extruir(pts, 1.0), 'madera')
    return [m.objeto('zocalo_barandilla')]

# ---------------------------------------------------------------- lámparas
def roseton(nombre, R):
    """Rosetón de yeso del techo (radio R): molduras concéntricas y una corona de hojas. Cuelga del techo: su cara
    de arriba en Z = 0, hacia abajo (−Z)."""
    escena_nueva()
    m = Malla(['moldura'])
    k = R / 0.42
    perfil = [(0.42, 0.0), (0.42, -0.012), (0.4, -0.022), (0.37, -0.024), (0.35, -0.034), (0.3, -0.036), (0.27, -0.03),
              (0.22, -0.042), (0.16, -0.05), (0.12, -0.045), (0.09, -0.06), (0.05, -0.075), (0.03, -0.085), (0.012, -0.09)]
    t = torno([(r * k, h * k) for (r, h) in reversed(perfil)], 40)
    m.poner(t, 'moldura')
    # corona de hojas en relieve
    n = 16
    for i in range(n):
        a = 2 * math.pi * i / n
        hoja = bmesh.new()
        pts = [(0.0, -0.022), (0.03, -0.012), (0.045, 0.0), (0.03, 0.012), (0.0, 0.022), (-0.012, 0.0)]
        v_ab = [hoja.verts.new((x * k, y * k, -0.036 * k)) for (x, y) in pts]
        v_ar = [hoja.verts.new((x * k * 0.85, y * k * 0.7, -0.05 * k)) for (x, y) in pts]
        hoja.faces.new(v_ar)
        hoja.faces.new(v_ab[::-1])
        for j in range(len(pts)):
            j2 = (j + 1) % len(pts)
            hoja.faces.new((v_ab[j], v_ab[j2], v_ar[j2], v_ar[j]))
        mover(hoja, Matrix.Rotation(a, 4, 'Z') @ Matrix.Translation((0.24 * k, 0.0, 0.0)))
        m.poner(hoja, 'moldura')
    return [m.objeto(nombre)]

def cadena():
    """Cadena de lámpara de 1 m (eslabones alternos), colgando de Z = 0 hacia abajo."""
    escena_nueva()
    m = Malla(['hierro'])
    paso = 0.045
    n = int(1.0 / paso)
    for i in range(n):
        es = bmesh.new()
        bmesh.ops.create_circle(es, cap_ends=False, radius=1.0, segments=10)
        anillo = []
        # eslabón: un óvalo hecho con un tubo (torno de una sección redonda a lo largo de un óvalo)
        es.free()
        es = bmesh.new()
        segs, rs = 12, 6
        aro = []
        for a in range(segs):
            th = 2 * math.pi * a / segs
            cx, cz = 0.012 * math.cos(th), 0.026 * math.sin(th)
            tx, tz = -0.012 * math.sin(th), 0.026 * math.cos(th)
            tl = math.hypot(tx, tz)
            nx, nz = tz / tl, -tx / tl
            anillo = []
            for b in range(rs):
                ph = 2 * math.pi * b / rs
                r = 0.0035
                anillo.append(es.verts.new((cx + nx * r * math.cos(ph), r * math.sin(ph), cz + nz * r * math.cos(ph))))
            aro.append(anillo)
        for a in range(segs):
            a2 = (a + 1) % segs
            for b in range(rs):
                b2 = (b + 1) % rs
                es.faces.new((aro[a][b], aro[a][b2], aro[a2][b2], aro[a2][b]))
        rot = Matrix.Rotation(math.radians(90 if i % 2 else 0), 4, 'Z')
        mover(es, Matrix.Translation((0.0, 0.0, -0.026 - i * paso)) @ rot)
        m.poner(es, 'hierro')
    return [m.objeto('cadena')]

def llama():
    """Llama de vela (lágrima), de 6 cm; base en Z = 0."""
    escena_nueva()
    m = Malla(['llama'])
    m.poner(torno([(0.002, 0.0), (0.006, 0.008), (0.008, 0.018), (0.007, 0.03), (0.004, 0.045), (0.0015, 0.058)], 10), 'llama')
    return [m.objeto('llama')]

def llamas_corona(nombre, n, radio, y):
    """n llamas de vela en corona (radio, a la altura y bajo el origen) en una sola malla: una llamada de dibujo."""
    escena_nueva()
    m = Malla(['llama'])
    for i in range(n):
        a = 2 * math.pi * i / n
        t = torno([(0.002, 0.0), (0.006, 0.008), (0.008, 0.018), (0.007, 0.03), (0.004, 0.045), (0.0015, 0.058)], 8)
        mover(t, Matrix.Translation((radio * math.cos(a), radio * math.sin(a), y)))
        m.poner(t, 'llama')
    return [m.objeto(nombre)]

def floron():
    """Florón de baquelita del techo para el cable de una bombilla: copa con borde y tornillos. Cara de arriba en
    Z = 0, cuelga hacia −Z."""
    escena_nueva()
    m = Malla(['baquelita', 'laton'])
    perfil = [(0.006, -0.05), (0.012, -0.05), (0.014, -0.046), (0.016, -0.04), (0.03, -0.034), (0.042, -0.028),
              (0.05, -0.02), (0.054, -0.012), (0.058, -0.006), (0.058, 0.0)]
    m.poner(torno(perfil, 28), 'baquelita')
    for k in range(2):
        a = math.pi * k
        tor = torno([(0.0005, -0.0215), (0.004, -0.0205), (0.0042, -0.018), (0.003, -0.017)], 10)
        mover(tor, Matrix.Translation((0.034 * math.cos(a), 0.034 * math.sin(a), -0.012)))
        m.poner(tor, 'laton')
    # boquilla por donde sale el cable
    m.poner(mover(torno([(0.009, -0.062), (0.011, -0.058), (0.011, -0.05), (0.009, -0.049)], 14), Matrix.Translation((0, 0, 0))), 'baquelita')
    return [m.objeto('floron')]

def cable():
    """Cable de tela trenzado (dos hebras) de 1 m, de Z = 0 hacia abajo; se estira al largo."""
    escena_nueva()
    m = Malla(['cable'])
    for fase in (0.0, math.pi):
        t = bmesh.new()
        n, rs = 60, 6
        aros = []
        for i in range(n + 1):
            z = -i / n
            a = fase + i / n * 2 * math.pi * 14
            cx, cy = 0.0035 * math.cos(a), 0.0035 * math.sin(a)
            aros.append([t.verts.new((cx + 0.004 * math.cos(2 * math.pi * b / rs), cy + 0.004 * math.sin(2 * math.pi * b / rs), z)) for b in range(rs)])
        for i in range(n):
            for b in range(rs):
                b2 = (b + 1) % rs
                t.faces.new((aros[i][b], aros[i][b2], aros[i + 1][b2], aros[i + 1][b]))
        t.faces.new(aros[0][::-1])
        t.faces.new(aros[-1])
        m.poner(t, 'cable')
    return [m.objeto('cable')]

# ---------------------------------------------------------------- mesa puesta
# Mismo marco para todas las piezas del cubierto: origen = centro del plato sobre el mantel, X = a la derecha de
# quien se sienta, Y = hacia el centro de la mesa, Z = arriba.

def silueta(pts, grosor, z0=0.0):
    """Pieza plana de silueta pts = [(x, y), …] (antihoraria vista desde arriba), de z0 a z0 + grosor."""
    t = bmesh.new()
    ab = [t.verts.new((x, y, z0)) for (x, y) in pts]
    ar = [t.verts.new((x, y, z0 + grosor)) for (x, y) in pts]
    t.faces.new(ab[::-1])
    t.faces.new(ar)
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        t.faces.new((ab[i], ab[j], ar[j], ar[i]))
    return t

def loft(estaciones, n=12):
    """Mango redondeado: estaciones = [(y, ancho, grueso, z_centro), …] con secciones elípticas; tapas en los
    extremos."""
    t = bmesh.new()
    an = []
    for (y, a, g, zc) in estaciones:
        an.append([t.verts.new((0.5 * a * math.cos(2 * math.pi * k / n), y, zc + 0.5 * g * math.sin(2 * math.pi * k / n))) for k in range(n)])
    for i in range(len(an) - 1):
        for k in range(n):
            k2 = (k + 1) % n
            t.faces.new((an[i][k], an[i][k2], an[i + 1][k2], an[i + 1][k]))
    t.faces.new(an[0][::-1])
    t.faces.new(an[-1])
    return t

def tenedor_malla():
    m = loft([(0.0, 0.006, 0.0022, 0.0011), (0.003, 0.016, 0.0036, 0.0019), (0.012, 0.0215, 0.0042, 0.0022),
              (0.035, 0.02, 0.0038, 0.0021), (0.065, 0.015, 0.0034, 0.002), (0.095, 0.0105, 0.003, 0.0022),
              (0.112, 0.008, 0.0028, 0.0032), (0.126, 0.0068, 0.0024, 0.0046)])
    cab = [(0.0034, 0.124), (0.0058, 0.134), (0.0102, 0.144), (0.0124, 0.151)]
    ancho, hueco = 0.0043, (0.0248 - 4 * 0.0043) / 3
    for k in range(4):
        xr = 0.0124 - k * (ancho + hueco)
        xl = xr - ancho
        if k > 0:
            cab.append((xr, 0.1585))
        cab += [(xr, 0.1875), (xr - 0.0013, 0.1905), (xl + 0.0013, 0.1905), (xl, 0.1875)]
        if k < 3:
            cab.append((xl, 0.1585))
    cab += [(-0.0124, 0.151), (-0.0102, 0.144), (-0.0058, 0.134), (-0.0034, 0.124)]
    return m, silueta(cab, 0.0021, 0.0036)

def cuchillo_malla():
    m = loft([(0.0, 0.008, 0.005, 0.0025), (0.004, 0.017, 0.0075, 0.0038), (0.02, 0.0185, 0.0078, 0.004),
              (0.06, 0.017, 0.0072, 0.0038), (0.084, 0.0145, 0.0066, 0.0036), (0.09, 0.0125, 0.0058, 0.0036),
              (0.094, 0.0095, 0.0045, 0.0034)])
    hoja = [(-0.0045, 0.092), (0.0062, 0.092), (0.0072, 0.13), (0.0072, 0.18), (0.0064, 0.2), (0.0042, 0.2115),
            (0.001, 0.2155), (-0.0028, 0.208), (-0.0058, 0.19), (-0.0068, 0.16), (-0.0068, 0.12), (-0.0058, 0.1)]
    return m, silueta(hoja, 0.0016, 0.0027)

def cuchara_malla():
    m = loft([(0.0, 0.006, 0.0022, 0.0011), (0.003, 0.016, 0.0036, 0.0019), (0.012, 0.021, 0.0042, 0.0022),
              (0.035, 0.0195, 0.0038, 0.0021), (0.065, 0.0145, 0.0034, 0.002), (0.095, 0.01, 0.003, 0.0024),
              (0.11, 0.0072, 0.0028, 0.0042), (0.118, 0.0065, 0.0026, 0.006)])
    # cuenco: cáscara elíptica (semiejes 0,021 × 0,031) con el fondo tocando la mesa
    t = bmesh.new()
    R, S, cy = 6, 24, 0.148
    a, b, prof, g = 0.021, 0.031, 0.0072, 0.0015
    def z_ab(r):
        return prof * r * r
    arriba, abajo = [], []
    for i in range(R + 1):
        r = i / R
        fa, fb = [], []
        for j in range(S if i > 0 else 1):
            th = 2 * math.pi * j / S
            x, y = a * r * math.cos(th), cy + b * r * math.sin(th)
            fb.append(t.verts.new((x, y, z_ab(r))))
            fa.append(t.verts.new((x, y, z_ab(r) + g)))
        arriba.append(fa)
        abajo.append(fb)
    for i in range(R):
        for j in range(S):
            j2 = (j + 1) % S
            if i == 0:
                t.faces.new((arriba[0][0], arriba[1][j], arriba[1][j2]))
                t.faces.new((abajo[0][0], abajo[1][j2], abajo[1][j]))
            else:
                t.faces.new((arriba[i][j], arriba[i + 1][j], arriba[i + 1][j2], arriba[i][j2]))
                t.faces.new((abajo[i][j], abajo[i][j2], abajo[i + 1][j2], abajo[i + 1][j]))
    for j in range(S):
        j2 = (j + 1) % S
        t.faces.new((abajo[R][j], abajo[R][j2], arriba[R][j2], arriba[R][j]))
    return m, t

def plato_perfil(perfil):
    return torno(perfil, 40)

def servilleta_malla():
    """Servilleta doblada en cuatro: dos capas de tela con el pliegue redondo a la izquierda y algo de vuelo."""
    t = bmesh.new()
    nx, ny = 8, 10
    w, l = 0.11, 0.15
    capas = []
    for capa in range(2):
        z0 = 0.0005 + capa * 0.0055
        filas = []
        for i in range(ny + 1):
            fila = []
            for j in range(nx + 1):
                x = -w / 2 + w * j / nx
                y = -l / 2 + l * i / ny
                ondula = 0.0012 * math.sin(i * 1.7 + j * 0.9 + capa) * (j / nx)
                fila.append((x, y, z0 + ondula))
            filas.append(fila)
        capas.append(filas)
    vs = []
    for capa in range(2):
        for g in (0.0, 0.0024):
            vs.append([[t.verts.new((x, y, z + g)) for (x, y, z) in fila] for fila in capas[capa]])
    for (ab, ar) in ((vs[0], vs[1]), (vs[2], vs[3])):
        for i in range(ny):
            for j in range(nx):
                t.faces.new((ar[i][j], ar[i][j + 1], ar[i + 1][j + 1], ar[i + 1][j]))
                t.faces.new((ab[i][j], ab[i + 1][j], ab[i + 1][j + 1], ab[i][j + 1]))
        for i in range(ny):
            t.faces.new((ab[i][nx], ab[i + 1][nx], ar[i + 1][nx], ar[i][nx]))
        for j in range(nx):
            t.faces.new((ab[0][j], ab[0][j + 1], ar[0][j + 1], ar[0][j]))
            t.faces.new((ab[ny][j + 1], ab[ny][j], ar[ny][j], ar[ny][j + 1]))
    # pliegue: medio tubo que une la capa de abajo con la de arriba por el borde izquierdo
    k = 6
    for i in range(ny):
        for q in range(k):
            def pt(ii, qq, r):
                a = math.pi * (0.5 + qq / k)
                y = -l / 2 + l * ii / ny
                return (-w / 2 + r * math.cos(a) * 0.9, y, 0.0035 + r * math.sin(a) + 0.0021)
            for r in (0.0039,):
                v = [t.verts.new(pt(i, q, r)), t.verts.new(pt(i + 1, q, r)), t.verts.new(pt(i + 1, q + 1, r)), t.verts.new(pt(i, q + 1, r))]
                t.faces.new(v)
    bmesh.ops.remove_doubles(t, verts=t.verts, dist=0.0002)
    return t

MANTEL = (2.316, 1.45, 0.32)   # mesa de comedor (2,256 × 1,39 m) + 6 cm; caída 32 cm

def lazo_redondeado(A, B, rc, na, nb, nc):
    """Contorno de un rectángulo de semilados A × B con esquinas de radio rc: lista de (punto, normal) con un
    número fijo de puntos (na por lado largo, nb por lado corto, nc por esquina), en sentido antihorario."""
    pts = []
    esquinas = ((A - rc, B - rc, 0.0), (-(A - rc), B - rc, 0.5 * math.pi), (-(A - rc), -(B - rc), math.pi), (A - rc, -(B - rc), 1.5 * math.pi))
    lados = ((Vector((A, -(B - rc))), Vector((A, B - rc)), Vector((1, 0)), nb),
             (Vector((A - rc, B)), Vector((-(A - rc), B)), Vector((0, 1)), na),
             (Vector((-A, B - rc)), Vector((-A, -(B - rc))), Vector((-1, 0)), nb),
             (Vector((-(A - rc), -B)), Vector((A - rc, -B)), Vector((0, -1)), na))
    for i in range(4):
        p0, p1, nrm, n = lados[i]
        for k in range(n):
            pts.append((p0.lerp(p1, k / n), nrm))
        cx, cy, a0 = esquinas[i]
        for k in range(nc):
            a = a0 + 0.5 * math.pi * k / nc
            pts.append((Vector((cx + rc * math.cos(a), cy + rc * math.sin(a))), Vector((math.cos(a), math.sin(a)))))
    return pts

def mantel():
    """Mantel de hilo de la mesa de comedor: tapa, borde redondeado sobre el canto de la mesa y faldones que caen
    con pliegues suaves y se abren en las esquinas. Cara de arriba de la mesa en Z = 0."""
    escena_nueva()
    m = Malla(['tela'])
    t = bmesh.new()
    W, D, caida = MANTEL
    A, B = W / 2, D / 2
    na, nb, nc = 64, 40, 8
    filas = [(0.005, 0.0, 0.012), (0.0, 0.004, 0.012), (-0.008, 0.0068, 0.013)]
    nfilas = 12
    for i in range(1, nfilas + 1):
        v = i / nfilas
        filas.append((-0.008 - (caida - 0.008) * v, 0.0068 + 0.012 * v, 0.013 + 0.11 * v ** 1.3))
    exterior, interior = [], []
    for (fi, (z, fuera, rc)) in enumerate(filas):
        v = max(0.0, (-z - 0.008) / (caida - 0.008)) if fi >= 2 else 0.0
        lazo = lazo_redondeado(A + fuera, B + fuera, rc, na, nb, nc)
        ext, inn = [], []
        acum = 0.0
        prev = None
        for (p, nrm) in lazo:
            if prev is not None:
                acum += (p - prev).length
            prev = p
            ola = 0.011 * v ** 1.4 * math.sin(acum / 0.23 * 2 * math.pi + 0.7 * math.sin(acum * 3.1))
            q = p + nrm * ola
            ext.append(t.verts.new((q.x, q.y, z)))
            qi = q - nrm * 0.003
            inn.append(t.verts.new((qi.x, qi.y, z - (0.003 if fi == 0 else 0.0))))
        exterior.append(ext)
        interior.append(inn)
    n = len(exterior[0])
    for i in range(len(filas) - 1):
        for k in range(n):
            k2 = (k + 1) % n
            t.faces.new((exterior[i][k], exterior[i][k2], exterior[i + 1][k2], exterior[i + 1][k]))
            t.faces.new((interior[i][k], interior[i + 1][k], interior[i + 1][k2], interior[i][k2]))
    u = len(filas) - 1
    for k in range(n):
        k2 = (k + 1) % n
        t.faces.new((exterior[u][k], interior[u][k], interior[u][k2], exterior[u][k2]))
    t.faces.new(exterior[0])
    t.faces.new(interior[0][::-1])
    m.poner(t, 'tela')
    return [m.objeto('mantel', angulo=50.0)]

def cubierto():
    """Bajoplato dorado, plato llano, tenedor, cuchillo, cuchara y servilleta doblada (mismo marco que el código)."""
    escena_nueva()
    m = Malla(['oro', 'porcelana', 'plata', 'tela'])
    m.poner(plato_perfil([(0.0005, 0.0), (0.14, 0.0), (0.152, 0.0016), (0.1565, 0.0055), (0.1555, 0.0078),
                          (0.149, 0.0072), (0.141, 0.0046), (0.0005, 0.0046)]), 'oro')
    m.poner(plato_perfil([(0.0005, 0.0068), (0.057, 0.0068), (0.061, 0.0047), (0.069, 0.0047), (0.073, 0.0068),
                          (0.095, 0.0102), (0.114, 0.0168), (0.1235, 0.021), (0.1258, 0.0236), (0.1238, 0.0256),
                          (0.112, 0.0226), (0.092, 0.0157), (0.073, 0.0107), (0.0005, 0.0096)]), 'porcelana')
    for (hacer, x) in ((tenedor_malla, -0.19), (cuchillo_malla, 0.19), (cuchara_malla, 0.235)):
        mango, cabeza = hacer()
        largo = 0.19 if hacer is tenedor_malla else (0.215 if hacer is cuchillo_malla else 0.18)
        for t in (mango, cabeza):
            mover(t, Matrix.Translation((x, -largo * 0.5, 0.0)))
            m.poner(t, 'plata')
    sv = servilleta_malla()
    mover(sv, Matrix.Translation((-0.31, 0.0, 0.0)) @ Matrix.Rotation(math.radians(4), 4, 'Z'))
    m.poner(sv, 'tela')
    return [m.objeto('cubierto')]

def plato_hondo():
    escena_nueva()
    m = Malla(['porcelana'])
    m.poner(plato_perfil([(0.0005, 0.0114), (0.036, 0.0114), (0.0395, 0.0096), (0.0465, 0.0096), (0.05, 0.0118),
                          (0.064, 0.021), (0.077, 0.0335), (0.0835, 0.0405), (0.0882, 0.0436), (0.0898, 0.0458),
                          (0.0872, 0.0474), (0.0805, 0.0436), (0.07, 0.0345), (0.056, 0.0235), (0.041, 0.0168),
                          (0.0005, 0.016)]), 'porcelana')
    return [m.objeto('plato_hondo')]

def copa_vino():
    escena_nueva()
    m = Malla(['cristal'])
    m.poner(torno([(0.0315, 0.0), (0.032, 0.0016), (0.02, 0.0028), (0.007, 0.0045), (0.0042, 0.012),
                   (0.0038, 0.07), (0.0045, 0.086), (0.011, 0.094), (0.024, 0.105), (0.0335, 0.12), (0.0362, 0.137),
                   (0.0345, 0.162), (0.0335, 0.163), (0.0347, 0.137), (0.032, 0.121), (0.023, 0.107),
                   (0.01, 0.0975), (0.0008, 0.0965)], 32), 'cristal')
    return [m.objeto('copa_vino')]

def vaso_agua():
    escena_nueva()
    m = Malla(['cristal'])
    m.poner(torno([(0.0295, 0.0), (0.0305, 0.002), (0.0338, 0.098), (0.0342, 0.1), (0.0326, 0.1), (0.0294, 0.0075),
                   (0.0008, 0.0065)], 32), 'cristal')
    return [m.objeto('vaso_agua')]

# ---------------------------------------------------------------- chimenea
import random

def cilindro(p0, p1, r, n=10, r1=None):
    """Cilindro (o cono si r1) de p0 a p1 con tapas."""
    t = bmesh.new()
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    bmesh.ops.create_cone(t, cap_ends=True, cap_tris=False, segments=n, radius1=r, radius2=r if r1 is None else r1, depth=d.length)
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    mover(t, Matrix.Translation((p0 + p1) / 2) @ q.to_matrix().to_4x4())
    return t

def leno(largo, r, sem):
    """Leño: cilindro irregular a lo largo de X con corteza agrietada y los cortes con anillos (material aparte)."""
    rnd = random.Random(sem)
    t = bmesh.new()
    n, m = 11, 7
    anillos = []
    ruido = [[rnd.uniform(-0.12, 0.12) for _ in range(n)] for _ in range(m + 1)]
    for i in range(m + 1):
        x = -largo / 2 + largo * i / m
        curva = 0.012 * math.sin(i / m * math.pi + sem)
        an = []
        for k in range(n):
            a = 2 * math.pi * k / n
            rr = r * (1.0 + ruido[i][k] + 0.06 * math.sin(3 * a + sem))
            an.append(t.verts.new((x, curva + rr * math.cos(a), rr * math.sin(a))))
        anillos.append(an)
    for i in range(m):
        for k in range(n):
            k2 = (k + 1) % n
            f = t.faces.new((anillos[i][k], anillos[i][k2], anillos[i + 1][k2], anillos[i + 1][k]))
            f.material_index = 0
    tapas = []
    for (an, x, sg) in ((anillos[0], -largo / 2, -1), (anillos[-1], largo / 2, 1)):
        c = t.verts.new((x + sg * 0.004, sum(v.co.y for v in an) / n, sum(v.co.z for v in an) / n))
        for k in range(n):
            k2 = (k + 1) % n
            f = t.faces.new((c, an[k2], an[k]) if sg < 0 else (c, an[k], an[k2]))
            tapas.append(f)
    return t, tapas

def fuego_hogar():
    """Cesta de hierro de la chimenea con tres leños a medio quemar, brasas y ceniza. Delante (hacia la sala) = −Y."""
    escena_nueva()
    m = Malla(['hierro', 'corteza', 'corte', 'brasas', 'ceniza'])
    # cesta: patas con bola, barras de delante, laterales y parrilla del fondo
    for x in (-0.29, 0.29):
        for y in (-0.14, 0.14):
            m.poner(cilindro((x, y, 0.0), (x, y, 0.2), 0.011, 8), 'hierro')
            bola = bmesh.new()
            bmesh.ops.create_uvsphere(bola, u_segments=10, v_segments=6, radius=0.022)
            mover(bola, Matrix.Translation((x, y, 0.2)))
            m.poner(bola, 'hierro')
    for z in (0.06, 0.12, 0.18):
        m.poner(cilindro((-0.3, -0.145, z), (0.3, -0.145, z), 0.008, 8), 'hierro')
        m.poner(cilindro((-0.3, 0.145, z), (0.3, 0.145, z), 0.007, 8), 'hierro')
        for x in (-0.29, 0.29):
            m.poner(cilindro((x, -0.145, z), (x, 0.145, z), 0.007, 8), 'hierro')
    for i in range(9):
        x = -0.26 + 0.065 * i
        m.poner(cilindro((x, -0.15, 0.055), (x, 0.15, 0.055), 0.006, 6), 'hierro')
    # ceniza al fondo y brasas encima
    rnd = random.Random(7)
    cen = bmesh.new()
    bmesh.ops.create_uvsphere(cen, u_segments=16, v_segments=8, radius=1.0)
    for v in cen.verts:
        v.co.x *= 0.3 * rnd.uniform(0.9, 1.08); v.co.y *= 0.15 * rnd.uniform(0.9, 1.1); v.co.z = max(v.co.z, 0.0) * 0.04
        v.co.z += rnd.uniform(0.0, 0.006)
    mover(cen, Matrix.Translation((0.0, 0.01, 0.002)))
    m.poner(cen, 'ceniza')
    for k in range(46):
        tr = bmesh.new()
        bmesh.ops.create_icosphere(tr, subdivisions=1, radius=1.0)
        sx, sy, sz = rnd.uniform(0.012, 0.03), rnd.uniform(0.012, 0.028), rnd.uniform(0.008, 0.016)
        for v in tr.verts:
            v.co.x = v.co.x * sx * rnd.uniform(0.8, 1.2)
            v.co.y = v.co.y * sy * rnd.uniform(0.8, 1.2)
            v.co.z = v.co.z * sz
        mover(tr, Matrix.Translation((rnd.uniform(-0.24, 0.24), rnd.uniform(-0.12, 0.12), 0.064 + rnd.uniform(0.0, 0.015))) @ Matrix.Rotation(rnd.uniform(0, 6.3), 4, 'Z'))
        m.poner(tr, 'brasas')
    # leños (como estaban: dos en el fondo y uno cruzado encima)
    for (pos, rz, ry, r, largo, sem) in (((-0.06, 0.03, 0.105), 0.12, 0.0, 0.055, 0.44, 1),
                                          ((0.07, 0.045, 0.1), -0.14, 0.0, 0.05, 0.42, 2),
                                          ((0.0, -0.035, 0.18), 0.06, -0.06, 0.05, 0.48, 3)):
        t, tapas = leno(largo, r, sem)
        mover(t, Matrix.Translation(pos) @ Matrix.Rotation(rz, 4, 'Z') @ Matrix.Rotation(ry, 4, 'Y'))
        bmesh.ops.recalc_face_normals(t, faces=t.faces)
        for f in t.faces:
            f.material_index = 0
        idx_tapas = set(f.index for f in tapas) if False else None
        me = bpy.data.meshes.new('_leno')
        for f in t.faces:
            f.material_index = m.mats.index('corteza')
        for f in tapas:
            f.material_index = m.mats.index('corte')
        t.to_mesh(me)
        t.free()
        m.bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    return [m.objeto('fuego_hogar')]

# ---------------------------------------------------------------- fonógrafo
def tubo_curvo(puntos, radios, n=24, grosor=0.0015, petalos=0, borde=0.0):
    """Tubo que sigue la línea `puntos` con radio `radios[i]` en cada punto (bocina): cáscara con cara de fuera y de
    dentro, marco por transporte paralelo. petalos: costillas de la bocina; borde: bocel en la boca."""
    t = bmesh.new()
    pts = [Vector(p) for p in puntos]
    tang = []
    for i in range(len(pts)):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, len(pts) - 1)]
        tang.append((b - a).normalized())
    nrm = tang[0].orthogonal().normalized()
    marcos = []
    for i in range(len(pts)):
        if i > 0:
            eje = tang[i - 1].cross(tang[i])
            if eje.length > 1e-6:
                ang = tang[i - 1].angle(tang[i])
                nrm = (Matrix.Rotation(ang, 3, eje.normalized()) @ nrm).normalized()
        bin_ = tang[i].cross(nrm).normalized()
        marcos.append((nrm.copy(), bin_))
    fuera, dentro = [], []
    for i, p in enumerate(pts):
        nn, bb = marcos[i]
        r = radios[i]
        f_i, d_i = [], []
        for k in range(n):
            th = 2 * math.pi * k / n
            rr = r
            if petalos and r > 0.04:
                rr = r * (1.0 + 0.035 * abs(math.sin(petalos * th * 0.5)) * min(1.0, (r - 0.04) / 0.1))
            dirv = nn * math.cos(th) + bb * math.sin(th)
            f_i.append(t.verts.new(p + dirv * rr))
            d_i.append(t.verts.new(p + dirv * max(rr - grosor, 0.001)))
        fuera.append(f_i)
        dentro.append(d_i)
    for i in range(len(pts) - 1):
        for k in range(n):
            k2 = (k + 1) % n
            t.faces.new((fuera[i][k], fuera[i][k2], fuera[i + 1][k2], fuera[i + 1][k]))
            t.faces.new((dentro[i][k], dentro[i + 1][k], dentro[i + 1][k2], dentro[i][k2]))
    # cierre del cuello y bocel de la boca
    for k in range(n):
        k2 = (k + 1) % n
        t.faces.new((fuera[0][k], dentro[0][k], dentro[0][k2], fuera[0][k2]))
    u = len(pts) - 1
    if borde > 0.0:
        nn, bb = marcos[u]
        prev_o, prev_i = fuera[u], dentro[u]
        anillos = []
        for j in range(1, 6):
            a = math.pi * j / 5
            an = []
            for k in range(n):
                th = 2 * math.pi * k / n
                dirv = nn * math.cos(th) + bb * math.sin(th)
                base = prev_o[k].co - dirv * (borde * 0.5) + (prev_i[k].co - prev_o[k].co) * 0.0
                c = base
                an.append(t.verts.new(c + dirv * (borde * 0.5 * math.cos(a) + borde * 0.5) + tang[u] * (borde * 0.5 * math.sin(a))))
            anillos.append(an)
        cadena_an = [prev_o] + anillos + [prev_i]
        for j in range(len(cadena_an) - 1):
            for k in range(n):
                k2 = (k + 1) % n
                t.faces.new((cadena_an[j][k], cadena_an[j][k2], cadena_an[j + 1][k2], cadena_an[j + 1][k]))
    else:
        for k in range(n):
            k2 = (k + 1) % n
            t.faces.new((fuera[u][k], fuera[u][k2], dentro[u][k2], dentro[u][k]))
    return t

def bezier(p0, p1, p2, p3, n):
    p0, p1, p2, p3 = Vector(p0), Vector(p1), Vector(p2), Vector(p3)
    return [((1 - t) ** 3) * p0 + 3 * ((1 - t) ** 2) * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * p3 for t in [i / (n - 1) for i in range(n)]]

def fonografo():
    """Gramófono de manivela: caja de madera con su cuarterón, manivela, plato con fieltro y disco, brazo con la
    caja acústica sobre el disco y bocina de latón en forma de flor. Origen en el centro de su base; delante = −Y."""
    escena_nueva()
    m = Malla(['madera', 'laton', 'negro', 'fieltro', 'etiqueta'])
    m.poner(caja(-0.18, 0.18, -0.14, 0.14, 0.0, 0.022, 0.006, 2), 'madera')
    m.poner(caja(-0.168, 0.168, -0.128, 0.128, 0.022, 0.142, 0.004, 2), 'madera')
    m.poner(caja(-0.176, 0.176, -0.136, 0.136, 0.142, 0.158, 0.005, 2), 'madera')
    m.poner(panel_elevado(-0.13, 0.13, 0.038, 0.126, -0.128, 0.008, 0.018), 'madera')
    # manivela a la derecha
    m.poner(cilindro((0.168, 0.02, 0.085), (0.205, 0.02, 0.085), 0.008, 12), 'laton')
    m.poner(cilindro((0.205, 0.02, 0.085), (0.205, -0.05, 0.03), 0.006, 10), 'laton')
    m.poner(cilindro((0.205, -0.05, 0.03), (0.245, -0.05, 0.03), 0.011, 12, 0.009), 'negro')
    # plato con fieltro, disco con surcos, etiqueta y eje
    m.poner(torno([(0.124, 0.158), (0.125, 0.164), (0.124, 0.17)], 48), 'laton')
    m.poner(torno([(0.002, 0.17), (0.122, 0.17), (0.122, 0.172), (0.002, 0.172)], 48), 'fieltro')
    surcos = [(0.002, 0.172), (0.119, 0.172), (0.12, 0.1735)]
    rr = 0.118
    while rr > 0.046:
        surcos += [(rr, 0.1742), (rr - 0.003, 0.1738)]
        rr -= 0.006
    surcos += [(0.044, 0.174), (0.002, 0.174)]
    m.poner(torno(surcos, 48), 'negro')
    m.poner(torno([(0.002, 0.1741), (0.04, 0.1741), (0.04, 0.1746), (0.002, 0.1746)], 32), 'etiqueta')
    m.poner(cilindro((0, 0, 0.17), (0, 0, 0.19), 0.003, 8), 'laton')
    # brazo: pie en la esquina de atrás a la derecha, codo, tubo que baja a la caja acústica
    m.poner(torno([(0.026, 0.158), (0.026, 0.166), (0.018, 0.172), (0.014, 0.2)], 20), 'laton') if False else None
    pie = (0.135, 0.1, 0.158)
    m.poner(mover(torno([(0.028, 0.0), (0.028, 0.006), (0.019, 0.012), (0.014, 0.04), (0.017, 0.046), (0.017, 0.052), (0.013, 0.056)], 20), Matrix.Translation(pie)), 'laton')
    brazo = bezier((0.135, 0.1, 0.205), (0.135, 0.1, 0.235), (0.07, 0.0, 0.235), (0.02, -0.07, 0.212), 14)
    m.poner(tubo_curvo(brazo, [0.011 - 0.003 * i / 13 for i in range(14)], 14, 0.004), 'laton')
    # caja acústica (diafragma de mica en un aro) y aguja
    ca = Vector((0.02, -0.07, 0.205))
    disco = torno([(0.002, -0.009), (0.036, -0.009), (0.038, -0.006), (0.038, 0.006), (0.036, 0.009), (0.002, 0.009)], 28)
    mover(disco, Matrix.Translation(ca) @ Matrix.Rotation(math.radians(80), 4, 'X') @ Matrix.Rotation(math.radians(35), 4, 'Y'))
    m.poner(disco, 'laton')
    m.poner(cilindro(ca + Vector((0.0, 0.0, -0.012)), (0.02, -0.07, 0.1745), 0.0015, 6, 0.0004), 'laton')
    # bocina: cuello que sube por detrás del pie y flor que se abre hacia delante y arriba
    cuello = bezier((0.135, 0.1, 0.208), (0.135, 0.14, 0.3), (0.12, 0.16, 0.42), (0.06, 0.06, 0.55), 18)
    flor = bezier((0.06, 0.06, 0.55), (0.02, 0.0, 0.62), (-0.01, -0.06, 0.66), (-0.02, -0.12, 0.69), 14)[1:]
    camino = cuello + flor
    nc = len(camino)
    radios = []
    for i in range(nc):
        u = i / (nc - 1)
        radios.append(0.011 + 0.24 * u ** 3.4)
    m.poner(tubo_curvo(camino, radios, 32, 0.0015, petalos=10, borde=0.012), 'laton')
    return [m.objeto('fonografo')]

# ---------------------------------------------------------------- alacena bajo la escalera
def puerta_alacena():
    """Puertecita de la alacena de debajo de la escalera: hoja de 0,7 × 1,85 m y 4 cm con dos cuarterones por cada
    cara, pomo de latón y bocallave. Bisagra en x = 0 (origen), ancho hacia +X, delante = −Y."""
    escena_nueva()
    m = Malla(['madera', 'revestimiento', 'laton', 'negro'])
    W, H, G = 0.7, 1.85, 0.04
    b = 0.003
    # bastidor: largueros y peinazos
    m.poner(caja(0.0, 0.1, -G / 2, G / 2, 0.0, H, b), 'madera')
    m.poner(caja(W - 0.1, W, -G / 2, G / 2, 0.0, H, b), 'madera')
    for (z0, z1) in ((0.0, 0.2), (0.86, 0.98), (H - 0.12, H)):
        m.poner(caja(0.1, W - 0.1, -G / 2, G / 2, z0, z1, b), 'madera')
    # cuarterones (las dos caras) y su tabla de fondo
    for (v0, v1) in ((0.2, 0.86), (0.98, H - 0.12)):
        m.poner(caja(0.1, W - 0.1, -0.008, 0.008, v0, v1), 'revestimiento')
        m.poner(panel_elevado(0.11, W - 0.11, v0 + 0.01, v1 - 0.01, -0.008, 0.01, 0.03), 'revestimiento')
        cara_b = panel_elevado(0.11, W - 0.11, v0 + 0.01, v1 - 0.01, -0.008, 0.01, 0.03)
        mover(cara_b, Matrix.Scale(-1, 4, Vector((0, 1, 0))))
        bmesh.ops.reverse_faces(cara_b, faces=cara_b.faces)
        m.poner(cara_b, 'revestimiento')
    # pomo y bocallave por delante, pomo por detrás
    for sg in (-1, 1):
        y = sg * G / 2
        pomo = torno([(0.0005, 0.0), (0.022, 0.0), (0.022, 0.006), (0.008, 0.012), (0.007, 0.03), (0.017, 0.038),
                      (0.021, 0.05), (0.016, 0.062), (0.0005, 0.066)], 20)
        mover(pomo, Matrix.Translation((W - 0.065, y, 0.95)) @ Matrix.Rotation(math.radians(90 * sg), 4, 'X'))
        m.poner(pomo, 'laton')
    esc = caja(W - 0.082, W - 0.048, -G / 2 - 0.004, -G / 2, 0.86, 0.92, 0.0015)
    m.poner(esc, 'laton')
    m.poner(caja(W - 0.068, W - 0.062, -G / 2 - 0.0045, -G / 2 - 0.0035, 0.875, 0.9), 'negro')
    # bisagras
    for z in (0.22, H - 0.22):
        m.poner(cilindro((0.0, -G / 2 - 0.004, z - 0.045), (0.0, -G / 2 - 0.004, z + 0.045), 0.007, 10), 'laton')
    return [m.objeto('puerta_alacena')]

def tablas_machihembradas():
    """Tabique de tablas machihembradas con su junquillo (módulo de 0,6 × 1 m, 2 cm): se estira al hueco."""
    escena_nueva()
    m = Malla(['revestimiento'])
    n = 6
    for i in range(n):
        x0, x1 = 0.6 * i / n, 0.6 * (i + 1) / n
        perfil = [(0.0, x0 + 0.004), (0.02, x0 + 0.004), (0.02, x0 + 0.012), (0.024, x0 + 0.016), (0.024, x1 - 0.004),
                  (0.02, x1 - 0.0005), (0.0, x1 - 0.0005)]
        # (extruir: perfil (fuera, arriba) a lo largo de X; aquí «arriba» es la anchura y X la altura)
        t = extruir([(o, u) for (o, u) in perfil], largo=1.0)
        mover(t, Matrix.Scale(-1, 4, Vector((1, 0, 0))) @ Matrix.Rotation(math.radians(-90), 4, 'Y'))
        # tras el giro y el espejo: el largo de la extrusión → Z (alto), la anchura → +X
        m.poner(t, 'revestimiento')
    return [m.objeto('tablas_machihembradas')]

def tablas_triangulo(nombre, sube):
    """Las mismas tablas machihembradas cortadas en diagonal (enjuta bajo una escalera): módulo de 0,6 m de ancho con
    la parte de arriba de 0 a 1 m a lo largo de X (sube = True) o de 1 a 0 (la otra mano)."""
    escena_nueva()
    m = Malla(['revestimiento'])
    n = 6
    for i in range(n):
        x0, x1 = 0.6 * i / n, 0.6 * (i + 1) / n
        # sección de la tabla (x a lo ancho, y hacia fuera), como en tablas_machihembradas
        sec = [(x0 + 0.004, 0.0), (x0 + 0.004, -0.02), (x0 + 0.012, -0.02), (x0 + 0.016, -0.024), (x1 - 0.004, -0.024),
               (x1 - 0.0005, -0.02), (x1 - 0.0005, 0.0)]
        t = bmesh.new()
        alto = (lambda x: x / 0.6) if sube else (lambda x: (0.6 - x) / 0.6)
        ab = [t.verts.new((x, y, 0.0)) for (x, y) in sec]
        ar = [t.verts.new((x, y, alto(x))) for (x, y) in sec]
        k = len(sec)
        for j in range(k):
            j2 = (j + 1) % k
            t.faces.new((ab[j], ab[j2], ar[j2], ar[j]))
        t.faces.new(ab[::-1])
        t.faces.new(ar)
        m.poner(t, 'revestimiento')
    return [m.objeto(nombre)]

# ---------------------------------------------------------------- vigas
def vigueta():
    """Vigueta del sótano labrada a azuela: 14 × 22 cm, 1 m a lo largo de X (se estira), cuelga de su origen (cara de
    arriba en Z = 0, centrada en Y). Cantos de abajo achaflanados y caras algo irregulares."""
    escena_nueva()
    m = Malla(['madera'])
    rnd = random.Random(11)
    t = bmesh.new()
    seg = 12
    sec = [(-0.07, 0.0), (0.07, 0.0), (0.07, -0.19), (0.055, -0.22), (-0.055, -0.22), (-0.07, -0.19)]
    anillos = []
    for i in range(seg + 1):
        x = i / seg
        an = []
        for (y, z) in sec:
            dy = rnd.uniform(-0.004, 0.004) if 0 < i < seg else 0.0
            dz = rnd.uniform(-0.004, 0.003) if (z < -0.01 and 0 < i < seg) else 0.0
            an.append(t.verts.new((x, y + dy, z + dz)))
        anillos.append(an)
    n = len(sec)
    for i in range(seg):
        for k in range(n):
            k2 = (k + 1) % n
            t.faces.new((anillos[i][k], anillos[i][k2], anillos[i + 1][k2], anillos[i + 1][k]))
    t.faces.new(anillos[0][::-1])
    t.faces.new(anillos[-1])
    m.poner(t, 'madera')
    return [m.objeto('vigueta', angulo=25.0)]

def viga_artesonado():
    """Viga del artesonado: 20 × 20 cm con molduras (bocel y media caña) en los cantos de abajo; 1 m a lo largo de
    X. Cara de arriba en Z = 0, centrada en Y."""
    escena_nueva()
    m = Malla(['madera'])
    a, h = 0.1, 0.2
    perfil = [(-a, 0.0)]
    # costado izquierdo con su moldura abajo
    perfil += [(-a, -h + 0.05), (-a + 0.006, -h + 0.05)]
    perfil += [(-a + 0.006 + 0.014 * (1 - math.cos(t * math.pi / 2)), -h + 0.05 - 0.02 * math.sin(t * math.pi / 2)) for t in [k / 6 for k in range(1, 7)]]
    perfil += [(-a + 0.03, -h + 0.024), (-a + 0.03, -h + 0.012), (-a + 0.042, -h)]
    perfil += [(a - 0.042, -h), (a - 0.03, -h + 0.012), (a - 0.03, -h + 0.024)]
    perfil += [(a - 0.006 - 0.014 * (1 - math.cos(t * math.pi / 2)), -h + 0.05 - 0.02 * math.sin(t * math.pi / 2)) for t in [k / 6 for k in range(6, 0, -1)]]
    perfil += [(a - 0.006, -h + 0.05), (a, -h + 0.05), (a, 0.0)]
    t = bmesh.new()
    A = [t.verts.new((0.0, y, z)) for (y, z) in perfil]
    B = [t.verts.new((1.0, y, z)) for (y, z) in perfil]
    n = len(perfil)
    for i in range(n):
        j = (i + 1) % n
        t.faces.new((A[i], A[j], B[j], B[i]))
    t.faces.new(A[::-1])
    t.faces.new(B)
    m.poner(t, 'madera')
    return [m.objeto('viga_artesonado', angulo=30.0)]

# ---------------------------------------------------------------- exportar y ver
PIEZAS = {
    'zocalo': lambda: perfil_simple('zocalo', perfil_zocalo(), 'madera'),
    'guardasilla': lambda: perfil_simple('guardasilla', perfil_guardasilla(), 'madera'),
    'riel': lambda: perfil_simple('riel', perfil_riel(), 'madera'),
    'cornisa': lambda: perfil_simple('cornisa', perfil_cornisa(), 'moldura'),
    'marco_moldura': lambda: perfil_simple('marco_moldura', perfil_marco(), 'madera'),
    'marco_tabla': lambda: perfil_simple('marco_tabla', perfil_tabla(), 'madera'),
    'marco_plinto': plinto,
    'marco_roseta': roseta,
    'arrimadero_110': lambda: arrimadero('arrimadero_110', 1.1),
    'arrimadero_086': lambda: arrimadero('arrimadero_086', 0.86),
    'armario_escondite': armario,
    'ventana_hojas': ventana_hojas,
    'ventana_piedra_baja': lambda: ventana_piedra('ventana_piedra_baja', False),
    'ventana_piedra_alta': lambda: ventana_piedra('ventana_piedra_alta', True),
    'contraventana': contraventana,
    'tabla_vieja': tabla_vieja,
    'alfeizar_dentro': alfeizar_dentro,
    'peldano': peldano,
    'alfombra_peldano': alfombra_peldano,
    'balaustre': balaustre,
    'pasamanos': pasamanos,
    'zanca': zanca,
    'poste_colgante': poste,
    'zocalo_barandilla': zocalo_barandilla,
    'roseton_techo': lambda: roseton('roseton_techo', 0.42),
    'roseton_pequeno': lambda: roseton('roseton_pequeno', 0.12),
    'cadena': cadena,
    'llama': llama,
    'cable': cable,
    'llamas_8': lambda: llamas_corona('llamas_8', 8, 0.46, -1.01),
    'floron': floron,
    'cubierto': cubierto,
    'plato_hondo': plato_hondo,
    'copa_vino': copa_vino,
    'vaso_agua': vaso_agua,
    'fuego_hogar': fuego_hogar,
    'mantel': mantel,
    'arrimadero_rampa': lambda: arrimadero_rampa('arrimadero_rampa', False),
    'arrimadero_rampa_b': lambda: arrimadero_rampa('arrimadero_rampa_b', True),
    'fonografo': fonografo,
    'puerta_alacena': puerta_alacena,
    'tablas_machihembradas': tablas_machihembradas,
    'tablas_triangulo': lambda: tablas_triangulo('tablas_triangulo', True),
    'tablas_triangulo_b': lambda: tablas_triangulo('tablas_triangulo_b', False),
    'vigueta': vigueta,
    'viga_artesonado': viga_artesonado,
}

def exportar(nombre, objetos):
    for ob in bpy.context.scene.objects:
        ob.select_set(ob in objetos)
    ruta = os.path.join(OUT, nombre + '.glb')
    bpy.ops.export_scene.gltf(filepath=ruta, export_format='GLB', use_selection=True, export_apply=True,
                              export_yup=True, export_normals=True, export_materials='EXPORT', export_extras=False)
    tris = sum(len(o.data.polygons) for o in objetos)
    print('KIT', nombre, '→', ruta, os.path.getsize(ruta) // 1024, 'KB', tris, 'caras')

def foto(nombre, objetos):
    """Foto de comprobación con Cycles (sin GPU): cámara de tres cuartos con luz de estudio."""
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 24
    sc.cycles.device = 'CPU'
    sc.render.resolution_x, sc.render.resolution_y = 640, 480
    mn = Vector((1e9, 1e9, 1e9)); mx = -mn
    for o in objetos:
        for v in o.bound_box:
            w = o.matrix_world @ Vector(v)
            mn = Vector((min(mn.x, w.x), min(mn.y, w.y), min(mn.z, w.z)))
            mx = Vector((max(mx.x, w.x), max(mx.y, w.y), max(mx.z, w.z)))
    if nombre in ('cadena', 'cable'):
        mn.z = mx.z - 0.16   # de cerca: solo el trozo de arriba
    zona = os.environ.get('KIT_ZONA', '')
    if zona:
        z = [float(v) for v in zona.split(',')]
        mn = Vector((z[0], z[2], mn.z)); mx = Vector((z[1], z[3], mx.z))
    cen = (mn + mx) / 2
    tam = max((mx - mn).length, 0.2 if nombre not in ('cadena', 'cable', 'llama', 'floron') and not zona else 0.05)
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
    sc.collection.objects.link(cam)
    vista = Vector((0.55, -1.2, -0.7 if nombre.startswith(('roseton', 'floron')) else 0.45))
    cam.location = cen + vista.normalized() * tam * 1.45
    d = cen - cam.location
    cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    sc.camera = cam
    luces = ((2, -3, 3), 800), ((-3, -1, 2), 300)
    if nombre.startswith(('roseton', 'floron')):
        luces = ((1.2, -1.5, -1.2), 500), ((-2, -1, -0.8), 200)
    for (loc, en) in luces:
        lz = bpy.data.objects.new('l', bpy.data.lights.new('l', 'POINT'))
        lz.data.energy = en * tam * tam
        lz.location = cen + Vector(loc) * tam
        sc.collection.objects.link(lz)
    w = bpy.data.worlds.new('w')
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (0.05, 0.05, 0.06, 1)
    sc.world = w
    os.makedirs(VER, exist_ok=True)
    sc.render.filepath = os.path.join(VER, nombre + '.png')
    bpy.ops.render.render(write_still=True)
    print('FOTO', sc.render.filepath)

for nombre, hacer in PIEZAS.items():
    if SOLO and nombre not in SOLO:
        continue
    objs = hacer()
    exportar(nombre, objs)
    if VER:
        foto(nombre, objs)
