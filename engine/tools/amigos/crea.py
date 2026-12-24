"""Los cuatro amigos (GREYWOOD). Cuerpo, piel, pelo, ropa y zapatos de MakeHuman (CC0), esqueleto Mixamo (el mismo que Damian y
la madre: valen para el modo de varios jugadores). python3 crea.py <quien|todos> <carpeta>  → <carpeta>/<quien>.blend"""
import bpy, sys, importlib, os
quien, sale = sys.argv[-2:]
bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
def imp(mod, key):
    for m in list(sys.modules):
        if m.endswith(mod): return getattr(importlib.import_module(m), key)
HS = imp("mpfb.services.humanservice", "HumanService"); AS = imp("mpfb.services.assetservice", "AssetService")
TS = imp("mpfb.services.targetservice", "TargetService"); HOP = imp("mpfb.entities.objectproperties", "HumanObjectProperties")
Q = {
 "tomas": dict(m=dict(gender=1., age=.6, muscle=.68, weight=.62, height=.62, proportions=.5, african=0., asian=0., caucasian=1.), piel="young_caucasian_male2.mhmat", ropa="male_casualsuit01", pelo="short04", zap="shoes01", cejas="eyebrow006",
   t={"head-square": .45, "chin-width-incr": .3, "nose-width1-incr": .25, "head-fat-incr": .15}),
 "abel": dict(m=dict(gender=1., age=.52, muscle=.42, weight=.4, height=.6, proportions=.5, african=0., asian=0., caucasian=1.), piel="young_caucasian_male.mhmat", ropa="male_casualsuit05", pelo="short02", zap="shoes04", cejas="eyebrow010",
   t={"head-oval": .5, "nose-scale-vert-incr": .3, "chin-height-incr": .2}),
 "evan": dict(m=dict(gender=1., age=.51, muscle=.5, weight=.45, height=.57, proportions=.55, african=0., asian=0., caucasian=1.), piel="young_caucasian_male.mhmat", ropa="male_casualsuit05", pelo="short03", zap="shoes03", cejas="eyebrow005",
   t={"head-oval": .3, "mouth-scale-horiz-decr": .1, "nose-scale-vert-incr": .1}),
 "nora": dict(m=dict(gender=0., age=.53, muscle=.5, weight=.44, height=.55, proportions=.6, african=0., asian=0., caucasian=1.), piel="young_caucasian_female.mhmat", ropa="male_casualsuit02", pelo="ponytail01", zap="shoes02", cejas="eyebrow003",
   t={"head-diamond": .3, "nose-hump-decr": .2}),
 "ines": dict(m=dict(gender=0., age=.5, muscle=.42, weight=.4, height=.5, proportions=.6, african=0., asian=0., caucasian=1.), piel="young_caucasian_female2.mhmat", ropa="male_casualsuit03", pelo="long01", zap="shoes05", cejas="eyebrow005",
   t={"head-oval": .35, "mouth-scale-horiz-decr": .15}),
}
GESTO = {   # la cara de cada uno, muerto
 "tomas": {"mouth-open": .45, "eye-left-closure": .62, "eye-right-closure": .5, "eyebrows-left-inner-up": .3, "eyebrows-right-inner-up": .3},
 "abel": {"mouth-open": .6, "eye-left-closure": .25, "eye-right-closure": .32, "eyebrows-left-inner-up": .5, "eyebrows-right-inner-up": .5},
 "nora": {"mouth-open": .16, "eye-left-closure": .8, "eye-right-closure": .72},
 "ines": {"mouth-open": .3, "eye-left-opened-up": .35, "eye-right-opened-up": .35, "eyebrows-left-inner-up": .4, "eyebrows-right-inner-up": .4}}
MUERTO = os.environ.get("MUERTO") == "1"
VIVO = os.environ.get("VIVO", "")      # la cara para las fotos de Abel: feliz | habla | miedo
CARA = {"feliz": {"mouth-corner-puller": .75, "mouth-part-later": .25, "eye-left-slit": .2, "eye-right-slit": .2}, "habla": {"mouth-open": .3, "mouth-corner-puller": .4, "eyebrows-left-up": .4, "eyebrows-right-up": .4},
 "miedo": {"mouth-open": .18, "eyebrows-left-inner-up": .8, "eyebrows-right-inner-up": .8, "eye-left-opened-up": .5, "eye-right-opened-up": .5, "mouth-retraction": .4}}
import numpy as np, cv2, glob
from bpy.path import abspath
LONA = (1.0, 1.35, 1.7)
def tinte(q, im):
    """la ropa de cada uno, sin los dibujos de fábrica"""
    h = cv2.cvtColor(im, cv2.COLOR_BGR2HSV).astype(np.float32); H, W = im.shape[:2]; f = im.astype(np.float32) / 255
    yy, xx = np.mgrid[0:H, 0:W]; yy = yy / H; xx = xx / W; g = f.mean(2, keepdims=True); rng = np.random.default_rng(3)
    if q == "tomas":                      # camisa de franela parda, a cuadros
        m = ((h[..., 0] > 105) & (h[..., 0] < 128) & (h[..., 1] > 70)).astype(np.float32); m = cv2.GaussianBlur(cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((9, 9))), (0, 0), 1.5)[..., None]
        L = np.clip(g / .33, .3, 2)
        a = ((xx * 26) % 1 < .42).astype(np.float32); b = ((yy * 26) % 1 < .42).astype(np.float32); l1 = ((xx * 26 + .3) % 1 < .06) | ((yy * 26 + .3) % 1 < .06)
        c = np.array([.10, .15, .27]) * (1 - .38 * (a + b)[..., None] * .8); c = np.where(l1[..., None], np.array([.22, .3, .36]), c); c = c * (.9 + .2 * cv2.GaussianBlur(rng.random((H, W)).astype(np.float32), (0, 0), 1.2)[..., None])
        return f * (1 - m) + c * L * m
    if q == "nora":                       # jersey granate
        vaq = (yy > .405) & (xx < .74) if W == H else np.zeros((H, W), bool)
        m = (~vaq).astype(np.float32); t = cv2.GaussianBlur(g[..., 0], (0, 0), 3)
        punto = .5 + .5 * np.sin(xx * W * .55) * np.sin(yy * H * .42 + (np.floor(xx * W * .0875) % 2) * 3.14)
        c = np.array([.085, .06, .30]) * (.62 + .38 * punto[..., None]) * (.85 + .3 * cv2.GaussianBlur(rng.random((H, W)).astype(np.float32), (0, 0), 2)[..., None])
        return f * (1 - m[..., None]) + c * m[..., None]
    if q == "ines":                       # camisa clara de rayas finas
        m = ((h[..., 0] < 20) | (h[..., 0] > 160) | (h[..., 2] < 40) | (h[..., 1] < 40)).astype(np.float32); vaq = (yy < .585) & (((xx > .1) & (xx < .42)) | ((xx > .48) & (xx < .77)))
        cue = ((xx > .03) & (xx < .145) & (yy > .24) & (yy < .54)) | ((xx > .43) & (xx < .485) & (yy > .27) & (yy < .57)); azul = (h[..., 0] > 95) & (h[..., 0] < 125) & (h[..., 1] > 55) & (h[..., 2] > 60)
        m = np.where(cue & ~azul, 1, m * (~vaq)); m = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 1)[..., None]
        s = np.clip(f.max(2, keepdims=True) * 1.5, 0, 1); c = np.array([.52, .6, .62]) * (1 - .45 * s) + np.array([.0, .0, .0])
        return f * (1 - m) + c * m
    if q == "evan":                       # la chaqueta de lona de sus mangas (manga.webp) y camiseta oscura
        r = tinte("abel", im); g2 = r.mean(2, keepdims=True); vaq = (yy > .0) & (g2[..., 0] < 2)
        ver = ((h[..., 0] > 30) & (h[..., 0] < 100) & (h[..., 1] > 12)).astype(np.float32); jean = cv2.morphologyEx(((h[..., 0] > 95) & (h[..., 0] < 118) & (h[..., 1] > 45) & (h[..., 2] > 50)).astype(np.float32), cv2.MORPH_OPEN, np.ones((5, 5))); jean = cv2.dilate(cv2.morphologyEx(jean, cv2.MORPH_CLOSE, np.ones((91, 91))), np.ones((9, 9)))
        ver = cv2.GaussianBlur(cv2.morphologyEx(ver, cv2.MORPH_CLOSE, np.ones((21, 21))) * (1 - jean), (0, 0), 2)[..., None]
        return r * (1 - ver) + g2 * np.array(LONA) * ver
    if q == "abel":                       # camisa gris bajo la chaqueta
        m = (((h[..., 0] < 12) | (h[..., 0] > 165)) & (h[..., 1] > 60)).astype(np.float32); m = cv2.GaussianBlur(cv2.dilate(m, np.ones((31, 31))), (0, 0), 1)[..., None]
        lado = ((xx < .22) & (yy > .1) & (yy < .24)) | ((xx > .56) & (yy < .68)); m = m * lado[..., None]
        s = f.max(2, keepdims=True); c = np.array([.17, .16, .15]) * (1 + .5 * s)
        return f * (1 - m) + c * m
    return f
def pinta(q, h):
    for i in list(bpy.data.images):
        if "casualsuit" in i.name and "diffuse" in i.name:
            src = cv2.imread(glob.glob(os.path.expanduser("~/.config/blender/5.3/extensions/.user/user_default/mpfb/data/clothes/*/" + i.name))[0])
            r = np.clip(tinte(q, src), 0, 1); hh = cv2.cvtColor(src, cv2.COLOR_BGR2HSV); az = ((hh[..., 0] > 95) & (hh[..., 0] < 118) & (hh[..., 1] < 175) & (hh[..., 2] > 50)).astype(np.float32) if q != 'tomas' else np.zeros(src.shape[:2], np.float32); az = cv2.GaussianBlur(cv2.morphologyEx(az, cv2.MORPH_CLOSE, np.ones((25, 25))), (0, 0), 2)[..., None]
            if q in ('nora', 'ines', 'abel', 'evan'): k = {'evan': (.34, .32, .3), 'nora': (.34, .33, .33), 'ines': (.5, .42, .38), 'abel': (.3, .36, .42)}[q]; gr = r.mean(2, keepdims=True); r = r * (1 - az) + (gr * .45 + r * .55) * np.array(k) * 1.6 * az; r = np.clip(r, 0, 1)
            cv2.imwrite(f"/tmp/am/{q}_ropa.png", (r * 255).astype(np.uint8)); i.unpack(method="REMOVE") if i.packed_file else None; i.filepath = f"/tmp/am/{q}_ropa.png"; i.reload(); i.name = q + "_ropa"
for q in (list(Q) if quien == "todos" else [quien]):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    d = Q[q]; h = HS.create_human()
    for k, v in d["m"].items(): HOP.set_value(k, v, entity_reference=h)
    TS.reapply_macro_details(h)
    for t, v in d["t"].items():
        p = TS.target_full_path(t)
        if p is None: print("no existe", t); continue
        TS.load_target(h, p, weight=v, name=t)
    if MUERTO or VIVO:
        for t, v in (GESTO[q] if MUERTO else CARA[VIVO]).items():
            p = TS.target_full_path(t)
            if p is None: print("no existe", t); continue
            TS.load_target(h, p, weight=v, name=t)
    HS.set_character_skin(AS.find_asset_absolute_path(d["piel"], asset_subdir="skins"), h, skin_type="GAMEENGINE")
    HS.add_builtin_rig(h, "mixamo")
    for sub, n in (("eyes", "high-poly"), ("eyebrows", d["cejas"]), ("eyelashes", "eyelashes01"), ("teeth", "teeth_base"), ("hair", d["pelo"]), ("clothes", d["ropa"]), ("clothes", d["zap"])):
        p = AS.find_asset_absolute_path(n + ".mhclo", asset_subdir=sub)
        if p is None: print("falta", n); continue
        HS.add_mhclo_asset(p, h, asset_type={"eyes": "Eyes", "eyebrows": "Eyebrows", "eyelashes": "Eyelashes", "teeth": "Teeth", "hair": "Hair", "clothes": "Clothes"}[sub], subdiv_levels=0, material_type="GAMEENGINE")
    pinta(q, h)
    bpy.ops.file.pack_all(); bpy.ops.wm.save_as_mainfile(filepath=os.path.join(sale, q + ("_m" if MUERTO else "_" + VIVO if VIVO else "") + ".blend"))
    for o in bpy.data.objects: print("OB", q, o.name, o.type, [round(x, 2) for x in o.dimensions], len(o.data.polygons) if o.type == "MESH" else "", [m.type for m in o.modifiers])
    for i in bpy.data.images: print("IM", i.name, i.size[:])
