#!/usr/bin/env python3
"""Los dibujos que dejaron las víctimas (GREYWOOD): cada uno enseña una trampa sin explicarla. A lápiz, a mano, con
prisa. Uso: dibujos.py <carpeta engine> <RockSalt.ttf>   → greywood/texturas/dibujo_<id>.jpg (768 × 576)"""
import sys, math, random, ctypes
import cairocffi as cairo, numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
ENG, FU = sys.argv[1], sys.argv[2]
W, H = 768, 576
R = random.Random(5)

class D:
    def __init__(s):
        s.su = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H); s.c = cairo.Context(s.su)
        s.c.set_line_cap(cairo.LINE_CAP_ROUND); s.txt = []; s.col = (0.1, 0.08, 0.07)
    def l(s, pts, g=3.4, n=2, tiembla=1.6, a=0.82):
        """trazo a mano: se repasa n veces, tiembla y aprieta más o menos"""
        for k in range(n):
            q = []
            for i in range(len(pts) - 1):
                (x0, y0), (x1, y1) = pts[i], pts[i + 1]
                m = max(2, int(math.hypot(x1 - x0, y1 - y0) / 9))
                q += [(x0 + (x1 - x0) * j / m, y0 + (y1 - y0) * j / m) for j in range(m)]
            q.append(pts[-1])
            dx, dy = R.uniform(-1.5, 1.5) * k, R.uniform(-1.5, 1.5) * k
            fx, fy, ph = R.uniform(.3, .6), R.uniform(.3, .6), R.uniform(0, 6)
            q = [(x + dx + tiembla * math.sin(i * fx + ph), y + dy + tiembla * math.cos(i * fy + ph)) for i, (x, y) in enumerate(q)]
            for i in range(len(q) - 1):
                s.c.set_source_rgba(*s.col, a * R.uniform(.65, 1))
                s.c.set_line_width(g * R.uniform(.65, 1.15))
                s.c.move_to(*q[i]); s.c.line_to(*q[i + 1]); s.c.stroke()
    def o(s, x, y, rx, ry=None, a0=0, a1=6.5, **k):
        ry = ry or rx; m = 26
        s.l([(x + rx * math.cos(a0 + (a1 - a0) * i / m), y + ry * math.sin(a0 + (a1 - a0) * i / m)) for i in range(m + 1)], **k)
    def raya(s, x0, y0, x1, y1, paso=9, ang=.9, g=1.8, a=.5, dentro=None):
        """sombreado a rayas dentro de un rectángulo o elipse"""
        t = x0 - (y1 - y0)
        while t < x1:
            p = []
            for i in range(24):
                yy = y0 + (y1 - y0) * i / 23; xx = t + (yy - y0) * ang
                ok = x0 <= xx <= x1 and (dentro is None or ((xx - dentro[0]) / dentro[2]) ** 2 + ((yy - dentro[1]) / dentro[3]) ** 2 < 1)
                if ok: p.append((xx, yy))
            if len(p) > 1: s.l([p[0], p[-1]], g=g, n=1, a=a)
            t += paso * R.uniform(.7, 1.3)
    def el(s, x, y, e=1., giro=0., pose="anda", hacha=True):
        """Él: cabeza de saco atada al cuello, sin cara, con el hacha"""
        ca, sa = math.cos(giro), math.sin(giro)
        T = lambda px, py: (x + e * (px * ca - py * sa), y + e * (px * sa + py * ca))
        P = lambda *q: [T(*v) for v in q]
        s.l(P((-20, -118), (-24, -150), (-14, -172), (8, -175), (24, -158), (22, -132), (15, -116), (-20, -118)), g=4, n=3)
        s.l(P((-9, -152), (-1, -142)), g=3); s.l(P((-1, -152), (-9, -142)), g=3)
        s.l(P((9, -152), (16, -143)), g=3); s.l(P((16, -152), (9, -143)), g=3)
        s.l(P((-18, -112), (14, -110)), g=5)
        s.l(P((-26, -106), (-30, -46), (28, -46), (24, -106), (-26, -106)), g=4, n=3)
        for i in range(7): s.l(P((-26 + i * 8, -104), (-28 + i * 8.4, -48)), g=2, n=1, a=.6)
        if pose == "anda":
            s.l(P((-14, -46), (-26, -20), (-34, 2), (-20, 4)), g=5); s.l(P((14, -46), (24, -24), (22, 2), (36, 4)), g=5)
            s.l(P((24, -98), (44, -78), (58, -92)), g=4.5); s.l(P((-26, -98), (-44, -74), (-40, -50)), g=4.5)
            m = ((50, -58), (70, -136))
        elif pose == "cae":
            s.l(P((-14, -46), (-44, -30), (-52, -2)), g=5); s.l(P((14, -46), (44, -36), (66, -52)), g=5)
            s.l(P((24, -98), (56, -116), (72, -140)), g=4.5); s.l(P((-26, -98), (-58, -106), (-74, -88)), g=4.5)
            m = ((96, -110), (128, -168))
        else:  # quieto
            s.l(P((-13, -46), (-15, 2), (-28, 4)), g=5); s.l(P((13, -46), (14, 2), (27, 4)), g=5)
            s.l(P((24, -98), (38, -72), (34, -44)), g=4.5); s.l(P((-26, -98), (-38, -72), (-34, -44)), g=4.5)
            m = ((36, 0), (32, -84))
        if hacha:
            s.l(P(*m), g=5)
            (ax, ay), (bx, by) = m; ux, uy = (bx - ax), (by - ay); q = math.hypot(ux, uy); ux /= q; uy /= q
            s.l(P((bx, by), (bx - uy * 26 + ux * 8, by + ux * 26 + uy * 8), (bx - uy * 24 - ux * 20, by + ux * 24 - uy * 20), (bx - ux * 12, by - uy * 12)), g=4, n=3)
    def yo(s, x, y, e=1.):
        """Quien dibuja: pequeño, agachado"""
        s.o(x, y - 46 * e, 9 * e, g=3); s.l([(x, y - 36 * e), (x - 5 * e, y - 14 * e)], g=3)
        s.l([(x - 5 * e, y - 14 * e), (x + 10 * e, y - 10 * e), (x + 4 * e, y)], g=3); s.l([(x - 5 * e, y - 14 * e), (x - 14 * e, y)], g=3)
        s.l([(x, y - 32 * e), (x + 16 * e, y - 24 * e)], g=3)
    def fl(s, x0, y0, x1, y1):
        s.l([(x0, y0), (x1, y1)], g=3); a = math.atan2(y1 - y0, x1 - x0)
        for d in (2.6, -2.6): s.l([(x1, y1), (x1 + 15 * math.cos(a + d), y1 + 15 * math.sin(a + d))], g=3)
    def rojo(s): s.col = (.42, .06, .04)
    def negro(s): s.col = (.1, .08, .07)
    def gota(s, x, y, r=6):
        s.c.set_source_rgba(.4, .05, .03, .8); s.c.save(); s.c.translate(x, y); s.c.scale(1, R.uniform(.5, .8)); s.c.arc(0, 0, r, 0, 7); s.c.restore(); s.c.fill()
    def puerta(s, x, y, w, h):
        s.l([(x, y), (x, y - h), (x + w, y - h), (x + w, y)], g=5, n=3); s.l([(x - 12, y), (x - 12, y - h - 12), (x + w + 12, y - h - 12), (x + w + 12, y)], g=3)
    def suelo(s, y=470): s.l([(50, y), (W - 60, y + R.uniform(-5, 5))], g=3.4)

def aceite(d):
    x, y = 90, 150; p = [(40, y)]
    for i in range(9): p += [(x + i * 62, y + i * 36), (x + i * 62, y + (i + 1) * 36)]
    p.append((700, y + 9 * 36)); d.l(p, g=4.5, n=3)
    for i in range(3):
        d.raya(x + i * 62 - 58, y + i * 36 - 7, x + i * 62 + 2, y + i * 36 + 3, paso=5, g=2.6, a=.8); d.l([(x + i * 62, y + i * 36), (x + i * 62 + R.uniform(-3, 3), y + i * 36 + 27)], g=4)
    d.l([(62, 74), (70, 100), (98, 104), (108, 78), (62, 74)], g=3.5); d.l([(100, 98), (118, 122), (116, 142)], g=4)   # la lata que se vuelca
    d.el(392, 246, .92, 2.3, "cae")
    for a in (0, 1, 2): d.o(410, 330, 104 + a * 13, 92 + a * 12, a0=3.6 + a * .1, a1=5.0, g=2.4, n=1)
    d.rojo(); d.l([(598, 496), (626, 508), (612, 490), (640, 500), (668, 490)], g=6, n=3); d.gota(646, 512, 9); d.gota(676, 520, 5)
    d.txt = [("CORRE.", 520, 86, 34), ("NO MIRA LOS PIES.", 430, 134, 30)]
def clavos(d):
    d.suelo(478); d.puerta(190, 478, 200, 330)
    d.l([(176, 470), (404, 466), (404, 452), (176, 456), (176, 470)], g=4, n=3)
    for i in range(13): d.l([(186 + i * 17, 454), (187 + i * 17 + R.uniform(-3, 3), 430)], g=2.6)
    d.el(300, 440, 1.2, .1, "anda"); d.rojo()
    for i, x in enumerate((360, 424, 480, 540, 602, 660)): d.gota(x, 492 + (i % 2) * 12, 9 - i)
    d.negro(); d.fl(470, 420, 640, 420)
    d.txt = [("DESPUÉS COJEA.", 440, 168, 32), ("SE LE OYE VENIR.", 440, 216, 28), ("Y DEJA RASTRO", 456, 372, 24)]
def cuerda(d):
    d.suelo(486); c, s_ = math.cos(.42), math.sin(.42); T = lambda px, py: (170 + px * c - py * s_, 486 + px * s_ + py * c)
    d.l([T(0, 0), T(0, -330), T(120, -330), T(120, 0), T(0, 0)], g=5, n=3); d.l([T(60, -320), T(60, -12)], g=3)
    d.l([T(-8, -330), T(128, -330), T(134, -346), T(-14, -346), T(-8, -330)], g=4); d.o(*T(50, -160), 4); d.o(*T(70, -160), 4)
    for k in range(3): d.o(170, 486, 350 + k * 14, a0=4.95 + k * .02, a1=5.22, g=2.2, n=1)
    d.el(470, 484, 1.0, 0, "anda"); d.l([(180, 470), (300, 462), (440, 460), (640, 452)], g=4, n=3)
    d.l([(640, 486), (640, 420), (654, 420), (654, 486)], g=4); d.o(647, 452, 14, 7, g=3)
    d.txt = [("LA CUERDA, A LA PATA", 392, 100, 27), ("DEL ARMARIO.", 392, 142, 27), ("CORRÍ. ME SIGUIÓ.", 470, 214, 24)]
def lampara(d):
    d.suelo(500); d.l([(50, 60), (710, 56)], g=4)
    d.l([(330, 60), (330, 128)], g=3); d.o(330, 176, 78, 16, g=4, n=3); d.l([(330, 128), (256, 170)], g=3); d.l([(330, 128), (404, 170)], g=3)
    for a in range(6): x = 262 + a * 27; d.l([(x, 176), (x, 150)], g=4); d.o(x, 142, 4, 8, g=2)
    d.l([(330, 66), (640, 64), (640, 300)], g=3.4, n=3); d.o(640, 318, 10, 20, g=4); d.l([(660, 60), (660, 500)], g=4)
    d.el(330, 498, 1.05, 0, "quieto")
    for x in (270, 330, 390): d.fl(x, 206, x, 262)
    d.yo(606, 500, 1.3)
    d.txt = [("ESPERA A QUE", 392, 336, 26), ("ESTÉ DEBAJO", 392, 376, 26)]
def agua(d):
    d.suelo(420); d.l([(110, 70), (110, 210), (160, 210), (160, 232)], g=6, n=3); d.o(110, 190, 16, 6, g=4)
    for k in range(4): d.l([(154 + k * 4, 240), (152 + k * 5, 416)], g=2, n=1)
    d.o(350, 452, 220, 46, g=4, n=3); d.raya(130, 406, 570, 498, paso=20, g=1.6, a=.35, dentro=(350, 452, 220, 46))
    d.l([(640, 60), (636, 210), (600, 330), (540, 420), (500, 446)], g=5, n=3)
    for a in range(5): d.l([(500, 446), (500 + 34 * math.cos(a * 1.25), 446 + 26 * math.sin(a * 1.25))], g=3)
    d.el(340, 456, 1.05, .05, "cae", False)
    for a in range(9):
        t = 3.3 + a * .36; r = 120; cx, cy = 340, 300
        d.l([(cx + r * math.cos(t), cy + r * math.sin(t)), (cx + (r + 16) * math.cos(t + .09), cy + (r + 16) * math.sin(t + .09)), (cx + (r + 26) * math.cos(t - .05), cy + (r + 26) * math.sin(t - .05)), (cx + (r + 44) * math.cos(t), cy + (r + 44) * math.sin(t))], g=3)
    d.txt = [("CON LA LUZ DADA", 196, 66, 28), ("la rata me lo enseñó", 420, 540, 22)]
def fuego(d):
    d.suelo(484); d.puerta(230, 484, 210, 340); d.el(336, 452, 1.1, 0, "quieto")
    for i in range(8):
        x = 226 + i * 31; h = R.uniform(80, 150)
        d.rojo() if i % 2 else d.negro()
        d.l([(x - 14, 484), (x - 18, 484 - h * .4), (x - 2, 484 - h * .7), (x - 6, 484 - h), (x + 12, 484 - h * .6), (x + 15, 484 - h * .3), (x + 12, 484)], g=4, n=2)
    d.negro(); d.l([(520, 484), (520, 420), (532, 404), (532, 380), (552, 380), (552, 404), (564, 420), (564, 484), (520, 484)], g=4); d.o(542, 446, 12, 14, g=2); 
    d.l([(604, 482), (640, 440)], g=4); d.o(646, 432, 6, 9, g=3)
    d.txt = [("NO CRUZA.", 480, 150, 34), ("DURA POCO.", 480, 200, 30), ("+", 578, 424, 34)]
def encierro(d):
    d.suelo(484); d.l([(60, 484), (60, 90), (430, 90), (430, 200)], g=4, n=2); d.puerta(430, 484, 130, 290)
    d.l([(100, 484), (100, 404), (210, 404), (210, 484)], g=4); d.l([(116, 404), (116, 356), (196, 356), (196, 404)], g=4, n=3); d.o(140, 380, 14, g=3); d.o(178, 374, 5, g=3)
    for r in (22, 38, 54): d.o(156, 344, r, a0=3.7, a1=5.7, g=2.6)
    d.el(310, 482, 1.05, 0, "quieto")
    d.l([(430, 484), (560, 484)], g=5); d.raya(434, 196, 556, 480, paso=17, g=1.6, a=.4)
    for k in range(9): d.o(432 + k * 16, 340 + 9 * math.sin(k), 10, 6, g=3.2)
    d.l([(486, 352), (486, 386), (514, 386), (514, 352)], g=5); d.yo(650, 484, 1.4)
    d.txt = [("LE GUSTA", 110, 170, 26), ("ESA CANCIÓN", 110, 208, 26), ("CADENA", 580, 250, 28), ("POR FUERA", 574, 290, 24)]
def gas(d):
    d.suelo(490); d.l([(90, 490), (90, 310), (290, 310), (290, 490)], g=5, n=3); d.l([(108, 470), (108, 372), (272, 372), (272, 470), (108, 470)], g=4)
    for k in range(4): d.o(118 + k * 48, 342, 9, g=3.4)
    d.l([(80, 310), (80, 296), (300, 296), (300, 310)], g=4)
    for k in range(6): d.l([(110 + k * 34 + 13 * math.sin(i * .8 + k), 286 - i * 16) for i in range(12)], g=2.6, n=1, a=.6)
    d.l([(560, 490), (560, 410), (586, 410), (586, 490)], g=4); d.l([(573, 410), (573, 396)], g=3); d.rojo(); d.o(573, 376, 9, 18, g=4, n=3)
    d.negro(); d.fl(320, 380, 530, 380); d.el(424, 488, .82, 0, "quieto")
    for k in range(6): 
        for j in range(4): d.l([(520 + k * 34 + j * 6, 96), (518 + k * 34 + j * 6, 132)], g=3)
        d.l([(514 + k * 34, 126), (546 + k * 34, 100)], g=3)
    d.txt = [("CUENTA TREINTA", 330, 60, 30), ("yo conté mal", 470, 220, 24)]
def latas(d):
    d.suelo(484); d.puerta(250, 484, 230, 350); d.l([(250, 420), (330, 438), (400, 438), (480, 420)], g=3.4, n=3)
    for x, y in ((290, 430), (340, 440), (392, 440), (440, 430)): d.l([(x - 12, y + 4), (x - 12, y + 36), (x + 12, y + 36), (x + 12, y + 4), (x - 12, y + 4)], g=3.6); d.o(x, y + 4, 12, 4, g=2)
    for s_ in (-1, 1):
        for k in range(3): d.o(365, 450, 160 + k * 24, 70 + k * 12, a0=(-.35 if s_ > 0 else 2.79), a1=(.35 if s_ > 0 else 3.49), g=3)
    d.txt = [("ASÍ SÉ POR DÓNDE VIENE", 150, 76, 27)]
def cepo(d):
    d.suelo(470); d.o(370, 440, 150, 34, g=5, n=3)
    for k in range(15): a = 3.14 + k * .224; x = 370 + 150 * math.cos(a); y = 440 + 34 * math.sin(a); d.l([(x - 8, y), (x, y - 26), (x + 8, y)], g=3.4)
    d.o(370, 446, 30, 8, g=3); d.l([(366, 432), (352, 330), (356, 190)], g=6, n=3); d.l([(388, 432), (400, 330), (404, 190)], g=6, n=3); d.l([(352, 420), (340, 446), (430, 448), (420, 424), (390, 416)], g=5, n=3)
    d.l([(520, 452), (600, 470), (650, 462)], g=4); d.txt = [("DONDE ÉL PISE.", 440, 200, 32), ("NO DONDE PISES TÚ.", 410, 250, 25)]

papel = cv2.resize(cv2.imread(f"{ENG}/greywood/texturas/papel_diario.jpg"), (W * 2, H * 2), interpolation=cv2.INTER_CUBIC)
for i, f in enumerate([aceite, clavos, cuerda, lampara, agua, fuego, encierro, gas, latas, cepo]):
    R.seed(40 + i); d = D(); f(d)
    b = np.frombuffer(d.su.get_data(), np.uint8).reshape(H, W, 4).astype(np.float32)
    al = b[..., 3:] / 255; col = b[..., :3]
    x0, y0 = (i * 151) % (W - 20), (i * 97) % (H - 20); p = papel[y0:y0 + H, x0:x0 + W].astype(np.float32) * .93
    # el lápiz no llena el grano del papel
    g = cv2.GaussianBlur(np.random.default_rng(i).random((H, W)).astype(np.float32), (0, 0), .8); g = np.clip((g - g.min()) / (np.ptp(g)) * 1.7 - .1, .45, 1)[..., None]
    p = p * (1 - al * g) + col * g
    tx = Image.new("L", (W, H), 0)
    for t, x, y, s in d.txt:
        ft = ImageFont.truetype(FU, int(s * .8)); c = Image.new("L", (W, H), 0); ImageDraw.Draw(c).text((x, y), t, 255, font=ft, anchor="lm")
        c = c.rotate(R.uniform(-2.5, 2.5), center=(x, y)); tx = Image.fromarray(np.maximum(np.asarray(tx), np.asarray(c)))
    ta = (np.asarray(tx).astype(np.float32) / 255)[..., None] * g * .9; p = p * (1 - ta) + np.array([18, 20, 26], np.float32) * ta
    # dobleces y borde sucio
    for k in (W // 3, 2 * W // 3): p[:, k - 1:k + 1] *= .86; p[:, k + 1:k + 3] *= 1.05
    p[H // 2 - 1:H // 2 + 1] *= .87
    yy, xx = np.mgrid[0:H, 0:W]; e = np.minimum(np.minimum(xx, W - xx), np.minimum(yy, H - yy)).astype(np.float32); p *= np.clip(.8 + e / 130, 0, 1)[..., None]
    cv2.imwrite(f"{ENG}/greywood/texturas/dibujo_{f.__name__}.jpg", np.clip(p, 0, 255).astype(np.uint8), [1, 88])
