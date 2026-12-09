"""Prepare the approved Godot 4.7.2 artwork as a sidecar, keeping source out of the game depot."""
import json, re, hashlib, pathlib, shutil, subprocess, sys, zipfile, os
P=pathlib.Path
SHA="a03f40d3242ee0a0ed11d346c0de4426b87b8b1026fe845ea23649d9b227fcba"
URL="https://github.com/leo42066/port-royal-atlantic/releases/download/fishing-2.0-assets/Port-Royal-Atlantic-Fishing-2.0-Complete.zip"
def prepare(archive,root):
 with archive.open('rb') as inp:
  assert hashlib.file_digest(inp,'sha256').hexdigest()==SHA
 with zipfile.ZipFile(archive) as src:
  for name in src.namelist():
   path=pathlib.PurePosixPath(name)
   if name.endswith('/') or '..' in path.parts or path.is_absolute():continue
   for base in ('Godot Exports','UI Icons'):
    if base not in path.parts:continue
    dest=root.joinpath(*path.parts[path.parts.index(base):])
    dest.parent.mkdir(parents=True,exist_ok=True)
    with src.open(name) as source,dest.open('wb') as target:shutil.copyfileobj(source,target)
    break
 project=root/'Godot Exports'
 (project/'Fishing').rename(project/'MarineGear')
 for f in project.rglob('*'):
  if f.suffix in ['.gd','.json','.tscn','.import']:
   f.write_text(f.read_text().replace('res://Fishing/','res://MarineGear/'))
 queue=root/'queue';queue.mkdir()
 for f in (project/'MarineGear').glob('*.glb*'):f.rename(queue/f.name)
 while True:
  subprocess.run(['godot','--headless','--editor','--import'],check=True,cwd=project,env=dict(os.environ,MALLOC_ARENA_MAX='2'))
  batch=sorted(queue.glob('*.glb'))[:16]
  if not batch:break
  for glb in batch:
   for f in [glb,glb.with_suffix('.glb.import')]:
    if f.exists():f.rename(project/'MarineGear'/f.name)
def pack(root,out):
 project=root/'Godot Exports'
 files=[(p,p.relative_to(project).as_posix()) for p in (project/'MarineGear').rglob('*') if p.suffix in ['.gd','.tscn','.import','.json']]
 files+=[(p,p.relative_to(project).as_posix()) for p in (project/'.godot/imported').iterdir() if p.suffix in ['.scn','.ctex']]
 files+=[(p,'MarineGear/Icons/'+p.relative_to(root/'UI Icons').as_posix()) for p in (root/'UI Icons').rglob('*.png')]
 assert sum(p.suffix=='.scn' for p,_ in files)==284
 assert sum(p.suffix=='.png' for p,_ in files)==143
 with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED,compresslevel=1) as z:
  uids={}
  for p,name in files:
   if name.endswith('.import'):
    uid=re.search(r'uid="([^"]+)"',p.read_text())
    if uid:uids[uid[1]]='res://'+name[:-7]
  z.writestr("MarineGear/uids.json",json.dumps(uids))
  for p,name in sorted(files):z.write(p,name)
 print(len(files),out,out.stat().st_size)
if __name__=='__main__':
 root=P(sys.argv[1])
 if len(sys.argv)>3:prepare(P(sys.argv[3]),root)
 pack(root,P(sys.argv[2]))
