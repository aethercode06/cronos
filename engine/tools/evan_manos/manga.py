"""Las manos de Evan, paso 3: la manga de la chaqueta. Un tubo de lona por encima del brazo que sobra de largo: se simula y se arruga de verdad
sobre el antebrazo; el puño con su costura doble y su botón. python3 manga.py b2.blend b3.blend carpeta"""
import bpy, sys, os, numpy as np, cv2
from mathutils import Vector; from mathutils.bvhtree import BVHTree; from scipy.ndimage import gaussian_filter as gf, map_coordinates as mc
ent, sal, D = sys.argv[-3:]; V = np.array; N = lambda a: a/np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9); sua = lambda x: np.clip(x, 0, 1)**2*(3-2*np.clip(x, 0, 1)); rs = np.random.RandomState(3)
bpy.ops.wm.open_mainfile(filepath=ent); o = bpy.data.objects['brazo']; rg = bpy.data.objects['Human.rig']; B = {b.name.replace('mixamorig:', ''): V(rg.matrix_world@b.head_local) for b in rg.data.bones}; z = np.load(ent.replace('.blend', '.npz')); Z = z['Z']
sh, el, wr = B['LeftArm'], B['LeftForeArm'], B['LeftHand']; bvh = BVHTree.FromPolygons([v.co[:] for v in o.data.vertices], [p.vertices[:] for p in o.data.polygons])
# ---------------------------------------------------------------- la línea del brazo, de la muñeca (0) a medio brazo, con el codo redondeado
M = 78; S = 60; a0 = wr+N(wr-el)*.021; L = [a0+(el-a0)*t for t in np.linspace(0, 1, 100)]+[el+(sh-el)*t for t in np.linspace(0, .62, 60)[1:]]; L = V(L); L = np.stack([gf(L[:, i], 9, mode='nearest') for i in range(3)], 1); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]; LT = d[-1]; u = np.linspace(0, LT, M); C = np.stack([np.interp(u, d, L[:, i]) for i in range(3)], 1); T = N(np.gradient(C, axis=0)); print('largo manga', LT.round(3), 'codo a', np.interp(99, np.arange(len(d)), d).round(3))
f1 = N(Z-T*(T@Z)[:, None]); f2 = np.cross(T, f1); th = np.linspace(0, 2*np.pi, S, endpoint=False)
# radio: lo que mide el brazo por dentro más la holgura; el puño, más ceñido
ho = .0085+.010*sua((u-.03)/.10)+.004*sua((u-.2)/.1); P = np.zeros((M, S, 3)); r = np.zeros((M, S))
for i in range(M):
    for j in range(S):
        q = f1[i]*np.cos(th[j])+f2[i]*np.sin(th[j]); h = bvh.ray_cast(Vector(C[i]+q*.14), Vector(-q), .14); r[i, j] = .14-h[3] if h[0] else np.nan
for i in range(M): x = r[i]; ok = np.isfinite(x); r[i] = np.interp(np.arange(S), np.arange(S)[ok], x[ok], period=S) if ok.any() else r[i-1]
r = gf(np.minimum(r, .062), (2, 3), mode=('nearest', 'wrap')); r = .55*r+.45*r.mean(1, keepdims=True); PU = 9; r[:PU] = r[:PU]*.3+r[:PU].mean(0)*.7; r0 = r+.0025; r = r+ho[:, None]
P = C[:, None]+r[..., None]*(f1[:, None]*np.cos(th)[None, :, None]+f2[:, None]*np.sin(th)[None, :, None])
# ---------------------------------------------------------------- simular: la tela sobra de largo y se recoge hacia la muñeca
import ctypes, subprocess; so = '/tmp/ev/tubo.so'; subprocess.run(['gcc', '-O3', '-ffast-math', '-march=native', '-shared', '-fPIC', '-o', so, os.path.dirname(os.path.abspath(__file__))+'/tubo.c', '-lm'], check=True); LB = ctypes.CDLL(so)
X = P+(gf(rs.randn(M, S), (1.1, 5), mode=('nearest', 'wrap'))*.012*(1-(np.arange(M) < PU))[:, None])[..., None]*N(P-C[:, None]); w = np.ones((M, S)); w[:PU] = 0; w[-2:] = 0; la = 1+.14*sua((u-.045)/.07)*(1-.35*sua((u-.24)/.1)); vu = np.full(M, 1.03); G = -N(el-wr)*.5+V([0, 0, -.6]); c = lambda a: np.ascontiguousarray(a, np.float64).ctypes.data_as(ctypes.c_void_p); X = np.ascontiguousarray(X, np.float64)
LB.tubo(M, S, X.ctypes.data_as(ctypes.c_void_p), c(w), c(C), c(f1), c(f2), c(T), c(r0), c(la), c(vu), c(G), 260, 40, ctypes.c_double(float(os.environ.get('KB', .25))), ctypes.c_double(float(os.environ.get('KF', .08))), ctypes.c_double(float(os.environ.get('KA', .2))), int(os.environ.get('SE', 9)))
print('se ha movido', np.abs(X-P).max().round(3)); np.save('/tmp/ev/manga.npy', X); np.save('/tmp/ev/manga_c.npy', np.stack([C, T, f1, f2])); np.save('/tmp/ev/manga_u.npy', u)

# ---------------------------------------------------------------- la malla: el puño vuelve hacia dentro y se ve grueso
Q = X.copy(); ra = N(Q-C[:, None]); gor = .0022*(1-sua((np.arange(M)-PU+1.5)/1.2)); Q += ra*gor[:, None, None]      # la vista del puño va por encima de la manga
den = [Q[0]-ra[0]*.0016-T[0]*.0016, Q[0]-ra[0]*.0040-T[0]*.0006, Q[2]-ra[2]*.0062, Q[6]-ra[6]*.0070]; Q = np.concatenate([V(den[::-1]), Q]); nd = 4; MT = M+nd
vm = np.r_[-V([.028, .012, .0040, .0018]), u]; ci = np.linalg.norm(np.roll(X, -1, 1)-X, axis=2).sum(1); AN = np.median(ci)*1000; print('vuelta mm', AN.round())
I = lambda i, j: i*S+j % S; F = [(I(i, j), I(i, j+1), I(i+1, j+1), I(i+1, j)) for i in range(MT-1) for j in range(S)]; me = bpy.data.meshes.new('manga'); me.from_pydata(Q.reshape(-1, 3).tolist(), [], F); mg = bpy.data.objects.new('manga', me); bpy.context.scene.collection.objects.link(mg)
Lg = 460.; uvl = me.uv_layers.new(name='UV'); vv = (vm*1000+34)/Lg; k = 0
for i in range(MT-1):
    for j in range(S):
        for a_, b_ in ((i, j), (i, j+1), (i+1, j+1), (i+1, j)): uvl.data[k].uv = (b_/S, vv[a_]); k += 1
me.shade_smooth(); me.update(); nq = V([p.normal[:] for p in me.polygons]).reshape(MT-1, S, 3); print('normales hacia fuera', (nq[20:60]*(Q[20:60]-Q[20:60].mean(1, keepdims=True))).sum(2).mean() > 0)
# ---------------------------------------------------------------- la tela de cerca (mm): sarga de lona, costuras dobles, botón, bordes gastados, mugre
TT = 2048; yy, xx = np.mgrid[0:TT, 0:TT]; U = (xx+.5)/TT*AN; W = (yy+.5)/TT*Lg-34; ru = lambda e, sd, a=1.: (lambda r: r/r.std())(gf(np.random.RandomState(sd).randn(TT, TT), (e*TT/Lg*a, e*TT/AN), mode=('nearest', 'wrap')))
dx = ru(9, 1)*.25; p1 = .80; tr = np.sin(2*np.pi*(U/ (AN/round(AN/p1))+W/1.35+dx)); hl = np.sin(2*np.pi*(U/(AN/round(AN/(p1*.5)))))*.35; h = (tr*.5+hl*.3)*.055+ru(.35, 2)*.012+ru(1.6, 3)*.012
fin = u[PU]*1000; cx = AN*.25        # la costura larga por debajo del brazo
ho_ = lambda q, a: np.exp(-(q/a)**2)
def puntada(q, s, paso=3.1):      # q: distancia a la línea, s: a lo largo
    f = (s/paso) % 1; hil = ho_(q, .42)*np.clip(np.sin(np.pi*np.clip((f-.12)/.76, 0, 1)), 0, 1)**.4; return hil, ho_(q, .9)
hil = np.zeros((TT, TT)); hun = hil.copy()
for q, s in ((W-3.2, U), (W-fin+2.0, U), (W-fin+5.2, U), (np.where(W > fin, U-cx-1.6, 99), W), (np.where(W > fin, U-cx-6.4, 99), W)): a_, b_ = puntada(q, s); hil = np.maximum(hil, a_); hun = np.maximum(hun, b_)
bor = .55*sua((fin+.35-W)/.7)*(W > -5); h += bor-hun*.16+hil*.20; cor = np.where(W > fin, np.exp(-((U-cx+.2)/.35)**2), 0); h -= cor*.28; h += np.where(W > fin, sua((U-cx)/.4)*sua((cx+8-U)/.6), 0)*.30; h += hun*ru(2.2, 4)*.03
# el frunce de las costuras y las arrugas pequeñas que la malla no tiene
fr = np.exp(-(np.minimum(np.abs(W-fin)/7, 9))**2)*np.sin(2*np.pi*U/6.5+ru(12, 6)*1.6)*.16*(W > fin-.5); h += fr+ru(4.5, 7, .55)*.05*sua((W-fin)/12)
# el botón con sus cuatro agujeros
bx, by = AN*.62, fin*.52; rb = np.hypot(U-bx, W-by); bot = sua((7.2-rb)/.35); hb = 1.5*np.sqrt(np.clip(1-(rb/9.5)**2, 0, 1))+.35*np.exp(-((rb-5.9)/.6)**2)-.3*ho_(rb, 3.6); ag = np.maximum.reduce([ho_(np.hypot(U-bx-a_*1.25, W-by-b_*1.25), .62) for a_ in (-1, 1) for b_ in (-1, 1)]); hz = np.maximum(ho_(np.abs((U-bx)-(W-by)), .5), ho_(np.abs((U-bx)+(W-by)), .5))*(rb < 2.1); h = h*(1-bot)+(hb+.55-ag*.7*(1-hz)+hz*.35)*bot; som = np.exp(-(np.clip(rb-7.2, 0, 9)/1.1)**2)*(1-bot)
# curvatura de la malla: los filos de las arrugas se gastan y los fondos guardan la mugre
n_ = np.cross(np.roll(X, -1, 1)-np.roll(X, 1, 1), np.gradient(X, axis=0)); n_ = N(n_); n_ *= np.sign((n_*ra).sum(2).mean()); lap = np.stack([gf(X[..., i], (1.6, 1.6), mode=('nearest', 'wrap')) for i in range(3)], 2)-X; cu = -(lap*n_).sum(2)*1000; cu = cu/np.percentile(np.abs(cu), 95); vf = np.interp(W[:, 0], u*1000, np.arange(M)); cu = mc(np.pad(cu, ((0, 0), (0, 1)), 'wrap'), [np.repeat(vf[:, None], TT, 1), xx/TT*S], order=1); print('filos', cu.min().round(2), cu.max().round(2))
lin = lambda c: np.where(V(c) < .04045, V(c)/12.92, ((V(c)+.055)/1.055)**2.4); srgb = lambda c: np.where(c < .0031308, c*12.92, 1.055*np.clip(c, 0, None)**(1/2.4)-.055); mz = lambda a_, b_, k_: a_*(1-k_[..., None])+b_*k_[..., None]
base = lin([.315, .285, .215]); co = base*(1+.10*ru(28, 8)+.07*ru(6, 9)+.05*ru(1.2, 10))[..., None]*(1+.20*tr+.10*hl)[..., None]
gas = np.clip(sua((cu-.25)/.9)*.55*(1+.35*ru(2.4, 11))+hil*0+sua((3.2-np.abs(W-.2))/3.4)*.62*(1+.4*ru(1.8, 12))+np.exp(-((W-fin)/.9)**2)*.35, 0, 1)*(.65+.35*(tr+1)/2); co = mz(co, lin([.52, .475, .375])*np.ones_like(co), gas*.75)
mug = np.clip(sua((-cu-.1)/.9)*.55+sua((ru(17, 13)+.35*ru(4, 14)-.5)/1.1)*.6+sua((26-W)/30)*.42*(1+.35*ru(5, 15))+hun*.35+cor*.8, 0, 1); co = mz(co, lin([.115, .095, .072])*np.ones_like(co), mug*.72)
sang = np.zeros((TT, TT)); rr = np.random.RandomState(8)      # salpicaduras secas
for a_ in range(26): c0, c1, r_ = rr.uniform(0, AN), rr.uniform(8, 120), rr.uniform(.4, 1.9)*(2.2 if a_ < 3 else 1); q = np.hypot((U-c0+AN/2) % AN-AN/2, (W-c1)*.85); sang = np.maximum(sang, sua((r_-q+ru(1.1, 16)*.25)/.5))
co = mz(co, lin([.16, .035, .028])*np.ones_like(co), sang*.75); co = mz(co, lin([.62, .56, .42])*(1-.45*mug)[..., None], hil*.85)
co = mz(co, lin([.085, .06, .045])*(1+.25*ru(1.5, 17))[..., None], bot*1.); co = mz(co, lin([.45, .40, .30])*np.ones_like(co), bot*hz*.8); co *= (1-.6*som)[..., None]; co *= (1-.75*sua((-W-.3)/2.))[..., None]
br = np.clip(.86-.10*gas+.05*mug, 0, 1)*(1-bot)+bot*(.42+.1*ru(1.5, 17)); br = np.clip(br-sang*.12, .2, 1)
gx = (np.roll(h, -1, 1)-np.roll(h, 1, 1))/(2*AN/TT); gy = np.gradient(h, axis=0)/(Lg/TT); nm = N(np.stack([-gx, -gy, np.ones_like(gx)], 2)); ao = np.clip(1+np.minimum(cu, 0)*.18, .5, 1); co *= ao[..., None]
wr = lambda nom, I_: cv2.imwrite(f'{D}/{nom}', (np.clip(I_, 0, 1)*255+.5).astype(np.uint8)[::-1])
wr('manga_color.png', srgb(co)[..., ::-1]); wr('manga_normal.png', (nm*.5+.5)[..., ::-1]); wr('manga_brillo.png', br)
mt = bpy.data.materials.new('evan_manga'); mt.use_nodes = True; nt = mt.node_tree; bs = nt.nodes['Principled BSDF']
def tx(nom, nc): i = nt.nodes.new('ShaderNodeTexImage'); i.image = bpy.data.images.load(f'{D}/{nom}'); i.image.colorspace_settings.name = 'Non-Color' if nc else 'sRGB'; return i.outputs[0]
nt.links.new(tx('manga_color.png', 0), bs.inputs['Base Color']); nt.links.new(tx('manga_brillo.png', 1), bs.inputs['Roughness']); nn = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tx('manga_normal.png', 1), nn.inputs[1]); nt.links.new(nn.outputs[0], bs.inputs['Normal']); bs.inputs['Specular IOR Level'].default_value = .25; me.materials.append(mt)
# ---------------------------------------------------------------- fuera el brazo que la manga tapa (se deja 3,5 cm dentro del puño)
import bmesh; bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if (V(v.co[:])-a0)@T[0] > .035], context='VERTS'); bm.to_mesh(o.data); bm.free()
np.savez(sal.replace('.blend', '.npz'), **{k_: z[k_] for k_ in z.files}, u=u, C=C, T=T, vm=vm, S=S); bpy.ops.wm.save_as_mainfile(filepath=sal); print('MANGA OK', len(me.polygons)*2, 'triángulos')
