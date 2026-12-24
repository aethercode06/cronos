"""Las capturas de tests/gw_fotos_abel.gd → fotos en blanco y negro del carrete de Abel.  python3 fotos_abel.py <engine> <carpeta con f1..f6.jpg>"""
import sys, glob, numpy as np, cv2
E, D = sys.argv[1:3]
rng = np.random.default_rng(4)
def papel(a, n, W, H):
    g = a.astype(np.float32) / 255; g = g[..., 0] * .2 + g[..., 1] * .5 + g[..., 2] * .3
    if n == 2:                                    # el de la puerta: casi en negro, se tarda en verlo
        yy, xx = np.mgrid[0:g.shape[0], 0:g.shape[1]] / np.array([g.shape[0], g.shape[1]])[:, None, None]
        m = np.exp(-(((xx - .535) / .062) ** 4 + ((yy - .40) / .24) ** 4)); g = g * (1 - .72 * m)
    g = cv2.resize(g, (W, H), interpolation=cv2.INTER_CUBIC); g = cv2.GaussianBlur(g, (0, 0), 1.0)
    luz = cv2.GaussianBlur(np.clip(g - .6, 0, 1), (0, 0), 14); g = g + luz * .55
    lo, hi = np.percentile(g, 2), np.percentile(g, 99.3); g = np.clip((g - lo) / (hi - lo), 0, 1); g = g * g * (3 - 2 * g) * .6 + g * .4
    yy, xx = np.mgrid[-1:1:H * 1j, -1:1:W * 1j]; g *= 1 - .42 * np.clip(xx * xx * .7 + yy * yy * .8 - .25, 0, 1)
    gr = cv2.GaussianBlur(rng.normal(0, 1, (H, W)).astype(np.float32), (0, 0), .85); g = g + gr * .085 * (.35 + g * (1 - g) * 2.6)
    for _ in range(2):                            # motas y pelos del papel
        x, y = rng.integers(20, W - 20), rng.integers(20, H - 20); an = np.cumsum(rng.normal(0, .22, 26)) + rng.uniform(0, 6.28); pts = np.cumsum(np.stack([np.cos(an), np.sin(an)], 1) * 2.4, 0) + [x, y]; cv2.polylines(g, [pts.astype(np.int32)], False, float(rng.uniform(.75, 1)), 1, cv2.LINE_AA)
    g = np.clip(g, 0, 1) * .9 + .045
    return (np.clip(np.dstack([g * .93, g * .985, g * 1.0]), 0, 1) * 255).astype(np.uint8)
for n in range(1, 7):
    f = sorted(glob.glob(f"{D}/fb{n}/*_f{n}.jpg") + glob.glob(f"{D}/*_f{n}.jpg"))[-1]; a = cv2.imread(f); h, w = a.shape[:2]; c = a[:, (w - 720) // 2:(w + 720) // 2]
    cv2.imwrite(f"{E}/greywood/fotos/abel_{n}.jpg", papel(c, n, 960, 720), [cv2.IMWRITE_JPEG_QUALITY, 82])
    if n == 5: cv2.imwrite(f"{E}/greywood/acertijos/foto_revelada.jpg", papel(a[:, (w - 588) // 2:(w + 588) // 2], n, 940, 862), [cv2.IMWRITE_JPEG_QUALITY, 82])
