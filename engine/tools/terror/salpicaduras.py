import numpy as np, sys
from PIL import Image, ImageFilter
def ruido(w, h, esc, rnd):
    g = rnd.random((h // esc + 2, w // esc + 2))
    im = Image.fromarray((g * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    return np.asarray(im, dtype=np.float32) / 255.0
def splat(sem, N=1024):
    rnd = np.random.default_rng(sem)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    cx, cy = N * 0.5 + rnd.uniform(-30, 30), N * 0.5 + rnd.uniform(-30, 30)
    ang = np.arctan2(yy - cy, xx - cx)
    r = np.hypot(xx - cx, yy - cy)
    # gota principal irregular (radio modulado por armónicos)
    R = N * 0.11
    mod = np.zeros_like(ang)
    for k in range(2, 14):
        mod += rnd.uniform(0, 1.0 / k) * np.cos(k * ang + rnd.uniform(0, 6.28))
    a = (r < R * (1 + 0.5 * mod)).astype(np.float32)
    # dedos/espinas que salen del centro
    for _ in range(rnd.integers(14, 24)):
        t = rnd.uniform(0, 6.28); L = R * rnd.uniform(1.3, 3.2); w = R * rnd.uniform(0.05, 0.16)
        d = np.abs(np.sin(ang - t)) * r
        along = np.cos(ang - t) * r
        width = w * np.clip(1 - along / L, 0, 1)
        a = np.maximum(a, ((d < width) & (along > 0) & (along < L)).astype(np.float32))
        # gota al final del dedo
        ex, ey = cx + np.cos(t) * L, cy + np.sin(t) * L
        a = np.maximum(a, (np.hypot(xx - ex, yy - ey) < w * rnd.uniform(1.0, 1.8)).astype(np.float32))
    # gotitas satélite alargadas hacia fuera, con cola hacia el centro
    for _ in range(rnd.integers(120, 200)):
        t = rnd.uniform(0, 6.28); dist = R * rnd.uniform(1.4, 4.2) ** 1.0
        s = R * rnd.uniform(0.015, 0.07) * (1.6 - dist / (R * 4.2))
        px, py = cx + np.cos(t) * dist, cy + np.sin(t) * dist
        u = (xx - px) * np.cos(t) + (yy - py) * np.sin(t)
        v = -(xx - px) * np.sin(t) + (yy - py) * np.cos(t)
        el = 1.0 + dist / R * 0.55
        blob = (u / (s * el)) ** 2 + (v / s) ** 2 < 1
        cola = (u < 0) & (u > -s * el * 2.2) & (np.abs(v) < s * 0.35 * (1 + u / (s * el * 2.2)))
        a = np.maximum(a, (blob | cola).astype(np.float32))
    a = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6)), dtype=np.float32) / 255
    a = np.clip((a - 0.35) * 3.0, 0, 1)
    # color: centro más espeso y oscuro, bordes más finos (más claros y algo transparentes), secado marrón
    n1 = ruido(N, N, 24, rnd); n2 = ruido(N, N, 6, rnd)
    espesor = np.clip(1.0 - r / (R * 2.4), 0, 1) * 0.6 + 0.4 * n1
    base = np.array([58, 3, 3], np.float32)
    fino = np.array([118, 8, 6], np.float32)
    seco = np.array([58, 22, 12], np.float32)
    col = fino[None, None] * (1 - espesor[..., None]) + base[None, None] * espesor[..., None]
    col = col * (1 - 0.2 * n2[..., None]) + seco[None, None] * 0.2 * n2[..., None]
    col *= (0.8 + 0.25 * ruido(N, N, 3, rnd))[..., None]
    alfa = a * (0.72 + 0.28 * espesor) * (0.85 + 0.15 * n2)
    out = np.dstack([np.clip(col, 0, 255), alfa * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA").resize((512, 512), Image.LANCZOS)
for i, sem in enumerate([11, 29, 47]):
    splat(sem).save(f"{sys.argv[1]}/sangre_salpicadura_{i+1}.png")
