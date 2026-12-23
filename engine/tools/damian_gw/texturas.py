"""Pasa las texturas pintadas a greywood/damian en webp. python3 texturas.py <carpeta tx> <engine/greywood/damian>"""
import cv2, sys
t, g = sys.argv[1]+'/', sys.argv[2]+'/'
def w(n, a, q=90, m=0): cv2.imwrite(g+n+'.webp', cv2.resize(a, (m, m), interpolation=cv2.INTER_AREA) if m else a, [cv2.IMWRITE_WEBP_QUALITY, q])
for k in 'AB': w('ropa_'+k, cv2.imread(t+f'ropa_{k}.png', -1)); w(f'ropa_{k}_n', cv2.imread(t+f'ropa_{k}_n.png'), 92); w(f'ropa_{k}_r', cv2.imread(t+f'ropa_{k}_r.png'), 85, 1024)
w('cabeza', cv2.imread(t+'cabeza.png'), 92); w('cabeza_n', cv2.imread(t+'cabeza_n.png'), 92); w('cabeza_r', cv2.imread(t+'cabeza_r.png'), 85, 1024); w('pelo', cv2.imread(t+'pelo.png', -1)); w('ojos', cv2.imread(t+'ojos.png'), 90, 512); print('TEXTURAS OK')
