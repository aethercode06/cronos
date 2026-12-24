"""El cuerpo de cada amigo donde lo dejaron: postura, sangre, piel sin vida; una sola malla por material, sin huesos.
python3 muerte.py <quien> <carpeta con *_m.blend> <salida.glb> [ver]"""
import bpy, sys, os, math, ctypes, subprocess, numpy as np, cv2
from mathutils import Vector, Matrix
q, carp, sale = sys.argv[1:4]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import piel as PI
bpy.ops.wm.open_mainfile(filepath=f"{carp}/{q}_m.blend"); S = bpy.context.scene
rig = bpy.data.objects["Human.rig"]; bpy.context.view_layer.objects.active = rig
for b in rig.pose.bones: b.rotation_mode = "QUATERNION"
P = lambda n: rig.pose.bones["mixamorig:" + n]
up = bpy.context.view_layer.update
def gira(n, eje, g):
    b = P(n); m = b.matrix.copy(); h = m.translation.copy(); R = Matrix.Rotation(math.radians(g), 4, Vector(eje)); b.matrix = Matrix.Translation(h) @ R @ Matrix.Translation(-h) @ m; up()
def dirige(n, d, peso=1.0):
    """el hueso apunta hacia d (mundo del esqueleto)"""
    b = P(n); a = (b.tail - b.head).normalized(); r = a.rotation_difference(Vector(d).normalized()); eje, an = r.to_axis_angle(); gira(n, eje, math.degrees(an) * peso)
def ik(lado, sup, inf, fin, meta, polo):
    a, b, c = P(lado + sup), P(lado + inf), P(lado + fin); A = a.head.copy(); L1 = (b.head - a.head).length; L2 = (c.head - b.head).length
    d = Vector(meta) - A; D = min(d.length, (L1 + L2) * .995); u = d.normalized(); x = (L1 * L1 - L2 * L2 + D * D) / (2 * D); h = math.sqrt(max(0, L1 * L1 - x * x))
    p = Vector(polo) - A; p = (p - u * p.dot(u)).normalized(); codo = A + u * x + p * h
    dirige(lado + sup, codo - A); dirige(lado + inf, A + u * D - P(lado + inf).head)
def palma(l):
    w = P(l + "Hand").head; i = P(l + "HandIndex1").head; m = P(l + "HandPinky1").head; n = (i - w).cross(m - w).normalized(); return n if l == "Left" else -n
sg = None
def cierra(l, g, pul=18, var=(1, 1.1, 1.2, 1.3)):
    n0 = palma(l)
    for f, v in zip(("Index", "Middle", "Ring", "Pinky"), var):
        for k in (1, 2, 3):
            b = P(f"{l}Hand{f}{k}"); d = (b.tail - b.head).normalized(); e = d.cross(PN[l](n0)).normalized(); gira(f"{l}Hand{f}{k}", e, g * v * (1 if k < 3 else .7))
    for k in (2, 3):
        b = P(f"{l}HandThumb{k}"); d = (b.tail - b.head).normalized(); t = P(l + "HandMiddle1").head - b.head; e = d.cross(t.normalized()).normalized(); gira(f"{l}HandThumb{k}", e, pul)
# en reposo (brazos en A) la palma mira hacia abajo y un poco adelante: con eso se sabe el signo
PN = {}
for l in ("Left", "Right"):
    s = 1 if palma(l).z < 0 else -1; PN[l] = (lambda s: (lambda n: n * s))(s)
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
HER = []      # heridas: centro, radio, largo del goteo, ancho
giro = Matrix.Identity(4); origen = Vector((0, 0, 0)); piso = None
if q == "tomas":
    gira("Spine", X, 7); gira("Spine1", X, 6); gira("Neck", X, 24); gira("Head", X, 26); gira("Head", Y, 11); gira("Head", Z, 9)
    for l, s in (("Left", 1), ("Right", -1)):
        gira(l + "Shoulder", Y, -13 * s); dirige(l + "Arm", (.13 * s, -.12, -1)); dirige(l + "ForeArm", (.04 * s, -.24 if s > 0 else -.17, -1)); dirige(l + "Hand", (.0, -.1, -1)); cierra(l, 17)
    dirige("LeftUpLeg", (.08, -.14, -1)); dirige("LeftLeg", (.05, .17, -1)); dirige("RightUpLeg", (-.05, -.02, -1)); dirige("RightLeg", (-.06, .1, -1))
    gira("LeftFoot", X, 44); gira("RightFoot", X, 38); gira("LeftFoot", Z, -8); gira("RightFoot", Z, 14)
    sp = P("Spine2"); origen = Vector((0, .125, sp.tail.z - .05))        # el gancho, entre los omóplatos
    HER = [((.02, -.13, sp.head.z + .06), .085, .85, .11), ((-.09, -.12, sp.head.z - .12), .05, .7, .06), ((.0, .12, sp.tail.z - .06), .07, .9, .1), ((.05, -.12, P("Neck").head.z + .02), .05, .55, .07), ((.02, -.2, P("Head").head.z + .04), .03, .3, .04), ((P("LeftForeArm").head.x, P("LeftForeArm").head.y, P("LeftForeArm").head.z - .05), .05, .45, .05)]
    HER += [((.12, -.08, sp.tail.z), .08, .5, .1), ((-.13, -.08, sp.tail.z - .02), .07, .55, .1), ((P('RightForeArm').head.x, P('RightForeArm').head.y - .02, P('RightForeArm').head.z + .1), .06, .5, .07), ((-.09, -.1, P('RightUpLeg').head.z - .1), .07, .7, .1), ((.1, -.12, P('LeftUpLeg').head.z - .16), .05, .6, .08)]
    BANO = .8
elif q == "nora":
    c = P("Hips"); b = c.matrix.copy(); b.translation = Vector((0, 0, .115)); c.matrix = b; up()
    gira("Hips", X, -24); gira("Spine1", X, 8); gira("Spine2", X, 6); gira("Neck", X, 14); gira("Neck", Y, 14); gira("Head", X, 14); gira("Head", Y, 18); gira("Head", Z, -14)
    dirige("LeftUpLeg", (.16, -1, .05)); dirige("LeftLeg", (.1, -1, -.12)); dirige("RightUpLeg", (-.32, -.9, .5)); dirige("RightLeg", (-.2, -.42, -.98))
    dirige("RightFoot", (-.25, -1, -.38)); gira("LeftFoot", Z, 24)
    ik("Left", "Arm", "ForeArm", "Hand", (.44, -.17, .05), (.6, .5, .4)); ik("Right", "Arm", "ForeArm", "Hand", (-.13, -.33, .3), (-.8, .1, .3))
    dirige("LeftHand", (.35, -1, -.05)); dirige("RightHand", (.5, -.8, -.25)); gira("LeftHand", tuple((P("LeftHand").tail - P("LeftHand").head).normalized()), 150); cierra("Left", 20); cierra("Right", 14)
    f = P("LeftFoot").head; HER = [((f.x, f.y + .06, f.z + .06), .085, .25, .09), ((f.x + .02, f.y + .13, f.z + .05), .06, .2, .07), ((P("LeftLeg").head.x, P("LeftLeg").head.y - .1, .1), .05, .12, .08), ((P("RightHand").head.x, P("RightHand").head.y - .07, P("RightHand").head.z), .05, .1, .06)]
    piso = 0.; BANO = .12
elif q == "abel":
    c = P("Hips"); b = c.matrix.copy(); b.translation = Vector((0, 0, .125)); c.matrix = b; up()
    gira("Hips", X, -20); gira("Spine", X, 6); gira("Spine1", X, 9); gira("Spine2", X, 8); gira("Neck", X, 18); gira("Head", X, 16); gira("Head", Y, -14); gira("Head", Z, 10)
    dirige("LeftUpLeg", (.22, -.78, .56)); dirige("LeftLeg", (.02, -.45, -.95)); dirige("RightUpLeg", (-.34, -.95, .2)); dirige("RightLeg", (.12, -.85, -.42)); dirige("LeftFoot", (.08, -1, -.42)); dirige("RightFoot", (-.35, -.9, .1))
    ik("Left", "Arm", "ForeArm", "Hand", (.12, -.36, .30), (.8, .2, .1)); ik("Right", "Arm", "ForeArm", "Hand", (-.13, -.35, .29), (-.8, .2, .1))
    dirige("LeftHand", (-.45, -.85, -.1)); dirige("RightHand", (.45, -.85, -.1)); cierra("Left", 26); cierra("Right", 28)
    n = P("Neck").head; HER = [((.09, n.y - .02, n.z + .02), .07, .55, .09), ((.03, n.y - .1, n.z - .06), .1, .5, .13), ((.13, n.y - .02, n.z - .1), .06, .4, .07)]
    piso = 0.; BANO = .3
elif q == "ines":
    gira("Head", Z, 26); gira("Neck", Z, 10); gira("Neck", X, -6); gira("Head", X, -8); gira("Spine2", X, -3)
    for l, s in (("Left", 1), ("Right", -1)):
        dirige(l + "Arm", (.55 * s, .06, -1) if s > 0 else (-.95, .06, -.35)); dirige(l + "ForeArm", (.4, .05, -1) if s > 0 else (-.6, .04, .75)); dirige(l + "Hand", (.2 * s, .02, -1) if s > 0 else (-.1, .02, 1))
        h = P(l + "Hand"); e = (h.tail - h.head).normalized()
        for k in range(24):      # la palma hacia arriba (delante, -Y)
            if PN[l](palma(l)).y < -.9: break
            gira(l + "Hand", tuple(e), 15)
        cierra(l, 21)
    dirige("LeftUpLeg", (.1, -.05, -1)); dirige("LeftLeg", (.07, .05, -1)); dirige("RightUpLeg", (-.28, -.16, -1)); dirige("RightLeg", (.16, .13, -1)); gira("LeftFoot", X, 32); gira("RightFoot", X, 28); gira("LeftFoot", Z, 28); gira("RightFoot", Z, -34)
    giro = Matrix.Rotation(math.radians(-90), 4, "X"); origen = Vector((0, .12, .95)); BANO = 0.
if q == "ines":        # perdió el zapato izquierdo cuando la arrastraron: ese pie, descalzo (el zapato suelto, en zapato.py)
    hu = bpy.data.objects["Human"]; g = hu.vertex_groups["Delete.shoes05"]; g.remove([v.index for v in hu.data.vertices if v.co.x > 0])
    za = bpy.data.objects["Human.shoes05"]; me_ = za.data; import bmesh; bm_ = bmesh.new(); bm_.from_mesh(me_); bmesh.ops.delete(bm_, geom=[v for v in bm_.verts if v.co.x > 0], context="VERTS"); bm_.to_mesh(me_); bm_.free()
# dónde están las cosas del cuerpo (para la piel): los nudillos, las puntas de los dedos, la cabeza
up(); _rh = (P("Head").matrix @ P("Head").bone.matrix_local.inverted()).to_3x3()      # cómo ha girado la cabeza desde el reposo
PTS = {"nudillos": [P(l + "Hand" + f + k).head.copy() for l in ("Left", "Right") for f in ("Index", "Middle", "Ring", "Pinky") for k in "12"], "puntas": [P(l + "Hand" + f + "3").tail.copy() for l in ("Left", "Right") for f in ("Index", "Middle", "Ring", "Pinky", "Thumb")], "manos": [P(l + "Hand").tail.copy() for l in ("Left", "Right")], "brazos": [P(l + "ForeArm").tail.copy() for l in ("Left", "Right")]}
# ------------------------------------------------------------------------------------------------- mallas quietas
dg = bpy.context.evaluated_depsgraph_get(); objs = []
for o in list(bpy.data.objects):
    if o.type != "MESH": continue
    if "teeth" in o.name and q in ("nora",): continue
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg); n = bpy.data.objects.new(o.name + "_q", me); me.transform(o.matrix_world)
    for m in o.material_slots:
        if m.material and m.material.name not in [x.name for x in me.materials if x]: me.materials.append(m.material)
    objs.append((o.name, n))
nuevos = {n.name for _, n in objs}
for o in list(bpy.data.objects):
    if o.name not in nuevos: bpy.data.objects.remove(o)
for nom, n in objs: S.collection.objects.link(n)
def V(n): a = np.empty(len(n.data.vertices) * 3, np.float32); n.data.vertices.foreach_get("co", a); return a.reshape(-1, 3)
def pon(n, a): n.data.vertices.foreach_set("co", a.astype(np.float32).ravel()); n.data.update()
M = giro @ Matrix.Translation(-origen)
for nom, n in objs: n.data.transform(M); n.data.update()
HER = [(np.array(M @ Vector(c)), r, L, w) for c, r, L, w in HER]
def cen_(sub):
    for nom, n in objs:
        if sub in nom: return V(n)
MU = lambda c: np.array(M @ Vector(c)); PTS = {k: [MU(c) for c in v] for k, v in PTS.items()}
_e = cen_("high-poly"); _m = _e[:, 0] > np.median(_e[:, 0]) if q != "ines" else None
if _m is None or min(_m.sum(), (~_m).sum()) < 100: _u = np.linalg.svd(_e - _e.mean(0), full_matrices=False)[2][0]; _m = (_e - _e.mean(0)) @ _u > 0
PTS["ojos"] = [_e[_m].mean(0), _e[~_m].mean(0)]; _d = cen_("teeth"); _cab = V([n for nom, n in objs if nom == "Human"][0]); _c = (PTS["ojos"][0] + PTS["ojos"][1]) / 2; _hc = _cab[np.linalg.norm(_cab - _c, axis=1) < .16].mean(0)
if _d is None: _d = _c[None] + (_hc - _c)[None] * .9
_g = (M.to_3x3() @ _rh); _ar, _ad = PI.N_(np.array(_g @ Vector((0, 0, 1)))), PI.N_(np.array(_g @ Vector((0, -1, 0)))); _la = PI.N_(np.cross(_ar, _ad))
_r = _cab - _c; _k = (np.abs(_r @ _la) < .02) & (_r @ _ar < -.012) & (_r @ _ar > -.055) & (np.linalg.norm(_r, axis=1) < .09); _n = _cab[_k][np.argmax(_r[_k] @ _ad)]; _bo = _c - _ar * .066 + _ad * .012
PTS.update(nariz=_n, boca=_bo, ade=_ad); print("CARA", q, "ojos", np.round(_c, 3), "nariz", np.round([(_n - _c) @ _la, (_n - _c) @ _ar, (_n - _c) @ _ad], 3), "arriba", np.round(_ar, 2), "adelante", np.round(_ad, 2))
PTS["mano_k"] = lambda p: np.maximum.reduce([np.clip(1.5 - np.linalg.norm(p - m, axis=1) / .10, 0, 1) for m in PTS["manos"] + PTS["brazos"]])
PTS["golpes"] = [_c + _la * .045 - _ar * .02 + _ad * .0, _c - _la * .055 + _ar * .045 - _ad * .01, _c + _la * .02 + _ar * .055, PTS["brazos"][0], PTS["manos"][1]]
_z = _cab[:, 2]; PTS["bajo"] = (lambda p, no: np.clip((-.35 - p[:, 2]) / .5, 0, 1) * .9 + .1) if q == "tomas" else (lambda p, no: np.clip((.16 - p[:, 2]) / .16, 0, 1) * .55 + np.clip(-no[:, 2], 0, 1) * .55)
from scipy import ndimage as nd
rng = np.random.default_rng(5); G = nd.gaussian_filter(rng.random((48, 48, 48)), .9, mode="wrap"); G = (G - G.min()) / (G.max() - G.min())
def ruido(p, f): return nd.map_coordinates(G, (p * f).T % 48, order=1, mode="grid-wrap")
if q == "ines":        # el pelo, suelto por el suelo: lo que quedaría debajo sale hacia los lados y hacia atrás
    for nom, n in objs:
        if "long01" in nom:
            a = V(n); cab = a[a[:, 2] > np.percentile(a[:, 2], 80)].mean(0); hondo = np.clip(.035 - a[:, 2], 0, None); lejos = np.clip(cab[1] - a[:, 1], 0, None)   # -Y es hacia los pies
            bajo = np.clip((.09 - a[:, 2]) / .07, 0, 1); lado = np.sign(a[:, 0] - cab[0] + 1e-4)
            ang = lejos * 2.6; a[:, 0] += lado * bajo * (lejos * .75 + .03); a[:, 1] += bajo * lejos * .8; a[:, 2] = np.where(a[:, 2] < .03, .008 + .022 * ruido(a, 60), a[:, 2]); pon(n, a)
if piso is not None:   # nada bajo el suelo: lo que se apoya se aplasta
    for nom, n in objs: a = V(n); a[:, 2] = np.where(a[:, 2] < .012, .012 + (a[:, 2] - .012) * .08, a[:, 2]); pon(n, a)
# ------------------------------------------------------------------------------------------------- texturas
so = "/tmp/am/raster.so"
if not os.path.exists(so): subprocess.check_call(["gcc", "-O3", "-march=native", "-shared", "-fPIC", "-o", so, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../evan_manos/raster.c"), "-lm"])
R = ctypes.CDLL(so); fp = np.ctypeslib.ndpointer(np.float32, flags="C"); R.raster.argtypes = [ctypes.c_int, fp, fp, ctypes.c_int, ctypes.c_int, ctypes.c_int, fp, np.ctypeslib.ndpointer(np.uint8, flags="C")]
def horno(n, T):
    me = n.data; me.calc_loop_triangles(); nt = len(me.loop_triangles); tl = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("loops", tl); tv = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("vertices", tv)
    uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)[tl] * T; no = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("normal", no); no = no.reshape(-1, 3)
    a = np.concatenate([V(n)[tv], no[tv]], 1).astype(np.float32); r = np.zeros((T, T, 6), np.float32); m = np.zeros((T, T), np.uint8); R.raster(nt, np.ascontiguousarray(uv.astype(np.float32)), np.ascontiguousarray(a), 6, T, T, r, m); return r, m
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def sangre(p, no):
    k = np.zeros(len(p), np.float32)
    if not HER: return k
    n1 = ruido(p, 42); n2 = ruido(p, 150); n3 = ruido(p, 16)
    for c, r, L, w in HER:
        d = np.linalg.norm(p - c, axis=1) / r; mano = ss(1.25, .8, d + (n1 - .5) * 1.3 + (n2 - .5) * .35)
        dy = c[2] - p[:, 2]; lat = np.hypot(p[:, 0] - c[0], p[:, 1] - c[1]); col = np.stack([p[:, 0], p[:, 1], np.full(len(p), c[2])], 1); cn = ruido(col, 70); largo = L * np.clip((cn - .32) * 2.4, 0, 1) ** 1.2
        gota = ss(0, .02, dy) * ss(0, -.03, dy - largo) * ss(w * 1.35, w * .9, lat + (n3 - .5) * .06) * ss(.36, .5, cn + (n1 - .5) * .12)
        sal = ss(.80, .86, n2) * ss(4.2, 1.2, d) * .9
        k = np.maximum(k, np.maximum(np.maximum(mano, gota), sal))
    if BANO: k = np.maximum(k, ss(1 - BANO * .55, 1 - BANO * .55 + .05, n3 * .5 + n1 * .32 + n2 * .18))
    return np.clip(k, 0, 1)
def cargar(m, sub):
    for nd_ in m.node_tree.nodes:
        if nd_.type == "TEX_IMAGE" and nd_.image and sub in ("dif" if "normal" not in nd_.image.name.lower() else "nor"):
            i = nd_.image; a = np.empty(i.size[0] * i.size[1] * 4, np.float32); i.pixels.foreach_get(a); return a.reshape(i.size[1], i.size[0], 4)
    return None
TAM = {"Human_q": 1024, "ropa": 1024}
out = os.path.dirname(os.path.abspath(sale)); os.makedirs(out, exist_ok=True)
for nom, n in objs:
    if not n.data.materials: continue
    m = n.data.materials[0]; piel = nom == "Human"; pelo = any(k in nom for k in ("short", "long", "ponytail", "eyebrow", "eyelash")); ropa = "suit" in nom; ojo = "poly" in nom
    a = cargar(m, "dif")
    if a is None: print("sin textura", nom); continue
    T = 2048 if piel else 1024 if ropa else 512 if ("shoes" in nom or ("short" in nom or "long" in nom or "ponytail" in nom)) else 256
    a = cv2.resize(a, (T, T), interpolation=cv2.INTER_AREA); f = a[..., :3].copy(); al = a[..., 3]
    pos, dentro = horno(n, T); ii = dentro > 0; p = pos[ii][:, :3]; no = pos[ii][:, 3:]; k = np.zeros((T, T), np.float32); rg = np.full((T, T), .62 if piel else .9 if ropa else .7, np.float32)
    Hr = None
    if piel:
        c_, Hr, zo = PI.color(f, pos, ii, PTS, {"cuanto": {"tomas": .95, "nora": .5, "abel": .45, "ines": .4}[q], "frio": {"tomas": .75, "nora": .6, "abel": .55, "ines": .7}[q]}, {"tomas": 3, "nora": 4, "abel": 5, "ines": 6}[q], q in ("tomas", "abel")); f[ii] = c_
        rg[ii] = np.clip(.50 + .16 * (ruido(p, 70) - .5) + .12 * zo["mu"] - .13 * np.clip(zo["frente"], 0, 1) - .10 * zo["lab"] + .06 * ruido(p, 300), .28, .75)
        if q == "ines":            # por donde la tocó: venas negras en el cuello y la cara
            c = np.array(M @ Vector((0.03, -.07, 1.46 - .0))); d = np.linalg.norm(p - c, axis=1); v = 1 - np.abs(ruido(p + (ruido(p, 200)[:, None] - .5) * .01, 105) - .5) * 2; ve = ss(.945, 1.0, v) * ss(.17, .06, d) * .7; f[ii] = f[ii] * (1 - .86 * ve[:, None]) + np.array([.03, .025, .035]) * .86 * ve[:, None]
    if pelo: f = f * .62
    if ojo: f = f * np.array([.72, .72, .74]) + np.array([.05, .05, .055]); rg[:] = .25
    if not ojo and "teeth" not in nom:
        k[ii] = sangre(p, no) * (.75 if pelo else 1)
        # mugre de suelo
        mu = np.zeros((T, T), np.float32); mu[ii] = ss(.5, .8, ruido(p, 12)) * (.35 if ropa else .2); f = f * (1 - mu[..., None] * .6)
    kk = k[..., None]; hon = np.zeros((T, T), np.float32); hon[ii] = ruido(p, 60); sg_ = np.array([.13, .009, .008]) * (.55 + .8 * hon[..., None]); f = f * (1 - kk * .93) + sg_ * kk * .93; rg = rg * (1 - k) + ((.36 + .3 * hon) if not ropa else (.60 + .30 * hon)) * k
    # rellenar por fuera de las islas
    fuera = ~ii; fi = cv2.GaussianBlur(np.where(ii[..., None], f, 0).astype(np.float32), (0, 0), 4); pe = cv2.GaussianBlur(ii.astype(np.float32), (0, 0), 4)[..., None]; f = np.where(fuera[..., None] & (pe > .01), fi / np.maximum(pe, .01), f)
    lin = lambda c: np.clip(c, 0, 1)
    b = f"{out}/_{q}_{m.name.replace('.', '_')}"; im = (lin(f[::-1, :, ::-1]) * 255).astype(np.uint8)
    cv2.imwrite(b + "_c.png", np.dstack([im, (np.clip(al[::-1], 0, 1) * 255).astype(np.uint8)]) if (pelo or ojo) else im); cv2.imwrite(b + "_r.png", np.dstack([np.zeros((T, T), np.uint8), (rg[::-1] * 255).astype(np.uint8), np.full((T, T), 255, np.uint8)]))
    if Hr is not None:
        Hr[ii] += k[ii] * (.00012 + .00025 * ruido(p, 240)); nn = PI.normal(Hr, pos, ii); cv2.imwrite(b + "_n.jpg", ((nn[::-1, :, ::-1] * .5 + .5) * 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 93])
    no_ = cargar(m, "nor"); mt = bpy.data.materials.new(f"{q}_{nom.replace('Human.', '').replace('Human', 'piel')}"); mt.use_nodes = True; N = mt.node_tree; B = N.nodes["Principled BSDF"]
    t = N.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(b + "_c.png"); N.links.new(t.outputs[0], B.inputs["Base Color"])
    if pelo or ojo:
        r_ = N.nodes.new("ShaderNodeMath"); r_.operation = "GREATER_THAN"; r_.inputs[1].default_value = .4; N.links.new(t.outputs[1], r_.inputs[0]); N.links.new(r_.outputs[0], B.inputs["Alpha"]); mt.surface_render_method = "DITHERED"
    tr = N.nodes.new("ShaderNodeTexImage"); tr.image = bpy.data.images.load(b + "_r.png"); tr.image.colorspace_settings.name = "Non-Color"; sp = N.nodes.new("ShaderNodeSeparateColor"); N.links.new(tr.outputs[0], sp.inputs[0]); N.links.new(sp.outputs[1], B.inputs["Roughness"])
    if no_ is not None and (ropa or "shoes" in nom):
        no_ = cv2.resize(no_, (T, T), interpolation=cv2.INTER_AREA); cv2.imwrite(b + "_n.jpg", (np.clip(no_[::-1, :, 2::-1], 0, 1) * 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92]); tn = N.nodes.new("ShaderNodeTexImage"); tn.image = bpy.data.images.load(b + "_n.jpg"); tn.image.colorspace_settings.name = "Non-Color"; nm = N.nodes.new("ShaderNodeNormalMap"); N.links.new(tn.outputs[0], nm.inputs[1]); N.links.new(nm.outputs[0], B.inputs["Normal"])
    if Hr is not None:
        tn = N.nodes.new("ShaderNodeTexImage"); tn.image = bpy.data.images.load(b + "_n.jpg"); tn.image.colorspace_settings.name = "Non-Color"; nm = N.nodes.new("ShaderNodeNormalMap"); N.links.new(tn.outputs[0], nm.inputs[1]); N.links.new(nm.outputs[0], B.inputs["Normal"])
    n.data.materials.clear(); n.data.materials.append(mt)
    for pl in n.data.polygons: pl.material_index = 0
    if "teeth" in nom or ojo:
        dm = n.modifiers.new("d", "DECIMATE"); dm.ratio = .25 if "teeth" in nom else .5
    for pl in n.data.polygons: pl.use_smooth = True
for nom, n in objs: n.name = n.data.name = q + "_" + nom.replace("Human.", "").replace("Human", "piel")
bpy.ops.wm.save_as_mainfile(filepath=f"{carp}/{q}_f.blend")
bpy.ops.export_scene.gltf(filepath=sale, export_format="GLB", export_apply=True, export_image_format="WEBP", export_image_quality=88, export_animations=False, export_yup=True)
print("SALE", q, os.path.getsize(sale) // 1024, "KB", sum(len(n.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh().polygons) for _, n in objs))
