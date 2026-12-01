# Brazos de Sofía, versión «juego grande»: linterna en la mano IZQUIERDA (como Alan Wake) y armas en la DERECHA.
# Armas de dos manos (escopeta, barra): las dos manos en el arma (en el juego la linterna pasa al pecho).
# Movimientos de la Universal Animation Library (Quaternius, CC0) vistos desde los ojos (ual_fp.py) y montados sobre
# los brazos con IK; lo que la biblioteca no trae (linterna, escopeta, coger) se hace aquí.
# Uso: python3 brazos_aaa.py -- brazos.glb linterna.glb ual.json salida.glb [ver=/tmp/carpeta] [solo=a,b]
import sys, math, runpy, os, json
import bpy
from mathutils import Vector, Quaternion, Matrix

a = sys.argv[sys.argv.index('--') + 1:]
brazos, linterna, ual_json, salida = a[0], a[1], a[2], a[3]
P = dict(x.split('=', 1) for x in a[4:])
base = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'brazos_fp.py')
# el cristal de la linterna (calculado como mano derecha y reflejado: queda en x = −LX). Baja y un poco por delante:
# así se ve el cuerpo de la linterna de lado y desde arriba, apuntando al centro de la pantalla (no de culo)
LX, LY, LZ = float(P.get('lx', 0.21)), float(P.get('ly', 0.40)), float(P.get('lz', -0.11))
# el agarre de la linterna (probado en fotos): dedos sin apretar de más y el pulgar tendido a lo largo del mango
for k, v in dict(c1=0.9, c2=1.15, c3=0.8, t1=0.0, t2=0.2, t3=0.15).items():
    P.setdefault(k, str(v))
sys.argv = ['x', '--', brazos, linterna, '/tmp/_bz', f'lx={LX}', f'ly={LY}', f'lz={LZ}', 'zurda=1'] + [f'{k}={v}' for k, v in P.items() if k in ('t1', 't2', 't3', 'c1', 'c2', 'c3', 'giro', 'ga')]
G = runpy.run_path(base)
GG = G['mano_linterna'].__globals__
GG['APUNTA'] = Vector((float(P.get('ax', 0.03)), 6.0, float(P.get('az', -0.05))))
arm, pb, sc, up, hw, tw = G['arm'], GG['pb'], G['sc'], G['up'], G['hw'], G['tw']
reset, brazo, dedos, mano_linterna, colocar_linterna = G['reset'], G['brazo'], G['dedos'], G['mano_linterna'], G['colocar_linterna']
M = G['_M']
FPS = 30
sc.render.fps = FPS
UAL = json.load(open(ual_json))

# ---------------------------------------------------------------- hueso del arma (hijo de la mano DERECHA)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
eb = arm.data.edit_bones
ba = eb.new('arma')
ba.head = eb['def.hand.r'].head.copy()
ba.tail = ba.head + Vector((0, 0, 1.0))
ba.parent = eb['def.hand.r']
ba.use_deform = False
bpy.ops.object.mode_set(mode='OBJECT')
pb = arm.pose.bones
GG['pb'] = pb
for p in pb:
    p.rotation_mode = 'QUATERNION'
up()
AW = lambda: arm.matrix_world
LADO = {'r': [p.name for p in pb if p.name.endswith('.r') or p.name == 'arma'],
        'l': [p.name for p in pb if p.name.endswith('.l') or p.name == 'linterna']}

def largo_brazo(s):
    return (tw(f'def.arm.lower.{s}') - hw(f'def.arm.upper.{s}')).length + (tw(f'def.forearm.lower.{s}') - hw(f'def.forearm.upper.{s}')).length

reset()
HOM = {s: hw(f'def.arm.upper.{s}').copy() for s in 'lr'}
LARGO = {s: largo_brazo(s) for s in 'lr'}

def puno(s):
    """centro del puño y su marco: f (dedos), k (del meñique al índice), n (palma)"""
    k = (hw(f'def.f.index.01.{s}') - hw(f'def.f.pinky.01.{s}')).normalized()
    base_d = (hw(f'def.f.middle.01.{s}') + hw(f'def.f.ring.01.{s}')) / 2
    punta = hw(f'def.f.middle.03.{s}')
    palma = hw(f'def.hand.{s}').lerp(base_d, 0.75)
    f = (base_d - hw(f'def.hand.{s}')).normalized()
    f = (f - k * f.dot(k)).normalized()
    n = f.cross(k)
    if s == 'r':
        n = -n
    return (base_d + punta + palma) / 3, f, k, n

# ---------------------------------------------------------------- poses de la biblioteca
CABEZA = Vector((0, -0.02, -0.11))   # la base de la cabeza respecto a los ojos
MEDIA = {}
def media(nombre, s, espejo):
    k = (nombre, s, espejo)
    if k not in MEDIA:
        fr = UAL[nombre]['frames'][('l' if s == 'r' else 'r') if espejo else s]
        m = sum((Vector(f['muneca']) for f in fr), Vector()) / len(fr)
        MEDIA[k] = M(m) if espejo else m
    return MEDIA[k]

def ual(nombre, t, s, espejo=False, sube=Vector(), escala=1.0, curl_min=None, curl_max=None, ancla=None, mov=1.0):
    """ancla: dónde poner la muñeca en promedio (la animación se mueve alrededor, con su movimiento ×mov)"""
    """la mano s como en la animación `nombre` en el instante t (0..1); espejo: usa la otra mano reflejada"""
    d = UAL[nombre]
    fr = d['frames'][('l' if s == 'r' else 'r') if espejo else s]
    x = min(max(t, 0.0), 1.0) * (len(fr) - 1)
    i = min(int(x), len(fr) - 2)
    u = x - i
    A, B = fr[i], fr[i + 1]
    mix = lambda k: Vector(A[k]).lerp(Vector(B[k]), u)
    mu, co, ad, pa = mix('muneca'), mix('codo'), mix('adelante'), mix('palma')
    cu = [A['curl'][j] * (1 - u) + B['curl'][j] * u for j in range(3)]
    pu = [A['pulgar'][j] * (1 - u) + B['pulgar'][j] * u for j in range(3)]
    if espejo:
        mu, co, ad, pa = M(mu), M(co), M(ad), M(pa)
    if curl_min:
        cu = [max(c, m) for c, m in zip(cu, curl_min)]
    if curl_max:
        cu = [min(c, m) for c, m in zip(cu, curl_max)]
    if ancla is not None:
        muneca = ancla + (mu - media(nombre, s, espejo)) * LARGO[s] * mov + sube
    else:
        muneca = CABEZA + mu * LARGO[s] * escala + sube
    brazo(s, muneca, co, ad, pa)
    dedos(s, tuple(cu), tuple(pu))

FUERA_R = dict(muneca=M(Vector((-0.2, 0.12, -0.55))), adelante=M(Vector((0.2, 0.6, -0.6))), palma=M(Vector((1, 0, 0))))
def derecha_fuera():
    brazo('r', FUERA_R['muneca'], M(Vector((-1, -0.2, -1))), FUERA_R['adelante'], FUERA_R['palma'])
    dedos('r', (0.3, 0.4, 0.3), (0.2, 0.2, 0.2))

def linterna(dl=Vector(), ang=Vector()):
    """la izquierda con la linterna (dl y ang en el espacio de la mano derecha: se reflejan solos)"""
    l, e = mano_linterna(dl, ang)
    colocar_linterna(l, e)

def agarre_eje(s, puno_p, eje, g=0.35, codo=None, curl=(1.1, 1.35, 0.9), pul=(0.2, 0.5, 0.4)):
    """la mano s cerrada alrededor de un mango que pasa por puno_p en la dirección eje (del meñique al índice),
    pulgar por encima: la misma cuenta que la mano de la linterna"""
    if s == 'l':
        puno_p, eje = M(puno_p), M(eje)
    eje = eje.normalized()
    ref = Vector((0, 0, 1)) if abs(eje.z) < 0.9 else Vector((0, -1, 0))
    lado = eje.cross(ref).normalized()
    arriba = lado.cross(eje).normalized()
    adelante = (-arriba * math.cos(g) + lado * math.sin(g)).normalized()
    palma = adelante.cross(eje).normalized()
    muneca = puno_p - eje * 0.055 - palma * 0.035 - adelante * 0.03
    co = codo if codo is not None else Vector((1.0, -0.3, -1.2))
    if s == 'l':
        muneca, adelante, palma, co = M(muneca), M(adelante), M(palma), M(co)
    brazo(s, muneca, co, adelante, palma)
    dedos(s, curl, pul)

# ---------------------------------------------------------------- el arma en el puño derecho
ARMA_BASIS = None
def poner_arma():
    global ARMA_BASIS
    if ARMA_BASIS is None:
        c, f, k, n = puno('r')
        # marco del arma: X = dedos (hacia donde apunta un cañón), Y = del meñique al índice (por donde sale una hoja)
        Mw = Matrix((f, k, f.cross(k))).transposed().to_4x4()
        Mw.translation = c
        pb['arma'].matrix = AW().inverted() @ Mw
        up()
        ARMA_BASIS = pb['arma'].matrix_basis.copy()
    pb['arma'].matrix_basis = ARMA_BASIS
    up()

# ---------------------------------------------------------------- grabar
DATOS = {}
def local(p):
    m = p.matrix if p.parent is None else p.parent.matrix.inverted() @ p.matrix
    l, q, _ = m.decompose()
    return [round(l.x, 5), round(l.y, 5), round(l.z, 5), round(q.x, 6), round(q.y, 6), round(q.z, 6), round(q.w, 6)]

ACC = {}
def grabar(nombre, dur, pose, lados, bucle):
    nf = max(2, int(round(dur * FPS)))
    huesos = {s: {b: [] for b in LADO[s]} for s in lados}
    for f in range(nf + 1):
        reset()
        linterna()          # por defecto la linterna en la izquierda y la derecha fuera
        derecha_fuera()
        pose(f / nf)
        for s in lados:
            for b in LADO[s]:
                huesos[s][b].append(local(pb[b]))
    for s in lados:
        DATOS[f'{s}_{nombre}'] = {"dur": nf / FPS, "bucle": bucle, "huesos": {b.replace('.', '_'): v for b, v in huesos[s].items()}}

def acc(nombre, dur, lados, bucle=False):
    def deco(fn):
        ACC[nombre] = (dur, fn, lados, bucle)
        return fn
    return deco

# --- izquierda: la linterna
@acc('reposo', 3.0, 'l', True)
def _(t):
    s = math.sin(t * math.tau)
    linterna(Vector((0, 0, 0.006 * s)), Vector((0.01 * s, 0.006 * math.cos(t * math.tau), 0)))
@acc('andar', 1.0, 'l', True)
def _(t):
    s = math.sin(t * math.tau * 2); c = math.cos(t * math.tau)
    linterna(Vector((0.012 * c, 0, -0.014 * abs(s))), Vector((0.02 * abs(s), 0.02 * c, 0)))
@acc('correr', 0.62, 'l', True)
def _(t):
    s = math.sin(t * math.tau * 2); c = math.cos(t * math.tau)
    linterna(Vector((0.03 * c, -0.02, -0.03 * abs(s))), Vector((0.05 * abs(s), 0.05 * c, 0)))
@acc('miedo', 1.0, 'l', True)
def _(t):
    s = math.sin(t * math.tau * 9); c = math.sin(t * math.tau * 13 + 1)
    linterna(Vector((0.004 * s, -0.03, 0.003 * c)), Vector((0.02 * c, 0.02 * s, 0)))
@acc('golpeada', 0.6, 'l', False)
def _(t):
    k = math.sin(min(1, t * 3) * math.pi) * (1 - t)
    linterna(Vector((0.04 * k, -0.08 * k, -0.06 * k)), Vector((-0.4 * k, 0.3 * k, 0)))

# --- derecha: manos libres y armas de una mano
@acc('fuera', 0.5, 'r', True)
def _(t):
    derecha_fuera()
# gestos hechos a mano (la biblioteca daba brazos en cruz o el puño en alto): muñeca, dedos y palma en el espacio de
# la cámara, el brazo entra siempre desde abajo a la derecha como el de una persona de verdad
def gesto(s, muneca, adelante, palma, curl=(0.15, 0.2, 0.1), pul=(0.2, 0.2, 0.2), codo=Vector((1.0, -0.3, -1.0))):
    if s == 'l':
        muneca, adelante, palma, codo = M(muneca), M(adelante), M(palma), M(codo)
    brazo(s, muneca, codo, adelante.normalized(), palma.normalized())
    dedos(s, curl, pul)
def ir_volver(t, ida=0.4, vuelta=0.6):
    """0 → 1 (ida) → se queda → 0 (vuelta)"""
    if t < ida:
        return suave(t / ida)
    if t < vuelta:
        return 1.0
    return suave(1.0 - (t - vuelta) / (1.0 - vuelta))
EMP_A = Vector((0.24, 0.24, -0.34))
EMP_B = Vector((0.15, 0.44, -0.13))
@acc('empujar', 0.8, 'r', False)
def _(t):
    u = ir_volver(t, 0.35, 0.55)
    gesto('r', EMP_A.lerp(EMP_B, u), Vector((-0.15, 0.25, 1)), Vector((0, 1, 0.1)))
CAJ_A = Vector((0.24, 0.26, -0.3))
CAJ_B = Vector((0.1, 0.5, -0.23))
CAJ_C = Vector((0.13, 0.36, -0.23))
@acc('cajon', 1.2, 'r', False)
def _(t):
    # va al tirador, lo agarra (los dedos se doblan como un gancho) y tira hacia sí; luego suelta
    if t < 0.35:
        u = suave(t / 0.35); m = CAJ_A.lerp(CAJ_B, u); c = 0.2
    elif t < 0.45:
        m = CAJ_B; c = 0.2 + (t - 0.35) / 0.1 * 1.0
    elif t < 0.7:
        m = CAJ_B.lerp(CAJ_C, suave((t - 0.45) / 0.25)); c = 1.2
    else:
        u = suave((t - 0.7) / 0.3); m = CAJ_C.lerp(CAJ_A, u); c = 1.2 - u
    gesto('r', m, Vector((-0.2, 1, -0.35)), Vector((0, 0.2, -1)), curl=(c * 0.6, c, c * 0.8), pul=(0.3, 0.3, 0.2))
@acc('lanzar', 1.0, 'r', False)
def _(t):
    ual('OverhandThrow', t, 'r', ancla=Vector((0.2, 0.3, -0.1)), mov=0.8)

def mezcla_b(A, B, u):
    return (A[0].lerp(B[0], u), A[1].lerp(B[1], u).normalized())
def suave(t):
    return t * t * (3 - 2 * t)
ARMA_1M = Vector((0.16, 0.42, -0.1))   # el puño derecho con un arma de una mano, a la vista abajo a la derecha
# poses clave del arma de una mano (puño, dirección de la hoja = del meñique al índice): como en los juegos grandes,
# hechas a mano para que el golpe se vea entero (amago arriba a la derecha, tajo en diagonal hacia abajo a la izquierda)
A_REP = (ARMA_1M, Vector((-0.3, 0.45, 0.84)))
A_AMAGO = (Vector((0.27, 0.27, -0.03)), Vector((0.3, -0.5, 0.8)))
A_GOLPE = (Vector((-0.04, 0.5, -0.21)), Vector((-0.85, 0.45, -0.25)))
A_AMAGO2 = (Vector((-0.06, 0.3, -0.1)), Vector((-0.55, -0.25, 0.8)))
A_GOLPE2 = (Vector((0.3, 0.48, -0.22)), Vector((0.85, 0.45, -0.2)))
def mano_arma(P_, sube=Vector(), g=0.35):
    agarre_eje('r', P_[0] + sube, P_[1].normalized(), g=g, codo=Vector((1.0, -0.4, -1.0)), curl=(1.1, 1.3, 1.0))
    poner_arma()
def tajo(t, amago, golpe):
    if t < 0.35:
        P_ = mezcla_b(A_REP, amago, suave(t / 0.35))
    elif t < 0.5:
        u = (t - 0.35) / 0.15
        P_ = mezcla_b(amago, golpe, u * u)
    elif t < 0.6:
        P_ = golpe
    else:
        P_ = mezcla_b(golpe, A_REP, suave((t - 0.6) / 0.4))
    mano_arma(P_)
@acc('arma', 2.0, 'r', True)
def _(t):
    mano_arma(A_REP, Vector((0, 0, 0.006 * math.sin(t * math.tau))))
@acc('arma_andar', 1.0, 'r', True)
def _(t):
    s = math.sin(t * math.tau * 2); c = math.cos(t * math.tau)
    mano_arma(A_REP, Vector((0.014 * c, 0, -0.018 * abs(s))))
@acc('golpe', 0.55, 'r', False)
def _(t):
    tajo(t, A_AMAGO, A_GOLPE)
@acc('golpe2', 0.6, 'r', False)
def _(t):
    tajo(t, A_AMAGO2, A_GOLPE2)

# --- dos manos
# ---------------------------------------------------------------- armas de dos manos, con su modelo
# El arma se coloca en el espacio de la cámara y las manos van a sus mangos (como en los juegos grandes: se anima
# el arma y las manos la siguen). En el juego el arma va en la mano derecha con la transformación ARMA_L[tipo].
OBJ = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../zarek/objetos')
ARMAS2 = {
    # archivo, eje largo, signo hacia la punta (cañón / cabeza), eje de arriba, agarre derecho e izquierdo (fracción del largo desde la culata)
    'escopeta': ('w_escopeta.glb', 0, 1, 2, 0.3, float(P.get('fl', 0.55))),
    'barra': ('s_palanca.glb', 1, -1, 2, 0.1, 0.32),
}
CANON = {}
MODELO = {}
def cargar_arma(tipo):
    if tipo in MODELO:
        return MODELO[tipo]
    f, ax, sg, upa, fr, fl = ARMAS2[tipo]
    antes = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OBJ, f))
    nuevos = [o for o in bpy.data.objects if o not in antes]
    ms = [o for o in nuevos if o.type == 'MESH']
    for o in nuevos:
        if o.type != 'MESH':
            for c in o.children:
                mw = c.matrix_world.copy(); c.parent = None; c.matrix_world = mw
    for o in nuevos:
        if o.type != 'MESH':
            bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in ms:
        o.select_set(True)
    bpy.context.view_layer.objects.active = ms[0]
    if len(ms) > 1:
        bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = 'arma_' + tipo
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    pts = [v.co for v in ob.data.vertices]
    mn = Vector(map(min, *pts)); mx = Vector(map(max, *pts))
    largo = mx[ax] - mn[ax]
    culata = mn[ax] if sg > 0 else mx[ax]
    centro = (mn + mx) / 2
    def punto(frac):
        p = centro.copy(); p[ax] = culata + sg * largo * frac
        return p
    adel = Vector((0, 0, 0)); adel[ax] = sg
    arr = Vector((0, 0, 0)); arr[upa] = 1
    izq = arr.cross(adel)
    # marco canónico del arma: origen en el agarre derecho, X hacia la punta, Z arriba
    R = Matrix((adel, -izq, arr)).transposed()   # columnas: x=adelante, y=−izquierda… ajustado para que sea dextrógiro
    if R.determinant() < 0:
        R = Matrix((adel, izq, arr)).transposed()
    T = R.to_4x4(); T.translation = punto(fr)
    CANON[tipo] = T.inverted()           # modelo → marco canónico
    MODELO[tipo] = (ob, (punto(fl) - punto(fr)).length, largo)
    ob.hide_render = True
    return MODELO[tipo]

def colocar_arma(tipo, W):
    """W: el marco canónico del arma en el espacio de la cámara (origen en el agarre derecho, X hacia la punta, Z arriba)"""
    ob, sep, largo = cargar_arma(tipo)
    ob.matrix_world = W @ CANON[tipo]
    return sep

def marco(origen, adelante, arriba):
    x = adelante.normalized()
    z = (arriba - x * arriba.dot(x)).normalized()
    y = z.cross(x)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = origen
    return m

ARMA_L = {}
def manos_en_arma(tipo, W, eje_r_local=Vector((0.55, 0, 0.85)), g_r=0.55, g_l=0.9, codo_l=Vector((-0.3, -0.4, -1.0)), cierre=1.0):
    sep = colocar_arma(tipo, W)
    R3 = W.to_3x3()
    agarre_eje('r', W.translation, (R3 @ eje_r_local).normalized(), g=g_r, codo=Vector((1.0, -0.4, -1.0)), curl=(1.0 * cierre, 1.25 * cierre, 0.9 * cierre))
    poner_arma()
    agarre_eje('l', W @ Vector((sep, 0, float(P.get('fz', -0.03)))), R3 @ Vector((1, 0, 0)), g=g_l, codo=codo_l, curl=(0.9 * cierre, 1.1 * cierre, 0.8 * cierre))
    if tipo not in ARMA_L:
        ob = MODELO[tipo][0]
        ARMA_L[tipo] = (AW() @ pb['arma'].matrix).inverted() @ ob.matrix_world

ESC_KW = dict(g_l=float(P.get('gl', -2.4)), g_r=float(P.get('gr', 0.55)))
# escopeta: a la altura del pecho, apuntando al frente
def W_escopeta(dl=Vector(), cabeceo=0.0, giro=0.0):
    # baja y a la derecha, un poco girada hacia dentro para que se vea de lado (la culata queda junto al hombro)
    adel = Quaternion(Vector((0, 0, 1)), giro) @ Quaternion(Vector((1, 0, 0)), cabeceo) @ Vector((float(P.get('ax2', -0.05)), 1, 0.05))
    return marco(Vector((float(P.get('ex', 0.08)), float(P.get('ey', 0.34)), float(P.get('ez', -0.16)))) + dl, adel, Vector((-0.3, 0, 1)))
@acc('escopeta', 2.0, 'lr', True)
def _(t):
    s = math.sin(t * math.tau)
    manos_en_arma('escopeta', W_escopeta(Vector((0, 0, 0.005 * s)), 0.01 * math.cos(t * math.tau)), **ESC_KW)
@acc('escopeta_disparo', 0.63, 'lr', False)
def _(t):
    k = math.exp(-t * 7) * math.sin(min(1, t * 8) * math.pi * 0.5) if t > 0 else 0
    manos_en_arma('escopeta', W_escopeta(Vector((0, -0.08 * k, 0.03 * k)), 0.3 * k), **ESC_KW)
@acc('escopeta_recarga', 1.4, 'lr', False)
def _(t):
    b = math.sin(min(1.0, t) * math.pi)
    manos_en_arma('escopeta', W_escopeta(Vector((0.04 * b, -0.04 * b, -0.09 * b)), -0.15 * b, 0.4 * b), **ESC_KW)

# barra: de través, la cabeza arriba a la izquierda; golpe en diagonal
def W_barra(origen, adel, arriba=Vector((0, -0.4, 1))):
    return marco(origen, adel, arriba)
B_REP = (Vector((0.17, 0.38, -0.22)), Vector((-0.45, 0.35, 0.82)))
B_AMAGO = (Vector((0.26, 0.3, -0.1)), Vector((0.2, -0.1, 0.95)))
B_GOLPE = (Vector((0.02, 0.46, -0.2)), Vector((-0.85, 0.5, -0.15)))
@acc('barra', 2.0, 'lr', True)
def _(t):
    s = math.sin(t * math.tau)
    o, d = B_REP
    manos_en_arma('barra', W_barra(o + Vector((0, 0, 0.006 * s)), d), eje_r_local=Vector((1, 0, 0)), g_r=0.35, g_l=0.35, codo_l=Vector((-1, -0.4, -0.6)), cierre=1.3)
@acc('barra_golpe', 0.8, 'lr', False)
def _(t):
    if t < 0.35:
        o, d = mezcla_b(B_REP, B_AMAGO, suave(t / 0.35))
    elif t < 0.5:
        u = (t - 0.35) / 0.15
        o, d = mezcla_b(B_AMAGO, B_GOLPE, u * u)
    elif t < 0.6:
        o, d = B_GOLPE
    else:
        o, d = mezcla_b(B_GOLPE, B_REP, suave((t - 0.6) / 0.4))
    manos_en_arma('barra', W_barra(o, d), eje_r_local=Vector((1, 0, 0)), g_r=0.35, g_l=0.35, codo_l=Vector((-1, -0.4, -0.6)), cierre=1.3)

@acc('forcejeo', 0.6, 'lr', True)
def _(t):
    # las dos manos contra su pecho, empujando con todas sus fuerzas (tiemblan)
    for k, lado in enumerate('rl'):
        sa = math.sin(t * math.tau + k * 1.7)
        gesto(lado, Vector((0.14 + 0.01 * sa, 0.4 + 0.025 * sa, -0.15)), Vector((-0.3, 0.2, 1)), Vector((0, 1, 0.05)),
              curl=(0.35, 0.5, 0.3))

solo = [x for x in P.get('solo', '').split(',') if x]
for nombre, (dur, fn, lados, bucle) in ACC.items():
    if solo and nombre not in solo:
        continue
    grabar(nombre, dur, fn, lados, bucle)
    print('ACCION', nombre, lados, dur)

# ---------------------------------------------------------------- fotos de comprobación (Blender, rápido)
ver = P.get('ver')
if ver:
    os.makedirs(ver, exist_ok=True)
    G['preparar_render']()
    cam = G['camara_fp']()
    cam.data.sensor_fit = 'VERTICAL'; cam.data.angle = math.radians(72)
    sc.camera = cam
    sc.render.resolution_x = int(P.get('rx', 650)); sc.render.resolution_y = int(P.get('ry', 300))
    bpy.ops.mesh.primitive_cylinder_add(radius=0.012, depth=0.6)
    palo = bpy.context.active_object
    for nombre, (dur, fn, lados, bucle) in ACC.items():
        if solo and nombre not in solo:
            continue
        for i, t in enumerate((0.0, 0.33, 0.66, 1.0)[:int(P.get('nf', 4))]):
            reset(); linterna(); derecha_fuera(); fn(t)
            Mw = AW() @ pb['arma'].matrix
            dos = nombre.startswith(('escopeta', 'barra'))
            palo.hide_render = nombre not in ('arma', 'arma_andar', 'golpe', 'golpe2')
            palo.matrix_world = Mw @ Matrix.Translation((0, 0.2, 0)) @ Matrix.Rotation(math.radians(90), 4, 'X')
            GG['lint'].hide_render = dos or nombre == 'forcejeo'
            for tp in MODELO:
                MODELO[tp][0].hide_render = not nombre.startswith(tp)
                if not MODELO[tp][0].hide_render:
                    # el arma pegada a la mano como en el juego (la transformación fija ARMA_L)
                    MODELO[tp][0].matrix_world = Mw @ ARMA_L[tp]
            sc.render.filepath = f'{ver}/{nombre}_{i}.png'
            bpy.ops.render.render(write_still=True)

# ---------------------------------------------------------------- exportar
if salida and salida != '-':
    DATOS['_armas'] = {tp: [list(r) for r in ARMA_L[tp]] for tp in ARMA_L}
    DATOS['_armas_archivo'] = {tp: ARMAS2[tp][0] for tp in ARMA_L}
    for tp in MODELO:
        bpy.data.objects.remove(MODELO[tp][0])
    json.dump(DATOS, open(salida.rsplit('.', 1)[0] + '_anim.json', 'w'), separators=(',', ':'))
    for b in arm.data.bones:
        b.name = b.name.replace('.', '_')
    reset()
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=salida, export_format='GLB', export_animations=False, export_yup=True, export_apply=False)
    print('EXPORTADO', salida, len(DATOS))
