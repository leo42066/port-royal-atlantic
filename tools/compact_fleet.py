"""Lossless Godot scene recompression for the Linux fleet import job."""
import ctypes
import hashlib
import json
from pathlib import Path
from zipfile import ZipFile

import struct

def reblock(data):
    """Keep every uncompressed scene byte, grouping adjacent Zstandard blocks."""
    if not data.startswith(b'RSCC\x02\x00\x00\x00') or data[-4:]!=b'RSCC':
        raise ValueError('Expected Godot Zstandard scene')
    lib=ctypes.CDLL('libzstd.so.1')
    def decode(frame,capacity):
        target=ctypes.create_string_buffer(capacity)
        count=lib.ZSTD_decompress(target,capacity,frame,len(frame))
        if count<0 or count>capacity:raise ValueError('Bad compressed scene block')
        return target.raw[:count]
    mode,step,total=struct.unpack_from('<III',data,4)
    count=total//step+1
    table=struct.unpack_from('<%dI'%count,data,16)
    start=16+4*count
    raw=bytearray()
    for size in table:
        raw+=decode(data[start:start+size],step)
        start+=size
    assert len(raw)==total and start==len(data)-4
    block=512*1024
    frames=[]
    dest=ctypes.create_string_buffer(block*2)
    for start in range(0,total+1,block):
        src=bytes(raw[start:start+block])
        n=lib.ZSTD_compress(dest,len(dest),src,len(src),16)
        if n<0:raise RuntimeError('Could not repack scene')
        frame=dest.raw[:n]
        if decode(frame,block)!=src:raise RuntimeError('Scene round trip changed data')
        frames.append(frame)
    return b'RSCC'+struct.pack('<III',mode,block,total)+struct.pack('<%dI'%len(frames),*map(len,frames))+b''.join(frames)+b'RSCC'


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
