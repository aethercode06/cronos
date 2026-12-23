"""La madre, paso 3: piel. Proyecta la cara de referencia.jpg (enderezada) sobre la malla sonriente, iguala el color del
resto del cuerpo, y dibuja las venas negras (grietas que se ramifican) en cuello, pecho, brazos, manos y pies.
   python3 piel.py <cara.blend> <datos> <cara_ref.png> <carpeta de salida>  → cabeza.jpg, cuerpo.jpg + máscara de aspereza"""
import bpy, sys, os, json, numpy as np, cv2
aq = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, aq+'/../damian3d')
from rast import rasterizar, ruido
from mathutils.bvhtree import BVHTree
from mathutils import Vector, Matrix
from scipy.spatial import cKDTree
src, dat, ref, out = sys.argv[1:5]; os.makedirs(out, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=src); o = bpy.data.objects['Human']; me = o.data
c = np.array(json.load(open(aq+'/cara_ajuste.json'))['cam']); cen = np.array([0, 0, 1.70])
x, y, z = c[:3]; cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
Rm = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])@np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])@np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]); d0 = np.exp(c[3]); f = c[4]*d0
ojo = cen-Rm.T@np.array([0, d0, 0])
# dos materiales: la cabeza con su rincón de la textura ampliado (u .635-1, v .14-.82)
U0, U1, V0, V1 = .635, 1.0, .14, .825; uvl = me.uv_layers.active.data; uv0 = np.array([u.uv for u in uvl])
im0 = [i for i in bpy.data.images if 'diffuse' in i.name and 'female' in i.name][0]; W0 = im0.size[0]; px = (np.array(im0.pixels[:]).reshape(W0, W0, 4)[::-1, :, :3]*255).astype(np.uint8)[:, :, ::-1]
cab = np.zeros(len(me.polygons), bool)
for p in me.polygons: u = uv0[list(p.loop_indices)].mean(0); cab[p.index] = U0 < u[0] and V0 < u[1] < V1 and p.center.z > 1.42 and abs(p.center.x) < .2      # (un trozo del antebrazo caía en el mismo rincón)
S = 2048
tr = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())
def zona(m, ajuste):
    for p in me.polygons: p.material_index = int(m[p.index])
    uvl.foreach_set('uv', ajuste(uv0).astype(np.float32).ravel()); return rasterizar(me, Matrix(), S, 1)
while len(me.materials) < 2: me.materials.append(me.materials[0])
uc = lambda u: np.stack([(u[:, 0]-U0)/(U1-U0), (u[:, 1]-V0)/(V1-V0)], 1)
Pc, Nc, Mc = zona(cab, uc); Pb, Nb, Mb = zona(~cab, lambda u: u); print('texeles', Mc.mean(), Mb.mean())
crop = px[int((1-V1)*W0):int((1-V0)*W0), int(U0*W0):W0]; Bc = cv2.resize(crop, (S, S), interpolation=cv2.INTER_CUBIC).astype(np.float32); Bb = cv2.resize(px, (S, S)).astype(np.float32)
# ------------------------------------------------ la cara de la imagen
R = cv2.imread(ref); H, W = R.shape[:2]; pts = np.load(dat+'/ref_pts.npy')
lab = cv2.cvtColor(R, cv2.COLOR_BGR2LAB).astype(np.float32); L = lab[:, :, 0]
piel = np.zeros((H, W), np.uint8)       # solo piel: óvalo de la cara (sin el pelo)
OF = np.array([int(max(0, np.load(dat+'/ref2.npy')[:, 0].min()-60)), int(max(0, np.load(dat+'/ref2.npy')[:, 1].min()-60))])
pc = np.array([(150, 215), (165, 120), (205, 40), (300, -40), (420, -90), (510, -100), (620, -80), (720, -30), (790, 60), (830, 150), (850, 260), (858, 400), (855, 520), (845, 640), (820, 760), (770, 880), (690, 975), (600, 1035), (510, 1050), (420, 1030), (340, 960), (270, 850), (205, 740), (165, 640), (145, 520), (130, 400), (135, 300)])+OF
cv2.fillPoly(piel, [pc.astype(np.int32)], 255); mp_ = cv2.GaussianBlur(piel, (0, 0), 16).astype(np.float32)/255; mp_ = np.clip((mp_-.5)*2, 0, 1)
boca = np.zeros((H, W), np.uint8); cv2.fillPoly(boca, [pts[[78, 191, 80, 81, 82, 13, 312, 311, 310, 415, 308, 324, 318, 402, 317, 14, 87, 178, 88, 95]].astype(np.int32)], 255)
ojos = np.zeros((H, W), np.uint8)
for q in ([33, 246, 161, 160, 159, 158, 157, 173, 133, 155, 154, 153, 145, 144, 163, 7], [263, 466, 388, 387, 386, 385, 384, 398, 362, 382, 381, 380, 374, 373, 390, 249]): cv2.fillPoly(ojos, [pts[q].astype(np.int32)], 255)
# quitar parte de la luz de la foto (solo la de baja frecuencia, y sin tocar cuencas ni labios)
fx = (piel > 0) & (L > 60); bl = cv2.GaussianBlur(np.where(fx, L, 0).astype(np.float32), (0, 0), 90)/np.maximum(cv2.GaussianBlur(fx.astype(np.float32), (0, 0), 90), 1e-3); med = np.median(L[fx]); L2 = np.clip(L*(med/np.maximum(bl, 40))**.65, 0, 255)
lab2 = lab.copy(); lab2[:, :, 0] = L2; R2 = cv2.cvtColor(np.clip(lab2, 0, 255).astype(np.uint8), cv2.COLOR_LAB2BGR).astype(np.float32)
def muestra(I, p): return cv2.remap(I, p[..., 0].astype(np.float32), p[..., 1].astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
def proy(P): q = (P-cen)@Rm.T; d = d0+q[..., 1]; return np.stack([c[5]+f*q[..., 0]/d, c[6]-f*q[..., 2]/d], -1)
pr = proy(Pc); v = ojo-Pc; v /= np.linalg.norm(v, axis=-1, keepdims=True); fr = (v*Nc).sum(-1); q = np.clip((fr-.22)/.33, 0, 1); q = q*q*(3-2*q)
k = q*muestra(mp_, pr)*Mc; cand = np.argwhere(k > .01)
for i, j in cand[::1]:                                         # lo que tapa la nariz, los labios…
    P = Vector(Pc[i, j]); h = tr.ray_cast(P+Vector(v[i, j])*.004, Vector(v[i, j]), .2)
    if h[0] is not None: k[i, j] = 0
k *= 1-muestra(cv2.dilate(boca, np.ones((5, 5))).astype(np.float32)/255, pr)
k *= 1-muestra(cv2.erode(ojos, np.ones((9, 9))).astype(np.float32)/255, pr)
k = np.where(cv2.erode((k > .02).astype(np.uint8), np.ones((3, 3))) > 0, k, 0); k = cv2.GaussianBlur(k.astype(np.float32), (0, 0), 2.5)*(k > 0)
col = muestra(R2, pr)
# color del resto: media y contraste de la piel de la imagen (mejillas, frente y mentón)
rs = cv2.cvtColor(R2.astype(np.uint8), cv2.COLOR_BGR2LAB).astype(np.float32); mm = (piel > 0) & (rs[:, :, 0] > 95); mu = rs[mm].mean(0)
def iguala(B, M):
    a = cv2.cvtColor(np.clip(B, 0, 255).astype(np.uint8), cv2.COLOR_BGR2LAB).astype(np.float32); m0 = a[M].mean(0); s0 = a[M].std(0)
    a = (a-m0)*np.array([.85, .55, .45])+mu*np.array([.93, 1, 1]); return a
def manchas(a, P, M, sem):
    n1 = ruido(P, 9, sem); n2 = ruido(P, 38, sem+9); n3 = ruido(P, 160, sem+20)
    a[:, :, 0] += (n1-.5)*26+(n2-.5)*20+(n3-.5)*13; a[:, :, 1] += (n2-.45)*9; a[:, :, 2] += (n1-.5)*7
    g = np.clip((n1*.6+n2*.6-.72)/.25, 0, 1); a[:, :, 0] -= g*34; return a
Ac = manchas(iguala(Bc, Mc), Pc, Mc, 3); Ab = manchas(iguala(Bb, Mb), Pb, Mb, 3)
# ------------------------------------------------ venas: caminos que andan por la superficie y se ramifican
rng = np.random.default_rng(12); ven = []       # puntos (x, y, z, radio)
def camina(p, d, r, largo, prof=0, quieb=.55):
    p = Vector(p); d = Vector(d); n = int(largo/.0022); ang = 0
    for i in range(n):
        h = tr.find_nearest(p)
        if h[0] is None: return
        nor = h[1]; d = (d-nor*d.dot(nor)).normalized()
        if i % int(rng.integers(3, 7)) == 0: ang = rng.normal(0, quieb)
        dd = d.copy(); dd.rotate(Matrix.Rotation(ang, 3, nor)); p = h[0]+dd*.0022; rr = r*(1-.75*i/n)*(1+.3*rng.normal()); rr = max(.0003, rr)
        for t_ in (0, .33, .66): ven.append((*(h[0]+dd*(.0022*t_)), rr))
        d = (d*.93+dd*.07).normalized()
        if prof < 3 and rng.random() < .055/(prof+1)*1.6:
            q = d.copy(); q.rotate(Matrix.Rotation(rng.choice([-1, 1])*rng.uniform(.5, 1.15), 3, nor)); camina(p, q, r*.62, largo*rng.uniform(.25, .55), prof+1, quieb)
VJ = {b.name.replace('mixamorig:', ''): (np.array(b.head_local), np.array(b.tail_local)) for b in bpy.data.objects['Human.rig'].data.bones}
for k_ in range(15):                                          # cuello y pecho, hacia abajo y hacia los hombros
    a = rng.uniform(-1.5, 1.5); camina((.062*np.sin(a), -.055*np.cos(a), rng.uniform(1.50, 1.60)), (.6*np.sin(a), -.2, rng.choice([-1, -1, .7])), .0016, rng.uniform(.07, .15))
for s, sg in (('Left', 1), ('Right', -1)):
    A, B = VJ[s+'ForeArm']; Hn, _ = VJ[s+'Hand']; Md, Mt = VJ[s+'HandMiddle1']; eje = (Hn-A)/np.linalg.norm(Hn-A)
    for k_ in range(6): t = rng.uniform(-.35, .75); p = A+(Hn-A)*t; u = rng.normal(size=3); u -= eje*(u@eje); camina(p+u/np.linalg.norm(u)*.04, eje*rng.choice([1, 1, -1]), .0013, rng.uniform(.08, .2), quieb=.45)
    for d in ('Index', 'Middle', 'Ring', 'Pinky'):              # dorso de la mano: del nudillo a la muñeca
        K_ = VJ[f'{s}Hand{d}1'][0]; arr = np.cross(VJ[s+'HandIndex1'][0]-VJ[s+'HandPinky1'][0], Md-Hn)*sg; arr /= np.linalg.norm(arr); 
        for q_ in (1, -1): 
            if arr[2]*q_ > 0: arr = arr*q_; break
        camina(K_+arr*.02, Hn-K_, .0010, .10, 1, quieb=.22); camina(K_+arr*.02, VJ[f'{s}Hand{d}2'][0]-K_, .0006, .04, 3, .2)
    for k_ in range(9): p = VJ[s+'Leg'][0]+(VJ[s+'Foot'][0]-VJ[s+'Leg'][0])*rng.uniform(.3, 1); u = rng.normal(size=3); camina(p+u*.03, (0, 0, -1), .0012, rng.uniform(.08, .16))
for k_ in range(9): a = rng.uniform(-2.6, 2.6); camina((.075*np.sin(a), -.08*np.cos(a)-.01, rng.uniform(1.64, 1.78)), (np.sin(a), 0, rng.choice([-1, 1])), .001, rng.uniform(.04, .09))
ven = np.array(ven); kd = cKDTree(ven[:, :3]); print('puntos de vena', len(ven))
def pinta_venas(a, P, M, menos=0):
    d, i = kd.query(P[M], distance_upper_bound=.008); ii = np.minimum(i, len(ven)-1); r = ven[ii, 3]; b = ruido(P[M][None], 700, 5)[0]; n = np.clip(1-(d-r*(.7+.6*b))/(.00045), 0, 1); hal = np.exp(-np.maximum(d-r, 0)/.0022)*.45; n[~np.isfinite(d)] = 0; hal[~np.isfinite(d)] = 0
    m = (1-menos[M]) if np.ndim(menos) else 1.; n *= m; hal *= m; q = a[M]; q[:, 0] = q[:, 0]*(1-hal*.55)*(1-n*np.where(P[M][:, 2] > 1.40, .74, .56)*(.55+.45*ruido(P[M][None], 60, 8)[0])); q[:, 1] = q[:, 1]*(1-hal*.3)+127*hal*.3; q[:, 2] = q[:, 2]*(1-hal*.5)+118*hal*.5; q[:, 1:] = q[:, 1:]*(1-n[:, None]*.8)+np.array([127, 121])*n[:, None]*.8; a[M] = q; return a
Ac = pinta_venas(Ac, Pc, Mc, np.clip(k*2.5, 0, 1)); Asv = Ab.copy(); Ab = pinta_venas(Ab, Pb, Mb, np.where(Pb[:, :, 2] > 1.40, .15, .5)); Asv = Asv*.8+Ab*.2      # en brazos, manos y piernas las venas van por debajo de la piel: a media fuerza y casi sin relieve
# cuero cabelludo oscuro bajo el pelo (la misma línea que pelo.py)
azc = np.abs(np.arctan2(Pc[:, :, 0], -(Pc[:, :, 1]+.075))); zl = np.interp(azc, np.radians([0, 35, 60, 78, 95, 120, 180]), [1.779, 1.775, 1.757, 1.728, 1.700, 1.655, 1.635]); pel = np.clip((Pc[:, :, 2]-zl+.010*(ruido(Pc, 90, 31)-.5)+.004)/.012, 0, 1)**1.3*Mc; Ac[:, :, 0] = Ac[:, :, 0]*(1-pel*.9)+18*pel*.9; Ac[:, :, 1:] = Ac[:, :, 1:]*(1-pel[..., None]*.9)+127*pel[..., None]*.9; k = k*(1-pel)
# manos y pies: puntas de los dedos y uñas negruzcas; plantas sucias
pu = [VJ[f'{s}Hand{d}3'] for s in ('Left', 'Right') for d in ('Thumb', 'Index', 'Middle', 'Ring', 'Pinky')]; g = np.zeros((S, S), np.float32)
for a_, b_ in pu: t = ((Pb-a_)@(b_-a_))/((b_-a_)@(b_-a_)); dd = np.linalg.norm(Pb-a_-np.clip(t, 0, 1.3)[..., None]*(b_-a_), axis=-1); g = np.maximum(g, np.clip((t-.1)/.8, 0, 1)*(dd < .016))
g = np.maximum(g*.8, np.clip((.17-Pb[:, :, 2])/.13, 0, 1)*(.35+.75*ruido(Pb, 34, 6))); g *= .6+.6*ruido(Pb, 120, 4); g = np.clip(g, 0, .9)*Mb; Ab[:, :, 0] *= 1-g*.72; Ab[:, :, 1:] = Ab[:, :, 1:]*(1-g[..., None]*.4)+np.array([131, 137])*g[..., None]*.4
bgr = lambda a: cv2.cvtColor(np.clip(a, 0, 255).astype(np.uint8), cv2.COLOR_LAB2BGR).astype(np.float32)
Cc = bgr(Ac); ad = np.clip(k, 0, 1)
def suave(I, m, s): b = cv2.GaussianBlur(I*m[..., None], (0, 0), s); return b/np.maximum(cv2.GaussianBlur(m, (0, 0), s), 1e-3)[..., None]
m1 = (k > .05).astype(np.float32); LFc = suave(col, m1, 60); LFb = suave(Cc, Mc.astype(np.float32), 60); cen_ = np.clip((cv2.GaussianBlur(m1, (0, 0), 55)-.62)/.33, 0, 1)*np.clip(k*1.6, 0, 1); cen_ = cv2.GaussianBlur(cen_, (0, 0), 14)[..., None]
col2 = np.clip(col/np.maximum(LFc, 12)*(LFc*cen_+LFb*(1-cen_)), 0, 255); Cc = Cc*(1-ad[..., None])+col2*ad[..., None]
# por dentro de la boca y los párpados
db = muestra(boca.astype(np.float32)/255, pr)*Mc*(Pc[:, :, 1] < -.04); dentro = (fr < .15) & (np.abs(Pc[:, :, 0]) < .05) & (np.abs(Pc[:, :, 2]-1.615) < .035) & (Pc[:, :, 1] < -.05) & Mc & (np.arange(S)[None] < .80*S)
m = np.clip(np.maximum(db, dentro*1.), 0, 1)[..., None]; Cc = Cc*(1-m)+np.array([14, 12, 30])*m
dj = muestra(cv2.dilate(ojos, np.ones((7, 7))).astype(np.float32)/255, pr)*Mc*(Pc[:, :, 1] < -.04)*(k < .3); Cc = Cc*(1-dj[..., None]*.85)+np.array([18, 14, 34])*dj[..., None]*.85
def rellena(C, M):     # margen alrededor de las islas
    m = M.astype(np.uint8); C = C.copy()
    for _ in range(14):
        b = cv2.blur(C*m[..., None], (3, 3)); w = cv2.blur(m.astype(np.float32), (3, 3)); n = (m == 0) & (w > 0); C[n] = (b[n]/w[n][:, None]); m[n] = 1
    return C
cv2.imwrite(out+'/cabeza.png', np.clip(rellena(Cc, Mc), 0, 255).astype(np.uint8)); cv2.imwrite(out+'/cuerpo.png', np.clip(rellena(bgr(Ab), Mb), 0, 255).astype(np.uint8))
# UV y materiales definitivos
u2 = uv0.copy(); lc = np.zeros(len(uv0), bool)
for p in me.polygons:
    p.material_index = 0 if cab[p.index] else 1
    if cab[p.index]: lc[list(p.loop_indices)] = True
u2[lc] = uc(uv0)[lc]; uvl.foreach_set('uv', u2.astype(np.float32).ravel()); me.materials.clear()
def mat(n, img, rug=.55):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(img); m.node_tree.links.new(t.outputs[0], b.inputs['Base Color']); b.inputs['Roughness'].default_value = rug; return m
me.materials.append(mat('madre_cabeza', out+'/cabeza.png')); me.materials.append(mat('madre_cuerpo', out+'/cuerpo.png'))
for p in me.polygons: p.material_index = 0 if cab[p.index] else 1
cv2.imwrite(out+'/cuerpo_rel.png', np.clip(rellena(bgr(Asv), Mb), 0, 255).astype(np.uint8)); cv2.imwrite(out+'/cabeza_r.png', cv2.resize(np.clip(140+110*pel, 0, 255).astype(np.uint8), (512, 512), interpolation=cv2.INTER_AREA))      # aspereza: el cuero cabelludo no brilla
bpy.ops.file.pack_all(); bpy.ops.wm.save_as_mainfile(filepath=out+'/piel.blend'); print('PIEL OK')
