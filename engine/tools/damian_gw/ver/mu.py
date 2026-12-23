import sys; A='/home/claude/cronos/engine/tools/damian_gw/'; sys.path.insert(0,A); ks=sys.argv[1].split(',')
sys.argv=['animar.py','/tmp/dg/m7.blend','/tmp/x.blend']; import types; m=types.ModuleType('an'); m.__file__=A+'animar.py'; exec(compile(open(A+'animar.py').read(),A+'animar.py','exec'),m.__dict__)
import numpy as np,io,contextlib; from visor import *; m.CU=Cuerpo(m.p,'/tmp/dg/m7_tiras.npz','/tmp/dg/tx'); p=m.p
for k in ks:
    with contextlib.redirect_stdout(io.StringIO()): c=m.hace(k)
    G,X=c.fk()
    for s in ('Left','Right'):
        f,h=p.b(s+'ForeArm'),p.b(s+'Hand'); D=np.swapaxes(G[:,f]@p.R0[f].T,1,2)@(G[:,h]@p.R0[h].T); e=m.N(p.H[h]-p.H[f]); w=np.degrees(np.arccos(np.clip((D@e)@e,-1,1))); q=D@m.N(p.H[p.b(s+'HandMiddle1')]-p.H[h]); R=G[1:,h]@np.swapaxes(G[:-1,h],1,2); v=np.degrees(np.arccos(np.clip((np.trace(R,axis1=1,axis2=2)-1)/2,-1,1)))
        l1=np.linalg.norm(X[:,h]-X[:,p.b(s+'Arm')],axis=1)/(np.linalg.norm(p.H[h]-p.H[f])+np.linalg.norm(p.H[f]-p.H[p.b(s+'Arm')])); print(k,s,'muñeca',w.astype(int).tolist()); print('   giro/fot',v.astype(int).tolist()); print('   estirado %.2f'%l1.max())
    for q in ('Hips','Spine2','LeftArm','LeftForeArm','LeftHand','RightHand'):
        g=G[:,p.b(q)]; print(k,q,'escala',np.linalg.norm(g,axis=1).min(0).round(3),np.linalg.norm(g,axis=1).max(0).round(3))
