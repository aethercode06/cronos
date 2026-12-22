"""La madre nueva, paso 1: cuerpo de mujer mayor con MPFB (MakeHuman, CC0): piel, ojos, dientes, lengua, cejas,
pestañas y esqueleto de juego. python3 cuerpo.py <salida.blend>"""
import bpy, sys, importlib, json, os
out = sys.argv[-1]
bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
def imp(mod, key):
    for m in list(sys.modules):
        if m.endswith(mod): return getattr(importlib.import_module(m), key)
HS = imp("mpfb.services.humanservice", "HumanService"); AS = imp("mpfb.services.assetservice", "AssetService"); TS = imp("mpfb.services.targetservice", "TargetService"); HOP = imp("mpfb.entities.objectproperties", "HumanObjectProperties")
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
h = HS.create_human()
M = dict(gender=0.0, age=.80, muscle=.42, weight=.22, height=.66, proportions=.5, cupsize=.42, firmness=.12, african=0., asian=0., caucasian=1.)
for k, v in M.items(): HOP.set_value(k, v, entity_reference=h)
TS.reapply_macro_details(h)
# medidas de mujer real muy flaca (antebrazo 25 cm, mano 19 cm): brazos o dedos más largos se ven falsos
T = {"measure-upperarm-circ-decr": .5, "measure-wrist-circ-decr": .5, "measure-waist-circ-decr": .5, "measure-hips-circ-decr": .7, "measure-bust-circ-decr": .5, "measure-underbust-circ-decr": .5, "measure-thigh-circ-decr": .8, "measure-calf-circ-decr": .6, "measure-knee-circ-decr": .4, "measure-ankle-circ-decr": .5, "measure-shoulder-dist-decr": .25, "neck-scale-vert-incr": .35, "measure-neck-circ-decr": .5, "neck-double-decr": .5, "stomach-tone-decr": .3}
for s in "lr":
    T.update({f"{s}-hand-fingers-length-incr": .12, f"{s}-hand-fingers-diameter-decr": .4, f"{s}-hand-scale-decr": .3, f"{s}-upperarm-fat-decr": .8, f"{s}-lowerarm-fat-decr": .8, f"{s}-upperleg-fat-decr": .6, f"{s}-lowerleg-fat-decr": .6})
# la cara, ajustada a referencia.jpg (cara_ajuste.json: pesos de cada forma, sacados por mínimos cuadrados con 468 puntos)
aj = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "cara_ajuste.json")))["w"]
for k, v in aj.items():
    if k[:2] == "i:":
        for n in ((k[2:],) if TS.target_full_path(k[2:]) else ("l-"+k[2:], "r-"+k[2:])): T[n] = max(T.get(n, 0), v)
for t, v in T.items():
    p = TS.target_full_path(t)
    if p is None: print("no existe", t); continue
    TS.load_target(h, p, weight=v, name=t)
HS.set_character_skin(AS.find_asset_absolute_path("old_caucasian_female.mhmat", asset_subdir="skins"), h, skin_type="GAMEENGINE")
rig = HS.add_builtin_rig(h, "mixamo")
print("rig", rig and rig.name, rig and [b.name for b in rig.data.bones][:6], rig and len(rig.data.bones))
for sub, fn, typ in (("eyes", "high-poly.mhclo", "Eyes"), ("eyebrows", "eyebrow010.mhclo", "Eyebrows"), ("eyelashes", "eyelashes01.mhclo", "Eyelashes"), ("teeth", "teeth_base.mhclo", "Teeth"), ("tongue", "tongue01.mhclo", "Tongue")):
    HS.add_mhclo_asset(AS.find_asset_absolute_path(fn, asset_subdir=sub), h, asset_type=typ, material_type="GAMEENGINE")
bpy.ops.file.pack_all(); bpy.ops.wm.save_as_mainfile(filepath=out)
for o in bpy.data.objects: print(o.name, o.type, len(o.data.vertices) if o.type == 'MESH' else '', o.dimensions[:])
