import bpy,sys,math
from mathutils import Vector
src,out=sys.argv[1:3]; vis=sys.argv[3].split(';'); W,H=(int(x) for x in (sys.argv[4] if len(sys.argv)>4 else '420x760').split('x'))
bpy.ops.wm.open_mainfile(filepath=src); sc=bpy.context.scene
for o in list(bpy.data.objects):
    if o.type in('LIGHT','CAMERA'): bpy.data.objects.remove(o)
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam
for a,e,c in((35,3.2,(1,.95,.9)),(-60,1.6,(.8,.88,1)),(170,1.8,(.8,.88,1))):
    l=bpy.data.objects.new('l',bpy.data.lights.new('l','SUN')); l.data.energy=e; l.data.color=c; l.data.angle=.3; l.rotation_euler=(math.radians(52),0,math.radians(a)); sc.collection.objects.link(l)
w=sc.world or bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.30,.31,.33,1); w.node_tree.nodes['Background'].inputs[1].default_value=.8
sc.render.engine='CYCLES'; sc.cycles.samples=int(sys.argv[5]) if len(sys.argv)>5 else 14; sc.cycles.use_denoising=True; sc.render.resolution_x=W; sc.render.resolution_y=H; sc.view_settings.view_transform='Standard'
im=[]
import numpy as np
for k,v in enumerate(vis):
    g,d,z,f=(float(x) for x in v.split(',')); a=math.radians(g); cam.location=(d*math.sin(a),-d*math.cos(a),z+.0); cam.data.lens_unit='FOV'; cam.data.sensor_fit='VERTICAL'; cam.data.angle=math.radians(f); cam.rotation_euler=(math.radians(90),0,a)
    sc.render.filepath=f'/tmp/dg/_v{k}.png'; bpy.ops.render.render(write_still=True)
import cv2
cv2.imwrite(out,np.hstack([cv2.imread(f'/tmp/dg/_v{k}.png') for k in range(len(vis))]),[1,90]); print('VER OK')
