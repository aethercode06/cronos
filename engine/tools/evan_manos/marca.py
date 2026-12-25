"""python3 marca.py b4.blend <engine/greywood/evan>: las venas negras que le suben a Evan por las manos (mano_marca.webp; mismas UV que la sangre).
Rojo = la vena; verde = lo manchada que queda la piel de alrededor; azul = por dónde va subiendo (0 en las yemas, 1 en el antebrazo)."""
import sys, os, ctypes; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from evan import *; import cv2
from scipy.ndimage import gaussian_filter, map_coordinates
e = Evan(sys.argv[1]); o = bpy.data.objects['brazo_izq']; me = o.data; me.calc_loop_triangles(); T = 1024
uv = np.zeros(len(me.loops)*2, np.float32); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); lt = V([t.loops[:] for t in me.loop_triangles]); lv = V([l.vertex_index for l in me.loops])
A = np.concatenate([(e.P[lv[lt]]-e.H[e.b('LeftHand')])*1000, e.Nv[lv[lt]]], -1).astype(np.float32); A = np.ascontiguousarray(A); C2 = np.ascontiguousarray(uv[lt]*T, np.float32); R = np.zeros((T, T, 6), np.float32); M = np.zeros((T, T), np.uint8); LB = ctypes.CDLL('/tmp/ev/raster.so'); f = lambda x: x.ctypes.data_as(ctypes.c_void_p)
LB.raster(len(lt), f(C2), f(A), 6, T, T, f(R), f(M)); M = M > 0; p = R[M][:, :3]; x, y, z = p@e.X, p@e.Y, p@e.pal      # mm: hacia el meñique, hacia los dedos, hacia la palma
rs = np.random.RandomState(11); G = [gaussian_filter(rs.randn(64, 64, 64), 1.3, mode='wrap') for _ in range(5)]; G = [g/g.std() for g in G]
def ru(q, k): return map_coordinates(G[k], (q % 64).T, order=2, mode='grid-wrap')
# un árbol de venas de verdad: el camino más corto por la piel (con el suelo desigual) desde muchos sitios hasta la muñeca; donde se juntan, engorda
from scipy.sparse import csr_matrix; from scipy.sparse.csgraph import dijkstra; from scipy.spatial import cKDTree
P0 = (e.P-e.H[e.b('LeftHand')])*1000; vs = np.unique(lv[lt]); Q = np.stack([P0[vs]@e.X, P0[vs]@e.Y, P0[vs]@e.pal], 1)
sem = Q[rs.permutation(len(Q))]; dens = [sem[0]]
kt = None; pts = []; ocup = set()
for a in sem:                                    # puntos repartidos por la piel, uno cada ~2 mm
    c = tuple((a//2.0).astype(int))
    if c not in ocup: ocup.add(c); pts.append(a)
px = R[M][:, :3]; px = np.stack([px@e.X, px@e.Y, px@e.pal], 1)
for a in px[rs.permutation(len(px))[:60000]]:
    c = tuple((a//2.0).astype(int))
    if c not in ocup: ocup.add(c); pts.append(a)
pts = V(pts); kt = cKDTree(pts); D, K = kt.query(pts, 9); n = len(pts); ii = np.repeat(np.arange(n), 8); jj = K[:, 1:].ravel(); dd = D[:, 1:].ravel(); ok = dd < 5.5; ii, jj, dd = ii[ok], jj[ok], dd[ok]
med = (pts[ii]+pts[jj])/2; co = dd*np.exp(1.15*ru(med/5.5, 0)+.7*ru(med/2.6, 1)); gr_ = csr_matrix((co, (ii, jj)), shape=(n, n))
raiz = int(np.argmin(np.abs(pts[:, 1]+1)+np.abs(pts[:, 0])*.3+np.abs(pts[:, 2]+12)*.3)); di, pr = dijkstra(gr_, directed=False, indices=raiz, return_predecessors=True)
uso = np.zeros(n); cam = []
ini = [i for i in rs.permutation(n)[:230]]+list(np.argsort(-pts[:, 1])[::9][:26])
for i in ini:
    if not np.isfinite(di[i]): continue
    c = [i]
    while pr[c[-1]] >= 0: c.append(pr[c[-1]])
    cam.append(c); uso[c] += 1
S, G2, vis = [], [], set()
for c in cam:
    q_ = pts[c].copy(); g_ = uso[c]
    for _ in range(3): q_[1:-1] = q_[1:-1]*.5+(q_[:-2]+q_[2:])*.25      # sin esquinas
    for k in range(len(c)-1):
        if (c[k], c[k+1]) in vis and k > 0: break
        vis.add((c[k], c[k+1])); t_ = np.linspace(0, 1, 9)[:-1, None]; S.append(q_[k]*(1-t_)+q_[k+1]*t_); G2.append(np.full(8, g_[k]))
S = np.concatenate(S); G2 = np.concatenate(G2); gros = .30+.36*np.minimum(G2, 60)**.42      # mm de radio
q = px.astype(np.float64); dq, kq = cKDTree(S).query(q, 6); v = np.max(np.clip(1.35-dq/gros[kq], 0, 1)*np.clip(.55+.13*np.sqrt(G2[kq]), 0, 1), 1)
dg, kg = cKDTree(S[G2 > 5]).query(q); cerca = np.exp(-(dg/6.0)**2)*.85+np.clip((y-168)/30, 0, 1)*.7
orden = np.clip((195-y)/(195+75), 0, 1)+ru(q/11, 4)*.04
print('puntos', n, 'caminos', len(cam))
I = np.zeros((T, T, 3), np.float32); I[M] = np.stack([np.clip(orden, 0, 1), np.clip(cerca, 0, 1), v], 1)
W = M.astype(np.float32); B = cv2.GaussianBlur(I, (0, 0), 3)/np.maximum(cv2.GaussianBlur(W, (0, 0), 3), 1e-3)[..., None]; I[~M] = B[~M]; I = I[::-1]
print('texels', M.mean().round(2), 'vena', v.mean().round(3), 'y', y.min(), y.max()); cv2.imwrite(sys.argv[2]+'/mano_marca.webp', np.clip(I*255, 0, 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 92]); mm = cv2.imread(sys.argv[2]+'/mano.webp'); mm = cv2.resize(mm, (T, T)); cv2.imwrite('/tmp/ti/marca.jpg', np.hstack([(mm*(1-I[..., 2:]*.85)*(1-I[..., 1:2]*.4)).astype(np.uint8), np.clip(I*255, 0, 255).astype(np.uint8)]))
