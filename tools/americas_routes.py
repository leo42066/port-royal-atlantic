from americas import *
h=np.load(work/'coarse.npy')
ports=orig['ports']+json.load(open(out/'ports.json'))
wet=h<-.85
wet[:4]=wet[-4:]=False;wet[:,:4]=wet[:,-4:]=False
lab,n=nd.label(wet)
wet=lab==np.bincount(lab[wet]).argmax()
dist=nd.distance_transform_edt(wet)
cost=np.where(wet,1+np.maximum(0,3-dist)*4,0).astype('uint8').tobytes()
def cell(pos):
 i,j=np.rint((np.array(pos)-origins)/48).astype(int)
 if not wet[j,i]:
  margin=16
  dz,dx=np.where(wet[j-margin:j+margin+1,i-margin:i+margin+1])
  k=np.argmin((dx-margin)**2+(dz-margin)**2)
  print('off chart',pos,dx[k]-margin,dz[k]-margin,flush=True)
  i+=dx[k]-margin;j+=dz[k]-margin
 return int(i+j*W)
cells=[cell(p['p']) for p in ports]
print('canal',wet[(z>start)&(z<end),np.argmin(abs(x-cx))].sum(),sum((z>start)&(z<end)),flush=True)
subprocess.run(['g++','-O3',str(root/'tools/pilot_grid.cpp'),'-o',str(work/'route')],check=True)
offset=[-W-1,-W,-W+1,-1,0,1,W-1,W,W+1]
def simplify(poly):
 # Ramer-Douglas-Peucker. Retain every turn that departs more than one cell diagonal's half width.
 if len(poly)<3:return list(poly)
 u=poly[-1]-poly[0];v=poly-poly[0]
 dist=np.abs(u[0]*v[:,1]-u[1]*v[:,0])/max(1,np.linalg.norm(u))
 k=dist.argmax()
 if dist[k]<34:return [poly[0],poly[-1]]
 return simplify(poly[:k+1])[:-1]+simplify(poly[k:])
def bake(i):
 raw=subprocess.check_output([str(work/'route'),str(W),str(Z),str(cells[i])],input=cost)
 (work/f'dir{i}').write_bytes(zlib.compress(raw,4))
 routes={}
 if i>=17:
  for j in range(i):
   at=cells[j];idx=[at]
   while at!=cells[i]:
    at+=offset[raw[at]];idx.append(at)
   a=np.array(idx);p=np.stack([x[a%W],z[a//W]],axis=1)
   p[0]=ports[j]['p'];p[-1]=ports[i]['p']
   routes[f'{j}-{i}']=[v.tolist() for v in simplify(p)]
 print(i,flush=True)
 return routes
paths={}
with ThreadPoolExecutor(max_workers=3) as pool:
 for d in pool.map(bake,range(len(ports))):paths.update(d)
with zipfile.ZipFile(out/'routes.zip','w') as f:
 for i in range(len(ports)):f.write(work/f'dir{i}',str(i))
 f.writestr('paths',json.dumps(paths,separators=(',',':')),zipfile.ZIP_DEFLATED)
