"""Las piezas de las misiones de GREYWOOD (misiones.gd), modeladas en Blender. python3 misiones_piezas.py <engine> [solo=a,b] [ver] → greywood/misiones/<pieza>.glb
Usa las herramientas de bosque_piezas.py. Ejes: Z arriba, −Y hacia delante (+Z en Godot). Materiales por nombre (misiones.gd, _mat)."""
import os, sys
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "bosque_piezas.py")).read(); exec(src[:src.index("# ================================================================================================== construcciones")]); SAL = E + "/greywood/misiones"
def torno(per, m="metal", n=20, p=(0, 0, 0), eje="Z", rug=0.):
    """perfil [(radio, alto)] girado alrededor de un eje"""
    vs = []; fs = []; s = R.uniform(0, 99)
    for i, (r, h) in enumerate(per):
        for k in range(n):
            t = TAU * k / n; q = 1 + rug * noise.noise(Vector((math.cos(t) * 2 + s, math.sin(t) * 2, h * 20))); a, b = math.cos(t) * r * q, math.sin(t) * r * q
            v = {"Z": (a, b, h), "Y": (a, h, b), "X": (h, a, b)}[eje]; vs.append((v[0] + p[0], v[1] + p[1], v[2] + p[2]))
        if i: fs += [((i - 1) * n + k, i * n + k, i * n + (k + 1) % n, (i - 1) * n + (k + 1) % n) for k in range(n)]
    fs += [tuple(range(n)), tuple(range(len(vs) - 1, len(vs) - n - 1, -1))]; return alta(vs, fs, m, True)
def aro(r, g, m="metal", p=(0, 0, 0), eje="Y", n=28):
    """anillo cerrado, sin costura"""
    vs = []; fs = []; K_ = 8
    for i in range(n):
        t = TAU * i / n
        for k in range(K_):
            u = TAU * k / K_; q = r + g * math.cos(u); a, b, c = math.cos(t) * q, math.sin(t) * q, g * math.sin(u); v = {"Z": (a, b, c), "Y": (a, c, b), "X": (c, a, b)}[eje]; vs.append(tuple(x + y for x, y in zip(v, p)))
        fs += [(i * K_ + k, ((i + 1) % n) * K_ + k, ((i + 1) % n) * K_ + (k + 1) % K_, i * K_ + (k + 1) % K_) for k in range(K_)]
    return alta(vs, fs, m, True)
@pieza
def piedra_afilar():
    caja((.27, .085, .03), (0, 0, .015), vive=.003); caja((.215, .062, .03), (0, 0, .043), m="piedra_f", vive=.0025); [caja((.02, .09, .012), (s * .118, 0, .035), vive=.002) for s in (-1, 1)]
@pieza
def lima():
    caja((.2, .021, .0055), (.05, 0, .012), m="metal", vive=.0006); tubo([(-.05, 0, .012), (-.075, 0, .012)], .004, "metal"); torno([(.008, -.17), (.0145, -.155), (.0125, -.11), (.0145, -.08), (.009, -.068)], "madera", 14, (0, 0, .014), "X")
@pieza
def aceitera():
    torno([(.046, 0), (.05, .008), (.05, .03), (.03, .075), (.012, .092), (.0085, .1)], "oxido", 22); tubo([(0, 0, .098), (.012, 0, .14), (.06, 0, .2), (.09, 0, .225)], .0055, "metal", 9, r2=.0028); tubo(bez((-.045, 0, .02), (-.11, 0, .05), (-.03, 0, .085)), .0045, "metal", 8)
@pieza
def percha():
    r = .0016; tubo([(-.2, 0, 0), (.2, 0, 0)], r, "metal", 6); tubo([(-.2, 0, 0), (0, 0, .09)], r, "metal", 6); tubo([(.2, 0, 0), (0, 0, .09)], r, "metal", 6); tubo([(0, 0, .09), (0, 0, .115)] + [(.022 * math.cos(a) + .0, 0, .137 + .022 * math.sin(a)) for a in [-PI / 2 + PI * 1.35 * i / 10 for i in range(11)]], r, "metal", 6)
@pieza
def gancho_alambre():
    """el alambre ya doblado: el gancho en el origen, el alambre sube 0,7 m"""
    r = .0016; tubo([(.012, 0, .014)] + [(.011 * math.cos(a), 0, .011 * math.sin(a)) for a in [-PI * 0 - PI * i / 8 for i in range(9)]] + [(-.011, 0, .03), (0, 0, .06), (0.004, 0, .3), (-.003, 0, .5), (0, 0, .72)], r, "metal", 6)
@pieza
def iman():
    n = 14; c = [(-.022, 0), (-.022, .02)] + [(.022 * math.cos(PI - PI * i / n), .034 + .022 * math.sin(PI - PI * i / n)) for i in range(n + 1)] + [(.022, .02), (.022, 0)]; vs = []; fs = []
    for i, (x, z) in enumerate(c):
        a, b = c[max(0, i - 1)], c[min(len(c) - 1, i + 1)]; d = Vector((b[0] - a[0], 0, b[1] - a[1])).normalized(); q = Vector((-d.z, 0, d.x)); vs += [(Vector((x, 0, z)) + q * math.cos(TAU * k / 8) * .008 + Vector((0, math.sin(TAU * k / 8) * .008, 0)))[:] for k in range(8)]
        if i: fs += [((i - 1) * 8 + k, i * 8 + k, i * 8 + (k + 1) % 8, (i - 1) * 8 + (k + 1) % 8) for k in range(8)]
    alta(vs, fs, "rojo_v", True); [caja((.017, .017, .016), (s * .022, 0, .004), m="metal", vive=.0008) for s in (-1, 1)]
@pieza
def anillo(): aro(.0095, .0016, "laton", (0, 0, .0095)); torno([(.003, 0), (.0042, .002), (.0025, .004)], "vidrio_c", 8, (0, 0, .02))
@pieza
def mechero(): caja((.036, .012, .034), (0, 0, .017), m="laton", vive=.0006); caja((.036, .0125, .018), (0, 0, .0445), m="laton", vive=.0006); tubo([(.019, 0, .036), (.019, 0, .042)], .002, "metal", 6)
@pieza
def antena():
    for i, (a, r) in enumerate(((0, .006), (.28, .0045), (.52, .0032), (.74, .002))): tubo([(0, 0, a), (0, 0, a + .29)], r, "metal", 8)
    torno([(.012, -.02), (.014, 0), (.01, .015)], "baquelita", 12); torno([(.004, 1.025), (.005, 1.03), (.002, 1.036)], "metal", 8)
@pieza
def cuna():
    """cuña de leño: 0,34 de larga, la punta en +X"""
    vs = [(-.17, -.05, 0), (-.17, .05, 0), (-.17, .055, .11), (-.17, -.055, .11), (.17, -.045, 0), (.17, .045, 0), (.17, .045, .012), (.17, -.045, .012)]; alta([(Vector(v) + noise.noise_vector(Vector(v) * 9) * .008)[:] for v in vs], [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (3, 0, 4, 7)], "madera"); tubo([(-.172, 0, .055), (-.176, 0, .055)], .05, "corteza", 11, .3)
@pieza
def mazo():
    """mazo de leña: el origen en el puño, el mango a lo largo de X hasta la cabeza (a 0,2 m), que golpea por ±Y"""
    tubo([(-.085, 0, 0), (-.08, 0, 0), (-.02, 0, .001), (.08, 0, .0), (.26, 0, 0)], .0165, "corteza", 12)
    torno([(.0, -.072), (.034, -.074), (.043, -.066), (.0475, -.03), (.0465, .02), (.044, .066), (.035, .074), (.0, .072)], "madera", 14, (.2, 0, 0), "Y", rug=.05)
@pieza
def manivela():
    """el eje entra por −Y; el brazo hacia +X y el mango hacia −Y"""
    caja((.05, .09, .05), (0, 0, 0), m="oxido", vive=.002); caja((.34, .022, .042), (.17, -.045, 0), m="oxido", vive=.003); tubo([(.32, -.05, 0), (.32, -.2, 0)], .0145, "madera", 12, .08); tubo([(.32, -.2, 0), (.32, -.207, 0)], .018, "oxido", 12)
@pieza
def lata_grasa(): torno([(.048, 0), (.05, .003), (.05, .062), (.052, .064), (.052, .068), (.047, .068), (.047, .055)], "oxido", 24); torno([(.046, .05), (.03, .056), (.012, .052)], "grasa", 16, rug=.1)
@pieza
def papel_arrugado():
    """hojas de periódico hechas bolas"""
    for s, (x, y, z, r) in enumerate(((-.075, .01, .04, .042), (.02, -.03, .038, .04), (.085, .02, .035, .038), (-.01, .035, .078, .036), (.05, -.005, .083, .03))):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1); o = bpy.context.object; vs = []
        for v in o.data.vertices:
            p = Vector(v.co); k = 1 - .55 * abs(noise.noise(p * 2.1 + Vector((s * 9, 0, 0)))) - .3 * abs(noise.noise(p * 4.6 + Vector((0, s * 5, 0)))); vs.append((x + p.x * r * k * 1.25, y + p.y * r * k * 1.25, z + p.z * r * k * 1.15))
        fs = [tuple(p.vertices) for p in o.data.polygons]; bpy.data.objects.remove(o); alta(vs, fs, "papel")
@pieza
def cubo_brea():
    """cubo de cinc viejo con brea dura dentro (a 0,2 m) y chorreones por fuera"""
    torno([(.11, .004), (.112, 0), (.116, .004), (.116, .02), (.113, .022), (.142, .255), (.149, .257), (.149, .266), (.142, .268), (.138, .262), (.11, .03)], "oxido", 30)
    torno([(.131, .196), (.1, .203), (.05, .2), (.0, .204)], "brea", 26, rug=.03)
    for a, z in ((.4, .12), (1.1, .16), (2.9, .08), (4.4, .14), (5.2, .19)):
        r0 = .1445; tubo([(math.cos(a) * r0, math.sin(a) * r0, .262), (math.cos(a) * (r0 - .002), math.sin(a) * (r0 - .002), .23), (math.cos(a) * (.114 + .13 * z), math.sin(a) * (.114 + .13 * z), z)], .009, "brea", 8, r2=.004)
    for s in (-1, 1): torno([(.012, .0), (.014, .004), (.008, .008)], "metal", 12, (s * .15, 0, .235), "X")
    tubo([(-.153, 0, .235)] + [(-.153 * math.cos(PI * i / 14), -.06 - .02 * math.sin(PI * i / 14), .235 + .012 - .1 * math.sin(PI * i / 14) * .55) for i in range(1, 14)] + [(.153, 0, .235)], .0032, "metal", 7)
@pieza
def palo(): tronco((-.32, 0, .02), (.32, 0, .02), .0185, n=9, k=8, comba=.08)
@pieza
def campanilla_base():
    """soporte de pared: la espalda en y=0, el muelle sale hacia −Y; la campana cuelga del nodo campanilla_campana en (0, −.17, −.075)"""
    caja((.055, .008, .15), (0, -.004, 0), m="laton", vive=.0008); [torno([(.005, 0), (.005, .003)], "oxido", 8, (0, -.012, z), "Y") for z in (-.055, .055)]
    pts = [(-.012 * 0, -.01, .03)]; r = lambda i: .012 + .0016 * i; pts += [(math.sin(a) * (.03 - .0011 * a), -.045 - math.cos(a) * (.03 - .0011 * a), .03) for a in [i * .4 for i in range(40)]]; [tubo([(x, y, z + dz) for x, y, z in pts], .0016, "metal", 6) for dz in (-.004, 0, .004)]
    tubo(bez((0, -.07, .03), (0, -.17, .05), (0, -.17, -.03), 12), .0032, "metal", 8); tubo([(.012, -.01, -.06), (.012, -.03, -.12), (.01, -.01, -.8)], .0024, "cuerda", 6)
@pieza
def campanilla_campana():
    """la campana; cuelga del origen; el badajo asoma abajo (−.09)"""
    torno([(.004, 0), (.012, -.004), (.02, -.012), (.026, -.032), (.032, -.052), (.045, -.07), (.049, -.076), (.046, -.077), (.036, -.066), (.024, -.04), (.012, -.012)], "laton", 26); tubo([(0, 0, -.01), (0, 0, -.074)], .0016, "metal", 6); torno([(.002, -.095), (.008, -.09), (.009, -.083), (.005, -.075)], "laton", 12)
@pieza
def lana(): [aro(.034 + .001 * (i % 3), .0032, "lana", (0, 0, .038), "XYZ"[i % 3], 20) for i in range(3)]; torno([(.002, .0), (.02, .008), (.034, .03), (.034, .046), (.02, .068), (.002, .076)], "lana", 16, rug=.12); [tubo([(.036 * math.cos(t) * math.cos(a) , .036 * math.sin(t), .038 + .036 * math.cos(t) * math.sin(a)) for t in [TAU * k / 18 for k in range(19)]], .0026, "lana", 6) for a in [PI * i / 9 for i in range(9)]]
@pieza
def carrete_hilo(): torno([(.014, 0), (.014, .004), (.008, .006), (.008, .034), (.014, .036), (.014, .04)], "madera", 16); torno([(.0085, .006), (.012, .009), (.012, .031), (.0085, .034)], "negro", 16); tubo([(.013, .004, .02), (.017, .006, .044)], .0006, "metal", 5, r2=.0002)
@pieza
def garfio():
    tubo([(0, 0, .12), (0, 0, .03), (.004, 0, .008)] + [(.026 - .026 * math.cos(a), 0, .0 - .026 * math.sin(a)) for a in [PI * i / 9 for i in range(1, 10)]] + [(.055, 0, .016)], .0048, "oxido", 9, r2=.0022); aro(.014, .0036, "oxido", (0, 0, .134))
@pieza
def montaplatos_carro():
    """el carro: 0,46 × 0,36 × 0,44, abierto por delante; el gancho de arriba en (0, 0, .5)"""
    for z in (.008, .43): caja((.46, .36, .016), (0, 0, z), vive=.003)
    for s in (-1, 1): caja((.014, .36, .42), (s * .223, 0, .22), vive=.003)
    caja((.45, .014, .42), (0, .172, .22), vive=.003); caja((.44, .33, .012), (0, 0, .2), vive=.003); aro(.03, .005, "oxido", (0, 0, .47)); tubo([(-.12, 0, .44), (0, 0, .447), (.12, 0, .44)], .008, "oxido", 8)
@pieza
def montaplatos_marco():
    """el hueco en la pared: 0,56 × 0,86 por dentro, la espalda en y=0 y 0,42 de fondo hacia +Y (se mete en la pared); marco por delante"""
    W, H, D = .28, .86, .42
    for s in (-1, 1): caja((.012, D, H), (s * W, D / 2, H / 2), m="negro_h", vive=.001); caja((.085, .03, H + .17), (s * (W + .04), -.013, H / 2), m="moldura_madera", vive=.002)
    caja((W * 2, .012, H), (0, D, H / 2), m="negro_h", vive=.001); caja((W * 2 + .17, .03, .085), (0, -.013, H + .043), m="moldura_madera", vive=.002); caja((W * 2 + .2, .06, .04), (0, -.02, -.02), m="moldura_madera", vive=.002); torno([(.045, -.012), (.05, -.006), (.05, .006), (.045, .012)], "oxido", 22, (.0, .2, H - .06), "Y")
@pieza
def montaplatos_mueble():
    """la columna de madera del montaplatos: 0,78 × 0,46 × 3,5, la espalda en y=0; el hueco, de z .9 a 1.76, abierto hacia −Y"""
    W, D = .39, .46
    for a, b in ((0, .88), (1.78, 3.5)): caja((W * 2, .02, b - a), (0, -D, (a + b) / 2), m="moldura_madera", vive=.002); [caja((.2, .012, (b - a) * .7), (x, -D - .012, (a + b) / 2), m="moldura_madera", vive=.002) for x in (-.2, .2)]
    for s in (-1, 1): caja((.02, D, 3.5), (s * W, -D / 2, 1.75), m="moldura_madera", vive=.002)
@pieza
def bombilla_flash(): torno([(.0085, 0), (.0095, .002), (.0095, .017), (.008, .019)], "laton", 16); torno([(.008, .019), (.013, .026), (.0165, .038), (.0145, .052), (.007, .061), (.001, .063)], "vidrio_c", 18)
@pieza
def barra_gato():
    tubo([(-.3, 0, .012), (.24, 0, .012), (.29, 0, .02), (.33, 0, .042)], .0115, "oxido", 10); caja((.06, .03, .008), (.345, 0, .052), (0, -.7, 0), m="oxido", vive=.001)
@pieza
def llave_bujia(): tubo([(0, 0, 0), (0, 0, .11)], .0125, "metal", 6); tubo([(-.075, 0, .1), (.075, 0, .1)], .0045, "metal", 9)
@pieza
def bujia():
    """la rosca abajo (origen en el asiento)"""
    torno([(.0055, -.019), (.0065, -.018), (.0065, 0), (.0105, 0), (.0105, .004), (.0095, .005)], "metal", 18); tubo([(0, 0, .004), (0, 0, .014)], .0125, "metal", 6); torno([(.0075, .014), (.007, .03), (.0055, .046), (.0035, .048), (.0035, .055), (.003, .057)], "loza_b", 16); tubo([(0, 0, -.018), (0, 0, -.0225)], .0014, "negro", 6); tubo([(.005, 0, -.018), (.005, 0, -.025), (0, 0, -.026)], .0013, "metal", 6)
@pieza
def cepillo_alambre():
    caja((.2, .026, .013), (.0, 0, .03), vive=.003); [tubo([(.03 + i * .0085, -.008 + j * .008, .024), (.03 + i * .0085 + R.uniform(-.003, .003), -.008 + j * .008 + R.uniform(-.003, .003), .002)], .0011, "metal", 4) for i in range(8) for j in range(3)]
@pieza
def valvula():
    """volante: el eje a lo largo de Y, la cara hacia −Y; radio .115"""
    aro(.115, .0115, "rojo_o", n=34); [tubo([(0, 0, 0), (math.cos(a) * .11, 0, math.sin(a) * .11)], .0075, "rojo_o", 8) for a in [TAU * i / 5 for i in range(5)]]; torno([(.02, -.02), (.024, -.012), (.024, .012), (.014, .02), (.011, .09)], "oxido", 14, eje="Y")
@pieza
def tuberia_valvula():
    """la tubería: baja por la pared (la espalda en y=0) con la válvula en (0, −.17, 0) y el manómetro en (0, −.1, .34)"""
    tubo([(0, -.08, -1.1), (0, -.08, 1.35)], .036, "oxido", 16); [torno([(.036, z - .02), (.056, z - .02), (.056, z + .02), (.036, z + .02)], "oxido", 18, (0, -.08, 0)) for z in (-.17, .17, .75)]; torno([(.055, -.12), (.062, -.06), (.062, .06), (.055, .12)], "oxido", 18, (0, -.08, 0)); tubo([(0, -.08, 0), (0, -.15, 0)], .03, "oxido", 12); tubo([(0, -.08, .34), (0, -.105, .34)], .014, "laton", 10)
    [caja((.12, .06, .02), (0, -.04, z), m="oxido", vive=.002) for z in (-.75, 1.1)]
@pieza
def manometro(): torno([(.066, .012), (.07, .008), (.07, -.022), (.066, -.026), (.061, -.022), (.061, -.016)], "laton", 32, eje="Y"); torno([(.0605, -.0155), (.0605, -.0165)], "esfera", 32, eje="Y")
@pieza
def aguja_mano(): caja((.0035, .0015, .05), (0, 0, .02), m="negro", vive=.0001); torno([(.006, -.002), (.006, .002)], "negro", 12, eje="Y")
@pieza
def caja_cables():
    """caja de registro abierta: la espalda en y=0; bornes a la izquierda (x −.1) y a la derecha (x +.1) en z .12, .04, −.04, −.12"""
    W, H, D = .17, .21, .1
    caja((W * 2, .006, H * 2), (0, -.003, 0), m="gris_e", vive=.0005)
    for s in (-1, 1): caja((.006, D, H * 2), (s * W, -D / 2, 0), m="gris_e", vive=.0005); caja((W * 2, D, .006), (0, -D / 2, s * H), m="gris_e", vive=.0005)
    caja((W * 2, .006, H * 2), (-W - W * .42, -D - W * .9, 0), (0, 0, 2.0), m="gris_e", vive=.0005)
    for s in (-1, 1):
        caja((.05, .02, .33), (s * .115, -.016, 0), m="baquelita", vive=.0005)
        for i in range(4): z = .12 - .08 * i; torno([(.011, 0), (.011, -.01), (.008, -.013)], "laton", 14, (s * .115, -.026, z), "Y"); caja((.014, .0025, .002), (s * .115, -.0395, z), m="negro", vive=.0001)
@pieza
def palanca_corte(): caja((.05, .02, .14), (0, -.01, 0), m="baquelita", vive=.0006); tubo([(0, -.02, 0), (0, -.13, .0)], .007, "metal", 9); torno([(.009, -.13), (.016, -.145), (.016, -.17), (.008, -.18)], "rojo_v", 14, eje="Y")
@pieza
def guantes():
    for s in (-1, 1):
        o = (s * .07, s * .01, .012); caja((.085, .1, .02), o, (0, 0, s * .15), m="goma", vive=.004); caja((.1, .1, .024), (o[0], o[1] - .09, .013), (0, 0, s * .1), m="goma", vive=.005)
        for i in range(4): tubo([(o[0] - .031 + i * .021, o[1] + .045, .012), (o[0] - .033 + i * .022, o[1] + .1 + (.012 if i in (1, 2) else 0), .01)], .0098, "goma", 9)
        tubo([(o[0] - s * .035, o[1] - .02, .012), (o[0] - s * .075, o[1] + .035, .011)], .011, "goma", 9)
@pieza
def alicates(): [tubo([(s * .004, .055, .008), (s * .009, .02, .008), (-s * .012, -.02, .008), (-s * .022, -.12, .008)], .0062, "goma" if False else "metal", 8) for s in (-1, 1)]; [tubo([(-s * .014, -.035, .008), (-s * .022, -.12, .008)], .0085, "goma", 9) for s in (-1, 1)]; torno([(.011, .0), (.011, .017)], "metal", 14, (0, .002, 0))
def placa(c, g, m="metal", vive=.0008, z=0.):
    """contorno (x, y) con grosor y los cantos matados: una pieza de acero forjado"""
    n = len(c); cx = sum(x for x, _ in c) / n; cy = sum(y for _, y in c) / n; f = lambda k: [(x + (cx - x) / max(1e-6, math.hypot(cx - x, cy - y)) * k, y + (cy - y) / max(1e-6, math.hypot(cx - x, cy - y)) * k) for x, y in c]
    d = f(vive); vs = [(x, y, z - g / 2) for x, y in d] + [(x, y, z - g / 2 + vive) for x, y in c] + [(x, y, z + g / 2 - vive) for x, y in c] + [(x, y, z + g / 2) for x, y in d]
    return alta(vs, [tuple(range(n - 1, -1, -1)), tuple(range(3 * n, 4 * n))] + [(r * n + i, r * n + (i + 1) % n, (r + 1) * n + (i + 1) % n, (r + 1) * n + i) for r in range(3) for i in range(n)], m)
def _cortaalambres(s):
    """media tijera de cortaalambres: el perno en el origen, la boca hacia +Y (−Z en Godot), los mangos de goma roja hacia −Y. Gira sobre Z."""
    q = lambda l: [(x * s, y) for x, y in (l if s > 0 else l[::-1])]
    placa(q([(.0006, .047), (.0045, .049), (.0105, .038), (.0145, .021), (.0135, .004), (.0098, -.009), (.0, -.0125), (-.0098, -.013), (-.0118, -.004), (-.0085, .0065), (-.002, .0115), (.0006, .0135)]), .0115 if s > 0 else .0104, "metal", .0011)
    placa(q([(.0002, .045), (.0022, .044), (.0032, .016), (.0002, .0155)]), .0085, "laton" if False else "metal", .0004)
    tubo([(-s * .0085, -.008, 0), (-s * .0125, -.024, 0), (-s * .0165, -.042, 0)], .0056, "metal", 9)
    tubo([(-s * .0155, -.036, 0), (-s * .0195, -.056, 0), (-s * .0215, -.082, 0), (-s * .0195, -.112, 0), (-s * .0185, -.137, 0)], .0083, "rojo_v", 11, r2=.0072); torno([(.0104, -.0405), (.0112, -.0385), (.0104, -.0355)], "rojo_v", 12, (-s * .0157, 0, 0), "Y")
@pieza
def cortaalambres_a(): _cortaalambres(1); torno([(.0062, .0052), (.0068, .0066), (.0052, .0078), (.001, .008)], "metal", 14); torno([(.0062, -.0078), (.0066, -.0062), (.006, -.0052)], "metal", 14)
@pieza
def cortaalambres_b(): _cortaalambres(-1)
@pieza
def cortaalambres(): _cortaalambres(1); _cortaalambres(-1); torno([(.0062, .0052), (.0068, .0066), (.0052, .0078), (.001, .008)], "metal", 14)
def _lata(h, r, abo, tapa):
    """una lata vieja colgada boca abajo de un agujero del fondo: el origen, el nudo de arriba; dentro, una tuerca que la hace sonar"""
    vs = []; fs = []; n = 26; per = [(.0015, -.0005), (r * .82, -.0005), (r * .86, -.003), (r, -.002), (r + .0012, -.0035), (r, -.006)] + [(r + (.0011 if i % 2 else -.0002), -.006 - (h - .012) * i / 13) for i in range(1, 13)] + [(r, -h + .004), (r + .0013, -h + .002), (r + .0004, -h), (r - .0012, -h + .001), (r - .0012, -.008), (.0015, -.004)]
    for i, (a, b) in enumerate(per):
        for k in range(n):
            t = TAU * k / n; d = -abo * max(0, math.cos(t - 1.9)) ** 5 * math.exp(-((b + h * .55) / (h * .24)) ** 2); q = a + (d if a > r * .5 else 0); vs.append((q * math.cos(t), q * math.sin(t), b))
        if i: fs += [((i - 1) * n + k, (i - 1) * n + (k + 1) % n, i * n + (k + 1) % n, i * n + k) for k in range(n)]
    alta(vs, fs, "oxido", True)
    if tapa: o = torno([(r * .9, 0), (r * .92, .0008), (r * .9, .0016)], "oxido", 22, (r * 1.02, 0, -h - r * .78), "X"); tubo([(r * .98, 0, -h + .002), (r * 1.03, 0, -h - .008)], .004, "oxido", 6)
    tubo([(0, 0, .002), (0, 0, -h * .74)], .0011, "cuerda", 6); torno([(.004, -.004), (.0095, -.0035), (.0095, .0035), (.004, .004)], "metal", 6, (0, 0, -h * .8)); torno([(.0012, -.004), (.0036, -.002), (.0036, .002), (.0012, .004)], "cuerda", 8, (0, 0, .001))
@pieza
def lata_alarma_1(): _lata(.108, .037, .009, True)
@pieza
def lata_alarma_2(): _lata(.082, .043, .006, False)
@pieza
def lata_alarma_3(): _lata(.125, .033, .012, True)
@pieza
def clavo_pared(): torno([(.0022, -.03), (.0022, .03)], "oxido", 8, (0, 0, 0), "Y"); torno([(.0062, -.0325), (.0062, -.03)], "oxido", 10, (0, 0, 0), "Y"); [aro(.0052, .0014, "cuerda", (0, -.012 + i * .0026, 0), "Y", 14) for i in range(4)]
@pieza
def cinta_aislante(): torno([(.02, 0), (.033, 0), (.033, .018), (.02, .018)], "negro_h", 26)
@pieza
def cable_rollo(): [aro(.055 - .004 * (i % 3), .0028, "rojo_v" if i % 2 else "negro_h", (R.uniform(-.004, .004), R.uniform(-.004, .004), .004 + i * .0042), "Z", 26) for i in range(6)]
@pieza
def roseta_tel(): caja((.07, .018, .07), (0, -.009, 0), m="baquelita", vive=.0008); [torno([(.004, 0), (.004, -.004)], "laton", 8, (s * .018, -.018, -.01), "Y") for s in (-1, 1)]
@pieza
def esquirla(): alta([(0, 0, 0), (.05, .012, .004), (.17, .004, .006), (.06, -.028, .002), (.04, 0, .022), (.1, -.006, .016)], [(0, 3, 1), (1, 3, 2), (0, 4, 3), (3, 4, 5), (3, 5, 2), (0, 1, 4), (1, 5, 4), (1, 2, 5)], "obsidiana"); tubo([(-.075, .002, .008), (.035, -.002, .009)], .014, "trapo_s", 10, .2)
@pieza
def palanca():
    tubo([(-.52, 0, .014), (.46, 0, .014), (.52, 0, .03), (.56, 0, .06)], .0135, "oxido", 8); caja((.07, .034, .009), (.575, 0, .078), (0, -.85, 0), m="oxido", vive=.001); caja((.08, .032, .009), (-.55, 0, .014), m="oxido", vive=.001)
@pieza
def caja_nora(): [caja(t, p, m="lata_v", vive=.001) for t, p in (((.27, .19, .003), (0, 0, .002)), ((.27, .003, .1), (0, -.095, .05)), ((.27, .003, .1), (0, .095, .05)), ((.003, .19, .1), (-.135, 0, .05)), ((.003, .19, .1), (.135, 0, .05)))]
@pieza
def caja_nora_tapa():
    """la bisagra en el origen; la tapa sale hacia −Y"""
    caja((.276, .196, .003), (0, -.098, .012), m="lata_v", vive=.001); [caja(t, p, m="lata_v", vive=.0008) for t, p in (((.276, .003, .018), (0, -.196, .004)), ((.003, .196, .018), (-.138, -.098, .004)), ((.003, .196, .018), (.138, -.098, .004)))]
@pieza
def tierra(): 
    n = 22; vs = [(0, 0, .16)]; fs = []
    for i in range(1, 7):
        for k in range(n): t = TAU * k / n; r = .085 * i * (1 + .12 * noise.noise(Vector((math.cos(t) * 2, math.sin(t) * 2, i)))); vs.append((math.cos(t) * r, math.sin(t) * r * .85, max(-.03, .16 * math.cos(min(1, i / 6) * PI / 2) + .02 * noise.noise(Vector((r * 14 + t, t * 3, 1))) - (.03 if i == 6 else 0))))
    fs += [(0, 1 + k, 1 + (k + 1) % n) for k in range(n)]; fs += [(1 + (i - 1) * n + k, 1 + i * n + k, 1 + i * n + (k + 1) % n, 1 + (i - 1) * n + (k + 1) % n) for i in range(1, 6) for k in range(n)]; alta(vs, fs, "tierra_m", True)
@pieza
def compuerta_hoja():
    """la hoja de hierro: 1,5 × 1,75, el origen abajo en el centro"""
    caja((1.62, .035, 1.8), (0, 0, .9), m="oxido", vive=.004); [caja((1.62, .075, .07), (0, 0, z), m="oxido", vive=.003) for z in (.06, .62, 1.18, 1.74)]; [caja((.07, .07, 1.78), (x, 0, .9), m="oxido", vive=.003) for x in (-.76, 0, .76)]; [torno([(.017, 0), (.014, -.014), (.004, -.02)], "oxido", 8, (x, -.036, z), "Y") for x in (-.76, -.38, 0, .38, .76) for z in (.06, .62, 1.18, 1.74)]
@pieza
def compuerta_marco():
    """los rieles y el dintel; el husillo sube por el centro"""
    for s in (-1, 1): caja((.12, .2, 2.3), (s * .84, 0, 1.12), m="oxido", vive=.004)
    caja((1.85, .24, .16), (0, 0, 2.32), m="oxido", vive=.004); tubo([(0, 0, 1.7), (0, 0, 3.0)], .024, "metal", 12)
@pieza
def rueda_base():
    """el pie de la rueda, contra la pared (la espalda en y=0): engranaje y eje cuadrado en (0, −.3, 1.12) hacia −Y"""
    caja((.3, .26, .1), (0, -.14, .05), m="hormigon", vive=.006); [caja((.05, .16, 1.15), (s * .1, -.14, .62), m="oxido", vive=.003) for s in (-1, 1)]; caja((.3, .22, .24), (0, -.14, 1.12), m="oxido", vive=.004); caja((.03, .16, .03), (0, -.3, 1.12), m="metal", vive=.0008)
    torno([(.15, -.1), (.16, -.1), (.16, -.06), (.15, -.06)], "oxido", 24, (0, -.16, 1.42), "Y"); [caja((.03, .04, .03), (math.cos(a) * .168, -.24, 1.42 + math.sin(a) * .168), (0, -a, 0), m="oxido", vive=.001) for a in [TAU * i / 16 for i in range(16)]]; tubo([(0, -.14, 1.5), (0, -.14, 2.5)], .02, "metal", 10)
@pieza
def rueda_grande():
    """la rueda que se monta en el eje: radio .27, el eje a lo largo de Y"""
    aro(.27, .0165, "oxido", n=40); [tubo([(0, 0, 0), (math.cos(a) * .262, 0, math.sin(a) * .262)], .0115, "oxido", 9) for a in [TAU * i / 6 for i in range(6)]]; torno([(.045, -.03), (.05, -.02), (.05, .03), (.034, .036)], "oxido", 18, eje="Y"); caja((.034, .07, .034), (0, 0, 0), m="negro_h", vive=.0003)
@pieza
def reja_marco():
    """marco empotrado 1,5 × 1,95; los barrotes van aparte (se doblan)"""
    for z in (.03, 1.95): caja((1.7, .07, .075), (0, 0, z), m="oxido", vive=.004)
    caja((1.7, .05, .06), (0, 0, 1.0), m="oxido", vive=.003) if False else None
    for s in (-1, 1): caja((.075, .07, 1.95), (s * .8, 0, .98), m="oxido", vive=.004)
@pieza
def radio_puesto():
    """emisora de campaña: 0,34 × 0,2 × 0,24; el dial hacia −Y, su aguja se mueve de x −.1 a +.1 en z .165; el mando en (.0, −.1, .07)"""
    caja((.34, .18, .24), (0, 0, .12), m="verde_m", vive=.0015); caja((.36, .012, .015), (0, -.09, .235), m="metal", vive=.0006); caja((.26, .006, .055), (0, -.092, .165), m="esfera", vive=.0003); [caja((.0015, .002, .018 if i % 5 else .03), (-.1 + i * .01, -.096, .172), m="negro", vive=.0001) for i in range(21)]
    for x, z, r in ((-.11, .07, .017), (.11, .07, .017)): torno([(r, 0), (r, -.016), (r * .85, -.02)], "baquelita", 18, (x, -.09, z), "Y")
    [caja((.05, .003, .003), (.0, -.092, .028 + i * .007), m="negro", vive=.0001) for i in range(0)]; tubo(bez((-.1, 0, .24), (0, 0, .33), (.1, 0, .24)), .006, "goma", 8); torno([(.008, .24), (.01, .25), (.006, .262)], "laton", 12, (.14, .05, 0))
@pieza
def radio_mando(): torno([(.032, 0), (.032, -.02), (.028, -.025)], "baquelita", 26, eje="Y"); caja((.003, .003, .02), (0, -.026, .018), m="esfera", vive=.0001)
@pieza
def viga_apoyo(): caja((.16, .14, 1.9), (0, 0, .95), vive=.01)
@pieza
def bomba_cuerpo():
    """bomba de achique de palanca: el eje de la palanca en (0, −.0, .92)"""
    caja((.34, .3, .06), (0, 0, .03), m="hormigon", vive=.006); torno([(.1, .06), (.1, .09), (.075, .1), (.075, .62), (.095, .64), (.095, .68), (.05, .72)], "oxido", 22); tubo([(0, 0, .7), (0, 0, .86)], .014, "metal", 10); tubo(bez((.07, 0, .5), (.26, 0, .56), (.27, 0, .36)), .034, "oxido", 14); [caja((.02, .012, .34), (-.1, s * .03, .8), m="oxido", vive=.002) for s in (-1, 1)]; tubo([(-.09, 0, .2), (-.34, 0, .2), (-.38, 0, .16), (-.38, 0, -.2)], .03, "goma", 12)
@pieza
def bomba_palanca():
    """gira en su origen (el perno, en (−.1, 0, .93) del cuerpo); el mango hacia −Y"""
    tubo([(.0, 0, 0), (.1, 0, .0)], .012, "oxido", 9); caja((.03, .62, .022), (0, -.27, 0), m="oxido", vive=.003); tubo([(-.13, -.58, 0), (.13, -.58, 0)], .015, "madera", 12, .06)
@pieza
def poza():
    """pileta de cemento de 1,0 × 0,8 × 0,5; el agua la pone el juego"""
    for s_ in (-1, 1): caja((.1, .8, .5), (s_ * .45, 0, .25), m="hormigon", vive=.008); caja((.82, .1, .5), (0, s_ * .35, .25), m="hormigon", vive=.008)
    caja((.82, .62, .05), (0, 0, .03), m="hormigon", vive=.004)
@pieza
def junta_goma(): aro(.036, .006, "goma", (0, 0, .006), "Z")
@pieza
def morse_base(): caja((.09, .15, .012), (0, 0, .006), vive=.001); [caja((.012, .008, .03), (s * .02, .0, .026), m="laton", vive=.0004) for s in (-1, 1)]; tubo([(-.022, 0, .036), (.022, 0, .036)], .003, "metal", 8); torno([(.007, .012), (.007, .02), (.003, .022)], "laton", 12, (0, -.045, 0)); [torno([(.006, .012), (.006, .024), (.008, .025), (.008, .03)], "laton", 12, (s * .03, .058, 0)) for s in (-1, 1)]
@pieza
def morse_llave():
    """bascula en su origen (el eje); el pomo hacia −Y"""
    caja((.012, .125, .006), (0, -.015, 0), m="laton", vive=.0003); torno([(.004, .003), (.004, .012), (.016, .014), (.018, .02), (.014, .026), (.002, .027)], "baquelita", 20, (0, -.066, 0)); torno([(.004, -.012), (.004, .01)], "laton", 10, (0, -.045, 0)); torno([(.005, -.004), (.005, .012)], "laton", 10, (0, .04, 0))
@pieza
def cofre_adela():
    """cofre bajo de nogal; los tres discos van en la tapa a x −.13, 0 y .13, y 0, z .2"""
    caja((.5, .32, .18), (0, 0, .09), m="moldura_madera", vive=.002); [caja((.515, .012, .025), (0, s * .162, z), m="laton", vive=.0008) for s in (-1, 1) for z in (.02, .165)]; [caja((.03, .335, .185), (s * .2, 0, .0925), m="laton", vive=.0008) for s in (-1, 1)]; [torno([(.058, .178), (.062, .182), (.062, .186), (.055, .187)], "laton", 30, (x, 0, 0)) for x in (-.13, 0, .13)]; [caja((.006, .02, .004), (x, -.075, .184), m="laton", vive=.0002) for x in (-.13, 0, .13)]
@pieza
def cofre_tapa():
    """la tapa, con la bisagra en el origen y saliendo hacia −Y"""
    caja((.51, .33, .02), (0, -.165, .0), m="moldura_madera", vive=.002); [caja((.03, .335, .024), (s * .2, -.165, 0), m="laton", vive=.0008) for s in (-1, 1)]
@pieza
def disco_cofre():
    """disco de latón con doce rayas; una más larga"""
    torno([(.0545, 0), (.0545, .006), (.05, .0075), (.012, .0075), (.012, .014), (.004, .015)], "laton", 36); [caja((.0022, .013 if i else .024, .0012), (math.sin(TAU * i / 12) * (.043 if i else .037), -math.cos(TAU * i / 12) * (.043 if i else .037), .0079), (0, 0, TAU * i / 12), m="negro" if i else "rojo_v", vive=.0001) for i in range(12)]
@pieza
def antorcha(): tronco((0, 0, 0), (0, 0, .52), .017, n=9, k=6, comba=.06); torno([(.017, .37), (.03, .385), (.036, .41), (.031, .43), (.037, .45), (.033, .475), (.036, .5), (.026, .525), (.006, .535)], "trapo_s", 16, rug=.16)
@pieza
def estela():
    """piedra de guardiana: 0,72 × 1,35, la cara hacia −Y"""
    n = 12; per = [(-.36, 0), (.36, 0), (.35, .95)] + [(.35 * math.cos(PI * i / n), .95 + .38 * math.sin(PI * i / n)) for i in range(1, n)] + [(-.35, .95)]; m = len(per); vs = []
    for y in (-.09, .09): vs += [(Vector((x, y, z)) + noise.noise_vector(Vector((x * 4, y * 4, z * 4))) * .018)[:] for x, z in per]
    alta(vs, [tuple(range(m)), tuple(range(2 * m - 1, m - 1, -1))] + [(i, m + i, m + (i + 1) % m, (i + 1) % m) for i in range(m)], "piedra_cripta")
@pieza
def bisagra():
    """la pala del marco (hacia −X) con sus tornillos, y los nudillos; el eje en el origen"""
    caja((.05, .003, .1), (-.03, .004, 0), m="oxido", vive=.0006); [torno([(.0045, 0), (.0042, -.0012), (.0, -.0014)], "metal", 10, (-.032 - .008 * (i % 2), .0025, z), "Y") for i, z in enumerate((-.036, 0, .036))]
    [torno([(.0055, z), (.0068, z + .001), (.0068, z + .0175), (.0055, z + .0185)], "oxido", 14) for z in (-.05, -.0302, -.0104, .0094, .0292)]; torno([(.0055, .049), (.0062, .053), (.003, .058), (.0, .0585)], "oxido", 12); torno([(.0, -.0585), (.003, -.058), (.0062, -.053), (.0055, -.049)], "oxido", 12)
@pieza
def bisagra_hoja(): caja((.05, .003, .1), (.03, .004, 0), m="oxido", vive=.0006); [torno([(.0045, 0), (.0042, -.0012), (.0, -.0014)], "metal", 10, (.032 + .008 * (i % 2), .0025, z), "Y") for i, z in enumerate((-.036, 0, .036))]
@pieza
def leno(): tronco((-.2, 0, .045), (.2, 0, .045), .043, n=10, k=5, comba=.05)
@pieza
def manilla_tiro(): torno([(.012, 0), (.012, .01)], "oxido", 10, eje="Y"); aro(.034, .0055, "oxido", (0, -.012, -.045)); tubo([(0, -.01, 0), (0, -.012, -.012)], .005, "oxido", 8)
# ---- los acertijos de lógica y los recuerdos (mis_c.gd, alma.gd)
@pieza
def tablilla():
    """losa de guardiana, 0,2 × 0,28; el nombre va en una calcomanía a y −.0215"""
    n = 10; per = [(-.1, 0), (.1, 0), (.098, .2)] + [(.098 * math.cos(PI * i / n), .2 + .08 * math.sin(PI * i / n)) for i in range(1, n)] + [(-.098, .2)]; m = len(per); vs = []
    for y in (-.02, .02): vs += [(Vector((x, y, z)) + noise.noise_vector(Vector((x * 14, y * 9, z * 14))) * .0035)[:] for x, z in per]
    alta(vs, [tuple(range(m)), tuple(range(2 * m - 1, m - 1, -1))] + [(i, m + i, m + (i + 1) % m, (i + 1) % m) for i in range(m)], "piedra_cripta")
@pieza
def repisa_guardianas():
    """dos hiladas de piedra con cuatro huecos y, aparte, uno más bajo a la derecha. El hueco i: x −.62 + .29 i, y −.14, z .9; el de fuera: x .74, z .62"""
    caja((1.24, .26, .1), (-.185, -.13, .85), m="piedra_cripta", vive=.012); caja((1.3, .06, .52), (-.185, -.03, 1.16), m="piedra_cripta", vive=.014); caja((1.3, .2, .09), (-.185, -.1, 1.46), m="piedra_cripta", vive=.012)
    [caja((.05, .16, .46), (-.765 + .29 * i, -.08, 1.13), m="piedra_cripta", vive=.008) for i in range(5)]
    [caja((.16, .2, .8), (x, -.1, .4), m="piedra_cripta", vive=.014) for x in (-.66, .29)]; caja((.32, .26, .1), (.74, -.13, .57), m="piedra_cripta", vive=.012); caja((.18, .2, .52), (.74, -.1, .26), m="piedra_cripta", vive=.014); caja((.32, .05, .4), (.74, -.025, .82), m="piedra_cripta", vive=.012)
@pieza
def percha_mascaras():
    """tabla con cuatro ganchos: el gancho i en x −.6 + .4 i, y −.05, z 0"""
    caja((1.7, .025, .16), (0, -.0125, .03), m="madera", vive=.004)
    for i in range(4):
        x = -.6 + .4 * i; torno([(.018, 0), (.016, -.006), (.006, -.008)], "oxido", 12, (x, -.025, .03), "Y"); tubo([(x, -.03, .03), (x, -.06, .015), (x, -.075, -.005), (x, -.07, .02)], .0045, "oxido", 8, r2=.003)
@pieza
def pan_fila(): [caja((s, s, s * .8), (-.06 + .03 * i, .002 * (-1) ** i, s * .4), (0, 0, .05 * (-1) ** i), m="pan", vive=.003) for i, s in enumerate((.023, .0225, .023, .0225, .022))]
@pieza
def servilleta_nudo():
    """servilleta atada con una lazada de dos puntas"""
    torno([(.012, -.09), (.03, -.07), (.034, -.04), (.016, -.006), (.015, .006), (.034, .04), (.03, .07), (.012, .09)], "trapo_c", 18, (0, 0, .03), "X", rug=.35); aro(.018, .0048, "cinta", (0, 0, .031), "X", 20)
    for s in (-1, 1): tubo(bez((0, 0, .05), (s * .02, s * .045, .075), (s * .004, s * .062, .02)), .0042, "cinta", 7); tubo(bez((0, 0, .05), (.02, s * .03, .05), (.045, s * .05, .008)), .0036, "cinta", 7)
@pieza
def servilleta_cuchillo():
    """servilleta doblada; por debajo asoma la hoja de un cuchillo de cocina"""
    vs = []; n = 12
    for j in range(n + 1):
        for i in range(n + 1):
            x, y = -.08 + .16 * i / n, -.075 + .15 * j / n; vs.append((x, y, .012 + .006 * noise.noise(Vector((x * 22, y * 22, 0))) + (.006 if abs(y) < .02 else 0)))
    m = n + 1; alta(vs + [(x, y, max(.001, z - .009)) for x, y, z in vs], [(j * m + i, j * m + i + 1, (j + 1) * m + i + 1, (j + 1) * m + i) for j in range(n) for i in range(n)] + [(a, a + m * m, b + m * m, b) for a, b in [(i + 1, i) for i in range(n)] + [(n * m + i, n * m + i + 1) for i in range(n)] + [(j * m, (j + 1) * m) for j in range(n)] + [((j + 1) * m + n, j * m + n) for j in range(n)]], "trapo_c", True)
    alta([(.05, -.016, .004), (.05, .016, .004), (.17, .016, .004), (.21, -.012, .004), (.17, -.016, .004), (.05, -.016, .0055), (.05, .016, .0045), (.17, .016, .0045), (.21, -.012, .005), (.17, -.016, .0055)], [(4, 3, 2, 1, 0), (5, 6, 7, 8, 9)] + [(i, (i + 1) % 5, 5 + (i + 1) % 5, 5 + i) for i in range(5)], "metal")
@pieza
def cinta_metrica():
    torno([(.012, 0), (.034, .001), (.036, .004), (.036, .022), (.034, .025), (.012, .026)], "ama_v", 28); torno([(.011, .0255), (.011, .0285), (.004, .029)], "metal", 16); caja((.05, .0004, .016), (.058, -.034, .012), m="esfera", vive=.00005); [caja((.0007, .0002, .008 if i % 5 else .013), (.036 + .0045 * i, -.0343, .014), m="negro", vive=.00002) for i in range(10)]; caja((.003, .004, .018), (.0835, -.034, .012), m="metal", vive=.0003)
@pieza
def lazo_rojo():
    torno([(.016, 0), (.027, 0), (.027, .02), (.016, .02)], "cinta", 26); tubo(bez((.026, 0, .01), (.06, .02, .012), (.085, -.018, .003)), .0045, "cinta", 6)
@pieza
def pulsera():
    """pulsera de hilo trenzado, de las que se hacen de pequeños"""
    for k, m in enumerate(("rojo_v", "azul_v", "ama_v")): tubo([(math.cos(t) * (.031 + .003 * math.cos(9 * t + TAU * k / 3)), math.sin(t) * (.031 + .003 * math.cos(9 * t + TAU * k / 3)), .005 + .003 * math.sin(9 * t + TAU * k / 3)) for t in [TAU * i / 80 for i in range(81)]], .0022, m, 6)
    tubo([(.031, 0, .005), (.046, .005, .003), (.056, -.002, .002)], .002, "rojo_v", 6); tubo([(.031, 0, .005), (.045, -.009, .003), (.052, -.016, .002)], .002, "azul_v", 6)
@pieza
def caja_anillo():
    """la cajita del anillo, abierta"""
    caja((.045, .045, .02), (0, 0, .01), m="azul_v", vive=.002); caja((.038, .038, .003), (0, 0, .0205), m="papel", vive=.0004); caja((.045, .02, .045), (0, .031, .04), (-.18, 0, 0), m="azul_v", vive=.002); aro(.0095, .0015, "laton", (0, 0, .025), "Y"); torno([(.003, 0), (.0042, .002), (.0025, .004)], "vidrio_c", 8, (0, 0, .0355))
@pieza
def caja_elias():
    """caja de caudales de chapa verde, 0,3 × 0,2 × 0,11; el candado cuelga en (0, −.105, .07)"""
    caja((.3, .2, .08), (0, 0, .04), m="lata_v", vive=.004); caja((.012, .008, .03), (0, -.103, .075), m="metal", vive=.0008); [caja((.03, .206, .01), (s * .11, 0, .08), m="metal", vive=.001) for s in (-1, 1)]
@pieza
def caja_elias_tapa():
    """la tapa: bisagra en el origen, sale hacia −Y"""
    caja((.3, .2, .03), (0, -.1, .012), m="lata_v", vive=.005); tubo([(-.045, -.1, .027), (-.045, -.1, .045), (.045, -.1, .045), (.045, -.1, .027)], .004, "metal", 8)
@pieza
def candado_cifras():
    """cuerpo de latón con cuatro huecos para las ruedas: la rueda i en x −.027 + .018 i, y −.004, z 0"""
    caja((.092, .012, .036), (0, .012, 0), m="laton", vive=.0015); [caja((.004, .032, .036), (x, 0, 0), m="laton", vive=.0008) for x in (-.044, .044)]; [caja((.0026, .03, .034), (-.018 + .018 * i, 0, 0), m="laton", vive=.0004) for i in range(3)]; tubo([(-.03, .008, .016), (-.03, .008, .045)] + [(-.03 * math.cos(PI * i / 10), .008, .045 + .022 * math.sin(PI * i / 10)) for i in range(1, 10)] + [(.03, .008, .045), (.03, .008, .016)], .0045, "metal", 9); caja((.0012, .002, .006), (-.0415, -.0165, 0), m="rojo_v", vive=.0001)
@pieza
def rueda_cifra():
    """rueda de diez caras; el eje es X. La cara 0 mira hacia −Y con la rueda sin girar (los números, en una textura)"""
    n = 10; r = .0165; w = .0068; vs = []; a0 = -PI / n
    for x in (-w, w): vs += [(x, -math.cos(a0 + TAU * i / n) * r, math.sin(a0 + TAU * i / n) * r) for i in range(n)]
    alta(vs, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], "cifras"); ob = OBJ[-1] if OBJ else bpy.context.object; me = ob.data; uv = me.uv_layers.active or me.uv_layers.new()
    for p in me.polygons:
        for li in p.loop_indices:
            vi = me.loops[li].vertex_index; i = p.index; e = 1 if (vi % n) == (i + 1) % n else 0; uv.data[li].uv = (0. if vi < n else 1., 1 - (i + 1 - e) / 10.)
    alta(vs[:n] + vs[n:], [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))], "laton")
@pieza
def cuadro_sotano():
    """losa de pizarra con marco de roble, 1,1 × 0,72. Palanca i: x −.4 + .2 i, z .18; piloto i: x −.4 + .2 i, z .56; y −.03"""
    caja((1.1, .02, .72), (0, -.01, .36), m="pizarra_l", vive=.003); [caja((1.16, .04, .045), (0, -.02, z), m="moldura_madera", vive=.005) for z in (0, .72)]; [caja((.045, .04, .74), (x, -.02, .36), m="moldura_madera", vive=.005) for x in (-.56, .56)]
    for i in range(5):
        x = -.4 + .2 * i; [caja((.05, .012, .02), (x, -.026, z), m="laton", vive=.001) for z in (.1, .27)]; [caja((.008, .02, .022), (x + s * .012, -.036, .27), m="laton", vive=.0006) for s in (-1, 1)]; torno([(.03, -.02), (.032, -.026), (.028, -.034), (.022, -.034)], "laton", 22, (x, 0, .56), "Y"); torno([(.006, -.02), (.006, -.03)], "laton", 10, (x, 0, .48), "Y")
@pieza
def cuchilla():
    """la cuchilla de cobre: bisagra en el origen, sube hacia +Z .17; el mango sale hacia −Y"""
    caja((.012, .006, .185), (0, -.012, .085), m="cobre", vive=.0006); tubo([(-.02, -.012, 0), (.02, -.012, 0)], .005, "laton", 10); tubo([(0, -.012, .15), (0, -.05, .155)], .006, "metal", 9); torno([(.008, -.045), (.014, -.055), (.015, -.085), (.007, -.095)], "baquelita", 14, (0, 0, .155), "Y")
@pieza
def piloto(): torno([(.0, -.012), (.012, -.011), (.02, -.005), (.0215, .002), (.0215, .006)], "piloto", 20, eje="Y")
@pieza
def pinza(): [caja((.009, .006, .062), (0, s * .0045, 0), (s * .06, 0, 0), m="madera", vive=.001) for s in (-1, 1)]; aro(.006, .0012, "metal", (0, 0, .006), "X", 14)
@pieza
def atril_acertijo():
    """tabla inclinada con cinco listones: donde se dejan cinco cosas en fila (cada 0,24)"""
    caja((1.3, .22, .018), (0, 0, .0), m="madera", vive=.003)
if __name__ == "__main__": exec(src[src.index('if __name__ == "__main__":'):].replace("/tmp/am/bp_", "/tmp/am/mi_"))
