"""Damian (GREYWOOD), paso 1: cuerpo de hombre grande con MPFB (MakeHuman, CC0) en la postura de referencia.jpg (brazos caídos,
piernas algo abiertas). python3 cuerpo.py <salida.blend>"""
import bpy, sys, importlib, numpy as np
from mathutils import Vector, Matrix
out = sys.argv[-1]; bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
def imp(mod, key):
    for m in list(sys.modules):
        if m.endswith(mod): return getattr(importlib.import_module(m), key)
HS = imp("mpfb.services.humanservice", "HumanService"); AS = imp("mpfb.services.assetservice", "AssetService"); TS = imp("mpfb.services.targetservice", "TargetService"); HOP = imp("mpfb.entities.objectproperties", "HumanObjectProperties")
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
h = HS.create_human()
for k, v in dict(gender=1.0, age=.68, muscle=.74, weight=.78, height=.78, proportions=.42, cupsize=.5, firmness=.5, african=0., asian=0., caucasian=1.).items(): HOP.set_value(k, v, entity_reference=h)
TS.reapply_macro_details(h)
T = {"measure-shoulder-dist-incr": .55, "measure-neck-circ-incr": .5, "measure-upperarm-circ-incr": .3, "measure-wrist-circ-incr": .35, "measure-bust-circ-incr": .3}
for s in "lr": T.update({f"{s}-hand-scale-incr": .45, f"{s}-hand-fingers-diameter-incr": .35})
for t, v in T.items():
    p = TS.target_full_path(t)
    if p is None: print("no existe", t); continue
    TS.load_target(h, p, weight=v, name=t)
sk = [n for n in ("old_caucasian_male.mhmat", "middleage_caucasian_male.mhmat") if AS.find_asset_absolute_path(n, asset_subdir="skins")]; print("piel", sk)
HS.set_character_skin(AS.find_asset_absolute_path(sk[0], asset_subdir="skins"), h, skin_type="GAMEENGINE")
rig = HS.add_builtin_rig(h, "mixamo")
HS.add_mhclo_asset(AS.find_asset_absolute_path("high-poly.mhclo", asset_subdir="eyes"), h, asset_type="Eyes", material_type="GAMEENGINE")
bpy.ops.file.pack_all(); bpy.ops.wm.save_as_mainfile(filepath=out)
for o in bpy.data.objects: print(o.name, o.type, o.dimensions[:])
