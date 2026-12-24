"""Los cinco, vivos, en las posturas de las fotos de Abel. No van en el juego: solo sirven para hacer las fotos (tests/gw_fotos_abel.gd).
python3 vivos.py <quien> <cara> <postura> <carpeta>   posturas: pie, pie2, brazos, mesa, mesa2, armario, baja"""
import bpy, sys, os
q, cara, pose, carp = sys.argv[1:5]
aq = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "muerte.py")).read()
aq = aq[aq.index("import bpy"):aq.index("X, Y, Z = (1, 0, 0)")].replace("q, carp, sale = sys.argv[1:4]", "").replace('{carp}/{q}_m.blend', f'{carp}/{q}_{cara}.blend')
exec(aq); X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
def suelta(l, s, ab=.16, ad=-.06): gira(l + "Shoulder", Y, 8 * s); dirige(l + "Arm", (ab * s, .02, -1)); dirige(l + "ForeArm", (ab * .5 * s, ad * 2.6, -1)); dirige(l + "Hand", (.02 * s, ad * 2, -1)); cierra(l, 16)
def sienta():
    c = P("Hips"); b = c.matrix.copy(); b.translation = Vector((0, 0, .56)); c.matrix = b; up()
    gira("Hips", X, 4); gira("Spine1", X, 9); gira("Neck", X, 4)
    for l, s in (("Left", 1), ("Right", -1)): dirige(l + "UpLeg", (.13 * s, -1, -.05)); dirige(l + "Leg", (.0, .1, -1))
if pose in ("pie", "pie2"):
    suelta("Left", 1); suelta("Right", -1)
    for l, s_ in (("Left", 1), ("Right", -1)): dirige(l + "UpLeg", (.035 * s_, -.02, -1)); dirige(l + "Leg", (.02 * s_, .03, -1))
    if pose == "pie2": dirige("LeftUpLeg", (.1, -.1, -1)); dirige("LeftLeg", (.06, .08, -1))
    if pose == "pie2":
        gira("Hips", Z, 9); gira("Head", Z, -14); gira("Head", Y, 5); sp = P("Hips").head; ik("Right", "Arm", "ForeArm", "Hand", (-.2, sp.y - .1, sp.z + .06), (-.9, .4, sp.z + .2))
elif pose == "brazos":       # un brazo por los hombros del de al lado
    suelta("Right", -1); a = P("LeftArm").head; ik("Left", "Arm", "ForeArm", "Hand", (a.x + .42, a.y + .02, a.z + .02), (a.x + .3, .6, a.z - .3)); cierra("Left", 20); gira("Head", Y, 7)
elif pose in ("mesa", "mesa2"):
    sienta()
    if pose == "mesa":
        ik("Left", "Arm", "ForeArm", "Hand", (.2, -.44, .8), (.7, .1, .5)); ik("Right", "Arm", "ForeArm", "Hand", (-.17, -.46, .8), (-.7, .1, .5)); cierra("Left", 22); cierra("Right", 34)
    else:                    # contando algo, con las manos en el aire
        gira("Head", Z, 24); ik("Left", "Arm", "ForeArm", "Hand", (.34, -.42, .98), (.8, .1, .5)); ik("Right", "Arm", "ForeArm", "Hand", (-.2, -.44, .8), (-.7, .1, .5)); cierra("Left", 10); cierra("Right", 30)
elif pose == "armario":      # apoyada en una puerta, cerrándola, y mira atrás
    suelta("Left", 1); a = P("RightArm").head; ik("Right", "Arm", "ForeArm", "Hand", (a.x + .05, a.y - .5, a.z - .12), (a.x - .5, a.y, a.z - .5)); cierra("Right", 6); gira("Spine1", Z, 14); gira("Neck", Z, 26); gira("Head", Z, 34); gira("Head", X, 6)
elif pose == "baja":         # un pie en el aire, la radio en la mano, la cabeza vuelta
    dirige("LeftUpLeg", (.05, -.42, -1)); dirige("LeftLeg", (.03, .34, -1)); dirige("RightUpLeg", (-.05, .16, -1)); dirige("RightLeg", (-.04, .5, -1)); gira("RightFoot", X, 16)
    suelta("Left", 1, .22, -.02); a = P("RightArm").head; ik("Right", "Arm", "ForeArm", "Hand", (-.1, a.y - .3, a.z - .1), (-.6, a.y, a.z - .5)); cierra("Right", 52); gira("Spine1", Z, 16); gira("Neck", Z, 30); gira("Head", Z, 38)
    h = P("RightHand"); print("MANO", [round(x, 3) for x in ((h.head + h.tail) / 2 + (h.tail - h.head) * .4)])
bpy.ops.object.select_all(action="DESELECT")
for m in bpy.data.materials:
    if not m.node_tree: continue
    pel = any(k in m.name.lower() for k in ("hair", "short", "long", "pony", "eyebrow", "eyelash"))
for i in bpy.data.images:
    if i.size[0] > 1024 and i.has_data: i.scale(1024, 1024)
dg = bpy.context.evaluated_depsgraph_get(); objs = []      # mallas quietas: con la postura y sin las piezas de ayuda del cuerpo
for o in list(bpy.data.objects):
    if o.type != "MESH": continue
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg); me.transform(o.matrix_world); objs.append(bpy.data.objects.new(o.name + "_q", me))
for o in list(bpy.data.objects):
    if o not in objs: bpy.data.objects.remove(o)
for n in objs: S.collection.objects.link(n)
sale = f"{carp}/vivos/{q}_{pose}.glb"; os.makedirs(os.path.dirname(sale), exist_ok=True)
for o in list(bpy.data.objects):
    if o.type in ("LIGHT", "CAMERA"): bpy.data.objects.remove(o)
bpy.ops.export_scene.gltf(filepath=sale, export_format="GLB", export_image_format="AUTO", export_animations=False, export_yup=True)
bpy.ops.wm.save_as_mainfile(filepath=f"{carp}/vivos/{q}_{pose}.blend"); print("SALE", sale, os.path.getsize(sale) // 1024, "KB")
