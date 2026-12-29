"""Todas las manchas, arañazos, escritos y dibujos de las paredes (zarek/terror/*.png) en una sola hoja: greywood/texturas/manchas.png y manchas.json.
Eran 29 texturas y 51 materiales: cada tono de cada mancha se dibujaba aparte (más de 600 llamadas por planta). python3 atlas_manchas.py <engine>"""
import sys, json, re, numpy as np
from PIL import Image, ImageFilter
E = sys.argv[1]; W, H, P = 4096, 2560, 12
TAM = {"humedad": (488, 488), "sal_vieja": (488, 488), "sangre_charco": (488, 488), "sangre_salp": (488, 488), "rayado": (392, 392), "manos": (712, 712), "aranazos": (356, 712), "esc_ya": (1024, 256), "esc_perdon": (1024, 256), "esc_": (808, 404), "dibujo": (424, 536)}
n = sorted(set("sangre_arrastre_1 sangre_arrastre_2 sangre_salpicadura_1 sangre_salpicadura_2 sangre_salpicadura_3 sangre_charco_1 sangre_charco_2 sangre_charco_3 sangre_pisadas sangre_goteo_1 sangre_goteo_2 manos_sangre manos_sucias esc_ya_viene esc_perdonanos dibujo_familia dibujo_casa dibujo_ojos dibujo_pozo esc_no_mires esc_sigue_aqui esc_palotes esc_no_abras aranazos_puerta aranazos_1 aranazos_2 humedad_1 humedad_2 sal_vieja_1 sal_vieja_2 esc_clara rayado_1 rayado_2".split()))
ims = []
for k in n:
    im = Image.open("%s/zarek/terror/%s.png" % (E, k)).convert("RGBA"); t = next((v for a, v in TAM.items() if k.startswith(a)), None)
    a = np.asarray(im, float); p = a.copy(); p[..., :3] *= a[..., 3:] / 255; im2 = Image.fromarray(np.clip(p, 0, 255).astype("uint8"))      # al encoger, sin el color de lo transparente
    if t: im2 = im2.resize(t, 3)
    b = np.asarray(im2, float).copy(); A = b[..., 3:] / 255; b[..., :3] = np.where(A > .01, b[..., :3] / np.maximum(A, .01), 0)      # (lo transparente lo rellena Godot al importar: fix_alpha_border)
    ims.append((k, Image.fromarray(np.clip(b, 0, 255).astype("uint8"))))
def monta(e):
    l = [(k, i if e == 1 else i.resize((int(i.width * e), int(i.height * e)), 3)) for k, i in ims]; l.sort(key=lambda x: (-x[1].height, -x[1].width)); sheet = Image.new("RGBA", (W, H), (0, 0, 0, 0)); uv = {}; occ = np.zeros((H // 32, W // 32), bool)
    for k, im in l:
        w, h = -(-(im.width + 2 * P) // 32), -(-(im.height + 2 * P) // 32); si = next(((x, y) for y in range(H // 32 - h + 1) for x in range(W // 32 - w + 1) if not occ[y:y + h, x:x + w].any()), None)      # el hueco más alto y más a la izquierda
        if si is None: return None
        x, y = si; occ[y:y + h, x:x + w] = True; X, Y = x * 32 + P, y * 32 + P; sheet.paste(im, (X, Y)); uv[k] = [X / W, Y / H, im.width / W, im.height / H]
    print("escala", e, "ocupado", round(occ.mean() * 100), "%"); return sheet, uv
e = 1.
while (r := monta(e)) is None: e -= .03
sheet, uv = r
sheet.save(E + "/greywood/texturas/manchas.png", optimize=True); json.dump(uv, open(E + "/greywood/texturas/manchas.json", "w")); print(len(uv), "manchas")
