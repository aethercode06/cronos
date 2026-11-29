import bpy,sys
src,dst=sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
def img(p,noncolor=False):
    im=bpy.data.images.load(p); 
    if noncolor: im.colorspace_settings.name='Non-Color'
    return im
def poner(obj, color, normal, rug=None, nfuerza=1.0):
    o=bpy.data.objects[obj]
    m=o.data.materials[0]; nt=m.node_tree
    bsdf=[n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'][0]
    tex=[n for n in nt.nodes if n.type=='TEX_IMAGE' and n.outputs['Color'].links and n.outputs['Color'].links[0].to_socket==bsdf.inputs['Base Color']]
    t=tex[0] if tex else nt.nodes.new('ShaderNodeTexImage')
    t.image=img(color)
    if not tex: nt.links.new(t.outputs['Color'],bsdf.inputs['Base Color'])
    for l in list(bsdf.inputs['Normal'].links): nt.links.remove(l)
    tn=nt.nodes.new('ShaderNodeTexImage'); tn.image=img(normal,True)
    nm=nt.nodes.new('ShaderNodeNormalMap'); nm.inputs['Strength'].default_value=nfuerza
    nt.links.new(tn.outputs['Color'],nm.inputs['Color']); nt.links.new(nm.outputs['Normal'],bsdf.inputs['Normal'])
    if rug:
        for l in list(bsdf.inputs['Roughness'].links): nt.links.remove(l)
        tr=nt.nodes.new('ShaderNodeTexImage'); tr.image=img(rug,True)
        sep=nt.nodes.new('ShaderNodeSeparateColor')
        nt.links.new(tr.outputs['Color'],sep.inputs['Color']); nt.links.new(sep.outputs['Green'],bsdf.inputs['Roughness'])
    else:
        bsdf.inputs['Roughness'].default_value=0.85
    bsdf.inputs['Metallic'].default_value=0.0
    m.blend_method='OPAQUE' if hasattr(m,'blend_method') else None
poner('saco','/tmp/dtex/saco_color.png','/tmp/dtex/saco_normal.png','/tmp/dtex/saco_rug.png',1.2)
poner('male_worksuit01','/tmp/dtex/peto_color.png','/tmp/dtex/peto_normal.png',None,1.0)
# todo opaco (evita los parpadeos de raíz)
for m in bpy.data.materials:
    try:
        m.surface_render_method='DITHERED'; m.blend_method='OPAQUE'
    except Exception: pass
bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', export_animations=True, export_image_format='AUTO')
print('GLB OK')
