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
assert blob_id(raw[0]) == 'fb878aa8561214a338e8e38bc9f9c76141fddcef'
for n,a in zip(names,raw):
    assert len(a)%32 == 0 and decode(read(base+n+'.kosp')) == a
assert sum(counts) == 0x445 and sum(counts) <= 0x600
assert blob_id(raw[1]) == '55b54ae9fc95f80b85451fd7ccad59a4434e3c99'
assert blob_id(raw[2]) == '2e1c905fd19dcee2e0d857341b2db2ee8d4c924a'
assert blob_id(raw[3]) == '6121e1cc0d52fceef00516b9e0a5748819738777'
assert blob_id(read('tilemaps/Title Emblem.eni')) == 'd6c649f3b67678584c19b3eea6b9a220aab190fc'
plane = enigma(read('tilemaps/Title Emblem.eni'),0)
assert len(plane) == 40*28
assert all((tile&0x7ff)<counts[0] for tile in plane)
assert all(not (tile&0x7ff) for tile in plane[22*40:28*40])
assert 'dc.w $4106,$4107,$4108,$4109,$410A,$410B,$410C,$410D,$410E' in read('objects/91 Title Sonic And Tails.asm').decode()
pal = words(read('palette/Title Background.bin')+read('palette/Title Foreground.bin'))
assert len(pal) == 64
assert pal[:16] == (0xC00,0x800,0xA66,0xEA8,0xECA,0xEEE,0xE66,0xE22,0x80,0x60,0x48,0x6C,0xAE,0x4A0,0x6A4,0x68C)
assert pal[48:] == (0xc00,0x0,0x0,0x0,0xe66,0x0,0xee,0xae,0x6a,0x0,0xeee,0x0,0xc,0x6,0x0,0x0)
assert pal[32:48] == (0xe20,0xc00,0xe22,0xe44,0xe66,0xe88,0xeee,0xaaa,0x888,0x666,0x24,0x248,0x8ae,0x68c,0x0,0xee)
assert pal[31] == 0x026
# Seven palette-3 entries are reserved for the future SS4 import.
reserved = {2, 3, 5, 9, 11, 14, 15}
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
for tile in (0x4106,0x4107,0x4108,0x4109,0x410A,0x410B,0x410C,0x410D,0x410E):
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
# The numeral uses Sonic's palette (opaque black is index 14).
number_pieces = [[222,12],[234,8],[242,3],[243,1],[245,1]]
for start,n in number_pieces:
    assert start+n <= 246
    for tile in range(start,start+n):
        assert all(n in (0,1,2,3,4,5,6,14) for v in raw[0][tile*32:(tile+1)*32] for n in (v>>4,v&15))
assert rim_source.count('; numeral 2') == 10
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
