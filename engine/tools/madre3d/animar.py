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
def pil(l, e=1): return np.stack(np.broadcast_arrays(*[np.asarray(x, float) for x in l]), e)
def pies(c, quien=('Left', 'Right'), dx=0., dy=None, k=1.):
    for s in quien: c.ik(s, 'pie', V([PIE[s][0]+SG[s]*dx, PIE[s][1]+(0 if dy is None else dy[s]), ZP]), k, polo=V([SG[s]*.25, -1., 0]))
    return c
def torcida(c, esp=(8, 10, 12), cue=10, lad=-4):
    """su postura: la espalda vencida, los hombros caídos hacia delante"""
    c.gira('Spine', 'x', esp[0]); c.gira('Spine1', 'x', esp[1]); c.gira('Spine2', 'x', esp[2]); c.gira('Spine1', 'y', lad); c.gira('Neck', 'x', cue)
    for s in SG: c.gira(s+'Shoulder', 'z', -SG[s]*9); c.gira(s+'Shoulder', 'y', SG[s]*5)
    return c
def cabeza(c, asiente, ladea, gira, k=1., reparto=(('Neck', .3), ('Neck1', .62), ('Head', 1.)), con=None):
    """hacia dónde mira la cara en el mundo, haga lo que haga el cuerpo (grados: + abajo, ladeada, girada)"""
    n = len(c); f = lambda a: np.radians(np.broadcast_to(np.asarray(a, float), (n,))); D = rot([0, 0, 1], f(gira))@rot([1, 0, 0], f(asiente))@rot([0, -1, 0], f(ladea))
    G, _ = c.fk(); pe = G[:, p.b('Spine2')]@p.R0[p.b('Spine2')].T
    for h, q in reparto: i = p.b(h); g = mezcla(pe, D, np.full(n, q)*k)@p.R0[i]; c.pon(i, g if con is None else mezcla(G[:, i], g, con))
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
def marcha(nom, a, lo, hi, fase, reves=False, espejo=False):
    """andar con el tiempo a mi gusto: fase = vueltas del ciclo en cada fotograma (se para, tropieza, da un tirón). reves: la
    captura andaba hacia atrás y se pasa al revés: avanza, pero ningún cuerpo vivo pone los pies así"""
    a, b, L = ciclo(nom, a, lo, hi); m = 6; c = p.captura(nom, a, b+m, espejo=espejo); d = (c.h[L]-c.h[0])[:2]*(-1 if reves else 1); g = np.arctan2(d[0], -d[1]); Z = rot([0, 0, 1], -g)[0]; hk = p.b('Hips'); G = c.fk()[0]; c.L[:, hk] = p.R0[hk].T@(Z@G[:, hk]); h0 = c.h[0].copy(); c.h = (c.h-h0)@Z.T; D = np.linalg.norm(d); av = np.arange(L+m)/L*D; c.h[:, 1] += -av if reves else av
    c.h[:, :2] += p.H[hk][:2]-c.h[:L, :2].mean(0); c.h[:, 2] += h0[2]; c = c.bucle(m)
    if reves: c = Clip(p, c.L[::-1].copy(), c.h[::-1].copy())
    K = len(c); fase = np.asarray(fase, float); n = len(fase); vu = round(fase[-1]+fase[1]-fase[0]); x = (fase % 1)*K; i = x.astype(int) % K; j = (i+1) % K; u = x-np.floor(x)
    o = Clip(p, mezcla(c.L[i], c.L[j], np.repeat(u[:, None], len(p.n), 1)), c.h[i]*(1-u)[:, None]+c.h[j]*u[:, None]); des = (fase-np.arange(n)/n*vu)*D; o.h[:, 1] -= des-des.mean(); o.av = fase*D; o.vel = vu*D/(n/30.); print('  ', nom, a, b, 'zancada', round(D, 2), f'{n} fotogramas, {o.vel:.2f} m/s'); return o
def fases(n, *q, sua_=5):
    """puntos (segundo, vuelta) → fase por fotograma, que cierra"""
    t = np.arange(n)/30.; x = V([a for a, _ in q]); y = V([b for _, b in q]); v = np.interp(np.arange(-sua_, n+sua_)/30., np.r_[x-x[-1], x[1:], x[1:]+x[-1]], np.r_[y-y[-1], y[1:], y[1:]+y[-1]]); k = np.hanning(sua_+2)[1:-1]; return np.convolve(v, k/k.sum(), 'same')[sua_:-sua_]
def colgando(c, s, lon=.50, c_=2.2, peso=1.):
    """brazo muerto: péndulo que solo se mueve porque el cuerpo da tirones. Devuelve (adelante, lado) de la mano respecto al hombro"""
    G, X = c.fk(); n = len(c); P_ = X[:, p.b(s+'Arm')].copy(); P_[:, 1] -= getattr(c, 'av', np.zeros(n)); dv = P_[-1]+(P_[1]-P_[0])-P_[0]; Q = np.concatenate([P_-dv, P_, P_+dv]); A = np.gradient(np.gradient(Q, axis=0), axis=0)*900; k = np.ones(5)/5; A = np.stack([np.convolve(A[:, i], k, 'same') for i in range(3)], 1)[n:2*n]
    th = np.zeros(2); om = np.zeros(2); o = np.zeros((n, 2))
    for f in range(n*4):
        for _ in range(4): om += (-(9.8/lon)*th-A[f % n][[1, 0]]/lon-c_*om)/120.; th += om/120.
        if f >= n*3: o[f-n*3] = th
    return np.clip(o*peso, -.55, .55)
def cuelga_brazo(c, s, ade=0., lado=.045, giro=(-.55, .8, 0), curva=(.25, 7), tiembla=.04, k=3, lon=.505):
    """pone el brazo muerto: recto hacia abajo, con el péndulo; ade = desviación fija hacia delante (−) o atrás (+), en radianes"""
    o = colgando(c, s); G, X = c.fk(); H_ = X[:, p.b(s+'Arm')]; a = o[:, 0]+ade; b = o[:, 1]*.6+SG[s]*lado/.5; d = np.stack([np.sin(b), np.sin(a), -np.cos(a)*np.cos(b)], 1); c.ik(s, 'mano', H_+d*lon, 1., polo=[SG[s]*.35, 1., 0]); c.mano(s, d+V([0, .10, 0]), V(giro)*[SG[s], 1, 1]); garra(c, s, curva[0], curva[1], tiembla, k, 1.3*SG[s]); return c
def recta(c, esp=(-3, -3, 1), lad=0., cadera=-3):
    """tiesa: la cadera por delante y el pecho izado, como si colgara de un hilo; un hombro más alto que otro"""
    c.gira('Hips', 'x', cadera); c.gira('Spine', 'x', esp[0]); c.gira('Spine1', 'x', esp[1]); c.gira('Spine2', 'x', esp[2]); c.gira('Spine1', 'y', lad); c.gira('RightShoulder', 'y', 9); c.gira('LeftShoulder', 'y', 4); return c
def dentro(c, g=16, mu=7):
    """las puntas de los pies hacia dentro: el cuerpo no es suyo y no sabe andar con él"""
    for s in SG: c.gira(s+'UpLeg', [0, 0, 1.], -SG[s]*mu); c.gira(s+'Foot', [0, 0, 1.], -SG[s]*g)
    return c
def crispado(c, s, tir=0., k=3):
    """el otro brazo: tieso, separado del cuerpo, la muñeca quebrada hacia arriba y los dedos abiertos, temblando"""
    n = len(c); G, X = c.fk(); H_ = X[:, p.b(s+'Arm')]; z = SG[s]; o = colgando(c, s)*.5; hz = lambda f: max(1, round(n/30*f)); tb = np.stack([onda(n, hz(8), 0, .003), onda(n, hz(11), 1, .003), onda(n, hz(9), 2, .004)], 1); q = H_+V([z*.115, .045, -.485])+pil([o[:, 1]*.3, o[:, 0]*.4, np.abs(tir)*.05])+tb
    c.ik(s, 'mano', q, 1., polo=[z*.35, 1., 0]); c.mano(s, (z*.42, -.80, -.42), (-z*.1, .35, -.95), flex=(-62, 45)); c.dedos(s, {'Index': .02+onda(n, k*3, 0, .05), 'Middle': .20+onda(n, k*2, 1, .05), 'Ring': .34+onda(n, k*2, 2, .05), 'Pinky': .10+onda(n, k*3, 3, .05), 'Thumb': .30}, 13); return c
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
    """de pie, demasiado recta, colgada de algo que no se ve; de pronto el cuello salta"""
    n = 240; c = p.quieto(n); r = onda(n, 2); w = onda(n, 1, .6); w2 = onda(n, 1, 2.2)
    c.h[:, 0] += w*.022; c.h[:, 1] += w2*.016; c.h[:, 2] += .004*r-.004; recta(c, (-3+r*.4, -3+r*.7, 2+r*.8), w*1.5); t = np.arange(n)/30.
    ti = brusco(n, (0, 0.), (2.35, 1.), (2.47, .3), (2.6, 1.15), (2.9, 1.), (4.2, 0.), (6.1, -.7), (6.25, -.2), (6.4, -.75), (7.4, 0.), r=.06)
    c.gira('Spine2', 'y', ti*4); c.gira('LeftShoulder', 'y', -np.abs(ti)*7)
    c.gira('Spine1', 'z', -7); c.gira('RightShoulder', 'y', 6); cabeza(c, 24+r*.6-8*np.abs(ti), 25+w*2-42*np.clip(ti, 0, 2)+10*np.clip(-ti, 0, 2), -4+w*2-7*ti)
    g = np.clip(np.abs(ti), 0, 1); crispado(c, 'Right', g); cuelga_brazo(c, 'Left', .02, .03, curva=(.30-g*.2, 7+g*9), tiembla=.04)
    return dentro(pies(c, dx=-.01, dy={'Left': -.01, 'Right': .03}), 18, 0)
# ================================================================================================= anda (poseída: la mueven) y corre
def anda():
    """recta y muerta de cintura para arriba; los pasos son de una captura de alguien que andaba hacia atrás, pasada al revés, y el
    tiempo va a tirones: se queda con el pie en el aire y lo clava de golpe"""
    n = 96; fa = fases(n, (0, 0), (.50, .34), (.74, .37), (.84, .52), (1.34, .88), (1.60, .90), (1.70, 1.04), (2.12, 1.32), (2.22, 1.36), (2.56, 1.375), (2.66, 1.55), (3.2, 2.))
    c = marcha('136_26', 150, 30, 58, fa, reves=True); t = np.arange(n)/30.; v = np.gradient(fa)*30; k = np.convolve(np.r_[v[-4:], v, v[:4]], np.ones(5)/5, 'same')[4:-4]; tir = np.clip((k-1.05)/.9, 0, 1)      # 1 en los tirones
    recta(c, (-4, -3, 2), -3); c.gira('Spine2', 'x', -tir*5); c.gira('Spine2', 'y', tir*4); c.gira('LeftShoulder', 'y', -tir*10)
    ca = brusco(n, (0, 0.), (.84, .35), (1.0, 0.), (1.70, 1.), (2.66, 0.), r=.07); c.gira('Spine1', 'z', -9); c.gira('RightShoulder', 'y', 8); cabeza(c, 25-tir*7, 27-ca*46, -4-ca*4, .97)
    G, X = c.fk()
    for s in SG: al = np.clip((X[:, p.b(s+'Foot')][:, 2]-ZP-.02)/.10, 0, 1); c.gira(s+'Foot', 'x', al*(26 if s == 'Left' else 12))      # arrastra la punta
    dentro(c); crispado(c, 'Right', tir); cuelga_brazo(c, 'Left', .05, .035, curva=(.32-tir*.2, 6+tir*8), tiembla=.04); return suelo(c)
def corre():
    """viene a por ti: las piernas corren y lo demás no se entera. Recta, los brazos colgando, la cara quieta"""
    n = 21; c = marcha('09_01', 6, 17, 25, np.arange(n)/n); s = onda(n, 1); d = onda(n, 2)
    G, _ = c.fk(); hk = p.b('Hips'); c.L[:, hk] = p.R0[hk].T@mezcla(G[:, hk], np.broadcast_to(rot([1, 0, 0], np.radians(3.))[0]@p.R0[hk], G[:, hk].shape), .55)
    for h, q in (('Spine', 2), ('Spine1', 1), ('Spine2', 2)): c.pon(p.b(h), (rot([0, 0, 1], np.radians(s*3))@rot([1, 0, 0], np.radians(np.full(n, 3.+q))))@p.R0[p.b(h)])
    c.gira('RightShoulder', 'y', 9); cabeza(c, 20, 24+s*1.5, 0, .97)
    cuelga_brazo(c, 'Right', .16, .05, curva=(.16, 12), tiembla=.06, k=2); cuelga_brazo(c, 'Left', .22, .05, curva=(.24, 11), tiembla=.05, k=2); return suelo(c)
# ================================================================================================= de espaldas: la cabeza gira de más y luego la sigue el cuerpo
def gira_cabeza():
    n = 255; c = p.quieto(n); t = np.arange(n)/30.; r = np.sin(t*TAU/3.4)
    cu = C(n, (0, 0.), (5.2, 0.)); cu = brusco(n, (0, 0.), (5.35, 52.), (5.95, 98.), (6.45, 150.), (6.8, 180.), r=.26)       # el cuerpo, a empujones
    pd = brusco(n, (0, 0.), (5.55, 75.), (6.5, 180.), r=.30); pi_ = brusco(n, (0, 0.), (6.05, 120.), (6.9, 180.), r=.30)
    ca = C(n, (0, 0.), (.9, 0.), (2.7, 62.), (3.2, 66.)); ca = np.where(t > 3.2, 66.+brusco(n, (0, 0.), (3.42, 58.), (3.75, 50.), (3.92, 106.), r=.10), ca)     # despacio… y dos chasquidos: 172 grados
    lad = C(n, (0, 0.), (2.7, 6.), (3.9, 0.), (4.3, 0.), (5.0, 26.), (6.6, 22.), (7.4, 9.))
    c.h[:, 2] -= .02; c.h[:, 0] += .01*np.sin(t*1.7)
    c.gira('Hips', [0, 0, 1.], cu); torcida(c, (-3+r*.4, -2+r*.8, 3+r), 2, -2)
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
def techo(n=38, mira='debajo', quieta_=False):
    c = p.quieto(n); f = np.zeros(n) if quieta_ else np.arange(n)/n; hk = p.b('Hips'); s = onda(n, 1)*(.15 if quieta_ else 1); d = onda(n, 3 if quieta_ else 2)*(.5 if quieta_ else 1)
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
    if quieta_:      # colgada, solo gira la cabeza; los dedos tantean
        tt = np.arange(n)/30.; gi = brusco(n, (0, 0.), (1.5, 38.), (1.64, 46.), (3.4, 40.), (3.52, -30.), (5.6, -36.), (5.72, 0.), r=.13)+onda(n, 1, 0, 4); al = brusco(n, (0, 16.), (2.4, -12.), (4.5, 30.), (6.3, 16.), r=.5)
        for h, a in (('Neck', -26), ('Neck1', -34), ('Head', -38)): c.gira(h, 'x', a+d*2); c.gira(h, 'z', gi*.34)
        c.gira('Head', 'y', al); garra(c, 'Left', .16+.18*np.clip(np.sin(tt*9), 0, 1)*((tt > 2.2) & (tt < 3.2)), 16); return c
    if mira == 'atras':      # por la pared, hacia arriba: la cabeza echada del todo hacia atrás para verte
        for h, a in (('Spine2', -10), ('Neck', -38), ('Neck1', -46), ('Head', -44)): c.gira(h, 'x', a)
        c.gira('Head', 'y', 22+s*5); c.gira('Neck1', 'z', 16+s*4); c.vel = PASO/.62/(n/30.); return c
    # la cara, levantada y vuelta hacia quien está debajo
    for h, a in (('Neck', -26), ('Neck1', -34), ('Head', -40)): c.gira(h, 'x', a+(d*2 if h == 'Head' else 0))
    c.gira('Head', 'y', 16+s*4); c.gira('Neck1', 'z', s*5); c.vel = PASO/.62/(n/30.); return c
def techo_quieta(): return techo(210, quieta_=True)
def trepa(): return techo(34, 'atras')
def aterriza():
    """cae del techo a cuatro patas, te mira y se endereza al revés que una persona: primero las piernas, luego la espalda, y la cabeza de un tirón"""
    n = 111; t = np.arange(n)/30.; c = p.quieto(n); H0 = p.H[p.b('Hips')]; y0 = H0[1]; k = C(n, (0, 0.), (1.0, 0.), (2.9, 1.), (3.7, 1.)); r = np.sin(t*TAU/3.2)
    c.h[:, 2] = C(n, (0, .62), (.10, .34), (.34, .48), (1.0, .46), (1.85, .90), (3.0, H0[2]-.005), (3.7, H0[2]-.005)); c.h[:, 1] = y0+C(n, (0, .30), (1.0, .34), (1.85, .10), (3.0, 0.), (3.7, 0.))
    pi_ = C(n, (0, 80.), (.10, 92.), (.34, 86.), (1.0, 86.), (1.85, 74.), (2.95, -3.), (3.7, -3.)); c.gira('Hips', 'x', pi_); e = C(n, (0, 6.), (.10, -8.), (.4, 4.), (1.0, 4.), (1.85, 17.), (2.6, 13.), (3.05, -2.), (3.7, -2.))
    for h, q in (('Spine', 1.), ('Spine1', 1.), ('Spine2', .8)): c.gira(h, 'x', e*q)
    cu = C(n, (0, -20.), (.10, -8.), (.36, -33.), (1.0, -34.), (1.45, 20.), (2.9, 20.), (3.7, 20.))
    for h in ('Neck', 'Neck1', 'Head'): c.gira(h, 'x', cu)
    c.gira('Head', 'y', C(n, (0, 0.), (.4, 18.), (1.0, 22.), (1.5, 0.), (3.7, 0.)))
    fin = brusco(n, (0, 0.), (3.12, 1.), r=.10); cabeza(c, 17, 15, -3, con=fin); G, X = c.fk()
    for l in SG:
        z = SG[l]; q0 = V([z*.33, y0-(.52 if l == 'Left' else .30), .075]); m = C(n, (0, 0.), (1.35 if l == 'Left' else 1.55, 0.), (2.0 if l == 'Left' else 2.2, 1.), (3.7, 1.))[:, None]; H_ = X[:, p.b(l+'Arm')]; q1 = H_+V([z*.05, -.03, -.50]); q1 = q1+np.stack([0*t, np.sin((t-2)*5)*np.exp(-np.maximum(t-2, 0)*1.2)*.06, 0*t], 1)*m
        c.ik(l, 'mano', q0*(1-m)+q1*m, 1., polo=V([z, .35, .75])*(1-m)+V([z*.35, 1., 0])*m); c.mano(l, V([z*.35, -.9, -.12])*(1-m)+V([0, -.05, -1.])*m, V([0, -.05, -1.])*(1-m)+V([-z*.55, .8, 0])*m, flex=(-80, 30)); garra(c, l, .16+m[:, 0]*.1, 16-m[:, 0]*9, .03, 4)
        a, b = (.95, 1.25) if l == 'Right' else (1.3, 1.62); u = sua((t-a)/(b-a)); u_ = u[:, None]; f0 = V([z*.235, y0+(.32 if l == 'Left' else .06), .10]); q = f0*(1-u_)+V([PIE[l][0], PIE[l][1], ZP])*u_; q[:, 2] += np.sin(u*np.pi)*.07
        R = rot([0, 0, 1], np.radians(z*22*(1-u)))@rot([1, 0, 0], np.radians(28*(1-u))); c.ik(l, 'pie', q, 1., polo=V([z*.55, -1., .55])*(1-u_)+V([z*.25, -1., 0])*u_, orienta=R@p.R0[p.b(l+'Foot')])
    return c
def sube(HU=.30, CO=.175):
    """subir escalones (huella HU, alto CO): cada pie, clavado en su peldaño hasta que salta dos más arriba; el resto, muerto. El juego la mueve en diagonal"""
    n = 44; f = np.arange(n)/n; c = p.quieto(n); d = onda(n, 2, 1.2); s = onda(n, 1); hk = p.H[p.b('Hips')]; ap = .60; c.h[:, 0] += onda(n, 1, 2.6, .028); c.h[:, 1] += .02+d*.012; c.h[:, 2] += -.055+d*.018
    c.gira('Hips', 'x', 7); c.gira('Hips', 'z', s*6); c.gira('Hips', 'y', onda(n, 1, 2.6, 4))
    for h, q in (('Spine', 5.), ('Spine1', 3.), ('Spine2', 3.)): c.pon(p.b(h), (rot([0, -1, 0], np.radians(-s*2))@rot([1, 0, 0], np.radians(np.full(n, q))))@p.R0[p.b(h)])
    c.gira('RightShoulder', 'y', 9); cabeza(c, 5, 17+onda(n, 1, 0, 2), 0, .95)
    for l, fa in (('Left', 0.), ('Right', .5)):
        u = (f+fa) % 1; w = np.clip((u-ap)/(1-ap), 0, 1); sw = sua(w); ade = sw*2*HU-u*2*HU; alt = sua(np.clip(w*1.7, 0, 1))*2*CO-u*2*CO+np.sin(w*np.pi)*.05; q = np.stack([np.full(n, PIE[l][0]), PIE[l][1]-(ade+.30), ZP+alt+.115], 1); ta = np.where(u < ap, np.clip((u-.42)/.18, 0, 1)*24, 24*(1-w)-18*np.sin(w*np.pi)); c.ik(l, 'pie', q, 1., polo=[SG[l]*.2, -1., .1], orienta=rot([1, 0, 0], np.radians(ta))@p.R0[p.b(l+'Foot')])
    c.vel = 2*np.hypot(HU, CO)/(n/30.); print('   sube', f'{c.vel:.2f} m/s'); cuelga_brazo(c, 'Right', .02, .035, curva=(.24, 8), k=2); cuelga_brazo(c, 'Left', .06, .035, curva=(.3, 7), k=2); return c
def viene():
    """a paso rápido y tieso, sin mover los brazos"""
    n = 27; fa = fases(n, (0, 0), (.30, .40), (.40, .52), (.70, .90), (.9, 1.), sua_=3); c = marcha('132_17', 25, 21, 30, fa); G, _ = c.fk(); s = onda(n, 1)
    recta(c, (-4, -3, 1), s*2); dentro(c, 12, 5); c.gira('Spine1', 'z', -7); cabeza(c, 25, -23+s*2, 0, .97); crispado(c, 'Right', 0., 1); cuelga_brazo(c, 'Left', .10, .035, curva=(.26, 10), tiembla=.05, k=2); return suelo(c)
# ================================================================================================= la luz le quema
def _tapa(n, ini):
    t = np.arange(n)/30.; c = p.quieto(n); k = sua((t-.05)/.22) if ini else np.ones(n); K = k[:, None]
    tb = (np.sin(t*TAU*9)*.5+np.sin(t*TAU*13+1)*.5) if ini else onda(n, 9*n//30, 0, .5)+onda(n, 13*n//30, 1, .5); r = onda(n, max(1, round(n/60)))
    baja = k*(.10+.02*r); c.h[:, 2] -= baja; c.h[:, 1] += k*.07+(C(n, (0, 0.), (.3, 0.), (.75, .10), (1.1, .10)) if ini else .10); c.gira('Hips', 'z', k*24)
    torcida(c, (-3+k*(15+r), -3+k*17, 2+k*(17+2*r)), 3+k*7, -2+k*10); c.gira('Spine2', 'z', k*16); c.gira('Spine2', 'x', tb*k*1.1)
    cabeza(c, 10+k*26, k*-16, 6+k*46+tb*k*2., .95)
    G, X = c.fk(); H_ = X[:, p.b('Head')]+[0, 0, .07]; rm = np.stack([tb*.004, tb*.003, tb*.005], 1)*K; ini_r, ini_l = V([-.22, -.06, .90]), V([.23, -.05, .90])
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
    c.h[:, 2] -= .02+k*.03; c.h[:, 1] -= k*.10; torcida(c, (-3+k*6, -3+k*7+r*.6, 2+k*7+r*.6), 4-k*2, -2); c.gira('Spine2', 'z', k*22); cabeza(c, 12-k*14, 8+k*20, -3, .97)
    q = V([-.22, -.06, .90])*(1-K)+V([-.09, -.90, 1.45])*K; q[:, 2] += np.sin(k*np.pi)*.05; q += np.stack([np.sin(t*7)*.004, 0*t, np.sin(t*8.3)*.004], 1)*K; c.ik('Right', 'mano', q, 1., polo=[-.35, .3, -.9]); c.ik('Left', 'mano', V([.23, -.06, .89]), 1., polo=[.35, 1., 0])
    c.mano('Right', V([.05, -.35, -.94])*(1-K)+V([.10, -.98, .22])*K, V([.35, .75, -.3])*(1-K)+V([.35, -.1, -.93])*K); c.mano('Left', (-.05, -.25, -.96), (-.45, .7, -.2)); garra(c, 'Left', .42, 8, .04, 2)
    ab = lambda a: .62-C(n, (0, .3), (.9+a, 0.), (2.0+a, .54), (4.5, .5)); c.dedos('Right', {'Pinky': ab(0), 'Ring': ab(.25), 'Middle': ab(.5), 'Index': ab(.75), 'Thumb': .5-k*.4}, 6+k*7)
    return pies(c, dy={'Left': .05, 'Right': -.05})
def ataca():
    n = 39; t = np.arange(n)/30.; c = p.quieto(n); k = C(n, (0, 0.), (.16, -.25), (.36, 1.), (.62, 1.04), (1.27, .25)); K = k[:, None]
    c.h[:, 1] -= np.clip(k, -.3, 2)*.30; c.h[:, 2] -= .03+np.abs(k)*.05; torcida(c, (0+k*12, 0+k*11, 3+k*8), 4-k*8, -2); cabeza(c, 10-k*16, k*9, 0, .97); G, X = c.fk(); f = X[:, p.b('Spine2')]
    c.ik('Right', 'mano', V([-.22, -.26, .95])*(1-K)+(f+V([-.10, -.62, .12]))*K, 1., polo=[-.9, .3, -.4]); c.ik('Left', 'mano', V([.24, -.22, .93])*(1-K)+(f+V([.13, -.58, .20]))*K, 1., polo=[.9, .3, -.4]); m = lambda a, b: V(a, float)*(1-K)+V(b, float)*K
    c.mano('Right', m((.05, -.5, -.85), (.15, -.95, .2)), m((.2, .7, -.5), (.3, -.25, -.9))); c.mano('Left', m((-.05, -.5, -.85), (-.15, -.95, .25)), m((-.2, .7, -.5), (-.3, -.25, -.9)))
    g = C(n, (0, .35), (.3, .10), (.42, .12), (.56, .75), (1.27, .4)); garra(c, 'Right', g, 13); garra(c, 'Left', g, 13)
    dy = C(n, (0, 0.), (.12, 0.), (.38, -.42), (.85, -.42), (1.2, 0.)); lv = np.sin(np.clip((t-.12)/.26, 0, 1)*np.pi)*.10+np.sin(np.clip((t-.85)/.35, 0, 1)*np.pi)*.05
    for s in SG: c.ik(s, 'pie', np.stack([np.full(n, PIE[s][0]), PIE[s][1]+(dy if s == 'Left' else 0*dy+.08), ZP+(lv if s == 'Left' else np.clip(k, 0, 1)*.05)], 1), 1., polo=[SG[s]*.25, -1, 0])
    return c
def atrapa():
    """te coge la cara con las dos manos y se la acerca. La cámara va entre las manos"""
    n = 96; t = np.arange(n)/30.; c = p.quieto(n); k = C(n, (0, 0.), (.12, -.12), (.28, 1.), (3.2, 1.)); a = C(n, (0, 0.), (.42, 0.), (1.5, 1.), (3.2, 1.06)); tb = np.sin(t*TAU*8.3)*.5+np.sin(t*TAU*11.7)*.5
    c.h[:, 1] -= k*.14-a*.05; c.h[:, 2] -= np.abs(k)*.02; torcida(c, (-3+k*12, -3+k*11-a*3, 2+k*8-a*4), 4+a*4, -2); cabeza(c, 16-k*10-a*4, 14-k*10+C(n, (0, 0.), (1.4, 0.), (2.9, -26.), (3.2, -26.)), 0, .97); K, A_ = k[:, None], a[:, None]
    for l in SG:
        z = SG[l]; P1, P2 = V([z*.118, -.80, 1.50]), V([z*.108, -.52, 1.55]); q = V([z*.22, -.06, .90])*(1-K)+(P1*(1-A_)+P2*A_)*K+pil([tb*.0025, 0*t, tb*.002], 1)*K; c.ik(l, 'mano', q, 1., polo=V([z*.35, 1., 0])*(1-K)+V([z*.9, .2, -.6])*K)
        c.mano(l, V([0, -.1, -1.])*(1-K)+V([-z*.10, -.78, .62])*K, V([-z*.55, .8, 0])*(1-K)+V([-z*.95, 0, .05])*K); g = C(n, (0, .25), (.2, .02), (.30, .10), (.42, .30), (3.2, .36)); garra(c, l, g, 14-a*4)
    dy = C(n, (0, 0.), (.08, 0.), (.28, -.26), (3.2, -.26)); lv = np.sin(np.clip((t-.08)/.2, 0, 1)*np.pi)*.07
    for l in SG: c.ik(l, 'pie', pil([np.full(n, PIE[l][0]), PIE[l][1]+(dy if l == 'Left' else .05), ZP+(lv if l == 'Left' else np.clip(k, 0, 1)*.03)], 1), 1., polo=[SG[l]*.25, -1, 0])
    return c
def borde_luz():
    """en el borde de la luz: se mece, mete la mano, se quema y la recoge; mira la mano y te vuelve a mirar"""
    n = 216; t = np.arange(n)/30.; c = p.quieto(n); r = onda(n, 2); w = onda(n, 2, .6); al = C(n, (0, 0.), (.6, 0.), (2.35, 1.), (2.55, 1.), (7.2, 1.)); qm = brusco(n, (0, 0.), (2.72, 1.), r=.13); su = C(n, (0, 0.), (4.6, 0.), (6.2, 1.), (7.2, 1.)); ex = al*(1-qm); re = qm*(1-su); tb = np.sin(t*TAU*10)*re*np.exp(-np.maximum(t-2.7, 0)*.7)
    c.h[:, 0] += w*.030; c.h[:, 1] += re*.07-ex*.03; c.h[:, 2] -= .004+re*.02; torcida(c, (-3+re*8, -3+re*10+ex*3, 2+re*11+ex*4+tb), 3, w*2); c.gira('Spine2', 'z', ex*14-re*12); cabeza(c, 17+re*16+ex*4, 14-ex*20-re*4+w*2+tb*2, -2-re*24, .96); E, R_ = ex[:, None], re[:, None]; G, X = c.fk(); f = X[:, p.b('Spine2')]
    q = V([-.22, -.06, .90])*(1-E-R_)+V([-.12, -.66, 1.24])*E+(f+V([-.03, -.25, -.02]))*R_; q += pil([tb*.006, 0*t, tb*.006], 1)+pil([np.sin(t*6)*.004, 0*t, np.sin(t*7.7)*.004], 1)*E; c.ik('Right', 'mano', q, 1., polo=V([-.35, 1., 0])*(1-E-R_)+V([-.5, .3, -.9])*E+V([-.9, .1, -.7])*R_)
    c.mano('Right', V([0, -.1, -1.])*(1-E-R_)+V([.1, -.98, .1])*E+V([.65, -.35, .6])*R_, V([.55, .8, 0])*(1-E-R_)+V([.3, -.1, -.95])*E+V([.1, .85, .4])*R_); garra(c, 'Right', .25*(1-E[:, 0])+.12*E[:, 0]+re*.45, 7+ex*8); m = R_*.9; q = V([.23, -.05, .90])*(1-m)+(f+V([.06, -.29, -.06]))*m; c.ik('Left', 'mano', q, 1., polo=V([.35, 1., 0])*(1-m)+V([.9, .1, -.7])*m); c.mano('Left', V([0, -.05, -1.])*(1-m)+V([-.8, -.4, .3])*m, V([-.55, .8, 0])*(1-m)+V([-.1, .9, .2])*m); garra(c, 'Left', .28+re*.25, 7, .04, 4)
    return pies(c, dx=-.02)
def golpe():
    """el flash en la cara: latigazo hacia atrás"""
    n = 45; t = np.arange(n)/30.; c = p.quieto(n); k = C(n, (0, 0.), (.13, 1.), (.45, .62), (1.5, .40)); ta = C(n, (0, 0.), (.12, 0.), (.40, 1.), (1.5, 1.)); K, T = k[:, None], ta[:, None]; tb = np.sin(t*TAU*9)*ta
    c.h[:, 1] += k*.10+C(n, (0, 0.), (.1, 0.), (.55, .30), (1.0, .42), (1.5, .44)); c.h[:, 2] -= k*.07; c.gira('Hips', 'x', -k*8); torcida(c, (-3-k*15+ta*13, -3-k*17+ta*17, 2-k*14+ta*18), 3, -2); c.gira('Spine1', 'z', k*22); cabeza(c, 14-k*62+ta*30, 14+k*12, k*46+tb*2, .85); cuello(c, 62); G, X = c.fk(); H_ = X[:, p.b('Head')]+[0, 0, .07]
    al = np.clip(np.sin(np.clip(t/.42, 0, 1)*np.pi), 0, 1)[:, None]
    q = (V([-.22, -.06, .90])*(1-T)+(H_+V([-.05, -.21, -.02]))*T)+V([-.38, -.25, .45])*al; c.ik('Right', 'mano', q, 1., polo=[-.9, .1, -.5]); c.mano('Right', V([-.2, -.3, .4])*al+V([.35, -.1, .9])*T+V([0, 0, -1.])*(1-T), V([.4, -.8, 0])*al+V([-.05, -1., .1])*T+V([.5, .8, 0])*(1-T))
    q = V([.23, -.05, .90])*(1-T)+V([.44, .12, 1.02])*T+V([.36, -.10, .42])*al; c.ik('Left', 'mano', q+c.h*[0, 1, 0]-p.H[p.b('Hips')]*[0, 1, 0], 1., polo=[.8, .5, -.6]); c.mano('Left', V([.3, -.3, .5])*al+V([.5, -.3, -.7])*T+V([0, 0, -1.])*(1-T), V([-.3, -.9, 0])*al+V([-.4, .6, -.4])*T+V([-.5, .8, 0])*(1-T)); garra(c, 'Right', .1, 16, .05, 3); garra(c, 'Left', .14, 18, .05, 3)
    for l, a, b, dy in (('Right', .08, .42, .44), ('Left', .55, .95, .40)): u = sua((t-a)/(b-a)); c.ik(l, 'pie', pil([np.full(n, PIE[l][0]+SG[l]*.02), PIE[l][1]+u*dy, ZP+np.sin(u*np.pi)*.06], 1), 1., polo=[SG[l]*.3, -1, 0])
    return c
def clavada():
    """los pies pegados al sello: tira, se retuerce y araña hacia ti sin poder salir"""
    n = 150; t = np.arange(n)/30.; c = p.quieto(n); R1, R2, R3, R4 = (ruido(n, x, q) for x, q in ((.42, 3), (.55, 8), (.35, 14), (.30, 21))); ti = np.abs(ruido(n, .5, 31))
    c.h[:, 0] += R1*.12; c.h[:, 1] += R2*.10-.05; c.h[:, 2] -= .05+ti*.05; c.gira('Hips', 'z', R3*20); c.gira('Hips', 'y', R1*8)
    for h, q in (('Spine', 11), ('Spine1', 14), ('Spine2', 14)): c.gira(h, 'x', R2*q+3); c.gira(h, 'y', -R1*q*.7); c.gira(h, 'z', R3*q*.6)
    cabeza(c, 4+R2*34, R4*30, R3*42, .8); cuello(c, 58); G, X = c.fk(); f = X[:, p.b('Spine2')]
    for l, a, b in (('Right', R4, R3), ('Left', R1, R4)): z = SG[l]; u = (a*.5+.5)[:, None]; q = f+V([z*.16, -.62, .05])*u+V([z*.50, -.05, .34])*(1-u)+pil([b*.06, 0*t, b*.12], 1); c.ik(l, 'mano', q, 1., polo=[z*.9, .5, -.5]); c.mano(l, V([-z*.1, -.95, .2])*u+V([z*.5, -.2, .8])*(1-u), V([-z*.3, -.2, -.9])*u+V([-z*.2, -.9, .2])*(1-u)); garra(c, l, .18+.3*np.abs(b), 15)
    return pies(c, dx=.05, dy={'Left': -.08, 'Right': .08})
def busca():
    """delante del armario: apoya la mano, se dobla por la cadera con la espalda recta y pega un ojo a la rendija (la puerta, a 48 cm)"""
    n = 204; t = np.arange(n)/30.; c = p.quieto(n); k = C(n, (0, 0.), (1.1, 0.), (2.7, 1.), (4.9, 1.), (5.15, .82), (6.5, 0.), (6.8, 0.)); K = k[:, None]; ol = (np.maximum(0, np.sin(t*TAU*2.6))**3)*((t > 3.0) & (t < 4.3)); hk = p.H[p.b('Hips')]
    c.h[:, 1] += k*.16; c.h[:, 2] -= k*.012; c.gira('Hips', 'x', k*24); torcida(c, (-3+k*7, -3+k*5, 2+k*3), 3-k*8, -2+k*3); cabeza(c, 14-k*10-ol*5, C(n, (0, 14.), (.9, -14.), (1.4, -12.), (2.7, 8.), (4.6, 36.), (4.85, 38.), (5.0, -16.), (6.8, 14.)), C(n, (0, -2.), (1.1, 8.), (2.7, 0.), (4.6, 0.), (5.0, 22.), (6.8, -2.)), .97); G, X = c.fk()
    m = C(n, (0, 0.), (.7, 0.), (1.5, 1.), (5.0, 1.), (6.2, 0.), (6.8, 0.))[:, None]; q = V([.23, -.05, .90])*(1-m)+V([.24, -.455, 1.36])*m; q[:, 1] += np.sin(m[:, 0]*np.pi)*.10; c.ik('Left', 'mano', q, 1., polo=V([.35, 1., 0])*(1-m)+V([.9, .4, -.6])*m); c.mano('Left', V([0, -.05, -1.])*(1-m)+V([-.12, -.05, 1.])*m, V([-.55, .8, 0])*(1-m)+V([0, -1., -.05])*m, flex=(-75, 45)); garra(c, 'Left', .28*(1-m[:, 0])+.05*m[:, 0], 7+m[:, 0]*8)
    b = C(n, (0, 0.), (2.0, 0.), (2.9, 1.), (4.9, 1.), (6.0, 0.), (6.8, 0.))[:, None]; q = V([-.22, -.06, .90])*(1-b)+(V([-.20, -.450, 1.22])+pil([0*t, 0*t, -C(n, (0, 0.), (2.9, 0.), (4.7, .30), (6.8, .30))], 1))*b; q[:, 1] += np.sin(b[:, 0]*np.pi)*.10; c.ik('Right', 'mano', q, 1., polo=V([-.35, 1., 0])*(1-b)+V([-.9, .5, -.5])*b); c.mano('Right', V([0, -.1, -1.])*(1-b)+V([.10, -.25, 1.])*b, V([.55, .8, 0])*(1-b)+V([0, -1., -.2])*b, flex=(-75, 45)); garra(c, 'Right', .25*(1-b[:, 0])+.30*b[:, 0], 7+b[:, 0]*6)
    return pies(c, dx=-.01, dy={'Left': -.02, 'Right': .05})
def asoma():
    """detrás del marco (canto en x = +0,26, pared entre y −0,10 y −0,24): primero los dedos, luego media cara tumbada, y se va de golpe"""
    n = 168; t = np.arange(n)/30.; c = p.quieto(n); s = C(n, (0, 0.), (1.7, 0.), (3.3, 1.), (4.55, 1.03)); s = np.where(t > 4.55, 1.03*(1-sua((t-4.55)/.16)), s); r = np.sin(t*TAU/3.); c.h[:, 0] += -.16+s*.14; c.h[:, 1] += .14; c.gira('Hips', 'y', -s*6); torcida(c, (-3, -2, 2+r*.6), 3, 0)
    for h, q in (('Spine', 6), ('Spine1', 8), ('Spine2', 9)): c.gira(h, 'y', -s*q)
    cabeza(c, 12-s*6, 6-s*50, -2+s*6, .97)
    m = C(n, (0, 0.), (.25, 0.), (.75, 1.), (4.9, 1.), (5.3, 0.), (5.6, 0.))[:, None]; q = V([.07, .05, 1.10])*(1-m)+V([.292, -.045, 1.36])*m; c.ik('Left', 'mano', q, 1., polo=[.9, .5, -.8]); c.mano('Left', V([0, -.5, .8])*(1-m)+V([-.05, -1., .15])*m, V([-.6, -.4, 0])*(1-m)+V([-1., 0, 0])*m, flex=(-70, 50))
    ap = lambda a: C(n, (0, .02), (a, .02), (a+.22, .52), (4.95, .50), (5.2, .1), (5.6, .1))+.05*((t > 3.5) & (t < 4.2))*np.sin(t*18+a*9); c.dedos('Left', {'Pinky': ap(.75), 'Ring': ap(.95), 'Middle': ap(1.15), 'Index': ap(1.40), 'Thumb': .1}, 9)
    cuelga_brazo(c, 'Right', 0., .03); G, X = c.fk(); return pies(Clip(p, c.L, c.h), dx=.0) if False else _pies_en(c, -.16, .14)
def _pies_en(c, x, y):
    for l in SG: c.ik(l, 'pie', V([PIE[l][0]+x+.03, PIE[l][1]+y, ZP]), 1., polo=[SG[l]*.25, -1., 0])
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
REVES = ['aterriza']      # la tela se calcula desde el final (de pie, bien puesta) hacia atrás
def del_reves(c): return Clip(p, c.L[::-1].copy(), c.h[::-1].copy())
ANIMS = dict(quieta=quieta, anda=anda, corre=corre, gira_cabeza=gira_cabeza, techo=techo, se_tapa=se_tapa, tapada=tapada, alcanza=alcanza, ataca=ataca, arde=arde, cae=cae, calma=calma, mece=mece, viene=viene, sube=sube, techo_quieta=techo_quieta, trepa=trepa, aterriza=aterriza, atrapa=atrapa, borde_luz=borde_luz, golpe=golpe, clavada=clavada, busca=busca, asoma=asoma); LAZO = 'quieta anda viene corre sube techo techo_quieta trepa tapada borde_luz clavada arde calma mece'.split(); G_ = {k: (0, 7., -4.5) for k in ('techo', 'techo_quieta', 'trepa')}; solo = [a[5:].split(',') for a in sys.argv if a.startswith('solo=')]
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
for n, f in ANIMS.items():
    if not solo or n in solo[0]: c = f(); c = falda(c, n in LAZO, G_.get(n, (0, 0, -9.8))) if n not in REVES else del_reves(falda(del_reves(c))); p.escribe(n, c); print('anim', n, len(c))
bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2]); print('ANIMAR OK')
