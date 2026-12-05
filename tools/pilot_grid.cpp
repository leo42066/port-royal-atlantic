// Shortest wet path to one destination, encoded as a direction per cell.
#include <vector>
#include <cstdio>
#include <cstdlib>
#include <climits>
int main(int argc,char **v){
 int w=atoi(v[1]),h=atoi(v[2]),dst=atoi(v[3]),n=w*h;
 std::vector<unsigned char> wet(n),dir(n,255);std::vector<int> cost(n,INT_MAX);
 if(fread(wet.data(),1,n,stdin)!=size_t(n))return 1;
 std::vector<int> q[64];q[0].push_back(dst);int active=1,g=0;cost[dst]=0;dir[dst]=4;
 while(active){auto &b=q[g%64];if(b.empty()){g++;continue;}
 int p=b.back();b.pop_back();--active;if(cost[p]!=g)continue;
 for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
 int z=p+x+y*w;if(!wet[z]||!wet[p+x]||!wet[p+y*w])continue;
 int ng=g+((x&&y)?14:10)+wet[z]-1;
 if(ng<cost[z]){cost[z]=ng;dir[z]=4-x-y*3;q[ng%64].push_back(z);++active;}
 }}
 fwrite(dir.data(),1,n,stdout);
}
