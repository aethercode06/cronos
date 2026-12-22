import bpy,sys
bpy.ops.wm.open_mainfile(filepath=sys.argv[1])
for f,n in (x.split(':') for x in sys.argv[3:]):
    with bpy.data.libraries.load(f) as (a,b): b.objects=[n]
    bpy.context.scene.collection.objects.link(bpy.data.objects[n])
bpy.ops.wm.save_as_mainfile(filepath=sys.argv[2])
