"""Maya (engine/tools/hf3d, TRELLIS) -> greywood/objetos/maya.glb: quita el disco del suelo que trae, menos triángulos,
textura de 1024 con las sombras aclaradas (la luz del juego ya las hace) y la base en y = 0.
   python3 maya_prep.py trellis.glb maya.glb"""
import bpy,sys,bmesh
import numpy as np
src,dst=sys.argv[1:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o=[x for x in bpy.context.scene.objects if x.type=='MESH'][0]
bpy.context.view_layer.objects.active=o; o.select_set(True)
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM'); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
img=[n.image for n in o.data.materials[0].node_tree.nodes if n.type=='TEX_IMAGE' and n.image][0]
w,h=img.size; px=np.array(img.pixels[:],dtype=np.float32).reshape(h,w,4)
bm=bmesh.new(); bm.from_mesh(o.data); uv=bm.loops.layers.uv.active
bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5)
zs=[v.co.z for v in bm.verts]; lo=min(zs); hi=max(zs)
fuera=[]
for f in bm.faces:
    c=f.calc_center_median()
    if c.z>lo+0.3: continue
    u=sum((l[uv].uv for l in f.loops),f.loops[0][uv].uv*0)/len(f.loops)
    p=px[int(u.y%1*h)%h,int(u.x%1*w)%w,:3]
    if p.max()-p.min()<0.07 and p.mean()>0.4 and c.y>-0.05: fuera.append(f)
print('disco',len(fuera),'de',len(bm.faces)); bmesh.ops.delete(bm,geom=fuera,context='FACES')
# trozos sueltos
vis=set(); islas=[]
for f in bm.faces:
    if f in vis: continue
    pila=[f]; vis.add(f); isla=[]
    while pila:
        x=pila.pop(); isla.append(x)
        for e in x.edges:
            for g in e.link_faces:
                if g not in vis: vis.add(g); pila.append(g)
    islas.append(isla)
islas.sort(key=len,reverse=True); print('islas',[len(i) for i in islas[:8]])
bmesh.ops.delete(bm,geom=[f for i in islas[1:] if len(i)<900 for f in i],context='FACES')
bm.to_mesh(o.data); bm.free()
m=o.modifiers.new('d','DECIMATE'); m.ratio=min(1.0,22000/len(o.data.polygons)); bpy.ops.object.modifier_apply(modifier='d')
bpy.ops.object.shade_smooth()
rgb=px[...,:3]; rgb[:]=np.clip(rgb,0,1)**0.78*0.96
img.pixels[:]=px.ravel(); img.scale(1024,1024); img.pack()
for n in o.data.materials[0].node_tree.nodes:
    if n.type=='BSDF_PRINCIPLED': n.inputs['Roughness'].default_value=0.85; n.inputs['Metallic'].default_value=0.0
zs=[v.co.z for v in o.data.vertices]; xs=[v.co.x for v in o.data.vertices]; ys=[v.co.y for v in o.data.vertices]
o.location=(-(min(xs)+max(xs))/2,-(min(ys)+max(ys))/2,-min(zs)); bpy.ops.object.transform_apply(location=True)
o.name='maya'; print(len(o.data.polygons),o.dimensions)
bpy.ops.export_scene.gltf(filepath=dst,export_format='GLB',export_image_format='JPEG',export_jpeg_quality=88)
