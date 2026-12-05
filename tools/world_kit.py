"""Restore the city kit from the pinned base and the checked-in artist delta."""
from pathlib import Path
import json,zipfile,hashlib,lzma,subprocess,shutil
root=Path('.cache/global/kit')
project=root/'project'
base=Path('.cache/global/waterfront.zip')
def digest(data):return hashlib.sha256(data).hexdigest()
assert digest(base.read_bytes())=='3b86bc6a1997280919f1a5532bc27743e88c2e118db5c51f92f612f582324192'
art_root=Path('release/districts')
proof=None
if (art_root/'ART-MANIFEST.json').is_file():
    proof=json.loads((art_root/'ART-MANIFEST.json').read_text())
    for name,checksum in proof['files'].items():
        assert name==Path(name).name and digest((art_root/name).read_bytes())==checksum,name
delta=b''.join(p.read_bytes() for p in sorted(Path('release/districts').glob('*.part')))
art=root.parent/'Astra-Buildings-by-City.zip'
art_digest='20ce1d805a31e60d3d2656cce3eb39b4d94e029b2037154c38df3b8207419382'
if not delta and not art.is_file():
    raise SystemExit('Place Astra-Buildings-by-City.zip in .cache/global and retry. See WORLD.md.')
key=digest(delta) if delta else art_digest
marker=root/'.districts'
if not marker.is_file() or marker.read_text()!=key:
    project.mkdir(parents=True,exist_ok=True)
    if not delta:
        assert digest(art.read_bytes())==art_digest
        with zipfile.ZipFile(art) as z:
            for n in z.namelist():
                if n.endswith('/'):continue
                if n.startswith('Licenses/'):z.extract(n,root)
                if n.startswith('Godot/addons/') or n=='Building-Index.json':
                    path=project/n.removeprefix('Godot/')
                    assert path.resolve().is_relative_to(project.resolve())
                    path.parent.mkdir(parents=True,exist_ok=True)
                    path.write_bytes(z.read(n))
    else:
        manifest,payload=lzma.decompress(delta).split(b'\n',1)
        cursor=0
        with zipfile.ZipFile(base) as z:
            for n,(orig,skip,size,h) in json.loads(manifest).items():
                b=payload[cursor:cursor+size]+(z.read(orig)[skip:] if orig else b'')
                cursor+=size
                assert digest(b)==h,n
                path=project/n.removeprefix('Godot/')
                assert path.resolve().is_relative_to(project.resolve())
                path.parent.mkdir(exist_ok=True,parents=True)
                path.write_bytes(b)
            for n in z.namelist():
                if n.startswith('Licenses/'):z.extract(n,root)
        assert cursor==len(payload)
        with zipfile.ZipFile('release/districts/imports.zip') as metadata:metadata.extractall(project)
    (project/'project.godot').write_text('config_version=5\n[threading]\nworker_pool/max_threads=3\n[application]\nconfig/name="Waterfront kit"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    with open('/tmp/godot-import','w') as out:
        subprocess.run(['godot','--headless','--editor','--path',str(project),'--import'],check=True,stdout=out)
    marker.write_text(key)
if proof:
    for name,checksum in proof['resources'].items():
        p=project/name.removeprefix('Godot/')
        assert digest(p.read_bytes())==checksum,name
    print('ART checked',len(proof['resources']),'city resources against',proof['original'])
index=json.loads((project/'Building-Index.json').read_text())
entries=[e for t in index.values() for e in t['entries']]
assert len(entries)==205
Path('game/globe/buildings.json').write_text(json.dumps(dict(entries=entries)))
shutil.copy('handoffs/waterfront-layouts/placements.json','game/globe/districts.json')
import district_grades
district_grades.write(Path('game/globe'))
