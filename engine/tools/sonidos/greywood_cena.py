"""Sonidos de «La cena», hechos por síntesis: la campanilla de mesa, el pitido de quedarse sordo, las tripas y la piedra.
Uso: python3 greywood_cena.py <engine>"""
import sys, numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt
SR = 44100
Z = sys.argv[1].rstrip("/") + "/zarek/sonidos/"
R = np.random.default_rng(11)
def fil(x, a, b, n=2):
    return sosfilt(butter(n, [a, b], "band", fs=SR, output="sos"), x)
def guarda(n, x, pico):
    x = x / np.abs(x).max() * pico
    k = int(.004 * SR); x[:k] *= np.linspace(0, 1, k)
    sf.write(Z + n + ".ogg", x.astype(np.float32), SR, format="OGG", subtype="VORBIS"); print(n, round(len(x) / SR, 2))
def pon(d, x, t, g=1.):
    i = int(t * SR); m = min(len(x), len(d) - i); d[i:i + m] += x[:m] * g
def bronce(f, d, g):
    """Campanilla de bronce: parciales de campana de mano, cada uno con su gemelo (el batido) y su caída."""
    t = np.arange(int(d * SR)) / SR; o = np.zeros_like(t)
    for r, a, c in [(.5, .22, .7), (1, 1, .85), (2.02, .5, 1.5), (3.01, .42, 2.3), (4.17, .2, 3.6), (5.43, .16, 5.2), (6.8, .1, 8)]:
        o += a * (np.sin(2 * np.pi * f * r * t + R.uniform(0, 6)) + .6 * np.sin(2 * np.pi * f * r * 1.0028 * t)) * np.exp(-t * c)
    cl = fil(R.normal(0, 1, len(t)), 2500, 9000) * np.exp(-t * 300)
    return (o / 3 + cl * .5) * g
def sala(x, k=.3):
    n = int(1.5 * SR); ir = fil(R.normal(0, 1, n), 250, 5200) * np.exp(-np.arange(n) / SR * 4.2); ir /= np.sqrt((ir ** 2).sum())
    N = len(x) + n; w = np.fft.irfft(np.fft.rfft(x, N) * np.fft.rfft(ir, N), N)
    y = np.concatenate([x, np.zeros(n)]) + w * k; e = int(.5 * SR); y[-e:] *= np.linspace(1, 0, e); return y
# la campanilla: tres movimientos de muñeca, sin prisa. El último, más flojo.
for v, golpes in enumerate([[(0, .8), (.21, 1.), (.62, .7), (.83, .85), (1.5, .35)], [(0, .9), (.24, .75), (.5, 1.), (1.25, .3)]]):
    d = np.zeros(int(5.2 * SR))
    for t, g in golpes: pon(d, bronce(1318 * (1 + R.normal(0, .0015)), 4.0, g), t + .01)
    guarda("gw_campanilla_%d" % (v + 1), sala(d, .28), .6)
# un solo golpe, casi nada: para los créditos y para cuando no debería sonar
d = np.zeros(int(5 * SR)); pon(d, bronce(1318, 4.8, 1.), .01); guarda("gw_campanilla_sola", sala(d, .5), .42)
# el oído que se va: dos tonos muy juntos, en bucle exacto
n = int(4 * SR); t = np.arange(n) / SR
p = np.sin(2 * np.pi * 3150 * t) + .6 * np.sin(2 * np.pi * 3150.5 * t) + .25 * np.sin(2 * np.pi * 4720 * t)
sf.write(Z + "gw_pitido.ogg", (p / np.abs(p).max() * .22).astype(np.float32), SR, format="OGG", subtype="VORBIS")
# tripas
for v in range(3):
    N = int(R.uniform(1.5, 2.4) * SR); t = np.arange(N) / SR; o = np.zeros(N)
    for _ in range(9):
        a = R.uniform(0, t[-1] * .8); dd = R.uniform(.12, .5); m = (t > a) & (t < a + dd); u = (t[m] - a) / dd
        f = R.uniform(55, 120) * (1 + .5 * np.sin(u * np.pi * R.uniform(1, 3)))
        o[m] += np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * u) ** 1.5 * (1 + .8 * np.sin(2 * np.pi * R.uniform(18, 34) * t[m])) * R.uniform(.4, 1)
    guarda("gw_tripas_%d" % (v + 1), np.tanh(o * 1.6) + fil(R.normal(0, 1, N), 200, 700) * np.abs(o) * .25, .5)
# la piedra: un zumbido que crece y algo que sorbe
N = int(26 * SR); t = np.arange(N) / SR; k = t / t[-1]
o = sum(np.sin(2 * np.pi * f * t + R.uniform(0, 6)) * a for f, a in [(36.5, 1), (37.1, .8), (55, .5), (73.4, .35), (110.3, .15)])
s = np.zeros(N); b = fil(R.normal(0, 1, N), 300, 1500)
c = 0.
while c < 25:
    dd = 2.6 - 1.5 * c / 26; m = (t > c) & (t < c + dd * .6); u = (t[m] - c) / (dd * .6); s[m] += b[m] * u ** 2 * (1 - u) * 6; c += dd
x = o * (.25 + .75 * k ** 1.4) + s * (.5 + 1.2 * k); x[-int(.03 * SR):] *= np.linspace(1, 0, int(.03 * SR)); guarda("gw_piedra", x, .75)
