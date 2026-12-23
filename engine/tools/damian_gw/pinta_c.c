// rasterizador pequeño: triángulos con color por vértice, luz de lado y profundidad. gcc -O3 -shared -fPIC
#include <math.h>
#include <string.h>
// V: x,y (píxeles), z (cuanto menor, más cerca); C: color ya iluminado 0-255
void pinta(int W,int H,int nt,const int*T,const float*V,const float*C,unsigned char*im,float*zb){
  for(int t=0;t<nt;t++){const float*a=V+3*T[3*t],*b=V+3*T[3*t+1],*c=V+3*T[3*t+2];const float*ca=C+3*T[3*t],*cb=C+3*T[3*t+1],*cc=C+3*T[3*t+2];
    float d=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1]); if(fabsf(d)<1e-6f)continue; d=1/d;
    int x0=floorf(fminf(a[0],fminf(b[0],c[0]))),x1=ceilf(fmaxf(a[0],fmaxf(b[0],c[0]))),y0=floorf(fminf(a[1],fminf(b[1],c[1]))),y1=ceilf(fmaxf(a[1],fmaxf(b[1],c[1])));
    if(x0<0)x0=0;if(y0<0)y0=0;if(x1>=W)x1=W-1;if(y1>=H)y1=H-1;
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){float px=x+.5f,py=y+.5f;float u=((b[1]-c[1])*(px-c[0])+(c[0]-b[0])*(py-c[1]))*d,v=((c[1]-a[1])*(px-c[0])+(a[0]-c[0])*(py-c[1]))*d,w=1-u-v;
      if(u<0||v<0||w<0)continue;float z=u*a[2]+v*b[2]+w*c[2];int i=y*W+x;if(z>=zb[i])continue;zb[i]=z;for(int k=0;k<3;k++){float q=u*ca[k]+v*cb[k]+w*cc[k];im[3*i+k]=q<0?0:q>255?255:q;}}}}

// como pinta, pero guarda qué triángulo se ve en cada píxel y si se le ve la cara de dentro (signo): im = id de triángulo+1, negativo = del revés
void quien(int W,int H,int nt,const int*T,const float*V,int*id,float*zb){
  for(int t=0;t<nt;t++){const float*a=V+3*T[3*t],*b=V+3*T[3*t+1],*c=V+3*T[3*t+2];
    float d=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1]); if(fabsf(d)<1e-6f)continue; int s=d>0?1:-1; d=1/d;
    int x0=floorf(fminf(a[0],fminf(b[0],c[0]))),x1=ceilf(fmaxf(a[0],fmaxf(b[0],c[0]))),y0=floorf(fminf(a[1],fminf(b[1],c[1]))),y1=ceilf(fmaxf(a[1],fmaxf(b[1],c[1])));
    if(x0<0)x0=0;if(y0<0)y0=0;if(x1>=W)x1=W-1;if(y1>=H)y1=H-1;
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){float px=x+.5f,py=y+.5f;float u=((b[1]-c[1])*(px-c[0])+(c[0]-b[0])*(py-c[1]))*d,v=((c[1]-a[1])*(px-c[0])+(a[0]-c[0])*(py-c[1]))*d,w=1-u-v;
      if(u<0||v<0||w<0)continue;float z=u*a[2]+v*b[2]+w*c[2];int i=y*W+x;if(z>=zb[i])continue;zb[i]=z;id[i]=s*(t+1);}}}
