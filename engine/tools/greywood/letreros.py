"""Nombres grabados de la cámara y los chistes de Tomás en las paredes: python3 letreros.py <engine/greywood/texturas>"""
import sys, random, numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
OUT = sys.argv[1]; G = "/usr/share/fonts/truetype/google-fonts/"
import glob
def fuente(*ns):
    for n in ns:
        f = glob.glob(G + "**/" + n + "*.ttf", recursive=True)
        if f: return f[0]
    raise SystemExit("falta " + str(ns))
random.seed(1931)
# ---- los nombres: contados, uno detrás de otro; la guardiana, casi borrada
W, H = 1536, 768
f0 = fuente("Cardo-Bold")
noms = "ALDRIC HOLLOWAY,WINIFRED LOWE,GIDEON PRAED,CLARA VANE,HESTER GRIMM,CYRUS MANE,LENORE ASH,TABITHA REEVE,JOHANNA STRAND,ISOLDE WARD,DELILAH ROOK,EDMUND CARROW,RUTH ASHBY,SILAS THORNE,MAUD PELL,OWEN GARRICK,IDA MARSH,PERCY LANE,NELL COBB,ARTHUR QUILL,AGNES DREW,HUGO FENN,MABEL ROWE,JONAS KEEL,EFFIE STONE,WALTER BRAY,ROSE TANNER,AMOS HALE,LILY CROFT,SAMUEL PIKE,EDITH MOSS,NED FARROW,ADA WREN".split(",")
random.shuffle(noms)
im = Image.new("L", (W, H), 0); d = ImageDraw.Draw(im); y = 26; n = 41
while y < H - 70:
    x = random.randint(20, 60)
    while x < W - 260:
        f = ImageFont.truetype(f0, random.randint(38, 50)); t = f"{n} · {noms[(n - 41) % len(noms)]}"
        w = d.textlength(t, font=f)
        if x + w > W - 20: break
        if y > 500 and y < 660 and x + w > 540 and x < 1090:      # el hueco de la guardiana
            x = 1100; continue
        capa = Image.new("L", (int(w) + 20, 90), 0); ImageDraw.Draw(capa).text((8, 12), t, font=f, fill=255)
        capa = capa.rotate(random.uniform(-1.6, 1.6), Image.BICUBIC); im.paste(255, (int(x), int(y)), capa); x += w + random.randint(34, 70); n += 1
    y += random.randint(66, 78)
v = Image.new("L", (520, 130), 0); ImageDraw.Draw(v).text((14, 14), "A. VARNE", font=ImageFont.truetype(f0, 84), fill=255)
im.paste(120, (580, 566), v.rotate(1.2, Image.BICUBIC))
a = np.asarray(im).astype(np.float32) / 255
luz = np.roll(np.roll(a, 2, 0), 2, 1); borde = np.clip(luz - a, 0, 1)
rgba = np.zeros((H, W, 4), np.float32); rgba[..., :3] = np.array([12, 11, 9])
rgba[..., 3] = a * 205
m = borde > .15; rgba[m, :3] = [150, 142, 122]; rgba[..., 3] = np.maximum(rgba[..., 3], borde * 130)
Image.fromarray(rgba.astype(np.uint8), "RGBA").save(OUT + "/nombres_grabados.png")
# ---- los chistes de Tomás, con carbón, cada vez con menos gracia
f1 = sys.argv[2]      # Rock Salt (npm @fontsource/rock-salt, OFL)
CH = ["Toc, toc.\n¿Quién es?\nEl fontanero.", "Reglas de la casa:\n1. No corras.\n2. No comas.\n3. Es broma. Corre.", "Toc, toc.\n¿Quién es?\n¿Quién es?\n¿QUIÉN ES?", "Al final\nno era un chiste"]
for i, t in enumerate(CH):
    W, H = 768, 512
    im = Image.new("L", (W, H), 0); d = ImageDraw.Draw(im)
    ls = t.split("\n"); tam = 58 if len(ls) < 4 else 50; y = (H - len(ls) * tam * 1.75) / 2
    for l in ls:
        f = ImageFont.truetype(f1, tam); w = d.textlength(l, font=f); c = Image.new("L", (int(w) + 60, int(tam * 2.6)), 0)
        ImageDraw.Draw(c).text((26, 14), l, font=f, fill=255); c = c.rotate(random.uniform(-3, 2), Image.BICUBIC)
        im.paste(255, (int(40 + random.randint(0, 36)), int(y)), c); y += tam * 1.75
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(.8))).astype(np.float32) / 255; r = np.random.RandomState(i)
    g = np.asarray(Image.fromarray((r.rand(H // 3, W // 3) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)).astype(np.float32) / 255
    k = np.clip(a * (.35 + 1.0 * g) * 1.05, 0, 1) * (r.rand(H, W) * .35 + .65)
    o = np.zeros((H, W, 4), np.float32); o[..., :3] = [20, 18, 17]; o[..., 3] = k * 225
    Image.fromarray(o.astype(np.uint8), "RGBA").save(f"{OUT}/chiste_{i}.png")
print("ok", f0, f1)
