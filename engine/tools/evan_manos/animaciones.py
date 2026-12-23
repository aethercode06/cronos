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
def camino(e, L, lado, claves, n, dedos_antes=.02, vivo=1.):
    """la mano pasa por las claves (segundo, (R, t, Rm, tm, f), dedos) y se para un instante en las que cambian de sentido. Los dedos se adelantan un poco;
    encima, el pulso de una mano viva. Devuelve los sitios de la muñeca (Rm, tm) en cada fotograma"""
    T = V([c[0] for c in claves]); t = np.clip(np.arange(n)/30., T[0], T[-1]); P = V([c[1][3] for c in claves]); Rs = ort(V([c[1][2] for c in claves])); F = V([N(c[1][4]) for c in claves]); X = V([c[2] for c in claves], float)
    med = Rt.from_matrix(Rs).mean(); w = (med.inv()*Rt.from_matrix(Rs)).as_rotvec()
    for i in range(1, len(w)):      # el camino corto
        a = np.linalg.norm(w[i]); alt = w[i]*(1-TAU/a) if a > 1e-6 else w[i]; w[i] = alt if np.linalg.norm(alt-w[i-1]) < np.linalg.norm(w[i]-w[i-1]) else w[i]
    p = PC(T, P)(t); Rm = (med*Rt.from_rotvec(PC(T, w)(np.clip(t-.02, T[0], T[-1])))).as_matrix(); f = N(PC(T, F)(np.clip(t+.02, T[0], T[-1]))); x = PC(T, X)(np.clip(t+dedos_antes, T[0], T[-1]))
    s = [onda(n, [(max(1, n//40), .6), (max(2, n//22), .4), (max(3, n//9), .2)], k)*vivo for k in range(6)]; p = p+np.stack(s[:3], 1)*.0011; Rm = rv(np.stack(s[3:], 1)*.007)@Rm; e.brazo(L, lado, Rm, p, f); e.dedos(L, lado, x); return Rm, p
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
        return L, [], dict(manos=['Right'], objeto='llave', eventos=[[.56, 'Right', 'lleva:llave'], [1.72, 'Right', 'suelta'], [1.72, 'Right', 'guardado']])
    # coger algo grande (una botella, una lata): la mano entera, se nota el peso al levantarlo
    def coge_grande():
        n = 60; L = e.reposo(n); g = con('botella', (.085, -.150, -.54), (0, 1., .0), f=(.30, .34, -.89), dorso=(-.9, .2, .1), tope=40); m = con('botella', (.080, -.095, -.40), (-.18, .95, .22), f=(.30, .46, -.83), dorso=(-.9, .3, .1), tope=40); x = AG['botella'].x
        camino(e, L, 'Right', [FUE, (.28, corre_(g, (.075, .010, .085)), abre_dedos('botella', .9)), (.46, corre_(g, (.020, .002, .014)), abre_dedos('botella', .45)), (.57, g, x), (.66, corre_(g, (0, -.004, 0)), x), (1.05, m, x), (1.12, corre_(m, (0, -.007, 0)), x), (1.35, m, x), (1.95, FU, x)], n)
        return L, [], dict(manos=['Right'], objeto='botella', eventos=[[.59, 'Right', 'lleva:botella'], [1.92, 'Right', 'suelta'], [1.92, 'Right', 'guardado']])
    # abrir una puerta: al pomo, gira la muñeca, empuja y suelta
    def abre():
        n = 48; L = e.reposo(n); g = con('pomo', (.085, -.115, -.56), (0, 0, 1.), f=(.30, .62, -.70), dorso=(-.1, .3, 1.), tope=50, wd=5); x = AG['pomo'].x; tu = giro(0, 0, -38); c = g[1]
        gi = (g[0], c, tu@g[2], c+tu@(g[3]-c), N(g[4]+.25*(tu@g[4]-g[4])))
        camino(e, L, 'Right', [FUE, (.24, corre_(g, (.020, -.012, .085)), abre_dedos('pomo', .75, 0)), (.40, corre_(g, (0, 0, .010)), abre_dedos('pomo', .35, 0)), (.48, g, x), (.72, gi, x), (.98, corre_(gi, (.010, .004, -.125)), x), (1.10, corre_(g, (.020, -.02, -.070)), abre_dedos('pomo', .6, 0)), (1.55, FU, fl)], n)
        return L, [], dict(manos=['Right'], eventos=[[.50, '', 'pomo'], [.72, '', 'abre']], pomo=[.085, -.115, -.56])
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
    def juntas(L, f0, p, d, xd, xi):      # la cámara manda y las dos manos van pegadas a ella
        n = len(L); Rs, ts = [], []; y = N(d@K.T); x = N(np.cross(y, np.broadcast_to([0, 0, 1.], y.shape))); Ro = np.stack([x, y, np.cross(x, y)], 2); to = OJOS+p@K.T; m = n-f0; S = e.reposo(m)
        for k, l, xx in (('camara', 'Right', xd), ('camara_izq', 'Left', xi)):
            R, t = e.objeto_en_mano(AG[k], l); h = e.H[e.b(l+'Hand')]; Rm = Ro@R.T; tm = to+np.einsum('fij,j->fi', Rm, h-t); z_ = -1. if l == 'Right' else 1.; fw = N(e.dir(V((.28, .55, -.78))*V([z_, 1, 1]))); f = V([e._doblez(l, q, fw, 45, ver=False) for q in Rm]); e.brazo(S, l, Rm, tm, f); e.dedos(S, l, xx); hb.setdefault(l, {})[f0] = e.hombro[l].copy()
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
        return L, [], dict(manos=['Right'], lleva={'Right': 'llave'}, eventos=[[.60, '', 'mete'], [.94, '', 'gira'], [1.82, 'Right', 'suelta']])
    def campanilla():
        n = 60; L = e.reposo(n); t = np.arange(n)/30.; b = con('campanilla', (.095, -.098, -.47), (-.10, .92, .38), f=(.24, .66, -.72), dorso=(-.9, .4, .1), tope=62); k = 1-np.clip(t/.36, 0, 1); k = k*k*(3-2*k); k2 = np.clip((t-1.45)/.5, 0, 1); k = k+k2*k2*(3-2*k2); D = K.T@(FU[3]-b[3]); en = np.clip((t-.30)/.12, 0, 1)*np.clip((1.38-t)/.45, 0, 1); s = np.sin(TAU*3.6*(t-.34))*en
        mueve(e, L, 'Right', b, n, d=(D[0]*k+.006*np.roll(s, 1), D[1]*k+.007*np.abs(s), D[2]*k-.014*s), g=(-3.5*s-10*k, 0, 3*s), muñeca=(-11*np.roll(s, 1), 5*s, 7*np.roll(s, 2))); e.dedos(L, 'Right', AG['campanilla'].x)
        return L, [], dict(manos=['Right'], lleva={'Right': 'campanilla'}, eventos=[[.34+(q+.5)/7.2, '', 'suena'] for q in range(7)]+[[1.93, 'Right', 'suelta']])
    return dict(quieto=quieto, anda=anda, corre=corre, coge=coge, coge_grande=coge_grande, abre=abre, empuja=empuja, cerilla=cerilla, cerilla_quieta=cerilla_quieta, cerilla_apaga=cerilla_apaga, camara=camara, llave_usa=llave_usa, campanilla=campanilla)
