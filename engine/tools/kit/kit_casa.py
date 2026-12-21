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
    'oscuro': ((0.05, 0.05, 0.05), 0.6, 0.6),
    'cimiento': ((0.4, 0.38, 0.35), 0.95, 0.0),
    'esfera': ((0.85, 0.82, 0.72), 0.4, 0.0),
    'carbon': ((0.03, 0.03, 0.035), 0.45, 0.1),
    'hueso': ((0.78, 0.72, 0.6), 0.6, 0.0),
    'yeso': ((0.82, 0.8, 0.75), 0.95, 0.0),
    'madera_vieja': ((0.32, 0.25, 0.18), 0.9, 0.0),
    'hueco': ((0.01, 0.01, 0.01), 1.0, 0.0),
    'oxido': ((0.32, 0.17, 0.09), 0.85, 0.6),
    'paja': ((0.45, 0.38, 0.25), 1.0, 0.0),
    'metal': ((0.45, 0.45, 0.45), 0.4, 0.9),
    'cera': ((0.85, 0.8, 0.66), 0.5, 0.0),
    'cuerda': ((0.42, 0.36, 0.26), 0.95, 0.0),
    'plastico': ((0.75, 0.75, 0.72), 0.3, 0.0),
    'fachada': ((0.55, 0.5, 0.44), 0.9, 0.0),
    'pantalla': ((0.78, 0.68, 0.5), 0.95, 0.0),
    'bombilla': ((0.95, 0.9, 0.8), 0.1, 0.0),
    'cobre': ((0.7, 0.38, 0.22), 0.35, 1.0),
    'pizarra': ((0.12, 0.12, 0.13), 0.6, 0.0),
    'ceramica': ((0.42, 0.16, 0.1), 0.25, 0.0),
    'alfombra_borde': ((0.12, 0.08, 0.06), 0.95, 0.0),
    'fleco': ((0.62, 0.55, 0.42), 0.95, 0.0),
    'tejado': ((0.2, 0.2, 0.22), 0.8, 0.0),
    'lienzo': ((0.8, 0.78, 0.72), 0.9, 0.0),
    'oro_viejo': ((0.5, 0.38, 0.18), 0.45, 1.0),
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

# ---------------------------------------------------------------- tanda 4: sótano, ruina y gore
def remache(x, y, z, r=0.012):
    t = bmesh.new()
    bmesh.ops.create_uvsphere(t, u_segments=8, v_segments=4, radius=r)
    for v in t.verts:
        v.co.z *= 0.6
    mover(t, Matrix.Translation((x, y, z)))
    return t

def caldera():
    """Caldera de carbón del sótano: zócalo de obra, cuerpo de hierro con base y cúpula, tres bandas remachadas,
    puerta del hogar con su registro de aire (rendijas que brillan), cenicero, manómetro y llave de paso. Origen en
    el suelo, en el centro; delante = −Y. El cuello de la chimenea acaba en Z = 2,62 (radio 0,22)."""
    escena_nueva()
    m = Malla(['hierro', 'oscuro', 'laton', 'brasas', 'cimiento', 'esfera'])
    m.poner(caja(-1.2, 1.2, -1.2, 1.2, 0.0, 0.3, 0.02, 2), 'cimiento')
    m.poner(torno([(1.12, 0.3), (1.12, 0.36), (1.07, 0.41), (1.05, 0.46), (1.05, 2.2), (1.075, 2.23), (1.075, 2.28),
                   (1.0, 2.33), (0.88, 2.42), (0.68, 2.5), (0.42, 2.56), (0.26, 2.58), (0.24, 2.62), (0.005, 2.62)], 48), 'hierro')
    for z in (0.75, 1.35, 1.95):
        m.poner(torno([(1.05, z - 0.04), (1.072, z - 0.035), (1.072, z + 0.035), (1.05, z + 0.04)], 48), 'oscuro')
        for k in range(36):
            a = 2 * math.pi * (k + 0.5) / 36
            m.poner(remache(1.074 * math.cos(a), 1.074 * math.sin(a), z, 0.011), 'oscuro')
    # cuello de la chimenea
    m.poner(torno([(0.25, 2.58), (0.25, 2.66), (0.23, 2.68), (0.22, 2.7)], 28), 'oscuro')
    # puerta del hogar: cerco, hoja, bisagras, registro de aire con rendijas encendidas y pestillo
    yf = -1.0
    m.poner(caja(-0.36, 0.36, yf - 0.12, yf + 0.05, 0.52, 1.18, 0.012, 2), 'oscuro')
    m.poner(caja(-0.31, 0.31, yf - 0.16, yf - 0.115, 0.57, 1.13, 0.008, 2), 'hierro')
    for z in (0.66, 1.04):
        m.poner(cilindro((-0.33, yf - 0.14, z - 0.05), (-0.33, yf - 0.14, z + 0.05), 0.016, 10), 'oscuro')
    reg = torno([(0.002, 0.0), (0.09, 0.0), (0.095, 0.006), (0.09, 0.014), (0.002, 0.016)], 28)
    mover(reg, Matrix.Translation((0.0, yf - 0.16, 0.86)) @ Matrix.Rotation(math.radians(90), 4, 'X'))
    m.poner(reg, 'oscuro')
    for k in range(6):
        a = math.pi * 2 * k / 6
        ren = caja(-0.008, 0.008, -0.002, 0.002, 0.025, 0.075)
        mover(ren, Matrix.Translation((0.0, yf - 0.178, 0.86)) @ Matrix.Rotation(a, 4, 'Y'))
        m.poner(ren, 'brasas')
    m.poner(cilindro((0.22, yf - 0.16, 0.86), (0.22, yf - 0.24, 0.86), 0.012, 8), 'oscuro')
    m.poner(cilindro((0.22, yf - 0.24, 0.86), (0.3, yf - 0.24, 0.92), 0.011, 8), 'oscuro')
    # cenicero
    m.poner(caja(-0.24, 0.24, yf - 0.1, yf + 0.04, 0.34, 0.5, 0.008, 2), 'oscuro')
    m.poner(caja(-0.2, 0.2, yf - 0.13, yf - 0.095, 0.36, 0.48, 0.005), 'hierro')
    m.poner(cilindro((0.0, yf - 0.13, 0.42), (0.0, yf - 0.18, 0.42), 0.01, 8), 'laton')
    # manómetro sobre un tubito
    m.poner(cilindro((0.42, -0.98, 1.98), (0.42, -1.14, 1.98), 0.014, 10), 'laton')
    man = torno([(0.002, 0.0), (0.07, 0.0), (0.075, 0.01), (0.075, 0.035), (0.068, 0.04), (0.002, 0.04)], 28)
    mover(man, Matrix.Translation((0.42, -1.14, 1.98)) @ Matrix.Rotation(math.radians(90), 4, 'X'))
    m.poner(man, 'laton')
    cara = torno([(0.002, 0.0), (0.062, 0.0), (0.062, 0.002), (0.002, 0.002)], 28)
    mover(cara, Matrix.Translation((0.42, -1.181, 1.98)) @ Matrix.Rotation(math.radians(90), 4, 'X'))
    m.poner(cara, 'esfera')
    aguja = caja(-0.003, 0.003, -0.0025, 0.0, -0.005, 0.05)
    mover(aguja, Matrix.Translation((0.42, -1.183, 1.98)) @ Matrix.Rotation(math.radians(-35), 4, 'Y'))
    m.poner(aguja, 'oscuro')
    # llave de paso en el costado
    m.poner(cilindro((1.04, 0.0, 1.6), (1.28, 0.0, 1.6), 0.03, 12), 'laton')
    m.poner(cilindro((1.2, 0.0, 1.6), (1.2, 0.0, 1.72), 0.018, 10), 'laton')
    rueda = bmesh.new()
    bmesh.ops.create_circle(rueda, cap_ends=False, radius=1.0, segments=1)
    rueda.free()
    for k in range(16):
        a0, a1 = 2 * math.pi * k / 16, 2 * math.pi * (k + 1) / 16
        m.poner(cilindro((1.2 + 0.08 * math.cos(a0), 0.08 * math.sin(a0), 1.73), (1.2 + 0.08 * math.cos(a1), 0.08 * math.sin(a1), 1.73), 0.009, 6), 'oscuro')
    for k in range(4):
        a = math.pi * k / 2
        m.poner(cilindro((1.2, 0.0, 1.73), (1.2 + 0.078 * math.cos(a), 0.078 * math.sin(a), 1.73), 0.007, 6), 'oscuro')
    return [m.objeto('caldera')]

def monton_carbon():
    """Montón de carbón contra la pared: un montículo con trozos de hulla encima. Origen en el suelo, centro."""
    escena_nueva()
    m = Malla(['carbon'])
    rnd = random.Random(5)
    base = bmesh.new()
    bmesh.ops.create_uvsphere(base, u_segments=24, v_segments=10, radius=1.0)
    for v in base.verts:
        z = max(v.co.z, 0.0)
        v.co.x *= 0.72 * (1 + rnd.uniform(-0.06, 0.06))
        v.co.y *= 0.58 * (1 + rnd.uniform(-0.06, 0.06))
        v.co.z = z * 0.42 + rnd.uniform(-0.015, 0.015) * z
    m.poner(base, 'carbon')
    for k in range(320):
        a = rnd.uniform(0, 2 * math.pi)
        rr = math.sqrt(rnd.uniform(0, 1))
        x, y = 0.7 * rr * math.cos(a), 0.56 * rr * math.sin(a)
        zt = 0.42 * math.sqrt(max(0.0, 1 - (x / 0.72) ** 2 - (y / 0.58) ** 2))
        tr = bmesh.new()
        bmesh.ops.create_icosphere(tr, subdivisions=1, radius=1.0)
        sz = rnd.uniform(0.014, 0.038)
        for v in tr.verts:
            v.co *= sz * rnd.uniform(0.7, 1.3)
        mover(tr, Matrix.Translation((x, y, zt)) @ Matrix.Rotation(rnd.uniform(0, 6.3), 4, Vector((rnd.random(), rnd.random(), rnd.random()))))
        m.poner(tr, 'carbon')
    return [m.objeto('monton_carbon', angulo=20.0)]

def hueso_largo():
    """Hueso largo (fémur de 45 cm) tirado en el suelo, a lo largo de X y centrado: diáfisis algo curva, cabeza y
    trocánter en un extremo y los dos cóndilos en el otro."""
    escena_nueva()
    m = Malla(['hueso'])
    zc = 0.022
    est = []
    for i in range(13):
        u = i / 12
        x = -0.18 + 0.36 * u
        rad = 0.0125 + 0.004 * (abs(u - 0.5) * 2) ** 2.2
        est.append((x, rad * 2.1, rad * 1.85, zc + 0.006 * math.sin(u * math.pi)))
    t = bmesh.new()
    an = []
    n = 12
    for (x, a, b, z) in est:
        an.append([t.verts.new((x, 0.5 * a * math.cos(2 * math.pi * k / n), z + 0.5 * b * math.sin(2 * math.pi * k / n))) for k in range(n)])
    for i in range(len(an) - 1):
        for k in range(n):
            k2 = (k + 1) % n
            t.faces.new((an[i][k], an[i][k2], an[i + 1][k2], an[i + 1][k]))
    t.faces.new(an[0][::-1])
    t.faces.new(an[-1])
    m.poner(t, 'hueso')
    def bola(x, y, z, r, sx=1.0, sy=1.0, sz=1.0):
        b = bmesh.new()
        bmesh.ops.create_uvsphere(b, u_segments=14, v_segments=8, radius=r)
        for v in b.verts:
            v.co.x *= sx; v.co.y *= sy; v.co.z *= sz
        mover(b, Matrix.Translation((x, y, z)))
        return b
    # cabeza con su cuello, trocánter mayor
    m.poner(bola(-0.212, 0.016, zc + 0.002, 0.021), 'hueso')
    m.poner(cilindro((-0.19, 0.0, zc), (-0.208, 0.013, zc + 0.002), 0.012, 10), 'hueso')
    m.poner(bola(-0.196, -0.012, zc, 0.017, 1.2, 1.0, 0.9), 'hueso')
    # cóndilos
    m.poner(bola(0.206, 0.014, zc - 0.001, 0.02, 1.3, 0.9, 1.0), 'hueso')
    m.poner(bola(0.206, -0.014, zc - 0.001, 0.019, 1.3, 0.9, 1.0), 'hueso')
    m.poner(bola(0.192, 0.0, zc + 0.002, 0.02, 1.1, 1.3, 0.9), 'hueso')
    return [m.objeto('hueso_largo', angulo=40.0)]

def costilla():
    """Costilla suelta tumbada: arco plano de unos 30 cm que se afina por las puntas. Origen en su centro, en el
    suelo."""
    escena_nueva()
    m = Malla(['hueso'])
    t = bmesh.new()
    n, nr = 22, 8
    R = 0.16
    an = []
    for i in range(n + 1):
        u = i / n
        a = math.radians(-65 + 130 * u)
        cx, cy = R * math.cos(a) - R * 0.8, R * math.sin(a)
        ancho = 0.013 * (0.55 + 0.45 * math.sin(u * math.pi))
        grueso = 0.006 * (0.6 + 0.4 * math.sin(u * math.pi))
        dx, dy = math.cos(a), math.sin(a)
        an.append([t.verts.new((cx + dx * 0.5 * ancho * math.cos(2 * math.pi * k / nr), cy + dy * 0.5 * ancho * math.cos(2 * math.pi * k / nr), grueso * 0.55 + 0.5 * grueso * math.sin(2 * math.pi * k / nr))) for k in range(nr)])
    for i in range(n):
        for k in range(nr):
            k2 = (k + 1) % nr
            t.faces.new((an[i][k], an[i][k2], an[i + 1][k2], an[i + 1][k]))
    t.faces.new(an[0][::-1])
    t.faces.new(an[-1])
    m.poner(t, 'hueso')
    return [m.objeto('costilla', angulo=40.0)]

def escombros_yeso():
    """Montón de escombros caído del techo: trozos de yeso con una cara pintada, listones rotos y polvo. Origen en
    el suelo, en el centro; ocupa unos 1,3 × 1,1 m."""
    escena_nueva()
    m = Malla(['yeso', 'madera_vieja'])
    rnd = random.Random(9)
    base = bmesh.new()
    bmesh.ops.create_uvsphere(base, u_segments=20, v_segments=8, radius=1.0)
    for v in base.verts:
        z = max(v.co.z, 0.0)
        v.co.x *= 0.55 * (1 + rnd.uniform(-0.12, 0.12))
        v.co.y *= 0.45 * (1 + rnd.uniform(-0.12, 0.12))
        v.co.z = z * 0.06
    m.poner(base, 'yeso')
    for k in range(34):
        a = rnd.uniform(0, 2 * math.pi)
        rr = math.sqrt(rnd.uniform(0, 1))
        x, y = 0.62 * rr * math.cos(a), 0.5 * rr * math.sin(a)
        w, l, g = rnd.uniform(0.04, 0.2), rnd.uniform(0.04, 0.16), rnd.uniform(0.012, 0.03)
        tr = bmesh.new()
        pts = []
        nl = rnd.randint(5, 7)
        for j in range(nl):
            aa = 2 * math.pi * j / nl + rnd.uniform(-0.3, 0.3)
            pts.append((0.5 * w * math.cos(aa) * rnd.uniform(0.7, 1.1), 0.5 * l * math.sin(aa) * rnd.uniform(0.7, 1.1)))
        ab = [tr.verts.new((px, py, 0.0)) for (px, py) in pts]
        ar = [tr.verts.new((px * 0.92, py * 0.92, g)) for (px, py) in pts]
        tr.faces.new(ab[::-1])
        tr.faces.new(ar)
        for j in range(nl):
            j2 = (j + 1) % nl
            tr.faces.new((ab[j], ab[j2], ar[j2], ar[j]))
        zt = 0.06 * max(0.0, 1 - rr * rr) + rnd.uniform(0.0, 0.02)
        mover(tr, Matrix.Translation((x, y, zt)) @ Matrix.Rotation(rnd.uniform(-0.5, 0.5), 4, 'X') @ Matrix.Rotation(rnd.uniform(-0.5, 0.5), 4, 'Y') @ Matrix.Rotation(rnd.uniform(0, 6.3), 4, 'Z'))
        m.poner(tr, 'yeso')
    for k in range(6):
        largo = rnd.uniform(0.25, 0.6)
        li = caja(-largo / 2, largo / 2, -0.016, 0.016, 0.0, 0.008)
        for v in li.verts:
            if v.co.x > largo / 2 - 0.01:
                v.co.x += rnd.uniform(-0.02, 0.03)
        mover(li, Matrix.Translation((rnd.uniform(-0.4, 0.4), rnd.uniform(-0.3, 0.3), rnd.uniform(0.02, 0.07))) @ Matrix.Rotation(rnd.uniform(-0.25, 0.25), 4, 'Y') @ Matrix.Rotation(rnd.uniform(0, 6.3), 4, 'Z'))
        m.poner(li, 'madera_vieja')
    return [m.objeto('escombros_yeso', angulo=25.0)]

def hueco_techo():
    """Agujero del techo de donde cayó el yeso: el hueco negro con los listones de madera a la vista, alguno roto y
    colgando, y el borde de yeso desconchado que cuelga un poco. Origen en la cara de abajo del techo (Z = 0), el
    resto cuelga hacia −Z (como mucho 25 cm, los listones rotos)."""
    escena_nueva()
    m = Malla(['hueco', 'madera_vieja', 'yeso'])
    rnd = random.Random(13)
    nl = 22
    borde = []
    for j in range(nl):
        a = 2 * math.pi * j / nl
        r = 1.0 + rnd.uniform(-0.18, 0.12)
        borde.append((0.48 * r * math.cos(a), 0.37 * r * math.sin(a)))
    t = bmesh.new()
    vs = [t.verts.new((x, y, -0.003)) for (x, y) in borde]
    t.faces.new(vs[::-1])
    m.poner(t, 'hueco')
    # listones (cruzan el hueco a lo largo de X, separados 1 cm)
    y = -0.4
    k = 0
    while y < 0.4:
        ancho = 0.032
        x0, x1 = -0.56, 0.56
        if k in (4, 9):
            # roto y colgando
            li = caja(0.0, rnd.uniform(0.22, 0.32), -ancho / 2, ancho / 2, -0.006, 0.0)
            mover(li, Matrix.Translation((rnd.uniform(-0.25, 0.1), y + ancho / 2, -0.004)) @ Matrix.Rotation(math.radians(rnd.uniform(40, 60)), 4, 'Y'))
            m.poner(li, 'madera_vieja')
        elif k not in (6,):
            m.poner(caja(x0, x1, y, y + ancho, -0.012, -0.004), 'madera_vieja')
        y += ancho + 0.01
        k += 1
    # borde de yeso desconchado: trozos que cuelgan un poco alrededor del hueco
    for j in range(nl):
        (xa, ya), (xb, yb) = borde[j], borde[(j + 1) % nl]
        mx, my = (xa + xb) / 2, (ya + yb) / 2
        lg = math.hypot(xb - xa, yb - ya)
        ang = math.atan2(yb - ya, xb - xa)
        tr = caja(-lg / 2 - 0.01, lg / 2 + 0.01, 0.0, rnd.uniform(0.04, 0.1), -0.022, -0.002)
        mover(tr, Matrix.Translation((mx, my, 0.0)) @ Matrix.Rotation(ang, 4, 'Z') @ Matrix.Rotation(rnd.uniform(-0.25, 0.05), 4, 'X'))
        m.poner(tr, 'yeso')
    return [m.objeto('hueco_techo', angulo=30.0)]

def jaula():
    """Jaula de hierro oxidado de 1,6 × 1,6 × 1,9 m sin la puerta (hueco en +X de y −0,3 a 0,3): barrotes que
    atraviesan travesaños remachados, postes de esquina y rejilla arriba. Origen en el suelo, en el centro."""
    escena_nueva()
    m = Malla(['oxido'])
    L, H = 1.6, 1.9
    h = L / 2
    for (x, y) in ((-h, -h), (h, -h), (-h, h), (h, h)):
        m.poner(caja(x - 0.022, x + 0.022, y - 0.022, y + 0.022, 0.0, H + 0.02, 0.004), 'oxido')
    for z in (0.05, 0.95, H):
        for (ax, ay, bx, by) in ((-h, -h, h, -h), (-h, h, h, h), (-h, -h, -h, h)):
            m.poner(caja(min(ax, bx) - 0.02, max(ax, bx) + 0.02, min(ay, by) - 0.02, max(ay, by) + 0.02, z - 0.02, z + 0.02, 0.003) if False else cilindro((ax, ay, z), (bx, by, z), 0.018, 8), 'oxido')
        # lado de la puerta: travesaños solo hasta el hueco y el de arriba entero
        for (y0, y1) in ((-h, -0.3), (0.3, h)):
            if z < H - 0.01 or True:
                m.poner(cilindro((h, y0, z), (h, y1, z), 0.018, 8), 'oxido')
        if z > H - 0.01:
            m.poner(cilindro((h, -0.3, z), (h, 0.3, z), 0.018, 8), 'oxido')
    for k in range(1, 8):
        u = -h + k * L / 8
        for (x, y) in ((u, -h), (u, h), (-h, u)):
            m.poner(cilindro((x, y, 0.0), (x, y, H), 0.0115, 7), 'oxido')
        if abs(u) > 0.31:
            m.poner(cilindro((h, u, 0.0), (h, u, H), 0.0115, 7), 'oxido')
    # rejilla de arriba
    for k in range(1, 8):
        u = -h + k * L / 8
        m.poner(cilindro((u, -h, H), (u, h, H), 0.009, 6), 'oxido')
        m.poner(cilindro((-h, u, H), (h, u, H), 0.009, 6), 'oxido')
    return [m.objeto('jaula', angulo=40.0)]

def jaula_puerta():
    """Puerta de la jaula (0,6 × 1,85 m) con la bisagra en el origen y la hoja hacia −Y; candado abierto colgando
    del pasador."""
    escena_nueva()
    m = Malla(['oxido', 'laton'])
    W, H = 0.6, 1.85
    for y in (0.0, -W):
        m.poner(caja(-0.016, 0.016, y - 0.016, y + 0.016, 0.02, H), 'oxido')
    for z in (0.04, 0.95, H - 0.02):
        m.poner(cilindro((0.0, 0.0, z), (0.0, -W, z), 0.016, 8), 'oxido')
    for k in range(1, 4):
        y = -W * k / 4
        m.poner(cilindro((0.0, y, 0.04), (0.0, y, H - 0.02), 0.0115, 7), 'oxido')
    for z in (0.3, H - 0.3):
        m.poner(cilindro((0.0, 0.03, z - 0.05), (0.0, 0.03, z + 0.05), 0.02, 10), 'oxido')
    # pasador y candado abierto
    m.poner(cilindro((0.0, -W, 0.95), (0.0, -W - 0.08, 0.95), 0.012, 8), 'oxido')
    m.poner(caja(-0.025, 0.025, -W - 0.11, -W - 0.07, 0.83, 0.9, 0.006), 'laton')
    arco_c = bmesh.new()
    pts = []
    for k in range(9):
        a = math.pi * k / 8
        pts.append((-W - 0.09 + 0.018 * math.cos(a), 0.9 + 0.035 + 0.03 * math.sin(a)))
    for i in range(len(pts) - 1):
        (y0, z0), (y1, z1) = pts[i], pts[i + 1]
        m.poner(cilindro((0.0, y0, z0), (0.0, y1, z1), 0.004, 6), 'oxido')
    return [m.objeto('jaula_puerta', angulo=40.0)]

def tubo():
    """Tubería de hierro de 1 m (radio 7 cm) a lo largo de X: se estira al largo y se engorda con Y/Z."""
    escena_nueva()
    m = Malla(['hierro'])
    m.poner(cilindro((0.0, 0.0, 0.0), (1.0, 0.0, 0.0), 0.07, 16), 'hierro')
    return [m.objeto('tubo', angulo=40.0)]

def brida():
    """Unión de dos tramos de tubería (radio 7 cm): dos bridas con sus seis tornillos. Centrada en el origen,
    a lo largo de X."""
    escena_nueva()
    m = Malla(['hierro', 'oscuro'])
    for sx in (-1, 1):
        m.poner(cilindro((sx * 0.005, 0, 0), (sx * 0.03, 0, 0), 0.115, 20), 'hierro')
        m.poner(cilindro((sx * 0.03, 0, 0), (sx * 0.06, 0, 0), 0.085, 18, 0.072), 'hierro')
    for k in range(6):
        a = 2 * math.pi * (k + 0.5) / 6
        y, z = 0.095 * math.cos(a), 0.095 * math.sin(a)
        m.poner(cilindro((-0.045, y, z), (0.045, y, z), 0.008, 6), 'oscuro')
        for sx in (-1, 1):
            tu = bmesh.new()
            bmesh.ops.create_cone(tu, cap_ends=True, segments=6, radius1=0.014, radius2=0.014, depth=0.012)
            mover(tu, Matrix.Translation((sx * 0.037, y, z)) @ Matrix.Rotation(math.radians(90), 4, 'Y'))
            m.poner(tu, 'oscuro')
    return [m.objeto('brida', angulo=40.0)]

def abrazadera():
    """Abrazadera que cuelga la tubería del techo: fleje alrededor del tubo (radio 7 cm, centro en el origen) y el
    arranque de la varilla con su tuerca (hasta Z = 0,1). Tubo a lo largo de X."""
    escena_nueva()
    m = Malla(['oscuro'])
    n = 18
    r = 0.078
    for k in range(n):
        a0, a1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
        p0 = (0.0, r * math.cos(a0), r * math.sin(a0))
        p1 = (0.0, r * math.cos(a1), r * math.sin(a1))
        seg = caja(-0.015, 0.015, -0.003, 0.003, 0.0, 1.0)
        d = Vector(p1) - Vector(p0)
        q = Vector((0, 0, 1)).rotation_difference(d.normalized())
        mover(seg, Matrix.Translation(p0) @ q.to_matrix().to_4x4() @ Matrix.Diagonal((1, 1, d.length, 1)))
        m.poner(seg, 'oscuro')
    # cuello con su tuerca (la varilla hasta el techo la pone el código: el techo está a distinta altura)
    m.poner(cilindro((0.0, 0.0, r), (0.0, 0.0, 0.1), 0.007, 8), 'oscuro')
    m.poner(cilindro((0.0, 0.0, 0.086), (0.0, 0.0, 0.1), 0.012, 6), 'oscuro')
    return [m.objeto('abrazadera', angulo=40.0)]

def botellero():
    """Botellero de madera de 1,6 × 0,42 × 2,0 m (largo en X): tres montantes con pies, seis baldas con listón
    delante y detrás (la cara de arriba de cada balda a 0,14 + 0,36·k, como el choque) y cornisa. Origen en el
    suelo, en el centro; igual por las dos caras."""
    escena_nueva()
    m = Malla(['madera'])
    for x in (-0.78, 0.0, 0.78):
        m.poner(caja(x - 0.025, x + 0.025, -0.21, 0.21, 0.0, 2.0, 0.004, 2), 'madera')
        m.poner(caja(x - 0.035, x + 0.035, -0.215, 0.215, 0.0, 0.05, 0.006, 2), 'madera')
    for k in range(6):
        z = 0.14 + k * 0.36
        m.poner(caja(-0.8, 0.8, -0.2, 0.2, z - 0.035, z, 0.004), 'madera')
        for y in (-0.2, 0.2):
            m.poner(caja(-0.8, 0.8, y - 0.012, y + 0.012, z, z + 0.028, 0.004, 2), 'madera')
    m.poner(caja(-0.83, 0.83, -0.225, 0.225, 2.0, 2.05, 0.008, 2), 'madera')
    return [m.objeto('botellero', angulo=40.0)]

def estante_pared():
    """Balda de pared con canto moldurado y dos escuadras recortadas. Origen en la cara de la pared, a la altura
    del centro de la tabla; sale hacia −Y (delante)."""
    escena_nueva()
    m = Malla(['madera'])
    perfil = [(0.0, -0.0175), (-0.232, -0.0175), (-0.24, -0.01), (-0.24, 0.006), (-0.234, 0.0175), (0.0, 0.0175)]
    t = extruir([(-y, z) for (y, z) in perfil], largo=1.0)
    mover(t, Matrix.Translation((-0.5, 0.0, 0.0)))
    m.poner(t, 'madera')
    for sx in (-0.42, 0.42):
        cur = []
        for k in range(9):
            u = k / 8
            cur.append((-0.02 - 0.16 * (1 - (1 - u) ** 2) * 1.0, -0.0175 - 0.18 * u))
        pts = [(0.0, -0.0175), (-0.19, -0.0175)] + [(-0.19 + 0.17 * (k / 8) ** 0.7, -0.0175 - 0.17 * (k / 8)) for k in range(1, 9)] + [(0.0, -0.2)]
        esc = bmesh.new()
        ab = [esc.verts.new((sx - 0.012, y, z)) for (y, z) in pts]
        ar = [esc.verts.new((sx + 0.012, y, z)) for (y, z) in pts]
        esc.faces.new(ab)
        esc.faces.new(ar[::-1])
        for j in range(len(pts)):
            j2 = (j + 1) % len(pts)
            esc.faces.new((ab[j], ar[j], ar[j2], ab[j2]))
        m.poner(esc, 'madera')
    return [m.objeto('estante_pared', angulo=35.0)]

def larguero(nombre, hierro):
    """Larguero de escalera de mano de 1 m (a lo largo de Z): de madera, 6 × 7 cm con cantos matados; o de hierro,
    pletina redondeada."""
    escena_nueva()
    m = Malla(['hierro' if hierro else 'madera_vieja'])
    if hierro:
        m.poner(caja(-0.006, 0.006, -0.025, 0.025, 0.0, 1.0, 0.004, 2), 'hierro')
    else:
        m.poner(caja(-0.03, 0.03, -0.035, 0.035, 0.0, 1.0, 0.008, 2), 'madera_vieja')
    return [m.objeto(nombre, angulo=40.0)]

def travesano(nombre, hierro):
    """Peldaño de escalera de mano de 0,5 m a lo largo de X, centrado: redondo de madera con espigas, o redondo de
    hierro con las puntas remachadas."""
    escena_nueva()
    m = Malla(['hierro' if hierro else 'madera_vieja'])
    if hierro:
        m.poner(cilindro((-0.25, 0, 0), (0.25, 0, 0), 0.012, 10), 'hierro')
        for sx in (-1, 1):
            m.poner(remache(sx * 0.252, 0.0, 0.0, 0.018) if False else cilindro((sx * 0.245, 0, 0), (sx * 0.262, 0, 0), 0.017, 10), 'hierro')
    else:
        m.poner(cilindro((-0.235, 0, 0), (0.235, 0, 0), 0.02, 12), 'madera_vieja')
        for sx in (-1, 1):
            m.poner(cilindro((sx * 0.235, 0, 0), (sx * 0.26, 0, 0), 0.014, 10), 'madera_vieja')
    return [m.objeto(nombre, angulo=40.0)]

def barrote():
    """Barrote de la reja de la celda, del suelo al techo (4 m, Z): redondo de hierro forjado algo irregular, con
    la placa emplomada al suelo y el collarín donde entra en el techo (a 3,86 m)."""
    escena_nueva()
    m = Malla(['oxido'])
    rnd = random.Random(3)
    perfil = [(0.0005, 0.0)]
    z = 0.0
    while z < 4.0:
        perfil.append((0.022 * rnd.uniform(0.94, 1.04), z))
        z += 0.25
    perfil[1] = (0.022, 0.0)
    perfil += [(0.022, 4.0), (0.0005, 4.0)]
    m.poner(torno(perfil, 10), 'oxido')
    m.poner(caja(-0.05, 0.05, -0.05, 0.05, 0.0, 0.012, 0.004), 'oxido')
    m.poner(torno([(0.022, 3.84), (0.034, 3.845), (0.034, 3.875), (0.022, 3.88)], 12), 'oxido')
    return [m.objeto('barrote', angulo=40.0)]

def plato_lata():
    """Plato de hojalata abollado (radio 0,2) en el suelo."""
    escena_nueva()
    m = Malla(['metal'])
    m.poner(torno([(0.0005, 0.0), (0.15, 0.0), (0.17, 0.012), (0.195, 0.022), (0.2, 0.026), (0.196, 0.028),
                   (0.168, 0.016), (0.15, 0.003), (0.0005, 0.003)], 36), 'metal')
    return [m.objeto('plato_lata', angulo=35.0)]

def bandeja():
    """Bandeja de hojalata de 0,5 × 0,35 con el borde levantado."""
    escena_nueva()
    m = Malla(['metal'])
    m.poner(caja(-0.25, 0.25, -0.175, 0.175, 0.0, 0.004, 0.002), 'metal')
    for (x0, x1, y0, y1) in ((-0.25, 0.25, -0.175, -0.165), (-0.25, 0.25, 0.165, 0.175), (-0.25, -0.24, -0.175, 0.175), (0.24, 0.25, -0.175, 0.175)):
        m.poner(caja(x0, x1, y0, y1, 0.0, 0.028, 0.002), 'metal')
    return [m.objeto('bandeja', angulo=35.0)]

def argolla():
    """Argolla de pared: placa de hierro con cuatro clavos y una anilla colgando. Origen en la cara de la pared,
    hacia −Y."""
    escena_nueva()
    m = Malla(['oxido'])
    pl = torno([(0.0005, 0.0), (0.07, 0.0), (0.072, 0.008), (0.066, 0.014), (0.0005, 0.016)], 20)
    mover(pl, Matrix.Rotation(math.radians(90), 4, 'X'))
    m.poner(pl, 'oxido')
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        m.poner(remache(0.048 * math.cos(a), -0.016, 0.048 * math.sin(a), 0.01), 'oxido')
    m.poner(cilindro((0.0, -0.014, 0.0), (0.0, -0.05, 0.0), 0.012, 8), 'oxido')
    n = 16
    for k in range(n):
        a0, a1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
        p0 = (0.06 * math.sin(a0), -0.055, -0.06 + 0.06 * math.cos(a0))
        p1 = (0.06 * math.sin(a1), -0.055, -0.06 + 0.06 * math.cos(a1))
        m.poner(cilindro(p0, p1, 0.009, 6), 'oxido')
    return [m.objeto('argolla', angulo=40.0)]

def poste_reja():
    """Poste del marco de la puerta de la celda: cuadradillo de 8 cm y 2,2 m con cantos matados y tres gozne."""
    escena_nueva()
    m = Malla(['oxido'])
    m.poner(caja(-0.04, 0.04, -0.04, 0.04, 0.0, 2.2, 0.006, 2), 'oxido')
    for z in (0.3, 1.1, 1.9):
        m.poner(cilindro((0.0, -0.055, z - 0.07), (0.0, -0.055, z + 0.07), 0.018, 10), 'oxido')
        m.poner(caja(-0.012, 0.012, -0.055, -0.04, z - 0.05, z + 0.05), 'oxido')
    return [m.objeto('poste_reja', angulo=40.0)]

def travesano_reja():
    """Pletina de la reja (1 m a lo largo de X) con un remache cada 20 cm."""
    escena_nueva()
    m = Malla(['oxido'])
    m.poner(caja(0.0, 1.0, -0.025, 0.025, -0.03, 0.03, 0.006, 2), 'oxido')
    for k in range(5):
        x = 0.1 + 0.2 * k
        for sy in (-1, 1):
            m.poner(remache(x, sy * 0.026, 0.0, 0.011), 'oxido')
    return [m.objeto('travesano_reja', angulo=40.0)]

def jergon():
    """Jergón de paja viejo (1,0 × 1,9 m, 14 cm): bultos, costuras hundidas y las esquinas caídas. Origen en el
    suelo, en el centro."""
    escena_nueva()
    m = Malla(['paja'])
    rnd = random.Random(21)
    t = bmesh.new()
    nx, ny = 10, 18
    W, D, Hh = 1.0, 1.9, 0.14
    top, bot = [], []
    for i in range(ny + 1):
        ft, fb = [], []
        for j in range(nx + 1):
            u, v = j / nx, i / ny
            x, y = -W / 2 + W * u, -D / 2 + D * v
            borde = min(u, 1 - u, v, 1 - v)
            caida = 1.0 - (1.0 - min(1.0, borde * 6.0)) ** 2
            z = Hh * (0.35 + 0.65 * caida) + rnd.uniform(-0.012, 0.012) * caida - (0.012 if j in (3, 7) else 0.0) * caida
            ft.append(t.verts.new((x * (1 - 0.03 * (1 - caida)), y * (1 - 0.02 * (1 - caida)), z)))
            fb.append(t.verts.new((x, y, 0.0)))
        top.append(ft)
        bot.append(fb)
    for i in range(ny):
        for j in range(nx):
            t.faces.new((top[i][j], top[i][j + 1], top[i + 1][j + 1], top[i + 1][j]))
            t.faces.new((bot[i][j], bot[i + 1][j], bot[i + 1][j + 1], bot[i][j + 1]))
    for i in range(ny):
        t.faces.new((bot[i][0], top[i][0], top[i + 1][0], bot[i + 1][0]))
        t.faces.new((bot[i][nx], bot[i + 1][nx], top[i + 1][nx], top[i][nx]))
    for j in range(nx):
        t.faces.new((bot[0][j], bot[0][j + 1], top[0][j + 1], top[0][j]))
        t.faces.new((bot[ny][j], top[ny][j], top[ny][j + 1], bot[ny][j + 1]))
    m.poner(t, 'paja')
    return [m.objeto('jergon', angulo=50.0)]

def riel_carne():
    """Riel de los ganchos del matadero: viga doble T de hierro (10 cm de alto, alas de 8 cm), 1 m a lo largo de X y
    centrada en su eje."""
    escena_nueva()
    m = Malla(['oxido'])
    m.poner(caja(0.0, 1.0, -0.04, 0.04, 0.042, 0.05, 0.002), 'oxido')
    m.poner(caja(0.0, 1.0, -0.04, 0.04, -0.05, -0.042, 0.002), 'oxido')
    m.poner(caja(0.0, 1.0, -0.004, 0.004, -0.043, 0.043), 'oxido')
    return [m.objeto('riel_carne', angulo=40.0)]

def colgador_riel():
    """Colgador del riel: pletina con escuadra al techo (Z = 0,6) y abrazadera alrededor del ala de arriba del riel
    (el eje del riel en el origen)."""
    escena_nueva()
    m = Malla(['oxido'])
    m.poner(caja(-0.025, 0.025, -0.005, 0.005, 0.05, 0.6), 'oxido')
    m.poner(caja(-0.06, 0.06, -0.06, 0.06, 0.585, 0.6, 0.003), 'oxido')
    m.poner(caja(-0.025, 0.025, -0.052, 0.052, 0.05, 0.062), 'oxido')
    for sy in (-1, 1):
        m.poner(caja(-0.025, 0.025, sy * 0.046 - 0.006, sy * 0.046 + 0.006, 0.03, 0.062), 'oxido')
        m.poner(remache(0.0, sy * 0.006, 0.5, 0.009) if False else remache(0.0, 0.006 * sy, 0.52, 0.008), 'oxido')
    return [m.objeto('colgador_riel', angulo=40.0)]

def mesa_carnicero():
    """Mesa de despiece: tablero de 2,4 × 1,0 y 12 cm (de 0,82 a 0,94) con los cantos gastados y marcas de cuchilla,
    patas de 12 cm con chaflanes y travesaños. Origen en el suelo, en el centro."""
    escena_nueva()
    m = Malla(['madera_vieja'])
    rnd = random.Random(17)
    tab = caja(-1.2, 1.2, -0.5, 0.5, 0.82, 0.94, 0.012, 2)
    for v in tab.verts:
        if v.co.z > 0.93:
            v.co.z -= rnd.uniform(0.0, 0.006)
    m.poner(tab, 'madera_vieja')
    for k in range(9):
        x = rnd.uniform(-1.0, 1.0)
        y = rnd.uniform(-0.4, 0.4)
        a = rnd.uniform(0, math.pi)
        ma = caja(-0.09, 0.09, -0.0015, 0.0015, 0.936, 0.9405)
        mover(ma, Matrix.Translation((x, y, 0.0)) @ Matrix.Rotation(a, 4, 'Z'))
        m.poner(ma, 'madera_vieja')
    for (x, y) in ((-1.05, -0.38), (1.05, -0.38), (-1.05, 0.38), (1.05, 0.38)):
        m.poner(caja(x - 0.06, x + 0.06, y - 0.06, y + 0.06, 0.0, 0.82, 0.01, 2), 'madera_vieja')
    for y in (-0.38, 0.38):
        m.poner(caja(-1.0, 1.0, y - 0.03, y + 0.03, 0.18, 0.26, 0.006), 'madera_vieja')
    for x in (-1.05, 1.05):
        m.poner(caja(x - 0.03, x + 0.03, -0.33, 0.33, 0.18, 0.26, 0.006), 'madera_vieja')
    return [m.objeto('mesa_carnicero', angulo=35.0)]

def tarima():
    """Tarima de tablas para dormir en el suelo (1,04 × 2,04 × 0,15): tres durmientes y las tablas de encima, con
    holgura entre ellas. Origen en el suelo, en el centro (largo en Y)."""
    escena_nueva()
    m = Malla(['madera_vieja'])
    rnd = random.Random(23)
    for x in (-0.42, 0.0, 0.42):
        m.poner(caja(x - 0.04, x + 0.04, -1.0, 1.0, 0.0, 0.12, 0.006), 'madera_vieja')
    y = -1.02
    while y < 1.0:
        w = rnd.uniform(0.12, 0.16)
        m.poner(caja(-0.52, 0.52, y, min(y + w, 1.02), 0.12, 0.15 - rnd.uniform(0.0, 0.004), 0.004), 'madera_vieja')
        y += w + 0.012
    return [m.objeto('tarima', angulo=35.0)]

def manta():
    """Manta vieja arrugada (0,9 × 1,0) tirada encima de la cama: tela con pliegues. Origen en el centro, abajo."""
    escena_nueva()
    m = Malla(['tela'])
    rnd = random.Random(29)
    t = bmesh.new()
    nx, ny = 14, 16
    W, D = 0.9, 1.0
    arr, aba = [], []
    for i in range(ny + 1):
        fa, fb = [], []
        for j in range(nx + 1):
            u, v = j / nx, i / ny
            x, y = -W / 2 + W * u, -D / 2 + D * v
            z = 0.035 + 0.04 * math.sin(u * 9.0 + v * 2.5) * math.sin(v * 5.0 + 1.0) + 0.02 * math.sin(u * 3.0 - v * 7.0) + rnd.uniform(-0.005, 0.005)
            borde = min(u, 1 - u, v, 1 - v)
            z *= min(1.0, borde * 8.0 + 0.3)
            fa.append(t.verts.new((x, y, z + 0.008)))
            fb.append(t.verts.new((x, y, z)))
        arr.append(fa)
        aba.append(fb)
    for i in range(ny):
        for j in range(nx):
            t.faces.new((arr[i][j], arr[i][j + 1], arr[i + 1][j + 1], arr[i + 1][j]))
            t.faces.new((aba[i][j], aba[i + 1][j], aba[i + 1][j + 1], aba[i][j + 1]))
    for i in range(ny):
        t.faces.new((aba[i][0], arr[i][0], arr[i + 1][0], aba[i + 1][0]))
        t.faces.new((aba[i][nx], aba[i + 1][nx], arr[i + 1][nx], arr[i][nx]))
    for j in range(nx):
        t.faces.new((aba[0][j], aba[0][j + 1], arr[0][j + 1], arr[0][j]))
        t.faces.new((aba[ny][j], arr[ny][j], arr[ny][j + 1], aba[ny][j + 1]))
    m.poner(t, 'tela')
    return [m.objeto('manta', angulo=50.0)]

def almohada():
    """Almohada vieja (0,45 × 0,3 × 0,12) con las esquinas en punta y algo hundida en medio."""
    escena_nueva()
    m = Malla(['tela'])
    t = bmesh.new()
    bmesh.ops.create_uvsphere(t, u_segments=20, v_segments=12, radius=1.0)
    for v in t.verts:
        x, y, z = v.co
        k = 1.0 - 0.35 * (1.0 - abs(x)) * (1.0 - abs(y))
        v.co = Vector((x * 0.225 * (1 + 0.15 * abs(y)), y * 0.15 * (1 + 0.15 * abs(x)), (z * 0.06 + 0.06) * (0.85 + 0.15 * k)))
    m.poner(t, 'tela')
    return [m.objeto('almohada', angulo=60.0)]

def cirio():
    """Cirio grueso de iglesia (22 cm) con chorretones de cera y la mecha; la llama la pone el código encima
    (Z = 0,225)."""
    escena_nueva()
    m = Malla(['cera', 'negro'])
    rnd = random.Random(31)
    m.poner(torno([(0.0005, 0.0), (0.05, 0.0), (0.052, 0.01), (0.046, 0.03), (0.045, 0.2), (0.043, 0.215), (0.03, 0.21),
                   (0.012, 0.205), (0.0005, 0.204)], 20), 'cera')
    for k in range(7):
        a = rnd.uniform(0, 2 * math.pi)
        largo = rnd.uniform(0.04, 0.15)
        ch = torno([(0.0005, 0.0), (0.008, 0.004), (0.006, largo * 0.8), (0.0005, largo)], 8)
        mover(ch, Matrix.Translation((0.046 * math.cos(a), 0.046 * math.sin(a), 0.212 - largo)))
        m.poner(ch, 'cera')
    m.poner(cilindro((0.0, 0.0, 0.2), (0.0, 0.0, 0.226), 0.0015, 6), 'negro')
    return [m.objeto('cirio', angulo=40.0)]

def revolver_cerrado(perfil, n=28):
    """Anillo de revolución alrededor de Z con un perfil CERRADO [(radio, altura), …] (sin tapas: el perfil da la
    vuelta entero)."""
    t = bmesh.new()
    anillos = [[t.verts.new((r * math.cos(2 * math.pi * k / n), r * math.sin(2 * math.pi * k / n), h)) for k in range(n)]
               for (r, h) in perfil]
    m = len(anillos)
    for i in range(m):
        a, b = anillos[i], anillos[(i + 1) % m]
        for k in range(n):
            k2 = (k + 1) % n
            t.faces.new((a[k], a[k2], b[k2], b[k]))
    return t

def repisa_larga():
    """Repisa de tablón basto (2,6 × 0,3 × 0,05) sobre tres escuadras de pletina de hierro con tornapuntas y
    tornillos. Origen en la cara de la pared, a la altura de la cara de ARRIBA del tablón; sale hacia −Y."""
    escena_nueva()
    m = Malla(['madera_vieja', 'hierro'])
    rnd = random.Random(41)
    tab = caja(-1.3, 1.3, -0.3, -0.004, -0.05, 0.0, 0.005, 1)
    for v in tab.verts:
        if v.co.z > -0.002:
            v.co.z -= rnd.uniform(0.0, 0.003)
    m.poner(tab, 'madera_vieja')
    for x in (-1.05, 0.0, 1.05):
        m.poner(caja(x - 0.018, x + 0.018, -0.006, 0.0, -0.3, -0.05), 'hierro')
        m.poner(caja(x - 0.018, x + 0.018, -0.24, 0.0, -0.056, -0.05), 'hierro')
        m.poner(cilindro((x, -0.004, -0.285), (x, -0.215, -0.058), 0.007, 4), 'hierro')
        for z in (-0.1, -0.26):
            m.poner(remache(x, -0.007, z, 0.007), 'hierro')
    return [m.objeto('repisa_larga', angulo=35.0)]

def desague():
    """Rejilla de desagüe redonda de hierro fundido (Ø 0,38): aro con chaflán, barras paralelas con una traviesa y
    el pozo negro debajo (un disco fino). La base del aro está en Z = −0,012: se pone 1,2 cm por encima del suelo."""
    escena_nueva()
    m = Malla(['hierro', 'hueco'])
    m.poner(cilindro((0.0, 0.0, -0.0113), (0.0, 0.0, -0.0101), 0.16, 24), 'hueco')
    m.poner(revolver_cerrado([(0.152, -0.012), (0.19, -0.012), (0.19, 0.003), (0.184, 0.008), (0.158, 0.008),
                              (0.152, 0.004)], 32), 'hierro')
    for k in range(-3, 4):
        y = k * 0.042
        L = math.sqrt(max(0.0, 0.156 ** 2 - y ** 2))
        m.poner(caja(-L, L, y - 0.008, y + 0.008, -0.012, 0.006, 0.002), 'hierro')
    m.poner(caja(-0.009, 0.009, -0.156, 0.156, -0.012, 0.0062, 0.002), 'hierro')
    return [m.objeto('desague', angulo=55.0)]

def _piedra_bloque(x0, x1, y0, y1, z0, z1, rnd, irreg=0.012):
    """Sillar labrado a mano: caja biselada con las caras algo irregulares."""
    t = caja(x0, x1, y0, y1, z0, z1, 0.014, 2)
    for v in t.verts:
        v.co.x += rnd.uniform(-irreg, irreg) * 0.5
        v.co.z += rnd.uniform(-irreg, irreg) * 0.5
        if v.co.y < (y0 + y1) / 2:
            v.co.y += rnd.uniform(-irreg, irreg)
    return t

def boca_pasadizo():
    """Boca del pasadizo en la galería de servicio: jambas de sillares alternos (largo y corto), dintel de una pieza
    con el canto desconchado, umbral gastado y la oscuridad del hueco detrás. Hueco de 1,0 × 2,05. Origen en la
    cara de la pared, en el suelo, en el centro; sale hacia −Y."""
    escena_nueva()
    m = Malla(['piedra', 'hueco'])
    rnd = random.Random(53)
    m.poner(caja(-0.53, 0.53, -0.006, -0.004, 0.0, 2.08), 'hueco')
    alturas = [0.06, 0.47, 0.88, 1.27, 1.67, 2.05]
    for sx in (-1, 1):
        for k in range(5):
            z0, z1 = alturas[k] + 0.006, alturas[k + 1] - 0.006
            ancho = 0.3 if (k + (0 if sx < 0 else 1)) % 2 == 0 else 0.22
            x0, x1 = 0.5, 0.5 + ancho
            if sx < 0:
                x0, x1 = -x1, -x0
            m.poner(_piedra_bloque(x0, x1, -0.13, 0.02, z0, z1, rnd), 'piedra')
    din = _piedra_bloque(-0.78, 0.78, -0.15, 0.02, 2.056, 2.3, rnd, 0.01)
    for v in din.verts:
        if v.co.z < 2.07 and v.co.y < -0.1 and abs(v.co.x) < 0.3:
            v.co.y += 0.02
            v.co.z += 0.015
    m.poner(din, 'piedra')
    um = caja(-0.56, 0.56, -0.32, 0.02, 0.0, 0.06, 0.012, 2)
    for v in um.verts:
        if v.co.z > 0.05 and abs(v.co.x) < 0.3:
            v.co.z -= 0.012 * (1.0 - abs(v.co.x) / 0.3)
    m.poner(um, 'piedra')
    return [m.objeto('boca_pasadizo', angulo=30.0)]

def conducto_ropa():
    """Boca del conducto de la ropa: marco moldurado de madera alrededor del hueco negro (0,64 × 0,66, de Z 0,42 a
    1,08), repisa abajo y la trampilla abierta hacia delante (bisagra abajo, a 75°), sujeta por dos tirantes, con su
    tirador de latón. Origen en la cara de la pared, en el suelo; sale hacia −Y."""
    escena_nueva()
    m = Malla(['madera', 'hueco', 'laton'])
    x0, x1, z0, z1 = -0.32, 0.32, 0.42, 1.08
    m.poner(caja(x0 - 0.01, x1 + 0.01, -0.006, -0.003, z0 - 0.01, z1 + 0.01), 'hueco')
    w = 0.085
    for (a, b, c, d) in ((x0 - w, x0, z0 - w, z1 + w), (x1, x1 + w, z0 - w, z1 + w), (x0, x1, z1, z1 + w)):
        m.poner(caja(a, b, -0.03, 0.0, c, d, 0.006, 2), 'madera')
    m.poner(caja(x0 - w - 0.02, x1 + w + 0.02, -0.07, 0.0, z0 - 0.045, z0, 0.008, 2), 'madera')
    m.poner(caja(x0 - w, x1 + w, -0.03, 0.0, z0 - w - 0.02, z0 - 0.045, 0.006, 2), 'madera')
    m.poner(caja(x0 - w - 0.015, x1 + w + 0.015, -0.045, 0.0, z1 + w, z1 + w + 0.035, 0.006, 2), 'madera')
    ang = math.radians(75.0)
    piv = Vector((0.0, -0.075, z0))
    rot = Matrix.Rotation(ang, 4, 'X')
    puerta = caja(x0 + 0.01, x1 - 0.01, -0.03, 0.0, 0.0, z1 - z0 - 0.01, 0.006, 2)
    mover(puerta, Matrix.Translation(piv) @ rot)
    m.poner(puerta, 'madera')
    tir = cilindro((0.0, -0.035, (z1 - z0) - 0.07), (0.0, -0.06, (z1 - z0) - 0.07), 0.012, 10)
    mover(tir, Matrix.Translation(piv) @ rot)
    m.poner(tir, 'laton')
    for sx in (-1, 1):
        g = cilindro((sx * 0.22 - 0.05, -0.075, z0), (sx * 0.22 + 0.05, -0.075, z0), 0.011, 10)
        m.poner(g, 'laton')
        arriba = Vector((sx * (x1 + 0.02), -0.03, z0 + 0.42))
        punta = Matrix.Translation(piv) @ rot @ Vector((sx * (x1 - 0.03), -0.03, (z1 - z0) - 0.03))
        m.poner(cilindro(arriba, punta, 0.004, 6), 'laton')
        m.poner(remache(arriba.x, arriba.y, arriba.z, 0.01), 'laton')
    return [m.objeto('conducto_ropa', angulo=40.0)]

def montaplatos():
    """Montaplatos empotrado en la pared: jambas y travesaños con cuarterón abajo, cornisa, repisa de servir que sale
    (Z 0,85-0,91), el hueco con su forro, el fondo negro, la caja del montaplatos con las cuerdas y la portezuela de
    guillotina medio subida con su tirador. 1,15 de ancho y 2,3 de alto. Origen en la cara de la pared, en el
    suelo, en el centro; sale hacia −Y."""
    escena_nueva()
    m = Malla(['madera', 'madera_vieja', 'hueco', 'cuerda', 'laton'])
    W, H, P = 0.575, 2.3, -0.12
    ax, z0, z1 = 0.425, 0.91, 1.85
    for sx in (-1, 1):
        m.poner(caja(sx * ax if sx > 0 else -W, W if sx > 0 else -ax, P, 0.0, 0.0, H, 0.006, 2), 'madera')
    m.poner(caja(-ax, ax, P, 0.0, 0.0, 0.85, 0.006, 2), 'madera')
    m.poner(caja(-ax + 0.07, ax - 0.07, P - 0.012, P, 0.12, 0.74, 0.01, 2), 'madera')
    m.poner(caja(-ax, ax, P, 0.0, z1, H, 0.006, 2), 'madera')
    m.poner(caja(-ax + 0.07, ax - 0.07, P - 0.01, P, z1 + 0.08, H - 0.1, 0.008, 2), 'madera')
    m.poner(caja(-W - 0.03, W + 0.03, P - 0.05, 0.0, H - 0.06, H, 0.008, 2), 'madera')
    m.poner(caja(-W - 0.015, W + 0.015, P - 0.025, 0.0, H - 0.1, H - 0.06, 0.005, 1), 'madera')
    m.poner(caja(-W - 0.02, W + 0.02, -0.36, 0.0, 0.85, z0, 0.012, 2), 'madera')
    m.poner(caja(-ax, ax, -0.012, -0.004, z0, z1), 'hueco')
    for sx in (-1, 1):
        m.poner(caja(sx * ax - 0.012 if sx > 0 else -ax, sx * ax if sx > 0 else -ax + 0.012, P, -0.004, z0, z1), 'madera_vieja')
    m.poner(caja(-ax, ax, P, -0.004, z1 - 0.012, z1), 'madera_vieja')
    m.poner(caja(-ax + 0.02, ax - 0.02, -0.07, -0.012, 1.4, 1.42, 0.003), 'madera_vieja')
    for sx in (-1, 1):
        m.poner(caja(sx * (ax - 0.02) - 0.01 if sx > 0 else -(ax - 0.02), sx * (ax - 0.02) if sx > 0 else -(ax - 0.02) + 0.01, -0.07, -0.012, z0, 1.42), 'madera_vieja')
        m.poner(cilindro((sx * 0.32, -0.045, 1.42), (sx * 0.32, -0.045, z1), 0.008, 6), 'cuerda')
    m.poner(caja(-ax + 0.005, ax - 0.005, -0.1, -0.085, 1.36, z1 - 0.005, 0.004, 2), 'madera_vieja')
    m.poner(caja(-ax + 0.06, ax - 0.06, -0.106, -0.1, 1.42, z1 - 0.06, 0.003), 'madera_vieja')
    m.poner(cilindro((0.0, -0.1, 1.39), (0.0, -0.125, 1.39), 0.011, 10), 'laton')
    return [m.objeto('montaplatos', angulo=30.0)]

def varilla(puntos, r, n=8, radios=None):
    """Varilla maciza que sigue la línea `puntos` (radio r, o radios[i] en cada punto), con tapas; marco por
    transporte paralelo."""
    t = bmesh.new()
    pts = [Vector(p) for p in puntos]
    nm = len(pts)
    tang = []
    for i in range(nm):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, nm - 1)]
        tang.append((b - a).normalized())
    nrm = tang[0].orthogonal().normalized()
    anillos = []
    for i in range(nm):
        if i > 0:
            nrm = (tang[i - 1].rotation_difference(tang[i]) @ nrm).normalized()
        bi = tang[i].cross(nrm).normalized()
        rr = radios[i] if radios else r
        anillos.append([t.verts.new(pts[i] + (nrm * math.cos(2 * math.pi * k / n) + bi * math.sin(2 * math.pi * k / n)) * rr)
                        for k in range(n)])
    for i in range(nm - 1):
        A, B = anillos[i], anillos[i + 1]
        for k in range(n):
            k2 = (k + 1) % n
            t.faces.new((A[k], A[k2], B[k2], B[k]))
    t.faces.new(anillos[0][::-1])
    t.faces.new(anillos[-1])
    return t

def toro(c, R, r, eje='Y', n=20, m=8):
    """Anillo (toro) de radio R y grueso r alrededor del eje dado, centrado en c."""
    t = bmesh.new()
    bmesh.ops.create_circle(t, cap_ends=False, radius=1.0, segments=4)
    t.free()
    t = bmesh.new()
    anillos = []
    for i in range(n):
        a = 2 * math.pi * i / n
        centro = Vector((R * math.cos(a), R * math.sin(a), 0.0))
        rad = Vector((math.cos(a), math.sin(a), 0.0))
        an = []
        for k in range(m):
            b = 2 * math.pi * k / m
            an.append(t.verts.new(centro + rad * (r * math.cos(b)) + Vector((0, 0, r * math.sin(b)))))
        anillos.append(an)
    for i in range(n):
        A, B = anillos[i], anillos[(i + 1) % n]
        for k in range(m):
            k2 = (k + 1) % m
            t.faces.new((A[k], B[k], B[k2], A[k2]))
    if eje == 'Y':
        mover(t, Matrix.Rotation(math.radians(90), 4, 'X'))
    elif eje == 'X':
        mover(t, Matrix.Rotation(math.radians(90), 4, 'Y'))
    mover(t, Matrix.Translation(Vector(c)))
    return t

def gancho_s():
    """Gancho de carnicero en S: ojal arriba (el origen, donde acaba la varilla), caña y el gancho con la punta
    afilada; lo más bajo del gancho queda a 0,12-0,13 m. En el plano XZ."""
    escena_nueva()
    m = Malla(['hierro'])
    m.poner(toro((0.0, 0.0, 0.0), 0.02, 0.006, 'Y', 16, 6), 'hierro')
    pts = [(0.0, 0.0, -0.024), (0.0, 0.0, -0.09)]
    for k in range(1, 15):
        a = math.radians(180 + 210 * k / 14)
        pts.append((0.035 + 0.035 * math.cos(a), 0.0, -0.09 + 0.035 * math.sin(a)))
    a = math.radians(30)
    tg = Vector((-math.sin(a), 0.0, math.cos(a)))
    fin = Vector(pts[-1]) + tg * 0.03
    pts.append(tuple(fin))
    radios = [0.007] * (len(pts) - 1) + [0.0008]
    m.poner(varilla(pts, 0.007, 8, radios), 'hierro')
    return [m.objeto('gancho_s', angulo=40.0)]

def bulto_envuelto():
    """Cuerpo envuelto en plástico (1,75 m a lo largo de Z: la cabeza abajo, en −Z, los pies arriba) con tres
    vueltas de cuerda y el lazo de los tobillos para colgarlo. Centro en el origen; ancho en X, grueso en Y."""
    escena_nueva()
    m = Malla(['plastico', 'cuerda'])
    rnd = random.Random(61)
    sec = [(-0.875, 0.02, 0.02), (-0.86, 0.06, 0.06), (-0.8, 0.095, 0.1), (-0.7, 0.1, 0.105), (-0.62, 0.085, 0.09),
           (-0.56, 0.12, 0.1), (-0.5, 0.22, 0.12), (-0.38, 0.215, 0.13), (-0.2, 0.2, 0.125), (-0.08, 0.18, 0.115),
           (0.05, 0.19, 0.12), (0.2, 0.175, 0.11), (0.35, 0.155, 0.1), (0.5, 0.125, 0.085), (0.62, 0.11, 0.075),
           (0.75, 0.085, 0.065), (0.84, 0.07, 0.06), (0.87, 0.04, 0.04), (0.875, 0.015, 0.015)]
    n = 18
    t = bmesh.new()
    anillos = []
    for (z, hw, hd) in sec:
        an = []
        for k in range(n):
            a = 2 * math.pi * k / n
            ruido = 1.0 + rnd.uniform(-0.05, 0.05) if 0.02 < hw else 1.0
            an.append(t.verts.new((hw * math.cos(a) * ruido, hd * math.sin(a) * ruido, z + rnd.uniform(-0.006, 0.006))))
        anillos.append(an)
    for i in range(len(anillos) - 1):
        A, B = anillos[i], anillos[i + 1]
        for k in range(n):
            k2 = (k + 1) % n
            t.faces.new((A[k], A[k2], B[k2], B[k]))
    t.faces.new(anillos[0][::-1])
    t.faces.new(anillos[-1])
    m.poner(t, 'plastico')
    def medida(z):
        for i in range(len(sec) - 1):
            if sec[i][0] <= z <= sec[i + 1][0]:
                u = (z - sec[i][0]) / (sec[i + 1][0] - sec[i][0])
                return (sec[i][1] + (sec[i + 1][1] - sec[i][1]) * u, sec[i][2] + (sec[i + 1][2] - sec[i][2]) * u)
        return (0.1, 0.1)
    for z in (-0.56, -0.0875, 0.4375, 0.78):
        hw, hd = medida(z)
        pts = [(math.cos(2 * math.pi * k / 24) * (hw * 1.06 + 0.006), math.sin(2 * math.pi * k / 24) * (hd * 1.06 + 0.006), z)
               for k in range(25)]
        m.poner(varilla(pts, 0.008, 6), 'cuerda')
        m.poner(remache(0.0, -(hd * 1.06 + 0.012), z, 0.018), 'cuerda')
    lazo = [(0.0, 0.0, 0.78), (0.0, 0.03, 0.83), (0.0, 0.025, 0.87), (0.0, 0.0, 0.9)]
    for k in range(1, 9):
        a = math.radians(-90 + 360 * k / 8)
        lazo.append((0.0, 0.025 * math.cos(a), 0.9 + 0.025 + 0.025 * math.sin(a)))
    m.poner(varilla(lazo, 0.007, 6), 'cuerda')
    return [m.objeto('bulto_envuelto', angulo=40.0)]

# ---------------------------------------------------------------- fachada: veranda y balcón
def columna_veranda():
    """Columna torneada de la veranda (3,19 m, de la tarima al ábaco): plinto con chaflán, basa con toro y escocia,
    fuste con éntasis (Ø 0,26 → 0,22) con dos anillos de cuentas (a 0,98 y 2,18), collarino, equino y ábaco de
    0,34. Origen abajo, en el centro."""
    escena_nueva()
    m = Malla(['piedra'])
    m.poner(caja(-0.18, 0.18, -0.18, 0.18, 0.0, 0.27, 0.014, 2), 'piedra')
    m.poner(caja(-0.165, 0.165, -0.165, 0.165, 0.27, 0.3, 0.008, 1), 'piedra')
    def r_fuste(z):
        u = (z - 0.42) / 2.46
        return 0.13 - 0.02 * max(0.0, u) ** 1.5
    perfil = [(0.15, 0.3), (0.158, 0.312), (0.156, 0.332), (0.142, 0.344), (0.134, 0.358), (0.142, 0.372), (0.138, 0.392), (0.13, 0.42)]
    for z in (0.6, 0.8):
        perfil.append((r_fuste(z), z))
    for zr in (0.98, 2.18):
        r = r_fuste(zr)
        perfil += [(r, zr - 0.07), (r + 0.012, zr - 0.058), (r + 0.012, zr - 0.046), (0.156, zr - 0.028), (0.16, zr),
                   (0.156, zr + 0.028), (r + 0.012, zr + 0.046), (r + 0.012, zr + 0.058), (r, zr + 0.07)]
        if zr < 1.0:
            for z in (1.2, 1.5, 1.8, 2.0):
                perfil.append((r_fuste(z), z))
    for z in (2.4, 2.6, 2.86):
        perfil.append((r_fuste(z), z))
    perfil += [(0.124, 2.88), (0.126, 2.9), (0.124, 2.92), (0.112, 2.932), (0.118, 2.95), (0.15, 2.995), (0.185, 3.035),
               (0.2, 3.055), (0.2, 3.07)]
    m.poner(torno(perfil, 20), 'piedra')
    m.poner(caja(-0.17, 0.17, -0.17, 0.17, 3.07, 3.19, 0.01, 2), 'piedra')
    return [m.objeto('columna_veranda', angulo=20.0)]

def mensula_veranda():
    """Ménsula calada entre la columna y la viga (lado +X): pata contra el fuste, brazo bajo la viga, la curva que
    los une, un aro en medio y un pinjante abajo. Origen en el eje de la columna a la altura de la cara de abajo de
    la viga; en el plano XZ, 4 cm de grueso."""
    escena_nueva()
    m = Malla(['piedra'])
    m.poner(caja(0.118, 0.152, -0.02, 0.02, -0.62, -0.27, 0.004), 'piedra')
    m.poner(caja(0.17, 0.62, -0.02, 0.02, -0.04, 0.0, 0.004), 'piedra')
    curva = []
    for k in range(13):
        t = math.radians(90.0 * k / 12)
        curva.append((0.62 - 0.49 * math.cos(t), 0.0, -0.62 + 0.6 * math.sin(t)))
    m.poner(varilla(curva, 0.019, 6), 'piedra')
    m.poner(toro((0.235, 0.0, -0.115), 0.052, 0.013, 'Y', 18, 6), 'piedra')
    gota = torno([(0.0005, -0.72), (0.012, -0.71), (0.022, -0.68), (0.018, -0.65), (0.024, -0.63), (0.02, -0.62)], 10)
    mover(gota, Matrix.Translation((0.135, 0.0, 0.0)))
    m.poner(gota, 'piedra')
    return [m.objeto('mensula_veranda', angulo=30.0)]

def husillos_mod():
    """Friso de husillos de 1 m (a lo largo de X): larguero de abajo y de arriba y siete husillos torneados; 0,42 de
    alto. Origen abajo, al principio del tramo, centrado en Y."""
    escena_nueva()
    m = Malla(['piedra'])
    m.poner(caja(0.0, 1.0, -0.025, 0.025, 0.0, 0.035, 0.004), 'piedra')
    m.poner(caja(0.0, 1.0, -0.03, 0.03, 0.385, 0.42, 0.004), 'piedra')
    perfil = [(0.012, 0.035), (0.016, 0.06), (0.011, 0.09), (0.019, 0.16), (0.02, 0.21), (0.019, 0.26), (0.011, 0.33),
              (0.016, 0.36), (0.012, 0.385)]
    for k in range(7):
        h = torno(perfil, 8)
        mover(h, Matrix.Translation(((k + 0.5) / 7.0, 0.0, 0.0)))
        m.poner(h, 'piedra')
    return [m.objeto('husillos_mod', angulo=30.0)]

def viga_veranda():
    """Viga de la veranda de 1 m (a lo largo de X): 20 × 24 cm con junquillo abajo y tapajuntas arriba, centrada
    en Y; origen en la cara de abajo."""
    escena_nueva()
    m = Malla(['piedra'])
    pts = [(-0.1, 0.0), (0.1, 0.0), (0.1, 0.018), (0.112, 0.03), (0.112, 0.048), (0.1, 0.06), (0.1, 0.2), (0.118, 0.212),
           (0.118, 0.24), (-0.118, 0.24), (-0.118, 0.212), (-0.1, 0.2), (-0.1, 0.06), (-0.112, 0.048), (-0.112, 0.03),
           (-0.1, 0.018)]
    m.poner(extruir(pts, 1.0), 'piedra')
    return [m.objeto('viga_veranda', angulo=30.0)]

def balaustrada_mod():
    """Tramo de barandilla de 1 m (a lo largo de X): larguero de abajo (0,22-0,28), seis balaustres torneados y el
    pasamanos (0,915-0,985), centrado en Y. Origen en el suelo, al principio del tramo."""
    escena_nueva()
    m = Malla(['piedra'])
    m.poner(caja(0.0, 1.0, -0.04, 0.04, 0.22, 0.28, 0.006, 2), 'piedra')
    pas = unir([(-0.05, 0.0), (0.05, 0.0), (0.05, 0.03)], arco(0.03, 0.04, 0.02, 0, 90, 4), [(0.0, 0.07)],
               arco(-0.03, 0.04, 0.02, 90, 180, 4), [(-0.05, 0.03)])
    t = extruir(pas, 1.0)
    mover(t, Matrix.Translation((0.0, 0.0, 0.915)))
    m.poner(t, 'piedra')
    perfil = [(0.026, 0.28), (0.03, 0.295), (0.022, 0.32), (0.02, 0.37), (0.03, 0.46), (0.038, 0.55), (0.04, 0.61),
              (0.034, 0.68), (0.022, 0.75), (0.017, 0.82), (0.022, 0.86), (0.03, 0.885), (0.028, 0.915)]
    for k in range(6):
        b = torno(perfil, 10)
        mover(b, Matrix.Translation(((k + 0.5) / 6.0, 0.0, 0.0)))
        m.poner(b, 'piedra')
    return [m.objeto('balaustrada_mod', angulo=30.0)]

def escalon_piedra():
    """Escalón de piedra de 1 m (X de −0,5 a 0,5), 0,4 de huella (sale hacia −Y) y 0,06 de alto, con el canto de
    delante redondeado y gastado en el centro. Origen detrás, abajo, en el centro."""
    escena_nueva()
    m = Malla(['piedra'])
    t = caja(-0.5, 0.5, -0.4, 0.0, 0.0, 0.06, 0.012, 3)
    for v in t.verts:
        if v.co.z > 0.05 and abs(v.co.x) < 0.3:
            v.co.z -= 0.006 * (1.0 - abs(v.co.x) / 0.3)
    m.poner(t, 'piedra')
    return [m.objeto('escalon_piedra', angulo=25.0)]

def canalon():
    """Tabla de alero moldurada con el canalón de media caña por delante, 1 m a lo largo de X. Origen arriba en la
    cara de atrás de la tabla; sale hacia −Y."""
    escena_nueva()
    m = Malla(['piedra', 'metal'])
    tabla = [(0.0, 0.0), (0.03, 0.0), (0.03, -0.17), (0.04, -0.18), (0.04, -0.2), (0.03, -0.21), (0.03, -0.22), (0.0, -0.22)]
    m.poner(extruir(tabla, 1.0), 'piedra')
    cx, cz = 0.03 + 0.068, -0.045
    pts = []
    for k in range(13):
        a = math.radians(180 + 180 * k / 12)
        pts.append((cx + 0.068 * math.cos(a), cz + 0.068 * math.sin(a)))
    pts.append((cx + 0.075, cz + 0.006))
    pts.append((cx + 0.075, cz + 0.014))
    pts.append((cx + 0.062, cz + 0.014))
    for k in range(12, -1, -1):
        a = math.radians(180 + 180 * k / 12)
        pts.append((cx + 0.064 * math.cos(a), cz + 0.064 * math.sin(a)))
    m.poner(extruir(pts, 1.0), 'metal')
    return [m.objeto('canalon', angulo=30.0)]

def abrazadera_canalon():
    """Gancho del canalón: pletina que sale de la tabla de alero y abraza la media caña por debajo."""
    escena_nueva()
    m = Malla(['metal'])
    cx, cz = 0.03 + 0.068, -0.045
    pts = [(0.0, -0.012, 0.0 - 0.01), (0.0, -0.035, -0.01)]
    for k in range(13):
        a = math.radians(180 + 180 * k / 12)
        pts.append((0.0, -(cx + 0.071 * math.cos(a)), cz + 0.071 * math.sin(a)))
    pts.append((0.0, -(cx + 0.075), cz + 0.02))
    m.poner(varilla(pts, 0.005, 4), 'metal')
    return [m.objeto('abrazadera_canalon', angulo=40.0)]

def perfil_extruido_x(pts_yz, x0, x1):
    """Prisma de perfil [(y, z), …] (cerrado) de x0 a x1."""
    t = bmesh.new()
    A = [t.verts.new((x0, y, z)) for (y, z) in pts_yz]
    B = [t.verts.new((x1, y, z)) for (y, z) in pts_yz]
    n = len(pts_yz)
    for i in range(n):
        j = (i + 1) % n
        t.faces.new((A[i], A[j], B[j], B[i]))
    t.faces.new(A[::-1])
    t.faces.new(B)
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    return t

def mensula_balcon():
    """Ménsula de piedra bajo el balcón volado: canecillo de 0,7 de vuelo y 0,5 de alto con la cara de delante en
    curva, una voluta arriba y un taco abajo; 0,14 de ancho. Origen arriba atrás (en la cara de abajo del balcón);
    sale hacia −Y."""
    escena_nueva()
    m = Malla(['piedra'])
    pts = [(0.0, 0.0), (-0.7, 0.0), (-0.7, -0.07)]
    for k in range(1, 12):
        t = math.radians(90.0 * k / 11)
        pts.append((-(0.13 + 0.57 * math.cos(t)), -0.07 - 0.41 * math.sin(t)))
    pts += [(-0.13, -0.5), (0.0, -0.5)]
    m.poner(perfil_extruido_x(pts, -0.07, 0.07), 'piedra')
    m.poner(cilindro((-0.075, -0.62, -0.11), (0.075, -0.62, -0.11), 0.055, 14), 'piedra')
    m.poner(cilindro((-0.078, -0.62, -0.11), (0.078, -0.62, -0.11), 0.03, 12), 'piedra')
    m.poner(caja(-0.075, 0.075, -0.2, 0.0, -0.56, -0.5, 0.008), 'piedra')
    return [m.objeto('mensula_balcon', angulo=30.0)]

def arco_calado():
    """Arco rebajado de la arquería del balcón para un vano de 2,7 m: rosca moldurada (12 × 12 cm, flecha 0,38) y
    los husillos que suben del arco hasta 0,5. Origen en el centro del vano a la altura del arranque; en el plano
    XZ (grueso en Y)."""
    escena_nueva()
    m = Malla(['piedra'])
    semi, flecha = 1.35, 0.38
    curva = []
    for k in range(25):
        t = math.pi * k / 24
        curva.append((-math.cos(t) * semi, 0.0, math.sin(t) * flecha))
    seccion = [(-0.06, -0.06), (0.06, -0.06), (0.06, 0.04), (0.045, 0.06), (-0.045, 0.06), (-0.06, 0.04)]
    t = bmesh.new()
    anillos = []
    for i, (x, _, z) in enumerate(curva):
        a = curva[max(i - 1, 0)]
        b = curva[min(i + 1, len(curva) - 1)]
        tg = Vector((b[0] - a[0], 0.0, b[2] - a[2])).normalized()
        nr = Vector((-tg.z, 0.0, tg.x))
        anillos.append([t.verts.new((x + nr.x * v, u, z + nr.z * v)) for (u, v) in seccion])
    for i in range(len(anillos) - 1):
        A, B = anillos[i], anillos[i + 1]
        for k in range(len(seccion)):
            k2 = (k + 1) % len(seccion)
            t.faces.new((A[k], A[k2], B[k2], B[k]))
    t.faces.new(anillos[0][::-1])
    t.faces.new(anillos[-1])
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    m.poner(t, 'piedra')
    nh = int(2 * semi / 0.13)
    for j in range(nh):
        x = -semi + 2 * semi * (j + 0.5) / nh
        ay = math.sin(math.acos(max(-1.0, min(1.0, x / semi)))) * flecha + 0.05
        if 0.5 - ay > 0.06:
            m.poner(cilindro((x, 0.0, ay), (x, 0.0, 0.5), 0.016, 6), 'piedra')
    return [m.objeto('arco_calado', angulo=30.0)]

def ventana_palladiana():
    """Ventana palladiana del cuerpo saliente: la central de medio punto (1,5 × 2,2 + arco de 0,75) con su rosca de
    dovelas y la clave, dos ventanas estrechas a los lados (0,65 × 1,87) con su guardapolvo, cuatro pilastras, los
    marcos, los parteluces y el alféizar corrido de 3,9 m. Origen en el centro, a la altura de abajo de la ventana
    central, en la cara del muro; sale hacia −Y."""
    escena_nueva()
    m = Malla(['piedra', 'cristal', 'marco'])
    hv = 2.2
    m.poner(caja(-0.75, 0.75, -0.025, -0.02, 0.0, hv), 'cristal')
    semi = []
    for k in range(25):
        a = math.pi * k / 24
        semi.append((0.75 * math.cos(a), 0.75 * math.sin(a)))
    t = bmesh.new()
    fa = [t.verts.new((x, -0.02, hv + z)) for (x, z) in semi]
    fb = [t.verts.new((x, -0.025, hv + z)) for (x, z) in semi]
    t.faces.new(fb)
    t.faces.new(fa[::-1])
    for i in range(len(semi) - 1):
        t.faces.new((fa[i], fa[i + 1], fb[i + 1], fb[i]))
    t.faces.new((fa[-1], fa[0], fb[0], fb[-1]))
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    m.poner(t, 'cristal')
    # marcos de la ventana central
    for x in (-0.755, 0.755):
        m.poner(caja(x - 0.03, x + 0.03, -0.07, 0.0, 0.0, hv, 0.004), 'marco')
    m.poner(caja(-0.02, 0.02, -0.06, -0.025, 0.0, hv + 0.72, 0.003), 'marco')
    for z in (hv * 0.55, hv):
        m.poner(caja(-0.75, 0.75, -0.06, -0.025, z - 0.022, z + 0.022, 0.003), 'marco')
    # rosca del arco (dovelas) y clave
    for k in range(13):
        a0 = math.pi * k / 13
        a1 = math.pi * (k + 1) / 13
        t = bmesh.new()
        vs = []
        for (r, y) in ((0.77, -0.0), (0.93, -0.0), (0.93, -0.12), (0.77, -0.12)):
            pass
        pts = []
        for (a, r) in ((a0 + 0.006, 0.77), (a0 + 0.006, 0.93), (a1 - 0.006, 0.93), (a1 - 0.006, 0.77)):
            pts.append((r * math.cos(a), hv + r * math.sin(a)))
        A = [t.verts.new((x, 0.0, z)) for (x, z) in pts]
        B = [t.verts.new((x, -0.12, z)) for (x, z) in pts]
        t.faces.new(A[::-1])
        t.faces.new(B)
        for i in range(4):
            j = (i + 1) % 4
            t.faces.new((A[i], A[j], B[j], B[i]))
        bmesh.ops.recalc_face_normals(t, faces=t.faces)
        if k != 6:
            m.poner(t, 'piedra')
    m.poner(caja(-0.11, 0.11, -0.14, 0.0, hv + 0.72, hv + 1.04, 0.01, 1), 'piedra')
    # ventanas de los lados
    for s in (-1, 1):
        vx = s * 1.55
        m.poner(caja(vx - 0.325, vx + 0.325, -0.025, -0.02, 0.0, hv * 0.85), 'cristal')
        for x in (vx - 0.33, vx + 0.33):
            m.poner(caja(x - 0.025, x + 0.025, -0.06, 0.0, 0.0, hv * 0.85, 0.003), 'marco')
        m.poner(caja(vx - 0.325, vx + 0.325, -0.06, -0.025, hv * 0.5 - 0.02, hv * 0.5 + 0.02, 0.003), 'marco')
        m.poner(caja(vx - 0.475, vx + 0.475, -0.18, 0.0, hv * 0.85, hv * 0.85 + 0.14, 0.012, 2), 'piedra')
        m.poner(caja(vx - 0.42, vx + 0.42, -0.12, 0.0, hv * 0.85 - 0.03, hv * 0.85, 0.006), 'piedra')
    # pilastras con su basa y su capitel
    for x in (-1.96, -0.83, 0.83, 1.96):
        m.poner(caja(x - 0.07, x + 0.07, -0.11, 0.0, -0.1, hv + 0.2, 0.008), 'piedra')
        m.poner(caja(x - 0.085, x + 0.085, -0.13, 0.0, -0.1, 0.02, 0.006), 'piedra')
        m.poner(caja(x - 0.09, x + 0.09, -0.14, 0.0, hv + 0.12, hv + 0.2, 0.008), 'piedra')
    # alféizar corrido con goterón
    m.poner(caja(-1.95, 1.95, -0.24, 0.0, -0.14, -0.04, 0.012, 2), 'piedra')
    m.poner(caja(-1.85, 1.85, -0.12, 0.0, -0.2, -0.14, 0.006), 'piedra')
    return [m.objeto('ventana_palladiana', angulo=10.0)]

def tablero_hastial():
    """Tablero de alero del gran hastial (8,32 m a lo largo de X, 0,4 de alto, 7 cm de grueso): canto de arriba con
    listón y el de abajo calado en arcos de 0,52 m. Origen en la punta de arriba del principio; cuelga hacia −Z,
    grueso hacia −Y."""
    escena_nueva()
    m = Malla(['piedra'])
    L, H, paso = 8.32, 0.4, 0.52
    n = int(L / paso)
    abajo = []
    for k in range(n):
        x0 = k * paso
        for j in range(9):
            u = j / 8
            abajo.append((x0 + paso * u, -H + 0.13 * math.sin(math.pi * u)))
    abajo.append((L, -H))
    pts = [(0.0, 0.0), (L, 0.0)] + list(reversed(abajo))
    t = bmesh.new()
    A = [t.verts.new((x, 0.0, z)) for (x, z) in pts]
    B = [t.verts.new((x, -0.07, z)) for (x, z) in pts]
    t.faces.new(A[::-1])
    t.faces.new(B)
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        t.faces.new((A[i], A[j], B[j], B[i]))
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    m.poner(t, 'piedra')
    m.poner(caja(0.0, L, -0.1, 0.012, -0.06, 0.0, 0.008, 2), 'piedra')
    for k in range(1, n):
        m.poner(remache(k * paso, -0.075, -0.3, 0.02), 'piedra')
    return [m.objeto('tablero_hastial', angulo=25.0)]

def pinjante():
    """Pinjante torneado (0,28 m) que cuelga de los arcos del tablero de alero; origen arriba."""
    escena_nueva()
    m = Malla(['piedra'])
    m.poner(torno([(0.0005, -0.28), (0.012, -0.27), (0.03, -0.235), (0.042, -0.19), (0.04, -0.15), (0.026, -0.12),
                   (0.032, -0.09), (0.026, -0.07), (0.045, -0.04), (0.04, -0.01), (0.03, 0.0)], 10), 'piedra')
    return [m.objeto('pinjante', angulo=40.0)]

def ventana_atico():
    """Ventana del ático en el hastial (1,0 × 1,5) con parteluz, jambas de piedra, alféizar con goterón y dintel
    moldurado. Origen abajo en el centro del vidrio, en la cara del muro; sale hacia −Y."""
    escena_nueva()
    m = Malla(['piedra', 'cristal', 'marco'])
    m.poner(caja(-0.5, 0.5, -0.035, -0.03, 0.0, 1.5), 'cristal')
    m.poner(caja(-0.02, 0.02, -0.065, -0.035, 0.0, 1.5, 0.003), 'marco')
    m.poner(caja(-0.5, 0.5, -0.065, -0.035, 0.98, 1.02, 0.003), 'marco')
    for x in (-0.505, 0.505):
        m.poner(caja(x - 0.03, x + 0.03, -0.07, 0.0, 0.0, 1.5, 0.004), 'marco')
    for s in (-1, 1):
        m.poner(caja(s * 0.57 - 0.065, s * 0.57 + 0.065, -0.1, 0.0, -0.1, 1.6, 0.01, 2), 'piedra')
    m.poner(caja(-0.675, 0.675, -0.19, 0.0, -0.1, 0.0, 0.012, 2), 'piedra')
    m.poner(caja(-0.6, 0.6, -0.1, 0.0, -0.15, -0.1, 0.006), 'piedra')
    m.poner(caja(-0.7, 0.7, -0.15, 0.0, 1.54, 1.7, 0.014, 2), 'piedra')
    m.poner(caja(-0.74, 0.74, -0.18, 0.0, 1.7, 1.74, 0.008), 'piedra')
    return [m.objeto('ventana_atico', angulo=15.0)]

def cercha_hastial():
    """Cercha decorativa del vértice del hastial: pendolón de 0,16 (de 0 a −1,8), tirante de 1,9 a −1,65 con los
    extremos tallados, dos jabalcones curvos y el pinjante de abajo (hasta −2,15). Origen en el vértice; en el
    plano XZ, 12 cm de grueso hacia −Y."""
    escena_nueva()
    m = Malla(['piedra'])
    m.poner(caja(-0.08, 0.08, -0.12, 0.0, -1.8, 0.0, 0.01, 2), 'piedra')
    m.poner(caja(-0.95, 0.95, -0.11, -0.01, -1.72, -1.58, 0.01, 2), 'piedra')
    for s in (-1, 1):
        m.poner(caja(s * 0.95 - 0.04, s * 0.95 + 0.04, -0.12, 0.0, -1.76, -1.54, 0.01, 2), 'piedra')
        curva = []
        for k in range(9):
            t = math.radians(90.0 * k / 8)
            curva.append((s * (0.5 - 0.42 * math.sin(t)), -0.06, -0.75 - 0.83 * math.cos(t)))
        m.poner(varilla(curva, 0.032, 6), 'piedra')
    m.poner(torno([(0.0005, -2.15), (0.02, -2.13), (0.05, -2.07), (0.07, -2.0), (0.06, -1.93), (0.04, -1.88),
                   (0.07, -1.83), (0.08, -1.8)], 12), 'piedra')
    return [m.objeto('cercha_hastial', angulo=25.0)]

def remate_hastial():
    """Remate torneado sobre el vértice del hastial: dado, bola, cuello y aguja (1,0 m). Origen abajo en el centro."""
    escena_nueva()
    m = Malla(['piedra', 'metal'])
    m.poner(caja(-0.1, 0.1, -0.1, 0.1, 0.0, 0.3, 0.012, 2), 'piedra')
    m.poner(torno([(0.06, 0.3), (0.09, 0.33), (0.11, 0.4), (0.11, 0.46), (0.09, 0.52), (0.05, 0.55), (0.06, 0.6),
                   (0.03, 0.62)], 14), 'piedra')
    m.poner(cilindro((0.0, 0.0, 0.6), (0.0, 0.0, 1.0), 0.012, 8, 0.002), 'metal')
    m.poner(toro((0.0, 0.0, 0.72), 0.03, 0.006, 'Z', 12, 6), 'metal')
    return [m.objeto('remate_hastial', angulo=25.0)]

def mirador_tejado():
    """Mirador cuadrado en lo alto del tejado (3,4 × 3,4 × 2,6): cuerpo, cornisa de abajo y de arriba con
    canecillos, dos ventanas por lado con marco y travesaño, tres pilastras por lado, tejado en pirámide con
    caballetes y remate de hierro. Origen abajo en el centro."""
    escena_nueva()
    m = Malla(['fachada', 'piedra', 'cristal', 'marco', 'tejado', 'metal'])
    L, H = 3.4, 2.6
    m.poner(caja(-L / 2, L / 2, -L / 2, L / 2, 0.0, H), 'fachada')
    m.poner(caja(-L / 2 - 0.15, L / 2 + 0.15, -L / 2 - 0.15, L / 2 + 0.15, -0.025, 0.225, 0.02, 2), 'piedra')
    m.poner(caja(-L / 2 - 0.225, L / 2 + 0.225, -L / 2 - 0.225, L / 2 + 0.225, 2.6, 2.76, 0.02, 2), 'piedra')
    m.poner(caja(-L / 2 - 0.12, L / 2 + 0.12, -L / 2 - 0.12, L / 2 + 0.12, 2.52, 2.6, 0.01, 1), 'piedra')
    for k in range(4):
        rot = Matrix.Rotation(math.radians(90 * k), 4, 'Z')
        piezas = []
        for s in (-0.75, 0.75):
            piezas.append((caja(s - 0.3, s + 0.3, -L / 2 - 0.025, -L / 2 - 0.02, 0.6, 2.1), 'cristal'))
            for x in (s - 0.31, s + 0.31):
                piezas.append((caja(x - 0.025, x + 0.025, -L / 2 - 0.06, -L / 2, 0.58, 2.12, 0.003), 'marco'))
            for z in (0.58, 1.48, 2.1):
                piezas.append((caja(s - 0.31, s + 0.31, -L / 2 - 0.06, -L / 2, z - 0.025, z + 0.025, 0.003), 'marco'))
            piezas.append((caja(s - 0.38, s + 0.38, -L / 2 - 0.12, -L / 2, 0.5, 0.58, 0.008), 'piedra'))
        for s in (-1.55, 0.0, 1.55):
            piezas.append((caja(s - 0.07, s + 0.07, -L / 2 - 0.1, -L / 2, 0.15, 2.45, 0.008), 'piedra'))
        for j in range(7):
            x = -1.5 + 0.5 * j
            piezas.append((caja(x - 0.04, x + 0.04, -L / 2 - 0.2, -L / 2, 2.48, 2.6, 0.006), 'piedra'))
        for (t, mat) in piezas:
            mover(t, rot)
            m.poner(t, mat)
    b = 1.97
    t = bmesh.new()
    vs = [t.verts.new((-b, -b, 2.75)), t.verts.new((b, -b, 2.75)), t.verts.new((b, b, 2.75)), t.verts.new((-b, b, 2.75))]
    ap = t.verts.new((0.0, 0.0, 5.15))
    for i in range(4):
        t.faces.new((vs[i], vs[(i + 1) % 4], ap))
    t.faces.new(vs[::-1])
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    m.poner(t, 'tejado')
    for (x, y) in ((-b, -b), (b, -b), (b, b), (-b, b)):
        m.poner(cilindro((x, y, 2.75), (0.0, 0.0, 5.15), 0.035, 6), 'piedra')
    m.poner(cilindro((0.0, 0.0, 5.1), (0.0, 0.0, 5.32), 0.08, 10), 'metal')
    m.poner(torno([(0.07, 5.32), (0.09, 5.38), (0.07, 5.44), (0.03, 5.46), (0.025, 5.5)], 10), 'metal')
    m.poner(cilindro((0.0, 0.0, 5.5), (0.0, 0.0, 6.05), 0.018, 8, 0.002), 'metal')
    return [m.objeto('mirador_tejado', angulo=20.0)]

# ---------------------------------------------------------------- la puerta principal
def prisma_xy(pts, z0, z1):
    """Prisma vertical de sección [(x, y), …] (cerrada) entre z0 y z1."""
    t = bmesh.new()
    A = [t.verts.new((x, y, z0)) for (x, y) in pts]
    B = [t.verts.new((x, y, z1)) for (x, y) in pts]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        t.faces.new((A[i], A[j], B[j], B[i]))
    t.faces.new(A[::-1])
    t.faces.new(B)
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    return t

def portada_piedra():
    """Portada de piedra de la puerta principal (hueco de 2,1 × 3,2): dos pilastras estriadas sobre su basa con
    capitel, arquitrabe de dos fajas, cornisa volada, frontón partido con la cornisa inclinada y la urna en medio.
    Origen en la cara del muro, en el suelo, en el centro; sale hacia −Y."""
    escena_nueva()
    m = Malla(['piedra'])
    for sx in (-1, 1):
        cx = sx * 1.35
        sec = [(-0.21, 0.11), (0.21, 0.11), (0.21, -0.11)]
        for g in (0.11, 0.0, -0.11):
            for k in range(7):
                a = math.pi * k / 6
                sec.append((g + 0.03 * math.cos(a), -0.11 + 0.024 * math.sin(a)))
        sec.append((-0.21, -0.11))
        t = prisma_xy(sec, 0.45, 3.495)
        mover(t, Matrix.Translation((cx, 0.0, 0.0)))
        m.poner(t, 'piedra')
        for (z0, z1) in ((0.45, 0.66), (3.3, 3.495)):
            m.poner(caja(cx - 0.212, cx + 0.212, -0.113, 0.11, z0, z1, 0.004), 'piedra')
        m.poner(caja(cx - 0.275, cx + 0.275, -0.15, 0.15, 0.0, 0.3, 0.012, 2), 'piedra')
        m.poner(caja(cx - 0.255, cx + 0.255, -0.14, 0.14, 0.3, 0.38, 0.03, 3), 'piedra')
        m.poner(caja(cx - 0.23, cx + 0.23, -0.125, 0.125, 0.38, 0.45, 0.008, 1), 'piedra')
        m.poner(caja(cx - 0.23, cx + 0.23, -0.125, 0.125, 3.495, 3.55, 0.008, 1), 'piedra')
        m.poner(caja(cx - 0.26, cx + 0.26, -0.14, 0.14, 3.55, 3.65, 0.03, 3), 'piedra')
        m.poner(caja(cx - 0.3, cx + 0.3, -0.16, 0.16, 3.65, 3.745, 0.01, 2), 'piedra')
    m.poner(caja(-1.85, 1.85, -0.2, 0.14, 3.745, 3.93, 0.006, 1), 'piedra')
    m.poner(caja(-1.85, 1.85, -0.215, 0.14, 3.93, 4.11, 0.006, 1), 'piedra')
    m.poner(caja(-1.86, 1.86, -0.23, 0.14, 4.11, 4.15, 0.008, 1), 'piedra')
    cor = [(0.0, 0.0), (0.06, 0.0), (0.06, 0.02), (0.1, 0.04), (0.16, 0.07), (0.2, 0.1), (0.25, 0.11), (0.25, 0.14),
           (0.0, 0.14)]
    t = bmesh.new()
    A = [t.verts.new((-2.0, -(0.17 + o) + 0.17, 4.13 + u)) for (o, u) in cor]
    B = [t.verts.new((2.0, -(0.17 + o) + 0.17, 4.13 + u)) for (o, u) in cor]
    n = len(cor)
    for i in range(n):
        j = (i + 1) % n
        t.faces.new((A[i], A[j], B[j], B[i]))
    t.faces.new(A[::-1])
    t.faces.new(B)
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    mover(t, Matrix.Translation((0.0, -0.08, 0.0)))
    m.poner(t, 'piedra')
    for sx in (-1, 1):
        xin, xout = sx * 0.8, sx * 2.0
        tri = [(xin, 4.27), (xout, 4.27), (xin, 4.97)]
        t = bmesh.new()
        A = [t.verts.new((x, 0.1, z)) for (x, z) in tri]
        B = [t.verts.new((x, -0.2, z)) for (x, z) in tri]
        t.faces.new(A)
        t.faces.new(B[::-1])
        for i in range(3):
            j = (i + 1) % 3
            t.faces.new((A[i], A[j], B[j], B[i]))
        bmesh.ops.recalc_face_normals(t, faces=t.faces)
        m.poner(t, 'piedra')
        d = Vector((xin - xout, 0.0, 0.7)).normalized()
        largo = math.sqrt(1.2 ** 2 + 0.7 ** 2)
        raking = caja(0.0, largo + 0.08, -0.27, 0.12, 0.0, 0.1, 0.01, 2)
        ang = math.atan2(0.7, 1.2)
        rot = Matrix.Rotation(ang if sx > 0 else -ang, 4, 'Y')
        if sx > 0:
            mover(raking, Matrix.Translation((xout + 0.04, 0.0, 4.27)) @ Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Rotation(-ang, 4, 'Y') @ Matrix.Translation((0.0, 0.0, 0.0)))
            mover(raking, Matrix.Translation((0.0, 0.0, 0.0)))
        else:
            mover(raking, Matrix.Translation((xout - 0.04, 0.0, 4.27)) @ Matrix.Rotation(-ang, 4, 'Y'))
        m.poner(raking, 'piedra')
        m.poner(caja(xin - 0.06 if sx > 0 else xin, xin if sx > 0 else xin + 0.06, -0.22, 0.12, 4.27, 5.0, 0.008), 'piedra')
    m.poner(caja(-0.16, 0.16, -0.16, 0.12, 4.27, 4.33, 0.008), 'piedra')
    m.poner(torno([(0.1, 4.33), (0.14, 4.36), (0.2, 4.45), (0.22, 4.55), (0.2, 4.68), (0.13, 4.78), (0.1, 4.82), (0.12, 4.85),
                   (0.11, 4.9), (0.06, 4.95), (0.05, 4.99), (0.0005, 5.02)], 16), 'piedra')
    return [m.objeto('portada_piedra', angulo=20.0)]

def montante_abanico():
    """Montante de abanico sobre la puerta principal: medio óvalo (2,1 × 0,76) acristalado con siete radios, el cubo
    de abajo, el marco curvo y el travesaño. Origen en el centro de abajo (sobre las hojas), en el plano del vidrio;
    sale hacia −Y."""
    escena_nueva()
    m = Malla(['madera', 'cristal'])
    a_, b_ = 1.05, 0.756
    pts = [(a_ * math.cos(math.pi * k / 24), b_ * math.sin(math.pi * k / 24)) for k in range(25)]
    t = bmesh.new()
    A = [t.verts.new((x, 0.006, z)) for (x, z) in pts]
    B = [t.verts.new((x, -0.006, z)) for (x, z) in pts]
    t.faces.new(A)
    t.faces.new(B[::-1])
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        t.faces.new((A[i], A[j], B[j], B[i]))
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    m.poner(t, 'cristal')
    marco = []
    for k in range(25):
        a = math.pi * k / 24
        marco.append((a_ * math.cos(a), 0.0, b_ * math.sin(a)))
    m.poner(varilla(marco, 0.035, 6), 'madera')
    for k in range(7):
        a = math.pi * (k + 0.5) / 7
        p0 = (0.16 * math.cos(a), 0.0, 0.11 * math.sin(a))
        p1 = (a_ * 0.98 * math.cos(a), 0.0, b_ * 0.98 * math.sin(a))
        m.poner(cilindro(p0, p1, 0.016, 6), 'madera')
    cubo = [(0.16 * math.cos(math.pi * k / 12), 0.11 * math.sin(math.pi * k / 12)) for k in range(13)]
    t = bmesh.new()
    A = [t.verts.new((x, 0.03, z)) for (x, z) in cubo]
    B = [t.verts.new((x, -0.03, z)) for (x, z) in cubo]
    t.faces.new(A)
    t.faces.new(B[::-1])
    for i in range(len(cubo)):
        j = (i + 1) % len(cubo)
        t.faces.new((A[i], A[j], B[j], B[i]))
    bmesh.ops.recalc_face_normals(t, faces=t.faces)
    m.poner(t, 'madera')
    m.poner(caja(-1.1, 1.1, -0.06, 0.06, -0.05, 0.05, 0.01, 2), 'madera')
    return [m.objeto('montante_abanico', angulo=30.0)]

def escalinata_portada():
    """Escalinata de tres peldaños de piedra delante de la puerta principal (anchos 4,1/4,5/4,9; huellas hasta 0,66,
    1,04 y 1,42; tabicas de 8 cm), con los cantos redondeados. Origen en el eje de la puerta, en la cara del muro
    (Y = 0), a la altura del suelo de dentro; sale hacia −Y."""
    escena_nueva()
    m = Malla(['piedra'])
    for (w, y1, z0, z1) in ((4.9, 1.42, -0.07, 0.09), (4.5, 1.04, 0.01, 0.17), (4.1, 0.66, 0.09, 0.25)):
        t = caja(-w / 2, w / 2, -y1, -0.24, z0, z1, 0.014, 3)
        for v in t.verts:
            if v.co.z > z1 - 0.004 and abs(v.co.x) < 0.9 and v.co.y < -y1 + 0.3:
                v.co.z -= 0.005 * (1.0 - abs(v.co.x) / 0.9)
        m.poner(t, 'piedra')
    return [m.objeto('escalinata_portada', angulo=25.0)]

def brazo_farol():
    """Ménsula de hierro forjado para un farol de pared: pletina en el muro, brazo de 0,32 con platillo y la voluta
    de debajo. Origen en la cara del muro a la altura del platillo; sale hacia −Y."""
    escena_nueva()
    m = Malla(['metal'])
    m.poner(caja(-0.04, 0.04, -0.012, 0.0, -0.32, 0.06, 0.004), 'metal')
    m.poner(caja(-0.012, 0.012, -0.32, 0.0, -0.03, -0.006, 0.003), 'metal')
    m.poner(cilindro((0.0, -0.25, -0.012), (0.0, -0.25, 0.0), 0.075, 16), 'metal')
    curva = []
    for k in range(12):
        t = math.radians(90.0 * k / 11)
        curva.append((0.0, -0.012 - 0.23 * math.sin(t), -0.3 + 0.27 * (1 - math.cos(t))))
    m.poner(varilla(curva, 0.009, 6), 'metal')
    esp = []
    for k in range(16):
        a = math.radians(360.0 * k / 15)
        rr = 0.045 * (1 - k / 22)
        esp.append((0.0, -0.13 + rr * math.cos(a), -0.12 + rr * math.sin(a)))
    m.poner(varilla(esp, 0.006, 6), 'metal')
    for z in (-0.28, 0.03):
        m.poner(remache(0.0, -0.013, z, 0.01), 'metal')
    return [m.objeto('brazo_farol', angulo=40.0)]

def placa_pie():
    """Placa de latón al pie de una hoja (1 m a lo largo de X, 0,18 de alto) por las dos caras de una hoja de 9 cm,
    con sus tornillos."""
    escena_nueva()
    m = Malla(['laton'])
    for sy in (-1, 1):
        m.poner(caja(0.0, 1.0, sy * 0.045 - (0.004 if sy < 0 else 0.0), sy * 0.045 + (0.004 if sy > 0 else 0.0), 0.0, 0.18, 0.0015), 'laton')
        for x in (0.04, 0.5, 0.96):
            for z in (0.03, 0.15):
                m.poner(remache(x, sy * 0.05, z, 0.006), 'laton')
    return [m.objeto('placa_pie', angulo=30.0)]

def escudo_pomo():
    """Escudo de latón con el pomo y el ojo de la cerradura, por las dos caras de una hoja de 9 cm. Origen en el
    centro del escudo; el pomo, 0,1 por debajo."""
    escena_nueva()
    m = Malla(['laton', 'negro'])
    for sy in (-1, 1):
        m.poner(caja(-0.03, 0.03, sy * 0.045 - (0.005 if sy < 0 else 0.0), sy * 0.045 + (0.005 if sy > 0 else 0.0), -0.12, 0.12, 0.002), 'laton')
        cuello = cilindro((0.0, sy * 0.05, -0.1), (0.0, sy * 0.075, -0.1), 0.012, 10)
        m.poner(cuello, 'laton')
        pomo = bmesh.new()
        bmesh.ops.create_uvsphere(pomo, u_segments=14, v_segments=8, radius=0.03)
        for v in pomo.verts:
            v.co.y *= 0.7
        mover(pomo, Matrix.Translation((0.0, sy * 0.098, -0.1)))
        m.poner(pomo, 'laton')
        m.poner(caja(-0.004, 0.004, sy * 0.05 - 0.0005, sy * 0.05 + 0.0005, 0.03, 0.06), 'negro')
        m.poner(cilindro((0.0, sy * 0.0495, 0.065), (0.0, sy * 0.0505, 0.065), 0.008, 10), 'negro')
    return [m.objeto('escudo_pomo', angulo=40.0)]

# ---------------------------------------------------------------- exportar y ver
# ---------------------------------------------------------------- instalación eléctrica (GREYWOOD)
def interruptor_base():
    """Interruptor de pared de los años veinte: taco redondo de madera, base de porcelana y tapa de latón en cúpula
    con la ranura de la palanca. Pieza de pared: origen en la cara de la pared, −Y = hacia la sala. La palanca va
    aparte (interruptor_palanca) en (0, −0,047, 0)."""
    escena_nueva()
    m = Malla(['madera', 'porcelana', 'laton', 'negro'])
    def eje_y(t, y0):
        # torno alrededor de Z → alrededor de −Y, empezando en la pared (y0)
        return mover(t, Matrix.Translation((0, y0, 0)) @ Matrix.Rotation(math.radians(90), 4, 'X'))
    m.poner(eje_y(torno([(0.001, 0.0), (0.052, 0.0), (0.054, 0.004), (0.054, 0.016), (0.05, 0.021), (0.044, 0.023), (0.001, 0.023)], 36), 0.0), 'madera')
    m.poner(eje_y(torno([(0.001, 0.0), (0.036, 0.0), (0.037, 0.006), (0.035, 0.009), (0.001, 0.009)], 28), -0.022), 'porcelana')
    cup = [(0.001, 0.0), (0.033, 0.0), (0.033, 0.003), (0.031, 0.008), (0.027, 0.013), (0.02, 0.0165), (0.011, 0.0185), (0.001, 0.019)]
    m.poner(eje_y(torno(cup, 32), -0.03), 'laton')
    # ranura negra por donde sale la palanca (vertical)
    m.poner(caja(-0.004, 0.004, -0.0495, -0.0478, -0.014, 0.014), 'negro')
    # dos tornillos del taco
    for sx in (-1, 1):
        t = torno([(0.001, 0.0), (0.0042, 0.0), (0.0042, 0.0012), (0.0025, 0.0022), (0.001, 0.0022)], 10)
        m.poner(mover(t, Matrix.Translation((sx * 0.043, -0.0232, 0)) @ Matrix.Rotation(math.radians(90), 4, 'X')), 'laton')
    return [m.objeto('interruptor_base')]

def interruptor_palanca():
    """La palanca del interruptor: varilla de latón con una bola de baquelita; origen en su eje (el giro), apunta a
    −Y (hacia la sala). El código la gira alrededor de X: arriba = encendida."""
    escena_nueva()
    m = Malla(['laton', 'baquelita'])
    m.poner(cilindro((0, 0.004, 0), (0, -0.026, 0), 0.0034, 10, 0.0028), 'laton')
    bola = torno([(0.0005, -0.006), (0.004, -0.0055), (0.0058, -0.004), (0.0066, -0.001), (0.0066, 0.001), (0.0058, 0.004), (0.004, 0.0055), (0.0005, 0.006)], 14)
    m.poner(mover(bola, Matrix.Translation((0, -0.03, 0)) @ Matrix.Rotation(math.radians(90), 4, 'X')), 'baquelita')
    return [m.objeto('interruptor_palanca')]

def cuchillas_base():
    """Interruptor general de cuchillas del cuadro: placa de pizarra de 0,3 × 0,38 m con el borde biselado, dos
    bisagras de cobre abajo (eje en z = −0,11), dos mordazas arriba, bornes con sus tuercas y dos fusibles de
    porcelana. Pieza de pared: origen en la pared, centro de la placa; −Y = hacia la sala."""
    escena_nueva()
    m = Malla(['pizarra', 'cobre', 'porcelana', 'laton', 'negro'])
    m.poner(caja(-0.15, 0.15, -0.03, 0.0, -0.19, 0.19, bisel=0.006, seg=2), 'pizarra')
    for sx in (-0.055, 0.055):
        # bisagra: dos orejas con el eje
        for d in (-0.011, 0.011):
            m.poner(caja(sx + d - 0.003, sx + d + 0.003, -0.062, -0.03, -0.125, -0.095, bisel=0.001), 'cobre')
        m.poner(cilindro((sx - 0.018, -0.052, -0.11), (sx + 0.018, -0.052, -0.11), 0.0045, 10), 'laton')
        m.poner(caja(sx - 0.02, sx + 0.02, -0.036, -0.03, -0.135, -0.085, bisel=0.001), 'cobre')
        # mordaza de arriba: dos láminas que abrazan la cuchilla
        for d in (-0.006, 0.006):
            m.poner(caja(sx + d - 0.0022, sx + d + 0.0022, -0.075, -0.03, 0.095, 0.135, bisel=0.0008), 'cobre')
        m.poner(caja(sx - 0.02, sx + 0.02, -0.036, -0.03, 0.085, 0.145, bisel=0.001), 'cobre')
        # bornes con tuerca arriba y abajo
        for z in (-0.165, 0.165):
            m.poner(cilindro((sx, -0.03, z), (sx, -0.042, z), 0.011, 6), 'laton')
            m.poner(cilindro((sx, -0.042, z), (sx, -0.05, z), 0.004, 8), 'laton')
    # dos fusibles de porcelana entre los bornes
    for sx in (-0.11, 0.11):
        m.poner(caja(sx - 0.016, sx + 0.016, -0.055, -0.03, -0.06, 0.06, bisel=0.004, seg=2), 'porcelana')
        for z in (-0.045, 0.045):
            m.poner(cilindro((sx, -0.055, z), (sx, -0.06, z), 0.008, 10), 'laton')
    # cuatro tornillos de la placa
    for sx in (-0.13, 0.13):
        for z in (-0.17, 0.17):
            m.poner(cilindro((sx, -0.03, z), (sx, -0.034, z), 0.006, 10), 'negro')
    return [m.objeto('cuchillas_base')]

def cuchillas_palanca():
    """Las dos cuchillas de cobre unidas por un travesaño de baquelita con el mango de madera. Origen en el eje de
    las bisagras; las cuchillas suben por +Z hasta las mordazas (cerrado = encendido). El código gira alrededor de
    X para abrirlo hacia la sala."""
    escena_nueva()
    m = Malla(['cobre', 'baquelita', 'madera', 'laton'])
    for sx in (-0.055, 0.055):
        m.poner(caja(sx - 0.0035, sx + 0.0035, -0.012, 0.0, -0.008, 0.235, bisel=0.0008), 'cobre')
    m.poner(caja(-0.075, 0.075, -0.016, 0.004, 0.2, 0.226, bisel=0.003, seg=2), 'baquelita')
    # mango: sale hacia la sala y es torneado
    mango = torno([(0.001, 0.0), (0.012, 0.0), (0.012, 0.01), (0.009, 0.016), (0.011, 0.05), (0.014, 0.075), (0.013, 0.088), (0.008, 0.095), (0.001, 0.097)], 16)
    m.poner(mover(mango, Matrix.Translation((0, -0.016, 0.213)) @ Matrix.Rotation(math.radians(90), 4, 'X')), 'madera')
    m.poner(cilindro((-0.075, -0.006, 0.213), (0.075, -0.006, 0.213), 0.003, 8), 'laton')
    return [m.objeto('cuchillas_palanca')]

def pantalla(m, r0, z0, r1, z1, pliegues=26, n=104, grueso=0.003, ola=0.018):
    """Pantalla de tela plisada (tronco de cono abierto por arriba y por abajo) con su grueso y dos ribetes."""
    t = bmesh.new()
    def anillo(r, z, dr):
        out = []
        for k in range(n):
            a = 2 * math.pi * k / n
            rr = r * (1.0 + ola * math.cos(pliegues * a)) + dr
            out.append(t.verts.new((rr * math.cos(a), rr * math.sin(a), z)))
        return out
    A0, A1 = anillo(r0, z0, 0.0), anillo(r1, z1, 0.0)
    B0, B1 = anillo(r0, z0, -grueso), anillo(r1, z1, -grueso)
    for k in range(n):
        k2 = (k + 1) % n
        t.faces.new((A0[k], A0[k2], A1[k2], A1[k]))
        t.faces.new((B0[k], B1[k], B1[k2], B0[k2]))
        t.faces.new((A0[k], B0[k], B0[k2], A0[k2]))
        t.faces.new((A1[k], A1[k2], B1[k2], B1[k]))
    m.poner(t, 'pantalla')
    for (r, z) in ((r0, z0), (r1, z1)):
        rib = torno([(r * (1 + ola) + 0.0005, z - 0.006), (r * (1 + ola) + 0.003, z - 0.004), (r * (1 + ola) + 0.003, z + 0.004),
                     (r * (1 + ola) + 0.0005, z + 0.006), (r * (1 - ola) - 0.004, z + 0.006), (r * (1 - ola) - 0.004, z - 0.006)], 64)
        # el torno cierra por dentro: sirve como ribete macizo
        m.poner(rib, 'tela')

def bombilla_globo(m, z):
    """Bombilla de pera con su casquillo de latón, de pie en z."""
    m.poner(torno([(0.001, z), (0.014, z), (0.015, z + 0.02), (0.013, z + 0.03), (0.001, z + 0.03)], 16), 'laton')
    m.poner(torno([(0.001, z + 0.03), (0.012, z + 0.03), (0.02, z + 0.045), (0.03, z + 0.065), (0.032, z + 0.08),
                   (0.028, z + 0.097), (0.018, z + 0.108), (0.001, z + 0.112)], 20), 'bombilla')

def lampara_mesa():
    """Lámpara de mesa de los años veinte: pie de latón torneado, jarrón de cerámica vidriada, tija de latón con el
    portalámparas, bombilla de pera, varilla (lira) y pantalla de tela plisada. Origen en el centro de la base;
    alto 0,6 m. La bombilla queda a 0,4 m."""
    escena_nueva()
    m = Malla(['laton', 'ceramica', 'bombilla', 'pantalla', 'tela', 'baquelita'])
    m.poner(torno([(0.001, 0.0), (0.085, 0.0), (0.086, 0.008), (0.08, 0.014), (0.07, 0.018), (0.068, 0.026), (0.05, 0.03),
                   (0.045, 0.036), (0.001, 0.036)], 40), 'laton')
    m.poner(torno([(0.001, 0.036), (0.045, 0.036), (0.068, 0.07), (0.082, 0.12), (0.08, 0.17), (0.066, 0.21), (0.042, 0.24),
                   (0.03, 0.255), (0.032, 0.268), (0.001, 0.268)], 40), 'ceramica')
    m.poner(torno([(0.001, 0.268), (0.026, 0.268), (0.028, 0.276), (0.016, 0.284), (0.012, 0.3), (0.011, 0.33), (0.016, 0.335),
                   (0.016, 0.345), (0.001, 0.345)], 24), 'laton')
    # portalámparas con su llavecita de giro
    m.poner(torno([(0.001, 0.345), (0.02, 0.345), (0.021, 0.36), (0.019, 0.385), (0.017, 0.39), (0.001, 0.39)], 20), 'laton')
    m.poner(cilindro((0.019, 0, 0.365), (0.036, 0, 0.365), 0.003, 8), 'laton')
    m.poner(mover(caja(-0.004, 0.004, -0.0015, 0.0015, -0.007, 0.007, bisel=0.001), Matrix.Translation((0.039, 0, 0.365))), 'baquelita')
    bombilla_globo(m, 0.37)
    # lira: dos varillas que suben del portalámparas al remate de la pantalla
    for sx in (-1, 1):
        m.poner(cilindro((sx * 0.02, 0, 0.35), (sx * 0.075, 0, 0.44), 0.0022, 6), 'laton')
        m.poner(cilindro((sx * 0.075, 0, 0.44), (sx * 0.006, 0, 0.56), 0.0022, 6), 'laton')
    m.poner(torno([(0.001, 0.555), (0.012, 0.555), (0.012, 0.56), (0.008, 0.57), (0.004, 0.585), (0.001, 0.59)], 14), 'laton')
    m.poner(cilindro((0, 0.0, 0.56), (0, 0.0, 0.565), 0.006, 10), 'laton')
    pantalla(m, 0.19, 0.33, 0.105, 0.555)
    # rayos de la pantalla hasta el remate
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.5
        m.poner(cilindro((0.1 * math.cos(a), 0.1 * math.sin(a), 0.553), (0, 0, 0.561), 0.0015, 5), 'laton')
    return [m.objeto('lampara_mesa')]

def lampara_pie():
    """Lámpara de pie: base de latón en tres escalones, columna con dos nudos y un anillo de caoba, portalámparas,
    bombilla y pantalla de tela plisada grande. Origen en el centro de la base; alto 1,72 m. La bombilla, a 1,47 m."""
    escena_nueva()
    m = Malla(['laton', 'madera', 'bombilla', 'pantalla', 'tela', 'baquelita'])
    m.poner(torno([(0.001, 0.0), (0.18, 0.0), (0.181, 0.012), (0.17, 0.02), (0.15, 0.026), (0.13, 0.04), (0.1, 0.05),
                   (0.07, 0.06), (0.05, 0.075), (0.03, 0.09), (0.02, 0.1), (0.001, 0.1)], 44), 'laton')
    m.poner(cilindro((0, 0, 0.1), (0, 0, 0.62), 0.013, 14), 'laton')
    m.poner(torno([(0.001, 0.62), (0.016, 0.62), (0.03, 0.645), (0.033, 0.67), (0.03, 0.695), (0.016, 0.72), (0.001, 0.72)], 24), 'laton')
    m.poner(torno([(0.001, 0.72), (0.02, 0.72), (0.026, 0.74), (0.026, 0.82), (0.02, 0.84), (0.001, 0.84)], 24), 'madera')
    m.poner(cilindro((0, 0, 0.84), (0, 0, 1.36), 0.012, 14), 'laton')
    m.poner(torno([(0.001, 1.36), (0.014, 1.36), (0.024, 1.375), (0.024, 1.39), (0.014, 1.4), (0.001, 1.4)], 20), 'laton')
    m.poner(torno([(0.001, 1.4), (0.021, 1.4), (0.022, 1.415), (0.02, 1.44), (0.018, 1.445), (0.001, 1.445)], 20), 'laton')
    m.poner(cilindro((0.02, 0, 1.42), (0.04, 0, 1.42), 0.003, 8), 'laton')
    m.poner(mover(caja(-0.004, 0.004, -0.0015, 0.0015, -0.008, 0.008, bisel=0.001), Matrix.Translation((0.044, 0, 1.42))), 'baquelita')
    bombilla_globo(m, 1.425)
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.3
        m.poner(cilindro((0.02 * math.cos(a), 0.02 * math.sin(a), 1.41), (0.22 * math.cos(a), 0.22 * math.sin(a), 1.395), 0.0025, 6), 'laton')
    pantalla(m, 0.26, 1.38, 0.15, 1.7, pliegues=34, n=136)
    return [m.objeto('lampara_pie')]


def alfombra_sala():
    """Alfombra de 1 × 1 m (se estira a la medida de la sala: X = largo, Y = ancho) de 1,2 cm con arrugas suaves y
    un pliegue, los cantos redondeados y la base. La cara de arriba lleva UV de 0 a 1 (la textura de la alfombra
    va entera). Origen en el centro, en el suelo."""
    escena_nueva()
    m = Malla(['alfombra', 'alfombra_borde'])
    t = bmesh.new()
    n = 28
    uv = t.loops.layers.uv.new('UVMap')
    def alto(u, v):
        # arrugas suaves y un pliegue que cruza en diagonal
        z = 0.012 + 0.0025 * math.sin(u * 9.0 + v * 3.0) * math.sin(v * 7.0)
        d = abs((u - 0.62) - (v - 0.5) * 0.4)
        z += 0.01 * max(0.0, 1.0 - d / 0.06) ** 2
        # los bordes bajan
        borde = min(u, 1 - u, v, 1 - v)
        z *= min(1.0, 0.35 + borde / 0.02)
        return z
    V = [[t.verts.new((u / n - 0.5, v / n - 0.5, alto(u / n, v / n))) for v in range(n + 1)] for u in range(n + 1)]
    for i in range(n):
        for j in range(n):
            f = t.faces.new((V[i][j], V[i + 1][j], V[i + 1][j + 1], V[i][j + 1]))
            for lp in f.loops:
                lp[uv].uv = (lp.vert.co.x + 0.5, lp.vert.co.y + 0.5)
    # base y cantos
    B = [t.verts.new((x, y, 0.0)) for (x, y) in ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5))]
    t.faces.new(B[::-1])
    me = bpy.data.meshes.new('_a')
    t.to_mesh(me)
    t.free()
    tt = bmesh.new()
    tt.from_mesh(me)
    bpy.data.meshes.remove(me)
    for f in tt.faces:
        f.material_index = 0 if len(f.verts) == 4 and f.calc_center_median().z > 0.001 else 1
    bmesh.ops.recalc_face_normals(tt, faces=tt.faces)
    me = bpy.data.meshes.new('alfombra_sala')
    tt.to_mesh(me)
    tt.free()
    # cantos: un faldón fino alrededor
    for mat in ('alfombra', 'alfombra_borde'):
        me.materials.append(material(mat))
    ob = bpy.data.objects.new('alfombra_sala', me)
    bpy.context.scene.collection.objects.link(ob)
    m2 = Malla(['alfombra_borde'])
    for (x0, x1, y0, y1) in ((-0.5, 0.5, -0.502, -0.497), (-0.5, 0.5, 0.497, 0.502), (-0.502, -0.497, -0.5, 0.5), (0.497, 0.502, -0.5, 0.5)):
        m2.poner(caja(x0, x1, y0, y1, 0.0, 0.0085), 'alfombra_borde')
    o2 = m2.objeto('alfombra_canto')
    for o in (ob, o2):
        o.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    for p in ob.data.polygons:
        p.use_smooth = True
    return [ob]

def fleco():
    """Flecos de una alfombra: 1 m a lo largo de X (se estira al ancho de la alfombra), salen 6 cm hacia −Y desde
    el borde (origen) y caen un poco. Cordones con un nudo cada 4 cm."""
    escena_nueva()
    m = Malla(['fleco'])
    k = 0
    x = -0.5 + 0.006
    while x < 0.5:
        largo = 0.055 + 0.012 * math.sin(k * 2.3) + 0.006 * math.sin(k * 5.1)
        caida = 0.004 + 0.003 * math.sin(k * 1.7)
        m.poner(cilindro((x, 0.0, 0.006), (x + 0.004 * math.sin(k), -largo, caida), 0.0016, 5), 'fleco')
        if k % 4 == 0:
            m.poner(mover(torno([(0.0005, -0.004), (0.004, -0.002), (0.004, 0.002), (0.0005, 0.004)], 6),
                          Matrix.Translation((x + 0.006, -0.008, 0.006)) @ Matrix.Rotation(math.radians(90), 4, 'X')), 'fleco')
        x += 0.006
        k += 1
    return [m.objeto('fleco')]


def marco_cuadro():
    """Marco dorado de cuadro de 1 × 1 m por fuera (se estira: X = ancho, Z = alto) con su lienzo (material «lienzo»,
    UV de 0 a 1: la pintura o la foto va entera) y la trasera de madera. Origen en el centro de la trasera, contra la
    pared; sale hacia −Y."""
    escena_nueva()
    m = Malla(['oro_viejo', 'lienzo', 'madera'])
    w, h = 0.41, 0.41
    perfil = [(0.0, 0.0), (0.0, 0.022), (0.008, 0.03), (0.022, 0.034), (0.032, 0.046), (0.048, 0.056), (0.062, 0.05),
              (0.072, 0.054), (0.083, 0.042), (0.09, 0.026), (0.09, 0.0)]
    camino = [(0.0, -h), (w, -h), (w, h), (-w, h), (-w, -h), (0.0, -h)]
    normales = [(0, -1), (1, 0), (0, 1), (-1, 0), (0, -1)]
    t = barrer(perfil, camino, normales)
    bmesh.ops.rotate(t, verts=t.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, 'X'))
    m.poner(t, 'oro_viejo')
    # lienzo un poco hundido en el marco, con UV entera
    t = bmesh.new()
    uv = t.loops.layers.uv.new('UVMap')
    V = [t.verts.new((x, -0.016, z)) for (x, z) in ((-w, -h), (w, -h), (w, h), (-w, h))]
    f = t.faces.new(V)
    for lp in f.loops:
        lp[uv].uv = ((lp.vert.co.x + w) / (2 * w), (lp.vert.co.z + h) / (2 * h))
    f.normal_update()
    if f.normal.y > 0:
        f.normal_flip()
    me = bpy.data.meshes.new('_l')
    t.to_mesh(me)
    t.free()
    m.bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    m.bm.faces.ensure_lookup_table()
    m.bm.faces[-1].material_index = 1
    m.poner(caja(-0.5, 0.5, -0.012, 0.0, -0.5, 0.5), 'madera')
    return [m.objeto('marco_cuadro')]


def pedestal_piedra():
    """Pedestal de piedra de los ritualistas (1 m): basa cuadrada escalonada, fuste torneado algo gastado y un
    capitel con una pila poco honda arriba. Origen en el centro del suelo."""
    escena_nueva()
    m = Malla(['piedra'])
    rnd = random.Random(5)
    m.poner(caja(-0.26, 0.26, -0.26, 0.26, 0.0, 0.09, bisel=0.012, seg=2), 'piedra')
    m.poner(caja(-0.21, 0.21, -0.21, 0.21, 0.09, 0.17, bisel=0.01, seg=2), 'piedra')
    perfil = [(0.15, 0.17), (0.13, 0.22), (0.115, 0.3)]
    for k in range(9):
        z = 0.3 + k * 0.055
        perfil.append((0.105 + 0.006 * math.sin(k * 1.7) + rnd.uniform(-0.004, 0.004), z))
    perfil += [(0.12, 0.8), (0.15, 0.84), (0.17, 0.86)]
    m.poner(torno(perfil, 24), 'piedra')
    m.poner(caja(-0.23, 0.23, -0.23, 0.23, 0.86, 0.94, bisel=0.012, seg=2), 'piedra')
    # la pila de arriba: un aro que deja un hueco
    t = torno([(0.19, 0.94), (0.2, 0.97), (0.2, 1.0), (0.17, 1.0), (0.13, 0.975), (0.0001, 0.965)], 24)
    m.poner(t, 'piedra')
    return [m.objeto('pedestal_piedra', angulo=40.0)]

def sello_piedra():
    """El sello de las cámaras: un disco de piedra de 3,4 m embutido en el suelo, con un aro de hierro remachado,
    tres zócalos de hierro (los tres mecanismos) a 120° y la cara de arriba con UV de 0 a 1 (material «lienzo»: los
    signos van en la textura). Origen en el centro, a ras de suelo; sobresale 6 cm."""
    escena_nueva()
    m = Malla(['piedra', 'metal', 'lienzo'])
    R = 1.7
    n = 64
    t = bmesh.new()
    uv = t.loops.layers.uv.new('UVMap')
    c = t.verts.new((0, 0, 0.06))
    ring = [t.verts.new((R * 0.86 * math.cos(2 * math.pi * k / n), R * 0.86 * math.sin(2 * math.pi * k / n), 0.06)) for k in range(n)]
    for k in range(n):
        f = t.faces.new((c, ring[k], ring[(k + 1) % n]))
        for lp in f.loops:
            lp[uv].uv = (lp.vert.co.x / (2 * R * 0.86) + 0.5, lp.vert.co.y / (2 * R * 0.86) + 0.5)
    me = bpy.data.meshes.new('_s')
    t.to_mesh(me)
    t.free()
    k0 = len(m.bm.faces)
    m.bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    m.bm.faces.ensure_lookup_table()
    for f in m.bm.faces[k0:]:
        f.material_index = 2
    # canto de piedra y aro de hierro
    m.poner(torno([(R * 0.86, 0.0), (R * 0.86, 0.059), (R * 0.9, 0.06), (R * 0.9, 0.0)], n), 'piedra')
    m.poner(torno([(R * 0.9, 0.0), (R * 0.9, 0.075), (R * 0.93, 0.085), (R, 0.075), (R, 0.0)], n), 'metal')
    for k in range(24):
        a = 2 * math.pi * k / 24
        m.poner(cilindro((R * 0.95 * math.cos(a), R * 0.95 * math.sin(a), 0.07), (R * 0.95 * math.cos(a), R * 0.95 * math.sin(a), 0.095), 0.018, 8), 'metal')
    # los tres zócalos de los mecanismos
    for k in range(3):
        a = 2 * math.pi * k / 3 + math.pi / 2
        x, y = R * 0.62 * math.cos(a), R * 0.62 * math.sin(a)
        m.poner(cilindro((x, y, 0.06), (x, y, 0.22), 0.14, 16), 'metal')
        m.poner(cilindro((x, y, 0.22), (x, y, 0.25), 0.1, 16), 'metal')
    return [m.objeto('sello_piedra', angulo=40.0)]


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
    'caldera': caldera,
    'monton_carbon': monton_carbon,
    'hueso_largo': hueso_largo,
    'costilla': costilla,
    'escombros_yeso': escombros_yeso,
    'hueco_techo': hueco_techo,
    'jaula': jaula,
    'jaula_puerta': jaula_puerta,
    'tubo': tubo,
    'brida': brida,
    'abrazadera': abrazadera,
    'botellero': botellero,
    'estante_pared': estante_pared,
    'larguero': lambda: larguero('larguero', False),
    'larguero_hierro': lambda: larguero('larguero_hierro', True),
    'travesano': lambda: travesano('travesano', False),
    'travesano_hierro': lambda: travesano('travesano_hierro', True),
    'barrote': barrote,
    'travesano_reja': travesano_reja,
    'jergon': jergon,
    'plato_lata': plato_lata,
    'bandeja': bandeja,
    'argolla': argolla,
    'poste_reja': poste_reja,
    'riel_carne': riel_carne,
    'colgador_riel': colgador_riel,
    'mesa_carnicero': mesa_carnicero,
    'tarima': tarima,
    'manta': manta,
    'almohada': almohada,
    'cirio': cirio,
    'repisa_larga': repisa_larga,
    'desague': desague,
    'boca_pasadizo': boca_pasadizo,
    'conducto_ropa': conducto_ropa,
    'montaplatos': montaplatos,
    'gancho_s': gancho_s,
    'bulto_envuelto': bulto_envuelto,
    'columna_veranda': columna_veranda,
    'mensula_veranda': mensula_veranda,
    'husillos_mod': husillos_mod,
    'viga_veranda': viga_veranda,
    'balaustrada_mod': balaustrada_mod,
    'escalon_piedra': escalon_piedra,
    'canalon': canalon,
    'abrazadera_canalon': abrazadera_canalon,
    'mensula_balcon': mensula_balcon,
    'arco_calado': arco_calado,
    'ventana_palladiana': ventana_palladiana,
    'tablero_hastial': tablero_hastial,
    'pinjante': pinjante,
    'ventana_atico': ventana_atico,
    'cercha_hastial': cercha_hastial,
    'remate_hastial': remate_hastial,
    'mirador_tejado': mirador_tejado,
    'portada_piedra': portada_piedra,
    'montante_abanico': montante_abanico,
    'escalinata_portada': escalinata_portada,
    'brazo_farol': brazo_farol,
    'placa_pie': placa_pie,
    'escudo_pomo': escudo_pomo,
    'interruptor_base': interruptor_base,
    'interruptor_palanca': interruptor_palanca,
    'cuchillas_base': cuchillas_base,
    'cuchillas_palanca': cuchillas_palanca,
    'lampara_mesa': lampara_mesa,
    'lampara_pie': lampara_pie,
    'alfombra_sala': alfombra_sala,
    'fleco': fleco,
    'marco_cuadro': marco_cuadro,
    'pedestal_piedra': pedestal_piedra,
    'sello_piedra': sello_piedra,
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
