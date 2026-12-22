"""Hoja de fotogramas de una acción: python3 vista.py <blend> <salida.jpg> "acción[:a:b][@giro]" … (n=12 fotogramas por fila)"""
import bpy, sys, math, os
from mathutils import Vector
from PIL import Image, ImageDraw
f, out = sys.argv[1:3]; bpy.ops.wm.open_mainfile(filepath=f)
sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading; sh.color_type = os.environ.get('COLOR', 'TEXTURE'); sh.light = 'STUDIO'; sh.show_cavity = True; sh.studiolight_intensity = 1 if hasattr(sh, 'studiolight_intensity') else 0
sc.view_settings.exposure = float(os.environ.get('EXPO', '1.6')); sc.world = sc.world or bpy.data.worlds.new('w')
n = int(os.environ.get('NF', '10')); W, H = [int(v) for v in os.environ.get('TAM', '230,330').split(',')]
sc.render.resolution_x = W; sc.render.resolution_y = H
rig = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]; rig.hide_render = True
bpy.ops.mesh.primitive_plane_add(size=6); pl = bpy.context.object; pl.color = (.25, .25, .28, 1); pl.hide_render = 'SUELO' not in os.environ
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = 'ORTHO'; cam.data.clip_start = .02
filas = []
for q in sys.argv[3:]:
    q, giro = (q.split('@')+['35'])[:2]; giro, zoom, cz = (giro.split(',')+['2.15', '.95'][len(giro.split(','))-1:])[:3] if ',' in giro else (giro, '2.15', '.95')
    a = q.split(':'); ac = bpy.data.actions[a[0]]; rig.animation_data_create(); rig.animation_data.action = ac
    if hasattr(rig.animation_data, 'action_slot') and ac.slots: rig.animation_data.action_slot = ac.slots[0]
    f0, f1 = ac.frame_range; f0, f1 = (int(a[1]), int(a[2])) if len(a) > 2 else (f0, f1); fila = Image.new('RGB', (W*n, H))
    y = math.radians(float(giro)); cam.data.ortho_scale = float(zoom)
    for i in range(n):
        t = round(f0+(f1-f0)*i/(n-1)); sc.frame_set(t); hp = rig.matrix_world@rig.pose.bones['mixamorig:Hips'].head
        c = Vector((hp.x, hp.y, float(cz))); cam.location = c+Vector((math.sin(y)*4, -math.cos(y)*4, .5)); cam.rotation_euler = (c-cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = '/tmp/rig/_v.png'; bpy.ops.render.render(write_still=True); im = Image.open('/tmp/rig/_v.png').convert('RGB'); ImageDraw.Draw(im).text((4, H-14), str(t), fill=(160, 160, 160)); fila.paste(im, (W*i, 0))
    ImageDraw.Draw(fila).text((4, 4), f'{q} {ac.frame_range[1]:.0f}', fill=(90, 255, 130)); filas.append(fila)
o = Image.new('RGB', (W*n, H*len(filas)))
for i, x in enumerate(filas): o.paste(x, (0, H*i))
o.save(out, quality=88)
