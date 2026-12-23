"""Cada postura vista desde los ojos: qué lleva cada mano y dónde."""
import numpy as np
from evan import V, N
FUERA = (.32, -.75, -.25)
def todas(e, AG):
    def linterna(L, p=(-.165, -.150, -.36), d=(.10, .12, -1.), **k):
        R, t, Rm, tm, f = e.comodo(AG['linterna'], 'Left', p, d, **k); e.brazo(L, 'Left', Rm, tm, f); e.dedos(L, 'Left', AG['linterna'].x); return [('linterna', R, t)]
    def solo_linterna():
        L = e.reposo(1); return L, linterna(L)
    def var(**k):
        def f(): L = e.reposo(1); return L, linterna(L, **k)
        return f
    return dict(linterna=solo_linterna, v1=var(p=(-.20, -.125, -.42), f=(.75, .35, -.6)), v2=var(p=(-.17, -.11, -.36), f=(.8, .45, -.4), dorso=(-.3, -.9, 0)), v3=var(p=(-.21, -.15, -.46), d=(.16, .14, -1.), f=(.6, .6, -.5), dorso=(-.5, -.7, 0)), v4=var(p=(-.22, -.12, -.45), d=(.2, .10, -1.), f=(.55, .75, -.4), dorso=(-.9, -.2, 0)))
