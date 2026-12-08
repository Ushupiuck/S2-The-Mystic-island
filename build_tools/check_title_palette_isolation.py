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
    assert end == len(data)
    return raw
base = 'art/kosinski/level/'
names = ['8x8 - Title','Title Sonic and Tails','8x8 - Title Background','Press Start Button']
raw = [read(base+n+'.unc') for n in names]
counts = [len(a)//32 for a in raw]
assert counts == [271,667,141,14]
assert raw[0][:32] == bytes(32)
assert blob_id(raw[0]) == '93ad2943f9f44df3f34477862f16faaf78edfd14'
for n,a in zip(names,raw):
    assert len(a)%32 == 0 and decode(read(base+n+'.kosp')) == a
assert sum(counts) == 0x445 and sum(counts) <= 0x600
assert blob_id(raw[1]) == '55b54ae9fc95f80b85451fd7ccad59a4434e3c99'
assert blob_id(raw[2]) == '2e1c905fd19dcee2e0d857341b2db2ee8d4c924a'
assert blob_id(raw[3]) == '6121e1cc0d52fceef00516b9e0a5748819738777'
assert blob_id(read('tilemaps/Title Emblem.eni')) == 'e207b5d7ebdd61b2c31ca27da2eeaa8eb9d85275'
plane = enigma(read('tilemaps/Title Emblem.eni'),0)
assert len(plane) == 40*28
assert all((tile&0x7ff)<counts[0] for tile in plane)
assert all(not (tile&0x7ff) for tile in plane[22*40:28*40])
assert 'dc.w $6106,$6107,$6108,$6109,$610A,$610B,$610C,$610D,$610E' in read('objects/91 Title Sonic And Tails.asm').decode()
pal = words(read('palette/Title Background.bin')+read('palette/Title Foreground.bin'))
assert len(pal) == 64
assert pal[:16] == (0xC00,0x800,0xA66,0xEA8,0xECA,0xEEE,0xE66,0xE22,0x80,0x60,0x48,0x6C,0xAE,0x4A0,0x6A4,0x68C)
assert pal[48:] == (0xC00,0,0xC00,0xE44,0xE66,0xE88,0x0EE,0x0AE,0x06A,0x026,0xEEE,0xEAA,0x00C,0x006,0x002,0x0E8)
assert pal[32:48] == (0xE20,0xC00,0xE22,0xE44,0xE66,0xE88,0xEEE,0xAAA,0x888,0x666,0x24,0x248,0x8AE,0x68C,0,0)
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
for part in (1,2):
    path = f'tilemaps/Title Background - {part}.kosp'
    tiles = words(decode(read(path)))
    assert blob_id(read(path)) == ('6f229fdb952caedb82e9588fc43a6c77dcf58723','af9491990e120bb16c68397aa3b400fcf54445e3')[part-1]
    assert len(tiles)==32*28
    assert all(0x3AA <= (tile&0x7ff)<0x437 for tile in tiles)
    assert all(tile>>13&3 == 0 for tile in tiles)
assert all(not (v&~0xeee) for v in words(read('palette/Title Star Cycle.bin')))
print('Final title sprites, shared palette, star colour and chained VRAM verified.')
