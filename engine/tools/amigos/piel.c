#include <math.h>
#include <stdint.h>
/* celdas de la piel: para cada punto (en celdas) la distancia a la semilla más cercana y a la segunda */
static inline uint32_t h3(int x,int y,int z){uint32_t h=(uint32_t)x*374761393u+(uint32_t)y*668265263u+(uint32_t)z*2147483647u*3u;h=(h^(h>>13))*1274126177u;return h^(h>>16);}
void celdas(int n,const float*p,float*f1,float*f2,float*id){
 for(int i=0;i<n;i++){float x=p[3*i],y=p[3*i+1],z=p[3*i+2];int X=(int)floorf(x),Y=(int)floorf(y),Z=(int)floorf(z);float a=9,b=9;uint32_t k=0;
  for(int dx=-1;dx<2;dx++)for(int dy=-1;dy<2;dy++)for(int dz=-1;dz<2;dz++){uint32_t h=h3(X+dx,Y+dy,Z+dz);float sx=X+dx+(h&1023)/1023.f-x,sy=Y+dy+((h>>10)&1023)/1023.f-y,sz=Z+dz+((h>>20)&1023)/1023.f-z;float d=sx*sx+sy*sy+sz*sz;if(d<a){b=a;a=d;k=h;}else if(d<b)b=d;}
  f1[i]=sqrtf(a);f2[i]=sqrtf(b);id[i]=(k>>5&255)/255.f;}}
