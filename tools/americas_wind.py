from americas import *
import h5py
climate={}
for v,source in [('uwnd','uwnd.10m'),('vwnd','vwnd.10m'),('air','air.2m')]:
 with h5py.File(work/(source+'.nc')) as f:
  xs=f['lon'][:]-360
  ys=f['lat'][:]
  i=np.where((xs>=-111)&(xs<=-14))[0]
  j=np.where((ys>=-69)&(ys<=58))[0][::-1]
  samples=f[v][:][:,j][:,:,i].astype('f8')
  if v=='air':samples-=273.15
  assert np.abs(samples).max()<79
  climate['lon']=xs[i].tolist();climate['lat']=ys[j].tolist()
  climate[v]=np.round(samples,3).tolist()
old=json.load(open(next((root/'.cache/forge').rglob('atlantic_normals.json'))))
for name in ['uwnd','vwnd','air']:
 a=np.array(climate[name])
 for j,lat in enumerate(old['lat']):
  for i,lon in enumerate(old['lon']):
   if lat in climate['lat'] and lon in climate['lon']:
    a[:,climate['lat'].index(lat),climate['lon'].index(lon)]=[m[j][i] for m in old[name]]
 climate[name]=a.tolist()
p=root/'tools/forge_overrides/data/atlantic_normals.json'
p.parent.mkdir(exist_ok=True);p.write_text(json.dumps(climate,separators=(',',':')))
