"""tira.py anim,anim [arma] [n] [ángulos] [alto]: cada animación tal como se exporta, en una tira (/tmp/da/tira.jpg). Dibuja la puerta o los peldaños"""
import sys,io,contextlib; A='/home/claude/cronos/engine/tools/damian_gw/'; sys.path.insert(0,A); g=(sys.argv+['']*9); ks=g[1].split(','); arma=g[2] or 'hacha'; nf=int(g[3] or 12); an=[float(x) for x in (g[4] or '30,-90').split(',')]; al=float(g[5] or 2.3); W=int(1900/nf); H=int(W*1.55)
sys.argv=['animar.py','/tmp/dg/m7.blend','/tmp/x.blend']; import types; m=types.ModuleType('an'); m.__file__=A+'animar.py'; exec(compile(open(A+'animar.py').read(),A+'animar.py','exec'),m.__dict__)
from visor import *; p=m.p; cu=m.CU=Cuerpo(p,'/tmp/dg/m7_tiras.npz','/tmp/dg/tx'); nT,nV,nC=len(cu.T),len(cu.V),len(cu.C); cu.arma(arma) if arma!='nada' else None; R=[]
PU={'escucha':-.60,'llama':-.60,'saca':-.60,'patada':-1.12,'hombro':-.80,'abre':-.60,'agacha':-.75,'corta':-.32,'friega':-.32,'llena':-.34,'posa':-.32,'apaga':-.52,'cierra':-.62,'jala':-.62}
for k in ks:
    with contextlib.redirect_stdout(io.StringIO()) as o: c=m.hace(k)
    m.munecas(c,k); cu.mide(c,k); G,X=c.fk(); F=np.linspace(0,len(c)-1,nf).astype(int); print(k,len(c),'vel',getattr(c,'vel',0))
    for a in an:
        fila=[]
        for f in F:
            P=cu.pon(c,f,G,X); im=cu.foto(P,a,W,H,(X[f,0,0]*0+(X[f,p.b('Hips'),0] if k in ('levanta','cae') else 0),-.25+(X[f,p.b('Hips'),1] if k in ('levanta','cae') else 0),al*.42),al); s=H/al; r=np.radians(a); pr=lambda q:(int(W/2+((q[0])*np.cos(r)+(q[1]+.25)*np.sin(r))*s),int(H/2-(q[2]-al*.42)*s))
            if k in PU and abs(a)>45: cv2.line(im,pr((0,PU[k],0)),pr((0,PU[k],.32 if k=='agacha' else (.9 if k in ('corta','friega','llena','posa') else 2.05))),(60,60,220),2)
            if hasattr(c,'rampa') and abs(a)>45:
                HU,CO,y1,al0,z=c.rampa; av=f/len(c)*2*HU; q=2 if k=='sube_corre' else 1; HU/=q; CO/=q; pts=[]
                for j in range(-6,7): y0=y1-j*HU+av; h=al0+z*(j*CO-av*CO/HU); pts+=[(0,y0,h-z*CO),(0,y0,h)]
                for q0,q1 in zip(pts,pts[1:]): cv2.line(im,pr(q0),pr(q1),(60,60,220),1)
            cv2.putText(im,f'{k[:9]} {f}',(3,12),0,.38,(255,)*3,1); fila.append(im)
        R.append(np.hstack(fila))
cv2.imwrite('/tmp/da/tira.jpg',np.vstack(R),[1,90])
