"""Fit the artist's inland grades and service terraces behind the active quay."""
import json, math
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw

GRADES={
'boston':(.213,23.6),'port_royal':(.015,12.8),'salvador':(.259,17.2),
'london':(.043,16.),'cadiz':(.072,24.8),'elmina':(.052,20.),
'zanzibar':(.008,26.8),'muscat':(.14,6.8),'kochi':(.006,14.4),
'guangzhou':(.035,26.8),'nagasaki':(.23,-4.),'honolulu':(.072,21.2)}
def write(directory):
    plans=json.loads((directory/'districts.json').read_text())
    assets={e['id']:e for e in json.loads((directory/'buildings.json').read_text())['entries']}
    grids=[]
    for key,plan in plans.items():
        plan['grade']=len(grids)
        services=[b for b in plan['buildings'] if b['instance'] in ('W','P','F','Y')]
        shift=max([0]+[b['at'][0]+5 for b in services]+[v[0] for k,v in plan['street_nodes'].items() if k!='S'])
        img=Image.new('L',(768,1280))
        pen=ImageDraw.Draw(img)
        nodes={k:(v[0]-12.-shift,v[2]) for k,v in plan['street_nodes'].items()}
        nodes['S']=(-6.4,0.)
        def uv(p):return ((p[0]+260)*768/260,(p[1]+220)*1280/440)
        for a,b in plan['edges']:
            if str(a).isdigit() or str(b).isdigit():continue
            pen.line([uv(nodes[a]),uv(nodes[b])],fill=255,width=12)
        for b in services:
            v=assets[b['asset']]['markers']['StreetEntry']
            r=b['yaw']
            q=(b['at'][0]-12.-shift+v[0]*math.cos(r)+v[2]*math.sin(r),b['at'][2]-v[0]*math.sin(r)+v[2]*math.cos(r))
            pen.line([uv(nodes[b['instance']]),uv(q)],fill=255,width=9)
        Image.merge('RGB',(img,Image.new('L',img.size),Image.new('L',img.size))).save(directory/('streets-%s.map'%plan['grade']),format='PNG')
        slope,start=GRADES[key]
        x,z=np.meshgrid(12.+shift-np.arange(129)*2.,np.arange(241)*2.-240.)
        high=max(b['at'][1] for b in plan['buildings'])+1.
        h=np.clip(slope*(-x-start-4.),0,high)
        for b in services:
            a=b['at']
            bounds=assets[b['asset']]['bounds_open_m']
            u,v=x-a[0],z-a[2]
            r=b['yaw']
            l=u*math.cos(r)-v*math.sin(r)
            n=u*math.sin(r)+v*math.cos(r)
            lo,hi=bounds['min'],bounds['max']
            d=np.maximum.reduce([lo[0]-l,l-hi[0],lo[2]-n,n-hi[2]])
            t=np.clip((d-2.5)/10.,0,1)
            w=t*t*(3-2*t)
            h=h*w+(1.-w)*max(0.,slope*(-a[0]-start-4.))
        grids.append((1.36+h).astype('<f2').tobytes())
    (directory/'grades.bin').write_bytes(b''.join(grids))
    (directory/'districts.json').write_text(json.dumps(plans))
