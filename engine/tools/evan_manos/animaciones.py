"""Los movimientos de los brazos de Evan, vistos desde sus ojos (30 por segundo). todas(e, AG) → {nombre: función} y cada función devuelve
(L, objetos, info). Todo se piensa en la cámara: x derecha, y arriba, z hacia atrás; giros: pitch (+ sube la punta), yaw (+ a la izquierda), roll (+ a la izquierda)."""
import numpy as np
from evan import V, N, rv, g2, OJOS, cur, ort
from posturas import ABIERTA
K = np.stack([V([-1., 0, 0]), V([0, 0, 1.]), V([0, 1., 0])], 1)          # ejes de la cámara en el cuerpo
PUÑO = dict(Index=(52, 0, 74, 38), Middle=(58, 0, 78, 40), Ring=(62, 0, 78, 40), Pinky=(66, 0, 74, 38), Thumb=(34, -4, 10, 38, 48))
TAU = 2*np.pi
ang = lambda d: V([v for k in ('Index', 'Middle', 'Ring', 'Pinky', 'Thumb') for v in d[k]], float)
def onda(n, arm, sem):
    """ruido suave que cierra el ciclo: arm = [(armónico, peso), …]"""
    rs = np.random.RandomState(sem); t = np.arange(n)/n; return sum(p*np.sin(TAU*(k*t+rs.rand())) for k, p in arm)
def pulso(n, s, d, fps=30.):      # sube y baja suave alrededor del segundo s
    t = np.arange(n)/fps; return np.exp(-((t-s)/d)**2)
def giro(pitch, yaw, roll):
    z = np.zeros(np.broadcast(pitch, yaw, roll).shape); p, y, r = (np.radians(z+v) for v in (pitch, yaw, roll)); Q = rv(np.stack([z, y, z], -1))@rv(np.stack([p, z, z], -1))@rv(np.stack([z, z, r], -1)); return K@Q@K.T
desp = lambda x, y, z: np.stack(np.broadcast_arrays(x, y, z), -1).astype(float)@K.T
def mueve(e, L, lado, base, n, d=(0, 0, 0), g=(0, 0, 0), muñeca=(0, 0, 0), codo=.26):
    """base = (R, t, Rm, tm, f) de una postura quieta; el brazo entero gira g alrededor del codo y se desplaza d, y la mano gira aparte (muñeca)"""
    R, t, Rm, tm, f = base; Q, Q2 = giro(*[np.zeros(n)+v for v in g]), giro(*[np.zeros(n)+v for v in muñeca]); D = desp(*[np.zeros(n)+v for v in d]); c = tm-N(f)*codo; Tm = c+(tm-c)@np.swapaxes(Q, 1, 2)+D; QQ = Q2@Q; e.brazo(L, lado, QQ@Rm, Tm, np.einsum('fij,j->fi', Q, f)); return QQ@R, Tm+np.einsum('fij,j->fi', QQ, t-tm)
from scipy.interpolate import PchipInterpolator as PC
from scipy.spatial.transform import Rotation as Rt
import os
_D = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'despega.npz'); APARTA = dict(np.load(_D)) if os.path.exists(_D) else {}; AHORA = [None]      # lo que hay que apartar la mano derecha para que no se meta en la izquierda (choques.py arregla)
def camino(e, L, lado, claves, n, dedos_antes=.02, vivo=1.):
    """la mano pasa por las claves (segundo, (R, t, Rm, tm, f), dedos) y se para un instante en las que cambian de sentido. Los dedos se adelantan un poco;
    encima, el pulso de una mano viva. Devuelve los sitios de la muñeca (Rm, tm) en cada fotograma"""
    T = V([c[0] for c in claves]); t = np.clip(np.arange(n)/30., T[0], T[-1]); P = V([c[1][3] for c in claves]); Rs = ort(V([c[1][2] for c in claves])); F = V([N(c[1][4]) for c in claves]); X = V([c[2] for c in claves], float)
    med = Rt.from_matrix(Rs).mean(); w = (med.inv()*Rt.from_matrix(Rs)).as_rotvec()
    for i in range(1, len(w)):      # el camino corto
        a = np.linalg.norm(w[i]); alt = w[i]*(1-TAU/a) if a > 1e-6 else w[i]; w[i] = alt if np.linalg.norm(alt-w[i-1]) < np.linalg.norm(w[i]-w[i-1]) else w[i]
    p = PC(T, P)(t); Rm = (med*Rt.from_rotvec(PC(T, w)(np.clip(t-.02, T[0], T[-1])))).as_matrix(); f = N(PC(T, F)(np.clip(t+.02, T[0], T[-1]))); x = PC(T, X)(np.clip(t+dedos_antes, T[0], T[-1]))
    s = [onda(n, [(max(1, n//40), .6), (max(2, n//22), .4), (max(3, n//9), .2)], k)*vivo for k in range(6)]; p = p+np.stack(s[:3], 1)*.0011; p = p+APARTA[AHORA[0]] if lado == 'Right' and AHORA[0] in APARTA and len(APARTA[AHORA[0]]) == n else p; Rm = rv(np.stack(s[3:], 1)*.007)@Rm; e.brazo(L, lado, Rm, p, f); e.dedos(L, lado, x); return Rm, p
# corte.gd: cuánto han cerrado los mangos (rad), dónde queda la mano derecha y hacia dónde sigue el mango (cámara), y el antebrazo (para la izquierda)
CIERRA_ = .67
MANGOS = [(0, (0.296, -0.083, -0.603), (0.677, -0.595, 0.432), (0.66, 0.62, -0.43)), (0.2, (0.234, -0.126, -0.572), (0.518, -0.694, 0.501), (0.70, 0.62, -0.36)), (0.4, (0.162, -0.159, -0.550), (0.337, -0.764, 0.550), (0.75, 0.61, -0.26)), (0.67, (0.057, -0.183, -0.533), (0.074, -0.810, 0.581), (0.80, 0.58, -0.16))]
def todas(e, AG):
    lin = lambda p=(-.20, -.115, -.47), d=(.17, .12, -1.), f=(.22, .60, -.78): e.comodo(AG['linterna'], 'Left', p, d, f=f, dorso=(-.75, -.65, 0), tope=44, wd=70, ver=False)
    def suelta(p, y, z, f):      # una mano sin nada: dónde está la muñeca, hacia dónde van los dedos y el dorso
        Rm = e.mira('Right', y, z); return np.eye(3), e.ojo(p), Rm, e.ojo(p), N(e.dir(f))
    PU = suelta((.215, -.225, -.33), (-.42, .42, -.80), (.86, .42, .28), (-.30, .42, -.86)); FU = suelta((.27, -.62, -.16), (-.35, .10, -.93), (.88, .38, .28), (-.20, .25, -.95))
    def baja(L, n): mueve(e, L, 'Right', FU, n); e.dedos(L, 'Right', ang(PUÑO)*.55)
    def dedos_linterna(n, mueve_=1.):
        x = np.tile(AG['linterna'].x, (n, 1)); i = {k: j for j, k in enumerate(e.ORD)}; return x, i
    # ---------------------------------------------------------------- 1. quieto: dos respiraciones, el pulso de la mano y los dedos que se recolocan
    def quieto():
        n = 240; t = np.arange(n)/n; L = e.reposo(n); r = .5-.5*np.cos(TAU*2*t-.35*np.sin(TAU*2*t)); s = onda(n, [(1, .6), (3, .3), (5, .22), (11, .08), (17, .05)], 3); q = onda(n, [(1, .5), (2, .4), (4, .25), (9, .1), (19, .05)], 5)
        co = pulso(n, 4.9, .28)-.4*pulso(n, 5.5, .3); o = mueve(e, L, 'Left', lin(), n, d=(.0015*q, .0075*r+.0015*s, -.003*r), g=(1.0*r+.5*s, .55*q, .4*q-.3*r), muñeca=(.5*s-1.6*co, .5*q+.6*co, .7*s+2.4*co))
        x, i = dedos_linterna(n); a = pulso(n, 4.75, .22); b = pulso(n, 4.95, .22); c = pulso(n, 1.9, .30)
        for d_, k, w in (('Index', a, 1.), ('Middle', b, .55), ('Ring', np.roll(b, 3), .4)): x[:, i[d_, 'm']] -= 11*k*w; x[:, i[d_, 'p']] -= 15*k*w; x[:, i[d_, 'd']] -= 7*k*w
        x[:, i['Thumb', 'm']] -= 9*c; x[:, i['Thumb', 'i']] -= 12*c; x[:, i['Thumb', 'a']] += 5*c; e.dedos(L, 'Left', x); baja(L, n); return L, [('linterna', o[0][0], o[1][0])], dict(lazo=1)
    # ---------------------------------------------------------------- 2. andar: dos zancadas (cuatro pasos). fase 0 = pisa el izquierdo; ½ = el derecho
    def paso(n, z=2):      # fase de la zancada, golpe de cada pisada (cae y rebota)
        f = np.arange(n)/n*z; u = (f*2) % 1.; return f*TAU, np.exp(-u/.16)*np.sin(u/.16*1.5)*1.6, f
    def anda():
        n = 60; L = e.reposo(n); a, g, f = paso(n); g = (g+np.roll(g, 1)+np.roll(g, 2))/3; v = onda(n, [(1, .7), (3, .3)], 8); h = np.cos(2*a-.5)
        o = mueve(e, L, 'Left', lin(p=(-.20, -.121, -.465)), n, d=(.0085*np.sin(a-.5)+.002*v, +.0050*np.cos(2*a+.3)-.0070*g, .0135*np.cos(a-.35)), g=(1.0*h-1.1*g+.4*v, 1.5*np.sin(a-.7), 1.7*np.sin(a-.9)+.5*v), muñeca=(-1.5*np.roll(g, 2)+.6*np.cos(a), .8*np.sin(a-1.3), 1.5*np.sin(a-1.6)))
        x, i = dedos_linterna(n); e.dedos(L, 'Left', x); baja(L, n); return L, [('linterna', o[0][0], o[1][0])], dict(lazo=1, zancadas=2)
    # ---------------------------------------------------------------- 3. correr: los codos bombean; la linterna sube y baja y el puño derecho entra en la vista
    def corre():
        n = 60; L = e.reposo(n); a, g, f = paso(n); g = (g+np.roll(g, 1))/2; v = onda(n, [(1, .7), (3, .4)], 12); w = np.cos(a-.25)+.18*np.cos(2*a-.8)      # w>0: el brazo izquierdo atrás (pisa el izquierdo)
        o = mueve(e, L, 'Left', lin(p=(-.200, -.112, -.440), d=(.24, .10, -1.), f=(.24, .66, -.72)), n, d=(-.014*w+.005*v, -.012*w+.008*np.cos(2*a+.3)-.015*g, .036*w), g=(-2.8*w-1.8*g+v, 3.6*w, 3.4*np.sin(a-.6)+1.2*v), muñeca=(2.8*np.cos(a-1.15)-2.4*np.roll(g, 2), 2.2*np.sin(a-.9), 4.0*np.sin(a-1.3)))
        x, i = dedos_linterna(n); e.dedos(L, 'Left', x); w2 = -(np.cos(a-.25)-.18*np.cos(2*a-.8))
        mueve(e, L, 'Right', PU, n, d=(.042*w2+.004*v, -.060*w2-.016*g, .085*w2), g=(-12*w2-3*g, -8*w2, 5*np.sin(a+.6)), muñeca=(7*np.cos(a+2.2)-4*np.roll(g, 2), 3*np.sin(a), 5*np.sin(a+1.)))
        y = np.tile(AG['puño'].x, (n, 1))*(.975+.02*np.sin(a))[:, None]; e.dedos(L, 'Right', y); return L, [('linterna', o[0][0], o[1][0])], dict(lazo=1, zancadas=2)
    # ================================================================= las acciones de la mano derecha: empiezan y acaban con ella abajo, fuera de la vista
    def con(k, p, d, lado='Right', **q): return e.comodo(AG[k], lado, p, d, ver=False, **q)
    def dcha(p, y, z, f=(-.26, .42, -.87)): return suelta(p, y, z, f)
    def corre_(b, d): D = e.dir(V(d, float)); return b[0], b[1]+D, b[2], b[3]+D, b[4]      # la misma postura en otro sitio
    ab = ang(ABIERTA); fl = .55*ang(PUÑO)+.45*ab
    def abre_dedos(k, q=.55, pul=-6): x = AG[k].x.copy(); i = {k_: j for j, k_ in enumerate(e.ORD)}; y = x*(1-q)+ab*q; y[i['Thumb', 'b']] = x[i['Thumb', 'b']]+pul; return y
    FUE = (0, FU, fl)
    # coger algo pequeño (una llave, una nota, una pila): va por encima, pellizca, lo acerca a la cara, lo mira y al bolsillo
    def coge():
        n = 54; L = e.reposo(n); g = con('llave', (.075, -.155, -.52), (-.45, .12, -.88), f=(.28, .40, -.87), dorso=(-.55, .85, .1), tope=40); m = con('llave', (.075, -.050, -.36), (-.55, .55, -.62), f=(.26, .52, -.82), dorso=(-1., .1, .25), tope=38); x = AG['llave'].x
        camino(e, L, 'Right', [FUE, (.26, corre_(g, (.045, .035, .10)), abre_dedos('llave', .75)), (.44, corre_(g, (.004, .012, .012)), abre_dedos('llave', .38)), (.54, g, x), (.62, g, x), (.98, m, x), (1.22, corre_(m, (.002, .004, .003)), x), (1.75, FU, x)], n)
        return L, [], dict(manos=['Right'], objeto='llave', alcance=[.075, -.155, -.52, .54, .62], eventos=[[.56, 'Right', 'lleva:llave'], [1.72, 'Right', 'suelta'], [1.72, 'Right', 'guardado']])
    # coger algo grande (una botella, una lata): la mano entera, se nota el peso al levantarlo
    def coge_grande():
        n = 60; L = e.reposo(n); g = con('botella', (.085, -.150, -.54), (0, 1., .0), f=(.30, .34, -.89), dorso=(-.9, .2, .1), tope=40); m = con('botella', (.080, -.095, -.40), (-.18, .95, .22), f=(.30, .46, -.83), dorso=(-.9, .3, .1), tope=40); x = AG['botella'].x
        camino(e, L, 'Right', [FUE, (.28, corre_(g, (.075, .010, .085)), abre_dedos('botella', .9)), (.46, corre_(g, (.020, .002, .014)), abre_dedos('botella', .45)), (.57, g, x), (.66, corre_(g, (0, -.004, 0)), x), (1.05, m, x), (1.12, corre_(m, (0, -.007, 0)), x), (1.35, m, x), (1.95, FU, x)], n)
        return L, [], dict(manos=['Right'], objeto='botella', alcance=[.085, -.150, -.54, .57, .66], eventos=[[.59, 'Right', 'lleva:botella'], [1.92, 'Right', 'suelta'], [1.92, 'Right', 'guardado']])
    # abrir una puerta: al pomo, gira la muñeca, empuja y suelta
    def abre():
        n = 48; L = e.reposo(n); g = con('pomo', (.085, -.115, -.56), (0, 0, 1.), f=(.30, .62, -.70), dorso=(-.1, .3, 1.), tope=50, wd=5); x = AG['pomo'].x; tu = giro(0, 0, -38); c = g[1]
        gi = (g[0], c, tu@g[2], c+tu@(g[3]-c), N(g[4]+.25*(tu@g[4]-g[4])))
        camino(e, L, 'Right', [FUE, (.24, corre_(g, (.020, -.012, .085)), abre_dedos('pomo', .75, 0)), (.40, corre_(g, (0, 0, .010)), abre_dedos('pomo', .35, 0)), (.48, g, x), (.72, gi, x), (.98, corre_(gi, (.010, .004, -.125)), x), (1.10, corre_(g, (.020, -.02, -.070)), abre_dedos('pomo', .6, 0)), (1.55, FU, fl)], n)
        return L, [], dict(manos=['Right'], eventos=[[.50, '', 'pomo'], [.72, '', 'abre']], alcance=[.085, -.115, -.56, .48, .80])
    # una puerta entornada: la palma y a empujar
    def empuja():
        n = 39; L = e.reposo(n); q = ang(dict(Index=(-4, -5, 12, 7), Middle=(-6, 0, 12, 7), Ring=(-5, 4, 13, 8), Pinky=(-2, 9, 14, 8), Thumb=(-8, -10, 0, 4, 6))); a = dcha((.135, -.100, -.40), (-.18, .93, -.30), (.15, -.25, 1.), (-.24, .62, -.75)); b = dcha((.125, -.075, -.53), (-.16, .97, -.10), (.12, .05, 1.), (-.22, .50, -.84))
        camino(e, L, 'Right', [FUE, (.22, a, ab), (.36, b, q), (.42, corre_(b, (0, 0, -.004)), q), (.72, corre_(b, (.012, .010, -.120)), q), (.86, corre_(b, (.02, .0, -.060)), ab), (1.25, FU, fl)], n)
        return L, [], dict(manos=['Right'], eventos=[[.38, '', 'toca'], [.44, '', 'abre']])
    # ================================================================= encender una cerilla: guarda la linterna, saca la caja, raspa, prende y la otra mano vuelve con la luz
    cam_p, cam_d = (lambda x: K.T@(x-OJOS)), (lambda v: K.T@v)
    LI = lin(); FI = (lambda Rm, p: (np.eye(3), p, Rm, p, N(e.dir((.20, .25, -.95)))))(e.mira('Left', (.35, .10, -.93), (-.88, .38, .28)), e.ojo((-.27, -.62, -.16))); xl = AG['linterna'].x
    MA = lambda **q: con('cerilla', (.13, -.055, -.42), (-.30, .90, -.30), f=(.40, .40, -.82), dorso=(-.8, .3, .2), tope=30, **q)
    def cerilla():
        n = 78; L = e.reposo(n); ca = con('caja', (-.040, -.092, -.40), (-.72, -.30, -.62), lado='Left', f=(.34, .52, -.78), dorso=(-.7, -.3, -.6), tope=46, wd=20); xc = AG['caja'].x; n_ = cam_d(ca[0][:, 2]); n_ = n_*np.sign(n_[0]); u = cam_d(ca[0][:, 0]); u = u*np.sign(-u[2]); c = cam_p(ca[1])+n_*.0165
        dm = -n_*.80-u*.38+V([0, .30, 0]); dm = N(dm); X = AG['cerilla'].x
        def ra(s, sep=0.): return con('cerilla', c+u*s+n_*sep-dm*.036, dm, f=(.30, .62, -.72), dorso=(-.8, .5, .1), tope=62)
        camino(e, L, 'Left', [(0, LI, xl), (.36, FI, xl), (.40, FI, xc), (.74, ca, xc), (.93, corre_(ca, (.004, 0, 0)), xc), (1.12, corre_(ca, (-.008, -.004, .004)), xc), (1.34, corre_(ca, (-.03, -.02, .02)), xc), (1.68, FI, xc), (1.73, FI, xl), (2.30, LI, xl), (2.6, LI, xl)], n)
        camino(e, L, 'Right', [(0, FU, X), (.34, FU, X), (.76, ra(-.030, .035), X), (.90, ra(-.030, .0005), X), (.96, ra(-.030, 0), X), (1.10, ra(.036, 0), X), (1.24, ra(.058, .030), X), (1.80, MA(), X), (2.6, MA(), X)], n, vivo=.6)
        return L, [], dict(manos=['Left', 'Right'], sigue={'Right': 'cerilla_quieta'}, eventos=[[.36, 'Left', 'lleva:caja'], [.34, 'Right', 'lleva:cerilla'], [.97, '', 'raspa'], [1.05, '', 'prende'], [1.70, 'Left', 'lleva:linterna']])
    def cerilla_quieta():
        n = 120; t = np.arange(n)/n; L = e.reposo(n); r = .5-.5*np.cos(TAU*t); q = [onda(n, [(1, .6), (2, .4), (5, .2), (9, .12), (17, .07)], k) for k in (31, 32, 33)]; mueve(e, L, 'Right', MA(), n, d=(.0015*q[0], .006*r+.001*q[1], -.002*r), g=(.8*r+.5*q[1], .6*q[0], .5*q[2]), muñeca=(.6*q[2], .6*q[1], .8*q[0]))
        e.dedos(L, 'Right', AG['cerilla'].x); baja_i(L, n); return L, [], dict(lazo=1, manos=['Right'], lleva={'Right': 'cerilla'})
    def cerilla_apaga():
        n = 30; L = e.reposo(n); t = np.arange(n)/30.; b = MA(); s = np.sin(TAU*5.2*t)*np.where(t < .48, 1, 0)*np.clip(t/.08, 0, 1)*np.clip((.50-t)/.12, 0, 1); k = np.clip((t-.46)/.46, 0, 1); k = k*k*(3-2*k); D = K.T@(FU[3]-b[3]); x = AG['cerilla'].x
        mueve(e, L, 'Right', b, n, d=(D[0]*k+.012*s, D[1]*k-.01*np.abs(s), D[2]*k), g=(-8*k, 5*s, 0), muñeca=(4*np.abs(s), 24*s, 9*s)); e.dedos(L, 'Right', x); return L, [], dict(manos=['Right'], lleva={'Right': 'cerilla'}, eventos=[[.26, '', 'apaga'], [.92, 'Right', 'suelta']])
    def baja_i(L, n): mueve(e, L, 'Left', FI, n); e.dedos(L, 'Left', ang(PUÑO)*.55)
    # ================================================================= la cámara: la sube con las dos manos, encuadra, dispara y la baja
    def juntas(L, f0, p, d, xd, xi, ks=(('camara', 0), ('camara_izq', 0)), fo=(.28, .55, -.78), tope=45):      # el objeto manda y las dos manos van pegadas a él (ks: agarre y a cuánto del centro)
        n = len(L); Rs, ts = [], []; y = N(d@K.T); x = N(np.cross(y, np.broadcast_to([0, 0, 1.], y.shape))); Ro = np.stack([x, y, np.cross(x, y)], 2); to = OJOS+p@K.T; m = n-f0; S = e.reposo(m)
        for (k, ax), l, xx in ((ks[0], 'Right', xd), (ks[1], 'Left', xi)):
            R, t = e.objeto_en_mano(AG[k], l); h = e.H[e.b(l+'Hand')]; Rm = Ro@R.T; tm = to+Ro[:, :, 0]*ax+np.einsum('fij,j->fi', Rm, h-t); z_ = -1. if l == 'Right' else 1.; fw = N(e.dir(V(fo)*V([z_, 1, 1]))); f = V([e._doblez(l, q, fw, tope, ver=False) for q in Rm]); e.brazo(S, l, Rm, tm, f); e.dedos(S, l, xx); hb.setdefault(l, {})[f0] = e.hombro[l].copy()
        return S
    hb = {}
    def camara():
        n = 78; f0 = 13; L = e.reposo(n); t = np.arange(n)/30.; camino(e, L, 'Left', [(0, LI, xl), (.40, FI, xl), (2.6, FI, xl)], n); hi = e.hombro['Left'].copy(); camino(e, L, 'Right', [(0, FU, fl), (2.6, FU, fl)], n); hd = e.hombro['Right'].copy(); s = t[f0:]
        T = [f0/30., .86, 1.12, 1.30, 1.36, 1.46, 1.72, 2.25]; P = V([(0, -.46, -.30), (0, -.095, -.36), (0, -.040, -.275), (0, -.040, -.275), (.001, -.037, -.262), (0, -.041, -.274), (0, -.046, -.280), (0, -.50, -.28)]); D_ = V([(0, -.75, -1.), (0, -.10, -1), (0, .0, -1), (0, 0, -1), (0, .035, -1), (0, 0, -1), (0, -.02, -1), (0, -.8, -1.)]); se = np.clip(s, T[0], T[-1]); q = [onda(n-f0, [(1, .6), (3, .3), (7, .15)], k) for k in (41, 42, 43, 44)]
        p = PC(T, P)(se)+np.stack(q[:3], 1)*.0010; d = PC(T, D_)(se)+np.stack([q[3], q[1], q[0]*0], 1)*.006; i = {k: j for j, k in enumerate(e.ORD)}; xd = np.tile(AG['camara'].x, (n-f0, 1)); a = np.exp(-((s-1.33)/.055)**2)-.35*np.exp(-((s-1.16)/.09)**2); xd[:, i['Index', 'm']] += 9*a; xd[:, i['Index', 'p']] += 10*a; xi = np.tile(AG['camara_izq'].x, (n-f0, 1)); b = np.sin((s-1.0)*11)*np.exp(-((s-1.08)/.10)**2); xi[:, i['Index', 's']] += 7*b
        S = juntas(L, f0, p, d, xd, xi); L[f0:] = S
        for l, h0 in (('Left', hi), ('Right', hd)): e.hombro[l] = np.concatenate([h0[:f0], e.hombro[l]])
        return L, [], dict(manos=['Left', 'Right'], eventos=[[.37, 'Left', 'suelta'], [f0/30.-.01, 'Right', 'lleva:camara'], [1.33, '', 'dispara'], [2.25, 'Right', 'suelta']])
    # ================================================================= la llave en la cerradura y la campanilla
    def llave_usa():
        n = 57; L = e.reposo(n); x = AG['llave'].x; g = con('llave', (.050, -.110, -.52), (-.10, .05, -1.), f=(.24, .66, -.72), dorso=(-1., .15, .1), tope=62, wd=60); a = V([-.10, .05, -1.])/np.linalg.norm([.10, .05, 1.])
        def tuerce(b, gr): Q = rv((K@a)*g2(gr)); return b[0], b[1], Q@b[2], b[1]+Q@(b[3]-b[1]), N(b[4]+.35*(Q@b[4]-b[4]))
        de = lambda b, s: corre_(b, a*s)
        camino(e, L, 'Right', [(0, FU, x), (.34, de(g, -.085), x), (.44, corre_(de(g, -.050), (.003, -.004, 0)), x), (.52, de(g, -.045), x), (.66, g, x), (.76, tuerce(g, 8), x), (.98, tuerce(g, 82), x), (1.06, tuerce(g, 78), x), (1.24, tuerce(g, 6), x), (1.42, de(g, -.075), x), (1.85, FU, x)], n)
        return L, [], dict(manos=['Right'], lleva={'Right': 'llave'}, alcance=[.050, -.110, -.52, .52, 1.24], eventos=[[.60, '', 'mete'], [.94, '', 'gira'], [1.82, 'Right', 'suelta']])
    def campanilla():
        n = 60; L = e.reposo(n); t = np.arange(n)/30.; b = con('campanilla', (.095, -.098, -.47), (-.10, .92, .38), f=(.24, .66, -.72), dorso=(-.9, .4, .1), tope=62); k = 1-np.clip(t/.36, 0, 1); k = k*k*(3-2*k); k2 = np.clip((t-1.45)/.5, 0, 1); k = k+k2*k2*(3-2*k2); D = K.T@(FU[3]-b[3]); en = np.clip((t-.30)/.12, 0, 1)*np.clip((1.38-t)/.45, 0, 1); s = np.sin(TAU*3.6*(t-.34))*en
        mueve(e, L, 'Right', b, n, d=(D[0]*k+.006*np.roll(s, 1), D[1]*k+.007*np.abs(s), D[2]*k-.014*s), g=(-3.5*s-10*k, 0, 3*s), muñeca=(-11*np.roll(s, 1), 5*s, 7*np.roll(s, 2))); e.dedos(L, 'Right', AG['campanilla'].x)
        return L, [], dict(manos=['Right'], lleva={'Right': 'campanilla'}, eventos=[[.34+(q+.5)/7.2, '', 'suena'] for q in range(7)]+[[1.93, 'Right', 'suelta']])
    # ================================================================= poner trampas
    suave = lambda t, a, b: (lambda k: k*k*(3-2*k))(np.clip((t-a)/(b-a), 0, 1))
    def cose(L, f0, S, ho, hasta=None):      # mete en L, desde f0, un trozo hecho aparte (con sus hombros)
        m = len(S) if hasta is None else hasta-f0; L[f0:f0+m] = S[:m]
        for l in ('Left', 'Right'): h = ho[l].copy(); h[f0:f0+m] = e.hombro[l][:m]; e.hombro[l] = h
    # el bidón de aceite: lo levanta por el asa, lo inclina y va regando de lado a lado
    def vista(gr):      # del suelo (x, arriba, atrás) a la cámara cuando mira gr grados hacia abajo
        c_, s_ = np.cos(g2(gr)), np.sin(g2(gr)); return lambda *v: (lambda v: V([v[0], v[1]*c_-v[2]*s_, v[1]*s_+v[2]*c_]))(v[0] if len(v) == 1 else v)
    def vierte():      # la palma encima del asa: al girar la muñeca hacia dentro, el tapón baja
        n = 84; L = e.reposo(n); x = AG['bidon'].x; de = lambda p, u, f=(.24, .56, -.79), tp=60: con('bidon', p, u, f=f, dorso=u, tope=tp, wd=0); a = de((.110, -.085, -.44), (.05, 1., .02)); m = de((.105, -.050, -.49), (-.45, .88, -.10)); b = de((.100, -.012, -.53), (-.82, .55, -.16)); c = lambda dx, dz=0, dy=0: corre_(b, (dx, dy, dz))
        camino(e, L, 'Right', [(0, FU, x), (.46, a, x), (.56, corre_(a, (0, -.010, 0)), x), (.74, m, x), (.94, b, x), (1.24, c(-.060, -.02), x), (1.55, c(.040, -.05, -.004), x), (1.88, c(-.045, -.06), x), (2.04, corre_(m, (-.01, .0, -.03)), x), (2.22, corre_(a, (0, .01, -.02)), x), (2.75, FU, x)], n)
        return L, [], dict(manos=['Right'], lleva={'Right': 'bidon'}, mira=-15, eventos=[[.88, '', 'vierte'], [1.97, '', 'cierra'], [2.72, 'Right', 'suelta']])
    # el cepo: lo lleva con las dos manos, lo baja al suelo y lo suelta despacio
    def coloca():
        n = 78; f0, f1 = 13, 42; L = e.reposo(n); t = np.arange(n)/30.; xb = AG['borde'].x; m = f1-f0; s_ = t[f0:f1]; T = [f0/30., .72, .84, 1.24, 1.40]; P = PC(T, V([(0, -.52, -.36), (0, -.155, -.47), (0, -.158, -.475), (0, -.200, -.60), (0, -.200, -.60)]))(np.clip(s_, T[0], T[-1])); D_ = PC(T, V([(0, .15, -1.), (0, .30, -1), (0, .30, -1), (0, .42, -1), (0, .42, -1)]))(np.clip(s_, T[0], T[-1])); q = [onda(m, [(1, .6), (2, .4)], k) for k in (51, 52)]; P = P+np.stack([q[0], q[1], q[0]*0], 1)*.0015
        S = juntas(L[:m], 0, P, D_, np.tile(xb, (m, 1)), np.tile(xb, (m, 1)), ks=(('borde', .205), ('borde', -.205)), fo=(.30, .30, -.9), tope=48); ultimo = {}
        for l in ('Left', 'Right'):      # dónde quedó cada mano al soltar
            G, X = e.fk(S); h = e.b(l+'Hand'); z_ = 1. if l == 'Left' else -1.; Rm = G[-1, h]@e.R0[h].T; ultimo[l] = (np.eye(3), X[-1, h]+e.hombro[l][-1], Rm, X[-1, h]+e.hombro[l][-1], N(e.dir((.30*z_, .30, -.9))))
        hs = {l: e.hombro[l].copy() for l in ('Left', 'Right')}; so = xb*.4+ab*.6
        def mano_(l, FX, vuelta):
            z_ = 1. if l == 'Right' else -1.; u = ultimo[l]; c = [(0, LI if l == 'Left' else FU, xl if l == 'Left' else fl), (.40, FX, xb), (1.38, u, xb), (1.40, u, xb), (1.54, corre_(u, (.020*z_, -.004, .006)), so), (1.72, corre_(u, (.045*z_, .030, .040)), so)]; c += [(2.02, FX, so), (2.06, FX, xl), (2.56, LI, xl)] if vuelta else [(2.15, FX, fl), (2.56, FX, fl)]; camino(e, L, l, c, n)
        mano_('Left', FI, True); mano_('Right', FU, False); ho = {l: e.hombro[l].copy() for l in ('Left', 'Right')}; e.hombro.update(hs); cose(L, f0, S, ho)
        return L, [], dict(manos=['Left', 'Right'], eventos=[[.38, 'Left', 'suelta'], [f0/30.-.01, 'Right', 'lleva:cepo'], [1.39, 'Right', 'suelta'], [1.39, '', 'puesto'], [2.03, 'Left', 'lleva:linterna']], mira=-32, alcance=[0, -.200, -.60, 1.30, 1.45])
    # atar: dos puños con la cuerda; el derecho da dos vueltas y los dos tiran
    def ata():
        n = 81; L = e.reposo(n); xs = AG['soga'].x; g = lambda l, p, dy=.12: con('soga', p, ((1 if l == 'Left' else -1), dy, -.10), lado=l, f=(.34, .52, -.78), dorso=(-.35, .80, -.45), tope=48)
        i0 = g('Left', (-.080, -.110, -.41)); d0 = g('Right', (.085, -.110, -.41)); r = lambda a, x=0.: corre_(d0, (-.075+x+.012*np.cos(a), .045*np.sin(a), -.035*np.cos(a)-.005))
        camino(e, L, 'Left', [(0, LI, xl), (.36, FI, xs), (.72, i0, xs), (1.40, corre_(i0, (.006, .004, 0)), xs), (1.52, corre_(i0, (-.055, .006, .012)), xs), (1.66, corre_(i0, (-.038, .0, .006)), xs), (1.78, corre_(i0, (-.066, .008, .014)), xs), (1.92, corre_(i0, (-.050, .0, .01)), xs), (2.18, FI, xs), (2.22, FI, xl), (2.68, LI, xl)], n)
        vu = [(.84+.066*k, r(-np.pi/2+TAU*k/4.), xs) for k in range(9)]
        camino(e, L, 'Right', [(0, FU, xs), (.34, FU, xs), (.70, d0, xs)]+vu+[(1.42, corre_(d0, (-.03, 0, 0)), xs), (1.52, corre_(d0, (.060, .006, .012)), xs), (1.66, corre_(d0, (.042, 0, .006)), xs), (1.78, corre_(d0, (.072, .008, .014)), xs), (1.92, corre_(d0, (.05, 0, .01)), xs), (2.25, FU, xs), (2.68, FU, fl)], n)
        return L, [], dict(manos=['Left', 'Right'], eventos=[[.34, 'Left', 'lleva:soga'], [.34, 'Right', 'lleva:soga'], [1.52, '', 'tensa'], [1.78, '', 'ata'], [2.20, 'Left', 'lleva:linterna'], [2.22, 'Right', 'suelta']])
    # ================================================================= atado a la silla. Todo respecto a la vista baja 40° hacia los brazos de la silla
    cs, sn = np.cos(g2(40)), np.sin(g2(40)); al = lambda x, y, z: V([x, y*cs-z*sn, y*sn+z*cs]); ar = lambda v: al(*v)      # del suelo (x, arriba, atrás) a la cámara
    BR = dict(Index=(14, -2, 34, 18), Middle=(16, 0, 36, 20), Ring=(18, 2, 36, 20), Pinky=(22, 5, 34, 18), Thumb=(4, 10, 0, 14, 22)); xbr = ang(BR); xpu = AG['puño'].x
    def en_silla(l, p=(0, 0, 0), y=(0, 0, 0), z=(0, 0, 0)):
        s_ = 1. if l == 'Right' else -1.; W = al(.215*s_+p[0]*s_, -.485+p[1], -.385+p[2]); Rm = e.mira(l, ar((-.10*s_+y[0]*s_, .02+y[1], -1.+y[2])), ar((.10*s_+z[0]*s_, 1.+z[1], .02+z[2]))); w = e.ojo(W); return np.eye(3), w, Rm, w, N(e.dir(ar((-.16*s_, .06, -1.))))
    def atado():
        n = 120; t = np.arange(n)/n; L = e.reposo(n); r = .5-.5*np.cos(TAU*t)
        for l, k in (('Left', 61), ('Right', 65)):
            q = [onda(n, [(1, .6), (2, .4), (5, .3), (13, .12), (19, .08)], k+j) for j in range(3)]; mueve(e, L, l, en_silla(l), n, d=(.0008*q[0], .0022*r+.0006*q[1], .001*q[2]), g=(.5*r+.4*q[1], .3*q[0], .6*q[2]), muñeca=(.5*q[0], .3*q[2], .8*q[1])); c = pulso(n, 1.6 if l == 'Left' else 2.7, .35); e.dedos(L, l, xbr+c[:, None]*(xpu-xbr)*.28)
        return L, [], dict(lazo=1, manos=['Left', 'Right'], silla=40)
    def tira():      # un tirón contra las cuerdas (uno por cada toque del jugador)
        n = 20; L = e.reposo(n); t = np.arange(n)/30.; k = suave(t, 0, .10)*(1-suave(t, .30, .62)); te = np.sin(t*TAU*13)*k*.5
        for l, m_ in (('Left', .75), ('Right', 1.)):
            s_ = 1. if l == 'Right' else -1.; mueve(e, L, l, en_silla(l), n, d=(.004*s_*k, .013*k*m_+.0012*te, .016*k*m_), g=(3*k*m_+.5*te, -2*s_*k, 0), muñeca=(9*k*m_, 3*te, (-13*s_*k+2*te)*m_)); e.dedos(L, l, xbr+k[:, None]*(xpu-xbr)*.95)
        return L, [], dict(manos=['Left', 'Right'], silla=40, eventos=[[.10, '', 'tiron']])
    def se_suelta():
        n = 96; L = e.reposo(n); es = xbr.copy(); i = {k: j for j, k in enumerate(e.ORD)}; es[:16] *= .35; es[i['Thumb', 'b']] = -20; es[i['Thumb', 'a']] = 30; es[i['Index', 's']] = 6; es[i['Pinky', 's']] = -4; D = lambda **q: en_silla('Right', **q); I_ = en_silla('Left')
        pin = con('llave', cam_p(I_[1])+ar((.030, .030, .012)), ar((-.3, .10, -.95)), f=ar((.80, .35, -.50)), dorso=ar((-.6, .8, .2)), tope=50); xp = AG['llave'].x; p_ = lambda v: corre_(pin, ar(v))
        camino(e, L, 'Right', [(0, D(), xbr), (.14, D(p=(0, .010, .014), z=(-.35, 0, 0)), xpu), (.30, D(p=(0, .004, .010), z=(.30, 0, 0)), es), (.46, D(p=(-.004, .008, .036), z=(-.25, 0, 0)), es), (.58, D(p=(-.004, .006, .034), z=(.15, 0, 0)), es), (.74, D(p=(-.006, .012, .085)), es), (.90, D(p=(-.02, .085, .150), z=(-.2, 0, -.2)), fl), (1.06, D(p=(-.05, .090, .120), z=(-.4, 0, -.1)), ab*.6+fl*.4),
            (1.34, p_((.030, .030, .020)), .5*xp+.5*ab), (1.46, pin, xp), (1.60, p_((.028, .020, .022)), xp), (1.70, p_((.008, .004, .006)), xp), (1.86, p_((.060, .050, .060)), xp), (2.02, p_((.120, .080, .100)), xp), (2.60, FU, fl), (3.2, FU, fl)], n)
        camino(e, L, 'Left', [(0, I_, xbr), (.16, en_silla('Left', p=(0, .006, .006)), xpu*.6+xbr*.4), (.8, I_, xbr), (1.58, en_silla('Left', p=(0, .004, .0)), xbr), (1.90, I_, xbr), (2.04, en_silla('Left', p=(.0, .050, .060), z=(-.2, 0, 0)), fl), (2.24, en_silla('Left', p=(.02, .095, .070), z=(-.7, -.2, 0)), xpu*.7), (2.44, en_silla('Left', p=(.0, .090, .080), z=(-.2, 0, 0)), ab), (3.0, FI, fl), (3.2, FI, fl)], n)
        return L, [], dict(manos=['Left', 'Right'], silla=40, eventos=[[.14, '', 'tiron'], [.44, '', 'tiron'], [.74, '', 'suelta_dcha'], [1.60, '', 'tiron'], [1.88, '', 'suelta_izq']])
    # ================================================================= las mecánicas del dedo: la mano quieta en lo que toca (GwManos la lleva a su sitio y la mueve con el dedo)
    def vive(k, base, x, sem, n=90, am=1.):
        def g():
            L = e.reposo(n); q = [onda(n, [(1, .6), (2, .4), (5, .2), (9, .12)], sem+j) for j in range(6)]; mueve(e, L, 'Right', base, n, d=(.0008*q[0]*am, .0010*q[1]*am, .0006*q[2]), g=(.4*q[3], .3*q[4], .3*q[5]), muñeca=(.5*q[4], .4*q[5], .5*q[3])); xx = np.tile(x, (n, 1)); xx += (.8*np.stack([np.roll(q[0], j*3) for j in range(xx.shape[1])], 1)); e.dedos(L, 'Right', xx)
            return L, [], dict(lazo=1, manos=['Right'])
        return g
    pal_x = ang(dict(Index=(2, -5, 14, 8), Middle=(2, 0, 15, 9), Ring=(4, 4, 17, 10), Pinky=(8, 9, 18, 10), Thumb=(-2, -6, 2, 6, 8)))
    m_puno = vive('m_puno', con('soga', (.07, -.10, -.46), (.10, 1., .10), f=(.30, .46, -.84), dorso=(-.55, .1, .8), tope=58), AG['soga'].x, 71)           # el puño de pie: el mango de la sierra, un tirador, una palanca
    m_tira = vive('m_tira', con('soga', (.07, -.10, -.46), (-1., .12, .0), f=(.26, .50, -.83), dorso=(-.1, .95, .3), tope=58), AG['soga'].x, 75)              # el puño tumbado: una cuerda, una anilla, un trapo que se baja
    m_palma = vive('m_palma', dcha((.07, -.10, -.42), (-.16, .22, -.96), (-.12, .96, .22), (-.24, .48, -.84)), pal_x, 79)                                  # la palma hacia abajo: tapar, sujetar, frotar
    m_pinza = vive('m_pinza', con('llave', (.06, -.10, -.48), (-.42, .12, -.90), f=(.82, .42, -.38), dorso=(-.45, .85, .25), tope=58), AG['llave'].x, 83)        # dos dedos: la horquilla en la cerradura, una rueda pequeña
    m_sierra = vive('m_sierra', con('soga', (.07, -.10, -.46), (.02, .82, .57), f=(.78, .22, -.58), dorso=(-.55, .25, -.80), tope=58), AG['puño'].x*.85+AG['soga'].x*.15, 87)      # el mango de pistola de la segueta
    def m_ciz():      # los dos puños en los mangos de la cizalla. No es un movimiento con su tiempo: el segundo 0 es abierta del todo y el 3, cerrada (corte.gd la lleva)
        n = 91; L = e.reposo(n)
        for l, s_ in (('Left', -1.), ('Right', 1.)):
            K_ = [(3*g/CIERRA_, con('mango', V(p)*V([s_, 1, 1]), -V(d)*V([s_, 1, 1]), lado=l, f=f, dorso=(-.80-.1*g, .42-.25*g, .42-.1*g), tope=42, wd=110), AG['mango'].x) for g, p, d, f in MANGOS]
            camino(e, L, l, K_, n, vivo=0.)
        return L, [], dict(lazo=1, manos=['Left', 'Right'], **({'lleva': dict(Left='mango', Right='mango')} if os.environ.get('VER') else {}))
    # ================================================================= vendarse, comer, beber y lanzar
    def manoz(l, p, y, z, f):      # muñeca en p, dedos hacia y, dorso hacia z, antebrazo hacia f (todo en la cámara, para la derecha; la izquierda, su espejo)
        m = V([1. if l == 'Right' else -1., 1, 1]); w = e.ojo(V(p)*m); Rm = e.mira(l, V(y)*m, V(z)*m); return np.eye(3), w, Rm, w, N(e.dir(V(f)*m))
    def venda():      # el antebrazo izquierdo cruzado delante; la derecha da vueltas alrededor con el rollo, tira para apretar y se va
        n = 96; L = e.reposo(n); xi = AG['puño'].x*.55+ab*.45; xs = AG['llave'].x*.55+AG['soga'].x*.45
        iz = manoz('Left', (-.085, -.072, -.375), (-.93, .20, -.30), (.05, .80, .60), (-.90, .24, -.36))
        camino(e, L, 'Left', [(0, LI, xl), (.36, FI, xl), (.40, FI, xi), (.80, iz, xi), (2.30, corre_(iz, (0, .004, 0)), xi*1.06), (2.44, corre_(iz, (-.012, -.004, .004)), AG['puño'].x*.9), (2.62, iz, xi), (2.98, FI, xl), (3.2, LI, xl)], n)
        c = V([.030, -.100, -.360])      # el centro de la muñeca vendada
        W_ = [((.030, .105, .050), -.55), ((.025, .050, .112), -.15), ((.035, -.075, .098), .25), ((.125, -.030, .125), -.1)]      # por encima, por delante, por debajo, y vuelve por fuera del puño: nunca cruza el brazo
        def r(k, s=0.): (x_, y_, z_), inc = W_[k % 4]; q = V([x_+s, y_, z_]); return manoz('Right', c+q+V([.045, -.012, .02]), (-.80, inc*.8, -.55), (.35, .80, .50), (-.55, .50, -.67))
        vu = [(.92+.115*k, r(k, -.004*k/4), xs) for k in range(12)]
        camino(e, L, 'Right', [(0, FU, xs), (.40, FU, xs)]+vu+[(2.42, r(1, .085), xs), (2.60, r(1, .055), xs), (3.0, FU, xs), (3.2, FU, fl)], n)
        return L, [], dict(manos=['Left', 'Right'], eventos=[[.38, 'Left', 'suelta'], [.40, '', 'venda_rollo'], [1.05, '', 'vuelta'], [1.40, '', 'vuelta'], [1.80, '', 'vuelta'], [2.42, '', 'aprieta'], [2.98, 'Left', 'lleva:linterna']])
    def come():      # pellizca el trozo del plato y se lo lleva a la boca, dos veces
        n = 84; L = e.reposo(n); x = AG['llave'].x; a = manoz('Right', (.105, -.080, -.40), (-.38, -.46, -.80), (.25, .80, -.50), (-.34, .22, -.91)); b = manoz('Right', (.110, -.088, -.300), (-.72, .30, .62), (.35, .75, -.50), (-.45, .72, -.52)); xb = abre_dedos('llave', .3)
        camino(e, L, 'Right', [FUE, (.40, corre_(a, (.02, .035, .02)), abre_dedos('llave', .5)), (.55, a, abre_dedos('llave', .25)), (.64, a, x), (1.00, b, x), (1.14, corre_(b, (-.006, .010, .012)), x), (1.22, corre_(b, (.004, .002, 0)), xb), (1.50, corre_(a, (-.012, .012, 0)), abre_dedos('llave', .4)), (1.62, corre_(a, (-.014, 0, 0)), x), (2.00, b, x), (2.14, corre_(b, (-.006, .010, .012)), x), (2.65, FU, fl), (2.8, FU, fl)], n)
        return L, [], dict(manos=['Right'], alcance=[.045, -.165, -.50, .55, 1.6], eventos=[[.62, '', 'coge_trozo'], [1.16, '', 'traga'], [1.60, '', 'coge_trozo'], [2.16, '', 'traga']])
    def bebe():      # las dos manos hechas cuenco bajo el grifo, y a la cara
        n = 90; L = e.reposo(n); cu = ang(dict(Index=(13, 7, 17, 10), Middle=(15, 1, 18, 11), Ring=(17, -6, 19, 11), Pinky=(20, -13, 20, 12), Thumb=(10, -6, 4, 10, 12)))
        cuenco = lambda l, p, q=0.: manoz(l, p, (.13, .22+q, -.96), (.24, -.95, -.18), (-.22, .34+q*.6, -.91))
        a = (.0515, -.150, -.32); b = (.0505, -.112, -.215)
        for l, F0, x0 in (('Left', FI, xl), ('Right', FU, fl)):
            k = [(0, LI, xl), (.34, FI, xl), (.38, FI, cu)] if l == 'Left' else [(0, FU, fl), (.38, FU, cu)]; f_ = [(2.60, FI, cu), (2.64, FI, xl), (3.0, LI, xl)] if l == 'Left' else [(2.60, FU, cu), (3.0, FU, fl)]
            camino(e, L, l, k+[(.80, cuenco(l, a), cu), (1.35, cuenco(l, (a[0], a[1]-.005, a[2])), cu*1.08), (1.78, cuenco(l, b, .10), cu*1.08), (2.08, cuenco(l, (b[0], b[1]+.014, b[2]+.010), .35), cu*1.08)]+f_, n)
        return L, [], dict(manos=['Left', 'Right'], alcance=[0, -.130, -.45, .80, 1.35], tope=.09, eventos=[[.36, 'Left', 'suelta'], [.85, '', 'agua'], [1.95, '', 'traga'], [2.62, 'Left', 'lleva:linterna']])
    def lanza():     # atrás por encima del hombro, adelante, y la mano se abre
        n = 36; L = e.reposo(n); x = AG['botella'].x; xb = ab*.8; f1 = (-.22, .62, -.75)
        a = manoz('Right', (.215, .000, -.30), (-.10, .80, .55), (.30, -.45, .84), (.05, .92, -.38)); b = manoz('Right', (.095, .015, -.50), (-.12, .62, -.78), (.12, .76, .62), (-.22, .50, -.84)); c = manoz('Right', (.030, -.115, -.50), (-.35, -.55, -.76), (.10, .82, -.56), (-.32, .26, -.91))
        camino(e, L, 'Right', [(0, FU, x), (.18, corre_(a, (.01, -.09, -.06)), x), (.32, a, x), (.46, b, x), (.52, corre_(b, (-.015, -.015, -.03)), xb), (.68, c, xb), (1.15, FU, fl), (1.2, FU, fl)], n)
        return L, [], dict(manos=['Right'], eventos=[[.46, '', 'sale']])
    def protege():      # la izquierda hecha cuenco detrás de la llama de la cerilla: la tapa del aire (y de lo que hay delante)
        n = 120; L = e.reposo(n); q = [onda(n, [(1, .6), (2, .4), (5, .2), (9, .12), (17, .06)], k) for k in (91, 92, 93)]; r = .5-.5*np.cos(TAU*np.arange(n)/n)
        cu = ang(dict(Index=(18, 13, 22, 13), Middle=(20, 3, 24, 15), Ring=(23, -10, 26, 15), Pinky=(26, -23, 27, 16), Thumb=(6, 2, 6, 14, 16)))
        mueve(e, L, 'Left', manoz('Left', (-.038, -.086, -.488), (-.84, .42, -.34), (.40, .10, -.91), (-.52, .42, -.74)), n, d=(.0012*q[0], .005*r+.001*q[1], -.0015*r), g=(.6*r+.4*q[1], .4*q[0], .4*q[2]), muñeca=(.6*q[2], .5*q[1], .6*q[0]))
        xx = np.tile(cu, (n, 1))+.9*np.stack([np.roll(q[0], j*3) for j in range(len(cu))], 1); e.dedos(L, 'Left', xx); return L, [], dict(lazo=1, manos=['Left'], lleva={'Left': ''})
    def sujeta():       # los dos puños en una barra tumbada (la de colgar corbatas, por dentro de la puerta del armario), tirando hacia el pecho
        n = 90; L = e.reposo(n); x = AG['soga'].x
        for l, s_ in (('Left', -1.), ('Right', 1.)):
            q = [onda(n, [(1, .5), (2, .4), (7, .35), (13, .25)], 95+j+(4 if s_ > 0 else 0)) for j in range(4)]
            b = con('soga', (.085*s_, -.105, -.43), (-s_, .02, .0), lado=l, f=(.28, .50, -.82), dorso=(-.1, .95, .3), tope=58)
            mueve(e, L, l, b, n, d=(.0007*q[0], .0009*q[1], .0009*q[2]), g=(.5*q[3], .3*q[0], .3*q[1]), muñeca=(.6*q[2], .4*q[0], .5*q[3])); e.dedos(L, l, np.tile(x, (n, 1))*(1.02+.02*q[2])[:, None])
        return L, [], dict(lazo=1, manos=['Left', 'Right'])
    # ================================================================= los gestos pequeños: lo que hace que las manos sean de alguien
    def gira_(b, p=0., y=0., r=0., c=None):      # la misma postura girada alrededor de lo que lleva (o de c)
        Q = giro(p, y, r); c = b[1] if c is None else c; return Q@b[0], c+Q@(b[1]-c), Q@b[2], c+Q@(b[3]-c), N(b[4]+.3*(Q@b[4]-b[4]))
    pla = ang(dict(Index=(2, -7, 12, 7), Middle=(3, -1, 13, 8), Ring=(5, 5, 15, 9), Pinky=(8, 11, 17, 10), Thumb=(-4, -14, 0, 5, 8)))      # la palma abierta, sin tensión
    def palmada():      # la linterna falla: se la acerca y le da tres golpes con la palma, el último más fuerte
        n = 57; L = e.reposo(n); a = corre_(gira_(LI, 4, 10, -8), (.075, .012, .050)); g = lambda s: corre_(gira_(a, 0, 2.5*s, 3*s), (-.012*s, -.002*s, 0))
        camino(e, L, 'Left', [(0, LI, xl), (.30, a, xl), (.385, a, xl), (.42, g(1.), xl), (.56, a, xl), (.625, a, xl), (.66, g(1.1), xl), (.86, a, xl), (.915, a, xl), (.95, g(1.9), xl), (1.12, a, xl), (1.36, corre_(a, (.0, .004, 0)), xl), (1.88, LI, xl)], n)
        to = manoz('Right', (-.004, -.122, -.352), (-.42, .40, -.81), (.80, .55, -.15), (-.50, .52, -.69)); le = lambda k: corre_(gira_(to, 0, -9*k, -20*k), (.070*k, .030*k, .012*k))
        camino(e, L, 'Right', [(0, FU, fl), (.30, le(1.), pla), (.40, to, pla), (.52, le(.75), pla), (.64, to, pla), (.80, le(1.45), pla), (.93, corre_(to, (-.004, 0, 0)), pla), (1.10, le(.9), pla), (1.62, FU, fl), (1.9, FU, fl)], n)
        return L, [], dict(manos=['Left', 'Right'], lleva={'Left': 'linterna'}, eventos=[[.40, '', 'palmada'], [.64, '', 'palmada'], [.93, '', 'palmada3']])
    def boca():      # aguanta la respiración con la mano en la boca: solo se ven los dedos y los nudillos, abajo
        n = 120; L = e.reposo(n); q = [onda(n, [(1, .5), (2, .4), (7, .25), (15, .2), (23, .12)], k) for k in (101, 102, 103)]
        b = manoz('Right', (.098, -.098, -.168), (-.95, .26, -.16), (.05, .35, -.94), (-.52, .80, .30))
        mueve(e, L, 'Right', b, n, d=(.0009*q[0], .0013*q[1], .0008*q[2]), g=(.4*q[1], .3*q[0], .3*q[2]), muñeca=(.5*q[2], .4*q[0], .5*q[1])); e.dedos(L, 'Right', np.tile(ang(dict(Index=(20, -2, 20, 10), Middle=(22, 0, 21, 11), Ring=(24, 2, 23, 12), Pinky=(27, 5, 24, 12), Thumb=(0, 6, 0, 10, 14))), (n, 1))); return L, [], dict(lazo=1, manos=['Right'])
    def aparta():      # una rama o una telaraña: el antebrazo entra por la izquierda y la barre con el dorso hacia la derecha
        n = 42; L = e.reposo(n); a = manoz('Right', (-.085, -.092, -.285), (-.42, .84, -.34), (.45, .30, -.84), (-.66, .58, -.48)); m = manoz('Right', (.070, -.062, -.350), (-.10, .93, -.34), (.80, .20, -.56), (-.28, .68, -.68)); b = manoz('Right', (.215, -.080, -.390), (.24, .90, -.36), (.92, -.10, .37), (.10, .72, -.69))
        camino(e, L, 'Right', [(0, FU, fl), (.30, a, pla), (.36, a, pla), (.56, m, pla), (.76, b, pla*1.15), (.88, corre_(b, (.02, -.03, .02)), pla*1.2), (1.32, FU, fl), (1.4, FU, fl)], n)
        return L, [], dict(manos=['Right'], eventos=[[.40, '', 'aparta']])
    def seca():      # el agua de los ojos: la mano pasa por la frente, de izquierda a derecha, y se la sacude
        n = 45; L = e.reposo(n); de = lambda x, y, z, i=.24: manoz('Right', (x, y, z), (-.95, i, -.10), (.04, .28, -.96), (-.62, .72, .30)); xs = ang(dict(Index=(12, -2, 16, 8), Middle=(13, 0, 16, 8), Ring=(14, 2, 18, 9), Pinky=(17, 4, 19, 10), Thumb=(2, 2, 0, 8, 10)))
        s = manoz('Right', (.225, -.120, -.330), (.10, .20, -.97), (.55, .82, .10), (-.05, .45, -.89))
        camino(e, L, 'Right', [(0, FU, fl), (.32, de(.040, -.055, -.150), xs), (.38, de(.045, -.040, -.145), xs), (.62, de(.190, -.028, -.160, .30), xs), (.78, corre_(s, (-.01, .05, .05)), xs), (.88, s, ab), (1.0, corre_(s, (.0, .012, 0)), fl), (1.42, FU, fl), (1.5, FU, fl)], n)
        return L, [], dict(manos=['Right'], eventos=[[.40, '', 'seca'], [.88, '', 'sacude']])
    def mira_mano():      # se ha tocado la herida: sube la mano, ve la sangre, la gira, frota los dedos y la cierra
        n = 102; L = e.reposo(n); t = np.arange(n)/30.; p1 = manoz('Right', (.062, -.128, -.285), (-.34, .52, -.78), (.12, -.78, -.61), (-.42, .50, -.76)); p2 = manoz('Right', (.070, -.112, -.300), (-.30, .72, -.62), (.55, .52, .65), (-.40, .55, -.73)); he = manoz('Right', (.10, -.36, -.13), (-.80, .1, -.5), (.45, .1, -.88), (-.60, .35, .30))
        ce = ang(dict(Index=(26, 0, 44, 24), Middle=(30, 0, 46, 26), Ring=(33, 0, 48, 27), Pinky=(36, 2, 48, 26), Thumb=(30, -4, 10, 30, 40))); ro = ang(dict(Index=(30, 0, 34, 18), Middle=(26, 0, 32, 18), Ring=(20, 2, 26, 15), Pinky=(18, 5, 24, 14), Thumb=(22, 0, 4, 20, 22)))
        camino(e, L, 'Right', [(0, FU, fl), (.34, he, pla), (.55, he, pla), (1.05, p1, pla*1.2), (1.35, corre_(p1, (0, .003, .004)), pla*.9), (1.55, p1, ro), (1.68, p1, ro*.85+pla*.15), (1.80, p1, ro), (1.98, p1, pla), (2.30, p2, pla*1.3), (2.55, p2, pla*1.2), (2.80, corre_(p2, (.004, -.004, 0)), AG['puño'].x*.9), (3.30, FU, fl), (3.4, FU, fl)], n)
        return L, [], dict(manos=['Right'], eventos=[[.50, '', 'herida'], [1.0, '', 've_sangre']])
    def apoya():      # la palma en la pared o en el marco: el peso del cuerpo encima. El juego la lleva a su sitio y la gira hacia la pared
        n = 120; L = e.reposo(n); r = .5-.5*np.cos(TAU*np.arange(n)/n); q = [onda(n, [(1, .6), (2, .4), (5, .2)], k) for k in (111, 112, 113)]; b = dcha((.170, -.075, -.470), (-.12, .985, -.10), (.10, .10, .99), (-.10, .58, -.81)); x = ang(dict(Index=(-3, -7, 9, 5), Middle=(-4, 0, 9, 5), Ring=(-3, 7, 10, 6), Pinky=(0, 14, 12, 7), Thumb=(-10, -24, 0, 2, 4)))
        mueve(e, L, 'Right', b, n, d=(0, 0, 0), g=(.5*r, .2*q[0], .2*q[1])); xx = np.tile(x, (n, 1))+.7*np.stack([np.roll(q[2], j*4) for j in range(len(x))], 1); e.dedos(L, 'Right', xx); return L, [], dict(lazo=1, manos=['Right'], palma=dict(p=[.147, .093, -.538], n=[-.035, .105, -.994]))
    def tropieza():      # el pie se engancha: las manos por delante, al suelo (el puño de la linterna y la palma), y arriba. La vista baja 50°
        n = 57; L = e.reposo(n); lh = lin(p=(-.165, -.150, -.555), d=(.22, .74, -.64), f=(.28, .10, -.95)); sa = corre_(gira_(LI, 14, 0, 0), (.010, .060, -.050)); xx = ang(dict(Index=(-6, -8, 10, 6), Middle=(-6, 0, 10, 6), Ring=(-5, 7, 11, 7), Pinky=(-2, 14, 13, 8), Thumb=(-10, -26, 0, 2, 5)))
        camino(e, L, 'Left', [(0, LI, xl), (.16, sa, xl), (.44, lh, xl), (.52, corre_(lh, (0, .010, .018)), xl), (.86, lh, xl), (1.10, corre_(lh, (0, .02, .05)), xl), (1.80, LI, xl), (1.9, LI, xl)], n)
        g = dcha((.180, -.205, -.525), (-.14, .76, -.64), (.04, .64, .77), (-.12, .16, -.98)); s2 = dcha((.200, -.050, -.440), (-.10, .90, -.42), (.10, .42, .90), (-.16, .56, -.81))
        camino(e, L, 'Right', [(0, FU, fl), (.20, s2, xx), (.42, g, xx), (.52, corre_(g, (0, .008, .014)), xx*1.1), (.90, g, xx), (1.10, corre_(g, (.0, .03, .05)), pla), (1.60, FU, fl), (1.9, FU, fl)], n)
        return L, [], dict(manos=['Left', 'Right'], lleva={'Left': 'linterna'}, eventos=[[.43, '', 'suelo'], [1.02, '', 'arriba']], mira=-50)
    def prueba():      # una puerta que no cede: al pomo, lo gira a un lado y a otro, tira tres veces y suelta
        n = 54; L = e.reposo(n); g = con('pomo', (.085, -.115, -.56), (0, 0, 1.), f=(.30, .62, -.70), dorso=(-.1, .3, 1.), tope=50, wd=5); x = AG['pomo'].x; c = g[1]
        def tu(a, dz=0.): Q = giro(0, 0, -a); return corre_((g[0], c, Q@g[2], c+Q@(g[3]-c), N(g[4]+.25*(Q@g[4]-g[4]))), (0, 0, dz))
        camino(e, L, 'Right', [FUE, (.24, corre_(g, (.020, -.012, .085)), abre_dedos('pomo', .75, 0)), (.40, corre_(g, (0, 0, .010)), abre_dedos('pomo', .35, 0)), (.48, g, x), (.60, tu(26), x), (.68, tu(24, -.006), x), (.76, tu(27, .010), x), (.84, tu(4), x), (.94, tu(28, -.006), x), (1.02, tu(28, .012), x), (1.10, tu(28, -.008), x), (1.18, tu(28, .010), x), (1.30, tu(0), x), (1.40, corre_(g, (.010, -.01, .050)), abre_dedos('pomo', .6, 0)), (1.75, FU, fl), (1.8, FU, fl)], n)
        return L, [], dict(manos=['Right'], eventos=[[.50, '', 'pomo_no']], alcance=[.085, -.115, -.56, .48, 1.30])
    # ================================================================= sin linterna en la mano: las dos delante, tanteando en lo oscuro
    li_ = ang(dict(Index=(9, -5, 20, 11), Middle=(13, 0, 23, 13), Ring=(17, 3, 25, 14), Pinky=(21, 7, 25, 14), Thumb=(4, -12, 0, 10, 14)))
    def TI(l): return manoz(l, (.158, -.134, -.375), (-.24, .30, -.92), (.42, .84, .30), (-.26, .42, -.87)) if l == 'Right' else manoz(l, (.168, -.150, -.345), (-.36, .34, -.87), (.50, .80, .30), (-.30, .46, -.84))
    def t_quieto():
        n = 240; t = np.arange(n)/n; L = e.reposo(n); r = .5-.5*np.cos(TAU*2*t)
        for l, k, z_ in (('Left', 120, -1.), ('Right', 130, 1.)):
            q = [onda(n, [(1, .7), (2, .4), (5, .2), (11, .08)], k+j) for j in range(5)]; tan = pulso(n, 5.4 if l == 'Right' else 2.4, .75)      # de vez en cuando una se adelanta a tocar el aire
            mueve(e, L, l, TI(l), n, d=(.006*q[0]-.012*z_*tan, .006*r+.004*q[1]+.012*tan, .006*q[2]-.055*tan), g=(1.2*r+1.2*q[1]+2*tan, 1.6*q[0], 1.5*q[3]), muñeca=(1.6*q[2]+5*tan, 1.6*q[4], 1.8*q[0])); x = np.tile(li_, (n, 1)); x[:, :16] *= (1-.38*tan-.06*q[3])[:, None]; e.dedos(L, l, x)
        return L, [], dict(lazo=1, manos=['Left', 'Right'], lleva={'Left': '', 'Right': ''})
    def t_anda():
        n = 60; a, g, f = paso(n); g = (g+np.roll(g, 1)+np.roll(g, 2))/3; L = e.reposo(n)
        for l, z_, w in (('Left', -1., np.cos(a-.35)), ('Right', 1., -np.cos(a-.35))):      # cada brazo con el pie contrario
            mueve(e, L, l, TI(l), n, d=(.007*np.sin(a-.5), .0045*np.cos(2*a+.3)-.0070*g, .020*w), g=(1.2*np.cos(2*a-.5)-1.2*g-2.0*w, 1.6*np.sin(a-.7), 1.8*np.sin(a-.9)), muñeca=(-1.8*np.roll(g, 2)-2.0*np.roll(w, 3), 1.0*np.sin(a-1.3), 1.6*np.sin(a-1.6))); e.dedos(L, l, np.tile(li_, (n, 1))*(1+.05*w)[:, None])
        return L, [], dict(lazo=1, manos=['Left', 'Right'], lleva={'Left': '', 'Right': ''}, zancadas=2)
    def t_corre():
        n = 60; L = e.reposo(n); a, g, f = paso(n); g = (g+np.roll(g, 1))/2
        for l, z_, s_ in (('Left', -1., 1.), ('Right', 1., -1.)):
            b = manoz(l, (.215, -.205, -.315), (-.42, .42, -.80), (.86, .42, .28), (-.30, .42, -.86)); w = s_*np.cos(a-.25)+.18*np.cos(2*a-.8)
            mueve(e, L, l, b, n, d=(.040*w*z_, -.060*w-.016*g, .085*w), g=(-12*w-3*g, -8*w*z_, 5*np.sin(a+.6)*z_), muñeca=(7*s_*np.cos(a+2.2)-4*np.roll(g, 2), 3*np.sin(a), 5*np.sin(a+1.))); e.dedos(L, l, np.tile(AG['puño'].x, (n, 1))*(.9+.03*np.sin(a))[:, None])
        return L, [], dict(lazo=1, manos=['Left', 'Right'], lleva={'Left': '', 'Right': ''}, zancadas=2)
    def empellon():      # se lo quita de encima: los dos brazos recogidos y, de golpe, la palma derecha y el puño de la linterna por delante
        n = 42; L = e.reposo(n); ea = ang(dict(Index=(-6, -6, 10, 6), Middle=(-6, 0, 10, 6), Ring=(-5, 6, 11, 7), Pinky=(-2, 12, 13, 8), Thumb=(-10, -22, 0, 2, 5)))
        a = dcha((.150, -.155, -.265), (-.16, .92, -.36), (.12, .34, .93), (-.20, .62, -.76)); b = dcha((.075, -.045, -.560), (-.10, .97, -.22), (.08, .20, .98), (-.18, .40, -.90))
        camino(e, L, 'Right', [(0, FU, fl), (.13, a, ea), (.17, a, ea), (.27, b, ea), (.36, corre_(b, (.004, -.012, .030)), ea), (.62, corre_(a, (.02, -.03, -.02)), pla), (1.05, FU, fl), (1.4, FU, fl)], n)
        la = corre_(gira_(LI, 16, -14, 0), (.045, -.020, .105)); lb = corre_(gira_(LI, 30, -26, 0), (.115, .050, -.075))
        camino(e, L, 'Left', [(0, LI, xl), (.13, la, xl), (.17, la, xl), (.27, lb, xl), (.36, corre_(lb, (-.004, -.010, .028)), xl), (.66, corre_(la, (-.02, .0, -.03)), xl), (1.15, LI, xl), (1.4, LI, xl)], n)
        return L, [], dict(manos=['Left', 'Right'], lleva={'Left': 'linterna'}, eventos=[[.26, '', 'empuja']])
    # ================================================================= las misiones que se hacen con el dedo (misiones.gd): las dos manos a la vez
    def dos(iz, de, xi, xd, sem, n=90, am=1.):      # las dos quietas y vivas; GwGesto las lleva adonde toca
        L = e.reposo(n)
        for l, b, x, s0 in (('Left', iz, xi, sem), ('Right', de, xd, sem+7)):
            q = [onda(n, [(1, .6), (2, .4), (5, .2), (9, .12)], s0+j) for j in range(6)]; mueve(e, L, l, b, n, d=(.0008*q[0]*am, .0010*q[1]*am, .0006*q[2]), g=(.4*q[3], .3*q[4], .3*q[5]), muñeca=(.5*q[4], .4*q[5], .5*q[3]))
            e.dedos(L, l, np.tile(x, (n, 1))+.8*np.stack([np.roll(q[0], j*3) for j in range(len(x))], 1))
        return L, [], dict(lazo=1, manos=['Left', 'Right'])
    cava_x = ang(dict(Index=(16, 4, 30, 18), Middle=(16, 0, 32, 20), Ring=(18, -4, 32, 20), Pinky=(22, -9, 32, 20), Thumb=(8, -8, 4, 12, 16)))
    def m_cava():       # los dedos hechos garra, hacia abajo y hacia él: arrancar tierra
        b = lambda l: manoz(l, (.095, -.085, -.44), (-.10, -.70, -.70), (.16, .66, -.72), (-.30, .52, -.80)); return dos(b('Left'), b('Right'), cava_x, cava_x, 101)
    def m_afila():      # la derecha lleva la hoja por el mango; la izquierda la aprieta contra la piedra con las yemas
        iz = manoz('Left', (.115, -.075, -.400), (-.50, -.16, -.85), (.05, .97, -.22), (-.26, .48, -.84)); de = con('soga', (.135, -.105, -.45), (-1., .10, -.12), f=(.22, .50, -.83), dorso=(-.1, .95, .3), tope=58); return dos(iz, de, pal_x*.7, AG['soga'].x, 111)
    def m_hilos():      # un cabo en cada mano, entre dos dedos
        d_ = lambda l: con('llave', (.055 if l == 'Right' else -.055, -.10, -.46), (-.62 if l == 'Right' else .62, .10, -.78), lado=l, f=(.70, .44, -.56), dorso=(-.40, .88, .25), tope=58); return dos(d_('Left'), d_('Right'), AG['llave'].x, AG['llave'].x, 121)
    def m_empuja2():    # las dos palmas contra algo pesado
        b = lambda l: manoz(l, (.13, -.085, -.46), (-.18, .90, -.38), (.10, .36, .93), (-.16, .56, -.81)); return dos(b('Left'), b('Right'), pla, pla, 131)
    def m_equil():      # los brazos abiertos sobre el tronco. No tiene su tiempo: el segundo 0 es caerse a la izquierda, 1,5 derecho y 3 a la derecha (gesto.gd la lleva)
        n = 91; L = e.reposo(n); x = pla*.8+ab*.2
        for l, s_ in (('Left', -1.), ('Right', 1.)):
            b = lambda u: manoz(l, (.335-.035*abs(u), -.150+.115*u*s_, -.46+.05*u*s_), (.52, .10+.30*u*s_, -.84), (-.05, .97, .12), (.36, .30+.22*u*s_, -.88))
            camino(e, L, l, [(1.5+1.5*u, b(u), x) for u in (-1., -.5, 0., .5, 1.)], n, vivo=1.)
        return L, [], dict(lazo=1, manos=['Left', 'Right'])
    def m_iza():        # mano sobre mano por una cuerda que cae: una vuelta entera son 3 segundos (gesto.gd la lleva con lo que baja la cuerda)
        n = 91; L = e.reposo(n); x = AG['soga'].x; op = x*.45+ab*.55
        for l, s_, f0 in (('Left', -1., 0.), ('Right', 1., 1.5)):
            g = lambda y, sep=0., z=0.: con('soga', (.004*s_+sep*s_, y, -.47+z), (0, 1., .04), lado=l, f=(.40, .46, -.79), dorso=(-.80, .15, .55), tope=60)
            k = [(0, g(.07), x), (1.45, g(-.20), x), (1.62, g(-.205, .035, .01), op), (2.2, g(-.06, .085, .05), op), (2.8, g(.07, .035, .01), op), (3.0, g(.07), x)]
            c = [(t-f0+3*m_, b, d) for m_ in (0, 1) for t, b, d in k[:-1] if -.4 < t-f0+3*m_ < 3.4]; camino(e, L, l, sorted(c, key=lambda q: q[0]), n, vivo=.4)
        return L, [], dict(lazo=1, manos=['Left', 'Right'])
    def m_cose():       # la izquierda, delante y con el dorso arriba; la derecha con la aguja encima
        iz = manoz('Left', (.105, -.125, -.345), (-.66, .16, -.73), (.02, .93, .37), (-.46, .34, -.82)); de = con('llave', (.045, -.060, -.40), (-.45, -.62, -.62), f=(.40, .52, -.75), dorso=(-.25, .85, .45), tope=62); return dos(iz, de, pla*.9+.1*xpu, AG['llave'].x, 141, am=1.6)
    T_ = dict(m_cava=m_cava, m_afila=m_afila, m_hilos=m_hilos, m_empuja2=m_empuja2, m_equil=m_equil, m_iza=m_iza, m_cose=m_cose, quieto=quieto, anda=anda, corre=corre, coge=coge, coge_grande=coge_grande, abre=abre, empuja=empuja, cerilla=cerilla, cerilla_quieta=cerilla_quieta, cerilla_apaga=cerilla_apaga, camara=camara, llave_usa=llave_usa, campanilla=campanilla, vierte=vierte, coloca=coloca, ata=ata, atado=atado, tira=tira, se_suelta=se_suelta, m_puno=m_puno, m_tira=m_tira, m_palma=m_palma, m_pinza=m_pinza, m_sierra=m_sierra, m_ciz=m_ciz, venda=venda, come=come, bebe=bebe, lanza=lanza, protege=protege, sujeta=sujeta, palmada=palmada, boca=boca, aparta=aparta, seca=seca, mira_mano=mira_mano, apoya=apoya, tropieza=tropieza, prueba=prueba, t_quieto=t_quieto, t_anda=t_anda, t_corre=t_corre, empellon=empellon)
    def con_nombre(k, f):
        def g():
            AHORA[0] = k; q = f(); AHORA[0] = None; return q
        return g
    return {k: con_nombre(k, f) for k, f in T_.items()}
