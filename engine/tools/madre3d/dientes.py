"""Dientes podridos: tiñe la textura de MakeHuman. python3 dientes.py <teeth.png> <salida.png>"""
import cv2, sys, numpy as np
a = cv2.resize(cv2.imread(sys.argv[1]), (1024, 1024), interpolation=cv2.INTER_AREA).astype(np.float32); rng = np.random.default_rng(3)
def ru(s): n = cv2.GaussianBlur(rng.normal(size=(1024, 1024)).astype(np.float32), (0, 0), s); return np.clip((n-n.mean())/n.std()*.25+.5, 0, 1)
L = a.mean(2); sat = (a.max(2)-a.min(2))/np.maximum(a.max(2), 1); d = np.clip((.36-sat)/.10, 0, 1)*(L > 12)
k = np.clip((L-95)/110, 0, 1); n = ru(14)*.5+ru(4)*.5; t = np.clip(k*1.05-(n-.42)*1.0, 0, 1)[..., None]
di = np.array([18, 34, 52], np.float32)*(1-t)+np.array([82, 138, 172], np.float32)*t; car = np.clip((ru(9)-.66)/.08, 0, 1)[..., None]; di = di*(1-car*.8)+np.array([12, 20, 30])*car*.8
en = np.stack([L*.16, L*.13, L*.30], 2)*(.6+.8*ru(8))[..., None]; o = np.where(d[..., None] > 0, di*d[..., None]+en*(1-d[..., None]), en); m = (L > 12).astype(np.uint8)
o = np.where(m[..., None] > 0, o, cv2.blur(o, (25, 25))*2); cv2.imwrite(sys.argv[2], np.clip(o, 0, 255).astype(np.uint8))
