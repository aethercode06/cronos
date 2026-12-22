"""La madre, paso 6: acaba el vestido (menos triángulos, relieve de los pliegues, sombras, manchas, encaje del escote y flecos).
   python3 ropa.py <con vestido.blend> <salida.blend> <carpeta de texturas>"""
import bpy, bmesh, sys, os, math, numpy as np, cv2, cairocffi as cairo
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))+'/../damian3d'); from rast import rasterizar, ruido
src, out, tx = sys.argv[1:4]; os.makedirs(tx, exist_ok=True); rng = np.random.default_rng(8); S = 2048
bpy.ops.wm.open_mainfile(filepath=src); sc = bpy.context.scene; alto = bpy.data.objects['vestido']; hu = bpy.data.objects['Human']; ma = alto.data
rb = {b.name.replace('mixamorig:', ''): np.array(b.head_local) for b in bpy.data.objects['Human.rig'].data.bones}; zc = rb['Spine1'][2]-.005
u = np.zeros(len(ma.loops)*2, np.float32); ma.uv_layers.active.data.foreach_get('uv', u); u = u.reshape(-1, 2); b = u[:, 1] <= .4701; u[b, 1] *= .425/.47; skf = np.zeros(len(ma.loops), bool); AN0 = set(np.load(src.replace('.blend', '_anillos.npy')).ravel().tolist())
for p in ma.polygons:
    if all(ma.loops[l].vertex_index in AN0 for l in p.loop_indices): skf[list(p.loop_indices)] = True
b = skf; q = u[~b]; q0, q1 = q.min(0), q.max(0); u[~b] = (q-q0)/(q1-q0)*np.array([.98, .485])+np.array([.01, .505]); ma.uv_layers.active.data.foreach_set('uv', u.ravel())
AN = np.load(src.replace('.blend', '_anillos.npy')); NR, NS = AN.shape; don = {int(AN[r, i]): (r, i) for r in range(NR) for i in range(NS)}; ul = ma.uv_layers.active.data      # la falda: por anillos
for p in ma.polygons:
    q = [don.get(ma.loops[l].vertex_index) for l in p.loop_indices]
    if None in q: continue
    im = max(x[1] for x in q); 
    for l, (r, i) in zip(p.loop_indices, q): ul[l].uv = ((i+NS if im-i > NS//2 else i)/NS, .425*(1-r/(NR-1)))
VA = np.array([v.co for v in ma.vertices]); NA = np.array([v.normal for v in ma.vertices])
# sombras de los pliegues
dg = bpy.context.evaluated_depsgraph_get(); t1 = BVHTree.FromObject(alto, dg); t2 = BVHTree.FromObject(hu, dg); D = rng.normal(size=(26, 3)); D /= np.linalg.norm(D, axis=1, keepdims=True); ao = np.zeros(len(VA))
for i, (p, n) in enumerate(zip(VA, NA)):
    d = D+n*1.02; d /= np.linalg.norm(d, axis=1, keepdims=True); o_ = Vector(p+n*.002); s = 0
    for q in d:
        h = t1.ray_cast(o_, Vector(q), .11)
        if h[0] is not None: s += 1-h[3]/.11*.8
        elif t2.ray_cast(o_, Vector(q), .11)[0] is not None: s += .6
    ao[i] = 1-s/len(D)
print('sombras', ao.min(), ao.mean())
# bordes: escote, mangas, bajo
bm = bmesh.new(); bm.from_mesh(ma); pend = set(e for e in bm.edges if e.is_boundary); cad = []
while pend:
    e = pend.pop(); L = [e.verts[0], e.verts[1]]
    while True:
        q = [x for x in L[-1].link_edges if x in pend]
        if not q: break
        pend.discard(q[0]); L.append(q[0].other_vert(L[-1]))
    if len(L) > 20 and (abs(sum(v.co.z for v in L)/len(L)-zc) > .006 or len(L) > 200): cad.append(L)
tiras = []
for L in cad:
    L = L[:-1] if L[0] is L[-1] else L; bs = set(L); P = np.array([v.co for v in L]); I = np.array([np.mean([x.other_vert(v).co for x in v.link_edges if x.other_vert(v) not in bs] or [v.co], axis=0) for v in L]); Nn = np.array([v.normal for v in L]); z = P[:, 2].mean()
    dr = P-I; dr /= np.maximum(np.linalg.norm(dr, axis=1, keepdims=True), 1e-6); k = np.ones(7)/7; dr = np.stack([np.convolve(np.r_[dr[-3:, j], dr[:, j], dr[:3, j]], k, 'valid') for j in range(3)], 1); tiras.append(('escote' if z > 1.42 else 'bajo' if z < .6 else 'cinta' if abs(z-zc) < .006 else 'manga', P, dr, Nn)); print(tiras[-1][0], len(P))
bm.free()
# versión ligera
ls_ = {int(x) for x in AN[1:].ravel()}; bm = bmesh.new(); bm.from_mesh(ma); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm, geom=[f for f in bm.faces if any(v.index in ls_ for v in f.verts)], context='FACES'); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
m0 = bpy.data.meshes.new('ropa'); bm.to_mesh(m0); bm.free(); baja = bpy.data.objects.new('ropa', m0); sc.collection.objects.link(baja); md = baja.modifiers.new('d', 'DECIMATE'); md.ratio = 7600/sum(len(p.vertices)-2 for p in m0.polygons); md.use_collapse_triangulate = True; bpy.context.view_layer.objects.active = baja; bpy.ops.object.select_all(action='DESELECT'); baja.select_set(True); bpy.ops.object.modifier_apply(modifier='d')
# la falda, en rejilla limpia (el decimado daba caras del revés: manchas negras a los lados)
fil = list(range(0, NR-1, 2))+[NR-1]; GR = VA[AN]; GR = np.stack([GR]*1)[0]; su = GR.copy(); su[1:-1] = GR[1:-1]*.5+(GR[2:]+GR[:-2])*.25; sg = (np.roll(su, 1, 1)+np.roll(su, -1, 1))*.25+su*.5; su[1:] = sg[1:]; col = list(range(0, NS, 2)); bm = bmesh.new(); bm.from_mesh(baja.data); uvn = bm.loops.layers.uv.active; F_ = [[bm.verts.new(su[r, c]) for c in col] for r in fil]
for a in range(len(fil)-1):
    for b in range(len(col)):
        c = (b+1) % len(col); fa = bm.faces.new((F_[a][b], F_[a+1][b], F_[a+1][c], F_[a][c])); fa.smooth = True
        for l, (r, i) in zip(fa.loops, ((fil[a], b*2), (fil[a+1], b*2), (fil[a+1], b*2+2), (fil[a], b*2+2))): l[uvn].uv = (i/NS, .425*(1-r/(NR-1)))
bm.to_mesh(baja.data); bm.free(); mb = baja.data; mb.materials.clear(); mb.polygons.foreach_set('material_index', np.zeros(len(mb.polygons), np.int32)); print('ligera', len(mb.polygons))
# el cuerpo del vestido, con su propio reparto de textura (la falda se queda como está)
ul = mb.uv_layers.active.data; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='DESELECT'); bpy.ops.object.mode_set(mode='OBJECT'); mb = baja.data; ul = mb.uv_layers.active.data; cu_ = [p.index for p in mb.polygons if max(ul[l].uv[1] for l in p.loop_indices) > .47]
for i in cu_: mb.polygons[i].select = True
bpy.context.tool_settings.mesh_select_mode = (False, False, True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.uv.smart_project(angle_limit=1.25, island_margin=.004, area_weight=.3); bpy.ops.object.mode_set(mode='OBJECT'); mb = baja.data; ul = mb.uv_layers.active.data; ll = [l for i in cu_ for l in mb.polygons[i].loop_indices]; q = np.array([ul[l].uv for l in ll]); q = (q-q.min(0))/(q.max(0)-q.min(0))
for l, (a_, b_) in zip(ll, q): ul[l].uv = (.005+.99*a_, .503+.492*b_)
# relieve: de la malla fina a la ligera
sc.render.engine = 'CYCLES'; sc.cycles.samples = 1; im = bpy.data.images.new('rel', S, S, float_buffer=True); im.colorspace_settings.name = 'Non-Color'; mt = bpy.data.materials.new('b'); mt.use_nodes = True; nd = mt.node_tree.nodes.new('ShaderNodeTexImage'); nd.image = im; mt.node_tree.nodes.active = nd; mb.materials.append(mt); alto.select_set(True)
hu.hide_render = True; bpy.ops.object.bake(type='NORMAL', use_selected_to_active=True, cage_extrusion=.012, max_ray_distance=.03, margin=6); nm = np.array(im.pixels[:], np.float32).reshape(S, S, 4)[::-1, :, :3]*2-1
P, N, M = rasterizar(mb, Matrix(), S, 0); kd = cKDTree(VA); d, ii = kd.query(P[M], k=4); w = 1/np.maximum(d, 1e-4); A = np.ones((S, S), np.float32); A[M] = (ao[ii]*w).sum(1)/w.sum(1)
# tela y manchas
X, Y, Z = P[:, :, 0], P[:, :, 1], P[:, :, 2]; r = lambda f, s, e=(1, 1, 1): ruido(P*np.array(e, np.float32), f, s)
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32); hil = (np.sin(xx*2.1+3*cv2.GaussianBlur(rng.normal(size=(S, S)).astype(np.float32), (0, 0), 3))*.5+np.sin(yy*2.1)*.5); gru = cv2.GaussianBlur(rng.normal(size=(S, S)).astype(np.float32), (0, 0), 1.1)*2+cv2.resize(cv2.GaussianBlur(rng.normal(size=(S, S//16)).astype(np.float32), (1, 9), 0), (S, S))*.8+cv2.resize(cv2.GaussianBlur(rng.normal(size=(S//16, S)).astype(np.float32), (9, 1), 0), (S, S))*.8
tela = hil*.35+gru*.5
base = np.array([134, 162, 178], np.float32); c = np.ones((S, S, 3), np.float32)*base; n1, n2, n3, n4 = r(5, 1), r(17, 2), r(55, 3), r(190, 4); c *= (.86+.22*n1+.14*(n2-.5)+.10*(n3-.5))[..., None]; c *= (1+tela*.045)[..., None]
def mancha(m, col, f=1.):
    global c; m = np.clip(m, 0, 1)[..., None]*f; c = c*(1-m)+c*np.array(col, np.float32)/255*1.0*m
paso = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
mancha(paso(.48, .75, n1*.55+n2*.45), (150, 178, 196), .7)                                    # amarilleo
for f, s, lv in ((7, 11, .62), (4.5, 13, .60)):                               # cercos de agua
    q = r(f, s)*.8+r(f*5, s+5)*.2; mancha(paso(lv-.02, lv, q)*(1-paso(lv, lv+.05, q)), (120, 145, 162), .7); mancha(paso(lv, lv+.02, q), (165, 188, 204), .55)
suc = paso(.55, .02, (Z-.17)/.75)*(.55+.9*n2)*(.7+.6*n3); mancha(suc, (62, 76, 90), .8); mancha(paso(.45, 0, (Z-.17)/.22)*(.4+n2), (48, 56, 66), .85)   # bajo arrastrado
fr = (Y < -.03); pe = np.exp(-((X/.10)**2+((Z-1.395)/.075)**2)); mancha(fr*paso(.40, .72, pe*.60+n2*.30+n3*.34-.20), (58, 66, 76), .92); mancha(fr*pe*paso(.55, .62, n4*.6+n3*.4)*1.2, (30, 34, 40), .9)   # lo que le cae de la boca
go = r(60, 21, (1, 1, .10)); mancha(fr*paso(.60, .68, go)*np.exp(-(X/.12)**2)*paso(1.05, 1.36, Z)*(Z < 1.47), (44, 50, 60), .8)
for x0, z0 in ((.13, .93), (-.15, .88), (-.06, 1.02), (.10, .60)): mancha(fr*paso(.42, .66, np.exp(-(((X-x0)/.075)**2+((Z-z0)/.10)**2))*.62+n3*.34+n2*.12), (74, 86, 100), .75)     # manos limpiadas
mancha(paso(.72, .78, n3*.6+n4*.4)*paso(.45, .65, n2), (60, 68, 78), .7); mo = r(130, 31)*.6+r(300, 32)*.4; mancha(paso(.57, .66, mo)*paso(.58, .72, r(6, 33)), (92, 104, 104), .55)       # salpicado y moho
for s_ in ('Left', 'Right'): q = np.linalg.norm(P-rb[s_+'ForeArm'], axis=-1); mancha(np.exp(-(q/.075)**2)*(.35+n2*.9), (125, 145, 160), .7)
mancha(np.exp(-((Z-zc)/.012)**2)*.8, (120, 135, 148), .7); c *= (.38+.62*np.clip((A-.35)/.55, 0, 1)**.9)[..., None]*1.06
# relieve: pliegues + arrugas finas + trama
h = (r(26, 41, (1, 1, .45))*2.4+r(60, 42, (1, .8, .6))*1.1+r(140, 43)*.35)*3.2+tela*.28; h = np.where(M, h, h[M].mean()).astype(np.float32); gx = cv2.Sobel(h, cv2.CV_32F, 1, 0)/8; gy = cv2.Sobel(h, cv2.CV_32F, 0, 1)/8; me_ = cv2.erode(M.astype(np.uint8), np.ones((5, 5))) > 0; gx *= me_; gy *= me_
nm[:, :, 0] -= np.clip(gx*2.2, -.6, .6); nm[:, :, 1] += np.clip(gy*2.2, -.6, .6); nm[:, :, 2] = np.maximum(nm[:, :, 2], .15); nm /= np.maximum(np.linalg.norm(nm, axis=-1, keepdims=True), 1e-4); nm[~(np.abs(nm).sum(-1) > .1)] = (0, 0, 1)
def rellena(C, m, n=12):
    m = m.astype(np.uint8); C = C.astype(np.float32).copy()
    for _ in range(n):
        q = cv2.blur(C*m[..., None], (3, 3)); w = cv2.blur(m.astype(np.float32), (3, 3)); k = (m == 0) & (w > 0); C[k] = q[k]/w[k][:, None]; m[k] = 1
    return C
c = rellena(np.clip(c, 0, 255), M); alf = np.ones((S, S), np.float32)*255
# encaje y flecos (dos franjas entre la falda y el cuerpo)
def franja(v0, v1, dib):
    y0, y1 = int((1-v1)*S), int((1-v0)*S); H = y1-y0; su = cairo.ImageSurface(cairo.FORMAT_A8, S*2, H*2); k = cairo.Context(su); k.scale(2, 2); k.set_line_cap(cairo.LINE_CAP_ROUND); dib(k, H); a = np.frombuffer(su.get_data(), np.uint8).reshape(H*2, su.get_stride())[:, :S*2]; a = cv2.resize(a, (S, H), interpolation=cv2.INTER_AREA); alf[y0:y1] = a; som = cv2.GaussianBlur(a, (0, 0), 1.6).astype(np.float32)/255; c[y0:y1] = base*np.array([.74, .76, .78])*(.45+.6*som)[..., None]*(.8+.4*cv2.resize(rng.random((H//4, S//24)).astype(np.float32), (S, H)))[..., None]; nm[y0:y1] = (0, 0, 1)
def encaje(k, H):
    n = 38; w = S/n; k.set_source_rgba(1, 1, 1, 1)
    k.rectangle(0, H*.80, S, H*.2); k.fill()
    for i in range(n+1):
        cx = i*w; k.set_line_width(2.6)
        for rr in (.47, .33): k.arc(cx+w/2, H*.62, w*rr, math.pi, 2*math.pi); k.stroke()
        for j in range(5): a = math.pi*(1+.1+j*.2); k.move_to(cx+w/2, H*.68); k.line_to(cx+w/2+w*.46*math.cos(a), H*.62+w*.46*math.sin(a)); k.set_line_width(1.8); k.stroke(); k.arc(cx+w/2+w*.50*math.cos(a), H*.62+w*.50*math.sin(a), 2.6, 0, 6.3); k.fill()
        k.set_line_width(3.); k.move_to(cx, H*.62); k.line_to(cx, H*.85); k.stroke(); k.move_to(cx, H*.72); k.line_to(cx+w, H*.72); k.stroke()
def flecos(k, H):
    k.set_source_rgba(1, 1, 1, 1)
    for i in range(1500):
        x = rng.uniform(0, S); L = H*min(.98, abs(rng.normal())*.34+.10); k.set_line_width(rng.uniform(.7, 1.7)); k.move_to(x, H); a, b_ = rng.normal(size=2)*4; k.curve_to(x+a, H-L*.4, x+b_, H-L*.7, x+b_*1.6, H-L); k.stroke()
franja(.434, .462, encaje); franja(.468, .494, flecos)
cv2.imwrite(tx+'/vestido.png', np.dstack([np.clip(c, 0, 255), alf]).astype(np.uint8)); n8 = rellena((nm+1)*127.5, M | (alf < 255) | True, 0); cv2.imwrite(tx+'/vestido_n.png', np.clip(n8[:, :, ::-1], 0, 255).astype(np.uint8))
# tiras de encaje
bm = bmesh.new(); bm.from_mesh(mb); uv = bm.loops.layers.uv.active
for tipo, Q, dr, Nn in tiras:
    lar = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.r_[Q, Q[:1]], axis=0), axis=1))]; n = max(12, int(lar[-1]/(.011 if tipo != 'bajo' else .028))); s = np.linspace(0, lar[-1], n, endpoint=False); f = lambda V: np.stack([np.interp(s, lar, np.r_[V[:, j], V[0, j]]) for j in range(3)], 1); q, d, nn = f(Q), f(dr), f(Nn); al = {'escote': .013, 'manga': .013, 'bajo': .024, 'cinta': .013}[tipo]; v0, v1 = (.434, .462) if tipo == 'escote' else (.398, .420) if tipo == 'cinta' else (.468, .494); met = .004
    if tipo == 'cinta': nn = q*np.array([1, 1, 0]); nn[:, 1] += .03; nn /= np.linalg.norm(nn, axis=1, keepdims=True); d = np.tile([0, 0, 1.], (n, 1)); met = .012; q = q+nn*.006
    a = [bm.verts.new(x) for x in q-d*met+nn*.0012]; b_ = [bm.verts.new(x) for x in q+d*al+nn*(.001 if tipo == 'escote' else .003)]; rep = 1 if tipo == 'cinta' else max(1, round(lar[-1]/.50))
    for i in range(n):
        j = (i+1) % n; fa = bm.faces.new((a[i], a[j], b_[j], b_[i])); fa.normal_update(); 
        if fa.normal.dot(Vector(nn[i])) < 0: fa.normal_flip()
        fa.smooth = True
        for l in fa.loops: k = a.index(l.vert) if l.vert in a else b_.index(l.vert); k = n if (k == 0 and i == n-1) else k; l[uv].uv = (k/n*rep, v0+.0008 if l.vert in a else v1-.0008)
bm.to_mesh(mb); bm.free(); mb.materials.clear(); m = bpy.data.materials.new('madre_vestido'); m.use_nodes = True; nt = m.node_tree; pb = nt.nodes['Principled BSDF']; t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(tx+'/vestido.png'); nt.links.new(t.outputs[0], pb.inputs['Base Color']); nt.links.new(t.outputs[1], pb.inputs['Alpha']); pb.inputs['Roughness'].default_value = .95; pb.inputs['Specular IOR Level'].default_value = .2; t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(tx+'/vestido_n.png'); t.image.colorspace_settings.name = 'Non-Color'; q = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(t.outputs[0], q.inputs['Color']); nt.links.new(q.outputs[0], pb.inputs['Normal']); mb.materials.append(m)
for p in mb.polygons: p.use_smooth = True
hu.hide_render = False; bpy.data.objects.remove(alto); baja.name = 'vestido'; bpy.ops.file.pack_all(); bpy.ops.wm.save_as_mainfile(filepath=out); print('ROPA OK triángulos', sum(len(p.vertices)-2 for p in mb.polygons))
