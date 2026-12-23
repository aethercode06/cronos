"""python3 exporta.py b4.blend <engine/greywood/evan> [solo_posturas]: los brazos con una acción por postura, y piezas.json (qué objeto va en cada mano y
cómo se coloca su modelo en el hueso objeto_Left/Right). Texturas aparte: python3 exporta.py texturas /tmp/ev/tx <carpeta>"""
import sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
if sys.argv[1] == 'texturas':
    import cv2
    for a in ('mano', 'manga'):
        for k, s, q in (('color', '', 90), ('normal', '_n', 93), ('brillo', '_r', 85)):
            I = cv2.imread(f'{sys.argv[2]}/{a}_{k}.png', cv2.IMREAD_COLOR); I = cv2.resize(I, (1024, 1024), interpolation=cv2.INTER_AREA) if k == 'brillo' else I; cv2.imwrite(f'{sys.argv[3]}/{a}{s}.webp', I, [cv2.IMWRITE_WEBP_QUALITY, q])
    sys.exit()
from evan import *; import agarres as ag, posturas, hashlib, pickle; from mathutils import Matrix
F = sys.argv[1]; D = sys.argv[2]; e = Evan(F); CL = '/tmp/ev/agarres_'+hashlib.md5(open(ag.__file__, 'rb').read()+open(F, 'rb').read()).hexdigest()[:10]+'.pkl'
AG = pickle.load(open(CL, 'rb')) if os.path.exists(CL) else ag.todos(e); pickle.dump(AG, open(CL, 'wb'))
C = V([[1, 0, 0], [0, 0, 1], [0, -1, 0.]]); MO = ag.modelos(); J = {'ojos': (C@OJOS).tolist(), 'posturas': {}, 'piezas': {}}
for k, (f, s, R, t) in MO.items(): m = R@C.T*s; J['piezas'][k] = dict(modelo=f, base=m.T.round(6).tolist(), sitio=V(t, float).round(6).tolist())      # base por columnas; los huesos conservan sus ejes de Blender
# cómo agarra cada mano cada cosa: el sitio del objeto respecto al hueso objeto_<lado>, que va quieto en la mano (en Godot se aplica al ponerle la cosa)
J['agarres'] = {}
for k in AG:
    J['agarres'][k] = {}
    for l in ('Left', 'Right'):
        R, t = e.objeto_en_mano(AG[k], l); T = np.eye(4); T[:3, :3] = R; T[:3, 3] = t; M = np.linalg.inv(np.array(e.rg.data.bones['objeto_'+l].matrix_local))@T; J['agarres'][k][l] = dict(base=M[:3, :3].T.round(6).tolist(), sitio=M[:3, 3].round(6).tolist())
rg = e.rg; rg.animation_data_create(); [setattr(b, 'rotation_mode', 'QUATERNION') for b in rg.pose.bones]
def quieto_():
    for l in ('Left', 'Right'): rg.pose.bones['objeto_'+l].matrix_basis = Matrix.Identity(4)
for k, f in posturas.todas(e, AG).items():
    rg.animation_data.action = None; quieto_(); L, obs = f(); e.al_blender(L); bpy.context.view_layer.update(); lados = {}
    for nom, R, t in obs:
        l = 'Left' if nom == 'linterna' else 'Right'; T = np.eye(4); T[:3, :3] = R; T[:3, 3] = t; lados[l] = nom
    bpy.context.view_layer.update(); J['posturas'][k] = lados; a = bpy.data.actions.new('p_'+k); rg.animation_data.action = a      # p_: la postura quieta (hay animaciones que se llaman igual)
    for fr in (1, 31):
        for b in rg.pose.bones: b.keyframe_insert('rotation_quaternion', frame=fr); b.keyframe_insert('location', frame=fr)
    a.use_fake_user = True
# ------------------------------------------------------------------ las animaciones: 30 claves por segundo; cada objeto va fijo a la mano que lo lleva
import animaciones; J['animaciones'] = {}
for k, f in animaciones.todas(e, AG).items():
    rg.animation_data.action = None; quieto_(); L, obs, info = f(); n = len(L); lados = {}; e.al_blender(L); bpy.context.view_layer.update()
    for nom, R, t in obs:
        l = 'Left' if nom == 'linterna' else 'Right'; T = np.eye(4); T[:3, :3] = R; T[:3, 3] = t; lados[l] = nom
    bpy.context.view_layer.update(); J['posturas'].setdefault(k, lados); J['animaciones'][k] = dict(info, segundos=n/30); a = bpy.data.actions.new(k); rg.animation_data.action = a; hueso = [(b, 'objeto' in b.name) for b in rg.pose.bones]; q0 = {}
    ob_ = {b.name: b.matrix_basis.copy() for b, x in hueso if x}
    for fr in range(n+(1 if info.get('lazo') else 0)):
        e.al_blender(L, fr % n)
        for b, x in hueso:
            if x: b.matrix_basis = ob_[b.name]
            q = b.rotation_quaternion.copy()
            if b.name in q0 and q.dot(q0[b.name]) < 0: q.negate(); b.rotation_quaternion = q
            q0[b.name] = q; b.keyframe_insert('rotation_quaternion', frame=fr+1); b.keyframe_insert('location', frame=fr+1)
    a.use_fake_user = True; print('ANIMACION', k, n, 'fotogramas')
for m in bpy.data.materials: m.use_nodes = True; nt = m.node_tree; [nt.nodes.remove(n) for n in list(nt.nodes) if n.type not in ('BSDF_PRINCIPLED', 'OUTPUT_MATERIAL')]
for o in list(bpy.data.objects):
    if o.name not in ('Human.rig', 'brazo_izq', 'brazo_der', 'manga_izq', 'manga_der'): bpy.data.objects.remove(o)
json.dump(J, open(D+'/piezas.json', 'w')); bpy.context.scene.render.fps = 30; bpy.context.scene.render.fps_base = 1.0
bpy.ops.export_scene.gltf(filepath=D+'/brazos.glb', export_format='GLB', export_animations=True, export_animation_mode='ACTIONS', export_force_sampling=True, export_vertex_color='NONE', export_attributes=False, export_skins=True, export_def_bones=False, export_yup=True, export_tangents=False, export_influence_nb=4)
print('GLB OK', os.path.getsize(D+'/brazos.glb')//1024, 'KB')
