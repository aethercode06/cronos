import numpy as np
from PIL import Image, ImageFilter
def L(p,size=None,mode='RGB'):
    im=Image.open(p).convert(mode)
    return im
def tile(p,W,H,rep,mode='RGB'):
    im=Image.open(p).convert(mode); s=int(W/rep)
    im=im.resize((s,s),Image.LANCZOS)
    out=Image.new(mode,(W,H))
    for i in range(0,W,s):
        for j in range(0,H,s): out.paste(im,(i,j))
    return np.asarray(out,dtype=np.float32)/255
def ruido(H,W,esc,sem):
    g=np.random.default_rng(sem); r=np.zeros((H,W),np.float32); amp=1;tot=0
    for o in range(5):
        s=max(2,int(esc/(2**o))); n=g.random((H//s+2,W//s+2)).astype(np.float32)
        r+=np.asarray(Image.fromarray((n*255).astype(np.uint8)).resize((W+2*s,H+2*s),Image.BICUBIC),dtype=np.float32)[:H,:W]/255*amp; tot+=amp; amp*=0.5
    return r/tot
def nblend(a,b):  # mezcla de normales (UDN)
    a=a*2-1; b=b*2-1
    n=np.stack([a[...,0]+b[...,0],a[...,1]+b[...,1],a[...,2]],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True)
    return n*0.5+0.5
# ---------- saco ----------
W,H=2048,1024
src=np.asarray(Image.open('/tmp/dsaco/saco_damian_saco.png').convert('RGB').resize((W,H),Image.BICUBIC),dtype=np.float32)/255
c=tile('/tmp/dtex/ac/Carpet014/color.jpg',W,H,6)
lum=c.mean(-1,keepdims=True); lum=lum/lum.mean()
jute=np.array([0.50,0.39,0.25],np.float32)
col=jute*lum**1.4
var=ruido(H,W,300,5)[...,None]; col*=0.8+0.4*var
sucio=np.clip((ruido(H,W,260,8)-0.45)*2.2,0,1)[...,None]
col=col*(1-0.6*sucio)+np.array([0.14,0.1,0.07])*0.6*sucio
rojo=np.clip((src[...,0]-src[...,1]*0.9-src[...,2]*0.5)*2.5,0,1)
tinta=np.clip((src[...,2]-src[...,0]*0.8)*3,0,1)
k=np.clip(rojo*(0.7+0.6*(lum[...,0]-0.6)),0,1)[...,None]
col=col*(1-k)+np.array([0.30,0.025,0.02])*k
col=col*(1-0.75*tinta[...,None])+np.array([0.10,0.09,0.17])*0.75*tinta[...,None]
emp=np.asarray(Image.fromarray((rojo*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(14)),dtype=np.float32)/255
emp=np.clip(emp*1.8,0,1)*(0.4+0.6*ruido(H,W,40,9))
# regueros irregulares (no líneas): manchas alargadas hacia abajo que se ensanchan y se cortan
g=np.random.default_rng(3); gote=np.zeros((H,W),np.float32)
for i in range(40):
    cy=g.integers(int(H*0.5),int(H*0.85)); cx=g.integers(0,W)
    if emp[cy,cx]<0.15: continue
    L_=g.integers(50,200); w0=g.uniform(4,10)
    for yv in range(cy,min(H,cy+L_)):
        t=(yv-cy)/L_; w=w0*(1-t*0.7)*(0.8+0.4*np.sin(yv*0.3+i))
        cx+=g.normal(0,0.4)
        a=int(max(0,cx-w)); b=int(min(W,cx+w)); gote[yv,a:b]=np.maximum(gote[yv,a:b],0.9-t*0.5)
gote=np.asarray(Image.fromarray((gote*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2)),dtype=np.float32)/255
emp=np.clip(emp*0.7+gote,0,1)[...,None]
col=col*(1-0.65*emp)+np.array([0.17,0.015,0.01])*0.65*emp
Image.fromarray((np.clip(col,0,1)*255).astype(np.uint8)).save('/tmp/dtex/saco_color.png')
n=tile('/tmp/dtex/ac/Carpet014/normal.jpg',W,H,6)
Image.fromarray((n*255).astype(np.uint8)).save('/tmp/dtex/saco_normal.png')
r=tile('/tmp/dtex/ac/Carpet014/rough.jpg',W,H,6,'L')
r=np.clip(r*0.4+0.6-0.3*emp[...,0],0,1)
Image.fromarray((r*255).astype(np.uint8)).save('/tmp/dtex/saco_rug.png')
# ---------- peto vaquero ----------
W=H=2048
o=np.asarray(Image.open('/tmp/dsaco/male_worksuit01_damian_overol.png').convert('RGB').resize((W,H),Image.BICUBIC),dtype=np.float32)/255
den=tile('/tmp/dtex/ac/Fabric023/color.jpg',W,H,6)
dl=den.mean(-1,keepdims=True); dl=dl/dl.mean()
base=np.asarray(Image.fromarray((o*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)),dtype=np.float32)/255
col=base*(0.55+0.45*dl**1.3)
# desgaste: zonas más claras en relieves grandes
gast=np.clip((ruido(H,W,200,11)-0.55)*2,0,1)[...,None]
col=col*(1-0.25*gast)+np.array([0.45,0.5,0.58])*0.25*gast*(base.mean(-1,keepdims=True)>0.08)
Image.fromarray((np.clip(col,0,1)*255).astype(np.uint8)).save('/tmp/dtex/peto_color.png')
nv=np.asarray(Image.open('/tmp/dsaco/male_worksuit01_male_worksuit01_normal.png').convert('RGB').resize((W,H),Image.BICUBIC),dtype=np.float32)/255
nd=tile('/tmp/dtex/ac/Fabric023/normal.jpg',W,H,6)
Image.fromarray((nblend(nv,nd)*255).astype(np.uint8)).save('/tmp/dtex/peto_normal.png')
print('ok')
