"""Atlas de papeles y etiquetas de greywood/hogar (cartas, periódicos, naipes, etiquetas, fotos, listas de Damian).
Uso: python3 hogar_atlas.py <engine>  → greywood/hogar/atlas.jpg y celdas en CELDAS (u0, v0, u1, v1; v hacia abajo)."""
import sys, os, random, math
S = 1024
C = {  # x, y, ancho, alto (px)
 "blanco": (4, 4, 56, 56), "sobre": (64, 0, 192, 120), "sobre2": (256, 0, 192, 120), "carta": (448, 0, 144, 200), "lista": (592, 0, 144, 200),
 "lista2": (736, 0, 144, 200), "calendario": (880, 0, 144, 200), "periodico": (0, 200, 256, 340), "revista": (256, 200, 200, 270),
 "lata1": (456, 200, 284, 90), "lata2": (740, 200, 284, 90), "lata3": (456, 290, 284, 90), "tarro": (740, 290, 284, 90),
 "pastillas": (456, 380, 200, 60), "botica": (656, 380, 200, 60), "licor": (856, 380, 168, 110), "naipe1": (456, 490, 72, 104), "naipe2": (528, 490, 72, 104),
 "naipe3": (600, 490, 72, 104), "naipe4": (672, 490, 72, 104), "dorso": (744, 490, 72, 104), "caja": (816, 490, 208, 110), "caja2": (816, 600, 208, 110),
 "foto1": (0, 540, 170, 130), "foto2": (170, 540, 130, 170), "foto3": (300, 540, 156, 130), "cartel1": (0, 710, 220, 314), "cartel2": (220, 710, 220, 314),
 "cartel3": (440, 710, 220, 314), "plano": (660, 710, 364, 314), "dibujo": (456, 600, 180, 110), "receta": (636, 600, 180, 110)}
CELDAS = {k: (x / S, y / S, (x + w) / S, (y + h) / S) for k, (x, y, w, h) in C.items()}
if __name__ == "__main__":
    from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageEnhance
    import numpy as np, subprocess
    E = sys.argv[1]; R = random.Random(5)
    im = Image.new("RGB", (S, S), (255, 255, 255)); d = ImageDraw.Draw(im)
    def ruta(pat):
        return subprocess.run(["fc-match", "-f", "%{file}", pat], capture_output=True, text=True).stdout
    MANO = ruta("Cardo:italic"); TIP = ruta("Bitstream Charter:bold"); ANT = ruta("Anton"); MAQ = ruta("Anonymous Pro")
    f = lambda p, t: ImageFont.truetype(p, t)
    def papel(k, col):
        x, y, w, h = C[k]; d.rectangle([x, y, x + w, y + h], fill=col); return x, y, w, h
    def mano(x, y, t, tam, col=(30, 26, 40), giro=0):
        F = f(MANO, tam); q = Image.new("RGBA", (int(F.getlength(t)) + 12, tam + 12)); ImageDraw.Draw(q).text((4, 2), t, font=F, fill=col + (230,))
        a = np.array(q); b = np.zeros_like(a)
        for i in range(a.shape[1]):
            b[:, i] = np.roll(a[:, i], int(1.2 * math.sin(i * 0.13 + tam) + R.random() * 0.8), 0)
        q = Image.fromarray(b).rotate(giro, expand=True, resample=Image.BICUBIC); im.paste(q, (int(x), int(y)), q)
    for k, n in (("sobre", "Sra. E. Greywood"), ("sobre2", "Sr. D. Greywood")):
        x, y, w, h = papel(k, (196, 178, 140)); d.line([x, y, x + w // 2, y + h * 0.55, x + w, y], fill=(150, 130, 96), width=2)
        d.rectangle([x + w - 34, y + 8, x + w - 8, y + 40], fill=(120, 40, 34)); d.ellipse([x + w - 66, y + 6, x + w - 26, y + 46], outline=(40, 40, 46), width=2)
        mano(x + 40, y + 58, n, 17); mano(x + 40, y + 78, "Greywood, camino del bosque", 12)
        if k == "sobre2": mano(x + 14, y + 98, "DEVUELTO SIN ABRIR", 12, (130, 20, 20))
    x, y, w, h = papel("carta", (206, 192, 158))
    for i, t in enumerate(["Querida Elena:", "", "No has contestado a", "ninguna de mis cartas.", "El niño debe ir a la", "escuela. Dicen en el", "pueblo que por la noche", "se oye cantar en la", "casa. Contéstame.", "", "        Tu hermana"]): mano(x + 8, y + 6 + i * 17, t, 14)
    for k, L in (("lista", ["sal (mucha)", "cuerda", "bolsas grandes", "lejía", "velas", "carne NO", "", "cambiar la", "cerradura de", "la chica"]),
                 ("lista2", ["MAMÁ:", "agua 8:00", "carne 21:00", "no hablarle", "no mirarla", "NO contestar", "si te llama", "", "(no es ella)"])):
        x, y, w, h = papel(k, (190, 182, 160))
        for i in range(10): d.line([x + 4, y + 22 + i * 18, x + w - 4, y + 22 + i * 18], fill=(150, 160, 170))
        for i, t in enumerate(L):
            mano(x + 10, y + 4 + i * 18, t, 16, (50, 10, 10) if k == "lista2" else (24, 24, 34))
        if k == "lista":
            for i in (0, 1, 2, 4): d.line([x + 8, y + 14 + i * 18, x + 108, y + 13 + i * 18], fill=(24, 24, 34), width=2)
    x, y, w, h = papel("calendario", (200, 190, 164)); d.rectangle([x, y, x + w, y + 40], fill=(110, 30, 26)); d.text((x + 16, y + 6), "NOVIEMBRE", font=f(TIP, 20), fill=(220, 210, 190))
    for i in range(30):
        cx, cy = x + 8 + (i % 7) * 19, y + 50 + (i // 7) * 29; d.text((cx, cy), str(i + 1), font=f(TIP, 12), fill=(30, 30, 30))
        if i < 21: d.line([cx - 2, cy, cx + 14, cy + 16], fill=(120, 16, 12), width=2); d.line([cx + 14, cy, cx - 2, cy + 16], fill=(120, 16, 12), width=2)
    x, y, w, h = papel("periodico", (178, 170, 148)); d.text((x + 14, y + 6), "EL VALLE DIARIO", font=f(TIP, 27), fill=(20, 20, 20)); d.line([x + 8, y + 42, x + w - 8, y + 42], fill=(20, 20, 20), width=2)
    d.text((x + 12, y + 48), "OTRA JOVEN DESAPARECE", font=f(ANT, 24), fill=(20, 20, 20)); d.text((x + 12, y + 78), "CERCA DEL BOSQUE", font=f(ANT, 24), fill=(20, 20, 20))
    for c in range(3):
        for i in range(36):
            if c == 1 and i < 18: continue
            d.line([x + 12 + c * 80, y + 116 + i * 6, x + 12 + c * 80 + R.randint(56, 72), y + 116 + i * 6], fill=(70, 68, 62), width=2)
    x, y, w, h = papel("revista", (150, 60, 44)); d.text((x + 16, y + 8), "HOGAR", font=f(ANT, 58), fill=(224, 206, 160)); d.text((x + 16, y + 236), "Recetas para el invierno", font=f(TIP, 14), fill=(224, 206, 160)); d.ellipse([x + 40, y + 90, x + 160, y + 220], fill=(196, 150, 90)); d.ellipse([x + 66, y + 112, x + 134, y + 180], fill=(110, 50, 30))
    for k, c1, c2, t, s in (("lata1", (120, 26, 20), (214, 196, 150), "TOMATE", "entero · 400 g"), ("lata2", (34, 62, 44), (214, 200, 160), "GUISANTES", "finos"), ("lata3", (30, 44, 76), (210, 180, 90), "SARDINAS", "en aceite")):
        x, y, w, h = papel(k, c1); d.rectangle([x, y + 8, x + w, y + 14], fill=c2); d.rectangle([x, y + h - 14, x + w, y + h - 8], fill=c2)
        for o in (0, 142): d.text((x + 12 + o, y + 18), t, font=f(ANT, 28), fill=c2); d.text((x + 14 + o, y + 54), s, font=f(TIP, 13), fill=c2)
    x, y, w, h = papel("tarro", (255, 255, 255)); d.rectangle([x + 14, y + 12, x + 120, y + 78], fill=(206, 192, 156)); mano(x + 22, y + 18, "CIRUELAS", 18); mano(x + 34, y + 44, "oct. 1987", 15); d.rectangle([x + 156, y + 12, x + 262, y + 78], fill=(206, 192, 156)); mano(x + 166, y + 18, "NO ABRIR", 18, (110, 14, 10)); mano(x + 176, y + 44, "de mamá", 15)
    x, y, w, h = papel("pastillas", (206, 200, 184)); d.rectangle([x, y, x + w, y + 14], fill=(120, 30, 26)); d.text((x + 8, y + 16), "FENOBARBITAL", font=f(TIP, 17), fill=(20, 20, 20)); d.text((x + 8, y + 38), "E. Greywood · 1 cada noche", font=f(MAQ, 12), fill=(20, 20, 20))
    x, y, w, h = papel("botica", (198, 184, 146)); d.rectangle([x + 4, y + 4, x + w - 4, y + h - 4], outline=(60, 40, 26), width=2); d.text((x + 30, y + 8), "LÁUDANO", font=f(TIP, 24), fill=(60, 20, 16)); d.text((x + 52, y + 36), "VENENO", font=f(TIP, 16), fill=(120, 20, 16))
    x, y, w, h = papel("licor", (190, 168, 116)); d.rectangle([x + 4, y + 4, x + w - 4, y + h - 4], outline=(60, 30, 16), width=3); d.text((x + 24, y + 14), "OLD CROW", font=f(ANT, 32), fill=(50, 22, 12)); d.text((x + 34, y + 66), "whiskey · 1971", font=f(TIP, 15), fill=(50, 22, 12))
    x, y, w, h = papel("dorso", (110, 24, 22)); [d.line([x + i, y, x + i - 60, y + h], fill=(190, 160, 120)) for i in range(0, 140, 10)]; [d.line([x + i - 60, y, x + i, y + h], fill=(190, 160, 120)) for i in range(0, 140, 10)]; d.rectangle([x, y, x + w - 1, y + h - 1], outline=(212, 204, 182), width=6)
    for k, n, c in (("naipe1", "A", (20, 20, 20)), ("naipe2", "Q", (140, 20, 20)), ("naipe3", "7", (20, 20, 20)), ("naipe4", "K", (140, 20, 20))):
        x, y, w, h = papel(k, (212, 204, 182)); d.text((x + 7, y + 4), n, font=f(TIP, 24), fill=c); d.text((x + 20, y + 32), n, font=f(TIP, 46), fill=c); d.rectangle([x + 2, y + 2, x + w - 3, y + h - 3], outline=(120, 110, 90))
    for k, a, b in (("caja", "ZAPATOS", "1981 – 1984"), ("caja2", "LAURA M.", "nov. 86")):
        x, y, w, h = papel(k, (150, 116, 76)); mano(x + 14, y + 10, a, 36, (24, 18, 14)); mano(x + 40, y + 62, b, 24, (24, 18, 14))
    ret = Image.open(E + "/greywood/texturas/gw_retrato_familia.jpg").convert("L").convert("RGB"); W, H = ret.size
    vic = Image.open(E + "/zarek/terror/fotos_victimas.jpg").convert("RGB"); vw, vh = vic.size; may = Image.open(E + "/greywood/texturas/gw_fotos_maya.jpg").convert("RGB")
    def sepia(q):
        g = (np.asarray(q.convert("L"), np.float32)[..., None] / 255) ** 0.65; return Image.fromarray((np.clip(g * np.array([1.0, 0.86, 0.66]) * 0.9 + 0.06, 0, 1) * 255).astype("uint8"))
    for k, caj in (("foto1", (0.05, 0.05, 0.95, 0.75)), ("foto2", (0.3, 0.05, 0.75, 0.75)), ("foto3", (0.0, 0.1, 0.7, 0.8))):
        x, y, w, h = papel(k, (212, 202, 178)); q = sepia(ret.crop([int(caj[0] * W), int(caj[1] * H), int(caj[2] * W), int(caj[3] * H)]).resize((w - 16, h - 16))); im.paste(q, (x + 8, y + 8))
    may.save("/tmp/ll/may.jpg") if os.path.isdir("/tmp/ll") else None
    vic.save("/tmp/ll/vic.jpg") if os.path.isdir("/tmp/ll") else None
    CARAS = [(386, 62, 461, 142), (496, 194, 571, 274), (613, 326, 690, 408)]
    for k, cc, n in (("cartel1", CARAS[0], "LAURA, 22"), ("cartel2", CARAS[1], "INÉS, 19"), ("cartel3", CARAS[2], "TOMÁS, 34")):
        x, y, w, h = papel(k, (196, 188, 166)); d.text((x + 14, y + 8), "SE BUSCA", font=f(ANT, 46), fill=(120, 20, 16))
        q = ImageEnhance.Brightness(vic.crop(cc).convert("L")).enhance(1.7).resize((150, 160)); im.paste(q.convert("RGB"), (x + 35, y + 72)); d.text((x + 30, y + 240), n, font=f(ANT, 32), fill=(24, 24, 24)); d.text((x + 16, y + 288), "vista cerca del bosque", font=f(MAQ, 14), fill=(24, 24, 24))
    x, y, w, h = papel("plano", (186, 176, 146))
    for r in ((30, 30, 150, 120), (150, 30, 220, 200), (220, 30, 330, 140), (30, 120, 150, 270), (220, 140, 330, 270), (150, 200, 220, 270)): d.rectangle([x + r[0], y + r[1], x + r[2], y + r[3]], outline=(40, 40, 60), width=3)
    for q in ((90, 70), (270, 210), (180, 240)): d.line([x + q[0] - 10, y + q[1] - 10, x + q[0] + 10, y + q[1] + 10], fill=(140, 16, 12), width=4); d.line([x + q[0] + 10, y + q[1] - 10, x + q[0] - 10, y + q[1] + 10], fill=(140, 16, 12), width=4)
    mano(x + 40, y + 280, "por aquí entran. por aquí NO salen", 20, (120, 14, 10))
    x, y, w, h = papel("dibujo", (204, 196, 172)); d.line([x + 10, y + 90, x + 170, y + 86], fill=(40, 90, 40), width=4); d.polygon([(x + 30, y + 88), (x + 30, y + 46), (x + 56, y + 22), (x + 82, y + 46), (x + 82, y + 88)], outline=(120, 40, 30)); d.ellipse([x + 118, y + 26, x + 134, y + 42], fill=(10, 10, 10)); d.line([x + 126, y + 42, x + 126, y + 76], fill=(10, 10, 10), width=4); d.line([x + 104, y + 40, x + 148, y + 62], fill=(10, 10, 10), width=3)
    x, y, w, h = papel("receta", (206, 196, 168)); [mano(x + 8, y + 4 + i * 19, t, 15) for i, t in enumerate(["Sopa de hueso", "- 2 huesos grandes", "- cebolla, sal", "- cocer toda la noche", "- que NO pregunte"])]
    # papel viejo: manchas y bordes sucios (no en «blanco» ni en lo transparente del tarro)
    r = np.random.RandomState(3); n = np.asarray(Image.fromarray((r.rand(24, 24) * 255).astype("uint8")).resize((S, S), Image.BICUBIC), np.float32) / 255; g = r.rand(S, S).astype(np.float32)
    a = np.asarray(im, np.float32); k = np.clip(0.72 + n * 0.4, 0, 1)[..., None] * (0.94 + 0.06 * g[..., None]) * np.array([1, 0.97, 0.9]); q = a * k
    x, y, w, h = C["blanco"]; q[:y + h + 4, :x + w + 4] = 255
    Image.fromarray(np.clip(q, 0, 255).astype("uint8")).save(E + "/greywood/hogar/atlas.jpg", quality=92)
