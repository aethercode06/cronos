#!/usr/bin/env python3
"""Portada para la tienda, cartel vertical e icono, con los retratos del propio juego (tests/gw_retrato.tscn a 2560 x 1440) y el rótulo pintado
de los menús. Uso: portada.py <carpeta de retratos> <engine> <salida>"""
import sys, cv2, numpy as np
ret, eng, sal = sys.argv[1:4]; rg = np.random.default_rng(4)
lee = lambda n: cv2.imread(f'{ret}/{n}.jpg').astype(np.float32) / 255
def tono(i, bri=1.0, con=1.0, sat=1.0, tinte=(1, 1, 1)):
    g = i.mean(2, keepdims=True); i = g + (i - g) * sat; i = np.clip(i * bri, 0, 4) * np.array(tinte, np.float32)
    return np.clip(i, 0, 1) ** (1 / con)
def pon(l, i, k, x, y, m=None):
    """Suma (pantalla) la imagen i a escala k con su centro en x, y; m = máscara que la apaga"""
    j = cv2.resize(i, None, fx=k, fy=k, interpolation=cv2.INTER_AREA if k < 1 else cv2.INTER_CUBIC); h, w = j.shape[:2]; H, W = l.shape[:2]
    X, Y = int(x - w / 2), int(y - h / 2); a, b, c, d = max(0, X), max(0, Y), min(W, X + w), min(H, Y + h)
    t = j[b - Y:d - Y, a - X:c - X]
    if m is not None: t = t * m[b:d, a:c, None]
    l[b:d, a:c] = 1 - (1 - l[b:d, a:c]) * (1 - t)
def ruido(h, w, e, r=rg):
    a = 0
    for k in (1, .5, .25): n = r.random((int(h / e / k) + 3, int(w / e / k) + 3)).astype(np.float32); a = a + cv2.resize(n, (w, h), interpolation=cv2.INTER_CUBIC) * k
    return np.clip(a / 1.75, 0, 1)
def pintado(l, n, x, y, an, color, op=1.0):
    p = cv2.imread(f'{eng}/greywood/arte/{n}.png', -1); k = an / p.shape[1]; p = cv2.resize(p, None, fx=k, fy=k, interpolation=cv2.INTER_AREA if k < 1 else cv2.INTER_CUBIC)
    a = p[..., 3:].astype(np.float32) / 255 * op; h, w = a.shape[:2]; c = np.array(color, np.float32)[::-1]
    z = l[y:y + h, x:x + w]; a = a[:z.shape[0], :z.shape[1]]; l[y:y + h, x:x + w] = z * (1 - a) + c * a
def letra(l, txt, x, y, tam, color, mano=True):
    from PIL import Image, ImageDraw, ImageFont
    f = ImageFont.truetype(f"{eng}/greywood/arte/{'CoveredByYourGrace' if mano else 'IMFeENrm28P'}.ttf", tam)
    m = Image.new('L', (l.shape[1], l.shape[0]), 0); ImageDraw.Draw(m).text((x, y), txt, font=f, fill=255); a = np.asarray(m, np.float32)[..., None] / 255
    l[:] = l * (1 - a) + np.array(color, np.float32)[::-1] * a
def acaba(l, n, grano=0.03):
    h, w = l.shape[:2]; l = l + (rg.random((h, w, 1)).astype(np.float32) - .5) * grano; cv2.imwrite(f'{sal}/{n}.png', (np.clip(l, 0, 1) * 255).astype(np.uint8))
    return l
def rampa(W, H, a, b, eje=0):
    v = np.clip((np.arange(W if eje == 0 else H, dtype=np.float32) - a) / (b - a), 0, 1); v = v * v * (3 - 2 * v)
    return np.tile(v, (H, 1)) if eje == 0 else np.tile(v[:, None], (1, W))
def fondo(H, W, cx, cy):
    y, x = np.mgrid[0:H, 0:W].astype(np.float32); d = np.hypot((x - cx) / W, (y - cy) / H * .7)
    return (np.array([.012, .008, .010], np.float32) + np.clip(1 - d * 2.1, 0, 1)[..., None] ** 2 * np.array([.022, .018, .16], np.float32)) * (0.45 + 0.9 * ruido(H, W, 260)[..., None])
def silueta(i):
    """Lo que tapa: el bulto entero, con los huecos cerrados"""
    k = cv2.resize((i.max(2) > .035).astype(np.uint8) * 255, None, fx=.25, fy=.25, interpolation=cv2.INTER_AREA); k = (k > 60).astype(np.uint8)
    k = cv2.morphologyEx(k, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)); k = cv2.morphologyEx(k, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (61, 61)))
    k = cv2.GaussianBlur(k.astype(np.float32), (0, 0), 2.0); return cv2.resize(k, (i.shape[1], i.shape[0]), interpolation=cv2.INTER_LINEAR)
def tapa(l, i, sil, k, x, y, m=None, som=30):
    """Pone la figura delante de lo que hay, con su sombra alrededor"""
    H, W = l.shape[:2]; A = np.zeros((H, W, 3), np.float32); C = np.zeros((H, W, 3), np.float32)
    pon(A, np.repeat(sil[..., None], 3, 2), k, x, y, m); pon(C, i, k, x, y, m)
    l *= 1 - .8 * cv2.GaussianBlur(A, (0, 0), som); l[:] = l * (1 - A) + C
damian, madre = lee('damian_icono'), lee('madre_cara'); S, SM = silueta(damian), silueta(madre)
D = tono(damian, 1.16, 1.1, 1.0, (1.0, .98, 1.02)); M = tono(madre, 1.05, 1.1, .45, (1.12, 1.0, .92))
# ---- 1024 x 500 (al doble): él delante, a la derecha; ella detrás, entre él y el nombre
H, W = 1000, 2048; l = fondo(H, W, 1120, 380)
tapa(l, cv2.GaussianBlur(M, (0, 0), 3.0) * .8, SM, .66, 1085, 600)
tapa(l, D, S, .80, 1700, 475)
pintado(l, 'titulo', 70, 300, 730, (.90, .85, .74)); pintado(l, 'trazo_2', 90, 590, 560, (.62, .08, .05)); letra(l, 'la cena', 470, 554, 108, (.78, .13, .09))
a = acaba(l, 'portada_2048x1000'); cv2.imwrite(f'{sal}/portada_1024x500.png', (np.clip(cv2.resize(a, (1024, 500), interpolation=cv2.INTER_AREA), 0, 1) * 255).astype(np.uint8))
# ---- cartel vertical 1200 x 1800
H, W = 1800, 1200; l = fondo(H, W, 600, 420)
tapa(l, cv2.GaussianBlur(M, (0, 0), 1.4) * .9, SM, .96, 590, 470, 1 - rampa(W, H, 660, 860, 1))
ba = 1 - rampa(W, H, 1300, 1620, 1)
tapa(l, D, S, .80, 640, 1175, rampa(W, H, 790, 960, 1) * ba); l *= ba[..., None] * .94 + .06
pintado(l, 'titulo', 170, 1350, 860, (.90, .85, .74)); pintado(l, 'trazo_2', 240, 1690, 640, (.62, .08, .05)); letra(l, 'la cena', 660, 1645, 120, (.78, .13, .09))
acaba(l, 'cartel_1200x1800')
# ---- icono 512: la cara, con media en la sombra
H = W = 1024; l = fondo(H, W, 700, 420) * 1.5; tapa(l, tono(damian, 1.42, 1.18, 1.1, (.94, .98, 1.08)), S, .735, 565, 512, .22 + .78 * rampa(W, H, 60, 560))
a = acaba(l, 'icono_1024', .02); cv2.imwrite(f'{sal}/icono_512.png', (np.clip(cv2.resize(a, (512, 512), interpolation=cv2.INTER_AREA), 0, 1) * 255).astype(np.uint8))
