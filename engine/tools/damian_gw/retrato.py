import bpy,sys,math,numpy as np
from mathutils import Matrix,Vector
sys.path.insert(0,'/home/claude/cronos/engine/tools/damian_gw'); from comun import *
bpy.ops.wm.open_mainfile(filepath='/tmp/dg/_c.blend'); sc=bpy.context.scene; r=rig_()
for s,g in (('Left',1),('Right',-1)):
    for b,a in (('ForeArm',18),('Hand',34)):
        pb=r.pose.bones['mixamorig:'+s+b]; bpy.context.view_layer.update(); t=pb.head.copy(); e=(pb.tail-pb.head).normalized(); pb.matrix=Matrix.Translation(t)@Matrix.Rotation(math.radians(a*g),4,e)@Matrix.Translation(-t)@pb.matrix
for o in list(bpy.data.objects):
    if o.type in('LIGHT','CAMERA'): bpy.data.objects.remove(o)
def luz(p,h,e,c,s): l=bpy.data.objects.new('l',bpy.data.lights.new('l','AREA')); l.data.energy=e; l.data.color=c; l.data.size=s; l.location=p; l.rotation_euler=(Vector(h)-Vector(p)).to_track_quat('-Z','Y').to_euler(); sc.collection.objects.link(l)
W=sc.world or bpy.data.worlds.new('w'); sc.world=W; W.use_nodes=True; W.node_tree.nodes['Background'].inputs[0].default_value=(.05,.055,.06,1)
m=bpy.data.materials.new('s'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.045,.04,.035,1); m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.95
bpy.ops.mesh.primitive_plane_add(size=20); bpy.context.object.data.materials.append(m)
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.sensor_fit='VERTICAL'; cam.data.lens_unit='FOV'
sc.render.engine='CYCLES'; sc.cycles.samples=40; sc.cycles.use_denoising=True; sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - Medium High Contrast'; sc.view_settings.exposure=.5
def foto(n,g,d,z,f,w,h,tz):
    a=math.radians(g)
    for o in [o for o in bpy.data.objects if o.type=='LIGHT']: bpy.data.objects.remove(o)
    R=lambda x,y,z_: (x*math.cos(a)+y*math.sin(-a), x*math.sin(a)+y*math.cos(a), z_)
    luz(R(1.6,-2.6,2.9),(0,0,1.3),120,(1,.93,.84),.9); luz(R(-2.4,-1.4,1.8),(0,0,1.1),26,(.75,.85,1),1.4); luz(R(-1.2,2.2,2.7),(0,0,1.4),110,(.75,.86,1),.8)
    cam.location=R(0,-d,z); cam.rotation_euler=(Vector((0,0,tz))-cam.location).to_track_quat('-Z','Y').to_euler(); cam.data.angle=math.radians(f); sc.render.resolution_x=w; sc.render.resolution_y=h; sc.render.filepath=f'/tmp/dg/ret_{n}.png'; bpy.ops.render.render(write_still=True)
foto('frente',0,5.2,1.25,23,756,1344,.99); foto('cara',14,1.7,1.72,20,900,900,1.70); foto('espalda',150,5.2,1.35,23,560,1000,.99); foto('lado',50,5.2,1.35,23,560,1000,.99)
print('RET OK')
