"""La piel de los amigos: color de verdad, poros y pliegues, y lo que les ha pasado. color(...) → (color, normal, brillo) a partir de la foto de MakeHuman
y del mapa de sitios (posición y normal de cada punto de la textura)."""
import numpy as np, cv2, os, ctypes, subprocess
from scipy import ndimage as nd
_s = '/tmp/am/piel.so'; _c = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'piel.c')
if not os.path.exists(_s) or os.path.getmtime(_s) < os.path.getmtime(_c): subprocess.check_call(['gcc', '-O3', '-march=native', '-ffast-math', '-shared', '-fPIC', '-o', _s, _c, '-lm'])
_l = ctypes.CDLL(_s); _f = np.ctypeslib.ndpointer(np.float32, flags='C'); _l.celdas.argtypes = [ctypes.c_int]+[_f]*4
def celdas(p): p = np.ascontiguousarray(p, np.float32); r = [np.empty(len(p), np.float32) for _ in range(3)]; _l.celdas(len(p), p, *r); return r
ss = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
_rs = np.random.default_rng(5); _G = nd.gaussian_filter(_rs.random((48,)*3), .9, mode='wrap'); _G = (_G-_G.min())/(_G.max()-_G.min())
def ruido(p, f, z=0.): return nd.map_coordinates(_G, (p*f+z).T % 48, order=1, mode='grid-wrap').astype(np.float32)
def fbm(p, f, o=4, z=0.): return sum(ruido(p, f*2.03**k, z+k*7.7)*.5**k for k in range(o))/sum(.5**k for k in range(o))
def segmento(p, a, b): d = b-a; t = np.clip(((p-a)@d)/(d@d), 0, 1); return np.linalg.norm(p-a-t[:, None]*d, axis=1), t
def color(f, pos, ii, pt, muerto, semilla, hombre):
    """f: la foto (T,T,3); pos: (T,T,6) sitio y normal; ii: dónde hay piel; pt: puntos de la cara y las manos; muerto: {'abajo': dirección en que se quedó la sangre, 'cuanto': 0..1, 'frio': 0..1}"""
    T = f.shape[0]; p = pos[ii][:, :3]; no = pos[ii][:, 3:]; rs = np.random.default_rng(semilla); N = len(p); al = np.zeros((T, T), np.float32)
    # la foto, con su detalle realzado
    liso = cv2.GaussianBlur(f, (0, 0), T/340); fino = f-cv2.GaussianBlur(f, (0, 0), T/900); f = np.clip(liso+(f-liso)*1.45+fino*.7, 0, 1); c = f[ii].copy()*np.array([.90, .87, .84]); foto = c.copy(); lum = cv2.cvtColor(f, cv2.COLOR_RGB2GRAY); de = (lum-cv2.GaussianBlur(lum, (0, 0), T/420))[ii]
    ojos = [np.array(o) for o in pt['ojos']]; boca = np.array(pt['boca']); cen = (ojos[0]+ojos[1])/2; ade = N_(boca*.0+pt['ade']); arr = N_(cen-boca); lado = N_(np.cross(arr, ade)); q = p-cen; x, y, z = q@lado, q@arr, q@ade; cabeza = ss(.165, .13, np.linalg.norm(q+ade*.06, axis=1)); cara = cabeza*ss(-.075, -.045, z)
    def en(c_, r, g=.35): return ss(1., .25, np.linalg.norm(p-np.array(c_), axis=1)/r+(ruido(p, 90)-.5)*g)
    # sangre bajo la piel: rojeces y zonas pálidas, a manchas grandes y pequeñas
    m1, m2, m3 = fbm(p, 14, 3), fbm(p, 46, 3, 3.), fbm(p, 170, 2, 9.); rojo = (m1-.5)*.55+(m2-.5)*.5+(m3-.5)*.25
    man = np.zeros(N, np.float32)
    for k in pt['nudillos']: man = np.maximum(man, en(k, .0125))
    punta = np.zeros(N, np.float32)
    for k in pt['puntas']: punta = np.maximum(punta, en(k, .016))
    naríz = en(pt['nariz'], .020)*cara; oreja = cabeza*ss(.062, .074, np.abs(x)); pom = sum(en(o-arr*.036+lado*np.sign((o-cen)@lado)*.014, .030, .6) for o in ojos)*cara
    rojo = rojo+.55*man+.45*punta+.55*naríz+.5*oreja+.40*pom; c = c*(1+np.stack([.10*rojo, -.30*rojo, -.26*rojo], 1)); c = c*(.90+.22*m2)[:, None]
    # pecas y lunares
    f1, f2, idd = celdas(p*430); pe = ss(.40, .12, f1)*(idd > .90)*(.10+.40*cara)*ss(.35, .7, m2); c = c*(1-pe[:, None]*np.array([.22, .34, .42])); f1b, _, idb = celdas(p*38+5); lu = ss(.085, .055, f1b)*(idb > .86); c = c*(1-lu[:, None]*np.array([.62, .74, .78]))
    # venas, por dentro de los brazos, en las manos, las sienes y el cuello
    w = np.stack([ruido(p, 60, k*11.) for k in range(3)], 1)-.5; v = 1-np.abs(fbm(p+w*.012, 24, 2, 4.)-.5)*2; ve = ss(.955, .992, v)*(.35+.4*pt['mano_k'](p)); c = c*(1-ve[:, None]*np.array([.30, .16, .06])*.7)
    # barba de dos días
    if hombre:
        man_ = cara*ss(-.030, -.055, y)*ss(.016, .024, np.linalg.norm(np.stack([x*.62, (y-(boca-cen)@arr)*1.7], 1), axis=1))*ss(-.135, -.105, y); bi = cara*ss(.020, .011, np.abs(y-(boca-cen)@arr-.017))*ss(.034, .024, np.abs(x)); ba = np.clip(man_+bi, 0, 1); g1, _, gi = celdas(p*760); pel = ss(.34, .20, g1)*(gi > .25); c = c*(1-ba[:, None]*np.array([.20, .17, .13])); c = c*(1-(pel*ba*.62)[:, None])
    else: ba = np.zeros(N, np.float32); pel = ba
    # ojeras, párpados y labios
    oj = sum(ss(.028, .012, np.linalg.norm((p-o)*1.0, axis=1)+.004*(ruido(p, 120)-.5)) for o in ojos)*cara; c = c*(1-np.clip(oj, 0, 1)[:, None]*np.array([.36, .46, .34]))
    yb = (boca-cen)@arr; ro = foto[:, 0]-foto[:, 1]*1.0; ro = ss(np.median(ro[cara > .5])+.015, np.percentile(ro[cara > .5], 97), ro); lab = cara*ss(.036, .028, np.abs(x))*ss(.019, .012, np.abs(y-yb))*ro; gri = ss(.42, .62, 1-np.abs(fbm(np.stack([p@lado, 0*x, 0*x], 1), 300, 2)-.5)*2); c = c*(1-lab[:, None]*np.array([.10, .20, .12])*.9)*(1-(lab*gri*.30)[:, None])
    # lo que la noche le ha hecho: moratones, arañazos, mugre
    mor = np.zeros(N, np.float32); ara = np.zeros(N, np.float32); alt = np.zeros(N, np.float32); sup = pt['golpes']+[tuple(p[i]) for i in rs.integers(0, N, 7)]
    for s_ in sup: mor = np.maximum(mor, en(s_, rs.uniform(.016, .034), 1.1)*rs.uniform(.5, 1))
    c = c*(1-mor[:, None]*np.array([.48, .60, .36]))+mor[:, None]*np.array([.045, .015, .055])
    an = [np.array(a) for a in pt['golpes']]+[p[i] for i in rs.integers(0, N, 22)]
    for a in an:
        n0 = no[np.argmin(((p-a)**2).sum(1))]; d = N_(np.cross(n0, rs.normal(size=3))); L = rs.uniform(.018, .055)
        for k in range(rs.integers(1, 4)):
            a2 = a+np.cross(n0, d)*k*rs.uniform(.004, .008); m = np.abs(p-a2).max(1) < L+.01
            if not m.any(): continue
            pm = p[m]; di, t = segmento(pm+(np.stack([ruido(pm, 60, j) for j in range(3)], 1)-.5)*.005, a2, a2+d*L); g = ss(.0011, .0004, di)*np.sin(np.clip(t, .02, .98)*np.pi)**.4*ss(.25, .5, ruido(pm, 220)+.18); ara[m] = np.maximum(ara[m], g); alt[m] = np.maximum(alt[m], ss(.0045, .001, di)*.8*np.sin(np.clip(t, .02, .98)*np.pi)**.4)
    c = c*(1-alt[:, None]*np.array([.04, .24, .20])); c = c*(1-ara[:, None]*.85)+ara[:, None]*np.array([.16, .012, .010])*.85
    # sin vida: la sangre baja y se queda abajo, morada; arriba, la piel se vacía
    if muerto:
        k = muerto['frio']; g = c.mean(1, keepdims=True); c = c*(1-k*.45)+g*k*.45*np.array([1.0, .97, .90]); h = pt['bajo'](p, no); li = ss(.35, .75, h+(fbm(p, 30, 3, 2.)-.5)*.9)*muerto['cuanto']; c = c*(1-li[:, None]*np.array([.58, .70, .52]))+li[:, None]*np.array([.034, .010, .022]); c = c*(1-lab[:, None]*k*np.array([.35, .22, .10]))
    # mugre: a manchas y en los pliegues
    mu = np.clip(ss(.40, .90, fbm(p, 17, 5, 6.)*.8+fbm(p, 120, 3, 1.)*.2)*.60+ss(.006, .05, -de)*.35+.35*punta*ss(.35, .6, m2)+.25*man, 0, .8)*pt.get('mugre', 1.); c = c*(1-mu[:, None]*np.array([.50, .56, .62]))+mu[:, None]*np.array([.018, .013, .008])
    # el relieve (metros): poros en la cara, rombos en el resto, y los pliegues de la foto
    a1, a2_, _ = celdas(p*(1/.00115)); b1, b2, _ = celdas(p*(1/.0021)+3); poro = -ss(.34, .10, a1)*.000060*(cara*1.3+.25); romb = -ss(.16, .0, b2-b1)*.000050*(1-cara*.6); H = np.zeros((T, T), np.float32); H[ii] = poro+romb+de*.0011+(m3-.5)*.00010-ara*.00025+pel*ba*.00005-lab*gri*.00022
    return c, H, dict(mor=mor, ara=ara, lab=lab, cara=cara, z=z, frente=naríz+pom*.5+cara*ss(.015, .05, y), mu=mu)
def N_(v): v = np.asarray(v, float); return v/max(np.linalg.norm(v), 1e-9)
def normal(H, pos, ii, fuerza=1.):
    """del relieve en metros a mapa de normales, con el tamaño real de cada punto de la textura"""
    P = np.where(ii[..., None], pos[..., :3], np.nan).astype(np.float32); du = np.linalg.norm(np.roll(P, -1, 1)-np.roll(P, 1, 1), axis=2)/2; dv = np.linalg.norm(np.roll(P, -1, 0)-np.roll(P, 1, 0), axis=2)/2; tam = np.nan_to_num(np.sqrt(du*dv), nan=.001); tam = np.clip(tam, .00012, .004)
    H = cv2.GaussianBlur(H, (0, 0), .6); gx = (np.roll(H, -1, 1)-np.roll(H, 1, 1))/2/tam; gy = (np.roll(H, -1, 0)-np.roll(H, 1, 0))/2/tam; ed = nd.binary_erosion(ii, iterations=2); gx, gy = gx*ed*fuerza, gy*ed*fuerza; n = np.dstack([-gx, -gy, np.ones_like(gx)]); s = np.hypot(gx, gy); n[..., :2] *= (np.minimum(s, .9)/np.maximum(s, 1e-6))[..., None]; return n/np.linalg.norm(n, axis=2, keepdims=True)

def horno(me, V, T, so='/tmp/am/raster.so'):
    """(T,T,6): sitio y normal de cada punto de la textura"""
    R = ctypes.CDLL(so); fp = _f; R.raster.argtypes = [ctypes.c_int, fp, fp, ctypes.c_int, ctypes.c_int, ctypes.c_int, fp, np.ctypeslib.ndpointer(np.uint8, flags='C')]
    me.calc_loop_triangles(); nt = len(me.loop_triangles); tl = np.empty(nt*3, np.int32); me.loop_triangles.foreach_get('loops', tl); tv = np.empty(nt*3, np.int32); me.loop_triangles.foreach_get('vertices', tv); uv = np.empty(len(me.loops)*2, np.float32); me.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)[tl]*T
    no = np.empty(len(me.vertices)*3, np.float32); me.vertices.foreach_get('normal', no); no = no.reshape(-1, 3); a = np.concatenate([V[tv], no[tv]], 1).astype(np.float32); r = np.zeros((T, T, 6), np.float32); m = np.zeros((T, T), np.uint8); R.raster(nt, np.ascontiguousarray(uv.astype(np.float32)), np.ascontiguousarray(a), 6, T, T, r, m); return r, m > 0
def empapa(p, cortes, largo=.15):
    """la sangre de un corte: tapa la piel al lado, se corre en lenguas y se va perdiendo. → (espesa, manchada)"""
    g, w = np.zeros(len(p), np.float32), np.zeros(len(p), np.float32)
    for q, d, vale in cortes:
        q, d = np.array(q, float), N_(d); h = (q-p)@d; ok = vale(p) & (h > -.02); u = N_(np.cross(d, [.3, .9, .2])); v = np.cross(d, u); s = p-q; ang = np.stack([s@u, s@v, h*.16], 1); le = fbm(ang, 34, 3, 5.); fi = fbm(p, 55, 3, 2.); L = .016+largo*np.clip((le-.36)*2.6, 0, 1)**1.4+.022*fi
        a = ss(1.05, .72, h/L+(fbm(p, 130, 2, 8.)-.5)*.35)*ok; b = ss(1., .0, h/(largo*1.25))**1.6*(.45+.75*fbm(p, 24, 4, 1.))*ok; sal = ss(.80, .88, fbm(p, 210, 2, 3.))*ss(largo*1.7, .02, h)*ok; g = np.maximum(g, np.maximum(a, sal)); w = np.maximum(w, b)
    return g, np.clip(w, 0, 1)
def tiñe(c, g, w, p):
    """color con sangre encima: el velo tiñe, la espesa tapa (casi negra donde hace coágulo)"""
    c = c*(1-w[:, None]*np.array([.30, .80, .82])); co = fbm(p, 70, 3, 4.)[:, None]; cu = ss(.55, .75, fbm(p, 38, 3, 7.))[:, None]; s = np.array([.17, .008, .007])*(.45+1.0*co)*(1-cu*.62); return c*(1-g[:, None]*.96)+s*g[:, None]*.96
