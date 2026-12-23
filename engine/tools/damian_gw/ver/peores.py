"""peores.py anim,anim arma [alto] : busca el peor fotograma de cada brazo y lo enseña desde 4 lados con cada prenda de un color"""
import sys,os; A='/home/claude/cronos/engine/tools/damian_gw/'; sys.path.insert(0,A); ks=sys.argv[1].split(','); al=float(sys.argv[2]) if len(sys.argv)>2 else 1.2
sys.argv=['animar.py','/tmp/dg/m7.blend','/tmp/x.blend']; import types; m=types.ModuleType('an'); m.__file__=A+'animar.py'; exec(compile(open(A+'animar.py').read(),A+'animar.py','exec'),m.__dict__)
from visor import *; import contextlib,io
cu=m.CU=Cuerpo(m.p,'/tmp/dg/m7_tiras.npz','/tmp/dg/tx'); p=m.p
pal={'abrigo':(60,140,60),'manga_Left':(200,120,60),'manga_Right':(60,120,220),'esclavina':(60,200,220),'delantal':(150,60,160),'camisa':(150,150,150),'solapa':(120,220,120),'cuello':(40,90,160),'Human':(120,130,230)}
for i,n in enumerate(cu.piezas): q=[v for kk,v in pal.items() if n.startswith(kk)]; cu.C[cu.Q==i]=q[0] if q else (90,90,90)
R=[]
ARM=os.environ.get('ARMA')
if ARM: cu.arma(ARM); cu.C[cu.Q==len(cu.piezas)-1]=(40,40,200)
for k in ks:
    with contextlib.redirect_stdout(io.StringIO()) as o: c=m.hace(k)
    m.munecas(c,k); cu.mide(c,k,2); G,X=c.fk(); fs=range(0,len(c),2); D={l:[] for l in cu.brazo}
    for f in fs:
        P=cu.pon(c,f,G,X); N_=normales(P,cu.T)
        for l in D: x=cu.dentro(P,N_,l); i=x.argmax(); D[l].append((x[i],P[cu.brazo[l]][i] if hasattr(cu,'brazo') else None,(x>.006).mean()))
    for l in D:
        i=int(np.argmax([d[0]*0+d[2]+d[0]*2 for d in D[l]])); f=fs[i]; P=cu.pon(c,f,G,X); q=D[l][i][1]; print(f'  {k} {l} peor f{f}: {D[l][i][0]*100:.1f} cm {D[l][i][2]*100:.0f}% en',np.round(q,2))
        R.append(np.hstack([cv2.putText(cu.foto(P,a,480,520,(X[f,0,0],X[f,0,1],X[f,p.b('Spine2'),2]),al),f'{k} {l} f{f} {a}',(8,20),0,.5,(255,)*3,1) for a in ((-35,20,60,150) if l=='Left' else (-150,-60,-20,35))]))
cv2.imwrite('/tmp/da/peores.jpg',np.vstack(R),[1,90])

# tira de tiempo: cada animación entera desde dos lados
import os
if os.environ.get('TIRA'):
    R=[]
    for k in ks:
        with contextlib.redirect_stdout(io.StringIO()) as o: c=m.hace(k)
        G,X=c.fk(); F=np.linspace(0,len(c)-1,10).astype(int)
        for a in (25,-65): R.append(np.hstack([cv2.putText(cu.foto(cu.pon(c,f,G,X),a,200,300,(X[f,0,0],X[f,0,1],1.),2.3),f'{k[:9]} {f}',(4,14),0,.42,(255,)*3,1) for f in F]))
    cv2.imwrite('/tmp/da/tira.jpg',np.vstack(R),[1,90])
