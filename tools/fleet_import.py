"""Clean Godot import of the pinned open-hold fleet, independent of the game import cache."""
import csv,hashlib,os,pathlib,shutil,subprocess,sys,zipfile,json
P=pathlib.Path
SHA="23d2c2dc28399641510e0d649eadd74f2c8e66423a36d9b97a5d45d7c2f878db"
def digest(path):
 with open(path,'rb') as src:return hashlib.file_digest(src,"sha256").hexdigest()
def path_for(stem,tier):
 ship=stem.split('_')[0]
 folder=ship if ship in ['sloop','shallop','ketch','merchant'] else 'atlantic_fleet'
 if tier:folder+='_lod'+str(tier)
 return 'art/'+folder+'/'+stem+'.glb'
def prepare(kit,project):
 project.mkdir(parents=True,exist_ok=False)
 (project/'project.godot').write_text('config_version=5\n[application]\nconfig/name="PRA Fleet"\n[threading]\nworker_pool/max_threads=3\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 (project/'Textures').mkdir()
 env=dict(os.environ,MALLOC_ARENA_MAX='2')
 def bake():
  subprocess.run(['godot','--headless','--audio-driver','Dummy','--editor','--import'],cwd=project,check=True,env=env)
 textures=sorted((kit/'Textures').glob('*.jpg'))
 for i in range(0,len(textures),10):
  for src in textures[i:i+10]:shutil.copyfile(src,project/'Textures'/src.name)
  bake()
 for tier in range(3):
  paths=list((kit/'Godot'/('LOD'+str(tier))).glob('*.glb'))
  assert len(paths)==16
  for src in paths:
   dst=project/path_for(src.stem,tier)
   dst.parent.mkdir(parents=True,exist_ok=True)
   try:os.link(src,dst)
   except OSError:shutil.copyfile(src,dst)
   P(str(dst)+'.import').write_text('[remap]\nimporter="scene"\ntype="PackedScene"\n\n[params]\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=false\nmeshes/light_baking=0\nmeshes/force_disable_compression=true\nnodes/root_scale=1.0\n')
  bake()
def finish(kit,project,out):
 files={p.relative_to(project).as_posix():p for p in project.rglob('*') if p.suffix in ('.scn','.ctex','.import','.material')}
 scenes={k:digest(p) for k,p in files.items() if k.endswith('.scn')}
 assert len(scenes)==48 and sum(k.endswith('.ctex') for k in files)>=len(list((kit/'Textures').glob('*.jpg')))
 rows=list(csv.reader((kit/'Reports/Reference.csv').open()))[1:]
 assert len(rows)==16 and all('.godot/imported/'+r[0] in scenes and scenes['.godot/imported/'+r[0]]!=r[2] for r in rows)
 manifest={}
 for i in range(3):
  for src in (kit/'Godot'/('LOD'+str(i))).glob('*.glb'):
   target=path_for(src.stem,i)
   key=next(k for k in scenes if src.name+'-' in k and k in files[target+'.import'].read_text())
   manifest[target]=[key,scenes[key],digest(src)]
 with zipfile.ZipFile(out,'w',zipfile.ZIP_STORED) as z:
  for name,p in files.items():z.write(p,name)
  z.write(project/'.godot/uid_cache.bin','.godot/uid_cache.bin')
  z.writestr('art/open_hold_models.json',json.dumps(manifest,sort_keys=True))
 print('FLEET BAKE',len(scenes),'fresh scenes,',len(files),'resources',flush=True)
if __name__=='__main__':
 base=P(sys.argv[1]).resolve()
 assert digest(base/'fleet.zip')==SHA
 kit=base/'kit'
 if not kit.exists():zipfile.ZipFile(base/'fleet.zip').extractall(kit)
 subprocess.run([sys.executable,'verify.py'],cwd=kit,check=True)
 if not (base/'clean').exists():prepare(kit,base/'clean')
 finish(kit,base/'clean',base/'fleet-runtime.zip')
