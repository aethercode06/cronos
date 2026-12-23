"""La madre: animaciones. python3 animar.py <montada.blend> <salida.blend> [solo=a,b]
Piernas de capturas de CMU (mocap.cs.cmu.edu) donde las hay; postura, cabeza, brazos y manos, a mano.
Sin avance (el juego la mueve). Metros por segundo de cada una al natural: se imprimen al hacerlas."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))+'/../mueve')
import numpy as np, bpy
from mueve import *
import mueve
bpy.ops.wm.open_mainfile(filepath=sys.argv[1]); rig = bpy.data.objects['Madre']; p = Personaje(rig)
V = np.array; TAU = 2*np.pi; PIE = {s: p.H[p.b(s+'Foot')].copy() for s in ('Left', 'Right')}; SG = {'Left': 1., 'Right': -1.}; ZP = PIE['Left'][2]
sua = lambda u: (lambda q: q*q*(3-2*q))(np.clip(u, 0, 1))
def C(n, *q): return cur(list(q), n)                       # curva de valores o de puntos
def brusco(n, *q, r=.09):
    """como C, pero cada cambio ocurre de golpe (r segundos) justo antes de su marca: da tirones"""
    t = np.arange(n)/30.; y = np.zeros((n,)+np.shape(q[0][1]))+q[0][1]; a = V(q[0][1], float)
    for s, v in q[1:]: v = V(v, float); u = sua((t-(s-r))/r); y = y+(u.reshape((-1,)+(1,)*np.ndim(v)))*(v-a); a = v
    return y
def onda(n, k, f=0., a=1.): return a*np.sin(np.arange(n)/n*TAU*k+f)     # k vueltas en el clip: cierra el bucle
def pies(c, quien=('Left', 'Right'), dx=0., dy=None, k=1.):
    for s in quien: c.ik(s, 'pie', V([PIE[s][0]+SG[s]*dx, PIE[s][1]+(0 if dy is None else dy[s]), ZP]), k, polo=V([SG[s]*.25, -1., 0]))
    return c
def torcida(c, esp=(8, 10, 12), cue=10, lad=-4):
    """su postura: la espalda vencida, los hombros caídos hacia delante"""
    c.gira('Spine', 'x', esp[0]); c.gira('Spine1', 'x', esp[1]); c.gira('Spine2', 'x', esp[2]); c.gira('Spine1', 'y', lad); c.gira('Neck', 'x', cue)
    for s in SG: c.gira(s+'Shoulder', 'z', -SG[s]*9); c.gira(s+'Shoulder', 'y', SG[s]*5)
    return c
def cabeza(c, asiente, ladea, gira, k=1., reparto=(('Neck', .3), ('Neck1', .62), ('Head', 1.))):
    """hacia dónde mira la cara en el mundo, haga lo que haga el cuerpo (grados: + abajo, ladeada, girada)"""
    n = len(c); f = lambda a: np.radians(np.broadcast_to(np.asarray(a, float), (n,))); D = rot([0, 0, 1], f(gira))@rot([1, 0, 0], f(asiente))@rot([0, -1, 0], f(ladea))
    G, _ = c.fk(); pe = G[:, p.b('Spine2')]@p.R0[p.b('Spine2')].T
    for h, q in reparto: i = p.b(h); c.pon(i, mezcla(pe, D, np.full(n, q)*k)@p.R0[i])
    return c
def garra(c, s, f=.35, abre=11, vivo=0., k=1, fase=0.):
    n = len(c); o = lambda q: onda(n, k, fase+q, vivo); f = np.broadcast_to(np.asarray(f, float), (n,)); c.dedos(s, {'Index': f*.8+o(0), 'Middle': f+o(.9), 'Ring': f*1.2+o(1.8), 'Pinky': f*1.05+o(2.6), 'Thumb': f*.7}, abre); return c
def ciclo(nom, a, lo, hi, vel=1.):
    """busca en la captura el trozo que mejor cierra: empieza en a y dura entre lo y hi fotogramas"""
    c = p.captura(nom, a, a+hi+12); ks = [p.b(s+q) for s in SG for q in ('UpLeg', 'Leg', 'Foot')]
    e = [np.abs(c.L[f:f+4][:, ks]-c.L[:4][:, ks]).sum() for f in range(lo, hi)]; L = lo+int(np.argmin(e)); return a, a+L, L
def camina(nom, a, lo, hi, vel=1., tiron=0., pasos=2, espejo=False):
    """un ciclo de andar que cierra y sin avance. tiron: 0 normal, 1 se para a cada paso y sigue de golpe"""
    a, b, L = ciclo(nom, a, lo, hi); m = 6; n = int(round(L/vel)); u = np.arange(n+m)/n; u = u-tiron*np.sin(u*TAU*pasos)/(TAU*pasos); c = p.captura(nom, 0, 1, tiempos=a+u*L, espejo=espejo)
    d = (c.h[n]-c.h[0])[:2]; g = np.arctan2(d[0], -d[1]); Z = rot([0, 0, 1], -g)[0]; hk = p.b('Hips'); G = c.fk()[0]; c.L[:, hk] = p.R0[hk].T@(Z@G[:, hk]); c.h = (c.h-c.h[0])@Z.T+c.h[0]*[1, 1, 1]
    av = np.arange(n+m)/n*np.linalg.norm(d); c.h[:, 1] += av; c.h[:, :2] += p.H[hk][:2]-c.h[:n, :2].mean(0); c = c.bucle(m); c.vel = np.linalg.norm(d)/(len(c)/30.); print('  ', nom, a, b, f'{len(c)} fotogramas, {c.vel:.2f} m/s'); return c
def suelo(c, m=.0):
    """pies que ni se hunden ni flotan: sube o baja la cadera lo justo"""
    G, X = c.fk(); z = np.minimum(X[:, p.b('LeftToeBase')][:, 2]-p.H[p.b('LeftToeBase')][2], X[:, p.b('RightToeBase')][:, 2]-p.H[p.b('RightToeBase')][2]); z = np.minimum(z, np.minimum(X[:, p.b('LeftFoot')][:, 2], X[:, p.b('RightFoot')][:, 2])-ZP); k = np.ones(7)/7; zz = np.convolve(np.r_[z[-3:], z, z[:3]], k, 'valid'); c.h[:, 2] -= zz-m; return c
def cuello(c, tope):
    """que el cuello no se rompa: el giro de la cabeza respecto al pecho, como mucho tope grados, y repartido"""
    G, _ = c.fk(); B = lambda h: G[:, p.b(h)]@p.R0[p.b(h)].T; Q = B('Spine2'); D = np.swapaxes(Q, 1, 2)@B('Head'); w = V([D[:, 2, 1]-D[:, 1, 2], D[:, 0, 2]-D[:, 2, 0], D[:, 1, 0]-D[:, 0, 1]]).T; a = np.arctan2(np.linalg.norm(w, axis=1), np.trace(D, axis1=1, axis2=2)-1); T = np.radians(tope); a = np.where(a > T*.6, T*.6+T*.4*np.tanh((a-T*.6)/(T*.4)), a)
    for h, q in (('Neck', .3), ('Neck1', .62), ('Head', 1.)): c.pon(p.b(h), Q@rot(w, a*q)@p.R0[p.b(h)])
    return c
# ================================================================================================= la falda: tela que choca con las piernas (tela.c)
import ctypes, subprocess; AQ = os.path.dirname(os.path.abspath(__file__)); SO = '/tmp/mm/tela.so'; NF, NB, SC, SR = 12, 5, 3, 3
if not os.path.exists(SO) or os.path.getmtime(SO) < os.path.getmtime(AQ+'/tela.c'): subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-shared', '-fPIC', AQ+'/tela.c', '-o', SO, '-lm'], check=True)
tela = ctypes.CDLL(SO).tela
def falda(c, lazo=False, g=(0, 0, -9.8)):
    from scipy.interpolate import CubicSpline
    J = np.array([[p.H[p.b(f'falda_{k}_{i+1}')] for i in range(NB)]+[p.T[p.b(f'falda_{k}_{NB}')]] for k in range(NF)]); nc = NF*SC; nr = NB*SR+1
    A = CubicSpline(np.arange(NF+1), np.concatenate([J, J[:1]]), bc_type='periodic')(np.arange(nc)/SC); u = np.arange(nr)/SR; i = np.minimum(u.astype(int), NB-1); f = (u-i)[None, :, None]; rep = (A[:, i]*(1-f)+A[:, i+1]*f).transpose(1, 0, 2)
    n = len(c); vu = int(np.ceil(110/n))+1 if lazo else 1; m = 36 if abs(c.L[0, p.b('Hips')]-np.eye(3)).max() < .5 else 110; e = np.linspace(0, 1, m); e = e*e*(3-2*e); a = p.quieto(m); z = Clip(p, np.repeat(c.L[:1], m, 0), np.repeat(c.h[:1], m, 0)); pre = a.funde(z, e); T = Clip(p, np.concatenate([a.L[:8], pre.L, z.L[:24]]+[c.L]*vu), np.concatenate([a.h[:8], pre.h, z.h[:24]]+[c.h]*vu)); N_ = len(T); G, X = T.fk(); hk = p.b('Hips'); B = G[:, hk]@p.R0[hk].T
    anc = X[:, hk][:, None, None]+np.einsum('fij,rcj->frci', B, rep[:2]-p.H[hk]); caps = []
    def cap(a, b, ra, rb, off=0): caps.append(np.concatenate([X[:, p.b(a)]+off, np.full((N_, 1), ra), X[:, p.b(b)]+off, np.full((N_, 1), rb)], 1))
    cap('LeftUpLeg', 'RightUpLeg', .100, .100)
    pb = lambda q: X[:, hk]+np.einsum('fij,j->fi', B, V(q)-p.H[hk])                       # cadera y nalgas: sin ellas, a cuatro patas la falda se cuela entre las piernas
    zt = J[0, 0, 2]; zj = p.H[p.b('LeftUpLeg')][2]; yj = p.H[p.b('LeftUpLeg')][1]
    for a, ra, b, rb in (((0, yj+.0, zt), .10, (0, yj+.01, zj+.04), .125), ((.075, yj+.045, zj+.06), .085, (.075, yj+.055, zj-.05), .088), ((-.075, yj+.045, zj+.06), .085, (-.075, yj+.055, zj-.05), .088)): caps.append(np.concatenate([pb(a), np.full((N_, 1), ra), pb(b), np.full((N_, 1), rb)], 1))
    for s in SG: cap(s+'UpLeg', s+'Leg', .102, .086); cap(s+'Leg', s+'Foot', .080, .056); cap(s+'Foot', s+'ToeBase', .046, .036)
    for s in SG:                                                                       # la rótula sobresale al doblar la rodilla
        k_, u_, f_ = (X[:, p.b(s+q)] for q in ('Leg', 'UpLeg', 'Foot')); d_ = (k_-(u_+f_)/2); L_ = np.linalg.norm(d_, axis=1, keepdims=True); o_ = k_+d_/np.maximum(L_, 1e-3)*np.clip(L_*.35, 0, .035); caps.append(np.concatenate([o_*.8+u_*.2, np.full((N_, 1), .100), o_*.8+f_*.2, np.full((N_, 1), .088)], 1))
    cp = np.stack(caps, 1); q = lambda x: np.ascontiguousarray(x, np.float32); sal = np.zeros((N_, nr, nc, 3), np.float32); F = ctypes.POINTER(ctypes.c_float); a_, c_, r_, g_ = q(anc), q(cp), q(rep), q(g); ptr = lambda x: x.ctypes.data_as(F)
    tela(N_, nr, nc, cp.shape[1], ptr(a_), ptr(c_), ptr(r_), ptr(g_), ctypes.c_float(.012), 1, 0, ptr(sal)); Y = sal[-n:].astype(float)
    if lazo: w = min(10, n//2); k = np.linspace(0, 1, w+1)[1:, None, None, None]; Y[-w:] = Y[-w:]*(1-k)+sal[-n-w:-n]*k if vu > 1 else Y[-w:]; ex = np.concatenate([Y[-1:], Y, Y[:1]])
    else: ex = np.concatenate([Y[:1], Y, Y[-1:]])
    k = .10 if n < 30 else .22; Y = ex[:-2]*k+ex[1:-1]*(1-2*k)+ex[2:]*k
    marco = lambda d, t: (lambda d, t: np.stack([d, t, np.cross(d, t)], -1))(N(d), N(t-N(d)*(t*N(d)).sum(-1, keepdims=True)))
    G, X = c.fk(); Bh = G[:, hk]@p.R0[hk].T
    for k in range(NF):
        j = k*SC; X0 = X[:, hk]+np.einsum('fij,j->fi', Bh, J[k, 0]-p.H[hk]); Bp = Bh
        for b in range(NB):
            l0, l1 = b*SR, (b+1)*SR; tg = lambda Z: (Z[..., l0:l1+1, (j+1) % nc, :]-Z[..., l0:l1+1, (j-1) % nc, :]).mean(-2); d0 = J[k, b+1]-J[k, b]; i = p.b(f'falda_{k}_{b+1}'); M0 = marco(d0[None], tg(rep)[None])[0]; d = Y[:, l1, j]-X0; Bn = marco(d, tg(Y))@M0.T
            c.L[:, i] = p.R0[i].T@np.swapaxes(Bp, 1, 2)@Bn@p.R0[i]; X0 = X0+N(d)*np.linalg.norm(d0); Bp = Bn
    return c
# ================================================================================================= quieta
def quieta():
    n = 210; c = p.quieto(n); r = onda(n, 2); w = onda(n, 1, .6)
    c.h[:, 0] += w*.018; c.h[:, 2] -= .02+.004*r; torcida(c, (8+r*.8, 10+r*1.4, 13+r*1.6), 8, -5+w*2); t = np.arange(n)/30.
    # un tic de cuello, dos veces, sin aviso
    ti = brusco(n, (0, 0.), (2.35, 1.), (2.5, .2), (2.62, 1.2), (3.3, 0.), (5.6, -.8), (6.2, 0.), r=.07)
    cabeza(c, 13+r*.8-4*ti, 9+w*3+13*ti, -4+w*3-9*ti)
    c.ik('Right', 'mano', V([-.20, -.24, .90])+np.stack([w*.012, r*.006, r*.008], 1), 1., polo=[-.7, .6, -.5]); c.ik('Left', 'mano', V([.23, -.18, .86])+np.stack([w*.012, r*.006, r*.006], 1), 1., polo=[.7, .6, -.5])
    c.mano('Right', (.05, -.35, -.94), (.35, .75, -.3)); c.mano('Left', (-.05, -.25, -.96), (-.45, .7, -.2)); garra(c, 'Right', .30, 9, .07, 3); garra(c, 'Left', .42, 8, .05, 2, 1.)
    return pies(c, dy={'Left': -.03, 'Right': .04})
# ================================================================================================= anda (despacio, a tirones) y corre
def anda():
    c = camina('136_01', 95, 30, 45, .72, .55); n = len(c); s = onda(n, 1); d = onda(n, 2, .5)
    c.h[:, 2] -= .015; c.gira('Spine', 'x', 2); c.gira('Spine1', 'y', s*5-3); c.gira('Spine2', 'x', 8); c.gira('Spine2', 'z', s*4)
    # la cabeza no se entera de los pasos: clavada en ti, ladeada
    cabeza(c, 6+d*1.5, 15+s*3, 3, .92)
    c.ik('Right', 'mano', np.stack([-.21+s*.02, -.42-s*.05, .80+d*.02], 1), .95, polo=[-.25, 1., -.2]); c.ik('Left', 'mano', np.stack([.25+s*.02, -.27+s*.08, .75+d*.015], 1), .95, polo=[.25, 1., -.2])
    c.mano('Right', (.1, -.55, -.83), (.25, .65, -.6)); c.mano('Left', (0, -.15, -.98), (-.6, .55, 0)); garra(c, 'Right', .30, 10, .06, 1); garra(c, 'Left', .45, 8, .04, 1, 2.); return suelo(c)
def corre():
    """hacia ti: pasos cortos y rápidos, doblada, una mano por delante; la cabeza quieta en el aire"""
    c = camina('136_01', 95, 30, 45, 1.95, .12); n = len(c); s = onda(n, 1); d = onda(n, 2)
    c.h[:, 2] -= .05; c.gira('Hips', 'x', 6); c.gira('Spine', 'x', 6); c.gira('Spine2', 'x', 10); c.gira('Spine2', 'z', s*7+10); c.gira('Spine1', 'y', s*6)
    cabeza(c, -2, -14+s*2, 0, .95)
    c.ik('Right', 'mano', np.stack([-.15+s*.03, -.80-s*.05, 1.25+d*.03], 1), 1., polo=[-.6, .3, -.8]); c.ik('Left', 'mano', np.stack([.26+s*.03, -.38+s*.10, 1.02+d*.04], 1), 1., polo=[.9, .4, -.4])
    c.mano('Right', (.12, -.95, .15), (.1, -.1, -1)); c.mano('Left', (-.1, -.85, -.35), (-.4, .1, -.9)); garra(c, 'Right', .22, 14, .08, 2); garra(c, 'Left', .4, 12, .06, 2, 1.); return suelo(c)
# ================================================================================================= de espaldas: la cabeza gira de más y luego la sigue el cuerpo
def gira_cabeza():
    n = 255; c = p.quieto(n); t = np.arange(n)/30.; r = np.sin(t*TAU/3.4)
    cu = C(n, (0, 0.), (5.2, 0.)); cu = brusco(n, (0, 0.), (5.35, 52.), (5.95, 98.), (6.45, 150.), (6.8, 180.), r=.26)       # el cuerpo, a empujones
    pd = brusco(n, (0, 0.), (5.55, 75.), (6.5, 180.), r=.30); pi_ = brusco(n, (0, 0.), (6.05, 120.), (6.9, 180.), r=.30)
    ca = C(n, (0, 0.), (.9, 0.), (2.7, 62.), (3.2, 66.)); ca = np.where(t > 3.2, 66.+brusco(n, (0, 0.), (3.42, 58.), (3.75, 50.), (3.92, 106.), r=.10), ca)     # despacio… y dos chasquidos: 172 grados
    lad = C(n, (0, 0.), (2.7, 6.), (3.9, 0.), (4.3, 0.), (5.0, 26.), (6.6, 22.), (7.4, 9.))
    c.h[:, 2] -= .02; c.h[:, 0] += .01*np.sin(t*1.7)
    c.gira('Hips', [0, 0, 1.], cu); torcida(c, (8+r*.6, 9+r*1.2, 11+r*1.4), 4, -4)
    q = ca-cu                                                                  # lo que tiene que poner el cuello
    for h, k in (('Spine1', .04), ('Spine2', .09), ('Neck', .24), ('Neck1', .30), ('Head', .33)): c.gira(h, 'z', q*k)
    c.gira('Head', 'x', C(n, (0, 6.), (6.6, 6.), (7.4, 2.))); f = np.radians; D = rot([0, 0, 1], f(ca))@rot([1, 0, 0], f(np.full(n, 9.)))@rot([0, -1, 0], f(lad)); de = sua((np.abs(q)-35)/70)*sua((7.6-t)/.8)+sua((t-6.4)/.8)*.8
    for h, k in (('Neck1', .55), ('Head', 1.)): i = p.b(h); G, _ = c.fk(); c.pon(i, mezcla(G[:, i], (D if h == 'Head' else D@rot([0, 0, 1], np.radians(-(ca-cu)*.33)))@p.R0[i], np.clip(de, 0, 1)*k), G)
    B = rot([0, 0, 1], np.radians(cu)); o = p.H[p.b('Hips')]*[1, 1, 0]
    m = lambda v: np.einsum('fij,j->fi', B, V(v)-o)+o; al = sua((t-6.9)/.8)[:, None]
    c.ik('Right', 'mano', m([-.21, -.13, .84]), 1., polo=np.einsum('fij,j->fi', B, V([-.7, .7, -.3]))); c.ik('Left', 'mano', m([.22, -.13, .84]), 1., polo=np.einsum('fij,j->fi', B, V([.7, .7, -.3])))
    w = lambda v: np.einsum('fij,j->fi', B, V(v, float)); c.mano('Right', w((.05, -.2, -.97)), w((.6, .6, 0))); c.mano('Left', w((-.05, -.2, -.97)), w((-.6, .6, 0)))
    g = brusco(n, (0, .28), (3.42, .7), (3.7, .35), (3.92, .8), (4.6, .3), r=.08); garra(c, 'Right', g, 8, .03, 4); garra(c, 'Left', g*1.1, 8, .03, 3, 1.)
    for s, a in (('Right', pd), ('Left', pi_)):
        R = rot([0, 0, 1], np.radians(a)); v = np.gradient(a); x = np.einsum('fij,j->fi', R, PIE[s]-o)+o; x[:, 2] = ZP+.035*np.clip(v/12, 0, 1); c.ik(s, 'pie', x, 1., polo=np.einsum('fij,j->fi', R, V([SG[s]*.25, -1, 0])), orienta=R@p.R0[p.b(s+'Foot')])
    return c
# ================================================================================================= a cuatro patas (en el juego, boca abajo por el techo)
def techo():
    n = 38; c = p.quieto(n); f = np.arange(n)/n; hk = p.b('Hips'); s = onda(n, 1); d = onda(n, 2)
    c.h[:, 2] = .47+.012*d; c.h[:, 1] = p.H[hk][1]+.34; c.h[:, 0] += s*.025; c.gira('Hips', 'x', 86); c.gira('Hips', 'z', s*4); c.gira('Hips', 'y', s*5)
    c.gira('Spine', 'x', 12); c.gira('Spine1', 'x', 4); c.gira('Spine1', 'y', -s*6); c.gira('Spine2', 'x', -12); c.gira('Spine2', 'y', -s*6); PASO = .46
    def pata(fa, b, x, al, ap=.62):
        """apoyada ap del ciclo (va hacia atrás), y luego salta adelante de golpe"""
        u = (f+fa) % 1; y = np.where(u < ap, -.5+u/ap, .5-sua((u-ap)/(1-ap)*1.15)); z = np.where(u < ap, 0, np.sin(np.clip((u-ap)/(1-ap)*1.15, 0, 1)*np.pi)*al); return np.stack([np.full(n, x), b+y*PASO*ap/.62*1., z], 1)
    y0 = p.H[hk][1]
    for l, fa, b in (('Left', 0., -.42), ('Right', .5, -.34)):
        q = pata(fa, y0+b, SG[l]*.33, .10); q[:, 2] += .075; c.ik(l, 'mano', q, 1., polo=[SG[l]*1., .35, .75]); c.mano(l, (SG[l]*.35, -.9, -.12), (0, -.05, -1.), flex=(-80, 30)); garra(c, l, .16, 16)
    for l, fa, b in (('Left', .56, .28), ('Right', .06, .36)):
        q = pata(fa, y0+b, SG[l]*.235, .08); q[:, 2] += .10; c.ik(l, 'pie', q, 1., polo=[SG[l]*.55, -1., .55]); R = rot([0, 0, 1], np.radians(SG[l]*22))@rot([1, 0, 0], np.radians(28.)); c.ik(l, 'pie', q, 1., polo=[SG[l]*.55, -1., .55], orienta=R[0]@p.R0[p.b(l+'Foot')])
    # la cara, levantada y vuelta hacia quien está debajo
    for h, a in (('Neck', -26), ('Neck1', -34), ('Head', -40)): c.gira(h, 'x', a+(d*2 if h == 'Head' else 0))
    c.gira('Head', 'y', 16+s*4); c.gira('Neck1', 'z', s*5); c.vel = PASO/.62/(n/30.); print('   techo', f'{PASO/(.62*n/30.):.2f} m/s'); return c
# ================================================================================================= la luz le quema
def _tapa(n, ini):
    t = np.arange(n)/30.; c = p.quieto(n); k = sua((t-.05)/.22) if ini else np.ones(n); K = k[:, None]
    tb = (np.sin(t*TAU*9)*.5+np.sin(t*TAU*13+1)*.5) if ini else onda(n, 9*n//30, 0, .5)+onda(n, 13*n//30, 1, .5); r = onda(n, max(1, round(n/60)))
    baja = k*(.10+.02*r); c.h[:, 2] -= baja; c.h[:, 1] += k*.07+(C(n, (0, 0.), (.3, 0.), (.75, .10), (1.1, .10)) if ini else .10); c.gira('Hips', 'z', k*24)
    torcida(c, (8+k*(8+r), 10+k*8, 12+k*(8+2*r)), 10, -4+k*12); c.gira('Spine2', 'z', k*16); c.gira('Spine2', 'x', tb*k*1.1)
    cabeza(c, 10+k*26, k*-16, 6+k*46+tb*k*2., .95)
    G, X = c.fk(); H_ = X[:, p.b('Head')]+[0, 0, .07]; rm = np.stack([tb*.004, tb*.003, tb*.005], 1)*K; ini_r, ini_l = V([-.20, -.24, .92]), V([.23, -.18, .88])
    c.ik('Right', 'mano', ini_r*(1-K)+(H_+V([-.03, -.27, .10]))*K+rm, 1., polo=[-.9, -.1, -.5]); c.ik('Left', 'mano', ini_l*(1-K)+(H_+V([.17, -.25, -.03]))*K-rm, 1., polo=[.9, -.2, -.7])
    m = lambda a, b: V(a, float)*(1-K)+V(b, float)*K; c.mano('Right', m((.05, -.35, -.94), (.75, -.1, .62)), m((.35, .75, -.3), (.1, -1., .1))); c.mano('Left', m((-.05, -.25, -.96), (-.5, -.2, .85)), m((-.45, .7, -.2), (-.1, -1., 0)))
    garra(c, 'Right', .3-k*.12, 9+k*8); garra(c, 'Left', .42-k*.15, 8+k*8)
    dy = C(n, (0, 0.), (.12, 0.), (.45, .20), (1., .20)) if ini else np.full(n, .20); lv = np.sin(np.clip((t-.12)/.33, 0, 1)*np.pi)*.05 if ini else 0*t
    for s in SG:
        q = np.stack([np.full(n, PIE[s][0]+SG[s]*.02), PIE[s][1]+(dy if s == 'Right' else 0*dy-.03), ZP+(lv if s == 'Right' else 0*lv)], 1); c.ik(s, 'pie', q, 1., polo=[SG[s]*.3, -1, 0])
    return c
def se_tapa(): return _tapa(36, True)
def tapada(): return _tapa(120, False)
# ================================================================================================= la mano que mata: despacio, y de golpe
def alcanza():
    n = 135; t = np.arange(n)/30.; c = p.quieto(n); r = np.sin(t*TAU/3.3); k = C(n, (0, 0.), (.5, 0.), (3.3, 1.), (4.5, 1.04)); K = k[:, None]
    c.h[:, 2] -= .02+k*.03; c.h[:, 1] -= k*.10; torcida(c, (8+k*7, 10+k*5+r, 12+k*4+r), 10-k*6, -4); c.gira('Spine2', 'z', k*22); cabeza(c, 12-k*14, 8+k*20, -3, .97)
    q = V([-.20, -.24, .90])*(1-K)+V([-.09, -.90, 1.45])*K; q[:, 2] += np.sin(k*np.pi)*.05; q += np.stack([np.sin(t*7)*.004, 0*t, np.sin(t*8.3)*.004], 1)*K; c.ik('Right', 'mano', q, 1., polo=[-.35, .3, -.9]); c.ik('Left', 'mano', V([.23, -.14, .86]), 1., polo=[.7, .6, -.5])
    c.mano('Right', V([.05, -.35, -.94])*(1-K)+V([.10, -.98, .22])*K, V([.35, .75, -.3])*(1-K)+V([.35, -.1, -.93])*K); c.mano('Left', (-.05, -.25, -.96), (-.45, .7, -.2)); garra(c, 'Left', .42, 8, .04, 2)
    ab = lambda a: .62-C(n, (0, .3), (.9+a, 0.), (2.0+a, .54), (4.5, .5)); c.dedos('Right', {'Pinky': ab(0), 'Ring': ab(.25), 'Middle': ab(.5), 'Index': ab(.75), 'Thumb': .5-k*.4}, 6+k*7)
    return pies(c, dy={'Left': .05, 'Right': -.05})
def ataca():
    n = 39; t = np.arange(n)/30.; c = p.quieto(n); k = C(n, (0, 0.), (.16, -.25), (.36, 1.), (.62, 1.04), (1.27, .25)); K = k[:, None]
    c.h[:, 1] -= np.clip(k, -.3, 2)*.30; c.h[:, 2] -= .03+np.abs(k)*.05; torcida(c, (8+k*12, 10+k*9, 12+k*4), 8-k*12, -4); cabeza(c, 10-k*16, k*9, 0, .97); G, X = c.fk(); f = X[:, p.b('Spine2')]
    c.ik('Right', 'mano', V([-.22, -.26, .95])*(1-K)+(f+V([-.10, -.62, .12]))*K, 1., polo=[-.9, .3, -.4]); c.ik('Left', 'mano', V([.24, -.22, .93])*(1-K)+(f+V([.13, -.58, .20]))*K, 1., polo=[.9, .3, -.4]); m = lambda a, b: V(a, float)*(1-K)+V(b, float)*K
    c.mano('Right', m((.05, -.5, -.85), (.15, -.95, .2)), m((.2, .7, -.5), (.3, -.25, -.9))); c.mano('Left', m((-.05, -.5, -.85), (-.15, -.95, .25)), m((-.2, .7, -.5), (-.3, -.25, -.9)))
    g = C(n, (0, .35), (.3, .10), (.42, .12), (.56, .75), (1.27, .4)); garra(c, 'Right', g, 13); garra(c, 'Left', g, 13)
    dy = C(n, (0, 0.), (.12, 0.), (.38, -.42), (.85, -.42), (1.2, 0.)); lv = np.sin(np.clip((t-.12)/.26, 0, 1)*np.pi)*.10+np.sin(np.clip((t-.85)/.35, 0, 1)*np.pi)*.05
    for s in SG: c.ik(s, 'pie', np.stack([np.full(n, PIE[s][0]), PIE[s][1]+(dy if s == 'Left' else 0*dy+.08), ZP+(lv if s == 'Left' else np.clip(k, 0, 1)*.05)], 1), 1., polo=[SG[s]*.25, -1, 0])
    return c
# ================================================================================================= el fuego
def arde():
    c = p.captura('54_12', 150, 420, 1.55); n0 = len(c); c = c.sitio(); m = 14; c = c.bucle(m); n = len(c); t = np.arange(n)/30.; tb = onda(n, 7*n//30, 0, .6)+onda(n, 11*n//30, 1, .4); s = onda(n, 3); d = onda(n, 4, 1.)
    c.h[:, :2] = p.H[p.b('Hips')][:2]+(c.h[:, :2]-p.H[p.b('Hips')][:2])*.35; c.gira('Spine', 'x', s*13-4); c.gira('Spine1', 'z', d*16); c.gira('Spine2', 'x', -4+tb*3); c.gira('Neck', 'x', -6+s*10); c.gira('Head', 'x', -8+s*14+tb*4); c.gira('Head', 'y', d*18); cuello(c, 44)
    garra(c, 'Right', .35+.25*np.abs(tb), 15); garra(c, 'Left', .35+.25*np.abs(s), 15); return suelo(c)
def cae():
    """las piernas no la aguantan: cae de rodillas y se sienta sobre los talones, vencida"""
    n = 78; t = np.arange(n)/30.; c = p.quieto(n); hk = p.H[p.b('Hips')]; r = np.sin(t*TAU/2.6)
    c.h[:, 2] = C(n, (0, hk[2]-.04), (.18, hk[2]-.08), (.62, .47), (.80, .50), (1.35, .27), (2.6, .26)); c.h[:, 1] = hk[1]+C(n, (0, 0.), (.62, -.25), (.8, -.25), (1.35, .11), (2.6, .12)); k = C(n, (0, 0.), (.62, .5), (1.35, 1.), (2.6, 1.))
    c.gira('Hips', 'x', C(n, (0, 4.), (.62, 14.), (.85, -4.), (1.35, 6.), (2.6, 8.))); c.gira('Spine', 'x', 8+k*8+r*.6); c.gira('Spine1', 'x', C(n, (0, 10.), (.62, 6.), (.74, 24.), (1.35, 20.), (2.6, 22.))+r); c.gira('Spine2', 'x', 12+k*8+r); c.gira('Neck', 'x', 8+k*10); c.gira('Head', 'x', C(n, (0, 6.), (.60, 0.), (.76, 26.), (1.4, 18.), (2.6, 24.))); c.gira('Head', 'y', k*12)
    ro = C(n, (0, 0.), (.62, 78.), (2.6, 84.)); R = rot([1, 0, 0], np.radians(-ro))
    for s in SG:
        q = np.stack([np.full(n, PIE[s][0]-SG[s]*.03), C(n, (0, PIE[s][1]), (.62, hk[1]+.13), (2.6, hk[1]+.15))+.02*SG[s], C(n, (0, ZP), (.4, .14), (.62, .075), (2.6, .07))], 1); c.ik(s, 'pie', q, 1., polo=[-SG[s]*.05, -1, -.1], orienta=R@p.R0[p.b(s+'Foot')])
    G, X = c.fk(); cad = c.h
    for s in SG:
        q0 = V([SG[s]*.24, -.22, .92])+(cad-cad[0])*[0, 1, 1]; fin = cad+V([SG[s]*.12, -.25, .09]); K = C(n, (0, 0.), (.7, .15), (1.4, 1.), (2.6, 1.))[:, None]; c.ik(s, 'mano', q0*(1-K)+fin*K, 1., polo=[SG[s]*.9, .5, -.3]); c.mano(s, V([0, -.3, -.95])*(1-K)+V([-SG[s]*.25, -.9, -.3])*K, V([-SG[s]*.4, .7, 0])*(1-K)+V([-SG[s]*.25, -.1, .95])*K); garra(c, s, .3, 6)
    return c
# ================================================================================================= Adela, sin lo que llevaba dentro
def calma():
    n = 180; c = p.quieto(n); r = onda(n, 2); w = onda(n, 1); c.h[:, 0] += w*.008; c.gira('Spine1', 'x', 3+r*.7); c.gira('Spine2', 'x', 4+r*.9)
    for s in SG: c.gira(s+'Shoulder', 'z', -SG[s]*4)
    cabeza(c, 14+r*.6, 5+w*1.5, 5+w*2, .95); q = V([0, -.235, 1.0])+np.stack([0*r, -r*.004, r*.005], 1); c.ik('Right', 'mano', q+V([-.055, 0, 0]), 1., polo=[-1., .25, -.6]); c.ik('Left', 'mano', q+V([.055, -.035, .02]), 1., polo=[1., .25, -.6])
    c.mano('Right', (.80, -.35, -.35), (0, .9, -.3)); c.mano('Left', (-.80, -.3, -.4), (0, .9, -.25)); c.dedos('Right', .30, 1); c.dedos('Left', .34, 1); return pies(c, dx=-.02)
def mece():
    """acuna algo que no está"""
    n = 144; c = p.quieto(n); w = onda(n, 1); r = onda(n, 2, .4); c.h[:, 0] += w*.045; c.h[:, 2] -= .012-r*.004; c.gira('Hips', 'z', w*7); c.gira('Spine', 'x', 5); c.gira('Spine1', 'y', w*4); c.gira('Spine2', 'x', 9+r); c.gira('Spine2', 'z', w*5)
    for s in SG: c.gira(s+'Shoulder', 'z', -SG[s]*8)
    cabeza(c, 27+r, 13+w*4, 17+w*5, .95); q = lambda x, y, z: V([x, y, z])+np.stack([w*.075, -np.abs(w)*.01, r*.008], 1); c.ik('Right', 'mano', q(.07, -.30, 1.09), 1., polo=[-1., .1, -.7]); c.ik('Left', 'mano', q(-.06, -.30, 1.16), 1., polo=[1., .1, -.8])
    c.mano('Right', (.88, -.05, .35), (-.2, .55, .8)); c.mano('Left', (-.85, -.2, .3), (.1, .75, .6)); c.dedos('Right', .55, 1); c.dedos('Left', {'Index': .38+onda(n, 4, 0, .1), 'Middle': .42+onda(n, 4, .5, .1), 'Ring': .45+onda(n, 4, 1., .1), 'Pinky': .45, 'Thumb': .3}, 1); return pies(c)
def presenta():
    """la de enseñar el cuerpo: quieta, sonríe y ladea la cabeza, tic, y se echa encima"""
    return quieta().une(ataca(), 6)
ANIMS = dict(quieta=quieta, anda=anda, corre=corre, gira_cabeza=gira_cabeza, techo=techo, se_tapa=se_tapa, tapada=tapada, alcanza=alcanza, ataca=ataca, arde=arde, cae=cae, calma=calma, mece=mece); LAZO = 'quieta anda corre techo tapada arde calma mece'.split(); G_ = dict(techo=(0, 7., -4.5)); solo = [a[5:].split(',') for a in sys.argv if a.startswith('solo=')]
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
for n, f in ANIMS.items():
    if not solo or n in solo[0]: c = f(); falda(c, n in LAZO, G_.get(n, (0, 0, -9.8))); p.escribe(n, c); print('anim', n, len(c))
bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2]); print('ANIMAR OK')
