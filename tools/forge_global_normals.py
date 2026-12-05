"""Build the global candidate from three NOAA monthly normals. Requires numpy and h5py."""
from pathlib import Path
import json,gzip,sys
import h5py,numpy as np
inputs=Path(sys.argv[1]);output=Path(sys.argv[2])
grid={}
for key,part in [('uwnd','uwnd.10m'),('vwnd','vwnd.10m'),('air','air.2m')]:
 with h5py.File(inputs/(part+'.nc')) as f:
  lat=f['lat'][:];lon=(f['lon'][:]+180.)%360.-180.
  x=np.argsort(lon);y=np.argsort(lat)
  arr=f[key][:].astype('f8')[:,y][:,:,x]
  if key=='air':arr-=273.15
  assert np.isfinite(arr).all() and np.abs(arr).max()<115 and arr.shape[0]==12
  xs=np.r_[lon[x],lon[x[0]]+360.];ys=lat[y]
  if grid:assert np.array_equal(xs,grid['lon']) and np.array_equal(ys,grid['lat'])
  arr=np.round(np.concatenate((arr,arr[:,:,:1]),axis=2),3)
  assert np.array_equal(arr[:,:,0],arr[:,:,-1])
  grid['lon']=xs.tolist();grid['lat']=ys.tolist()
  grid[key]=arr.tolist()
print(f'{len(xs)} by {len(ys)}, including a duplicate seam column, 12 months')
output.write_bytes(gzip.compress(json.dumps(grid,separators=(',',':')).encode(),mtime=0))
