"""Bake pilot approaches from qa/berth_survey.gd in a 0.5.1 game pack.
Usage: python tools/merchant_berths.py SURVEY_DIR (numpy, scipy).
Local +x goes seaward across the T. Preserve the player berth and static hull.
"""
import sys,json,math,heapq
from pathlib import Path
import numpy as np
from scipy.ndimage import distance_transform_edt
d=Path(sys.argv[1])
ports,lanes=json.load(open(d/'survey.json'))
depths=[]
with open(d/'depth.bin','rb') as f:
 for i in range(len(ports)):
  n=1041 if i==13 else 241
  depths.append(np.fromfile(f,np.float32,n*n).reshape(n,n))
hulls=json.load(open('game/data/hull_outlines.json'))
def unit(v):return v/max(np.linalg.norm(v),.00001)
def length(p):return np.linalg.norm(np.diff(p,axis=0),axis=1).sum()
def line(a,b):return np.linspace(a,b,max(2,math.ceil(np.linalg.norm(a-b)/2)+1))
def simplify(path,clear):
 out=[path[0]]
 while len(path)>1:
  j=len(path)-1
  while j>1 and not clear(path[0],path[j]):j-=1
  out.append(path[j]);path=path[j:]
 return out
def round_path(p,rad):
 p=np.array(p)
 out=[p[0]]
 for a,b,c in zip(p,p[1:],p[2:]):
  if np.linalg.norm(b-a)<.01 or np.linalg.norm(c-b)<.01:continue
  u=unit(b-a);v=unit(c-b)
  if u@v>.999999:continue
  delta=min(rad, np.linalg.norm(b-a)*.45,np.linalg.norm(c-b)*.45)
  for t in np.linspace(0,1,7):out.append(b-delta*u*(1-t)**2+delta*v*t*t)
 return np.array(out+[p[-1]])
extensions={}
# Give the shallow yards a working finger into deeper water. Extend only the
# seaward end. Keep all original town services and the T dock.
for idx in [2,18,19,20,22,23,26,38,43,28,30,31,33,36,37,39,40,42,44,47]:
 port=ports[idx];D=depths[idx];C=len(D)//2
 x0,x1,z,w=min(port['piers'],key=lambda p:abs(p[2]))
 zc=round(z/3)+C
 maxkind=max(np.max(abs(np.array(hulls[int(key.split('/')[1])])[:,1])) for key in lanes if idx in map(int,key.split('/')[0].split('-')))
 for x in range(round(x1)+3,220,3):
  xc=round(x/3)+C
  if D[zc-4:zc+5,xc:xc+10].max() < -3.2:
   tip=x+min(22,maxkind+4)
   port['piers'].append([x1,tip,z,w])
   extensions[str(idx)]=[x1,tip,z,w]
   break
json.dump(extensions,open('game/data/merchant_piers.json','w'))
def approach(idx,kind,path):
 port=ports[idx];c=math.cos(port['angle']);s=math.sin(port['angle'])
 rot=np.array([[c,-s],[s,c]])
 local=(path-port['p'])@rot
 D=depths[idx];C=len(D)//2
 def cell(x):return np.rint(x/3).astype(int)+C
 def sample(field,p):
  k=cell(p).clip(0,2*C);return field[k[...,1],k[...,0]]
 hull=np.array(hulls[kind])
 beam=max(np.max(abs(hull[:,0])),[1.65,1.3,2.88,3.5,4.4,4.5,4.][kind])
 reach=np.max(abs(hull[:,1]))
 draft=[1.,.85,1.4,1.8,2.,2.1,2.][kind]
 rects=[[-port['L']-8,-2.3,-3.1,2.3],[-5.87,-12.2,-2.13,12.2],[-2,-21,10,21]]
 for x0,x1,z,w in port['piers']:rects.append([x0-.12,z-w*.5,x1+.12,z+w*.5])
 if port['static'][0]!=port['static'][2]:rects.append(port['static'])
 mask=D< -draft
 X=(np.arange(2*C+1)-C)*3
 for x,y,xx,yy in rects:
  mask[np.ix_((X>=y-1.5)&(X<=yy+1.5),(X>=x-1.5)&(X<=xx+1.5))]=False
 clearance=3*distance_transform_edt(mask)
 # Splice after leaving the harbor. Interpolate a long first offshore edge.
 seam=local[0];k=1
 if np.linalg.norm(seam)<220:
  for j in range(1,len(local)):
   if np.linalg.norm(local[j])>220:
    seg=line(local[j-1],local[j]);seam=seg[np.argmax(np.linalg.norm(seg,axis=1)>220)];k=j;break
 choices=[]
 def add(at,axis,post,label,priority):
  at=np.array(at);axis=np.array(axis);lateral=np.abs(axis[::-1])
  for pull in [reach+19,reach+32,reach+50]:
   pivot=at+axis*pull
   if sample(clearance,pivot)<reach+1.:continue
   end=at-reach*axis;fin=pivot+axis*reach
   lower=np.minimum(end,fin)-beam*lateral;upper=np.maximum(end,fin)+beam*lateral
   if any(lower[0]<xx and upper[0]>x and lower[1]<yy and upper[1]>y for x,y,xx,yy in rects):continue
   linepts=line(end,fin)
   if any(np.max(sample(D,linepts+b*lateral))>-draft for b in [-beam,0,beam]):continue
   choices.append((priority+np.linalg.norm(at)*.16+np.linalg.norm(pivot-seam)*.03+pull*.04,at,axis,pivot,np.array(post),label))
   break
 for x0,x1,z,w in port['piers']:
  for side in [1,-1]:
   for off in [-min(6,reach*.45),0,reach*.38]:
    add([x1+off,z+side*(w*.5+beam+.45)],[1.,0.],[x1-.5,z+side*w*.5],'finger',off*.3)
  for side in [1,-1]:
   add([x1+beam+.6,z],[0.,side],[x1,z],'pier head',8)
 for side in [1,-1]:
  add([-5.87-beam-.5,side*(3.+reach)],[0.,side],[-5.75,side*11.8],'inner T',3)
 def find(start,margin):
  good=clearance>=margin
  def ok(a,b):return np.all(sample(good,line(a,b)))
  if not sample(good,seam):return
  if ok(start,seam):return [start,seam]
  src=tuple(cell(start));dst=tuple(cell(seam));q=[(0.,0.,src)];cost={src:0.};prev={}
  while q:
   _,g,node=heapq.heappop(q)
   if node==dst:
    path=[seam]
    while node!=src:
     node=prev[node];path.append((np.array(node)-C)*3.)
    path[-1]=start
    return simplify(path[::-1],ok)
   if g>cost[node]:continue
   x,y=node
   for dx,dy in [(1,0),(0,1),(-1,0),(0,-1),(1,1),(-1,-1),(-1,1),(1,-1)]:
    a,b=x+dx,y+dy
    if a<0 or b<0 or a>2*C or b>2*C or not good[b,a]:continue
    v=g+math.hypot(dx,dy)
    if cost.get((a,b),1e6)<=v:continue
    cost[a,b]=v;prev[a,b]=node;heapq.heappush(q,(v+math.hypot(a-dst[0],b-dst[1]),v,(a,b)))
 for margin in [reach+2,beam+6,beam+2]:
  for score,at,axis,pivot,post,label in sorted(choices,key=lambda x:x[0])[:5]:
   route=find(pivot,margin)
   if route is None:continue
   tr=lambda p:p@rot.T+port['p']
   return (np.vstack([tr(at),tr(np.array(route)),path[k:]]),{'warp':round(float(np.linalg.norm(pivot-at)),3),'post':tr(post).round(3).tolist(),'dock':label,'margin':round(float(margin),1)})
 raise ValueError((port['name'],kind,len(choices),sample(clearance,seam)))
def river(path):
 # Existing lane ends across the divide. Follow the Delaware to a point
 # already on that lane, using the coarser estuary survey.
 D=np.fromfile(d/'bay.bin',np.float32).reshape(1201,1201)
 good=12*distance_transform_edt(D<-1.6)>=24
 origin=np.array(ports[13]['p'])
 def cell(x):return np.rint((x-origin)/12).astype(int)+600
 def clear(a,b):
  c=cell(line(a,b));return good[c[:,1],c[:,0]].all()
 dests={tuple(cell(p)):i for i,p in enumerate(path) if np.max(abs(p-origin))<7100}
 src=(600,600);q=[(0.,src)];prev={};cost={src:0.}
 while q:
  g,node=heapq.heappop(q)
  if node in dests:
   k=dests[node];tail=[path[k]]
   while node!=src:
    node=prev[node];tail.append(origin+12.*(np.array(node)-600))
   return np.vstack([simplify(tail[::-1],clear),path[k+1:]])
  if g>cost[node]:continue
  x,y=node
  for dx,dy in [(1,0),(0,1),(-1,0),(0,-1),(1,1),(-1,-1),(1,-1),(-1,1)]:
   a,b=x+dx,y+dy
   if a<0 or b<0 or a>1200 or b>1200 or not good[b,a]:continue
   v=g+math.hypot(dx,dy)
   if cost.get((a,b),1e6)<=v:continue
   cost[a,b]=v;prev[a,b]=node;heapq.heappush(q,(v,(a,b)))
 raise RuntimeError('river')
result={}
for key,v in lanes.items():
 i,j=map(int,key.split('/')[0].split('-'));kind=int(key.split('/')[1])
 if i==13:v=river(np.array(v))
 if j==13:v=river(np.array(v)[::-1])[::-1]
 try:
  p,start=approach(i,kind,np.array(v));p,end=approach(j,kind,p[::-1]);p=p[::-1]
  # Stop at both pivot stations. Round intermediate course changes.
  mid=round_path(p[1:-1],23)
  result[key]=[np.vstack([p[0],mid,p[-1]]).round(3).tolist(),start,end]
 except ValueError as e: print(key,e,flush=True)
print('built',len(result),'of',len(lanes),flush=True)
json.dump(result,open('game/data/merchant_berths.json','w'),separators=(',',':'))
