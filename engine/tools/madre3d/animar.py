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
    c.ik('Right', 'mano', np.stack([-.05+K((0, -.14), (2.5, 0), (7.3, 0), (7.6, -.12)), -.46+K((0, .2), (2.5, 0), (7.3, 0), (7.6, -.12)), 1.10+K((0, -.25), (2.5, 0), (7.3, 0), (7.6, .28))+res*.008], 1), 1., polo=np.array([-1., .25, -.55]))
    c.ik('Left', 'mano', np.stack([.27+t*0, -.40+K((0, .2), (3, 0), (7.3, 0), (7.6, -.15)), 1.02+K((0, -.2), (3, 0), (7.3, 0), (7.6, .34))-res*.008], 1), 1., polo=np.array([1., .35, -.5]))
    c.gira('RightHand', [0, 0, 1], 35); c.gira('RightHand', [1, 0, 0], 35-K((0, 0), (7.3, 0), (7.6, 50))); c.gira('LeftHand', [1, 0, 0], 30-K((0, 0), (7.3, 0), (7.6, 50))); c.gira('LeftHand', [0, 0, 1], -25)
    o = lambda f: np.sin(t*2.1+f)*.06
    c.dedos('Right', {'Index': .16+o(0), 'Middle': .24+o(1), 'Ring': .30+o(2), 'Pinky': .22+o(3), 'Thumb': .1}, 9); c.dedos('Left', {'Index': .35+o(4), 'Middle': .48+o(5), 'Ring': .55+o(6), 'Pinky': .45+o(7), 'Thumb': .4}, 10)
    return c
ANIMS = dict(presenta=presenta); solo = [a[5:].split(',') for a in sys.argv if a.startswith('solo=')]
for n, f in ANIMS.items():
    if not solo or n in solo[0]: c = f(); c.escribe(n) if hasattr(c, 'escribe') else p.escribe(n, c); print('anim', n)
bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2]); print('ANIMAR OK')
