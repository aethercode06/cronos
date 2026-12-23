// triángulos en UV → atributos por texel. T: nt*3 índices de esquina; UV: nc*2 (en texels); A: nc*na; sale R[h*w*na], M[h*w] (1 dentro)
#include <math.h>
#include <stdint.h>
void raster(int nt,const float*uv,const float*a,int na,int w,int h,float*R,uint8_t*M){
  for(int t=0;t<nt;t++){const float*p=uv+t*6;const float*q=a+(long)t*3*na;
    float x0=p[0],y0=p[1],x1=p[2],y1=p[3],x2=p[4],y2=p[5],d=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0);if(fabsf(d)<1e-9f)continue;
    int ax=(int)floorf(fminf(x0,fminf(x1,x2)))-1,bx=(int)ceilf(fmaxf(x0,fmaxf(x1,x2)))+1,ay=(int)floorf(fminf(y0,fminf(y1,y2)))-1,by=(int)ceilf(fmaxf(y0,fmaxf(y1,y2)))+1;
    if(ax<0)ax=0;if(ay<0)ay=0;if(bx>w-1)bx=w-1;if(by>h-1)by=h-1;
    for(int y=ay;y<=by;y++)for(int x=ax;x<=bx;x++){float fx=x+.5f,fy=y+.5f,l1=((fx-x0)*(y2-y0)-(x2-x0)*(fy-y0))/d,l2=((x1-x0)*(fy-y0)-(fx-x0)*(y1-y0))/d,l0=1-l1-l2;
      if(l0<-1e-4f||l1<-1e-4f||l2<-1e-4f)continue;long o=(long)y*w+x;M[o]=1;float*r=R+o*na;for(int k=0;k<na;k++)r[k]=l0*q[k]+l1*q[na+k]+l2*q[2*na+k];}}}
