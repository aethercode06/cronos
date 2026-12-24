"""Damian sin la máscara: python3 cara_viva.py <montado.blend> <pesos b4.blend> <salida.blend> <carpeta tx> <mascara.glb>
Le añade al cuerpo la forma «cara» (la cabeza sin el grosor de la máscara y con los hilos escondidos), pinta la piel de debajo
(cabeza_cara.png: la de un muerto que ha seguido creciendo) y saca la máscara como pieza suelta para la mano."""
import bpy, bmesh, sys, os, re, math, numpy as np, cv2
D_ = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, D_); sys.path.insert(0, D_+'/../damian3d'); from comun import *; from rast import rasterizar, ruido
src, b4, out, tx, glb = sys.argv[1:6]
bpy.ops.wm.open_mainfile(filepath=b4); im = next(n.image for m in bpy.data.materials for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image and 'male_diffuse' in n.image.name); S = 2048
base = np.array(im.pixels[:], np.float32).reshape(im.size[1], im.size[0], 4)[::-1, :, 2::-1]*255; base = cv2.resize(base, (S, S), interpolation=cv2.INTER_AREA)
bpy.ops.wm.open_mainfile(filepath=src); ob = bpy.data.objects['cuerpo']; me = ob.data
# el grosor de la máscara, igual que en cabeza.py
t = open(D_+'/cabeza.py').read(); a = t.index('E_ = 8; W, H'); b = t.index("P = np.array([v.co for v in hu.data.vertices]); N = np.array([v.normal"); paso = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((np.asarray(x, np.float32)-a)/(b-a), 0, 1)); c = lambda *q: np.array(q, float)/4+np.array([290, 90]); exec(t[a:b].replace("D_+'/", "D_+'/"))
nv = len(me.vertices); P = np.array([v.co for v in me.vertices]); N = np.array([v.normal for v in me.vertices]); mi = np.array([p.material_index for p in me.polygons]); nom = [m.name for m in me.materials]
hv = np.zeros(nv, bool); [hv.__setitem__(list(p.vertices), True) for p in me.polygons if nom[p.material_index] in ('damian_hilo', 'damian_cordel', 'damian_grapa')]
fr = paso(.02, -.02, P[:, 1]); cara = (P[:, 2] > 1.60) & (abs(P[:, 0]) < .125) & ~hv; h = np.zeros(nv); h[cara] = lee(ALT, a_imagen(P)[cara])[:, 0]*fr[cara]; h = np.clip(h, 0, None)
if me.shape_keys: ob.shape_key_clear()
ob.shape_key_add(name='Basis'); k = ob.shape_key_add(name='cara'); K = P-N*h[:, None]; K[hv, 1] += .055
k.data.foreach_set('co', K.astype(np.float32).ravel()); k.value = 0.; print('cara: máscara', round(h.max()*1000, 1), 'mm', int((h > .002).sum()), 'vértices')
# --- la máscara suelta
CE = np.array([0., -.118, 1.752]); bm = bmesh.new(); bm.from_mesh(me); lay = [i for i, n in enumerate(nom) if n in ('damian_ojos',)]
co = cv2.dilate((pol(cont) > .5).astype(np.uint8), np.ones((9, 9)))*(1-(hue > .55)).astype(np.uint8)
def en(v): q = a_imagen(np.array(v.co)); x, y = ((q-off)*E_).astype(int); return 0 <= x < W and 0 <= y < H and co[y, x] and v.co.y < -.03 and v.co.z > 1.6
bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table(); fuera = [f for f in bm.faces if nom[f.material_index] == 'damian_ojos' or (nom[f.material_index] == 'damian_piel' and not all(en(v) for v in f.verts))]
for l in list(bm.verts.layers.deform.values()): bm.verts.layers.deform.remove(l)
for l in list(bm.verts.layers.shape.values()): bm.verts.layers.shape.remove(l)
bmesh.ops.delete(bm, geom=fuera, context='FACES'); [bm.verts.remove(v) for v in list(bm.verts) if not v.link_faces]
piel = [f for f in bm.faces if nom[f.material_index] == 'damian_piel']; bmesh.ops.recalc_face_normals(bm, faces=piel) if False else None
r = bmesh.ops.duplicate(bm, geom=piel+list({e for f in piel for e in f.edges})+list({v for f in piel for v in f.verts})); m0 = r['vert_map']; nf = [f for f in r['geom'] if isinstance(f, bmesh.types.BMFace)]; dv = {v for f in nf for v in f.verts}
bm.normal_update(); [setattr(v, 'co', v.co-v.normal*.0045) for v in dv]; bmesh.ops.reverse_faces(bm, faces=nf)                 # el revés: cuero oscuro
borde = [e for e in {e for f in piel for e in f.edges} if len(e.link_faces) == 1]; cosidas = []
for e in borde:
    x, y = e.verts; q = (m0[x], m0[y]); f = bm.faces.new((y, x, q[0], q[1])); f.material_index = 5; f.smooth = True; cosidas.append(f)
for f in nf: f.material_index = 5
mm = bpy.data.meshes.new('mascara'); bm.to_mesh(mm); bm.free(); [mm.materials.append(m) for m in me.materials]; re_ = bpy.data.materials.new('mascara_reves'); re_.use_nodes = True; mm.materials.append(re_)
V_ = np.array([v.co for v in mm.vertices]); mm.vertices.foreach_set('co', (V_-CE).astype(np.float32).ravel()); mm.update(); print('máscara suelta', len(mm.polygons), 'caras', V_.min(0).round(3), V_.max(0).round(3))
mo = bpy.data.objects.new('mascara', mm); bpy.context.scene.collection.objects.link(mo); [o.select_set(False) for o in bpy.data.objects]; mo.select_set(True); bpy.context.view_layer.objects.active = mo
bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB', use_selection=True, export_animations=False, export_yup=True, export_image_format='NONE', export_attributes=False, export_skins=False, export_morph=False); bpy.data.objects.remove(mo)
# --- la piel de debajo
bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[f for f in bm.faces if nom[f.material_index] != 'damian_piel'], context='FACES'); tm = bpy.data.meshes.new('t'); bm.to_mesh(tm); bm.free()
PP, NN, Mk = rasterizar(tm, Matrix(), S); ys, xs = np.nonzero(Mk); p = PP[ys, xs]; q = a_imagen(p); cab = cv2.imread(tx+'/cabeza.png').astype(np.float32); rr = lambda f, s, e=(1, 1, 1): ruido(p*np.array(e, np.float32), f, s); n1, n2, n3, n4 = rr(9, 1), rr(30, 2), rr(95, 3), rr(300, 4)
z = (p[:, 2] > 1.60) & (p[:, 1] < .0) & (abs(p[:, 0]) < .12); u = ((q-off)*E_).astype(np.float32)
def en_mapa(I): w = 4096; n = len(u); k_ = (n+w-1)//w; X = np.full(k_*w, -99., np.float32); Y = X.copy(); X[:n], Y[:n] = u[:, 0], u[:, 1]; return cv2.remap(I, X.reshape(k_, w), Y.reshape(k_, w), cv2.INTER_LINEAR).reshape(-1)[:n]
todo = pol(cont, 5); w = en_mapa(todo)*z*paso(.0, -.03, p[:, 1]); B = base[ys, xs]; g = B.mean(-1, keepdims=True); col = g*np.array([.86, .88, .90], np.float32)*.62+B*.20                   # pálida, sin sangre
def man(m, k_, f=1.):
    global col; m = (np.clip(m, 0, 1)*f)[:, None]; col = col*(1-m)+np.array(k_, np.float32)*m
man(paso(.45, .75, n1*.6+n2*.4), (112, 116, 122), .25); man(paso(.55, .72, n2*.5+n3*.5), (96, 86, 106), .20); man(paso(.58, .8, n3*.5+n4*.5), (74, 78, 90), .16)       # manchas, venas, poros
for ex, ey in ((262, 405), (460, 405)): d = np.linalg.norm((q-(np.array([ex, ey])/4+np.array([290, 90])))/np.array([17., 12.]), axis=1); man(np.exp(-d**2*1.0), (62, 54, 78), .62)          # ojeras
d = np.linalg.norm((q-(np.array([374, 690])/4+np.array([290, 90])))/np.array([24., 9.]), axis=1); man(np.exp(-d**2*1.3), (104, 88, 112), .45)                                                 # labios sin color
bo = cv2.GaussianBlur((cv2.dilate((pol(cont) > .5).astype(np.uint8), np.ones((3, 3)))-cv2.erode((pol(cont) > .5).astype(np.uint8), np.ones((31, 31)))).astype(np.float32), (0, 0), 7); man(en_mapa(bo)*(.5+.5*n2), (52, 48, 104), .62)           # la marca de años de llevarla
ci = np.zeros((H, W), np.float32); Z = np.zeros((H, W), np.uint8)
for L_ in ([(300, 250), (322, 300), (330, 352)], [(498, 560), (470, 600), (452, 650), (440, 690)], [(300, 640), (286, 600), (262, 560)]):                                                           # cicatrices cosidas: de pequeño, el padre
    Q_ = ((c(*L_)-off)*E_).astype(np.int32); cv2.polylines(Z, [Q_], False, 255, 9, cv2.LINE_AA)
    for (x0, y0), (x1, y1) in zip(Q_[:-1], Q_[1:]):
        L = math.hypot(x1-x0, y1-y0); n_ = np.array([-(y1-y0), x1-x0])/L
        for s in np.arange(10, L, 26): m_ = np.array([x0+(x1-x0)*s/L, y0+(y1-y0)*s/L]); cv2.line(Z, tuple((m_-n_*15).astype(int)), tuple((m_+n_*15).astype(int)), 200, 4, cv2.LINE_AA)
ci = cv2.GaussianBlur(Z, (0, 0), 2.2).astype(np.float32)/255; man(en_mapa(cv2.GaussianBlur(Z, (0, 0), 9).astype(np.float32)/255), (70, 62, 120), .55); man(en_mapa(ci), (52, 40, 84), .8)
man(paso(.42, .80, n1*.55+n2*.30+n3*.15), (52, 58, 70), .30)                                                                                                                                      # mugre
C = cab.copy(); C[ys, xs] = cab[ys, xs]*(1-w[:, None])+(255*(np.clip(col, 0, 255)/255)**1.0)*w[:, None]; F = np.zeros((S, S), np.float32); F[ys, xs] = w
m = Mk.astype(np.uint8); D = C.copy()
for _ in range(10): zz = cv2.blur(D*m[..., None], (3, 3)); wz = cv2.blur(m.astype(np.float32), (3, 3)); kk = (m == 0) & (wz > 0); D[kk] = zz[kk]/wz[kk][:, None]; m[kk] = 1
cv2.imwrite(tx+'/cabeza_cara.png', D.clip(0, 255).astype(np.uint8))
GR = np.zeros((S, S), np.float32); GR[ys, xs] = B.mean(-1)*.8-60*en_mapa(ci)*0+n4*3; gr = cv2.GaussianBlur(GR, (0, 0), .9); hh = np.clip(gr-cv2.GaussianBlur(gr, (0, 0), 5), -14, 14)*.10; ZZ = np.zeros((S, S), np.float32); ZZ[ys, xs] = en_mapa(ci); hh = hh+cv2.GaussianBlur(ZZ, (0, 0), 1.2)*1.6; gx, gy = cv2.Sobel(hh, cv2.CV_32F, 1, 0)/8, cv2.Sobel(hh, cv2.CV_32F, 0, 1)/8; nm = np.dstack([-gx, gy, np.ones_like(gx)]); nm /= np.linalg.norm(nm, axis=2, keepdims=True); v = cv2.imread(tx+'/cabeza_n.png').astype(np.float32); F = cv2.dilate(F, np.ones((9, 9)))[..., None]
cv2.imwrite(tx+'/cabeza_cara_n.png', (v*(1-F)+(nm[:, :, ::-1]+1)*127.5*F).astype(np.uint8)); print('piel de debajo OK')
bpy.ops.wm.save_as_mainfile(filepath=out)
