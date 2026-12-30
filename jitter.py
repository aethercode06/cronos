import time,sys
# parones de la máquina: duerme 5 ms y apunta cuándo le han despertado tarde
a=time.time()
while True:
    time.sleep(0.005); b=time.time()
    if b-a>0.03: print('%.3f %.0f'%(b,(b-a)*1000),flush=True)
    a=b
