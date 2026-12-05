from urllib.request import urlopen
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
root=Path('game/globe')
def get(code):
 path='LICENSE' if code=='LICENSE' else f'flags/4x3/{code}.svg'
 dest=root/(code+'.flag')
 if not dest.exists():
  with urlopen('https://raw.githubusercontent.com/lipis/flag-icons/v7.2.3/'+path,timeout=60) as src:dest.write_bytes(src.read())
with ThreadPoolExecutor(4) as e:list(e.map(get,'jm us gb es nl br gh tz om in cn jp LICENSE'.split()))
