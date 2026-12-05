from pathlib import Path
import json, zipfile,hashlib,subprocess,shutil,collections
source=Path('.cache/global/waterfront.zip')
assert hashlib.sha256(source.read_bytes()).hexdigest()=='3b86bc6a1997280919f1a5532bc27743e88c2e118db5c51f92f612f582324192'
kit=Path('.cache/global/kit');kit.mkdir(exist_ok=True)
with zipfile.ZipFile(source) as z:z.extractall(kit)
index=next(kit.rglob('building_index.json'))
entries=json.loads(index.read_text())['entries']
for q in entries:
 print('KIT',q['id'],q['bounds_open_m']['min'],q['bounds_open_m']['max'],list(q['markers']))
shutil.copy(index,'game/globe/buildings.json')
for sc in (kit/'project').rglob('house.gd'):print(sc,sc.read_text()[:2000])
for file in kit.iterdir():print('TOP',file.name)
print(collections.Counter(f.suffix for f in (kit/'project').rglob('*')))
print('PORT',[(r[0],r[1:8]) for r in json.load(open('game/data/cities.json'))[0]['buildings'] if not r[0].startswith('house')])
print((kit/'Validation/check_assets.gd').read_text()[:3000])
(kit/'project/project.godot').write_text('config_version=5\n[application]\nconfig/name="Regional waterfront"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
with open('/tmp/godot-import','w') as out:
 subprocess.run(['godot','--headless','--editor','--path',str(kit/'project'),'--import'],check=True,stdout=out,stderr=out)
