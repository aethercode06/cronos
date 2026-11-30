"""Compara las parejas _a/_b del ojo (cámara movida 3 mm) y pinta de magenta lo que parpadea. Hoja de resultados."""
import sys,glob,os
from PIL import Image, ImageFilter, ImageDraw
import numpy as np
d=sys.argv[1]; res=[]
for a in sorted(glob.glob(d+'/*_a.png')):
    b=a[:-6]+'_b.png'
    if not os.path.exists(b): continue
    A=np.asarray(Image.open(a).convert('L'),dtype=np.float32); B=np.asarray(Image.open(b).convert('L'),dtype=np.float32)
    df=np.abs(A-B); di=Image.fromarray(np.clip(df,0,255).astype(np.uint8))
    bl=np.asarray(di.filter(ImageFilter.GaussianBlur(6)),dtype=np.float32)
    mk=(df-bl)>35
    # el ruido de película del filtro cambia cada fotograma: solo cuentan manchas, no píxeles sueltos
    mk=np.asarray(Image.fromarray((mk*255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)))>0
    out=np.asarray(Image.open(a).convert('RGB')).copy(); out[mk]=[255,0,255]
    res.append((os.path.basename(a)[:-6], mk.mean()*100, Image.fromarray(out)))
W,H=585,270
hoja=Image.new('RGB',(W*2,(H+24)*((len(res)+1)//2)),(20,20,20)); dr=ImageDraw.Draw(hoja)
for i,(n,p,im) in enumerate(res):
    x,y=(i%2)*W,(i//2)*(H+24); hoja.paste(im.resize((W,H)),(x,y)); dr.text((x+4,y+H+4),f"{n}  parpadeo {p:.2f}%",fill=(255,230,120))
    print(n, f"{p:.2f}%")
hoja.save(d+'/parpadeo.png')
