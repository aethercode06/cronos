"""Damian, paso 6b: la cabeza. Mueve la cara del modelo hasta que cada rasgo cae donde está en la imagen, levanta la máscara de retazos
(con sus huecos para ojos, nariz y boca), le pone la pintura de la imagen, hilos y grapas de verdad, y ensucia cuello y manos.
   python3 cabeza.py <pesos.blend> <salida.blend> <carpeta texturas> <puntos ini.npy>"""
import bpy, bmesh, sys, os, math, numpy as np, cv2
from scipy.interpolate import RBFInterpolator
D_ = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, D_); sys.path.insert(0, D_+'/../damian3d'); from comun import *; from rast import rasterizar, ruido
from mathutils.bvhtree import BVHTree
src, out, tx, ini = sys.argv[1:5]; os.makedirs(tx, exist_ok=True); bpy.ops.wm.open_mainfile(filepath=src); hu = bpy.data.objects['Human']; ojos = next(o for o in bpy.data.objects if o.type == 'MESH' and o.name.startswith('Human.')); rig = rig_(); rng = np.random.default_rng(9)
c = lambda *q: np.array(q, float)/4+np.array([290, 90])                                              # puntos medidos en el recorte ×4 de la cara
paso = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((np.asarray(x, np.float32)-a)/(b-a), 0, 1))
L = np.load(ini); M = np.stack([CX+(L[:, 0]/1024-.5)*.36*PX, SUELO-(1.74-(L[:, 1]/1024-.5)*.36)*PX], 1)
# --- 1. rasgos en su sitio (solo a lo ancho y a lo alto; el fondo no se toca)
par = {468: (262, 405), 473: (460, 405), 1: (385, 545), 13: (370, 664), 152: (398, 812), 234: (170, 455), 454: (606, 450), 10: (380, 250), 172: (212, 690), 397: (566, 690), 61: (285, 668), 291: (462, 662), 129: (306, 565), 358: (424, 570), 168: (376, 385), 150: (268, 765), 379: (510, 765)}
A = np.array([M[k] for k in par]); Bi = c(*par.values()).reshape(-1, 2); fij = np.array([(x, y) for x in (300, 330, 385, 440, 470) for y in (318, 330)]+[(300, 200), (470, 200), (385, 96), (320, 140), (450, 140), (345, 112), (425, 112), (312, 260), (458, 260)], float)
rb = RBFInterpolator(np.r_[A, fij], np.r_[Bi-A, fij*0], kernel='thin_plate_spline', smoothing=2.)
def mueve(o, m):
    P = np.array([v.co for v in o.data.vertices]); q = a_imagen(P); d = rb(q[m]); P[m, 0] += d[:, 0]/PX; P[m, 2] -= d[:, 1]/PX; o.data.vertices.foreach_set('co', P.astype(np.float32).ravel()); o.data.update()
P = np.array([v.co for v in hu.data.vertices]); mueve(hu, (P[:, 2] > 1.565) & (abs(P[:, 0]) < .14))
Q = np.array([v.co for v in ojos.data.vertices])
for l, k in ((1, 473), (-1, 468)): m = Q[:, 0]*l > 0; ce = Q[m].mean(0); d = (np.array(par[k])/4+np.array([290, 90])); Q[m] = (Q[m]-ce)*1.0+np.array([(d[0]-CX)/PX, ce[1]+.001, (SUELO-d[1])/PX])
ojos.data.vertices.foreach_set('co', Q.astype(np.float32).ravel()); ojos.data.update()
# --- 2. malla más fina en la cara
bm = bmesh.new(); bm.from_mesh(hu.data); f = [e for e in bm.edges if all(v.co.z > 1.60 and v.co.y < -.055 and abs(v.co.x) < .10 for v in e.verts)]; bmesh.ops.subdivide_edges(bm, edges=f, cuts=1, use_grid_fill=True, smooth=.0); bm.normal_update(); bm.to_mesh(hu.data); bm.free()
E_ = 8; W, H = 220*E_, 240*E_; off = np.array([280, 80])                                            # mapas de la máscara, ×8
def pol(q, s=0): m = np.zeros((H, W), np.uint8); cv2.fillPoly(m, [((c(*q)-off)*E_).astype(np.int32)], 255); return (cv2.GaussianBlur(m, (0, 0), s) if s else m).astype(np.float32)/255
c_ = c; c = lambda *q: np.array(q, float).reshape(-1, 2)/4+np.array([290, 90])
hoL = [(255+56*math.cos(t)*(1.02), 428+43*math.sin(t)) for t in np.linspace(0, math.tau, 24)]; hoR = [(412, 415), (425, 392), (455, 374), (485, 368), (515, 376), (540, 398), (541, 436), (524, 458), (490, 470), (455, 462), (430, 445)]; boca = [(375, 470), (400, 492), (424, 530), (450, 600), (468, 660), (472, 728), (440, 706), (370, 716), (300, 720), (262, 700), (244, 655), (250, 610), (290, 545), (340, 490)]
cont = [(172, 250), (200, 160), (248, 136), (340, 118), (435, 120), (530, 165), (588, 235), (640, 300), (640, 500), (610, 640), (560, 730), (480, 795), (420, 818), (360, 818), (290, 800), (225, 750), (170, 660), (140, 480), (140, 330)]
hue = np.maximum(np.maximum(pol(hoL), pol(hoR)), pol(boca)); G = cv2.GaussianBlur(np.clip(pol(cont)-hue, 0, 1), (0, 0), 3.0)
gris = pol([(385, 310), (450, 268), (508, 236), (516, 300), (530, 370), (548, 420), (546, 512), (500, 548), (470, 600), (430, 500), (385, 395), (415, 380), (400, 340)], 3); fren = pol([(250, 145), (340, 125), (432, 122), (440, 180), (425, 236), (300, 246), (252, 238)], 3); nar = pol([(470, 650), (560, 600), (552, 690), (490, 750), (478, 720)], 3)
FOTO = cv2.imread(D_+'/referencia4.jpg'); y0, x0 = off[1]*4, off[0]*4; REC = cv2.resize(FOTO[y0:y0+H//2, x0:x0+W//2], (W, H), interpolation=cv2.INTER_CUBIC); lum = cv2.GaussianBlur(REC, (0, 0), 2.5).astype(np.float32).mean(-1); fino = np.clip(lum-cv2.GaussianBlur(lum, (0, 0), 26), -40, 40)
ALT = G*(.0052+.0016*gris*(1-hue)+.0014*fren+.0010*nar)+G*fino*.000022
def lee(I, q): u = ((q-off)*E_).astype(np.float32); return cv2.remap(I, u[:, 0].reshape(-1, 1), u[:, 1].reshape(-1, 1), cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT).reshape(len(q), -1)
P = np.array([v.co for v in hu.data.vertices]); N = np.array([v.normal for v in hu.data.vertices]); q = a_imagen(P); fr = paso(.02, -.02, P[:, 1]); cara = (P[:, 2] > 1.60) & (abs(P[:, 0]) < .125); h = np.zeros(len(P)); h[cara] = lee(ALT, q[cara])[:, 0]*fr[cara]
ore = (abs(P[:, 0]) > .083) & (P[:, 1] > -.04) & (P[:, 2] > 1.62) & (P[:, 2] < 1.85); 
for i in np.flatnonzero(ore): P[i, 0] = math.copysign(min(abs(P[i, 0]), .094), P[i, 0])              # orejas pegadas: van bajo el pelo y la máscara
P += N*h[:, None]; hu.data.vertices.foreach_set('co', P.astype(np.float32).ravel()); hu.data.update(); print('máscara', h.max(), int((h > .003).sum()))
# --- 3. pintura
S = 2048; base = None
for m in hu.data.materials:
    for nd in m.node_tree.nodes:
        if nd.type == 'TEX_IMAGE' and nd.image and nd.image.size[0] >= 1024 and base is None: im = nd.image; a = np.array(im.pixels[:], np.float32).reshape(im.size[1], im.size[0], 4)[::-1, :, 2::-1]; a = np.where(a <= .0031308, a*12.92, 1.055*np.maximum(a, 1e-6)**(1/2.4)-.055) if im.is_float else a; base = cv2.resize(a*255, (S, S), interpolation=cv2.INTER_AREA); print('piel', im.name, im.size[:])
while len(hu.data.uv_layers) > 1: hu.data.uv_layers.remove(hu.data.uv_layers[-1])
PP, N, Mk = rasterizar(hu.data, Matrix(), S); ys, xs = np.nonzero(Mk); p = PP[ys, xs]; nn = N[ys, xs]; q = a_imagen(p); r = lambda f, s, e=(1, 1, 1): ruido(p*np.array(e, np.float32), f, s); col = base[ys, xs]; n1, n2, n3, n4 = r(9, 1), r(30, 2), r(95, 3), r(300, 4)
# piel: curtida, rojiza, sucia; manos ensangrentadas
g = col.mean(-1, keepdims=True); col = g*np.array([.62, .72, 1.02], np.float32)*.74*(.72+.35*n1+.25*n2)[:, None]
def man(m, k, f=1.):
    global col; m = (np.clip(m, 0, 1)*f)[:, None]; col = col*(1-m)+np.array(k, np.float32)*m
mano = paso(1.42, 1.35, p[:, 2]); man(mano*paso(.42, .60, n1*.5+n2*.5), (32, 30, 96), .75); man(mano*paso(.52, .62, n2*.5+n3*.5), (20, 16, 74), .85); man(paso(.50, .75, n3*.6+n4*.4), (38, 46, 60), .40); man((1-mano)*paso(.35, .7, n2*.6+n1*.4), (30, 34, 70), .75); man((1-mano)*paso(1.60, 1.50, p[:, 2]), (30, 36, 52), .45)
g_ = col.mean(-1, keepdims=True); col = col+(g_*np.array([.80, .84, 1.30], np.float32)*.78-col)*(.55*mano)[:, None]      # sangre seca, no pintura
# cuello y cara: de la imagen
cc = (p[:, 2] > 1.50) & (abs(p[:, 0]) < .14); fx = ((q[:, 0])*4).astype(np.float32); fy = (q[:, 1]*4).astype(np.float32)
def toma(I):
    n_ = len(fx); w = 4096; k = (n_+w-1)//w; X = np.zeros(k*w, np.float32); Y = X.copy(); X[:n_], Y[:n_] = fx, fy; z = cv2.remap(I, X.reshape(k, w), Y.reshape(k, w), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE); return z.reshape(k*w, -1)[:n_]
foto = toma(FOTO).astype(np.float32); K = np.zeros(FOTO.shape[:2], np.uint8); cv2.fillPoly(K, [(c(188, 250, 235, 172, 262, 150, 340, 128, 430, 128, 520, 185, 575, 260, 600, 345, 602, 500, 585, 600, 548, 700, 545, 745, 500, 900, 430, 935, 330, 930, 255, 860, 240, 760, 208, 690, 182, 590, 176, 480, 178, 330)*4).astype(np.int32)], 255); K = cv2.GaussianBlur(cv2.erode(K, np.ones((7, 7))), (0, 0), 5); wf = toma(K)[:, 0]/255.*paso(.10, .34, -nn[:, 1])*cc
# cuero de los lados y la nuca de la máscara: retazos
en = cc & (p[:, 2] > 1.60); tan = np.array([70, 104, 132], np.float32); mar = np.array([38, 58, 96], np.float32); ret = (np.sin(p[:, 2]*70+p[:, 1]*35+2*n1) > 0); cu = np.where(ret[:, None], tan, mar)*(.45+.55*n2+.3*(n3-.5))[:, None]; lad = paso(.075, .085, abs(p[:, 0]))*paso(.03, .0, p[:, 1])*(p[:, 2] < 1.84)*en; col = col*(1-lad[:, None])+cu*lad[:, None]
cuero_c = en & (wf < .5); man(en*(p[:, 2] > 1.80)*paso(-.06, -.02, p[:, 1]), (26, 28, 32), .8)       # bajo el pelo, oscuro
col = col*(1-wf[:, None])+foto*1.12*wf[:, None]
C = np.zeros((S, S, 3), np.float32); C[ys, xs] = col; WF = np.zeros((S, S), np.float32); WF[ys, xs] = wf
def rellena(C, m, n=14):
    m = m.astype(np.uint8); C = C.astype(np.float32).copy()
    for _ in range(n):
        z = cv2.blur(C*m[..., None], (3, 3)); w = cv2.blur(m.astype(np.float32), (3, 3)); k = (m == 0) & (w > 0); C[k] = z[k]/w[k][:, None]; m[k] = 1
    return C
Lm = cv2.GaussianBlur(C.mean(-1), (0, 0), 1.0); hh = np.clip(Lm-cv2.GaussianBlur(Lm, (0, 0), 7), -26, 26)*.22; hn = np.zeros((S, S), np.float32); hn[ys, xs] = n4*1.2+n3*1.0; hh = np.where(Mk, hh*(.35+.65*WF)+hn*(1-WF)*.8, 0).astype(np.float32); gx, gy = cv2.Sobel(hh, cv2.CV_32F, 1, 0)/8, cv2.Sobel(hh, cv2.CV_32F, 0, 1)/8; e = cv2.erode(Mk.astype(np.uint8), np.ones((5, 5))) > 0; nm = np.dstack([-np.clip(gx*e*1.05, -.8, .8), np.clip(gy*e*1.05, -.8, .8), np.ones_like(gx)]); nm /= np.linalg.norm(nm, axis=-1, keepdims=True)
C = 255*(rellena(np.clip(C, 0, 255), Mk)/255)**.90; rojo = np.clip((C[:, :, 2]-np.maximum(C[:, :, 0], C[:, :, 1])-28)/40, 0, 1); ru = np.clip(.74-.30*rojo, .1, 1)
cv2.imwrite(tx+'/cabeza.png', C.clip(0, 255).astype(np.uint8)); cv2.imwrite(tx+'/cabeza_n.png', ((nm+1)*127.5).astype(np.uint8)[:, :, ::-1]); cv2.imwrite(tx+'/cabeza_r.png', (ru*255).astype(np.uint8))
# --- 4. hilos, cordel y grapas (tubitos pegados a la superficie)
T = BVHTree.FromObject(hu, bpy.context.evaluated_depsgraph_get()); bm = bmesh.new(); mats = []; hu_z = lambda x, y: (SUELO-y)/PX
def sup(pt, s=0.):
    x, y = c(*pt)[0]; X, Z = (x-CX)/PX, (SUELO-y)/PX; h = T.ray_cast(Vector((X, -1, Z)), Vector((0, 1, 0))); return np.array([X, (h[0].y if h[0] else -.1)-s, Z])
def tubo(P, r, mat, lados=5):
    P = np.asarray(P, float); an = None
    for i, p_ in enumerate(P):
        t = P[min(i+1, len(P)-1)]-P[max(i-1, 0)]; t /= np.linalg.norm(t)+1e-9; u = np.cross(t, [0, 1, 0.2]); u /= np.linalg.norm(u)+1e-9; v = np.cross(t, u); ri = r*(.55 if i in (0, len(P)-1) else 1); a = [bm.verts.new(p_+(u*math.cos(k)+v*math.sin(k))*ri) for k in np.linspace(0, math.tau, lados, endpoint=False)]
        if an:
            for k in range(lados): f = bm.faces.new((an[k], an[(k+1) % lados], a[(k+1) % lados], a[k])); f.smooth = True; f.material_index = mat
        an = a
def costura(L_, sep=11, lar=9, mat=0, r=.00075):
    L_ = np.array(L_, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L_, axis=0), axis=1))]
    for t in np.arange(4, s[-1], sep):
        o = np.array([np.interp(t, s, L_[:, 0]), np.interp(t, s, L_[:, 1])]); d = np.array([np.interp(t+2, s, L_[:, 0]), np.interp(t+2, s, L_[:, 1])])-np.array([np.interp(t-2, s, L_[:, 0]), np.interp(t-2, s, L_[:, 1])]); d /= np.linalg.norm(d)+1e-9; n_ = np.array([-d[1], d[0]])*lar*rng.uniform(.7, 1.25)+d*rng.normal()*2.5; tubo([sup(o-n_, -.0004), sup(o-n_*.6, .0007), sup(o, .0014), sup(o+n_*.6, .0007), sup(o+n_, -.0004)], r, mat, 4)
costura([(250, 150), (249, 195), (252, 236)]); costura([(258, 240), (300, 246), (350, 240), (400, 238)], 10, 8); costura([(432, 128), (441, 180), (428, 232), (405, 268), (382, 305)], 12, 13, 0, .0009); costura([(512, 245), (518, 310), (530, 372)], 11, 8); costura([(548, 440), (549, 508)], 11, 8); costura([(398, 402), (425, 455), (462, 500), (500, 545)], 12, 9); costura([(368, 720), (380, 770), (392, 800)], 12, 9); costura([(478, 730), (520, 720), (556, 660)], 12, 9)
costura([(255+60*math.cos(t), 428+47*math.sin(t)) for t in np.linspace(.2, 3.1, 14)], 13, 8, 1)
def cordel(L_, r, mat, alto=.002):                                                                # cuerda torcida
    L_ = np.array(L_, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L_, axis=0), axis=1))]; t = np.linspace(0, s[-1], max(6, int(s[-1]/5))); tubo([sup((np.interp(x, s, L_[:, 0]), np.interp(x, s, L_[:, 1])), alto+.0004*math.sin(i*2.1)) for i, x in enumerate(t)], r, mat)
cordel([(243, 226), (270, 262), (300, 295), (345, 330), (386, 366)], .0011, 1); cordel([(600, 488), (590, 520), (560, 585), (535, 612), (515, 588)], .0010, 1); cordel([(535, 612), (565, 640), (598, 668)], .0008, 1); cordel([(292, 232), (276, 270), (276, 305)], .0008, 1)
def grapa(a, b, r=.0013, sal=.007): A_, B_ = sup(a), sup(b); tubo([A_+[0, .003, 0], A_-[0, sal*.6, 0], (A_+B_)/2-[0, sal, 0], B_-[0, sal*.6, 0], B_+[0, .003, 0]], r, 2, 6)
for a, b in (((300, 608), (308, 708)), ((345, 662), (352, 736)), ((362, 668), (370, 730)), ((423, 648), (425, 750)), ((262, 620), (266, 672))): grapa(a, b, .0011 if a[0] != 422 else .0019)
m = bpy.data.meshes.new('costuras'); bm.to_mesh(m); bm.free(); o = bpy.data.objects.new('costuras', m); bpy.context.scene.collection.objects.link(o)
for n, k, me_, ro in (('hilo', (.012, .010, .009), 0, .8), ('cordel', (.30, .24, .16), 0, .85), ('grapa', (.20, .17, .15), .8, .45)): mt = bpy.data.materials.new('damian_'+n); mt.use_nodes = True; b = mt.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*k, 1); b.inputs['Metallic'].default_value = me_; b.inputs['Roughness'].default_value = ro; m.materials.append(mt)
gv = o.vertex_groups.new(name='mixamorig:Head'); gv.add(range(len(m.vertices)), 1., 'REPLACE'); md = o.modifiers.new('esq', 'ARMATURE'); md.object = rig; print('costuras', len(m.polygons))
mt = bpy.data.materials.new('damian_piel'); mt.use_nodes = True; nt = mt.node_tree; b = nt.nodes['Principled BSDF']
for f, s, cs in (('cabeza', 'Base Color', 0), ('cabeza_r', 'Roughness', 1)): t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f'{tx}/{f}.png'); nt.links.new(t.outputs[0], b.inputs[s]); t.image.colorspace_settings.name = 'Non-Color' if cs else 'sRGB'
t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(tx+'/cabeza_n.png'); t.image.colorspace_settings.name = 'Non-Color'; q_ = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(t.outputs[0], q_.inputs['Color']); nt.links.new(q_.outputs[0], b.inputs['Normal']); b.inputs['Specular IOR Level'].default_value = .35
hu.data.materials.clear(); hu.data.materials.append(mt); hu.data.polygons.foreach_set('material_index', [0]*len(hu.data.polygons)); [setattr(p_, 'use_smooth', True) for p_ in hu.data.polygons]
for m in ojos.data.materials:
    for nd in m.node_tree.nodes:
        if nd.type == 'TEX_IMAGE' and nd.image and 'ojos' not in tx+nd.image.name:
            im = nd.image; w_, h_ = im.size; a = np.array(im.pixels[:], np.float32).reshape(h_, w_, 4); g = a[:, :, :3].mean(-1); sat = a[:, :, :3].max(-1)-a[:, :, :3].min(-1); iris = np.clip((sat-.10)/.15, 0, 1)*(g < .75); gr_ = np.stack([g*.95, g*.80, g*.66], -1); a[:, :, :3] = a[:, :, :3]*(1-iris[..., None])+gr_*iris[..., None]; bl = (1-iris)*(g > .35); a[:, :, :3] *= 1-bl[..., None]*np.array([.30, .44, .46]); n_ = bpy.data.images.new('ojos', w_, h_); n_.pixels.foreach_set(a.ravel()); n_.filepath_raw = tx+'/ojos.png'; n_.file_format = 'PNG'; n_.save(); nd.image = bpy.data.images.load(tx+'/ojos.png'); print('ojos', im.name, w_)
bpy.ops.wm.save_as_mainfile(filepath=out); print('CABEZA OK')
