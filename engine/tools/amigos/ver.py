"""python3 ver.py salida.png az,alto,dist,mira_z[;…] archivo.blend [archivo…]  (fotos rápidas con Cycles)"""
import bpy, sys, math, os
from mathutils import Vector
out, vistas = sys.argv[1:3]; arch = sys.argv[3:]
k = 0; W = int(os.environ.get("W", 340)); H = int(os.environ.get("H", 560)); S = int(os.environ.get("S", 12))
from PIL import Image
fotos = []
for a in arch:
    bpy.ops.wm.open_mainfile(filepath=a); s = bpy.context.scene
    for o in list(bpy.data.objects):
        if o.type in ("LIGHT", "CAMERA"): bpy.data.objects.remove(o)
    c = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", c); s.collection.objects.link(co); s.camera = co; c.lens = 50
    for p, e, sz in (((-2.2, -3, 3), 160, 1.5), ((2.6, -1.4, 1.6), 50, 2), ((0, 3, 2.6), 90, 1.5)):
        l = bpy.data.lights.new("l", "AREA"); l.energy = e; l.size = sz; lo = bpy.data.objects.new("l", l); s.collection.objects.link(lo); lo.location = p; lo.rotation_euler = (Vector((0, 0, 1)) - Vector(p)).to_track_quat("-Z", "Y").to_euler()
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.05, .05, .055, 1)
    s.render.engine = "CYCLES"; s.cycles.samples = S; s.cycles.use_denoising = False; s.cycles.max_bounces = 3; s.render.resolution_x = W; s.render.resolution_y = H; s.view_settings.view_transform = "Standard"
    for v in vistas.split(";"):
        az, al, d, mz = [float(x) for x in v.split(",")[:4]]; r = math.radians(az)
        co.location = (math.sin(r) * d, -math.cos(r) * d, al); co.rotation_euler = (Vector((0, 0, mz)) - co.location).to_track_quat("-Z", "Y").to_euler()
        s.render.filepath = f"/tmp/am/_f{k}.png"; bpy.ops.render.render(write_still=True); fotos.append(s.render.filepath); k += 1
nv = len(vistas.split(";")); n = len(fotos); cols = min(n, max(4, nv)); fil = (n + cols - 1) // cols
im = Image.new("RGB", (W * cols, H * fil))
for i, f in enumerate(fotos): im.paste(Image.open(f).convert("RGB"), ((i % cols) * W, (i // cols) * H))
im.save(out, quality=88)
