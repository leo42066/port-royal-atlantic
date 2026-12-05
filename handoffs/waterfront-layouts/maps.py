"""Draw schematic service access plans from the same placement data."""
from PIL import Image,ImageDraw,ImageFont
import json,math,sys,zipfile
from pathlib import Path
out=Path(sys.argv[2]);out.mkdir(exist_ok=True,parents=True)
cat=json.loads(zipfile.ZipFile(sys.argv[1]).read('Building-Index.json'))
towns=json.loads((Path(__file__).parent/'placements.json').read_text())
assets={r['id']:r for city in cat.values() for r in city['entries']}
ink='#192f39'; paper='#eee8d9'; coral='#a43e21'; faint='#cdc5b7'; dark='#536064'
def font(n,serif=False):return ImageFont.truetype('/usr/share/fonts/truetype/liberation/Liberation'+('Serif' if serif else 'Sans')+'-Regular.ttf',n)
for key,t in towns.items():
    w,h=960,500
    im=Image.new('RGB',(w,h),paper); d=ImageDraw.Draw(im)
    nodes=t['street_nodes']; boxes=[]
    for b in t['buildings']:
        a=assets[b['asset']];lo,hi=(a['bounds_open_m'][k] for k in ['min','max'])
        sx,_,sz=b['scale']
        ang=b['yaw']; c,s=math.cos(ang),math.sin(ang)
        def loc(x,z):return [b['at'][0]+sx*x*c+sz*z*s,0,b['at'][2]-sx*x*s+sz*z*c]
        corners=[loc(x,z) for x,z in [(lo[0],lo[2]),(hi[0],lo[2]),(hi[0],hi[2]),(lo[0],hi[2])]]
        boxes.append((b['instance'],corners,loc((lo[0]+hi[0])/2,(lo[2]+hi[2])/2)))
    pts=list(nodes.values())+[p for k,c,_ in boxes if k in ['W','F','P','Y'] for p in c]
    x0,x1=min(-n[2] for n in pts),max(-n[2] for n in pts)
    y0,y1=min(n[0] for n in pts),max(n[0] for n in pts)
    scale=min((w-80)/(x1-x0),295/(y1-y0))
    def pos(p):return (round(w*.5+(-p[2]-(x0+x1)*.5)*scale),round(252+(p[0]-(y0+y1)*.5)*scale))
    marks=[]
    for name,c,center in boxes:
        service=name in ['W','F','P','Y']
        d.polygon(list(map(pos,c)),fill='#b47758' if service else faint,outline=paper)
        if service:marks.append((name,pos(center)))
    for k,l in t['edges']:d.line([pos(nodes[k]),pos(nodes[l])],fill=dark,width=3)
    for label,(x,y) in marks+[('S',pos(nodes['S']))]:
        d.ellipse((x-14,y-14,x+14,y+14),fill=coral if label!='S' else ink,outline=paper,width=2)
        d.text((x,y),label,font=font(18),anchor='mm',fill='white')
    d.rectangle((0,0,w,78),fill=ink)
    d.text((27,10),'PORT ROYAL ATLANTIC    /    WATERFRONT LAYOUT REVIEW',fill='#efbc81',font=font(14))
    d.text((27,29),t['city'],fill='white',font=font(36,True))
    d.text((932,52),'Service district  ·  Looking inland',anchor='rm',font=font(18),fill=paper)
    d.rectangle((0,425,w,h),fill=ink)
    d.text((26,436),'S   Pier end       W   Warehouse       P   Provisions       F   Freight office       Y   Shipyard',font=font(19),fill='white')
    d.text((26,469),'Lines show walking routes. Shaded blocks show building extents.',font=font(16),fill=paper)
    d.line((810,476,810+20*scale,476),width=2,fill=paper);d.text((805,476),'20 m',font=font(15),anchor='rm',fill=paper)
    im.save(out/(key+'.png'))
