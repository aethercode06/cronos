import bpy
import numpy as np, json
from scipy.optimize import lsq_linear, least_squares
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=np.load('/tmp/mm/arkit.npz'); I=np.load('/tmp/mm/ident.npz'); B=np.load('/tmp/mm/base.npz'); V=B['V'].astype(float); tri=B['tri']; Vi=np.load('/tmp/mm/ini_V.npy')
L=np.load('/tmp/mm/ini_lm.npy'); px=.32/1024; X=(L[:,0]-512)*px; Z=1.70-(L[:,1]-512)*px
t=BVHTree.FromPolygons([tuple(v) for v in Vi],[tuple(x) for x in tri.tolist()]); idx=[];bar=[];vale=[]
for i in range(468):
    h=t.ray_cast(Vector((X[i],-1,Z[i])),Vector((0,1,0)))
    if h[0] is None: h=t.find_nearest(Vector((X[i],-.12,Z[i])))
    a=tri[h[2]]; P=Vi[a]; T=np.stack([P[1]-P[0],P[2]-P[0]],1); s=np.linalg.lstsq(T,np.array(h[0])-P[0],rcond=None)[0]; idx.append(a); bar.append([1-s.sum(),*s]); vale.append(h[0].y<.0)
idx=np.array(idx); bar=np.array(bar); vale=np.array(vale)
# puntos de la imagen, con los labios puestos a mano (el contorno negro engaña al detector)
R=np.load('/tmp/mm/ref2.npy')[:468,:2]; of=np.array([ (np.load('/tmp/mm/ref2.npy').min(0)[0]-60).clip(0).astype(int) if False else int(max(0,np.load('/tmp/mm/ref2.npy')[:,0].min()-60)), int(max(0,np.load('/tmp/mm/ref2.npy')[:,1].min()-60))])
def pon(ix,pts): 
    p=np.array(pts,float); d=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]; q=np.r_[0,np.cumsum(np.hypot(*np.diff(Lm[ix],axis=0).T))]; q=q/q[-1]*d[-1]; R[ix]=np.stack([np.interp(q,d,p[:,0]),np.interp(q,d,p[:,1])],1)+of
Lm=L[:,:2]
pon([61,185,40,39,37,0,267,269,270,409,291],[(268,668),(310,672),(370,682),(430,682),(480,672),(508,680),(540,672),(590,680),(650,680),(700,670),(740,664)])
pon([61,146,91,181,84,17,314,405,321,375,291],[(268,668),(300,745),(345,810),(395,860),(450,888),(508,893),(560,888),(610,862),(655,815),(700,750),(740,664)])
pon([78,191,80,81,82,13,312,311,310,415,308],[(290,690),(330,700),(370,708),(420,712),(465,706),(505,712),(545,706),(590,712),(640,708),(685,700),(722,690)])
pon([78,95,88,178,87,14,317,402,318,324,308],[(290,690),(318,745),(355,790),(400,830),(450,852),(505,857),(555,850),(600,828),(645,790),(690,742),(722,690)])
np.save('/tmp/mm/ref_pts.npy',R)
W=np.ones(468)*vale; 
for k in (61,291,78,308,0,17,13,14,33,133,362,263,1,152): W[k]=3
for k in (10,338,297,332,284,251,389,356,454,323,361,288,397,365,379,378,400,377,152,148,176,149,150,136,172,58,132,93,234,127,162,21,54,103,67,109): W[k]*=.45
quita={'mouth-laugh-lines-in','mouth-laugh-lines-out'}
pares={}
for n in I.files:
    if n in quita or n.startswith(('neck','measure-neck','head-age','head-fat')): continue
    k=n[2:] if n[:2] in('l-','r-') else n; pares.setdefault('i:'+k,[]).append(n)
exp=[e for e in {f.split('|')[1] for f in A.files if f.startswith('cuerpo|')} if not e.startswith(('eyeLook','eyeBlink','tongue','jawLeft','jawRight','mouthLeft','mouthRight','mouthPucker','mouthFunnel','cheekPuff','mouthFrown'))]
for e in exp: pares.setdefault('e:'+e.replace('Left','').replace('Right',''),[]).append(e)
N=[];D=[]
for k,l in pares.items():
    d=sum((I[x] if k[0]=='i' else A['cuerpo|'+x]) for x in l); q=np.einsum('ij,ijk->ik',bar,d[idx]); 
    if abs(q).max()>2e-4: N.append(k); D.append(q)
D=np.array(D); P0=np.einsum('ij,ijk->ik',bar,V[idx]); print(len(N),'controles'); cen=np.array([0,0,1.70])
def rotm(a): 
    x,y,z=a; cx,sx,cy,sy,cz,sz=np.cos(x),np.sin(x),np.cos(y),np.sin(y),np.cos(z),np.sin(z)
    return np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]])@np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]])@np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]])
def proy(P,c):
    q=(P-cen)@rotm(c[:3]).T; d=np.exp(c[3])+q[:,1]; f=c[4]*np.exp(c[3]); return np.stack([c[5]+f*q[:,0]/d,c[6]-f*q[:,2]/d],1)
w=np.zeros(len(N)); c=np.array([0,0,0,np.log(1.0),3000.,768,768.]); s=np.sqrt(W)
for it in range(14):
    P=P0+np.tensordot(w,D,1); r=least_squares(lambda c:((proy(P,c)-R)*s[:,None]).ravel(),c,x_scale=[.1,.1,.1,.3,300,50,50],loss='soft_l1',f_scale=12,bounds=([-.4]*3+[np.log(.55),100,0,0],[.4]*3+[np.log(4),2e4,2000,2000])); c=r.x
    J=np.array([(proy(P+1e-3*0+D[k]*.05,c)-proy(P,c))/.05 for k in range(len(N))]); y=R-proy(P,c)+np.tensordot(w,J,1)
    reg=np.where([n[0]=='i' for n in N],55.,38.); M=np.vstack([(J*s[None,:,None]).reshape(len(N),-1).T,np.diag(reg)]); w=lsq_linear(M,np.r_[(y*s[:,None]).ravel(),np.zeros(len(N))],bounds=(0,1.0)).x
    e=np.linalg.norm(proy(P0+np.tensordot(w,D,1),c)-R,axis=1); print(it,round(e[vale].mean(),2),'px',c.round(3))
sal={k:round(float(v),3) for k,v in zip(N,w) if v>.02}; print(sal); json.dump({'w':sal,'cam':c.tolist()},open('/tmp/mm/ajuste.json','w'),indent=1); np.savez('/tmp/mm/corr.npz',idx=idx,bar=bar,vale=vale,R=R,W=W)
