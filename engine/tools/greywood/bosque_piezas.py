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
@pieza
def casa_vecinos():
    """La casa de los Mora: 7,8 × 5,4 m por dentro, suelo a 0,16. En Godot el frente es +Z (aquí −Y): puerta en x −1,08; tabique en x 1,0 con el paso
    en z 0,35-1,25. Ventanas: dos delante (x −2,75 y 2,0), una atrás (x −2,1) y una a la derecha (z 0). Porche delante. Los huecos, igual en mundo.gd."""
    W, D, S, H = 3.9, 2.7, .16, 2.62; G = .075
    F = [(-1.56, -.60, S, S + 2.06), (-3.25, -2.25, S + .85, S + 1.95), (1.5, 2.5, S + .85, S + 1.95)]; B = [(-2.6, -1.6, S + 1.05, S + 1.95)]; Rr = [(-.5, .5, S + .85, S + 1.95)]
    def pared(eje, fijo, a, b, hu, sg):
        """tablas solapadas por fuera, panel por dentro; eje = a lo largo de cuál va; sg = hacia dónde queda fuera"""
        def pon(u0, u1, z0, z1, off, gr, m, inc=0., v=.006):
            if u1 - u0 < .02: return
            c = (u0 + u1) / 2; t = (u1 - u0, gr, z1 - z0) if eje == "x" else (gr, u1 - u0, z1 - z0); p = (c, fijo + sg * off, (z0 + z1) / 2) if eje == "x" else (fijo + sg * off, c, (z0 + z1) / 2)
            r = (-sg * inc, 0, 0) if eje == "x" else (0, sg * inc, 0); caja(t, p, r, m, v)
        z = .02; n = 0
        while z < S + H + .02:
            z1 = z + .165; us = [(a - .09, b + .09)]
            for h0, h1, y0, y1 in hu:
                if z1 > y0 + .02 and z < y1 - .02:
                    q = []
                    for u0, u1 in us: q += [(u0, min(u1, h0)), (max(u0, h1), u1)] if u0 < h1 and u1 > h0 else [(u0, u1)]
                    us = q
            for u0, u1 in us:
                if u1 - u0 > 2.6: c = u0 + (u1 - u0) * R.uniform(.35, .65); tr = [(u0, c - .002), (c + .002, u1)]
                else: tr = [(u0, u1)]
                for p0, p1 in tr:
                    if R.random() < .035 and p1 - p0 > 1.: continue        # una tabla que falta: se ve el entramado
                    pon(p0, p1, z - .012, z1 + .02, G + .012, .018, "tabla_fuera", .085 + R.uniform(-.01, .02), .007)
            z = z1; n += 1
        pon(a - .05, b + .05, .0, S + H, G - .012, .02, "entramado") if not hu else None
        # por dentro (y el entramado, si hay huecos): a trozos alrededor de los huecos
        cor = sorted({a, b, *[h for q in hu for h in q[:2]]})
        for u0, u1 in zip(cor, cor[1:]):
            q = [h for h in hu if h[0] <= u0 + .001 and h[1] >= u1 - .001]; tz = [(S, S + H)] if not q else [(S, q[0][2]), (q[0][3], S + H)]
            for z0, z1 in tz:
                if z1 - z0 < .03: continue
                pon(u0, u1, z0, z1, -G + .01, .02, "empapelado", 0, .0)
                if hu: pon(u0, u1, z0 - (S if z0 == S else 0), z1, G - .012, .02, "entramado", 0, .0)
                if z0 == S: pon(u0, u1, S, S + .13, -G - .012, .022, "moldura_madera", 0, .001)
        for h0, h1, y0, y1 in hu:                                    # marcos
            for u in (h0, h1): pon(u - .045, u + .045, y0 - (.04 if y0 > S + .1 else 0), y1 + .05, 0, 2 * G + .075, "moldura_vieja", 0, .003)
            pon(h0 - .06, h1 + .06, y1 - .01, y1 + .09, 0, 2 * G + .085, "moldura_vieja", 0, .003); pon(h0 - .07, h1 + .07, y0 - .06, y0 + .012, 0, 2 * G + (.12 if y0 > S + .1 else .06), "moldura_vieja", 0, .003)
            if y0 > S + .1:
                c, zc = (h0 + h1) / 2, (y0 + y1) / 2; pon(c - .016, c + .016, y0, y1, 0, .035, "moldura_vieja", 0, .002); pon(h0, h1, zc - .022, zc + .022, 0, .04, "moldura_vieja", 0, .002)
                for i, (u0, u1, z0, z1) in enumerate([(h0, c, y0, zc), (c, h1, y0, zc), (h0, c, zc, y1), (c, h1, zc, y1)]):
                    if (i + int(h0 * 7)) % 3: pon(u0 + .01, u1 - .01, z0 + .01, z1 - .01, 0, .004, "vidrio", 0, .0)
    # en Blender el frente es −Y
    pared("x", -D, -W, W, F, -1); pared("x", D, -W, W, B, 1); pared("y", -W, -D, D, [], -1); pared("y", W, -D, D, [(-q[1], -q[0], q[2], q[3]) for q in Rr], 1)
    for sx in (-1, 1):
        for sy in (-1, 1): caja((.13, .13, S + H + .05), (sx * (W + .1), sy * (D + .1), (S + H) / 2), m="moldura_vieja", vive=.006)
    # tabique (x 1,0) con el paso
    for y0, y1, z0, z1 in ((-D + .07, -1.25, S, S + H), (-.35, D - .07, S, S + H), (-1.25, -.35, S + 2.06, S + H)):
        for sx in (-1, 1): caja((.02, y1 - y0, z1 - z0), (1.0 + sx * .05, (y0 + y1) / 2, (z0 + z1) / 2), m="empapelado", vive=.0)
        if z0 == S: [caja((.022, y1 - y0, .13), (1.0 + sx * .071, (y0 + y1) / 2, S + .065), m="moldura_madera", vive=.001) for sx in (-1, 1)]
    for y in (-1.25, -.35): caja((.17, .09, 2.1), (1.0, y, S + 1.05), m="moldura_vieja", vive=.003)
    caja((.18, 1.05, .1), (1.0, -.8, S + 2.1), m="moldura_vieja", vive=.003)
    # suelo, cielo raso (con un trozo caído en la cocina) y viguetas
    for i in range(33): caja((.232, 2 * D - .06, .03), (-W + .12 + i * .2362, 0, S - .016), (0, 0, R.uniform(-.003, .003)), "suelo_tablas", .004)
    caja((2 * W + .3, 2 * D + .3, S - .04), (0, 0, (S - .04) / 2 - .02), m="piedra", vive=.02)
    for x0, x1, y0, y1 in ((-W, -2.9, -D, D), (-1.5, W, -D, D), (-2.9, -1.5, -D, .9), (-2.9, -1.5, 2.1, D)): caja((x1 - x0, y1 - y0, .025), ((x0 + x1) / 2, (y0 + y1) / 2, S + H + .01), m="cielo_raso", vive=.004)
    for i in range(12): caja((.06, 2 * D + .1, .14), (-W + .3 + i * .66, 0, S + H + .1), m="entramado", vive=.006)
    for i in range(7): caja((R.uniform(.12, .4), R.uniform(.1, .3), .02), (-2.2 + R.uniform(-.6, .6), 1.5 + R.uniform(-.5, .5), S + .015 + i * .004), (R.uniform(-.1, .1), R.uniform(-.1, .1), R.uniform(0, 3)), "cielo_raso", .01)
    # tejado a dos aguas a lo largo de x, vencido por el medio
    z0 = S + H + .12; cum = 1.5; vu = .5; L = math.hypot(D + vu, cum); a = math.atan2(cum, D + vu); com = lambda x: -.13 * math.exp(-((x + .6) / 1.7) ** 2)
    for s in (-1, 1):
        for k in range(11):                                    # hiladas de tablillas
            t = (k + .5) / 11; y = s * (D + vu) * (1 - t); zz = z0 - cum * vu / (D + vu) + cum * (t + .02) + .04
            for i in range(20):
                x = -W - .42 + (i + .5 + (k % 2) * .4) * (2 * W + .84) / 20.4
                if s > 0 and (i, k) in ((5, 4), (5, 5), (6, 5), (13, 8)) or R.random() < .012: continue
                caja(((2 * W + .84) / 20.4 - .008, L / 11 + .07, .02), (x, y, zz + com(x) * t + .012 * (k % 2)), (-s * a + R.uniform(-.02, .02) + (.045 * -s), 0, R.uniform(-.02, .02)), "teja", .006)
    for i in range(6): x = -W - .42 + (i + .5) * (2 * W + .84) / 6; caja(((2 * W + .84) / 6 + .03, .22, .035), (x, .07, z0 + cum - cum * vu / (D + vu) + .1 + com(x)), (.42, 0, 0), "tabla_fuera", .008); caja(((2 * W + .84) / 6 + .03, .22, .035), (x, -.07, z0 + cum - cum * vu / (D + vu) + .11 + com(x)), (-.42, 0, 0), "tabla_fuera", .008)
    for sx in (-1, 1):                                       # hastiales y sus tablas de borde
        for i in range(27):
            y = -D - .05 + i * (2 * D + .1) / 26; h = max(.06, cum * (1 - (abs(y) + vu * .45) / (D + vu)) + .02); caja((.022, .205, h), (sx * (W + .09), y, z0 + h / 2 - .08), m="tabla_fuera", vive=.006)
        for s in (-1, 1): caja((.035, L + .05, .17), (sx * (W + .43), s * (D + vu) / 2, z0 - cum * vu / (D + vu) + cum / 2 - .02), (-s * a, 0, 0), "moldura_vieja", .008)
    # chimenea de piedra a la izquierda
    for i in range(24): q = 1. if i < 12 else .62; caja((.62 * q + R.uniform(-.03, .03), .95 * q + R.uniform(-.04, .04), .215), (-W - .42 + (1 - q) * .1, -.1, .1 + i * .205), (0, 0, R.uniform(-.03, .03)), "piedra", .02)
    # porche
    for i in range(17): caja((.232, 1.62, .032), (-3.0 + i * .24, -D - .95, S - .03), (0, 0, R.uniform(-.006, .006)), "suelo_tablas", .009) if i != 13 else None
    caja((4.15, .1, .13), (-1.08, -D - 1.74, S - .1), m="madera", vive=.01); caja((1.3, .3, .05), (-1.08, -D - 1.93, .07), m="madera", vive=.01)
    for x in (-3.0, -1.75, -.42, .85):
        caja((.1, .1, 2.2), (x, -D - 1.66, S + 1.08), (R.uniform(-.015, .015), R.uniform(-.02, .02), 0), "moldura_vieja", .008)
        if x in (-3.0, -.42):
            for z in (.45, .85): caja((1.2, .05, .07), (x + .62, -D - 1.66, S + z), (0, R.uniform(-.02, .02), 0), "moldura_vieja", .008)
            for j in range(6): caja((.035, .03, .42), (x + .16 + j * .185, -D - 1.66, S + .65), (0, R.uniform(-.05, .05), 0), "moldura_vieja", .005) if (x, j) != (-.42, 2) else None
    caja((4.1, .09, .13), (-1.08, -D - 1.66, S + 2.2), (0, .008, 0), "moldura_vieja", .01)
    for i in range(17): caja((.262, 1.92, .022), (-3.15 + i * .26, -D - 1.07, S + 2.425 + (.02 if i % 2 else 0)), (.13, 0, R.uniform(-.01, .01)), "teja", .008) if i not in (11,) else None
@pieza
def puerta_vecinos():
    """hoja de cuatro cuarterones, pintada hace mucho; bisagra en x = 0, hacia +X; 0,92 × 2,02"""
    for x, w in ((.055, .11), (.865, .11), (.46, .09)): caja((w, .042, 2.0), (x, 0, 1.01), m="puerta_pintada", vive=.003)
    for z, h in ((.11, .2), (.98, .2), (1.94, .15)): caja((.86, .044, h), (.46, 0, z), m="puerta_pintada", vive=.003)
    for x in (.26, .66):
        for z, h in ((.55, .7), (1.47, .82)): caja((.33, .018, h), (x, 0, z), m="puerta_pintada", vive=.004)
    for s in (-1, 1): tubo([(.855, s * .02, .98), (.855, s * .06, .98)], .012, "oxido", 10); tubo([(.855, s * .055, .98), (.855, s * .075, .98)], .027, "oxido", 14)
@pieza
def buzon():
    """buzón de camino: poste torcido y caja de chapa abombada con el nombre; la boca hacia −Y y las letras a los dos lados"""
    caja((.095, .095, 1.12), (0, .02, .53), (.03, .05, 0), vive=.008); caja((.09, .5, .06), (.05, -.02, 1.06), (0, .05, 0), vive=.006); caja((.07, .34, .06), (.03, -.13, .93), (.8, 0, 0), vive=.005)
    n = 14; L = .5; w = .095; vs = []; fs = []; per = [(-w, 0)] + [(-w * math.cos(PI * i / n), .115 + w * math.sin(PI * i / n)) for i in range(n + 1)] + [(w, 0)]; m = len(per)
    for y in (-L / 2, 0, L / 2): vs += [(x * (1 + .03 * noise.noise((x * 9, y * 9, z * 9))) + .055, y - .02, z + 1.095 + .008 * noise.noise((x * 14, y * 7, z * 11))) for x, z in per]
    for r_ in range(2):
        for i in range(m): j = (i + 1) % m; o = r_ * m; fs.append((o + i, o + j, o + m + j, o + m + i))
    fs += [tuple(range(m - 1, -1, -1)), tuple(range(2 * m, 3 * m))]; alta(vs, fs, "oxido")
    a = [(x * 1.08 + .055, -L / 2 - .024, (z - .1) * 1.05 + 1.193) for x, z in per]; b = [(x, y - .012, z) for x, y, z in a]; M_ = Matrix.Translation((.055, -L / 2 - .02, 1.09)) @ Matrix.Rotation(-.5, 4, "X") @ Matrix.Translation((-.055, L / 2 + .02, -1.09))      # la tapa, caída
    alta([(M_ @ Vector(q))[:] for q in b + a], [tuple(range(m)), tuple(range(2 * m - 1, m - 1, -1))] + [(i, m + i, m + (i + 1) % m, (i + 1) % m) for i in range(m)], "oxido")
    for sx in (-1, 1):
        c = bpy.data.curves.new("t", "FONT"); c.body = "MORA"; c.size = .115; c.extrude = .0012; c.align_x = "CENTER"; o = bpy.data.objects.new("t", c); bpy.context.collection.objects.link(o)
        o.matrix_world = Matrix.Translation((.055 + sx * (w + .0035), -.02, 1.125)) @ Matrix.Rotation(sx * PI / 2, 4, "Z") @ Matrix.Rotation(PI / 2, 4, "X"); bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); me.transform(o.matrix_world); me.materials.clear(); me.materials.append(mat("letras")); q = bpy.data.objects.new("l", me); bpy.context.collection.objects.link(q); bpy.data.objects.remove(o); OBJ.append(q)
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
        bpy.ops.export_scene.gltf(filepath=SAL + "/" + n + ".glb", export_format="GLB", use_selection=True, export_animations=False, export_texcoords=n in ("rueda_cifra",))
        if "ver" in sys.argv: bpy.ops.wm.save_as_mainfile(filepath="/tmp/am/bp_" + n + ".blend")
        o.data.calc_loop_triangles(); print("PIEZA %-16s %6d tri %s" % (n, len(o.data.loop_triangles), [round(x, 2) for x in o.dimensions]))
