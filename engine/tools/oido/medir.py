#!/usr/bin/env python3
"""Mide grabaciones del juego (GW_OIR_WAV): nivel de cada lado, lo ancho que suena y lo agudo.

  python3 medir.py <carpeta> [<carpeta_antes>]

- nivel: dB RMS de cada canal (izquierdo / derecho) y la diferencia entre ellos;
- correlación I/D: 1 = igual por los dos lados (suena «dentro de la cabeza»), 0 = distinto (envuelve);
  también por bandas (graves < 500 Hz, medios 0,5-2 kHz, agudos > 2 kHz);
- agudos: energía de 2-8 kHz menos la de 100-1000 Hz, en dB (más negativo = más apagado, como tras un muro).
"""
import os
import sys
import wave

import numpy as np


def leer(ruta):
    with wave.open(ruta, "rb") as w:
        n = w.getnframes()
        ch = w.getnchannels()
        sr = w.getframerate()
        b = w.readframes(n)
        sw = w.getsampwidth()
    dt = {1: np.int8, 2: np.int16, 4: np.int32}[sw]
    x = np.frombuffer(b, dtype=dt).astype(np.float64)
    x = x.reshape(-1, ch) if ch > 1 else np.stack([x, x], 1)
    return x / float(np.iinfo(dt).max), sr


def banda(x, sr, f0, f1):
    X = np.fft.rfft(x, axis=0)
    f = np.fft.rfftfreq(len(x), 1.0 / sr)
    X[(f < f0) | (f >= f1)] = 0
    return np.fft.irfft(X, n=len(x), axis=0)


def corr(a, b):
    a = a - a.mean()
    b = b - b.mean()
    d = np.sqrt((a * a).sum() * (b * b).sum())
    return float((a * b).sum() / d) if d > 0 else 1.0


def db(v):
    return 10.0 * np.log10(max(v, 1e-12))


def medir(ruta):
    x, sr = leer(ruta)
    if len(x) < sr // 4:
        return None
    x = x[int(sr * 0.1):]
    l, r = x[:, 0], x[:, 1]
    res = {
        "L": db((l * l).mean()), "R": db((r * r).mean()),
        "corr": corr(l, r),
    }
    for nombre, f0, f1 in (("graves", 20, 500), ("medios", 500, 2000), ("agudos", 2000, 16000)):
        y = banda(x, sr, f0, f1)
        res["c_" + nombre] = corr(y[:, 0], y[:, 1])
    hi = banda(x, sr, 2000, 8000)
    lo = banda(x, sr, 100, 1000)
    res["tilt"] = db((hi * hi).mean()) - db((lo * lo).mean())
    return res


def tabla(carpeta):
    out = {}
    for f in sorted(os.listdir(carpeta)):
        if f.endswith(".wav"):
            m = medir(os.path.join(carpeta, f))
            if m:
                out[f[:-4]] = m
    return out


def main():
    a = tabla(sys.argv[1])
    b = tabla(sys.argv[2]) if len(sys.argv) > 2 else {}
    print("%-16s %7s %7s %6s %6s %6s %6s %6s %7s" % ("sitio", "izq dB", "der dB", "I-D", "corr", "grave", "medio", "agudo", "agudos"))
    for k, m in a.items():
        print("%-16s %7.1f %7.1f %6.1f %6.2f %6.2f %6.2f %6.2f %7.1f" % (k, m["L"], m["R"], m["L"] - m["R"], m["corr"],
              m["c_graves"], m["c_medios"], m["c_agudos"], m["tilt"]))
        if k in b:
            o = b[k]
            print("%-16s %7.1f %7.1f %6.1f %6.2f %6.2f %6.2f %6.2f %7.1f" % ("  (antes)", o["L"], o["R"], o["L"] - o["R"], o["corr"],
                  o["c_graves"], o["c_medios"], o["c_agudos"], o["tilt"]))


if __name__ == "__main__":
    main()
