#!/usr/bin/env python3
"""Compara las fotos de tests/gw_par.tscn: par.py <antes> <después> <salida.jpg> [sitio,…]. Antes, después y dónde cambian (×4)."""
import sys, os, cv2, numpy as np
a, b, sale = sys.argv[1:4]
solo = sys.argv[4].split(',') if len(sys.argv) > 4 else sorted(f[:-4] for f in os.listdir(a) if f.endswith('.png') and os.path.exists(f'{b}/{f}'))
filas = []
for s in solo:
    x, y = cv2.imread(f'{a}/{s}.png'), cv2.imread(f'{b}/{s}.png')
    if x is None or y is None: continue
    x2, y2 = (cv2.GaussianBlur(q, (0, 0), 1.0).astype(int) for q in (x, y))
    d = np.abs(x2 - y2).max(2)
    print(f'{s:16s} media {d.mean():5.2f}  máximo {d.max():3d}  cambia más de 10: {100 * (d > 10).mean():5.2f} %  más de 25: {100 * (d > 25).mean():5.2f} %  luz {x.mean():.1f} → {y.mean():.1f}')
    m = cv2.applyColorMap(np.clip(d * 4, 0, 255).astype(np.uint8), cv2.COLORMAP_HOT)
    f = np.hstack([cv2.resize(q, (780, int(780 * x.shape[0] / x.shape[1])), interpolation=cv2.INTER_AREA) for q in (x, y, m)])
    cv2.putText(f, s, (10, 24), 0, 0.7, (255, 255, 255), 2)
    filas.append(f)
if filas: cv2.imwrite(sale, np.vstack(filas))
