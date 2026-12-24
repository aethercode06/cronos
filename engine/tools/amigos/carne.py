"""Carne de verdad: de las fotos de los modelos escaneados (chuletón y filetes) se cose una textura continua (acolchado de Efros y Freeman).
python3 carne.py <carpeta con x_carne_*.png> <salida.png>"""
import sys, numpy as np, cv2; rs = np.random.default_rng(7); D, S = sys.argv[1:3]
F = []
for n, (x0, y0, x1, y1) in (('x_carne_cote_de_boeuf', (0, 90, 300, 330)), ('x_carne_eataly_steak_scanned_wit', (0, 370, 175, 512))):
    I = cv2.imread(f'{D}/{n}.png').astype(np.float32); k = I.shape[0]/512; I = I[int(y0*k):int(y1*k), int(x0*k):int(x1*k)]; b, g, r = cv2.split(I); m = ((r-g > 38) & (r-b > 25)).astype(np.uint8); m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((13, 13))); m = cv2.erode(m, np.ones((5, 5))); q, l, st, _ = cv2.connectedComponentsWithStats(m)
    m = (l == 1+np.argmax(st[1:, 4])).astype(np.uint8); F.append((cv2.resize(I, None, fx=2/k, fy=2/k, interpolation=cv2.INTER_CUBIC), cv2.resize(m, None, fx=2/k, fy=2/k, interpolation=cv2.INTER_NEAREST))); cv2.imwrite(f'{D}/_m_{n}.png', (I*m[..., None]).astype(np.uint8))
B, O, N = 72, 24, 1024; P = []
for I, m in F:
    e = cv2.erode(m, np.ones((B, B)), anchor=(0, 0), borderValue=0); ys, xs = np.nonzero(e[:-B, :-B]); i = rs.choice(len(ys), min(len(ys), 900), replace=False) if len(ys) else []; P += [I[ys[j]:ys[j]+B, xs[j]:xs[j]+B] for j in i]
print('parches', len(P)); P = np.array(P); P = np.concatenate([P, P[:, ::-1], P[:, :, ::-1]]); out = np.zeros((N+B, N+B, 3), np.float32); st = B-O
def corte(e):      # el camino de menos diferencia, de arriba abajo
    c = e.copy(); 
    for i in range(1, len(c)): a = np.pad(c[i-1], 1, constant_values=1e12); c[i] += np.minimum(np.minimum(a[:-2], a[1:-1]), a[2:])
    j = int(c[-1].argmin()); m = np.zeros_like(e)
    for i in range(len(c)-1, -1, -1):
        m[i, j:] = 1
        if i: k0 = max(0, j-1); j = k0+int(c[i-1, k0:j+2].argmin())
    return m
for i, y in enumerate(range(0, N, st)):
    for j, x in enumerate(range(0, N, st)):
        d = np.zeros(len(P)); T = out[y:y+B, x:x+B]
        if j: d += ((P[:, :, :O]-T[:, :O])**2).sum((1, 2, 3))
        if i: d += ((P[:, :O]-T[:O])**2).sum((1, 2, 3))
        k = rs.choice(np.argsort(d)[:6]) if i or j else rs.integers(len(P)); q = P[k]; m = np.ones((B, B), np.float32)
        if j: m[:, :O] *= corte(((q[:, :O]-T[:, :O])**2).sum(2))
        if i: m[:O] *= corte(((q[:O]-T[:O])**2).sum(2).T).T
        m = cv2.GaussianBlur(m, (0, 0), 1.2)[..., None] if i or j else m[..., None]; m[O:, O:] = 1; out[y:y+B, x:x+B] = T*(1-m)+q*m
o = out[:N, :N]; o = np.clip(o+(o-cv2.GaussianBlur(o, (0, 0), 2.2))*.7, 0, 255); cv2.imwrite(S, o.astype(np.uint8))
