from build import LAYOUT
import struct,base64,hashlib,pathlib
out=pathlib.Path('.cache/music')
out.mkdir(exist_ok=True)
with open('/tmp/music.pck','rb') as f:
 f.seek(32)
 f.seek(struct.unpack('<Q',f.read(8))[0])
 uint=lambda:struct.unpack('<I',f.read(4))[0]
 records={}
 for i in range(uint()):
  name=f.read(uint()).rstrip(b'\0').decode()
  records[name]=struct.unpack('<QQ16sI',f.read(36))[0]
 for name,s in LAYOUT['music'].items():
  f.seek(len(bytes.fromhex(LAYOUT['header']))+records[name]+len(base64.b64decode(s['prefix'])))
  b=f.read(s['size'])
  assert hashlib.sha256(b).hexdigest()==s['sha']
  (out/(s['sha']+'.mp3')).write_bytes(b)
