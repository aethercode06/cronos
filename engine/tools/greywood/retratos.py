"""Envejece un retrato: barniz pardo, craquelado y polvo. python3 retratos.py entrada.png salida.jpg [semilla]"""
import cv2, numpy as np, sys
a = cv2.imread(sys.argv[1]).astype(np.float32) / 255; h, w = a.shape[:2]; r = np.random.default_rng(int(sys.argv[3]) if len(sys.argv) > 3 else 1)
g = a.mean(2, keepdims=True); a = a * .72 + g * .28; a *= np.array([.62, .82, .95]); a = np.clip(a, 0, 1) ** 1.12
# craquelado: bordes de celdas (Voronoi con distancias)
n = 1500; pts = np.stack([r.uniform(0, w, n), r.uniform(0, h, n)], 1).astype(np.float32); m = np.full((h, w), 255, np.uint8)
for x, y in pts: m[int(y) % h, int(x) % w] = 0
d, lab = cv2.distanceTransformWithLabels(m, cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL); e = np.zeros((h, w), np.uint8); e[:-1] |= (lab[1:] != lab[:-1]); e[:, :-1] |= (lab[:, 1:] != lab[:, :-1])
e = cv2.GaussianBlur((e > 0).astype(np.float32), (0, 0), .7); z = cv2.resize(r.random((9, 7)).astype(np.float32), (w, h), interpolation=cv2.INTER_CUBIC); a *= 1 - (e * np.clip(z * 1.6 - .35, 0, 1) * .55)[..., None]
s = cv2.resize(r.random((12, 9)).astype(np.float32), (w, h), interpolation=cv2.INTER_CUBIC); a *= (.78 + .3 * s)[..., None]
yy, xx = np.mgrid[0:h, 0:w]; v = np.clip(1.25 - ((xx / w - .5) ** 2 + (yy / h - .45) ** 2) * 2.1, .35, 1); a *= v[..., None]
cv2.imwrite(sys.argv[2], (np.clip(a, 0, 1) * 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 90])
