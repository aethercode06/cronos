"""Los movimientos de los brazos de Evan, vistos desde sus ojos (30 por segundo). todas(e, AG) → {nombre: función} y cada función devuelve
(L, objetos, info). Todo se piensa en la cámara: x derecha, y arriba, z hacia atrás; giros: pitch (+ sube la punta), yaw (+ a la izquierda), roll (+ a la izquierda)."""
import numpy as np
from evan import V, N, rv, g2, OJOS, cur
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
    return dict(quieto=quieto, anda=anda, corre=corre)
