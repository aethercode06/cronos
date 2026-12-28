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
def falda(c, lazo=False, g=(0, 0, -9.8), piso=.012):
    from scipy.interpolate import CubicSpline
    J = np.array([[p.H[p.b(f'falda_{k}_{i+1}')] for i in range(NB)]+[p.T[p.b(f'falda_{k}_{NB}')]] for k in range(NF)]); nc = NF*SC; nr = NB*SR+1
    A = CubicSpline(np.arange(NF+1), np.concatenate([J, J[:1]]), bc_type='periodic')(np.arange(nc)/SC); u = np.arange(nr)/SR; i = np.minimum(u.astype(int), NB-1); f = (u-i)[None, :, None]; rep = (A[:, i]*(1-f)+A[:, i+1]*f).transpose(1, 0, 2)
    if getattr(c, 'viaje', None) is not None: c.h[:, 1] += c.viaje      # la tela nota que se la llevan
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
    tela(N_, nr, nc, cp.shape[1], ptr(a_), ptr(c_), ptr(r_), ptr(g_), ctypes.c_float(piso), 1, 0, ptr(sal)); Y = sal[-n:].astype(float)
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
    if getattr(c, 'viaje', None) is not None: c.h[:, 1] -= c.viaje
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
# ================================================================================================= tercera tanda: bajar de cabeza, volverse, salir de debajo, otra quietud y otra captura
def baja(HU=.28, CO=.17):
    """baja la escalera a gatas y de cabeza (huella HU, alto CO): cada mano y cada pie, en el centro de un peldaño hasta que salta dos más abajo. La
    raíz va derecha, por la línea de las huellas. fase = distancia en horizontal / (2·HU); con fase 0 hay un centro de peldaño a BAJA_0 m por delante"""
    n = 40; f = np.arange(n)/n; c = p.quieto(n); th = np.arctan2(CO, HU); S = np.hypot(HU, CO); s = onda(n, 1); d = onda(n, 2); gr = np.degrees(th); ap = .62; P = lambda a, m: pil([a*np.cos(th)-m*np.sin(th), a*np.sin(th)+m*np.cos(th)], 1)
    q = P(np.full(n, .33), .455+.014*d); c.h[:, 1:] = q; c.h[:, 0] += s*.03; c.gira('Hips', 'x', 84+gr); c.gira('Hips', 'z', s*6); c.gira('Hips', 'y', s*7)
    c.gira('Spine', 'x', 12); c.gira('Spine1', 'x', 4); c.gira('Spine1', 'y', -s*8); c.gira('Spine2', 'x', -14); c.gira('Spine2', 'y', -s*8)
    def pata(fa, b, x, al, m):
        u = (f+fa) % 1; w = np.clip((u-ap)/(1-ap)*1.12, 0, 1); a = np.where(u < ap, b+2*S*(u-ap/2), b+S*ap-sua(w)*2*S*ap); q = P(a, 0.); return pil([np.full(n, x), q[:, 0], q[:, 1]+m+np.where(u < ap, 0, np.sin(w*np.pi)*al)], 1)
    b0 = -.40; b1 = b0+3*S-2*S*.37
    for l, fa in (('Left', 0.), ('Right', .5)):
        z = SG[l]; c.ik(l, 'mano', pata(fa, b0, z*.31, .15, .075), 1., polo=[z*1., .15, .9]); c.mano(l, (z*.30, -.95, 0), (0, 0, -1.), flex=(-80, 30)); garra(c, l, .14, 17)
        c.ik(l, 'pie', pata(fa+.37, b1, -z*-.23, .12, .10), 1., polo=[z*.75, -1., .55], orienta=rot([0, 0, 1], np.radians(z*22))[0]@rot([1, 0, 0], np.radians(30.))[0]@p.R0[p.b(l+'Foot')])
    for h, a in (('Neck', -30), ('Neck1', -38), ('Head', -40)): c.gira(h, 'x', a+(d*2 if h == 'Head' else 0))
    c.gira('Head', 'y', 24+s*4); c.gira('Neck1', 'z', s*6); F0 = ((-b0+S*ap)*np.cos(th)) % HU; c.vel = 2*S/(n/30.); print('   baja', f'{c.vel:.2f} m/s · BAJA_0 = {F0:.3f}'); return c
def voltea():
    """de espaldas, quieta. Levanta la cabeza: te ha oído. Y en cinco fotogramas ya está de frente. Acaba girada 180° en la postura con que empieza «quieta»"""
    n = 84; t = np.arange(n)/30.; q = quieta(); c = Clip(p, np.repeat(q.L[:1], n, 0), np.repeat(q.h[:1], n, 0)); hk = p.b('Hips'); o = p.H[hk]*[1, 1, 0]
    oye = C(n, (0, 0.), (.25, 0.), (.85, 1.), (1.0, 1.), (1.2, 0.), (2.8, 0.)); T = 1.03; g = lambda *q: C(n, (0, 0.), *q)
    cu = g((T, 0.), (T+.17, 190.), (T+.34, 177.), (T+.55, 180.), (2.8, 180.)); ca = g((T-.03, 0.), (T+.10, 150.), (T+.17, 184.), (T+.4, 180.), (2.8, 180.)); ag = g((T, 0.), (T+.15, 1.), (T+.65, .35), (T+1.5, 0.), (2.8, 0.)); im = np.where(t > T+.05, np.exp(-np.maximum(t-T-.05, 0)*4.2)*np.sin(np.maximum(t-T-.05, 0)*9), 0)
    for h, a in (('Spine', 5), ('Spine1', 7), ('Spine2', 6)): c.gira(h, 'x', ag*a)
    G, _ = c.fk(); Z = rot([0, 0, 1], np.radians(cu)); c.L[:, hk] = p.R0[hk].T@(Z@G[:, hk]); c.h = np.einsum('fij,fj->fi', Z, c.h-o)+o; c.h[:, 2] -= ag*.055
    for h, k in (('Spine2', .15), ('Neck', .25), ('Neck1', .30), ('Head', .30)): c.gira(h, [0, 0, 1.], (ca-cu)*k)
    c.gira('Neck1', 'x', -oye*14-ag*8); c.gira('Head', 'x', -oye*10-ag*10); c.gira('Head', 'y', -oye*34-brusco(n, (0, 0.), (T+.12, 46.), (1.95, 0.), r=.10))
    w = lambda v: np.einsum('fij,j->fi', Z, V(v, float))
    for s in SG: c.gira(s+'Arm', w([0, -1, 0]), SG[s]*im*46); c.gira(s+'ForeArm', w([0, -1, 0]), SG[s]*im*26); c.gira(s+'Hand', w([0, -1, 0]), SG[s]*im*24)
    G0, X0 = q.fk()
    for s, a0, a1 in (('Right', T+.01, T+.15), ('Left', T+.05, T+.21)):
        a = 180*sua((t-a0)/(a1-a0)); R = rot([0, 0, 1], np.radians(a)); i = p.b(s+'Foot'); x = np.einsum('fij,j->fi', R, X0[0, i]-o)+o; x[:, 2] += .05*np.sin(np.clip((t-a0)/(a1-a0), 0, 1)*np.pi); c.ik(s, 'pie', x, 1., polo=np.einsum('fij,j->fi', R, V([SG[s]*.25, -1, 0])), orienta=R@G0[0, i])
    return c
SALE = .85      # lo que ha avanzado al acabar: el juego mueve la raíz eso hacia delante y sigue con «aterriza» desde el segundo 1
def sale():
    """sale arrastrándose de debajo de una cama o una mesa (el canto en y = 0, hueco de 32 cm): una mano, la otra, la cara, tres tirones y ya está a cuatro patas delante de ti"""
    n = 192; t = np.arange(n)/30.; c = p.quieto(n); r = np.sin(t*TAU/2.4); y0 = p.H[p.b('Hips')][1]
    hy = C(n, (0, 1.12), (.5, 1.12), (1.0, .90), (2.55, .88), (2.74, .55), (3.45, .53), (3.63, .14), (4.15, .12), (4.34, -.28), (4.7, -.31), (5.5, y0+.34-SALE), (6.4, y0+.34-SALE)); sb = C(n, (0, 0.), (4.45, 0.), (5.35, 1.), (6.4, 1.))
    ti = sum(np.exp(-((t-a)/.09)**2) for a in (2.64, 3.54, 4.24)); la = C(n, (0, 0.), (2.55, 0.), (2.75, 1.), (3.45, 1.), (3.63, -1.), (4.15, -1.), (4.34, .8), (5.0, 0.), (6.4, 0.))
    c.h[:, 1] = hy; c.h[:, 2] = .125+ti*.012+sb*(.46-.125); c.gira('Hips', 'x', 89-sb*3); c.gira('Hips', 'z', la*9); c.gira('Hips', 'y', la*8*(1-sb))
    for h, a0, a1 in (('Spine', -2, 4), ('Spine1', -5, 4), ('Spine2', -8, 3.2)): c.gira(h, 'x', a0*(1-sb)+a1*sb+ti*3)
    c.gira('Spine1', 'z', -la*12); c.gira('Spine2', 'z', -la*8)
    # la cara: pegada al suelo hasta que sale; se levanta de un tirón a mirarte y ya no te suelta
    al = brusco(n, (0, 0.), (2.95, 1.), r=.14); cabeza(c, 78-al*66+sb*0, 8+al*40-brusco(n, (0, 0.), (3.9, 62.), (5.0, 4.), r=.12), C(n, (0, 26.), (2.5, 22.), (3.0, 6.), (6.4, 0.)), .98); cuello(c, 88)
    G, X = c.fk(); D, I = X[:, p.b('RightArm')], X[:, p.b('LeftArm')]; ZM = .062
    def mano(l, *pt, al=.07):
        """pt: (segundo, x, y) apoyos; entre uno y otro la mano salta (dura lo que diga la marca)"""
        q = np.zeros((n, 3))+[pt[0][1], pt[0][2], ZM]
        for a, b in zip(pt[:-1], pt[1:]): du = b[3] if len(b) > 3 else .22; u = np.clip((t-b[0])/du, 0, 1); e = sua(u)[:, None]; q[:, :2] = np.where((t >= b[0])[:, None], V(a[1:3])*(1-e)+V(b[1:3])*e, q[:, :2]); q[:, 2] += np.where((u > 0) & (u < 1), np.sin(u*np.pi)*(b[4] if len(b) > 4 else al), 0)
        return q
    F = lambda l: V([SG[l]*.33, y0-(.52 if l == 'Left' else .30)-SALE])
    qR = mano('Right', (0, -.25, .42), (.45, -.24, -.10, .75, .015), (1.62, -.20, -.17, .16, .03), (2.95, -.30, -.42, .24, .13), (3.80, -.27, -.86, .22, .14), (4.75, F('Right')[0], F('Right')[1], .26, .10)); qL = mano('Left', (0, .27, .40), (1.75, .23, -.13, .20, .05), (3.12, .29, -.56, .24, .13), (4.45, F('Left')[0], F('Left')[1], .26, .14))
    qR[:, 0] += np.where((t > 1.25) & (t < 1.6), np.sin((t-1.25)*TAU/.35)*.012, 0)
    for l, q in (('Right', qR), ('Left', qL)):
        z = SG[l]; q[:, 2] += sb*.013; c.ik(l, 'mano', q, 1., polo=[z*1., .45, .55]); c.mano(l, (-z*.08, -.99, -.03), (0, -.03, -1.), flex=(-80, 40))
        g = .10+.10*sb+ti*.35; tan = (np.maximum(0, np.sin((t-1.15)*TAU*1.5)))*((t > 1.15) & (t < 2.4)) if l == 'Right' else 0*t; c.dedos(l, {'Index': g+tan*.26, 'Middle': g+np.roll(tan, 3)*.30, 'Ring': g+np.roll(tan, 6)*.30, 'Pinky': g+np.roll(tan, 9)*.24, 'Thumb': .12}, 15)
    G, X = c.fk()
    for l, a in (('Left', 4.55), ('Right', 4.85)):      # las piernas a rastras; al final las recoge, una y otra
        z = SG[l]; u = sua((t-a)/.45)[:, None]; f0 = pil([np.full(n, z*.15), hy+.86, np.full(n, .055)]); f1 = V([z*.235, y0+(.32 if l == 'Left' else .06)-SALE, .10]); q = f0*(1-u)+f1*u; q[:, 2] += np.sin(u[:, 0]*np.pi)*.07; R = rot([0, 0, 1], np.radians(z*22*u[:, 0]))@rot([1, 0, 0], np.radians(86*(1-u[:, 0])+28*u[:, 0]))
        c.ik(l, 'pie', q, 1., polo=V([z*.55, -1., .25]), orienta=R@p.R0[p.b(l+'Foot')])
    k = sua((t-5.35)/.75); a = aterriza(); e = Clip(p, np.repeat(a.L[30:31], n, 0), np.repeat(a.h[30:31], n, 0)); e.h[:, 1] -= SALE; return c.funde(e, k)
def quieta2():
    """otra quietud: la cara vuelta al techo, la boca abierta, las palmas ofrecidas, temblando. De pronto la cabeza cae y te mira; y vuelve arriba"""
    n = 270; t = np.arange(n)/30.; c = p.quieto(n); r = onda(n, 3); w = onda(n, 1, .6); w2 = onda(n, 1, 2.2); a = C(n, (0, 1.), (4.9, 1.), (5.02, 0.), (7.0, 0.), (8.7, 1.), (9., 1.)); tb = (onda(n, 72, 0, .6)+onda(n, 101, 1, .4))*a*(.35+.65*sua((t-3.4)/1.4)*(t < 5))
    c.h[:, 0] += w*.018; c.h[:, 1] += w2*.014-a*.035; c.h[:, 2] += .004*r-.006; recta(c, (-3-a*3+r*.4, -3-a*6+r*.8, 2-a*10+r*1.2), w*1.5, -3-a*3); c.gira('Spine2', 'x', tb*.5)
    tc = brusco(n, (0, 0.), (5.6, 1.), (5.72, .2), (5.84, 1.), (6.6, 0.), r=.06); cabeza(c, 17-a*76+tb*1.1, -27*(1-a)+a*(10+w*3)+tc*16+tb, -3+w*3+a*4, .98); cuello(c, 66); G, X = c.fk()
    for l in SG:
        z = SG[l]; H_ = X[:, p.b(l+'Arm')]; q = H_+V([z*.17, -.02, -.475])*a[:, None]+V([z*.09, .03, -.495])*(1-a)[:, None]+pil([tb*.002, tb*.003, 0*t]); c.ik(l, 'mano', q, 1., polo=[z*.5, 1., 0]); A_ = a[:, None]; c.mano(l, V([z*.34, -.18, -.92])*A_+V([z*.08, -.1, -1.])*(1-A_), V([z*.10, -.98, .15])*A_+V([-z*.55, .8, 0])*(1-A_), giro=(-90, 90)); garra(c, l, .30-a*.22+np.abs(tb)*.05, 8+a*9, .05, 5, 1.3*z)
    return dentro(pies(c, dx=-.01, dy={'Left': .02, 'Right': -.02}), 14, 0)
def derriba():
    """la otra captura: se te tira encima, caes de espaldas y se queda a cuatro patas sobre ti, bajando la cara. La cámara: de (0, 1,55, 0,62) cae a
    (0, 0,20, 1,22) entre 0,24 y 0,62 s mirando arriba. Al final te tapa los ojos con la mano"""
    n = 126; t = np.arange(n)/30.; c = p.quieto(n); k = C(n, (0, 0.), (.10, -.10), (.26, .42), (.62, 1.), (4.2, 1.)); H0 = p.H[p.b('Hips')]; tb = np.sin(t*TAU*8.3)*.5+np.sin(t*TAU*11.7)*.5; r = np.sin(t*TAU/1.5); s2 = sua((t-.24)/.38); ba = C(n, (0, 0.), (1.1, 0.), (3.0, 1.), (4.2, 1.1)); la = C(n, (0, 0.), (.9, 0.), (1.05, 1.), (2.1, 1.), (2.2, -1.), (3.2, -1.), (4.2, -.8))
    c.h[:, 1] = H0[1]+C(n, (0, 0.), (.10, .04), (.30, -.24), (.62, -.60), (.75, -.56), (4.2, -.58))-ba*.03; c.h[:, 2] = C(n, (0, H0[2]-.01), (.10, H0[2]-.06), (.30, .90), (.62, .50), (.74, .575), (4.2, .56))-ba*.03; c.gira('Hips', 'x', C(n, (0, 0.), (.10, 6.), (.30, 34.), (.62, 84.), (4.2, 82.)))
    for h, a, b in (('Spine', 4, 6), ('Spine1', 6, 5), ('Spine2', 6, -6)): c.gira(h, 'x', a*np.clip(k, 0, 1)+b*s2+ba*4+r*.7*s2)
    c.gira('Spine1', 'z', la*5); cabeza(c, C(n, (0, 16.), (.28, 4.), (.62, 72.), (1.0, 84.), (4.2, 88.)), 12-s2*8+la*24+tb*s2*1.2, la*7, .97); cuello(c, 74); G, X = c.fk(); K = np.clip(k/.42, 0, 1)[:, None]; S2 = s2[:, None]
    for l in SG:
        z = SG[l]; q = V([z*.22, -.06, .90])*(1-K)+V([z*.19, -.66, 1.30])*K; su = V([z*.30, -1.10, .075]); q = q*(1-S2)+su*S2; m = sua((t-3.15)/.55)[:, None] if l == 'Right' else 0*S2; lv = sua((t-2.55)/.6)[:, None] if l == 'Right' else 0*S2; q = q*(1-lv)+V([-.24, -1.02, .44])*lv; q = q*(1-m)+V([-.05, -1.268, .205])*m
        c.ik(l, 'mano', q, 1., polo=V([z*.35, 1., 0])*(1-S2)+V([z*1., .5, .5])*S2); d0, p0 = V([z*.05, -.75, .6])*K+V([0, -.1, -1.])*(1-K), V([-z*.35, -.45, -.8])*K+V([-z*.55, .8, 0])*(1-K); L_ = np.maximum(lv, m); c.mano(l, (d0*(1-S2)+V([z*.12, -.98, 0])*S2)*(1-L_)+(V([.30, -.9, .15])*(1-m)+V([.42, -.9, -.10])*m)*L_, (p0*(1-S2)+V([0, 0, -1.])*S2)*(1-L_)+V([.08, -.05, -1.])*L_, flex=(-80, 40)); garra(c, l, .12+.10*np.exp(-((t-.64)/.08)**2)*3+(L_[:, 0]*.12), 15, .02, 7)
    for l, a in (('Left', .16), ('Right', .26)):
        z = SG[l]; u = sua((t-a)/.36); U = u[:, None]; q = V([PIE[l][0], PIE[l][1], ZP])*(1-U)+V([z*.20, H0[1]-.17, .085])*U; q[:, 2] += np.sin(u*np.pi)*.10; c.ik(l, 'pie', q, 1., polo=V([z*.25, -1., 0])*(1-U)+V([z*.35, -1., -.35])*U, orienta=rot([1, 0, 0], np.radians(62*u))@p.R0[p.b(l+'Foot')])
    return c
RETRO_T, RETRO_D = 2.0, .75      # cuándo tira de ella y cuánto dura el tirón
def retro_pasos(t): return -cur([(0, 0.), (.30, 0.), (.85, -.29), (1.12, -.31), (1.66, -.60), (9., -.60)], len(t))
def retrocede():
    """se va sin dejar de mirarte: dos pasos atrás, despacio; se para, ladea la cabeza… y algo tira de ella por la cintura hacia lo oscuro, con los
    talones a rastras y los brazos hacia ti. Raíz hacia atrás: pasos·zancada + largo·u^1,7 (GwMadreModelo.retro)"""
    n = 84; t = np.arange(n)/30.; fa = -retro_pasos(t); c = marcha('136_26', 150, 30, 58, fa, reves=True); D = 0.9604; vu = round(fa[-1]+fa[1]-fa[0]); des = (fa-np.arange(n)/n*vu)*D; c.h[:, 1] += des-des.mean(); dentro(c, 12, 5); recta(c, (-4, -3, 2), 0., -3); cuelga_brazo(c, 'Left', .05, .035, curva=(.30, 7)); crispado(c, 'Right'); c = suelo(c)
    q = quieta(); q0 = Clip(p, np.repeat(q.L[:1], n, 0), np.repeat(q.h[:1], n, 0)); c = q0.funde(c, sua((t-.18)/.35)); u = np.clip((t-RETRO_T)/RETRO_D, 0, 1); k = C(n, (0, 0.), (RETRO_T-.02, 0.), (RETRO_T+.16, 1.), (2.8, 1.)); K = k[:, None]; av = np.where((t > RETRO_T-.30) & (t < RETRO_T), np.sin((t-RETRO_T+.30)/.30*np.pi), 0); tb = np.sin(t*TAU*7)*k
    c.h[:, 1] += k*.16-av*.03; c.h[:, 2] -= k*(.24+.02*np.sin(t*TAU*4)); c.h[:, 0] += tb*.012; c.gira('Hips', 'x', -k*10)
    for h, a in (('Spine', 17), ('Spine1', 15), ('Spine2', 10)): c.gira(h, 'x', k*a-av*5)
    c.gira('Spine1', 'z', tb*3); la = brusco(n, (0, 25.), (.95, 12.), (1.62, -24.), (1.86, -36.), (RETRO_T+.14, 10.), r=.10); cabeza(c, 22-k*16+av*6, la+tb*4, -4+tb*3, .98); cuello(c, 70); G, X = c.fk()
    for l in SG:
        z = SG[l]; H_ = X[:, p.b(l+'Arm')]; M_ = X[:, p.b(l+'Hand')].copy(); b = K if l == 'Right' else sua((t-RETRO_T-.05)/.16)[:, None]; q_ = M_*(1-b)+(H_+V([z*(.02 if l == 'Right' else .17), -.50, .05 if l == 'Right' else -.17]))*b+pil([tb*.012, 0*t, np.sin(t*TAU*7+z)*k*.02], 1); c.ik(l, 'mano', q_, 1., polo=V([z*.35, 1., 0])*(1-b)+V([z*.6, .1, -.8])*b); Gh = c.fk()[0][:, p.b(l+'Hand')]; c.mano(l, V([z*.05, -.95, -.05 if l == 'Left' else .35]), V([-z*.25, .1 if l == 'Left' else -.35, -.95]), k=b[:, 0]); garra(c, l, .06*b[:, 0]+.16*(1-b[:, 0]), 9*b[:, 0], .03, 6)
        F_ = X[:, p.b(l+'Foot')]; a = k if l == 'Left' else sua((t-RETRO_T-.07)/.18); A = a[:, None]; bo = np.abs(np.sin(t*TAU*(3.1 if l == 'Left' else 3.9)+z))*.045*a; f1 = pil([np.full(n, z*.115), np.full(n, PIE[l][1]-(.42 if l == 'Left' else .30)), ZP-.012+bo], 1); Gf = G[:, p.b(l+'Foot')]; des_ = rot([0, 0, 1], np.radians(np.full(n, z*16.)))@rot([1, 0, 0], np.radians(np.full(n, -34.)))@p.R0[p.b(l+'Foot')]
        c.ik(l, 'pie', F_*(1-A)+f1*A, 1., polo=[z*.25, -1., .35], orienta=mezcla(Gf, des_, a))
    c.viaje = retro_pasos(t)*D+2.6*u**1.7; return c
def vacia():
    """Azmoreth sale de ella: se queda quieta en mitad del grito, algo tira de su pecho hacia arriba, el cuerpo se arquea y tiembla con la boca al techo… y
    de golpe no queda nada que la sostenga: cuelga, vacía, a punto de caer (sigue «cae»)"""
    n = 141; t = np.arange(n)/30.; c = p.quieto(n); k = C(n, (0, 0.), (.45, 0.), (1.35, .8), (3.15, 1.), (3.20, 1.), (3.42, 0.), (4.7, 0.)); v = C(n, (0, 0.), (3.18, 0.), (3.46, 1.15), (3.75, .92), (4.1, 1.), (4.7, 1.)); am = k*(.25+.75*sua((t-1.0)/2.0)); tb = (np.sin(t*TAU*9.3)*.55+np.sin(t*TAU*13.1+1)*.45)*am; tb2 = np.sin(t*TAU*7.1+2)*am; r = np.sin(t*TAU/1.7)
    c.h[:, 2] += k*.045-v*.085+tb*.004; c.h[:, 1] += -k*.07+v*.03; c.h[:, 0] += tb2*.008+v*r*.012; c.gira('Hips', 'x', -k*9+v*6); c.gira('Hips', 'y', v*r*2)
    for h, a, b in (('Spine', -11, 13), ('Spine1', -15, 17), ('Spine2', -17, 17)): c.gira(h, 'x', k*a+v*b+tb*1.6)
    c.gira('Spine1', 'z', tb2*3); c.gira('Spine1', 'y', v*r*3)
    for s in SG: c.gira(s+'Shoulder', 'y', -SG[s]*0+k*0); c.gira(s+'Shoulder', 'z', SG[s]*k*9-SG[s]*v*7)
    cabeza(c, 6-k*74+v*50+tb*3, k*4+v*(9+r*6)+tb2*4, v*-10+tb2*3, .97); cuello(c, 72); G, X = c.fk(); K, V_ = k[:, None], v[:, None]
    for l in SG:
        z = SG[l]; H_ = X[:, p.b(l+'Arm')]; q = H_+V([z*.07, .0, -.495])*(1-K)+V([z*.33, .26, -.27])*K+pil([tb*.006, tb2*.006, tb*.005])+V_*pil([r*.01, r*.02, 0*t]); c.ik(l, 'mano', q, 1., polo=V([z*.35, 1., 0])*(1-K)+V([z*.3, .5, .9])*K)
        c.mano(l, V([0, -.1, -1.])*(1-K)+V([z*.75, .45, -.35])*K, V([-z*.55, .8, 0])*(1-K)+V([-z*.1, -.95, .3])*K, giro=(-90, 90)); garra(c, l, .28*(1-k)+.02*k+np.abs(tb)*.07, 7+k*12, .02, 5)
        a = sua((t-3.22)/.2); pu = np.degrees(k*.30); q = pil([np.full(n, PIE[l][0]), PIE[l][1]+(.03 if l == 'Left' else -.04)+0*t, ZP+k*.055]); c.ik(l, 'pie', q, 1., polo=[z*.25, -1., 0], orienta=rot([1, 0, 0], np.radians(k*24))@p.R0[p.b(l+'Foot')])
    return c
def _abrazada(c, k, r):
    """Damian la rodea (está a 40 cm, de cara): una mano en su nuca, otra en su espalda, y la cabeza sobre él"""
    n = len(c); K = k[:, None]; c.h[:, 1] += -k*.03; c.h[:, 2] -= k*.006; c.gira('Hips', 'x', k*3); c.gira('Spine', 'x', 1+k*3); c.gira('Spine1', 'x', 3+k*3+r*.7); c.gira('Spine2', 'x', 4+k*2+r*.9); c.gira('Spine1', 'y', k*5)
    for s in SG: c.gira(s+'Shoulder', 'z', -SG[s]*(4+k*7)); c.gira(s+'Shoulder', 'y', -SG[s]*k*(9 if s == 'Right' else 2))
    cabeza(c, 14+k*10+r*.6, 5+k*13, 5-k*24, .95); q0 = V([0, -.235, 1.0]); ca = pil([0*r, -r*.003, r*.003])
    for l, o, q, d, pa, po in (('Right', (-.055, 0, 0), (-.135, -.165, 1.485), (.50, -.72, -.42), (.12, .50, -.86), (-1., -.1, -.15)), ('Left', (.055, -.035, .02), (.125, -.435, 1.19), (-.93, -.10, .25), (-.05, .99, .05), (1., -.1, -.5))):
        z = SG[l]; ar = np.sin(np.clip(k, 0, 1)*np.pi)[:, None]*V([z*.20, .02, .02]); c.ik(l, 'mano', (q0+V(o))*(1-K)+V(q)*K+ar+ca, 1., polo=V([z, .25, -.6])*(1-K)+V(po)*K); d0, p0 = (V([.80, -.35, -.35]), V([0, .9, -.3])) if l == 'Right' else (V([-.80, -.3, -.4]), V([0, .9, -.25])); c.mano(l, d0*(1-K)+V(d)*K, p0*(1-K)+V(pa)*K); c.dedos(l, .30*(1-k)+.20*k+(r*.02 if l == 'Right' else 0), 1+k*4)
    return pies(c, dx=-.02)
def abraza(): n = 66; t = np.arange(n)/30.; return _abrazada(p.quieto(n), C(n, (0, 0.), (.45, 0.), (2.0, 1.), (2.2, 1.)), np.sin(t*TAU/3.)*C(n, (0, 0.), (1.8, 0.), (2.2, 0.)))
def abrazada(): n = 180; t = np.arange(n)/30.; return _abrazada(p.quieto(n), np.ones(n), np.sin(t*TAU/3.))
def pared():
    """anda como siempre, pero con la mano izquierda por la pared: los dedos se quedan atrás, arañándola, y saltan a tirones"""
    c = anda(); v = c.vel; n = len(c); G, X = c.fk(); H_ = X[:, p.b('LeftArm')]
    q = pil([H_[:, 0]+.335, H_[:, 1]+.10+onda(n, 2, .5, .035), H_[:, 2]-.125+onda(n, 2, 1.4, .03)]); c.ik('Left', 'mano', q, 1., polo=[.35, .8, -.9]); c.mano('Left', (.25, .55, .80), (.98, .05, -.12), flex=(-78, 55)); s_ = onda(n, 4, .3, .10); c.dedos('Left', {'Index': .10+s_, 'Middle': .16+onda(n, 4, 1.2, .10), 'Ring': .20+onda(n, 4, 2.1, .10), 'Pinky': .14+onda(n, 4, 3., .10), 'Thumb': .2}, 13); c.vel = v; return c
def huele():
    """donde estuviste escondido: se dobla por la cadera con los brazos colgando y lo huele de arriba abajo; se queda abajo, vuelve a subir oliendo
    y al final gira la cara de golpe, como si supiera adónde has ido"""
    n = 168; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); k = C(n, (0, 0.), (.3, 0.), (.95, .30), (2.3, 1.), (2.9, 1.), (4.1, .25), (4.6, .12), (T_, 0.)); so = sum(np.exp(-((t-x)/.07)**2) for x in (.95, 1.2, 1.45, 1.95, 2.15, 2.55, 2.75, 2.95, 3.5, 3.75)); gi = brusco(n, (0, 0.), (4.75, 0.), (4.9, -58.), (T_, -58.), r=.10); lz = C(n, (0, 0.), (.9, 10.), (1.7, -16.), (2.5, 14.), (3.4, -12.), (4.3, 8.), (T_, 0.))
    c.h[:, 1] += k*.16; c.h[:, 2] += -k*.03; c.gira('Hips', 'x', k*44); c.gira('Spine', 'x', k*17-3); c.gira('Spine1', 'x', k*13-3); c.gira('Spine2', 'x', k*9+1-so*3); c.gira('Spine1', 'y', lz*.35); c.gira('RightShoulder', 'y', 9)
    cabeza(c, 14+k*34-so*5, lz, lz*.5+gi, .97, con=None)
    for s in SG: c.ik(s, 'pie', V([PIE[s][0]+SG[s]*.01, PIE[s][1]+(-.05 if s == 'Left' else .06), ZP]), 1., polo=V([SG[s]*.25, -1., 0]), orienta=np.broadcast_to(p.R0[p.b(s+'Foot')], (n, 3, 3)))
    for s in SG: cuelga_brazo(c, s, 0., .05, curva=(.24, 9), tiembla=.05, k=5)
    return cuello(c, 72)
PLATO = (0., -.50, .06)      # dónde está el plato, en el suelo, respecto a su raíz
def _agachada(c, k):
    """de rodillas, sentada en los talones y doblada sobre el plato (k: 0 de pie, 1 abajo)"""
    n = len(c); hk = p.H[p.b('Hips')]; k = np.broadcast_to(np.asarray(k, float), (n,)); a = sua(np.clip(k/.6, 0, 1)); b = sua(np.clip((k-.45)/.55, 0, 1)); c.h[:, 2] = hk[2]-.012-a*(hk[2]-.012-.50)-b*.175; c.h[:, 1] = hk[1]-a*(1-b)*.10+b*.15; R = rot([1, 0, 0], np.radians(-a*82.))
    for s in SG:
        q = np.stack([PIE[s][0]+SG[s]*a*.015, PIE[s][1]*(1-a)+a*(hk[1]+.18+.012*SG[s]), ZP*(1-a)+a*.072+np.sin(a*np.pi)*.03], 1); c.ik(s, 'pie', q, 1., polo=V([SG[s]*.30, -1., .40])*a[-1:, None]+V([SG[s]*.25, -1., 0])*(1-a[-1:, None]), orienta=R@p.R0[p.b(s+'Foot')])
    X_ = c.fk()[1]; print('   rodillas a', [round(float(X_[:, p.b(s+'Leg')][:, 2].min()), 3) for s in SG], 'cadera', round(float(X_[:, p.b('Hips')][:, 2].min()), 3))
    return b
def _come(n, k, alza, der, izq, tira):
    """k: agachada · alza: 0 la cara en el plato, 1 mirando al frente · der, izq: 0 la mano en el plato, 1 en la boca · tira: el tirón con los dientes"""
    t = np.arange(n)/30.; c = p.quieto(n); b = _agachada(c, k); r = np.sin(t*TAU/1.5); d = b*(1-alza); c.gira('Hips', 'x', 4+b*17+d*6); c.gira('Spine', 'x', -1+b*17+d*5+r*.4); c.gira('Spine1', 'x', b*16+d*5+r*.6); c.gira('Spine2', 'x', 1+b*10+d*4+r*.8-tira*4); c.gira('Spine1', 'y', (der-izq)*3*b); c.gira('RightShoulder', 'y', 9*(1-b)-6*b); c.gira('LeftShoulder', 'y', 4*(1-b)+6*b)
    lado = (der-izq)*b; cabeza(c, 14*(1-b)+b*(46*(1-alza)+4*alza)-tira*15, lado*9+tira*11*np.sign(lado+1e-6), -lado*6, .97); cuello(c, 64); G, X = c.fk(); h = p.b('Head'); Bh = G[:, h]@p.R0[h].T; boca = X[:, h]+np.einsum('fij,j->fi', Bh, V([0, -.105, .035])); BB = b[:, None]
    for s, m in (('Right', der), ('Left', izq)):
        z = SG[s]; M = np.broadcast_to(m, (n,))[:, None]; pl = V(PLATO)+V([z*.055, .075, .045]); q = pl*(1-M)+(boca+V([z*.035, -.045, -.075]))*M+np.sin(M*np.pi)*V([z*.05, -.04, .0]); q[:, 2] += (np.sin(t*TAU*2.4+z)*.008*(1-M[:, 0])); q = q+(tira*M[:, 0])[:, None]*V([z*.03, -.09, -.06]); H_ = X[:, p.b(s+'Arm')]; q0 = H_+V([z*.05, -.03, -.47]); c.ik(s, 'mano', q0*(1-BB)+q*BB, 1., polo=N(V([z*.35, 1., 0])*(1-BB)+V([z*1.0, .45, .25])*BB))
        de = V([-z*.10, -.55, -.83])*(1-M)+V([-z*.45, .25, .85])*M; pa = V([-z*.45, .75, -.45])*(1-M)+V([-z*.25, .90, -.35])*M; c.mano(s, N(V([0, -.1, -1.])*(1-BB)+de*BB), N(V([-z*.55, .8, 0])*(1-BB)+pa*BB)); g = .25*(1-b)+b*(.42+.32*M[:, 0]+.12*np.sin(t*TAU*2.4+z)*(1-M[:, 0])); garra(c, s, g, 5)
    return c
def come_baja():
    """se deja caer de rodillas delante del plato y mete las manos"""
    n = 54; return _come(n, C(n, (0, 0.), (.15, 0.), (1.45, 1.), (1.8, 1.)), np.zeros(n), np.zeros(n), np.zeros(n), np.zeros(n))
def come():
    """come con las manos, a tirones, sin parar a respirar; de golpe se queda quieta con la carne en la boca y levanta la cara: ha oído algo. Y sigue"""
    n = 270; t = np.arange(n)/30.; T_ = n/30.; al = brusco(n, (0, 0.), (5.35, 1.), (7.35, 0.), r=.13)
    der = C(n, (0, 0.), (.55, 0.), (.95, 1.), (1.75, 1.), (2.1, 0.), (4.35, 0.), (4.75, 1.), (7.55, 1.), (8.0, 0.), (T_, 0.)); iz = C(n, (0, 0.), (2.15, 0.), (2.55, 1.), (3.7, 1.), (4.15, 0.), (T_, 0.)); ti = sum(np.exp(-((t-x)/.075)**2) for x in (1.2, 1.48, 2.85, 3.1, 3.42, 5.0, 7.62)); return _come(n, np.ones(n), al, der, iz, ti)
# ================================================================================================= el plato (actualización 7)
def _manos_plato(c, pl, k=1., an=.115, der=1., izq=1., alza=0.):
    """las dos manos en el borde del plato (pl: su centro), por debajo, con los pulgares arriba"""
    n = len(c); pl = np.broadcast_to(pl, (n, 3)); G, X = c.fk()
    for s, m in (('Right', der), ('Left', izq)):
        z = SG[s]; m = np.broadcast_to(np.asarray(m, float)*k, (n,)); M = m[:, None]; h = X[:, p.b(s+'Hand')]; q = pl+V([z*(an+.045), .075, -.012]); c.ik(s, 'mano', h*(1-M)+q*M, 1., polo=N(V([z*.35, 1., 0])*(1-M)+V([z*.85, .75, -.35])*M)); l = N(X[:, p.b(s+'HandMiddle1')]-h); c.mano(s, N(l*(1-M)+V([-z*.42, -.90, .05])*M), N(V([-z*.55, .8, 0])*(1-M)+V([-z*.55, .05, .83])*M), flex=(-70, 60)); garra(c, s, .25*(1-m)+.40*m, 5)
    return c
def lleva():
    """anda como anda, pero con el plato delante, cogido con las dos manos: lo único que no le tiembla es el plato"""
    c = anda(); v = c.vel; n = len(c); G, X = c.fk(); i = p.b('Spine1'); o = X[:, i]; pl = o*[.4, .55, .15]+(o.mean(0)*[.6, .45, .85])+V([0, -.33, -.06]); cabeza(c, 34, 9+onda(n, 2, .4)*3, 0, .9); _manos_plato(c, pl); c.vel = v; return c
def come_pone():
    """se arrodilla con el plato en las manos y lo deja en el suelo delante"""
    n = 60; k = C(n, (0, 0.), (.15, 0.), (1.5, 1.), (2., 1.)); c = _come(n, k, np.zeros(n), np.zeros(n), np.zeros(n), np.zeros(n)); G, X = c.fk(); i = p.b('Spine1'); P0 = p.H[i]+V([0, -.33, -.06]); u = C(n, (0, 0.), (.2, 0.), (1.55, 1.), (2., 1.))[:, None]; pl = P0*(1-u)+(V(PLATO)+V([0, 0, -.01]))*u; pl[:, 1] -= np.sin(u[:, 0]*np.pi)*.10; return _manos_plato(c, pl, C(n, (0, 1.), (1.6, 1.), (2., .15)))
# la puerta: está de pie a su lado (respecto a ella, en metros: su izquierda, detrás, arriba)
CANTO = V([.19, -.50, .74]); DENTRO = V([-.06, -.38, .01]); RENDIJA = V([.164, -.648, .01])
def _puerta(fuera, n=189):
    t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); k = C(n, (0, 0.), (.25, 0.), (1.35, 1.), (4.85, 1.), (5.95, 0.), (T_, 0.)); hk = p.H[p.b('Hips')]; dos = C(n, (0, 0.), (4.25, 0.), (4.75, 1.), (T_, 1.)); u = C(n, (0, fuera), (1.5, fuera), (2.4, RENDIJA), (3.3, DENTRO), (T_, DENTRO)); al = np.maximum(np.clip((-u[:, 1]-.40)/.55, 0, 1), .62*C(n, (0, 0.), (1.0, 0.), (1.5, 1.), (4.75, 1.), (5.3, 0.), (T_, 0.)))*k; bj = k*(1-dos*.0)
    c.h[:, 2] = hk[2]-.012-k*.50; c.h[:, 1] = hk[1]+k*(.10-al*.20); c.gira('Hips', 'x', k*(24+al*26+dos*8)); c.gira('Spine', 'x', -1+k*(10+al*9+dos*4)); c.gira('Spine1', 'x', k*(9+al*8+dos*4)); c.gira('Spine2', 'x', 1+k*(7+al*6)); c.gira('Spine1', 'z', k*al*10); c.gira('RightShoulder', 'y', 9)
    for s, y, le in (('Left', -.10, 0.), ('Right', .22, 1.)): c.ik(s, 'pie', pil([PIE[s][0]+SG[s]*k*.05, PIE[s][1]+k*y, ZP+k*le*.075]), 1., polo=V([SG[s]*.45, -1., 0]), orienta=rot([1, 0, 0], np.radians(-k*le*48.))@p.R0[p.b(s+'Foot')])
    cabeza(c, 14+k*22-al*12+dos*(1-k)*18, 8*np.sin(t*1.3)*(1-dos), k*C(n, (0, 0.), (1.0, 14.), (2.4, -6.), (3.6, 14.), (4.4, 0.), (T_, 0.)), .95); cuello(c, 70); G, X = c.fk(); j = C(n, (0, 0.), (.05, 0.), (.35, 1.), (1.25, 1.), (1.7, .0), (3.15, 0.), (3.6, 1.), (4.25, 1.), (4.6, 0.), (T_, 0.)); J = j[:, None]; ab = sua((t-.1)/1.1)*(1-sua((t-3.6)/.7)); h = X[:, p.b('LeftHand')]; K = k[:, None]
    ro = X[:, p.b('LeftLeg')]+V([.02, -.02, .085]); h = h*(1-K)+ro*K; c.ik('Left', 'mano', h*(1-J)+(CANTO+pil([0*t, ab*.13, -.40*C(n, (0, 0.), (1., 0.), (2.8, 1.), (T_, 1.))]))*J, 1., polo=N(V([.35, 1., 0])*(1-J)+V([1., -.1, -.7])*J+V([.9, .3, .1])*K*(1-J))); c.mano('Left', N((V([0, -.1, -1.])*(1-K)+V([-.15, -.90, -.35])*K)*(1-J)+V([-.2, -.85, .45])*J), N((V([-.55, .8, 0])*(1-K)+V([0, .30, -.95])*K)*(1-J)+V([-.75, -.2, -.6])*J), flex=(-70, 60)); garra(c, 'Left', .25+j*.25, 7)
    w = C(n, (0, 0.), (.7, 0.), (1.45, 1.), (T_, 1.)); W = w[:, None]; h = X[:, p.b('RightHand')]; q = u+V([-.02, .13, .055]); c.ik('Right', 'mano', h*(1-W)+q*W, 1., polo=N(V([-.35, 1., 0])*(1-W)+V([-1., .3, .5])*W)); c.mano('Right', N(V([0, -.1, -1.])*(1-W)+V([.10, -.92, -.36])*W), N(V([.55, .8, 0])*(1-W)+V([.10, .35, -.93])*W), flex=(-70, 60)); garra(c, 'Right', .25+w*.30, 8)
    X = c.fk()[1]; e = np.linalg.norm(X[:, p.b('RightHand')]-q, axis=1)*w*(dos < .01); print('   al plato le faltan como mucho %.0f cm (en el segundo %.1f)' % (e.max()*100, e.argmax()/30.))
    P0 = p.H[p.b('Spine1')]+V([0, -.33, -.06]); s_ = C(n, (0, 0.), (4.85, 0.), (5.85, 1.), (T_, 1.))[:, None]; pl = DENTRO*(1-s_)+P0*s_; pl[:, 1] -= np.sin(s_[:, 0]*np.pi)*.10; return _manos_plato(c, pl, dos)
def mete():
    """agachada junto a la puerta: abre un palmo, alarga el brazo por la rendija, arrastra el plato hacia dentro, cierra y se levanta con él"""
    return _puerta(V([.215, -.93, .01]))
def saca():
    """lo mismo al revés: deja el plato vacío, abre y lo empuja hacia fuera"""
    return del_reves(_puerta(V([.27, -.86, .01])))
GOLPEA_T = (1.62, 2.34, 3.06, 3.78)
def golpea(n=159, golpes=GOLPEA_T):
    """tiene hambre: se deja caer de rodillas y golpea el suelo con la palma, cuatro veces, sin mirar dónde; luego levanta la cara y espera"""
    t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); k = C(n, (0, 0.), (.1, 0.), (1.05, 1.), (T_, 1.)); b = _agachada(c, k); pt = [(0, 0.), (1.05, 0.)]
    for x in golpes: pt += [(x-.26, 1.), (x-.13, 1.), (x, 0.), (x+.14, 0.)]
    al = C(n, *pt, (max(T_-.03, 1.1), 0.)); gp = 0*t+sum(np.exp(-((t-x)/.05)**2) for x in golpes); es = C(n, (0, 0.), (3.95, 0.), (4.15, 1.), (4.7, 1.), (5.25, 0.), (T_, 0.))*(len(golpes) > 0); c.gira('Hips', 'x', 4+b*12); c.gira('Spine', 'x', -1+b*(12-al*8+gp*3)); c.gira('Spine1', 'x', b*(12-al*9+gp*3)); c.gira('Spine2', 'x', 1+b*(8-al*7+gp*4)); c.gira('Spine1', 'z', b*(al*-9+4)); c.gira('RightShoulder', 'y', 9*(1-b)-b*al*14)
    cabeza(c, 14*(1-b)+b*(30-al*10+gp*9-es*34), b*(12-gp*7)*(1-es)+es*-16, b*es*18, .96); cuello(c, 66); G, X = c.fk(); B = b[:, None]; A = al[:, None]; h = X[:, p.b('RightHand')]; q = V([-.20, -.36, .035])*(1-A)+V([-.29, -.17, .98])*A
    c.ik('Right', 'mano', h*(1-B)+q*B, 1., polo=N(V([-.35, 1., 0])*(1-B)+V([-1., .55, .1])*B)); c.mano('Right', N(V([0, -.1, -1.])*(1-B)+(V([.10, -.99, .02])*(1-A)+V([.05, -.35, .93])*A)*B), N(V([.55, .8, 0])*(1-B)+(V([0, .02, -1.])*(1-A)+V([.10, -.93, -.30])*A)*B), flex=(-75, 60)); garra(c, 'Right', .25*(1-b)+b*.08, 10)
    h = X[:, p.b('LeftHand')]; q = V([.22, -.30, .04]); c.ik('Left', 'mano', h*(1-B)+q*B, 1., polo=N(V([.35, 1., 0])*(1-B)+V([1., .7, .1])*B)); c.mano('Left', N(V([0, -.1, -1.])*(1-B)+V([-.1, -.99, .02])*B), N(V([-.55, .8, 0])*(1-B)+V([0, .02, -1.])*B), flex=(-75, 60)); garra(c, 'Left', .25*(1-b)+b*.22, 9); return c
def golpea_alza():
    """se levanta del suelo (el principio de golpea, al revés y más despacio)"""
    return del_reves(golpea(48, ()))
# ================================================================================================= que no parezca una máquina (28 dic 2026)
def _tiesa(c, r=0., w=0., esp=(-3, -3, 2)):
    c.h[:, 0] += w*.018; c.h[:, 2] += r*.003-.004; recta(c, (esp[0]+r*.4, esp[1]+r*.7, esp[2]+r*.8), w*1.5); c.gira('Spine1', 'z', -7); c.gira('RightShoulder', 'y', 6); return c
def _gira_sitio(nom, a, b, sg):
    """girar en el sitio (CMU 69): los pasos son de una persona; el tiempo va a tirones y la cabeza llega antes"""
    from scipy.ndimage import gaussian_filter1d as gf
    hk = p.b('Hips'); f = lambda c: (lambda q: np.unwrap(np.arctan2(q[:, 0], -q[:, 1])))((c.fk()[0][:, hk]@p.R0[hk].T)@V([0, -1., 0])); c = p.captura(nom, a, b, 1., gira=0.); an = f(c); k = [p.b(s+q) for s in SG for q in ('Foot', 'ToeBase', 'Leg')]
    def sin(c, an): G, _ = c.fk(); R = rot([0, 0, 1.], -an); c.L[:, hk] = np.swapaxes(p.R0[hk][None], 1, 2)@R@G[:, hk]; c.h[:, :2] = p.H[hk][:2]; return c
    d = sin(c.copia(), gf(an, 11, mode='nearest')); X = d.fk()[1]; Y = X[:, k]-d.h[:, None]; m = 6; e, u, T = min(((np.abs(Y[u:u+m]-Y[u+T:u+T+m]).mean()+.35*abs(abs(an[u+T]-an[u])-np.pi/2), u, T) for T in range(26, 62) for u in range(0, len(d)-T-m)), key=lambda q: q[0]); w = (an[u+T]-an[u])/(T/30.); print('   GIRO', nom, T, 'rad/s %.2f' % w, 'error %.3f' % e)
    n = T; q = np.arange(n+m)/n; q = q-.75*np.sin(q*TAU*2)/(TAU*2)                       # se para y sigue de golpe, dos veces por trozo
    c = p.captura(nom, 0, 1, tiempos=a+u+q*T, gira=0.); sin(c, gf(f(c), 9, mode='nearest')); c = c.bucle(m); n = len(c); v = np.abs(np.cos(np.arange(n)/n*TAU*1.)); recta(c, (-3, -3, 2), sg*2); c.gira('Spine2', 'z', sg*(6+v*8)); cabeza(c, 20, sg*-24+v*8, sg*(30+v*14), .95); cuello(c, 62); crispado(c, 'Right', v*.6); cuelga_brazo(c, 'Left', .02, .04); return dentro(suelo(c), 12, 0)
def gira_izq(): return _gira_sitio('69_16', 30, 215, 1.)
def gira_der(): return _gira_sitio('69_18', 36, 200, -1.)
def balancea():
    """de pie, dormida por dentro: la barbilla en el pecho, el pelo colgando, y el cuerpo que se va de un lado a otro como un ahorcado"""
    n = 204; c = p.quieto(n); w = onda(n, 1); w2 = onda(n, 1, 1.35); r = onda(n, 3); c.h[:, 0] += w*.055; c.h[:, 1] += onda(n, 2, .5)*.014; c.h[:, 2] -= .008+np.abs(w)*.006; c.gira('Hips', 'y', w*-3.5); c.gira('Hips', 'z', w2*4); torcida(c, (3+r*.5, 6+r*.8, 9+r), 6, w2*5); c.gira('Spine2', 'z', w2*6)
    cabeza(c, 52+r*1.5, w2*16, w2*9, .95); cuello(c, 58); cuelga_brazo(c, 'Left', .0, .04, tiembla=.05); cuelga_brazo(c, 'Right', .0, .04, tiembla=.05); return pies(c, dx=.015, dy={'Left': -.02, 'Right': .03})
def ladea():
    """ladea la cabeza muy despacio mirándote; llega a donde se para una persona, y sigue; un chasquido más, y de golpe derecha"""
    n = 186; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); r = np.sin(t*TAU/2.9); a = C(n, (0, 18.), (.5, 18.), (3.1, 62.), (3.9, 66.), (T_, 66.))+brusco(n, (0, 0.), (4.15, 17.), (4.32, 12.), (4.45, 21.), (5.45, -52.), r=.05); s_ = C(n, (0, 0.), (.6, 0.), (3.2, 1.), (5.3, 1.), (5.5, .1), (T_, 0.))
    _tiesa(c, r, .3); c.gira('Spine1', 'y', s_*6); c.gira('Spine2', 'y', s_*9); c.gira('RightShoulder', 'y', -s_*9); cabeza(c, 12-s_*8, a, -3, .98); cuello(c, 88); g = brusco(n, (0, 0.), (4.15, 1.), (5.45, 0.), r=.06); crispado(c, 'Right', g*.8); cuelga_brazo(c, 'Left', .02, .03, curva=(.30, 7+g*7)); return dentro(pies(c, dx=-.01, dy={'Left': -.01, 'Right': .03}), 18, 0)
def manos():
    """se mira las manos como si no fueran suyas: las sube, las vuelve, prueba los dedos de uno en uno, y las deja caer"""
    n = 216; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); r = np.sin(t*TAU/3.); k = C(n, (0, 0.), (.3, 0.), (1.7, 1.), (5.7, 1.), (5.95, 0.), (T_, 0.)); gi = C(n, (0, 0.), (2.2, 0.), (3.0, 1.), (3.9, 1.), (4.6, 0.), (T_, 0.)); K, S = k[:, None], gi[:, None]; me = C(n, (0, 0.), (1.4, 0.), (2.1, 1.), (3.2, -1.), (4.6, 1.), (5.6, 0.), (T_, 0.))
    c.h[:, 2] -= .004; torcida(c, (-3+k*4, -3+k*7+r*.6, 2+k*7+r*.8), 3, me*3); c.gira('Spine2', 'z', me*5); cabeza(c, 20+k*24, 14-k*8+me*13, -3+me*13, .96); cuello(c, 60); G, X = c.fk(); f = X[:, p.b('Spine2')]
    for l, fa in (('Right', 0.), ('Left', .5)):
        z = SG[l]; tb = pil([np.sin(t*7.3+fa*9)*.003, 0*t, np.sin(t*9.1+fa*7)*.004]); q = (V([z*.23, -.05, .90]))*(1-K)+(f+V([z*.115, -.325, -.075])+tb)*K; q[:, 1] -= np.sin(k*np.pi)*.07; c.ik(l, 'mano', q, 1., polo=V([z*.35, 1., 0])*(1-K)+V([z*.75, .35, -.75])*K)
        c.mano(l, V([0, -.1, -1.])*(1-K)+V([-z*.12, -.38, .92])*K, V([-z*.55, .8, 0])*(1-K)+(V([0, .95, .25])*(1-S)+V([z*.25, -.92, -.25])*S)*K, flex=(-70, 60)); d = lambda i: .27*(1-k)+k*(.10+.62*np.exp(-((t-(2.0 if l == 'Right' else 3.9)-i*.24)/.13)**2)); c.dedos(l, {'Index': d(0), 'Middle': d(1), 'Ring': d(2), 'Pinky': d(3), 'Thumb': d(4)*.6}, 7+k*7)
    return dentro(pies(c, dx=-.01), 14, 0)
def arana():
    """se araña el brazo de arriba abajo, tres veces, cada vez más fuerte, sin dejar de mirarte"""
    n = 144; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); r = np.sin(t*TAU/2.4); k = C(n, (0, 0.), (.15, 0.), (.85, 1.), (3.75, 1.), (4.5, 0.), (T_, 0.)); K = k[:, None]; ba = C(n, (0, 0.), (.95, 0.), (1.45, 1.), (1.75, 0.), (2.15, 1.), (2.42, 0.), (2.70, 1.), (2.95, 0.), (3.2, 1.), (T_, 1.)); im = np.clip(np.gradient(ba)*30/2.5, 0, 1)
    c.h[:, 2] -= .004; torcida(c, (-3+k*3, -3+k*5+im*2, 2+k*5+im*2+r*.6), 3, k*-4); c.gira('Spine2', 'z', k*9-im*5); cabeza(c, 17+k*3-im*4, 16+k*12, -3-k*5, .96); cuello(c, 60); G, X = c.fk(); f = X[:, p.b('Spine2')]
    q = V([.23, -.05, .90])*(1-K)+(f+V([.13, -.27, -.13]))*K; c.ik('Left', 'mano', q, 1., polo=V([.35, 1., 0])*(1-K)+V([.95, .25, -.45])*K); c.mano('Left', V([0, -.05, -1.])*(1-K)+V([-.75, -.62, -.10])*K, V([-.55, .8, 0])*(1-K)+V([.05, -.15, .98])*K, flex=(-60, 50)); garra(c, 'Left', .28*(1-k)+k*(.16+im*.4), 8)
    G, X = c.fk(); co, mu = X[:, p.b('LeftForeArm')], X[:, p.b('LeftHand')]; e = N(mu-co); u = (.12+.80*ba)[:, None]; pt = co*(1-u)+mu*u+V([0, -.035, .055]); h = X[:, p.b('RightHand')]*0+V([-.22, -.06, .90]); at = pt-e*.0+V([-.085, -.02, .035]); c.ik('Right', 'mano', h*(1-K)+at*K, 1., polo=V([-.35, 1., 0])*(1-K)+V([-.9, .1, -.75])*K); c.mano('Right', V([0, -.1, -1.])*(1-K)+N(V([.92, -.10, -.25])+0*e)*K, V([.55, .8, 0])*(1-K)+V([.15, .35, -.92])*K, flex=(-70, 60)); garra(c, 'Right', .25*(1-k)+k*.42, 7+k*6); return dentro(pies(c, dx=-.01), 14, 0)
def convulsion():
    """algo se mueve dentro: tres sacudidas que la doblan por donde no se dobla nadie, y otra vez quieta"""
    n = 90; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); e = C(n, (0, 0.), (.12, 0.), (.25, 1.), (1.5, .85), (1.95, 0.), (T_, 0.)); A = brusco(n, (0, 0.), (.28, 1.), (.52, -.7), (.80, .9), (1.02, -.3), (1.22, 1.), (1.5, -.9), (1.85, 0.), r=.06); B2 = brusco(n, (0, 0.), (.36, -1.), (.66, .8), (.92, -.6), (1.30, .7), (1.62, 0.), r=.05); tb = np.sin(t*TAU*11)*e
    c.h[:, 0] += A*.035; c.h[:, 1] += B2*.03; c.h[:, 2] -= .004+e*.035; recta(c, (-3+B2*13, -3+B2*16+tb, 2-A*13+tb), A*9); c.gira('Spine1', 'z', B2*17); c.gira('Spine2', 'y', A*13); c.gira('LeftShoulder', 'y', -np.abs(A)*16); c.gira('RightShoulder', 'y', -np.abs(B2)*16); cabeza(c, 18-A*42+tb*3, 18+B2*40, -4+A*30, .92); cuello(c, 74); G, X = c.fk(); f = X[:, p.b('Spine2')]
    E_ = e[:, None]
    for l, u in (('Right', A), ('Left', B2)): z = SG[l]; q = V([z*.23, -.05, .90])*(1-E_)+(f+V([z*.27, -.10, -.20])+pil([z*u*.07, -np.abs(u)*.14, u*.10+tb*.006]))*E_; c.ik(l, 'mano', q, 1., polo=V([z*.35, 1., 0])*(1-E_)+V([z*.9, .7, .1])*E_); c.mano(l, V([0, -.1, -1.])*(1-E_)+V([-z*.35, -.60, .2])*E_, V([-z*.55, .8, 0])*(1-E_)+V([-z*.4, .4, -.85])*E_, flex=(-65, 55)); garra(c, l, .27*(1-e)+e*(.18+.25*np.abs(u)), 7+e*10)
    return dentro(pies(c, dx=.0), 16, 0)
def frente():
    """contra una puerta cerrada (a 50 cm): las palmas y luego la frente en la madera; resbala despacio hacia abajo, y la aparta para escuchar"""
    n = 240; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); r = np.sin(t*TAU/3.4); k = C(n, (0, 0.), (.3, 0.), (1.6, 1.), (6.1, 1.), (7.3, 0.), (T_, 0.)); K = k[:, None]; fr = C(n, (0, 0.), (1.3, 0.), (2.3, 1.), (4.8, 1.), (5.4, 0.), (T_, 0.)); ba = C(n, (0, 0.), (2.4, 0.), (4.9, 1.), (T_, 1.)); y0 = -.485
    c.h[:, 1] += -k*.05-fr*.055; c.h[:, 2] -= .004+fr*.014; torcida(c, (-3+k*7+fr*3, -3+k*8+fr*4+r*.5, 2+k*5+fr*4+r*.7), 3, C(n, (0, 0.), (5.2, 0.), (5.9, 6.), (T_, 0.))); cabeza(c, 14+fr*17, 14-k*14+C(n, (0, 0.), (5.0, 0.), (5.7, 22.), (6.4, 18.), (T_, 0.)), -3+C(n, (0, 0.), (2.3, 0.), (3.2, 7.), (4.3, -7.), (4.9, 0.), (5.7, 24.), (6.5, 20.), (7.5, 0.), (T_, 0.)), .96); cuello(c, 60)
    for l, d in (('Left', 0.), ('Right', .22)):
        z = SG[l]; m = C(n, (0, 0.), (.4+d, 0.), (1.2+d, 1.), (6.0+d, 1.), (7.0+d, 0.), (T_, 0.))[:, None]; q = V([z*.23, -.05, .90])*(1-m)+pil([z*(.20+ba*.02), y0+.045+0*t, 1.36-ba*(.17+d*.4)])*m; q[:, 1] += np.sin(m[:, 0]*np.pi)*.09; c.ik(l, 'mano', q, 1., polo=V([z*.35, 1., 0])*(1-m)+V([z*.9, .35, -.7])*m); c.mano(l, V([0, -.08, -1.])*(1-m)+V([-z*.08, -.03, 1.])*m, V([-z*.55, .8, 0])*(1-m)+V([0, -1., -.03])*m, flex=(-78, 45)); garra(c, l, .28*(1-m[:, 0])+.04*m[:, 0], 7+m[:, 0]*6)
    X = c.fk()[1]; print('   frente: la cabeza, a %.0f cm de la puerta en lo más cerca' % ((X[:, p.b('Head')][:, 1].min()-y0)*100)); return pies(c, dx=-.01, dy={'Left': -.03, 'Right': .06})
def a_medias():
    """se queda clavada con un pie en el aire, a mitad de un paso; la cabeza cambia de lado a tirones, sin dejar de mirarte; y lo baja sin ruido"""
    n = 156; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); a = C(n, (0, 0.), (.38, 1.), (3.7, 1.), (4.6, 0.), (T_, 0.)); g = brusco(n, (0, 0.), (1.35, 7.), (1.52, 4.), (1.75, 13.), (2.05, 17.), (4.3, 0.), r=.10); tb = np.sin(t*TAU*2.1)*.4+np.sin(t*TAU*3.7)*.25; s_ = a*tb; hk = p.H[p.b('Hips')]
    c.h[:, 0] += -a*.055+s_*.006; c.h[:, 1] += a*.02; c.h[:, 2] -= .006+a*.006; recta(c, (-3, -3+a*2, 2+a*2+s_), -a*4+s_*1.4); c.gira('Spine2', 'z', g*.14); cabeza(c, 17-g*.6, 17-g*2.5, -3+g, .97); cuello(c, 72)
    c.ik('Right', 'pie', V([PIE['Right'][0], PIE['Right'][1]+.03, ZP]), 1., polo=[-.25, -1., 0]); q = pil([PIE['Left'][0]-a*.01+s_*.006, PIE['Left'][1]-a*.22, ZP+a*.17+s_*.005]); R = rot([1., 0, 0], np.radians(a*24)); c.ik('Left', 'pie', q, 1., polo=[.15, -1., .1], orienta=R@p.R0[p.b('LeftFoot')]); crispado(c, 'Right', a*.5); cuelga_brazo(c, 'Left', .06*a, .05); return c
def presenta():
    """la de enseñar el cuerpo: quieta, sonríe y ladea la cabeza, tic, y se echa encima"""
    return quieta().une(ataca(), 6)
REVES = ['aterriza', 'golpea_alza', 'saca']      # la tela se calcula desde el final (de pie, bien puesta) hacia atrás
def del_reves(c): return Clip(p, c.L[::-1].copy(), c.h[::-1].copy())
ANIMS = dict(gira_izq=gira_izq, gira_der=gira_der, balancea=balancea, ladea=ladea, manos=manos, arana=arana, convulsion=convulsion, frente=frente, a_medias=a_medias, lleva=lleva, come_pone=come_pone, mete=mete, saca=saca, golpea=golpea, golpea_alza=golpea_alza, come_baja=come_baja, come=come, pared=pared, huele=huele, abraza=abraza, abrazada=abrazada, quieta=quieta, anda=anda, corre=corre, gira_cabeza=gira_cabeza, techo=techo, se_tapa=se_tapa, tapada=tapada, alcanza=alcanza, ataca=ataca, arde=arde, cae=cae, calma=calma, mece=mece, viene=viene, sube=sube, techo_quieta=techo_quieta, trepa=trepa, aterriza=aterriza, atrapa=atrapa, borde_luz=borde_luz, golpe=golpe, clavada=clavada, busca=busca, asoma=asoma, baja=baja, voltea=voltea, sale=sale, quieta2=quieta2, derriba=derriba, retrocede=retrocede, vacia=vacia); LAZO = 'gira_izq gira_der balancea lleva come pared abrazada baja quieta2 quieta anda viene corre sube techo techo_quieta trepa tapada borde_luz clavada arde calma mece'.split(); G_ = {k: (0, 7., -4.5) for k in ('techo', 'techo_quieta', 'trepa')}; G_['baja'] = (0, 6., -6.5); SU_ = {'baja': -9.}; solo = [a[5:].split(',') for a in sys.argv if a.startswith('solo=')]
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
def tela_(n):
    c = ANIMS[n](); g = G_.get(n, (0, 0, -9.8))
    if n == 'sale':      # la falda acaba como la lleva «aterriza» en el segundo 1: se mezcla la dirección de cada tramo, no el giro
        c = falda(c, False, (0, 4., -8.6)); a = tela_('aterriza'); u = np.arange(len(c))/30.; k = sua((u-4.95)/1.3)[:, None]; e = Clip(p, a.L[30:31], a.h[30:31]); Ge, Xe = e.fk()
        for q in range(NF):
            X0 = [p.b(f'falda_{q}_{b+1}') for b in range(NB)]; G, X = c.fk(); D = []
            for b, i in enumerate(X0): l = p.T[i]-p.H[i]; f = lambda g: np.einsum('fij,j->fi', g[:, i]@p.R0[i].T, l); D.append((N(f(G)*(1-k)+f(Ge)*k+1e-6), l, i))
            for d, l, i in D: G, _ = c.fk(); g = G[:, i]; c.pon(i, mezcla(entre(np.einsum('fij,j->fi', g@p.R0[i].T, l), d)@g, np.broadcast_to(Ge[0, i], g.shape), k[:, 0]**2), G)
        return c
    return del_reves(falda(del_reves(c))) if n in REVES else falda(c, n in LAZO, g, SU_.get(n, .012))
for n in ANIMS:
    if not solo or n in solo[0]:
        c = tela_(n)
        p.escribe(n, c); print('anim', n, len(c))
bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2]); print('ANIMAR OK')
