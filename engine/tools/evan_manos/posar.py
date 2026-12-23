"""Prueba de posturas: python3 posar.py b4.blend carpeta [solo=a,b]  → una imagen por postura desde los ojos de Evan"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from evan import *
import cv2; from mathutils import Matrix
E_ = Evan(sys.argv[1]); D = sys.argv[2]; os.makedirs(D, exist_ok=True); RE = '/home/claude/cronos/engine/'
import agarres as ag
import hashlib, pickle; CL = '/tmp/ev/agarres_'+hashlib.md5(open(ag.__file__, 'rb').read()+open(sys.argv[1], 'rb').read()).hexdigest()[:10]+'.pkl'      # los agarres ya resueltos
SO = set(sys.argv[3][5:].split(',')) if len(sys.argv) > 3 and sys.argv[3].startswith('solo=') else None
if SO or not os.path.exists(CL): AG = ag.todos(E_, SO)
else: AG = pickle.load(open(CL, 'rb'))
if not SO: pickle.dump(AG, open(CL, 'wb'))
# ------------------------------------------------------------------ cada agarre, de cerca y desde cuatro lados
if '-cerca' in sys.argv:
    o = bpy.data.objects['brazo_izq']; o.modifiers.clear(); o.parent = None; sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 14; sc.cycles.use_denoising = True; sc.render.resolution_x = sc.render.resolution_y = 460; sc.view_settings.view_transform = 'AgX'; sc.world = sc.world or bpy.data.worlds.new('w'); sc.world.use_nodes = True; sc.world.node_tree.nodes['Background'].inputs[0].default_value = (.16, .17, .19, 1)
    for x in bpy.data.objects: x.hide_render = x != o
    ca = bpy.data.cameras.new('c'); ca.lens = 62; co = bpy.data.objects.new('c', ca); sc.collection.objects.link(co); sc.camera = co; li = bpy.data.lights.new('l', 'AREA'); li.size = .2; li.energy = 5; lo = bpy.data.objects.new('l', li); sc.collection.objects.link(lo); from mathutils import Vector
    for k, a in AG.items():
        p = E_.mano(a.x, np.arange(len(E_.P))); o.data.vertices.foreach_set('co', p.astype(np.float32).ravel()); o.data.update(); R, t = E_.objeto_en_mano(a, 'Left'); ob = ag.pieza(k, bpy); T = np.eye(4); T[:3, :3] = R; T[:3, 3] = t; ob = ob or (ag.provisional(k, bpy) if k in ('soga', 'borde') else bpy.data.objects.new('nada', None)); ob.matrix_world = Matrix(T.tolist()); c = E_.H[E_.b('LeftHandMiddle1')]+E_.pal*.03; im = []
        for v in (E_.Z*.8+E_.X*-.5, E_.X*-1.+E_.Z*.1, E_.pal*1.+E_.Y*.3, E_.X*1.+E_.Z*.2, E_.Y*1.+E_.Z*.15):
            co.location = Vector(c+N(v)*.46); q = (Vector(c)-co.location).to_track_quat('-Z', 'Y'); co.rotation_euler = q.to_euler(); lo.location = co.location+Vector((.15, .1, .25)); lo.rotation_euler = (Vector(c)-lo.location).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = '/tmp/ev/_p.png'; bpy.ops.render.render(write_still=True); im.append(cv2.imread('/tmp/ev/_p.png'))
        bpy.data.objects.remove(ob); I_ = np.hstack(im); cv2.putText(I_, k, (8, 24), 0, .7, (255,)*3, 2); cv2.imwrite(f'{D}/{k.replace("ñ", "n")}.jpg', I_)

# ------------------------------------------------------------------ desde los ojos
if '-ojos' in sys.argv:
    from mathutils import Vector
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 40 if '-bien' in sys.argv else 12; sc.cycles.use_denoising = True; sc.render.resolution_x, sc.render.resolution_y = 1170, 540; sc.view_settings.view_transform = 'AgX'; sc.world = sc.world or bpy.data.worlds.new('w'); sc.world.use_nodes = True; sc.world.node_tree.nodes['Background'].inputs[0].default_value = (.10, .11, .125, 1)
    ca = bpy.data.cameras.new('c'); ca.lens_unit = 'FOV'; ca.angle = np.radians(84); ca.clip_start = .01; co = bpy.data.objects.new('c', ca); sc.collection.objects.link(co); sc.camera = co; co.location = Vector(OJOS); co.rotation_euler = (np.pi/2, 0, np.pi)
    bpy.ops.mesh.primitive_plane_add(size=8, location=(0, -3.2, 1.5), rotation=(np.pi/2, 0, 0)); pw = bpy.context.object; mw = bpy.data.materials.new('w'); mw.use_nodes = True; mw.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.10, .09, .08, 1); pw.data.materials.append(mw)
    li = bpy.data.lights.new('l', 'AREA'); li.size = .5; li.energy = 26; lo = bpy.data.objects.new('l', li); sc.collection.objects.link(lo); lo.location = Vector(OJOS+V([.35, -.1, .75])); lo.rotation_euler = (Vector(OJOS+V([0, -.5, -.25]))-lo.location).to_track_quat('-Z', 'Y').to_euler()
    import posturas
    for k, f in posturas.todas(E_, AG).items():
        if '-solo' in sys.argv and k not in sys.argv[sys.argv.index('-solo')+1].split(','): continue
        print('POSTURA', k); L, obs = f(); E_.al_blender(L); ps = []
        for nom, R, t in obs: ob = ag.pieza(nom, bpy); T = np.eye(4); T[:3, :3] = R; T[:3, 3] = t; ob.matrix_world = Matrix(T.tolist()); ps.append(ob)
        sc.render.filepath = f'{D}/ojos_{k}.png'; bpy.ops.render.render(write_still=True)
        if '-fuera' in sys.argv:
            m0 = co.matrix_world.copy(); pl = co.location.copy(), co.rotation_euler.copy(); q = Vector(OJOS+V([0, -.35, -.15])); ca.angle = np.radians(40); co.location = q+Vector((1.2, -.5, .7)); co.rotation_euler = (q-co.location).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = f'{D}/fuera_{k}.png'; bpy.ops.render.render(write_still=True); co.location, co.rotation_euler = pl; ca.angle = np.radians(84)
        [bpy.data.objects.remove(o) for o in ps]
