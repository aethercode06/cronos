"""Evan (GREYWOOD), las manos en primera persona. Paso 1: un hombre de unos 28 años con MPFB (MakeHuman, CC0) y su esqueleto.
python3 cuerpo.py <salida.blend>"""
import bpy, sys, importlib
out = sys.argv[-1]; bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
def imp(mod, key):
    for m in list(sys.modules):
        if m.endswith(mod): return getattr(importlib.import_module(m), key)
HS = imp("mpfb.services.humanservice", "HumanService"); AS = imp("mpfb.services.assetservice", "AssetService"); TS = imp("mpfb.services.targetservice", "TargetService"); HOP = imp("mpfb.entities.objectproperties", "HumanObjectProperties")
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
h = HS.create_human()
for k, v in dict(gender=1.0, age=.56, muscle=.62, weight=.47, height=.56, proportions=.5, african=0., asian=0., caucasian=1.).items(): HOP.set_value(k, v, entity_reference=h)
TS.reapply_macro_details(h)
T = {}
for s in "lr": T.update({f"{s}-hand-fingers-diameter-decr": .10, f"{s}-hand-fingers-length-incr": .12})
for t, v in T.items():
    p = TS.target_full_path(t)
    if p is None: print("no existe", t); continue
    TS.load_target(h, p, weight=v, name=t)
sk = [n for n in ("young_caucasian_male.mhmat", "middleage_caucasian_male.mhmat") if AS.find_asset_absolute_path(n, asset_subdir="skins")]; print("piel", sk)
HS.set_character_skin(AS.find_asset_absolute_path(sk[0], asset_subdir="skins"), h, skin_type="GAMEENGINE")
HS.add_builtin_rig(h, "mixamo")
bpy.ops.file.pack_all(); bpy.ops.wm.save_as_mainfile(filepath=out)
for o in bpy.data.objects: print(o.name, o.type, o.dimensions[:])
for i in bpy.data.images: print(i.name, i.size[:])
