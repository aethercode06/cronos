"""Damian: animaciones. python3 animar.py <montado.blend> <salida.blend> [solo=a,b]
El cuerpo, de capturas de movimiento con hacha (rama damian-3d, sacadas a /tmp/da/mx con saca.py); peso, respiración, cabeza, agarre
y motosierra, a mano; abrigo y delantal, tela que choca con las piernas (tela_abierta.c). Sin avance: lo mueve el juego."""
import sys, os; AQ = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, AQ+'/../mueve')
import numpy as np, bpy, ctypes, subprocess
from mueve import *
import mueve
bpy.ops.wm.open_mainfile(filepath=sys.argv[1]); rig = bpy.data.objects['Damian']; p = Personaje(rig); TI = np.load(sys.argv[1].replace('.blend', '_tiras.npz'))
V = np.array; TAU = 2*np.pi; SG = {'Left': 1., 'Right': -1.}; PIE = {s: p.H[p.b(s+'Foot')].copy() for s in SG}; ZP = PIE['Left'][2]; MX = os.environ.get('MX', AQ+'/datos/mx')
sua = lambda u: (lambda q: q*q*(3-2*q))(np.clip(u, 0, 1))
def C(n, *q): return cur(list(q), n)
def onda(n, k, f=0., a=1.): return a*np.sin(np.arange(n)/n*TAU*k+f)
def mx(nom, vel=1., a=0, b=None):
    """captura con el esqueleto de Mixamo en T: el giro de cada hueso, pasado a este cuerpo"""
    d = np.load(f'{MX}/{nom}.npz', allow_pickle=True); nn = [x.replace('mixamorig:', '') for x in d['n']]; ix = {q: k for k, q in enumerate(nn)}; G = d['G']; R = ort(G[..., :3, :3]); R0 = ort(d['rest'][:, :3, :3]); b = len(G)-1 if b is None else b
    t = np.arange(a, b+1e-6, vel); i = np.minimum(t.astype(int), len(G)-2); u = t-i; Rs = mezcla(R[i], R[i+1], np.repeat(u[:, None], len(nn), 1)); D = Rs@np.swapaxes(R0, 1, 2)[None]; X = G[..., :3, 3]; hi = ix['Hips']; h = X[i, hi]*(1-u)[:, None]+X[i+1, hi]*u[:, None]; h0 = d['rest'][hi, :3, 3]; e = (p.cad-ZP)/(h0[2]-d['rest'][ix['LeftFoot'], 2, 3])
    F = len(t); G2 = np.broadcast_to(p.R0, (F, len(p.n), 3, 3)).copy(); hecho = {}
    for q in list(MAPA):
        k = p.b(q)
        if k < 0 or q not in ix: continue
        Al = np.eye(3)
        if q.endswith(('Arm', 'Hand')):
            z = 1. if q.startswith('Left') else -1.; s = q[:4 if z > 0 else 5]; fin = p.H[p.b(s+'HandMiddle1')] if q.endswith('Hand') else p.H[p.b(s+('ForeArm' if q.endswith(s+'Arm') else 'Hand'))]; Al = entre(fin-p.H[k], [z, 0, 0])[0]
        hecho[k] = D[:, ix[q]]@(Al@p.R0[k])
    for k in p.orden:
        if k in hecho: G2[:, k] = hecho[k]
        elif p.pa[k] >= 0: G2[:, k] = G2[:, p.pa[k]]@(p.R0[p.pa[k]].T@p.R0[k])
    hh = p.H[p.b('Hips')]+(h-h0)*e; return Clip(p, p._local(G2), hh)
def suelo(c, m=0., piso=True):
    """los pies pisan: sube o baja la cadera lo justo (y nunca los hunde)"""
    G, X = c.fk(); z = np.minimum(*[np.minimum(X[:, p.b(s+'ToeBase')][:, 2]-p.H[p.b(s+'ToeBase')][2], X[:, p.b(s+'Foot')][:, 2]-ZP) for s in SG]); k = np.ones(5)/5; zz = np.convolve(np.pad(z, 2, 'edge'), k, 'valid') if piso else np.minimum(z, 0); c.h[:, 2] -= zz-m; return c
def cierra(c, m=5): return c.bucle(m)
def zancada(c):
    """metros por segundo a los que hay que moverlo para que el pie apoyado no patine"""
    G, X = c.fk(); v = []
    for s in SG: q = X[:, p.b(s+'ToeBase')]; d = np.gradient(q[:, 1])*30; m = q[:, 2] < q[:, 2].min()+.03; v.append(d[m])
    c.vel = float(np.median(np.concatenate(v))); return c
def cabeza(c, asiente, ladea, gira, k=1., reparto=(('Neck', .5), ('Head', 1.))):
    n = len(c); f = lambda a: np.radians(np.broadcast_to(np.asarray(a, float), (n,))); D = rot([0, 0, 1], f(gira))@rot([1, 0, 0], f(asiente))@rot([0, -1, 0], f(ladea)); G, _ = c.fk(); pe = G[:, p.b('Spine2')]@p.R0[p.b('Spine2')].T
    for h, q in reparto: i = p.b(h); c.pon(i, mezcla(G[:, i], mezcla(pe, D, np.full(n, q))@p.R0[i], np.broadcast_to(np.asarray(k, float), (n,))))
    return c
def respira(c, veces, fuerza=1.):
    """pecho grande que sube y baja, los hombros con él"""
    n = len(c); r = onda(n, veces)*fuerza; c.gira('Spine1', 'x', -1.3*r); c.gira('Spine2', 'x', -2.0*r); c.gira('Neck', 'x', 1.6*r)
    for s in SG: c.gira(s+'Shoulder', 'y', SG[s]*-2.6*r); c.gira(s+'Arm', 'y', SG[s]*1.6*r)
    return c
PUNO = {'Index': .92, 'Middle': .97, 'Ring': .99, 'Pinky': 1.0}
def puno(c, s, k=1., pul=.75): return c.dedos(s, {d: v*k for d, v in PUNO.items()} | {'Thumb': pul*k}, 0)
def suelta(c, s, f=.32, fase=0.): n = len(c); return c.dedos(s, {'Index': f*.75+onda(n, 1, fase, .02), 'Middle': f, 'Ring': f*1.15, 'Pinky': f*1.25, 'Thumb': f*.8}, 4)
def fr_arma(s):
    """marco de agarre en reposo: centro respecto a la muñeca, eje (meñique → índice) y frente (nudillos)"""
    k, h = p.b('arma_'+s), p.b(s+'Hand'); R = p.R0[k]; return p.H[k]-p.H[h], R[:, 1], R[:, 2]
def agarra(c, s, pos, eje, frente=None, k=1., polo=None):
    """lleva el puño a un mango: centro en pos, el eje del puño a lo largo de eje; frente = hacia dónde miran los nudillos (si no, lo más natural)"""
    n = len(c); o, ax, lar = fr_arma(s); pos = np.broadcast_to(pos, (n, 3)); eje = N(np.broadcast_to(eje, (n, 3))); h, fa = p.b(s+'Hand'), p.b(s+'ForeArm'); A = np.stack([ax, lar, np.cross(ax, lar)], -1)
    for it in range(3):
        G, X = c.fk(); d = N(X[:, h]-X[:, fa]) if frente is None else np.broadcast_to(frente, (n, 3)); l = N(d-eje*(d*eje).sum(1, keepdims=True)); R = np.stack([eje, l, np.cross(eje, l)], -1)@A.T; c.ik(s, 'mano', pos-np.einsum('fij,j->fi', R, o), k, polo=polo, orienta=R@p.R0[h])
    return c
def donde(c, s):
    """centro, eje y frente del puño en cada fotograma"""
    G, X = c.fk(); i = p.b('arma_'+s); return X[:, i], G[:, i][..., 1], G[:, i][..., 2]
# ================================================================================================= abrigo y delantal
SO = '/tmp/da/tela_abierta.so'
if not os.path.exists(SO) or os.path.getmtime(SO) < os.path.getmtime(AQ+'/tela_abierta.c'): subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-shared', '-fPIC', AQ+'/tela_abierta.c', '-o', SO, '-lm'], check=True)
tela = ctypes.CDLL(SO).tela; SR = 3
def pano(c, pref, SC, lazo, gordo, g=(0, 0, -9.8)):
    from scipy.interpolate import CubicSpline
    NF = sum(1 for x in p.n if x.startswith(pref+'_') and x.endswith('_1')); NB = sum(1 for x in p.n if x.startswith(pref+'_0_')); J = np.array([[p.H[p.b(f'{pref}_{k}_{i+1}')] for i in range(NB)]+[p.T[p.b(f'{pref}_{k}_{NB}')]] for k in range(NF)]); nc = (NF-1)*SC+1; nr = NB*SR+1
    A = CubicSpline(np.arange(NF), J)(np.arange(nc)/SC); u = np.arange(nr)/SR; i = np.minimum(u.astype(int), NB-1); f = (u-i)[None, :, None]; rep = (A[:, i]*(1-f)+A[:, i+1]*f).transpose(1, 0, 2); n = len(c); vu = int(np.ceil(100/n))+1 if lazo else 1; m = 40; e = sua(np.linspace(0, 1, m)); a = p.quieto(m); z = Clip(p, np.repeat(c.L[:1], m, 0), np.repeat(c.h[:1], m, 0)); pre = a.funde(z, e); T = Clip(p, np.concatenate([a.L[:8], pre.L, z.L[:24]]+[c.L]*vu), np.concatenate([a.h[:8], pre.h, z.h[:24]]+[c.h]*vu)); N_ = len(T)
    if getattr(c, 'viaje', None) is not None: T.h[-n:, 1] += c.viaje
    G, X = T.fk(); hk = p.b('Hips'); B = G[:, hk]@p.R0[hk].T; anc = X[:, hk][:, None, None]+np.einsum('fij,rcj->frci', B, rep[:2]-p.H[hk]); caps = []
    def cap(a, b, ra, rb): caps.append(np.concatenate([X[:, p.b(a)], np.full((N_, 1), ra+gordo), X[:, p.b(b)], np.full((N_, 1), rb+gordo)], 1))
    pb = lambda q: X[:, hk]+np.einsum('fij,j->fi', B, V(q)-p.H[hk]); zt = J[0, 0, 2]; zj = p.H[p.b('LeftUpLeg')][2]
    for a, ra, b, rb in (((.06, -.03, zt), .125, (.07, -.03, zj-.03), .13), ((-.06, -.03, zt), .125, (-.07, -.03, zj-.03), .13), ((.08, .03, zt), .10, (.08, .035, zj-.05), .105), ((-.08, .03, zt), .10, (-.08, .035, zj-.05), .105)): caps.append(np.concatenate([pb(a), np.full((N_, 1), ra+gordo), pb(b), np.full((N_, 1), rb+gordo)], 1))
    for s in SG: cap(s+'UpLeg', s+'Leg', .118, .100); cap(s+'Leg', s+'Foot', .098, .080); cap(s+'Foot', s+'ToeBase', .060, .05)
    for s in SG: k_, u_, f_ = (X[:, p.b(s+q)] for q in ('Leg', 'UpLeg', 'Foot')); d_ = (k_-(u_+f_)/2); L_ = np.linalg.norm(d_, axis=1, keepdims=True); o_ = k_+d_/np.maximum(L_, 1e-3)*np.clip(L_*.35, 0, .035); caps.append(np.concatenate([o_*.8+u_*.2, np.full((N_, 1), .112+gordo), o_*.8+f_*.2, np.full((N_, 1), .100+gordo)], 1))
    cp = np.stack(caps, 1); q = lambda x: np.ascontiguousarray(x, np.float32); sal = np.zeros((N_, nr, nc, 3), np.float32); F = ctypes.POINTER(ctypes.c_float); a_, c_, r_, g_ = q(anc), q(cp), q(rep), q(g); ptr = lambda x: x.ctypes.data_as(F); tela(N_, nr, nc, cp.shape[1], ptr(a_), ptr(c_), ptr(r_), ptr(g_), ctypes.c_float(.02), 1, 0, ptr(sal), 1); Y = sal[-n:].astype(float)
    if lazo: w = min(10, n//2); k = np.linspace(0, 1, w+1)[1:, None, None, None]; Y[-w:] = Y[-w:]*(1-k)+sal[-n-w:-n]*k; ex = np.concatenate([Y[-1:], Y, Y[:1]])
    else: ex = np.concatenate([Y[:1], Y, Y[-1:]])
    k = .10 if n < 30 else .2; Y = ex[:-2]*k+ex[1:-1]*(1-2*k)+ex[2:]*k; marco = lambda d, t: (lambda d, t: np.stack([d, t, np.cross(d, t)], -1))(N(d), N(t-N(d)*(t*N(d)).sum(-1, keepdims=True))); vj = getattr(c, 'viaje', None); G, X = c.fk(); Bh = G[:, hk]@p.R0[hk].T
    if vj is not None: Y[..., 1] -= vj[:, None, None]
    for k in range(NF):
        j = k*SC; j0, j1 = max(j-1, 0), min(j+1, nc-1); X0 = X[:, hk]+np.einsum('fij,j->fi', Bh, J[k, 0]-p.H[hk]); Bp = Bh
        for b in range(NB): l0, l1 = b*SR, (b+1)*SR; tg = lambda Z: (Z[..., l0:l1+1, j1, :]-Z[..., l0:l1+1, j0, :]).mean(-2); d0 = J[k, b+1]-J[k, b]; i = p.b(f'{pref}_{k}_{b+1}'); M0 = marco(d0[None], tg(rep)[None])[0]; d = Y[:, l1, j]-X0; Bn = marco(d, tg(Y))@M0.T; c.L[:, i] = p.R0[i].T@np.swapaxes(Bp, 1, 2)@Bn@p.R0[i]; X0 = X0+N(d)*np.linalg.norm(d0); Bp = Bn
    return c
def ropa(c, lazo): pano(c, 'delan', 5, lazo, .0); return pano(c, 'falda', 3, lazo, .022)
# ================================================================================================= de pie
def postura(n, dx=.02, dy=(.06, -.07)):
    """plantado: los pies separados, el peso en una pierna, la cabeza algo hundida entre los hombros"""
    c = p.quieto(n); c.gira('Hips', 'x', 2); c.gira('Spine', 'x', 3); c.gira('Spine1', 'x', 5); c.gira('Spine2', 'x', 6); c.h[:, 2] -= .022
    for s, y in zip(SG, dy): c.ik(s, 'pie', V([PIE[s][0]+SG[s]*dx, PIE[s][1]+y, ZP]), 1., polo=V([SG[s]*.45, -1., 0])); c.gira(s+'Foot', [0, 0, 1.], SG[s]*8)
    return c
def brazo(c, s, lado, ade, dob=.09, giro=(-.75, .35, 0), atras=-.10):
    """brazo que cuelga pesado: lado y adelante, en metros, de la mano respecto al hombro"""
    G, X = c.fk(); H_ = X[:, p.b(s+'Arm')]; n = len(c); L = np.linalg.norm(p.H[p.b(s+'ForeArm')]-p.H[p.b(s+'Arm')])+np.linalg.norm(p.H[p.b(s+'Hand')]-p.H[p.b(s+'ForeArm')]); z = SG[s]; q = np.stack(np.broadcast_arrays(z*np.asarray(lado, float), np.asarray(ade, float), -np.sqrt(np.maximum(.05, (L*(1-dob*.35))**2-np.asarray(lado, float)**2-np.asarray(ade, float)**2))), -1); q = np.broadcast_to(q, (n, 3))
    c.ik(s, 'mano', H_+q, 1., polo=[z*.55, 1., 0]); c.mano(s, q*V([.6, 1, 1])+V([0, atras, 0]), V(giro)*[z, 1, 1], desv=(-10, 30)); return c
def quieto():
    """respira hondo; ladea la cabeza como un perro que oye algo; aprieta el mango"""
    n = 210; t = np.arange(n)/30.; c = postura(n); w = onda(n, 1, .7); c.h[:, 0] += .018*w; c.gira('Spine', 'y', w*1.0); respira(c, 3); l = C(n, (0, 0.), (2.4, 0.), (2.75, 1.), (4.5, 1.), (5.0, 0.), (7., 0.)); gi = C(n, (0, 0.), (2.3, 0.), (2.6, -24.), (4.4, -20.), (5.3, 10.), (6.3, 0.), (7., 0.))
    c.gira('Spine2', 'z', gi*.18); cabeza(c, 11-l*3+onda(n, 3, 1)*.8, l*17+w*1.5, gi, .96)
    for s in SG: c.ik(s, 'pie', V([PIE[s][0]+SG[s]*.02, PIE[s][1]+(.06 if s == 'Left' else -.07), ZP]), 1., polo=V([SG[s]*.45, -1., 0]))
    brazo(c, 'Left', .17+.008*w, -.03+onda(n, 3, .4)*.004); brazo(c, 'Right', .20+.006*w, -.05+onda(n, 3, .2)*.004, giro=(-.95, .05, 0), atras=.30); suelta(c, 'Left', .38); return puno(c, 'Right', .97+.03*C(n, (0, 0.), (3.0, 0.), (3.3, 1.), (4.2, 1.), (4.6, 0.), (7., 0.)))
def anda():
    """pesado, sin prisa: sabe que no te vas a ir"""
    c = mx('caminar', .86); c.gira('Spine', 'x', -4); c.gira('Spine1', 'x', -2); c = cierra(c, 4); c = suelo(c); zancada(c); suelta(c, 'Left', .40); puno(c, 'Right'); return cabeza(c, 10, onda(len(c), 1, .4)*3, 0, .80)
def corre():
    c = mx('correr', 1.); c.gira('Spine', 'x', -9); c.gira('Spine1', 'x', -7); c.gira('Hips', 'x', -4); c = cierra(c, 3); c = suelo(c, 0., False); zancada(c); suelta(c, 'Left', .62); puno(c, 'Right'); return cabeza(c, 12, 0, 0, .85)
def mano_baja(c, s='Right'):
    """el arma, hacia delante y hacia abajo, como cuelga de verdad de un brazo suelto (y no metida en el abrigo)"""
    G, X = c.fk(); i = p.b('Spine2'); B = G[:, i]@p.R0[i].T; f = N(B@V([0, -1., 0])*[1, 1, 0]); l = np.stack([-f[:, 1], f[:, 0], 0*f[:, 0]], 1); z = SG[s]; c.mano(s, -f*.34+V([0, 0, -.94]), -z*l*.95+f*-.05, desv=(-10, 30)); return c
def busca(): c = mx('buscar', 1.); c = cierra(c, 6); respira(c, 3, .8); suelo(c); mano_baja(c); suelta(c, 'Left', .4); return puno(c, 'Right')
def golpe(): c = mx('golpe_1mano', 1.); suelo(c); suelta(c, 'Left', .45); return puno(c, 'Right', 1.03)
MANGO2 = -.25
def golpe_2():
    """las dos manos en el mango: por encima de la cabeza y abajo con todo el peso"""
    c = mx('golpe_2manos', 1.); suelo(c); puno(c, 'Right', 1.03); puno(c, 'Left', 1.03); P, E, F = donde(c, 'Right'); return agarra(c, 'Left', P+E*MANGO2, E)
def dolor(): c = mx('golpeado1', 1.1); suelo(c); suelta(c, 'Left', .6); return puno(c, 'Right')
# ================================================================================================= motosierra
# medidas del modelo (armas.py deja el origen en el asa de atrás, +Z a lo largo de la espada, −Y hacia abajo): el asa de delante
SI_D = V([.265, .215]); SI_L = .02          # (a lo largo de la espada, hacia arriba) y hacia su izquierda
def sierra(c, pos, d, arriba=(0, 0, 1.), tiembla=1.):
    """coge la motosierra: pos = mano derecha, d = hacia dónde apunta la espada; la izquierda, en el asa de delante"""
    n = len(c); t = np.arange(n); tb = np.stack([np.sin(t*2.6), np.sin(t*2.1+1), np.sin(t*2.9+2)], 1)*.0022*np.asarray(tiembla, float).reshape(-1, 1); d = N(np.broadcast_to(d, (n, 3))+tb*2); u = np.broadcast_to(V(arriba, float), (n, 3)); u = N(u-d*(u*d).sum(1, keepdims=True)); iz = np.cross(u, d); pos = np.broadcast_to(pos, (n, 3))+tb
    agarra(c, 'Right', pos, d, -u, polo=[-.8, .8, -.1]); P, E, F = donde(c, 'Right'); u = -F; iz = np.cross(u, E); agarra(c, 'Left', P+E*SI_D[0]+u*SI_D[1]+iz*SI_L, -iz, E, polo=[.9, .3, -.35]); puno(c, 'Right', .98); return puno(c, 'Left', .95)
def pecho(c, q):
    """un punto que va con el pecho (metros respecto a Spine2, en su marco)"""
    G, X = c.fk(); i = p.b('Spine2'); B = G[:, i]@p.R0[i].T; return X[:, i]+np.einsum('fij,...j->fi', B, V(q)), B
def sierra_quieto():
    n = 150; c = postura(n, .03, (-.10, .08)); w = onda(n, 1, .5); c.h[:, 0] += .012*w; respira(c, 2); c.gira('Spine1', 'z', 8); cabeza(c, 12+onda(n, 2, 1), 7+w*2, 0, .96)
    for s in SG: c.ik(s, 'pie', V([PIE[s][0]+SG[s]*.03, PIE[s][1]+(-.10 if s == 'Left' else .08), ZP]), 1., polo=V([SG[s]*.45, -1., 0]))
    P, B = pecho(c, (-.17, -.27, -.31)); return sierra(c, P, V([.30, -.93, .10])+w[:, None]*V([.03, 0, .02]))
def con_sierra(c, av=(-.17, -.27, -.30), d=(.30, -.92, .16)):
    P, B = pecho(c, av); D = np.einsum('fij,j->fi', mezcla(B, np.broadcast_to(np.eye(3), B.shape), np.full(len(c), .6)), V(d)); return sierra(c, P, D)
def sierra_anda(): c = anda(); return con_sierra(c)
def sierra_corre(): c = corre(); c.gira('Spine', 'x', -6); return con_sierra(c, (-.18, -.26, -.24), (.26, -.90, .34))
def sierra_corta():
    """la levanta hacia un lado y barre de derecha a izquierda; al final empuja la espada hacia delante"""
    n = 66; t = np.arange(n)/30.; c = postura(n, .05, (-.20, .14)); g = C(n, (0, 6.), (.50, -34.), (.62, -36.), (.95, 34.), (1.15, 38.), (1.45, 10.), (2.2, 6.)); a = C(n, (0, 0.), (.5, -5.), (.95, 15.), (1.45, 19.), (1.75, 14.), (2.2, 0.)); c.h[:, 1] += C(n, (0, 0.), (.5, .05), (1.0, -.13), (1.45, -.20), (1.8, -.15), (2.2, 0.)); c.h[:, 2] -= C(n, (0, 0.), (.5, .0), (1.0, .07), (1.45, .08), (2.2, 0.))
    c.gira('Hips', [0, 0, 1.], g*.25)
    for h, k in (('Spine', .2), ('Spine1', .3), ('Spine2', .3)): c.gira(h, [0, 0, 1.], g*k); c.gira(h, 'x', a*k)
    cabeza(c, 14, C(n, (0, 5.), (.5, 12.), (1., -8.), (2.2, 5.)), g*.12, .95)
    for s in SG: c.ik(s, 'pie', V([PIE[s][0]+SG[s]*.05, PIE[s][1]+(-.20 if s == 'Left' else .14), ZP]), 1., polo=V([SG[s]*.45, -1., 0]))
    q = C(n, (0, V([-.17, -.27, -.31])), (.5, V([-.27, -.17, -.05])), (.62, V([-.27, -.18, -.04])), (.95, V([-.05, -.38, -.18])), (1.45, V([-.06, -.47, -.19])), (2.2, V([-.17, -.27, -.31]))); d = C(n, (0, V([.30, -.93, .10])), (.5, V([-.38, -.55, .74])), (.62, V([-.42, -.55, .72])), (.95, V([.40, -.90, -.02])), (1.45, V([.10, -.99, -.05])), (2.2, V([.30, -.93, .10])))
    G, X = c.fk(); i = p.b('Spine2'); B = G[:, i]@p.R0[i].T; P = X[:, i]+np.einsum('fij,fj->fi', B, q); return sierra(c, P, N(d)@np.eye(3), tiembla=C(n, (0, 1.), (.6, 1.), (.9, 3.), (1.5, 3.), (2.2, 1.)))
TODAS = {'quieto': (quieto, 1), 'anda': (anda, 1), 'corre': (corre, 1), 'busca': (busca, 1), 'golpe': (golpe, 0), 'golpe_2': (golpe_2, 0), 'dolor': (dolor, 0), 'sierra_quieto': (sierra_quieto, 1), 'sierra_anda': (sierra_anda, 1), 'sierra_corre': (sierra_corre, 1), 'sierra_corta': (sierra_corta, 0)}
if __name__ == '__main__':
    solo = [a[5:].split(',') for a in sys.argv if a.startswith('solo=')]; solo = solo[0] if solo else list(TODAS)
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    for k in solo:
        f, lz = TODAS[k]; c = f(); v = getattr(c, 'vel', 0.); c = ropa(c, bool(lz)); ac = p.escribe(k, c); print('ANIM', k, len(c), 'fotogramas', f'{v:.2f} m/s', flush=True)
    bpy.context.scene.render.fps = 30; bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2]); print('ANIMAR OK')
