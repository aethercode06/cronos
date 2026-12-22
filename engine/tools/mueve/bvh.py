import numpy as np
def leer(f):
    L=open(f).read().split('\n'); N=[];P=[];O=[];C=[];st=[];i=0;end=False
    while True:
        t=L[i].split(); i+=1
        if not t: continue
        if t[0] in('ROOT','JOINT'): N.append(t[1]);P.append(st[-1] if st else -1);O.append(None);C.append([]);cur=len(N)-1
        elif t[0]=='End': N.append(N[st[-1]]+'_end');P.append(st[-1]);O.append(None);C.append([]);cur=len(N)-1
        elif t[0]=='{': st.append(cur)
        elif t[0]=='}': st.pop()
        elif t[0]=='OFFSET': O[cur]=[float(x) for x in t[1:4]]
        elif t[0]=='CHANNELS': C[cur]=t[2:]
        elif t[0]=='Frames:': n=int(t[1])
        elif t[0]=='Frame': break
    D=np.array([[float(x) for x in l.split()] for l in L[i:i+n]])
    return N,P,np.array(O),C,D
def rot(ax,a):
    c,s=np.cos(a),np.sin(a); R=np.zeros(a.shape+(3,3)); R[...]=np.eye(3)
    i,j={'X':(1,2),'Y':(2,0),'Z':(0,1)}[ax]; R[...,i,i]=c;R[...,j,j]=c;R[...,i,j]=-s;R[...,j,i]=s; return R
def fk(f,paso=1):
    N,P,O,C,D=leer(f); D=D[::paso]; F=len(D); G=np.zeros((F,len(N),3,3)); X=np.zeros((F,len(N),3)); k=0
    for j in range(len(N)):
        R=np.broadcast_to(np.eye(3),(F,3,3)); t=np.broadcast_to(O[j],(F,3)).copy()
        for c in C[j]:
            v=D[:,k]; k+=1
            if c.endswith('position'): t[:,'XYZ'.index(c[0])]=v+ (0)
            else: R=R@rot(c[0],np.radians(v))
        if P[j]<0: G[:,j]=R; X[:,j]=t
        else: G[:,j]=G[:,P[j]]@R; X[:,j]=X[:,P[j]]+np.einsum('fij,fj->fi',G[:,P[j]],t)
    return N,P,X,G
