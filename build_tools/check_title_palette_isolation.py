#!/usr/bin/env python3
"""Verify Final emblem and retained Mystic Island title assets remain isolated."""
from pathlib import Path
import struct
import hashlib
import subprocess
from convert_s1_ss_background import enigma, kosinski_plus_decode
from import_ehz2_pp_background import nemesis

ROOT = Path(__file__).resolve().parents[1]
REFERENCE = '282a4bc5407596937292724e50e0d4b852944f10'

def old(path):
    return subprocess.check_output(['git', 'show', REFERENCE + ':' + path], cwd=ROOT)

def read(path):
    return (ROOT / path).read_bytes()

def words(data):
    return struct.unpack('>' + 'H' * (len(data)//2), data)

def decode(data):
    raw, end = kosinski_plus_decode(data)
    assert end == len(data)
    return raw

def appearance(art, tile, pal, line):
    return tuple(pal[line*16+c] if c else -1 for b in art[tile*32:(tile+1)*32] for c in (b>>4,b&15))

oldpal = words(old('palette/Title Screen.bin'))
newpal = words(read('palette/Title Background.bin') + read('palette/Title Foreground.bin'))
assert len(newpal) == 64
assert newpal[:16] == oldpal[:16] and newpal[16] == oldpal[16]
assert newpal[48:] == (0xC00,0,0xC00,0xE44,0xE66,0xE88,0x0EE,0x0AE,0x06A,0x026,0xEEE,0xEAA,0x00C,0x006,0x002,0x0E8)
oldart = old('art/kosinski/level/8x8 - Title.unc')
emblem = read('art/kosinski/level/8x8 - Title.unc')
background = read('art/kosinski/level/8x8 - Title Background.unc')
characters = read('art/kosinski/level/Title Sonic and Tails.unc')
for stem, raw in [('8x8 - Title', emblem), ('8x8 - Title Background', background),
                  ('Title Sonic and Tails', characters)]:
    assert decode(read('art/kosinski/level/' + stem + '.kosp')) == raw
def blob_id(data):
    return hashlib.sha1(f'blob {len(data)}\0'.encode() + data).hexdigest()

assert len(emblem) == 0x113*32 and emblem[:32] == bytes(32)
assert blob_id(emblem) == 'a83bbd01a9b9c707612f9cbbd02e2f4b9d947510'
assert len(emblem)//32 <= 0x200
assert len(background) % 32 == 0 and 0x400 + len(background)//32 <= 0x580
assert len(characters) == 0xC1*32
emblem_map = read('tilemaps/Title Emblem.eni')
assert blob_id(emblem_map) == 'f9be652d4038236fc872abc87323930f62213e9e'
plane = enigma(emblem_map, 0)
assert len(plane) == 40*28
assert all(not (tile & 0x7FF) for tile in plane[22*40:24*40])
assert all((tile & 0x7FF) < 0x113 for tile in plane)
assert all((tile & 0xE000) == 0xE000 for tile in plane[:24*40])
assert blob_id(characters) == 'ed655eaaf3e5f90a011e81dd166d9e03b52c4767'
assert blob_id(read('mappings/sprite/Sonic & Tails on the title screen.bin')) == 'b06a370d5d26d4f925fb51a7d53b567e65445c11'
prompt_path = 'art/kosinski/level/Press Start Button.kosp'
old_prompt, new_prompt = decode(old(prompt_path)), decode(read(prompt_path))
assert new_prompt == read('art/kosinski/level/Press Start Button.unc')
assert len(old_prompt) == len(new_prompt) == 14*32
assert read('mappings/sprite/press start button.bin') == old('mappings/sprite/press start button.bin')
for tile in range(14):
    assert appearance(old_prompt,tile,oldpal,3) == appearance(new_prompt,tile,newpal,3)
old_plane = enigma(old('tilemaps/Title Emblem.eni'),0)
for x,y in zip(old_plane[24*40:],plane[24*40:]):
    if x & 0x7FF:
        assert appearance(oldart,x&0x7FF,oldpal,x>>13&3) == appearance(emblem,y&0x7FF,newpal,y>>13&3)
for part in (1, 2):
    path = f'tilemaps/Title Background - {part}.kosp'
    a, b = words(decode(old(path))), words(decode(read(path)))
    assert len(a) == len(b) == 32*28
    for x,y in zip(a,b):
        tile, line = y&0x7FF, y>>13&3
        assert line < 2 and 0x400 <= tile < 0x400 + len(background)//32
        assert x&0x9800 == y&0x9800
        assert appearance(oldart,x&0x7FF,oldpal,x>>13&3) == appearance(background,tile-0x400,newpal,line)
oldchars = nemesis(old('art/nemesis/Title Sonic and Tails.nem'))
path = 'mappings/sprite/Sonic & Tails on the title screen.bin'
oldmap, newmap = old(path), read(path)
for i in range(2):
    off = struct.unpack_from('>H', oldmap, 2*i)[0]
    assert off == struct.unpack_from('>H', newmap, 2*i)[0]
    n = struct.unpack_from('>H', oldmap, off)[0]
    assert n == struct.unpack_from('>H', newmap, off)[0]
    changed = total = error = 0
    for j in range(n):
        k = off+2+j*6
        y,size,tile,x = struct.unpack_from('>BBHH',oldmap,k)
        yy,ss,tt,xx = struct.unpack_from('>BBHH',newmap,k)
        assert (y,size,tile&0x9FFF,x) == (yy,ss,tt&0x9FFF,xx)
        line = tt>>13&3
        assert line >= 2
        for t in range(tile&0x7FF, (tile&0x7FF)+((size>>2&3)+1)*((size&3)+1)):
            for before,after in zip(appearance(oldchars,t,oldpal,2-i),appearance(characters,t,newpal[:48]+oldpal[48:],line)):
                assert (before == -1) == (after == -1)
                if before == -1: continue
                total += 1
                changed += before != after
                error += sum((((before>>shift)&14)-((after>>shift)&14))**2 for shift in (0,4,8))
    assert [total,changed,error] == [[5358,852,6712],[3431,733,4224]][i]
    print(('Sonic','Tails')[i],total,changed,error)
print('Final emblem matches imported art and map; background, characters and prompt remain isolated.')
