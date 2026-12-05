"""Fit the harbor grade to the street and building survey before route generation."""
from americas import *
ports=json.load(open(out/'ports.json'));plans=json.load(open(root/'game/data/cities.json'))
coarse=np.load(work/'coarse.npy')
profiles=[]
for p in ports:
 c=plans[p['template']]
 edge=np.full(1001,-float(c['L']))
 points=[pt for r in c['roads'] for pt in r[3]]
 points+=[[v[10],v[11]] for v in c['buildings']]
 for u,v in points:
  if abs(v)<480:edge[round(v)+500]=max(edge[round(v)+500],u+16.)
 edge=nd.gaussian_filter1d(nd.maximum_filter1d(edge,45),6.)
 # Keep the main pier's approach deep along its centre.
 edge=np.minimum(edge,-16+np.maximum(0,abs(np.arange(-500,501))-16)*1.7)
 profiles.append((p,edge,min(pt[0] for pt in points)-32,max(abs(pt[1]) for pt in points)+30))
with zipfile.ZipFile(out/'coasts.zip') as src,zipfile.ZipFile(out/'rebuilt.zip','w') as dst:
 for k in src.namelist():
  i,j=map(int,k[:-4].split('_')[1:])
  x0=ox+i*6144;z0=oz+j*6144
  near=[f for f in profiles if abs(f[0]['p'][0]-x0-3072)<3640 and abs(f[0]['p'][1]-z0-3072)<3640]
  data=src.read(k)
  if near:
   b=np.frombuffer(zlib.decompress(data),'<f2').reshape(513,513).astype('f4')
   X=x0+np.arange(513)[None,:]*12.;S=z0+np.arange(513)[:,None]*12.
   for p,edge,deep,width in near:
    px,pz=p['p'];cs=math.cos(p['angle']);sn=math.sin(p['angle'])
    u=(X-px)*cs+(S-pz)*sn;v=-(X-px)*sn+(S-pz)*cs
    extent=np.interp(v,np.arange(-500,501),edge)
    pad=1.28-.31*np.maximum(0,u-extent)
    w=np.clip((width+30-abs(v))/30,0,1)*np.clip((u-deep+40)/40,0,1)*np.clip((extent+65-u)/38,0,1)
    b=w*pad+(1-w)*b
   data=zlib.compress(b.astype('<f2').tobytes(),3)
   coarse[j*128:j*128+129,i*128:i*128+129]=b[::4,::4]
  dst.writestr(k,data)
(out/'rebuilt.zip').replace(out/'coasts.zip')
np.save(work/'coarse.npy',coarse)
(out/'horizon.bin').write_bytes(zlib.compress(coarse.astype('<f2').tobytes(),5))
