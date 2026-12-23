/* Faldón abierto por delante (abrigo, delantal): tela de verdad (posiciones con restricciones) que choca con las piernas. La llama animar.py. abierta = 1: la última columna no se une con la primera.
   anclas nf·nc·3 (cintura) y su bajada nf·nc·3, cápsulas nf·ncap·8 (a, ra, b, rb), reposo nr·nc·3; sale nf·nr·nc·3 */
#include <math.h>
#include <string.h>
#include <stdlib.h>
typedef float R;
static int NC, NR, AB; static R *x, *v, *w;
#define P(r,c) (x+3*((r)*NC+(((c)+NC)%NC)))
static void une(R*a, R*b, R wa, R wb, R L, R k, int soloestira){
    R d[3]={b[0]-a[0],b[1]-a[1],b[2]-a[2]}; R l=sqrtf(d[0]*d[0]+d[1]*d[1]+d[2]*d[2])+1e-9f; if((soloestira==1&&l<L)||(soloestira==2&&l>L)||wa+wb<=0)return; R q=k*(l-L)/l/(wa+wb);
    for(int i=0;i<3;i++){a[i]+=wa*q*d[i];b[i]-=wb*q*d[i];} }
static void caps(R*p, const R*c, int n, R ex, const R*ant, R roz){
    for(int i=0;i<n;i++,c+=8){ R e[3]={c[4]-c[0],c[5]-c[1],c[6]-c[2]}, d[3]={p[0]-c[0],p[1]-c[1],p[2]-c[2]}; R ee=e[0]*e[0]+e[1]*e[1]+e[2]*e[2]+1e-9f; R t=(d[0]*e[0]+d[1]*e[1]+d[2]*e[2])/ee; t=t<0?0:t>1?1:t; R r=c[3]+(c[7]-c[3])*t+ex;
        R q[3]={d[0]-t*e[0],d[1]-t*e[1],d[2]-t*e[2]}; R l=sqrtf(q[0]*q[0]+q[1]*q[1]+q[2]*q[2])+1e-9f; if(l<r){ R k=(r-l)/l; for(int j=0;j<3;j++)p[j]+=k*q[j]; if(ant)for(int j=0;j<3;j++)p[j]-=roz*(p[j]-ant[j]); } } }
void tela(int nf,int nr,int nc,int ncap,const R*anc,const R*cap,const R*rep,const R*g,R suelo,int vueltas,int previo,R*sal,int abierta){
    AB=abierta;    NC=nc;NR=nr;int n=nr*nc; x=malloc(n*12);v=malloc(n*12);w=malloc(n*4); R*a0=malloc(n*12); int sub=10,it=10; R h=1.f/30/sub;
    const R*Q=rep; 
#define D0(a,b) ({R s=0;for(int i=0;i<3;i++){R u=Q[3*(a)+i]-Q[3*(b)+i];s+=u*u;}sqrtf(s);})
#define I(r,c) ((r)*nc+(((c)+nc)%nc))
    for(int i=0;i<n;i++)w[i]=i<2*nc?0:1; memcpy(x,rep,n*12); memset(v,0,n*12);
    for(int r=0;r<nr;r++)for(int c=0;c<nc;c++)for(int j=0;j<3;j++)x[3*I(r,c)+j]=anc[3*c+j]+(r?rep[3*I(r,c)+j]-rep[3*c+j]:0);
    R*ca=malloc(ncap*32); int tot=previo+nf*vueltas;
    for(int F=0;F<tot;F++){ int f=F<previo?0:(F-previo)%nf; int f0=F<previo?0:(f>0?f-1:(vueltas>1&&F>previo?nf-1:0));
        for(int s=0;s<sub;s++){ R u=(s+1.f)/sub; memcpy(a0,x,n*12);
            for(int k=0;k<ncap*8;k++)ca[k]=cap[f0*ncap*8+k]*(1-u)+cap[f*ncap*8+k]*u;
            for(int i=0;i<n;i++)if(w[i]>0)for(int j=0;j<3;j++){v[3*i+j]=(v[3*i+j]+g[j]*h)*.9955f;x[3*i+j]+=v[3*i+j]*h;}
            for(int r=0;r<2;r++)for(int c=0;c<nc;c++)for(int j=0;j<3;j++)x[3*I(r,c)+j]=anc[(f0*2*nc+r*nc+c)*3+j]*(1-u)+anc[(f*2*nc+r*nc+c)*3+j]*u;
            for(int q=0;q<it;q++){
                for(int r=0;r<nr-1;r++)for(int c=0;c<nc;c++)une(P(r,c),P(r+1,c),w[I(r,c)],w[I(r+1,c)],D0(I(r,c),I(r+1,c)),1,0);
                for(int r=2;r<nr;r++){ for(int c=0;c<nc;c++){ R L=D0(I(r,c),I(r,c+1)); R p=r/(R)(nr-1); if(AB&&c+1>=nc)continue; une(P(r,c),P(r,c+1),w[I(r,c)],w[I(r,c+1)],L*(1.14f+.50f*p),1,1); une(P(r,c),P(r,c+1),w[I(r,c)],w[I(r,c+1)],L*.62f,.2f,2);   /* los pliegues ceden */
                    if(AB&&c+2>=nc)continue; une(P(r,c),P(r,c+2),w[I(r,c)],w[I(r,c+2)],D0(I(r,c),I(r,c+2))*.85f,.03f,2); } }
                for(int r=0;r<nr-1;r++)for(int c=0;c<nc;c++){ if(AB&&c+1>=nc)continue; une(P(r,c),P(r+1,c+1),w[I(r,c)],w[I(r+1,c+1)],D0(I(r,c),I(r+1,c+1)),.03f,0); une(P(r,c+1),P(r+1,c),w[I(r,c+1)],w[I(r+1,c)],D0(I(r,c+1),I(r+1,c)),.03f,0); }
                for(int r=0;r<nr-2;r++)for(int c=0;c<nc;c++)une(P(r,c),P(r+2,c),w[I(r,c)],w[I(r+2,c)],D0(I(r,c),I(r+2,c)),.002f,2);
                for(int i=0;i<n;i++)if(w[i]>0){ caps(x+3*i,ca,ncap,0,q==it-1?a0+3*i:0,.25f); if(x[3*i+2]<suelo){x[3*i+2]=suelo;if(q==it-1){x[3*i]+=(a0[3*i]-x[3*i])*.45f;x[3*i+1]+=(a0[3*i+1]-x[3*i+1])*.45f;}} } }
            for(int i=0;i<n*3;i++){v[i]=(x[i]-a0[i])/h; if(v[i]>9)v[i]=9; if(v[i]<-9)v[i]=-9;} }
        if(F>=tot-nf)memcpy(sal+(size_t)(F-(tot-nf))*n*3,x,n*12); }
    free(x);free(v);free(w);free(a0);free(ca); }
