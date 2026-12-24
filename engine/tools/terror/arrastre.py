"""Rastro de sangre arrastrada: muchas estrías que empiezan y se secan, bordes rotos y huecos (antes, una banda lisa de lados rectos).
python3 arrastre.py <carpeta zarek/terror>"""
import sys, numpy as np, cv2
def hace(sem, W=256, H=1024):
    r = np.random.default_rng(sem); S = 2
    a = np.zeros((H*S, W*S), np.float32)
    ruido = lambda sx, sy: cv2.GaussianBlur(r.standard_normal((H*S//4, W*S//4)).astype(np.float32), (0, 0), sx/4, sigmaY=sy/4)
    yy = np.arange(H*S)
    cx = W*S*(.5 + .05*np.sin(yy/H/S*5.1+sem) + .025*np.sin(yy/H/S*13+sem*2))
    for k in range(330):
        u = r.normal(0, .17); u = np.clip(u, -.42, .42); ini = r.uniform(-.1, .85)*H*S; la = r.uniform(.08, .5)*H*S; an = r.choice([1, 2, 3, 6, 14, 26], p=[.3, .24, .19, .13, .09, .05])*S*.7
        y = np.arange(max(0, int(ini)), min(H*S, int(ini+la)), 4)
        if len(y) < 4: continue
        t = (y-ini)/la; x = cx[y]+u*W*S+np.cumsum(r.normal(0, .5, len(y)))
        op = r.uniform(.25, .95)*(1-abs(u)*1.2)*(.5 if an > 12*S*.7 else 1)
        c = np.zeros_like(a[int(y[0]):int(y[-1])+1])
        for i in range(len(y)-1):
            g = an*(np.sin(np.clip(t[i], 0, 1)*np.pi)**.6*.8+.2)
            cv2.line(c, (int(x[i]*8), int((y[i]-y[0])*8)), (int(x[i+1]*8), int((y[i+1]-y[0])*8)), float(op*(1-t[i]**2*.8)), max(1, int(round(g))), cv2.LINE_AA, 3)
        z = a[int(y[0]):int(y[-1])+1]; z += c*(1-z)
    f = cv2.resize(ruido(5, 60), (W*S, H*S)); f = (f-f.mean())/f.std(); a *= np.clip(.86+.3*f, .12, 1)
    fino = cv2.resize(ruido(1.4, 5), (W*S, H*S)); fino = (fino-fino.mean())/fino.std(); a *= np.clip(1.02+.2*fino, .3, 1)
    for _ in range(45):
        x = int(W*S*np.clip(r.normal(.5, .24), .04, .96)); y = int(r.uniform(.03, .97)*H*S); cv2.ellipse(a, (x, y), (int(r.uniform(.6, 3)*S), int(r.uniform(.6, 4)*S)), 0, 0, 360, float(r.uniform(.5, .95)), -1, cv2.LINE_AA)
    v = np.clip(np.minimum(yy, H*S-1-yy)/(.13*H*S), 0, 1)[:, None]; u = np.arange(W*S)/W/S; u = np.clip(np.minimum(u, 1-u)/.05, 0, 1)[None]
    a = cv2.resize(cv2.GaussianBlur(np.clip(a*v*u, 0, .96), (0, 0), .8), (W, H), interpolation=cv2.INTER_AREA)
    d = np.clip(a, 0, 1)[..., None]; col = (1-d)*np.array([22, 20, 92])+d*np.array([8, 5, 46])
    return np.dstack([col, a*255]).astype(np.uint8)
for i, s in enumerate([4, 9]): cv2.imwrite(f'{sys.argv[1]}/sangre_arrastre_{i+1}.png', hace(s))
