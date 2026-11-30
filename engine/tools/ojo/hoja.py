"""Hoja de revisión: une las fotos del ojo en cuadrículas con su info debajo, y mide lo básico de cada una.
uso: python3 hoja.py <carpeta> [por_hoja=6]"""
import sys, json, os
from PIL import Image, ImageDraw, ImageStat
d = sys.argv[1]; n = int(sys.argv[2]) if len(sys.argv) > 2 else 6
info = {}
if os.path.exists(f"{d}/info.txt"):
    for l in open(f"{d}/info.txt"):
        try: j = json.loads(l); info[j["foto"]] = j
        except Exception: pass
def j_ok(j): return j.get("linterna") and j.get("estado") == "juego"
fotos = sorted(f for f in os.listdir(d) if f.endswith(".jpg"))
W, H = 585, 270
hojas = 0
for i in range(0, len(fotos), n):
    grupo = fotos[i:i+n]
    hoja = Image.new("RGB", (W*2, (H+46)*((len(grupo)+1)//2)), (20, 20, 20))
    dr = ImageDraw.Draw(hoja)
    for k, f in enumerate(grupo):
        im = Image.open(f"{d}/{f}").convert("RGB")
        g = im.convert("L"); st = ImageStat.Stat(g)
        hist = g.histogram(); negro = sum(hist[:12]) / sum(hist)
        x, y = (k % 2) * W, (k // 2) * (H + 46)
        hoja.paste(im.resize((W, H)), (x, y))
        j = info.get(f, {})
        quemado = sum(hist[250:]) / sum(hist)
        avisos = []
        if st.mean[0] < 14 and j_ok(info.get(f, {})): avisos.append("NEGRA con linterna")
        if quemado > 0.12: avisos.append(f"QUEMADA {quemado*100:.0f}%")
        t1 = f"{f}  brillo {st.mean[0]:.0f}  negro {negro*100:.0f}%  " + " ".join(avisos)
        if avisos: dr.rectangle([x, y, x + W - 1, y + H - 1], outline=(255, 60, 60), width=4)
        t2 = f"{j.get('sala','?')} | luz {'sí' if j.get('linterna') else 'no'} | Damián {j.get('damian_m','?')} m {'VISIBLE' if j.get('damian_en_pantalla') else ''} {j.get('damian_estado','')}"
        dr.text((x+4, y+H+3), t1, fill=(255, 230, 120)); dr.text((x+4, y+H+22), t2, fill=(200, 200, 200))
    hoja.save(f"{d}/hoja_{hojas:02d}.png"); hojas += 1
print("hojas:", hojas)
