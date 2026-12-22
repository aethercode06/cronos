from base import *
Z="/home/claude/cronos/engine/zarek/sonidos/"
def fich(p):
    raw=subprocess.run(["ffmpeg","-v","error","-i",p,"-ac","1","-ar",str(SR),"-f","f32le","-"],capture_output=True).stdout
    return np.frombuffer(raw,np.float32).astype(np.float64)
def tono(x,k): n=int(len(x)/k); return np.interp(np.arange(n)*k,np.arange(len(x)),x)
def banda(x,a,b):
    X=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/SR); X*=1/(1+(a/np.maximum(f,1))**4)*1/(1+(f/b)**4); return np.fft.irfft(X,n=len(x))
def corta(x,a,b,fi=.01,fo=.08):
    y=x[int(a*SR):int(b*SR)].copy(); i=int(fi*SR); o=int(fo*SR); y[:i]*=np.linspace(0,1,i); y[-o:]*=np.linspace(1,0,o); return y
def pon(d,x,t,g=1.):
    i=int(t*SR); n=min(len(x),len(d)-i); d[i:i+n]+=x[:n]*g
def norm(x): return x/np.abs(x).max()
rng=np.random.default_rng(3)
# bicicleta: la cadena vieja, en bucle
bucle("bicycle_pedaling_old_chain","gw_bici",5.2,11.0,.8,-24.0)
# carrito → silla de ruedas
bucle("wheeling_a_cart","gw_carrito",5.0,15.2,1.0,-26.0,limitar=True)
# triciclo: ruedas de goma dura sobre madera (carrito, flojo) + chirrido en cada vuelta de pedal
c=banda(load("wheeling_a_cart"),120,2600); sq=load("projector_screen_handle_squeak"); T=1.17; n=int(T*4*SR); y=np.zeros(n+SR)
base=corta(c,7,7+T*4+.6,.6,.6); m=base[:n].copy(); k=int(.6*SR); m[:k]+=base[n:n+k] if len(base)>=n+k else 0
m=m/np.sqrt((m*m).mean())*.035
ch=[norm(corta(sq,.45,1.15)),norm(corta(sq,6.6,7.4)),norm(corta(sq,10.3,11.0))]
z=np.zeros(n*2)
for i in range(4):
    a=banda(tono(ch[0 if i%2==0 else 1],1.45),500,6500); b=banda(tono(ch[2],1.2),500,6000)
    pon(z,norm(a),i*T+.05,.20*(1-.12*(i==2))); pon(z,norm(b),i*T+T*.52,.13)
z=z[:n]+z[n:]
t=m+z; t=blando(t,-25.); guardar(t,"gw_triciclo",3); print("triciclo",len(t)/SR,rms_db(t))
# timbre de niño: dos golpes de campanilla pequeña (parciales no armónicos, con batido)
def golpe(f,d,g):
    N=int(d*SR); tt=np.arange(N)/SR; o=np.zeros(N)
    for r,a,de in [(1,1,1.5),(1.006,.7,1.5),(2.71,.55,2.8),(2.73,.35,2.9),(5.15,.3,5.5),(8.3,.16,10)]: o+=a*np.sin(2*np.pi*f*r*tt+rng.uniform(0,6))*np.exp(-tt*de*1.7)
    cl=rng.normal(0,1,N)*np.exp(-tt*420)*.7; return (o/3+cl*.4)*g
d=np.zeros(int(2.6*SR))
for i,(tt,g) in enumerate([(.0,.8),(.075,1.),(.15,.85),(.225,.95),(.62,.5),(.70,.62),(.78,.45)]): pon(d,golpe(1870*(1+.002*rng.normal()),1.8,g),tt+.01)
d=banda(d,500,9000); e=d.copy()
for dt,g in [(.021,.25),(.037,.2),(.061,.14),(.09,.1)]: pon(e,d,dt,g)
e*=np.concatenate([np.ones(int(1.9*SR)),np.linspace(1,0,len(e)-int(1.9*SR))]); guardar(nivel(e,p95=-17.),"gw_timbre",3)
# la bicicleta cae: golpe de hierro y madera, y la rueda que sigue girando (la cadena vieja al soltar los pedales)
r=load("bicycle_pedaling_old_chain"); L=np.zeros(int(9.5*SR)); im=lambda s:norm(fich(Z+s))
import glob
met=sorted(glob.glob(Z+"impacto_metal*.ogg")); mue=sorted(glob.glob(Z+"impacto_mueble*.ogg")); print(len(met),len(mue))
pon(L,norm(fich(met[0])),0,.8); pon(L,norm(fich(mue[0])),.0,.7); pon(L,tono(norm(fich(met[1%len(met)])),1.25),.11,.45); pon(L,tono(norm(fich(met[2%len(met)])),.85),.24,.3)
cola=corta(r,11.3,20.3,.05,3.0); pon(L,cola/np.sqrt((cola[:SR]**2).mean()),.12,.05)
guardar(nivel(L,p95=-13.),"gw_bici_cae",3)
# pelota de goma en un suelo de madera
serie("volleyball_ball_slow_bounce","gw_pelota",umbral=22.,minimo=.03,maximo=.4,hueco=.2,p95=-15.,maxn=3,despues=.2)
# loza temblando en los estantes
cer=sorted(glob.glob(Z+"impacto_ceramica*.ogg")); D=np.zeros(int(2.0*SR)); tt=.02
while tt<1.7:
    x=norm(fich(cer[rng.integers(len(cer))]))[:int(.25*SR)].copy(); x*=np.exp(-np.arange(len(x))/SR*22); pon(D,tono(x,rng.uniform(1.1,1.9)),tt,rng.uniform(.15,.5)*min(1,.3+tt)); tt+=rng.uniform(.02,.075)
guardar(nivel(D,p95=-17.),"gw_loza",3)
# cajones de madera que se abren y se cierran de golpe, por partes
