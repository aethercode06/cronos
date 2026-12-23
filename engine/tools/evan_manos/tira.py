"""python3 tira.py b4.blend salida.jpg anim n_fotogramas [desde hasta]: fotogramas de una animación desde los ojos"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from evan import *
import cv2, pickle, hashlib, agarres as ag, animaciones; from mathutils import Matrix, Vector
F, sal, nom, m = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]); e = Evan(F); CL = '/tmp/ev/agarres_'+hashlib.md5(open(ag.__file__, 'rb').read()+open(F, 'rb').read()).hexdigest()[:10]+'.pkl'; AG = pickle.load(open(CL, 'rb')) if os.path.exists(CL) else ag.todos(e); pickle.dump(AG, open(CL, 'wb'))
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 6; sc.cycles.use_denoising = True; sc.render.resolution_x, sc.render.resolution_y = 585, 270; sc.view_settings.view_transform = 'AgX'; sc.world = sc.world or bpy.data.worlds.new('w'); sc.world.use_nodes = True; sc.world.node_tree.nodes['Background'].inputs[0].default_value = (.12, .13, .145, 1)
ca = bpy.data.cameras.new('c'); ca.lens_unit = 'FOV'; ca.angle = np.radians(84); ca.clip_start = .05; co = bpy.data.objects.new('c', ca); sc.collection.objects.link(co); sc.camera = co; co.location = Vector(OJOS); co.rotation_euler = (np.pi/2, 0, np.pi)
li = bpy.data.lights.new('l', 'AREA'); li.size = .5; li.energy = 26; lo = bpy.data.objects.new('l', li); sc.collection.objects.link(lo); lo.location = Vector(OJOS+V([.35, -.1, .75])); lo.rotation_euler = (Vector(OJOS+V([0, -.5, -.25]))-lo.location).to_track_quat('-Z', 'Y').to_euler()
L, obs, info = animaciones.todas(e, AG)[nom](); n = len(L); fs = np.linspace(int(sys.argv[5]) if len(sys.argv) > 5 else 0, int(sys.argv[6]) if len(sys.argv) > 6 else n-1, m).round().astype(int); ps = []; h0 = {}; G0, X0 = e.fk(L)
for k, R, t in obs:
    l = 'Left' if k == 'linterna' else 'Right'; T = np.eye(4); T[:3, :3] = R; T[:3, 3] = t; ps.append((ag.pieza(k, bpy), l, T))
def mano(l, f): h = e.b(l+'Hand'); T = np.eye(4); T[:3, :3] = G0[f, h]; T[:3, 3] = X0[f, h]+(e.hombro[l][min(f, len(e.hombro[l])-1)]); return T
im = []
for f in fs:
    e.al_blender(L, f % n)
    for o, l, T in ps: o.matrix_world = Matrix((mano(l, f % n)@np.linalg.inv(mano(l, 0))@T).tolist())
    sc.render.filepath = '/tmp/ev/_t.png'; bpy.ops.render.render(write_still=True); I = cv2.imread('/tmp/ev/_t.png'); cv2.putText(I, f'{f}', (6, 22), 0, .6, (255,)*3, 1); im.append(I)
w = 4 if m > 6 else 3; im += [im[0]*0]*(-len(im) % w); cv2.imwrite(sal, np.vstack([np.hstack(im[i:i+w]) for i in range(0, len(im), w)]))
