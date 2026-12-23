"""Los brazos de Evan en numpy: agarres resueltos con la mano de verdad (la malla entera contra la forma del objeto: los dedos tocan y nada lo
atraviesa) y brazos colocados delante de los ojos. Lo usan posar.py y animar.py.
  e = Evan('/tmp/ev/b4.blend')
  a = e.agarra(forma, toca={...}, …)         → Agarre: ángulos de los dedos y sitio del objeto en la mano (izquierda; el derecho es su espejo)
  e.brazo(L, 'Left', R, t, …)                pone la muñeca donde haga falta con hombro, codo y giro del antebrazo naturales"""
import bpy, sys, os, numpy as np
from scipy.optimize import least_squares
from scipy.spatial.transform import Rotation as Rt
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../mueve'))
from mueve import N, rot, entre, ort, cur
V = np.array; M = 'mixamorig:'; DE = ['Index', 'Middle', 'Ring', 'Pinky', 'Thumb']; rv = lambda v: Rt.from_rotvec(v).as_matrix(); g2 = np.radians
OJOS = V([0, -.085, 1.665])          # los ojos en el cuerpo de pie (mira a −Y)
# ================================================================================================= formas (distancia con signo, metros)
def cilindro(r, a, b, eje=2):      # a lo largo de un eje, de a a b
    def f(p):
        t = p[..., eje]; o = [i for i in range(3) if i != eje]; d = np.hypot(p[..., o[0]], p[..., o[1]])-r; h = np.maximum(a-t, t-b); return np.minimum(np.maximum(d, h), 0)+np.hypot(np.maximum(d, 0), np.maximum(h, 0))
    return f
def caja(c, m, red=.002):
    c, m = V(c), V(m)-red
    def f(p): q = np.abs(p-c)-m; return np.linalg.norm(np.maximum(q, 0), axis=-1)+np.minimum(q.max(-1), 0)-red
    return f
def bola(c, r): c = V(c); return lambda p: np.linalg.norm(p-c, axis=-1)-r
def une(*fs): return lambda p: np.min([f(p) for f in fs], 0)
class Agarre: pass
class Evan:
    def __init__(s, f):
        bpy.ops.wm.open_mainfile(filepath=f); s.rg = bpy.data.objects['Human.rig']; bs = list(s.rg.data.bones); s.n = [b.name for b in bs]; s.i = {n: k for k, n in enumerate(s.n)}; s.pa = V([s.i[b.parent.name] if b.parent else -1 for b in bs]); s.H = V([b.head_local[:] for b in bs]); s.T = V([b.tail_local[:] for b in bs]); s.R0 = V([ort(V(b.matrix_local.to_3x3())) for b in bs]); s.z = dict(np.load(f.replace('.blend', '.npz')))
        s.orden = []; 
        def baja(k): s.orden.append(k); [baja(j) for j in np.where(s.pa == k)[0]]
        [baja(k) for k in np.where(s.pa < 0)[0]]
        o = bpy.data.objects['brazo_izq']; n = len(o.data.vertices); s.P = V([v.co[:] for v in o.data.vertices]); s.Nv = V([v.normal[:] for v in o.data.vertices]); gi = {g.index: s.i[g.name] for g in o.vertex_groups}; s.W = np.zeros((n, len(s.n)))
        for v in o.data.vertices:
            for g in v.groups: s.W[v.index, gi[g.group]] = g.weight
        L = 'Left'; h = s.b('LeftHand'); q = lambda x: s.H[s.b('LeftHand'+x)]; s.Y = N(q('Middle1')-s.H[h]); s.X = N((lambda v: v-s.Y*(v@s.Y))(q('Pinky1')-q('Index1'))); s.Z = np.cross(s.X, s.Y); s.Z *= np.sign(s.Z@V([s.z['una_'+d] for d in DE[:4]]).mean(0)); s.pal = -s.Z       # hacia dónde mira la palma
        s.eje = {}
        for d in DE:      # eje de doblar cada dedo: el de la uña de verdad
            u = N(s.z['una_'+d]); v = N(q(d+'3')-q(d+'2')); s.eje[d] = N(np.cross(v, -(u-v*(u@v))))      # + = cerrar
        s.th = N(q('Thumb2')-q('Thumb1')); ma = (s.W[:, [s.b('LeftHand')]+[s.b(f'LeftHand{d}{j}') for d in DE for j in (1, 2, 3)]].sum(1)+s.W[:, [s.b(f'LeftHand{d}{j}Medio') for d in DE for j in (1, 2, 3)]].sum(1)) > .5
        rs = np.random.RandomState(1); s.sub = rs.permutation(np.where(ma)[0])[:1900]; s.yema = {}
        for d in DE:
            for j in (1, 2, 3):
                a = q(f'{d}{j}'); b = q(f'{d}{j+1}') if j < 3 else s.T[s.b(f'LeftHand{d}3')]; ax = N(b-a); u = N(s.z['una_'+d]); u = N(u-ax*(u@ax)); t = (s.P-a)@ax/np.linalg.norm(b-a); w = s.W[:, s.b(f'LeftHand{d}{j}')]+s.W[:, s.b(f'LeftHand{d}{j}Medio')]
                s.yema[d, j] = np.where((w > .5) & (s.Nv@u < -.55) & (t > (.2 if j < 3 else .15)) & (t < (.85 if j < 3 else .8)))[0]
        t = (s.P-s.H[h])@s.Y/np.linalg.norm(q('Middle1')-s.H[h]); x = (s.P-s.H[h])@s.X; s.yema['palma'] = np.where((s.W[:, h] > .5) & (s.Nv@s.pal > .6) & (t > .62) & (t < 1.0))[0]
        print('yemas', {str(k): len(v) for k, v in s.yema.items()})
    def b(s, n): return s.i.get(M+n, s.i.get(n, -1))
    # ------------------------------------------------------------------ la mano izquierda en su postura de reposo, con los dedos movidos
    ORD = [(d, k) for d in DE[:4] for k in ('m', 's', 'p', 'd')]+[('Thumb', k) for k in ('a', 'b', 'c', 'm', 'i')]
    NAT = dict(m=12, s=0, p=22, d=12)
    def giros(s, x):
        """ángulos (grados, en el orden ORD) → giro de cada hueso respecto a su reposo, en el mundo de la postura de reposo"""
        R = {}; a = dict(zip(s.ORD, x))
        for d in DE[:4]:
            k = {'Index': -1., 'Middle': -.2, 'Ring': .6, 'Pinky': 1.}[d]; e = s.eje[d]; R[d, 1] = rv(s.pal*g2(-a[d, 's']))@rv(e*g2(a[d, 'm'])); R[d, 2] = rv(e*g2(a[d, 'p'])); R[d, 3] = rv(e*g2(a[d, 'd']))
        e = s.eje['Thumb']; u = s.th; R['Thumb', 1] = rv(s.Y*g2(a['Thumb', 'a']))@rv(s.pal*g2(a['Thumb', 'b']))@rv(u*g2(a['Thumb', 'c'])); R['Thumb', 2] = rv(e*g2(a['Thumb', 'm'])); R['Thumb', 3] = rv(e*g2(a['Thumb', 'i'])); return R
    def mano(s, x, idx):
        """puntos idx de la mano con los dedos en x (la mano quieta en su sitio de reposo)"""
        R = s.giros(x); I3 = np.eye(3); T = {}; p = s.P[idx]; W = s.W[idx]; r = np.zeros_like(p); tot = np.zeros(len(p))
        for d in DE:
            G, o = I3, V([0, 0, 0.])
            for j in (1, 2, 3):
                h = s.H[s.b(f'LeftHand{d}{j}')]; Gm = G@ort((I3+R[d, j])/2); Gn = G@R[d, j]; c = o+G@h
                for nom, Q in ((f'LeftHand{d}{j}Medio', Gm), (f'LeftHand{d}{j}', Gn)):
                    w = W[:, s.b(nom)]; k = w > 0
                    if k.any(): r[k] += w[k, None]*((p[k]-h)@Q.T+c); tot[k] += w[k]
                G, o = Gn, c-Gn@h
        return r+(1-tot)[:, None]*p
    def agarra(s, forma, sitio, toca, nat, libre=(.02, .22), evita=(), peso=None, ver=None, hunde=.0008, vueltas=2, cierra=True):
        """forma: distancia con signo en los ejes del objeto; sitio = (R, t) de partida del objeto en la mano (ejes X meñique, Y dedos, Z dorso, origen
        el nudillo del medio); toca = lista de (dedo, falange) o 'palma'; nat = postura de partida {dedo: (m, s, p, d)}, Thumb: (a, b, c, m, i)"""
        A = np.stack([s.X, s.Y, s.Z], 1); o0 = s.H[s.b('LeftHandMiddle1')]; x0 = V([v for d in DE for v in nat[d]], float); R0, t0 = V(sitio[0], float), V(sitio[1], float); idx = s.sub; ye = [s.yema[k] for k in toca]; na = len(x0)
        lo = V([-12, -14, 0, 0]*4+[-45, -45, -40, -20, -15.]); hi = V([92, 14, 108, 72]*4+[60, 45, 40, 60, 80.]); lo = np.minimum(lo, x0-1); hi = np.maximum(hi, x0+1); pw = V([1/16., 1/3.5, 1/16., 1/12.]*4+[1/16., 1/16., 1/14., 1/16., 1/16.])
        def obj(q): return R0@rv(q[na:na+3]), t0+q[na+3:]
        todos = np.concatenate([idx]+ye); co = np.cumsum([len(idx)]+[len(y) for y in ye])
        def d_(q):
            R, t = obj(q); p = (s.mano(q[:na], todos)-o0)@A; return forma((p-t)@R)
        def res(q):
            d = d_(q); r = [np.minimum(d[:len(idx)]+hunde*1.5, 0)*900]
            for i in range(len(ye)): y = d[co[i]:co[i+1]]; w = np.exp(-(y-y.min())/.0012); r.append([((w*y).sum()/w.sum()+hunde)*(650 if toca[i] != 'palma' else 350)*(1 if peso is None else peso.get(toca[i], 1))])
            x = q[:na]; a = dict(zip(s.ORD, x)); r += [(x-x0)*pw*.55, [(a[f, 'd']-.62*a[f, 'p'])/11. for f in DE[:4]], [(a[DE[i], 'm']-a[DE[i+1], 'm'])/22. for i in range(3)], [(a[DE[i], 'p']-a[DE[i+1], 'p'])/26. for i in range(3)], q[na:na+3]/libre[1]*1.2, q[na+3:]/libre[0]*1.2]; return np.concatenate([np.ravel(v) for v in r])
        # primero se cierra falange a falange hasta tocar, con el objeto quieto; luego se afina todo a la vez
        if cierra:
            x = x0.copy(); x[:16] = np.minimum(x[:16], V([20, 0, 5, 3]*4)); at = lambda k, x_: float(forma((s.mano(x_, s.yema[k])-o0-A@t0)@(A@R0)).min())
            for i, d in enumerate(DE[:4]):
                x[4*i+1] = x0[4*i+1]
                for j, (g, ks) in enumerate(((0, 1), (2, 2), (3, 3))):
                    if not any(at((d, z_), x) < 0 for z_ in range(ks, 4)):
                        for g_ in np.arange(x[4*i+g], hi[4*i+g], 3.):
                            x[4*i+g] = g_
                            if any(at((d, z_), x) < .0002 for z_ in range(ks, 4)): break
                        else: x[4*i+g] = x0[4*i+g]
            x0 = np.where(np.arange(na) < 16, .75*x+.25*x0, x0)
        q = np.concatenate([x0, np.zeros(6)]); L_ = np.concatenate([lo, [-1.2]*3, [-.06]*3]); H_ = np.concatenate([hi, [1.2]*3, [.06]*3])
        for v in range(vueltas): q = least_squares(res, q, bounds=(L_, H_), diff_step=1e-3 if v else 4e-3, x_scale=np.concatenate([np.full(na, 12.), np.full(3, .15), np.full(3, .008)]), max_nfev=60).x
        d = d_(q); a = Agarre(); a.x = q[:na]; a.R, a.t = obj(q); a.toca = {str(k): round(float(d[co[i]:co[i+1]].min()*1000), 1) for i, k in enumerate(toca)}; a.entra = float(-min(0, d.min())*1000); print('AGARRE', ver or '', 'mm a la yema', a.toca, '· entra %.1f mm' % a.entra); print('   ', {d_: a.x[4*i:4*i+4].round().astype(int).tolist() if d_ != 'Thumb' else a.x[16:].round().astype(int).tolist() for i, d_ in enumerate(DE)}); return a
    def puño(s, dedos=dict(Index=(70, 2, 92, 46), Middle=(76, 0, 94, 48), Ring=(80, -1, 92, 48), Pinky=(84, -4, 86, 46)), sobre=('Index', 'Middle'), pul=(20, 10, 10, 30, 40), suelto=0.):
        """la mano cerrada sin nada: el pulgar se resuelve para que su yema descanse encima de la falange media del índice y el corazón, sin atravesarlos"""
        x0 = V([v for d in DE[:4] for v in dedos[d]]+list(pul), float); art = lambda x, d, j: s.mano(x, s.yema[d, j]).mean(0); R = s.giros(x0); cap = []
        for d in DE[:4]:      # las falanges ya dobladas, como cápsulas
            G, c = np.eye(3), np.zeros(3); P = []
            for j in (1, 2, 3): h = s.H[s.b(f'LeftHand{d}{j}')]; o = c+G@h; P.append(o); G = G@R[d, j]; c = o-G@h
            P.append(c+G@s.T[s.b(f'LeftHand{d}3')]); cap += [(P[j], P[j+1], (.0098, .0088, .0080)[j]*(1 if d != 'Pinky' else .88), d, j+1) for j in range(3)]
        th = np.where(s.W[:, [s.b(f'LeftHandThumb{j}') for j in (2, 3)]].sum(1) > .6)[0][::3]; ye = s.yema['Thumb', 3]
        def dist(p, a, b, r): u = b-a; t = np.clip((p-a)@u/(u@u), 0, 1); return np.linalg.norm(p-a-t[:, None]*u, axis=1)-r
        ce = np.mean([(a+b)/2 for a, b, r, d, j in cap if d in sobre and j == 2], 0); nu = -s.Z*.6+s.Y*.0; fuera = N(ce-np.mean([a for a, b, r, d, j in cap if d in sobre and j == 1], 0))
        def res(q):
            x = np.r_[x0[:16], q]; p = s.mano(x, th); y = s.mano(x, ye); m = np.min([dist(p, a, b, r) for a, b, r, d, j in cap], 0); my = np.min([dist(y, a, b, r) for a, b, r, d, j in cap if d in sobre and j == 2], 0)
            return np.r_[np.minimum(m, 0)*700, np.array([np.sort(my)[:12].mean()-suelto])*900, (y.mean(0)-(ce+s.pal*.012))*160, (q-V(pul))/60.]
        q = least_squares(res, V(pul, float), bounds=([-45, -60, -60, -20, -15.], [70, 60, 60, 65, 80.]), diff_step=1e-2, x_scale=10., max_nfev=80).x; a = Agarre(); a.x = np.r_[x0[:16], q]; a.R, a.t = np.eye(3), np.zeros(3); print('PUÑO pulgar', q.round(0), 'entra %.1f mm' % (-1000*min(0, np.min([dist(s.mano(a.x, th), *c[:3]).min() for c in cap])))); return a
    # ------------------------------------------------------------------ el esqueleto entero
    def reposo(s, F): return np.broadcast_to(np.eye(3), (F, len(s.n), 3, 3)).copy()          # L[f, k]: giro del hueso respecto al padre, en ejes propios
    def fk(s, L, hombro=None):
        F = len(L); G = np.zeros_like(L); X = np.zeros((F, len(s.n), 3))
        for k in s.orden:
            q = s.pa[k]
            if q < 0: G[:, k] = s.R0[k]@L[:, k]; X[:, k] = s.H[k]
            else: B = G[:, q]@s.R0[q].T; G[:, k] = B@s.R0[k]@L[:, k]; X[:, k] = X[:, q]+B@(s.H[k]-s.H[q])
        return G, X
    def _pon(s, L, k, D, G):      # D: giro en el mundo respecto al reposo
        q = s.pa[k]; L[:, k] = np.swapaxes(G[:, q]@(s.R0[q].T@s.R0[k]), 1, 2)@(D@s.R0[k])
    E = np.diag([-1., 1, 1])
    def dedos(s, L, lado, x):
        """x: (F, 21) o (21,) ángulos"""
        x = np.broadcast_to(np.asarray(x, float), (len(L), len(s.ORD))); un = {}
        for f in range(len(L)):
            ky = x[f].tobytes()
            if ky not in un: un[ky] = s.giros(x[f])
            for (d, j), R in un[ky].items():
                if lado == 'Right': R = s.E@R@s.E
                k, m = s.b(f'{lado}Hand{d}{j}'), s.b(f'{lado}Hand{d}{j}Medio'); L[f, k] = s.R0[k].T@R@s.R0[k]; L[f, m] = s.R0[m].T@ort((np.eye(3)+R)/2)@s.R0[m]
    def marco(s, lado):
        A = np.stack([s.X, s.Y, s.Z], 1); return (s.E@A if lado == 'Right' else A), s.H[s.b(lado+'HandMiddle1')]          # la columna X ya es la del espejo
    def objeto_en_mano(s, a, lado):
        """sitio del objeto respecto a la mano en reposo (mundo)"""
        A, o = s.marco(lado); return A@a.R@(np.diag([-1., 1, 1]) if lado == 'Left' else np.eye(3)), o+A@a.t
    def brazo(s, L, lado, Rm, tm, f, giro=30.):
        """Rm, tm (F,…): giro (respecto al reposo) y sitio de la muñeca en el mundo; f = hacia dónde va el antebrazo (mundo). El codo y el hombro
        no se ven en primera persona: se ponen donde el antebrazo pida. giro = lo que la manga se tuerce hasta el puño. Devuelve cuánto dobla la muñeca"""
        F = len(L); Rm = np.broadcast_to(Rm, (F, 3, 3)); tm = np.broadcast_to(tm, (F, 3)); f = N(np.broadcast_to(V(f, float), (F, 3))); a, b, h = (s.b(lado+q) for q in ('Arm', 'ForeArm', 'Hand')); e1, e2 = s.H[b]-s.H[a], s.H[h]-s.H[b]; z = 1. if lado == 'Left' else -1.
        y = N(np.einsum('fij,j->fi', Rm, e2)); D3 = entre(y, f)@Rm; tw = np.radians(np.broadcast_to(giro*z, (F,))); D2 = rot(f, -tw)@D3; bi = N(np.cross(e1, e2)); D1 = D2@rot(np.broadcast_to(bi, (F, 3)), np.radians(np.full(F, -35.))); nB = tm-np.einsum('fij,j->fi', D2, e2)
        # el brazo va del codo hacia el hombro de verdad (si no, al estirarse se veía la boca de la manga)
        v0 = np.einsum('fij,j->fi', D1, N(e1)); u = N(nB-s.ojo((.19*-z, -.27, .06))); an = np.arccos(np.clip((v0*u).sum(1), -1, 1)); k = np.minimum(1, np.radians(75)/np.maximum(an, 1e-4)); D1 = rot(np.cross(v0, u)+1e-9, an*k)@D1
        A = nB-np.einsum('fij,j->fi', D1, e1)
        L[:, a] = np.eye(3); G, X = s.fk(L); s.hombro = getattr(s, 'hombro', {}); s.hombro[lado] = A-X[:, a]; t1, t2, me, mh = (s.b(lado+q) for q in ('ForeArmTwist1', 'ForeArmTwist2', 'ForeArmMedio', 'HandMedio'))
        s._pon(L, a, D1, G); G, _ = s.fk(L); s._pon(L, b, D2, G); s._pon(L, me, ort((D1+D2)/2), G); G, _ = s.fk(L); s._pon(L, t1, rot(f, tw*.45)@D2, G); s._pon(L, t2, rot(f, tw*.92)@D2, G); s._pon(L, h, Rm, G); s._pon(L, mh, ort((rot(f, tw*.92)@D2+Rm)/2), G)
        return np.degrees(np.arccos(np.clip((y*f).sum(1), -1, 1)))
    # ------------------------------------------------------------------ colocar: el objeto donde se ve, y la mano y el brazo detrás
    def ojo(s, p): p = V(p, float); return OJOS+np.stack([-p[..., 0], p[..., 2], p[..., 1]], -1)          # de la cámara (derecha, arriba, −delante) al cuerpo
    def dir(s, d): d = V(d, float); return np.stack([-d[..., 0], d[..., 2], d[..., 1]], -1)
    def pega(s, a, lado, Ro, to):
        """giro y sitio de la muñeca para que el objeto quede en (Ro, to)"""
        R, t = s.objeto_en_mano(a, lado); h = s.H[s.b(lado+'Hand')]; Rm = Ro@R.T; return Rm, to+np.einsum('...ij,j->...i', Rm, h-t)
    def comodo(s, a, lado, p, d, f=(.5, .3, -.8), dorso=(.1, -1., 0), tope=20, wd=40, ver=True):
        """objeto con su eje Z hacia d y el punto p (cámara): de todos los giros alrededor de Z, el que deja el antebrazo más cerca de f y el dorso de
        la mano más cerca de dorso; la muñeca no dobla más de tope. f y dorso, para la izquierda (en la derecha, el espejo)"""
        z_ = -1. if lado == 'Right' else 1.; m = V([z_, 1, 1]); fw, dw = N(s.dir(V(f)*m)), N(s.dir(V(dorso)*m)); z = N(s.dir(d)); q = N(np.cross(z, [0, 0, 1.] if abs(z[2]) < .9 else [0, 1., 0])); B0 = np.stack([q, np.cross(z, q), z], 1); A = np.radians(np.arange(0, 360, 4)); Rs = V([B0@rot([0, 0, 1.], x)[0] for x in A]); to = s.ojo(p); Rm, tm = s.pega(a, lado, Rs, np.broadcast_to(to, (len(A), 3)))
        e2 = N(s.H[s.b(lado+'Hand')]-s.H[s.b(lado+'ForeArm')]); y = np.einsum('fij,j->fi', Rm, e2); an = np.degrees(np.arccos(np.clip(y@fw, -1, 1))); dn = np.einsum('fij,j->fi', Rm, s.Z*V([z_, 1, 1])); i = int((an+wd*(1-dn@dw)).argmin()); g = min(1., tope/max(an[i], 1e-3)); an_ = np.radians(an[i]); fr = N((np.sin((1-g)*an_)*y[i]+np.sin(g*an_)*fw)/max(np.sin(an_), 1e-6)) if an[i] > .5 else fw
        if ver: print(f'   {lado}: giro {np.degrees(A[i]):.0f}° la mano queda a {an[i]:.0f}° del antebrazo pedido; dorso {dn[i].round(2)}')
        return Rs[i], to, Rm[i], tm[i], fr
    def _doblez(s, lado, Rm, fw, tope, ver=True):
        """el antebrazo hacia fw, sin que la muñeca doble más de tope grados"""
        y = Rm@N(s.H[s.b(lado+'Hand')]-s.H[s.b(lado+'ForeArm')]); an = np.arccos(np.clip(y@fw, -1, 1)); g = min(1., np.radians(tope)/max(an, 1e-3)); ver and print(f'   {lado}: la mano queda a {np.degrees(an):.0f}° del antebrazo pedido'); return N((np.sin((1-g)*an)*y+np.sin(g*an)*fw)/max(np.sin(an), 1e-6)) if an > .01 else fw
    def fija(s, a, lado, Ro, to, f, tope=25):
        """la mano que coge un objeto que ya está puesto"""
        Rm, tm = s.pega(a, lado, Ro, to); return Rm, tm, s._doblez(lado, Rm, N(s.dir(V(f, float)*V([-1. if lado == 'Right' else 1., 1, 1]))), tope)
    def mira(s, lado, dedos, dorso):
        """giro de la muñeca con los dedos y el dorso hacia ahí (cámara)"""
        A, _ = s.marco(lado); y, z = A[:, 1], A[:, 2]; Y = N(s.dir(dedos)); Z = s.dir(dorso); Z = N(Z-Y*(Z@Y)); return np.stack([np.cross(Y, Z), Y, Z], 1)@np.stack([np.cross(y, z), y, z], 1).T
    def al_blender(s, L, f=0):
        from mathutils import Matrix, Vector
        G, X = s.fk(L)
        for k, n in enumerate(s.n):
            m = np.eye(4); m[:3, :3] = L[f, k]
            if n.endswith('Arm') and n[len(M):] in ('LeftArm', 'RightArm') and hasattr(s, 'hombro') and n[len(M):-3] in s.hombro: q = s.pa[k]; m[:3, 3] = (G[f, q]@s.R0[q].T@s.R0[k]).T@s.hombro[n[len(M):-3]][min(f, len(s.hombro[n[len(M):-3]])-1)]
            s.rg.pose.bones[n].matrix_basis = Matrix(m.tolist())
