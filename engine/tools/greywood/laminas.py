#!/usr/bin/env python3
"""Las láminas de los finales y de cuando te matan: escenas y retratos del juego pasados a tiza sobre negro (lapiz.py) y colocados donde el
texto no los tapa. Uso: laminas.py <salida> <nombre=foto,x0,y0,x1,y1,luz,X,Y,ancho> ...   (recorte en píxeles de la foto; X, Y, ancho en la lámina de 1560 x 720)"""
import sys, os, subprocess, tempfile, cv2, numpy as np
aqui = os.path.dirname(os.path.abspath(__file__)); sal = sys.argv[1]
for q in sys.argv[2:]:
    n, v = q.split('=', 1); f, x0, y0, x1, y1, luz, X, Y, an = v.split(',')
    t = tempfile.mktemp('.jpg'); an = int(an)
    subprocess.run([sys.executable, aqui + '/lapiz.py', f, t, f'{x0},{y0},{x1},{y1}', luz, '4', str(an), '2'], check=True)
    d = cv2.imread(t); os.remove(t); h, w = d.shape[:2]; X, Y = int(X), int(Y)
    o = np.full((720, 1560, 3), (12, 11, 11), np.uint8)
    a, b, c, e = max(0, X), max(0, Y), min(1560, X + w), min(720, Y + h); o[b:e, a:c] = np.maximum(o[b:e, a:c], d[b - Y:e - Y, a - X:c - X])
    cv2.imwrite(f'{sal}/{n}.jpg', o, [1, 88])
