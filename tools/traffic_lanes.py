"""Bake NPC sailing lanes from the same signed elevations as the game.
Requires NumPy and SciPy. Run after editing coastline or port locations.
"""
from pathlib import Path
import heapq
import json
import math
import zlib
import numpy as np
from scipy.ndimage import minimum_filter, distance_transform_edt, label

ROOT = Path(__file__).resolve().parents[1]
atlas = json.loads((ROOT / "game/data/atlas.json").read_text())
terrain = ROOT / "runtime/terrain/atlas"
origin = np.array(atlas["origin"])
nx, ny = atlas["size"]
field = np.zeros((ny,nx), np.float32)
layout=json.loads((ROOT/"release/layout.json").read_text())
for entry,(blob,_) in layout["entries"].items():
    if not entry.startswith("terrain/atlas/h_"): continue
    tile=ROOT/layout["blobs"][blob][1]
    _, i, j = Path(entry).stem.split("_")
    x, y = int(i)*512, int(j)*512
    block = np.frombuffer(zlib.decompress(tile.read_bytes()), "<f2").reshape(513,513)
    w,h=min(513,nx-x),min(513,ny-y)
    field[y:y+h,x:x+w] = -block[:h,:w]
# The Passage Fort survey supersedes the global data. Match its 96 m edge blend.
patch = -np.frombuffer(zlib.decompress((terrain/"passage.bin").read_bytes()), "<f2").reshape(1025,1025)
x,y=((np.array([-4476,-4416])-origin)/12).astype(int)
v=np.arange(257)*12
edge=np.minimum.outer(np.minimum(v,3072-v),np.minimum(v,3072-v))
weight=np.clip(edge/96,0,1)
weight=weight*weight*(3-2*weight)
field[y:y+257,x:x+257] += weight*(patch[::4,::4]-field[y:y+257,x:x+257])
# Each lane cell must clear its full width and diagonal neighbors at a corner.
depth = minimum_filter(field,size=9)[::4,::4].copy()
# Full-resolution samples are still needed for the last mile into an anchorage.
PAIRS = [(0,1),(1,2),(0,3),(2,5),(3,4),(4,6),(5,7),(4,8),(8,9),(9,16),(4,16),(6,10),
         (10,11),(11,12),(12,13),(13,14),(14,15),(0,15),(9,4),(2,0),(4,10),(5,12),(5,11),(6,12),(11,15)]
CELL = 48
def line_ok(a,b,valid):
    dy,dx=b[0]-a[0],b[1]-a[1]
    steps=max(abs(dy),abs(dx))*2+1
    ys=np.rint(np.linspace(a[0],b[0],steps)).astype(int)
    xs=np.rint(np.linspace(a[1],b[1],steps)).astype(int)
    return valid[ys,xs].all()

def join(a,b,valid):
    if line_ok(a,b,valid):return [a,b]
    q=[(math.dist(a,b),0.,a)]
    prev={a:None}
    costs={a:0.}
    while q:
        _,g,u=heapq.heappop(q)
        if u==b:break
        if g>costs[u]:continue
        for dy,dx in ((1,0),(-1,0),(0,1),(0,-1),(1,1),(1,-1),(-1,1),(-1,-1)):
            v=(u[0]+dy,u[1]+dx)
            if not (0<=v[0]<valid.shape[0] and 0<=v[1]<valid.shape[1] and valid[v] and valid[u[0],v[1]] and valid[v[0],u[1]]):continue
            score=g+math.hypot(dy,dx)
            if score<costs.get(v,math.inf):
                costs[v]=score;prev[v]=u;heapq.heappush(q,(score+math.dist(v,b)*1.02,score,v))
    if b not in prev:raise RuntimeError(f"No wet passage from {a} to {b}")
    points=[]
    while b is not None:
        points.append(b);b=prev[b]
    points.reverse()
    out=[points[0]]
    i=0
    while i<len(points)-1:
        j=i+1
        while j+1<len(points) and line_ok(points[i],points[j+1],valid):j+=1
        out.append(points[j]);i=j
    return out

def approach(harbor, offshore, draft):
    # The coarse offshore grid cannot resolve the narrow last mile of some ports.
    # Follow a connected 12 m local survey from the offshore pilot station.
    h = np.rint((np.array(harbor) - origin)/12).astype(int)[::-1]
    o = np.rint((np.array(offshore) - origin)/12).astype(int)[::-1]
    lo = np.maximum(np.minimum(h,o)-180,0)
    hi = np.minimum(np.maximum(h,o)+181,field.shape)
    water = minimum_filter(field[lo[0]:hi[0],lo[1]:hi[1]],size=3) >= draft
    labels,_ = label(water)
    start = tuple(o-lo)
    assert labels[start] > 0
    water = labels==labels[start]
    nearest = distance_transform_edt(~water,return_distances=False,return_indices=True)
    dest = tuple(nearest[:,h[0]-lo[0],h[1]-lo[1]])
    return [(origin+(np.array(pt)+lo)[::-1]*12).astype(int).tolist() for pt in join(start,dest,water)]

lanes={}
for group,draft in enumerate((1.4,2.8,4.8)):
    valid=depth>=draft
    yy,xx=np.ogrid[:valid.shape[0],:valid.shape[1]]
    # Chart-local approximation to Diamond Shoals, with more offing for deep hulls.
    valid &= ((xx*CELL+origin[0]-1260)/(390+group*195))**2+((yy*CELL+origin[1]+40920)/(360+group*145))**2>=1
    # Nearest water can be a landlocked lagoon. All endpoints must reach the ocean.
    islands, _ = label(valid)
    ocean = np.bincount(islands[valid]).argmax()
    valid = islands == ocean
    safe=distance_transform_edt(~valid,return_distances=False,return_indices=True)
    for a,b in sorted({tuple(sorted(p)) for p in PAIRS}):
        points=np.array(atlas["routes"][f"{a}-{b}"]).copy()
        out=[]
        for p in points:
            px,py=np.rint((p-origin)/CELL).astype(int)
            node=tuple(map(int,safe[:,py,px]))
            if out and out[-1]!=node:out.extend(join(out[-1],node,valid)[1:])
            elif not out:out.append(node)
        assert all(line_ok(p,q,valid) for p,q in zip(out,out[1:]))
        main=[[round(origin[0]+x*CELL),round(origin[1]+y*CELL)] for y,x in out]
        # Anchor on the waterward side of the pier rather than inside port collision.
        anchors=[]
        for port_id in (a,b):
            port=atlas["ports"][port_id]
            angle=port["angle"]
            anchors.append(np.array(port["p"])+np.array([math.cos(angle),math.sin(angle)])*(85+group*30))
        start=approach(anchors[0],main[0],draft)
        finish=approach(anchors[1],main[-1],draft)
        if len(main)>1:
            lanes[f"{a}-{b}/{group}"]=list(reversed(start))+main[1:]+finish[1:]
        else:
            lanes[f"{a}-{b}/{group}"]=list(reversed(start))+finish[1:]
(ROOT/"game/data/traffic_lanes.json").write_text(json.dumps(lanes,separators=(",",":"))+"\n")
print(f"Validated {len(lanes)} lanes")
