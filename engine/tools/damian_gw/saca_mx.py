import bpy,sys,numpy as np,glob,os
for f in sorted(glob.glob('/tmp/da/mx/*.blend')):
    bpy.ops.wm.open_mainfile(filepath=f); sc=bpy.context.scene; n=os.path.basename(f)[:-6]
    rs=[o for o in bpy.data.objects if o.type=='ARMATURE']; print('>',n,[(o.name,len(o.data.bones),o.animation_data.action.name if o.animation_data and o.animation_data.action else None) for o in rs],sc.render.fps,sc.frame_start,sc.frame_end,[o.name+':'+str(o.parent_bone) for o in bpy.data.objects if o.type!='ARMATURE'])
    r=[o for o in rs if any('Hips' in b.name for b in o.data.bones)][0]; W=np.array(r.matrix_world); bs=[b.name for b in r.data.bones]
    ac=r.animation_data.action; a,b=(int(x) for x in ac.frame_range); 
    rest=np.array([W@np.array(x.matrix_local) for x in r.data.bones]); G=[]; ar=[]
    ob=[o for o in bpy.data.objects if o.type=='MESH' and o.parent_bone]
    for k in range(a,b+1):
        sc.frame_set(k); G.append([W@np.array(r.pose.bones[x].matrix) for x in bs]); ar.append([np.array(o.matrix_world) for o in ob])
    G=np.array(G); print('  ',G.shape,a,b,[b for b in bs][:12],'hips',G[0,bs.index([x for x in bs if x.endswith('Hips')][0]),:3,3],G[-1,bs.index([x for x in bs if x.endswith('Hips')][0]),:3,3])
    np.savez_compressed('/tmp/da/mx/'+n+'.npz',n=np.array(bs),rest=rest,G=G,fps=sc.render.fps,ar=np.array(ar),an=np.array([o.name for o in ob]))
    if n=='guardia':
        for q in ('LeftArm','LeftForeArm','LeftHand','LeftUpLeg'):
            i=[k for k,x in enumerate(bs) if x.endswith(':'+q) or x==q]; print('  ',q,rest[i[0]][:3,1].round(2) if i else None)
