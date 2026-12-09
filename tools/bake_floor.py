"""Bake 2 cm player clearance from fitted Godot LOD0 triangles. Run after hold_triangles.gd."""
from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np, scipy.ndimage as ndi
import zlib,base64,json,sys
def clip(poly,y,side):
 out=[]
 a=poly[-1]
 for b in poly:
  if (a[1]<y)!=(b[1]<y):out.append(a+(b-a)*((y-a[1])/(b[1]-a[1])))
  if (b[1]-y)*side>=0:out.append(b)
  a=b
 return out

def bake(src):
 mesh=np.fromfile(src,'<f4').reshape(-1,3,3)
 xz=mesh[:,:,[0,2]]
 origin=np.floor(xz.min(axis=(0,1))*50)-2
 size=np.ceil(xz.max(axis=(0,1))*50)-origin+3
 dims=tuple(map(int,size))
 floor=Image.new('L',dims); wall=Image.new('L',dims)
 a=ImageDraw.Draw(floor);b=ImageDraw.Draw(wall)
 low=mesh[:,:,1].min(axis=1);high=mesh[:,:,1].max(axis=1)
 for p in xz[(high<=.09)&(high>=-.085)&(low>-.2)]:
  a.polygon([tuple(pt) for pt in np.rint(p*50-origin).astype(int)],255)
 for p in mesh[(high>.095)&(low<1.54)]:
  pts=clip(clip(p,.095,1),1.54,-1)
  b.polygon([(round(pt[0]*50-origin[0]),round(pt[2]*50-origin[1])) for pt in pts],255)
 supported=ndi.binary_closing(np.array(floor)>0,iterations=3)
 clear=supported & (np.array(wall)==0)
 dist=ndi.distance_transform_edt(clear)
 walk=dist>=8
 ids,n=ndi.label(walk)
 counts=np.bincount(ids.ravel());counts[0]=0
 print(src.stem,dims,sorted(counts,reverse=True)[:6],np.round(origin*.02,3))
 valid=ids==counts.argmax()
 img=np.zeros((*walk.shape,3),np.uint8)
 img[supported]=[70,72,75];img[walk]=[120,90,170];img[valid]=[185,205,201];img[np.array(wall)>0]=[214,93,44]
 # Scale ticks every metre for inspection.
 img[round(-origin[1])%50::50,round(-origin[0])%50::50]=0
 Image.fromarray(img).save(src.with_suffix('.png'))
 return [*map(int,origin),*dims,base64.b64encode(zlib.compress(np.packbits(valid,bitorder='little').tobytes(),9)).decode()]
if __name__=='__main__':
 out={s:bake(Path(sys.argv[1])/(s+'.bin')) for s in ['sloop','ketch','merchant','fluyt','galleon','escort']}
 Path('game/art/hold_floor.json').write_text(json.dumps(out,indent=1)+'\n')
