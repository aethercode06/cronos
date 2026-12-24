"""El mapa que Nora iba dibujando a boli rojo y azul en una hoja de cuaderno → texturas/mapa_nora.jpg"""
import cairocffi as c, numpy as np, cv2, random, math, sys
W, H = 1400, 1000; R = random.Random(4); s = c.ImageSurface(c.FORMAT_RGB24, W, H); x = c.Context(s)
x.set_source_rgb(.87, .85, .78); x.paint()
x.set_line_width(1.2); x.set_source_rgba(.45, .55, .75, .35)
for y in range(60, H, 38): x.move_to(0, y); x.line_to(W, y); x.stroke()
x.set_source_rgba(.8, .3, .3, .4); x.move_to(120, 0); x.line_to(120, H); x.stroke()
P = lambda a, b: (330 + a * 7.6 + 60, 640 + b * 7.6)
def mano(pts, col, w=4, a=.85, rep=2):
    for q in range(rep):
        x.set_source_rgba(*col, a * (1 if q == 0 else .45)); x.set_line_width(w); x.set_line_cap(c.LINE_CAP_ROUND); x.set_line_join(c.LINE_JOIN_ROUND); prim = True
        for i in range(len(pts) - 1):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]; n = max(2, int(math.hypot(x1 - x0, y1 - y0) / 12))
            for k in range(n + 1):
                t = k / n; u = x0 + (x1 - x0) * t + R.uniform(-1.5, 1.5); v = y0 + (y1 - y0) * t + R.uniform(-1.5, 1.5); x.move_to(u, v) if prim else x.line_to(u, v); prim = False
        x.stroke()
def txt(t, p, tam=34, col=(.1, .12, .35), g=0.):
    x.save(); x.translate(*p); x.rotate(g + R.uniform(-.02, .02)); x.select_font_face("Caveat", c.FONT_SLANT_NORMAL); x.set_font_size(tam * 1.55); x.set_source_rgba(*col, .9)
    for ch in t: x.move_to(0, R.uniform(-1.5, 1.5)); x.show_text(ch); x.translate(x.text_extents(ch)[4], 0)
    x.restore()
AZ = (.1, .13, .38); RO = (.72, .07, .06)
# la casa
mano([P(-15, -9), P(13, -9), P(13, 11), P(-15, 11), P(-15, -9)], AZ, 5); mano([P(-15, -9), P(-1, -20), P(13, -9)], AZ, 4); txt("LA CASA", P(-10, 4), 36)
# la senda de cintas
S = [(4, -13), (1, -22), (8, -31), (17, -39), (23, -42), (33, -44), (39, -40), (51, -40), (57, -37), (61, -27)]
for i in range(len(S) - 1):
    a, b = P(*S[i]), P(*S[i + 1]); n = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 26))
    for k in range(n): t0, t1 = k / n, (k + .55) / n; mano([(a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0), (a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1)], RO, 6, rep=1)
# torre, barranco, cabaña
a, b = P(23, -47); mano([(a - 18, b + 26), (a - 10, b - 30), (a + 10, b - 30), (a + 18, b + 26)], AZ); mano([(a - 24, b - 30), (a + 24, b - 30), (a + 20, b - 52), (a - 20, b - 52), (a - 24, b - 30)], AZ); txt("puesto de caza", (a - 120, b - 70), 28)
for dx in (-8, 12): mano([P(45 + math.sin(z * .21) * 1.4 + dx / 7.6, z) for z in range(-62, -10, 4)], AZ, 3)
mano([P(41, -40), P(50, -40)], (.35, .22, .1), 9); txt("¡cuidado!", (P(46, -30)[0], P(46, -30)[1]), 26)
a, b = P(66, -47); mano([(a - 26, b + 18), (a + 26, b + 18), (a + 26, b - 14), (a, b - 34), (a - 26, b - 14), (a - 26, b + 18)], AZ); txt("¿hay luz?", (a - 50, b - 48), 28)
# el pozo y la flecha
a, b = P(-39, -25)
for r in (22, 15): mano([(a + r * math.cos(t * .4), b + r * .7 * math.sin(t * .4)) for t in range(17)], AZ, 4)
txt("POZO", (a - 40, b - 34), 38, RO); mano([(a + 30, b + 14), (a + 90, b + 60), P(-17, -1)], RO, 6); e = P(-17, -1); mano([(e[0] - 26, e[1] - 6), e, (e[0] - 8, e[1] - 26)], RO, 6)
txt("¿por debajo?", (a + 14, b + 92), 32, RO, .25); txt("la carretera tiene que estar", (900, 860), 30); txt("al final. sigo.", (930, 902), 30)
im = np.ndarray((H, W, 4), np.uint8, bytes(s.get_data()))[..., :3].copy().astype(np.float32); r = np.random.default_rng(3)
ar = cv2.resize(r.random((14, 20)).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC); im *= (.93 + .1 * ar)[..., None]
for u in (W // 2, ): im[:, u - 2:u + 2] *= .82
im[H // 2 - 2:H // 2 + 2] *= .84
for k in range(5):   # huellas y gotas de sangre
    cx, cy, rr = r.uniform(900, 1380), r.uniform(560, 980), r.uniform(14, 60); yy, xx = np.mgrid[0:H, 0:W]; d = np.hypot(xx - cx, yy - cy) / rr + (cv2.resize(r.random((60, 80)).astype(np.float32), (W, H)) - .5) * .7; m = np.clip((1.05 - d) * 9, 0, 1)[..., None] * .82; im = im * (1 - m) + np.array([18, 14, 82]) * m
cv2.imwrite(sys.argv[1], np.clip(im * .92, 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 88])
