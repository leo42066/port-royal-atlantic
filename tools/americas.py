"""Bake the Americas chart. Run with Natural Earth 10m land.json and NOAA ETOPO1 relief.zip in the supplied folder."""
from pathlib import Path
from americas_ports import rows
import sys,json,zipfile,zlib,subprocess,math
from scipy import ndimage as nd
from PIL import Image,ImageDraw
import numpy as np
from concurrent.futures import ThreadPoolExecutor
work=Path(sys.argv[1]).resolve()
root=Path(__file__).resolve().parents[1]
out=root/'game/americas';out.mkdir(exist_ok=True)
orig=json.loads((root/'game/data/atlas.json').read_text())
origins=np.array(orig['origin']);ox,oz=origins
W,Z=26*128+1,40*128+1
def project(lon,lat):
 lon=np.asarray(lon);lat=np.asarray(lat)
 return 152270+2000*lon, np.where(lat>=10,34530-2000*np.degrees(np.arcsinh(np.tan(np.radians(lat)))),14428+(10-lat)*2224)
x=ox+np.arange(W)*48
z=oz+np.arange(Z)*48
cx=-7284.
start=15120.
mid=16300.
last=16840.
end=last+152
def corridor(s):
 return cx+110*np.sin(np.pi*np.clip((s-start-300)/(mid-start-405),0,1))**2-60*np.sin(np.pi*np.clip((s-mid-145)/(last-mid-215),0,1))**2
def canal(h,X,S):
 d=np.abs(X-corridor(S))
 a=150*np.sin(np.pi*np.clip((S-start-228)/(mid-start-228),0,1))**2
 b=84*np.sin(np.pi*np.clip((S-mid-76)/(last-mid-76),0,1))**2
 width=35+a+b
 q=np.clip((d-width+8)/30,0,1)
 ground=-15+q*(57+8*np.sin(S*.021+X*.016))
 weight=np.clip((width+190-d)/110,0,1)*np.clip((S-start+54)/62,0,1)*np.clip((end+54-S)/62,0,1)
 h=h*(1-weight)+ground*weight
 outside=np.maximum(np.maximum(start-S,S-end),0)
 cut=np.clip((104+outside*.33-d)/48,0,1)*np.clip((1500-outside)/160,0,1)*np.clip((outside+3)/30,0,1)
 return h*(1-cut)-17*cut
def base():
 im=Image.new('L',(W,Z));d=ImageDraw.Draw(im)
 for f in json.load(open(work/'land.json'))['features']:
  geom=f['geometry']
  polys=geom['coordinates'] if geom['type']=='MultiPolygon' else [geom['coordinates']]
  for poly in polys:
   for i,ring in enumerate(poly):
    lon,lat=np.array(ring)[:,:2].T
    X,S=project(lon,lat)
    if X.min()>x.max() or X.max()<ox or S.min()>z.max() or S.max()<oz:continue
    d.polygon(list(zip((X-ox)/48+.5,(S-oz)/48+.5)),fill=255 if i==0 else 0)
 land=np.asarray(im)>0
 lat=np.where(z>14428,10-(z-14428)/2224, np.degrees(np.arctan(np.sinh(np.radians((34530-z)/2000)))))
 lon=(x-152270)/2000
 with zipfile.ZipFile(work/'relief.zip') as archive:
  raw=np.frombuffer(archive.read('etopo1_ice_g_i2.bin'),'<i2').reshape(10801,21601)
  terrain=raw[np.rint((90-lat)*60).astype(int)[:,None],np.rint((lon+180)*60).astype(int)[None,:]].astype('f4')
 del raw
 hill=nd.gaussian_filter(np.maximum(terrain,0),.62)*.068
 near=nd.distance_transform_edt(land).astype('f4')
 h=np.where(land,(3+hill)*np.minimum(1.,near/2.),-np.minimum(30.,nd.distance_transform_edt(~land)*6.)).astype('f4')
 oldshape=tuple((np.array(orig['size'][::-1])-1)//4+1)
 old=np.frombuffer(zlib.decompress((root/'runtime/terrain/atlas/horizon.bin').read_bytes()),'<f2').reshape(oldshape)
 hh,ww=oldshape
 preserve=np.minimum(np.clip((ww-1-np.arange(ww))/15,0,1)[None,:],np.clip((hh-1-np.arange(hh))/15,0,1)[:,None])
 h[:hh,:ww]=old*preserve+h[:hh,:ww]*(1-preserve)
 j=np.where((z>start-1600)&(z<end+1600))[0];i=np.where(abs(x-cx)<800)[0]
 h[np.ix_(j,i)]=canal(h[np.ix_(j,i)],x[None,i],z[j,None])
 return h
ca=[('Belize Town',-88.19,17.49,'logwood'),('Livingston',-88.75,15.83,'timber'),('Puerto Cortés',-87.94,15.85,'hides'),('Bluefields',-83.75,12.,'hardwood'),('Limón',-83.03,9.99,'cocoa'),('Puntarenas',-84.84,9.97,'salt'),('Corinto',-87.17,12.48,'cotton'),('Acajutla',-89.84,13.59,'indigo'),('Puerto Quetzal',-90.79,13.92,'cochineal'),('Huatulco',-96.13,15.75,'dyewood')]
entries=[(r[0],r[1],r[2],r[6].split(' / ')[0]) for r in rows[2:]]+ca
templates=[8,2,3,5,3,2,5,3,8,2,8,7,3,12,3,8,5,8,3,12,12,12,5,2,3,2,5,2,3,8,5,3]
def main():
 h=base()
 wet=h<-2
 labels,n=nd.label(wet);wet=labels==np.bincount(labels[wet]).argmax()
 shore=wet & nd.binary_dilation(h>=0)
 iz,ix=np.where(shore)
 # Keep the canal entrances and holding areas free of the trading ports.
 allowed=(abs(x[ix]-cx)>390)|(z[iz]<start-650)|(z[iz]>end+650)
 ix,iz=ix[allowed],iz[allowed]
 smoothed=nd.gaussian_filter(wet.astype('f4'),3)
 ports=[]
 for idx,(name,lon,lat,good) in enumerate(entries):
  X,S=project(lon,lat)
  if idx==1:X=cx+500;S=start+110
  if idx==2:X=cx+520;S=end+250
  cost=(x[ix]-X)**2+(z[iz]-S)**2
  if idx==1:cost+=np.where(z[iz]>start+440,1.e10,0)
  if idx==2:cost+=np.where(z[iz]<end+60,1.e10,0)
  best=cost.argmin();i=ix[best];j=iz[best]
  vec=np.array([smoothed[j,i+1]-smoothed[j,i-1],smoothed[j+1,i]-smoothed[j-1,i]])
  angle=np.arctan2(vec[1],vec[0])
  pt=[x[i],z[j]]
  template=templates[idx]
  if good not in orig['items']:good='provisions'
  ports.append(dict(name=name,lon=lon,lat=lat,p=pt,angle=float(angle),template=template,export_good=good))
  print(name,pt,round(float(np.sqrt(cost[best]))),flush=True)
 plans=json.load(open(root/'game/data/cities.json'))
 # High-resolution harbor shelves and navigation-depth channels replace small patches only.
 special=[]
 for k,p in enumerate(ports):
  plan=plans[p['template']]
  special.append((p['p'][0],p['p'][1],np.cos(p['angle']),np.sin(p['angle']),plan['L'],min(200.,plan['deep']),min(230.,plan['front']*.5)))
 pack=zipfile.ZipFile(out/'coasts.zip','w')
 oldx,oldz=orig['size']
 coarse=h.copy();peaks={}
 for bj in range(40):
  for bi in range(26):
   x0=ox+6144*bi;z0=oz+6144*bj
   nearby=[v for v in special if abs(v[0]-x0-3072)<3680 and abs(v[1]-z0-3072)<3680]
   locks=abs(cx-x0-3072)<3950 and z0<end+1600 and z0+6144>start-1600
   interior=(bi+1)*512<oldx-64 and (bj+1)*512<oldz-64
   if interior and not nearby and not locks:continue
   X=x0+np.arange(513)[None,:]*12.;S=z0+np.arange(513)[:,None]*12.
   part=h[bj*128:bj*128+129,bi*128:bi*128+129]
   file=f'h_{bi}_{bj}.bin'
   old=root/'runtime/terrain/atlas'/file
   if not nearby and not locks and part.max()<-2 and not old.exists():continue
   block=nd.zoom(part,513/129,order=1)
   if old.exists():
    data=np.frombuffer(zlib.decompress(old.read_bytes()),'<f2').reshape(513,513)
    fac=np.minimum(np.clip((ox+(oldx-1)*12-X)/730,0,1),np.clip((oz+(oldz-1)*12-S)/730,0,1))
    block=block*(1-fac)+data*fac
   if locks:block=canal(block,X,S)
   for px,pz,cs,sn,L,deep,front in nearby:
    u=(X-px)*cs+(S-pz)*sn;v=-(X-px)*sn+(S-pz)*cs
    mix=np.clip((front+100-abs(v))/65,0,1)*np.clip((deep+135+u)/80,0,1)*np.clip((270-u)/100,0,1)
    coast=np.clip((u+L-2.)/24.,0,1)
    pad=1.28-12*coast
    block=block*(1-mix)+pad*mix
   if not old.exists():block=np.where(abs(block)>3,np.round(block*2)*.5,block)
   coarse[bj*128:bj*128+129,bi*128:bi*128+129]=block[::4,::4]
   pack.writestr(file,zlib.compress(block.astype('<f2').tobytes(),3))
 pack.close()
 (out/'horizon.bin').write_bytes(zlib.compress(coarse.astype('<f2').tobytes(),5))
 np.save(work/'coarse.npy',coarse)
 (out/'ports.json').write_text(json.dumps(ports,ensure_ascii=False))
 # per 384 m rendering cell, conservative envelope with a 48 m margin.
 mx=nd.maximum_filter(coarse,12)
 for iz in range(int(oz//384),int(z[-1]//384)+1):
  j=min(Z-1,round((iz*384+192-oz)/48))
  for ix in range(int(ox//384),int(x[-1]//384)+1):
   i=min(W-1,round((ix*384+192-ox)/48))
   if mx[j,i]>-1:peaks[f'{ix},{iz}']=max(1,int(mx[j,i])+3)
 (out/'peaks.json').write_text(json.dumps(peaks,separators=(',',':')))
 colors=np.zeros((Z,W,3),'uint8')
 for k,(a,b) in enumerate(zip((39,68,72),(132,146,118))):
  colors[:,:,k]=np.where(coarse<0,a+np.clip(18+coarse,0,18),b-np.clip(coarse*.12,0,40))
 Image.fromarray(colors).save(out/'chart.map',format='PNG')
if __name__=='__main__':main()
