"""Lossless recompression of Godot scene blocks during packaging."""
import hashlib
import json
import struct
from pathlib import Path
from zipfile import ZipFile


def reblock(data, block=512*1024, level=16):
    """Keep every uncompressed scene byte, grouping adjacent Zstandard blocks."""
    import zstandard
    if not data.startswith(b'RSCC\x02\x00\x00\x00') or data[-4:] != b'RSCC':
        raise ValueError('Expected Godot Zstandard scene')
    mode, step, total = struct.unpack_from('<III', data, 4)
    count = total // step + 1
    table = struct.unpack_from('<%dI' % count, data, 16)
    start = 16 + 4 * count
    raw = bytearray()
    decoder = zstandard.ZstdDecompressor()
    for size in table:
        raw += decoder.decompress(data[start:start+size], max_output_size=step)
        start += size
    if len(raw) != total or start != len(data)-4:
        raise ValueError("Incomplete source scene")
    compressor = zstandard.ZstdCompressor(level=level)
    frames = []
    for start in range(0, total+1, block):
        src = bytes(raw[start:start+block])
        frame = compressor.compress(src)
        if decoder.decompress(frame, max_output_size=block) != src:
            raise ValueError('Scene round trip changed data')
        frames.append(frame)
    header = struct.pack('<III', mode, block, total)
    sizes = struct.pack('<%dI' % len(frames), *map(len, frames))
    return b'RSCC' + header + sizes + b''.join(frames) + b'RSCC'


def compact(source):
    target=source.with_suffix(".compact.zip")
    index="art/open_hold_models.json"
    with ZipFile(source) as inp, ZipFile(target,"w") as out:
        rows=json.loads(inp.read(index))
        by_path={r[0]:r for r in rows.values()}
        assert len(by_path)==48
        for name in inp.namelist():
            if name==index:continue
            payload=inp.read(name)
            if name in by_path:
                record=by_path.pop(name)
                assert hashlib.sha256(payload).hexdigest()==record[1]
                payload=reblock(payload)
                record[1]=hashlib.sha256(payload).hexdigest()
            out.writestr(name,payload)
        assert not by_path
        out.writestr(index,json.dumps(rows,sort_keys=True))
    print("All 48 scenes round-tripped. Bytes saved",source.stat().st_size-target.stat().st_size)
    target.replace(source)


if __name__=="__main__":
    import sys
    compact(Path(sys.argv[1]))
