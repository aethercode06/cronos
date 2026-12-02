import numpy as np, sys
from PIL import Image, ImageFilter
def ruido(w, h, esc, rnd):
    g = rnd.random((h // esc + 2, w // esc + 2))
    im = Image.fromarray((g * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    return np.asarray(im, dtype=np.float32) / 255.0
def suave(a, r):
    return np.asarray(Image.fromarray((np.clip(a,0,1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), dtype=np.float32) / 255
def charco(sem, N=1024):
    rnd = np.random.default_rng(sem)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    campo = np.zeros((N, N), np.float32)
    # varios lóbulos que se juntan (un charco que se ha extendido por el suelo)
    for _ in range(rnd.integers(4, 8)):
        cx, cy = rnd.uniform(0.3, 0.7) * N, rnd.uniform(0.3, 0.7) * N
        rx, ry = rnd.uniform(0.08, 0.2) * N, rnd.uniform(0.06, 0.16) * N
        t = rnd.uniform(0, 3.14)
        u = (xx - cx) * np.cos(t) + (yy - cy) * np.sin(t)
        v = -(xx - cx) * np.sin(t) + (yy - cy) * np.cos(t)
        campo += np.exp(-((u / rx) ** 2 + (v / ry) ** 2) * 1.6)
    campo += (ruido(N, N, 64, rnd) - 0.5) * 0.35 + (ruido(N, N, 16, rnd) - 0.5) * 0.12
    borde = np.clip((campo - 0.55) * 14, 0, 1)
    borde = suave(borde, 1.2)
    # gotitas sueltas alrededor
    for _ in range(rnd.integers(10, 24)):
        cx, cy = rnd.uniform(0.15, 0.85) * N, rnd.uniform(0.15, 0.85) * N
        r = rnd.uniform(2, 9)
        borde = np.maximum(borde, suave((np.hypot(xx - cx, yy - cy) < r).astype(np.float32), 1.0))
    prof = np.clip((campo - 0.55) * 1.4, 0, 1)
    n2 = ruido(N, N, 8, rnd)
    oscuro = np.array([38, 2, 2], np.float32)
    borde_c = np.array([92, 8, 6], np.float32)
    col = borde_c[None, None] * (1 - prof[..., None]) + oscuro[None, None] * prof[..., None]
    # borde algo seco y más oscuro (el charco se seca por fuera)
    anillo = np.clip(1 - np.abs((campo - 0.6) * 8), 0, 1) * 0.5
    col = col * (1 - anillo[..., None] * 0.35)
    col *= (0.9 + 0.15 * n2)[..., None]
    alfa = borde * (0.88 + 0.12 * prof)
    out = np.dstack([np.clip(col, 0, 255), alfa * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA").resize((512, 512), Image.LANCZOS)
def goteo(sem, N=512, H=1024):
    rnd = np.random.default_rng(sem)
    yy, xx = np.mgrid[0:H, 0:N].astype(np.float32)
    a = np.zeros((H, N), np.float32)
    # mancha arriba (salpicada contra la pared) de la que bajan chorretones
    cx = N * 0.5
    top = H * 0.12
    m = np.exp(-(((xx - cx) / (N * 0.3)) ** 2 + ((yy - top) / (H * 0.07)) ** 2) * 1.5) + (ruido(N, H, 24, rnd) - 0.5) * 0.4
    a = np.maximum(a, np.clip((m - 0.45) * 10, 0, 1))
    for _ in range(rnd.integers(5, 10)):
        x0 = cx + rnd.uniform(-0.3, 0.3) * N
        largo = rnd.uniform(0.25, 0.85) * H
        ancho = rnd.uniform(3, 9)
        y0 = top + rnd.uniform(-10, 30)
        dx = np.cumsum(rnd.normal(0, 0.15, H))
        for y in range(int(y0), min(H - 1, int(y0 + largo))):
            k = (y - y0) / largo
            w = ancho * (1 - 0.6 * k)
            xc = x0 + dx[y] * 0.3
            x1, x2 = int(max(0, xc - w)), int(min(N, xc + w))
            a[y, x1:x2] = 1.0
        # gota gorda al final
        ye = y0 + largo
        a = np.maximum(a, (np.hypot((xx - x0) / 1.0, (yy - ye) / 1.4) < ancho * 1.5).astype(np.float32))
    a = suave(a, 1.2)
    n2 = ruido(N, H, 6, rnd)
    col = np.array([70, 4, 4], np.float32)[None, None] * (0.85 + 0.25 * n2[..., None])
    out = np.dstack([np.clip(col, 0, 255), a * (0.85 + 0.15 * n2) * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA").resize((256, 512), Image.LANCZOS)
d = sys.argv[1]
for i, sem in enumerate([5, 17, 31]):
    charco(sem).save(f"{d}/sangre_charco_{i+1}.png")
for i, sem in enumerate([7, 19]):
    goteo(sem).save(f"{d}/sangre_goteo_{i+1}.png")
