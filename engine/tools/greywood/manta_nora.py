"""La manta que tapa a Nora: una tela que cae de verdad encima de su cuerpo. python3 manta_nora.py <engine> → greywood/misiones/manta_nora.glb (mismo origen que amigos/nora.glb)"""
import bpy, sys, numpy as np, bmesh
from mathutils import Vector
E = sys.argv[1]; bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=E + "/greywood/amigos/nora.glb"); ms = [o for o in bpy.data.objects if o.type == "MESH"]
dg = bpy.context.evaluated_depsgraph_get(); vs = []; fs = []; b = 0
for o in ms:
    if any(k in o.name.lower() for k in ("hair", "pelo", "pony", "lash", "brow", "poly")): continue
    e = o.evaluated_get(dg); me = e.to_mesh(); vs += [(o.matrix_world @ v.co)[:] for v in me.vertices]; fs += [tuple(b + i for i in p.vertices) for p in me.polygons]; b = len(vs)
A = np.array(vs); print("nora", A.min(0).round(2), A.max(0).round(2))
me = bpy.data.meshes.new("c"); me.from_pydata(vs, [], fs); co = bpy.data.objects.new("c", me); bpy.context.collection.objects.link(co); m = co.modifiers.new("d", "DECIMATE"); m.ratio = min(1, 9000 / len(fs)); co.modifiers.new("col", "COLLISION"); co.collision.thickness_outer = .012; co.collision.cloth_friction = 40
bpy.ops.mesh.primitive_plane_add(size=6); su = bpy.context.object; su.modifiers.new("col", "COLLISION"); su.collision.thickness_outer = .008; su.collision.cloth_friction = 60
lo, hi = A.min(0), A.max(0); cx = (lo[0] + hi[0]) / 2; L = hi[1] - lo[1]; frente = lo[1]        # delante = −Y
W, H, nx, ny = 1.45, 1.55, 58, 62
# el borde de arriba, por delante del cuello y sobre los hombros (sujeto ahí: ella está sentada y si no resbala); lo demás cae sobre el pecho y las piernas
def frente_en(x, z0, z1):
    m = (abs(A[:, 0] - x) < .03) & (A[:, 2] > z0) & (A[:, 2] < z1)
    return A[m, 1].min() if m.any() else None
ZT = .60; g = []
for j in range(ny + 1):
    for i in range(nx + 1):
        x = (i / nx - .5) * W; t = j / ny
        a = min(1, max(0, (abs(x) - .09) / .13)); g.append((x + .0, .058 + .075 * a - j / ny * H * .97, .572 - .015 * a - t * .06 + .003 * np.sin(i * 1.7 + j))); q = [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(ny) for i in range(nx)]
tm = bpy.data.meshes.new("manta_nora"); tm.from_pydata(g, [], q); t = bpy.data.objects.new("manta_nora", tm); bpy.context.collection.objects.link(t); uv = tm.uv_layers.new()
for l in tm.loops: k = l.vertex_index; uv.data[l.index].uv = ((k % (nx + 1)) / nx * 1.25, (k // (nx + 1)) / ny * 1.75)
vg = t.vertex_groups.new(name="pin")
for i in range(nx + 1):
    x = (i / nx - .5) * W
    if abs(x) < .21: vg.add([i, i + nx + 1], 1.0, "REPLACE")
c = t.modifiers.new("cl", "CLOTH"); c.settings.vertex_group_mass = "pin"; s = c.settings; s.quality = 8; s.mass = .5; s.tension_stiffness = 18; s.compression_stiffness = 18; s.bending_stiffness = 1.2; s.air_damping = 2.; c.collision_settings.distance_min = .012; c.collision_settings.use_self_collision = True; c.collision_settings.self_distance_min = .01; c.collision_settings.collision_quality = 4; c.point_cache.frame_end = 90
sc = bpy.context.scene; sc.frame_end = 90
for f in range(1, 91): sc.frame_set(f)
dg = bpy.context.evaluated_depsgraph_get(); r = bpy.data.meshes.new_from_object(t.evaluated_get(dg)); o = bpy.data.objects.new("manta_nora", r); bpy.context.collection.objects.link(o); mt = bpy.data.materials.new("manta"); r.materials.clear(); r.materials.append(mt)
for p in r.polygons: p.use_smooth = True
P = np.array([v.co for v in r.vertices]); print("manta", P.min(0).round(2), P.max(0).round(2)); so = o.modifiers.new("s", "SOLIDIFY"); so.thickness = .008; bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier="s")
bpy.ops.export_scene.gltf(filepath=E + "/greywood/misiones/manta_nora.glb", export_format="GLB", use_selection=True, export_animations=False); bpy.ops.wm.save_as_mainfile(filepath="/tmp/am/manta.blend")
