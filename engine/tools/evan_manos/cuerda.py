"""python3 cuerda.py <greywood/evan>: ligadura.glb = tres vueltas de cuerda alrededor de la muñeca y el brazo de la silla (con su nudo). Tres cordones retorcidos de verdad.
Ejes: x a lo ancho del brazo, z arriba, −y hacia los dedos; el centro, el de la muñeca. La cuerda que va de mano a mano la hace evan_brazos.gd con la misma forma"""
import bpy, sys, numpy as np
rs = np.random.RandomState(5); N = lambda v: v/np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def cuerda(P, r=.0034, vuelta=.021, lados=6, cierra=False):
    """tres cordones alrededor del camino P"""
    n = len(P); T = N(np.gradient(P, axis=0)); U = np.zeros_like(P); u = N(np.cross(T[0], [.3, .2, .9])[None])[0]
    for i in range(n): u = N((u-T[i]*(u@T[i]))[None])[0]; U[i] = u
    W = np.cross(T, U); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; V_, F, C, UV = [], [], [], []
    for k in range(3):
        a = 2*np.pi*(s/vuelta+k/3); Q = P+(U*np.cos(a)[:, None]+W*np.sin(a)[:, None])*r*1.08; T2 = N(np.gradient(Q, axis=0)); A = N(Q-P); B = np.cross(T2, A); b0 = sum(len(v) for v in V_); ang = 2*np.pi*np.arange(lados)/lados
        V_.append((Q[:, None]+(A[:, None]*np.cos(ang)[None, :, None]+B[:, None]*np.sin(ang)[None, :, None])*r*(1+.06*rs.randn(n, 1, 1))).reshape(-1, 3)); so = .30+.70*np.clip((np.cos(ang)[None]+.55)/1.55, 0, 1)*np.ones((n, 1)); man = 1+.16*np.sin(s*90+k)*np.sin(s*31)+.10*rs.randn(n); C.append((so*man[:, None]).reshape(-1))
        i, j = np.meshgrid(np.arange(n-1), np.arange(lados), indexing='ij'); q = lambda i_, j_: b0+i_*lados+j_ % lados; F.append(np.stack([q(i, j), q(i, j+1), q(i+1, j+1), q(i+1, j)], -1).reshape(-1, 4))
    return np.concatenate(V_), np.concatenate(F), np.concatenate(C)
def camino_():
    P = []; m = 150
    for i in range(m+1): t = i/m; a = 2*np.pi*3*t-.5; q = 1+.05*np.sin(a*2+1)+.03*np.sin(a*5); P.append([.057*q*np.sign(np.cos(a))*abs(np.cos(a))**.72, .017-.034*t+.003*np.sin(a*3), -.028+.080*q*np.sign(np.sin(a))*abs(np.sin(a))**.72])
    return np.array(P)
Ps = [camino_()]; a = np.linspace(0, 2*np.pi, 26); Ps.append(np.stack([.036+.010*np.cos(a), .001+.013*np.sin(a), .049+.010*np.sin(a)+.004*np.cos(2*a)], 1))      # el nudo
for q, d in (((.042, .004, .053), (.055, .03, -.085)), ((.036, -.006, .056), (.050, -.040, -.065))): t = np.linspace(0, 1, 24)[:, None]; q, d = np.array(q), np.array(d); Ps.append(q+d*t+np.array([.022, 0, .020])*np.sin(np.pi*t))
bpy.ops.wm.read_factory_settings(use_empty=True); V, F, C = [], [], []; b = 0
for P in Ps: v, f, c = cuerda(P); V.append(v); F.append(f+b); C.append(c); b += len(v)
V, F, C = np.concatenate(V), np.concatenate(F), np.concatenate(C); me = bpy.data.meshes.new('ligadura'); me.from_pydata(V.tolist(), [], F.tolist()); me.shade_smooth(); o = bpy.data.objects.new('ligadura', me); bpy.context.scene.collection.objects.link(o)
co = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); co.data.foreach_set('color', np.c_[np.outer(C, [.36, .27, .165]), np.ones(len(C))].astype(np.float32).ravel()); m = bpy.data.materials.new('cuerda'); m.use_nodes = True; nt = m.node_tree; vc = nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name = 'Color'; bs = nt.nodes['Principled BSDF']; nt.links.new(vc.outputs[0], bs.inputs[0]); bs.inputs['Roughness'].default_value = .95; me.materials.append(m)
bpy.ops.export_scene.gltf(filepath=sys.argv[1]+'/ligadura.glb', export_format='GLB', export_yup=True, export_vertex_color='MATERIAL'); print('LIGADURA', len(F)*2, 'triángulos')
