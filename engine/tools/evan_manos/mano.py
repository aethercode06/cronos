"""Las manos de Evan, paso 2: saca el brazo izquierdo del cuerpo, lo subdivide y pinta la piel de cerca, texel a texel y con medidas de una mano
de verdad en milímetros: pliegues de los nudillos y de la palma, tendones, venas, celdillas de la piel, uñas, mugre y arañazos.
python3 mano.py b1.blend salida.blend carpeta [T=2048]"""
import bpy, bmesh, sys, os, ctypes, subprocess, numpy as np, cv2
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter as gf, distance_transform_edt, map_coordinates
AQ = os.path.dirname(os.path.abspath(__file__)); ent, sal, D = sys.argv[-3:]; os.makedirs(D, exist_ok=True); T = int(os.environ.get('T', 2048)); V = np.array; rs = np.random.RandomState(5)
N = lambda a: a/np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9); sua = lambda x: np.clip(x, 0, 1)**2*(3-2*np.clip(x, 0, 1))
so = '/tmp/ev/raster.so'; subprocess.run(['gcc', '-O3', '-march=native', '-shared', '-fPIC', '-o', so, AQ+'/raster.c', '-lm'], check=True); LB = ctypes.CDLL(so)
bpy.ops.wm.open_mainfile(filepath=ent); H = bpy.data.objects['Human']; rg = bpy.data.objects['Human.rig']; src = [i for i in bpy.data.images if 'skinned' in i.name][0]; SW = src.size[0]
SK = (np.array(src.pixels, np.float32).reshape(SW, SW, 4)[..., :3])                              # origen abajo, sRGB
# ---------------------------------------------------------------- 1. el brazo
bpy.context.view_layer.objects.active = H; H.select_set(True)
for m in list(H.modifiers): H.modifiers.remove(m)
if H.data.shape_keys: H.shape_key_add(name='mezcla', from_mix=True); [H.shape_key_remove(k) for k in [k for k in H.data.shape_keys.key_blocks if k.name != 'mezcla']]; H.shape_key_remove(H.data.shape_keys.key_blocks[0])
gn = {g.index: g.name for g in H.vertex_groups}; w = np.zeros(len(H.data.vertices)); bd = w.copy(); wt = w+1e-6
for v in H.data.vertices:
    for g in v.groups:
        n = gn[g.group]
        if n.startswith('mixamorig:Left') and any(k in n for k in ('Hand', 'ForeArm', 'LeftArm')): w[v.index] += g.weight
        if n.startswith('mixamorig:'): wt[v.index] += g.weight
        elif n == 'body': bd[v.index] = 1
print('pesos', np.percentile(wt[bd > 0], [0, 5, 50, 100]).round(2)); w /= wt; bm = bmesh.new(); bm.from_mesh(H.data); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm, geom=[v for v in bm.verts if w[v.index] < .5 or not bd[v.index]], context='VERTS'); bm.to_mesh(H.data); bm.free(); o = H; o.name = 'brazo'
o.parent = None; o.data.transform(o.matrix_world); o.matrix_world.identity()
B = {b.name.replace('mixamorig:', ''): V(rg.matrix_world@b.head_local) for b in rg.data.bones}; TL = {b.name.replace('mixamorig:', ''): V(rg.matrix_world@b.tail_local) for b in rg.data.bones}
# ---------------------------------------------------------------- 2. sitio en la textura: la mano y la muñeca llenan la hoja (el antebrazo, tapado por la manga, pequeño)
me = o.data; L = me.uv_layers[0].data; U0 = V([l.uv[:] for l in L]); U = U0.copy(); vi = V([l.vertex_index for l in me.loops]); P = V([v.co[:] for v in me.vertices]); eje = N(B['LeftHand']-B['LeftForeArm'])
fl = np.repeat(np.arange(len(me.polygons)), [p.loop_total for p in me.polygons]); mano = U0[:, 1] < .3; a, b = U0[mano].min(0), U0[mano].max(0); k = .985/max(b-a); U[mano] = (U0[mano]-a)*k+.0075; an = (b-a)*k; print('mano en la hoja', an.round(2))
a2, b2 = U0[~mano].min(0), U0[~mano].max(0); k2 = (.985-an[0])/(b2-a2)[0] if an[0] < .8 else .15; U[~mano] = (U0[~mano]-a2)*k2+[an[0]+.012, .0075]
me.uv_layers.new(name='orig'); me.uv_layers['orig'].data.foreach_set('uv', U0.ravel().astype(np.float32)); me.uv_layers[0].data.foreach_set('uv', U.ravel().astype(np.float32)); me.uv_layers[0].name = 'UV'; me.uv_layers.active_index = 0
print('capas', [u.name for u in me.uv_layers])
def sub(ob, n):
    m = ob.modifiers.new('s', 'SUBSURF'); m.levels = m.render_levels = n; m.uv_smooth = 'PRESERVE_BOUNDARIES'; bpy.context.view_layer.update(); r = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())); ob.modifiers.remove(m); return r
hi = sub(o, 3); hi.calc_loop_triangles(); lt = V([t.loops[:] for t in hi.loop_triangles]); hv = V([l.vertex_index for l in hi.loops]); hp = np.zeros(len(hi.vertices)*3, np.float32); hi.vertices.foreach_get('co', hp); hp = hp.reshape(-1, 3); hn = np.zeros(len(hi.vertices)*3, np.float32); hi.vertices.foreach_get('normal', hn); hn = hn.reshape(-1, 3)
uv = np.zeros(len(hi.loops)*2, np.float32); hi.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); uo = np.zeros(len(hi.loops)*2, np.float32); hi.uv_layers['orig'].data.foreach_get('uv', uo); uo = uo.reshape(-1, 2)
DE = ['Index', 'Middle', 'Ring', 'Pinky', 'Thumb']; gi = {g.name: g.index for g in o.vertex_groups}; wd = np.zeros((len(hi.vertices), 6), np.float32); idd = {gi[f'mixamorig:LeftHand{d}{j}']: i for i, d in enumerate(DE) for j in (1, 2, 3)}; idd[gi['fingernails']] = 5
for v in hi.vertices:
    for g in v.groups:
        if g.group in idd: wd[v.index, idd[g.group]] += g.weight
# ---------------------------------------------------------------- 3. por texel: sitio (mm), normal, dedo, uña
A = np.concatenate([hp[hv[lt]]*1000, hn[hv[lt]], uo[lt], wd[hv[lt]]], -1).astype(np.float32); na = A.shape[-1]; C2 = np.ascontiguousarray(uv[lt]*T, np.float32); R = np.zeros((T, T, na), np.float32); M = np.zeros((T, T), np.uint8); f = lambda x: x.ctypes.data_as(ctypes.c_void_p)
A = np.ascontiguousarray(A); LB.raster(len(lt), f(C2), f(A), na, T, T, f(R), f(M)); M = M > 0; print('texels', M.mean().round(2))
ii = np.nonzero(M); p = R[ii][:, :3]; n = N(R[ii][:, 3:6]); W = R[ii][:, 8:13]; un = R[ii][:, 13]; m = 1000.
J = {d: V([B[f'LeftHand{d}1'], B[f'LeftHand{d}2'], B[f'LeftHand{d}3'], TL[f'LeftHand{d}3']])*m for d in DE}; mu = B['LeftHand']*m; q0 = hp*1000
for i, d in enumerate(DE):      # la punta de verdad del dedo
    ax = N(J[d][3]-J[d][2]); s = ((q0-J[d][2])@ax); s = s[wd[:, i] > .8]; J[d][3] = J[d][2]+ax*s.max(); print(d, 'falanges mm', np.linalg.norm(np.diff(J[d], axis=0), axis=1).round(1))
Y = N(J['Middle'][0]-mu); X = J['Pinky'][0]-J['Index'][0]; X = N(X-Y*(X@Y)); Z = np.cross(X, Y); un_n = N(n[un > .5].mean(0)); Z *= np.sign(Z@un_n)            # Z: hacia el dorso
ndz = n@Z; dorso = sua((ndz+.25)/.6); ancho = np.linalg.norm(J['Pinky'][0]-J['Index'][0]); largo = np.linalg.norm(J['Middle'][0]-mu); print('palma', round(ancho, 1), round(largo, 1))
qx, qy = (p-mu)@X, (p-mu)@Y; h = np.zeros(len(p)); g = np.zeros(len(p))          # h: fino, g: volumen (mueve la malla)
co = np.zeros((len(p), 3), np.float32); so_ = (R[ii][:, 6:8]*SW).astype(int).clip(0, SW-1); co = np.stack([cv2.remap(SK[..., c], (R[..., 6]*SW-.5).astype(np.float32), (R[..., 7]*SW-.5).astype(np.float32), cv2.INTER_CUBIC)[ii] for c in range(3)], 1)
def ruido(e, s):      # ruido suave en 3D, e = tamaño en mm
    r = np.random.RandomState(s); G = r.uniform(-1, 1, (32, 32, 32)).astype(np.float32); u = p/e; i0 = np.floor(u).astype(int); t = u-i0; t = t*t*(3-2*t); v = 0.
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): v = v+G[(i0[:, 0]+a) % 32, (i0[:, 1]+b) % 32, (i0[:, 2]+c) % 32]*(t[:, 0] if a else 1-t[:, 0])*(t[:, 1] if b else 1-t[:, 1])*(t[:, 2] if c else 1-t[:, 2])
    return v
r1, r2, r4, r9, r25 = ruido(1.1, 1), ruido(2.3, 2), ruido(4.5, 3), ruido(9, 4), ruido(25, 5); fold = lambda s, a: np.exp(-(s/a)**2)
surco = lambda s, a: -fold(s, a)+.45*fold(np.abs(s)-a*2.3, a*1.3)              # la raya hundida y los dos labios
dd = W.argmax(1); esd = W.max(1) > .35; ro = np.zeros(len(p))
for i, d in enumerate(DE):
    q = W[:, i] > .02; pq = p[q]; j = J[d]; dr = N(n[(un > .5) & (dd == i)].mean(0)); fw = sua(W[q, i]/.6)
    for a in (1, 2) if d != 'Thumb' else (1, 2):
        e1, e2 = N(j[a]-j[a-1]), N(j[a+1]-j[a]); ax = N(e1+e2); dz = N(dr-ax*(dr@ax)); lx = np.cross(ax, dz); v = pq-j[a]; s = v@ax; r = v-s[:, None]*ax; th = np.arctan2(r@lx, r@dz); ra = np.linalg.norm(r, axis=1); arc = th*8.
        md = np.exp(-(th/.95)**4)*fw; mp = np.exp(-((np.pi-np.abs(th))/1.25)**4)*fw; amp = 1. if a == 1 else .62; esp = 1.35 if a == 1 else 1.0; jit = r2[q]*.55+r4[q]*.5
        for k_, s0 in enumerate(V([-4.6, -3.3, -2.1, -1.0, .2, 1.3, 2.5, 3.8])*esp if a == 1 else V([-2.2, -1.1, 0., 1.0, 2.1])):
            cur = np.sign(s0+.01)*.028*abs(s0)*(arc**2)/4.; ss = s-s0+cur+jit; h[q] += surco(ss, .30+.1*rs.rand())*.21*amp*md*(.55+.45*np.sin(arc*.7+k_*2.1)**2)*(1-.08*abs(s0))
        g[q] += fold(s, 5.2)*md*.35*amp; ro[q] += fold(s, 6.)*md*amp
        for s0, pr in ((-.9, 1.), (1.3, .75)) if a == 1 else ((0., .9),): h[q] += surco(s-s0+jit*.7, .40)*.27*pr*mp
        for s0 in rs.uniform(-6, 6, 4): h[q] += surco(s-s0+jit, .22)*.07*mp
    # base del dedo por la palma, y los nudillos grandes por el dorso
    e = N(j[1]-j[0]); v = pq-j[0]; s = v@e; r = v-s[:, None]*e; dz = N(dr-e*(dr@e)); th = np.arctan2(r@np.cross(e, dz), r@dz); mp = np.exp(-((np.pi-np.abs(th))/1.2)**4)
    if d != 'Thumb':
        sb = .50*np.linalg.norm(j[1]-j[0])
        for s0, pr in ((sb, 1.), (sb+2.2, .7)): h[q] += surco(s-s0+r2[q]*.5+r4[q]*.6, .42)*.25*pr*mp*sua(W[q, i]/.4)
for i, d in enumerate(DE):
    c = J[d][0]; v = p-c; di = np.linalg.norm(v-(v@Z)[:, None]*Z, axis=1); md = dorso*np.exp(-(di/9.5)**2); ro += md*.9
    if d != 'Thumb':
        g += md*.55; s = v@Y
        for s0 in (-4.2, -2.4, -.8, .9, 2.6): h += surco(s-s0+r4*1.1+r2*.5+.012*(v@X)**2*np.sign(s0), .34)*.10*np.exp(-(di/8.)**4)*dorso
        # el tendón, del nudillo a la muñeca
        a, b = c, mu+Y*4+X*(-2.+1.6*i); t = np.clip((p-a)@(b-a)/((b-a)@(b-a)), 0, 1); q_ = a+t[:, None]*(b-a); dl = np.linalg.norm((p-q_)-((p-q_)@Z)[:, None]*Z, axis=1); g += np.exp(-(dl/(2.1+1.4*t))**2)*.95*dorso*(1-sua((t-.55)/.45))*sua((t+.02)/.12)*(.8 if d == 'Pinky' else 1.); g -= np.exp(-((dl-6.5)/3.)**2)*.28*dorso*(1-t)
def linea(pts, plano):      # distancia (mm) a una curva dada en fracciones de palma (x: del índice al meñique, y: de la muñeca al nudillo)
    c = V(pts, float); c[:, 0] = (c[:, 0]-.5)*ancho; c[:, 1] *= largo; from scipy.interpolate import CubicSpline
    u = np.linspace(0, 1, len(c)); u = CubicSpline(u, c)(np.linspace(0, 1, 160)); xm = ((J['Index'][0]+J['Pinky'][0])/2-mu)@X; tr = cKDTree(u); ds, k_ = tr.query(np.stack([qx-xm*(qy/largo).clip(0, 1), qy], 1)+np.stack([r25*2.2+r9*.7, r25*1.5+r9*.8], 1)); return ds, k_/159.
palma = sua((-ndz-.15)/.5)
for pts, pr, an_ in (([(1.02, .80), (.75, .86), (.45, .90), (.18, 1.02)], 1., .62), ([(-.12, .74), (.2, .72), (.55, .60), (.9, .42)], 1., .60), ([(-.12, .76), (.08, .66), (.24, .42), (.26, .16), (.20, .02)], 1.1, .70), ([(.45, .10), (.48, .4), (.50, .72)], .45, .4)):
    ds, k_ = linea(pts, 0); h += (-fold(ds, an_)+.22*fold(np.abs(ds)-an_*2.6, an_*1.6))*.34*pr*palma*(1-W.max(1).clip(0, 1)*.8)*(.5+.5*np.sin(np.pi*k_)**.4)
for s in range(16): a = rs.uniform(0, 1), rs.uniform(.1, .95); an_ = rs.uniform(-.7, .7); l_ = rs.uniform(.08, .2); ds, k_ = linea([a, (a[0]+l_*np.cos(an_)*.5, a[1]+l_*np.sin(an_)*.5+.01), (a[0]+l_*np.cos(an_), a[1]+l_*np.sin(an_))], 0); h += surco(ds, .3)*.08*palma*np.sin(np.pi*k_)
for s0 in (-1., 2.6): h += surco((p-mu)@Y-s0+r9*.8+r4*.5, .5)*.19*palma      # las rayas de la muñeca
# venas del dorso
ven = np.zeros(len(p))
for pts, a_ in (([(.22, -.25), (.25, .1), (.33, .42), (.30, .74), (.36, .93)], 1.5), ([(.33, .42), (.52, .62), (.60, .92)], 1.2), ([(.85, -.2), (.80, .15), (.74, .45), (.88, .72), (.84, .95)], 1.4), ([(.74, .45), (.62, .58), (.60, .80)], 1.1), ([(.25, .1), (.5, .18), (.80, .15)], 1.), ([(-.05, .2), (.1, .3), (.33, .42)], 1.1)):
    ds, k_ = linea(pts, 1); ven = np.maximum(ven, np.exp(-(ds/a_)**2)*(.6+.4*np.sin(np.pi*k_)))
ven *= dorso; g += ven*.80
# celdillas de la piel: dorso grandes y alargadas, palma finas
idx = np.arange(len(p)); el = rs.choice(idx, min(len(p), 95000), replace=False); e2 = rs.choice(idx, 13000, replace=False); est = p-(p@Y)[:, None]*Y*.25
def celda(sel, kk): d_, _ = cKDTree(est[sel]).query(est+np.stack([r1, r2, r1[::-1]], 1)*.12, k=2, workers=-1); x = d_[:, 1]-d_[:, 0]; return x
c1, c2 = celda(el, 1), celda(e2, 2); u1 = np.median(c1); u2 = np.median(c2); uña = sua((un-.45)/.15); piel = 1-uña
h += (-np.exp(-(c1/(u1*.55))**2)*.050*(.55+.45*dorso)-np.exp(-(c2/(u2*.30))**2)*.060*dorso)*piel; h += (r1*.012+rs.randn(len(p))*.004)*piel
# huellas: crestas concéntricas en las yemas y suaves en la palma
for i, d in enumerate(DE):
    q = (dd == i) & esd; ax = N(J[d][3]-J[d][2]); dr = N(n[(un > .5) & (dd == i)].mean(0)); c = J[d][3]-ax*9-dr*5; v = p[q]-c; r = np.sqrt((v@np.cross(ax, dr))**2*1.7+(v@ax)**2)+r4[q]*.8; h[q] += np.sin(r*2*np.pi/.62)*.022*sua(-(n[q]@dr)/.5)*np.exp(-(np.linalg.norm(v, axis=1)/12)**4)
# ---------------------------------------------------------------- 4. las uñas
lu = np.zeros(len(p)); borde = np.zeros(len(p)); raiz = np.zeros(len(p)); est_ = np.zeros(len(p))
for i, d in enumerate(DE):
    q = (un > .02) & (dd == i); ax = N(J[d][3]-J[d][2]); dr = N(n[(un > .5) & (dd == i)].mean(0)); s = p[q]@ax; sn = p[(un > .5) & (dd == i)]@ax; a, b = np.percentile(sn, [1, 99]); t = (s-a)/(b-a); x = (p[q]-p[(un > .5) & (dd == i)].mean(0))@np.cross(ax, dr); aw = np.percentile(np.abs((p[(un > .5) & (dd == i)]-p[(un > .5) & (dd == i)].mean(0))@np.cross(ax, dr)), 97)
    lu[q] = sua((.20-t-.10*(x/aw)**2)/.06); borde[q] = sua((t-.86-.05*(x/aw)**2*-1+r2[q]*.03)/.05); raiz[q] = np.maximum(np.exp(-((t+.0)/.06)**2), np.exp(-((np.abs(x)/aw-1)/.07)**2)); est_[q] = np.sin(x*9+r9[q])*.5+np.sin(x*21)*.5
h += uña*(est_*.010)-raiz*.12
# ---------------------------------------------------------------- 5. color, brillo y relieve
im = lambda a: (lambda I: (I.__setitem__(ii, a), I)[1])(np.zeros((T, T)+a.shape[1:], np.float32))
def llena(I, s):      # desenfoque que no se sale de la piel
    k_ = gf(M.astype(np.float32), s); return np.stack([gf(I[..., c], s) for c in range(I.shape[2])], 2)/np.maximum(k_, 1e-3)[..., None] if I.ndim == 3 else gf(I, s)/np.maximum(k_, 1e-3)
hi_ = im(h.astype(np.float32)); cav = (llena(hi_, 5)[ii]-h); cavg = (llena(hi_, 14)[ii]-h); lin = lambda c: np.where(c < .04045, c/12.92, ((c+.055)/1.055)**2.4); srgb = lambda c: np.where(c < .0031308, c*12.92, 1.055*np.clip(c, 0, None)**(1/2.4)-.055)
co = lin(co.clip(0, 1)); med = np.median(co[dorso > .8], 0); print('piel base', srgb(med).round(3)); co = co/co.mean(1, keepdims=True).clip(.02)*(.35*co.mean(1, keepdims=True)+.65*med.mean()); obj = lin(V([.655, .490, .400])); co = co/np.median(co, 0)*obj
mz = lambda c, k_, b: c*(1-k_[:, None])+c*V(b)*k_[:, None]
co = mz(co, np.clip(ro, 0, 1)*.75*piel, (1.02, .70, .66)); co = mz(co, palma*.55*piel, (1.10, .88, .84))
for i, d in enumerate(DE): ax = N(J[d][3]-J[d][2]); q = dd == i; s = (J[d][3]-p[q])@ax; k_ = np.zeros(len(p)); k_[q] = np.exp(-(s/9.)**2)*esd[q]; co = mz(co, k_*.65*piel, (1.04, .74, .72))
co *= (1+.06*r9+.05*r4+.035*r2+.03*r1)[:, None]; co = mz(co, np.clip(r9*r4*1.6, 0, .5)*piel, (1.05, .82, .80)); co = mz(co, ven*.55, (.74, .86, .98)); co *= np.clip(1-np.clip(cav, 0, .35)*1.5-np.clip(cavg, 0, .5)*.5, .35, 1)[:, None]**V([.8, 1.15, 1.25])
pe = np.zeros(len(p)); kd = cKDTree(p); tr = kd
for c in rs.choice(idx[dorso > .9], 34): q = kd.query_ball_point(p[c], 1.0); pe[q] = np.maximum(pe[q], sua(1-np.linalg.norm(p[q]-p[c], axis=1)/rs.uniform(.35, .85))*rs.uniform(.2, .6))
co = mz(co, pe*piel, (.62, .48, .40))
# uñas: rosadas, la media luna y el borde con mugre
cu = lin(V([.74, .56, .50]))*(1+.05*est_+.05*r4)[:, None]; cu = cu*(1-lu[:, None]*.45)+lin(V([.80, .70, .65]))*lu[:, None]*.45; cu = cu*(1-borde[:, None])+lin(V([.62, .56, .47]))*(.75+.25*r2[:, None])*borde[:, None]; co = co*(1-uña[:, None])+cu*uña[:, None]
# mugre: en los surcos, alrededor de las uñas, en las yemas y a manchas
sc = np.clip(cav/.10, 0, 1)*(.35+.65*sua((r9+.35)/.8)); mg = np.clip(sc*.70+raiz*.80+np.exp(-((borde-.5)/.3)**2)*borde*.5+sua((r25+.40*r9+.25*r4+.05)/.85)*.62, 0, 1); 
for i, d in enumerate(DE): ax = N(J[d][3]-J[d][2]); q = (dd == i) & esd; mg[q] = np.maximum(mg[q], np.exp(-(((J[d][3]-p[q])@ax)/7.)**2)*sua((r4[q]+.55*r2[q]+.35)/.8)*.55)
mg *= (1-uña*.55); co = co*(1-mg[:, None]*.80)+lin(V([.27, .195, .135]))*(1+.25*r2[:, None])*mg[:, None]*.80
# arañazos con sangre seca
ar = np.zeros(len(p)); al = ar.copy()
for pts, a_ in (([(.62, .66), (.70, .52), (.74, .40)], .38), ([(.70, .70), (.78, .55), (.80, .47)], .30), ([(.28, .30), (.42, .26), (.50, .28)], .33)): ds, k_ = linea(pts, 1); e = np.sin(np.pi*k_)**.5; ar = np.maximum(ar, np.exp(-(ds/a_)**2)*e*dorso*(ds < 3)); al = np.maximum(al, np.exp(-(ds/2.2)**2)*e*dorso)
co = mz(co, al*.6, (1.1, .72, .70)); ar *= sua((r2+r1+.9)/.9); co = co*(1-ar[:, None]*.9)+lin(V([.30, .055, .04]))*ar[:, None]*.9; h += ar*.10
br = np.clip(.54+.10*mg+.06*dorso+.05*r4+.10*np.clip(cav/.1, 0, 1), .3, .95)*(1-uña)+uña*(.27+.35*mg+.10*borde); br = br*(1-ar*.4)
# normal: gradiente de la altura en la hoja con la medida real de cada texel
Pm = llena(im(p.astype(np.float32)), .8); hh = im((h).astype(np.float32)); far = distance_transform_edt(~M, return_indices=True)[1]; hh = hh[far[0], far[1]]; Pm2 = R[..., :3][far[0], far[1]]
gx = np.gradient(hh, axis=1); gy = np.gradient(hh, axis=0); mu_ = np.linalg.norm(np.gradient(Pm2, axis=1), axis=2); mv_ = np.linalg.norm(np.gradient(Pm2, axis=0), axis=2); mm = np.median(mu_[M]); print('mm por texel', mm.round(3)); mu_ = gf(np.clip(mu_, mm*.4, mm*3), 2); mv_ = gf(np.clip(mv_, mm*.4, mm*3), 2)
nm = N(np.stack([-gx/mu_*1.15, -gy/mv_*1.15, np.ones_like(gx)], 2)); ext = lambda I: I[far[0], far[1]]
wr = lambda nom, I: cv2.imwrite(f'{D}/{nom}', (np.clip(I, 0, 1)*255+.5).astype(np.uint8)[::-1])
wr('mano_color.png', ext(im(srgb(co).astype(np.float32)))[..., ::-1]); wr('mano_normal.png', (nm*.5+.5)[..., ::-1]); wr('mano_brillo.png', ext(im(br.astype(np.float32))))
# ---------------------------------------------------------------- 6. la malla del juego: una subdivisión y el volumen de tendones, venas y nudillos
lo = sub(o, 1); G = ext(llena(im(g.astype(np.float32)), 1.5)); lu_ = np.zeros(len(lo.loops)*2, np.float32); lo.uv_layers[0].data.foreach_get('uv', lu_); lu_ = lu_.reshape(-1, 2); lv = V([l.vertex_index for l in lo.loops]); q_ = lu_*T-.5; s = map_coordinates(G, [q_[:, 1], q_[:, 0]], order=1, mode='nearest'); dv = np.bincount(lv, s, len(lo.vertices))/np.maximum(np.bincount(lv, minlength=len(lo.vertices)), 1)
lp = V([v.co[:]+dv[v.index]*.001*V(v.normal[:]) for v in lo.vertices]); lo.vertices.foreach_set('co', lp.ravel().astype(np.float32)); lo.uv_layers.remove(lo.uv_layers['orig']); o.data = lo; lo.shade_smooth(); print('malla', len(lo.vertices), 'vértices', len(lo.polygons)*2, 'triángulos')
mt = bpy.data.materials.new('evan_piel'); mt.use_nodes = True; nt = mt.node_tree; bs = nt.nodes['Principled BSDF']
def tx(nom, nc):
    i = nt.nodes.new('ShaderNodeTexImage'); i.image = bpy.data.images.load(f'{D}/{nom}'); i.image.colorspace_settings.name = 'Non-Color' if nc else 'sRGB'; return i.outputs[0]
nt.links.new(tx('mano_color.png', 0), bs.inputs['Base Color']); nt.links.new(tx('mano_brillo.png', 1), bs.inputs['Roughness']); nn = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tx('mano_normal.png', 1), nn.inputs[1]); nt.links.new(nn.outputs[0], bs.inputs['Normal'])
lo.materials.clear(); lo.materials.append(mt); np.savez(sal.replace('.blend', '.npz'), X=X, Y=Y, Z=Z, mu=mu)
bpy.ops.wm.save_as_mainfile(filepath=sal); print('MANO OK')
