import bpy,numpy as np,sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=np.load('/tmp/mm/arkit.npz'); B=np.load('/tmp/mm/base.npz')
E0=dict(jawOpen=.32,mouthSmileLeft=.9,mouthSmileRight=.9,mouthStretchLeft=.2,mouthStretchRight=.2,mouthUpperUpLeft=.7,mouthUpperUpRight=.7,mouthLowerDownLeft=.7,mouthLowerDownRight=.7,eyeWideLeft=.5,eyeWideRight=.5)
bpy.ops.wm.open_mainfile(filepath='/tmp/mm/b1.blend')
for o in bpy.data.objects:
    if o.type!='MESH': continue
    n=o.name.replace('Human.','').replace('Human','cuerpo'); kb=o.data.shape_keys.key_blocks if o.data.shape_keys else None; b=np.array([v.co for v in (kb[0].data if kb else o.data.vertices)]); V=b.copy()
    if kb:
        for k in kb[1:]: V+=k.value*(np.array([v.co for v in k.data])-b)
        o.shape_key_clear()
    for e,w in E0.items():
        if f'{n}|{e}' in A: V+=w*A[f'{n}|{e}']
    o.data.vertices.foreach_set('co',V.astype(np.float32).ravel()); o.data.update()
    if n=='cuerpo': VC=V
sc=bpy.context.scene; sc.render.engine='BLENDER_WORKBENCH'; sc.display.shading.color_type='TEXTURE'; sc.display.shading.light='STUDIO'
for a in bpy.data.objects:
    if a.type=='ARMATURE': a.hide_render=True
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'; cam.data.ortho_scale=.32; z0=1.70; cam.location=(0,-3,z0); cam.rotation_euler=(np.pi/2,0,0)
sc.render.resolution_x=sc.render.resolution_y=1024; sc.render.filepath='/tmp/mm/ini.png'; bpy.ops.render.render(write_still=True); np.save('/tmp/mm/ini_V.npy',VC)
