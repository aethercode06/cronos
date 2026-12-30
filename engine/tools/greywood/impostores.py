#!/usr/bin/env python3
"""Las fotos de los árboles lejanos, listas para el juego: impostores.py <carpeta con los png de tests/gw_impostores.tscn> <engine>
Los bordes se rellenan con el color de al lado (sin eso, de lejos salía un filo negro alrededor de cada hoja)."""
import sys, os, glob
import numpy as np
from PIL import Image
de, en = sys.argv[1], sys.argv[2]
sale = os.path.join(en, 'greywood', 'impostores')
os.makedirs(sale, exist_ok=True)
tot = 0
for f in sorted(glob.glob(os.path.join(de, '*_[01].png'))):
    a = np.asarray(Image.open(f).convert('RGBA')).astype(np.float32)
    c, al = a[..., :3], a[..., 3:] / 255.0
    # hacia fuera, el color medio de lo que hay cerca
    s, w = c * al, al.copy()
    lleno, peso = s.copy(), w.copy()
    for r in (1, 2, 4, 8, 16, 32):
        ss, ww = np.zeros_like(s), np.zeros_like(w)
        for dx in (-r, 0, r):
            for dy in (-r, 0, r):
                ss += np.roll(np.roll(lleno, dy, 0), dx, 1); ww += np.roll(np.roll(peso, dy, 0), dx, 1)
        vac = peso < 0.02
        lleno = np.where(vac, ss / np.maximum(ww, 1e-4) * 1.0, lleno); peso = np.where(vac & (ww > 0.02), 1.0, peso)
    col = np.where(al > 0.98, c, lleno / np.maximum(peso, 1e-4))
    im = Image.fromarray(np.concatenate([np.clip(col, 0, 255), al * 255], 2).round().astype(np.uint8), 'RGBA')
    p = os.path.join(sale, os.path.basename(f).replace('.png', '.webp'))
    im.save(p, 'WEBP', quality=90, method=6, exact=True)
    tot += os.path.getsize(p)
print(sale, len(glob.glob(sale + '/*.webp')), 'fotos,', tot // 1024, 'kB')
