"""La mano de los menús de GREYWOOD: papel de verdad (ambientCG, CC0), pincel seco sobre el grano de ese papel, bordes rasgados y el
título con ramas. Uso: tinta.py <carpeta con Paper00N/> <carpeta de letras .ttf> <salida> [solo=a,b]
Todo lo que es tinta sale en blanco con alfa: el color se lo pone el juego."""
import sys, os, math, random
import numpy as np, cv2, cairocffi as cairo
from scipy.spatial import cKDTree
from PIL import Image, ImageDraw, ImageFont
TX, FU, SAL = sys.argv[1:4]
SOLO = next((a[5:].split(',') for a in sys.argv if a.startswith('solo=')), None)
os.makedirs(SAL, exist_ok=True)
R = np.random.default_rng(1924); random.seed(1924)

def lee(n, k='color', g=False):
    a = cv2.imread(f'{TX}/{n}/{k}.jpg', 0 if g else 1).astype(np.float32) / 255
    return a
def ruido(h, w, esc, oct=4, seed=0):
    r = np.random.default_rng(seed); s = np.zeros((h, w), np.float32); a = 1.0; t = 0
    for o in range(oct):
        e = max(1.0, esc / 2 ** o); g = r.random((int(h / e) + 4, int(w / e) + 4)).astype(np.float32)
        s += a * cv2.resize(g, (w + int(e * 3), h + int(e * 3)), interpolation=cv2.INTER_CUBIC)[:h, :w]; t += a; a *= 0.5
    return s / t
def tesela(a, h, w, ox=0, oy=0):
    a = np.roll(a, (oy, ox), (0, 1)); n = (h // a.shape[0] + 1, w // a.shape[1] + 1) + (1,) * (a.ndim - 2)
    return np.tile(a, n)[:h, :w]
def ss(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
GRANO = lee('Paper001', 'height', True); GRANO = (GRANO - cv2.GaussianBlur(GRANO, (0, 0), 14)); GRANO = np.clip(GRANO / (GRANO.std() * 4) + 0.5, 0, 1)
def guarda(n, a, rgb=None):
    if a.ndim == 2:
        o = np.dstack([np.full_like(a, 255)] * 3 + [np.clip(a, 0, 1) * 255])
    else: o = a
    cv2.imwrite(f'{SAL}/{n}.png', o.astype(np.uint8)); print(n, o.shape)

# ------------------------------------------------------------------------------------------------ el pincel
def pincel(pts, h, w, ancho, seco=0.5, seed=1, punta=(0.05, 0.25), tiembla=1.0):
    """Un trazo por la línea `pts`: cerdas con más o menos tinta, que se va gastando, sobre el grano del papel."""
    pts = np.array(pts, np.float32); d = np.r_[0, np.cumsum(np.hypot(*np.diff(pts, axis=0).T))]
    L = d[-1]; n = int(L * 1.5); s = np.linspace(0, L, n)
    x = np.interp(s, d, pts[:, 0]); y = np.interp(s, d, pts[:, 1])
    for q in (x, y): q[:] = cv2.GaussianBlur(q.reshape(1, -1), (0, 0), 6, borderType=cv2.BORDER_REPLICATE).ravel()
    tx = np.gradient(x); ty = np.gradient(y); m = np.hypot(tx, ty) + 1e-6; tx /= m; ty /= m
    r = np.random.default_rng(seed)
    b = cv2.resize(r.random((1, max(3, int(L / 70)))).astype(np.float32), (n, 1), interpolation=cv2.INTER_CUBIC).ravel() - 0.5
    x -= ty * b * ancho * 0.16 * tiembla; y += tx * b * ancho * 0.16 * tiembla
    Y, X = np.mgrid[0:h, 0:w]; P = np.c_[X.ravel(), Y.ravel()]
    dist, i = cKDTree(np.c_[x, y]).query(P, distance_upper_bound=ancho * 0.8, workers=-1)
    ok = np.isfinite(dist); u = np.zeros(h * w, np.float32); v = np.full(h * w, 9.0, np.float32)
    ii = i[ok]; u[ok] = s[ii] / L; v[ok] = ((P[ok, 0] - x[ii]) * -ty[ii] + (P[ok, 1] - y[ii]) * tx[ii]) / (ancho / 2)
    u = u.reshape(h, w); v = v.reshape(h, w)
    al = np.zeros(h * w, np.float32); al[ok] = (P[ok, 0] - x[ii]) * tx[ii] + (P[ok, 1] - y[ii]) * ty[ii]; al = np.abs(al.reshape(h, w))
    pres = 1 - 0.28 * cv2.resize(r.random((1, max(3, int(L / 90)))).astype(np.float32), (1024, 1), interpolation=cv2.INTER_CUBIC).ravel()
    p = pres[np.clip((u * 1023).astype(int), 0, 1023)] * ss(u, -0.01, punta[0]) ** 0.5 * (1 - ss(u, 1 - punta[1], 1.01)) ** 0.45
    nb = int(ancho * 0.55) + 6
    cerda = r.random((nb, 1)) * 0.6 + r.random((nb, 14)) * 0.4
    cerda = cv2.resize(cerda.astype(np.float32), (1024, 256), interpolation=cv2.INTER_CUBIC)
    c = cerda[np.clip(((v + 1) / 2 * 255).astype(int), 0, 255), np.clip((u * 1023).astype(int), 0, 1023)]
    borde = 1 - ss(np.abs(v), p * 0.86, p * 1.0 + 0.02)
    carga = 1.25 - seco * (0.35 + 1.0 * u) - 0.25 * np.abs(v)
    g = tesela(GRANO, h, w, seed * 37 % 900, seed * 91 % 900)
    a = ss(carga * 0.62 + c * 0.62 - g * 0.55, 0.16 + 0.12 * seco, 0.34 + 0.12 * seco) * borde
    punta_r = 0.35 * ancho * np.sqrt(np.clip(1 - np.minimum(np.abs(v), 1) ** 2, 0, 1)) * (0.6 + 0.8 * c)      # el pincel apoya redondo
    a *= 1 - ss(al, punta_r, punta_r + 1.5)
    return a.astype(np.float32)
def linea(x0, y0, x1, y1, curva=0, n=30):
    t = np.linspace(0, 1, n); return np.c_[x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + np.sin(t * math.pi) * curva]

def trazos():
    for k in range(4):          # subrayados: la tinta roja bajo lo que se toca
        guarda(f'trazo_{k}', pincel(linea(24, 34 + k * 2, 616, 30 - k * 3, [6, -5, 8, -7][k]), 64, 640, [26, 22, 30, 20][k], 0.62, 11 + k, (0.03, 0.3)))
    guarda('barra', pincel(linea(18, 24, 750, 24, 3), 48, 768, 26, 0.45, 40, (0.02, 0.1)))
def aros():
    for k in range(4):          # un aro a mano: no cierra donde empezó
        t = np.linspace(-1.9 + k * 1.3, -1.9 + k * 1.3 + math.tau * [1.08, 1.04, 1.12, 1.06][k], 140)
        r = 226 + np.sin(t * 2 + k) * 5 + np.linspace(0, [-13, 10, -10, 12][k], 140)
        guarda(f'aro_{k}', cv2.resize(pincel(np.c_[256 + np.cos(t) * r, 256 + np.sin(t) * r * [0.985, 1, 0.99, 1][k]], 512, 512, [15, 13, 17, 14][k], 0.6, 50 + k, (0.03, 0.16)), (256, 256), interpolation=cv2.INTER_AREA))
    # lo de dentro del botón: una aguada, no un círculo de regla
    Y, X = np.mgrid[0:256, 0:256]; d = np.hypot(X - 128, Y - 128) / 108
    n = ruido(256, 256, 60, 5, 7)
    guarda('aguada', (1 - ss(d + (n - 0.5) * 0.24, 0.86, 1.02)) * (0.72 + 0.5 * (n - 0.3)))
def flecha():
    a = np.zeros((256, 256), np.float32)
    for p, an, sd in [([(128, 222), (126, 160), (130, 100), (128, 38)], 27, 71), ([(133, 30), (108, 68), (80, 104), (56, 122)], 27, 72), ([(124, 32), (148, 66), (176, 100), (202, 118)], 27, 73)]:
        a = np.maximum(a, pincel(p, 256, 256, an, 0.3, sd, (0.02, 0.12), 0.5))
    guarda('flecha', a)
    b = np.maximum(pincel([(130, 40), (126, 100), (129, 152)], 256, 256, 30, 0.3, 74, (0.02, 0.1), 0.5), pincel([(122, 200), (134, 206), (126, 214)], 256, 256, 32, 0.1, 75, (0.01, 0.05), 0.3))
    guarda('aviso', b)
def manchas():
    # detrás de las frases: una pasada ancha de tinta aguada, con cerdas en las puntas
    h, w = 160, 1024; a = np.zeros((h, w), np.float32)
    for y0, an, sd, x0, x1 in [(52, 74, 81, 26, 990), (100, 78, 82, 44, 1004), (76, 90, 83, 14, 960)]:
        a = np.maximum(a, pincel(linea(x0, y0, x1, y0 + 4, 5), h, w, an, 0.3, sd, (0.02, 0.07), 0.6))
    a = np.maximum(a, cv2.GaussianBlur(a, (0, 0), 3) * 0.9)
    guarda('mancha', cv2.GaussianBlur(a, (0, 0), 0.8) * (0.86 + 0.14 * ruido(h, w, 90, 4, 3)))
    # el lado del menú: aguada negra que se come la imagen, con el borde a pinceladas
    h, w = 512, 1024; b = np.zeros((h, w), np.float32); r = np.random.default_rng(5)
    for i, y in enumerate(np.linspace(-10, h + 10, 13)):
        b = np.maximum(b, pincel(linea(-80, y + r.uniform(-8, 8), r.uniform(560, 960), y + r.uniform(-26, 26), r.uniform(-14, 14)), h, w, r.uniform(74, 104), 0.62, 200 + i, (0.0, 0.42), 0.8))
    x = np.linspace(0, 1, w)[None]
    b = np.maximum(b, 1 - ss(x + (ruido(h, w, 160, 5, 9) - 0.5) * 0.3, 0.34, 0.66))
    guarda('lado', cv2.GaussianBlur(b, (0, 0), 1.2))
# ------------------------------------------------------------------------------------------------ el papel
def papel(h, w, seed, tono=(0.80, 0.73, 0.60), arruga=0.9, sucio=1.0, dobleces=()):
    n5 = lee('Paper005', 'normal'); n3 = lee('Paper003', 'normal'); g = lee('Paper002')
    e = 1.25; r = np.random.default_rng(seed); ox, oy = r.integers(0, 1000, 2)
    n5 = tesela(cv2.resize(n5, None, fx=e, fy=e), h, w, ox, oy); n3 = tesela(n3, h, w, oy, ox)
    # luz desde arriba a la izquierda (BGR: 2 = x, 1 = y)
    luz = ((n5[..., 1] - 0.5) * 0.9 - (n5[..., 2] - 0.5) * 0.9) * arruga + ((n3[..., 1] - 0.5) - (n3[..., 2] - 0.5)) * 0.5
    gr = tesela(g, h, w, oy, oy).mean(2); gr = gr / cv2.GaussianBlur(gr, (0, 0), 20)
    c = np.array(tono[::-1], np.float32)[None, None] * np.ones((h, w, 1), np.float32)
    m = ruido(h, w, 380, 5, seed); c *= (0.84 + 0.3 * m)[..., None]
    c *= (1 + luz * 0.95)[..., None] * (gr ** 1.6)[..., None]
    Y, X = np.mgrid[0:h, 0:w].astype(np.float32)
    # los bordes, sobados y amarillos
    b = np.minimum(np.minimum(X, w - X), np.minimum(Y, h - Y)) / 90 + (ruido(h, w, 120, 5, seed + 1) - 0.5) * 1.6
    k = (1 - ss(b, 0, 1))[..., None] * 0.5 * sucio; c = c * (1 - k) + c * np.array([0.42, 0.6, 0.78]) * k
    # gotas de agua secas: el cerco es más oscuro que el centro
    for i in range(int(5 * sucio)):
        x0, y0, R0 = r.uniform(0, w), r.uniform(0, h), r.uniform(26, 130)
        d = np.hypot(X - x0, Y - y0) / R0 + (ruido(h, w, R0 * 0.9, 4, seed + 20 + i) - 0.5) * 0.55
        ce = np.exp(-((d - 1) / 0.035) ** 2) * 0.16 + (1 - ss(d, 0.9, 1.0)) * 0.06
        c *= 1 - ce[..., None] * np.array([1.2, 0.95, 0.7])
    for (eje, q) in dobleces:
        t = (X / w if eje == 'x' else Y / h) - q; t = t * (w if eje == 'x' else h) + (ruido(h, w, 200, 3, seed + 40) - 0.5) * 3
        c *= (1 - 0.32 * np.exp(-(t / 1.6) ** 2) + 0.12 * np.exp(-((t - 4) / 3) ** 2) - 0.07 * np.exp(-((t + 10) / 14) ** 2))[..., None]
    # motas
    mo = (ruido(h, w, 3.2, 1, seed + 60) > 0.985).astype(np.float32); c *= 1 - 0.24 * cv2.GaussianBlur(mo, (0, 0), 0.7)[..., None]
    return np.clip(c, 0, 1)
def rasga(c, m, seed, lados='tblr', sombra=True):
    """Bordes arrancados a mano: por debajo asoma la fibra clara."""
    h, w = c.shape[:2]; Y, X = np.mgrid[0:h, 0:w].astype(np.float32)
    n1 = (ruido(h, w, 150, 3, seed) - 0.5) * m * 1.5 + (ruido(h, w, 22, 4, seed + 1) - 0.5) * 11
    n2 = (ruido(h, w, 34, 4, seed + 2) - 0.35) * 20
    g = 1e9
    for l, d in (('t', Y), ('b', h - 1 - Y), ('l', X), ('r', w - 1 - X)):
        g = np.minimum(g, d - (m if l in lados else 6))
    fib = ss(g + n1 + np.maximum(n2, 0), -1, 1); cara = ss(g + n1, -1, 1.5)
    f = tesela(GRANO, h, w); claro = np.array([0.74, 0.82, 0.87]) * (0.82 + 0.3 * f)[..., None]
    o = c * cara[..., None] + claro * (1 - cara[..., None]) * 0.94
    a = fib
    if sombra:
        s = cv2.GaussianBlur(np.roll(fib, (6, 3), (0, 1)), (0, 0), 7) * 0.6; t = a + s * (1 - a)
        o = o * (a / np.maximum(t, 1e-4))[..., None]; a = t
    return np.dstack([np.clip(o, 0, 1) * 255, np.clip(a, 0, 1) * 255])
def sangre(c, x0, y0, R0, seed):
    h, w = c.shape[:2]; Y, X = np.mgrid[0:h, 0:w].astype(np.float32); r = np.random.default_rng(seed)
    a = np.zeros((h, w), np.float32); D = np.full((h, w), 9.0, np.float32)
    nn = (ruido(h, w, 16, 3, seed + 3) - 0.5) * 0.5
    dir0 = r.uniform(0, math.tau)
    for i in range(85):
        an = dir0 + r.normal(0, 0.75); di = abs(r.normal(0, 1)) * R0 * 1.7; q = R0 * r.uniform(0.012, 0.075) ** 1.15 * math.exp(-di / R0 / 1.7) + 0.7
        if i < 3: di = R0 * 0.12 * i; q = R0 * [0.2, 0.13, 0.1][i]
        u = (X - x0 - math.cos(an) * di); v = (Y - y0 - math.sin(an) * di)
        ur = (u * math.cos(an) + v * math.sin(an)) / (1 + di / R0 * 0.38); vr = -u * math.sin(an) + v * math.cos(an)
        D = np.minimum(D, np.hypot(ur, vr) / q + nn * min(1.0, q / 6))
    a = 1 - ss(D, 0.9, 1.06); filo = np.exp(-((D - 0.9) / 0.12) ** 2)      # seca: el borde queda más oscuro
    k = (a * (0.62 + 0.3 * filo))[..., None]
    return c * (1 - k) + np.array([0.03, 0.045, 0.2]) * k
def papeles():
    cv2.imwrite(f'{SAL}/x.jpg', np.zeros((2, 2, 3)))
    os.remove(f'{SAL}/x.jpg')
    guarda('nota', rasga(papel(300, 1000, 3, (0.70, 0.63, 0.50), 1.0, 0.8), 26, 5))                                 # la misión (se estira por el centro)
    hoja = papel(760, 1300, 8, (0.79, 0.72, 0.585), 0.8, 1.0, [('y', 0.5), ('x', 0.333), ('x', 0.667)])
    guarda('hoja', rasga(sangre(hoja, 1130, 640, 84, 4), 20, 9, 'b'))                                                # las cartas
    d = papel(860, 1720, 15, (0.77, 0.70, 0.565), 0.55, 1.2)
    h, w = d.shape[:2]; x = np.arange(w)[None]
    lomo = np.exp(-((x - 62) / 40.0) ** 2) * 0.5 + np.exp(-((x - 62) / 4.0) ** 2) * 0.35
    d = d * (1 - lomo[..., None])
    for y in range(96, h - 40, 45):          # el rayado del cuaderno, casi borrado
        yy = y + (ruido(1, w, 300, 2, y) - 0.5) * 2.4; Y = np.arange(h)[:, None]
        d *= 1 - (np.exp(-((Y - yy) / 0.9) ** 2) * 0.17 * (0.5 + 0.7 * ruido(1, w, 60, 3, y + 1)))[..., None] * np.array([0.35, 0.7, 1.0])
    d = sangre(d, 1560, 110, 60, 12)
    cv2.imwrite(f'{SAL}/cuaderno.jpg', (d * 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 90]); print('cuaderno', d.shape)
    guarda('etiqueta', rasga(papel(150, 420, 21, (0.74, 0.67, 0.53), 1.0, 0.8), 15, 23))                              # las pestañas del diario
# ------------------------------------------------------------------------------------------------ el título
def titulo():
    W, H = 1700, 640; im = Image.new('L', (W, H), 0); dr = ImageDraw.Draw(im); f = ImageFont.truetype(f'{FU}/IMFeENrm28P.ttf', 262)
    txt = 'GREYWOOD'; x = 60; pos = []; r = random.Random(7)
    an = sum(f.getlength(c) for c in txt); k = (W - 120 - an) / (len(txt) - 1)
    for i, c in enumerate(txt):            # cada letra, puesta a mano
        q = Image.new('L', (W, H), 0); ImageDraw.Draw(q).text((x, 236 + r.uniform(-5, 7)), c, font=f, fill=255)
        q = q.rotate(r.uniform(-1.3, 1.3), center=(x + 80, 400), resample=Image.BICUBIC)
        im = Image.fromarray(np.maximum(np.array(im), np.array(q))); pos.append((x, f.getlength(c))); x += f.getlength(c) + k
    a = np.array(im).astype(np.float32) / 255
    s = cairo.ImageSurface(cairo.FORMAT_A8, W, H); ct = cairo.Context(s); ct.set_line_cap(cairo.LINE_CAP_ROUND)
    def rama(x, y, ang, L, g, n):
        """Una rama seca: se tuerce, adelgaza y se bifurca."""
        paso = 7.0; m = int(L / paso)
        for i in range(m):
            t = i / m; ang += r.gauss(0, 0.11) + (0.0 if n else (-math.pi / 2 - ang) * 0.01); gg = g * (1 - t) ** 0.8 + 0.8
            nx, ny = x + math.cos(ang) * paso, y + math.sin(ang) * paso
            ct.set_line_width(gg); ct.move_to(x, y); ct.line_to(nx, ny); ct.stroke(); x, y = nx, ny
            if n < 4 and t > 0.16 and r.random() < 0.15:
                rama(x, y, ang + r.choice([-1, 1]) * r.uniform(0.45, 1.0), L * (1 - t) * r.uniform(0.35, 0.72), gg * 0.66, n + 1)
    ys = np.array(a > 0.5)
    def sube(px, ang, L, g):               # nace del borde de arriba de la letra
        col = np.where(ys[:, int(px)])[0]
        if len(col): rama(px, col[0] + 8, ang, L, g, 0)
    def baja(px, L, g, ang=math.pi / 2):   # raíces: del pie de la letra
        col = np.where(ys[:, int(px)])[0]
        if len(col):
            for _ in range(3): rama(px + r.uniform(-9, 9), col[-1] - 6, ang + r.uniform(-0.8, 0.8), L * r.uniform(0.5, 1.0), g * 0.8, 1)
    p = lambda i, u: pos[i][0] + pos[i][1] * u
    sube(p(3, 0.1), -2.1, 210, 12); sube(p(3, 0.9), -0.95, 170, 10); sube(p(4, 0.06), -1.9, 150, 9); sube(p(4, 0.95), -1.05, 230, 12); sube(p(7, 0.22), -1.35, 120, 8); sube(p(0, 0.45), -2.0, 120, 8)
    baja(p(1, 0.2), 80, 7); baja(p(3, 0.5), 105, 9); baja(p(7, 0.2), 78, 7)
    br = np.frombuffer(s.get_data(), np.uint8).reshape(H, s.get_stride())[:, :W].astype(np.float32) / 255
    a = np.maximum(a, br)
    # tinta gastada: muerde el borde y se levanta por zonas, con el grano del papel
    g = tesela(GRANO, H, W); n = ruido(H, W, 190, 5, 31); b = cv2.GaussianBlur(a, (0, 0), 2.2)
    a = ss(b + (ruido(H, W, 9, 3, 32) - 0.5) * 0.24, 0.42, 0.56) * (1 - ss(g * 0.5 + n * 0.95, 0.86, 1.06) * 0.8)
    guarda('titulo', a)
T = {'trazos': trazos, 'aros': aros, 'flecha': flecha, 'manchas': manchas, 'papeles': papeles, 'titulo': titulo}
for k, fn in T.items():
    if not SOLO or k in SOLO: fn()
