"""La madre, paso 2: la sonrisa. Aplica los gestos (ARKit) del ajuste, corrige lo que falta con los puntos de la imagen y
deja la malla sonriendo, con la forma «neutra» (Adela) y «grito». python3 cara.py <cuerpo.blend> <datos> <salida.blend>
datos = carpeta con arkit.npz, corr.npz (puntos: triángulo, baricéntricas, píxel) y base.npz"""
import bpy, bmesh, sys, json, os, numpy as np
src, dat, out = sys.argv[1:4]; aq = os.path.dirname(os.path.abspath(__file__))
aj = json.load(open(aq+'/cara_ajuste.json')); c = np.array(aj['cam']); E = {k[2:]: v for k, v in aj['w'].items() if k[:2] == 'e:'}
A = np.load(dat+'/arkit.npz'); K = np.load(dat+'/corr.npz'); cen = np.array([0, 0, 1.70])
bpy.ops.wm.open_mainfile(filepath=src)
def rotm(a):
    x, y, z = a; cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
    return np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])@np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])@np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
Rm = rotm(c[:3]); d0 = np.exp(c[3]); f = c[4]*d0
def proy(P): q = (P-cen)@Rm.T; d = d0+q[:, 1]; return np.stack([c[5]+f*q[:, 0]/d, c[6]-f*q[:, 2]/d], 1), d
def mover(P, dp):      # corrimiento en píxeles → mundo, paralelo a la imagen
    d = proy(P)[1]; return np.stack([dp[:, 0]*d/f, np.zeros(len(P)), -dp[:, 1]*d/f], 1)@Rm
def gesto(n, E):
    r = 0
    for k, v in E.items():
        for s in ('', 'Left', 'Right'):
            if f'{n}|{k}{s}' in A: r = r+v*A[f'{n}|{k}{s}']
    return r
O = {}
for o in [o for o in bpy.data.objects if o.type == 'MESH']:
    n = o.name.replace('Human.', '').replace('Human', 'cuerpo'); kb = o.data.shape_keys.key_blocks if o.data.shape_keys else None
    b = np.array([v.co for v in (kb[0].data if kb else o.data.vertices)]); V = b.copy()
    if kb:
        for k in kb[1:]: V += k.value*(np.array([v.co for v in k.data])-b)
        o.shape_key_clear()
    O[n] = (o, V, V+gesto(n, E))
o, V0, V1 = O['cuerpo']; idx, bar, vale, R, W = (K[k] for k in ('idx', 'bar', 'vale', 'R', 'W'))
P = np.einsum('ij,ijk->ik', bar, V1[idx]); p, _ = proy(P); r = R-p; ok = vale & (np.linalg.norm(r, axis=1) < 45); print('residuo', np.linalg.norm(r[ok], axis=1).mean())
P, r, w = P[ok], r[ok], W[ok]
from scipy.interpolate import RBFInterpolator
rb = RBFInterpolator(p[ok], r, kernel='thin_plate_spline', smoothing=6000/np.maximum(w, .3), neighbors=None)
def corrige(V, fuerza=1.):
    q, _ = proy(V); D = np.linalg.norm(q[:, None]-p[ok][None], axis=2).min(1) if len(V) < 30000 else 0
    k = np.clip(1-(D-15)/150, 0, 1)*np.clip((.045-V[:, 1])/.07, 0, 1)*np.clip((V[:, 2]-1.50)/.05, 0, 1); k = k*k*(3-2*k); m = k > 0; d = np.zeros_like(V); d[m] = mover(V[m], rb(q[m]))*k[m, None]*fuerza; return d
sal = {}
for n, (ob, a, b) in O.items():
    if 'high-poly' in n:        # los ojos no se deforman: se mueven enteros
        d = np.zeros_like(b); 
        for s in (1, -1): m = b[:, 0]*s > 0; q = b[m]; q = q[q[:, 1] < np.percentile(q[:, 1], 20)]; d[m] = corrige(q).mean(0)
    elif 'teeth' in n or 'tongue' in n:
        d = np.tile(corrige(np.array([[0, -.135, 1.615]]))[0]*.5, (len(b), 1)); g = gesto(n, {'jawOpen': E['jawOpen']}); baja = np.linalg.norm(g, axis=1); d -= g*.55      # los dientes, casi juntos
        if 'teeth' in n: m = b+d; q = m-m.mean(0); d += q*np.array([.06, 0, .10])
    else: d = corrige(b)
    sal[n] = b+d
P2 = np.einsum('ij,ijk->ik', bar, sal['cuerpo'][idx]); print('tras corregir', np.linalg.norm(R-proy(P2)[0], axis=1)[ok].mean())
# gestos: la malla base sonríe; «neutra» quita la sonrisa y los demás se suman (se pueden mezclar)
GES = {'parpadea': dict(eyeBlink=1.), 'entrecierra': dict(eyeSquint=1., cheekSquint=.8), 'ojos_abiertos': dict(eyeWide=1.3, browOuterUp=.5), 'ceno': dict(browDown=1.2, noseSneer=.35),
       'pena': dict(browInnerUp=1.2, mouthFrown=1.), 'boca_abierta': dict(jawOpen=1.35), 'gruñido': dict(noseSneer=1.2, mouthUpperUp=.9, mouthLowerDown=.7), 'estira': dict(mouthStretch=1.2, mouthDimple=.6),
       'sopla': dict(mouthFunnel=1.), 'sonrie_mas': dict(mouthSmile=.8, cheekSquint=.6, mouthStretch=.4), 'boca_torcida': dict(mouthLeft=1., mouthSmileLeft=.5), 'ceja_torcida': dict(browOuterUpLeft=1.4, browDownRight=1.2)}
for n, (ob, a, b) in O.items():
    ob.data.vertices.foreach_set('co', sal[n].astype(np.float32).ravel()); ob.shape_key_add(name='Basis', from_mix=False)
    for nom, q in [('neutra', a)]+[(k, sal[n]+gesto(n, e)) for k, e in GES.items()]:
        if 'high-poly' in n and nom != 'neutra': continue
        if np.abs(q-sal[n]).max() < 1e-5: continue
        k = ob.shape_key_add(name=nom, from_mix=False); k.data.foreach_set('co', q.astype(np.float32).ravel()); k.value = 0
    for m in list(ob.modifiers):
        if m.type in ('SUBSURF', 'MASK'): ob.modifiers.remove(m)
# más hundida: mejillas, sienes, cuencas; tendones del cuello y clavículas marcados (igual en todos los gestos)
def hunde(V):
    d = np.zeros_like(V); X = np.abs(V[:, 0]); Y = V[:, 1]; Z = V[:, 2]; sg = np.sign(V[:, 0]); g = lambda x, y, z, rx, ry, rz: np.exp(-(((X-x)/rx)**2+((Y-y)/ry)**2+((Z-z)/rz)**2))
    k = g(.056, -.110, 1.640, .016, .026, .020)*.0065; d[:, 0] -= sg*k*.9; d[:, 1] += k*.5              # mejillas
    k = g(.064, -.125, 1.752, .014, .022, .020)*.0045; d[:, 0] -= sg*k                                  # sienes
    k = g(.033, -.160, 1.712, .017, .025, .006)*.0020+g(.034, -.160, 1.686, .016, .025, .005)*.0028; d[:, 1] += k   # cuencas
    k = g(.058, -.128, 1.672, .012, .018, .007)*.0028; d[:, 0] += sg*k; d[:, 1] -= k*.6                   # pómulos
    t = np.clip((1.60-Z)/.105, 0, 1); lx = .052*(1-t)+.012*t; ly = -.045*(1-t)-.083*t; ca = (Z < 1.605) & (Z > 1.487)*(Y < .02); b = np.sin(np.pi*np.clip((Z-1.487)/.12, 0, 1)); k = (np.exp(-((X-lx)/.0065)**2)*.0055-np.exp(-((X-lx+.016*np.sign(lx-X))/.010)**2)*.0028)*b*(Y < ly+.03); d[:, 1] -= k; d[:, 0] += sg*k*.3   # esternocleidomastoideos
    k = np.exp(-((X-.020)/.012)**2)*np.exp(-((Z-1.515)/.020)**2)*(Y < -.05)*.003; d[:, 1] += k*0
    zc = 1.482+.14*np.clip(X-.02, 0, .15); k = np.exp(-((Z-zc)/.008)**2)*np.clip((X-.012)/.02, 0, 1)*np.clip((.16-X)/.04, 0, 1)*(Y < -.03)*.0065-np.exp(-((Z-zc-.020)/.011)**2)*np.clip((X-.02)/.03, 0, 1)*np.clip((.13-X)/.03, 0, 1)*(Y < -.01)*.008; d[:, 1] -= k; d[:, 2] += k*.3
    return d
kb = o.data.shape_keys.key_blocks; dh = hunde(np.array([v.co for v in kb[0].data]))
for k in kb: q = np.array([v.co for v in k.data])+dh; k.data.foreach_set('co', q.astype(np.float32).ravel())
o.data.vertices.foreach_set('co', np.array([v.co for v in kb[0].data]).astype(np.float32).ravel())
# piernas casi juntas (MakeHuman las trae abiertas y la falda quedaba como una campana): se giran con sus pesos y también los huesos
rig = bpy.data.objects['Human.rig']; HB = {b.name.replace('mixamorig:', ''): np.array(b.head_local) for b in rig.data.bones}; gn = {g.name.replace('mixamorig:', ''): g.index for g in o.vertex_groups}; nv = len(o.data.vertices)
ry = lambda a: np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]]); P0 = np.array([v.co for v in kb[0].data]); W_ = {}
for v in o.data.vertices:
    for g in v.groups: W_.setdefault(g.group, np.zeros(nv))[v.index] = g.weight
sum_ = sum(W_.get(g.index, 0) for g in o.vertex_groups if g.name.startswith('mixamorig:')); W_ = {q: x/np.maximum(sum_, 1e-6) for q, x in W_.items()}      # (MakeHuman no los trae sumando 1 en los pies)
dp_ = np.zeros_like(P0); hueso = {}
for s, k in (('Left', 1), ('Right', -1)):
    a1, a2 = np.radians(5.2)*k, np.radians(1.8)*k; H0, H1, H2 = (HB[s+q] for q in ('UpLeg', 'Leg', 'Foot')); R1 = ry(a1); f1 = lambda p, H0=H0, R1=R1: (p-H0)@R1.T+H0; R2 = ry(a2); K1 = f1(H1); f2 = lambda p, f1=f1, K1=K1, R2=R2: (f1(p)-K1)@R2.T+K1; K2 = f2(H2); R3 = ry(-(a1+a2)); f3 = lambda p, f2=f2, K2=K2, R3=R3: (f2(p)-K2)@R3.T+K2
    for n, f in (('UpLeg', f1), ('Leg', f2), ('Foot', f3), ('ToeBase', f3)):
        w = W_.get(gn.get(s+n, -1))
        if w is not None: dp_ += w[:, None]*(f(P0)-P0)
        hueso['mixamorig:'+s+n] = f
suelo = (P0+dp_)[:, 2].min()
for k in kb: q = np.array([v.co for v in k.data])+dp_; k.data.foreach_set('co', q.astype(np.float32).ravel())
o.data.vertices.foreach_set('co', np.array([v.co for v in kb[0].data]).astype(np.float32).ravel())
bpy.ops.object.select_all(action='DESELECT'); rig.hide_set(False); rig.select_set(True); bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT'); from mathutils import Vector
pt = {n: (f(np.array(rig.data.edit_bones[n].head)), f(np.array(rig.data.edit_bones[n].tail))) for n, f in hueso.items()}; rl = {n: rig.data.edit_bones[n].x_axis.copy() for n in pt}
for n, (a, b) in pt.items(): e = rig.data.edit_bones[n]; e.use_connect = False; e.head = Vector(a); e.tail = Vector(b)
bpy.ops.object.mode_set(mode='OBJECT'); print('pies a', round(float(pt['mixamorig:LeftFoot'][0][0]), 3), 'suelo', round(float(suelo), 3))
# fuera las piezas de ayuda de MakeHuman
me = o.data; gi = o.vertex_groups['body'].index; bm = bmesh.new(); bm.from_mesh(me); dl = bm.verts.layers.deform.active
bmesh.ops.delete(bm, geom=[v for v in bm.verts if gi not in v[dl]], context='VERTS'); bm.to_mesh(me); bm.free()
bpy.ops.wm.save_as_mainfile(filepath=out); print('CARA OK', len(me.vertices))
