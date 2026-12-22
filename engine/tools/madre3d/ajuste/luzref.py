import re
s=open('/tmp/mm/ver.py').read()
s=s.replace("luz((-.35,-2.2,2.2),55,.5,(1,.95,.88)); luz((1.6,1.2,2.4),60,.6,(.6,.75,1)); luz((-1.8,.6,1.4),18,.6,(.7,.8,1))","luz((.15,-2.3,2.35),62,.35,(1,.93,.84)); luz((-1.5,1.0,2.3),26,.5,(.62,.75,1)); luz((1.7,.9,1.6),16,.5,(.62,.75,1))\nfon=bpy.data.meshes.new('f'); fon.from_pydata([(-4,1.6,-.1),(4,1.6,-.1),(4,1.6,4),(-4,1.6,4)],[],[(0,1,2,3)]); fo=bpy.data.objects.new('f',fon); sc.collection.objects.link(fo); fon.materials.append(plano('fo',(.035,.032,.026),.95))")
s=s.replace("(.02,.024,.03,1)","(.010,.011,.012,1)")
open('/tmp/mm/ver2.py','w').write(s)
