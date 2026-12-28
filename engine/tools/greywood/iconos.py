"""Los dibujos de los botones de GREYWOOD (pantalla táctil) y la vela de la pantalla de carga: silueta a tinta con el borde
gastado. Todo en blanco con alfa: el color lo pone el juego. Uso: iconos.py <salida> [solo=a,b] [hoja=x.png]"""
import sys, math, os
import numpy as np, cv2, cairocffi as cairo
SAL = sys.argv[1]; SOLO = next((a[5:].split(',') for a in sys.argv if a.startswith('solo=')), None)
HOJA = next((a[5:] for a in sys.argv if a.startswith('hoja=')), None)
N = 256
def ruido(h, w, esc, oct=4, seed=0):
    r = np.random.default_rng(seed); s = np.zeros((h, w), np.float32); a = 1.0; t = 0
    for o in range(oct):
        e = max(1.0, esc / 2 ** o); g = r.random((int(h / e) + 4, int(w / e) + 4)).astype(np.float32)
        s += a * cv2.resize(g, (w + int(e * 3), h + int(e * 3)), interpolation=cv2.INTER_CUBIC)[:h, :w]; t += a; a *= 0.5
    return s / t
def ss(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
class C:
    def __init__(s, w=N, h=N):
        s.w, s.h = w, h; s.s = cairo.ImageSurface(cairo.FORMAT_A8, w, h); s.c = cairo.Context(s.s)
        s.c.set_line_cap(cairo.LINE_CAP_ROUND); s.c.set_line_join(cairo.LINE_JOIN_ROUND)
    def tinta(s, si=True): s.c.set_operator(cairo.OPERATOR_OVER if si else cairo.OPERATOR_DEST_OUT); s.c.set_source_rgba(0, 0, 0, 1)
    def l(s, pts, g=13, si=True, cierra=False, llena=False):
        """Línea suave por los puntos."""
        s.tinta(si); p = [np.array(q, float) for q in pts]; s.c.new_path(); s.c.move_to(*p[0]); n = len(p)
        for i in range(n - 1 + (1 if cierra else 0)):
            a, b = p[i % n], p[(i + 1) % n]; z = p[(i - 1) % n] if cierra or i > 0 else a; y = p[(i + 2) % n] if cierra or i < n - 2 else b
            s.c.curve_to(*(a + (b - z) / 6), *(b - (y - a) / 6), *b)
        if cierra: s.c.close_path()
        if llena: s.c.fill_preserve()
        s.c.set_line_width(g); s.c.stroke() if g > 0 else s.c.new_path()
    def r(s, pts, g=13, si=True, cierra=False, llena=False):
        """Línea recta por los puntos."""
        s.tinta(si); s.c.new_path(); s.c.move_to(*pts[0])
        for q in pts[1:]: s.c.line_to(*q)
        if cierra: s.c.close_path()
        if llena: s.c.fill_preserve()
        s.c.set_line_width(g); s.c.stroke() if g > 0 else s.c.new_path()
    def o(s, x, y, r, g=0, si=True, a0=0, a1=math.tau):
        s.tinta(si); s.c.new_path(); s.c.arc(x, y, r, a0, a1)
        if g: s.c.set_line_width(g); s.c.stroke()
        else: s.c.fill()
    def a(s): return np.frombuffer(s.s.get_data(), np.uint8).reshape(s.h, s.s.get_stride())[:, :s.w].astype(np.float32) / 255
def mano(c, x=128, y=140, e=1.0, giro=0.0, abre=1.0, pulgar=1):
    """Una mano abierta de frente, llena."""
    c.c.save(); c.c.translate(x, y); c.c.rotate(giro); c.c.scale(e * pulgar, e)
    for dx, an, L in [(-31, -0.26, 72), (-10, -0.08, 88), (12, 0.08, 82), (32, 0.27, 62)]:
        an *= abre; x0, y0 = dx, -14; c.r([(x0, y0), (x0 + math.sin(an) * L, y0 - math.cos(an) * L)], 17)
    c.l([(-38, 34), (-62, 8), (-82, -18)], 18)
    c.l([(-39, -16), (39, -16), (40, 26), (24, 62), (-24, 62), (-39, 30)], 8, cierra=True, llena=True)
    c.c.restore()
def llama(c, x, y, e=1.0, hueco=True):
    c.l([(x, y - 62 * e), (x + 20 * e, y - 22 * e), (x + 24 * e, y + 10 * e), (x + 8 * e, y + 32 * e), (x - 12 * e, y + 32 * e), (x - 25 * e, y + 8 * e), (x - 14 * e, y - 22 * e)], 5 * e, cierra=True, llena=True)
    if hueco: c.l([(x - 1 * e, y - 6 * e), (x + 9 * e, y + 10 * e), (x + 1 * e, y + 25 * e), (x - 9 * e, y + 10 * e)], 0, False, True, True)
def linterna(c):
    c.c.save(); c.c.translate(128, 128); c.c.rotate(-0.62); c.c.translate(-128, -128)
    c.r([(24, 112), (112, 112), (112, 146), (24, 146)], 9, cierra=True, llena=True)
    c.r([(116, 110), (150, 92), (150, 166), (116, 148)], 9, cierra=True, llena=True)
    c.r([(58, 129), (80, 129)], 9, False)
    for a in (-0.5, 0, 0.5): c.r([(176 + abs(a) * -8, 129 + a * 78), (232, 129 + a * 150)], 11)
    c.c.restore()
def agachar(c):
    c.o(164, 74, 25)
    c.l([(146, 108), (112, 122), (92, 158)], 34); c.l([(94, 164), (138, 158), (158, 172)], 27)      # espalda, muslo
    c.l([(158, 172), (140, 200), (136, 222)], 21); c.r([(136, 224), (166, 224)], 17)                   # pierna y pie
    c.l([(96, 170), (84, 200), (70, 222)], 21); c.r([(66, 224), (96, 224)], 17)
    c.l([(140, 116), (166, 140), (192, 134)], 16)
def levantar(c):
    c.o(128, 46, 25); c.l([(128, 92), (128, 140)], 38); c.l([(118, 146), (112, 188), (108, 226)], 21); c.l([(138, 146), (144, 188), (148, 226)], 21)
    c.l([(108, 90), (88, 122), (90, 158)], 15); c.l([(148, 90), (168, 122), (166, 158)], 15)
def usar(c): mano(c, 134, 156, 1.18, -0.08)
def lanzar(c):
    c.o(186, 74, 25); c.l([(48, 206), (70, 140), (118, 96), (146, 86)], 13)
    c.l([(82, 218), (98, 172), (134, 130), (160, 114)], 10); c.l([(26, 174), (44, 118), (90, 72)], 9)
def examinar(c):
    c.o(108, 106, 60, 15); c.r([(154, 152), (214, 212)], 24); c.l([(76, 104), (84, 82), (102, 74)], 9)
def aliento(c):          # sujetar la puerta: la hoja y la mano que la aguanta
    c.r([(60, 34), (60, 222)], 15); c.r([(60, 34), (120, 48), (120, 208), (60, 222)], 11); c.o(103, 132, 7)
    mano(c, 176, 142, 0.72, -1.25, 0.8)
def curar(c):
    c.c.save(); c.c.translate(128, 128); c.c.rotate(-0.7); c.c.translate(-128, -128)
    c.r([(48, 100), (208, 100), (208, 156), (48, 156)], 22, cierra=True, llena=True)
    c.r([(100, 90), (100, 166)], 6, False); c.r([(156, 90), (156, 166)], 6, False)
    for x in (116, 140):
        for y in (116, 140): c.o(x, y, 5, 0, False)
    c.c.restore()
def flash(c):
    c.r([(146, 22), (76, 138), (122, 138), (104, 234), (184, 108), (134, 108)], 7, cierra=True, llena=True)
def extra(c):            # hacer algo más con lo de delante: la puerta con su tabla
    c.r([(74, 30), (182, 30), (182, 226), (74, 226)], 12, cierra=True); c.o(160, 140, 8)
    c.r([(40, 112), (216, 80)], 26); c.r([(40, 186), (216, 164)], 26)
    for q in [(58, 109), (198, 83), (58, 184), (198, 166)]: c.o(*q, 5, 0, False)
def poner(c):
    c.r([(128, 34), (128, 144)], 16); c.r([(88, 108), (128, 150), (168, 108)], 16); c.l([(40, 176), (54, 216), (128, 222), (202, 216), (216, 176)], 14)
def cambiar(c):
    c.o(128, 128, 72, 15, True, -2.7, 0.1); c.o(128, 128, 72, 15, True, 0.45, 3.2)
    c.r([(218, 96), (200, 142), (164, 112)], 14); c.r([(38, 162), (55, 116), (94, 146)], 14)
def campanilla(c):
    c.l([(128, 52), (166, 74), (178, 130), (202, 178)], 0); c.l([(128, 54), (164, 72), (178, 128), (204, 178), (128, 184), (52, 178), (78, 128), (92, 72)], 9, cierra=True, llena=True)
    c.r([(128, 24), (128, 50)], 14); c.o(128, 206, 17); c.l([(98, 128), (106, 96)], 8, False)
    c.l([(224, 84), (236, 112), (234, 138)], 9); c.l([(32, 84), (20, 112), (22, 138)], 9)
def cerilla(c):
    c.r([(58, 226), (136, 128)], 14); llama(c, 154, 90, 1.25)
def proteger(c):
    llama(c, 112, 118, 1.3); c.l([(206, 52), (222, 120), (200, 190), (142, 218), (76, 216)], 21); c.l([(176, 60), (186, 98), (180, 140)], 12); c.r([(206, 54), (206, 54)], 24)
def foto(c):
    c.r([(38, 82), (84, 82), (100, 54), (156, 54), (172, 82), (218, 82), (218, 200), (38, 200)], 14, cierra=True, llena=True)
    c.o(128, 138, 44, 0, False); c.o(128, 138, 28, 9); c.o(194, 104, 7, 0, False)
def empujar(c):
    mano(c, 152, 150, 1.02, 0.0)
    for y, x in [(96, 26), (134, 16), (172, 26)]: c.r([(x, y), (x + 36, y)], 11)
def quemar(c):
    mano(c, 116, 168, 0.95, -0.1); llama(c, 194, 92, 1.1)
def diario(c):
    c.l([(128, 72), (90, 54), (38, 60), (38, 196), (90, 190), (128, 208)], 12); c.l([(128, 72), (166, 54), (218, 60), (218, 196), (166, 190), (128, 208)], 12); c.r([(128, 74), (128, 206)], 10)
    for y in (94, 122, 150): c.l([(60, y), (84, y - 3), (106, y + 5)], 7); c.l([(150, y + 5), (172, y - 3), (196, y)], 7)
def pausa(c):
    c.r([(98, 66), (96, 190)], 25); c.r([(158, 68), (160, 192)], 25)
def atras(c):
    c.o(118, 100, 40, 14); c.l([(46, 214), (58, 168), (96, 150), (140, 150), (180, 168), (192, 214)], 14)
    c.l([(92, 40), (150, 26), (206, 56), (222, 112)], 13); c.r([(196, 92), (224, 122), (238, 84)], 13)
ICO = [linterna, agachar, levantar, usar, lanzar, examinar, aliento, curar, flash, extra, poner, cambiar, campanilla, cerilla, proteger, foto, empujar, quemar, diario, pausa, atras]
def gasta(a, seed):
    h, w = a.shape; b = cv2.GaussianBlur(a, (0, 0), 2.0)
    a = ss(b + (ruido(h, w, 13, 3, seed) - 0.5) * 0.30, 0.42, 0.60)
    return a * (1 - 0.55 * ss(ruido(h, w, 70, 5, seed + 50) + 0.35 * (ruido(h, w, 5, 2, seed + 90) - 0.5), 0.60, 0.78))
def guarda(n, a):
    os.makedirs(SAL, exist_ok=True)
    cv2.imwrite(f'{SAL}/{n}.png', np.dstack([np.full(a.shape, 255.0)] * 3 + [np.clip(a, 0, 1) * 255]).astype(np.uint8))
ho = []
for i, fn in enumerate(ICO):
    if SOLO and fn.__name__ not in SOLO: continue
    c = C(); fn(c); a = cv2.resize(gasta(c.a(), i + 1), (128, 128), interpolation=cv2.INTER_AREA); guarda('ico_' + fn.__name__, a); ho.append(a)
def color(n, rgb, a): cv2.imwrite(f'{SAL}/{n}.png', np.dstack([rgb[..., ::-1] * 255, a * 255]).clip(0, 255).astype(np.uint8))
def vela():
    """La vela de la carga: el cuerpo (se estira y se gasta por el medio) y su palmatoria."""
    w, h = 104, 340; c = C(w, h); c.r([(20, 26), (84, 26), (86, 340), (18, 340)], 6, cierra=True, llena=True)
    c.l([(18, 26), (34, 17), (62, 21), (86, 28), (84, 42), (22, 42)], 5, cierra=True, llena=True)
    for x, y, g in [(22, 92, 13), (36, 62, 10), (80, 78, 12), (66, 54, 9)]: c.r([(x, 34), (x, y)], g); c.o(x, y, g * 0.72)
    a = cv2.GaussianBlur(c.a(), (0, 0), 0.8); x = np.linspace(-1, 1, w)[None]; y = np.linspace(0, 1, h)[:, None]
    b = cv2.GaussianBlur(a, (0, 0), 4); relieve = -0.30 * (1 - ss(cv2.GaussianBlur(a, (0, 0), 7), 0.5, 0.98))
    luz = 0.84 - 0.55 * np.abs(x + 0.16) ** 1.7 + 0.5 * np.exp(-y * h / 60) + relieve + (ruido(h, w, 30, 4, 3) - 0.5) * 0.18
    for q, y1, g in [(24, 118, 9), (40, 78, 7), (78, 100, 8), (62, 66, 6)]:      # chorretones de cera, en relieve
        d = np.abs((x * w / 2 + w / 2) - q - 2.5 * np.sin(y * h / 21 + q)) / g; m = (1 - ss(d, 0.7, 1.0)) * (1 - ss(y * h, y1 - 4, y1 + 5)) * ss(y * h, 28, 44)
        luz = luz + m * 0.13 - 0.16 * (ss(d, 0.9, 1.1) * (1 - ss(d, 1.1, 1.9))) * (1 - ss(y * h, y1, y1 + 9)) * ss(y * h, 40, 52)
    luz -= 0.12 * np.exp(-((y * h - 46) / 7) ** 2)
    color('vela', np.dstack([luz * 0.92, luz * 0.80, luz * 0.58]) * 0.9, a)
    w, h = 300, 110; c = C(w, h)
    c.c.save(); c.c.translate(136, 74); c.c.scale(1, 0.23); c.o(0, 0, 116); c.c.restore()
    c.r([(92, 18), (180, 18), (172, 70), (100, 70)], 8, cierra=True, llena=True); c.o(266, 66, 22, 11)
    a = cv2.GaussianBlur(c.a(), (0, 0), 0.8); b = cv2.GaussianBlur(a, (0, 0), 3); g = cv2.Sobel(b, cv2.CV_32F, 0, 1) * 1.1
    luz = 0.13 + np.clip(g, 0, 1) * 0.55 + (ruido(h, w, 14, 4, 8) - 0.5) * 0.12
    color('palmatoria', np.dstack([luz * 1.1, luz * 0.9, luz * 0.66]), a)
if not SOLO or 'vela' in SOLO: vela()
if HOJA:
    while len(ho) % 7: ho.append(np.zeros((128, 128)))
    m = np.vstack([np.hstack([np.pad(q, 12) for q in ho[k:k + 7]]) for k in range(0, len(ho), 7)]); cv2.imwrite(HOJA, (m * 215 + 18).astype(np.uint8))
