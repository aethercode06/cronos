// Tela en tubo (M anillos × S) por posiciones: hilos a lo largo que sobran, vuelta casi justa, sesgo y doblado; choca con el brazo (radio r0 alrededor de la línea C).
#include <math.h>
#include <stdlib.h>
typedef double R; typedef struct{int a,b;R l,k;}E;
static void par(R*x,const R*w,const E*e,R f){R*p=x+3*e->a,*q=x+3*e->b,d[3]={q[0]-p[0],q[1]-p[1],q[2]-p[2]};R n=sqrt(d[0]*d[0]+d[1]*d[1]+d[2]*d[2])+1e-12,s=w[e->a]+w[e->b];if(s<=0)return;R c=(n-e->l)/n/s*e->k*f;
  for(int i=0;i<3;i++){p[i]+=w[e->a]*c*d[i];q[i]-=w[e->b]*c*d[i];}}
void tubo(int M,int S,R*x,const R*w,const R*C,const R*F1,const R*F2,const R*T,const R*r0,const R*largo,const R*vuelta,const R*g,int pasos,int it,R kb,R kf,R ka,int seed){R*p0=malloc(3*M*S*sizeof(R));for(int i=0;i<3*M*S;i++)p0[i]=x[i];
  int n=M*S,m=0;E*e=malloc(sizeof(E)*n*12);R*v=calloc(3*n,sizeof(R)),*o=malloc(3*n*sizeof(R));srand(seed);
#define I(i,j) ((i)*S+(((j)%S)+S)%S)
#define D(a,b) sqrt((x[3*(a)]-x[3*(b)])*(x[3*(a)]-x[3*(b)])+(x[3*(a)+1]-x[3*(b)+1])*(x[3*(a)+1]-x[3*(b)+1])+(x[3*(a)+2]-x[3*(b)+2])*(x[3*(a)+2]-x[3*(b)+2]))
#define ADD(A,B,L,K) {int a_=A,b_=B;e[m].a=a_;e[m].b=b_;e[m].l=(L);e[m].k=K;m++;}
  for(int i=0;i<M;i++)for(int j=0;j<S;j++){R la=largo[i],lb=vuelta[i];int a=I(i,j);
    if(i<M-1)ADD(a,I(i+1,j),D(a,I(i+1,j))*la,1.)
    ADD(a,I(i,j+1),D(a,I(i,j+1))*lb,1.)
    if(i<M-1){R u=D(a,I(i+1,j))*la,c=D(a,I(i,j+1))*lb;ADD(a,I(i+1,j+1),sqrt(u*u+c*c),.35)ADD(I(i,j+1),I(i+1,j),sqrt(u*u+c*c),.35)}
    if(i<M-2)ADD(a,I(i+2,j),D(a,I(i+2,j))*la,kb)
    if(i<M-4)ADD(a,I(i+4,j),D(a,I(i+4,j))*la,kf)
    ADD(a,I(i,j+2),D(a,I(i,j+2))*lb,kb*.6)}
  R*e0=malloc(m*sizeof(R)),*ek=malloc(m*sizeof(R));for(int c=0;c<m;c++){e0[c]=e[c].l;ek[c]=e[c].l/D(e[c].a,e[c].b);}
  R dt=1./60;for(int i=0;i<n;i++)for(int k=0;k<3;k++)x[3*i+k]+=w[i]*((rand()/(R)RAND_MAX)-.5)*.0012;
  for(int s=0;s<pasos;s++){R cr=s<pasos*.6?(R)s/(pasos*.6):1;for(int c=0;c<m;c++)e[c].l=e0[c]*(1+(cr-1)*(1-1/ek[c]));for(int i=0;i<3*n;i++)o[i]=x[i];
    for(int i=0;i<n;i++)if(w[i]>0)for(int k=0;k<3;k++){v[3*i+k]=(v[3*i+k]+g[k]*dt)*.93;x[3*i+k]+=v[3*i+k]*dt;}
    for(int q=0;q<it;q++){if(q&1)for(int c=0;c<m;c++)par(x,w,e+c,.85);else for(int c=m-1;c>=0;c--)par(x,w,e+c,.85);
      if(q%3==2||q==it-1)for(int i=0;i<n;i++)if(w[i]>0){int h0=i/S,b=h0;R bd=1e9;for(int k=h0-6;k<=h0+6;k++){if(k<0||k>=M)continue;R d=0;for(int z=0;z<3;z++){R t=x[3*i+z]-C[3*k+z];d+=t*t;}if(d<bd){bd=d;b=k;}}
        R d[3],al=0;for(int z=0;z<3;z++){d[z]=x[3*i+z]-C[3*b+z];al+=d[z]*T[3*b+z];}R a1=0,a2=0;for(int z=0;z<3;z++){d[z]-=al*T[3*b+z];a1+=d[z]*F1[3*b+z];a2+=d[z]*F2[3*b+z];}
        R r=sqrt(a1*a1+a2*a2)+1e-9,th=atan2(a2,a1)/(2*M_PI)*S;if(th<0)th+=S;int j=(int)th;R t=th-j,rm=r0[b*S+j%S]*(1-t)+r0[b*S+(j+1)%S]*t;
        R mx=rm+.021;if(r>mx){R f=(mx-r)/r*.5;for(int z=0;z<3;z++)x[3*i+z]+=d[z]*f;}if(r<rm){R f=(rm-r)/r;for(int z=0;z<3;z++)x[3*i+z]+=d[z]*f;for(int z=0;z<3;z++)o[3*i+z]+=(x[3*i+z]-o[3*i+z])*.92;}}}
    for(int i=0;i<n;i++)if(w[i]>0){int k=i/S;R d=0;for(int z=0;z<3;z++)d+=(p0[3*i+z]-x[3*i+z])*T[3*k+z];for(int z=0;z<3;z++)x[3*i+z]+=d*ka*T[3*k+z];}
    for(int i=0;i<3*n;i++)v[i]=(x[i]-o[i])/dt;}
  free(e);free(v);free(o);}
