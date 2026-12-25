#!/usr/bin/env python3
"""De una imagen del juego a un dibujo de Evan, a lápiz blando en el cuaderno: contorno que tiembla y se repasa, sombra a rayas en varias
direcciones que sigue la forma, y borrones. Uso: lapiz.py <entrada> <salida.png> [x0,y0,x1,y1 (0-1)] [luz] [semilla] [ancho] [rojo]
(salida .jpg y rojo = 2: al revés, tiza clara sobre negro y lo rojo en rojo: las láminas de los finales)
(rojo = 1: la sangre y las cintas, con lápiz rojo)
Sale en gris con transparencia (grafito): en el diario va encima del papel."""
import sys, numpy as np, cv2
def ruido(h, w, e, r, oct=3):
    a = np.zeros((h, w), np.float32); k = 1.0; t = 0
    for i in range(oct):
        n = r.random((max(2, int(h / e) + 2), max(2, int(w / e) + 2))).astype(np.float32)
        a += cv2.resize(n, (w, h), interpolation=cv2.INTER_CUBIC) * k; t += k; k *= 0.5; e = max(2, e / 2)
    return a / t
def rayas(h, w, ang, paso, r, largo=70):
    """Un campo de rayas de lápiz: ruido estirado en una dirección (cada raya tiene principio y fin)."""
    d = int(np.hypot(h, w)) + 8
    n = r.random((int(d / paso) + 2, int(d / largo) + 3)).astype(np.float32)
    y = np.arange(d, dtype=np.float32)
    c = np.cos(y / paso * 2 * np.pi)[:, None] * 0.5 + 0.5                      # el perfil de cada raya
    amp = cv2.resize(n, (d, d), interpolation=cv2.INTER_LINEAR)
    a = np.repeat(c, d, 1) * (0.45 + 0.75 * amp)
    mx, my = np.meshgrid(np.arange(d, dtype=np.float32), y)                     # las rayas no son rectas: curva de muñeca
    a = cv2.remap(a, mx, my + np.sin(mx / 95 + r.random() * 6) * 2.2 + (ruido(d, d, 60, r) - 0.5) * 9, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
    M = cv2.getRotationMatrix2D((d / 2, d / 2), ang, 1.0)
    a = cv2.warpAffine(a, M, (d, d), borderMode=cv2.BORDER_REFLECT)
    y0, x0 = (d - h) // 2, (d - w) // 2
    return np.clip(a[y0:y0 + h, x0:x0 + w], 0, 1)
def dibuja(im, luz=1.0, sem=1, ancho=1100):
    r = np.random.default_rng(sem); k = ancho / im.shape[1]
    im = cv2.resize(im, None, fx=k, fy=k, interpolation=cv2.INTER_AREA if k < 1 else cv2.INTER_CUBIC)
    h, w = im.shape[:2]
    for _ in range(2): im = cv2.bilateralFilter(im, 9, 38, 9)
    g = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY)
    g = cv2.createCLAHE(3.2, (4, 4)).apply(g).astype(np.float32) / 255
    lo, hi = np.percentile(g, [3, 97]); g = np.clip((g - lo) / (hi - lo + 1e-4), 0, 1) ** (0.72 / luz)
    # contorno: diferencia de gaussianas, con dos pasadas movidas (el repaso)
    def dog(s, p):
        a = cv2.GaussianBlur(g, (0, 0), s); b = cv2.GaussianBlur(g, (0, 0), s * 1.6)
        return np.clip((b - a) * p, 0, 1)
    borde = np.clip(dog(1.5, 15) * 0.9 + dog(3.2, 10) * 0.8, 0, 1); borde = np.clip((borde - 0.16) * 1.5, 0, 1)
    mx, my = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32)); L = np.zeros((h, w), np.float32)
    for i, f in enumerate([1.0, 0.7, 0.45]):
        dx = (ruido(h, w, 46, r) - 0.5) * (5 + 5 * i) + r.uniform(-1, 1) * i * 1.4; dy = (ruido(h, w, 46, r) - 0.5) * (5 + 5 * i) + r.uniform(-1, 1) * i * 1.4
        L = np.maximum(L, cv2.remap(borde, mx + dx, my + dy, cv2.INTER_LINEAR) * f)
    # sombra: cuatro capas de rayas, cada una entra donde está más oscuro
    s = 1 - cv2.GaussianBlur(g, (0, 0), 2.4); S = np.zeros((h, w), np.float32)
    for umb, ang, paso, f in [(0.30, 38, 6.4, 0.42), (0.52, 52, 5.4, 0.55), (0.70, -35, 5.8, 0.6), (0.84, 8, 4.6, 0.75)]:
        m = np.clip((s - umb + (ruido(h, w, 90, r) - 0.5) * 0.16) * 5.5, 0, 1)
        S = 1 - (1 - S) * (1 - m * np.clip(rayas(h, w, ang + r.uniform(-5, 5), paso, r) * 1.35 - 0.22, 0, 1) * f)
    difu = np.clip((s - 0.45) * 0.55, 0, 0.36)                                  # pasado con el dedo
    a = 1 - (1 - np.clip(L * 0.95, 0, 1)) * (1 - S) * (1 - difu)
    grano = ruido(h, w, 2.2, r, 2); a = np.clip(a * (0.62 + 0.75 * grano), 0, 1)  # el grano del papel se lleva parte
    # el dibujo no llega a los bordes: se deshace en rayas
    X = np.minimum(mx, w - 1 - mx) / w; Y = np.minimum(my, h - 1 - my) / w
    v = np.minimum(X, Y) + (ruido(h, w, 120, r) - 0.5) * 0.09 + (rayas(h, w, 40, 13, r, 160) - 0.5) * 0.035
    a *= np.clip((v - 0.022) / 0.03, 0, 1)
    return a
if __name__ == '__main__':
    im = cv2.imread(sys.argv[1]); h, w = im.shape[:2]
    if len(sys.argv) > 3 and sys.argv[3] != '-':
        x0, y0, x1, y1 = map(float, sys.argv[3].split(',')); x0, y0, x1, y1 = (x0 / w, y0 / h, x1 / w, y1 / h) if x1 > 1.5 else (x0, y0, x1, y1); im = im[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)]
    tiza = len(sys.argv) > 7 and sys.argv[7] == '2'
    if tiza:
        g = float(sys.argv[4]); orig = im; f = im.astype(np.float32) / 255
        im = (255 - 255 * np.clip(f.max(2, keepdims=True).repeat(3, 2) * g, 0, 1) ** 0.75).astype(np.uint8); sys.argv[4] = '1'
    a = dibuja(im, float(sys.argv[4]) if len(sys.argv) > 4 else 1.0, int(sys.argv[5]) if len(sys.argv) > 5 else 1, int(sys.argv[6]) if len(sys.argv) > 6 else 1100)
    o = np.zeros(a.shape + (4,), np.uint8); o[..., :3] = (46, 40, 38)
    if len(sys.argv) > 7 and sys.argv[7] == '1':
        g = cv2.resize(im, (a.shape[1], a.shape[0]), interpolation=cv2.INTER_AREA).astype(np.float32); B, G, R = g[..., 0], g[..., 1], g[..., 2]
        m = np.clip((R - 1.9 * np.maximum(G, B) - 6) / 14, 0, 1) * np.clip((R - 34) / 20, 0, 1)
        m = cv2.GaussianBlur(cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)), (0, 0), 1.6)
        r = np.random.default_rng(9); h, w = a.shape; t = np.clip(0.35 + 0.65 * rayas(h, w, 38, 5.5, r) + 0.35 * rayas(h, w, 55, 7, r) - 0.25, 0, 1)
        k = np.clip(m * 1.5, 0, 1); o[..., :3] = (np.array([46, 40, 38]) * (1 - k[..., None]) + np.array([24, 20, 158]) * k[..., None]).astype(np.uint8)
        a = np.maximum(a * (1 - 0.45 * k), k * t * 0.92)
    o[..., 3] = (a * 255).astype(np.uint8); cv2.imwrite(sys.argv[2], o)
    if tiza:
        g = cv2.GaussianBlur(cv2.resize(orig, (a.shape[1], a.shape[0]), interpolation=cv2.INTER_AREA), (0, 0), 2).astype(np.float32); B, G, R = g[..., 0], g[..., 1], g[..., 2]
        k = np.clip((R - 1.55 * np.maximum(G, B) - 4) / 26, 0, 1)[..., None]
        c = np.array([196, 214, 224]) * (1 - k) + np.array([32, 30, 196]) * k
        cv2.imwrite(sys.argv[2], (np.array([12, 11, 11]) * (1 - a[..., None]) + c * a[..., None]).astype(np.uint8), [1, 88])
