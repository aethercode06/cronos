"""Hoja de hebras para el pelo de los dos (greywood/pelo/hebras.png): 8 columnas de 256 x 2048, cada pelo dibujado con su grosor de verdad
(un píxel y pico = 0,1 mm), agrupados en mechoncitos que se cruzan y acaban en punta.
R = hondura del mechoncito · G = número del pelo (cuáles son canas lo decide el sombreado) · B = luz de cada pelo · A = pelo. python3 hebras.py <salida.png>"""
import sys, numpy as np, cairocffi as cairo, cv2
rng = np.random.default_rng(11); H, w, SS = 2048, 256, 2
#        pelos  medio ancho  mechoncitos  junta (raíz, punta)  onda  fin mínimo  grosor
TIPO = [(520, .49, 17, (.10, .45), 5, .86, 1.7), (430, .47, 14, (.15, .72), 8, .70, 1.6), (400, .47, 11, (.15, .80), 10, .62, 1.6), (300, .47, 11, (.25, .86), 13, .55, 1.6),
        (240, .46, 8, (.35, .90), 16, .50, 1.6), (70, .46, 5, (.20, .55), 18, .45, 2.2), (7, .42, 4, (.0, .15), 30, .45, 4.4), (330, .48, 14, (.0, .35), 4, .16, 1.7)]
sm = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
def columna(k):
    n, a, ng, (j0, j1), on, fmin, gr = TIPO[k]; T = np.linspace(0, 1, 72); a *= w; su = cairo.ImageSurface(cairo.FORMAT_ARGB32, w*SS, H*SS//2); c = cairo.Context(su); c.scale(SS, SS/2); c.set_line_cap(cairo.LINE_CAP_ROUND)
    # cada mechoncito va por su camino, con su onda; los de encima tapan a los de debajo
    cen = np.sort(rng.uniform(-.80, .80, ng))*a; rng.shuffle(cen); cam = [cen[g]*(1-.25*sm(.4, 1, T))+on*np.sin(rng.uniform(0, 6.28)+T*rng.uniform(1.5, 3.6)*6.28)*sm(0, .35, T)+rng.normal()*a*.22*sm(.3, 1, T) for g in range(ng)]; hon = np.linspace(.15, 1, ng); lar = rng.uniform(fmin, 1., ng) if k != 7 else np.ones(ng); rng_s = rng.uniform(5, 11, ng); fs = rng.uniform(0, 6.28, ng); anc = rng.uniform(.6, 1.35, ng)*a*1.25/ng**.78; bri = rng.permutation(np.linspace(.42, 1.45, ng)); idm = rng.permutation(np.linspace(.05, .95, ng))
    for i in range(n):
        f = i/n; g = min(ng-1, int(f*ng)) if rng.random() < .82 else rng.integers(ng); x0 = np.clip(cen[g]+rng.normal()*a*.42, -a, a) if k != 7 else rng.uniform(-a, a); q = np.clip(rng.normal(0, .5), -1, 1)
        suelto = rng.random() < (.10 if k < 5 else .5); j = (j0+(j1-j0)*sm(.02, .55, T))*(rng.uniform(.0, .5) if suelto else rng.uniform(.86, 1.)); r = q*anc[g]*(1-.62*sm(.45, 1, T)); fq = rng.uniform(.6, 2.6); fino = rng.uniform(.6, 2.6)*np.sin(rng.uniform(0, 6.28)+T*fq*6.28)
        x = x0*(1-j)+(cam[g]+r)*j+fino+(rng.normal()*a*.45*sm(.45, 1, T)**1.5 if suelto else 0); x = w/2+np.clip(x, -a, a)
        ini = abs(rng.normal())*(.02 if k == 0 else .045)*H; fin = H*min(1., lar[g]*(1-abs(rng.normal())*.10)) if k != 7 else H*(fmin+(1-fmin)*rng.random()**1.6); y = ini+T*(fin-ini)
        sub = np.sin(q*rng_s[g]+fs[g]); vol = 1-.72*abs(q)**1.4; lum = np.clip((.16+.52*vol+.20*sub+rng.normal()*.17)*(.50+.50*hon[g])*bri[g], .03, 1.); num = np.clip(idm[g]+rng.normal()*.10, .03, .97) if rng.random() < .8 else rng.uniform(.03, .97); lw = gr*np.clip(rng.normal(1, .22), .6, 1.6); br = rng.uniform(0, 6.28); no = rng.uniform(2, 6)
        L = np.clip(lum*(1+.10*np.sin(br+T*no*6.28)), 0, 1)*(1-.25*(1-sm(0, .05, T))); W = lw*(1-.72*sm(.70, 1, T))
        for u in range(len(T)-1):
            c.set_source_rgba(np.clip(hon[g]*(.35+.65*vol), .06, 1), num, L[u], 1); c.set_line_width(W[u]); c.move_to(x[u], y[u]); c.line_to(x[u+1], y[u+1]+.4); c.stroke()      
    q = np.frombuffer(su.get_data(), np.uint8).reshape(H*SS//2, su.get_stride()//4, 4)[:, :w*SS].astype(np.float32)/255
    q = cv2.resize(q, (w, H), interpolation=cv2.INTER_AREA) if SS > 1 else q; return q
im = np.concatenate([columna(k) for k in range(8)], 1); al = im[..., 3:]; col = np.where(al > .02, im[..., :3]/np.maximum(al, .02), 0); r = col.copy(); p = np.minimum(al, 1.)
# por fuera del pelo, el color del pelo de al lado (si no, los bordes se oscurecen al alejarse)
ac, ap = np.zeros_like(col), np.zeros_like(p)
for s in (1.5, 4, 10, 24, 60): b = cv2.GaussianBlur(col*p, (0, 0), s); m = cv2.GaussianBlur(p[..., 0], (0, 0), s)[..., None]; q = (1-ap)*np.minimum(1, m*8); ac += q*b/np.maximum(m, 1e-4); ap += q
r = np.where(al > .25, col, ac/np.maximum(ap, 1e-3)); cv2.imwrite(sys.argv[1], (np.concatenate([r[..., :3], al], 2).clip(0, 1)*255+.5).astype(np.uint8)); print('cobertura', [round(float((al[:H//2, i*w:(i+1)*w] > .4).mean()), 2) for i in range(8)])
