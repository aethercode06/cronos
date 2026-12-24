"""El zapato que perdió Inés: python3 zapato.py /tmp/am/ines_m.blend /tmp/am/_ines_*zapatos*_c.png <salida.glb>   (después de muerte.py ines)"""
import bpy, bmesh, sys, glob, os, numpy as np
bpy.ops.wm.open_mainfile(filepath=sys.argv[1]); o = bpy.data.objects["Human.shoes05"]
me = o.data.copy(); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.x < 0], context="VERTS"); bm.verts.ensure_lookup_table(); vis = set(); G = []
for v in bm.verts:                                                      # sin el calcetín: la pieza que más sube
    if v in vis: continue
    p, c_ = [v], []; vis.add(v)
    while p:
        x = p.pop(); c_.append(x)
        for e in x.link_edges:
            y = e.other_vert(x)
            if y not in vis: vis.add(y); p.append(y)
    G.append(c_)
print("piezas", [(len(g), round(max(v.co.z for v in g)-min(v.co.z for v in g), 3)) for g in G]); al = max(G, key=lambda g: max(v.co.z for v in g))
if len(G) > 1: bmesh.ops.delete(bm, geom=al, context="VERTS")
bm.to_mesh(me); bm.free()
n = bpy.data.objects.new("zapato_ines", me); bpy.context.scene.collection.objects.link(n); a = np.array([v.co for v in me.vertices]); c = (a.min(0)+a.max(0))/2; a -= [c[0], c[1], a[:, 2].min()]; me.vertices.foreach_set("co", a.astype(np.float32).ravel()); print("zapato", a.min(0), a.max(0))
m = bpy.data.materials.new("zapato_ines"); m.use_nodes = True; N = m.node_tree; B = N.nodes["Principled BSDF"]; b = sys.argv[2][:-6]
im = bpy.data.images.load(b+"_c.png"); px = np.empty(len(im.pixels), np.float32); im.pixels.foreach_get(px); px = px.reshape(-1, 4); px[:, :3] = px[:, :3]*np.array([.40, .37, .33]); im.pixels.foreach_set(px.ravel()); im.pack(); t = N.nodes.new("ShaderNodeTexImage"); t.image = im; N.links.new(t.outputs[0], B.inputs["Base Color"])      # sucio de tierra; B.inputs["Roughness"].default_value = .75
if os.path.exists(b+"_n.jpg"): t = N.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(b+"_n.jpg"); t.image.colorspace_settings.name = "Non-Color"; k = N.nodes.new("ShaderNodeNormalMap"); N.links.new(t.outputs[0], k.inputs[1]); N.links.new(k.outputs[0], B.inputs["Normal"])
me.materials.clear(); me.materials.append(m); [setattr(p, "use_smooth", True) for p in me.polygons]; [setattr(p, "material_index", 0) for p in me.polygons]
[x.select_set(False) for x in bpy.data.objects]; n.select_set(True); bpy.context.view_layer.objects.active = n
bpy.ops.export_scene.gltf(filepath=sys.argv[3], export_format="GLB", use_selection=True, export_animations=False, export_image_format="JPEG", export_yup=True, export_skins=False); print("ZAPATO OK", os.path.getsize(sys.argv[3])//1024, "KB")
