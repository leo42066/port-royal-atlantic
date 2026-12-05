"""Assemble an isolated study project and write portable placements beside it."""
import json, math, re, shutil, sys, zipfile
from pathlib import Path
from PIL import Image
here=Path(__file__).parent
source,kit,images,out=map(Path,sys.argv[1:])
project=out/'project'
project.mkdir(parents=True,exist_ok=False)
def extract(archive,prefix):
    for name in archive.namelist():
        if (prefix != 'Godot/' or name.startswith('Godot/addons/')) and name.startswith(prefix) and not name.endswith('/'):
            file=project/name[len(prefix):]
            assert file.resolve().is_relative_to(project.resolve())
            file.parent.mkdir(parents=True,exist_ok=True)
            file.write_bytes(archive.read(name))
with zipfile.ZipFile(source) as z:extract(z,'project/')
with zipfile.ZipFile(kit) as z:
    extract(z,'Godot/')
    catalog=json.loads(z.read('Building-Index.json'))
    for n in z.namelist():
        if n.startswith('Licenses/') and n.endswith('.txt'):z.extract(n,out)
refs=zipfile.ZipFile(images)
views=json.loads((project/'views.json').read_text())
lanes=['b','f','e','b','d','b','b','f','f','d','b','c']
layouts={}
carets={}
(project/'plates').mkdir()
for idx in range(12):
    meta=json.loads((project/f'cities/{idx}.json').read_text())
    town=meta['city']
    entries=next(row['entries'] for row in catalog.values() if row['city']==town)
    sid=entries[0]['id'].split('/')[0]
    for plate in ('Landing','Lane'):
        n=town.replace(' ','-')+'-'+plate+'.jpg'
        im=Image.open(refs.open(n))
        assert im.size==(3840,2160)
        im.resize((1600,900),Image.Resampling.LANCZOS).save(project/f'plates/{idx}-{plate}.jpg',quality=89)
    scene=project/f'cities/{idx}.tscn'
    data=scene.read_text()
    assets={}
    for path,rid in re.findall(r'path="([^"]+)" id="(asset\d+)"',data):
        match=re.search(r'/(Port|Block)(\d+)_(\d+)\.',path)
        if match:
            assert int(match[2])==idx
            entry=entries[int(match[3])+(4 if match[1]=='Block' else 0)]
        elif '/pineapple_court/' in path:entry=entries[1]
        elif '/Beacon' in path:entry=entries[16]
        else:continue
        assets[rid]=entry
        data=data.replace(path,entry['scene'])
    scene.write_text(data)
    nodes=meta['nodes']
    k=lanes[idx]
    eye=nodes[k].copy()
    goal=max((nodes[e.replace(k,'')] for e in meta['links'] if k in e),key=lambda g:math.dist(g,eye)).copy()
    eye[1]+=1.63;goal[1]+=3.7
    carets[str(idx)]={'Landing':views[str(idx)],'Lane':[*eye,*goal,74]}
    def to_game(p):
        return [round(p[2]-nodes['g'][2],4),round(p[1]-nodes['g'][1],4),round(nodes['g'][0]-p[0],4)]
    def v(block,key):
        return list(map(float,re.search(key+r' = Vector3\(([^)]+)\)',block)[1].split(',')))
    buildings=[]
    for block in data.split('[node ')[1:]:
        m=re.search(r'name="([^"]+)".*instance=ExtResource\("([^"]+)"',block)
        if not m or m[2] not in assets:continue
        e=assets[m[2]]
        buildings.append(dict(instance=m[1],asset=e['id'],at=to_game(v(block,'position')),yaw=round(v(block,'rotation')[1]+math.pi/2,7),scale=v(block,'scale')))
    assert all(sum(b['instance']==s for b in buildings)==1 for s in 'WPFY')
    assert len([b for b in buildings if b['instance'].startswith('house')])==len(meta['plots'])
    layouts[sid]=dict(city=town,buildings=buildings,street_nodes={k:to_game(n) for k,n in nodes.items()},edges=meta['links'],cameras={s:[*to_game(v[:3]),*to_game(v[3:6]),v[6]]for s,v in carets[str(idx)].items()})
    for f in meta['features']:
        f['route']=entries['WPYF'.index(f['key'])]['service_route']
    (project/f'cities/{idx}.json').write_text(json.dumps(meta))
(out/'placements.json').write_text(json.dumps(layouts,ensure_ascii=False,separators=(',',':'))+'\n')
(project/'cameras.json').write_text(json.dumps(carets))
# Use the kit's own neighborhood collision, retaining the preview tree colliders.
d=project/'district.gd'
d.write_text(d.read_text().replace('if kind.begins_with("tree") or kind.begins_with("house") or kind.begins_with("landmark"):', 'if kind.begins_with("tree"):'))
p=project/'project.godot'
p.write_text(p.read_text().replace('Harbors | Waterfront Revision','Port Royal Atlantic Waterfront Layout Review').replace('[display]','[display]\nwindow/stretch/mode="canvas_items"\nwindow/stretch/aspect="keep"'))
s=project/'review.tscn'
s.write_text(s.read_text().replace('res://review.gd','res://compare.gd'))
for name in ['compare.gd','capture.gd']:shutil.copy(here/name,project)
# Remove the superseded source models and materials where they are not used.
for f in (project/'addons/port_collection/art').iterdir():
    if re.match(r'(Block\d|Beacon\d)',f.name):f.unlink()
for d in ('pineapple_court','port_collection/buildings'):
    shutil.rmtree(project/'addons'/d,ignore_errors=True)
from lighting import fix
fix(project)
