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
    # tumbado o sentado en el suelo, «colgar» no significa nada: el cuero va pegado a los muslos
    w = sua((.72-B[:, 2, 2])/.42)
    if getattr(c, 'tumba', False): w = np.maximum(w, sua((.80-X[:, hk, 2])/.25))
    if w.max() > .01:
        fl = []
        for s in SG: d = N(np.einsum('fji,fj->fi', B, X[:, p.b(s+'Leg')]-X[:, p.b(s+'UpLeg')])); e = N(p.H[p.b(s+'Leg')]-p.H[p.b(s+'UpLeg')]); fl.append(np.arctan2(-d[:, 1], -d[:, 2])-np.arctan2(-e[1], -e[2]))
        fl = gaussian_filter1d(np.clip(np.array(fl), -.1, 1.9), 1.5, axis=1, mode=md)
        for k in range(NF):
            q = float(sua((J[k, 0, 0]+.12)/.24)); f = np.maximum(fl[0]*q+fl[1]*(1-q), .75*fl.max(0)); h = [p.b(f'delan_{k}_{i+1}') for i in range(NB)]
            for i, g in enumerate((f+.05, -f*.10, -f*.12)): T = p.R0[h[i]].T@rot([1., 0, 0], -g)@p.R0[h[i]]; c.L[:, h[i]] = mezcla(c.L[:, h[i]], T, w)
    return c
def ropa(c, lazo, manos=True):
    cuero(c, lazo); vu = getattr(c, 'vuelta', None)
    if vu is None: return pano(c, 'falda', 3, lazo, .028, manos=manos)
    # al levantarse, el abrigo se quedaba enganchado: el final se calcula desde el final hacia atrás y se funde
    r = Clip(p, c.L[::-1].copy(), c.h[::-1].copy()); pano(r, 'falda', 3, False, .028, manos=manos); pano(c, 'falda', 3, lazo, .028, manos=manos); L2 = r.L[::-1]; k = sua((np.arange(len(c))/30.-vu[0])/(vu[1]-vu[0])); ii = [i for i, q in enumerate(p.n) if q.startswith('falda_')]; c.L[:, ii] = mezcla(c.L[:, ii], L2[:, ii], np.repeat(k[:, None], len(ii), 1)); return c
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
# ================================================================================================= cazar: descubrir, escuchar, puertas, escaleras, atrapar
pil = lambda l: np.stack(np.broadcast_arrays(*[np.asarray(x, float) for x in l]), 1)
def temblor(n, a=1., sem=0): t = np.arange(n)/30.; return a*(np.sin(t*TAU*1.3+sem)*.5+np.sin(t*TAU*2.9+sem*2.1)*.3+np.sin(t*TAU*7.7+sem)*.12)
def cuerpo(c, cad=0., esp=(0., 0., 0.), gi=0., la=0.):
    """inclina, gira y ladea repartido por la espalda (grados): cad = cadera hacia delante, esp = cada tramo, gi = hacia su izquierda, la = ladeo"""
    c.gira('Hips', 'x', cad); c.gira('Hips', [0, 0, 1.], np.asarray(gi)*.35)
    for q, e, r in zip(('Spine', 'Spine1', 'Spine2'), esp, (.2, .25, .2)): c.gira(q, 'x', e); c.gira(q, [0, 0, 1.], np.asarray(gi)*r); c.gira(q, 'y', np.asarray(la)*r*1.5)
    return c
def pie_a(c, s, x=0., y=0., z=0., punta_=0., polo=None, gi=8.):
    """tobillo respecto a su sitio de pie; punta_ = grados que baja la punta (negativo: la levanta)"""
    n = len(c); q = pil([PIE[s][0]+SG[s]*np.broadcast_to(x, n), PIE[s][1]+np.broadcast_to(y, n), ZP+np.broadcast_to(z, n)+.19*np.sin(np.radians(np.maximum(np.broadcast_to(np.asarray(punta_, float), (n,)), 0)))]); R = rot([0, 0, 1.], np.radians(np.full(n, SG[s]*gi)))@rot([1., 0, 0], np.radians(np.broadcast_to(np.asarray(punta_, float), (n,)))); c.ik(s, 'pie', q, 1., polo=V([SG[s]*.35, -1., .1]) if polo is None else polo, orienta=R@p.R0[p.b(s+'Foot')]); return c
def dirs(c, s):
    """hacia dónde van los dedos y la palma, y el codo, tal como están"""
    G, X = c.fk(); q = lambda k: X[:, p.b(s+'Hand'+k)]; l = N(q('Middle1')-q('')); a = N(q('Pinky1')-q('Index1')); return q(''), l, N(np.cross(l, a))*-SG[s], X[:, p.b(s+'ForeArm')]-(X[:, p.b(s+'Arm')]+q(''))/2
def lleva(c, s, k, pos, dedos, palma, polo, arco=(0, 0, 0)):
    """lleva la mano de donde está a pos según k (0-1), con un arco por el camino"""
    n = len(c); k = np.broadcast_to(np.asarray(k, float), (n,)); K = k[:, None]; h, l, a, e = dirs(c, s); q = h*(1-K)+np.broadcast_to(pos, (n, 3))*K+np.sin(np.clip(k, 0, 1)*np.pi)[:, None]*V(arco, float); polo = N(np.broadcast_to(V(polo, float), (n, 3)))*.16
    c.ik(s, 'mano', q, 1., polo=e*(1-K)+polo*K); c.mano(s, N(l*(1-K)+N(np.broadcast_to(V(dedos, float), (n, 3)))*K), N(a*(1-K)+N(np.broadcast_to(V(palma, float), (n, 3)))*K), flex=(-75, 60), desv=(-25, 35)); return c
def empuna(c, k, pos, eje, polo):
    """lo mismo con el arma: centro del puño derecho en pos y el mango hacia eje"""
    n = len(c); k = np.broadcast_to(np.asarray(k, float), (n,)); K = k[:, None]; P, E, F = donde(c, 'Right'); e = dirs(c, 'Right')[3]; q = P*(1-K)+np.broadcast_to(pos, (n, 3))*K; ej = N(E*(1-K)+N(np.broadcast_to(V(eje, float), (n, 3)))*K); return agarra(c, 'Right', q, ej, None, polo=e*(1-K)+N(np.broadcast_to(V(polo, float), (n, 3)))*.16*K, suave=1.5, dia=24)
def alza(k, a, b):
    """hacia dónde va el mango al subir el arma: primero hacia arriba por delante y al final hacia b (pasa sin partir la muñeca)"""
    u = sua((np.clip(k, 0, 1)-.35)/.65)[:, None]; return N(V(a, float)*(1-u)+V(b, float)*u)
def cuelgan(c, izq=True, der=True, w=0.):
    if izq: brazo(c, 'Left', .205, -.03+w*.004, dob=.06); suelta(c, 'Left', .38)
    if der: brazo(c, 'Right', .215, -.05+w*.004, dob=.05, giro=(-.95, .05, 0), atras=.30); empuna(c, 1., V([-.355, .05, .90])+pil([0*np.arange(len(c)), 0*np.arange(len(c)), c.h[:, 2]-p.H[p.b('Hips')][2]+.02]), (-.32, -.86, -.38), (-.5, .9, .1))
    return c
_ALZ = {}
def alza_arma(c, k, fr=7.):
    """sube el arma con el gesto de la captura del golpe (fotograma fr: la mano junto a la cabeza y el arma derecha), del hombro a la muñeca"""
    if 'L' not in _ALZ: _ALZ['L'] = golpe().L
    L = _ALZ['L']; i = int(fr); u = fr-i; k = np.clip(np.broadcast_to(np.asarray(k, float), (len(c),)), 0, 1)
    for q in ('RightShoulder', 'RightArm', 'RightForeArm', 'RightHand', 'arma_Right'): j = p.b(q); m = mezcla(L[i:i+1, j], L[i+1:i+2, j], np.array([u])); c.L[:, j] = mezcla(c.L[:, j], np.repeat(m, len(c), 0), k)
    return c
def limita(c, s, tope=36., liso=1.6):
    """la muñeca no dobla más de tope: lo que sobra lo pone el arma, que es libre; y sin tirones"""
    from scipy.ndimage import gaussian_filter1d as gf
    f, h = p.b(s+'ForeArm'), p.b(s+'Hand'); e = N(p.H[h]-p.H[f]); G, X = c.fk(); Df = G[:, f]@p.R0[f].T; Dh = G[:, h]@p.R0[h].T; a, b = Df@e, Dh@e; g = np.degrees(np.arccos(np.clip((a*b).sum(1), -1, 1))); w = np.clip((g-tope)/np.maximum(g, 1e-3), 0, 1); eje = np.cross(b, a); G2 = rot(np.where(np.linalg.norm(eje, axis=1, keepdims=True) > 1e-6, eje, [1., 0, 0]), np.radians(g*w))@G[:, h]; L = np.swapaxes(G[:, f]@(p.R0[f].T@p.R0[h]), 1, 2)@G2; c.L[:, h] = ort(gf(L, liso, axis=0, mode='nearest')); return c
def fin(c, k=0.):
    """cierra la mano del arma; cuando cuelga (k = 0), la punta cae hacia el suelo"""
    limita(c, 'Right'); coge(c, 'Right', MANGO); return cae_arma(c, 'Right', 30*(1-np.broadcast_to(np.clip(np.asarray(k, float), 0, 1), (len(c),))))
def apoya_arma(c, k):
    """el arma, plana contra el suelo (el mango gira en el puño lo que haga falta)"""
    i = p.b('arma_Right'); g = c.fk()[0][:, i].copy(); E, F = g[..., 1], g[..., 2]; E2 = N(E*[1, 1, 0]+[0, 0, .015]); K = np.cross([0, 0, 1.], E2); K = N(K*np.sign((K*F).sum(1, keepdims=True)+1e-6)); K = N(K-E2*(K*E2).sum(1, keepdims=True)); K[:] = K*np.sign((K*K[len(K)//2]).sum(1, keepdims=True)); T = np.stack([np.cross(E2, K), E2, K], -1); c.pon(i, mezcla(g, T, np.clip(np.broadcast_to(np.asarray(k, float), (len(c),)), 0, 1))); return c
def dedos_a(c, s, *q): f = C(len(c), *q); return c.dedos(s, {'Index': f*.9, 'Middle': f, 'Ring': f*1.08, 'Pinky': f*1.12, 'Thumb': f*.55}, 7*(1-np.clip(f, 0, 1).mean()))
def descubre():
    """te ha oído: se queda clavado, la cabeza se vuelve de golpe hacia ti, la ladea… y entonces gira el cuerpo entero y se echa a por ti"""
    n = 66; t = np.arange(n)/30.; c = p.quieto(n); g = C(n, (0, 1.), (.95, 1.), (1.28, 0.), (2.2, 0.)); a = C(n, (0, 0.), (1.10, 0.), (1.65, 1.), (2.2, 1.)); tb = temblor(n); c.h[:, 2] += -.02-a*.075; c.h[:, 1] += -a*.05+C(n, (0, 0.), (.9, 0.), (1.08, .025), (1.4, 0.)); c.h[:, 0] += -g*.02
    cuerpo(c, 2+a*9, (3+a*5, 5+a*5, 6+a*3), -g*26, 0.); gi = C(n, (0, -64.), (.30, -64.), (.40, 3.), (.46, 0.), (2.2, 0.)); cabeza(c, C(n, (0, 16.), (.30, 16.), (.40, 6.), (1.2, 5.), (1.65, 14.), (2.2, 14.))+tb*.3, C(n, (0, 0.), (.55, 0.), (.82, 19.), (1.2, 17.), (1.5, 0.), (2.2, 0.)), gi, .96)
    pie_a(c, 'Left', .03, .07-a*.27, np.sin(np.clip((t-1.15)/.40, 0, 1)*np.pi)*.09, np.sin(np.clip((t-1.15)/.40, 0, 1)*np.pi)*-14); pie_a(c, 'Right', .03, -.05+a*.14, 0., a*10); cuelgan(c)
    lleva(c, 'Left', a, (.34, -.50, 1.14), (-.05, -.93, .1), (-.35, .1, -.9), (.7, .5, -.7), (.03, -.05, 0)); dedos_a(c, 'Left', (0, .38), (.32, .38), (.42, .18), (1.2, .16), (1.65, .30), (2.2, .30)); empuna(c, a, (-.42, -.34, 1.06), (-.30, -.52, .80), (-.9, .6, -.3)); return fin(c, a)
PUERTA_Y = -.60       # cara de la puerta en «escucha» y «saca»
def escucha():
    """delante del escondite: apoya la palma, pega la oreja a la madera y contiene la respiración; se separa despacio"""
    n = 168; t = np.arange(n)/30.; c = p.quieto(n); k = C(n, (0, 0.), (.25, 0.), (1.25, 1.), (4.35, 1.), (5.25, 0.), (5.6, 0.)); m = C(n, (0, 0.), (.1, 0.), (.75, 1.), (4.6, 1.), (5.3, 0.), (5.6, 0.)); b = C(n, (0, 0.), (2.35, 0.), (2.75, 1.), (4.0, 1.), (4.4, 0.), (5.6, 0.)); r = np.sin(t*TAU/2.6)*(1-C(n, (0, 0.), (1.4, 0.), (1.8, 1.), (4.2, 1.), (4.6, 0.), (5.6, 0.))*.85); c.h[:, 1] += -k*.115; c.h[:, 2] += -.022-k*.02-b*.035; c.h[:, 0] += k*.03
    cuerpo(c, 2+k*7, (3+k*6+b*2, 5+k*5+b*2, 6+k*3+r*.7), k*-16, -k*7); cabeza(c, 8-k*2+b*5, k*-9, C(n, (0, 0.), (.5, 0.), (1.25, -74.), (4.3, -74.), (4.62, -20.), (5.1, 0.), (5.6, 0.))+b*5, .96)
    pie_a(c, 'Left', .02, .06-k*.05); pie_a(c, 'Right', .04, -.07+k*.16, 0., k*8); cuelgan(c)
    lleva(c, 'Left', m, pil([.27, PUERTA_Y+.045+0*t, 1.40-b*.05]), (.05, -.08, 1.), (0, -1., 0), (.8, .3, -.8), (.03, -.06, 0)); dedos_a(c, 'Left', (0, .38), (.5, .2), (.8, .03), (2.9, .03), (3.05, .16), (3.2, .03), (3.35, .16), (3.5, .03), (4.6, .05), (5.3, .38), (5.6, .38)); return fin(c)
def saca():
    """abre el escondite de un tirón y se asoma dentro, con el arma en alto"""
    n = 54; t = np.arange(n)/30.; c = p.quieto(n); k = C(n, (0, 0.), (.28, 1.), (1.8, 1.)); j = C(n, (0, 0.), (.44, 0.), (.62, 1.), (1.8, 1.)); v = C(n, (0, 0.), (.58, 0.), (.85, 1.), (1.35, 1.), (1.8, .85)); c.h[:, 2] += -.022-j*.03-v*.03; c.h[:, 1] += C(n, (0, 0.), (.40, -.03), (.62, .05), (.9, -.09), (1.8, -.08)); c.h[:, 0] += j*.03
    cuerpo(c, 2+v*9, (3+v*4, 5+v*4, 6+v*2), C(n, (0, 0.), (.42, -12.), (.62, 24.), (1.0, 2.), (1.8, 0.)), 0.); cabeza(c, 8+v*8, C(n, (0, 0.), (.6, 0.), (1.0, 14.), (1.8, 10.)), -j*4, .96)
    pie_a(c, 'Left', .03, .02+j*.12, np.sin(np.clip((t-.44)/.24, 0, 1)*np.pi)*.03); pie_a(c, 'Right', .04, .02-v*.18, np.sin(np.clip((t-.60)/.28, 0, 1)*np.pi)*.06); cuelgan(c); J = j[:, None]
    lleva(c, 'Left', k, V([.10, PUERTA_Y+.10, 1.07])*(1-J)+V([.60, -.36, 1.10])*J, V([-.10, -.95, .15])*(1-J)+V([-.1, -.95, .1])*J, (-.75, -.15, -.6), (.9, .5, -.4), (.02, -.05, .03)); dedos_a(c, 'Left', (0, .38), (.2, .15), (.30, .62), (.9, .62), (1.3, .4), (1.8, .4)); alza_arma(c, v, 8.6); return fin(c, v)
def agacha():
    """se arrodilla, apoya la mano y los nudillos del arma y mete la cara debajo de la cama; mira a un lado y a otro; se levanta"""
    n = 180; t = np.arange(n)/30.; c = p.quieto(n); k = C(n, (0, 0.), (.12, 0.), (.62, .60), (1.0, 1.), (4.35, 1.), (4.85, .62), (5.6, 0.), (6., 0.)); f = C(n, (0, 0.), (.62, 0.), (1.45, 1.), (4.1, 1.), (4.75, 0.), (6., 0.)); do = C(n, (0, 0.), (.62, 0.), (1.12, 1.), (4.25, 1.), (4.72, 0.), (6., 0.)); mi = C(n, (0, 0.), (1.8, 0.), (2.2, 1.), (2.85, 1.), (3.1, -1.), (3.85, -1.), (4.1, 0.), (6., 0.)); H0 = p.H[p.b('Hips')]; r = np.sin(t*TAU/1.9)
    c.h[:, 2] = H0[2]-.022-k*(H0[2]-.022-.575)-f*.075; c.h[:, 1] = H0[1]+k*.10+f*.24; cuerpo(c, 2+k*14+f*66, (3+f*13, 5+f*14, 6+f*10+r*.7), mi*5, f*5); cabeza(c, 8+k*8-f*2, f*30+mi*10, -mi*22*f, .96)
    ga = np.sin(np.clip((t-.62)/.5, 0, 1)*np.pi)*.05+np.sin(np.clip((t-4.25)/.47, 0, 1)*np.pi)*.05; pa = np.sin(np.clip((t-.15)/.42, 0, 1)*np.pi)*.06+np.sin(np.clip((t-5.0)/.5, 0, 1)*np.pi)*.05; ade = C(n, (0, 0.), (.15, 0.), (.6, 1.), (4.85, 1.), (5.55, 0.), (6., 0.))
    pie_a(c, 'Right', .05, -.07-ade*(1-do)*.30+do*.46, pa+ga-do*.02, do*58, polo=pil([-.22-.1*(1-do), -1.+0*k, .4*(1-do)-.75*do])); pie_a(c, 'Left', .02, .06+k*.33, k*-.02, k*58, polo=pil([.22+0*k, -1.+0*k, -.75*k])); cuelgan(c)
    lleva(c, 'Left', f, (.30, -.66, .055), (.25, -.97, 0), (0, 0, -1.), (.9, .5, .5), (.05, -.08, .08)); dedos_a(c, 'Left', (0, .38), (.9, .15), (1.4, .05), (4.1, .05), (4.7, .38), (6., .38)); empuna(c, f, (-.34, -.55, .085), (-.30, -.95, .0), (-.9, .6, .8)); c.vuelta = (4.35, 5.1); return fin(c, f*.22)
def abre():
    """abre una puerta empujando el pomo, sin parar de mirar delante"""
    n = 45; t = np.arange(n)/30.; c = p.quieto(n); k = C(n, (0, 0.), (.38, 1.), (.95, 1.), (1.35, 0.), (1.5, 0.)); j = C(n, (0, 0.), (.50, 0.), (.98, 1.), (1.5, 1.)); J = j[:, None]; c.h[:, 2] -= .022+j*(1-j)*.06; c.h[:, 1] -= j*.10; cuerpo(c, 2+j*3, (3, 5+k*2, 6+k*2), C(n, (0, 0.), (.4, -6.), (1.0, -20.), (1.5, -4.)), 0.); cabeza(c, 9, 0, C(n, (0, 0.), (.4, 4.), (1., 0.), (1.5, 0.)), .96)
    pie_a(c, 'Left', .02, .06); pie_a(c, 'Right', .02, -.07-j*.20, np.sin(np.clip((t-.50)/.42, 0, 1)*np.pi)*.07, np.sin(np.clip((t-.5)/.42, 0, 1)*np.pi)*-10); cuelgan(c); gi = C(n, (0, 0.), (.36, 0.), (.50, 1.), (1.0, .8), (1.5, 0.))[:, None]
    lleva(c, 'Left', k, V([.20, -.50, 1.05])*(1-J)+V([.16, -.75, 1.06])*J, (-.15, -.96, .05), V([-.55, .0, -.85])*(1-gi)+V([-.95, .0, -.25])*gi, (.8, .7, -.5), (.02, -.04, .02)); dedos_a(c, 'Left', (0, .38), (.26, .2), (.40, .66), (.9, .66), (1.1, .3), (1.5, .38)); return fin(c)
PATADA_T, HOMBRO_T = .50, .56       # cuándo da en la puerta
def patada():
    """patada de frente a la altura de la cerradura: rodilla al pecho y suela plana (la puerta, a 1,12 m)"""
    n = 48; t = np.arange(n)/30.; c = p.quieto(n); e = C(n, (0, 0.), (.12, -.15), (.36, .55), (PATADA_T, 1.), (.56, 1.), (.80, .35), (1.1, 0.), (1.6, 0.)); c.h[:, 2] += -.022-C(n, (0, 0.), (.16, .035), (.36, .0), (.56, .015), (1.05, .06), (1.35, .0), (1.6, 0.)); c.h[:, 1] += C(n, (0, 0.), (.16, .03), (.36, .02), (PATADA_T, -.10), (.58, -.10), (.9, -.03), (1.6, 0.)); c.h[:, 0] += C(n, (0, 0.), (.22, .065), (.75, .065), (1.1, 0.), (1.6, 0.))
    cuerpo(c, C(n, (0, 2.), (.15, 8.), (.38, -4.), (PATADA_T, -17.), (.6, -15.), (1.0, 7.), (1.6, 2.)), (3+e*4, 5+e*6, 6+e*5), C(n, (0, 0.), (.36, -8.), (PATADA_T, 14.), (1.0, 0.), (1.6, 0.)), 0.); cabeza(c, 9+np.clip(e, 0, 1)*6, 0, 0, .97)
    pie_a(c, 'Left', .02, .06, 0., C(n, (0, 0.), (.40, 0.), (PATADA_T, 9.), (.7, 0.), (1.6, 0.))); K = ((0, (0, -.07, 0, 0)), (.14, (0, -.03, .0, 10)), (.36, (-.03, -.20, .62, -12)), (PATADA_T, (-.07, -.955, .80, -72)), (.57, (-.07, -.95, .79, -72)), (.76, (-.03, -.30, .58, -25)), (1.02, (0, -.14, .0, -4)), (1.6, (0, -.07, 0, 0))); q = C(n, *[(a, V(b, float)) for a, b in K]); pie_a(c, 'Right', q[:, 0], q[:, 1], np.maximum(q[:, 2], 0), q[:, 3], polo=V([-.18, -.6, 1.])*np.clip(q[:, 2:3]*2, 0, 1)+V([-.35, -1., .1])*(1-np.clip(q[:, 2:3]*2, 0, 1))); c.vuelta = (.62, 1.0)
    cuelgan(c); a = np.clip(e, 0, 1); lleva(c, 'Left', a, (.52, -.24, 1.12), (.35, -.75, -.3), (-.6, .3, -.7), (.9, .6, -.3)); empuna(c, a, (-.52, .02, 1.02), (-.80, -.30, .50), (-.9, .7, -.3)); return fin(c, a)
def hombro():
    """se tira contra la puerta con el hombro izquierdo, rebota y se recoloca (la puerta, a 80 cm)"""
    n = 54; t = np.arange(n)/30.; c = p.quieto(n); a = C(n, (0, 0.), (.22, 1.), (.72, 1.), (1.3, 0.), (1.8, 0.)); gol = C(n, (0, 0.), (.24, -.16), (HOMBRO_T, 1.), (.62, .97), (.92, .22), (1.35, 0.), (1.8, 0.)); im = np.exp(-np.maximum(t-HOMBRO_T, 0)*14)*(t >= HOMBRO_T); c.h[:, 1] += -gol*.40; c.h[:, 2] += -.022-a*.075+im*.02; c.h[:, 0] += -a*.03
    cuerpo(c, 2+a*7+gol*5, (3+a*4, 5+a*3, 6+a*2), -a*62+im*7, a*7); cabeza(c, 9+a*9-im*9, a*-5+im*8, a*-14, .95)
    pie_a(c, 'Left', .02, .06+C(n, (0, 0.), (.26, .02), (.50, -.40), (.80, -.40), (1.15, -.05), (1.8, 0.)), np.sin(np.clip((t-.28)/.22, 0, 1)*np.pi)*.09+np.sin(np.clip((t-.82)/.3, 0, 1)*np.pi)*.05); pie_a(c, 'Right', .05, -.07+C(n, (0, 0.), (.22, .30), (.85, .30), (1.3, .05), (1.8, 0.)), np.sin(np.clip((t-.0)/.22, 0, 1)*np.pi)*.05+np.sin(np.clip((t-1.0)/.3, 0, 1)*np.pi)*.04, C(n, (0, 0.), (.25, 8.), (HOMBRO_T, 34.), (.85, 16.), (1.3, 0.), (1.8, 0.))); cuelgan(c)
    G, X = c.fk(); i = p.b('Spine2'); B = G[:, i]@p.R0[i].T; o = X[:, i]; w = lambda *q: np.einsum('fij,j->fi', B, V(q, float)); lleva(c, 'Left', a, o+w(.06, -.40, -.10), w(-.75, -.45, .45), w(-.1, .9, -.3), w(.8, -.35, -.75)); dedos_a(c, 'Left', (0, .38), (.25, .9), (.8, .9), (1.4, .38), (1.8, .38)); empuna(c, a, o+w(-.40, -.12, -.36), w(-.35, -.75, .45), w(-.9, .5, -.4)); return fin(c, a)
def peldanos(c, HU, CO, ap, ade0, alt0, salto, taco, baja_=False, punta_=18.):
    """los pies, cada uno clavado en su peldaño hasta que salta dos más allá. El juego mueve a Damian por la rampa a velocidad constante"""
    n = len(c); f = np.arange(n)/n; z = -1. if baja_ else 1.
    for l, fa in (('Left', 0.), ('Right', .5)):
        u = (f+fa) % 1; w = np.clip((u-ap)/(1-ap), 0, 1); sw = sua(w); ade = sw*2*HU-u*2*HU; al = sua(np.clip(w*1.55, 0, 1)) if not baja_ else sua(np.clip((w-.30)/.70, 0, 1)); alt = z*(al*2*CO-u*2*CO)+np.sin(w*np.pi)*salto
        pun = np.where(u < ap, np.clip((u-ap*.62)/(ap*.38), 0, 1)*taco, taco*(1-sua(np.clip(w*2, 0, 1)))+(punta_ if baja_ else -punta_)*np.sin(w*np.pi))+(np.where(u < .10, (1-u/.10)*punta_*.6, 0) if baja_ else 0); pie_a(c, l, .0, -(ade+ade0), alt+alt0, pun)
    c.vel = 2*np.hypot(HU, CO)/(n/30.); c.rampa = (HU, CO, PIE['Left'][1]-ade0+.05, alt0, z); print(f'   peldaños: {c.vel:.2f} m/s, canto a {c.rampa[2]:.3f}, alto {alt0:.3f}'); return c
def de_marcha(c, n):
    """el movimiento de otra marcha, repartido en n fotogramas y empezando cuando el pie izquierdo pisa"""
    G, X = c.fk(); y = X[:, p.b('LeftFoot')][:, 1]; i0 = int(y.argmin()); m = len(c); k = (np.arange(n)*m/n+i0) % m; i = k.astype(int); u = k-i; j = (i+1) % m; nb = c.L.shape[1]; L = mezcla(c.L[i], c.L[j], np.repeat(u[:, None], nb, 1)); return Clip(p, L, c.h[i]*(1-u)[:, None]+c.h[j]*u[:, None])
ESCALON = (.28, .18)
def sube():
    """sube despacio, un peldaño por paso, cargando el peso en la pierna de arriba"""
    HU, CO = ESCALON; n = 44; c = de_marcha(anda(), n); d = onda(n, 2, .9); H0 = p.H[p.b('Hips')]; c.h[:, 1] = H0[1]-.055+d*.012; c.h[:, 2] = H0[2]-.045+d*.020; c.gira('Hips', 'x', 7); c.gira('Spine', 'x', 5); c.gira('Spine1', 'x', 3); cabeza(c, -4, 0, 0, .85); peldanos(c, HU, CO, .62, .27, .105, .055, 20.); return c
def sube_corre():
    """sube corriendo, de dos en dos"""
    HU, CO = ESCALON[0]*2, ESCALON[1]*2; n = 22; c = de_marcha(corre(), n); d = onda(n, 2, .6); H0 = p.H[p.b('Hips')]; c.h[:, 1] = H0[1]-.10+d*.015; c.h[:, 2] = H0[2]-.055+d*.032; c.gira('Hips', 'x', 6); c.gira('Spine', 'x', 4); cabeza(c, -6, 0, 0, .85); alza_arma(c, .72, 5.); limita(c, 'Right'); coge(c, 'Right', MANGO); peldanos(c, HU, CO, .46, .30, .15, .10, 34.); return c
def baja():
    """baja pesado, dejándose caer en cada peldaño"""
    HU, CO = ESCALON; n = 40; c = de_marcha(anda(), n); d = onda(n, 2, -.9); H0 = p.H[p.b('Hips')]; c.h[:, 1] = H0[1]+.015+d*.012; c.h[:, 2] = H0[2]-.075+d*.024; c.gira('Hips', 'x', 2); c.gira('Spine', 'x', 2); cabeza(c, 24, 0, 0, .85); peldanos(c, HU, CO, .60, .21, -.075, .045, 24., True); return c
def atrapa():
    """te coge del cuello con la izquierda, te levanta hasta su cara, te mira… y te da con el puño del arma. La cámara: a 62 cm, a 1,60 m de alto; de
    0,5 a 1,2 s sube a 1,72 y se acerca a 46 cm; el golpe llega a los 2,72 s"""
    n = 87; t = np.arange(n)/30.; c = p.quieto(n); tb = temblor(n, 1., 1); k = C(n, (0, 0.), (.10, -.12), (.30, 1.), (3.2, 1.)); a = C(n, (0, 0.), (.48, 0.), (1.2, 1.), (2.62, 1.), (2.75, .6), (3.2, .3)); s = C(n, (0, 0.), (1.95, 0.), (2.45, 1.), (3.2, 1.)); g = C(n, (0, 0.), (2.56, 0.), (2.72, 1.), (3.2, 1.)); K, A_, S_, G_ = (q[:, None] for q in (np.clip(k, 0, 1), a, s, g))
    c.h[:, 2] += -.022-np.clip(k, 0, 1)*.05+a*.035; c.h[:, 1] += -k*.12+a*.02-g*.05; cuerpo(c, 2+k*5-a*3+g*5, (3+k*3, 5+k*3, 6+a*2), C(n, (0, 0.), (.28, -26.), (.6, -22.), (1.2, -14.), (1.95, -14.), (2.5, -40.), (2.72, 14.), (3.2, 6.)), 0.); cabeza(c, 10+a*3+tb*.8, C(n, (0, 0.), (1.15, 0.), (1.55, 17.), (2.2, 15.), (2.5, 4.), (3.2, 0.))+tb*.6, C(n, (0, 0.), (.3, 0.), (3.2, 0.)), .97)
    pie_a(c, 'Left', .02, .06-np.clip(k, 0, 1)*.36, np.sin(np.clip((t-.08)/.24, 0, 1)*np.pi)*.07, np.sin(np.clip((t-.08)/.24, 0, 1)*np.pi)*-12); pie_a(c, 'Right', .05, -.07+np.clip(k, 0, 1)*.12, 0., np.clip(k, 0, 1)*10+g*14); cuelgan(c)
    lleva(c, 'Left', np.clip(k, 0, 1), V([.035, -.66, 1.32])*(1-A_)+V([.035, -.60, 1.385])*A_+pil([tb*.003, 0*t, tb*.003]), V([-.42, -.72, .50]), V([.05, -.70, -.60])*0+V([-.10, -.62, -.70]), (.85, .1, -.8), (.03, -.08, .02)); dedos_a(c, 'Left', (0, .38), (.18, .05), (.27, .05), (.38, .50), (1.2, .58), (2.7, .58), (2.8, .2), (3.2, .3))
    alza_arma(c, np.maximum(s, g), 8.2); empuna(c, g, V([-.05, -.56, 1.60]), (-.45, .10, .88), (-1., .2, -.5)); return fin(c, s+g)
# ================================================================================================= caído en las trampas
def piso_malla(c, liso=1.2, desde=0, sin=None):
    """lo más bajo del cuerpo (botas, espalda, codos…) toca el suelo: para caer, estar tumbado y levantarse"""
    from scipy.ndimage import gaussian_filter1d as gf
    c.medios(); G, X = c.fk(); ob = np.flatnonzero(CU.es('Human', 'manga', 'pernera', 'bota', 'camisa') | (CU.es('abrigo', 'esclavina') & (CU.V[:, 2] > 1.02))); ob = np.setdiff1d(ob, np.flatnonzero(CU.brazo[sin])) if sin else ob; ob = ob[::3]; z = np.array([np.percentile(CU.pon(c, f, G, X, ob)[:, 2], .25) for f in range(len(c))]); zl = np.minimum(gf(z, liso, mode='nearest'), z+.006); zl[:desde] = z[:desde]; c.h[:, 2] -= zl; return c
def clava(c, alto=.035):
    """lo que está apoyado no resbala: de un fotograma a otro, los puntos que tocan el suelo se quedan donde estaban (la cadera de algunas capturas flota)"""
    c.medios(); G, X = c.fk(); ob = np.flatnonzero(CU.es('Human', 'manga', 'pernera', 'bota', 'camisa') | (CU.es('abrigo', 'esclavina') & (CU.V[:, 2] > 1.02)))[::3]; P = [CU.pon(c, f, G, X, ob)-X[f, p.b('Hips')] for f in range(len(c))]; h = np.zeros((len(c), 2)); h[0] = c.h[0, :2]
    for f in range(1, len(c)): z = P[f-1][:, 2]; i = z < z.min()+alto; w = 1-(z[i]-z.min())/alto; d = ((P[f][i]-P[f-1][i])[:, :2]*w[:, None]).sum(0)/w.sum(); h[f] = h[f-1]-d
    c.h[:, :2] = h; return c
def sitio(c, a, b):
    """lleva la cadera en horizontal de a (al empezar) a b (al acabar), repartido por donde más se mueve: el juego no mueve a Damian mientras cae"""
    v = np.linalg.norm(np.diff(c.h[:, :2], axis=0, prepend=c.h[:1, :2]), axis=1)+.002; k = np.cumsum(v)/v.sum(); d0, d1 = V(a)-c.h[0, :2], V(b)-c.h[-1, :2]; c.h[:, :2] += d0*(1-k)[:, None]+d1*k[:, None]; return c
def al_suelo(c, k, lado=.40, atras=.10):
    """el puño del arma cae al suelo al lado del hombro"""
    n = len(c); o = c.fk()[1][:, p.b('RightArm')]; q = np.stack([o[:, 0]-lado, o[:, 1]-atras, np.full(n, .075)], 1); return empuna(c, k, q, (-.80, -.60, .02), (-.6, .3, .8))
def cae():
    """los pies se le van hacia delante y cae de espaldas (CMU 90_18, un tirón de alfombra de verdad)"""
    c = p.captura('90_18', 13, 59, .92); c.h[:, :2] += p.H[p.b('Hips')][:2]-c.h[0, :2]; n = len(c); t = np.arange(n)/30.; piso_malla(c); c.tumba = True; k = C(n, (0, 0.), (.30, 0.), (.72, 1.), (3., 1.)); suelta(c, 'Left', .30); al_suelo(c, k); fin(c, k); return apoya_arma(c, C(n, (0, 0.), (.45, 0.), (.75, 1.), (3., 1.)))
def levanta():
    """se incorpora, se queda sentado con la mano en el suelo, mete los pies debajo y se pone en pie (CMU 113_08); empieza donde acaba «cae»"""
    T = np.concatenate([np.arange(316, 345, .95), np.arange(345, 372, .85), np.arange(372, 418, .82)]); c = p.captura('113_08', 0, 0, tiempos=T); n = len(c); t = np.arange(n)/30.; T_ = n/30.
    G, X = c.fk(); hk = p.b('Hips'); f = (G[:, hk]@p.R0[hk].T)@V([0, -1., 0]); an = np.degrees(np.unwrap(np.arctan2(f[:, 0], -f[:, 1]))); print('LEVANTA rumbo', an[::10].round()); an = (an[-6:].mean()+180) % 360-180; d = X[0, p.b('Neck')]-X[0, hk]; a0 = math.degrees(math.atan2(d[0], d[1])); q = ((-an-a0)+180) % 360-180; c.gira('Hips', [0, 0, 1.], a0+q*sua((t-.45)/(T_-1.45)))
    r = cae(); k = sua(1-t/.6); c.L = np.stack([mezcla(c.L[:, i], np.broadcast_to(r.L[-1, i], (n, 3, 3)), k) for i in range(c.L.shape[1])], 1); k = sua((t-T_+.55)/.5); c.L = np.stack([mezcla(c.L[:, i], np.broadcast_to(r.L[0, i], (n, 3, 3)), k) for i in range(c.L.shape[1])], 1); c.h[:, 2] = c.h[:, 2]*(1-k)+r.h[0, 2]*k
    piso_malla(c, sin='Right'); c.tumba = True; G, X = c.fk(); q = X[:, p.b('LeftFoot')].copy(); q[:, 2] -= C(n, (0, 0.), (.55, 0.), (.95, .115), (2.45, .10), (2.8, .03), (3.1, 0.), (T_, 0.)); c.ik('Left', 'pie', q, 1.); sitio(c, r.h[-1, :2], p.H[hk][:2]+[0, .01]); suelta(c, 'Left', .22); k = C(n, (0, 1.), (T_-1.55, 1.), (T_-.9, 0.), (T_, 0.)); al_suelo(c, k, .36, .06); limita(c, 'Left'); fin(c, k); c.vuelta = (T_-1.3, T_-.6); c.tumba = True; return apoya_arma(c, k)
def cojo():
    """arrastra una pierna (CMU 91_24, «HurtLegWalk»): paso corto con la mala, el cuerpo cae sobre la buena"""
    c = recto('91_24', 205, 425, 1.); c = ciclo(c, 36, 64); c.lazo = True; n = len(c); botas(c); suelo(c); alarga(c, 1.05); suelo(c); zancada(c); pisa(c); cabeza(c, 12, onda(n, 1, .5, 3), 0, .7); suelta(c, 'Left', .45); calma_brazo(c, 'Right', .5); mano_baja(c); return coge(c, 'Right', MANGO)
def cepo():
    """el pie izquierdo, cogido en el cepo: tira, tira más fuerte, ruge hacia ti e intenta alcanzarte; vuelta a empezar"""
    n = 156; t = np.arange(n)/30.; c = p.quieto(n); pu = lambda a, d, h: h*np.clip(np.sin(np.clip((t-a)/d, 0, 1)*np.pi), 0, 1)**.7; y = 1.25*(pu(.45, .55, .8)+pu(1.15, .55, 1.)+pu(1.9, .95, 1.25)); al = C(n, (0, 0.), (2.95, 0.), (3.35, 1.), (4.45, 1.), (4.95, 0.), (5.2, 0.)); tb = np.sin(t*TAU*6.2)*y*.5; b = 1-al
    c.h[:, 2] += -.085-y*.035+al*.02; c.h[:, 1] += -.05+y*.13-al*.13; c.h[:, 0] += -.04+y*-.02; cuerpo(c, 8+b*12-y*8+al*8, (4+b*7-y*3, 6+b*7-y*3, 6+b*5-y*2), y*-10+al*-16+tb*2, y*-3); cabeza(c, b*(34-y*14)+al*4+tb, al*11*np.sin(t*TAU*.9)-y*4, b*8, .95)
    pie_a(c, 'Left', .0, -.20, 0., y*5); pie_a(c, 'Right', .07, .16, 0., 8+y*12); cuelgan(c); G, X = c.fk(); r = X[:, p.b('LeftLeg')]; q = r*.62+X[:, p.b('LeftFoot')]*.38+V([.055, -.05, .0]); K = C(n, (0, 1.), (2.85, 1.), (3.25, 0.), (4.55, 0.), (5.0, 1.), (5.2, 1.))
    lleva(c, 'Left', np.maximum(K, al), q*(1-al[:, None])+V([.16, -.70, 1.20])*al[:, None], V([-.35, -.45, -.82])*(1-al[:, None])+V([-.1, -.98, .1])*al[:, None], V([-.55, .75, -.2])*(1-al[:, None])+V([-.25, -.1, -.95])*al[:, None], (.9, .2, -.2)); dedos_a(c, 'Left', (0, .5), (2.8, .5), (3.2, .12), (4.0, .30), (4.3, .12), (4.9, .5), (5.2, .5))
    u = .75+y*.2; empuna(c, u, pil([-.48-y*.04, -.06+y*.10-al*.02, .98-y*.04+al*.10]), pil([-.45+0*t, -.70+0*t, .30+al*.45]), (-.9, .6, -.3)); return fin(c, u)
def chispa():
    """la corriente: de puntillas, arqueado hacia atrás, los puños pegados al pecho y todo el cuerpo a sacudidas"""
    n = 30; t = np.arange(n)/30.; R = np.random.RandomState(4); z = lambda a, m=1: a*(lambda q: (q-q.mean(0)))(R.uniform(-1, 1, (n,)+((m,) if m > 1 else ()))); c = p.quieto(n); c.h += z(.010, 3); c.h[:, 2] += .012; c.h[:, 1] += -.035; cuerpo(c, -8+z(1.8), (-7+z(1.8), -10+z(2.), -10+z(2.)), z(3.5), z(3.)); cabeza(c, -34+z(6.), z(6.), z(5.), .95)
    pie_a(c, 'Left', .05, .02, .0, 17+z(1.5)); pie_a(c, 'Right', .05, -.03, .0, 17+z(1.5)); cuelgan(c); G, X = c.fk(); o = X[:, p.b('Spine2')]
    lleva(c, 'Left', 1., o+V([.235, -.31, .02])+z(.016, 3), V([-.15, -.35, .9])+z(.12, 3), V([-.55, .8, .1])+z(.10, 3), (.85, .45, -.8)); dedos_a(c, 'Left', (0, .85), (1., .85)); empuna(c, 1., o+V([-.29, -.30, .0])+z(.016, 3), V([-.25, -.35, .9])+z(.12, 3), (-.85, .45, -.8)); return fin(c, 1.)
def ciego():
    """el flash en los ojos: se tapa con la izquierda, recula a trompicones y da un tajo a ciegas"""
    n = 132; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); r = np.sin(t*TAU/T_*3); s = C(n, (0, 0.), (1.75, 0.), (2.10, -1.), (2.38, 1.), (2.62, 1.15), (3.2, 0.), (T_, 0.)); e = np.exp(-((t-.35)/.35)**2); tb = temblor(n, 1., 2)*C(n, (0, 0.), (.3, 1.), (T_-.3, 1.), (T_, 0.)); c.h[:, 2] += -.05-e*.02-np.abs(s)*.03; c.h[:, 1] += .02+e*.05-np.clip(s, 0, 2)*.06; c.h[:, 0] += np.sin(t*TAU/T_)*.03
    cuerpo(c, 7+np.clip(s, 0, 2)*5+e*3, (6+r*1.5, 8+r*1.5, 7), -10+s*24+tb*2, r*1.5+e*4); cabeza(c, 17+e*8+tb*2.5, -9+tb*4, C(n, (0, -24.), (.9, -30.), (1.7, -8.), (2.4, 6.), (3.2, -14.), (T_, -24.)), .93)
    pa = lambda a: np.clip((t-a)/.38, 0, 1); lv = lambda a: np.sin(pa(a)*np.pi)*.06; sd = lambda a: sua(pa(a)); pie_a(c, 'Right', .06, -.02+sd(.15)*.24-sd(2.05)*.40+sd(3.35)*.16, lv(.15)+lv(2.05)+lv(3.35), sd(.15)*6*(1-sd(2.05))); pie_a(c, 'Left', .05, .02+sd(.75)*.16-sd(3.85)*.16, lv(.75)+lv(3.85)); cuelgan(c)
    G, X = c.fk(); h = p.b('Head'); B = G[:, h]@p.R0[h].T; w = lambda *q: np.einsum('fij,j->fi', B, V(q, float)); lleva(c, 'Left', 1., X[:, h]+w(.145, -.175, .085)+np.stack([tb*.006, 0*tb, tb*.006], 1), w(-.93, -.10, .32), w(-.12, .98, .05), (.75, -.35, -.9)); dedos_a(c, 'Left', (0, .16), (T_, .16))
    k = C(n, (0, .55), (1.6, .55), (2.05, 1.), (2.75, 1.), (3.4, .55), (T_, .55)); m = np.clip((s+1)/2.15, 0, 1)*np.clip((t-2.05)/.05, 0, 1)*(1-sua((t-2.75)/.6)); M = m[:, None]; empuna(c, k, V([-.56, -.02, 1.18])*(1-M)+V([-.02, -.66, 1.12])*M+np.sin(m*np.pi)[:, None]*V([-.12, -.24, 0]), V([-.75, -.30, .55])*(1-M)+V([.35, -.93, .10])*M, (-.9, .5, -.3)); return fin(c, k)
# ================================================================================================= en su casa, y al final
def sentado():
    """en el suelo, con las piernas cruzadas como un niño: la radio en la izquierda; aprieta tres veces, se la lleva al oído, espera, la mira"""
    n = 240; t = np.arange(n)/30.; c = p.quieto(n); hk = p.H[p.b('Hips')]; ap = sum(np.exp(-((t-a)/.09)**2) for a in (.30, .75, 1.20)); oi = C(n, (0, 0.), (1.7, 0.), (2.5, 1.), (5.4, 1.), (6.2, 0.), (8., 0.)); r = onda(n, 3); w = onda(n, 1, .6)
    c.h[:, 2] = .185+r*.002; c.h[:, 1] = hk[1]+.10; c.h[:, 0] += w*.012; cuerpo(c, -10, (12+r*.6, 14+r*.7, 11), oi*6, w*1.5+oi*3); cabeza(c, 27-oi*17-ap*3, -oi*17+w*2, 5+oi*10, .95)
    for s, x, y, z, gi in (('Left', -.04, -.34, .165, 62), ('Right', .06, -.45, .128, 58)): c.ik(s, 'pie', V([x, hk[1]+.10+y, z]), 1., polo=V([SG[s]*1., -.42, .42]), orienta=rot([0, 0, 1.], np.radians(np.full(n, -SG[s]*gi)))@rot([0, 1., 0], np.radians(np.full(n, SG[s]*58.)))@p.R0[p.b(s+'Foot')])
    cuelgan(c); G, X = c.fk(); h = p.b('Head'); B = G[:, h]@p.R0[h].T; ore = X[:, h]+np.einsum('fij,j->fi', B, V([.135, -.055, .045])); O = oi[:, None]; hy = hk[1]+.10
    lleva(c, 'Left', 1., V([.10, hy-.30, .50])*(1-O)+ore*O+pil([0*t, 0*t, ap*.004]), V([-.62, -.62, .30])*(1-O)+V([-.12, .05, .98])*O, V([-.10, .55, .75])*(1-O)+V([-.95, .10, .05])*O, V([.8, .3, -.6])); c.dedos('Left', {'Index': .52, 'Middle': .56, 'Ring': .60, 'Pinky': .62, 'Thumb': .34+ap*.34}, 3)
    empuna(c, 1., V([-.44, hy-.20, .10])+0*pil([t, t, t]), (.10, -1., .0), (-.9, .5, .3)); fin(c, 1.); c.tumba = True; return apoya_arma(c, 1.)
def dormido():
    """dormido sentado: la barbilla en el pecho, la respiración honda, una mano en el regazo; cada poco la cabeza se le va y la recoge"""
    n = 240; t = np.arange(n)/30.; c = p.quieto(n); hk = p.H[p.b('Hips')]; re = .5-.5*np.cos(TAU*t/4.-.45*np.sin(TAU*t/4.)); w = onda(n, 1, .5); ca = C(n, (0, 0.), (3.2, 0.), (4.9, 1.), (5.2, 1.12), (5.42, -.25), (5.9, .05), (6.6, 0.), (8., 0.))
    c.h[:, 2] = .180+re*.003; c.h[:, 1] = hk[1]+.13; c.h[:, 0] += w*.006; cuerpo(c, -7, (20-re*2.2+ca*2, 24-re*2.8+ca*3, 19-re*1.5+ca*2), 3, 5+w*.8+ca*2); cabeza(c, 52-re*2.5+ca*11, 5+w, 9+ca*7, .97)
    for s, x, y, z, gi in (('Left', -.04, -.34, .165, 62), ('Right', .06, -.45, .128, 58)): c.ik(s, 'pie', V([x, hk[1]+.10+y, z]), 1., polo=V([SG[s]*1., -.42, .42]), orienta=rot([0, 0, 1.], np.radians(np.full(n, -SG[s]*gi)))@rot([0, 1., 0], np.radians(np.full(n, SG[s]*58.)))@p.R0[p.b(s+'Foot')])
    cuelgan(c); hy = hk[1]+.10; lleva(c, 'Left', 1., V([.13, hy-.27, .345])+pil([0*t, 0*t, re*.004]), V([-.80, -.55, -.22]), V([.10, .30, .95]), V([.9, .1, -.3])); c.dedos('Left', {'Index': .30, 'Middle': .36, 'Ring': .42, 'Pinky': .46, 'Thumb': .22}, 3)
    empuna(c, 1., V([-.44, hy-.20, .10])+0*pil([t, t, t]), (.10, -1., .0), (-.9, .5, .3)); fin(c, 1.); c.tumba = True; apoya_arma(c, 1.); return limita(c, 'Left', 46.)
def sirve():
    """de pie ante la mesa o la olla: la izquierda coge algo a un lado, lo lleva delante, lo suelta y vuelve"""
    n = 78; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); d = C(n, (0, 0.), (.25, 0.), (.85, 1.), (1.55, 1.), (2.2, 0.), (T_, 0.)); ba = C(n, (0, 1.), (.18, 1.), (.5, 0.), (.95, 0.), (1.18, 1.), (1.5, 0.), (2.1, 0.), (2.45, 1.), (T_, 1.)); r = onda(n, 1); c.h[:, 2] -= .024; c.h[:, 0] += -.015+(1-d)*.03; c.h[:, 1] += -.03
    cuerpo(c, 5, (6+ba*2, 8+ba*2, 7+r*.6), (1-d)*18-3, (1-d)*-2); cabeza(c, 25+r, (1-d)*4, (1-d)*14-d*3, .95); pie_a(c, 'Left', .03, .02); pie_a(c, 'Right', .05, -.05); cuelgan(c); D = d[:, None]
    lleva(c, 'Left', 1., V([.40, -.42, 1.07])*(1-D)+V([.03, -.60, 1.13])*D+pil([0*t, -np.sin(d*np.pi)*.05, np.sin(d*np.pi)*.09-ba*.055]), V([-.20, -.80, -.55]), V([-.25, .45, -.85]), (.85, .4, -.7)); g = C(n, (0, .30), (.14, .62), (1.12, .62), (1.24, .16), (1.8, .22), (2.4, .24), (T_, .30)); c.dedos('Left', {'Index': g, 'Middle': g*1.02, 'Ring': g*1.1, 'Pinky': g*1.15, 'Thumb': g*.75}, 6)
    return fin(c)
def afila():
    """repasa el filo con una piedra: el arma quieta delante, la izquierda va y viene por la hoja, y a ratos la mira"""
    n = 162; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); v = C(n, (0, 1.), (3.5, 1.), (3.9, 0.), (4.7, 0.), (5.1, 1.), (T_, 1.)); q = np.sin(t*TAU/.9)*v; r = onda(n, 2); c.h[:, 2] -= .03; c.h[:, 1] += -.02; cuerpo(c, 5+v*2, (6+v, 8+v*2+q*.6, 7+r*.6), -6+q*1.5, 2); cabeza(c, 22-(1-v)*5-q*.5, -4-(1-v)*9, 2, .95); pie_a(c, 'Left', .03, -.06); pie_a(c, 'Right', .06, .07, 0., 3); cuelgan(c)
    empuna(c, 1., pil([-.27+0*t, -.24-(1-v)*.03, 1.03+(1-v)*.05]), (.50, -.80, .30), (-.85, .7, .1)); fin(c, 1.); P_, E_, F_ = donde(c, 'Right'); Kz = np.cross(E_, F_); K_ = v[:, None]
    m = P_+E_*(.40+q*.055)[:, None]+F_*.030+[0, 0, .035]; lleva(c, 'Left', 1., m*K_+(m+V([.13, .06, -.05]))*(1-K_), V([-.70, -.68, .10]), V([-.10, .05, -1.]), (.9, .45, -.5)); c.dedos('Left', {'Index': .40, 'Middle': .44, 'Ring': .48, 'Pinky': .52, 'Thumb': .45}, 3); return limita(c, 'Left', 50.)
def T9(n): return n/30.
def deja():
    """se agacha, deja el plato en el suelo delante de la puerta y se levanta despacio, sin dejar de mirarla"""
    n = 132; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); k = C(n, (0, 0.), (.3, 0.), (1.5, 1.), (2.1, 1.), (3.5, 0.), (T_, 0.)); hk = p.H[p.b('Hips')]; c.h[:, 2] = hk[2]-.022-k*.50; c.h[:, 1] = hk[1]+k*.10; cuerpo(c, 2+k*26, (3+k*10, 5+k*12, 6+k*8), 0., 0.); cabeza(c, 14+k*8-C(n, (0, 0.), (2.0, 0.), (2.8, 26.), (T_, 24.)), 0, 0, .95)
    pie_a(c, 'Left', .04, -.06-k*.08); pie_a(c, 'Right', .05, .02+k*.16, 0., k*38, polo=V([-.35, -1., -.1])); cuelgan(c); m = C(n, (0, 1.), (1.95, 1.), (3.2, 0.), (T_, 0.)); K = k[:, None]; q = V([.12, -.44, 1.08])*(1-K)+V([.10, -.62, .13])*K
    lleva(c, 'Left', m, q, V([-.35, -.93, .0]), V([-.05, .05, .99]), (.9, .5, -.5)); g = C(n, (0, .28), (1.75, .28), (2.0, .08), (3., .36), (T_, .38)); c.dedos('Left', {'Index': g, 'Middle': g, 'Ring': g, 'Pinky': g, 'Thumb': g*.9}, 7); empuna(c, k, V([-.40, -.10, .42]), (-.15, -.97, -.12), (-.9, .7, .2)); return fin(c, k)
MASCARA_T = 2.45      # cuándo se separa de la cara
def libres(c, izq=1., der=1.):
    """los dos brazos colgando, sin nada en las manos"""
    brazo(c, 'Left', .205, -.03, dob=.06); brazo(c, 'Right', .205, -.03, dob=.06); suelta(c, 'Left', .38); return suelta(c, 'Right', .38)
def cara_mano(c, x, y, z):
    G, X = c.fk(); h = p.b('Head'); B = G[:, h]@p.R0[h].T; return X[:, h]+np.einsum('fij,fj->fi', B, pil([np.broadcast_to(x, len(c)), np.broadcast_to(y, len(c)), np.broadcast_to(z, len(c))]))
def mascara():
    """se desata la máscara por detrás, se la quita con las dos manos y la mira; la izquierda se queda con ella"""
    n = 168; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); a = C(n, (0, 0.), (.15, 0.), (1.0, 1.), (T_, 1.)); f = C(n, (0, 0.), (1.75, 0.), (2.25, 1.), (T_, 1.)); b = C(n, (0, 0.), (MASCARA_T, 0.), (3.35, 1.), (T_, 1.)); s_ = C(n, (0, 0.), (4.45, 0.), (5.35, 1.), (T_, 1.)); nu = np.sin(t*TAU*2.3)*np.clip(a-f, 0, 1)*(t > .9); r = np.sin(t*TAU/2.8); hb = p.b('Head'); H0 = p.H[hb]
    c.h[:, 2] += -.022-b*.012; cuerpo(c, 2, (4+a*3+b*3, 6+a*4+b*4, 6+a*2+b*3+r*.7), 0., 0.); cabeza(c, 10+a*(1-f)*20-f*4+b*21-s_*24, b*3-s_*3, nu*1.5, .95); pie_a(c, 'Left', .03, -.03); pie_a(c, 'Right', .04, .03); libres(c); F_, B_, S_ = f[:, None], b[:, None], s_[:, None]
    for s in SG:
        z = SG[s]; nuca = cara_mano(c, z*(.055+nu*.006*z), .125+nu*.008, .075+nu*.01); lado = cara_mano(c, z*.118, -.115, .055); baj = V([z*.118, -.40, 1.24])+(0*F_); q = nuca*(1-F_)+(lado*(1-B_)+baj*B_)*F_; q = q+np.sin(f*np.pi)[:, None]*V([z*.09, -.02, .0]); so = a if s == 'Left' else a*(1-s_)
        d = V([-z*.75, .30, .45])*(1-F_)+(V([-z*.10, -.35, .93])*(1-B_)+V([-z*.12, -.86, .48])*B_)*F_; pa = V([-z*.30, -.95, .0])*(1-F_)+V([-z*.97, .05, -.05])*F_
        if s == 'Left': q = q*(1-S_)+V([.27, -.10, .93])*S_; d = d*(1-S_)+V([.05, -.25, -.97])*S_; pa = pa*(1-S_)+V([-.95, .2, .05])*S_
        lleva(c, s, so, q, d, pa, V([z*.95, .1, -.25+.0]), (z*.06, -.10, .02)); g = .42*a*(1-f)+nu*.10+f*.34; g = np.where(t < .2, .38, g) if s == 'Left' else g*(1-s_)+.38*s_; c.dedos(s, {'Index': g, 'Middle': g*1.03, 'Ring': g*1.08, 'Pinky': g*1.12, 'Thumb': g*.9}, 4)
    limita(c, 'Left', 48.); return limita(c, 'Right', 48.)
ABRAZO_Y = .40       # a cuánto está ella (de raíz a raíz)
def _abrazo(c, k, r):
    n = len(c); hk = p.H[p.b('Hips')]; c.h[:, 2] += -.022-k*.085; c.h[:, 1] += -k*.035; c.h[:, 0] += k*.055; cuerpo(c, 2+k*9, (4+k*7, 6+k*9, 6+k*7+r*.8), 0., -k*11); cabeza(c, 10+k*12+r*.4, -k*21, k*17, .95); pie_a(c, 'Left', .04, -.05-k*.06); pie_a(c, 'Right', .06, .03, 0., 0.); libres(c); Y = -ABRAZO_Y
    for s, q, d, pa in (('Left', (-.055, Y-.135, 1.315), (-.96, .02, .22), (.05, .99, -.05)), ('Right', (.075, Y-.125, 1.13), (.97, .02, .10), (-.05, .99, .05))): z = SG[s]; lleva(c, s, k, V(q)+pil([0*r, -r*.003, r*.003]), d, pa, V([z*.95, .15, -.35]), (z*.24, -.06, .02)); g = .38*(1-k)+.13*k+0*r; c.dedos(s, {'Index': g, 'Middle': g, 'Ring': g*1.05, 'Pinky': g*1.1, 'Thumb': g*.7}, 7)
    limita(c, 'Left', 45.); return limita(c, 'Right', 45.)
def abraza():
    """da el último medio paso con los brazos y la rodea entera; la cabeza, en su hombro"""
    n = 66; t = np.arange(n)/30.; return _abrazo(p.quieto(n), C(n, (0, 0.), (.2, 0.), (1.75, 1.), (n/30., 1.)), np.sin(t*TAU/3.)*C(n, (0, 0.), (1.9, 0.), (n/30., .0)))
def abrazado():
    n = 180; t = np.arange(n)/30.; return _abrazo(p.quieto(n), np.ones(n), np.sin(t*TAU/3.)+.35*np.sin(t*TAU*1.5)*np.clip(np.sin(t*TAU/6.), 0, 1))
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
# ================================================================================================= vida: otros andares y manías
HOMBRO = (-.265, -.215, 1.335)      # el puño cuando lleva el arma al hombro
def _arma_en(c, pos, eje, polo, k=1.):
    """el arma respecto al pecho: sigue su vaivén al andar"""
    G, X = c.fk(); i = p.b('Spine2'); B = G[:, i]@p.R0[i].T; o = X[:, i]; w = lambda q: np.einsum('fij,j->fi', B, V(q, float)); return empuna(c, k, o+w(V(pos, float)-p.H[i]), w(eje), w(polo))
def pasea():
    """sin prisa, con el arma al hombro, como quien vuelve del campo"""
    c = anda(False); n = len(c); v = c.vel; cuerpo(c, 0, (-1, -2, -1), 0, 0); cabeza(c, 4, 5+onda(n, 1, .6)*2, onda(n, 1, .2)*3, .8); _arma_en(c, HOMBRO, (-.17, .88, .44), (-.75, .1, -.8)); c.vel = v; return fin(c, 1.)
def arrastra():
    """anda ladeado, con el brazo caído hacia atrás y el arma arañando el suelo"""
    c = anda(False); n = len(c); v = c.vel; cuerpo(c, 1, (2, 3, 3), -5, -4+onda(n, 1, .3)*1.5); cabeza(c, 15, -9+onda(n, 1, .9)*2, 0, .9); mira_suelo = 0
    empuna(c, 1., pil([-.37+0*np.arange(n), .13+onda(n, 1, .5, .02), .80+0*np.arange(n)]), (-.10, .80, -.55), (-.55, 1., .1)); limita(c, 'Right', 40.); coge(c, 'Right', MANGO)
    # cogida por el final del mango (en el juego el arma se corre 24 cm por el puño: GwDamianModelo): la hoja va por el suelo
    P, E, F = donde(c, 'Right'); L_ = .24+ARRASTRA_L; z = np.clip((P[:, 2]-.012)/L_, .2, .995); arma_a(c, np.stack([-.12+0*z, np.sqrt(1-z**2), -z], -1)); P, E, F = donde(c, 'Right'); q = (P+E*L_)[:, 2]; print('   punta del arma: de %.0f a %.0f mm del suelo, %.0f cm detrás' % (q.min()*1000, q.max()*1000, (P+E*L_)[:, 1].mean()*100)); c.vel = v; return c
ARRASTRA_L = .60       # del puño a lo más lejano de la hoja del hacha
def arma_a(c, eje):
    """el arma sola gira en el puño hasta apuntar a eje"""
    P, E, F = donde(c, 'Right'); i = p.b('arma_Right'); G, _ = c.fk(); return c.pon(i, entre(E, N(np.broadcast_to(eje, E.shape)))@G[:, i], G)
def furia():
    """a zancadas, la cabeza metida entre los hombros y los puños cerrados: ya no busca, va"""
    c = recto('07_04', 1, 118, 1.42); c = dos_pasos(c, 10, 17, 4); c.lazo = True; n = len(c); estira_codo(c, .3); cuerpo(c, 5, (5, 7, 7), onda(n, 1, .2)*3, 0); c.h[:, 2] -= .015; botas(c); suelo(c); alarga(c, 1.22); suelo(c); zancada(c); planta(c, .03, 2); G, X = c.fk(); c.h[:, 2] += max(0., -min((X[:, p.b(s+'ToeBase')][:, 2]-p.H[p.b(s+'ToeBase')][2]).min() for s in SG)); planta(c, .035, 2)
    for s in SG: c.gira(s+'Shoulder', 'y', SG[s]*-9)
    cabeza(c, 13, onda(n, 1, .4)*3, 0, .92); puno(c, 'Left', .95); calma_brazo(c, 'Right', .8); mano_baja(c, fuera=.6); return coge(c, 'Right', MANGO)
def rasca():
    """la máscara le pica por dentro: se para, mete los dedos por el borde, se rasca con rabia y sacude la cabeza"""
    n = 150; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); m = C(n, (0, 0.), (.35, 0.), (1.05, 1.), (3.55, 1.), (4.2, 0.), (T_, 0.)); f = np.sin(t*TAU*4.2)*C(n, (0, 0.), (1.15, 0.), (1.3, 1.), (1.9, .6), (2.1, 0.), (2.35, 0.), (2.5, 1.3), (3.4, 1.2), (3.55, 0.), (T_, 0.)); sa = np.sin(t*TAU*3.1)*C(n, (0, 0.), (3.75, 0.), (3.9, 1.), (4.3, .7), (4.6, 0.), (T_, 0.)); r = np.sin(t*TAU/2.6)
    c.h[:, 2] -= .022; cuerpo(c, 2+m*3, (3+m*3, 5+m*4, 6+m*3+r*.7), m*6, m*-3); cabeza(c, 9+m*9+f*1.2, m*15+f*1.5+sa*6, m*9+sa*13, .95); pie_a(c, 'Left', .03, .05); pie_a(c, 'Right', .04, -.05); cuelgan(c)
    q = cara_mano(c, .098+f*.004, -.055+f*.006, -.035+f*.022); lleva(c, 'Left', m, q, V([-.50, .12, .85]), V([-.80, .15, -.45]), (.8, -.35, -.6), (.05, -.10, .02)); g = .38*(1-m)+m*(.42+f*.12); c.dedos('Left', {'Index': g, 'Middle': g*1.05, 'Ring': g*1.1, 'Pinky': g*1.15, 'Thumb': g*.7}, 5); limita(c, 'Left', 50.); return fin(c)
def olfatea():
    """levanta la cara y huele el aire: tres veces cortas, un lado, el otro, y una larga con los hombros arriba"""
    n = 138; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); a = C(n, (0, 0.), (.2, 0.), (.75, 1.), (3.8, 1.), (4.4, 0.), (T_, 0.)); s_ = sum(np.exp(-((t-x)/.085)**2) for x in (.95, 1.25, 1.55, 2.35, 2.62)); l = C(n, (0, 0.), (2.85, 0.), (3.5, 1.), (3.75, 1.), (4.25, 0.), (T_, 0.)); g = C(n, (0, 0.), (.5, 0.), (.9, 30.), (1.7, 34.), (2.25, -30.), (2.8, -26.), (3.3, -4.), (T_, 0.))
    c.h[:, 2] += -.022+l*.012; c.h[:, 1] += -a*.03; cuerpo(c, 2+a*2, (3, 5-a*2-l*3-s_*1.2, 6-a*3-l*4-s_*1.5), g*.35, 0.); cabeza(c, 9-a*24-s_*4-l*5, -g*.20, g, .96)
    for s in SG: c.gira(s+'Shoulder', 'y', SG[s]*-(l*8+s_*2.5))
    pie_a(c, 'Left', .03, -.05); pie_a(c, 'Right', .05, .05); cuelgan(c); dedos_a(c, 'Left', (0, .38), (.7, .22), (3.4, .16), (T_, .38)); return fin(c)
RABIA_T = (.62, 1.16)
def rabia():
    """te ha perdido: dos puñetazos a la pared (a 62 cm), apoya la frente en el puño, respira y se vuelve"""
    n = 126; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); A, B2 = RABIA_T; e = C(n, (0, 0.), (A-.24, -.8), (A, 1.), (A+.14, .85), (B2-.22, -1.), (B2, 1.), (B2+.2, .95), (3.0, .95), (3.6, 0.), (T_, 0.)); m = C(n, (0, 0.), (.18, 1.), (3.0, 1.), (3.65, 0.), (T_, 0.)); im = sum(np.exp(-np.maximum(t-x, 0)*15)*(t >= x) for x in (A, B2)); ap = C(n, (0, 0.), (B2+.25, 0.), (1.9, 1.), (2.85, 1.), (3.4, 0.), (T_, 0.)); r = np.sin(t*TAU/.95)*ap
    c.h[:, 1] += -np.clip(e, -1, 1)*.075-ap*.03; c.h[:, 2] += -.022-m*.03-r*.004; cuerpo(c, 2+m*4, (3+m*3+np.clip(e, 0, 1)*3, 5+m*3+ap*4, 6+m*2+ap*4+r*1.8), -e*17+im*3, ap*3); cabeza(c, 9+m*5+ap*17-im*8, ap*-6, 0, .95)
    pie_a(c, 'Left', .03, -.09-m*.05); pie_a(c, 'Right', .05, .09+m*.06, 0., m*10); cuelgan(c); E_ = np.clip((e+1)/2, 0, 1)[:, None]; q = V([.30, -.30, 1.50])*(1-E_)+V([.10, -.585, 1.42])*E_; q[:, 1] += im*.012
    lleva(c, 'Left', m, q, V([-.05, -.35, .94])*(1-E_)+V([-.12, -.72, .68])*E_, V([-.55, -.80, -.2])*(1-E_)+V([-.45, -.62, -.62])*E_, (.95, .25, -.45), (.05, -.05, .05)); puno(c, 'Left', .38+(1-.38)*m*.98); limita(c, 'Left', 45.); return fin(c)
def _con_plato(c, sube_=0.):
    """la izquierda delante, con el plato: el codo pegado y la mano quieta aunque el cuerpo ande"""
    n = len(c); v = getattr(c, 'vel', 0.); ra = getattr(c, 'rampa', None); G, X = c.fk(); i = p.b('Spine2'); B = G[:, i]@p.R0[i].T; o = X[:, i]; q = o+np.einsum('fij,j->fi', B, V([.155, -.40, 1.10+sube_])-p.H[i]); q = q*.35+q.mean(0)*.65; lleva(c, 'Left', 1., q, V([-.35, -.93, .05]), V([-.05, .05, .99]), (.9, .5, -.5)); c.dedos('Left', {'Index': .26, 'Middle': .28, 'Ring': .30, 'Pinky': .30, 'Thumb': .30}, 7); limita(c, 'Left', 50.); c.vel = v
    if ra is not None: c.rampa = ra
    return c
def anda_lleva(): c = anda(); v = c.vel; cabeza(c, 13, 0, 0, .8); c.vel = v; return _con_plato(c)
def sube_lleva(): return _con_plato(sube(), .02)
def baja_lleva(): return _con_plato(baja(), .02)
LLAMA_T = (.95, 1.35, 1.75)
def llama():
    """tres golpes con los nudillos en la puerta (a 60 cm), acerca la cabeza y espera"""
    n = 126; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); m = C(n, (0, 0.), (.2, 0.), (.75, 1.), (1.95, 1.), (2.6, 0.), (T_, 0.)); go = sum(np.exp(-((t-x)/.055)**2) for x in LLAMA_T); at = sum(np.exp(-((t-x+.17)/.07)**2) for x in LLAMA_T); e = C(n, (0, 0.), (2.1, 0.), (2.8, 1.), (3.6, 1.), (T_, 0.)); r = np.sin(t*TAU/2.6)
    c.h[:, 2] -= .022; c.h[:, 1] += -m*.03-e*.03; cuerpo(c, 2+m*2+e*2, (3+m, 5+m*2+e*2, 6+m+e+r*.6), -m*10-e*6, 0.); cabeza(c, 12+e*4, -e*14, -e*26, .95); pie_a(c, 'Left', .03, -.04); pie_a(c, 'Right', .05, .05); cuelgan(c)
    lleva(c, 'Left', m, pil([.17+0*t, -.465-go*.052+at*.045, 1.38+at*.01]), V([-.18, -.62, .76]), V([-.55, -.60, -.55]), (.95, .25, -.55), (.03, -.04, .02)); puno(c, 'Left', .38+(.86-.38)*m); limita(c, 'Left', 50.); return fin(c)
def cena():
    """sentado en el suelo como un niño, con el plato delante: come con la mano, por debajo de la máscara, y a ratos se para a escuchar la puerta"""
    n = 270; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); hk = p.H[p.b('Hips')]; m = C(n, (0, 0.), (.5, 0.), (1.15, 1.), (1.7, 1.), (2.3, 0.), (3.0, 0.), (3.6, 1.), (4.2, 1.), (4.8, 0.), (T_, 0.)); es = C(n, (0, 0.), (5.0, 0.), (5.7, 1.), (7.6, 1.), (8.3, 0.), (T_, 0.)); ma = np.sin(t*TAU*1.7)*(1-es)*C(n, (0, .6), (1.2, .2), (1.9, 1.), (3.0, .8), (3.6, .2), (4.4, 1.), (T_, .6)); r = onda(n, 3); w = onda(n, 1, .6)
    c.h[:, 2] = .185+r*.002; c.h[:, 1] = hk[1]+.10; c.h[:, 0] += w*.010; cuerpo(c, -9+m*3, (13+m*3+r*.6, 15+m*4+r*.7, 11+m*3), es*8, w*1.5); cabeza(c, 30-m*6-es*22+ma*1.3, es*11+w*2, es*9, .95)
    for s, x, y, z, gi in (('Left', -.04, -.34, .165, 62), ('Right', .06, -.45, .128, 58)): c.ik(s, 'pie', V([x, hk[1]+.10+y, z]), 1., polo=V([SG[s]*1., -.42, .42]), orienta=rot([0, 0, 1.], np.radians(np.full(n, -SG[s]*gi)))@rot([0, 1., 0], np.radians(np.full(n, SG[s]*58.)))@p.R0[p.b(s+'Foot')])
    cuelgan(c); hy = hk[1]+.10; bo = cara_mano(c, .030, -.165, -.075); M = m[:, None]; q = V([.16, hy-.56, .20])*(1-M)+bo*M
    lleva(c, 'Left', 1., q, V([-.25, -.72, -.65])*(1-M)+V([-.72, .30, .62])*M, V([-.25, .45, -.85])*(1-M)+V([-.25, .92, -.30])*M, V([.9, .3, -.5])); g = C(n, (0, .30), (.35, .60), (1.4, .60), (1.75, .34), (2.7, .30), (3.0, .60), (3.9, .60), (4.3, .34), (T_, .30)); c.dedos('Left', {'Index': g, 'Middle': g*1.02, 'Ring': g*1.08, 'Pinky': g*1.1, 'Thumb': g*.8}, 5); limita(c, 'Left', 55.)
    empuna(c, 1., V([-.44, hy-.20, .10])+0*pil([t, t, t]), (.10, -1., .0), (-.9, .5, .3)); fin(c, 1.); c.tumba = True; return apoya_arma(c, 1.)
# ================================================================================================= las tareas de la casa (actualización 7)
CORTA_T = (.62, 1.50, 2.38)
def corta():
    """ante la mesa: la izquierda sujeta la carne, el arma cae tres veces, aparta lo cortado con el canto de la mano y vuelve"""
    n = 156; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); pts = [(0, .15)]
    for x in CORTA_T: pts += [(x-.30, 1.), (x-.20, 1.), (x-.02, 0.), (x+.16, 0.)]
    u = C(n, *pts, (3.0, .12), (4.6, .12), (T_, .15)); gp = sum(np.exp(-((t-x)/.05)**2) for x in CORTA_T); ba = C(n, (0, 0.), (2.7, 0.), (3.15, 1.), (3.55, 1.), (4.1, 2.), (4.75, 0.), (T_, 0.)); r = onda(n, 2); c.h[:, 2] += -.026-gp*.008; c.h[:, 1] += -.035
    cuerpo(c, 6-u*2+gp*2, (7-u*2+gp*2, 9-u*3+gp*2, 7-u*2+r*.6), u*-9+4, -2); cabeza(c, 30-u*4+r*.6, 5, 5+C(n, (0, 0.), (2.8, 0.), (3.4, 9.), (4.6, 0.), (T_, 0.)), .95); pie_a(c, 'Left', .04, -.05); pie_a(c, 'Right', .06, .07, 0., 3); cuelgan(c); U = u[:, None]
    empuna(c, 1., V([-.30, -.45, 1.065])*(1-U)+V([-.30, -.29, 1.36])*U, N(V([.90, -.40, -.10])*(1-U)+V([.42, -.22, .88])*U), V([-.50, .90, -.22])*(1-U)+V([-.75, .60, -.45])*U)
    a1 = np.clip(ba, 0, 1)[:, None]; a2 = np.clip(ba-1, 0, 1)[:, None]; q = V([.43, -.50, .985])*(1-a1)+V([.20, -.60, .965])*a1; q = q*(1-a2)+V([.47, -.56, .965])*a2+pil([0*t, 0*t, gp*.012+np.sin(np.clip(ba, 0, 1)*np.pi)*.035])
    lleva(c, 'Left', 1., q, V([-.34, -.86, -.38])*(1-a1)+V([-.35, -.92, -.10])*a1, V([-.22, .34, -.91])*(1-a1)+V([.55*1, .12, -.82])*a1, (.92, .35, -.35)); g = C(n, (0, .52), (2.6, .52), (3.0, .16), (4.3, .16), (4.8, .52), (T_, .52)); c.dedos('Left', {'Index': g, 'Middle': g*1.03, 'Ring': g*1.08, 'Pinky': g*1.1, 'Thumb': g*.75}, 4); limita(c, 'Left', 52.); fin(c, 1.); P, E, F = donde(c, 'Right'); i = p.b('arma_Right'); G, _ = c.fk(); F2 = N(V([0, 0, -1.])-E*(E@V([0, 0, -1.]))[:, None]); c.pon(i, mezcla(G[:, i], entre(F, F2)@G[:, i], 1-u*.75), G); return c
POSA_T = .92          # cuándo suelta el arma, apoyada en el mueble (a 32 cm)
def posa():
    """apoya el arma en el mueble que tiene delante, de pie, y la suelta: acaba con las dos manos libres"""
    n = 48; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); k = C(n, (0, 0.), (.12, 0.), (.78, 1.), (1.0, 1.), (T_, 0.)); s_ = C(n, (0, 0.), (POSA_T, 0.), (1.45, 1.), (T_, 1.)); c.h[:, 2] += -.022-k*.045; c.h[:, 0] += -k*.03; cuerpo(c, 2+k*8, (3+k*3, 5+k*3, 6+k*2), k*-14, k*7); cabeza(c, 10+k*14, k*-7, k*-22, .95); pie_a(c, 'Left', .03, .03); pie_a(c, 'Right', .05, -.02, 0., k*8); L0 = c.copia(); cuelgan(c)
    empuna(c, np.where(t <= POSA_T, k, 1.), V([-.43, -.19, .62]), (0, .33, -.945), (-.8, .8, .2)); fin(c, k); libres(L0); w = p.b('RightShoulder'); S_ = s_
    for q in ('RightShoulder', 'RightArm', 'ArmTwist', 'RightForeArm', 'RightHand', 'RightHandIndex1', 'RightHandIndex2', 'RightHandIndex3', 'RightHandMiddle1', 'RightHandMiddle2', 'RightHandMiddle3', 'RightHandRing1', 'RightHandRing2', 'RightHandRing3', 'RightHandPinky1', 'RightHandPinky2', 'RightHandPinky3', 'RightHandThumb1', 'RightHandThumb2', 'RightHandThumb3'):
        i = p.b(q)
        if i >= 0: c.L[:, i] = mezcla(c.L[:, i], L0.L[:, i], S_)
    return c
def _mano_sola(c, s, g, pul=.8, abre=4): return c.dedos(s, {'Index': g, 'Middle': g*1.03, 'Ring': g*1.08, 'Pinky': g*1.12, 'Thumb': g*pul}, abre)
def friega():
    """en el fregadero, sin el arma: la izquierda tiene el plato, la derecha frota en redondo; cada tanto lo mete en el agua y lo mira"""
    n = 168; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); en = C(n, (0, 0.), (3.3, 0.), (3.75, 1.), (4.2, 1.), (4.8, 0.), (T_, 0.)); fr = C(n, (0, 1.), (3.1, 1.), (3.4, 0.), (4.9, 0.), (5.2, 1.), (T_, 1.)); f = t*TAU*(8/T_); r = onda(n, 2); x_, y_ = np.cos(f)*.045*fr, np.sin(f)*.035*fr; c.h[:, 2] += -.028; c.h[:, 1] += -.035; c.h[:, 0] += np.cos(f)*.003*fr
    cuerpo(c, 8+en*2, (8+en, 10+en*2+y_*20, 8+r*.6), x_*30, 1); cabeza(c, 34-C(n, (0, 0.), (4.2, 0.), (4.6, 9.), (5.0, 9.), (5.4, 0.), (T_, 0.))+r*.6, -3, 2, .95); pie_a(c, 'Left', .04, -.04); pie_a(c, 'Right', .05, .05); libres(c); pl = pil([.095+0*t+x_*.12, -.565+y_*.1, 1.0-en*.085+np.sin(np.clip((t-4.2)/.8, 0, 1)*np.pi)*.05])
    lleva(c, 'Left', 1., pl+V([.10, .035, -.015]), V([-.72, -.62, .02]), V([-.10, .10, .99]), (.92, .45, -.45)); _mano_sola(c, 'Left', .30+0*t, .9)
    lleva(c, 'Right', 1., pl+pil([-.075+x_+(1-fr)*-.10, .075+y_, .045+(1-fr)*.03]), V([.42, -.86, -.24]), V([.12, .10, -.98]), (-.92, .45, -.35)); _mano_sola(c, 'Right', .24+0*t); limita(c, 'Left', 52.); return limita(c, 'Right', 52.)
def llena():
    """ante la olla, sin el arma: el plato en la izquierda; mete el cucharón, lo saca despacio para que escurra y lo vuelca en el plato"""
    n = 126; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); m = C(n, (0, 0.), (.95, 0.), (1.75, 1.), (2.6, 1.), (3.4, 0.), (T_, 0.)); ho = C(n, (0, 0.), (.15, 0.), (.50, 1.), (.75, 1.), (1.25, -.7), (1.9, -.45), (2.6, -.5), (3.4, -.35), (T_, 0.)); vu = C(n, (0, 0.), (1.85, 0.), (2.15, 1.), (2.5, 1.), (2.8, 0.), (T_, 0.)); r = onda(n, 1); M = m[:, None]; W = vu[:, None]; c.h[:, 2] += -.022; c.h[:, 1] += -.025
    cuerpo(c, 4+ho, (5+ho, 7+ho*1.5, 7+r*.6), m*9-4, 0.); cabeza(c, 27+r+m*2, 3, -3+m*9, .95); pie_a(c, 'Left', .03, .04); pie_a(c, 'Right', .05, -.05); libres(c)
    lleva(c, 'Left', 1., V([.30, -.43, 1.05])+pil([0*t, 0*t, vu*-.006]), V([-.58, -.81, .02]), V([-.05, .05, .99]), (.9, .5, -.6)); _mano_sola(c, 'Left', .28+0*t, .9)
    q = V([-.13, -.47, 1.24])*(1-M)+V([.05, -.40, 1.26])*M+pil([0*t, 0*t, ho*-.07]); empuna(c, 1., q, N(V([.10, -.42, -.90])*(1-M)+V([.62, -.45, -.62])*M+V([.35, .0, .35])*W), (-.75, .7, -.5)); limita(c, 'Right', 48.); coge(c, 'Right', MANGO); return limita(c, 'Left', 50.)
RECOGE_T = 1.95       # cuándo lo tiene cogido
def recoge_():
    """se agacha, mete los dedos por debajo del plato y se levanta con él, mirando la puerta"""
    n = 126; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); k = C(n, (0, 0.), (.25, 0.), (1.45, 1.), (2.1, 1.), (3.5, 0.), (T_, 0.)); hk = p.H[p.b('Hips')]; c.h[:, 2] = hk[2]-.022-k*.50; c.h[:, 1] = hk[1]+k*.10; cuerpo(c, 2+k*26, (3+k*10, 5+k*12, 6+k*8), 0., 0.); cabeza(c, 14+k*10-C(n, (0, 0.), (2.3, 0.), (3.1, 16.), (3.7, 0.), (T_, 0.)), 0, 0, .95)
    pie_a(c, 'Left', .04, -.06-k*.08); pie_a(c, 'Right', .05, .02+k*.16, 0., k*38, polo=V([-.35, -1., -.1])); cuelgan(c); m = C(n, (0, 0.), (.35, 0.), (1.5, 1.), (T_, 1.)); K = k[:, None]; ap = C(n, (0, .10), (1.35, .10), (1.75, .035), (RECOGE_T, .0), (T_, 0.)); q = V([.12, -.44, 1.08])*(1-K)+V([.10, -.62, .13])*K+pil([ap*.9, 0*t, ap*-.35])
    lleva(c, 'Left', m, q, V([-.35, -.93, .0]), V([-.05, .05, .99]), (.9, .5, -.5)); g = C(n, (0, .38), (1.2, .06), (1.7, .06), (RECOGE_T, .28), (T_, .28)); _mano_sola(c, 'Left', g, .9, 6); empuna(c, k, V([-.40, -.10, .42]), (-.15, -.97, -.12), (-.9, .7, .2)); return fin(c, k)
APAGA_T = .62
def apaga():
    """el interruptor de la pared (a 52 cm, a 1,25 de alto): lo baja con el pulgar y el índice y mira la lámpara"""
    n = 48; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); k = C(n, (0, 0.), (.05, 0.), (.50, 1.), (.78, 1.), (1.3, 0.), (T_, 0.)); to = C(n, (0, 0.), (APAGA_T-.10, 0.), (APAGA_T, 1.), (T_, 1.)); c.h[:, 2] += -.022; c.h[:, 1] += -k*.03; cuerpo(c, 2+k*2, (3+k, 5+k*2, 6+k), k*-12, k*-3); cabeza(c, 10-C(n, (0, 0.), (.75, 0.), (1.1, 20.), (1.4, 18.), (T_, 8.)), k*-4, k*-6+C(n, (0, 0.), (.8, 0.), (1.15, 22.), (T_, 10.)), .95); pie_a(c, 'Left', .03, -.04); pie_a(c, 'Right', .04, .05); cuelgan(c)
    lleva(c, 'Left', k, V([.055, -.405, 1.275])+pil([0*t, 0*t, -to*.055]), V([-.12, -.95, .28]), V([-.35, .10, -.93]), (.9, .4, -.7), (.03, -.05, .02)); g = .38*(1-k)+.55*k; c.dedos('Left', {'Index': .38*(1-k)+.12*k, 'Middle': g, 'Ring': g*1.1, 'Pinky': g*1.15, 'Thumb': .3}, 4); limita(c, 'Left', 50.); return fin(c)
CIERRA_T = .50
def cierra_p():
    """cierra una puerta que se había quedado abierta: coge el canto, la lleva hasta el marco y apoya la palma un momento, escuchando"""
    n = 66; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); k = C(n, (0, 0.), (.05, 0.), (.45, 1.), (1.65, 1.), (2.1, 0.), (T_, 0.)); j = C(n, (0, 0.), (CIERRA_T, 0.), (1.25, 1.), (T_, 1.)); J = j[:, None]; c.h[:, 2] += -.022-k*.01; c.h[:, 1] += -j*k*.07; cuerpo(c, 2+j*k*4, (3+k, 5+k*2, 6+k*2), C(n, (0, 0.), (.45, 16.), (1.25, -14.), (1.7, -12.), (T_, 0.)), 0.); cabeza(c, 11, j*k*-9, C(n, (0, 0.), (.45, 18.), (1.2, 0.), (1.5, -16.), (T_, -4.)), .95); pie_a(c, 'Left', .03, .05); pie_a(c, 'Right', .04, -.05); cuelgan(c)
    lleva(c, 'Left', k, V([.47, -.36, 1.10])*(1-J)+V([.13, -.56, 1.14])*J+pil([np.sin(j*np.pi)*.06, 0*t, 0*t]), V([.05, -.80, .60])*(1-J)+V([-.10, -.42, .90])*J, V([-.85, -.50, .10])*(1-J)+V([-.12, -.98, .10])*J, (.95, .4, -.5), (.03, -.02, .03)); g = C(n, (0, .38), (.35, .14), (CIERRA_T, .34), (1.0, .12), (1.7, .10), (T_, .38)); _mano_sola(c, 'Left', g, .7, 7); limita(c, 'Left', 55.); return fin(c)
JALA_T = (.72, 1.32)
def jala():
    """coge la cadena de la puerta y tira dos veces, fuerte; luego la deja caer y escucha"""
    n = 96; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); k = C(n, (0, 0.), (.1, 0.), (.55, 1.), (1.7, 1.), (2.3, 0.), (T_, 0.)); ti = sum(np.exp(-((t-x)/.10)**2) for x in JALA_T); c.h[:, 2] += -.022-k*.02; c.h[:, 1] += -k*.03+ti*.05; cuerpo(c, 2+k*4-ti*6, (3+k*2-ti*2, 5+k*3-ti*3, 6+k*2), k*-10+ti*13, 0.); cabeza(c, 14+k*6-ti*3, C(n, (0, 0.), (2.0, 0.), (2.5, 11.), (T_, 8.)), 0, .95); pie_a(c, 'Left', .03, -.08); pie_a(c, 'Right', .05, .09, 0., 3); cuelgan(c)
    lleva(c, 'Left', k, V([.05, -.52, 1.16])+pil([ti*.03, ti*.13, ti*.02]), V([-.35, -.92, -.10]), V([-.55, .20, -.80]), (.9, .45, -.55), (.03, -.04, .02)); g = C(n, (0, .38), (.4, .15), (.6, .82), (1.6, .82), (1.8, .25), (T_, .38)); _mano_sola(c, 'Left', g, .8); limita(c, 'Left', 50.); return fin(c)
TODAS = {'quieto': (quieto, 1), 'anda': (anda, 1), 'corre': (corre, 1), 'busca': (busca, 1), 'golpe': (golpe, 0), 'golpe_2': (golpe_2, 0), 'dolor': (dolor, 0), 'sierra_quieto': (sierra_quieto, 1), 'sierra_anda': (sierra_anda, 1), 'sierra_corre': (sierra_corre, 1), 'sierra_corta': (sierra_corta, 0),
    'descubre': (descubre, 0), 'escucha': (escucha, 0), 'saca': (saca, 0), 'agacha': (agacha, 0), 'abre': (abre, 0), 'patada': (patada, 0), 'hombro': (hombro, 0), 'sube': (sube, 1), 'sube_corre': (sube_corre, 1), 'baja': (baja, 1), 'atrapa': (atrapa, 0),
    'cae': (cae, 0), 'levanta': (levanta, 0), 'cepo': (cepo, 1), 'chispa': (chispa, 1), 'ciego': (ciego, 1), 'cojo': (cojo, 1),
    'sentado': (sentado, 1), 'dormido': (dormido, 1), 'sirve': (sirve, 1), 'afila': (afila, 1), 'deja': (deja, 0), 'mascara': (mascara, 0), 'abraza': (abraza, 0), 'abrazado': (abrazado, 1),
    'pasea': (pasea, 1), 'arrastra': (arrastra, 1), 'furia': (furia, 1), 'rasca': (rasca, 0), 'olfatea': (olfatea, 0), 'rabia': (rabia, 0),
    'anda_lleva': (anda_lleva, 1), 'sube_lleva': (sube_lleva, 1), 'baja_lleva': (baja_lleva, 1), 'llama': (llama, 0), 'cena': (cena, 1),
    'corta': (corta, 1), 'posa': (posa, 0), 'friega': (friega, 1), 'llena': (llena, 1), 'recoge': (recoge_, 0), 'apaga': (apaga, 0), 'cierra': (cierra_p, 0), 'jala': (jala, 0)}
GRUESO = {'anda': .78, 'anda_2': .78, 'anda_3': .78, 'pasea': .78, 'arrastra': .78, 'anda_lleva': .78}                                                      # la manga cede contra el costado al caminar
DOS_MANOS = ('golpe_2', 'sierra_quieto', 'sierra_anda', 'sierra_corre', 'sierra_corta')
LIBRES = ('patada', 'agacha', 'hombro', 'sube', 'sube_corre', 'baja', 'descubre', 'cae', 'levanta', 'cepo', 'chispa', 'ciego', 'sentado', 'dormido', 'sirve', 'afila', 'deja', 'mascara', 'abraza', 'abrazado', 'rasca', 'olfatea', 'rabia', 'sube_lleva', 'baja_lleva', 'llama', 'cena', 'corta', 'posa', 'friega', 'llena', 'recoge', 'apaga', 'cierra', 'jala')      # aquí el tobillo ya va puesto a mano
# ================================================================================================= que no parezca una máquina (28 dic 2026)
def _yaw(c):
    G, _ = c.fk(); i = p.b('Hips'); f = (G[:, i]@p.R0[i].T)@V([0, -1., 0]); return np.unwrap(np.arctan2(f[:, 0], -f[:, 1]))
def _sin_yaw(c, an):
    """le quita al cuerpo entero el giro an (radianes, curva) alrededor de su eje"""
    i = p.b('Hips'); G, _ = c.fk(); R = rot([0, 0, 1.], -an); c.L[:, i] = np.swapaxes(p.R0[i][None], 1, 2)@R@G[:, i]; d = c.h-[*p.H[i][:2], 0]; d[:, 2] = c.h[:, 2]; c.h[:, :2] = p.H[i][:2]+np.einsum('fij,fj->fi', R, d*[1, 1, 0])[:, :2]; return c
GIRO_W = {}
def _gira_sitio(nom, a, b):
    """dar la vuelta en el sitio (CMU 69, una persona que gira a pasitos): un trozo que encaje consigo mismo, con el giro quitado; lo pone el juego"""
    c = p.captura(nom, a, b, 1., gira=0.); an = _yaw(c); c.h[:, :2] -= np.linspace(0, 1, len(c))[:, None]*(c.h[-1, :2]-c.h[0, :2]); an0 = an.copy(); from scipy.ndimage import gaussian_filter1d as gf
    c = _sin_yaw(c, gf(an, 11, mode='nearest')); G, X = c.fk(); k = [p.b(q) for q in ('LeftFoot', 'RightFoot', 'LeftToeBase', 'RightToeBase', 'LeftLeg', 'RightLeg', 'LeftHand', 'RightHand')]; Y = X[:, k]-c.h[:, None]; m = 6
    mej = min(((np.abs(Y[u:u+m]-Y[u+T:u+T+m]).mean()+.35*abs(abs(an0[u+T]-an0[u])-np.pi/2), u, T) for T in range(26, 62) for u in range(0, len(c)-T-m)), key=lambda q: q[0]); _, u, T = mej; w = (an0[u+T]-an0[u])/(T/30.); GIRO_W[nom] = w; print('   GIRO', nom, 'trozo', u, T, 'rad/s %.2f' % w, 'error %.3f' % mej[0])
    c = c.recorta(u, u+T+m).bucle(m); c.lazo = True; estira_codo(c, .45); [c.gira(q+'Arm', 'y', -SG[q]*3) for q in SG]; botas(c); suelo(c); c.gira('Spine1', 'x', 2); c.gira('Spine2', 'x', 3); cabeza(c, 9, 0, np.sign(w)*13, .75); suelta(c, 'Left', .40); calma_brazo(c, 'Right', .6); mano_baja(c); return coge(c, 'Right', MANGO)
def gira_izq(): return _gira_sitio('69_16', 30, 215)
def gira_der(): return _gira_sitio('69_18', 36, 200)
def _de_pie(nom, a, b, n=None):
    """alguien esperando de pie (captura), con el arma colgando"""
    c = p.captura(nom, a, b, 1.); c.h[:, :2] = p.H[p.b('Hips')][:2]+(c.h[:, :2]-c.h[:, :2].mean(0)); an = _yaw(c); from scipy.ndimage import gaussian_filter1d as gf; _sin_yaw(c, gf(an, 40, mode='nearest')); estira_codo(c, .5); botas(c); suelo(c); return c
def _acaba(c):
    suelta(c, 'Left', .38) if not hasattr(c, 'izq') else None; mano_baja(c); return coge(c, 'Right', MANGO)
def espera_1():
    """cambia el peso de una pierna a otra (CMU 113_21), rueda los hombros y se cruje el cuello a un lado y a otro"""
    c = _de_pie('113_21', 66, 226); n = len(c); t = np.arange(n)/30.; T_ = n/30.; l = C(n, (0, 0.), (1.0, 0.), (1.7, 24.), (1.95, 31.), (2.3, 22.), (2.9, -20.), (3.2, -30.), (3.6, -18.), (4.3, 0.), (T_, 0.))
    for s, f in zip(SG, (0., .25)): h = C(n, (0, 0.), (.6+f, 0.), (1.2+f, 1.), (1.9+f, -.35), (2.6+f, 0.), (T_, 0.)); c.gira(s+'Shoulder', 'y', -SG[s]*h*11); c.gira(s+'Shoulder', 'z', SG[s]*np.gradient(h)*60)
    respira(c, 2, .9); cabeza(c, 9+np.abs(l)*.10, l, l*-.25, .92); return _acaba(c)
def espera_2():
    """algo detrás: se queda quieto, gira la cabeza, luego los hombros, aguanta la mirada y vuelve (CMU 77_02 de base)"""
    c = _de_pie('77_02', 40, 190); n = len(c); T_ = n/30.; g = C(n, (0, 0.), (.45, 0.), (.95, 58.), (1.5, 64.), (2.0, 82.), (3.2, 86.), (3.7, 40.), (4.3, 0.), (T_, 0.)); q = C(n, (0, 0.), (1.1, 0.), (1.9, 1.), (3.2, 1.), (4.1, 0.), (T_, 0.))
    cuerpo(c, 0, (1, 2, 2), q*34, q*3); respira(c, 2, C(n, (0, 1.), (.9, .15), (3.0, .15), (3.6, 1.6), (T_, 1.))); cabeza(c, 8-q*3, q*6, g*.62, .95); return _acaba(c)
def espera_3():
    """entra y se planta: recorre la sala de un lado a otro, primero los ojos, luego la cabeza y el pecho detrás"""
    c = _de_pie('113_21', 190, 340); n = len(c); T_ = n/30.; g = C(n, (0, 0.), (.35, 0.), (1.05, 46.), (1.75, 50.), (2.05, 34.), (2.35, 38.), (3.2, -44.), (3.95, -52.), (4.3, -47.), (4.85, 0.), (T_, 0.)); r = C(n, (0, 0.), (.6, 0.), (1.5, 1.), (2.2, .8), (3.6, -1.), (4.2, -.9), (4.95, 0.), (T_, 0.))
    cuerpo(c, 1, (2, 3, 3), r*15, 0); respira(c, 2); cabeza(c, 7+C(n, (0, 0.), (1.8, 0.), (2.1, 9.), (2.5, 2.), (T_, 0.)), g*.10, g*.78, .95); return _acaba(c)
def jadea():
    """se le ha escapado: se dobla con la mano en la rodilla, tres bocanadas, escupe y se endereza"""
    n = 168; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); m = C(n, (0, 0.), (.12, 0.), (.95, 1.), (4.1, 1.), (5.2, 0.), (T_, 0.)); r = np.sin(t*TAU*(1/1.06)-.6)*C(n, (0, .5), (1., 1.), (3.4, .8), (T_, .35)); es = C(n, (0, 0.), (3.25, 0.), (3.42, 1.), (3.6, 0.), (T_, 0.)); hk = p.H[p.b('Hips')]
    c.h[:, 2] = hk[2]-.022-m*.085-r*.006; c.h[:, 1] = hk[1]+m*.075; cuerpo(c, 2+m*15, (3+m*11-r*2, 5+m*11-r*3.2, 6+m*7-r*3.6), m*7, m*-4); cabeza(c, 8+m*30-r*6-es*8, m*-5, m*-6+es*14, .9)
    for s in SG: c.gira(s+'Shoulder', 'y', -SG[s]*(r*4.5+m*3))
    pie_a(c, 'Left', .06, -.10*np.ones(n)); pie_a(c, 'Right', .06, .07); cuelgan(c, True, False); G, X = c.fk(); rod = X[:, p.b('LeftLeg')]
    lleva(c, 'Left', m, rod+V([.03, -.055, .115]), V([-.25, -.80, -.55]), V([-.15, .35, -.92]), (.95, .35, .1), (.05, -.05, .02)); g = .38*(1-m)+m*.34; c.dedos('Left', {'Index': g, 'Middle': g*1.05, 'Ring': g*1.1, 'Pinky': g*1.1, 'Thumb': .3*m+.3*(1-m)}, 5+m*8); limita(c, 'Left', 62.)
    empuna(c, 1., pil([-.36+0*t, .05-m*.26, .88-m*.17-r*.01]), N(V([-.32, -.80, -.45])*(1-m[:, None])+V([-.16, -.62, -.77])*m[:, None]), (-.6, .85, .1)); return fin(c)
def seca_cara():
    """se seca la frente y la barba con el antebrazo, despacio, y se mira la manga"""
    n = 126; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); m = C(n, (0, 0.), (.15, 0.), (.85, 1.), (2.15, 1.), (3.6, 0.), (T_, 0.)); z = C(n, (0, 0.), (.85, 0.), (1.75, 1.), (T_, 1.)); mi = C(n, (0, 0.), (2.0, 0.), (2.5, 1.), (3.1, 1.), (3.7, 0.), (T_, 0.))
    c.h[:, 2] -= .022; cuerpo(c, 2+m*2, (3, 5+m*2, 6+m*2), m*4-mi*5, m*3); cabeza(c, 10+m*7+mi*12, m*-6, -14*m+z*m*26+mi*15, .95); pie_a(c, 'Left', .04, -.05); pie_a(c, 'Right', .04, .05); cuelgan(c)
    Z = z[:, None]; f = cara_mano(c, -.17+z*.20, -.115+.0*t, .035-z*.05); bj = V([.17, -.33, 1.16])+0*f; K = mi[:, None]; lleva(c, 'Left', np.maximum(m, mi*.95), f*(1-K)+bj*K, N(V([-.95, .02, .20])*(1-K)+V([-.62, -.72, .30])*K), N(V([.05, -.95, .05])*(1-K)+V([-.15, .25, .95])*K), (.95, -.25, -.2), (.06, -.08, .0)); g = .38*(1-m)+.55*m; _mano_sola(c, 'Left', g, .8); limita(c, 'Left', 50.); return fin(c)
def limpia_arma():
    """pasa la hoja por el delantal, por un lado y por el otro, y la mira a la altura de la cara"""
    n = 150; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); m = C(n, (0, 0.), (.1, 0.), (.75, 1.), (2.75, 1.), (3.9, 0.), (T_, 0.)); d = C(n, (0, 0.), (.75, 0.), (1.45, 1.), (1.75, 0.), (2.45, 1.), (T_, 1.)); mi = C(n, (0, 0.), (2.45, 0.), (3.05, 1.), (3.7, 1.), (4.6, 0.), (T_, 0.)); K = mi[:, None]
    c.h[:, 2] -= .022; cuerpo(c, 3+m*2, (3+m*2, 5+m*4, 6+m*4), -m*5+mi*4, 0.); cabeza(c, 9+m*24-mi*22, mi*7, -m*8+mi*5, .95); pie_a(c, 'Left', .04, -.05); pie_a(c, 'Right', .05, .06); cuelgan(c)
    q = pil([-.45+d*.11, -.30+0*t, .99-d*.11])*(1-K)+(V([-.27, -.36, 1.24])+0*pil([t, t, t]))*K; e = N(N(V([.80, .06, .35])+0*pil([t, t, t]))*(1-K)+V([.18, -.30, .94])*K); k = np.maximum(m, mi); b0 = pil([-.355+0*t, .05+0*t, .90+0*t]); empuna(c, k, q, e, (-.85, .55, -.25)); limita(c, 'Right', 50.)
    lleva(c, 'Left', m*(1-mi), pil([.02-d*.07, -.27+0*t, .90+0*t]), V([-.72, -.35, -.55]), V([-.15, .95, .1]), (.9, .5, -.3), (.05, -.06, 0)); g = C(n, (0, .38), (.6, .30), (.9, .72), (2.4, .72), (2.9, .38), (T_, .38)); _mano_sola(c, 'Left', g); limita(c, 'Left', 55.); coge(c, 'Right', MANGO); return cae_arma(c, 'Right', 30*(1-k))
SACUDE_T = (.52, .98)
def sacude():
    """dos latigazos secos hacia el suelo para que escurra la sangre del arma, y sigue"""
    n = 60; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); A, B2 = SACUDE_T; e = C(n, (0, 0.), (A-.20, .75), (A, -1.), (A+.12, -.55), (B2-.18, .65), (B2, -1.), (B2+.14, -.4), (1.6, 0.), (T_, 0.)); u = np.clip(e, 0, 1); b = np.clip(-e, 0, 1)
    c.h[:, 2] -= .022+b*.008; cuerpo(c, 2+b*2, (3+b*2, 5+b*2, 6+b*2-u*2), -u*9+b*7, -b*3); cabeza(c, 13+b*5, -5, -11, .9); pie_a(c, 'Left', .04, -.06); pie_a(c, 'Right', .05, .06); cuelgan(c, True, False)
    q = pil([-.40-b*.04, .02-u*.26-b*.10, .92+u*.20-b*.02]); empuna(c, 1., q, N(V([-.32, -.80, -.45])+u[:, None]*V([.05, -.45, 1.05])+b[:, None]*V([-.28, .35, -.45])), (-.6, .85, .1)); return fin(c, u*.8)
def truena():
    """cierra el puño contra la palma del arma hasta que truenan los nudillos, y luego el cuello"""
    n = 111; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); m = C(n, (0, 0.), (.1, 0.), (.75, 1.), (1.75, 1.), (2.5, 0.), (T_, 0.)); ap = C(n, (0, 0.), (.8, 0.), (1.15, 1.), (1.6, .8), (1.9, 0.), (T_, 0.)); l = C(n, (0, 0.), (1.9, 0.), (2.35, 27.), (2.5, 33.), (3.0, 0.), (T_, 0.))
    c.h[:, 2] -= .022; cuerpo(c, 2, (3, 5+m*2+ap*2, 6+m*3+ap*2), 0, l*.08); cabeza(c, 10+m*9-l*.1, l, -l*.3, .95)
    for s in SG: c.gira(s+'Shoulder', 'y', -SG[s]*(ap*6))
    pie_a(c, 'Left', .05, -.03); pie_a(c, 'Right', .05, .04); cuelgan(c); empuna(c, m, V([-.075, -.385, 1.13]), N(V([.30, -.55, -.78])), (-.95, .3, -.35)); limita(c, 'Right', 48.)
    lleva(c, 'Left', m, pil([.075-ap*.012, -.40+0*t, 1.165+0*t]), V([-.72, -.62, .10]), V([-.62, .72, -.10]), (.95, .3, -.35), (.04, -.05, 0)); puno(c, 'Left', .38+(.62*m)); limita(c, 'Left', 45.); coge(c, 'Right', MANGO); return cae_arma(c, 'Right', 30*(1-m))
def asoma_d():
    """antes de entrar: se para, mete la cabeza y un hombro por la izquierda del hueco, escucha y se retira"""
    n = 108; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); m = C(n, (0, 0.), (.2, 0.), (1.0, 1.), (2.4, 1.), (3.2, 0.), (T_, 0.)); g = C(n, (0, 0.), (1.0, 0.), (1.45, 30.), (1.85, 24.), (2.3, -16.), (3.0, 0.), (T_, 0.)); hk = p.H[p.b('Hips')]
    c.h[:, 0] = hk[0]+m*.10; c.h[:, 1] = hk[1]-m*.07; c.h[:, 2] = hk[2]-.022-m*.03; cuerpo(c, 2+m*8, (3+m*6, 5+m*7, 6+m*5), m*10, m*22); cabeza(c, 6-m*2, m*4, g+m*4, .95); pie_a(c, 'Left', .06, -.13*np.ones(n)); pie_a(c, 'Right', .05, .10, 0., m*10); cuelgan(c); return fin(c)
def rie():
    """se ríe solo, sin ruido: los hombros le botan, echa la cabeza atrás y la baja despacio"""
    n = 135; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); a = C(n, (0, 0.), (.35, 0.), (.9, .7), (1.6, 1.), (2.3, .55), (2.8, .9), (3.6, .15), (T_, 0.)); s_ = np.sin(TAU*np.cumsum(4.4+.9*np.sin(t*2.1))/30.)*a; at = C(n, (0, 0.), (.8, 0.), (1.5, 1.), (2.3, .7), (3.2, -.5), (T_, 0.))
    c.h[:, 2] += -.022+s_*.004; cuerpo(c, 2-at*2.5, (3-at*3+s_*1.6, 5-at*4+s_*2.5, 6-at*4+s_*2.8), at*7, at*-4); cabeza(c, 10-at*27+s_*3.8, at*12, at*9, .94)
    for s in SG: c.gira(s+'Shoulder', 'y', -SG[s]*(s_*9.5+a*5))
    pie_a(c, 'Left', .04, -.05); pie_a(c, 'Right', .05, .06); cuelgan(c, w=s_); return fin(c)
def escalofrio():
    """ella anda cerca: se le encogen los hombros, se queda clavado y mira al techo, muy despacio"""
    n = 120; t = np.arange(n)/30.; T_ = n/30.; c = p.quieto(n); a = C(n, (0, 0.), (.2, 0.), (.42, 1.), (.9, .75), (2.9, .5), (3.7, 0.), (T_, 0.)); tb = np.sin(t*TAU*9.)*np.exp(-np.maximum(t-.3, 0)*3.2)*(t > .25); mi = C(n, (0, 0.), (.9, 0.), (1.9, 1.), (2.9, 1.), (3.7, 0.), (T_, 0.))
    c.h[:, 2] += -.022-a*.012; cuerpo(c, 2+a*2, (3+a*2+tb, 5+a*3+tb*1.5, 6+a*2-mi*5+tb*1.6), mi*7+tb*2, 0.); cabeza(c, 9+a*6-mi*46, mi*7+tb*3, mi*16, .95)
    for s in SG: c.gira(s+'Shoulder', 'y', -SG[s]*(a*12+tb*2))
    pie_a(c, 'Left', .03, -.05-a*.03); pie_a(c, 'Right', .04, .06+a*.03); cuelgan(c); dedos_a(c, 'Left', (0, .38), (.42, .85), (1.4, .7), (3.6, .38), (T_, .38)); return fin(c)
def abre_pies(c, k):
    """los pies un poco más separados (que no se pisen)"""
    for s in SG: G, X = c.fk(); f = p.b(s+'Foot'); g = G[:, f].copy(); c.ik(s, 'pie', X[:, f]+V([SG[s]*k, 0, 0]), 1., orienta=g)
    return c
def _otro_andar(nom, a, b, vel, lo, hi, largo, cab, enc):
    c = recto(nom, a, b, vel); c = dos_pasos(c, lo, hi); c.lazo = True; estira_codo(c, .45); sin_vaiven(c, .75, .55); [c.gira(q+'Arm', 'y', -SG[q]*3) for q in SG]; botas(c); suelo(c); alarga(c, largo); abre_pies(c, .035); suelo(c); zancada(c); pisa(c); v = c.vel; cuerpo(c, 0, enc, 0, 0); cabeza(c, *cab(len(c)), .85); suelta(c, 'Left', .42); calma_brazo(c, 'Right', .6); mano_baja(c); coge(c, 'Right', MANGO); c.vel = v; return c
def anda_2(): """cansado: los hombros caídos, la cabeza baja, los pies casi a rastras (CMU 91_14)"""; return _otro_andar('91_14', 402, 540, 1., 14, 26, 1.0, lambda n: (17, onda(n, 1, .4)*2.5, onda(n, 1, .1)*2), (2, 4, 5))
def anda_3(): """con cuidado, escuchando la casa (CMU 91_18)"""; return _otro_andar('91_18', 585, 690, 1., 14, 28, 1.0, lambda n: (5, -4, onda(n, 1, .7)*5), (2, 2, 2))
NUEVAS = {'gira_izq': (gira_izq, 1), 'gira_der': (gira_der, 1), 'espera_1': (espera_1, 0), 'espera_2': (espera_2, 0), 'espera_3': (espera_3, 0), 'jadea': (jadea, 0), 'seca_cara': (seca_cara, 0), 'limpia_arma': (limpia_arma, 0),
    'sacude': (sacude, 0), 'truena': (truena, 0), 'asoma_d': (asoma_d, 0), 'rie': (rie, 0), 'escalofrio': (escalofrio, 0), 'anda_2': (anda_2, 1), 'anda_3': (anda_3, 1)}
TODAS.update(NUEVAS); LIBRES += ('jadea', 'seca_cara', 'limpia_arma', 'sacude', 'truena', 'asoma_d', 'rie', 'escalofrio', 'espera_1', 'espera_2', 'espera_3', 'gira_izq', 'gira_der')
def empalma(c, antes, dur):
    """el abrigo y el delantal salen de donde los dejó la animación de antes y resbalan a su sitio (mezclarlo en Godot hacía girar el arma)"""
    r = hace(antes); n = len(c); k = 1-sua(np.arange(n)/30./dur); I = [i for i, b in enumerate(p.n) if 'mixamorig' not in b and 'pelo' not in b.lower() and 'arma' not in b and b != 'Root']; print('EMPALMA', len(I), 'huesos')
    for i in I: c.L[:, i] = mezcla(c.L[:, i], np.broadcast_to(r.L[-1, i], (n, 3, 3)), k)
    return c
def hace(k):
    """la animación entera, tal como se exporta"""
    f, lz = TODAS[k]; c = f(); botas(c, 1. if k in ('cojo', 'anda', 'anda_2', 'anda_3', 'anda_lleva', 'corre', 'pasea', 'arrastra', 'furia', 'sierra_anda', 'sierra_corre') else .25); c.lazo = bool(lz); None if k in LIBRES else tobillo(c, 17 if k in ('anda', 'anda_2', 'anda_3', 'anda_lleva', 'sierra_anda', 'pasea', 'arrastra') else 26); punta(c) if getattr(c, 'vel', 0.) and not hasattr(c, 'rampa') else None; v = getattr(c, 'vel', 0.); separa(c, solo_codo=k in DOS_MANOS, grueso=GRUESO.get(k, 1.)); recoge(c); rh = getattr(c, 'rehaz', None); c = ropa(c, bool(lz), False); c.rehaz = rh; c.lazo = bool(lz); separa(c, solo_codo=k in DOS_MANOS, vueltas=2, grueso=GRUESO.get(k, 1.)); recoge(c); limita(c, 'Left', 40. if k == 'levanta' else 52.) if k in ('levanta', 'cena', 'llama') else None; c.vel = v; c.medios(); return empalma(c, 'cae', .6) if k == 'levanta' else c
if __name__ == '__main__':
    from visor import Cuerpo; CU = Cuerpo(p, sys.argv[1].replace('.blend', '_tiras.npz'), '/tmp/dg/tx')
    solo = [a[5:].split(',') for a in sys.argv if a.startswith('solo=')]; solo = solo[0] if solo else list(TODAS)
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    for k in solo:
        c = hace(k); v = c.vel; CU.mide(c, k); natural(c, k) if v else None; munecas(c, k); None if k in DOS_MANOS else arma_libre(c, k); ac = p.escribe(k, c); print('ANIM', k, len(c), 'fotogramas', f'{v:.2f} m/s', flush=True)
    bpy.context.scene.render.fps = 30; bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2]); print('ANIMAR OK')
