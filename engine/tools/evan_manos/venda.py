"""python3 venda.py b4.blend <carpeta>: la venda ya puesta en la muñeca izquierda (medida sobre la manga, en la postura de reposo) y el rollo."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from evan import *
import bpy, numpy as np
F, D = sys.argv[1], sys.argv[2]; e = Evan(F); P = []
for o in bpy.data.objects:
    if o.type == 'MESH': M = np.array(o.matrix_world); v = np.array([q.co for q in o.data.vertices]); P.append(v@M[:3, :3].T+M[:3, 3])
P = np.vstack(P); a = e.H[e.b('LeftForeArm')]; b = e.H[e.b('LeftHand')]; z = N(b-a); L = np.linalg.norm(b-a); x = N(np.cross(z, [0, 0, 1.])); y = np.cross(z, x)
q = P-a; s = q@z; u, w = q@x, q@y; r = np.hypot(u, w); an = np.arctan2(w, u); ok = (r < .075) & (s > L*.70) & (s < L*1.03); print('puntos', ok.sum(), 'largo', L)
nA = 72; A = np.arange(nA)/nA*2*np.pi-np.pi
def radio(s0, al):      # lo que sobresale la manga ahí
    d = np.abs((an-al+np.pi) % (2*np.pi)-np.pi); m = ok & (np.abs(s-s0) < .010) & (d < .22); return np.percentile(r[m], 92) if m.sum() > 3 else np.nan
S = np.linspace(L*.74, L*1.0, 26); G = np.array([[radio(k, al) for al in A] for k in S])
for i in range(len(S)): g = G[i]; m = np.isnan(g); g[m] = np.interp(A[m], A[~m], g[~m], period=2*np.pi) if (~m).any() else .036
from scipy.ndimage import gaussian_filter; G = gaussian_filter(G, (2., 3.), mode=('nearest', 'wrap')); from scipy.interpolate import RectBivariateSpline as RB; fr = RB(S, np.r_[A-2*np.pi, A, A+2*np.pi], np.hstack([G]*3))
V_, C_, F_ = [], [], []; rs = np.random.RandomState(4); nv = 4.6; W = .030; paso = .0105; nU = int(nv*60); nW = 9; s0 = S[0]+W*.5+.002; ph = rs.rand(12)*6.28
for i in range(nU+1):
    t = i/60; al = (t*2*np.pi+np.pi) % (2*np.pi)-np.pi; ce = s0+paso*t+.0015*np.sin(t*4.1+1)
    for j in range(nW+1):
        k = j/nW-.5; ss = np.clip(ce+k*W*(1-.10*np.sin(t*7+ph[0])), S[0], S[-1]); R = float(fr(ss, al)[0, 0])+.0016+.0011*t+.0009*np.sin(ss*900+t*9+ph[1])*np.sin(t*23+ph[2])+.0007*np.sin(k*22+t*13)-.0008*(abs(k) > .45); R += .0012*np.sin(3*al+ph[3])
        V_.append(a+z*ss+(x*np.cos(al)+y*np.sin(al))*R); c = .62+.10*np.sin(ss*2100)*np.sin(t*150)-.13*(abs(k) > .42)-.06*np.sin(t*9+k*5); col = V([.86, .80, .68])*c
        h = np.exp(-(((al-1.1)/.55)**2+((ss-(S[0]+S[-1])*.5)/.017)**2))*min(1, t/3.); col = col*(1-h*.85)+V([.20, .022, .015])*h*.85; C_.append(np.r_[col, 1])
    if i: k0 = (i-1)*(nW+1); F_ += [(k0+j, k0+j+1, k0+j+nW+2, k0+j+nW+1) for j in range(nW)]
def guarda(n, vs, cs, fs, base=None):
    me = bpy.data.meshes.new(n); me.from_pydata([tuple(map(float, v)) for v in vs], [], fs); me.update(); at = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); at.data.foreach_set('color', np.array(cs, np.float32).ravel()); [setattr(p, 'use_smooth', True) for p in me.polygons]
    m = bpy.data.materials.new(n); m.use_nodes = True; bs = m.node_tree.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value = .95; vc = m.node_tree.nodes.new('ShaderNodeVertexColor'); vc.layer_name = 'Col'; m.node_tree.links.new(vc.outputs[0], bs.inputs[0]); me.materials.append(m); o = bpy.data.objects.new(n, me); bpy.context.scene.collection.objects.link(o)
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.export_scene.gltf(filepath=f'{D}/{n}.glb', use_selection=True, export_format='GLB', export_animations=False, export_vertex_color='ACTIVE'); print(n, len(vs))
guarda('venda_puesta', V_, C_, F_)
# el rollo: espiral de tela, con la punta suelta; el eje en Z
vs, cs, fs = [], [], []; n = 260
for i in range(n+1):
    t = i/n; al = t*2*np.pi*5; R = .007+.013*t+.0004*np.sin(al*7); fuera = max(0., (i-n+14)/14.); p = V([np.cos(al)*(R+.012*fuera**2), np.sin(al)*(R+.022*fuera**2), 0])
    for j in range(5): k = j/4-.5; vs.append(p+V([0, 0, k*.032+.0008*np.sin(al*3)])); c = .60+.05*np.sin(al*2)-.12*(j in (0, 4))-.18*(1-t); cs.append(np.r_[V([.86, .80, .68])*c, 1])
    if i: k0 = (i-1)*5; fs += [(k0+j, k0+j+1, k0+j+6, k0+j+5) for j in range(4)]
guarda('venda_rollo', vs, cs, fs)
