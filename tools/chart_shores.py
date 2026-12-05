"""Trace chart shorelines from the terrain. Requires NumPy, contourpy and matplotlib."""
import json
import zlib
from pathlib import Path

import contourpy
import numpy as np
from matplotlib.path import Path as PlotPath

ROOT = Path(__file__).resolve().parents[1]
source = ROOT / "runtime/terrain/atlas"
atlas = json.loads((ROOT / "game/data/atlas.json").read_text())
origin = np.array(atlas["origin"])
patch_origin = np.array([-4476, -4416])
coarse_patch = np.zeros((257, 257), np.float32)
out = {}


def trace(field, x, y, key):
    if len(x)<2 or len(y)<2 or field.min()>0 or field.max()<0:
        return
    curves = contourpy.contour_generator(x=x, y=y, z=field).lines(0)
    for curve in curves:
        line=PlotPath(curve).cleaned(simplify=True).vertices[:-1]
        if len(line)>1:
            out.setdefault(key, []).append(np.rint(line).astype(int).ravel().tolist())


def height_file(path, n):
    return np.frombuffer(zlib.decompress(path.read_bytes()),"<f2").reshape(n,n)


layout = json.loads((ROOT / "release/layout.json").read_text())
for name, (index, _) in sorted(layout["entries"].items()):
    if not name.startswith("terrain/atlas/h_"):
        continue
    file = ROOT / layout["blobs"][index][1]
    _, i, j = Path(name).stem.split("_")
    loc=origin+np.array([int(i),int(j)])*6144
    x,y=((patch_origin-loc)/12).astype(int)
    grid=np.arange(513)*12
    key=",".join(str(int(v)) for v in loc)
    h=height_file(file,513)
    x0,x1=max(0,x),min(x+256,512)
    y0,y1=max(0,y),min(y+256,512)
    if x0>=x1 or y0>=y1:
        trace(h,grid,grid,key)
        continue
    coarse_patch[y0-y:y1-y+1,x0-x:x1-x+1]=h[y0:y1+1,x0:x1+1]
    for left,top,right,bottom in [(0,0,512,y0),(0,y1,512,512),(0,y0,x0,y1),(x1,y0,512,y1)]:
        trace(h[top:bottom+1,left:right+1],grid[left:right+1],grid[top:bottom+1],key)

q=np.arange(1025)/4
i=np.minimum(q.astype(int),255)
x,z=np.meshgrid(i,i)
fx,fz=np.meshgrid(q-i,q-i)
a,b,c,d=(coarse_patch[z+dz,x+dx] for dx,dz in ((0,0),(1,0),(0,1),(1,1)))
coarse=np.where(fx+fz<=1,a+(b-a)*fx+(c-a)*fz,d+(c-d)*(1-fx)+(b-d)*(1-fz))
grid=np.arange(1025)*3
edge=np.minimum(grid,3072-grid)
weight=np.clip(np.minimum.outer(edge,edge)/96,0,1)
fine=height_file(source/"passage.bin",1025)
blended=coarse+(fine-coarse)*weight*weight*(3-2*weight)
trace(blended,grid,grid,"-4476,-4416")
(ROOT/"game/data/chart_shores.json").write_text(json.dumps(out,separators=(",",":"))+"\n")
