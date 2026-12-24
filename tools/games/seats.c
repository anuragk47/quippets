// every clue set (one per seat) that is true for the identity seating; keep those with one answer, all six clues needed
#include <stdio.h>
#include <string.h>
#include <stdint.h>
typedef struct{uint64_t b[12];}S; int P[720][6],np=0;
enum{WIN,MID,FRO,BAC,DRV,DOOR,BES,NBE,BEH,INF,OTH};
static int side(int a,int b){return a/3==b/3&&(a-b==1||b-a==1);}
static int T(int t,int s,int a){switch(t){case WIN:return s%3!=1;case MID:return s%3==1;case FRO:return s<3;case BAC:return s>2;case DRV:return s==0;case DOOR:return s==2;case BES:return side(s,a);case NBE:return !side(s,a);case BEH:return s==a+3;case INF:return s==a-3;case OTH:return s/3!=a/3;}return 0;}
typedef struct{int t,a;S s;}C; C c[6][60];int nc[6];
static S and(S x,S y){for(int i=0;i<12;i++)x.b[i]&=y.b[i];return x;} static int pop(S x){int n=0;for(int i=0;i<12;i++)n+=__builtin_popcountll(x.b[i]);return n;}
int main(){for(int k=0;k<46656;k++){int m=0,x=k,p[6];for(int i=0;i<6;i++){p[i]=x%6;m|=1<<p[i];x/=6;}if(m==63)memcpy(P[np++],p,sizeof p);}
 for(int s=0;s<6;s++)for(int t=0;t<11;t++)for(int a=0;a<(t<6?1:6);a++){if(t>=6&&a==s)continue;if(!T(t,s,a))continue;C q;q.t=t;q.a=t<6?-1:a;memset(&q.s,0,sizeof q.s);for(int k=0;k<720;k++)if(T(t,P[k][s],t<6?0:P[k][a]))q.s.b[k/64]|=1ull<<(k%64);c[s][nc[s]++]=q;}
 int i[6];long tot=0,uni=0;S all;for(int k=0;k<12;k++)all.b[k]=~0ull;all.b[11]=(1ull<<(720-704))-1;
 for(i[0]=0;i[0]<nc[0];i[0]++)for(i[1]=0;i[1]<nc[1];i[1]++)for(i[2]=0;i[2]<nc[2];i[2]++)for(i[3]=0;i[3]<nc[3];i[3]++)for(i[4]=0;i[4]<nc[4];i[4]++)for(i[5]=0;i[5]<nc[5];i[5]++){
  int ty=0,n[11]={0};for(int s=0;s<6;s++){ty|=1<<c[s][i[s]].t;n[c[s][i[s]].t]++;}tot++;
  S L[7],R=all;L[0]=all;for(int s=0;s<6;s++)L[s+1]=and(L[s],c[s][i[s]].s);if(pop(L[6])!=1)continue;uni++;int need=0;for(int s=0;s<6;s++){S X=all;for(int r=0;r<6;r++)if(r!=s)X=and(X,c[r][i[r]].s);if(pop(X)>1)need++;}for(int s=0;s<6;s++)printf("%d:%d ",c[s][i[s]].t,c[s][i[s]].a);printf("%d\n",need);}

 fprintf(stderr,"tried %ld unique %ld\n",tot,uni);}
