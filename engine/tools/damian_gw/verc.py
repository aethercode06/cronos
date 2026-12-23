# pone las texturas pintadas, en postura de la imagen, y guarda _c.blend.  python3 verc.py x.blend carpeta [A|imagen]
import bpy,sys,os
sys.path.insert(0,'/home/claude/cronos/engine/tools/damian_gw'); from comun import *
src,tx=sys.argv[1:3]; bpy.ops.wm.open_mainfile(filepath=src); f=(lambda k:f'{tx}/ropa_{k}.png') if os.path.exists(f'{tx}/ropa_A.png') and len(sys.argv)<4 else (lambda k:f'{tx}/_{k}.jpg')
M={}
for k in 'AB':
    m=bpy.data.materials.new('r'+k); m.use_nodes=True; nt=m.node_tree; p=nt.nodes['Principled BSDF']; p.inputs['Roughness'].default_value=.8; p.inputs['Specular IOR Level'].default_value=.25; t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f(k)); nt.links.new(t.outputs[0],p.inputs['Base Color']); M[k]=m
    if f(k).endswith('png'):
        nt.links.new(t.outputs[1],p.inputs['Alpha']); n=nt.nodes.new('ShaderNodeTexImage'); n.image=bpy.data.images.load(f'{tx}/ropa_{k}_n.png'); n.image.colorspace_settings.name='Non-Color'; q=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(n.outputs[0],q.inputs['Color']); nt.links.new(q.outputs[0],p.inputs['Normal']); r=nt.nodes.new('ShaderNodeTexImage'); r.image=bpy.data.images.load(f'{tx}/ropa_{k}_r.png'); r.image.colorspace_settings.name='Non-Color'; nt.links.new(r.outputs[0],p.inputs['Roughness'])
for o in bpy.data.objects:
    if 'hoja' in o.keys(): o.data.materials.clear(); o.data.materials.append(M[o['hoja']]); o.data.polygons.foreach_set('material_index',[0]*len(o.data.polygons))
pose_imagen(rig_()); bpy.ops.wm.save_as_mainfile(filepath='/tmp/dg/_c.blend')
