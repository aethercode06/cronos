"""Texturas para Godot (webp) y relieve de la piel sacado de su propia luz. python3 texturas.py <carpeta greywood/madre>"""
import cv2, numpy as np, sys
D = sys.argv[1].rstrip('/')+'/'; q = lambda n: [cv2.IMWRITE_WEBP_QUALITY, n]
c = cv2.imread('/tmp/mm/piel4/cabeza.png'); cv2.imwrite(D+'cabeza.webp', c, q(93)); b = cv2.imread('/tmp/mm/piel4/cuerpo.png'); cv2.imwrite(D+'cuerpo.webp', b, q(90))
def normal(im, k, s=1.2):
    L = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY).astype(np.float32); h = np.clip(cv2.GaussianBlur(L, (0, 0), s)-cv2.GaussianBlur(L, (0, 0), 14), -40, 40)
    gx = cv2.Sobel(h, cv2.CV_32F, 1, 0)/8*k; gy = cv2.Sobel(h, cv2.CV_32F, 0, 1)/8*k; n = np.dstack([-gx, gy, np.ones_like(gx)]); n /= np.linalg.norm(n, axis=2, keepdims=True); return ((n+1)*127.5)[:, :, ::-1].astype(np.uint8)
cv2.imwrite(D+'cabeza_n.webp', normal(c, .16), q(92)); cv2.imwrite(D+'cuerpo_n.webp', cv2.resize(normal(cv2.imread('/tmp/mm/piel4/cuerpo_rel.png'), .10), (1024, 1024), interpolation=cv2.INTER_AREA), q(90))
cv2.imwrite(D+'cabeza_r.webp', cv2.imread('/tmp/mm/piel4/cabeza_r.png'), q(90))
cv2.imwrite(D+'vestido.webp', cv2.imread('/tmp/mm/tex2/vestido.png', -1), q(90)); cv2.imwrite(D+'vestido_n.webp', cv2.imread('/tmp/mm/tex2/vestido_n.png'), q(90))
cv2.imwrite(D+'pelo.webp', cv2.imread('/tmp/mm/tex/pelo.png', -1), q(92)); cv2.imwrite(D+'dientes.webp', cv2.imread('/tmp/mm/dientes.png'), q(90))
