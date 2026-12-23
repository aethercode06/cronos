"""Animaciones de los personajes (madre y Damian) con capturas de movimiento de CMU (mocap.cs.cmu.edu, uso libre) y
retoques a mano. Todo en numpy; al final se escriben las claves en Blender.
  p = Personaje(rig)                     lee el esqueleto (nombres mixamorig:*)
  c = p.captura(bvh, a, b, …)            Clip con el movimiento pasado a su cuerpo (30 por segundo)
  c = p.quieto(n)                        Clip parado de n fotogramas
  c.gira(hueso, eje, ángulos)            gira un hueso en el mundo (lo de detrás le sigue)
  c.ik('Left', 'mano'|'pie', puntos, k)  lleva la mano o el pie a un sitio
  c.dedos('Left', curva, abre)           cierra (0-1) y separa los dedos
  c.cuelga(cadenas, …)                   pelo y falda con peso y choques
  p.escribe('nombre', c)                 acción de Blender"""
import numpy as np, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bvh
M = 'mixamorig:'
CMU = os.environ.get('CMU', '/tmp/mocap/cmu-mocap/data')
C = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)          # Y arriba, mira a +Z → Z arriba, mira a −Y
N = lambda v: v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def rot(eje, a):
    """matrices de girar a (radianes, vector) alrededor de eje (3) o ejes (F,3)"""
    a = np.atleast_1d(np.asarray(a, float)); e = N(np.broadcast_to(np.asarray(eje, float), a.shape+(3,)))
    K = np.zeros(a.shape+(3, 3)); x, y, z = e[..., 0], e[..., 1], e[..., 2]
    K[..., 0, 1], K[..., 0, 2], K[..., 1, 0], K[..., 1, 2], K[..., 2, 0], K[..., 2, 1] = -z, y, z, -x, -y, x
    s = np.sin(a)[..., None, None]; c = np.cos(a)[..., None, None]
    return np.eye(3)+s*K+(1-c)*(K@K)
def entre(u, v):
    """giro mínimo de la dirección u a la v"""
    u, v = N(np.atleast_2d(u)), N(np.atleast_2d(v)); x = np.cross(u, v); s = np.linalg.norm(x, axis=-1); c = (u*v).sum(-1)
    malo = s < 1e-6; x[malo] = np.cross(u[malo], [0.3, .5, .81]) if malo.any() else x[malo]
    return rot(x, np.arctan2(s, c))
def ort(R):
    u, _, v = np.linalg.svd(R); d = np.linalg.det(u@v); u[..., :, 2] *= d[..., None]; return u@v
def mezcla(A, B, k):
    k = np.asarray(k, float); k = k.reshape(k.shape+(1,)*(A.ndim-k.ndim)); return ort(A*(1-k)+B*k)
def cur(pts, n, fps=30.):
    """curva suave que pasa por (segundo, valor)"""
    t = np.arange(n)/fps; x = np.array([p[0] for p in pts], float); y = np.array([p[1] for p in pts], float)
    i = np.clip(np.searchsorted(x, t, 'right')-1, 0, len(x)-2); u = np.clip((t-x[i])/(x[i+1]-x[i]), 0, 1); u = u*u*(3-2*u)
    return (y[i].T*(1-u)+y[i+1].T*u).T
def ruido(n, seg, sem=0, fps=30.):
    r = np.random.default_rng(sem); k = max(4, int(n/fps/seg)+3); v = r.uniform(-1, 1, k); v[-3:] = v[:3]
    x = np.linspace(0, k-3, n, endpoint=False); i = x.astype(int); u = x-i; u = u*u*(3-2*u); return v[i]*(1-u)+v[i+1]*u
MAPA = {'Hips': 'Hips', 'Spine': 'LowerBack', 'Spine1': 'Spine', 'Spine2': 'Spine1', 'Neck': 'Neck', 'Neck1': 'Neck1', 'Head': 'Head'}
for s in ('Left', 'Right'):
    for q in ('Shoulder', 'Arm', 'ForeArm', 'Hand', 'UpLeg', 'Leg', 'Foot', 'ToeBase'): MAPA[s+q] = s+q
_c = {}
class Personaje:
    def __init__(s, rig):
        s.rig = rig; bs = [b for b in rig.data.bones]; s.n = [b.name for b in bs]; s.i = {n: k for k, n in enumerate(s.n)}
        W = np.array(rig.matrix_world.to_3x3()); esc = np.cbrt(abs(np.linalg.det(W))); s.esc = esc
        s.pa = np.array([s.i[b.parent.name] if b.parent else -1 for b in bs]); s.R0 = np.array([ort(np.array(b.matrix_local.to_3x3())) for b in bs])
        s.H = np.array([np.array(b.head_local) for b in bs]); s.T = np.array([np.array(b.tail_local) for b in bs])
        s.Rw = ort(W); s.R0 = s.Rw@s.R0; s.H = (s.Rw@s.H.T).T*esc; s.T = (s.Rw@s.T.T).T*esc
        s.orden = []; 
        def baja(k):
            s.orden.append(k)
            for j in np.where(s.pa == k)[0]: baja(j)
        for k in np.where(s.pa < 0)[0]: baja(k)
        s.cad = s.H[s.b('Hips')][2]
    def b(s, n): return s.i.get(M+n, s.i.get(n, -1))
    def quieto(s, n):
        nb = len(s.n); G = np.broadcast_to(s.R0, (n, nb, 3, 3)).copy(); return Clip(s, s._local(G), np.tile(s.H[s.b('Hips')], (n, 1)))
    def _local(s, G):
        L = np.zeros_like(G)
        for k in s.orden:
            p = s.pa[k]; L[:, k] = (np.swapaxes(s.R0[k], 0, 1)[None]@G[:, k]) if p < 0 else np.swapaxes(G[:, p]@(s.R0[p].T@s.R0[k]), 1, 2)@G[:, k]
        return L
    def captura(s, nom, a, b, vel=1., gira=None, espejo=False, tiempos=None):
        """a, b en fotogramas de 30 por segundo; vel = más rápido; tiempos = fotogramas exactos (para tirones)"""
        if nom not in _c: 
            f = f'{CMU}/{int(nom.split("_")[0]):03d}/{nom}.bvh'; _c[nom] = bvh.fk(f, 1)
        nn, pa, X, G = _c[nom]; ix = {q: k for k, q in enumerate(nn)}
        t = np.arange(a, b, vel) if tiempos is None else np.asarray(tiempos, float); t = np.clip(t*4, 0, len(X)-2); i = t.astype(int); u = t-i
        Xs = X[i]*(1-u)[:, None, None]+X[i+1]*u[:, None, None]; Gs = mezcla(G[i], G[i+1], np.repeat(u[:, None], len(nn), 1))
        D = C@(Gs@np.swapaxes(G[0], 1, 2)[None])@C.T; h = Xs[:, ix['Hips']]@C.T; al = X[0, ix['Hips']][1]; al2 = al-X[0, :, 1].min(); al = al2 if abs(al/al2-1) > .08 else al; e = s.cad/al; h = h*e; h[:, 2] += s.cad-e*al-(X[0, :, 1].min()*e if al == al2 else 0)      # algunas empiezan con la cadera en el origen: la altura se mide hasta los pies
        if espejo:
            E = np.diag([-1., 1, 1]); D2 = E@D@E; D = D2.copy(); h = h*[-1, 1, 1]
            for q in nn:
                if q.startswith('Left'): r = 'Right'+q[4:]; D[:, ix[q]], D[:, ix[r]] = D2[:, ix[r]], D2[:, ix[q]]
        # de cara a −Y al empezar
        if gira is None: f = (D[:, ix['Hips']]@np.array([0, -1., 0]))[:max(1, len(D)//6)].mean(0); gira = -math.atan2(f[0], -f[1])
        Z = rot([0, 0, 1], gira)[0]; D = Z@D; h = h@Z.T; h[:, :2] -= h[0, :2]; h[:, :2] += s.H[s.b('Hips')][:2]
        T = np.broadcast_to(s.R0, (len(t), len(s.n), 3, 3)).copy(); G2 = T.copy(); hecho = {}
        for q, o in MAPA.items():
            k = s.b(q)
            if k < 0: continue
            Al = np.eye(3)
            if q.endswith(('Arm', 'Hand')):
                lado = 1. if q.startswith('Left') else -1.; fin = s.H[s.b(q[:4 if lado > 0 else 5]+'HandMiddle1')] if q.endswith('Hand') else s.H[[j for j in np.where(s.pa == k)[0]][0]]
                Al = entre(fin-s.H[k], [lado, 0, 0])[0]
            hecho[k] = D[:, ix[o]]@(Al@s.R0[k])
        for k in s.orden:
            if k in hecho: G2[:, k] = hecho[k]
            elif s.pa[k] >= 0: G2[:, k] = G2[:, s.pa[k]]@(s.R0[s.pa[k]].T@s.R0[k])
        c = Clip(s, s._local(G2), h); c.src = nom; return c
    def escribe(s, nom, c, bucle=False):
        import bpy
        from mathutils import Matrix
        c.antebrazos(); c.medios()
        rg = s.rig; rg.animation_data_create(); ac = bpy.data.actions.new(nom); ac.use_fake_user = True; rg.animation_data.action = ac
        L = c.L; F = len(L); hk = s.b('Hips'); rk = s.b('Root'); cola = {}
        from mathutils import Matrix as Mx
        def fc(dp, i): return ac.fcurve_ensure_for_datablock(rg, dp, index=i)
        fr = np.arange(F, dtype=np.float32)
        def pon(dp, i, v):
            f = fc(dp, i); f.keyframe_points.add(F); a = np.empty(F*2, np.float32); a[0::2] = fr; a[1::2] = v; f.keyframe_points.foreach_set('co', a); f.keyframe_points.foreach_set('interpolation', np.full(F, 1, np.int32)); f.update()
        for k, n in enumerate(s.n):
            if k == rk and np.allclose(L[:, k], np.eye(3), atol=1e-5): continue
            q = np.array([Mx(m).to_quaternion() for m in L[:, k]]); 
            for i in range(1, F):
                if (q[i]*q[i-1]).sum() < 0: q[i] = -q[i]
            rg.pose.bones[n].rotation_mode = 'QUATERNION'
            for i in range(4): pon(f'pose.bones["{n}"].rotation_quaternion', i, q[:, i])
        d = (c.h-s.H[hk])@s.R0[hk]/s.esc if s.pa[hk] < 0 or np.allclose(L[:, s.pa[hk]], np.eye(3)) else None
        if d is None: raise SystemExit('la raíz no puede girar')
        for i in range(3): pon(f'pose.bones["{s.n[hk]}"].location', i, d[:, i])
        return ac
class Clip:
    def __init__(s, p, L, h): s.p = p; s.L = L; s.h = h.copy()
    def __len__(s): return len(s.L)
    def copia(s): return Clip(s.p, s.L.copy(), s.h)
    def fk(s):
        p = s.p; F = len(s.L); G = np.zeros_like(s.L); X = np.zeros((F, len(p.n), 3)); hk = p.b('Hips')
        for k in p.orden:
            q = p.pa[k]
            if q < 0: G[:, k] = p.R0[k]@s.L[:, k]; X[:, k] = p.H[k]
            else:
                B = G[:, q]@p.R0[q].T; G[:, k] = B@p.R0[k]@s.L[:, k]; X[:, k] = X[:, q]+B@(p.H[k]-p.H[q])
            if k == hk: X[:, k] = s.h
        return G, X
    def pon(s, k, g, G=None):
        """giro en el mundo g (F,3,3) para el hueso k"""
        g = np.asarray(g, float); x = N(g[..., 0]); y = g[..., 1]-x*(x*g[..., 1]).sum(-1, keepdims=True); y = N(y); g = np.stack([x, y, np.cross(x, y)], -1)       # giro limpio (al encadenar cuentas se iba deformando)
        p = s.p; G = s.fk()[0] if G is None else G; q = p.pa[k]; s.L[:, k] = np.swapaxes(G[:, q]@(p.R0[q].T@p.R0[k]), 1, 2)@g
    def gira(s, n, eje, a, k=1.):
        """a en grados (número o curva); eje del mundo, o 'x','y','z' propios: x = asentir (＋ hacia abajo), y = ladear, z = girar"""
        i = s.p.b(n); 
        if i < 0: return s
        G, _ = s.fk(); a = np.radians(np.broadcast_to(np.asarray(a, float), (len(s),)))
        if isinstance(eje, str):
            v = {'x': [1., 0, 0], 'y': [0, -1., 0], 'z': [0, 0, 1.]}[eje]; e = (G[:, i]@s.p.R0[i].T)@np.array(v)
        else: e = eje
        s.pon(i, rot(e, a)@G[:, i], G); return s
    def reparte(s, ns, eje, a):
        for n, k in ns: s.gira(n, eje, np.asarray(a, float)*k)
        return s
    def sube(s, dz): s.h[:, 2] += dz; return s
    def ik(s, lado, que, pt, k=1., polo=None, orienta=None):
        a, b, c = (s.p.b(lado+q) for q in (('Arm', 'ForeArm', 'Hand') if que == 'mano' else ('UpLeg', 'Leg', 'Foot'))); G, X = s.fk(); A, B, D = X[:, a], X[:, b], X[:, c]
        k = np.broadcast_to(np.asarray(k, float), (len(s),)); pt = D*(1-k)[:, None]+np.broadcast_to(pt, D.shape)*k[:, None]
        l1 = np.linalg.norm(s.p.H[b]-s.p.H[a]); l2 = np.linalg.norm(s.p.H[c]-s.p.H[b]); v = pt-A; d = np.clip(np.linalg.norm(v, axis=1), abs(l1-l2)+.01, (l1+l2)*.997); u = N(v)
        po = (B-A) if polo is None else np.broadcast_to(np.asarray(polo, float), A.shape); w = N(po-(po*u).sum(1)[:, None]*u)
        ca = np.clip((l1*l1+d*d-l2*l2)/(2*l1*d), -1, 1); nB = A+u*(l1*ca)[:, None]+w*(l1*np.sqrt(1-ca*ca))[:, None]; nD = A+u*d[:, None]
        Gd = G[:, c].copy(); s.pon(a, entre(B-A, nB-A)@G[:, a], G); G2, X2 = s.fk(); s.pon(b, entre(X2[:, c]-X2[:, b], nD-X2[:, b])@G2[:, b], G2)
        G3, _ = s.fk(); s.pon(c, Gd if orienta is None else mezcla(Gd, np.broadcast_to(orienta, Gd.shape), k), G3); return s
    def mano(s, lado, dedos, palma, k=1., flex=(-50, 45), desv=(-10, 18), giro=(-85, 85)):
        """orienta la mano: hacia dónde van los dedos y hacia dónde mira la palma, sin pasar de lo que dobla una muñeca de verdad
        (flex: + hacia la palma; desv: + hacia el meñique; giro: del antebrazo). Llamar después de ik"""
        p = s.p; F = len(s); f, h = p.b(lado+'ForeArm'), p.b(lado+'Hand'); z = 1. if lado == 'Left' else -1.; G, _ = s.fk(); B = G[:, f]@p.R0[f].T; H = p.H; ax = N(H[p.b(lado+'HandPinky1')]-H[p.b(lado+'HandIndex1')]); lar = N(H[p.b(lado+'HandMiddle1')]-H[h]); ax = N(ax-lar*(ax@lar)); pal = N(np.cross(lar, ax))*-z      # la palma: hacia donde ya se curvan los dedos en reposo
        ej = N(H[h]-H[f]); a = np.einsum('fij,j->fi', B, ej); D = N(np.broadcast_to(np.asarray(dedos, float), (F, 3))); Q = N(np.broadcast_to(np.asarray(palma, float), (F, 3))); Q = N(Q-D*(Q*D).sum(1, keepdims=True)); per = lambda v, e: N(v-e*(v*e).sum(1, keepdims=True)+1e-9)
        ang = lambda u, v, e: np.arctan2((np.cross(u, v)*e).sum(1), (u*v).sum(1)); lim = lambda x, r: np.clip(x, np.radians(r[0]), np.radians(r[1]))
        # la palma en la muñeca recta: se deshace primero la flexión que pide la mano
        X_ = np.cross(Q, D); X_ = per(X_, a); P0 = per(np.einsum('fij,j->fi', B, pal), a); A0 = per(np.einsum('fij,j->fi', B, ax), a)*z; t = lim(ang(A0, -X_, a), giro); R = rot(a, t)
        L1 = np.einsum('fij,fj->fi', R, np.einsum('fij,j->fi', B, lar)); A1 = np.einsum('fij,fj->fi', R, np.einsum('fij,j->fi', B, ax)); e = A1*z*-1.; q = lim(-ang(per(L1, e), per(D, e), -e), flex) if False else lim(ang(per(L1, e), per(D, e), e), flex); R = rot(e, q)@R
        P2 = np.einsum('fij,fj->fi', R, np.einsum('fij,j->fi', B, pal)); L2 = np.einsum('fij,fj->fi', R, np.einsum('fij,j->fi', B, lar)); u = lim(ang(per(L2, P2), per(D, P2), P2)*z, desv)*z; R = rot(P2, u)@R; s.med = [float(np.degrees(np.abs(x)).max()) for x in (t, q, u)]
        g = R@B@p.R0[h]; s.pon(h, g if np.ndim(k) == 0 and k == 1 else mezcla(G[:, h], g, np.broadcast_to(np.asarray(k, float), (F,))), G); return s
    def antebrazos(s):
        """reparte el giro de la mano por el antebrazo (huesos ForeArmTwist)"""
        p = s.p
        for lado in ('Left', 'Right'):
            h, f, t1, t2 = (p.b(lado+q) for q in ('Hand', 'ForeArm', 'ForeArmTwist1', 'ForeArmTwist2'))
            if t1 < 0: continue
            e = N(p.H[h]-p.H[f]); G, _ = s.fk(); D = np.swapaxes(G[:, f]@p.R0[f].T, 1, 2)@(G[:, h]@p.R0[h].T); w = np.array([[m[2, 1]-m[1, 2], m[0, 2]-m[2, 0], m[1, 0]-m[0, 1]] for m in D]); qw = np.sqrt(np.maximum(1e-9, 1+np.trace(D, axis1=1, axis2=2)))/2; tw = 2*np.arctan2((w/(4*qw[:, None]))@e, qw)
            for b, k in ((t1, .5), (t2, 1.)): s.L[:, b] = p.R0[b].T@rot(e, tw*k)@p.R0[b]
        return s
    def medios(s):
        """huesos de media articulación (…Medio doblan la mitad) y ArmTwist1/2 (deshacen el giro del brazo): los que haya"""
        p = s.p; I3 = np.eye(3)
        def giro(D, e):
            w = np.stack([D[:, 2, 1]-D[:, 1, 2], D[:, 0, 2]-D[:, 2, 0], D[:, 1, 0]-D[:, 0, 1]], 1); qw = np.sqrt(np.maximum(1e-9, 1+np.trace(D, axis1=1, axis2=2)))/2; return 2*np.arctan2((w/(4*qw[:, None]))@e, qw)
        for l in ('Left', 'Right'):
            for q, h in (('Arm', 'ForeArm'), ('ForeArm', 'Hand'), ('UpLeg', 'Leg'), ('Leg', 'Foot'), ('Foot', 'ToeBase')):
                k, m = p.b(l+q), p.b(l+q+'Medio')
                if m < 0: continue
                D = p.R0[k]@s.L[:, k]@p.R0[k].T; e = N(p.H[p.b(l+h)]-p.H[k]); tw = (giro(D, e)+np.pi)%(2*np.pi)-np.pi; S = D@rot(e, -tw) if q in ('Arm', 'UpLeg') else D; s.L[:, m] = p.R0[m].T@mezcla(np.broadcast_to(I3, D.shape).copy(), S, np.full(len(D), .5))@p.R0[m]
                if q == 'Arm':
                    for t, f in ((1, 1.), (2, .5)):
                        b = p.b(f'{l}ArmTwist{t}')
                        if b >= 0: s.L[:, b] = p.R0[b].T@rot(e, -tw*f)@p.R0[b]
        return s
    def dedos(s, lado, cierra, abre=0., pulgar=None):
        """cierra: 0 estirados, 1 puño (número o curva, o dict por dedo); abre: grados de separación"""
        p = s.p; F = len(s); man = p.b(lado+'Hand'); k = 1. if lado == 'Left' else -1.
        def rest(n): return p.H[p.b(n)]
        ax = N(rest(lado+'HandPinky1')-rest(lado+'HandIndex1')); lar = N(rest(lado+'HandMiddle1')-p.H[man]); pal = N(np.cross(lar, ax))*-k   # hacia donde se cierra (hacia la palma; antes los dedos se doblaban hacia atrás)
        for d, o in (('Index', -1.), ('Middle', -.25), ('Ring', .45), ('Pinky', 1.2), ('Thumb', 0)):
            q = cierra.get(d, 0.) if isinstance(cierra, dict) else (cierra if d != 'Thumb' else (np.asarray(cierra)*.6 if pulgar is None else pulgar)); q = np.broadcast_to(np.asarray(q, float), (F,))
            for j, g in ((1, 62), (2, 95), (3, 60)) if d != 'Thumb' else ((1, 28), (2, 35), (3, 45)):
                i = p.b(f'{lado}Hand{d}{j}'); 
                if i < 0: continue
                hi = np.where(p.pa == i)[0]; v = N((p.H[hi[0]] if len(hi) else p.T[i])-p.H[i]); e = np.cross(v, pal if d != 'Thumb' else N(ax*1.+pal*.5))
                R = rot(e, np.radians(q*g)); 
                if j == 1 and o: R = rot(pal, np.radians(np.broadcast_to(abre, (F,))*o*k*(-1.)))@R
                s.L[:, i] = p.R0[i].T@R@p.R0[i]@s.L[:, i]*1.
        return s
    def recorta(s, a, b): return Clip(s.p, s.L[a:b].copy(), s.h[a:b])
    def sitio(s):
        """quita el avance (deja el balanceo) y devuelve metros por segundo"""
        F = len(s); d = s.h[-1, :2]-s.h[0, :2]; s.h[:, :2] -= np.linspace(0, 1, F)[:, None]*d; s.h[:, :2] += s.p.H[s.p.b('Hips')][:2]-s.h[:, :2].mean(0); s.vel = float(np.linalg.norm(d)/(F/30.)); return s
    def bucle(s, m=8):
        """funde el final con el principio: el clip se acorta m fotogramas"""
        F = len(s); k = np.linspace(0, 1, m+2)[1:-1]; k = k*k*(3-2*k); L = s.L[:F-m].copy(); h = s.h[:F-m].copy(); L[:m] = mezcla(s.L[F-m:], s.L[:m], np.repeat(k[:, None], L.shape[1], 1)); h[:m] = s.h[F-m:]*(1-k)[:, None]+s.h[:m]*k[:, None]
        return Clip(s.p, L, h)
    def une(s, o, m=10):
        """s y luego o, fundiendo m fotogramas (o empieza donde acaba s)"""
        k = np.linspace(0, 1, m+2)[1:-1]; k = k*k*(3-2*k); a, b = s, o.copia(); L = np.concatenate([a.L[:-m], mezcla(a.L[-m:], b.L[:m], np.repeat(k[:, None], a.L.shape[1], 1)), b.L[m:]])
        h = np.concatenate([a.h[:-m], a.h[-m:]*(1-k)[:, None]+b.h[:m]*k[:, None], b.h[m:]]); return Clip(s.p, L, h)
    def funde(s, o, k):
        k = np.broadcast_to(np.asarray(k, float), (len(s),)); return Clip(s.p, mezcla(s.L, o.L, np.repeat(k[:, None], s.L.shape[1], 1)), s.h*(1-k)[:, None]+o.h*k[:, None])
    def cuelga(s, cadenas, g=(0, 0, -9.8), rigido=.12, frena=.06, choca=(), aro=False, suelo=None, ciclos=1, abre=1.35):
        """cadenas: listas de huesos; choca: (hueso a, hueso b, radio) cápsulas entre las cabezas de dos huesos"""
        p = s.p; G, X = s.fk(); F = len(s); K = np.array([[p.b(b) for b in c] for c in cadenas]); nc, nb = K.shape; pad = p.pa[K[:, 0]]
        cola = p.T[K[:, -1]]; J0 = np.concatenate([p.H[K], cola[:, None]], 1); lon = np.linalg.norm(np.diff(J0, axis=1), axis=2); sub = 4; dt = 1/30/sub; g = np.asarray(g, float)
        ref = np.zeros((F, nc, nb+1, 3))
        for c in range(nc): B = G[:, pad[c]]@p.R0[pad[c]].T; ref[:, c] = X[:, pad[c]][:, None]+np.einsum('fij,bj->fbi', B, J0[c]-p.H[pad[c]])
        aros = np.linalg.norm(J0-np.roll(J0, -1, 0), axis=2) if aro else None
        x = ref[0].copy(); v = x.copy(); sal = np.zeros((F, nc, nb+1, 3)); caps = [(p.b(a), p.b(b), r) for a, b, r in choca]
        for cic in range(ciclos+1 if ciclos > 1 else 1):
            for f in range(F):
                f0 = f-1 if f > 0 else (F-1 if ciclos > 1 else 0)
                for q in range(sub):
                    u = (q+1)/sub; R = ref[f0]*(1-u)+ref[f]*u; y = x+(x-v)*(1-frena)+g*dt*dt; v = x.copy(); y[:, 0] = R[:, 0]
                    for it in range(3):
                        # tira hacia su forma, en el marco del trozo anterior
                        for j in range(1, nb+1):
                            if j == 1: obj = y[:, 0]+(R[:, 1]-R[:, 0])
                            else:
                                Q = entre(R[:, j-1]-R[:, j-2], y[:, j-1]-y[:, j-2]); obj = y[:, j-1]+np.einsum('cij,cj->ci', Q, R[:, j]-R[:, j-1])
                            y[:, j] += (obj-y[:, j])*(rigido/(1+.4*(j-1)))
                        for a, b, r in caps:
                            A = X[f0, a]*(1-u)+X[f, a]*u; Bb = X[f0, b]*(1-u)+X[f, b]*u; e = Bb-A
                            for j in range(1, nb+1):
                                for m_ in (0., .5) if j > 0 else (0.,):
                                    pt = y[:, j]*(1-m_)+y[:, j-1]*m_; t = np.clip(((pt-A)@e)/(e@e), 0, 1); w = pt-A-t[:, None]*e; d = np.linalg.norm(w, axis=1); fu = np.maximum(0, r-d); y[:, j] += (w/np.maximum(d, 1e-5)[:, None])*(fu*(1. if m_ == 0 else 1.2))[:, None]
                        if suelo is not None: y[:, 1:, 2] = np.maximum(y[:, 1:, 2], suelo) if g[2] < 0 else np.maximum(y[:, 1:, 2], suelo)
                        if aro:
                            for j in range(1, nb+1):
                                o = np.roll(y[:, j], -1, 0); e = o-y[:, j]; d = np.linalg.norm(e, axis=1); f_ = np.clip(d, aros[:, j]*.55, aros[:, j]*abre); cor = e*((d-f_)/np.maximum(d, 1e-5)*.5)[:, None]; y[:, j] += cor; y[:, j] -= np.roll(cor, 1, 0)
                        for j in range(1, nb+1): y[:, j] = y[:, j-1]+N(y[:, j]-y[:, j-1])*lon[:, j-1][:, None]
                    x = y
                sal[f] = x
        for c in range(nc):
            for j in range(nb):
                G, X = s.fk() if j else (G, X); k = K[c, j]; Bp = G[:, p.pa[k]]@p.R0[p.pa[k]].T; d0 = np.einsum('fij,j->fi', Bp, J0[c, j+1]-J0[c, j]); g0 = Bp@p.R0[k]; s.pon(k, entre(d0, sal[:, c, j+1]-sal[:, c, j])@g0, G)
        return s
