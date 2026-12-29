"""Lo escrito, grabado y pintado de los acertijos y los recuerdos (mis_c.gd, alma.gd). python3 letreros.py <engine>"""
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
E = sys.argv[1]; S = E + "/greywood/misiones/"; A = E + "/greywood/arte/"
fell = lambda t: ImageFont.truetype(A + "IMFeENrm28P.ttf", t); mano = lambda t: ImageFont.truetype(A + "CoveredByYourGrace.ttf", t)
R = random.Random(4); N = np.random.default_rng(4)
def ruido(w, h, k):
    return np.asarray(Image.fromarray((N.random((max(2, h // k), max(2, w // k))) * 255).astype("uint8")).resize((w, h), 3), float) / 255
def tuerce(im, f=3.0, k=26):
    a = np.asarray(im, float); h, w = a.shape[:2]; y, x = np.mgrid[0:h, 0:w]
    xs = np.clip(x + (ruido(w, h, k) - .5) * f * 2, 0, w - 1).astype(int); ys = np.clip(y + (ruido(w, h, k) - .5) * f * 2, 0, h - 1).astype(int); return Image.fromarray(a[ys, xs].astype("uint8"))
# los nombres cincelados: el surco oscuro y el canto de abajo con luz
def grabado(txt, sub, sale, w=512, h=640):
    m = Image.new("L", (w, h), 0); d = ImageDraw.Draw(m); t = 118
    while d.textlength(txt, font=fell(t)) > w * .8: t -= 2
    d.text((w / 2, h * .42), txt, 255, font=fell(t), anchor="mm")
    d.line((w * .28, h * .56, w * .72, h * .56), 210, 5); d.text((w / 2, h * .66), sub, 235, font=fell(54), anchor="mm"); m = tuerce(m, 2.6, 18).filter(ImageFilter.GaussianBlur(1.1))
    a = np.asarray(m, float) / 255; a *= .74 + .5 * ruido(w, h, 7); lu = np.roll(np.roll(a, -4, 0), -2, 1) * (1 - np.clip(a, 0, 1)); a = np.clip(a, 0, 1)
    o = np.zeros((h, w, 4)); o[..., :3] = np.where(lu[..., None] > .25, 120, 9); o[..., 3] = np.clip(a * 235 + lu * 95, 0, 255); Image.fromarray(o.astype("uint8")).save(S + sale)
for n, s, f in (("Brígida", "I", "brigida"), ("Marta", "II", "marta"), ("Juana", "III", "juana"), ("Adela", "IV", "adela"), ("Clara", "", "clara")):
    grabado(n, "✝" if False else "VARNE", "nombre_%s.png" % f)
# las cifras del candado: diez, de arriba abajo
im = Image.new("RGB", (96, 1280), (74, 54, 24)); d = ImageDraw.Draw(im)
for i in range(10):
    d.rectangle((0, i * 128, 95, i * 128 + 2), fill=(38, 27, 12)); d.text((48, i * 128 + 66), str(i), (14, 10, 6), font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 84), anchor="mm")
a = np.asarray(im, float) * (.72 + .5 * ruido(96, 1280, 9))[..., None]; Image.fromarray(np.clip(a, 0, 255).astype("uint8")).save(S + "cifras.jpg", quality=92)
# marcas de altura en un marco, a lápiz: suben cada año y se paran
w, h = 420, 1500; im = Image.new("RGBA", (w, h), (0, 0, 0, 0)); d = ImageDraw.Draw(im); y0 = h - 30
for i, (an, cm) in enumerate(((1926, 86), (1927, 95), (1928, 102), (1929, 109), (1930, 115), (1931, 121), (1932, 126), (1933, 132), (1934, 137), (1935, 142), (1936, 147))):
    y = y0 - (cm - 80) * 20; c = (26, 22, 20, 225); x1 = 150 + R.randint(-12, 12)
    d.line([(20 + k * (x1 - 20) / 8, y + R.uniform(-2, 2)) for k in range(9)], c, 4); d.text((x1 + 14, y), "Damian · %d" % (an - 1924) if i else "Damian", c, font=mano(48), anchor="lm")
y = y0 - (147 - 80) * 20 - 62; d.text((24, y), "papá, ¿y ahora quién me mide?", (96, 18, 12, 235), font=mano(33), anchor="lm"); tuerce(im, 2, 20).save(S + "marcas_altura.png")
# dibujo a cera: la mesa, seis monigotes; al sexto le falta el plato
w, h = 900, 640; im = Image.new("RGB", (w, h), (196, 184, 156)); d = ImageDraw.Draw(im)
def cera(p, c, g=7):
    for k in range(3):
        q = [(x + R.uniform(-2.6, 2.6), y + R.uniform(-2.6, 2.6)) for x, y in p]; d.line(q, tuple(max(0, min(255, v + R.randint(-16, 16))) for v in c), g - k * 2, joint="curve")
cir = lambda x, y, r, r2=None: [(x + math.cos(t / 20 * 2 * math.pi) * r, y + math.sin(t / 20 * 2 * math.pi) * (r2 or r)) for t in range(21)]
cera([(110, 400), (790, 400), (790, 420), (110, 420), (110, 400)], (92, 58, 30), 11); [cera([(x, 420), (x, 560)], (92, 58, 30), 10) for x in (160, 740)]
for i, (c, n) in enumerate((((40, 70, 130), "Evan"), ((150, 30, 26), "Inés"), ((60, 100, 46), "Tomás"), ((180, 90, 30), "Nora"), ((70, 50, 100), "Abel"))):
    x = 190 + i * 118; cera(cir(x, 290, 28), c); cera([(x, 318), (x, 396)], c); cera([(x - 32, 372), (x, 338), (x + 32, 372)], c); d.ellipse((x - 11, 283, x - 6, 288), fill=c); d.ellipse((x + 6, 283, x + 11, 288), fill=c); cera([(x - 10, 302), (x, 307), (x + 10, 302)], c, 5); cera(cir(x, 398, 24, 7), (120, 120, 116), 5); d.text((x, 234), n, (40, 32, 28), font=mano(40), anchor="mm")
x = 836; cera(cir(x, 300, 34), (74, 74, 74)); cera([(x, 334), (x, 480)], (74, 74, 74)); cera([(x - 40, 430), (x, 372), (x + 34, 430)], (74, 74, 74)); cera([(x, 480), (x - 22, 570)], (74, 74, 74)); cera([(x, 480), (x + 22, 570)], (74, 74, 74)); [cera([(x - 26 + k * 13, 292 + (k % 2) * 18), (x - 14 + k * 13, 304 - (k % 2) * 6)], (110, 26, 20), 4) for k in range(4)]; d.text((x - 6, 238), "yo", (40, 32, 28), font=mano(44), anchor="mm")
d.text((60, 70), "la cena de los primos", (110, 22, 16), font=mano(66), anchor="lm"); d.text((60, 120), "mamá dice que si se portan bien se quedan", (52, 42, 36), font=mano(36), anchor="lm")
a = np.asarray(im, float) * (.66 + .42 * ruido(w, h, 60) + .1 * ruido(w, h, 3) - .05)[..., None]; Image.fromarray(np.clip(a, 0, 255).astype("uint8")).save(S + "dibujo_primos.jpg", quality=88)
# lo escrito junto a los ganchos
def pared(lin, sale, w=900, h=560, t=58, c=(28, 20, 17), papel=False):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for i, l in enumerate(lin): d.text(((64 if papel else 20) + R.randint(0, 14), (58 if papel else 36) + i * (h - (70 if papel else 40)) / len(lin)), l, c + (228,), font=mano(t), anchor="lm")
    im = tuerce(im, 2.4, 22); a = np.asarray(im, float).copy(); a[..., 3] *= .6 + .6 * ruido(w, h, 6); a[..., 3] = np.clip(a[..., 3], 0, 255)
    if papel:       # en una hoja clavada: escrito en el ladrillo, con la sangre que baja por encima, no se leía
        y, x = np.mgrid[0:h, 0:w]; b = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)) + (ruido(w, h, 34) - .5) * 26 + (ruido(w, h, 6) - .5) * 8
        k = a[..., 3:] / 255; f = np.array([176, 160, 126.]) * (.62 + .4 * ruido(w, h, 90) + .1 * ruido(w, h, 4))[..., None] * np.clip(.55 + b / 60, 0, 1)[..., None]
        a[..., :3] = f * (1 - k) + a[..., :3] * k; a[..., 3] = np.clip((b - 6) * 60, 0, 255)
    Image.fromarray(a.astype("uint8")).save(S + sale)
pared(["cómo se cuelgan:", "la de las visitas, la última", "la del bosque va antes que la de mamá", "papá nunca al lado del bosque", "papá no es el primero. ya no"], "nota_mascaras.png", w=1100, h=520, t=62, papel=True)

# los rótulos del cuadro del sótano, esmaltados y descascarillados
w, h = 2040, 102; im = Image.new("RGBA", (w, h), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
for i, t in enumerate(("PASILLO", "CALDERA", "TALLER", "ALMACÉN", "CONTENCIÓN")):
    x = w / 2 + (i - 2) * 400; d.rounded_rectangle((x - 175, 14, x + 175, 88), 8, fill=(142, 132, 106, 255), outline=(40, 34, 26, 255), width=4); q = 50
    while d.textlength(t, font=fell(q)) > 310: q -= 2
    d.text((x, 50), t, (24, 18, 14, 255), font=fell(q), anchor="mm")
a = np.asarray(im, float).copy(); a[..., :3] *= (.55 + .6 * ruido(w, h, 16))[..., None]; Image.fromarray(np.clip(a, 0, 255).astype("uint8")).save(S + "rotulos_cuadro.png")
