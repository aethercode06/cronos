"""python3 sangre.py b4.blend <engine/greywood/evan>: máscara de la sangre en la palma y las yemas (mano_sangre.webp; las dos manos comparten UV).
Rojo = cuánta hay; verde = lo espesa que es (en los pliegues y donde se junta tarda más en secarse)."""
import sys, os, ctypes; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from evan import *; import cv2
from scipy.ndimage import gaussian_filter
e = Evan(sys.argv[1]); o = bpy.data.objects['brazo_izq']; me = o.data; me.calc_loop_triangles(); T = 1024
uv = np.zeros(len(me.loops)*2, np.float32); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); lt = V([t.loops[:] for t in me.loop_triangles]); lv = V([l.vertex_index for l in me.loops])
A = np.concatenate([(e.P[lv[lt]]-e.H[e.b('LeftHand')])*1000, e.Nv[lv[lt]]], -1).astype(np.float32); A = np.ascontiguousarray(A); C2 = np.ascontiguousarray(uv[lt]*T, np.float32); R = np.zeros((T, T, 6), np.float32); M = np.zeros((T, T), np.uint8); LB = ctypes.CDLL('/tmp/ev/raster.so'); f = lambda x: x.ctypes.data_as(ctypes.c_void_p)
LB.raster(len(lt), f(C2), f(A), 6, T, T, f(R), f(M)); M = M > 0; p, n = R[M][:, :3], R[M][:, 3:]; x, y, z = p@e.X, p@e.Y, p@e.pal; cara = n@e.pal/np.linalg.norm(n, axis=1)      # mm: hacia el meñique, hacia los dedos, hacia la palma
rs = np.random.RandomState(7); G = [gaussian_filter(rs.randn(64, 64, 64), 1.0, mode='wrap') for _ in range(4)]; G = [g/g.std() for g in G]
from scipy.ndimage import map_coordinates
def ru(q, k): return map_coordinates(G[k], (q % 64).T, order=1, mode='grid-wrap')
q = np.stack([x, y, z], 1); ma = ru(q/V([9, 26, 14.]), 0)*.8+ru(q/V([3.2, 12, 6.]), 1)*.45+ru(q/V([1.0, 3.5, 1.5]), 2)*.22      # arrastrada a lo largo de los dedos
palm = np.clip((cara+.10)/.55, 0, 1); zona = np.exp(-((y-88)/62.)**2)*1.0+np.exp(-((y-165)/30.)**2)*.7; fuera = np.clip((y-18)/22., 0, 1)      # más en las yemas y el centro; nada en la muñeca
h = palm*zona*fuera*1.75-1.02+ma*.42; m = np.clip(h/.22+.5, 0, 1); go = ru(q/2.2, 3); m = np.maximum(m, np.clip((go-2.35)/.25, 0, 1)*np.clip((y-10)/20, 0, 1)*.9)      # y unas gotas sueltas
esp = np.clip((h-.25)/.7+.25*ru(q/1.8, 2), 0, 1)
I = np.zeros((T, T, 3), np.float32); I[M] = np.stack([m*0, esp*m, m], 1)      # BGR
W = M.astype(np.float32); B = cv2.GaussianBlur(I, (0, 0), 3)/np.maximum(cv2.GaussianBlur(W, (0, 0), 3), 1e-3)[..., None]; I[~M] = B[~M]; I = I[::-1]      # la imagen va de arriba abajo
print('texels', M.mean().round(2), 'sangre', m.mean().round(2), 'y', y.min(), y.max()); cv2.imwrite(sys.argv[2]+'/mano_sangre.webp', np.clip(I*255, 0, 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 90]); cv2.imwrite('/tmp/ti/sangre.png', np.hstack([cv2.imread(sys.argv[2]+'/mano.webp'), np.clip(I*255, 0, 255).astype(np.uint8)]))
