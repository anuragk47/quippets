#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#define W 6
#define H 7
#define N 42
int blk[N],vis[N],home,tot,sol[N],cur[N],cnt;long nodes,LIM=400000;int dead;
int nb[N][4],nn[N];
int ok(int p,int left){ // connectivity and dead ends
  static int st[N],se[N];memset(se,0,sizeof se);int t=0,c=0;st[t++]=p;se[p]=1;
  while(t){int x=st[--t];for(int i=0;i<nn[x];i++){int y=nb[x][i];if(!vis[y]&&!blk[y]&&!se[y]){se[y]=1;c++;if(y!=home)st[t++]=y;}}}
  if(c<left)return 0;
  for(int x=0;x<N;x++)if(!vis[x]&&!blk[x]&&x!=home){int d=0;for(int i=0;i<nn[x];i++){int y=nb[x][i];if(y==p||(!vis[y]&&!blk[y]))d++;}if(d<2)return 0;}
  return 1;}
void go(int p,int k){if(cnt>1||nodes>LIM)return;nodes++;cur[k-1]=p;if(k==tot){if(p==home){if(!cnt)memcpy(sol,cur,sizeof sol);cnt++;}return;}if(p==home)return;
  if(!ok(p,tot-k)){dead++;return;}
  for(int i=0;i<nn[p];i++){int y=nb[p][i];if(!vis[y]&&!blk[y]){vis[y]=1;go(y,k+1);vis[y]=0;}}}
int main(){srand(2027);for(int x=0;x<N;x++){int r=x/W,c=x%W;if(r)nb[x][nn[x]++]=x-W;if(r<H-1)nb[x][nn[x]++]=x+W;if(c)nb[x][nn[x]++]=x-1;if(c<W-1)nb[x][nn[x]++]=x+1;}
 int B=6,tries=0,uni=0;clock_t t0=clock();
 while(uni<5200&&tries<60000000){tries++;memset(blk,0,sizeof blk);memset(vis,0,sizeof vis);for(int i=0;i<B;){int x=rand()%N;if(!blk[x]){blk[x]=1;i++;}}
  int s;do s=rand()%N;while(blk[s]);do home=rand()%N;while(blk[home]||home==s);int d=abs(s/W-home/W)+abs(s%W-home%W);if(d<4)continue;
  int e=0,o=0;for(int x=0;x<N;x++)if(!blk[x]){if((x/W+x%W)&1)o++;else e++;}if(abs(e-o)>1)continue;
  tot=N-B;cnt=0;nodes=0;dead=0;vis[s]=1;go(s,1);if(cnt==1&&nodes<=LIM){uni++;int branch=0; // choices along the solution
   memset(vis,0,sizeof vis);int turns=0;for(int k=0;k<tot;k++){vis[sol[k]]=1;int f=0;for(int i=0;i<nn[sol[k]];i++){int y=nb[sol[k]][i];if(!vis[y]&&!blk[y]&&y!=home)f++;}if(f>1)branch++;if(k>1&&sol[k]-sol[k-1]!=sol[k-1]-sol[k-2])turns++;}
   printf("%d %d %d |",branch,turns,dead);for(int x=0;x<N;x++)putchar(blk[x]?'#':'.');printf("|");for(int k=0;k<tot;k++)printf("%d ",sol[k]);puts("");}}
 fprintf(stderr,"tries %d unique %d in %.1fs\n",tries,uni,(double)(clock()-t0)/CLOCKS_PER_SEC);}
