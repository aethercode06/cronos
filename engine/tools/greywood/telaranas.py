"""python3 telaranas.py <engine/greywood/texturas>: dos telarañas viejas que cierran un paso (gris polvo, alfa): hilos combados de lado a lado,
dos o tres ruedas a medio hacer y pelusas de polvo colgando."""
import cairocffi as cairo, numpy as np, cv2, sys
T = 1024
def hilo(c, a, b, comba, g, al, rs):
    a, b = np.array(a, float), np.array(b, float); m = (a+b)/2+np.array([rs.randn()*6, comba]); c.move_to(*a); c.curve_to(*(a+(m-a)*.66), *(b+(m-b)*.66), *b); c.set_line_width(g); c.set_source_rgba(1, 1, 1, al); c.stroke()
def una(k):
    rs = np.random.RandomState(20+k); s = cairo.ImageSurface(cairo.FORMAT_ARGB32, T, T); c = cairo.Context(s); c.set_line_cap(cairo.LINE_CAP_ROUND)
    def borde():
        l = rs.choice(3, p=[.4, .4, .2]); u = rs.uniform(.02, .8)*T; return (0, u) if l == 0 else ((T, u) if l == 1 else (rs.uniform(.05, .95)*T, 0))
    for _ in range(70): a, b = borde(), borde(); hilo(c, a, b, rs.uniform(10, 130), rs.uniform(.6, 2.0), rs.uniform(.18, .6), rs)
    for cx, cy, R in [(rs.uniform(.25, .4), rs.uniform(.2, .32), .36), (rs.uniform(.6, .75), rs.uniform(.25, .45), .33), (rs.uniform(.4, .6), rs.uniform(.5, .62), .24)]:
        cx, cy, R = cx*T, cy*T, R*T; n = rs.randint(13, 18); an = np.sort(np.arange(n)/n*2*np.pi+rs.randn(n)*.10); ra = R*rs.uniform(.75, 1.25, n); fal = set(rs.choice(n, 3, replace=False))
        for i in range(n): hilo(c, (cx, cy), (cx+np.cos(an[i])*ra[i], cy+np.sin(an[i])*ra[i]), 5, 1.3, .55, rs)
        for r in np.arange(.08, 1., .045):
            for i in range(n):
                j = (i+1) % n
                if i in fal and r > .3 or rs.rand() < .10+.25*r: continue
                q = r+rs.randn()*.008; hilo(c, (cx+np.cos(an[i])*ra[i]*q, cy+np.sin(an[i])*ra[i]*q), (cx+np.cos(an[j])*ra[j]*q, cy+np.sin(an[j])*ra[j]*q), 9*r+3, rs.uniform(.7, 1.3), rs.uniform(.25, .55), rs)
    for _ in range(46):      # jirones que cuelgan, cargados de polvo
        x, y = rs.uniform(.04, .96)*T, rs.uniform(0, .6)*T; L = rs.uniform(.05, .30)*T
        for _ in range(3): hilo(c, (x+rs.randn()*3, y), (x+rs.randn()*16, y+L*rs.uniform(.7, 1)), 0, rs.uniform(1., 3.2), rs.uniform(.15, .4), rs)
    A = np.frombuffer(s.get_data(), np.uint8).reshape(T, T, 4)[..., 3].astype(np.float32)/255
    n = lambda e: cv2.resize(rs.rand(T//e, T//e).astype(np.float32), (T, T), interpolation=cv2.INTER_CUBIC)
    polvo = cv2.GaussianBlur(A, (0, 0), 7)*1.3; velo = np.clip((n(128)*.6+n(48)*.4-.45)*2., 0, 1)*np.clip(1.15-np.linspace(0, 1, T)[:, None]*1.3, 0, 1)
    A = np.clip(A*.95+polvo*(.25+.5*n(24))+velo*.13*(.6+.8*n(6)), 0, .92); y = np.linspace(0, 1, T)[:, None]; A *= np.clip((1.0-y)/.22, 0, 1)**.6
    g = 105+60*n(16)+25*n(4); I = np.dstack([g*.90, g*.96, g, A*255]); return np.clip(I, 0, 255).astype(np.uint8)
for k in range(2): I = una(k); cv2.imwrite(f'{sys.argv[1]}/telarana_{k}.webp', I, [cv2.IMWRITE_WEBP_QUALITY, 88]); print(k, (I[..., 3]/255.).mean())
a = [cv2.imread(f'{sys.argv[1]}/telarana_{k}.webp', -1).astype(float) for k in range(2)]; cv2.imwrite('/tmp/ti/tela.jpg', np.hstack([x[..., :3]*x[..., 3:]/255+18*(1-x[..., 3:]/255) for x in a]))
