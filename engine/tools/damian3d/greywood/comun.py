import bpy,math,sys
from mathutils import Vector,Matrix
def escena(res=(900,700),mu=20,fondo=(.42,.45,.5)):
    sc=bpy.context.scene; w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(*fondo,1); w.node_tree.nodes['Background'].inputs[1].default_value=.7
    sc.render.engine='CYCLES'; sc.cycles.samples=mu; sc.cycles.use_denoising=True; sc.render.resolution_x,sc.render.resolution_y=res; return sc
def luz(p,c,e,s,col=(1,1,1)):
    l=bpy.data.lights.new('l','AREA'); l.energy=e; l.size=s; l.color=col; o=bpy.data.objects.new('l',l); bpy.context.scene.collection.objects.link(o); o.location=p; o.rotation_euler=(Vector(c)-Vector(p)).to_track_quat('-Z','Y').to_euler(); return o
_c=[None]
def foto(f,pos,mira,lens=50,res=None):
    sc=bpy.context.scene
    if not _c[0]:
        k=bpy.data.cameras.new('c'); _c[0]=bpy.data.objects.new('c',k); sc.collection.objects.link(_c[0]); sc.camera=_c[0]
    if res: sc.render.resolution_x,sc.render.resolution_y=res
    o=_c[0]; o.data.lens=lens; o.location=pos; o.rotation_euler=(Vector(mira)-Vector(pos)).to_track_quat('-Z','Y').to_euler(); sc.render.filepath=f; bpy.ops.render.render(write_still=True)
