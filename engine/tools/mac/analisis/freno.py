# El freno del procesador (add_frame_delay) y el de la pantalla (Swappy) a la vez. ¿Cuántos fotogramas llegan tarde?
import random,math,sys
def simula(hz,freno_us,seg=600,c0=8.0,ruido=0.8,picos=4.0,alto=5.0,semilla=1,inter=2):
    random.seed(semilla)
    Pr=1000.0/hz                       # un refresco, en ms
    t=0.0; objetivo_v=inter; target=0.0; delay=freno_us/1000.0
    ult=None; largos=0; n=0; durm=0.0
    while t<seg*1000:
        # freno del procesador
        if freno_us:
            target+=delay
            if t<target: durm+=target-t; t=target
            target=min(max(target,t-delay),t+delay)
        # trabajo (con picos de vez en cuando)
        c=c0+random.gauss(0,ruido)
        if random.random()<picos/60.0: c+=random.uniform(1.0,alto)
        t+=max(3.0,c)
        # Swappy: espera a que la pantalla llegue a su refresco
        v=math.floor(t/Pr)
        if v<objetivo_v: v=objetivo_v; t=v*Pr
        if ult is not None:
            n+=1
            if v-ult>inter: largos+=1
        ult=v; objetivo_v=v+inter
        t+=0.15
    return largos/seg*60, durm/max(1,n)
for hz in (119.95,120.0,120.004,120.01,120.05,120.1,120.3):
    a=simula(hz,16666); b=simula(hz,16129)
    print('pantalla a %.3f Hz · freno a 60: %.1f tarde por minuto (duerme %.1f ms) · freno a 62: %.1f (duerme %.1f)'%(hz,a[0],a[1],b[0],b[1]))
