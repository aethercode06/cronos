"""La madre: animaciones. python3 animar.py <montada.blend> <salida.blend> [solo=a,b]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))+'/../mueve')
import numpy as np, bpy
from mueve import *
bpy.ops.wm.open_mainfile(filepath=sys.argv[1]); rig = bpy.data.objects['Madre']; p = Personaje(rig)
def presenta():
    """para enseñarla: quieta y encorvada, sonríe y ladea la cabeza, tic de golpe, y al final se echa encima"""
    F = 300; c = p.quieto(F); t = np.arange(F)/30.
    def K(*q):
        r = np.zeros(F)+q[0][1]
        for (a, va), (b, vb) in zip(q, q[1:]): m = t >= a; u = np.clip((t-a)/max(b-a, 1e-3), 0, 1); r = np.where(m, va+(vb-va)*u*u*(3-2*u), r)
        return r
    res = np.sin(t*2*np.pi/3.3)
    c.gira('Spine', 'x', 8+res*.8+K((0, 0), (7.3, 0), (7.6, 9))); c.gira('Spine1', 'x', 10+res*1.4); c.gira('Spine2', 'x', 12+res*1.5); c.gira('Spine1', 'y', -5+K((0, 0), (3, 0), (5, 7)))
    c.gira('Neck', 'x', 10-res); c.gira('Neck1', 'y', K((0, 0), (1.2, 0), (3.2, 12), (4.9, 12), (5.05, -10), (7.2, -8), (7.5, 6)))
    c.gira('Head', 'x', K((0, 10), (1.2, 8), (2.6, -20), (7.2, -20), (7.5, -30))); c.gira('Head', 'y', K((0, 0), (1.2, 0), (3.2, 21), (4.9, 22), (5.05, -20), (5.2, -16), (7.2, -18), (7.45, 8)))
    c.gira('Head', 'z', K((0, 0), (3.2, 6), (4.9, 6), (5.05, -22), (7.2, -10), (7.45, 0))+np.where((t > 8) & (t < 9.2), np.sin(t*55)*3, 0))
    al = K((0, 0), (7.3, 0), (7.6, 1)); mz = lambda a, b: np.array(a)[None]*(1-al)[:, None]+np.array(b)[None]*al[:, None]; en = K((0, 0), (2.5, 1)); v = lambda a, b: np.array(a)[None]*(1-en)[:, None]+np.array(b)[None]*en[:, None]
    rm = np.stack([t*0, t*0, res*.006], 1)
    c.ik('Right', 'mano', v((-.24, -.20, .92), (-.13, -.36, 1.10))*(1-al)[:, None]+np.array([-.17, -.60, 1.40])*al[:, None]+rm, 1., polo=np.array([-.7, .5, -.6])); c.ik('Left', 'mano', v((.24, -.20, .92), (.20, -.34, 1.04))*(1-al)[:, None]+np.array([.15, -.58, 1.46])*al[:, None]-rm, 1., polo=np.array([.7, .5, -.6]))
    c.mano('Right', mz((.12, -.45, -.88), (.05, -.95, .10)), mz((.1, .75, -.4), (0, -.25, -.95))); print('muñeca derecha', c.med); c.mano('Left', mz((-.12, -.40, -.9), (-.05, -.95, .15)), mz((-.15, .75, -.4), (0, -.2, -.95))); print('muñeca izquierda', c.med)
    for s_, x in (('Left', .085), ('Right', -.085)): c.ik(s_, 'pie', np.array([x, p.H[p.b(s_+'Foot')][1]+(.03 if x > 0 else -.02), p.H[p.b(s_+'Foot')][2]]), 1., polo=np.array([x*2, -1., 0]))
    o = lambda f: np.sin(t*2.1+f)*.06
    c.dedos('Right', {'Index': .16+o(0), 'Middle': .24+o(1), 'Ring': .30+o(2), 'Pinky': .22+o(3), 'Thumb': .1}, 9); c.dedos('Left', {'Index': .35+o(4), 'Middle': .48+o(5), 'Ring': .55+o(6), 'Pinky': .45+o(7), 'Thumb': .4}, 10)
    return c
ANIMS = dict(presenta=presenta); solo = [a[5:].split(',') for a in sys.argv if a.startswith('solo=')]
for n, f in ANIMS.items():
    if not solo or n in solo[0]: c = f(); c.escribe(n) if hasattr(c, 'escribe') else p.escribe(n, c); print('anim', n)
bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2]); print('ANIMAR OK')
