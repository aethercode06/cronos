# Saca de las animaciones de la Universal Animation Library (Quaternius, CC0) lo que hacen los brazos vistos desde
# los ojos: para cada fotograma y cada mano, dónde está la muñeca, hacia dónde salen el codo y los dedos, hacia dónde
# mira la palma y cuánto se cierran los dedos. brazos_anim.py lo vuelve a montar sobre los brazos de Sofía con IK.
# Uso: python3 ual_fp.py -- salida.json archivo.glb:Accion[:inicio:fin][=nombre] …
import sys, math, json
import bpy
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index('--') + 1:]
salida, pedidos = a[0], a[1:]
FPS = 30

# los dos esqueletos de la biblioteca (Rigify en la 1, el de Unreal en la 2)
NOMBRES = {
    'rigify': dict(pecho='DEF-spine.003', cabeza='DEF-head', hombro='DEF-upper_arm.{S}', codo='DEF-forearm.{S}', mano='DEF-hand.{S}',
                   dedo='DEF-f_{d}.0{n}.{S}', pulgar='DEF-thumb.0{n}.{S}', S={'l': 'L', 'r': 'R'}),
    'ue': dict(pecho='spine_03', cabeza='Head', hombro='upperarm_{S}', codo='lowerarm_{S}', mano='hand_{S}',
               dedo='{d}_0{n}_{S}', pulgar='thumb_0{n}_{S}', S={'l': 'l', 'r': 'r'}),
}

def cargar(f):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f)
    arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
    tipo = 'rigify' if 'DEF-hips' in arm.data.bones else 'ue'
    return arm, tipo

def conv(v):
    """del espacio del personaje (mira a −Y, arriba +Z) al de la cámara de brazos_anim (x derecha, y delante, z arriba)"""
    return Vector((-v.x, -v.y, v.z))

def angulo(u, v):
    if u.length < 1e-6 or v.length < 1e-6:
        return 0.0
    return u.angle(v)

datos = {}
cache = {}
for ped in pedidos:
    nombre = None
    if '=' in ped:
        ped, nombre = ped.split('=', 1)
    partes = ped.split(':')
    f, accion = partes[0], partes[1]
    ini = float(partes[2]) if len(partes) > 2 else None
    fin = float(partes[3]) if len(partes) > 3 else None
    if f not in cache:
        cache.clear()
        cache[f] = cargar(f)
    arm, tipo = cache[f]
    N = NOMBRES[tipo]
    act = bpy.data.actions[accion]
    arm.animation_data_create()
    arm.animation_data.action = act
    try:
        slot = act.slots[0]
        arm.animation_data.action_slot = slot
    except Exception:
        pass
    sc = bpy.context.scene
    f0, f1 = act.frame_range
    fps_src = sc.render.fps / sc.render.fps_base
    if ini is not None:
        f0 = f0 + ini * fps_src
    if fin is not None:
        f1 = min(f1, act.frame_range[0] + fin * fps_src)
    pb = arm.pose.bones
    W = arm.matrix_world
    # el pecho en reposo (para quitar el giro del cuerpo: los brazos se miden respecto al pecho, como los vería la cámara)
    pecho_rest = W @ arm.data.bones[N['pecho']].matrix_local
    cabeza_rest = W @ arm.data.bones[N['cabeza']].matrix_local
    n_out = max(2, int(round((f1 - f0) / fps_src * FPS)))
    frames = {'l': [], 'r': []}
    for i in range(n_out + 1):
        fr = f0 + (f1 - f0) * i / n_out
        sc.frame_set(int(math.floor(fr)), subframe=fr - math.floor(fr))
        # la cámara del juego es la cabeza: los brazos se miden desde la cabeza y con su giro (así, al apuntar con el
        # cuerpo de lado, las manos quedan delante de los ojos como las vería quien juega)
        cab = W @ pb[N['cabeza']].matrix
        delta = (cab @ cabeza_rest.inverted()).to_3x3().inverted()
        ojos = cab.translation
        for s in ('l', 'r'):
            S = N['S'][s]
            g = lambda n: W @ pb[n.format(S=S)].matrix
            hom = g(N['hombro']).translation
            codo = g(N['codo']).translation
            mano_m = g(N['mano'])
            mu = mano_m.translation
            md = lambda d, n: g(N['dedo'].format(d=d, n=n, S='{S}')).translation
            f_ = ((md('middle', 1) + md('ring', 1)) / 2 - mu)
            k_ = md('index', 1) - md('pinky', 1)
            n_ = f_.cross(k_)
            if s == 'r':
                n_ = -n_
            rel = lambda v: conv(delta @ v)
            # cierre de los dedos (base, medio, punta), media de los cuatro
            mano_vec = mano_m.to_3x3() @ Vector((0, 1, 0))
            curl = [0.0, 0.0, 0.0]
            for d in ('index', 'middle', 'ring', 'pinky'):
                prev = mano_vec
                for n in (1, 2, 3):
                    v = g(N['dedo'].format(d=d, n=n, S='{S}')).to_3x3() @ Vector((0, 1, 0))
                    curl[n - 1] += angulo(prev, v) / 4.0
                    prev = v
            pul = []
            prev = mano_vec
            for n in (1, 2, 3):
                v = g(N['pulgar'].format(n=n, S='{S}')).to_3x3() @ Vector((0, 1, 0))
                pul.append(angulo(prev, v) * (0.5 if n == 1 else 1.0))
                prev = v
            larg = (codo - hom).length + (mu - codo).length
            frames[s].append({
                'muneca': list(rel(mu - ojos) / larg),       # relativo a la cabeza, en «largos de brazo»
                'codo': list(rel(codo - (hom + mu) / 2).normalized()),
                'adelante': list(rel(f_).normalized()),
                'palma': list(rel(n_).normalized()),
                'curl': curl, 'pulgar': pul})
    nom = nombre or accion
    datos[nom] = {'dur': n_out / FPS, 'frames': frames}
    print('UAL', nom, n_out, 'fotogramas de', tipo)
json.dump(datos, open(salida, 'w'))
