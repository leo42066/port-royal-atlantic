"""Broad surface tint from Blue Marble Next Generation. These are visual proxies."""
from urllib.request import urlopen
import numpy as np
from PIL import Image,ImageFilter
from pathlib import Path
import io
dest=Path('game/globe/cover.map')
if dest.exists():raise SystemExit
url='https://raw.githubusercontent.com/matplotlib/basemap/v2.0.0/packages/basemap_data/src/mpl_toolkits/basemap_data/bmng.jpg'
try:
 with urlopen(url,timeout=15) as src:image=Image.open(io.BytesIO(src.read()))
except Exception:
 import subprocess,sys
 subprocess.run([sys.executable,'-m','pip','install','--target','/tmp/surface','basemap-data==2.0.0'],check=True)
 image=Image.open(next(Path('/tmp/surface').rglob('bmng.jpg')))
raw=np.asarray(image.resize((1800,900)),dtype='f4')
lon=(np.linspace(-207684,512316,1440)-152270)/2000
y=np.linspace(-270540,233460,1024)
lat=np.where(y<14428,np.rad2deg(np.arctan(np.sinh(np.deg2rad((34530-y)/2000)))),10-(y-14428)/2224)
r,g,b=raw[np.clip(((90-lat)*5).astype(int),0,899)[:,None],((180+lon)*5).astype(int)[None,:]%1800].transpose(2,0,1)
dry=np.clip((r-g+3)/28,0,1)*np.clip((r-57)/50,0,1)
snow=np.clip((np.minimum(r,b)-160)/65,0,1)
green=np.clip((g-r)/18,0,1)
img=Image.fromarray((255*np.stack([dry,snow,green],axis=-1)).astype('uint8')).filter(ImageFilter.MaxFilter(3))
img.save(dest,format='PNG')
