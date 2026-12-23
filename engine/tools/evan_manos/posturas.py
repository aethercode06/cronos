"""Cada postura vista desde los ojos: qué lleva cada mano y dónde. Cámara: derecha, arriba, −delante; los números de la izquierda valen para la
derecha en espejo (f y dorso)."""
import numpy as np
from evan import V, N
ABIERTA = dict(Index=(14, -5, 20, 11), Middle=(17, 0, 24, 13), Ring=(21, 4, 27, 14), Pinky=(26, 9, 27, 14), Thumb=(8, -8, 4, 10, 14))
def todas(e, AG):
    ang = lambda d: V([v for k in ('Index', 'Middle', 'Ring', 'Pinky', 'Thumb') for v in d[k]], float)
    def lleva(L, k, lado, p, d, **q):
        R, t, Rm, tm, f = e.comodo(AG[k], lado, p, d, **q); e.brazo(L, lado, Rm, tm, f); e.dedos(L, lado, AG[k].x); return [(k, R, t)]
    def linterna(L, p=(-.20, -.115, -.47), d=(.17, .12, -1.), f=(.22, .60, -.78), dorso=(-.75, -.65, .0), tope=44, wd=70): return lleva(L, 'linterna', 'Left', p, d, f=f, dorso=dorso, tope=tope, wd=wd)
    def con(k, p, d, **q):
        def g(): L = e.reposo(1); return L, linterna(L)+lleva(L, k, 'Right', p, d, **q)
        return g
    def sola(**q):
        def g(): L = e.reposo(1); return L, linterna(L, **q)
        return g
    def camara(p=(.0, -.115, -.45), d=(0, -.12, -1.)):      # las dos manos en la cámara
        L = e.reposo(1); y = N(e.dir(d)); x = N(np.cross(y, [0, 0, 1.])); Ro = np.stack([x, y, np.cross(x, y)], 1); to = e.ojo(p)
        for k, l in (('camara', 'Right'), ('camara_izq', 'Left')): Rm, tm, f = e.fija(AG[k], l, Ro, to, (.28, .55, -.78), 45); e.brazo(L, l, Rm, tm, f); e.dedos(L, l, AG[k].x)
        return L, [('camara', Ro, to)]
    def manos():      # las dos manos abiertas delante, como quien se las mira
        L = e.reposo(1)
        for l, p, y, z in (('Left', (-.13, -.12, -.40), (.25, .75, -.62), (-.25, .1, -1.)), ('Right', (.14, -.13, -.38), (-.25, .85, -.45), (.12, .45, .9))):
            Rm = e.mira(l, y, z); tm = e.ojo(p); e.brazo(L, l, Rm, tm, N(e.dir(V(y)*V([1, .8, 1.3])))); e.dedos(L, l, ang(ABIERTA))
        return L, []
    return dict(linterna=sola(), manos=manos, camara=camara,
                cerilla=con('cerilla', (.13, -.055, -.42), (-.30, .90, -.30), f=(.40, .40, -.82), dorso=(-.8, .3, .2), tope=30),
                llave=con('llave', (.11, -.075, -.44), (-.38, .50, -.78), f=(.26, .45, -.85), dorso=(-1., .2, .2), tope=36),
                campanilla=con('campanilla', (.105, -.115, -.47), (-.05, 1., .10), f=(.26, .52, -.82), dorso=(-.8, .55, .1), tope=58),
                pomo=con('pomo', (.10, -.10, -.58), (.0, .0, 1.), f=(.30, .62, -.70), dorso=(-.1, .3, 1.), tope=50, wd=5))
