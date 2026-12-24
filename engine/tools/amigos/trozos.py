"""Lo que Damian hace con Tomás. python3 trozos.py <carpeta con tomas_f.blend y tomas_m.blend> <salida (greywood/amigos)>
tomas.glb: en el gancho, ya sin la pierna izquierda (cortada a media pierna, el pantalón serrado).
tomas_mesa.glb: en la mesa de la despensa: el tronco con la cabeza, boca arriba; el brazo, la pierna y los trozos, cortados.
tomas_asado.glb: la pantorrilla asada en su bandeja, con lonchas ya cortadas. Origen de los tres: el sitio donde se apoyan."""
import bpy, bmesh, sys, os, math, numpy as np, cv2
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import piel as PI
carp, sale = sys.argv[1:3]; rng = np.random.default_rng(3); TMP = '/tmp/am/tro'; os.makedirs(TMP, exist_ok=True)
from scipy import ndimage as nd
G = nd.gaussian_filter(rng.random((48,)*3), .9, mode='wrap'); G = (G-G.min())/(G.max()-G.min()); ruido = lambda p, f: nd.map_coordinates(G, (np.asarray(p)*f).T % 48, order=1, mode='grid-wrap'); ss = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
# ------------------------------------------------------------------ texturas: el corte (piel, grasa, músculo en haces, hueso con tuétano) y lo asado
FOTOS = []
for n_, (x0, y0, x1, y1), k_ in (('x_carne_cote_de_boeuf', (40, 205, 145, 290), 1), ('x_carne_cote_de_boeuf', (150, 235, 262, 268), 1), ('x_carne_cote_de_boeuf', (55, 288, 150, 306), 1), ('x_carne_eataly_steak_scanned_wit', (12, 392, 52, 486), 1), ('x_carne_eataly_steak_scanned_wit', (92, 392, 142, 440), 1)):
    I = cv2.imread(f'/tmp/am/scan/{n_}.png').astype(np.float32)/255; k = I.shape[0]/512; FOTOS.append(cv2.resize(I[int(y0*k):int(y1*k), int(x0*k):int(x1*k), ::-1], None, fx=3, fy=3, interpolation=cv2.INTER_CUBIC))
def de_foto(i, X, Y, giro, esc, dx, dy):
    """un trozo de foto, girado y repetido en espejo (en metros de foto: 0,1 m a lo ancho)"""
    I = FOTOS[i % len(FOTOS)]; h, w = I.shape[:2]; c, s_ = math.cos(giro), math.sin(giro); u = ((X*c-Y*s_)*esc+dx)*w; v = ((X*s_+Y*c)*esc*w/h+dy)*h; u = np.abs((u % (2*w))-w).clip(0, w-1.01); v = np.abs((v % (2*h))-h).clip(0, h-1.01); return cv2.remap(I, u.astype(np.float32), v.astype(np.float32), cv2.INTER_LINEAR)
ALTO = {}
def corte_tex(f, asado, cual=0):
    """un corte a hachazos: músculos de foto, cada uno a su altura, tela blanca a ratos, grasa amarilla desigual por fuera, coágulos y sangre que lo empapa"""
    T = 768; r0 = np.random.default_rng(20+cual); y, x = np.mgrid[0:T, 0:T]/T*2-1; r = np.hypot(x, y); an = np.arctan2(y, x); q = np.stack([x.ravel()*.09+cual, y.ravel()*.09, 0*x.ravel()], 1); n = lambda k, z=0., o=3: PI.fbm(q, k, o, z).reshape(T, T); n1 = lambda k, z=0.: ruido(q+z, k).reshape(T, T)
    X_, Y_ = x+(n(16)-.5)*.55, y+(n(18, 3)-.5)*.55; G1 = r0.random((9, 2))*1.7-.85; e = np.stack([np.hypot((X_-c[0])*(1+.5*math.sin(i)), (Y_-c[1])*(1+.5*math.cos(i))) for i, c in enumerate(G1)]); o = np.sort(e, 0); cel = e.argmin(0); gran = o[1]-o[0]
    C = np.zeros((T, T, 3), np.float32); H = np.zeros((T, T), np.float32)
    for i in range(len(G1)):
        m = cel == i; F_ = de_foto(int(r0.integers(5)), x, y, r0.random()*6.28, r0.uniform(.38, .62), r0.random(), r0.random()); k = r0.uniform(.84, 1.08) if not asado else r0.uniform(.93, 1.03); W = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 5); C += F_*k*W[..., None]; H[m] = r0.uniform(-.0035, .0035)
    H = cv2.GaussianBlur(H, (0, 0), 16); g = C.mean(2, keepdims=True); C = (C*1.05-g*.05)*np.array([.80, .50, .46]); fas = (ss(.055, .0, gran+(n(60)-.5)*.07)*ss(.42, .60, n(22, 5)))[..., None]*.75; C = C*(1-fas)+np.array([.60, .42, .34])*(.6+.6*n(120)[..., None])*fas; hund = ss(.09, .0, gran)*(.25+.75*n(20, 8)); H -= hund*.0022
    # la grasa, solo a ratos y con grumos; la piel, un hilo por fuera
    an2 = np.stack([np.cos(an).ravel()*.03+cual, np.sin(an).ravel()*.03, 0*x.ravel()], 1); gg = PI.fbm(an2, 40, 3).reshape(T, T); bor = .985-.10*np.clip((gg-.40)*4, 0, 1)-.03*n(70); gr = ss(bor-.02, bor+.02, r)[..., None]*.92; C = C*(1-gr)+np.array([.66, .47, .27])*(.55+.7*n(85, 1)[..., None])*gr; H += gr[..., 0]*(.002+.004*n(60, 2)); C *= (1-.35*ss(.975, 1., r))[..., None]
    fib = n1(330)*.6+n1(520, 2.)*.4; C = C*(.78+.44*fib[..., None])
    # sangre: charquitos en lo hondo, velo por todo, coágulos casi negros
    lago = ss(.45, .66, n(26, 9)*.7+hund*.35+ss(.0, -.006, H)*.25)[..., None]; velo = (.30+.45*n(12, 6))[..., None]; coa = ss(.60, .72, n(34, 11))[..., None]
    if not asado: C = C*(1-velo*np.array([.18, .62, .62])); C = C*(1-lago*.88)+np.array([.150, .006, .006])*(.5+.9*n(48)[..., None])*lago*.88; C = C*(1-coa*.75)+np.array([.040, .003, .004])*coa*.75; R = .46-.26*lago[..., 0]+.16*(n(90)-.5)-.1*velo[..., 0]
    else: g = C.mean(2, keepdims=True); C = (g*.75+C*.25)*np.array([1.10, .74, .50])*(.75+.5*n(30)[..., None]); qm = ss(.80, 1., r+(n(30)-.5)*.35)[..., None]; C = C*(1-qm*.72)+np.array([.05, .025, .015])*qm*.72; R = .50+.2*(n(80)-.5)
    H += (fib-.5)*.0022+(n(120)-.5)*.0030; ALTO[f] = cv2.GaussianBlur(H, (0, 0), 2.); cv2.imwrite(f, (np.clip(C, 0, 1)[..., ::-1]*255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 94]); h = H/(.16/T); gx, gy = cv2.Sobel(h.astype(np.float32), cv2.CV_32F, 1, 0)/8, cv2.Sobel(h.astype(np.float32), cv2.CV_32F, 0, 1)/8; k = 1/np.maximum(1, np.hypot(gx, gy)/1.1); N_ = np.dstack([-gx*k, gy*k, np.ones_like(h)]); N_ /= np.linalg.norm(N_, axis=2, keepdims=True); cv2.imwrite(f.replace('.jpg', '_n.jpg'), ((N_[..., ::-1]*.5+.5)*255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 93]); cv2.imwrite(f.replace('.jpg', '_r.png'), np.dstack([0*R, np.clip(R, .14, 1)*255, 0*R+255]).astype(np.uint8))
def hueso_tex(f):
    T = 256; y, x = np.mgrid[0:T, 0:T]/T; q = np.stack([np.cos(x*6.283).ravel()*.02, np.sin(x*6.283).ravel()*.02, y.ravel()*.05], 1); n = lambda k: PI.fbm(q, k, 3).reshape(T, T)[..., None]; C = np.array([.66, .56, .42])*(.6+.6*n(120)); s_ = ss(.42, .62, n(60)+.25*(y[..., None]-.4)); C = C*(1-s_*.85)+np.array([.16, .012, .010])*s_*.85; m = y[..., None] < .12; C = np.where(m, np.array([.20, .035, .025])*(.5+n(200)), C); cv2.imwrite(f, (np.clip(C, 0, 1)[..., ::-1]*255).astype(np.uint8)); cv2.imwrite(f.replace('.jpg', '_r.png'), np.dstack([0*x, (.55-.25*s_[..., 0])*255, 0*x+255]).astype(np.uint8))
def material(n, b, color=(1, 1, 1)):
    m = bpy.data.materials.new(n); m['foto'] = b; m.use_nodes = True; N = m.node_tree; B = N.nodes['Principled BSDF']; t = N.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(b); N.links.new(t.outputs[0], B.inputs['Base Color'])
    r = N.nodes.new('ShaderNodeTexImage'); r.image = bpy.data.images.load(b.rsplit('.', 1)[0]+'_r.png'); r.image.colorspace_settings.name = 'Non-Color'; s = N.nodes.new('ShaderNodeSeparateColor'); N.links.new(r.outputs[0], s.inputs[0]); N.links.new(s.outputs[1], B.inputs['Roughness'])
    q = b.replace('.jpg', '_n.jpg')
    if q != b and os.path.exists(q): i = N.nodes.new('ShaderNodeTexImage'); i.image = bpy.data.images.load(q); i.image.colorspace_settings.name = 'Non-Color'; k = N.nodes.new('ShaderNodeNormalMap'); N.links.new(i.outputs[0], k.inputs[1]); N.links.new(k.outputs[0], B.inputs['Normal'])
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
def tapa(ps, d, mat, encoge=.94, bulto=.006, hueso=.02, n='corte', sem=0, grueso=.0125):
    """la carne del corte: sigue el borde pero desgarrada, cada músculo a su altura; el hueso, partido y con astillas"""
    r0 = np.random.default_rng(sem+len(ps)); ps = np.array([tuple(p) for p in ps]); d = np.array(Vector(d).normalized()); c = (ps.max(0)+ps.min(0))/2; u = np.cross(d, [0, 0, 1.] if abs(d[2]) < .9 else [1., 0, 0]); u /= np.linalg.norm(u); w = np.cross(d, u); q = ps-c; X, Y = q@u, q@w; an = np.arctan2(Y, X); R = np.hypot(X, Y); nA, nR = 84, 22; ra = []
    for i in range(nA): a = i/nA*2*np.pi-np.pi; k = np.abs((an-a+np.pi) % (2*np.pi)-np.pi) < .2; ra.append(R[k].max() if k.any() else np.nan)
    ra = np.array(ra); m = np.isnan(ra); ra[m] = np.interp(np.flatnonzero(m), np.flatnonzero(~m), ra[~m], period=nA); ra = nd.gaussian_filter1d(ra, .8, mode='wrap')*encoge; A = np.arange(nA)/nA*2*np.pi-np.pi; ca = np.stack([np.cos(A)*.2+sem, np.sin(A)*.2, 0*A], 1); des = (PI.fbm(ca, 14, 3)-.5); alt = ALTO.get(mat.get('foto', ''), None); T = alt.shape[0] if alt is not None else 1
    t = np.linspace(0, 1, nR+1)[:, None]; x, y = np.cos(A)[None]*t, np.sin(A)[None]*t; P = np.stack([x.ravel(), y.ravel(), 0*x.ravel()], 1); hh = (PI.fbm(P*.09+sem, 16, 3)-.5).reshape(x.shape)*.030*(1-t**5); hh += alt[((y*.485+.5)*(T-1)).astype(int), ((x*.485+.5)*(T-1)).astype(int)]*1.5 if alt is not None else 0; hh += bulto*(1-t**2)-ss(.90, 1., t)*(.004+.010*np.clip(des+.2, 0, 1))[None]; rr = ra[None]*t*(1+des[None]*.10*ss(.6, 1., t))
    vs = c+u*(np.cos(A)[None]*rr)[..., None]+w*(np.sin(A)[None]*rr)[..., None]+d*hh[..., None]; uv = np.stack([x*.485+.5, .5-y*.485], -1).reshape(-1, 2); vs = vs.reshape(-1, 3)
    fs = [(j*nA+i, j*nA+(i+1) % nA, (j+1)*nA+(i+1) % nA, (j+1)*nA+i) for j in range(nR) for i in range(nA)]; me = bpy.data.meshes.new(n); me.from_pydata([tuple(v) for v in vs], [], fs); L = me.uv_layers.new()
    for l in me.loops: L.data[l.index].uv = uv[l.vertex_index]
    me.materials.append(mat); me.update(); bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bmesh.ops.remove_doubles(bm, verts=bm.verts[:nA], dist=1e-6); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); (bmesh.ops.reverse_faces(bm, faces=bm.faces[:]) if sum((f.normal.dot(Vector(d)) for f in bm.faces)) < 0 else None); bm.to_mesh(me); bm.free(); [setattr(f, 'use_smooth', True) for f in me.polygons]; o = nuevo(n, me)
    if hueso > 0:      # el hueso: un tubo partido
        k = 28; cb = c+u*ra.mean()*r0.uniform(-.16, .16)+w*ra.mean()*r0.uniform(-.16, .16); a = np.arange(k)/k*2*np.pi; as_ = PI.fbm(np.stack([np.cos(a)*.05+sem, np.sin(a)*.05, 0*a], 1), 60, 2); top = hueso*(.35+1.5*np.clip(as_-.25, 0, 1)**1.3); ov = 1+.12*np.cos(2*a+1); vv, uu = [], []
        for rad, h, v in ((1., -.03, .95), (1., 0*top, .7), (1., top, .32), (.80, top-.001, .26), (.62, top*.35-.004, .13), (.02, top*0-.002, .02)):
            for i in range(k): vv.append(cb+(u*np.cos(a[i])+w*np.sin(a[i])*.9)*grueso*rad*ov[i]+d*(np.broadcast_to(h, k)[i])); uu.append((i/k, v))
        ff = [(j*k+i, j*k+(i+1) % k, (j+1)*k+(i+1) % k, (j+1)*k+i) for j in range(5) for i in range(k)]; mb = bpy.data.meshes.new(n+'_hueso'); mb.from_pydata([tuple(v) for v in vv], [], ff); L = mb.uv_layers.new()
        for f in mb.polygons:
            z = [uu[mb.loops[l].vertex_index] for l in f.loop_indices]; mx = max(q[0] for q in z)
            for l, (s_, t_) in zip(f.loop_indices, z): L.data[l].uv = (s_+(1. if mx-s_ > .5 else 0.), t_)
        if 'hueso' not in bpy.data.materials: material('hueso', TMP+'/hueso.jpg')
        mb.materials.append(bpy.data.materials['hueso']); bm = bmesh.new(); bm.from_mesh(mb); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(mb); bm.free(); [setattr(f, 'use_smooth', True) for f in mb.polygons]; b_ = nuevo(n+'_hueso', mb); bpy.ops.object.select_all(action='DESELECT'); b_.select_set(True); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.join()
    return o
def ensangra(o, nombre, cortes, T, largo=.15, quita_brillo=False):
    """hornea en la textura del cuerpo o de la ropa la sangre de los cortes (con la postura que tiene ahora)"""
    m = o.data.materials[0]; N = m.node_tree; B = N.nodes['Principled BSDF']; tc = B.inputs['Base Color'].links[0].from_node; i = tc.image; a = np.empty(i.size[0]*i.size[1]*4, np.float32); i.pixels.foreach_get(a); f = cv2.resize(a.reshape(i.size[1], i.size[0], 4)[..., :3], (T, T), interpolation=cv2.INTER_AREA)
    sp = B.inputs['Roughness'].links[0].from_node; tr = sp.inputs[0].links[0].from_node; j = tr.image; a = np.empty(j.size[0]*j.size[1]*4, np.float32); j.pixels.foreach_get(a); R = cv2.resize(a.reshape(j.size[1], j.size[0], 4)[..., 1], (T, T)); V = np.empty(len(o.data.vertices)*3, np.float32); o.data.vertices.foreach_get('co', V); V = V.reshape(-1, 3); pos, ii = PI.horno(o.data, V, T); p = pos[ii][:, :3]; g, w = PI.empapa(p, cortes, largo); f[ii] = PI.tiñe(f[ii], g, w, p); R[ii] = R[ii]*(1-g)+(.26+.28*ruido(p, 60))*g
    e = ~ii; k = cv2.GaussianBlur(np.where(ii[..., None], f, 0).astype(np.float32), (0, 0), 3); z = cv2.GaussianBlur(ii.astype(np.float32), (0, 0), 3)[..., None]; f = np.where(e[..., None] & (z > .02), k/np.maximum(z, .02), f); b = f'{TMP}/{nombre}'
    cv2.imwrite(b+'.jpg', (np.clip(f, 0, 1)[::-1, :, ::-1]*255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 93]); cv2.imwrite(b+'_r.png', np.dstack([0*R[::-1], np.clip(R[::-1], 0, 1)*255, 0*R+255]).astype(np.uint8)); m2 = m.copy(); m2.name = nombre; N = m2.node_tree; B = N.nodes['Principled BSDF']; B.inputs['Base Color'].links[0].from_node.image = bpy.data.images.load(b+'.jpg'); r = B.inputs['Roughness'].links[0].from_node.inputs[0].links[0].from_node; r.image = bpy.data.images.load(b+'_r.png'); r.image.colorspace_settings.name = 'Non-Color'; o.data.materials[0] = m2
def saca(obs, f):
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.export_scene.gltf(filepath=f, use_selection=True, export_format='GLB', export_apply=True, export_image_format='WEBP', export_image_quality=88, export_animations=False, export_yup=True); print('SALE', os.path.basename(f), os.path.getsize(f)//1024, 'KB')
corte_tex(TMP+'/crudo.jpg', False); corte_tex(TMP+'/crudo2.jpg', False, 1); corte_tex(TMP+'/asado.jpg', True, 2); hueso_tex(TMP+'/hueso.jpg')
def abre(n): bpy.ops.wm.open_mainfile(filepath=f'{carp}/{n}.blend')
def ob(n): return bpy.data.objects['tomas_'+n]
def quita(o, f):
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if f(v.co)], context='VERTS'); bm.to_mesh(o.data); bm.free(); o.data.update()
def manga(o, p, d):
    """lo que cuelga del corte para abajo, seguido desde el puño: el brazo entero y nada del costado"""
    bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table(); v0 = min((v for v in bm.verts if v.co.x < -.23), key=lambda v: v.co.z); ok = lambda v: (v.co-p).dot(d) > -.045; pila, visto = [v0], {v0}
    while pila:
        a = pila.pop()
        for e in a.link_edges:
            b = e.other_vert(a)
            if b not in visto and ok(b): visto.add(b); pila.append(b)
    ks = {tuple(round(x, 5) for x in v.co) for v in visto}; print('MANGA', len(ks), 'de', len(bm.verts), 'puño', v0.co[:]); bm.free(); return lambda c: tuple(round(x, 5) for x in c) in ks or (c.x < -.19 and abs((Vector(c)-p).dot(d)) < 2e-4)
def sueltos(o, m=.25):
    """fuera los jirones que se han quedado sin nada de donde colgar"""
    bm = bmesh.new(); bm.from_mesh(o.data); visto, islas = set(), []
    for v in bm.verts:
        if v in visto: continue
        pila, isla = [v], []; visto.add(v)
        while pila:
            a = pila.pop(); isla.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b not in visto: visto.add(b); pila.append(b)
        islas.append(isla)
    g = max(len(i) for i in islas); print('ISLAS', sorted((len(i) for i in islas), reverse=True)[:12]); f = [v for i in islas if len(i) < g*m and np.mean([w.co.x for w in i]) < -.12 for v in i]; bmesh.ops.delete(bm, geom=f, context='VERTS'); bm.to_mesh(o.data); bm.free(); o.data.update()
def copia(o, n): c = o.copy(); c.data = o.data.copy(); c.name = n; bpy.context.scene.collection.objects.link(c); return c
def mueve(obs, M): [(o.data.transform(M), o.data.update()) for o in obs]
def rota(eje, g): return Matrix.Rotation(math.radians(g), 4, eje)
def caja(obs): v = np.vstack([np.array([x.co for x in o.data.vertices]) for o in obs]); return v.min(0), v.max(0)
def apoya(obs, x, y, z=0.): a, b = caja(obs); mueve(obs, Matrix.Translation((x-(a[0]+b[0])/2, y-(a[1]+b[1])/2, z-a[2])))
T_ = ('eyebrow006', 'eyelashes01', 'high-poly', 'male_casualsuit01', 'piel', 'shoes01', 'short04', 'teeth_base'); PIERNA = lambda s: (lambda c: c.x*s > .0 and c.z < -.665)
# ================================================================== 1. en el gancho, sin la pierna izquierda
abre('tomas_f'); crudo = material('corte_crudo', TMP+'/crudo.jpg'); S = ob('male_casualsuit01')
ps = corta(S, (.12, -.14, -.845), (.10, -.05, -1), .05, PIERNA(1)); quita(ob('shoes01'), lambda c: c.x > 0); quita(ob('piel'), lambda c: c.x > 0 and c.z < -.95)
t1 = tapa(ps, (.10, -.05, -1), crudo, .93, .008, .040, sem=1); mueve([t1], Matrix.Translation((0, 0, .016))); ensangra(S, 'ropa_gancho', [((.12, -.14, -.845), (.10, -.05, -1), lambda p: (p[:, 0] > .0) & (p[:, 2] < -.6))], 1024, .17); saca([ob(k) for k in T_]+[t1], f'{sale}/tomas.glb'); bpy.ops.wm.save_as_mainfile(filepath='/tmp/am/tomas_g.blend')
# ================================================================== 2. los trozos desnudos, del cuerpo entero en reposo
abre('tomas_m'); H = bpy.data.objects['Human']; rig = bpy.data.objects['Human.rig']
for m in H.modifiers: m.show_viewport = m.show_render = ('helpers' in m.name)
rig.data.pose_position = 'REST'; bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); D = bpy.data.meshes.new_from_object(H.evaluated_get(dg), depsgraph=dg); D.transform(H.matrix_world)
img = next(q.image for q in H.data.materials[0].node_tree.nodes if q.type == 'TEX_IMAGE' and q.image and 'normal' not in q.image.name.lower()); a = np.empty(img.size[0]*img.size[1]*4, np.float32); img.pixels.foreach_get(a); a = a.reshape(img.size[1], img.size[0], 4)[::-1, :, :3]; a = cv2.resize(a, (1024, 1024), interpolation=cv2.INTER_AREA)
T = 2048; a = np.empty(img.size[0]*img.size[1]*4, np.float32); img.pixels.foreach_get(a); a = cv2.resize(a.reshape(img.size[1], img.size[0], 4)[..., :3], (T, T)); VD = np.empty(len(D.vertices)*3, np.float32); D.vertices.foreach_get('co', VD); VD = VD.reshape(-1, 3); pos, ii = PI.horno(D, VD, T); hp = [o for o in bpy.data.objects if 'high-poly' in o.name][0]; ev = np.array([hp.matrix_world @ v.co for v in hp.data.vertices]); mi = ev[:, 0] > np.median(ev[:, 0]); oj = [ev[mi].mean(0), ev[~mi].mean(0)]; ce = (oj[0]+oj[1])/2; hu = lambda n_, c='head_local': np.array(rig.matrix_world @ getattr(rig.data.bones['mixamorig:'+n_], c)); DE = ('Index', 'Middle', 'Ring', 'Pinky')
manos = [hu(l+'Hand', 'tail_local') for l in ('Left', 'Right')]; braz = [hu(l+'ForeArm', 'tail_local') for l in ('Left', 'Right')]; pt = dict(ojos=oj, boca=ce+[0, -.012, -.066], ade=np.array([0, -1., 0]), nariz=ce+[0, -.04, -.044], nudillos=[hu(l+'Hand'+f+k) for l in ('Left', 'Right') for f in DE for k in '12'], puntas=[hu(l+'Hand'+f+'3', 'tail_local') for l in ('Left', 'Right') for f in DE+('Thumb',)], golpes=[tuple(braz[1]), tuple(manos[1]), (.17, -.06, .75)], mano_k=lambda p: np.maximum.reduce([np.clip(1.5-np.linalg.norm(p-m, axis=1)/.10, 0, 1) for m in manos+braz]), bajo=lambda p, no: np.clip(no[:, 1], 0, 1)*.8+.15)
c_, Hr, zo = PI.color(a, pos, ii, pt, {'cuanto': .7, 'frio': .8}, 3, True); p = pos[ii][:, :3]; E1, H1 = np.array((-.381, -.024, 1.315)), np.array((-.52, -.221, 1.182)); d = (H1-E1)/np.linalg.norm(H1-E1); g, w = PI.empapa(p, [((.13, 0, .845), (.1, 0, 1), lambda q: (q[:, 0] > 0) & (q[:, 2] > .55) & (q[:, 2] < .95) & (q[:, 0] < .33)), ((.155, -.02, .615), (0, .08, -1), lambda q: (q[:, 0] > 0) & (q[:, 2] > .55) & (q[:, 2] < .95) & (q[:, 0] < .33)), (tuple(E1+d*.035), tuple(-d), lambda q: q[:, 0] < -.30)], .13); c_ = PI.tiñe(c_, g, w, p); a[ii] = c_; Hr[ii] += g*(.0002+.0004*ruido(p, 200)); nn = PI.normal(Hr, pos, ii); R = np.full((T, T), .5, np.float32); R[ii] = np.clip(.50+.16*(ruido(p, 70)-.5), .3, .7)*(1-g)+(.22+.28*ruido(p, 60))*g
cv2.imwrite(TMP+'/piel.jpg', (np.clip(a, 0, 1)[::-1, :, ::-1]*255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92]); cv2.imwrite(TMP+'/piel_n.jpg', ((nn[::-1, :, ::-1]*.5+.5)*255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92]); cv2.imwrite(TMP+'/piel_r.png', np.dstack([0*R, R[::-1]*255, 0*R+255]).astype(np.uint8)); E1, H1 = None, None
# asado: piel tostada que se cuartea, grasa que brilla, bordes quemados. Mapa cilíndrico (ángulo, largo)
W_ = 512; y, x = np.mgrid[0:W_, 0:W_]/W_; an = x*2*np.pi; q = np.stack([np.cos(an).ravel()*.16, np.sin(an).ravel()*.16, y.ravel()*1.1], 1); n = lambda k, z=0: ruido(q+z, k).reshape(W_, W_)
to = np.clip(n(12)*.6+n(30)*.3+n(75)*.2, 0, 1)[..., None]; c = np.array([.46, .20, .065])*(1-to)+np.array([.17, .058, .022])*to; c = c*(.75+.5*n(95)[..., None]); qm = ss(.60, .80, n(17, .3)*.6+n(45, .3)*.45)[..., None]; c = c*(1-qm)+np.array([.030, .018, .013])*qm; gt = 1-np.abs(n(34, .7)-.5)*2; gt = gt*.75+n(90, .2)*.25; gr = (ss(.86, .95, gt)*ss(.45, .6, n(15, .9)))[..., None]*.8; c = c*(1-gr)+np.array([.30, .11, .055])*gr; gro = (ss(.55, .8, n(26, .5)))[..., None]*.35; c = c*(1-gro)+np.array([.55, .30, .11])*(.6+.6*n(140)[..., None])*gro
for k in range(5):      # los tajos del cuchillo antes de asarla
    yy = .14+k*.17; d = np.abs(y-yy-.05*np.sin(an+k)); ta = ss(.016, .006, d)*ss(.75, .55, np.abs(((an-1.2+np.pi) % (2*np.pi))-np.pi)/2.); c = c*(1-ta[..., None])+np.array([.48, .22, .13])*(.6+.6*n(80)[..., None])*ta[..., None]
cv2.imwrite(TMP+'/asada.jpg', (np.clip(c, 0, 1)[..., ::-1]*255).astype(np.uint8)); h = cv2.GaussianBlur((n(60)*.20+n(150)*.16+qm[..., 0]*.10-gr[..., 0]*.22).astype(np.float32), (0, 0), 1.); gx, gy = cv2.Sobel(h, cv2.CV_32F, 1, 0), cv2.Sobel(h, cv2.CV_32F, 0, 1); N_ = np.dstack([-gx*3, gy*3, np.ones_like(h)]); N_ /= np.linalg.norm(N_, axis=2, keepdims=True); cv2.imwrite(TMP+'/asada_n.jpg', ((N_[..., ::-1]*.5+.5)*255).astype(np.uint8)); cv2.imwrite(TMP+'/asada_r.png', np.dstack([0*x, (.34+.34*n(50)+.25*qm[..., 0]-.12*gro[..., 0])*255, 0*x+255]).astype(np.uint8))
crudo = material('corte_crudo', TMP+'/crudo2.jpg'); hecho = material('corte_asado', TMP+'/asado.jpg'); piel = material('piel_cruda', TMP+'/piel.jpg'); asada = material('piel_asada', TMP+'/asada.jpg')
def trozo(n, dentro, cortes, mat, mt, cil=None, hueso=.02):
    """la parte del cuerpo donde dentro(co) y del lado de acá de cada corte (punto, normal)"""
    o = nuevo(n, D.copy()); quita(o, lambda c: not dentro(c)); r = [o]
    for p, d in cortes: ps = corta(o, p, d, .010 if hueso else .003); r.append(tapa(ps, d, mt, 1.0, .006 if hueso else .001, hueso, n+'_corte', sem=len(r)+len(n)))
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
P2 = copia(S, 'pernera'); ps = corta(P2, (-.12, -.14, -.74), (0, 0, 1), .02, None); quita(P2, lambda c: c.x > -.0 or c.z > -.70); ps = [p for p in ps if p.x < -.0 and p.x > -.24]; t2 = tapa(ps, (0, 0, 1), crudo, .94, .008, .03, sem=5); Z2 = copia(ob('shoes01'), 'zapato'); quita(Z2, lambda c: c.x > 0); Q2 = copia(ob('piel'), 'tobillo'); quita(Q2, lambda c: c.x > 0 or c.z > -1.2)
tr = [ob(k) for k in T_ if k != 'shoes01']; quita(ob('piel'), lambda c: c.z < -.95); caps = []
for s in (1, -1): ps = corta(S, (.12*s, -.14, -.725), (.08*s, 0, -1), .03, PIERNA(s)); caps.append(tapa(ps, (.08*s, 0, -1), crudo, .94, .008, .036, sem=7+s))
mano_ = manga(S, Vector((-.24, -.12, -.235)), Vector((-.12, 0, -1)).normalized()); ps = corta(S, (-.24, -.12, -.235), (-.12, 0, -1), .02, mano_); quita(ob('piel'), lambda c: c.x < -.08 and c.z < -.30); sueltos(S); caps.append(tapa(ps, (-.12, 0, -1), crudo, .95, .006, .028, sem=9, grueso=.010)); tr += caps
ensangra(S, 'ropa_mesa', [((.12, -.14, -.725), (.08, 0, -1), lambda p: (p[:, 0] > -.02) & (p[:, 2] < -.45)), ((-.12, -.14, -.725), (-.08, 0, -1), lambda p: (p[:, 0] < .02) & (p[:, 2] < -.45)), ((-.24, -.12, -.235), (-.12, 0, -1), lambda p: (p[:, 0] < -.17) & (p[:, 2] < .05))], 1024, .22); ensangra(P2, 'ropa_pierna', [((-.12, -.14, -.74), (0, 0, 1), lambda p: p[:, 2] < -.6)], 1024, .20)
tumba = rota('X', -90); mueve(tr, tumba); mueve(tr, rota('Z', 90)); a, b = caja([S]); mueve(tr, Matrix.Translation((-(a[0]+b[0])/2, -(a[1]+b[1])/2, 0)))

A_, B_ = caja([S]); print('TRONCO', A_, B_)
# en la mesa (2,4 × 1 m; X a lo largo): el tronco a la izquierda con la cabeza hacia el canto; la pierna, detrás; delante, el brazo y el muslo ya deshuesándose
zz = min(v.co.z for o in caps[:2] for v in o.data.vertices)
for o in tr:      # los muñones descansan en la mesa
    for v in o.data.vertices: v.co.z -= float(ss(.05, .40, v.co.x))*max(0., zz-.004)
mueve(tr, Matrix.Translation((-.52, .06, -min(caja([o])[0][2] for o in tr))))
pi_ = [P2, Z2, Q2, t2]; mueve(pi_, rota('Y', 90)@rota('Z', 96)); a, b = caja(pi_); mueve(pi_, Matrix.Translation((.62-(a[0]+b[0])/2, .30-(a[1]+b[1])/2, -a[2])))
extra = []
for f, x, y, g, k in (('muslo', .42, -.16, 24, 0.), ('brazo', .92, -.12, -38, 0.)):
    antes = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{TMP}/{f}.glb'); ns = [o for o in bpy.data.objects if o not in antes and o.type == 'MESH']
    for o in ns: o.data.transform(o.matrix_world); o.matrix_world = Matrix.Identity(4); o.parent = None
    mueve(ns, rota('Z', g)); a, b = caja(ns); mueve(ns, Matrix.Translation((x-(a[0]+b[0])/2, y-(a[1]+b[1])/2, -a[2]))); extra += ns
# lo que ya ha cortado: pedazos desiguales, amontonados, con su grasa
picada = material('corte_picado', TMP+'/crudo2.jpg')
for k in range(15):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.); T3 = np.array([rng.uniform(.030, .058), rng.uniform(.018, .034), rng.uniform(.010, .021)]); pl_ = [(PI.N_(rng.normal(size=3)*[1, 1, .5]), rng.uniform(.52, .85)) for _ in range(5)]
    for v in bm.verts:
        q = np.array(v.co)
        for n_, c_ in pl_: h = q@n_-c_; q = q-n_*max(h, 0)*.94      # caras de cuchillo, que no llegan a ser planas
        q = q*(1+.75*(PI.fbm(q[None]*.5+k*3, 4, 5)[0]-.5)); v.co = Vector(q*T3*1.25)
    me = bpy.data.meshes.new('pedazo'); bm.to_mesh(me); bm.free(); L = me.uv_layers.new(); of = rng.random(2)*.30+.18
    for f in me.polygons:
        f.use_smooth = True
        for l in f.loop_indices: v = me.vertices[me.loops[l].vertex_index].co; L.data[l].uv = (of[0]+(v.x*.8+v.z*.5)*4.2, of[1]+(v.y*.8+v.z*.7)*4.2)
    me.materials.append(picada); o = nuevo('pedazo', me); r_, t_ = rng.random()**.8*.13, rng.random()*6.28; o.data.transform(Matrix.Translation((.68+r_*math.cos(t_)*1.5, -.31+r_*math.sin(t_)*.65, 0))@Matrix.Rotation(rng.random()*6.28, 4, 'Z')@Matrix.Rotation(rng.uniform(-.5, .5), 4, 'Y')); a, b = caja([o]); o.data.transform(Matrix.Translation((0, 0, -a[2]-.003+(.024 if k > 9 else 0)))); extra.append(o)
# la sangre en la mesa: charcos bajo cada trozo, corrida de arrastrarlos, y gotas
W2, H2 = 1536, 704; LX, LY = 2.30, 1.054; oc = np.zeros((H2, W2), np.float32)
for o in tr+pi_+extra:
    v = np.array([x.co for x in o.data.vertices]); v = v[v[:, 2] < .05]; i, j = ((v[:, 0]/LX+.5)*W2).astype(int), ((.5-v[:, 1]/LY)*H2).astype(int); k = (i >= 0) & (i < W2) & (j >= 0) & (j < H2); oc[j[k], i[k]] = 1
oc = cv2.dilate(oc, np.ones((9, 9))); di = cv2.distanceTransform((oc < .5).astype(np.uint8), cv2.DIST_L2, 5)*LX/W2; fu = np.zeros((H2, W2), np.float32)
for o in caps+[t2]+extra: a, b = caja([o]); c = (a+b)/2; cv2.circle(fu, (int((c[0]/LX+.5)*W2), int((.5-c[1]/LY)*H2)), 1, 1., -1)
df = cv2.distanceTransform((fu < .5).astype(np.uint8), cv2.DIST_L2, 5)*LX/W2; y, x = np.mgrid[0:H2, 0:W2]; P_ = np.stack([x.ravel()/W2*LX, y.ravel()/H2*LY, 0*x.ravel()], 1); n = lambda k, z=0., o=4: PI.fbm(P_, k, o, z).reshape(H2, W2)
esp = ss(.105, .085, df+(n(9)-.5)*.17+(n(40)-.5)*.04)*ss(.055, .035, di*.6+(n(14, 2)-.5)*.06); esp = np.maximum(esp, ss(.016, .009, di+(n(30, 4)-.5)*.018)*ss(.45, .2, df)); arr = PI.fbm(P_*[1.2, 9., 1.], 9, 4, 5.).reshape(H2, W2); man = ss(.42, .75, arr)*ss(.30, .06, df)*.62; gx = PI.celdas(P_*[42, 42, 1]); go = (ss(.20, .13, gx[0]*(.8+.8*gx[2]))*(gx[2] > .62)).reshape(H2, W2)*ss(.55, .1, df); g2_ = PI.celdas(P_*[110, 110, 1]+3); go = np.maximum(go, (ss(.22, .14, g2_[0])*(g2_[2] > .80)).reshape(H2, W2)*ss(.6, .1, df)); bo = np.minimum.reduce([x, W2-1-x, y, H2-1-y])/60.; al = np.clip(np.maximum(np.maximum(esp, man), go), 0, 1)*np.clip(bo, 0, 1)
co = ss(.50, .75, n(24, 7))*esp; C = np.array([.150, .007, .006])*(.55+.8*n(30)[..., None])*(1-co[..., None]*.7); C = np.where((esp > .4)[..., None], C, C*1.15); R = .60-.50*esp+.10*n(90); h = (cv2.GaussianBlur(esp.astype(np.float32), (0, 0), 3)*5+co*2.*n(80)+go*2).astype(np.float32); gx_, gy_ = cv2.Sobel(h, cv2.CV_32F, 1, 0)/8, cv2.Sobel(h, cv2.CV_32F, 0, 1)/8; N_ = np.dstack([-gx_, gy_, np.ones_like(h)]); N_ /= np.linalg.norm(N_, axis=2, keepdims=True)
cv2.imwrite(TMP+'/charco.png', np.dstack([np.clip(C, 0, 1)[..., ::-1]*255, al*255]).astype(np.uint8)); cv2.imwrite(TMP+'/charco_n.jpg', ((N_[..., ::-1]*.5+.5)*255).astype(np.uint8)); cv2.imwrite(TMP+'/charco_r.png', np.dstack([0*R, np.clip(R, .07, 1)*255, 0*R+255]).astype(np.uint8))
me = bpy.data.meshes.new('charco'); me.from_pydata([(-LX/2, -LY/2, .0022), (LX/2, -LY/2, .0022), (LX/2, LY/2, .0022), (-LX/2, LY/2, .0022)], [], [(0, 1, 2, 3)]); L = me.uv_layers.new(); [setattr(L.data[i], 'uv', q) for i, q in enumerate(((0, 0), (1, 0), (1, 1), (0, 1)))]; mc = material('charco', TMP+'/charco.png'); N = mc.node_tree; t = next(q for q in N.nodes if q.type == 'TEX_IMAGE' and q.image.name.startswith('charco.png')); N.links.new(t.outputs[1], N.nodes['Principled BSDF'].inputs['Alpha']); mc.surface_render_method = 'BLENDED'; i = N.nodes.new('ShaderNodeTexImage'); i.image = bpy.data.images.load(TMP+'/charco_n.jpg'); i.image.colorspace_settings.name = 'Non-Color'; k = N.nodes.new('ShaderNodeNormalMap'); N.links.new(i.outputs[0], k.inputs[1]); N.links.new(k.outputs[0], N.nodes['Principled BSDF'].inputs['Normal']); me.materials.append(mc); extra.append(nuevo('charco', me))
todo = tr+pi_+extra; saca(todo, f'{sale}/tomas_mesa.glb'); bpy.ops.wm.save_as_mainfile(filepath='/tmp/am/tomas_mesa.blend')
