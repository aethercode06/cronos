"""Busca fotos de manos de verdad agarrando cosas (Openverse, cualquier licencia: las fotos NO van al juego, solo
se usan como referencia para medir la postura de los dedos), detecta la mano con MediaPipe Hands (21 articulaciones en 3D) y guarda los puntos de cada mano, el
autor y la licencia, y hojas con los puntos dibujados para elegir a ojo.
python3 buscar_fotos.py consultas.json salida/"""
import json, os, sys, time, urllib.request, urllib.parse, io
from PIL import Image, ImageDraw
import numpy as np
import mediapipe as mp

consultas = json.load(open(sys.argv[1]))
out = sys.argv[2]
os.makedirs(out + "/fotos", exist_ok=True)
UA = {"User-Agent": "AetherCode-agarres/1.0 (juego; contacto por GitHub)"}
hands = mp.solutions.hands.Hands(static_image_mode=True, max_num_hands=2, model_complexity=1, min_detection_confidence=0.6)
UNIONES = [(0,1),(1,2),(2,3),(3,4),(0,5),(5,6),(6,7),(7,8),(5,9),(9,10),(10,11),(11,12),(9,13),(13,14),(14,15),(15,16),(13,17),(17,18),(18,19),(19,20),(0,17)]
resultado = {}
for clave, cfg in consultas.items():
    if clave.startswith("_"):
        continue
    vistos = set()
    buenos = []
    for q in cfg["q"]:
        for pagina in (1, 2, 3):
            url = "https://api.openverse.org/v1/images/?" + urllib.parse.urlencode({"q": q, "page_size": 20, "page": pagina})
            try:
                r = json.load(urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=30))
            except Exception as e:
                print("fallo busqueda", q, e); continue
            for it in r.get("results", []):
                if it["id"] in vistos:
                    continue
                vistos.add(it["id"])
                try:
                    data = urllib.request.urlopen(urllib.request.Request(it["url"], headers=UA), timeout=30).read()
                    im = Image.open(io.BytesIO(data)).convert("RGB")
                except Exception:
                    continue
                im.thumbnail((1024, 1024))
                res = hands.process(np.array(im))
                if not res.multi_hand_landmarks:
                    continue
                manos = []
                for i, lm in enumerate(res.multi_hand_landmarks):
                    lado = res.multi_handedness[i].classification[0]
                    w3 = res.multi_hand_world_landmarks[i]
                    manos.append({"lado": lado.label, "conf": lado.score,
                                  "img": [[p.x, p.y, p.z] for p in lm.landmark],
                                  "mundo": [[p.x, p.y, p.z] for p in w3.landmark]})
                n = len(buenos)
                nombre = f"{clave}_{n:02d}.jpg"
                d = ImageDraw.Draw(im)
                W, H = im.size
                for m in manos:
                    pts = [(p[0] * W, p[1] * H) for p in m["img"]]
                    for a, b in UNIONES:
                        d.line([pts[a], pts[b]], fill=(255, 40, 40), width=3)
                    for p in pts:
                        d.ellipse([p[0]-4, p[1]-4, p[0]+4, p[1]+4], fill=(255, 230, 0))
                im.save(f"{out}/fotos/{nombre}", quality=85)
                buenos.append({"foto": nombre, "titulo": it.get("title"), "autor": it.get("creator"), "licencia": it.get("license"), "version": it.get("license_version"), "fuente": it.get("foreign_landing_url"), "manos": manos})
                print(clave, n, it.get("title"), it.get("license"), [m["lado"] for m in manos], flush=True)
                if len(buenos) >= cfg.get("n", 24):
                    break
            if len(buenos) >= cfg.get("n", 24):
                break
            time.sleep(1)
        if len(buenos) >= cfg.get("n", 24):
            break
    resultado[clave] = buenos
    # hoja de contacto
    if buenos:
        th = []
        for i, b in enumerate(buenos):
            im = Image.open(f"{out}/fotos/{b['foto']}"); im.thumbnail((320, 320))
            c = Image.new("RGB", (320, 340), (20, 20, 20)); c.paste(im, (0, 0))
            ImageDraw.Draw(c).text((4, 322), f"{i} {b['licencia']} {b['autor']}"[:50], fill=(255, 255, 0))
            th.append(c)
        cols = 6
        hoja = Image.new("RGB", (cols * 320, ((len(th) + cols - 1) // cols) * 340))
        for i, c in enumerate(th):
            hoja.paste(c, ((i % cols) * 320, (i // cols) * 340))
        hoja.save(f"{out}/hoja_{clave}.jpg", quality=80)
json.dump(resultado, open(f"{out}/agarres.json", "w"), ensure_ascii=False, indent=1)
