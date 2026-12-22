# Escritos en la pared para GwTerror: letras hechas a mano (sangre seca y carbón), con chorreones.
import sys, math, random
try:
    import cairo
except ImportError:
    import cairocffi as cairo
OUT = sys.argv[1]
TEXTOS = ["¿HAS CENADO?", "SOIS CINCO", "TE VE", "NO ES ELLA", "CIEN", "SIÉNTATE"]
W, H = 1024, 512
for i, t in enumerate(TEXTOS):
    random.seed(7 + i * 13)
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    c = cairo.Context(s)
    sangre = i % 3 != 1
    col = (0.32, 0.03, 0.02) if sangre else (0.06, 0.05, 0.045)
    c.select_font_face("DejaVu Sans", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD)
    tam = 200 if len(t) <= 5 else (128 if len(t) <= 10 else 98)
    c.set_font_size(tam)
    _e = c.text_extents(t)
    class X: pass
    ext = X(); ext.width, ext.height, ext.x_advance = _e[2], _e[3], _e[4]
    x0 = (W - ext.x_advance) / 2
    y0 = H * 0.52 + ext.height / 2 - 20
    # letra a letra, torcida y a distinta altura, trazada a mano varias veces
    x = x0
    for ch in t:
        e = X(); e.x_advance = c.text_extents(ch)[4]
        c.save()
        c.translate(x, y0 + random.uniform(-14, 14))
        c.rotate(random.uniform(-0.12, 0.12))
        c.scale(random.uniform(0.85, 1.1), random.uniform(0.9, 1.15))
        c.text_path(ch)
        c.restore()
        x += e.x_advance * random.uniform(0.95, 1.08)
    path0 = c.copy_path()
    fase = random.uniform(0, 10)
    def mover(x, y):
        return (x + 7 * math.sin(y * 0.045 + fase) + 3 * math.sin(x * 0.13 + y * 0.07),
                y + 6 * math.sin(x * 0.05 + fase * 1.7) + 3 * math.cos(y * 0.11 + x * 0.03))
    c.new_path()
    for tipo, pts in path0:
        if tipo == 0:
            c.move_to(*mover(*pts))
        elif tipo == 1:
            c.line_to(*mover(*pts))
        elif tipo == 2:
            a, b, d = mover(pts[0], pts[1]), mover(pts[2], pts[3]), mover(pts[4], pts[5])
            c.curve_to(a[0], a[1], b[0], b[1], d[0], d[1])
        else:
            c.close_path()
    path = c.copy_path()
    for k in range(6):
        c.new_path()
        c.save()
        c.translate(random.uniform(-3, 3), random.uniform(-3, 3))
        c.append_path(path)
        c.restore()
        c.set_source_rgba(*col, 0.18 + k * 0.04)
        c.set_line_width(random.uniform(4, 10))
        c.stroke()
    c.new_path()
    c.append_path(path)
    c.set_source_rgba(*col, 0.82)
    c.fill()
    # chorreones (solo la sangre)
    if sangre:
        for k in range(int(len(t) * 1.4)):
            px = random.uniform(x0, x0 + ext.x_advance)
            py = y0 + random.uniform(-10, 8)
            largo = random.uniform(40, 190)
            ancho = random.uniform(3, 8)
            c.move_to(px - ancho / 2, py)
            c.curve_to(px - ancho / 2, py + largo * 0.5, px - ancho * 0.2, py + largo * 0.8, px, py + largo)
            c.curve_to(px + ancho * 0.2, py + largo * 0.8, px + ancho / 2, py + largo * 0.5, px + ancho / 2, py)
            c.close_path()
            c.set_source_rgba(*col, random.uniform(0.55, 0.8))
            c.fill()
            c.arc(px, py + largo, ancho * 0.75, 0, 2 * math.pi)
            c.fill()
    # manchas y salpicaduras
    for k in range(40):
        px, py = random.uniform(x0 - 40, x0 + ext.x_advance + 40), random.uniform(y0 - ext.height - 40, y0 + 60)
        c.arc(px, py, random.uniform(1, 5), 0, 2 * math.pi)
        c.set_source_rgba(*col, random.uniform(0.3, 0.7))
        c.fill()
    s.write_to_png("/tmp/p55/esc/crudo.png")
    # textura: la pintura no cubre igual en todas partes (más fina donde el dedo se quedó sin), bordes suaves
    from PIL import Image, ImageFilter, ImageChops
    import numpy as np
    im = Image.open("/tmp/p55/esc/crudo.png").convert("RGBA")
    a = np.asarray(im).astype(np.float32)
    rs = np.random.RandomState(i)
    ruido = Image.fromarray((rs.rand(H // 8, W // 8) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)
    rr = np.asarray(ruido).astype(np.float32) / 255.0
    trazos = np.tile((rs.rand(1, W) * 0.5 + 0.5), (H, 1)).astype(np.float32)
    trazos = np.asarray(Image.fromarray((trazos * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2))).astype(np.float32) / 255.0
    a[..., 3] *= np.clip(0.45 + 0.75 * rr, 0, 1) * (0.75 + 0.25 * trazos)
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(1.2))
    im.save("%s/escrito_%d.png" % (OUT, i))
    print("escrito", i, t)
