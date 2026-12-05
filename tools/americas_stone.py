from PIL import Image
import numpy as np
from scipy.ndimage import gaussian_filter
rng=np.random.default_rng(85)
N=768
def noise(s):
 a=gaussian_filter(rng.normal(size=(N,N)),s,mode='wrap');return a/a.std()
grain=noise(.5)*7+noise(2)*5+noise(12)*5+noise(39)*4
y,x=np.mgrid[0:N,0:N]
y=(y+noise(9)*.86)%N;x=x+noise(10)*1.5
edges=[0,90,174,263,329,421,518,611,683,768]
rgb=np.zeros((N,N,3))
for top,bot in zip(edges,edges[1:]):
 xx=(x+rng.uniform(0,N))%N
 limits=np.cumsum([0]+list(rng.uniform(130,215,rng.integers(4,6))));limits*=N/limits[-1]
 for l,r in zip(limits,limits[1:]):
  m=(y>=top)&(y<bot)&(xx>=l)&(xx<r)
  d=np.minimum.reduce([y-top,bot-y,xx-l,r-xx])
  light=grain + rng.uniform(-18,14) - 60*np.exp(-np.maximum(d,0)**2/10)+27*np.exp(-((y-top-5)/3)**2)-20*np.exp(-((bot-y-5)/4)**2)
  rgb[m]=np.array([151,146,126])+light[m,None]
Image.fromarray(np.uint8(rgb.clip(0,255))).save('ashlar.jpg',quality=94)
