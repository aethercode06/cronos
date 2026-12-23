"""Damian: animaciones. python3 animar.py <montado.blend> <salida.blend> [solo=a,b]
El cuerpo, de capturas de movimiento con hacha (rama damian-3d, sacadas a /tmp/da/mx con saca.py); peso, respiración, cabeza, agarre
y motosierra, a mano; abrigo y delantal, tela que choca con las piernas (tela_abierta.c). Sin avance: lo mueve el juego."""
import sys, os; AQ = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, AQ+'/../mueve')
import numpy as np, bpy, ctypes, subprocess, math
from mueve import *
import mueve
bpy.ops.wm.open_mainfile(filepath=sys.argv[1]); rig = bpy.data.objects['Damian']; p = Personaje(rig); TI = np.load(sys.argv[1].replace('.blend', '_tiras.npz'))
V = np.array; TAU = 2*np.pi; SG = {'Left': 1., 'Right': -1.}; PIE = {s: p.H[p.b(s+'Foot')].copy() for s in SG}; ZP = PIE['Left'][2]; MX = os.environ.get('MX', AQ+'/datos/mx')
sua = lambda u: (lambda q: q*q*(3-2*q))(np.clip(u, 0, 1))
def C(n, *q): return cur(list(q), n)
def onda(n, k, f=0., a=1.): return a*np.sin(np.arange(n)/n*TAU*k+f)
def mx(nom, vel=1., a=0, b=None):
    """captura con el esqueleto de Mixamo en T: el giro de cada hueso, pasado a este cuerpo"""
    d = np.load(f'{MX}/{nom}.npz', allow_pickle=True); nn = [x.replace('mixamorig:', '') for x in d['n']]; ix = {q: k for k, q in enumerate(nn)}; G = d['G']; R = ort(G[..., :3, :3]); R0 = ort(d['rest'][:, :3, :3]); b = len(G)-1 if b is None else b
    t = np.arange(a, b+1e-6, vel); i = np.minimum(t.astype(int), len(G)-2); u = t-i; Rs = mezcla(R[i], R[i+1], np.repeat(u[:, None], len(nn), 1)); D = Rs@np.swapaxes(R0, 1, 2)[None]; X = G[..., :3, 3]; hi = ix['Hips']; h = X[i, hi]*(1-u)[:, None]+X[i+1, hi]*u[:, None]; h0 = d['rest'][hi, :3, 3]; e = (p.cad-ZP)/(h0[2]-d['rest'][ix['LeftFoot'], 2, 3])
    F = len(t); G2 = np.broadcast_to(p.R0, (F, len(p.n), 3, 3)).copy(); hecho = {}
    for q in list(MAPA):
        k = p.b(q)
        if k < 0 or q not in ix: continue
        Al = np.eye(3)
        if q.endswith(('Arm', 'Hand')):
            z = 1. if q.startswith('Left') else -1.; s = q[:4 if z > 0 else 5]; fin = p.H[p.b(s+'HandMiddle1')] if q.endswith('Hand') else p.H[p.b(s+('ForeArm' if q.endswith(s+'Arm') else 'Hand'))]; Al = entre(fin-p.H[k], [z, 0, 0])[0]
        hecho[k] = D[:, ix[q]]@(Al@p.R0[k])
    for k in p.orden:
        if k in hecho: G2[:, k] = hecho[k]
        elif p.pa[k] >= 0: G2[:, k] = G2[:, p.pa[k]]@(p.R0[p.pa[k]].T@p.R0[k])
    hh = p.H[p.b('Hips')]+(h-h0)*e; return Clip(p, p._local(G2), hh)
def suelo(c, m=0., piso=True):
    """los pies pisan: sube o baja la cadera lo justo (y nunca los hunde)"""
    G, X = c.fk(); z = np.minimum(*[np.minimum(X[:, p.b(s+'ToeBase')][:, 2]-p.H[p.b(s+'ToeBase')][2], X[:, p.b(s+'Foot')][:, 2]-ZP) for s in SG]); k = np.ones(5)/5; zz = np.convolve(np.pad(z, 2, 'edge'), k, 'valid') if piso else np.minimum(z, 0); c.h[:, 2] -= zz-m; return c
def cierra(c, m=5): return c.bucle(m)
def recto(nom, a, b, vel=1., espejo=False):
    """captura de CMU sin sus curvas: siempre de cara a −Y y en el sitio, con el balanceo de la cadera pero sin el avance"""
    c = p.captura(nom, a, b, vel, gira=0., espejo=espejo); n = len(c); G, _ = c.fk(); i = p.b('Hips'); f = (G[:, i]@p.R0[i].T)@V([0, -1., 0]); an = np.unwrap(np.arctan2(f[:, 0], -f[:, 1])); q = 12; k = np.hanning(2*q+3)[1:-1]; k /= k.sum(); liso = lambda x: np.convolve(np.pad(x, q, 'reflect', reflect_type='odd'), k, 'valid'); R = rot([0, 0, 1.], -liso(an)); c.L[:, i] = np.swapaxes(p.R0[i][None], 1, 2)@R@G[:, i]
    q = 18; k = np.hanning(2*q+3)[1:-1]; k /= k.sum(); d = np.stack([c.h[:, j]-liso(c.h[:, j]) for j in (0, 1)]+[0*c.h[:, 0]], 1); c.h[:, :2] = p.H[i][:2]+np.einsum('fij,fj->fi', R, d)[:, :2]; return c
def ciclo(c, lo, hi, m=6):
    """el trozo que mejor cierra: dos pasos enteros"""
    G, X = c.fk(); k = [p.b(q) for q in ('LeftFoot', 'RightFoot', 'LeftHand', 'RightHand', 'LeftLeg', 'RightLeg', 'Head')]; Y = X[:, k]-X[:, [p.b('Hips')]]; v = np.gradient(Y, axis=0); mej = min(((np.abs(Y[a:a+m]-Y[a+T:a+T+m]).mean()+3*np.abs(v[a:a+m]-v[a+T:a+T+m]).mean(), a, T) for T in range(lo, hi) for a in range(0, len(c)-T-m)), key=lambda q: q[0]); print('   ciclo', mej); return c.recorta(mej[1], mej[1]+mej[2]+m).bucle(m)
def espeja(c):
    """el mismo movimiento con los lados cambiados"""
    G, X = c.fk(); E = np.diag([-1., 1, 1]); D = G@np.swapaxes(p.R0, 1, 2)[None]; G2 = G.copy()
    for k, q in enumerate(p.n):
        b = q.replace('mixamorig:', ''); o = b.replace('Left', '#').replace('Right', 'Left').replace('#', 'Right'); j = p.b(o); j = k if j < 0 else j; G2[:, k] = E@D[:, j]@E@p.R0[k]
    return Clip(p, p._local(G2), c.h*[-1, 1, 1])
def dos_pasos(c, lo, hi, m=6):
    """busca un paso que encaje con su espejo y hace el ciclo con los dos: simétrico y sin salto"""
    e = espeja(c); k = [p.b(s+q) for s in SG for q in ('Foot', 'Leg', 'ToeBase', 'Hand')]; f = lambda c_: (lambda X: X[:, k]-c_.h[:, None])(c_.fk()[1]); Y, Z = f(c), f(e); v, w = np.gradient(Y, axis=0), np.gradient(Z, axis=0)
    mej = min(((np.abs(Y[a+T:a+T+m]-Z[a:a+m]).mean()+3*np.abs(v[a+T:a+T+m]-w[a:a+m]).mean(), a, T) for T in range(lo, hi) for a in range(0, len(c)-T-m)), key=lambda q: q[0]); print('   paso', mej); a, T = mej[1:]; A, B = c.recorta(a, a+T+m), e.recorta(a, a+T+m); r = A.une(B, m); return r.bucle(m)
def estira_codo(c, k, lados=('Left', 'Right')):
    """abre los codos: 0 como están, 1 rectos"""
    for s in lados:
        i = p.b(s+'ForeArm'); G, X = c.fk(); g = G[:, p.b(s+'Hand')]; R = entre(X[:, p.b(s+'Hand')]-X[:, i], X[:, i]-X[:, p.b(s+'Arm')]); c.pon(i, mezcla(np.broadcast_to(np.eye(3), R.shape).copy(), R, np.full(len(c), k))@G[:, i], G)
    return c
def alarga(c, k):
    """zancada más larga (es un hombre de 1,93): los pies se separan de la cadera k veces más, adelante y atrás"""
    for s in SG: G, X = c.fk(); f = p.b(s+'Foot'); q = X[:, f].copy(); y0 = q[:, 1].mean(); q[:, 1] = y0+(q[:, 1]-y0)*k; g = G[:, f].copy(); c.ik(s, 'pie', q, 1., orienta=g)
    return c
def tobillo(c, lim=17):
    """un tobillo con bota no dobla más de lim grados: cuando la pierna se adelanta, el talón se despega y el pie rueda sobre la punta"""
    from scipy.ndimage import gaussian_filter1d
    for s in SG:
        l, f, t = (p.b(s+q) for q in ('Leg', 'Foot', 'ToeBase'))
        for _ in range(3):
            G, X = c.fk(); ang = lambda A, B, C_: np.degrees(np.arccos(np.clip((N(A-B)*N(C_-B)).sum(-1), -1, 1))); d = ang(p.H[l], p.H[f], p.H[t])-ang(X[:, l], X[:, f], X[:, t]); e = np.clip(d-lim, 0, 40); e = np.maximum(e, gaussian_filter1d(e, 1.5, mode='wrap' if getattr(c, 'lazo', False) else 'nearest'))
            if e.max() < 1: break
            ax = np.cross(X[:, l]-X[:, f], X[:, t]-X[:, f]); R = rot(ax, np.radians(e*.9)); g = R@G[:, f]; gt = G[:, t].copy(); c.ik(s, 'pie', X[:, t]-np.einsum('fij,fj->fi', R, X[:, t]-X[:, f]), 1., orienta=g); c.pon(t, gt)
    return c
def punta(c, lim=15, bota=.0):
    """en el aire la bota va recta (la punta no se levanta sola) y al llegar al suelo el pie no sube más de lim grados"""
    from scipy.ndimage import gaussian_filter1d
    md = 'wrap' if getattr(c, 'lazo', False) else 'nearest'
    for s in SG:
        f, t = p.b(s+'Foot'), p.b(s+'ToeBase'); G, X = c.fk(); r = np.degrees(np.arcsin(N(p.H[t]-p.H[f])[2])); e = np.degrees(np.arcsin(N(X[:, t]-X[:, f])[:, 2]))-r; ex = gaussian_filter1d(np.maximum(e-lim, 0), 1.2, mode=md); d = N((X[:, t]-X[:, f])*[1, 1, 0]); ax = np.cross(d, [0, 0, -1.]); c.gira(s+'Foot', ax, ex)
        G, X = c.fk(); al = gaussian_filter1d(sua((X[:, t][:, 2]-p.H[t][2]-.012)/.03), 1., mode=md); c.L[:, t] = mezcla(c.L[:, t], np.broadcast_to(np.eye(3), (len(c), 3, 3)).copy(), al)
        G, X = c.fk(); v = G[:, t]@p.R0[t].T@V([0, -1., 0]); print(f'   punta {s}: pie sube {e.max():.0f}° → {min(e.max(), lim):.0f}°, dobla la punta {np.degrees(np.arcsin((np.cross(N(d), v)**2).sum(1)**.5)).max():.0f}°')
    return c
def pisa(c, alto=.03, m=3):
    """planta los pies, baja el cuerpo hasta que la suela más baja toque el suelo y los vuelve a plantar"""
    botas(c); planta(c, alto, m); G, X = c.fk(); z = np.min([np.minimum(X[:, p.b(s+'Foot')][:, 2]-ZP, X[:, p.b(s+'ToeBase')][:, 2]-p.H[p.b(s+'ToeBase')][2]) for s in SG], 0); k = np.hanning(9)[1:-1]; k /= k.sum(); c.h[:, 2] -= np.convolve(np.pad(np.maximum(z, 0), 3, 'wrap'), k, 'valid'); return planta(c, alto+.01, m)
def planta(c, alto=.03, m=3):
    """el pie que pisa no patina ni se hunde: va hacia atrás justo a la velocidad del suelo, plano"""
    n = len(c); G, X = c.fk(); v = c.vel/30.
    for s in SG:
        t, f = p.b(s+'ToeBase'), p.b(s+'Foot'); z = X[:, t][:, 2]-p.H[t][2]; dy = np.gradient(np.concatenate([X[-3:, f][:, 1], X[:, f][:, 1], X[:3, f][:, 1]]))[3:-3]; ap = (z < z.min()+alto) & (dy > .25*v)
        if ap.all() or not ap.any(): continue
        i0 = next(i for i in range(n) if not ap[i-1] and ap[i]); L = [];
        while ap[(i0+len(L)) % n]: L.append((i0+len(L)) % n)
        L = np.array(L); u = np.arange(len(L)); obj = X[:, f].copy(); k = np.zeros(n); q = X[L, f]; y0 = np.median(q[:, 1]-u*v); w = sua(np.minimum((u+1)/m, (len(L)-u)/m)); obj[L, 1] = y0+u*v; obj[L, 0] = np.median(q[:, 0]); obj[L, 2] = np.where(X[L, t][:, 2]-p.H[t][2] > X[L, f][:, 2]-ZP-.02, ZP, obj[L, 2]); k[L] = w; tal = np.maximum(ZP-X[:, f][:, 2], 0); obj[:, 2] += np.where(X[:, t][:, 2] < p.H[t][2]+.05, tal, 0); k = np.maximum(k, (tal > 0)*1.); R_ = G[:, f]@p.R0[f].T; d_ = R_@N((p.H[t]-p.H[f])*[1, 1, 0]); cab = np.degrees(np.arcsin(np.clip(d_[:, 2], -1, 1))); yaw = np.arctan2(-d_[:, 0], -d_[:, 1])*-1.; pl = rot([0, 0, 1.], np.arctan2(d_[:, 0], -d_[:, 1]))@p.R0[f]; kp = np.zeros(n); kp[L] = w; kp *= 1-sua((np.abs(cab)-14)/16); G[:, f] = mezcla(G[:, f], pl, kp); print('   apoyo', s, len(L), 'de', n); c.ik(s, 'pie', obj, k); c.pon(f, G[:, f])
    G, X = c.fk()                                                              # la punta, nunca por debajo del suelo
    for s in SG:
        t, f = p.b(s+'ToeBase'), p.b(s+'Foot'); h = p.H[t][2]-X[:, t][:, 2]; L_ = np.linalg.norm((X[:, t]-X[:, f])[:, :2], axis=1); c.gira(s+'Foot', 'x', -np.degrees(np.arctan2(np.maximum(h, 0), L_)))
    return c
CU = None                                                                       # el cuerpo vestido (visor.py), para chocar de verdad
def lonchas(P, z0=.36, z1=1.46, dz=.03):
    """contorno convexo del tronco vestido (abrigo, delantal, piernas) a cada altura"""
    import cv2; H = []
    for z in np.arange(z0, z1, dz): m = np.abs(P[:, 2]-z) < dz*.9; H.append(cv2.convexHull(P[m, :2].astype(np.float32))[:, 0].astype(float) if m.sum() > 6 else None)
    return H
def fuera_de(H, q, z0=.36, dz=.03):
    """distancia (negativa dentro) y dirección de salida de un punto respecto al contorno de su altura"""
    k = int(round((q[2]-z0)/dz)); h = H[k] if 0 <= k < len(H) else None
    if h is None: return 9., V([0, 0, 0.])
    a, b = h, np.roll(h, -1, 0); e = b-a; t = np.clip(((q[:2]-a)*e).sum(1)/np.maximum((e*e).sum(1), 1e-9), 0, 1)[:, None]; d = q[:2]-(a+t*e); l = np.linalg.norm(d, axis=1); i = l.argmin(); cr = e[:, 0]*(q[1]-a[:, 1])-e[:, 1]*(q[0]-a[:, 0]); ar = (a[:, 0]*b[:, 1]-a[:, 1]*b[:, 0]).sum(); den = bool((cr*np.sign(ar) > 0).all()); no = d[i]/max(l[i], 1e-6)*(-1 if den else 1); return (-l[i] if den else l[i]), V([no[0], no[1], 0.])
PT = [('b', .62, .036), ('b', .80, .054), ('b', 1., .062), ('a', .35, .062), ('a', .7, .056), ('a', 1., .049), ('m', .7, .038), ('m', 1.3, .032), ('m', 2., .022)]      # sitio del brazo y grosor (la tela cede un poco)
def separa(c, lados=('Left', 'Right'), aire=.0, solo_codo=False, vueltas=3, grueso=1.):
    """los brazos no entran en el abrigo ni en las piernas: hombro fijo, codo y muñeca se apartan lo justo, suave en el tiempo"""
    from scipy.ndimage import gaussian_filter1d, maximum_filter1d
    n = len(c); md = 'wrap' if getattr(c, 'lazo', False) else 'nearest'; ob = np.flatnonzero(CU.es('abrigo', 'delantal', 'pernera')); ob = ob[np.arange(len(ob)) % 2 == 0]; HH = None
    for v_ in range(vueltas):
        c.medios(); G, X = c.fk(); HH = HH or [lonchas(CU.pon(c, f, G, X, ob)) for f in range(n)]; D = {s: np.zeros((n, 2, 3)) for s in lados}; peor = 0
        for f in range(n):
            for s in lados:
                H_, E, M_, F_ = (X[f, p.b(s+q)] for q in ('Arm', 'ForeArm', 'Hand', 'HandMiddle1')); E, M2 = E.copy(), M_.copy(); l1, l2 = np.linalg.norm(E-H_), np.linalg.norm(M_-E); E0, M0 = E.copy(), M_.copy(); dm = F_-M_
                for it in range(20):
                    hay = 0
                    for t, u, r in PT:
                        if solo_codo and (t == 'm' or (t == 'a' and u > .5)): continue
                        q = H_+(E-H_)*u if t == 'b' else E+(M2-E)*u if t == 'a' else M2+dm*u; h, no = fuera_de(HH[f], q); e = r*(grueso if t != 'm' else 1.15)+aire-h
                        if e <= 0: continue
                        hay = max(hay, e); e *= .55
                        if t == 'b': E = E+no*e/u
                        elif t == 'a': E = E+no*e*(1-u); M2 = M2+no*e*(0 if solo_codo else max(u, .5))
                        else: M2 = M2+no*e
                    for _ in range(3):
                        E = H_+N(E-H_)*l1
                        if solo_codo: E = M2+N(E-M2)*l2
                        else: M2 = E+N(M2-E)*l2
                    if it == 0: peor = max(peor, hay)
                    if hay < .002: break
                D[s][f, 0] = E-E0; D[s][f, 1] = M2-M0
        tot = 0
        for s in lados:
            d = gaussian_filter1d(D[s], 2.5, axis=0, mode=md)*(1.08 if v_ == 0 else 1.); e_, m_, h_ = p.b(s+'ForeArm'), p.b(s+'Hand'), p.b(s+'Arm'); E = X[:, e_]+d[:, 0]; tot = max(tot, np.linalg.norm(d[:, 1], axis=1).max(), np.linalg.norm(d[:, 0], axis=1).max()); g = G[:, m_].copy(); B = X[:, m_]+(0 if solo_codo else d[:, 1]); c.ik(s, 'mano', B, 1., polo=E-(X[:, h_]+B)/2, orienta=g)
        print(f'   separa {v_}: metido {peor*100:.1f} cm, aparta {tot*100:.1f} cm', flush=True)
        if peor < .006: break
    return c
def zancada(c):
    """metros por segundo a los que hay que moverlo para que el pie apoyado no patine"""
    G, X = c.fk(); v = []
    for s in SG: q = X[:, p.b(s+'ToeBase')]; d = np.gradient(q[:, 1])*30; m = q[:, 2] < q[:, 2].min()+.03; v.append(d[m])
    c.vel = float(np.median(np.concatenate(v))); return c
def cabeza(c, asiente, ladea, gira, k=1., reparto=(('Neck', .5), ('Head', 1.))):
    n = len(c); f = lambda a: np.radians(np.broadcast_to(np.asarray(a, float), (n,))); D = rot([0, 0, 1], f(gira))@rot([1, 0, 0], f(asiente))@rot([0, -1, 0], f(ladea)); G, _ = c.fk(); pe = G[:, p.b('Spine2')]@p.R0[p.b('Spine2')].T
    for h, q in reparto: i = p.b(h); c.pon(i, mezcla(G[:, i], mezcla(pe, D, np.full(n, q))@p.R0[i], np.broadcast_to(np.asarray(k, float), (n,))))
    return c
def respira(c, veces, fuerza=1.):
    """pecho grande que sube y baja, los hombros con él"""
    n = len(c); r = onda(n, veces)*fuerza; c.gira('Spine1', 'x', -1.3*r); c.gira('Spine2', 'x', -2.0*r); c.gira('Neck', 'x', 1.6*r)
    for s in SG: c.gira(s+'Shoulder', 'y', SG[s]*-2.6*r); c.gira(s+'Arm', 'y', SG[s]*1.6*r)
    return c
MANGO = .0145
PUNO = {'Index': .92, 'Middle': .97, 'Ring': .99, 'Pinky': 1.0}
def puno(c, s, k=1., pul=.75): return c.dedos(s, {d: v*k for d, v in PUNO.items()} | {'Thumb': pul*k}, 0)
def suelta(c, s, f=.32, fase=0.): n = len(c); return c.dedos(s, {'Index': f*.75+onda(n, 1, fase, .02), 'Middle': f, 'Ring': f*1.15, 'Pinky': f*1.25, 'Thumb': f*.8}, 4)
def fr_arma(s):
    """marco de agarre en reposo: centro respecto a la muñeca, eje (meñique → índice) y frente (nudillos)"""
    k, h = p.b('arma_'+s), p.b(s+'Hand'); R = p.R0[k]; return p.H[k]-p.H[h], R[:, 1], R[:, 2]
def agarra(c, s, pos, eje, frente=None, k=1., polo=None, dia=0., pref=None, suave=0.):
    """lleva el puño a un mango: centro en pos, el eje del puño a lo largo de eje; frente = hacia dónde miran los nudillos (si no, lo más natural)"""
    n = len(c); o, ax, lar = fr_arma(s); pos = np.broadcast_to(pos, (n, 3)); eje = N(np.broadcast_to(eje, (n, 3))); h, fa = p.b(s+'Hand'), p.b(s+'ForeArm'); A = np.stack([ax, lar, np.cross(ax, lar)], -1)
    eje0 = eje
    for it in range(5 if dia else 3):
        G, X = c.fk(); d = N(X[:, h]-X[:, fa]) if frente is None else np.broadcast_to(frente, (n, 3))
        if pref is not None: d = N(d+pref)
        if suave: from scipy.ndimage import gaussian_filter1d as gf; d = N(gf(d, suave, axis=0, mode='nearest'))
        if dia: f = N(X[:, h]-X[:, fa]); q = (eje0*f).sum(1); a = np.degrees(np.arcsin(np.clip(np.abs(q), 0, 1))); w = np.minimum(1, dia/np.maximum(a, 1e-3))[:, None]; eje = N(eje0*(1-w)+N(eje0-f*q[:, None])*w)      # el mango cruza la palma en diagonal
        l = N(d-eje*(d*eje).sum(1, keepdims=True)); R = np.stack([eje, l, np.cross(eje, l)], -1)@A.T; c.ik(s, 'mano', pos-np.einsum('fij,j->fi', R, o), k, polo=polo, orienta=R@p.R0[h])
    return c
_AG = {}
def agarre(s, r):
    """cómo se cierra cada dedo sobre un mango de radio r: falange a falange, hasta que toca (y no antes ni después)"""
    if (s, r) in _AG: return _AG[s, r]
    z = 1. if s == 'Left' else -1.; q = lambda n: p.H[p.b(s+'Hand'+n)]; k = p.b('arma_'+s); C_, a = p.H[k], p.R0[k][:, 1]; ax = N(q('Pinky1')-q('Index1')); lar = N(q('Middle1')-p.H[p.b(s+'Hand')]); pal = N(np.cross(lar, ax))*-z; R = {}; inf = []
    for d in ('Index', 'Middle', 'Ring', 'Pinky', 'Thumb'):
        j = [p.b(f'{s}Hand{d}{i}') for i in (1, 2, 3)]; J = [p.H[i] for i in j]+[p.T[j[2]]]; B = np.eye(3); o = J[0]; tope = (88, 102, 72) if d != 'Thumb' else (40, 52, 62); gr = (.0105, .0095, .0085) if d != 'Thumb' else (.013, .011, .010); toca = 0
        for i in range(3):
            v = J[i+1]-J[i]; e = N(np.cross(N(v), pal if d != 'Thumb' else N(ax*1.+pal*.5))); A = np.arange(-6. if i == 0 else 0., tope[i]+1, 1.5); mej = None
            for g in A:
                M_ = B@rot(e, np.radians(g))[0]; pts = o+(M_@v)[None]*np.linspace(.25 if i == 0 else .15, 1, 7)[:, None]; x = pts-C_; di = np.linalg.norm(x-np.outer(x@a, a), axis=1).min()
                if di <= r+gr[i]: mej = g; toca += 1; break
            if mej is None: mej = tope[i]*(.8 if d != 'Thumb' else .6)
            Ri = rot(e, np.radians(mej))[0]; R[j[i]] = Ri; B = B@Ri; o = o+B@v
        inf.append(f'{d[:2]}{toca}')
    print(f'   agarre {s} r {r*100:.1f} cm: falanges que tocan', ' '.join(inf)); _AG[s, r] = R; return R
def recoge(c):
    """tras apartar los codos, las manos vuelven a su asa con la muñeca cómoda; el arma casi no se mueve"""
    if getattr(c, 'rehaz', None) is None: return c
    P, W, asas, unida, lazo = c.rehaz; G, X = c.fk(); return dos_manos(c, P, W, asas, {s: X[:, p.b(s+'ForeArm')]-(X[:, p.b(s+'Arm')]+X[:, p.b(s+'Hand')])/2 for s in SG}, unida, lazo, libre=(.01, .06, 1., .18))
def coge(c, s, r):
    for i, R in agarre(s, r).items(): c.L[:, i] = (p.R0[i].T@R@p.R0[i])[None]
    return c
def donde(c, s):
    """centro, eje y frente del puño en cada fotograma"""
    G, X = c.fk(); i = p.b('arma_'+s); return X[:, i], G[:, i][..., 1], G[:, i][..., 2]
# ================================================================================================= abrigo y delantal
SO = '/tmp/da/tela_abierta.so'
if not os.path.exists(SO) or os.path.getmtime(SO) < os.path.getmtime(AQ+'/tela_abierta.c'): subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-shared', '-fPIC', AQ+'/tela_abierta.c', '-o', SO, '-lm'], check=True)
tela = ctypes.CDLL(SO).tela; SR = 3
def pano(c, pref, SC, lazo, gordo, g=(0, 0, -9.8), manos=True):
    from scipy.interpolate import CubicSpline
    NF = sum(1 for x in p.n if x.startswith(pref+'_') and x.endswith('_1')); NB = sum(1 for x in p.n if x.startswith(pref+'_0_')); J = np.array([[p.H[p.b(f'{pref}_{k}_{i+1}')] for i in range(NB)]+[p.T[p.b(f'{pref}_{k}_{NB}')]] for k in range(NF)]); nc = (NF-1)*SC+1; nr = NB*SR+1
    A = CubicSpline(np.arange(NF), J)(np.arange(nc)/SC); u = np.arange(nr)/SR; i = np.minimum(u.astype(int), NB-1); f = (u-i)[None, :, None]; rep = (A[:, i]*(1-f)+A[:, i+1]*f).transpose(1, 0, 2); n = len(c); vu = int(np.ceil(100/n))+1 if lazo else 1; m = 40; e = sua(np.linspace(0, 1, m)); a = p.quieto(m); z = Clip(p, np.repeat(c.L[:1], m, 0), np.repeat(c.h[:1], m, 0)); pre = a.funde(z, e); T = Clip(p, np.concatenate([a.L[:8], pre.L, z.L[:24]]+[c.L]*vu), np.concatenate([a.h[:8], pre.h, z.h[:24]]+[c.h]*vu)); N_ = len(T)
    if getattr(c, 'viaje', None) is not None: T.h[-n:, 1] += c.viaje
    G, X = T.fk(); hk = p.b('Hips'); B = G[:, hk]@p.R0[hk].T; anc = X[:, hk][:, None, None]+np.einsum('fij,rcj->frci', B, rep[:2]-p.H[hk]); caps = []
    def cap(a, b, ra, rb): caps.append(np.concatenate([X[:, p.b(a)], np.full((N_, 1), ra+gordo), X[:, p.b(b)], np.full((N_, 1), rb+gordo)], 1))
    pb = lambda q: X[:, hk]+np.einsum('fij,j->fi', B, V(q)-p.H[hk]); zt = J[0, 0, 2]; zj = p.H[p.b('LeftUpLeg')][2]
    for a, ra, b, rb in (((.06, -.03, zt), .125, (.07, -.03, zj-.03), .13), ((-.06, -.03, zt), .125, (-.07, -.03, zj-.03), .13), ((.08, .03, zt), .10, (.08, .035, zj-.05), .105), ((-.08, .03, zt), .10, (-.08, .035, zj-.05), .105)): caps.append(np.concatenate([pb(a), np.full((N_, 1), ra+gordo), pb(b), np.full((N_, 1), rb+gordo)], 1))
    for s in SG: cap(s+'UpLeg', s+'Leg', .118, .100); cap(s+'Leg', s+'Foot', .098, .080); cap(s+'Foot', s+'ToeBase', .060, .05)
    for s in SG if manos else (): cap(s+'ForeArm', s+'Hand', .050-gordo*.6, .044-gordo*.6); cap(s+'Hand', s+'HandMiddle1', .040-gordo*.6, .040-gordo*.6)
    for s in SG: k_, u_, f_ = (X[:, p.b(s+q)] for q in ('Leg', 'UpLeg', 'Foot')); d_ = (k_-(u_+f_)/2); L_ = np.linalg.norm(d_, axis=1, keepdims=True); o_ = k_+d_/np.maximum(L_, 1e-3)*np.clip(L_*.35, 0, .035); caps.append(np.concatenate([o_*.8+u_*.2, np.full((N_, 1), .112+gordo), o_*.8+f_*.2, np.full((N_, 1), .100+gordo)], 1))
    cp = np.stack(caps, 1); q = lambda x: np.ascontiguousarray(x, np.float32); sal = np.zeros((N_, nr, nc, 3), np.float32); F = ctypes.POINTER(ctypes.c_float); a_, c_, r_, g_ = q(anc), q(cp), q(rep), q(g); ptr = lambda x: x.ctypes.data_as(F); tela(N_, nr, nc, cp.shape[1], ptr(a_), ptr(c_), ptr(r_), ptr(g_), ctypes.c_float(.02), 1, 0, ptr(sal), 1); Y = sal[-n:].astype(float)
    if lazo: w = min(10, n//2); k = np.linspace(0, 1, w+1)[1:, None, None, None]; Y[-w:] = Y[-w:]*(1-k)+sal[-n-w:-n]*k; ex = np.concatenate([Y[-1:], Y, Y[:1]])
    else: ex = np.concatenate([Y[:1], Y, Y[-1:]])
    k = .10 if n < 30 else .2; Y = ex[:-2]*k+ex[1:-1]*(1-2*k)+ex[2:]*k; marco = lambda d, t: (lambda d, t: np.stack([d, t, np.cross(d, t)], -1))(N(d), N(t-N(d)*(t*N(d)).sum(-1, keepdims=True))); vj = getattr(c, 'viaje', None); G, X = c.fk(); Bh = G[:, hk]@p.R0[hk].T
    if vj is not None: Y[..., 1] -= vj[:, None, None]
    for k in range(NF):
        j = k*SC; j0, j1 = max(j-1, 0), min(j+1, nc-1); X0 = X[:, hk]+np.einsum('fij,j->fi', Bh, J[k, 0]-p.H[hk]); Bp = Bh
        for b in range(NB): l0, l1 = b*SR, (b+1)*SR; tg = lambda Z: (Z[..., l0:l1+1, j1, :]-Z[..., l0:l1+1, j0, :]).mean(-2); d0 = J[k, b+1]-J[k, b]; i = p.b(f'{pref}_{k}_{b+1}'); M0 = marco(d0[None], tg(rep)[None])[0]; d = Y[:, l1, j]-X0; Bn = marco(d, tg(Y))@M0.T; c.L[:, i] = p.R0[i].T@np.swapaxes(Bp, 1, 2)@Bn@p.R0[i]; X0 = X0+N(d)*np.linalg.norm(d0); Bp = Bn
    return c
def cuero(c, lazo):
    """el delantal es cuero: cuelga de la cintura, se apoya en los muslos y cae por delante de la rodilla (cada tira, tres tramos que giran
    hacia delante lo justo para no tocar las piernas); nunca se vuelve del revés"""
    from scipy.ndimage import gaussian_filter1d, maximum_filter1d
    NF, NB = 5, 3; J = np.array([[p.H[p.b(f'delan_{k}_{i+1}')] for i in range(NB)]+[p.T[p.b(f'delan_{k}_{NB}')]] for k in range(NF)]); n = len(c); md = 'wrap' if lazo else 'nearest'; hk = p.b('Hips'); G, X = c.fk(); B = G[:, hk]@p.R0[hk].T; ad = N((B@V([0, -1., 0]))*[1, 1, 0]); caps = []
    for s in SG:
        for a, b, ra, rb in (('UpLeg', 'Leg', .070, .094), ('Leg', 'Foot', .092, .078)): caps.append((X[:, p.b(s+a)], X[:, p.b(s+b)], ra, rb))
    def libre(q):                                                              # q: (n, m, 3) → distancia al borde de las piernas
        r = np.full(q.shape[:2], 9.)
        for a, b, ra, rb in caps: e = (b-a)[:, None]; t = np.clip(((q-a[:, None])*e).sum(-1)/(e*e).sum(-1), 0, 1); r = np.minimum(r, np.linalg.norm(q-a[:, None]-t[..., None]*e, axis=-1)-(ra+(rb-ra)*t))
        return r
    TH = np.radians(np.arange(-6, 108, 3.)); ba = np.array([X[:, hk]+(B@(J[k, 0]-p.H[hk])) for k in range(NF)]); lon = np.linalg.norm(np.diff(J, axis=1), axis=2); r0 = np.arctan2(-(J[:, 1:, 1]-J[:, :-1, 1]), -(J[:, 1:, 2]-J[:, :-1, 2])); A = np.zeros((NF, NB, n)); dr = lambda t: np.sin(t)[..., None]*ad+np.cos(t)[..., None]*V([0, 0, -1.])
    for vuelta in range(2):
        for k in range(NF):
            q = ba[k].copy()
            for i in range(NB):
                if vuelta == 0:
                    m = len(TH); u = np.array([.35, .7, 1.]); D = np.sin(TH)[None, :, None]*ad[:, None]+np.cos(TH)[None, :, None]*V([0, 0, -1.]); Q = (q[:, None, None]+D[:, :, None]*u[None, None, :, None]*lon[k, i]).reshape(n, -1, 3); ok = (libre(Q).reshape(n, m, 3) > (.004 if 0 < k < NF-1 else -.035)).all(-1); ok[:, -1] = True; th = TH[ok.argmax(1)]; th = np.maximum(th, r0[k, i]*.5 if i == 0 else np.minimum(A[k, i-1], .0)); A[k, i] = th
                q = q+dr(A[k, i])*lon[k, i]
        if vuelta == 0:
            A = np.stack([np.maximum(A[k], (.8 if 0 < k < NF-1 else .4)*np.maximum(A[max(k-1, 0)], A[min(k+1, NF-1)])) for k in range(NF)]); A = maximum_filter1d(A, 3, axis=2, mode=md); A = gaussian_filter1d(A, 1.6, axis=2, mode=md)
            ret = A.copy()                                                         # al caer tarda un poco más que al subir
            for f in range(1, 2*n if lazo else n): g = f % n; ret[:, :, g] = np.maximum(A[:, :, g], ret[:, :, (g-1) % n]-math.radians(9))
            A = gaussian_filter1d(ret, 1.2, axis=2, mode=md)
    Y = np.zeros((n, NB+1, NF, 3))
    for k in range(NF):
        Y[:, 0, k] = ba[k]
        for i in range(NB): Y[:, i+1, k] = Y[:, i, k]+dr(A[k, i])*lon[k, i]
    marco = lambda d, t: (lambda d, t: np.stack([d, t, np.cross(d, t)], -1))(N(d), N(t-N(d)*(t*N(d)).sum(-1, keepdims=True)))
    for k in range(NF):
        j0, j1 = max(k-1, 0), min(k+1, NF-1); Bp = B
        for i in range(NB): h = p.b(f'delan_{k}_{i+1}'); t0 = (J[j1, i:i+2]-J[j0, i:i+2]).mean(0); t1 = (Y[:, i:i+2, j1]-Y[:, i:i+2, j0]).mean(1); M0 = marco((J[k, i+1]-J[k, i])[None], t0[None])[0]; Bn = marco(Y[:, i+1, k]-Y[:, i, k], t1)@M0.T; c.L[:, h] = p.R0[h].T@np.swapaxes(Bp, 1, 2)@Bn@p.R0[h]; Bp = Bn
    return c
def ropa(c, lazo, manos=True): cuero(c, lazo); return pano(c, 'falda', 3, lazo, .028, manos=manos)
# ================================================================================================= de pie
def postura(n, dx=.02, dy=(.06, -.07)):
    """plantado: los pies separados, el peso en una pierna, la cabeza algo hundida entre los hombros"""
    c = p.quieto(n); c.gira('Hips', 'x', 2); c.gira('Spine', 'x', 3); c.gira('Spine1', 'x', 5); c.gira('Spine2', 'x', 6); c.h[:, 2] -= .022
    for s, y in zip(SG, dy): c.ik(s, 'pie', V([PIE[s][0]+SG[s]*dx, PIE[s][1]+y, ZP]), 1., polo=V([SG[s]*.45, -1., 0])); c.gira(s+'Foot', [0, 0, 1.], SG[s]*8)
    return c
def brazo(c, s, lado, ade, dob=.09, giro=(-.75, .35, 0), atras=-.10):
    """brazo que cuelga pesado: lado y adelante, en metros, de la mano respecto al hombro"""
    G, X = c.fk(); H_ = X[:, p.b(s+'Arm')]; n = len(c); L = np.linalg.norm(p.H[p.b(s+'ForeArm')]-p.H[p.b(s+'Arm')])+np.linalg.norm(p.H[p.b(s+'Hand')]-p.H[p.b(s+'ForeArm')]); z = SG[s]; q = np.stack(np.broadcast_arrays(z*np.asarray(lado, float), np.asarray(ade, float), -np.sqrt(np.maximum(.05, (L*(1-dob*.35))**2-np.asarray(lado, float)**2-np.asarray(ade, float)**2))), -1); q = np.broadcast_to(q, (n, 3))
    c.ik(s, 'mano', H_+q, 1., polo=[z*.25, 1., 0]); c.mano(s, q*V([.6, 1, 1])+V([0, atras, 0]), V(giro)*[z, 1, 1], desv=(-10, 30)); return c
def quieto():
    """respira hondo; ladea la cabeza como un perro que oye algo; aprieta el mango"""
    n = 210; t = np.arange(n)/30.; c = postura(n); w = onda(n, 1, .7); c.h[:, 0] += .018*w; c.gira('Spine', 'y', w*1.0); respira(c, 3); l = C(n, (0, 0.), (2.4, 0.), (2.75, 1.), (4.5, 1.), (5.0, 0.), (7., 0.)); gi = C(n, (0, 0.), (2.3, 0.), (2.6, -24.), (4.4, -20.), (5.3, 10.), (6.3, 0.), (7., 0.))
    c.gira('Spine2', 'z', gi*.18); cabeza(c, 11-l*3+onda(n, 3, 1)*.8, l*17+w*1.5, gi, .96)
    for s in SG: c.ik(s, 'pie', V([PIE[s][0]+SG[s]*.02, PIE[s][1]+(.06 if s == 'Left' else -.07), ZP]), 1., polo=V([SG[s]*.45, -1., 0]))
    brazo(c, 'Left', .205+.008*w, -.03+onda(n, 3, .4)*.004, dob=.05); brazo(c, 'Right', .215+.006*w, -.05+onda(n, 3, .2)*.004, dob=.05, giro=(-.95, .05, 0), atras=.30); suelta(c, 'Left', .38); return coge(c, 'Right', MANGO)
def calma_brazo(c, s, k):
    """el brazo se mueve k veces lo suyo alrededor de su postura media (el que lleva peso se balancea menos)"""
    for q in ('Arm', 'ForeArm'): i = p.b(s+q); m = ort(c.L[:, i].mean(0)[None]); c.L[:, i] = mezcla(np.repeat(m, len(c), 0), c.L[:, i], np.full(len(c), k))
    return c
def sin_vaiven(c, cad=.65, tro=.45):
    """menos balanceo de lado a lado: cad y tro = cuánto queda del de la cadera y del ladeo del tronco"""
    c.h[:, 0] = c.h[:, 0].mean()+(c.h[:, 0]-c.h[:, 0].mean())*cad
    for _ in range(2): G, X = c.fk(); t = N(X[:, p.b('Neck')]-X[:, p.b('Hips')]); a = np.degrees(np.arcsin(t[:, 0])); c.gira('Spine', [0, -1., 0], a*(1-tro**.5))
    return c
def anda(arma=True):
    """un hombre que camina despacio, sin actuar (CMU 07_04, «slow walk»): el tronco quieto, los brazos sueltos junto al cuerpo"""
    c = recto('07_04', 1, 118, .95); c = dos_pasos(c, 15, 24); c.lazo = True; n = len(c); estira_codo(c, .45); sin_vaiven(c); [c.gira(q+'Arm', 'y', -SG[q]*3) for q in SG]; botas(c); suelo(c); alarga(c, 1.08); suelo(c); zancada(c); pisa(c); c.gira('Spine1', 'x', 2); c.gira('Spine2', 'x', 3); cabeza(c, 8, 0, 0, .7); suelta(c, 'Left', .40)
    if arma: calma_brazo(c, 'Right', .55); mano_baja(c); coge(c, 'Right', MANGO)
    return c
def corre(arma=True):
    """trote pesado de hombre grande, echado hacia delante (CMU 16_35)"""
    c = recto('16_35', 3, 41, .94); c = dos_pasos(c, 9, 15, 4); estira_codo(c, .25); c.lazo = True; n = len(c); c.gira('Spine', 'x', 7); c.gira('Spine1', 'x', 6); c.gira('Spine2', 'x', 4); suelo(c, 0., False); alarga(c, 1.25); botas(c); suelo(c, 0., False); zancada(c); planta(c, .035, 2)
    for s in SG: c.gira(s+'Arm', 'y', SG[s]*-10)
    cabeza(c, 8, onda(n, 1, .4)*2, 0, .8); suelta(c, 'Left', .62); coge(c, 'Right', MANGO); return c
def cae_arma(c, s='Right', g=30):
    """el mango cruza el puño en diagonal, como se lleva un arma que cuelga: la punta cae hacia el suelo"""
    P, E, F = donde(c, s); return c.gira('arma_'+s, np.cross(E, F), g)
def botas(c, k=.25):
    """botas de suela dura: la punta casi no se dobla"""
    for s in SG: i = p.b(s+'ToeBase'); c.L[:, i] = mezcla(np.broadcast_to(np.eye(3), (len(c), 3, 3)).copy(), c.L[:, i], np.full(len(c), k))
    return c
def mano_baja(c, s='Right', fuera=.45):
    """el arma, hacia delante y hacia abajo, como cuelga de verdad de un brazo suelto (y no metida en el abrigo)"""
    G, X = c.fk(); i = p.b('Spine2'); B = G[:, i]@p.R0[i].T; f = N(B@V([0, -1., 0])*[1, 1, 0]); l = np.stack([-f[:, 1], f[:, 0], 0*f[:, 0]], 1); z = SG[s]; c.mano(s, -f*.50+V([0, 0, -.87]), -z*l*.90+f*fuera, desv=(-10, 30)); return cae_arma(c, s)
def busca(): c = mx('buscar', 1.); estira_codo(c, .7); c = cierra(c, 6); respira(c, 3, .8); suelo(c); mano_baja(c); suelta(c, 'Left', .4); return coge(c, 'Right', MANGO)
def golpe(): c = mx('golpe_1mano', 1.); suelo(c); suelta(c, 'Left', .45); return coge(c, 'Right', MANGO)
MANGO2 = -.25
def golpe_2():
    """las dos manos en el mango: por encima de la cabeza y abajo con todo el peso"""
    c = mx('golpe_2manos', 1.); suelo(c); n = len(c); coge(c, 'Right', MANGO); coge(c, 'Left', MANGO); G, X = c.fk(); i = p.b('Spine2'); B = G[:, i]@p.R0[i].T; H = X[:, p.b('Head')]; P, E, F = donde(c, 'Right')
    # los brazos, a mano (en la captura el izquierdo le cruzaba la cara): el hacha sube por encima del hombro y baja por delante, por el centro
    K = ((6, (-.22, -.48, -.38), (-.86, -.05, .50)), (11, (-.24, -.30, -.06), (-.45, .75, .48)), (15, (-.10, -.20, .25), (-.22, .90, .34)), (16.5, (-.10, -.26, .25), (-.2, .70, .68)), (18, (-.09, -.46, .12), (-.2, -.35, .90)), (20, (-.06, -.58, -.15), (-.15, -.95, .30)), (22, (-.03, -.55, -.24), (-.20, -.94, -.25)), (25, (.0, -.55, -.23), (-.25, -.92, -.28)), (28, (.0, -.55, -.26), (-.50, -.75, .20)), (33, (.0, -.53, -.34), (-.52, -.30, .65)))
    l = lambda v, f: np.einsum('ji,j->i', B[f], v[f]); q = C(n, (0, l(P-H, 0)), *[(k[0]/30, V(k[1])) for k in K], ((n-1)/30, l(P-H, n-1))); e = N(C(n, (0, l(E, 0)), *[(k[0]/30, V(k[2])) for k in K], ((n-1)/30, l(E, n-1))))
    P, E = H+np.einsum('fij,fj->fi', B, q), np.einsum('fij,fj->fi', B, e)
    k = np.einsum('fij,fj->fi', B, C(n, (0, V([.5, -.6, -.4])), (.37, V([-.2, -.7, .6])), (.5, V([.0, -.4, .9])), (.6, V([0, -1., .3])), (.72, V([0, -.35, -1.])), (.95, V([.1, -.5, -.9])), (1.25, V([.5, -.6, -.4])))); k = N(k-E*(k*E).sum(1, keepdims=True)); W = np.stack([np.cross(E, k), E, k], -1); asa = lambda y: ((0, y, 0), (0, 1., 0), (0, 0, 1.))
    return dos_manos(c, P, W, {'Right': asa(0.), 'Left': asa(MANGO2)}, {'Right': np.einsum('fij,j->fi', B, V([-.8, .1, -.7])), 'Left': np.einsum('fij,j->fi', B, V([.8, .1, -.7]))}, libre=(.07, .5, .9, .9))
def dolor(): c = mx('golpeado1', 1.1); suelo(c); suelta(c, 'Left', .6); return coge(c, 'Right', MANGO)
# ================================================================================================= motosierra
# medidas del modelo (armas.py deja el origen en el asa de atrás, +Z a lo largo de la espada, −Y hacia abajo): el asa de delante
SI_D = V([.247, .207]); SI_L = .06; SI_R = (.0125, .0125)          # (a lo largo de la espada, hacia arriba), hacia su izquierda y radios de las dos asas
def sierra(c, pos, d, arriba=(0, -.30, .95), tiembla=1., lazo=True):
    """coge la motosierra: pos = mano derecha, d = hacia dónde apunta la espada; la izquierda, en el asa de delante. Las muñecas van rectas:
    el puño gira alrededor del asa lo que pida el antebrazo, y la sierra mantiene su postura (hueso arma_Right)"""
    n = len(c); t = np.arange(n); tb = np.stack([np.sin(t*2.6), np.sin(t*2.1+1), np.sin(t*2.9+2)], 1)*.0022*np.asarray(tiembla, float).reshape(-1, 1); d = N(np.broadcast_to(d, (n, 3))+tb*2); u = np.broadcast_to(V(arriba, float), (n, 3)); u = N(u-d*(u*d).sum(1, keepdims=True)); iz = np.cross(u, d); pos = np.broadcast_to(pos, (n, 3))+tb
    W = np.stack([np.cross(d, -u), d, -u], -1); coge(c, 'Right', SI_R[0]); coge(c, 'Left', SI_R[1])
    return dos_manos(c, pos, W, {'Right': ((0, 0, 0), (0, 1., 0), (0, 0, 1.)), 'Left': ((SI_L, SI_D[0], -SI_D[1]), (-1., 0, 0), (0, 1., .35))}, {'Right': V([-.55, .7, -.8]), 'Left': V([.45, .25, -1.])}, unida=False, lazo=lazo, libre=(.05, .22, .8, .7))
def dos_manos(c, P, W, asas, polos, unida=True, lazo=False, tope=32, libre=(.05, .30, .7, .8)):
    """las dos manos en un arma, sin muñecas rotas ni tirones. P, W: por dónde se quiere el centro del puño derecho y el arma (columnas); asas: por
    mano, (punto, eje, nudillos) en el marco del arma; polos: hacia dónde los codos. Busca, para todos los fotogramas a la vez, lo que menos cambie
    el arma (sitio y giro), cuánto gira cada puño en su asa y por dónde va cada codo. unida = el arma gira con la mano derecha"""
    from scipy.optimize import least_squares; from scipy.sparse import lil_matrix
    n = len(c); G, X = c.fk(); W = np.asarray(W, float); D = {}
    for s in ('Right', 'Left'):
        o, ax, lar = fr_arma(s); lar = N(lar-ax*(lar@ax)); h, fa, ar = p.b(s+'Hand'), p.b(s+'ForeArm'), p.b(s+'Arm'); pt, e, k = (V(q, float) for q in asas[s]); e = N(e); k = N(k-e*(k@e)); D[s] = dict(o=o, A=np.stack([ax, lar, np.cross(ax, lar)], -1), e0=N(p.H[h]-p.H[fa]), pt=pt, B=np.stack([e, k, np.cross(e, k)], -1), S=X[:, ar], l1=np.linalg.norm(p.H[fa]-p.H[ar]), l2=np.linalg.norm(p.H[h]-p.H[fa]), po=np.broadcast_to(polos[s], (n, 3)))
    def giro(v): a = np.linalg.norm(v, axis=1); return rot(np.where(a[:, None] > 1e-9, v, [1., 0, 0]), a)
    def calcula(x):
        x = x.reshape(n, 10); P2 = P+x[:, :3]; W2 = giro(x[:, 3:6])@W; r = {}
        for i, s in enumerate(('Right', 'Left')):
            d = D[s]; B = W2@d['B']; f = x[:, 6+i]; cf, sf = np.cos(f)[:, None], np.sin(f)[:, None]; B = np.stack([B[..., 0], B[..., 1]*cf+B[..., 2]*sf, B[..., 2]*cf-B[..., 1]*sf], -1); R = B@d['A'].T; ce = P2+np.einsum('fij,j->fi', W2, d['pt']); M_ = ce-np.einsum('fij,j->fi', R, d['o']); v = M_-d['S']; L = np.linalg.norm(v, axis=1); u = v/L[:, None]; Lc = np.clip(L, abs(d['l1']-d['l2'])+.01, (d['l1']+d['l2'])*.997); w = N(d['po']-u*(d['po']*u).sum(1, keepdims=True)); t = x[:, 8+i]; w = w*np.cos(t)[:, None]+np.cross(u, w)*np.sin(t)[:, None]; ca = np.clip((d['l1']**2+Lc**2-d['l2']**2)/(2*d['l1']*Lc), -1, 1); E = d['S']+u*(d['l1']*ca)[:, None]+w*(d['l1']*np.sqrt(1-ca*ca+1e-9))[:, None]; fo = N(M_-E); m = np.einsum('fij,j->fi', R, d['e0']); r[s] = (ce, R, M_, E, L, np.degrees(np.arctan2(np.linalg.norm(np.cross(fo, m), axis=1), (fo*m).sum(1))))
        return P2, W2, r
    esc = np.r_[np.full(3, libre[0]), np.full(3, libre[1]), .01 if unida else libre[2], libre[2], libre[3], libre[3]]
    def res(x):
        P2, W2, r = calcula(x); y = x.reshape(n, 10)/esc; o = [y*.35]
        d2 = (np.roll(y, -1, 0)-2*y+np.roll(y, 1, 0)) if lazo else np.concatenate([y[1:2]-y[:1], y[2:]-2*y[1:-1]+y[:-2], y[-1:]-y[-2:-1]]); o.append(d2*2.2)
        for s in ('Right', 'Left'): ce, R, M_, E, L, b = r[s]; LL = D[s]['l1']+D[s]['l2']; o.append(np.stack([np.maximum(0, b-tope)/6, np.maximum(0, L-.95*LL)/.01], 1))
        return np.concatenate([q.reshape(n, -1) for q in o], 1).ravel()
    m = len(res(np.zeros(n*10)))//n; sp = lil_matrix((n*m, n*10), dtype=int)
    for f in range(n):
        sp[f*m:(f+1)*m, f*10:(f+1)*10] = 1
        for g in ((f-1, f+1) if lazo or 0 < f < n-1 else (1, n-2)):
            for i in range(10): sp[f*m+10+i, (g % n)*10+i] = 1
    x = least_squares(res, np.zeros(n*10), jac_sparsity=sp, method='trf', x_scale=np.tile(esc, n), max_nfev=60, loss='linear').x; P2, W2, r = calcula(x); y = np.abs(x.reshape(n, 10)).max(0)
    for s in ('Right', 'Left'): ce, R, M_, E, L, b = r[s]; h = p.b(s+'Hand'); c.ik(s, 'mano', M_, 1., polo=E-(D[s]['S']+M_)/2, orienta=R@p.R0[h]); print(f'   dos manos {s}: muñeca máx {b.max():.0f}° · arma movida {y[:3].max()*100:.0f} cm, girada {np.degrees(y[3:6].max()):.0f}° · puño {np.degrees(y[6+(s == "Left")]):.0f}° · codo {np.degrees(y[8+(s == "Left")]):.0f}°')
    if not unida: c.pon(p.b('arma_Right'), W2)
    c.rehaz = (P2, W2, asas, unida, lazo); return c
def pecho(c, q):
    """un punto que va con el pecho (metros respecto a Spine2, en su marco)"""
    G, X = c.fk(); i = p.b('Spine2'); B = G[:, i]@p.R0[i].T; return X[:, i]+np.einsum('fij,...j->fi', B, V(q)), B
def sierra_quieto():
    n = 150; c = postura(n, .03, (-.10, .08)); w = onda(n, 1, .5); c.h[:, 0] += .012*w; respira(c, 2); c.gira('Spine1', 'z', 8); cabeza(c, 12+onda(n, 2, 1), 7+w*2, 0, .96)
    for s in SG: c.ik(s, 'pie', V([PIE[s][0]+SG[s]*.03, PIE[s][1]+(-.10 if s == 'Left' else .08), ZP]), 1., polo=V([SG[s]*.45, -1., 0]))
    P, B = pecho(c, (-.04, -.41, -.42)); return sierra(c, P, V([.04, -.99, .10])+w[:, None]*V([.03, 0, .02]))
def con_sierra(c, av=(-.04, -.41, -.41), d=(.04, -.98, .16)):
    P, B = pecho(c, av); D = np.einsum('fij,j->fi', mezcla(B, np.broadcast_to(np.eye(3), B.shape), np.full(len(c), .6)), V(d)); return sierra(c, P, D)
def sierra_anda(): c = anda(False); return con_sierra(c)
def sierra_corre(): c = corre(False); return con_sierra(c, (-.04, -.40, -.36), (.04, -.94, .34))
def sierra_corta():
    """la levanta hacia un lado y barre de derecha a izquierda; al final empuja la espada hacia delante"""
    n = 66; t = np.arange(n)/30.; c = postura(n, .05, (-.20, .14)); g = C(n, (0, 6.), (.50, -34.), (.62, -36.), (.95, 34.), (1.15, 38.), (1.45, 10.), (2.2, 6.)); a = C(n, (0, 0.), (.5, -5.), (.95, 15.), (1.45, 19.), (1.75, 14.), (2.2, 0.)); c.h[:, 1] += C(n, (0, 0.), (.5, .05), (1.0, -.13), (1.45, -.20), (1.8, -.15), (2.2, 0.)); c.h[:, 2] -= C(n, (0, 0.), (.5, .0), (1.0, .07), (1.45, .08), (2.2, 0.))
    c.gira('Hips', [0, 0, 1.], g*.25)
    for h, k in (('Spine', .2), ('Spine1', .3), ('Spine2', .3)): c.gira(h, [0, 0, 1.], g*k); c.gira(h, 'x', a*k)
    cabeza(c, 14, C(n, (0, 5.), (.5, 12.), (1., -8.), (2.2, 5.)), g*.12, .95)
    for s in SG: c.ik(s, 'pie', V([PIE[s][0]+SG[s]*.05, PIE[s][1]+(-.20 if s == 'Left' else .14), ZP]), 1., polo=V([SG[s]*.45, -1., 0]))
    q = C(n, (0, V([-.04, -.41, -.42])), (.5, V([-.14, -.42, -.28])), (.62, V([-.14, -.42, -.27])), (.95, V([-.05, -.38, -.30])), (1.45, V([-.05, -.42, -.30])), (2.2, V([-.04, -.41, -.42]))); d = C(n, (0, V([.04, -.99, .10])), (.5, V([-.30, -.80, .50])), (.62, V([-.34, -.80, .48])), (.95, V([.40, -.90, -.02])), (1.45, V([.10, -.99, -.05])), (2.2, V([.04, -.99, .10])))
    G, X = c.fk(); i = p.b('Spine2'); B = G[:, i]@p.R0[i].T; P = X[:, i]+np.einsum('fij,fj->fi', B, q); return sierra(c, P, N(d)@np.eye(3), lazo=False, tiembla=C(n, (0, 1.), (.6, 1.), (.9, 3.), (1.5, 3.), (2.2, 1.)))
def natural(c, nom):
    """balanceo de cadera y tronco y apertura de los brazos (una persona: cadera 1-3 cm, tronco 2-7°, brazos 3-12°)"""
    G, X = c.fk(); h = X[:, p.b('Hips')][:, 0]; t = N(X[:, p.b('Neck')]-X[:, p.b('Hips')]); r = [np.ptp(h)*100, np.ptp(np.degrees(np.arcsin(t[:, 0])))]
    for s in SG: a = N(X[:, p.b(s+'ForeArm')]-X[:, p.b(s+'Arm')]); w = N(X[:, p.b(s+'Hand')]-X[:, p.b(s+'ForeArm')]); r += [np.degrees(np.arcsin(a[:, 0]*SG[s])).mean(), np.ptp(np.degrees(np.arctan2(-a[:, 1], -a[:, 2]))), np.degrees(np.arcsin(w[:, 0]*SG[s])).mean(), np.degrees(np.arccos(np.clip((a*w).sum(1), -1, 1))).mean()]
    print('NATURAL %s cadera %.1f cm · tronco %.1f° · izq abre %.0f° vaivén %.0f° antebrazo %.0f° codo %.0f° · der abre %.0f° vaivén %.0f° antebrazo %.0f° codo %.0f°' % (nom, *r), flush=True)
def munecas(c, nom):
    """grados que dobla cada muñeca (una persona: hasta 60-70, y cómoda por debajo de 35)"""
    G, X = c.fk(); r = []
    for s in SG: f, h = p.b(s+'ForeArm'), p.b(s+'Hand'); D = np.swapaxes(G[:, f]@p.R0[f].T, 1, 2)@(G[:, h]@p.R0[h].T); e = N(p.H[h]-p.H[f]); r.append(np.degrees(np.arccos(np.clip((D@e)@e, -1, 1))))
    print(f'MUÑECAS {nom:12s} izq media {r[0].mean():.0f}° máx {r[0].max():.0f}° · der media {r[1].mean():.0f}° máx {r[1].max():.0f}°', flush=True)
def arma_libre(c, nom):
    """cuánto se mete el arma (hacha o machete, 62 cm desde el puño) en la ropa y las piernas"""
    P, E, F = donde(c, 'Right'); G, X = c.fk(); ob = np.flatnonzero(CU.es('abrigo', 'delantal', 'pernera'))[::2]; r = []
    for f in range(0, len(c), 2): H = lonchas(CU.pon(c, f, G, X, ob)); r.append(max(-fuera_de(H, P[f]+E[f]*u)[0] for u in (.1, .22, .34, .46, .58)))
    r = np.array(r); print(f'ARMA {nom:10s} se mete {max(r.max(), 0)*100:.1f} cm · en el {(r > .015).mean()*100:.0f}% de los fotogramas (peor, el {int(r.argmax())*2})', flush=True)
TODAS = {'quieto': (quieto, 1), 'anda': (anda, 1), 'corre': (corre, 1), 'busca': (busca, 1), 'golpe': (golpe, 0), 'golpe_2': (golpe_2, 0), 'dolor': (dolor, 0), 'sierra_quieto': (sierra_quieto, 1), 'sierra_anda': (sierra_anda, 1), 'sierra_corre': (sierra_corre, 1), 'sierra_corta': (sierra_corta, 0)}
GRUESO = {'anda': .78}                                                      # la manga cede contra el costado al caminar
DOS_MANOS = ('golpe_2', 'sierra_quieto', 'sierra_anda', 'sierra_corre', 'sierra_corta')
def hace(k):
    """la animación entera, tal como se exporta"""
    f, lz = TODAS[k]; c = f(); botas(c, 1. if k in ('anda', 'corre', 'sierra_anda', 'sierra_corre') else .25); c.lazo = bool(lz); tobillo(c, 17 if k in ('anda', 'sierra_anda') else 26); punta(c) if getattr(c, 'vel', 0.) else None; v = getattr(c, 'vel', 0.); separa(c, solo_codo=k in DOS_MANOS, grueso=GRUESO.get(k, 1.)); recoge(c); rh = getattr(c, 'rehaz', None); c = ropa(c, bool(lz), False); c.rehaz = rh; c.lazo = bool(lz); separa(c, solo_codo=k in DOS_MANOS, vueltas=2, grueso=GRUESO.get(k, 1.)); recoge(c); c.vel = v; c.medios(); return c
if __name__ == '__main__':
    from visor import Cuerpo; CU = Cuerpo(p, sys.argv[1].replace('.blend', '_tiras.npz'), '/tmp/dg/tx')
    solo = [a[5:].split(',') for a in sys.argv if a.startswith('solo=')]; solo = solo[0] if solo else list(TODAS)
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    for k in solo:
        c = hace(k); v = c.vel; CU.mide(c, k); natural(c, k) if v else None; munecas(c, k); None if k in DOS_MANOS else arma_libre(c, k); ac = p.escribe(k, c); print('ANIM', k, len(c), 'fotogramas', f'{v:.2f} m/s', flush=True)
    bpy.context.scene.render.fps = 30; bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2]); print('ANIMAR OK')
