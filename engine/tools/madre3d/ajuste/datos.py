import bpy,numpy as np,gzip,glob,os,re
# formas ARKit del modelo guardado
bpy.ops.wm.open_mainfile(filepath='/tmp/mm/e.blend'); D={}
for o in bpy.data.objects:
    if o.type!='MESH' or o.name.endswith('_export') or not o.data.shape_keys: continue
    kb=o.data.shape_keys.key_blocks; b=np.array([v.co for v in kb[0].data]); 
    for k in kb[1:]:
        if k.name.startswith('$') or '-' in k.name: continue
        d=np.array([v.co for v in k.data])-b
        if abs(d).max()>1e-5: D[o.name.replace('Human.','').replace('Human','cuerpo')+'|'+k.name]=d.astype(np.float32)
print(len(D), sorted({k.split('|')[1] for k in D})); alt=np.ptp(b,0)
o=bpy.data.objects['Human']; kb=o.data.shape_keys.key_blocks; b=np.array([v.co for v in kb[0].data]); c=b.copy()
for k in kb[1:]: c+=k.value*(np.array([v.co for v in k.data])-b)
np.save('/tmp/mm/elena_co.npy',c)
np.savez('/tmp/mm/arkit.npz',**D)
bpy.ops.wm.open_mainfile(filepath='/tmp/mm/b1.blend'); o=bpy.data.objects['Human']; kb=o.data.shape_keys.key_blocks; b=np.array([v.co for v in kb[0].data]); V=b.copy()
for k in kb[1:]: V+=k.value*(np.array([v.co for v in k.data])-b)
F=[list(p.vertices) for p in o.data.polygons]; tri=[];tl=[]
for p in o.data.polygons:
    v=list(p.vertices); l=list(p.loop_indices)
    for i in range(1,len(v)-1): tri.append((v[0],v[i],v[i+1])); tl.append((l[0],l[i],l[i+1]))
uv=np.array([u.uv for u in o.data.uv_layers.active.data]); g={v.name:v.index for v in o.vertex_groups}; body=np.zeros(len(V),bool); gi=g['body']
for v in o.data.vertices: body[v.index]=any(x.group==gi for x in v.groups)
tri=np.array(tri); ok=body[tri].all(1); print('V',V.shape,'body',body.sum(),V[body].min(0),V[body].max(0)); 
# objetivos de identidad de la cabeza
T={}
for f in glob.glob('/tmp/mh2/mpfb2/src/mpfb/data/targets/*/*.target.gz'):
    d=f.split('/')[-2]; n=os.path.basename(f)[:-10]
    if d not in('nose','mouth','eyes','cheek','chin','head','forehead','eyebrows','neck'): continue
    a=np.zeros((len(V),3),np.float32)
    for l in gzip.open(f,'rt'):
        t=l.split()
        if len(t)==4 and t[0][0]!='#': a[int(t[0])]=[float(x) for x in t[1:]]
    T[n]=np.stack([a[:,0],-a[:,2],a[:,1]],1)*.1
print(len(T)); np.savez('/tmp/mm/ident.npz',**T)
np.savez('/tmp/mm/base.npz',V=V,tri=tri[ok],tl=np.array(tl)[ok],uv=uv,body=body)
