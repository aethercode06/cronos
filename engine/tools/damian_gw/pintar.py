"""Damian, paso 5: las dos texturas de la ropa. Por delante, la imagen (ampliada) proyectada prenda a prenda, encajando silueta con
silueta; lo que en la imagen está tapado (pelo, correas) y toda la espalda se teje con trozos de la misma tela de la imagen.
   python3 pintar.py <pesos.blend> <salida.blend> <carpeta de texturas>"""
import bpy, sys, os, math, numpy as np, cv2
D_ = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, D_); sys.path.insert(0, D_+'/../damian3d'); from comun import *; from rast import rasterizar, ruido
src, out, tx = sys.argv[1:4]; os.makedirs(tx, exist_ok=True); bpy.ops.wm.open_mainfile(filepath=src); O = bpy.data.objects; rig = rig_(); rng = np.random.default_rng(6); S = 2048
FOTO = cv2.imread(D_+'/referencia4.jpg'); E4 = 4; H4, W4 = FOTO.shape[:2]
paso = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((np.asarray(x, np.float32)-a)/(b-a), 0, 1))
# --- en la imagen: lo que no es ropa (pelo, correas y herramientas, paja no: esa se queda)
def pol(q): m = np.zeros((H4//2, W4//2), np.uint8); cv2.fillPoly(m, [np.array(q, np.float32).__mul__(2).astype(np.int32)], 255); return m
CORREA = pol([(306, 340), (326, 335), (345, 385), (362, 420), (388, 462), (398, 476), (404, 468), (432, 460), (446, 480), (440, 500), (452, 512), (450, 546), (418, 526), (408, 560), (400, 562), (392, 545), (380, 545), (392, 520), (398, 505), (372, 505), (352, 512), (368, 562), (360, 570), (336, 522), (330, 530), (338, 582), (330, 584), (312, 540), (298, 528), (296, 470), (314, 460), (330, 460), (350, 496), (372, 482), (362, 470), (342, 420), (318, 385)])
PELO = pol([(200, 60), (560, 60), (520, 270), (492, 300), (470, 330), (462, 345), (462, 400), (434, 396), (428, 330), (345, 300), (332, 348), (318, 352), (300, 356), (282, 352), (262, 330), (232, 300)])
MALO = cv2.resize(np.maximum(CORREA, PELO), (W4, H4)) > 127; al = cv2.resize(cv2.imread(D_+'/recorte.png', -1)[:, :, 3], (W4, H4)); MALO |= cv2.erode((al > 120).astype(np.uint8), np.ones((19, 19))) == 0
# --- telas: trozos limpios de la imagen → tela sin fin («image quilting»)
def trozo(x0, y0, x1, y1): return FOTO[y0*E4:y1*E4, x0*E4:x1*E4].astype(np.float32)
def aplana(t, s=60, k=.75):
    b = cv2.GaussianBlur(t, (0, 0), s, borderType=cv2.BORDER_REFLECT); m = t.reshape(-1, 3).mean(0); return t*((1-k)+k*m/np.maximum(b, 4))
def teje(ms, n, b=112, o=28, e=.5):
    """n×n píxeles; ms: muestras; b: bloque; o: solape; e: escala a la que se usan"""
    ms = [cv2.resize(m, None, fx=e, fy=e, interpolation=cv2.INTER_AREA) for m in ms]; ms = [m for m in ms if min(m.shape[:2]) >= b]; p = b-o; N = (n-o+p-1)//p; R = np.zeros((N*p+o, N*p+o, 3), np.float32)
    for r in range(N):
        for c in range(N):
            y, x = r*p, c*p; mej = None
            for _ in range(46):
                m = ms[rng.choice(len(ms), p=np.array([q.shape[0]*q.shape[1] for q in ms])/sum(q.shape[0]*q.shape[1] for q in ms))]; i, j = rng.integers(0, m.shape[0]-b+1), rng.integers(0, m.shape[1]-b+1); q = m[i:i+b, j:j+b]; q = q[:, ::-1] if rng.random() < .5 else q; er = 0
                if c: er += ((q[:, :o]-R[y:y+b, x:x+o])**2).sum()
                if r: er += ((q[:o]-R[y:y+o, x:x+b])**2).sum()
                if mej is None or er < mej[0]: mej = (er, q)
            q = mej[1]; w = np.ones((b, b), np.float32)
            def corte(E):                                                    # el camino de menos diferencia
                C = E.copy()
                for a in range(1, len(C)): v = np.pad(C[a-1], 1, constant_values=1e18); C[a] += np.minimum(np.minimum(v[:-2], v[1:-1]), v[2:])
                k = int(np.argmin(C[-1])); s = np.zeros(len(C), int)
                for a in range(len(C)-1, -1, -1):
                    s[a] = k
                    if a: lo = max(0, k-1); k = lo+int(np.argmin(C[a-1][lo:k+2]))
                return s
            if c:
                s = corte(((q[:, :o]-R[y:y+b, x:x+o])**2).sum(-1))
                for a in range(b): w[a, :s[a]] = 0
            if r:
                s = corte(((q[:o]-R[y:y+o, x:x+b])**2).sum(-1).T)
                for a in range(b): w[:s[a], a] = 0
            w = cv2.GaussianBlur(w, (0, 0), 1.3)[..., None]; w[(R[y:y+b, x:x+b].sum(-1) == 0)] = 1; R[y:y+b, x:x+b] = R[y:y+b, x:x+b]*(1-w)+q*w
    return R[:n, :n]
def fase(ms, n=1024, e=.5, k=1.):
    """tela sin repeticiones: el mismo grano y las mismas manchas que la muestra, en otro orden (ruido con su espectro)"""
    R = np.zeros((n, n, 3), np.float32); med = np.mean([m.reshape(-1, 3).mean(0) for m in ms], 0)
    for m in ms:
        m = cv2.resize(m, None, fx=e, fy=e, interpolation=cv2.INTER_AREA); m = m-m.reshape(-1, 3).mean(0); h, w = m.shape[:2]; h, w = min(h, n), min(w, n); v = np.outer(np.hanning(h), np.hanning(w))**.5; q = np.zeros((n, n, 3), np.float32); q[:h, :w] = m[:h, :w]*v[..., None]; F = np.fft.fft2(rng.normal(size=(n, n)))/math.sqrt((v**2).sum())
        rad = np.hypot(np.fft.fftfreq(n)[:, None], np.fft.fftfreq(n)[None])*n; ri = rad.astype(int).ravel(); A2 = (abs(np.fft.fft2(q.mean(-1)))**2).ravel(); perf = np.bincount(ri, A2)/np.maximum(np.bincount(ri), 1); iso = np.sqrt(perf[ri].reshape(n, n)); co = m.reshape(-1, 3).std(0); co = co/co.mean()      # mismo grano en todas las direcciones (si no, la espalda sale a rayas)
        for c in range(3): R[:, :, c] += (np.fft.ifft2(iso*F).real*co[c]*.8+np.fft.ifft2(np.fft.fft2(q[:, :, c])*F).real*.35)/math.sqrt(len(ms))
    return np.clip(med+R*k*.60, 2, 255).astype(np.float32)
Z = lambda *q: [aplana(aplana(trozo(*x), 17, .95), 60, .5) for x in q]
T_AB = fase(Z((482, 560, 515, 700), (484, 700, 540, 950), (236, 700, 268, 960), (500, 420, 540, 500))); T_MA = fase(Z((560, 440, 612, 520), (566, 520, 626, 640))); T_DE = fase(Z((330, 780, 420, 880), (345, 670, 420, 760))); T_CA = fase(Z((388, 345, 430, 400), (303, 380, 330, 455))); T_PA = fase(Z((255, 990, 340, 1050), (440, 990, 540, 1050))); T_BO = fase(Z((250, 1075, 318, 1150), (470, 1080, 532, 1150)))
cv2.imwrite(tx+'/_telas.jpg', np.hstack([np.vstack([cv2.resize(a, (512, 512)), cv2.resize(b, (512, 512))]) for a, b in ((T_AB, T_MA), (T_DE, T_CA), (T_PA, T_BO))]))
# --- siluetas en la imagen: y → borde izquierdo, borde derecho
SIL = {'manga_Right': ([345, 400, 480, 560, 650, 702], [213, 206, 190, 170, 149, 148], [262, 247, 243, 240, 212, 209]), 'manga_Left': ([345, 400, 500, 600, 650, 702], [530, 545, 546, 558, 564, 567], [562, 588, 616, 630, 635, 634]),
 'bota_Right': ([1055, 1110, 1160, 1200, 1240, 1262, 1284], [243, 245, 244, 224, 196, 187, 190], [333, 327, 321, 322, 323, 290, 262]), 'bota_Left': ([1055, 1110, 1160, 1200, 1240, 1275, 1306], [451, 463, 468, 471, 473, 486, 502], [543, 540, 536, 543, 562, 574, 570]),
 'pernera_Right': ([915, 960, 1000, 1050], [262, 250, 243, 238], [350, 345, 344, 338]), 'pernera_Left': ([915, 960, 1000, 1050], [420, 430, 438, 445], [520, 538, 546, 545])}
AB_L = ([345, 440, 600, 700, 800, 960, 985], [230, 240, 236, 229, 222, 215, 222]); AB_R = ([345, 440, 600, 700, 800, 900, 955, 985], [532, 545, 547, 552, 560, 566, 571, 556]); BO_L = ([345, 480, 600, 700, 800, 900, 990], [262, 289, 293, 291, 284, 277, 270]); BO_R = ([345, 480, 600, 700, 800, 900, 990], [500, 466, 462, 467, 473, 480, 487])
def borde(z, l): return np.interp(z, (.5, 1.0, 1.30, 1.50, 1.62), ((.172, .150, .132, .095, .062) if l < 0 else (.158, .130, .126, .098, .062)))
pose_imagen(rig); PV = {}
for o in O:
    if 'hoja' in o.keys(): PV[o.name] = puestos(o)
# --- mapa de profundidad de frente (a 2 px por píxel de la imagen)
EZ = 2; ZB = np.full((1344*EZ, 756*EZ), 9., np.float32)
for n, P in PV.items():
    me = O[n].data; me.calc_loop_triangles(); q = a_imagen(P)*EZ
    for t in me.loop_triangles:
        i = list(t.vertices); a = q[i]; x0, y0 = np.floor(a.min(0)).astype(int); x1, y1 = np.ceil(a.max(0)).astype(int); x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, ZB.shape[1]-1), min(y1, ZB.shape[0]-1)
        if x1 < x0 or y1 < y0: continue
        xs, ys = np.meshgrid(np.arange(x0, x1+1), np.arange(y0, y1+1)); (ax, ay), (bx, by), (cx, cy) = a; d = (by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
        if abs(d) < 1e-9: continue
        w0 = ((by-cy)*(xs-cx)+(cx-bx)*(ys-cy))/d; w1 = ((cy-ay)*(xs-cx)+(ax-cx)*(ys-cy))/d; w2 = 1-w0-w1; k = (w0 >= -.01) & (w1 >= -.01) & (w2 >= -.01); dep = w0*P[i[0], 1]+w1*P[i[1], 1]+w2*P[i[2], 1]; R = ZB[y0:y1+1, x0:x1+1]; m = k & (dep < R); R[m] = dep[m]
HO = {h: [np.zeros((S, S, 3), np.float32), np.zeros((S, S), np.float32), np.zeros((S, S, 3), np.float32), np.zeros((S, S), bool), np.zeros((S, S, 3), np.float32)] for h in 'AB'}
class Falsa:                                                                   # la malla con los vértices puestos, para rasterizar
    pass
TELA = {'abrigo': T_AB, 'esclavina': T_AB, 'cuello': T_AB, 'solapa': T_AB, 'tapa': T_AB, 'manga': T_MA, 'delantal': T_DE, 'camisa': T_CA, 'pernera': T_PA, 'bota': T_BO}
for n, P in PV.items():
    o = O[n]; me = o.data; rest = np.empty(len(P)*3, np.float32); me.vertices.foreach_get('co', rest); PR, NR_, M = rasterizar(me, Matrix(), S); me.vertices.foreach_set('co', P.astype(np.float32).ravel()); me.update(); PP, N, M = rasterizar(me, Matrix(), S); me.vertices.foreach_set('co', rest); me.update()
    ys, xs = np.nonzero(M); p = PP[ys, xs]; nn = N[ys, xs]; q = a_imagen(p); prof = ZB[np.clip((q[:, 1]*EZ).round().astype(int), 0, ZB.shape[0]-1), np.clip((q[:, 0]*EZ).round().astype(int), 0, ZB.shape[1]-1)]
    if n in ('abrigo', 'esclavina', 'solapa_der', 'solapa_izq', 'tapa_der', 'tapa_izq', 'cuello', 'delantal', 'manga_Left', 'manga_Right', 'camisa'): nn = np.where((np.sum(nn*(p-np.array([0 if n[:5] != 'manga' else np.sign(p[:, 0].mean())*.29, -.045, 0]))*[1, 1, 0], 1) < 0)[:, None] & (n[:5] != 'manga'), -nn, nn)
    # encaje de siluetas
    q2 = q.copy(); qv = a_imagen(P)
    def filas(ya, yb):                                                       # extremos de la malla por filas
        yy = np.arange(ya, yb, 4.); L, R = [], []
        for y in yy: m = abs(qv[:, 1]-y) < 14; L.append(qv[m, 0].min() if m.any() else np.nan); R.append(qv[m, 0].max() if m.any() else np.nan)
        L, R = np.array(L), np.array(R); g = ~np.isnan(L); L = np.interp(yy, yy[g], L[g]); R = np.interp(yy, yy[g], R[g]); k = np.ones(5)/5; return yy, np.convolve(np.pad(L, 2, 'edge'), k, 'valid'), np.convolve(np.pad(R, 2, 'edge'), k, 'valid')
    if n in SIL:
        ys_, sl, sr = SIL[n]; m0, m1 = qv[:, 1].min(), qv[:, 1].max(); yy, L, R = filas(m0, m1); y0 = max(m0, ys_[0]) if n[:5] == 'manga' else m0; i0 = ys_[0] if n[:5] != 'pernera' else 880; yi = np.where(q[:, 1] < y0, q[:, 1]-y0+max(i0, y0) if n[:5] == 'manga' else i0, i0+(q[:, 1]-y0)/(m1-y0)*(ys_[-1]-i0)); u = (q[:, 0]-np.interp(q[:, 1], yy, L))/np.maximum(np.interp(q[:, 1], yy, R)-np.interp(q[:, 1], yy, L), 5); u = .035+.93*np.clip(u, 0, 1); a, b = np.interp(yi, ys_, sl), np.interp(yi, ys_, sr); q2 = np.stack([a+(b-a)*u, yi], 1)
    elif n == 'abrigo':
        yy, L, R = filas(330, qv[:, 1].max()); k = q[:, 0] < CX; bl = CX-borde(p[:, 2], -1)*PX; br = CX+borde(p[:, 2], 1)*PX; ul = np.clip((q[:, 0]-np.interp(q[:, 1], yy, L))/np.maximum(bl-np.interp(q[:, 1], yy, L), 5), 0, 1); ur = np.clip((q[:, 0]-br)/np.maximum(np.interp(q[:, 1], yy, R)-br, 5), 0, 1); a, b = np.interp(q[:, 1], *AB_L)+2, np.interp(q[:, 1], *BO_L)-1; c, d = np.interp(q[:, 1], *BO_R)+1, np.interp(q[:, 1], *AB_R)-2; x = np.where(k, a+(b-a)*ul, c+(d-c)*ur); hem = np.where(k, 985., 982.); q2 = np.stack([np.where(q[:, 1] < 360, q[:, 0], x), np.minimum(q[:, 1], hem)], 1)
    fx, fy = q2[:, 0]*E4, q2[:, 1]*E4; mp = lambda I: cv2.remap(I, fx.astype(np.float32).reshape(-1, 1)[:0], fy.astype(np.float32).reshape(-1, 1)[:0], 1)
    def toma(I):
        n_ = len(fx); w = 4096; k = (n_+w-1)//w; X = np.zeros(k*w, np.float32); Y = X.copy(); X[:n_], Y[:n_] = fx, fy; r = cv2.remap(I, X.reshape(k, w), Y.reshape(k, w), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE); return r.reshape(k*w, -1)[:n_]
    F1 = cv2.GaussianBlur(FOTO, (0, 0), 1.0); c = toma(F1).astype(np.float32); malo = toma(MALO.astype(np.uint8)*255)[:, 0]/255.
    fr = -nn[:, 1]; tubo = n[:5] in ('manga', 'perne', 'bota_'); w = (paso(.12, .34, abs(fr))*((prof > p[:, 1]-.022) | (fr < 0)) if tubo else paso(.18, .42, fr)*(prof > p[:, 1]-.022))*(1-np.clip(malo*1.6, 0, 1)); W = np.zeros((S, S), np.float32); W[ys, xs] = w; er = cv2.erode(W, np.ones((9, 9))); bl_ = cv2.GaussianBlur(er, (0, 0), 5); W = np.minimum(W, np.clip(bl_*1.35, 0, 1)); w = W[ys, xs]
    # tela tejida: por la medida real, no por la textura
    t = TELA[n.split('_')[0]]; pr = PR[ys, xs]; an = np.arctan2(pr[:, 0], -(pr[:, 1]+.045)); ppm = 1256.
    if n[:5] in ('manga', 'perne'): c0 = pr.mean(0); u_ = xs.astype(np.float32)*1.05; v_ = ys.astype(np.float32)*1.05
    elif n[:4] == 'bota': u_ = xs*1.3; v_ = ys*1.3
    else: u_ = xs*1.12; v_ = ys*1.12
    f = cv2.remap(t, (np.asarray(u_, np.float32) % 1023).reshape(-1, 1)[:len(u_)//1].reshape(1, -1)[:, :0], np.zeros((1, 0), np.float32), 1) if False else t[(v_.astype(int) % 1024), (u_.astype(int) % 1024)]
    # la tela se parece en luz a lo que tiene cerca en la imagen
    lum = np.zeros((S, S), np.float32); lum[ys, xs] = c.mean(-1)*w; ws = np.zeros((S, S), np.float32); ws[ys, xs] = w; g = lambda I, s: cv2.GaussianBlur(I, (0, 0), s); base = f.mean(); med = (c.mean(-1)*w).sum()/max(w.sum(), 1) if w.sum() > 500 else base; loc = (g(lum, 40)+med*.02)/(g(ws, 40)+.02); f = f*(np.clip(loc[ys, xs]/base, .55, 1.6)**.8)[:, None]
    col = c*w[:, None]+f*(1-w)[:, None]; h = HO[o['hoja']]; h[0][ys, xs] = col; h[1][ys, xs] = w; h[2][ys, xs] = pr; h[3] |= M; h[4][ys, xs] = nn; print(n, 'de la imagen', round(float((w > .5).mean()), 2), flush=True)
# --- sombras de contacto (con toda la ropa puesta)
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.world = sc.world or bpy.data.worlds.new('w'); sc.world.light_settings.distance = .16; AO = {}
for k in 'AB':
    im = bpy.data.images.new('ao'+k, S//2, S//2, float_buffer=True); im.colorspace_settings.name = 'Non-Color'; mt = bpy.data.materials.new('ao'+k); mt.use_nodes = True; nd = mt.node_tree.nodes.new('ShaderNodeTexImage'); nd.image = im; mt.node_tree.nodes.active = nd; bpy.ops.object.select_all(action='DESELECT'); L = [O[n] for n in PV if O[n]['hoja'] == k]
    for o in L: o.data.materials.clear(); o.data.materials.append(mt); o.data.polygons.foreach_set('material_index', [0]*len(o.data.polygons)); o.select_set(True)
    bpy.context.view_layer.objects.active = L[0]; bpy.ops.object.bake(type='AO', margin=4); a = np.array(im.pixels[:], np.float32).reshape(S//2, S//2, 4)[::-1, :, 0]; AO[k] = cv2.resize(cv2.GaussianBlur(a, (0, 0), 1.2), (S, S), interpolation=cv2.INTER_CUBIC)
def rellena(C, m, n=14):
    m = m.astype(np.uint8); C = C.astype(np.float32).copy()
    for _ in range(n):
        q = cv2.blur(C*m[..., None], (3, 3)); w = cv2.blur(m.astype(np.float32), (3, 3)); k = (m == 0) & (w > 0); C[k] = q[k]/w[k][:, None]; m[k] = 1
    return C
def zona(n): return SITIO_PX[n]
SITIO_PX = {}
for n in PV: q = np.empty(len(O[n].data.loops)*2, np.float32); O[n].data.uv_layers.active.data.foreach_get('uv', q); q = q.reshape(-1, 2); SITIO_PX[n] = (int(q[:, 0].min()*S), int((1-q[:, 1].max())*S), int(q[:, 0].max()*S)+1, int((1-q[:, 1].min())*S)+1)
gr = cv2.GaussianBlur(rng.normal(size=(S, S)).astype(np.float32), (0, 0), .8); tr = (np.sin(np.arange(S)*2.2)[None]*.5+np.sin(np.arange(S)*2.2)[:, None]*.5).astype(np.float32)
for k in 'AB':
    c, w, P, M, N = HO[k]; X, Y, Zz = P[:, :, 0], P[:, :, 1], P[:, :, 2]; r = lambda f, s, e=(1, 1, 1): ruido(P*np.array(e, np.float32), f, s); nw = 1-w; n1, n2, n3, n4 = r(4, 1), r(13, 2), r(48, 3), r(160, 4)
    def mancha(m, col, f=1.):
        global c; m = (np.clip(m, 0, 1)*f)[..., None]; c = c*(1-m)+np.array(col, np.float32)*m
    # lo tejido, gastado como lo demás: desteñido por zonas, chorreones, barro abajo, salpicado
    c = c*(1+nw*((n1-.5)*.75+(n2-.5)*.55+(n3-.5)*.30))[..., None]; cho = r(30, 8, (1, 1, .12)); c *= (1-nw*.35*paso(.52, .70, cho))[..., None]
    lar = np.array([70, 84, 96], np.float32); des = (paso(.58, .74, n2*.6+n3*.4)*nw*.35)[..., None]; c = c*(1-des)+(c*.5+lar*.55)*des
    if k == 'A': c *= (1+nw*(.10*np.sin(X*34+3*n1)*paso(1.0, .6, Zz)))[..., None]; mancha(paso(.80, .50, Zz)*(.25+n2)*.7*nw, (44, 58, 70)); mancha(paso(.60, .78, n2*.55+n3*.45)*paso(.5, .68, r(3, 14))*nw*.75, (20, 19, 46))
    else: mancha(paso(.66, .74, n2*.5+n3*.5)*nw*.5, (18, 18, 58))
    sal = paso(.70, .76, r(90, 21)*.6+n4*.4)*paso(.52, .62, r(5, 22)); mancha(sal*nw*.75, (24, 22, 70))
    ao = np.clip(AO[k], 0, 1); c *= (.42+.58*ao**.8)[..., None]**(.35+.65*nw)[..., None]                    # en lo que viene de la imagen ya hay sombra
    # alturas: arrugas de la imagen + las que faltan + grano
    L = cv2.GaussianBlur(c.mean(-1), (0, 0), 1.); L = np.where(M, L, L[M].mean()).astype(np.float32); h = np.clip(L-cv2.GaussianBlur(L, (0, 0), 9), -22, 22)*.12; plie = r(5, 41, (1, 1, .30))*7+r(13, 42, (1, 1, .55))*3.0+r(60, 43)*.8
    h = h*(1-.55*nw)+plie*nw*(1.3 if k == 'A' else .7)+gr*.35+(tr*.22 if k == 'A' else 0); h = np.where(M, h, 0).astype(np.float32)
    if k == 'B':
        for n in ('bota_Left', 'bota_Right'): x0, y0, x1, y1 = zona(n); h[y0:y1, x0:x1] *= .45
    gx = cv2.Sobel(h, cv2.CV_32F, 1, 0)/8; gy = cv2.Sobel(h, cv2.CV_32F, 0, 1)/8; e = cv2.erode(M.astype(np.uint8), np.ones((5, 5))) > 0; gx *= e; gy *= e
    nm = np.dstack([-np.clip(gx*1.5, -.75, .75), np.clip(gy*1.5, -.75, .75), np.ones_like(gx)]); nm /= np.linalg.norm(nm, axis=-1, keepdims=True)
    # brillo: sangre fresca y cuero mojado
    f = c.astype(np.float32); rojo = np.clip((f[:, :, 2]-np.maximum(f[:, :, 0], f[:, :, 1]))/38., 0, 1); ru = np.full((S, S), .90, np.float32)
    if k == 'B':
        for n in ('delantal', 'bota_Left', 'bota_Right'): x0, y0, x1, y1 = zona(n); ru[y0:y1, x0:x1] = .62 if n[0] == 'd' else .58
    ru = ru-.42*paso(.35, .9, rojo)*paso(.35, .55, n3*.5+n2*.5)+(n3-.5)*.12+paso(90, 60, f.max(-1))*0
    # bordes deshilachados
    al = np.ones((S, S), np.float32)
    def flecos(n, px, lado='abajo'):
        x0, y0, x1, y1 = zona(n); W = x1-x0; hx = np.arange(W); b = cv2.GaussianBlur(rng.normal(size=(1, W)).astype(np.float32), (0, 0), 14)[0]*14*.9+cv2.GaussianBlur(rng.normal(size=(1, W)).astype(np.float32), (0, 0), 4)[0]*4*.5; cor = np.clip(px*(.42+.25*b), 1, px*.95); hil = rng.random(W) < .30; largo = cor*rng.random(W)**.6
        for x in range(W): q = int(cor[x]-(largo[x] if hil[x] else 0)); al[y1-max(q, 0)-1:y1+2, x0+x] = 0
    if k == 'A':
        flecos('abrigo', 40); flecos('esclavina', 34)
        for _ in range(9):                                                     # rotos del faldón
            x0, y0, x1, y1 = zona('abrigo'); x = int(rng.uniform(x0+80, x1-80)); hh = int(rng.uniform(50, 150)); ww = rng.uniform(5, 13)
            for j in range(hh): a_ = ww*(1-j/hh)+rng.normal()*.8; al[y1-j, int(x-a_+j*.05):int(x+a_+j*.05)] = 0
    else: flecos('delantal', 22)
    c = rellena(np.clip(c, 0, 255), M); c = 255*(np.clip(c, 0, 255)/255)**.86
    cv2.imwrite(f'{tx}/ropa_{k}.png', np.dstack([c, al*255]).clip(0, 255).astype(np.uint8)); cv2.imwrite(f'{tx}/ropa_{k}_n.png', ((rellena(nm, M)+1)*127.5).clip(0, 255).astype(np.uint8)[:, :, ::-1]); cv2.imwrite(f'{tx}/ropa_{k}_r.png', (rellena(np.clip(ru, .08, 1)[..., None].repeat(3, 2), M)*255).astype(np.uint8)); cv2.imwrite(f'{tx}/_{k}.jpg', cv2.resize(np.clip(c, 0, 255).astype(np.uint8), (1100, 1100), interpolation=cv2.INTER_AREA))
print('PINTAR OK')
