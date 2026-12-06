"""Compare the released global relief and pilot mask to Natural Earth vertices.
Run python tools/hydro_audit.py /path/to/pack.pck /path/to/reference > audit.json
Refs named coastline.shp (50m), lakes.shp and rivers_lake_centerlines.shp (10m).
Statistics are vertex-weighted, not area/length or navigability estimates.
"""
import sys,struct,zlib,json,hashlib
import numpy as np
from pathlib import Path
from scipy.ndimage import minimum_filter,maximum_filter
def readpack(file):
 f=open(file,'rb');f.seek(24);offset,dr=struct.unpack('<QQ',f.read(16))
 def uint():return struct.unpack('<I',f.read(4))[0]
 f.seek(dr);entries={}
 for _ in range(uint()):
  name=f.read(uint()).rstrip(b'\0').decode();entries[name]=struct.unpack('<QQ16sI',f.read(36))
 def read(name):
  at,n,*_=entries[name];f.seek(offset+at);return f.read(n)
 return read
def points(file):
 v=file.read_bytes()
 assert struct.unpack_from('>i',v,24)[0]*2==len(v)
 i=100
 while i<len(v):
  n=struct.unpack_from('>i',v,i+4)[0]*2;i+=8
  if n>=44:
   parts,num=struct.unpack_from('<ii',v,i+36)
   yield np.frombuffer(v,offset=i+44+4*parts,count=num*2,dtype='<f8').reshape(-1,2)
  i+=n
def project(p):
 lon,lat=p.T;lat=np.clip(lat,-89.999,89.999)
 y=np.where(lat>=10,34530.-2000.*np.degrees(np.arcsinh(np.tan(np.radians(lat)))),14428.+(10.-lat)*2224.)
 return np.c_[152270.+lon*2000.,y]
def grid(p):return (p+[207684,270540])/96.
def main():
 read=readpack(sys.argv[1])
 h=np.frombuffer(zlib.decompress(read("globe/relief.bin")),'<f2').reshape(5251,7501)
 wet=h<0
 pilot=np.frombuffer(zlib.decompress(read('globe/cells.bin')),'<i4').reshape(5250,7500)>=0
 any_water=maximum_filter(wet,5)
 boundary=any_water & ~minimum_filter(wet,5)
 res={'cell_m':96,'tolerance_cells':2,'pilot_cells':int(pilot.sum()),'pilot_cells_with_dry_corner':int((pilot & ~(wet[:-1,:-1]&wet[1:,:-1]&wet[:-1,1:]&wet[1:,1:])).sum())}
 for name in ['coastline','lakes','rivers_lake_centerlines']:
  f=Path(sys.argv[2],name+'.shp');features=list(points(f));p=np.concatenate(features)
  x,y=np.rint(grid(project(p))).astype(int).T;x%=7500
  ok=(y>=0)&(y<=5250)
  hit=(any_water if name.startswith('river') else boundary)[y.clip(0,5250),x]
  regions={'world':ok}
  for area,w,s,e,n in [('Great Lakes',-93,40,-76,50),('Finland',21,58,31,61),('St Lawrence',-76,44,-60,52),('Mississippi',-94,29,-88,43),('Panama',-83,7,-77,10),('Nile',29,23,33,32),('Norway',4,58,14,68),('Hormuz',55,25,58,28),('Pacific west',144,-23,180,20),('Pacific east',-180,-30,-100,10)]:
   regions[area]=ok & (p[:,0]>w)&(p[:,0]<e)&(p[:,1]>s)&(p[:,1]<n)
  res[name]={'sha256':hashlib.sha256(f.read_bytes()).hexdigest(),'features':len(features),'vertices_outside':int((~ok).sum()),'regions':{k:{'vertices':int(mask.sum()),'misses':int((mask & ~hit).sum())} for k,mask in regions.items()}}
 ports=json.loads(read('globe/calls.json'))
 res['baked_port_offsets_m']={p['name']:round(np.linalg.norm(project(np.array([[p['lon'],p['lat']]]))[0]-p['p'])) for p in ports}
 print(json.dumps(res,indent=1))
if __name__=='__main__':main()
