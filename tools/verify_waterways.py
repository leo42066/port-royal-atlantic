"""Fail if a named inland passage is disconnected inside its own basin."""
import json
import math
import zlib
from pathlib import Path
import numpy as np
from scipy import ndimage

def cell(lon, lat):
    x = 152270 + 2000 * lon
    z = 34530 - 2000 * math.degrees(math.asinh(math.tan(math.radians(lat))))
    return int((z+270540)/96), int((x+207684)/96)

cells = np.frombuffer(zlib.decompress(Path('game/globe/cells.bin').read_bytes()), '<i4').reshape(5250,7500)
# A second outlet must not let the routing test silently go around a closed river.
fjord_paths=json.loads(Path(__file__).with_name("hydrography_landmarks.json").read_text())
for name, bounds, ports in [
    ("Geirangerfjord", (5.60,61.96,7.36,62.6), fjord_paths["geiranger"]),
    ("Nærøyfjord", (4.82,60.78,7.16,61.28), fjord_paths["naeroy"]),
    ('Great Lakes', (-93,40.5,-76.5,49), [(-87.5,47.45),(-87,44.3),(-82,44.6),(-80.7,42.3),(-77.56,43.65)]),
    ('St. Lawrence',(-80.5,43,-60,50),[(-77.56,43.65),(-75.85,44.44),(-74.55,45.1),(-73.52,45.5),(-72.56,46.34),(-71.21,46.8),(-69.5,47.8),(-65.5,49.6)]),
    ('Illinois and Mississippi',(-94,28,-87,42.5),[(-87.57,41.88),(-88.2,41.42),(-89.58,40.70),(-90.45,38.96),(-90.16,38.6),(-89.13,36.98),(-90.06,35.14),(-90.95,32.35),(-89.92,29.90),(-89.37,28.95)]),
    ('Gulf of Finland',(23,59.3,30.5,60.6),[(24.95,60.1),(26.8,59.9),(28.3,60.),(29.6,59.95),(30.20,59.91)])]:
    left,bottom,right,top=bounds
    y0,x0=cell(left,top)
    y1,x1=cell(right,bottom)
    labels,_=ndimage.label(cells[y0:y1+1,x0:x1+1]>=0)
    connected=None
    for lon,lat in ports:
        y,x=cell(lon,lat)
        y-=y0
        x-=x0
        # The fairway can pass beside the geographical coordinate at this compression.
        around=labels[max(0,y-1):y+2,max(0,x-1):x+2]
        choices=set(around[around>0])
        connected=choices if connected is None else connected & choices
        assert connected,(name,lon,lat)
    print('WATERWAY',name,len(ports),'connected checkpoints')
