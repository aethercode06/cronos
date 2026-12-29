"""Los dos sonidos de entender algo: gw_saber (una pregunta contestada) y gw_ata (una prueba más). python3 saber.py <engine>"""
import sys, subprocess, numpy as np
SR = 44100; E = sys.argv[1] + "/zarek/sonidos/"; rng = np.random.default_rng(3)
def sala(x, k=.45, t=2.2):
    n = int(SR * t); ir = rng.normal(size=n) * np.exp(-np.arange(n) / SR * 3.2); ir = np.convolve(ir, np.ones(24) / 24, "same"); y = np.fft.irfft(np.fft.rfft(x, len(x) + n) * np.fft.rfft(ir, len(x) + n)); y /= abs(y).max(); z = np.zeros(len(y)); z[:len(x)] = x; return z * (1 - k) + y * k
def cuerda(f, t, a=.35, s=2.4):
    n = int(SR * t); T = np.arange(n) / SR; v = 1 + .003 * np.sin(T * 27 + f) * np.minimum(1, T); x = sum(np.sin(2 * np.pi * np.cumsum(f * h * v * (1 + d)) / SR + h) / h ** 1.7 for h in range(1, 9) for d in (-.0012, .0011)); return x * np.minimum(1, T / a) * np.exp(-T / s)
def piano(f, t):
    n = int(SR * t); T = np.arange(n) / SR; return sum(np.sin(2 * np.pi * f * h * np.sqrt(1 + .0004 * h * h) * T) * np.exp(-T * (1.1 + .7 * h)) / h ** 1.35 for h in range(1, 12)) * np.minimum(1, T / .004)
def pon(b, x, t): i = int(t * SR); b[i:i + len(x)] += x[:len(b) - i]
def guarda(x, n, pico=.7):
    x = x / abs(x).max() * pico; f = int(.25 * SR); x[-f:] *= np.linspace(1, 0, f); (np.clip(x, -1, 1) * 32767).astype("<i2").tofile("/tmp/s.raw"); subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "/tmp/s.raw", "-c:a", "libvorbis", "-q:a", "4", E + n + ".ogg"], check=True)
b = np.zeros(int(SR * 4.2))      # re menor que se abre a fa: algo encaja, y no consuela
for f, t, g in ((73.4, 0, 1), (110, .05, .7), (146.8, .1, .6), (174.6, .75, .55), (220, 1.1, .4)): pon(b, cuerda(f, 3.0) * g * .35, t)
for f, t in ((293.7, .0), (349.2, .42), (440, .84)): pon(b, piano(f, 2.4) * .5, t)
guarda(sala(b), "gw_saber")
b = np.zeros(int(SR * 1.9)); pon(b, piano(293.7, 1.5) * .6, 0); pon(b, piano(349.2, 1.3) * .5, .16); guarda(sala(b, .4, 1.2), "gw_ata", .5)
