"""Apply Natural Earth lake/sea polygons and river centerlines to the sailing grids."""
import gzip
import json
import zipfile
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

FEATURES = json.loads(gzip.decompress(Path(__file__).with_name("hydrography.json.gz").read_bytes()))
LANDMARK_WATER = json.loads(Path(__file__).with_name("hydrography_landmarks.json").read_text())
GLOBE = Path("game/globe")
LEGACY = Path("game/americas")


def vertices(ring, origin, spacing):
    lon, lat = np.asarray(ring).T[:2]
    x = 152270 + 2000 * lon
    z = np.where(lat >= 10, 34530 - 2000 * np.degrees(np.arcsinh(np.tan(np.radians(lat)))),
                 14428 + (10 - lat) * 2224)
    return np.column_stack((x-origin[0], z-origin[1])) / spacing


def surveyed_mask(shape, origin, spacing, islands=False):
    mask = Image.new("L", (shape[1], shape[0]))
    draw = ImageDraw.Draw(mask)
    for kind, name, coords in FEATURES:
        if (kind == "island") != islands:
            continue
        rings = [coords] if kind == "river" else coords
        for i, ring in enumerate(rings):
            pts = vertices(ring, origin, spacing)
            if ((pts.max(axis=0) < -4).any() or (pts.min(axis=0) > np.array(mask.size)+4).any()):
                continue
            path = [tuple(p) for p in np.rint(pts).astype(int)]
            if kind == "river":
                # A continuous channel must contain four wet corners on the global pilot grid.
                draw.line(path, fill=255, width=max(1,round(610/spacing)), joint="curve")
            elif len(path)>=3:
                draw.polygon(path, fill=255 if i == 0 else 0)
    if not islands:
        # Calumet Harbor to the Little Calumet, Cal-Sag and Chicago Sanitary
        # and Ship Canal. The north Chicago River approach remains independent.
        calumet = [(-87.524,41.747),(-87.530,41.727),(-87.546,41.697),
                   (-87.551,41.676),(-87.567,41.652),(-87.579,41.645),
                   (-87.594,41.641),(-87.620,41.648),(-87.665,41.665),
                   (-87.700,41.662),(-87.790,41.684),(-87.850,41.691),
                   (-87.917,41.691),(-87.949,41.691),(-87.972,41.688)]
        points = vertices(calumet, origin, spacing)
        draw.line([tuple(p) for p in np.rint(points).astype(int)],
                  fill=255, width=max(1, round(200/spacing)), joint="curve")
    if not islands:
        # These fairways follow the Natural Earth 1:10m ocean outline into the two
        # UNESCO fjords. Continue the narrow upper reaches to Geiranger and Gudvangen.
        # The pilot grid needs wet corners as well as a wet centre.
        for key in ("geiranger", "naeroy"):
            points = vertices(LANDMARK_WATER[key], origin, spacing)
            draw.line([tuple(p) for p in np.rint(points).astype(int)],
                      fill=255, width=max(3, round(215 / spacing)), joint="curve")
        points = (np.asarray(LANDMARK_WATER["east_river"]) - origin) / spacing
        draw.line([tuple(p) for p in np.rint(points).astype(int)],
                  fill=255, width=max(1, round(100 / spacing)), joint="curve")
    else:
        # The small coast terrace beneath Ahu Tongariki falls between the coarse
        # ocean survey vertices. Support the onshore platform at the actual coordinate.
        x, y = vertices([(-109.2768, -27.1259)], origin, spacing)[0]
        draw.rectangle((int(np.floor(x)), int(np.floor(y)), int(np.ceil(x)), int(np.ceil(y))), fill=255)
    # Preserve the established New Orleans quay and the land behind its four shops.
    # The broad pilot channel runs beside this older, finer waterfront survey.
    if not islands:
        town=json.loads(Path('game/data/atlas.json').read_text())['ports'][16]
        angle=town['angle']
        frame=np.array([[np.cos(angle),-np.sin(angle)],[np.sin(angle),np.cos(angle)]])
        # At this scale the imported river bends through the pre-existing district.
        # Route the pilot reach around the water side of that footprint.
        bypass=np.array([[-800,390],[-520,545],[-170,545],[90,430],[240,135],[200,-145]])
        path=(bypass @ frame.T+town['p']-origin)/spacing
        draw.line([tuple(p) for p in np.rint(path).astype(int)],fill=255,width=max(1,round(550/spacing)),joint="curve")
        local=np.array([[-640,-330],[-42,-330],[-42,330],[-640,330]])
        points=(local @ frame.T+town['p']-origin)/spacing
        draw.polygon([tuple(p) for p in np.rint(points).astype(int)],fill=0)
    return np.asarray(mask)


def carve(field, mask):
    # Align terrain and pilot samples at each vertex. Preserve deeper existing soundings.
    np.minimum(field, -15., out=field, where=mask>0)


def region(field, origin):
    mask = surveyed_mask(field.shape, origin, 48.)
    carved = field.copy()
    carve(carved, mask)
    (GLOBE/'inland-horizon.bin').write_bytes(zlib.compress(carved.astype('<f2').tobytes(), 4))
    chart=np.array(Image.open(LEGACY/'chart.map').convert("RGB"))
    changed=(mask>0) & (field>=0)
    chart[changed]=[42,71,75]
    Image.fromarray(chart).save(GLOBE/'inland-chart.map', format='PNG')
    layout=json.loads(Path('release/layout.json').read_text())
    town=json.loads(Path('game/data/atlas.json').read_text())['ports'][16]
    with zipfile.ZipFile(LEGACY/'coasts.zip') as old, zipfile.ZipFile(GLOBE/'inland-pages.zip','w') as out:
        for by in range(40):
            for bx in range(26):
                region_mask=mask[by*128:by*128+129,bx*128:bx*128+129]
                if not region_mask.any():
                    continue
                name=f'h_{bx}_{by}.bin'
                key='terrain/atlas/'+name
                if name in old.namelist():
                    packed=old.read(name)
                elif key in layout['entries']:
                    packed=Path(layout['blobs'][layout['entries'][key][0]][1]).read_bytes()
                else:
                    continue
                tile=np.frombuffer(zlib.decompress(packed),'<f2').astype('f4').reshape(513,513)
                coverage=ndimage.zoom(region_mask,513/129,order=1).astype('f4')/255
                start=np.asarray(origin)+np.array([bx,by])*6144
                if np.max(np.abs(start+3072-town['p']))<4400:
                    x=start[0]+np.arange(513)[None,:]*12-town['p'][0]
                    z=start[1]+np.arange(513)[:,None]*12-town['p'][1]
                    cs,sn=np.cos(town['angle']),np.sin(town['angle'])
                    along=x*cs+z*sn
                    across=z*cs-x*sn
                    coverage[(along<0)&(along>-650)&(np.abs(across)<340)]=0
                tile += coverage * np.minimum(0., -15.-tile)
                out.writestr(name,zlib.compress(tile.astype('<f2').tobytes(),4))
    return carved

def survey_pilot_cells(safe):
    """A 96 m shortcut cell must contain only navigable 12 m terrain vertices."""
    layout=json.loads(Path('release/layout.json').read_text())
    with zipfile.ZipFile(LEGACY/'coasts.zip') as coasts, zipfile.ZipFile(GLOBE/'inland-pages.zip') as inland:
        coast_names=set(coasts.namelist())
        inland_names=set(inland.namelist())
        for by in range(40):
            for bx in range(26):
                name=f'h_{bx}_{by}.bin'
                key='terrain/atlas/'+name
                if name in inland_names:
                    packed=inland.read(name)
                elif name in coast_names:
                    packed=coasts.read(name)
                elif key in layout['entries']:
                    packed=Path(layout['blobs'][layout['entries'][key][0]][1]).read_bytes()
                else:
                    continue
                tile=np.frombuffer(zlib.decompress(packed),'<f2').reshape(513,513)
                wet=tile < -1.
                fine=wet[:-1,:-1] & wet[1:,:-1] & wet[:-1,1:] & wet[1:,1:]
                safe[by*64:(by+1)*64,bx*64:(bx+1)*64] &= fine.reshape(64,8,64,8).all(axis=(1,3))

class HarborSurvey:
    """Sample original harbor approaches on the same triangular 12 m field as the game."""
    def __init__(self, origin):
        self.origin=origin
        self.coasts=zipfile.ZipFile(LEGACY/'coasts.zip')
        self.inland=zipfile.ZipFile(GLOBE/'inland-pages.zip')
        self.layout=json.loads(Path('release/layout.json').read_text())
        self.tiles={}

    def tile(self,x,y):
        name=f'h_{x}_{y}.bin'
        if name not in self.tiles:
            key='terrain/atlas/'+name
            if name in self.inland.NameToInfo:
                packed=self.inland.read(name)
            elif name in self.coasts.NameToInfo:
                packed=self.coasts.read(name)
            elif key in self.layout['entries']:
                packed=Path(self.layout['blobs'][self.layout['entries'][key][0]][1]).read_bytes()
            else:
                return None
            self.tiles[name]=np.frombuffer(zlib.decompress(packed),'<f2').reshape(513,513)
        return self.tiles[name]

    def navigable(self,path):
        for a,b in zip(path,path[1:]):
            points=(np.linspace(a,b,2+int(np.linalg.norm(b-a)/4))-self.origin)/12.
            keys=np.floor(points/512).astype(int)
            for x,y in np.unique(keys,axis=0):
                tile=self.tile(x,y)
                if tile is None:
                    continue
                local=points[(keys[:,0]==x)&(keys[:,1]==y)]-[x*512,y*512]
                i,j=np.floor(local).astype(int).clip(0,511).T
                fx,fy=local.T-[i,j]
                a0=tile[j,i];b0=tile[j,i+1];c0=tile[j+1,i];d0=tile[j+1,i+1]
                depth=np.where(fx+fy<=1,a0+(b0-a0)*fx+(c0-a0)*fy,d0+(c0-d0)*(1-fx)+(b0-d0)*(1-fy))
                if np.any(depth>=-.70):return False
        return True

    def close(self):
        self.coasts.close()
        self.inland.close()
        self.tiles.clear()
