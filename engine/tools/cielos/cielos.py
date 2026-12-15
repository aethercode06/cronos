"""Cielos de noche de Poly Haven (CC0): hoja con las miniaturas de los HDRI de noche y descarga de los pedidos
(HDR 2K y su versión JPG) para Greywood. Uso: python cielos.py <salida> [ids separados por comas]"""
import json, sys, os, io, urllib.request
UA = {"User-Agent": "AetherCode/1.0"}
def get(u): return urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=180).read()
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
pedidos = [k for k in (sys.argv[2].split(",") if len(sys.argv) > 2 else []) if k]
a = json.loads(get("https://api.polyhaven.com/assets?t=hdris"))
noche = {k: v for k, v in a.items() if "night" in v.get("categories", []) or "night" in v.get("tags", []) or "moon" in " ".join(v.get("tags", []))}
json.dump({k: {"cat": v.get("categories"), "tags": v.get("tags"), "name": v.get("name")} for k, v in noche.items()}, open(out + "/noche.json", "w"), indent=1)
from PIL import Image, ImageDraw
ks = sorted(noche); S = (320, 160); W = 4
hoja = Image.new("RGB", (W * S[0], ((len(ks) + W - 1) // W) * (S[1] + 14)), "white"); d = ImageDraw.Draw(hoja)
for i, k in enumerate(ks):
    try:
        im = Image.open(io.BytesIO(get(f"https://cdn.polyhaven.com/asset_img/thumbs/{k}.png?width=320&height=160"))).convert("RGB").resize(S)
        x, y = (i % W) * S[0], (i // W) * (S[1] + 14); hoja.paste(im, (x, y)); d.text((x + 2, y + S[1]), k, fill="black")
    except Exception as e:
        print("mini", k, e)
hoja.save(out + "/hoja.jpg", quality=85); print("NOCHE", len(ks))
for k in pedidos:
    try:
        f = json.loads(get(f"https://api.polyhaven.com/files/{k}"))
        dst = os.path.join(out, k); os.makedirs(dst, exist_ok=True)
        h = f["hdri"]["2k"]["hdr"]["url"]
        open(os.path.join(dst, k + "_2k.hdr"), "wb").write(get(h))
        tm = f.get("tonemapped", {}).get("url")
        if tm:
            im = Image.open(io.BytesIO(get(tm))).convert("RGB")
            im.resize((4096, 2048), Image.LANCZOS).save(os.path.join(dst, k + "_4k.jpg"), quality=90)
        print("OK", k)
    except Exception as e:
        print("FALLO", k, e)
