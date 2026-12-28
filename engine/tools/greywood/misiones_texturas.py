"""Texturas de las misiones: python3 misiones_texturas.py <engine> → greywood/misiones/*.jpg|png (el plano de Tomás, el corte de la mano, las piedras grabadas y las esferas)"""
import json, math, os, random, sys, numpy as np, cv2, cairocffi as c
E = sys.argv[1]; S = E + "/greywood/misiones/"; R = random.Random(11); rn = np.random.default_rng(5)
fuente = lambda x, f, t: (x.select_font_face(f), x.set_font_size(t))
import subprocess, shutil; os.makedirs(os.path.expanduser("~/.fonts"), exist_ok=True); [shutil.copy(E + "/greywood/arte/" + f, os.path.expanduser("~/.fonts/")) for f in ("CoveredByYourGrace.ttf", "IMFeENrm28P.ttf")]; subprocess.run(["fc-cache", "-f"])
# ---------------------------------------------------------------- el plano de la casa, a lápiz sobre papel cuadriculado
def plano():
    W, H = 1380, 990; s = c.ImageSurface(c.FORMAT_RGB24, W, H); x = c.Context(s); x.set_source_rgb(.86, .83, .74); x.paint(); x.set_line_width(1); x.set_source_rgba(.35, .5, .6, .28)
    for i in range(0, W, 30): x.move_to(i, 0); x.line_to(i, H); x.stroke()
    for i in range(0, H, 30): x.move_to(0, i); x.line_to(W, i); x.stroke()
    d = json.load(open(E + "/greywood/datos.json")); x.set_line_cap(c.LINE_CAP_ROUND)
    def raya(a, b, w=4, al=.8):
        n = max(2, int(math.dist(a, b) / 14)); x.set_line_width(w); x.set_source_rgba(.13, .13, .16, al)
        for q in range(2):
            for k in range(n + 1): t = k / n; p = (a[0] + (b[0] - a[0]) * t + R.uniform(-1.2, 1.2), a[1] + (b[1] - a[1]) * t + R.uniform(-1.2, 1.2)); (x.move_to if k == 0 else x.line_to)(*p)
            x.stroke()
    def letra(t, p, tam, col=(.12, .12, .2)):
        fuente(x, "Covered By Your Grace", tam); x.set_source_rgba(*col, .92); e = x.text_extents(t); x.move_to(p[0] - e[2] / 2, p[1] + e[3] / 2); x.show_text(t)
    for lv, ox, oy, k, n in (("0", 330, 300, 20, "ABAJO"), ("1", 1010, 300, 20, "ARRIBA"), ("-1", 350, 770, 17, "SÓTANO"), ("2", 1010, 770, 17, "LO ALTO")):
        P = lambda q: (ox + (q[0] + 1) * k, oy + (q[1] - 1) * k)
        for u in d["suelos"]:
            if u["lv"] != lv or u["n"] in ("Porche", "Porche trasero") or "alcón" in u["n"] or u.get("ext"): continue
            q = [P(v) for v in u["p"]]
            for i in range(len(q)): raya(q[i], q[(i + 1) % len(q)])
            ce = (sum(v[0] for v in q) / len(q), sum(v[1] for v in q) / len(q)); nm = u["n"].split(" de ")[0].split(" y ")[0]; an = max(v[0] for v in q) - min(v[0] for v in q)
            letra(nm.lower(), ce, max(12, min(24, an / max(4, len(nm)) * 2.1)))
        letra(n, (ox, oy - 11.6 * k + (25 if lv in ("-1", "2") else 0)), 38, (.55, .08, .06))
    for p, t in (((330 + (4.5 + 1) * 20, 300 + (-3 - 1) * 20), "por aquí se baja"), ((350 + (12 + 1) * 17, 770 + (-2 - 1) * 17), "¿?")):
        x.set_source_rgba(.6, .06, .05, .9); x.set_line_width(5); [(x.move_to(p[0] - 11, p[1] - 11 * s_), x.line_to(p[0] + 11, p[1] + 11 * s_), x.stroke()) for s_ in (1, -1)]; letra(t, (p[0] + 62, p[1] - 22), 26, (.6, .06, .05))
    I = np.ndarray((H, W, 4), np.uint8, bytes(s.get_data()))[..., :3].astype(np.float32); m = cv2.resize(rn.random((12, 17)).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC); I *= (.86 + .18 * m)[..., None]
    for u in (W // 3, 2 * W // 3): I[:, u - 2:u + 2] *= .84
    I[H // 2 - 2:H // 2 + 2] *= .84; yy, xx = np.mgrid[0:H, 0:W]
    for cx, cy, rr in ((1180, 880, 60), (170, 150, 34), (700, 520, 26)): dd = np.hypot(xx - cx, yy - cy) / rr + .5 * cv2.resize(rn.random((50, 70)).astype(np.float32), (W, H)); k = np.clip(1.25 - dd, 0, 1)[..., None] * .8; I = I * (1 - k) + np.array([22, 24, 80]) * k
    cv2.imwrite(S + "mapa_tomas.jpg", np.clip(I, 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 86])
# ---------------------------------------------------------------- el corte del dorso de la mano (abierto y cosido van con la misma)
def herida():
    W, H = 512, 256; yy, xx = np.mgrid[0:H, 0:W].astype(np.float32); u = (xx / W - .5) * 2; v = (yy / H - .5) * 2; n1 = cv2.resize(rn.random((8, 26)).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC) - .5; n2 = cv2.resize(rn.random((40, 90)).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC) - .5
    eje = .10 * np.sin(u * 2.6) + n1 * .10; an = .20 * np.clip(1 - np.abs(u / .86) ** 2.2, 0, 1) + .001; q = np.abs(v - eje) / an; I = np.zeros((H, W, 4), np.float32); dentro = np.clip((1.05 - q) * 6, 0, 1) * (np.abs(u) < .87); labio = np.clip(1 - np.abs(q - 1.12) * 3.2, 0, 1) * (np.abs(u) < .9); roja = np.clip(1.5 - np.hypot(u / 1.0, (v - eje) / .62) * 1.35 + n2 * .5, 0, 1) * .55
    col = np.zeros((H, W, 3), np.float32) + np.array([30, 26, 92]); col = col * (1 - labio[..., None]) + np.array([70, 74, 150]) * labio[..., None]; prof = np.clip(1 - q, 0, 1); D = np.stack([12 + 10 * n2, 8 + 12 * n2, 62 + 60 * n2 + 30 * (1 - prof)], -1); brillo = np.clip(n2 * 3 - .9, 0, 1) * dentro; col = col * (1 - dentro[..., None]) + D * dentro[..., None] + brillo[..., None] * 120; a = np.maximum.reduce([roja * np.clip(1 - np.abs(u) ** 6, 0, 1), labio * .9, dentro])
    borde = np.clip((1 - np.abs(v)) * 5, 0, 1) * np.clip((1 - np.abs(u)) * 8, 0, 1); I[..., :3] = np.clip(col, 0, 255); I[..., 3] = np.clip(a * borde, 0, 1) * 255; cv2.imwrite(S + "herida.png", I.astype(np.uint8))
# ---------------------------------------------------------------- lo que dicen las piedras de las guardianas (alfa: lo tallado)
def piedra(i, l):
    W, H = 512, 900; s = c.ImageSurface(c.FORMAT_A8, W, H); x = c.Context(s); x.set_source_rgba(1, 1, 1, 1); x.set_line_width(9); x.arc(W / 2, 170, 88, 0, 2 * math.pi); x.stroke()
    if i == 0: [(x.move_to(W / 2 + math.cos(a) * 26, 170 + math.sin(a) * 26), x.line_to(W / 2 + math.cos(a) * 66, 170 + math.sin(a) * 66), x.stroke()) for a in [k * math.pi / 5 for k in range(10)]]; x.arc(W / 2, 170, 16, 0, 7); x.fill()
    if i == 1: x.move_to(W / 2, 105); x.curve_to(W / 2 + 70, 170, W / 2 + 34, 235, W / 2, 236); x.curve_to(W / 2 - 60, 232, W / 2 - 44, 170, W / 2 - 8, 168); x.curve_to(W / 2 - 2, 150, W / 2 - 14, 130, W / 2, 105); x.stroke()
    if i == 2: x.rectangle(W / 2 - 52, 150, 104, 40); x.stroke(); [(x.move_to(W / 2 + d, 190), x.line_to(W / 2 + d * 1.25, 236), x.stroke()) for d in (-40, 0, 40)]
    for k, t in enumerate(l): fuente(x, "IM FELL English", 66); e = x.text_extents(t); x.move_to(W / 2 - e[2] / 2 - e[0], 400 + k * 96); x.show_text(t)
    A = np.ndarray((H, s.get_stride()), np.uint8, bytes(s.get_data()))[:, :W].astype(np.float32); g = cv2.resize(rn.random((180, 100)).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC); A = np.clip(A * (.62 + .5 * g), 0, 255); luz = np.roll(np.roll(A, 3, 0), 3, 1); B = np.zeros((H, W, 4), np.uint8); alto = np.clip(luz - A, 0, 255); B[..., :3] = np.where(alto[..., None] > 40, 150, 8); B[..., 3] = np.maximum(A * .92, alto * .5).astype(np.uint8); cv2.imwrite(S + f"piedra_{i}.png", B)
def esferas():
    for n, f in (("esfera_presion", 0), ):
        s = c.ImageSurface(c.FORMAT_RGB24, 256, 256); x = c.Context(s); x.set_source_rgb(.74, .69, .55); x.paint(); x.translate(128, 128)
        for a0, a1, col in ((-.75, .1, (.2, .2, .18)), (.1, .42, (.12, .35, .14)), (.42, .78, (.6, .07, .05))): x.set_line_width(20); x.set_source_rgb(*col); x.arc(0, 0, 100, -math.pi / 2 + a0 * math.pi, -math.pi / 2 + a1 * math.pi); x.stroke()
        x.set_source_rgb(.08, .07, .06)
        for i in range(17): a = -math.pi / 2 + (-.75 + 1.5 * i / 16) * math.pi; x.set_line_width(4 if i % 4 == 0 else 2); x.move_to(math.cos(a) * 88, math.sin(a) * 88); x.line_to(math.cos(a) * (68 if i % 4 == 0 else 78), math.sin(a) * (68 if i % 4 == 0 else 78)); x.stroke()
        fuente(x, "IM FELL English", 22); x.move_to(-34, 52); x.show_text("presión"); I = np.ndarray((256, 256, 4), np.uint8, bytes(s.get_data()))[..., :3].astype(np.float32); I *= (.8 + .3 * cv2.resize(rn.random((9, 9)).astype(np.float32), (256, 256), interpolation=cv2.INTER_CUBIC))[..., None]; cv2.imwrite(S + n + ".jpg", np.clip(I, 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 88])
plano(); herida(); [piedra(i, l) for i, l in enumerate((["CIÉGALA", "CON LUZ"], ["QUÉMALA", "SOBRE", "LA PIEDRA"], ["LLEVA LO", "QUE QUEDE", "AL HOGAR"]))]; esferas()
