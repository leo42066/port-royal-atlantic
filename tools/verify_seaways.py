from pathlib import Path
import numpy as np,math,zlib
from scipy import ndimage
g=Path('game/globe');grid=np.frombuffer(zlib.decompress((g/'cells.bin').read_bytes()),'<i4').reshape(5250,7500)
def rc(lon,lat):return (int(((34530-2000*math.degrees(math.asinh(math.tan(math.radians(lat)))) if lat>=10 else 14428+(10-lat)*2224)+270540)/96),int(((152270+2000*lon)+207684)/96)%7500)
straits={'Gibraltar':[(35.9,-5.99),(35.96,-5.6),(35.98,-5.3)],'Dover':[(50.73,.98),(51.,1.40),(51.35,1.72)],'Bering':[(64.7,-168.4),(65.6,-168.5),(66.3,-168.6)],'Malacca':[(5.5,96.8),(4.1,99.3),(2.58,101.3),(1.37,103.12)],'Bab el-Mandeb':[(13.0,42.75),(12.62,43.31),(12.34,43.59)],'Tsugaru':[(41.2,139.95),(41.51,140.36),(41.56,140.96),(41.52,141.52)],'Florida':[(24.1,-82.73),(24.2,-81.4),(25.,-80.1)],'English Channel':[(48.9,-5.5),(49.8,-2.),(50.6,.7)],'Cook Strait': [(-40.95,174.25),(-41.2,174.37),(-41.5,174.65)]}
for name,run in straits.items():
 p=np.array([rc(lon,lat) for lat,lon in run]);lo=p.min(axis=0)-8;hi=p.max(axis=0)+9
 labels,_=ndimage.label(grid[lo[0]:hi[0],lo[1]:hi[1]]>=0);common=None
 for y,x in p-lo:
  ids=set(labels[y-2:y+3,x-2:x+3].flatten())-{0};common=ids if common is None else ids&common
 assert common, name
 print('STRAIT',name,'pass',len(run))
for name,lon,lat in [('Guam',144.75,13.45),('Tahiti',-149.43,-17.65),('Upolu',-171.76,-13.91),('Viti Levu',178.01,-17.78),('Easter Island',-109.35,-27.12),('Oahu',-157.98,21.48)]:
 y,x=rc(lon,lat);assert (grid[y-3:y+4,x-3:x+4]<0).any() and (grid[y-9:y+10,x-9:x+10]>=0).any(),name;print('ISLAND',name,'land cells',int(np.sum(grid[y-3:y+4,x-3:x+4]<0)),'nearby water',int(np.sum(grid[y-9:y+10,x-9:x+10]>=0)))
