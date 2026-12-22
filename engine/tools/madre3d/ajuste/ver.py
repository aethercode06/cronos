import bpy,sys,math,numpy as np
from mathutils import Vector
bpy.ops.wm.open_mainfile(filepath=sys.argv[1]); out=sys.argv[2]
def plano(n,c,r):
    m=bpy.data.materials.new(n); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=r; return m
if 'TMP' in __import__('os').environ:
    for n,c,r in (('Human.high-poly',(.002,.002,.002),.08),('Human.teeth_base',(.20,.13,.045),.35),('Human.tongue01',(.05,.01,.012),.4)):
        o=bpy.data.objects[n]; o.data.materials.clear(); o.data.materials.append(plano(n,c,r))
    for n in ('Human.eyebrow010','Human.eyelashes01'): bpy.data.objects[n].hide_render=True
for o in bpy.data.objects:
    if o.type=='ARMATURE': o.hide_render=True
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=int(__import__('os').environ.get('MU','20')); sc.cycles.use_denoising=False; sc.view_settings.view_transform='AgX'
try: sc.cycles.use_denoising="SR" not in __import__("os").environ
except Exception: pass
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.02,.024,.03,1); w.node_tree.nodes['Background'].inputs[1].default_value=1
def luz(p,e,s,c,t=(0,0,1.6)):
    l=bpy.data.objects.new('l',bpy.data.lights.new('l','AREA')); l.data.energy=e; l.data.size=s; l.data.color=c; l.location=p; l.rotation_euler=(Vector(t)-l.location).to_track_quat('-Z','Y').to_euler(); sc.collection.objects.link(l)
luz((-.35,-2.2,2.2),55,.5,(1,.95,.88)); luz((1.6,1.2,2.4),14,.8,(.6,.75,1)); luz((-1.8,.6,1.4),10,.8,(.7,.8,1))
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.clip_start=.01
from PIL import Image
W,H=[int(x) for x in __import__('os').environ.get('TAM','480,600').split(',')]; sc.render.resolution_x=W; sc.render.resolution_y=H; ims=[]
for v in sys.argv[3].split(';'):
    n,x,y,z,yaw,pit,dist,lens=v.split(','); c=Vector((float(x),float(y),float(z))); a=math.radians(float(yaw)); b=math.radians(float(pit)); cam.data.lens=float(lens)
    cam.location=c+Vector((math.sin(a)*math.cos(b),-math.cos(a)*math.cos(b),math.sin(b)))*float(dist); cam.rotation_euler=(c-cam.location).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=out+'_x.png'; bpy.ops.render.render(write_still=True); ims.append(Image.open(out+'_x.png').convert('RGB'))
o=Image.new('RGB',(W*len(ims),H))
for i,m in enumerate(ims): o.paste(m,(W*i,0))
o.save(out+'.jpg',quality=92)
