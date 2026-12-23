"""Construcciones y trampas del bosque de GREYWOOD, modeladas en Blender. python3 bosque_piezas.py <engine> [solo=a,b] → greywood/bosque/<pieza>.glb
El nombre de cada material es la clave de greywood.gd material(): madera, corteza, metal, oxido, piedra, cuerda, trapo, cinta…
Ejes: Z arriba, −Y hacia delante (+Z en Godot). El origen, en el suelo."""
import bpy, bmesh, math, os, random, sys
from mathutils import Vector, Matrix, noise
E = sys.argv[1]; SAL = E + "/greywood/bosque"; SOLO = next((a[5:].split(",") for a in sys.argv if a.startswith("solo=")), None)
R = random.Random(1); PI = math.pi; TAU = 2 * PI; OBJ = []; P = {}
def pieza(f): P[f.__name__] = f; return f
def mat(n):
    m = bpy.data.materials.get(n) or bpy.data.materials.new(n); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = {"madera": (.2, .15, .1, 1), "corteza": (.1, .08, .06, 1), "metal": (.2, .2, .2, 1), "cinta": (.5, .02, .02, 1), "cuerda": (.35, .27, .16, 1)}.get(n, (.3, .3, .3, 1)); return m
def alta(vs, fs, m, liso=False):
    me = bpy.data.meshes.new("p"); me.from_pydata(vs, [], fs); me.materials.append(mat(m)); o = bpy.data.objects.new("p", me); bpy.context.collection.objects.link(o)
    for p in me.polygons: p.use_smooth = liso
    OBJ.append(o); return o
def caja(t, p=(0, 0, 0), r=(0, 0, 0), m="madera", vive=.006, bis=.006):
    """tabla: con los cantos comidos (vive = cuánto se deforma)"""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); L = max(t); eje = list(t).index(L); n = max(1, int(L / .5))
    if n > 1: bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co)[eje]) > .5], cuts=n)
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co)[eje]) > 1e-3 or True and e.calc_face_angle(0) > .5], offset=0, segments=1) if False else None
    M = Matrix.Translation(p) @ Matrix.Rotation(r[2], 4, "Z") @ Matrix.Rotation(r[1], 4, "Y") @ Matrix.Rotation(r[0], 4, "X"); s = R.uniform(0, 99)
    for v in bm.verts:
        c = Vector((v.co.x * t[0], v.co.y * t[1], v.co.z * t[2])); q = noise.noise_vector(c * 3.1 + Vector((s, s, s))) * vive * 2.2; q[eje] *= 2.5; v.co = c + q
    bm.transform(M); vs = [v.co[:] for v in bm.verts]; bm.verts.index_update(); fs = [[v.index for v in f.verts] for f in bm.faces]; bm.free(); return alta(vs, fs, m)
def tubo(pts, r, m="madera", n=8, rug=0., tapas=True, r2=None):
    pts = [Vector(p) for p in pts]; vs = []; fs = []; N = len(pts); ref = Vector((0, 0, 1)); s = R.uniform(0, 99)
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, N - 1)] - pts[max(i - 1, 0)]).normalized(); ref = Vector((1, 0, 0)) if abs(d.dot(Vector((0, 0, 1)))) > .93 else Vector((0, 0, 1)); a = d.cross(ref).normalized(); b = d.cross(a); rr = r if r2 is None else r + (r2 - r) * i / (N - 1)
        for k in range(n):
            t = TAU * k / n; q = 1 + rug * noise.noise(Vector((math.cos(t) * 1.7 + s, math.sin(t) * 1.7, i * .7))); vs.append((p + (a * math.cos(t) + b * math.sin(t)) * rr * q)[:])
        if i:
            for k in range(n): j = (k + 1) % n; o = i * n; fs.append((o - n + k, o + k, o + j, o - n + j))
    if tapas: fs += [tuple(range(n)), tuple(range(N * n - 1, N * n - n - 1, -1))]
    return alta(vs, fs, m, True)
def tronco(a, b, r, m="corteza", n=11, k=9, r2=None, comba=.03):
    a, b = Vector(a), Vector(b); L = (b - a).length; s = R.uniform(0, 99); return tubo([a.lerp(b, i / k) + noise.noise_vector(Vector((s, i * .5, 0))) * comba * L * .12 * math.sin(PI * i / k) for i in range(k + 1)], r, m, n, .16, True, r2)
def soga(pts, r=.011): return tubo(pts, r, "cuerda", 7, .12)
def bez(a, c, b, n=9): a, b, c = Vector(a), Vector(b), Vector(c); return [((1 - t) ** 2 * a + 2 * t * (1 - t) * c + t * t * b)[:] for t in [i / n for i in range(n + 1)]]
# ================================================================================================== construcciones
@pieza
def torre():
    """Puesto de caza: cuatro patas de tronco, plataforma a 5,2 m, barandilla, medio techo y escala por delante (−Y)."""
    H = 5.2; B = 1.55; T = 1.12
    for sx in (-1, 1):
        for sy in (-1, 1): tronco((B * sx, B * sy, -.3), (T * sx, T * sy, H + 2.05), .105, r2=.075)
    for z0, z1 in ((.5, 2.5), (2.6, 4.6)):
        for s in (-1, 1):
            f = lambda z: B + (T - B) * z / (H + 2.05); a, b = f(z0), f(z1)
            tronco((-a, a * s, z0), (b, b * s, z1), .042, n=7); tronco((a * s, -a, z0), (b * s, b, z1), .042, n=7)
            if s > 0: tronco((a, a * s, z0), (-b, b * s, z1), .042, n=7)
    for s in (-1, 1): tronco((-1.45, .95 * s, H - .1), (1.45, .95 * s, H - .1), .075, n=9)
    for i in range(13):
        x = -1.38 + i * .23
        if i == 4: continue                                  # una tabla que falta
        caja((.205, 2.75 + R.uniform(-.1, .1), .035), (x, 0, H - .008), (0, 0, R.uniform(-.015, .015)), vive=.012)
    for z in (H + .52, H + 1.0):
        tronco((-1.13, 1.13, z), (1.13, 1.13, z), .036, n=7); tronco((-1.13, -1.13, z), (-1.13, 1.13, z), .036, n=7); tronco((1.13, -1.13, z), (1.13, 1.13, z), .036, n=7); tronco((-1.13, -1.13, z), (-.42, -1.13, z), .036, n=7); tronco((.42, -1.13, z), (1.13, -1.13, z), .036, n=7)
    for s in (-1, 1): tronco((.42 * s, -1.13, H), (.42 * s, -1.13, H + 1.05), .036, n=7)
    for i in range(9): caja((.3, 2.9, .022), (-1.2 + i * .3, .1, H + 2.12 + (i % 2) * .02 + (-1.2 + i * .3) * .13), (R.uniform(-.02, .02), -.13, R.uniform(-.02, .02)), vive=.012)
    caja((1.1, .3, .03), (.3, .8, H + .47), vive=.008); [caja((.04, .26, .46), (.3 + s * .48, .8, H + .23), vive=.003) for s in (-1, 1)]
@pieza
def escala():
    """la escala de la torre, 5,4 m, apoyada: el pie en el origen y la punta en y=+0,42"""
    for s in (-1, 1): tronco((.25 * s, 0, -.1), (.235 * s, .36, 6.0), .036, n=8)
    for i in range(16): z = .3 + i * .335; tronco((-.29, .06 * z, z), (.29, .06 * z, z + R.uniform(-.015, .015)), .023, "madera", 7, 2)
@pieza
def cabana():
    """La cabaña de Damian en el bosque: troncos cruzados, 5,2 × 4,4 m por dentro; la puerta en −Y (x 1,0), una ventana en −X, tejado a dos aguas de tablas."""
    W, D, H = 2.75, 2.35, 2.45; r = .125; n = int(H / (r * 1.86))
    for i in range(n + 1):
        z = r * .8 + i * r * 1.86; q = R.uniform(-.06, .06)
        tronco((-W - .3 + q, D, z), (W + .3 + q, D, z), r, k=12)
        for s in (-1, 1):
            zz = z + r * .93
            if s < 0 and .95 < zz < 1.75: tronco((-W, -D - .3, zz), (-W, -.45, zz), r, k=6); tronco((-W, .45, zz), (-W, D + .3, zz), r, k=6)
            else: tronco((W * s, -D - .3 + q, zz), (W * s, D + .3 + q, zz), r, k=10)
        if z < 2.06: tronco((-W - .3 + q, -D, z), (.52, -D, z), r, k=9); tronco((1.48, -D, z), (W + .3 + q, -D, z), r, k=4)
        else: tronco((-W - .3 + q, -D, z), (W + .3 + q, -D, z), r, k=12)
    for x in (.5, 1.5): caja((.09, .3, 2.1), (x, -D, 1.05), vive=.006)
    caja((1.12, .3, .1), (1.0, -D, 2.12), vive=.006); caja((1.1, .34, .08), (1.0, -D, .04), vive=.006)
    for y in (-.46, .46): caja((.28, .07, .95), (-W, y, 1.37), vive=.005)
    for z in (.92, 1.82): caja((.28, 1.0, .07), (-W, 0, z), vive=.005)
    caja((.03, .035, .85), (-W, 0, 1.37), vive=.003); caja((.03, .85, .035), (-W, 0, 1.37), vive=.003)
    cum = 1.25; z0 = H + .1
    for s in (-1, 1):                                       # hastiales de tablas
        for i in range(19):
            y = -D + .02 + i * (2 * D - .04) / 18; h = cum * (1 - abs(y) / (D + .35)) + .12; caja((.028, .235, h), (W * s, y, z0 + h / 2), (0, 0, R.uniform(-.01, .01)), vive=.006)
    for y, z in ((0, z0 + cum - .06), (-1.3, z0 + cum * .53), (1.3, z0 + cum * .53)): tronco((-W - .55, y, z - .05), (W + .55, y, z - .05), .085, k=12)
    L = math.hypot(D + .55, cum); a = math.atan2(cum, D + .35)
    for s in (-1, 1):
        for i in range(27):
            x = -W - .5 + i * (2 * W + 1.0) / 26
            if s > 0 and i in (7, 19): continue
            caja((.245, L + R.uniform(-.12, .1), .024), (x, s * (D + .5) / 2, z0 + cum / 2 + (.022 if i % 2 else 0) + .02), (-s * a, 0, R.uniform(-.012, .012)), vive=.01)
    caja((2 * W + 1.1, .24, .03), (0, .08, z0 + cum + .1), (.5, 0, 0), vive=.01); caja((2 * W + 1.1, .24, .03), (0, -.08, z0 + cum + .11), (-.5, 0, 0), vive=.01)
    for i in range(23): caja((.235, 2 * D - .1, .04), (-W + .16 + i * .243, 0, .0), (0, 0, R.uniform(-.006, .006)), vive=.008)
@pieza
def puerta_cabana():
    """hoja de tablas; la bisagra en x = 0, hacia +X; 0,92 × 2,0"""
    for i in range(5): caja((.178, .035, 1.98 + R.uniform(-.03, .01)), (.092 + i * .183, 0, 1.0), vive=.006)
    for z in (.35, 1.65): caja((.86, .03, .12), (.46, .032, z), vive=.005)
    caja((1.35, .028, .11), (.46, .032, 1.0), (0, -.96, 0), vive=.005); caja((.03, .05, .22), (.85, -.03, 1.02), m="oxido", vive=.002)
@pieza
def puente():
    """Un pino caído que cruza el barranco: 9,6 m a lo largo de X, la parte de arriba aplanada a hachazos a z = 0,28."""
    s = 5.5; N = 26; n = 15; vs = []; fs = []
    for i in range(N + 1):
        x = -4.9 + 9.8 * i / N; r = .34 - .11 * i / N + .015 * noise.noise(Vector((x * 1.3, 2, s)))
        for k in range(n):
            t = TAU * k / n; q = 1 + .09 * noise.noise(Vector((math.cos(t) * 1.6 + s, math.sin(t) * 1.6, x * .8))); y, z = math.cos(t) * r * q, math.sin(t) * r * q; vs.append((x, y * 1.08, min(z, .235 + .012 * noise.noise(Vector((x * 6, y * 9, 0))))))
        if i: fs += [((i - 1) * n + k, i * n + k, i * n + (k + 1) % n, (i - 1) * n + (k + 1) % n) for k in range(n)]
    fs += [tuple(range(n)), tuple(range(N * n + n - 1, N * n - 1, -1))]; alta(vs, fs, "corteza", True)
    for i in range(13):
        x = R.uniform(-4.2, 4.5); a = R.choice((-1, 1)) * R.uniform(.5, 1.25) - PI / 2; L = R.uniform(.25, 1.1); d = Vector((R.uniform(-.2, .5), math.cos(a), math.sin(a))).normalized(); b = Vector((x, 0, 0)) + d * .22; tubo([b, b + d * L * .5, b + d * L + Vector((.05, 0, .06))], .035, "corteza", 6, .2, True, .012)
    for i in range(9):                                          # la raíz arrancada
        a = TAU * i / 9 + R.uniform(-.2, .2); d = Vector((-.25, math.cos(a), math.sin(a))); b = Vector((-4.8, 0, 0)); L = R.uniform(.7, 1.35); tubo([b + d * .15, b + d * L * .5 + Vector((-.1, 0, 0)), b + d * L + Vector((R.uniform(-.2, .3), 0, .1))], .085, "corteza", 7, .25, True, .015)
# ================================================================================================== trampas
@pieza
def lazo():
    """lazo corredizo en el suelo (0,62 m), con la estaca y la cuerda que sube"""
    pts = [(.3 * math.cos(a) * (1 + .06 * math.sin(3 * a)), .3 * math.sin(a), .014 + .006 * math.sin(5 * a)) for a in [TAU * i / 26 for i in range(26)]]; soga(pts + [(.33, .03, .02), (.4, .06, .03)], .0085)
    for i in range(3): soga([(.37 + i * .018, .035, .008), (.378 + i * .018, .06, .04), (.37 + i * .018, .085, .012)], .008)
    soga([(.4, .06, .025), (.55, .1, .02), (.72, .12, .06), (.78, .12, .3)], .0085); tronco((.78, .12, -.1), (.8, .12, .36), .024, "madera", 7, 3); tronco((.78, .14, .3), (.66, .11, .27), .013, "madera", 6, 2)
@pieza
def lazo_colgado():
    """el lazo ya cerrado en un tobillo y la cuerda hacia arriba (2,6 m); el origen, en el tobillo"""
    for i in range(3): soga([(.055 * math.cos(a), .06 * math.sin(a), i * .014) for a in [TAU * k / 12 for k in range(13)]], .0085)
    soga([(0, .06, .03), (0, .03, .12), (0, 0, .3), (0, 0, 2.6)], .0085)
@pieza
def estacas():
    """fondo del hoyo: once estacas afiladas"""
    for i in range(11):
        a = TAU * i / 11 * 1.0 + R.uniform(-.2, .2); d = R.uniform(.15, .72); x, y = d * math.cos(a), d * math.sin(a); h = R.uniform(.42, .72); L = Vector((R.uniform(-.1, .1), R.uniform(-.1, .1), 1)); b = Vector((x, y, -.05)); tubo([b, b + L * h * .72, b + L * h], .034, "madera", 7, .15, True, .004) if False else (tubo([b, b + L * h * .7], .033, "corteza", 7, .15), tubo([b + L * h * .7, b + L * h], .032, "madera", 7, .1, True, .003))
@pieza
def tapa_hoyo():
    """ramas cruzadas que tapan un hoyo de 1,9 m (las hojas las pone el juego)"""
    for i in range(11): y = -.95 + i * .19; tronco((-1.12, y + R.uniform(-.05, .05), .02), (1.12, y + R.uniform(-.05, .05), .02), R.uniform(.012, .022), n=6, k=5)
    for i in range(9): x = -.9 + i * .22; tronco((x + R.uniform(-.08, .08), -1.1, .045), (x + R.uniform(-.08, .08), 1.1, .045), R.uniform(.009, .016), n=5, k=5)
@pieza
def tronco_ariete():
    """tronco de 1,9 m con estacas, colgado de dos cuerdas de 3,4 m; el origen, arriba, donde cuelga"""
    H = 3.4; tronco((0, -.95, -H), (0, .95, -H), .17, n=12, k=7)
    for y in (-.62, .62): soga([(0, y * .55, 0), (0, y, -H + .16)], .014); soga([(.18 * math.cos(a), y, -H + .18 * math.sin(a)) for a in [TAU * k / 14 for k in range(15)]], .013)
    for i in range(8): y = -.8 + i * .23; a = R.uniform(-.5, .5); d = Vector((math.cos(a), R.uniform(-.1, .1), math.sin(a))); b = Vector((0, y, -H)) + d * .13; tubo([b, b + d * .2], .02, "madera", 6, .1, True, .002)
@pieza
def hilo():
    """cuerda fina a ras de suelo, 2 m a lo largo de X, a 0,16 m, entre dos estaquillas"""
    soga([(-1.0, 0, .17), (-.5, 0, .155), (0, 0, .15), (.5, 0, .155), (1.0, 0, .17)], .0035)
    for s in (-1, 1): tronco((1.0 * s, 0, -.1), (1.0 * s, .01, .26), .014, n=6, k=2)
@pieza
def campanas():
    """ristra de latas y cencerros en una cuerda de 2,2 m a lo largo de X, a 0,9 m"""
    pts = [(-1.1 + 2.2 * i / 14, 0, .95 - .16 * math.sin(PI * i / 14)) for i in range(15)]; soga(pts, .006)
    for i in range(2, 13, 2):
        x, _, z = pts[i]; soga([(x, 0, z), (x, 0, z - .05)], .003); r = R.uniform(.03, .045); h = R.uniform(.07, .1); vs = []; fs = []
        for k, (a, b) in enumerate(((.001, z - .05), (r * .7, z - .052), (r, z - .05 - h), (r * .93, z - .05 - h), (r * .62, z - .058))):
            vs += [(x + a * math.cos(TAU * j / 12), a * math.sin(TAU * j / 12), b) for j in range(12)]
            if k: fs += [((k - 1) * 12 + j, k * 12 + j, k * 12 + (j + 1) % 12, (k - 1) * 12 + (j + 1) % 12) for j in range(12)]
        alta(vs, fs, "oxido", True)
@pieza
def red():
    """red de cuerda extendida en el suelo, 2,2 × 2,2, algo arrugada"""
    n = 9; f = lambda i, j: (-1.1 + 2.2 * i / n + .04 * noise.noise(Vector((i * .9, j * .7, 3))), -1.1 + 2.2 * j / n + .04 * noise.noise(Vector((i * .8, j * .9, 7))), .02 + .03 * abs(noise.noise(Vector((i * .6, j * .6, 1)))))
    for i in range(n + 1): soga([f(i, j) for j in range(n + 1)], .0055 if 0 < i < n else .011)
    for j in range(n + 1): soga([f(i, j) for i in range(n + 1)], .0055 if 0 < j < n else .011)
@pieza
def red_cerrada():
    """la red ya cerrada, como un saco colgado: 1,5 m de alto, el origen arriba"""
    n = 12; m = 9; rad = lambda t: .06 + .62 * math.sin(PI * min(1, t * 1.06)) ** .7 if t < .94 else .3 * (1 - t) / .06 + .02
    f = lambda i, j: (rad(j / m) * math.cos(TAU * i / n + j * .12), rad(j / m) * math.sin(TAU * i / n + j * .12), -1.55 * j / m)
    for i in range(n): soga([f(i, j) for j in range(m + 1)], .006)
    for j in range(1, m): soga([f(i, j) for i in range(n + 1)], .006)
    soga([(0, 0, 0), (0, 0, 1.8)], .012)
@pieza
def alambre():
    """tramo de 3 m de alambre de púas (a lo largo de X), tres hilos a 0,28, 0,62 y 1,0, y un poste en cada punta"""
    for s in (-1, 1): tronco((1.5 * s, 0, -.2), (1.5 * s + .03, .02, 1.25), .045, n=8, k=4)
    for z in (.28, .62, 1.0):
        pts = [(-1.5 + 3 * i / 24, .012 * math.sin(i * 2.4), z - .045 * math.sin(PI * i / 24) + .008 * math.cos(i * 2.4)) for i in range(25)]; tubo(pts, .0026, "oxido", 5)
        for i in range(1, 24, 2):
            p = Vector(pts[i])
            for a in (.7, 2.4): d = Vector((.25, math.cos(a), math.sin(a))) * .024; tubo([p - d, p + d], .0018, "oxido", 4)
def _cinta(n):
    """tira roja atada a un tronco de radio 1 (el juego la escala): n = 1 nudo de Nora (lazada con dos puntas) · 2 nudo de él (apretado, con una vuelta de más y un cabo)"""
    def tira(pts, an, gr=.004):
        vs = []; fs = []
        for i, p in enumerate(pts):
            p = Vector(p); d = (Vector(pts[min(i + 1, len(pts) - 1)]) - Vector(pts[max(i - 1, 0)])).normalized(); l = d.cross(Vector((0, -1, 0))).normalized() * an / 2; vs += [(p - l)[:], (p + l)[:]]
            if i: fs.append((2 * i - 2, 2 * i - 1, 2 * i + 1, 2 * i))
        alta(vs, fs, "cinta", True)
    if n == 1:
        for s in (-1, 1):
            tira([(0, -.012, 0), (.05 * s, -.03, .035), (.085 * s, -.03, .02), (.06 * s, -.022, -.01), (0, -.014, 0)], .03); tira([(0, -.012, 0), (.03 * s, -.018, -.07), (.055 * s, -.012, -.15), (.045 * s, -.02, -.24 - .05 * s)], .036)
        caja((.03, .022, .032), (0, -.018, 0), m="cinta", vive=.003)
    else:
        for z in (-.016, .0, .016): caja((.05, .024, .017), (0, -.016, z), (0, R.uniform(-.3, .3), 0), m="cinta", vive=.004)
        tira([(0, -.016, -.02), (.006, -.02, -.07), (-.004, -.016, -.11)], .022)
@pieza
def cinta_nora(): _cinta(1)
@pieza
def cinta_falsa(): _cinta(2)
@pieza
def generador():
    """grupo electrógeno viejo en su bastidor: 0,9 × 0,55 × 0,62. El tirador, en el nodo aparte tirador.glb"""
    for y in (-.25, .25): tubo([(-.44, y, .02), (-.44, y, .56), (-.4, y, .6), (.4, y, .6), (.44, y, .56), (.44, y, .02)], .016, "oxido", 9)
    for x in (-.42, 0, .42): tubo([(x, -.25, .05), (x, .25, .05)], .014, "oxido", 8)
    for x in (-.4, .4): tubo([(x, -.25, .6), (x, .25, .6)], .014, "oxido", 8)
    caja((.34, .3, .3), (-.2, 0, .24), m="metal", vive=.004); [caja((.36, .32, .009), (-.2, 0, .3 + i * .024), m="metal", vive=.001) for i in range(6)]
    tubo([(-.02, 0, .22), (.33, 0, .22)], .15, "metal", 20); tubo([(.33, 0, .22), (.36, 0, .22)], .13, "oxido", 20); tubo([(-.39, 0, .24), (-.36, 0, .24)], .115, "oxido", 18)
    caja((.62, .36, .16), (0, 0, .5), m="deposito", vive=.004); tubo([(.1, 0, .57), (.1, 0, .605)], .035, "metal", 14); tubo([(-.2, -.18, .3), (-.2, -.24, .3), (-.05, -.25, .28), (.1, -.25, .28)], .03, "oxido", 10)
    caja((.16, .03, .14), (.22, -.2, .33), m="metal", vive=.002); [tubo([(.18 + i * .045, -.216, .35), (.18 + i * .045, -.222, .35)], .014, "negro", 12) for i in range(3)]
@pieza
def tirador():
    """el tirador de arranque: asa en T (a lo largo de X), el origen en el asa"""
    tubo([(-.055, 0, 0), (.055, 0, 0)], .013, "negro", 10); tubo([(0, 0, 0), (0, .03, 0)], .009, "negro", 8)
if __name__ == "__main__":
    os.makedirs(SAL, exist_ok=True)
    for n, f in P.items():
        if SOLO and n not in SOLO: continue
        bpy.ops.wm.read_factory_settings(use_empty=True); OBJ.clear(); R.seed(n); f(); bpy.context.view_layer.update(); bpy.ops.object.select_all(action="DESELECT")
        for o in OBJ: o.select_set(True)
        bpy.context.view_layer.objects.active = OBJ[0]
        if len(OBJ) > 1: bpy.ops.object.join()
        o = bpy.context.object; o.name = o.data.name = n; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if o.data.materials[f.material_index].name != "cinta"]); bm.to_mesh(o.data); bm.free()
        bpy.ops.export_scene.gltf(filepath=SAL + "/" + n + ".glb", export_format="GLB", use_selection=True, export_animations=False, export_texcoords=False)
        if "ver" in sys.argv: bpy.ops.wm.save_as_mainfile(filepath="/tmp/am/bp_" + n + ".blend")
        o.data.calc_loop_triangles(); print("PIEZA %-16s %6d tri %s" % (n, len(o.data.loop_triangles), [round(x, 2) for x in o.dimensions]))
