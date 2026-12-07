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
