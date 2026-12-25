#!/usr/bin/env python3
"""Los golpes de cuerda de la madre (GREYWOOD), con las muestras de VSCO 2 CE (CC0) y las herramientas de componer.py.
   python3 ella.py <carpeta VSCO-2-CE> <salida>
  gw_ella_viene    antes de verla: un racimo de cuerdas al revés que crece y se corta en seco (el silencio es el susto)
  gw_ella_1..3     se la ve y viene a por ti: violines rotos, bombo y un contrabajo que se cae
  gw_ella_lejos_1..2  se la ve quieta: un violín solo que resbala
  gw_ella_salto_1..3  falla la linterna y cuando vuelve está más cerca: medio segundo"""
import sys, os
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'componer.py')).read()
exec(compile(src[:src.index('\ndef menu')] if '\ndef menu' in src else src, 'componer', 'exec'))
def rev(p, t0, t1):                       # le da la vuelta a un trozo de la pista
    a, b = int(t0 * SR), int(t1 * SR)
    for x in (p.b, p.env): x[a:b] = x[a:b][::-1].copy()
def cae(a, ms):                            # corta en seco
    n = int(ms * SR / 1000); a[-n:] *= np.linspace(1, 0, n)[:, None]; return a
os.makedirs('/tmp/mus', exist_ok=True)
p = Pista(8)
for i, n in enumerate(['E3', 'F3', 'B3', 'C4', 'F#4', 'G4', 'C#5', 'D5']):
    p.nota('violin_t' if i > 3 else 'chelo_t', n, .05 + .11 * i, 6.6, .42, pan=(-1) ** i * .7, eco=.5, desl=-1.6 + .3 * i, suelta=1.0, aj=rng.uniform(-30, 30))
p.nota('bajo', 'E1', 0, 7.2, .8, eco=.3, desl=-3)
rev(p, 0, 8); a = p.sala(2.2, 3600, .5)[:8 * SR]; guarda('gw_ella_viene', cae(a * np.linspace(.25, 1, len(a))[:, None] ** 1.3, 9))
for v in range(3):
    p = Pista(5.5); al = [0, 1, -2][v]
    for i, n in enumerate(['B5', 'C6', 'F5', 'F#5', 'C#6', 'E5']):
        p.nota('violin_t', midi(n) + al, .012 * i, 1.5 + .25 * (i % 3), .95, 3, pan=(-1) ** i * (.3 + .1 * i), eco=.7, desl=rng.uniform(1.5, 4.5) * (1 if i % 2 else -1), suelta=.7, aj=rng.uniform(-45, 45))
    for i, n in enumerate(['A#5', 'B5']):
        p.nota('solo', midi(n) + al + (3 if v == 1 else 0), .02 + .07 * i, 2.4, .8, pan=.5 - i, eco=.8, desl=-7 - 2 * v, suelta=1.0)
    p.golpe('Percussion/BDrumNewhit_v7_*.wav', 0, 1.1, 0, .5, -4); p.golpe('Percussion/Anvil_Hit1_v3_Sum.wav', .0, .34, .3, .9, -9)
    p.nota('bajo', 'G1', 0, 3.2, 1.0, eco=.4, desl=-9, suelta=1.2); p.nota('chelo_t', 'C#3', .03, 2.6, .7, pan=-.4, desl=-2, suelta=1.0)
    guarda(f'gw_ella_{v + 1}', p.sala(2.8, 5200, .55))
for v in range(2):
    p = Pista(5)
    p.nota('solo', ['D6', 'A5'][v], .1, 3.2, .55, 1, pan=[-.5, .5][v], eco=.9, desl=[-1.4, 1.2][v], ata=.5, suelta=1.3); p.nota('solo', ['D#6', 'G#5'][v], .5, 2.8, .42, 1, pan=[.4, -.4][v], eco=.9, desl=[-2.2, .6][v], ata=.7, suelta=1.2, aj=22)
    p.nota('bajo', 'E1', 0, 3.4, .5, 1, eco=.4, desl=-1, ata=.4, suelta=1.0); guarda(f'gw_ella_lejos_{v + 1}', p.sala(3.4, 3800, .7) * .8)
for v in range(3):
    p = Pista(1.3)
    for i in range(4): p.nota('violin_t', 78 + v + [0, 1, 6, 7][i], .0, .42, .8, 3, pan=(-1) ** i * .6, eco=.4, desl=-5 - i, suelta=.08)
    rev(p, 0, .5); p.golpe('Percussion/BDrumNewhit_v5_*.wav', .49, .9, 0, .4, -2 + v); guarda(f'gw_ella_salto_{v + 1}', p.sala(1.2, 5200, .4)[:int(1.7 * SR)])
