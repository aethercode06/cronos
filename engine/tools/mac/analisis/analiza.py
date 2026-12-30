import sys,csv,bisect,collections,statistics as st
f=sys.argv[1]; par=sys.argv[2] if len(sys.argv)>2 else None
r=list(csv.DictReader(open(f,encoding='utf8',errors='replace'),delimiter=';'))
for x in r:
    for k in x:
        if k not in('fase','notas'):
            try: x[k]=float(x[k])
            except: x[k]=0.0
print(len(r),'fotogramas en',round(r[-1]['hora']-r[0]['hora'],1),'s')
ms=sorted(x['ms'] for x in r); n=len(ms)
print('mediana %.1f p90 %.1f p95 %.1f p99 %.1f peor %.0f'%(ms[n//2],ms[n*90//100],ms[n*95//100],ms[n*99//100],ms[-1]))
L=[x for x in r if x['ms']>max(30,ms[n//2]*1.9)]
print('largos',len(L), 'por segundo %.1f'%(len(L)/(r[-1]['hora']-r[0]['hora'])))
par_h=[]
if par:
    for l in open(par):
        a=l.split()
        if len(a)==2: par_h.append((float(a[0]),float(a[1])))
    hs=[a for a,b in par_h]
    def cerca(h,m):
        i=bisect.bisect_left(hs,h-m/1000-0.03); return any(h-m/1000-0.03<=hs[j]<=h+0.05 for j in range(i,min(len(hs),i+4)))
    print('parones de la máquina',len(par_h),'· largos que coinciden con uno',sum(cerca(x['hora'],x['ms']) for x in L))
cols=['juego','aplazado','antes','dibujar','luego','fisica','cpu','prepara','gpu','llamadas','triangulos','llamadas_s','triangulos_s','pasos']
def med(l,c): 
    v=sorted(x[c] for x in l); return v[len(v)//2] if v else 0
N=[x for x in r if x['ms']<ms[n//2]*1.3]
print('%-13s %10s %10s'%('','normales','largos'))
for c in cols: print('%-13s %10.2f %10.2f'%(c,med(N,c),med(L,c)))
# qué parte se lleva lo de más
base={c:med(N,c) for c in ['juego','aplazado','antes','dibujar','luego']}
cu=collections.Counter()
for x in L: cu[max(base,key=lambda c:x[c]-base[c])]+=1
print('lo de más se va en',dict(cu))
d=[round((L[i+1]['hora']-L[i]['hora'])*1000) for i in range(len(L)-1)]
h=collections.Counter(min(2000,x//25*25) for x in d); print('entre largo y largo (ms):',[(k,h[k]) for k in sorted(h)][:40])
no=collections.Counter(); 
for x in L: no[x['notas']]+=1
print('notas',no.most_common(8))
for x in sorted(L,key=lambda x:-x['ms'])[:12]: print({k:(round(x[k],1) if isinstance(x[k],float) else x[k]) for k in ['hora','ms','juego','aplazado','antes','dibujar','luego','fisica','cpu','gpu','llamadas','triangulos','llamadas_s','fase','notas']})
