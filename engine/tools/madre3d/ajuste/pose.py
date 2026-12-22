import sys; sys.path.insert(0,'/home/claude/cronos/engine/tools/mueve')
import numpy as np
import bpy, json
from mueve import Personaje
bpy.ops.wm.open_mainfile(filepath=sys.argv[1]); rig=bpy.data.objects['Madre']; p=Personaje(rig); c=p.quieto(3); exec(open(sys.argv[3]).read()); c.escribe('pose') if hasattr(c,'escribe') else p.escribe('pose',c)
bpy.context.scene.frame_set(1)
ge=json.loads(sys.argv[4]) if len(sys.argv)>4 else {}
for k,v in ge.items(): bpy.data.objects['cabeza'].data.shape_keys.key_blocks[k].slider_max=2; bpy.data.objects['cabeza'].data.shape_keys.key_blocks[k].slider_min=-1; bpy.data.objects['cabeza'].data.shape_keys.key_blocks[k].value=v
bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2]); print('POSE OK')
