"""python3 choques.py b4.blend [anim,anim] [paso]: ¿se mete una mano en la otra (o en la otra manga)? Por fotograma: vértices metidos y cuánto (mm).
También dedo contra dedo de la misma mano."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from evan import *
import bpy, pickle, hashlib, agarres as ag, animaciones; from mathutils.bvhtree import BVHTree; from mathutils import Vector
F = sys.argv[1]; e = Evan(F); CL = '/tmp/ev/agarres_'+hashlib.md5(open(ag.__file__, 'rb').read()+open(F, 'rb').read()).hexdigest()[:10]+'.pkl'; AG = pickle.load(open(CL, 'rb')) if os.path.exists(CL) else ag.todos(e)
T = animaciones.todas(e, AG); quien = sys.argv[2].split(',') if len(sys.argv) > 2 and sys.argv[2] else [k for k in T if 'Left' in (T[k]()[2].get('manos') or []) and 'Right' in (T[k]()[2].get('manos') or [])]; paso = int(sys.argv[3]) if len(sys.argv) > 3 else 3
O = {k: bpy.data.objects[k] for k in ('brazo_izq', 'brazo_der', 'manga_izq', 'manga_der')}
DE = ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky')
def dedo(o):      # de qué dedo es cada vértice
    g = {x.index: next((i for i, d in enumerate(DE) if d in x.name and x.name[-1] in '23'), -1) for x in o.vertex_groups}; return np.array([max(((q.weight, g[q.group]) for q in v.groups), default=(0, -1))[1] for v in o.data.vertices])
D = {k: dedo(O[k]) for k in ('brazo_izq', 'brazo_der')}
def malla(o, dg):
    q = o.evaluated_get(dg); me = q.to_mesh(); v = np.empty(len(me.vertices)*3, np.float32); me.vertices.foreach_get('co', v); M = np.array(o.matrix_world); v = v.reshape(-1, 3)@M[:3, :3].T+M[:3, 3]; p = [tuple(x.vertices) for x in me.polygons]; q.to_mesh_clear(); return v, p
def metidos(v, ar, tope=.03):
    n, h = 0, 0.
    for x in v:
        co, no, i, d = ar.find_nearest(Vector(x), tope)
        if co is not None and (Vector(x)-co).dot(no) < 0: n += d > .0012; h = max(h, d)
    return n, h
if 'arregla' in sys.argv:      # aparta la derecha lo justo, repartido en el tiempo para que no dé tirones
    from scipy.ndimage import gaussian_filter1d as gf, maximum_filter1d as mf
    for k in quien:
        n = len(T[k]()[0]); X = animaciones.APARTA.get(k, np.zeros((n, 3))).copy()
        for vuelta in range(9):
            animaciones.APARTA[k] = X; L, _, info = T[k](); E_ = np.zeros((n, 3)); mal = 0
            for f in range(0, n, 2):
                e.al_blender(L, f); bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); Q = {q: malla(o, dg) for q, o in O.items()}; em = []
                for a, b, sg in (('brazo_izq', 'brazo_der', 1), ('brazo_der', 'brazo_izq', -1), ('brazo_der', 'manga_izq', -1), ('brazo_izq', 'manga_der', 1)):
                    v = Q[a][0]; w = Q[b][0]; lo, hi = w.min(0)-.01, w.max(0)+.01; m = ((v > lo) & (v < hi)).all(1)
                    if not m.any(): continue
                    ar = BVHTree.FromPolygons([tuple(x) for x in w], Q[b][1])
                    for x in v[m]:
                        co, no, i, d = ar.find_nearest(Vector(x), .035)
                        if co is not None and (Vector(x)-co).dot(no) < 0 and d > .0008: em.append((d, sg*(np.array(x)-np.array(co))))
                if em: h = max(q[0] for q in em); g = sum(q[1]*q[0] for q in em); E_[f] = N(g)*(h+.001)*.75; mal = max(mal, h)
            print('ARREGLA', k, vuelta, f'{mal*1000:.1f} mm', flush=True)
            if mal < .0022: break
            for c in range(3): E_[1::2, c] = E_[0::2, c][:len(E_[1::2])]
            S = gf(E_, 2.2, axis=0); a = np.linalg.norm(E_, axis=1); b = np.linalg.norm(S, axis=1); S *= np.clip(a.max()/max(b.max(), 1e-6), 1, 2.2); X = X+S
        animaciones.APARTA[k] = X
    np.savez(animaciones._D, **animaciones.APARTA)
for k in quien:
    L, _, info = T[k](); peor = []
    for f in range(0, len(L), paso):
        e.al_blender(L, f); bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); Q = {n: malla(o, dg) for n, o in O.items()}; r = []
        for a, b in (('brazo_izq', 'brazo_der'), ('brazo_der', 'brazo_izq'), ('brazo_der', 'manga_izq'), ('brazo_izq', 'manga_der')):
            v = Q[a][0]; w = Q[b][0]; lo, hi = w.min(0)-.01, w.max(0)+.01; m = ((v > lo) & (v < hi)).all(1)
            if not m.any(): continue
            ar = BVHTree.FromPolygons([tuple(x) for x in w], Q[b][1]); n, h = metidos(v[m], ar)
            if n: r.append((h, n, a+'→'+b))
        for s in ('brazo_izq', 'brazo_der'):
            v, p = Q[s]
            for i in range(1, 4):      # cada dedo con su vecino
                A = D[s] == i; B = D[s] == i+1; pb = [q for q in p if all(B[j] for j in q)]
                if A.any() and pb: n, h = metidos(v[A], BVHTree.FromPolygons([tuple(x) for x in v], pb), .012); (r.append((h, n, s+' '+DE[i]+'/'+DE[i+1])) if h > .003 and n > 4 else None)
        if r: h, n, q = max(r); peor.append((h, f, n, q))
    peor.sort(reverse=True); print(f'CHOCA {k:14s}', 'limpia' if not peor else f'{len(peor)} de {len(range(0, len(L), paso))} fotogramas · '+' | '.join(f'f{f} {h*1000:.1f} mm ({n}) {q}' for h, f, n, q in peor[:4]), flush=True)
