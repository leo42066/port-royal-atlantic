"""Rebuild navigation fields and coastal height bounds from the signed lane survey. Requires g++, numpy, scipy."""
from pathlib import Path
import subprocess,tempfile
path=Path(__file__).with_name('traffic_lanes.py')
exec(path.read_text().split('# Each lane cell')[0])
from scipy.ndimage import maximum_filter
out=ROOT/'game/data/pilot'
out.mkdir(exist_ok=True)
depth=minimum_filter(field, size=3)[::2,::2]
sea=depth>=.75
sea[:6,:]=sea[-6:,:]=False
sea[:,:6]=sea[:,-6:]=False
labels,n=label(sea);sea=labels==np.bincount(labels[sea]).argmax()
margin=distance_transform_edt(sea)
water=np.where(sea,1+np.maximum(0,4-margin)*3,0).astype('uint8')
safe=distance_transform_edt(~sea,return_distances=False,return_indices=True)
h,w=sea.shape
(out/'grid.json').write_text(json.dumps([w,h,24]))
with tempfile.TemporaryDirectory() as tmp:
 exe=Path(tmp)/'pilot'
 subprocess.run(['g++','-O3',str(path.with_name('pilot_grid.cpp')),'-o',str(exe)],check=True)
 for i,p in enumerate(atlas['ports']):
  x,y=np.rint((np.array(p['p'])-origin)/24).astype(int)
  yy,xx=safe[:,y,x]
  raw=subprocess.check_output([str(exe),str(w),str(h),str(yy*w+xx)],input=water.tobytes())
  (out/f'{i}.bin').write_bytes(zlib.compress(raw,6))
  print(i,xx-x,yy-y,flush=True)
peaks={}
for key in json.load(open(ROOT/'game/terrain/atlas/land.json')):
 xy=np.array([int(t) for t in key.split(',')])
 x,y=((xy*384-origin)/12).astype(int)
 block=field[max(0,y-1):max(0,y+35),max(0,x-1):max(0,x+35)]
 peaks[key]=int(np.ceil(-block.min())) if block.size else 500
(out/'peaks.json').write_text(json.dumps(peaks,separators=(',',':')))
