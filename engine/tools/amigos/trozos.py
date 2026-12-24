"""Lo que Damian hace con Tomás. python3 trozos.py <carpeta con tomas_f.blend y tomas_m.blend> <salida (greywood/amigos)>
tomas.glb: en el gancho, ya sin la pierna izquierda (cortada a media pierna, el pantalón serrado).
tomas_mesa.glb: en la mesa de la despensa: el tronco con la cabeza, boca arriba; el brazo, la pierna y los trozos, cortados.
tomas_asado.glb: la pantorrilla asada en su bandeja, con lonchas ya cortadas. Origen de los tres: el sitio donde se apoyan."""
import bpy, bmesh, sys, os, math, numpy as np, cv2
from mathutils import Vector, Matrix
carp, sale = sys.argv[1:3]; rng = np.random.default_rng(3); TMP = '/tmp/am/tro'; os.makedirs(TMP, exist_ok=True)
from scipy import ndimage as nd
G = nd.gaussian_filter(rng.random((48,)*3), .9, mode='wrap'); G = (G-G.min())/(G.max()-G.min()); ruido = lambda p, f: nd.map_coordinates(G, (np.asarray(p)*f).T % 48, order=1, mode='grid-wrap'); ss = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
# ------------------------------------------------------------------ texturas: el corte (piel, grasa, músculo en haces, hueso con tuétano) y lo asado
def corte_tex(f, asado):
    T = 512; y, x = np.mgrid[0:T, 0:T]/T*2-1; r = np.hypot(x, y); a = np.arctan2(y, x); q = np.stack([x.ravel()*.5, y.ravel()*.5, 0*x.ravel()], 1); n = lambda k: ruido(q, k).reshape(T, T); r2 = r+(n(14)-.5)*.05
    pt = rng.random((46, 2))*2-1; d = np.sort(np.stack([np.hypot(x+(n(30)-.5)*.10-c[0], y+(n(34)-.5)*.10-c[1]) for c in pt]), 0); haz = d[1]-d[0]      # los haces, separados por tela blanca
    mus = np.array([.40, .055, .045])*(.62+.55*n(60)[..., None])*(.8+.4*n(18)[..., None]); C = mus; tela = ss(.030, .008, haz)[..., None]*.55; C = C*(1-tela)+np.array([.62, .42, .36])*tela
    gr = (ss(.80, .84, r2)*ss(1.0, .96, r2))[..., None]; C = C*(1-gr)+np.array([.70, .50, .30])*(.75+.4*n(90)[..., None])*gr; pi = ss(.945, .965, r2)[..., None]; C = C*(1-pi)+np.array([.42, .27, .22])*pi
    rh = np.hypot(x-.10, y+.06)+(n(26)-.5)*.03; hu = ss(.205, .19, rh)[..., None]; C = C*(1-hu)+np.array([.74, .66, .52])*(.8+.3*n(80)[..., None])*hu; tu = ss(.125, .11, rh)[..., None]; C = C*(1-tu)+np.array([.36, .10, .07])*(.7+.6*n(110)[..., None])*tu
    sa = ss(.55, .75, n(9)*.6+n(28)*.4)[..., None]*.7; C = C*(1-sa)+np.array([.17, .008, .008])*sa; R = .30+.25*n(40)
    if asado: g = C.mean(2, keepdims=True); C = (g*.55+C*.45)*np.array([1.05, .72, .50])*.95; C = C*(1-hu*.2); R = R+.12
    cv2.imwrite(f, (np.clip(C, 0, 1)[..., ::-1]*255).astype(np.uint8)); h = (haz*3).clip(0, .25)+n(70)*.10-hu[..., 0]*.05+gr[..., 0]*.08; h = cv2.GaussianBlur(h.astype(np.float32), (0, 0), 1.2); gx, gy = cv2.Sobel(h, cv2.CV_32F, 1, 0), cv2.Sobel(h, cv2.CV_32F, 0, 1); N_ = np.dstack([-gx*3, gy*3, np.ones_like(h)]); N_ /= np.linalg.norm(N_, axis=2, keepdims=True); cv2.imwrite(f.replace('.jpg', '_n.jpg'), ((N_[..., ::-1]*.5+.5)*255).astype(np.uint8)); cv2.imwrite(f.replace('.jpg', '_r.png'), np.dstack([0*R, R*255, 0*R+255]).astype(np.uint8))
def material(n, b, color=(1, 1, 1)):
    m = bpy.data.materials.new(n); m.use_nodes = True; N = m.node_tree; B = N.nodes['Principled BSDF']; t = N.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(b); N.links.new(t.outputs[0], B.inputs['Base Color'])
    r = N.nodes.new('ShaderNodeTexImage'); r.image = bpy.data.images.load(b.replace('.jpg', '_r.png')); r.image.colorspace_settings.name = 'Non-Color'; s = N.nodes.new('ShaderNodeSeparateColor'); N.links.new(r.outputs[0], s.inputs[0]); N.links.new(s.outputs[1], B.inputs['Roughness'])
    q = b.replace('.jpg', '_n.jpg')
    if os.path.exists(q): i = N.nodes.new('ShaderNodeTexImage'); i.image = bpy.data.images.load(q); i.image.colorspace_settings.name = 'Non-Color'; k = N.nodes.new('ShaderNodeNormalMap'); N.links.new(i.outputs[0], k.inputs[1]); N.links.new(k.outputs[0], B.inputs['Normal'])
    return m
# ------------------------------------------------------------------ cortar
def nuevo(n, me): o = bpy.data.objects.new(n, me); bpy.context.scene.collection.objects.link(o); return o
def corta(o, p, d, dentado=0., solo=None):
    """se queda con lo que está del lado contrario a d; el borde de la tela, serrado. Devuelve los puntos del borde"""
    bm = bmesh.new(); bm.from_mesh(o.data); p, d = Vector(p), Vector(d).normalized(); g = [q for q in (bm.verts[:]+bm.edges[:]+bm.faces[:]) if solo is None or (all(solo(v.co) for v in q.verts) if hasattr(q, 'verts') else solo(q.co))]
    r = bmesh.ops.bisect_plane(bm, geom=g, plane_co=p, plane_no=d, clear_outer=False); bo = [v for v in r['geom_cut'] if isinstance(v, bmesh.types.BMVert)]; ps = [v.co.copy() for v in bo]
    fuera = [v for v in bm.verts if (v.co-p).dot(d) > 1e-5 and (solo is None or solo(v.co))]; bmesh.ops.delete(bm, geom=fuera, context='VERTS')
    if dentado:
        s = set(ps_.index for ps_ in []) ; bm.verts.ensure_lookup_table()
        for v in bm.verts:
            if abs((v.co-p).dot(d)) < 1e-4 and v.is_boundary: v.co -= d*float(ruido([v.co], 160)[0]-.35)*dentado
    bm.to_mesh(o.data); bm.free(); o.data.update(); return ps
def tapa(ps, d, mat, encoge=.94, bulto=.012, hueso=.02, n='corte'):
    """la carne del corte: un disco con la forma del borde, algo abombado, y el hueso que asoma"""
    ps = np.array([tuple(p) for p in ps]); d = np.array(Vector(d).normalized()); c = (ps.max(0)+ps.min(0))/2; u = np.cross(d, [0, 0, 1.] if abs(d[2]) < .9 else [1., 0, 0]); u /= np.linalg.norm(u); w = np.cross(d, u); q = ps-c; X, Y = q@u, q@w; an = np.arctan2(Y, X); R = np.hypot(X, Y); nA, nR = 40, 11; vs, uv = [], []
    ra = []
    for i in range(nA): a = i/nA*2*np.pi-np.pi; k = np.abs((an-a+np.pi) % (2*np.pi)-np.pi) < .28; ra.append(R[k].max() if k.any() else np.nan)
    ra = np.array(ra); m = np.isnan(ra); ra[m] = np.interp(np.flatnonzero(m), np.flatnonzero(~m), ra[~m], period=nA); ra = nd.gaussian_filter1d(ra, 1.2, mode='wrap')*encoge
    for j in range(nR+1):
        t = j/nR
        for i in range(nA):
            a = i/nA*2*np.pi-np.pi; x, y = np.cos(a)*t, np.sin(a)*t; h = bulto*(1-t**3)+(ruido([[x, y, .3]], 9)[0]-.5)*.012*(1-t**6)+hueso*float(ss(.20, .16, np.hypot(x-.10, y+.06)))-.004*(t > .99); vs.append(c+u*x*ra[i]+w*y*ra[i]+d*h); uv.append((x*.5+.5, .5-y*.5))
    fs = [(j*nA+i, j*nA+(i+1) % nA, (j+1)*nA+(i+1) % nA, (j+1)*nA+i) for j in range(nR) for i in range(nA)]; me = bpy.data.meshes.new(n); me.from_pydata([tuple(v) for v in vs], [], fs); L = me.uv_layers.new()
    for l in me.loops: L.data[l.index].uv = uv[l.vertex_index]
    me.materials.append(mat); me.update(); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts[:nA], dist=1e-6); bm.faces.ensure_lookup_table(); (bmesh.ops.reverse_faces(bm, faces=bm.faces[:]) if sum((f.normal.dot(Vector(d)) for f in bm.faces)) < 0 else None); bm.to_mesh(me); bm.free(); [setattr(f, 'use_smooth', True) for f in me.polygons]; return nuevo(n, me)
def saca(obs, f):
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.export_scene.gltf(filepath=f, use_selection=True, export_format='GLB', export_apply=True, export_image_format='WEBP', export_image_quality=88, export_animations=False, export_yup=True); print('SALE', os.path.basename(f), os.path.getsize(f)//1024, 'KB')
corte_tex(TMP+'/crudo.jpg', False); corte_tex(TMP+'/asado.jpg', True)
def abre(n): bpy.ops.wm.open_mainfile(filepath=f'{carp}/{n}.blend')
def ob(n): return bpy.data.objects['tomas_'+n]
def quita(o, f):
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if f(v.co)], context='VERTS'); bm.to_mesh(o.data); bm.free(); o.data.update()
def copia(o, n): c = o.copy(); c.data = o.data.copy(); c.name = n; bpy.context.scene.collection.objects.link(c); return c
def mueve(obs, M): [(o.data.transform(M), o.data.update()) for o in obs]
def rota(eje, g): return Matrix.Rotation(math.radians(g), 4, eje)
def caja(obs): v = np.vstack([np.array([x.co for x in o.data.vertices]) for o in obs]); return v.min(0), v.max(0)
def apoya(obs, x, y, z=0.): a, b = caja(obs); mueve(obs, Matrix.Translation((x-(a[0]+b[0])/2, y-(a[1]+b[1])/2, z-a[2])))
T_ = ('eyebrow006', 'eyelashes01', 'high-poly', 'male_casualsuit01', 'piel', 'shoes01', 'short04', 'teeth_base'); PIERNA = lambda s: (lambda c: c.x*s > .0 and c.z < -.665)
# ================================================================== 1. en el gancho, sin la pierna izquierda
abre('tomas_f'); crudo = material('corte_crudo', TMP+'/crudo.jpg'); S = ob('male_casualsuit01')
ps = corta(S, (.12, -.14, -.845), (.10, -.05, -1), .05, PIERNA(1)); quita(ob('shoes01'), lambda c: c.x > 0); quita(ob('piel'), lambda c: c.x > 0 and c.z < -.95)
t1 = tapa(ps, (.10, -.05, -1), crudo, .90, .02, .035); mueve([t1], Matrix.Translation((0, 0, .022))); saca([ob(k) for k in T_]+[t1], f'{sale}/tomas.glb'); bpy.ops.wm.save_as_mainfile(filepath='/tmp/am/tomas_g.blend')
# ================================================================== 2. los trozos desnudos, del cuerpo entero en reposo
abre('tomas_m'); H = bpy.data.objects['Human']; rig = bpy.data.objects['Human.rig']
for m in H.modifiers: m.show_viewport = m.show_render = ('helpers' in m.name)
rig.data.pose_position = 'REST'; bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); D = bpy.data.meshes.new_from_object(H.evaluated_get(dg), depsgraph=dg); D.transform(H.matrix_world)
img = next(q.image for q in H.data.materials[0].node_tree.nodes if q.type == 'TEX_IMAGE' and q.image and 'normal' not in q.image.name.lower()); a = np.empty(img.size[0]*img.size[1]*4, np.float32); img.pixels.foreach_get(a); a = a.reshape(img.size[1], img.size[0], 4)[::-1, :, :3]; a = cv2.resize(a, (1024, 1024), interpolation=cv2.INTER_AREA)
y, x = np.mgrid[0:1024, 0:1024]/1024.; q = np.stack([x.ravel(), y.ravel(), 0*x.ravel()], 1); n = lambda k: ruido(q, k).reshape(1024, 1024); g = a.mean(2, keepdims=True); c = (a*.45+g*.55)*np.array([.84, .82, .78])*(.80+.3*n(70)[..., None]); li = ss(.5, .75, n(22))[..., None]*.4; c = c*(1-li)+np.array([.26, .17, .22])*li; sa = (ss(.52, .62, n(28)*.55+n(90)*.45)*.92)[..., None]; c = c*(1-sa)+np.array([.15, .010, .009])*(.6+.8*n(120)[..., None])*sa
cv2.imwrite(TMP+'/piel.jpg', (np.clip(c, 0, 1)[..., ::-1]*255).astype(np.uint8)); cv2.imwrite(TMP+'/piel_r.png', np.dstack([0*x, (.58-.28*sa[..., 0]+.1*n(60))*255, 0*x+255]).astype(np.uint8))
# asado: piel tostada que se cuartea, grasa que brilla, bordes quemados. Mapa cilíndrico (ángulo, largo)
W_ = 512; y, x = np.mgrid[0:W_, 0:W_]/W_; an = x*2*np.pi; q = np.stack([np.cos(an).ravel()*.16, np.sin(an).ravel()*.16, y.ravel()*1.1], 1); n = lambda k, z=0: ruido(q+z, k).reshape(W_, W_)
to = np.clip(n(12)*.6+n(30)*.3+n(75)*.2, 0, 1)[..., None]; c = np.array([.46, .20, .065])*(1-to)+np.array([.17, .058, .022])*to; c = c*(.75+.5*n(95)[..., None]); qm = ss(.60, .80, n(17, .3)*.6+n(45, .3)*.45)[..., None]; c = c*(1-qm)+np.array([.030, .018, .013])*qm; gt = 1-np.abs(n(34, .7)-.5)*2; gr = (ss(.93, .985, gt))[..., None]; c = c*(1-gr)+np.array([.36, .12, .06])*gr
for k in range(5):      # los tajos del cuchillo antes de asarla
    yy = .14+k*.17; d = np.abs(y-yy-.05*np.sin(an+k)); ta = ss(.016, .006, d)*ss(.75, .55, np.abs(((an-1.2+np.pi) % (2*np.pi))-np.pi)/2.); c = c*(1-ta[..., None])+np.array([.48, .22, .13])*(.6+.6*n(80)[..., None])*ta[..., None]
cv2.imwrite(TMP+'/asada.jpg', (np.clip(c, 0, 1)[..., ::-1]*255).astype(np.uint8)); h = cv2.GaussianBlur((n(60)*.35+qm[..., 0]*.2-gr[..., 0]*.35).astype(np.float32), (0, 0), 1.); gx, gy = cv2.Sobel(h, cv2.CV_32F, 1, 0), cv2.Sobel(h, cv2.CV_32F, 0, 1); N_ = np.dstack([-gx*3, gy*3, np.ones_like(h)]); N_ /= np.linalg.norm(N_, axis=2, keepdims=True); cv2.imwrite(TMP+'/asada_n.jpg', ((N_[..., ::-1]*.5+.5)*255).astype(np.uint8)); cv2.imwrite(TMP+'/asada_r.png', np.dstack([0*x, (.22+.35*n(50)+.25*qm[..., 0])*255, 0*x+255]).astype(np.uint8))
crudo = material('corte_crudo', TMP+'/crudo.jpg'); hecho = material('corte_asado', TMP+'/asado.jpg'); piel = material('piel_cruda', TMP+'/piel.jpg'); asada = material('piel_asada', TMP+'/asada.jpg')
def trozo(n, dentro, cortes, mat, mt, cil=None, hueso=.02):
    """la parte del cuerpo donde dentro(co) y del lado de acá de cada corte (punto, normal)"""
    o = nuevo(n, D.copy()); quita(o, lambda c: not dentro(c)); r = [o]
    for p, d in cortes: ps = corta(o, p, d, .006); r.append(tapa(ps, d, mt, .985, .014, hueso, n+'_corte'))
    o.data.materials.clear(); o.data.materials.append(mat)
    for f in o.data.polygons: f.material_index = 0; f.use_smooth = True
    if cil is not None:
        A, B = Vector(cil[0]), Vector(cil[1]); e = (B-A).normalized(); u = e.orthogonal().normalized(); w = e.cross(u); L = (B-A).length; uv = o.data.uv_layers.active.data
        for f in o.data.polygons:
            z = []
            for l in f.loop_indices: v = o.data.vertices[o.data.loops[l].vertex_index].co-A; z.append((math.atan2(v.dot(w), v.dot(u))/(2*math.pi)+.5, v.dot(e)/L))
            m = max(q[0] for q in z)
            for l, (s_, t_) in zip(f.loop_indices, z): uv[l].uv = (s_+(1. if m-s_ > .5 else 0.), t_)
    return r
izq = lambda c: c.x > .04; muslo = trozo('muslo', lambda c: izq(c) and .55 < c.z < .92 and c.x < .32, [((.13, 0, .845), (.1, .0, 1)), ((.155, -.02, .615), (0, .08, -1))], piel, crudo)
pant = trozo('pantorrilla', lambda c: izq(c) and .02 < c.z < .60, [((.16, 0, .515), (.05, .1, 1)), ((.2, 0, .125), (0, .06, -1))], asada, hecho, ((.16, -.03, .52), (.204, -.01, .12)), .045)
E1, H1 = Vector((-.381, -.024, 1.315)), Vector((-.52, -.221, 1.182)); d = (H1-E1).normalized(); brazo = trozo('antebrazo', lambda c: c.x < -.33 and (c-E1).dot(d) > -.06, [(tuple(E1+d*.035), tuple(-d))], piel, crudo)
# lonchas ya cortadas de la pantorrilla
lon = []
for k in range(3):
    z0 = .50-.0; o = trozo(f'loncha{k}', lambda c: izq(c) and .30 < c.z < .56, [((.165, 0, .47-k*.03), (0, .1, 1)), ((.165, 0, .458-k*.03), (0, .1, -1))], asada, hecho, ((.16, -.03, .52), (.204, -.01, .12)), .0); mueve(o, rota('X', 0)@Matrix.Translation((-.165, .02, -.46+k*.03))); lon.append(o)
def endereza(obs, A, B, giro=0.): A, B = Vector(A), Vector(B); mueve(obs, rota('X', giro)@(B-A).rotation_difference(Vector((1, 0, 0))).to_matrix().to_4x4()@Matrix.Translation(-(A+B)/2))
endereza(muslo, (.13, 0, .845), (.155, -.02, .615), 40); endereza(pant, (.16, -.03, .52), (.204, -.01, .12), 100); endereza(brazo, E1, H1, -100)
apoya(pant, .0, .03); mueve(pant, rota('Z', 14)); apoya(pant, .02, .03)
for k, o in enumerate(lon): mueve(o, rota('X', 78 if k else 90)@rota('Z', 20*k)); apoya(o, -.13+.10*k, -.095, .004+.012*(k == 1))
asado = pant+[q for o in lon for q in o]; saca(asado, f'{sale}/tomas_asado.glb')
for n_, obs in (('muslo', muslo), ('brazo', brazo)): bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.ops.export_scene.gltf(filepath=f'{TMP}/{n_}.glb', use_selection=True, export_format='GLB', export_yup=True, export_image_format='WEBP')
[bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o not in asado]; bpy.ops.wm.save_as_mainfile(filepath='/tmp/am/tomas_asado.blend')
# ================================================================== 3. la mesa: el tronco con la cabeza, la pierna aparte y los trozos crudos
abre('tomas_f'); crudo = material('corte_crudo', TMP+'/crudo.jpg'); S = ob('male_casualsuit01')
P2 = copia(S, 'pernera'); ps = corta(P2, (-.12, -.14, -.74), (0, 0, 1), .02, None); quita(P2, lambda c: c.x > -.0 or c.z > -.70); ps = [p for p in ps if p.x < -.0 and p.x > -.24]; t2 = tapa(ps, (0, 0, 1), crudo, .90, .015, .03); Z2 = copia(ob('shoes01'), 'zapato'); quita(Z2, lambda c: c.x > 0); Q2 = copia(ob('piel'), 'tobillo'); quita(Q2, lambda c: c.x > 0 or c.z > -1.2)
tr = [ob(k) for k in T_ if k != 'shoes01']; quita(ob('piel'), lambda c: c.z < -.95); caps = []
for s in (1, -1): ps = corta(S, (.12*s, -.14, -.725), (.08*s, 0, -1), .03, PIERNA(s)); caps.append(tapa(ps, (.08*s, 0, -1), crudo, .92, .018, .035))
mano_ = lambda c: c.x < -.185 and c.z < -.10; ps = corta(S, (-.24, -.12, -.235), (-.12, 0, -1), .02, mano_); quita(ob('piel'), lambda c: c.x < -.18 and c.z < -.30); caps.append(tapa(ps, (-.12, 0, -1), crudo, .90, .012, .025)); tr += caps
tumba = rota('X', -90); mueve(tr, tumba); a, b = caja([S]); mueve(tr, rota('Z', 90)); apoya([S], 0, 0)
