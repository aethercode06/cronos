# Brazos de Sofía con esqueleto y animaciones (Blender). Usa las poses de brazos_fp.py y graba acciones:
#   derecha (linterna): r_reposo, r_andar, r_correr, r_miedo, r_golpeada, r_forcejeo
#   izquierda: l_fuera, l_arma, l_arma_andar, l_golpe, l_coger, l_empujar, l_cajon, l_forcejeo
# Cada acción solo mueve los huesos de su lado: en Godot se reproducen a la vez con dos AnimationPlayer.
# Uso: python3 brazos_anim.py -- brazos.glb linterna.glb salida.glb [ver=/tmp/carpeta] [solo=accion,accion]
import sys, math, runpy, os
import bpy
from mathutils import Vector, Quaternion, Matrix

a = sys.argv[sys.argv.index('--') + 1:]
brazos, linterna, salida = a[0], a[1], a[2]
P = dict(x.split('=', 1) for x in a[3:])
base = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'brazos_fp.py')
sys.argv = ['x', '--', brazos, linterna, '/tmp/_bz', 'lx=0.18', 'ly=0.52', 'lz=-0.09']
G = runpy.run_path(base)
GG = G['mano_linterna'].__globals__   # el diccionario que usan de verdad las funciones de brazos_fp
GG['APUNTA'] = GG['LENTE'] + Vector((0, 6.0, 0))   # la linterna recta hacia delante, como la luz del juego
arm, pb, sc, up, hw = G['arm'], G['pb'], G['sc'], G['up'], G['hw']
reset, mano_linterna, colocar_linterna, izquierda, IZQ_FUERA = G['reset'], G['mano_linterna'], G['colocar_linterna'], G['izquierda'], G['IZQ_FUERA']
FPS = 30
sc.render.fps = FPS

# ---------------------------------------------------------------- hueso del arma (hijo de la mano izquierda)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
eb = arm.data.edit_bones
ba = eb.new('arma')
ba.head = eb['def.hand.l'].head.copy()
ba.tail = ba.head + Vector((0, 0, 1.0))
ba.parent = eb['def.hand.l']
ba.use_deform = False
bpy.ops.object.mode_set(mode='OBJECT')
pb = arm.pose.bones
G['pb'] = pb
for p in pb:
    p.rotation_mode = 'QUATERNION'
up()

LADO = {'r': [p.name for p in pb if p.name.endswith('.r') or p.name == 'linterna'],
        'l': [p.name for p in pb if p.name.endswith('.l') or p.name == 'arma']}
AW = lambda: arm.matrix_world

# ---------------------------------------------------------------- poses de la mano izquierda
def puno_l():
    """centro del puño izquierdo y eje del mango (del meñique al índice: por donde sale el arma)"""
    k = (hw('def.f.index.01.l') - hw('def.f.pinky.01.l')).normalized()
    base_d = (hw('def.f.middle.01.l') + hw('def.f.ring.01.l')) / 2
    punta = hw('def.f.middle.03.l')
    palma = hw('def.hand.l').lerp(base_d, 0.75)
    return (base_d + punta + palma) / 3, k

def con_arma(muneca, adelante, palma, codo=Vector((-1, -0.3, -1))):
    izquierda(muneca, adelante, palma, curl=(1.25, 1.45, 0.95), pulgar=(0.35, 0.55, 0.45), codo=codo)

ARMA_BASIS = None
def poner_arma():
    """el hueso «arma» en el centro del puño, con su eje (Y) saliendo por el lado del pulgar"""
    global ARMA_BASIS
    if ARMA_BASIS is not None:
        pb['arma'].matrix_basis = ARMA_BASIS
        up()
        return
    c, k = puno_l()
    # en la pose de reposo el arma sale del puño hacia arriba, un poco hacia delante y hacia el centro
    k = Vector((0.3, 0.45, 0.85)).normalized()
    M = Matrix.Translation(c) @ Vector((0, 1, 0)).rotation_difference(k).to_matrix().to_4x4()
    pb['arma'].matrix = AW().inverted() @ M
    up()
    ARMA_BASIS = pb['arma'].matrix_basis.copy()

# muñeca izquierda en el espacio de la cámara: x derecha, y delante, z arriba
ARMA_REPOSO = dict(muneca=Vector((-0.24, 0.40, -0.17)), adelante=Vector((0.25, 0.55, 0.8)), palma=Vector((1, 0.1, 0)))
ARMA_AMAGO = dict(muneca=Vector((-0.30, 0.32, 0.0)), adelante=Vector((-0.35, -0.1, 1)), palma=Vector((1, -0.2, 0.2)))
ARMA_GOLPE = dict(muneca=Vector((0.02, 0.55, -0.16)), adelante=Vector((0.9, 0.6, -0.2)), palma=Vector((0, 0.3, -1)))

def mezcla(A, B, t):
    return {k: A[k].lerp(B[k], t) for k in A}

def suave(t):
    return t * t * (3 - 2 * t)

# ---------------------------------------------------------------- grabar
DATOS = {}
def local(p):
    """transformación del hueso respecto a su padre, en la pose actual (lo mismo que el nodo glTF)"""
    m = p.matrix if p.parent is None else p.parent.matrix.inverted() @ p.matrix
    l, q, _ = m.decompose()
    return [round(l.x, 5), round(l.y, 5), round(l.z, 5), round(q.x, 6), round(q.y, 6), round(q.z, 6), round(q.w, 6)]

def grabar(nombre, dur, pose, lado, bucle=False):
    """pose(t) deja el esqueleto en el instante t (0..1); se graba un fotograma por cada 1/30 s"""
    huesos = {b: [] for b in LADO[lado]}
    nf = max(2, int(round(dur * FPS)))
    for f in range(nf + 1):
        reset()
        pose(f / nf)
        for b in LADO[lado]:
            huesos[b].append(local(pb[b]))
    DATOS[nombre] = {"dur": nf / FPS, "bucle": bucle, "huesos": {b.replace('.', '_'): v for b, v in huesos.items()}}
    act = bpy.data.actions.new(nombre)
    act.use_fake_user = True
    if arm.animation_data is None:
        arm.animation_data_create()
    arm.animation_data.action = act
    n = max(2, int(round(dur * FPS)))
    for f in range(n + 1):
        t = f / n
        reset()
        pose(t)
        for b in LADO[lado]:
            p = pb[b]
            p.keyframe_insert('location', frame=f + 1, group=b)
            p.keyframe_insert('rotation_quaternion', frame=f + 1, group=b)
    act.frame_range = (1, n + 1)
    return act

def derecha(dl=Vector(), ang=Vector()):
    l, e = mano_linterna(dl, ang)
    colocar_linterna(l, e)

ACC = {}
def r_reposo(t):
    s = math.sin(t * math.tau)
    derecha(Vector((0, 0, 0.006 * s)), Vector((0.01 * s, 0.006 * math.cos(t * math.tau), 0)))
ACC['r_reposo'] = (3.0, r_reposo, 'r', True)
def r_andar(t):
    s = math.sin(t * math.tau * 2); c = math.cos(t * math.tau)
    derecha(Vector((0.012 * c, 0, -0.014 * abs(s))), Vector((0.02 * abs(s), 0.02 * c, 0)))
ACC['r_andar'] = (1.0, r_andar, 'r', True)
def r_correr(t):
    s = math.sin(t * math.tau * 2); c = math.cos(t * math.tau)
    derecha(Vector((0.03 * c, -0.02, -0.03 * abs(s))), Vector((0.05 * abs(s), 0.05 * c, 0)))
ACC['r_correr'] = (0.62, r_correr, 'r', True)
def r_miedo(t):
    s = math.sin(t * math.tau * 9); c = math.sin(t * math.tau * 13 + 1)
    derecha(Vector((0.004 * s, -0.03, 0.003 * c)), Vector((0.02 * c, 0.02 * s, 0)))
ACC['r_miedo'] = (1.0, r_miedo, 'r', True)
def r_golpeada(t):
    k = math.sin(min(1, t * 3) * math.pi) * (1 - t)
    derecha(Vector((0.04 * k, -0.08 * k, -0.06 * k)), Vector((-0.4 * k, 0.3 * k, 0)))
ACC['r_golpeada'] = (0.6, r_golpeada, 'r', False)
def r_forcejeo(t):
    s = math.sin(t * math.tau * 6)
    derecha(Vector((-0.06 + 0.015 * s, 0.05, 0.08)), Vector((0.25 + 0.06 * s, -0.4, 0)))
ACC['r_forcejeo'] = (0.5, r_forcejeo, 'r', True)

def l_fuera(t):
    izquierda(**IZQ_FUERA)
ACC['l_fuera'] = (0.5, l_fuera, 'l', True)
def l_arma(t):
    s = math.sin(t * math.tau)
    con_arma(**mezcla(ARMA_REPOSO, ARMA_REPOSO, 0) | {'muneca': ARMA_REPOSO['muneca'] + Vector((0, 0, 0.006 * s))})
    poner_arma()
ACC['l_arma'] = (3.0, l_arma, 'l', True)
def l_arma_andar(t):
    s = math.sin(t * math.tau * 2); c = math.cos(t * math.tau)
    con_arma(**ARMA_REPOSO | {'muneca': ARMA_REPOSO['muneca'] + Vector((-0.012 * c, 0, -0.016 * abs(s)))})
    poner_arma()
ACC['l_arma_andar'] = (1.0, l_arma_andar, 'l', True)
def l_golpe(t):
    # 0-0.3 amago, 0.3-0.45 golpe, 0.45-0.55 se queda, 0.55-1 vuelve
    if t < 0.3:
        p = mezcla(ARMA_REPOSO, ARMA_AMAGO, suave(t / 0.3))
    elif t < 0.45:
        u = (t - 0.3) / 0.15
        p = mezcla(ARMA_AMAGO, ARMA_GOLPE, u * u)
    elif t < 0.55:
        p = ARMA_GOLPE
    else:
        p = mezcla(ARMA_GOLPE, ARMA_REPOSO, suave((t - 0.55) / 0.45))
    con_arma(**p)
    poner_arma()
ACC['l_golpe'] = (0.75, l_golpe, 'l', False)

MANO_ABIERTA = dict(curl=(0.15, 0.2, 0.15), pulgar=(0.1, 0.1, 0.1))
COGER_LEJOS = dict(muneca=Vector((-0.06, 0.5, -0.13)), adelante=Vector((0.1, 0.6, -0.8)), palma=Vector((0.2, 0.2, -1)))
def l_coger(t):
    ida = suave(min(1, t / 0.4)) if t < 0.65 else suave(1 - (t - 0.65) / 0.35)
    p = mezcla(IZQ_FUERA, COGER_LEJOS, ida)
    cierra = 0.0 if t < 0.4 else min(1, (t - 0.4) / 0.15)
    curl = tuple(a + (b - a) * cierra for a, b in zip((0.15, 0.2, 0.15), (1.1, 1.3, 0.9)))
    izquierda(**p, curl=curl, pulgar=(0.2 + 0.3 * cierra, 0.2 + 0.4 * cierra, 0.2 + 0.3 * cierra))
ACC['l_coger'] = (0.7, l_coger, 'l', False)
EMPUJA = dict(muneca=Vector((-0.12, 0.52, -0.05)), adelante=Vector((0, 0.3, 1)), palma=Vector((0, 1, 0)))
def l_empujar(t):
    ida = suave(min(1, t / 0.35)) if t < 0.6 else suave(1 - (t - 0.6) / 0.4)
    p = mezcla(IZQ_FUERA, EMPUJA, ida)
    if 0.3 < t < 0.6:
        p['muneca'] = p['muneca'] + Vector((0, 0.06 * math.sin((t - 0.3) / 0.3 * math.pi), 0))
    izquierda(**p, **MANO_ABIERTA, abre=0.08)
ACC['l_empujar'] = (0.7, l_empujar, 'l', False)
CAJON = dict(muneca=Vector((-0.09, 0.48, -0.16)), adelante=Vector((0, 1, -0.3)), palma=Vector((0, 0, 1)))
def l_cajon(t):
    ida = suave(min(1, t / 0.3)) if t < 0.75 else suave(1 - (t - 0.75) / 0.25)
    p = mezcla(IZQ_FUERA, CAJON, ida)
    if 0.35 < t < 0.75:
        p['muneca'] = p['muneca'] - Vector((0, 0.12 * suave((t - 0.35) / 0.4), 0))
    cierra = min(1, max(0, (t - 0.25) / 0.1))
    izquierda(**p, curl=(0.2 + 0.9 * cierra, 0.3 + 1.0 * cierra, 0.2 + 0.6 * cierra), pulgar=(0.3, 0.5, 0.4))
ACC['l_cajon'] = (1.0, l_cajon, 'l', False)
BLOQUEA = dict(muneca=Vector((-0.1, 0.42, 0.02)), adelante=Vector((0.4, 0.3, 1)), palma=Vector((0.2, 1, 0)))
def l_forcejeo(t):
    s = math.sin(t * math.tau * 6)
    p = dict(BLOQUEA)
    p['muneca'] = p['muneca'] + Vector((0.015 * s, 0.02 * s, 0.01 * s))
    izquierda(**p, curl=(0.7, 0.9, 0.6), pulgar=(0.3, 0.4, 0.3), abre=0.05)
ACC['l_forcejeo'] = (0.5, l_forcejeo, 'l', True)

# el arma se fija a la mano en la pose de reposo
reset()
con_arma(**ARMA_REPOSO)
poner_arma()
solo = [x for x in P.get('solo', '').split(',') if x]
for nombre, (dur, fn, lado, bucle) in ACC.items():
    if solo and nombre not in solo:
        continue
    grabar(nombre, dur, fn, lado, bucle)
    print('ACCION', nombre, dur)

# ---------------------------------------------------------------- fotos de comprobación
ver = P.get('ver')
if ver:
    os.makedirs(ver, exist_ok=True)
    G['preparar_render']()
    # un palo de 60 cm en el hueso del arma para ver cómo queda un atizador
    bpy.ops.mesh.primitive_cylinder_add(radius=0.012, depth=0.6)
    palo = bpy.context.active_object
    def mover_palo():
        M = arm.matrix_world @ pb['arma'].matrix
        palo.matrix_world = M @ Matrix.Translation((0, 0.25, 0)) @ Matrix.Rotation(math.radians(90), 4, 'X')
    cam = G['camara_fp']()
    cam.data.sensor_fit = 'VERTICAL'; cam.data.angle = math.radians(72)   # la cámara del juego (fov 72 vertical)
    sc.camera = cam
    sc.render.resolution_x = 650; sc.render.resolution_y = 300
    for act in bpy.data.actions:
        if not act.name.startswith(('r_', 'l_')):
            continue
        arm.animation_data.action = act
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        for i, fr in enumerate((f0, (f0 * 2 + f1) // 3, (f0 + f1 * 2) // 3, f1)):
            sc.frame_set(fr)
            palo.hide_render = not act.name.startswith(('l_arma', 'l_golpe'))
            mover_palo()
            sc.render.filepath = f'{ver}/{act.name}_{i}.png'
            bpy.ops.render.render(write_still=True)

# ---------------------------------------------------------------- exportar
if salida and salida != '-':
    import json
    json.dump(DATOS, open(salida.rsplit('.', 1)[0] + '_anim.json', 'w'), separators=(',', ':'))
    print('ANIM JSON', len(DATOS))
    # nombres sin puntos (Godot los usa en las rutas)
    for b in arm.data.bones:
        b.name = b.name.replace('.', '_')
    arm.animation_data.action = None
    reset()
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=salida, export_format='GLB', export_animations=False,
                              export_anim_single_armature=True, export_def_bones=False, export_yup=True, export_apply=False,
                              export_image_format='JPEG' if P.get('jpeg') else 'AUTO')
    print('EXPORTADO', salida)
