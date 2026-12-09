"""Match unchanged embedded recordings with the game release manifest."""
import json,sys,hashlib,base64,struct,pathlib,re
root=pathlib.Path(__file__).resolve().parents[1]
tracks=json.loads((root/'release/layout.json').read_text(encoding='utf-8'))['music']
credits=(root/'windows/MUSIC_CREDITS.txt').read_text(encoding='utf-8')
assert set(re.findall('Original full mix: (.*)',credits))=={v['url'] for v in tracks.values()}
assert set(tracks)=={'music/echoes.res'}|{'music/voyage/'+slug+'.res' for slug in re.findall('"slug": "([^"]+)"',(root/'game/music/voyage_catalog.gd').read_text(encoding='utf-8'))}
with open(sys.argv[1],'rb') as f:
 f.seek(24)
 base,pos=struct.unpack('<QQ',f.read(16))
 f.seek(pos)
 number=lambda:struct.unpack('<I',f.read(4))[0]
 records={}
 for i in range(number()):
  name=f.read(number()).rstrip(b'\0').decode()
  records[name]=struct.unpack('<QQ16sI',f.read(36))[0]
 missed=[]
 for name,s in tracks.items():
  if name not in records:missed.append(name);continue
  f.seek(base+records[name]+len(base64.b64decode(s['prefix'])))
  if hashlib.sha256(f.read(s['size'])).hexdigest()!=s['sha']:missed.append(name)
 print(len(tracks)-len(missed),'of',len(tracks),'recording hashes match the pinned release manifest')
 if missed:sys.exit('Missing or mismatched: '+str(missed))
