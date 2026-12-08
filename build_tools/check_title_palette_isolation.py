#!/usr/bin/env python3
"""Verify the chained title art, Final mappings and reserved star colour."""
from pathlib import Path
import hashlib
import struct
import subprocess
from convert_s1_ss_background import enigma, kosinski_plus_decode

ROOT = Path(__file__).resolve().parents[1]
REF = '367ee20fd5a67383c9b57a0c00f0e56ba5c7758a'
def read(path): return (ROOT / path).read_bytes()
def old(path): return subprocess.check_output(['git','show',REF+':'+path],cwd=ROOT)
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
assert counts == [271,667,143,14]
assert raw[0][:32] == bytes(32)
assert raw[0] == old(base+names[0]+'.unc')[:271*32]
assert raw[1][16*32:20*32] == old(base+names[0]+'.unc')[271*32:]
for n,a in zip(names,raw):
    assert len(a)%32 == 0 and decode(read(base+n+'.kosp')) == a
assert sum(counts) == 0x447 and sum(counts) <= 0x600
assert blob_id(raw[1]) == '55b54ae9fc95f80b85451fd7ccad59a4434e3c99'
assert raw[3] == old(base+names[3]+'.unc')
plane = enigma(read('tilemaps/Title Emblem.eni'),0)
assert len(plane) == 40*28
assert all((tile&0x7ff)<counts[0] for tile in plane)
assert all(not (tile&0x7ff) for tile in plane[22*40:24*40])
pal = words(read('palette/Title Background.bin')+read('palette/Title Foreground.bin'))
oldpal = words(old('palette/Title Background.bin')+old('palette/Title Foreground.bin'))
assert len(pal) == 64 and pal[48:] == oldpal[48:]
assert pal[32:48] == (0xE20,0xC00,0xE22,0xE44,0xE66,0xE88,0xEEE,0xAAA,0x888,0x666,0x24,0x248,0x8AE,0x68C,0,0)
mapping = read('mappings/sprite/Sonic & Tails on the title screen.bin')
assert blob_id(mapping) == '9043da60d1c1eebef36dd75b28c080ef4b1b2929'
for i in range(21):
    off = struct.unpack_from('>H',mapping,2*i)[0]
    n = struct.unpack_from('>H',mapping,off)[0]
    for j in range(n):
        y,size,tile,x = struct.unpack_from('>BBHH',mapping,off+2+6*j)
        assert (tile&0x7ff)+((size>>2&3)+1)*((size&3)+1) <= counts[1]
        assert tile>>13&3 in (1,2)
        if i not in (15,20) and tile>>13&3 == 1:
            a = (tile&0x7ff)*32
            b = a+((size>>2&3)+1)*((size&3)+1)*32
            assert all(14 not in (v>>4,v&15) for v in raw[1][a:b])
for part in (1,2):
    path = f'tilemaps/Title Background - {part}.kosp'
    tiles = words(decode(read(path)))
    original = words(decode(old(path)))
    assert len(tiles)==len(original)==32*28
    assert all(0x3AA <= (tile&0x7ff)<0x439 for tile in tiles)
    for x,tile in zip(original,tiles):
        assert x&0x9800 == tile&0x9800
        if tile>>13&3 == 1:
            t = (tile&0x7ff)-0x3AA
            assert all(14 not in (v>>4,v&15) for v in raw[2][t*32:(t+1)*32])
assert all(not (v&~0xeee) for v in words(read('palette/Title Star Cycle.bin')))
print('Final title sprites, shared palette, star colour and chained VRAM verified.')
