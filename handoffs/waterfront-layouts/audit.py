"""Measure shortest paths on the study's authored street graph and through each service."""
import heapq,json,math,sys
from pathlib import Path
project=Path(sys.argv[1])
rows=['| City | Warehouse | Provisions | Freight office | Shipyard |','|---|---:|---:|---:|---:|']
for i in range(12):
    meta=json.loads((project/f'cities/{i}.json').read_text())
    nodes=meta['nodes']
    lengths={}
    queue=[(0,'S')]
    while queue:
        cost,k=heapq.heappop(queue)
        if k in lengths:continue
        lengths[k]=cost
        for edge in meta['links']:
            if k in edge:
                other=edge.replace(k,'')
                heapq.heappush(queue,(cost+math.dist(nodes[k],nodes[other]),other))
    for f in meta['features']:
        pts=[nodes[f['key']]]
        c,s=math.cos(f['r']),math.sin(f['r'])
        a,b,h=f['origin']
        for x,y,z in f['route'][1:]:
            pts.append([a+c*x+s*z,b+y,h-s*x+c*z])
        lengths[f['key']]+=sum(math.dist(p,q) for p,q in zip(pts,pts[1:]))
    rows.append('| '+meta['city']+' | '+' | '.join(str(round(lengths[k]))+' m' for k in 'WPFY')+' |')
print('\n'.join(rows))
