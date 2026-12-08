#!/usr/bin/env python3
"""Deduplicate the three Ballhog 3x3 body poses in the shared SMZ atlas.

Only Ballhog's own 27-tile range is rewritten. The two common top corners and
the common bottom strip are stored once, leaving five reusable slots. The
fixed VRAM bank boundary and all other object mappings remain unchanged.
"""
import struct
from check_sprite_assets import frames


# Coordinates in the original 3x3 sprite (column-major), then width/height.
PARTS = {
    0: ((0,0,2,2), (0,2,3,1), (2,0,1,2)),
    1: ((0,0,3,2), (0,2,3,1)),
    3: ((0,0,1,1), (0,1,3,2), (1,0,2,1)),
}


# Independent compositing check, preserving palette/priority and placement.
def render(row, bank):
    pixels = {}
    for y,size,word,x in row:
        w,h = (size>>2)+1,(size&3)+1
        for px in range(w*8):
            for py in range(h*8):
                xx = w*8-1-px if word&0x800 else px
                yy = h*8-1-py if word&0x1000 else py
                tile = bank[(word&2047)+(xx//8)*h+yy//8]
                b = tile[(yy&7)*4+(xx&7)//2]
                c = b&15 if xx&1 else b>>4
                if c:
                    pixels[x+px,y+py] = (word&0xe000,c)
    return pixels


def deduplicate_ballhog(raw, mapping, other_mappings):
    tiles = [raw[i:i+32] for i in range(0, len(raw), 32)]
    old = frames(mapping)
    assert len(old) == 6
    # Repeated invocation on the already optimized mapping is harmless.
    if [len(row) for row in old] == [4,3,2,4,1,1]:
        return raw, mapping
    assert [len(row) for row in old] == [2,2,2,2,1,1]
    ids = sorted({(old[f][1][2]&2047)+i for f in PARTS for i in range(9)})
    assert all(old[f][1][1] == 10 and not old[f][1][2]&0x1800 for f in PARTS)
    assert len(ids) == 27 and ids == list(range(ids[0], ids[0]+27))
    used = set(ids)
    for data in other_mappings:
        for row in frames(data):
            for _, size, word, _ in row:
                start = word&2047
                assert not used.intersection(range(start, start+((size>>2)+1)*((size&3)+1)))
    canonical = {i: next(j for j in ids if tiles[j] == tiles[i]) for i in ids}

    def sequence(f, part):
        x,y,w,h = part
        base = old[f][1][2]&2047
        return [canonical[base+xx*3+yy] for xx in range(x,x+w) for yy in range(y,y+h)]

    successor, predecessor = {}, {}
    for f, parts in PARTS.items():
        for part in parts:
            seq = sequence(f, part)
            for a,b in zip(seq,seq[1:]):
                assert successor.setdefault(a,b) == b and predecessor.setdefault(b,a) == a
    unique = sorted(set(canonical.values()))
    order = []
    for i in unique:
        if i in predecessor:
            continue
        order.append(i)
        while i in successor:
            i = successor[i]
            order.append(i)
    assert len(order) == len(unique) == 22 and set(order) == set(unique)
    start = ids[0]
    position = {i:start+j for j,i in enumerate(order)}
    packed = tiles.copy()
    packed[start:start+27] = [tiles[i] for i in order] + [bytes(32)]*5

    rows = [list(row) for row in old]
    for f, parts in PARTS.items():
        oy,_,word,ox = old[f][1]
        rows[f] = [old[f][0]]
        for x,y,w,h in parts:
            seq = sequence(f,(x,y,w,h))
            pos = position[seq[0]]
            assert [position[i] for i in seq] == list(range(pos,pos+len(seq)))
            rows[f].append((oy+y*8,(w-1)*4+h-1,(word&0xf800)|pos,ox+x*8))

    for before,after in zip(old,rows):
        assert render(before,tiles) == render(after,packed)
    data = bytearray(len(rows)*2)
    for i,row in enumerate(rows):
        struct.pack_into('>H',data,i*2,len(data))
        data += struct.pack('>H',len(row))
        data += b''.join(struct.pack('>bBHh',*piece) for piece in row)
    return b''.join(packed), bytes(data)
