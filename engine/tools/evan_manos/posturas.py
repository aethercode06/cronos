"""Cada postura vista desde los ojos: qué lleva cada mano y dónde."""
import numpy as np
from evan import V, N
FUERA = (.32, -.75, -.25)
def todas(e, AG):
    def linterna(L, p=(-.235, -.215, -.46), d=(.13, .10, -1.)):
        R, t, Rm, tm = e.comodo(AG['linterna'], 'Left', p, d, codo=(.55, .35, -.75)); e.brazo(L, 'Left', Rm, tm, (.55, .35, -.75)); e.dedos(L, 'Left', AG['linterna'].x); return [('linterna', R, t)]
    def solo_linterna():
        L = e.reposo(1); return L, linterna(L)
    return dict(linterna=solo_linterna)
