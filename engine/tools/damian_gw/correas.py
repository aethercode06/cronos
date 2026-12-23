"""Damian, paso 6c: la bandolera con sus dos punzones, las tijeras de esquilar y el cordel, y los botones: piezas con volumen y la
pintura de la imagen. python3 correas.py <cabeza.blend> <salida.blend> <carpeta de texturas>"""
import bpy, bmesh, sys, os, math, numpy as np, cv2
D_ = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, D_); from comun import *
from mathutils.bvhtree import BVHTree
src, out, tx = sys.argv[1:4]; bpy.ops.wm.open_mainfile(filepath=src); rig = rig_(); O = bpy.data.objects; S = 2048
# --- el trozo de imagen con las correas, a un hueco libre de la hoja B
X0, Y0, X1, Y1 = 292, 326, 462, 592; U0, V0 = 10, 8; EP = 545/(Y1-Y0); F = cv2.imread(D_+'/referencia4.jpg')[Y0*4:Y1*4, X0*4:X1*4]; w, h = int((X1-X0)*EP), 545; F = cv2.resize(F, (w, h), interpolation=cv2.INTER_AREA).astype(np.float32); L = cv2.GaussianBlur(F.mean(-1), (0, 0), .8); hh = np.clip(L-cv2.GaussianBlur(L, (0, 0), 7), -30, 30)*.16; gx, gy = cv2.Sobel(hh, cv2.CV_32F, 1, 0)/8, cv2.Sobel(hh, cv2.CV_32F, 0, 1)/8; nm = np.dstack([-gx*1.3, gy*1.3, np.ones_like(gx)]); nm /= np.linalg.norm(nm, axis=-1, keepdims=True)
B = cv2.imread(tx+'/ropa_B.png', -1); Bn = cv2.imread(tx+'/ropa_B_n.png'); Br = cv2.imread(tx+'/ropa_B_r.png'); B[V0:V0+h, U0:U0+w, :3] = 255*(F/255)**.80; B[V0:V0+h, U0:U0+w, 3] = 255; Bn[V0:V0+h, U0:U0+w] = ((nm+1)*127.5)[:, :, ::-1]; Br[V0:V0+h, U0:U0+w] = 135; gr = (F.max(-1)-F.min(-1) < 26) & (F.mean(-1) > 45); Br[V0:V0+h, U0:U0+w][gr] = 85
for n, a in (('', B), ('_n', Bn), ('_r', Br)): cv2.imwrite(f'{tx}/ropa_B{n}.png', a)
uv = lambda x, y: ((U0+(x-X0)*EP)/S, 1-(V0+(y-Y0)*EP)/S)
# --- superficie sobre la que se apoyan
P, FF = [], []
for n in ('camisa', 'delantal'): b = len(P); P += [tuple(v.co) for v in O[n].data.vertices]; FF += [tuple(i+b for i in p.vertices) for p in O[n].data.polygons]
T = BVHTree.FromPolygons(P, FF)
def sup(x, y, s): X, Z = (x-CX)/PX, (SUELO-y)/PX; h_ = T.ray_cast(Vector((X, -.9, Z)), Vector((0, 1, 0))); return np.array([X, (h_[0].y if h_[0] else -.2)-s, Z])
bm = bmesh.new(); ul = bm.loops.layers.uv.new('UVMap')
def cara(vs, us):
    f = bm.faces.new(vs); f.smooth = True
    for l, u in zip(f.loops, us): l[ul].uv = u
def curva(L_, n): L_ = np.array(L_, float); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L_, axis=0), axis=1))]; t = np.linspace(0, s[-1], n); q = np.stack([np.interp(t, s, L_[:, i]) for i in (0, 1)], 1); k = np.array([1, 2, 1])/4; q[1:-1] = np.stack([np.convolve(q[:, i], k, 'valid') for i in (0, 1)], 1); return q
def correa(L_, an, n, sep, g=.0035):
    q = curva(L_, n); d = np.gradient(q, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); m = np.stack([-d[:, 1], d[:, 0]], 1); base = np.array([min(sup(*(p+k*an/2*e), 0)[1] for k in (-1, 0, 1)) for p, e in zip(q, m)]); base = np.convolve(np.pad(base, 3, 'edge'), np.ones(7)/7, 'valid'); fil = []
    for p, e, y in zip(q, m, base):
        f = []
        for k, s in ((-1, sep), (-.92, sep+g), (0, sep+g*1.25), (.92, sep+g), (1, sep)): a = p+e*k*an/2; f.append((bm.verts.new(((a[0]-CX)/PX, y-s, (SUELO-a[1])/PX)), uv(*(p+e*k*an/2*.93))))
        fil.append(f)
    for a, b in zip(fil, fil[1:]):
        for i in range(4): cara((a[i][0], a[i+1][0], b[i+1][0], b[i][0]), (a[i][1], a[i+1][1], b[i+1][1], b[i][1]))
def huso(P2, R, prof, lados=8, incl=0.):
    """pieza redonda a lo largo de una línea de la imagen; R en píxeles"""
    P2 = np.array(P2, float); d = P2[-1]-P2[0]; d /= np.linalg.norm(d); m = np.array([-d[1], d[0]]); ys = [sup(*p, prof)[1] for p in P2]; k = np.polyfit(np.arange(len(P2)), ys, 1); an = None
    for i, (p, r) in enumerate(zip(P2, R)):
        y = min(np.polyval(k, i), ys[i]) if incl == 0 else np.polyval(k, i); f = []
        for a in np.linspace(0, math.tau, lados, endpoint=False): q = p+m*r*math.cos(a); f.append((bm.verts.new(((q[0]-CX)/PX, y-r/PX*math.sin(a), (SUELO-q[1])/PX)), uv(*(p+m*r*.86*math.cos(a)))))
        if an:
            for j in range(lados): z = (j+1) % lados; cara((an[j][0], an[z][0], f[z][0], f[j][0]), (an[j][1], an[z][1], f[z][1], f[j][1]))
        an = f
def aro(ce, rx, ry, r, prof, rot=0., n=18, l_=6, a0=0, a1=math.tau):
    an = None
    for t in np.linspace(a0, a1, n):
        x, y = rx*math.cos(t), ry*math.sin(t); c = np.array(ce)+[x*math.cos(rot)-y*math.sin(rot), x*math.sin(rot)+y*math.cos(rot)]; u = c-np.array(ce); u = u/np.linalg.norm(u); b = sup(*c, prof); f = []
        for a in np.linspace(0, math.tau, l_, endpoint=False): q = c+u*r*math.cos(a); f.append((bm.verts.new(((q[0]-CX)/PX, b[1]-r/PX*math.sin(a), (SUELO-q[1])/PX)), uv(*(c+u*r*.8*math.cos(a)))))
        if an:
            for j in range(l_): z = (j+1) % l_; cara((an[j][0], an[z][0], f[z][0], f[j][0]), (an[j][1], an[z][1], f[z][1], f[j][1]))
        an = f
correa([(300, 525), (322, 517), (339, 509), (360, 497), (384, 481)], 16, 16, .005); correa([(316, 322), (322, 341), (332, 370), (355, 414), (380, 459), (407, 491), (430, 511), (454, 531)], 20, 40, .007)
correa([(306, 512), (318, 510), (327, 519)], 17, 7, .020, .004); correa([(330, 503), (343, 498), (354, 505)], 17, 7, .023, .004)                     # vainas de los punzones
huso([(304, 482), (306, 488), (311, 502), (317, 520)], (3.2, 4.4, 4.2, 4.0), .014); huso([(317, 520), (320, 530), (327, 555), (333, 578)], (3.4, 3.6, 2.6, .3), .014)
huso([(320, 470), (323, 475), (331, 489), (341, 506)], (4.6, 5.4, 5.0, 4.6), .018); huso([(341, 506), (345, 516), (355, 542), (365, 564)], (4.2, 4.2, 3.0, .3), .018)
aro((427, 480), 10.5, 14, 2.1, .010, .25); huso([(420, 494), (414, 504), (407, 515), (386, 542)], (2.6, 3.2, 3.6, .6), .011); huso([(433, 494), (430, 508), (425, 524), (407, 558)], (2.6, 3.2, 3.8, .6), .012)
huso([(350, 499), (360, 493), (372, 488), (385, 485), (400, 484), (414, 485)], (1.7,)*6, .017, 5); huso([(388, 460), (396, 471), (404, 482), (414, 486)], (1.3,)*4, .018, 5)
aro((341, 401), 13, 9, 1.5, .013, .95, 16, 5)                                                                                # hebilla
for x, y, r in ((347, 402-11, 0),): pass
me = bpy.data.meshes.new('correas'); bm.normal_update(); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free(); o = O.new('correas', me); bpy.context.scene.collection.objects.link(o); o['hoja'] = 'B'
Z = np.array([v.co.z for v in me.vertices]); paso = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1)); ant = 0*Z
for k, z in (('Hips', 1.17), ('Spine', 1.28), ('Spine1', 1.42), ('Spine2', 9)):
    c_ = paso(z+.05, z-.05, Z) if z < 9 else np.ones_like(Z); wt = np.clip(c_-ant, 0, 1); ant = np.maximum(ant, c_); g = o.vertex_groups.new(name='mixamorig:'+k); [g.add([int(i)], float(wt[i]), 'REPLACE') for i in np.flatnonzero(wt > .002)]
md = o.modifiers.new('esq', 'ARMATURE'); md.object = rig; bpy.ops.wm.save_as_mainfile(filepath=out); print('CORREAS OK', sum(len(p.vertices)-2 for p in me.polygons))
