from pathlib import Path
import json, zipfile,hashlib,subprocess,shutil,collections
source=Path('.cache/global/waterfront.zip')
assert hashlib.sha256(source.read_bytes()).hexdigest()=='3b86bc6a1997280919f1a5532bc27743e88c2e118db5c51f92f612f582324192'
kit=Path('.cache/global/kit');kit.mkdir(exist_ok=True)
marker=kit/'.prepared'
if marker.exists():
 shutil.copy(next(kit.rglob('building_index.json')),'game/globe/buildings.json')
 raise SystemExit(0)
with zipfile.ZipFile(source) as z:z.extractall(kit)
index=next(kit.rglob('building_index.json'))
entries=json.loads(index.read_text())['entries']
shutil.copy(index,'game/globe/buildings.json')
(kit/'project/project.godot').write_text('config_version=5\n[application]\nconfig/name="Regional waterfront"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
with open('/tmp/godot-import','w') as out:
 subprocess.run(['godot','--headless','--editor','--path',str(kit/'project'),'--import'],check=True,stdout=out,stderr=out)
marker.touch()
