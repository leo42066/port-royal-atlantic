"""Bake chart, heightfield and pilot mesh in the established sea-metre projection.
Inputs are NOAA ETOPO1 and the original Americas survey. Port placement is game-scale.
"""
import json,zlib,zipfile,csv,math,hashlib
from pathlib import Path
import numpy as np
from scipy import ndimage as nd
from scipy.sparse import coo_matrix,csgraph
from PIL import Image
d=Path('game/globe');d.mkdir(exist_ok=True)
def out(file,data): (d/file).write_text(json.dumps(data,separators=(',',':'),ensure_ascii=False))
def comp(file,a): (d/file).write_bytes(zlib.compress(a.tobytes(),3))
a=json.load(open('game/data/atlas.json'))
ports=a['ports']+json.load(open('game/americas/ports.json'))
with zipfile.ZipFile('game/americas/routes.zip') as z: paths={**a['routes'],**json.loads(z.read('paths'))}
old=np.frombuffer(zlib.decompress(Path('game/americas/horizon.bin').read_bytes()),'<f2').reshape(5121,3329)
origin=np.array([-207684,-270540]);W=7500;H=5250
dx,dy=((np.array(a['origin'])-origin)/96).astype(int)
def project(lat,lon):
 return np.array([152270+2000*lon,34530-2000*np.degrees(np.arcsinh(np.tan(np.radians(lat)))) if lat>=10 else 14428+(10-lat)*2224])
def pos(x,y):return origin+96*np.array([x,y])
def grid(point):return (np.array(point)-origin)/96
xs=origin[0]+np.arange(W+1)*96;ys=origin[1]+np.arange(H+1)*96
lon=(xs-152270)/2000;lat=np.where(ys<14428,np.degrees(np.arctan(np.sinh(np.radians((34530-ys)/2000)))),10-(ys-14428)/2224)
file=Path('.cache/global/relief.zip')
assert hashlib.sha256(file.read_bytes()).hexdigest()=='877cbe01350b009583fd3b9c5ea4231e269484fbdaeb513b17b3a1bfdccce1ce'
with zipfile.ZipFile(file) as z: raw=np.frombuffer(z.read('etopo1_ice_g_i2.bin'),'<i2').reshape(10801,21601)
h=raw[(np.clip(90-lat,0,180)*60).astype(int)[:,None],((lon+180)*60).astype(int)[None,:]%21600].astype('f4');del raw
h=np.where(h<0,np.maximum(-30,h*.35-4),np.maximum(2,h*.068+2))
h=nd.gaussian_filter(h,.53)
import hydrography
old=hydrography.region(old,np.array(a['origin']))
h[dy:dy+2561,dx:dx+1665]=old[::2,::2]
surveyed=hydrography.surveyed_mask(h.shape,origin,96.)
hydrography.carve(h,surveyed)
# Both sides of the Baltic coastline matter. Elevation rounding alone can turn
# low-lying coastal land into open water. Keep the surveyed Neva approach wet.
window=np.ix_((lat>58.36)&(lat<60.89),(lon>20.51)&(lon<30.49))
bay=h[window]
bay[surveyed[window]==0]=np.maximum(2.5,bay[surveyed[window]==0])
h[window]=bay
del surveyed
islets=hydrography.surveyed_mask(h.shape,origin,96.,islands=True)
np.maximum(h,3.,out=h,where=islets>0)
del islets
# Game-scale channels preserve narrow passages that disappear at ocean-chart resolution.
channels=[
 [(31.38,32.32),(30.84,32.32),(30.58,32.30),(30.44,32.38),(30.30,32.44),(30.17,32.57),(29.95,32.55),(29.78,32.56)],
 [(40.9,28.99),(41.04,29.00),(41.12,29.08),(41.25,29.12)],
 [(40.00,26.05),(40.10,26.35),(40.20,26.39),(40.47,26.76)],
 [(55.48,12.72),(55.76,12.73),(56.17,12.55)],
 [(51.50,-.07),(51.5,.15),(51.45,.35),(51.49,.5),(51.48,.74),(51.54,.9),(51.55,1.22)],
 [(23.10,113.28),(22.98,113.46),(22.84,113.55),(22.54,113.65),(22.23,113.77),(22.15,113.81)],
 [(37.80,-122.39),(37.82,-122.48),(37.78,-122.65)]
]
def cut():
 for line in channels:
  for start,end in zip(line,line[1:]):
   u=grid(project(*start));v=grid(project(*end))
   for p in np.linspace(u,v,max(2,math.ceil(np.linalg.norm(u-v)*2))):
    x,y=np.rint(p).astype(int);rr=(np.arange(y-3,y+4)[:,None]-p[1])**2+(np.arange(x-3,x+4)-p[0])**2
    tile=h[y-3:y+4,x-3:x+4];tile[:]=np.minimum(tile,np.maximum(-16,(rr-3.8)*9))
cut()
def mask():
 return (h[:-1,:-1]<-1)&(h[1:,:-1]<-1)&(h[:-1,1:]<-1)&(h[1:,1:]<-1)
def ocean(m):
 ids,n=nd.label(m)
 return ids==np.argmax(np.bincount(ids.ravel())[1:])+1
wet=ocean(mask())
goods=['timber','cloth','wine','hides','cotton','ginger','ceramics','beef','provisions','flour','sugar','cocoa']
styles=['boston','london','cadiz','elmina','zanzibar','muscat','kochi','guangzhou','nagasaki','honolulu']
towns=json.load(open('game/data/cities.json'))
patches=[]
report=[]
# Preserve a level apron and produce deep water forward of the piers. Blend back to
# topography further inland. The same stamp is sampled at 12 m in the live harbor.
def grade(ground,xx,zz,p):
 ang=p['angle'];cs,sn=math.cos(ang),math.sin(ang)
 u=cs*(xx-p['p'][0])+sn*(zz-p['p'][1]);v=cs*(zz-p['p'][1])-sn*(xx-p['p'][0])
 L=towns[p['template']]['L']
 hh=1.27-19*np.clip((u+L+4)/26,0,1)
 blend=np.clip((380-np.abs(v))/130,0,1)*np.clip((310-u)/110,0,1)*np.clip((u+460)/120,0,1)
 blend=blend**2*(3-2*blend)
 return ground*(1-blend)+hh*blend
for row in csv.DictReader(open('tools/world_calls.csv')):
 lt,ln=float(row['latitude']),float(row['longitude']);name=row['name']
 guess=grid(project(lt,ln));x,y=np.rint(guess).astype(int)
 ry,rx=np.nonzero(wet[y-75:y+76,x-75:x+76]);xy=np.c_[rx+x-75,ry+y-75]+.5
 assert len(xy),name
 costs=np.linalg.norm(xy-guess,axis=1)
 existing=grid([t['p'] for t in ports])
 for prev in existing[np.linalg.norm(existing-guess,axis=1)<20]:
  costs+=np.maximum(0,10.-np.linalg.norm(xy-prev,axis=1))*9
 # Find an orientation with land behind and water ahead. Use a modest offset
 # for small islands that would vanish in a coarse bathymetry.
 best=(np.inf,None,0)
 for angle in np.arange(24)*math.pi/12:
  normal=np.array([math.cos(angle),math.sin(angle)])
  vals=costs.copy()
  for k in [-3,-2,2,3,4]:
   xx,yy=np.rint(xy+normal*k).astype(int).T;xx%=W
   vals+=np.where((h[yy,xx]>0) if k<0 else (h[yy,xx]<-3),0,1.5 if k<0 else 4.)
  j=np.argmin(vals)
  if vals[j]<best[0]:best=(vals[j],xy[j],angle)
 _,q,angle=best
 # Existing careers store berth-relative coordinates in this harbor frame.
 if name=='Helsinki':
  q=grid([202188.,-116892.]);angle=math.pi/3
 style=row['style'];template=[15,11,3,2,7,8,5,3,5,2][styles.index(style)]
 port=dict(name=name,lon=ln,lat=lt,p=pos(*q).tolist(),angle=angle,template=template,style=style,export_good=goods[len(ports)%len(goods)])
 if port['export_good'] not in a['items']:port['export_good']='timber'
 ports.append(port)
 x,y=q.astype(int);r=np.s_[y-8:y+9,x-8:x+9]
 h[r]=grade(h[r],xs[x-8:x+9][None,:],ys[y-8:y+9][:,None],port)
 report.append([name,round(np.linalg.norm(q-guess)*96)])
print('LARGEST HARBOR OFFSETS',sorted(report,key=lambda s:s[1],reverse=True)[:6])
h[:,-1]=h[:,0]
# Local 12 m fields around all new towns. Place the port centre at the middle sample.
for p in ports[49:]:
 x,y=grid(p['p']);u,v=np.meshgrid(np.arange(-64,65)/8+x,np.arange(-64,65)/8+y)
 hh=nd.map_coordinates(h,[v,u],order=1)
 hh=grade(hh,u*96+origin[0],v*96+origin[1],p)
 patches.append(hh.astype('<f2'))
comp('harbors.bin',np.stack(patches))
out('calls.json',ports[49:])
comp('relief.bin',h.astype('<f2'))
# Draw a bounded chart with coast outlines and shelf shading. The original chart overlays its own waters.
pic=Image.fromarray(np.where(h>=0,2,np.where(h>-13,1,0)).astype('u1')).convert('P')
pic.putpalette([39,68,72,62,90,90,187,171,130]+[0]*759)
pic.resize((3750,2625)).save(d/'chart.map',format='PNG')
# Compact the safe sailing grid into squares. Adjoining squares share a wet edge.
m=mask()
# Protect legacy high resolution coastal detail where it differs from the global field.
sub=m[dy:dy+2560,dx:dx+1664]
sub[:]&=(nd.maximum_filter(old.astype('f4'),3)[1::2,1::2]<-1.)
hydrography.survey_pilot_cells(sub)
# A graded 12 m harbor patch can introduce a shoal inside a previously wet
# coarse cell. Each town is centered on a pilot cell centre.
for town,patch in zip(ports[49:],patches):
 cx,cy=np.floor(grid(town['p'])).astype(int)
 fine_max=nd.maximum_filter(patch.astype('f4'),9,mode='nearest')[::8,::8]
 m[cy-8:cy+9,cx-8:cx+9]&=fine_max < -1.
m=ocean(m)
label=np.zeros((H,W),np.int32)-1;positions=[];count=0
for width in [32,16,8,4,2,1]:
 ny,nx=H//width,W//width
 valid=m[:ny*width,:nx*width].reshape(ny,width,nx,width).all(axis=(1,3))
 cy,cx=np.nonzero(valid)
 block=np.full(valid.shape,-1,np.int32);block[cy,cx]=np.arange(len(cx))+count;count+=len(cx)
 positions.append(np.c_[cx+.5,cy+.5]*width)
 expanded=block.repeat(width,axis=0).repeat(width,axis=1)
 part=label[:ny*width,:nx*width];np.maximum(part,expanded,out=part)
 m[:ny*width,:nx*width]&=expanded<0
points=np.concatenate(positions)*96+origin
edges=[]
for u,v in [(label[:,:-1],label[:,1:]),(label[:-1],label[1:]),(label[:,-1],label[:,0])]:
 ok=(u!=v)&(u>=0)&(v>=0)
 edge=np.unique(u[ok].astype(np.int64)*count+v[ok]);edges.extend(zip(edge//count,edge%count))
# Terminal nodes record the actual water berth on each existing and new port.
anchors=list(points);term=[];joins=[]
for _ in ports:term.append(len(anchors));anchors.append(np.array(_['p']))
def chain(src,pts,dest):
 for p in pts:
  t=len(anchors);anchors.append(p);edges.append((src,t));src=t
 edges.append((src,dest))
def join(at): 
 x,y=np.floor(grid(at)).astype(int)
 return label[y,x%W]
# Route legacy harbor exits along surveyed 0.5.2 paths. More than one can attach.
survey=hydrography.HarborSurvey(np.asarray(a["origin"]))
for i,p in enumerate(ports[:49]):
 added=set()
 for j in range(49):
  if i==j:continue
  line=paths.get(f'{min(i,j)}-{max(i,j)}',[])
  if i>j:line=line[::-1]
  route=[np.array(p['p'])]
  found=False
  for b in line:
   b=np.asarray(b);v=route[-1]
   for at in np.linspace(v,b,2+int(np.linalg.norm(b-v)/48)):
    n=join(at)
    if n<0:continue
    if n not in added:
     if not survey.navigable([v,at,points[n]]):continue
     chain(term[i],route[1:]+[at],n);added.add(n)
    found=True;break
   if found or not survey.navigable([v,b]):break
   route.append(b)
  if len(added)>4:break
 assert added,i
survey.close()
# Explicit canal lane carries legacy locks into international planning.
chain(term[18],np.asarray(paths['18-19'])[1:-1],term[19])
for i,p in enumerate(ports[49:],49):
 ang=p['angle'];fw=np.array([math.cos(ang),math.sin(ang)])
 base=np.array(p['p']);found=False
 for k in [165,120,205,250,290,340,390,430,490,540,600]:
  for offset in [0,35,-35,85,-85,150,-150]:
   outer=base+fw*k+np.array([-fw[1],fw[0]])*offset
   n=join(outer)
   if n>=0:
    chain(term[i],[outer],n);found=True;break
  if found:break
 assert found,('unreachable',p['name'])
print('NODES',len(anchors),'EDGES',len(edges),'TERMINALS',len(term))
comp('cells.bin',label.astype('<i4'))
pts=np.array(anchors)
comp('vertices.bin',pts.astype('<f4'))
ii,jj=np.asarray(edges,dtype='i4').T
delta=pts[ii]-pts[jj];delta[:,0]=(delta[:,0]+360000)%720000-360000
dist=np.maximum(.01,np.linalg.norm(delta,axis=1))
gr=coo_matrix((dist,(ii,jj)),shape=(len(pts),len(pts))).tocsr()
distances=[]
with zipfile.ZipFile(d/'pilots.zip','w') as z:
 for i,t in enumerate(term):
  ds,prev=csgraph.dijkstra(gr,indices=t,return_predecessors=True,directed=False)
  assert np.isfinite(ds[term]).all(),i
  distances.append(ds[term])
  # Delta-code next hop for compression.
  diff=prev.astype('i4')-np.arange(len(prev),dtype='i4')
  # use raw IDs, transformed to adjacency slots below
  if i==0:
   both=(gr+gr.T).tocsr()
   ind=both.indices
   src=np.repeat(np.arange(len(pts)),np.diff(both.indptr))
   offs=np.arange(len(ind))-both.indptr[src]
   assert offs.max()<255
   comp('offsets.bin',both.indptr.astype('<i4'));comp('links.bin',both.indices.astype('<i4'))
  choice=np.full(len(pts),255,dtype='u1')
  match=prev[src]==ind;choice[src[match]]=offs[match]
  z.writestr(str(i),zlib.compress(choice.tobytes(),2))
  if i%40==0:print('BAKED',i)
comp('distances.bin',np.asarray(distances,dtype='<f4'))
ds=np.asarray(distances);np.fill_diagonal(ds,np.inf)
# Minimum spanning network plus regional connections and intercontinental trade.
network=csgraph.minimum_spanning_tree(ds).tocoo()
pairs=set()
def edge(i,j):
 if max(i,j)>=49:pairs.add(tuple(sorted((int(i),int(j)))))
for i,j in zip(network.row,network.col):edge(i,j)
for i in range(49,len(ports)):edge(i,np.argsort(ds[i])[1])
names=[p['name'] for p in ports]
for route in [('Boston','London'),('Boston','Cádiz'),('Port Royal','Cádiz'),('Salvador','Elmina'),('Lisbon','Cape Town'),('Zanzibar','Kochi'),('Muscat','Kochi'),('Guangzhou','Nagasaki'),('Nagasaki','Honolulu'),('Honolulu','San Francisco'),('Honolulu','Sydney'),('Auckland','Valparaíso'),('Callao','Manila'),('Panama City','Honolulu')]:
 edge(*map(names.index,route))
out('graph.json',dict(n=len(pts),links=len(ind),base=count,traffic=sorted(pairs)))
