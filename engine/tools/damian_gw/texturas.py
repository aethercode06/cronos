"""Pasa las texturas pintadas a greywood/damian en webp. python3 texturas.py <carpeta tx> <engine/greywood/damian>"""
import cv2, sys, numpy as np
t, g = sys.argv[1]+'/', sys.argv[2]+'/'
def w(n, a, q=90, m=0): cv2.imwrite(g+n+'.webp', cv2.resize(a, (m, m), interpolation=cv2.INTER_AREA) if m else a, [cv2.IMWRITE_WEBP_QUALITY, q])
# la luz de la ventana de la imagen venía pintada en la tela (la manga izquierda, 2,5 veces más clara): cada prenda, a su tono
TONO = {'A': {'abrigo': ((0, 0, .78, .56), 38), 'manga_Left': ((.787, 0, .998, .28), 38), 'manga_Right': ((.787, .286, .998, .56), 38), 'esclavina': ((0, .568, .78, .755), 40), 'cuello': ((0, .763, .42, .85), 38), 'solapa_der': ((.43, .763, .51, .93), 42), 'solapa_izq': ((.52, .763, .60, .93), 42), 'tapa_der': ((.61, .763, .67, .82), 36), 'tapa_izq': ((.68, .763, .74, .82), 36)}, 'B': {'pernera_Left': ((.527, 0, .76, .28), 34), 'pernera_Right': ((.767, 0, .998, .28), 34), 'bota_Left': ((.527, .287, .76, .72), 36), 'bota_Right': ((.767, .287, .998, .72), 36)}}
def iguala(k):
    a = cv2.imread(t+f'ropa_{k}.png', -1); S = a.shape[0]
    for n, ((u0, v0, u1, v1), L) in TONO[k].items():
        y0, y1, x0, x1 = (int(round(q*S)) for q in (1-v1, 1-v0, u0, u1)); r = a[y0:y1, x0:x1].astype(np.float32); lu = r[..., :3].mean(-1); m = (lu > 3).astype(np.float32); s_ = S*.045; ba = cv2.GaussianBlur(lu*m, (0, 0), s_)/np.maximum(cv2.GaussianBlur(m, (0, 0), s_), .02); g = np.clip(L/np.maximum(ba, 6), .3, 1.9)**.8; r[..., :3] *= g[..., None]; a[y0:y1, x0:x1] = np.clip(r, 0, 255).astype(np.uint8)
    return a
for k in 'AB': w('ropa_'+k, iguala(k)); w(f'ropa_{k}_n', cv2.imread(t+f'ropa_{k}_n.png'), 92); w(f'ropa_{k}_r', cv2.imread(t+f'ropa_{k}_r.png'), 85, 1024)
w('cabeza', cv2.imread(t+'cabeza.png'), 92); w('cabeza_n', cv2.imread(t+'cabeza_n.png'), 92); w('cabeza_r', cv2.imread(t+'cabeza_r.png'), 85, 1024); w('pelo', cv2.imread(t+'pelo.png', -1)); w('ojos', cv2.imread(t+'ojos.png'), 90, 512); print('TEXTURAS OK')
