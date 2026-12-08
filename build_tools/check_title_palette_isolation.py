#!/usr/bin/env python3
"""Verify the chained title art, Final mappings and reserved star colour."""
from pathlib import Path
import hashlib
import struct
from convert_s1_ss_background import enigma, kosinski_plus_decode

ROOT = Path(__file__).resolve().parents[1]
def read(path): return (ROOT / path).read_bytes()
def words(data): return struct.unpack('>'+'H'*(len(data)//2),data)
def blob_id(data): return hashlib.sha1(f'blob {len(data)}\0'.encode()+data).hexdigest()
def decode(data):
    raw,end = kosinski_plus_decode(data)
    assert data[end:] in (b'', b'\0')  # compressor may word-align
    return raw
base = 'art/kosinski/level/'
names = ['8x8 - Title','Title Sonic and Tails','8x8 - Title Background','Press Start Button']
raw = [read(base+n+'.unc') for n in names]
counts = [len(a)//32 for a in raw]
assert counts == [271,667,141,14]
assert raw[0][:32] == bytes(32)
assert blob_id(raw[0]) == 'a7c0cbda8ee9fe35409d6b49e0e09f47003f32c7'
for n,a in zip(names,raw):
    assert len(a)%32 == 0 and decode(read(base+n+'.kosp')) == a
assert sum(counts) == 0x445 and sum(counts) <= 0x600
assert blob_id(raw[1]) == '55b54ae9fc95f80b85451fd7ccad59a4434e3c99'
assert blob_id(raw[2]) == '2e1c905fd19dcee2e0d857341b2db2ee8d4c924a'
assert blob_id(raw[3]) == '6121e1cc0d52fceef00516b9e0a5748819738777'
assert blob_id(read('tilemaps/Title Emblem.eni')) == 'eb0e6164625bcf39533ae9d07f21f7db4aaaf28b'
plane = enigma(read('tilemaps/Title Emblem.eni'),0)
assert len(plane) == 40*28
assert all((tile&0x7ff)<counts[0] for tile in plane)
assert all(not (tile&0x7ff) for tile in plane[22*40:28*40])
assert 'dc.w $6106,$6107,$6108,$6109,$610A,$610B,$610C,$610D,$610E' in read('objects/91 Title Sonic And Tails.asm').decode()
pal = words(read('palette/Title Background.bin')+read('palette/Title Foreground.bin'))
assert len(pal) == 64
assert pal[:16] == (0xC00,0x800,0xA66,0xEA8,0xECA,0xEEE,0xE66,0xE22,0x80,0x60,0x48,0x6C,0xAE,0x4A0,0x6A4,0x68C)
assert pal[48:] == (0xc00,0x0,0xc00,0xe44,0xe66,0xe88,0xee,0xae,0x6a,0x26,0xeee,0xeaa,0xc,0x6,0x0,0x0)
assert pal[32:48] == (0xe20,0xc00,0xe22,0xe44,0xe66,0xe88,0xeee,0xaaa,0x888,0x666,0x24,0x248,0x8ae,0x68c,0x0,0xeaa)
assert pal[31] == 0x002
# Two palette-3 entries are reserved for the future SS4 import.
reserved = {14, 15}
assert all(pal[48+i] == 0 for i in reserved)
def check_tile_palette(art, tile, line):
    indices = {n for v in art[tile*32:(tile+1)*32] for n in (v>>4, v&15)}
    if line == 3:
        assert not (indices & reserved)
    elif line == 1:
        assert 14 not in indices  # character star cycle
    else:
        assert line == 2
for tile in plane:
    check_tile_palette(raw[0], tile&0x7ff, tile>>13&3)
for tile in (0x6106,0x6107,0x6108,0x6109,0x610A,0x610B,0x610C,0x610D,0x610E):
    check_tile_palette(raw[0], tile&0x7ff, tile>>13&3)
for tile in range(14):
    check_tile_palette(raw[3], tile, 3)
# Rim pieces and white TM must use the palette in their sprite mappings.
import re
rim_source = read('objects/Title Emblem.asm').decode()
for start, count in ((246,4),(250,3),(253,3),(256,4),(260,2)):
    entries = [int(x,16) for x in re.findall(r'dc\.w\s+\$[0-9A-Fa-f]{4},\$([0-9A-Fa-f]{4}),\$[0-9A-Fa-f]{4}',rim_source) if int(x,16)&0x7ff == start]
    assert entries and len(set(entries)) == 1
    line = entries[0]>>13&3
    for tile in range(start,start+count):
        check_tile_palette(raw[0], tile, line)
    if start == 260:
        assert all(n == 0 or pal[line*16+n] in (0,0xEEE) for v in raw[0][260*32:262*32] for n in (v>>4,v&15))

# The numeral and lower-ribbon shadows have separate palette mappings.
extra = read(base+'Title Emblem Extra.unc')
assert len(extra) == 10*32
assert decode(read(base+'Title Emblem Extra.kosp')) == extra
extra_base = 0x445
assert extra_base+len(extra)//32 <= 0x600
pieces = [[140,135,4,4,2,221,"numeral 2"],[172,135,1,4,2,237,"numeral 2"],[140,167,4,1,2,241,"numeral 2"],[172,167,1,1,2,245,"numeral 2"],[80,136,2,2,1,1093,"ribbon shade"],[224,136,2,2,1,1097,"ribbon shade"],[88,128,1,1,1,1101,"ribbon shade"],[224,128,1,1,1,1102,"ribbon shade"]]
def pixel(tile, x, y):
    t, line = tile&0x7ff, tile>>13&3
    src = extra if t >= extra_base else raw[0]
    if t >= extra_base: t -= extra_base
    if tile&0x800: x = 7-x
    if tile&0x1000: y = 7-y
    b = src[t*32+y*4+x//2]
    i = b&15 if x&1 else b>>4
    return pal[line*16+i] if i else 0xffff
for x,y,cols,rows,line,start,label in pieces:
    attr = 0x8000 | line<<13
    word = f'${attr:04X}+ArtTile_Title_EmblemExtra+${start-extra_base:04X}' if start >= extra_base else f'${attr|start:04X}'
    size = ((y-88)&255)<<8 | (cols-1)<<2 | (rows-1)
    assert rim_source.count(f'dc.w ${size:04X},{word},${(x-160)&65535:04X}') == 2
    if label == 'ribbon shade':
        assert y >= 128 and line == 1
    for t in range(start,start+cols*rows):
        src = extra if t >= extra_base else raw[0]
        k = t-extra_base if t >= extra_base else t
        indices = {n for v in src[k*32:(k+1)*32] for n in (v>>4,v&15)}
        assert indices <= ({0,1,2,3,4,5,6,14,15} if label=='numeral 2' else {0,15})
# Verify the original RGB444 gradients and the intentional numeral extraction.
# Sprite pieces are disjoint except where the numeral should cover the backing.
h = 2166136261
for y in range(224):
    for x in range(320):
        c = pixel(plane[(y//8)*40+x//8],x&7,y&7)
        for sx,sy,cols,rows,line,start,label in reversed(pieces):
            dx,dy = x-sx,y-sy
            if 0 <= dx < cols*8 and 0 <= dy < rows*8:
                q = pixel((line<<13)|(start+(dx//8)*rows+dy//8),dx&7,dy&7)
                if q != 0xffff: c = q
        for b in (c>>8,c&255):
            h = ((h^b)*16777619)&0xffffffff
assert h == 0xd08a4ae1
mapping = read('mappings/sprite/Sonic & Tails on the title screen.bin')
assert blob_id(mapping) == '84c3a40c4f9ca9b296626447f7e8532be99f466d'
assert struct.unpack_from('>H',mapping)[0] == 16*2
seen = set()
for i in range(16):
    off = struct.unpack_from('>H',mapping,2*i)[0]
    n = struct.unpack_from('>H',mapping,off)[0]
    assert n > 0
    frame = mapping[off:off+2+6*n]
    assert frame not in seen
    seen.add(frame)
    for j in range(n):
        y,size,tile,x = struct.unpack_from('>BBHH',mapping,off+2+6*j)
        assert (tile&0x7ff)+((size>>2&3)+1)*((size&3)+1) <= counts[1]
        assert tile>>13&3 in (1,2)
        if i not in (12,15) and tile>>13&3 == 1:
            a = (tile&0x7ff)*32
            b = a+((size>>2&3)+1)*((size&3)+1)*32
            assert all(14 not in (v>>4,v&15) for v in raw[1][a:b])
        if tile>>13&3 == 2:
            a = (tile&0x7ff)*32
            b = a+((size>>2&3)+1)*((size&3)+1)*32
            assert all(15 not in (v>>4,v&15) for v in raw[1][a:b])
for part in (1,2):
    path = f'tilemaps/Title Background - {part}.kosp'
    tiles = words(decode(read(path)))
    assert blob_id(read(path)) == ('6f229fdb952caedb82e9588fc43a6c77dcf58723','af9491990e120bb16c68397aa3b400fcf54445e3')[part-1]
    assert len(tiles)==32*28
    assert all(0x3AA <= (tile&0x7ff)<0x437 for tile in tiles)
    assert all(tile>>13&3 == 0 for tile in tiles)
assert all(not (v&~0xeee) for v in words(read('palette/Title Star Cycle.bin')))
print('Final title sprites, shared palette, star colour and chained VRAM verified.')
