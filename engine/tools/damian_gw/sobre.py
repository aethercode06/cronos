# silueta de la malla puesta sobre la imagen: python3 sobre.py x.blend out.jpg objeto[,objeto]
import bpy,sys,cv2,numpy as np
sys.path.insert(0,'/home/claude/cronos/engine/tools/damian_gw'); from comun import *
src,out,obs=sys.argv[1:4]; bpy.ops.wm.open_mainfile(filepath=src); r=rig_(); pose_imagen(r)
im=cv2.imread('/home/claude/cronos/engine/tools/damian_gw/referencia.jpg'); im=(im*.5+90).clip(0,255).astype(np.uint8); im2=im.copy()
for k,n in enumerate(obs.split(',')):
    o=bpy.data.objects[n]; P=a_imagen(puestos(o)); c=[(80,255,80),(80,180,255),(255,160,80),(255,80,255)][k%4]
    for e in o.data.edges: a,b=e.vertices; cv2.line(im2,tuple(int(v) for v in P[a]),tuple(int(v) for v in P[b]),c,1)
cv2.imwrite(out,np.hstack([im,cv2.addWeighted(im,.35,im2,.65,0)])); print('SOBRE OK')
