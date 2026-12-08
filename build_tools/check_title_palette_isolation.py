#!/usr/bin/env python3
"""Verify the chained title art, Final mappings and shared emblem palette."""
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
names = ['8x8 - Title','Title Sonic and Tails','8x8 - Title Background','Menu Font']
raw = [read(base+n+'.unc') for n in names]
counts = [len(a)//32 for a in raw]
assert counts == [271,667,281,70]
assert raw[0][:32] == bytes(32)
assert blob_id(raw[0]) == '3eac08edfdd7c2bcaf40351707411bfeaf26cd9a'
for n,a in zip(names,raw):
    assert len(a)%32 == 0 and decode(read(base+n+'.kosp')) == a
assert sum(counts) == 0x509 and sum(counts) <= 0x600
assert blob_id(raw[1]) == '6cc346e1e2447429893a4f29de77d1fa07bd61d8'
assert blob_id(raw[2]) == '3b693e12fb28d83a234dc0cd4be1237c4434db7d'
assert blob_id(raw[3]) == '33fda2026f565305bb51d2ec520e7a8220747868'
assert blob_id(read('tilemaps/Title Emblem.eni')) == 'b1ba62376414986ee20b4d2566ac0f9b9724dbda'
plane = enigma(read('tilemaps/Title Emblem.eni'),0)
assert len(plane) == 40*28
assert all((tile&0x7ff)<counts[0] for tile in plane)
assert all(not (tile&0x7ff) for tile in plane[22*40:28*40])
assert all(tile>>13&3 == 1 for tile in plane)
assert all((tile&0x7ff) < 221 for tile in plane)
intro = read('objects/91 Title Sonic And Tails.asm').decode()
main = read('md-main.asm').decode()
assert 'dc.w $4106,$4107,$4108,$4109,$410A,$410B,$410C,$410D,$410E' in intro
assert 'TitleIntro_CycleStar' not in intro
assert 'TitleIntro_StarColors' not in intro
handler = read('objects/92 Title screen palette handler.asm').decode()
assert 'jsr\t(TitlePalette_Prepare).l' in main
for event in ('StartEmblem','Reveal','Flash','Finish'):
    assert 'jsr\t(TitlePalette_'+event+').l' in intro
assert 'lea\t(v_palette_fading_line_4).w,a2' in handler
assert '#TitlePalette_Update,code(a1)' in handler
assert 'PaletteTransition_Start' not in intro
assert 'v_palette' not in intro
deform = main.split('Deform_TitleScreen:')[1].split('Deform_EHZ:')[0]
assert 'v_palette' not in deform and 'v_bgscroll_buffer' not in deform
assert 'Kosp_TitleEmblemExtra' not in main
pal = words(read('palette/Title Background.bin')+read('palette/Title Foreground.bin'))
assert len(pal) == 64
assert pal[:16] == (0xe20,0,0xeee,0x8ee,0x4ae,0x48c,0x468,0x424,0xec6,0xcc4,0x666,0x20,0x42,0x84,0x2a6,0xaaa)
assert pal[16:32] == (0xe20,0,0xc00,0xa66,0xea8,0xeca,0xeee,0xae,0x8e,0x6c,0x8ce,0xeec,0x4a,6,0xc,2)
assert pal[32:48] == (0xe20,0xc00,0xe22,0xe44,0xe66,0xe88,0xeee,0xaaa,0x888,0x666,0x24,0x248,0x8ae,0x68c,0,0xeaa)
assert pal[48:] == (0xc00,0,0xeee,0,0,0,0xeee,0xee,0xae,0x6a,0,0,0xe20,0xe42,0xe84,0xec4)
prompt_indices = {n for v in raw[3] for n in (v>>4,v&15)}
assert prompt_indices == {0,1,6,7,8,9}
# Shared font's grayscale/gold palette indices must remain aligned.
level_pal = words(read('palette/Level Select.bin'))
assert tuple(level_pal[i] for i in (1,6,7,8,9)) == (0,0xeee,0xaaa,0x888,0x444)
assert all(level_pal[48+i] == pal[48+i] for i in (1,6,7,8,9))
level_select = read('_inc/LevelSelect.asm').decode()
assert 'MenuScreen_Highlight = $6000' in level_select
assert 'bsr.w\tMenuFont_Load' in main
menu_setup = level_select.split('MenuScreen_Prepare:')[1].split('MenuScreen_Show:')[0]
assert 'bsr.w\tMenuFont_Load' in menu_setup
assert '(Kosp_MenuFont).l' in level_select
assert raw[3][:32] == bytes(32)
bg = enigma(read('mappings/misc/S3 Level Select.eni'), 0x6000)
assert len(bg) == 40*28 and all((v&0x7ff) <= 10 for v in bg)
assert all(v>>13&3 == 3 for v in bg)
bg_art = read('art/uncompressed/S3 Level Select Background.unc')
assert {n for v in bg_art for n in (v>>4,v&15)} == {0,2,4}
# The blinking prompt is now a high-priority Plane A tile row, not 15 sprites.
import re
prompt = read('objects/93 Press Start Button.asm').decode()
glyphs = re.findall(r'dc\.w \$E000\+ArtTile_Title_MenuFont\+\$([0-9A-F]+)',prompt)
assert ''.join(chr(int(x,16)+32) for x in glyphs) == 'PRESS START'
assert '#vram_fg+planeLocH40((40-TitlePrompt_Width)/2,TitlePrompt_Row),d2' in prompt
assert 'DisplaySprite' not in prompt
assert 'dc.b $1F,0,1,$FF' in prompt
reserved = set(range(1,16))-prompt_indices
water_slots = {2,12,13,14,15}
assert water_slots <= reserved
assert not water_slots & {3,4,5,6,11}
assert all(pal[48+i] == 0 for i in reserved-water_slots)
rim = read('mappings/sprite/Title Emblem.asm').decode()
for word in ('$A0F6','$A0FA','$A0FD','$A100'):
    assert rim.count(word) == 2
assert rim.count('$A104') == 1
assert all(n in (0,1,6) for v in raw[0][260*32:262*32] for n in (v>>4,v&15))
assert pal[16+6] == 0xeee
assert pal[16+1] == 0
assert 'EmblemExtra' not in rim
# Independent pixel check of the corrected white/gold emblem and separate numeral.
# The emblem uses Tails' existing white and four distinct warm shades.
assert pal[16+6] == 0xEEE
assert tuple(pal[16+i] for i in (7,8,9,12)) == (0x0AE,0x08E,0x06C,0x04A)
pieces = [[140,135,4,4,221],[172,135,1,4,237],[140,167,4,1,241],[172,167,1,1,245]]
def pixel(tile,x,y):
    t,line=tile&0x7ff,tile>>13&3
    if tile&0x800: x=7-x
    if tile&0x1000: y=7-y
    v=raw[0][t*32+y*4+x//2]
    n=v&15 if x&1 else v>>4
    return pal[line*16+n] if n else 0xffff
# Eight silver stars retain the original silhouette and use Tails' tail highlights.
star_centers = ((147,26),(172,26),(127,36),(192,36),(112,52),(207,52),(106,74),(213,74))
star_pattern = ("....6....","...656...","...555...","366656663",".3455543.","..65356..",".663.366.",".63...36.",".3.....3.")
# Check just the star pixels, not the varying gold field behind them.
# The complete composite hash below also covers the silver bevel.
for cx,cy in star_centers:
    for dy,row in enumerate(star_pattern):
        for dx,s in enumerate(row):
            if s == '.': continue
            x,y = cx+dx-4,cy+dy
            assert pixel(plane[(y//8)*40+x//8],x&7,y&7) == pal[16+int(s,16)]
for x,y,cols,rows,start in pieces:
    size=((y-88)&255)<<8 | (cols-1)<<2 | (rows-1)
    assert rim.count(f'dc.w ${size:04X},${0xc000|start:04X},${(x-160)&65535:04X}') == 2
    for t in range(start,start+cols*rows):
        assert all(n in (0,1,2,3,4,5,6,14,15) for v in raw[0][t*32:(t+1)*32] for n in (v>>4,v&15))
h=2166136261
for y in range(224):
    for x in range(320):
        c=pixel(plane[(y//8)*40+x//8],x&7,y&7)
        for sx,sy,cols,rows,start in pieces:
            dx,dy=x-sx,y-sy
            if 0<=dx<cols*8 and 0<=dy<rows*8:
                q=pixel(0x4000|(start+(dx//8)*rows+dy//8),dx&7,dy&7)
                if q!=0xffff: c=q
        for b in (c>>8,c&255):
            h=((h^b)*16777619)&0xffffffff
assert h == 0xf6bfe36f
mapping = read('mappings/sprite/Sonic & Tails on the title screen.bin')
assert blob_id(mapping) == 'bd34e00ad0df9893847ea68b4cc9956c2b99bffb'
assert struct.unpack_from('>H',mapping)[0] == 16*2
for i in range(16):
    off=struct.unpack_from('>H',mapping,2*i)[0]
    n=struct.unpack_from('>H',mapping,off)[0]
    assert n>0
    for j in range(n):
        y,size,tile,x=struct.unpack_from('>BBHH',mapping,off+2+6*j)
        count=((size>>2&3)+1)*((size&3)+1)
        t,line=tile&0x7ff,tile>>13&3
        assert t+count<=counts[1]
        indices={n for v in raw[1][t*32:(t+count)*32] for n in (v>>4,v&15)}
        if i in (9,10,11):
            assert line==3 and indices <= {0,3,4,5,6,11}
        else:
            assert line in (1,2)
            if line==1: assert not (indices & {2,14,15})
            if line==2: assert 15 not in indices
# Source SS4 palette line 3 is now line 1, water line 2 is remapped
# to five unused indices on line 4; no font or star slot is touched.
seen = set()
for part in (1,2):
    path = f'tilemaps/Title Background - {part}.kosp'
    tiles = words(decode(read(path)))
    assert len(tiles)==32*28
    for i, tile in enumerate(tiles):
        if tile == 0:
            continue
        t, line = tile & 0x7ff, tile >> 13 & 3
        assert 0x3AA <= t < 0x495
        seen.add(t)
        assert line == (3 if i//32 >= 20 else 0)
        art = raw[2][(t-0x3AA)*32:(t-0x3AA+1)*32]
        if line == 3:
            assert {n for v in art for n in (v>>4,v&15)} <= water_slots | {0}
assert seen == set(range(0x3AA,0x495))
assert 'ArtTile_Title_Background+TitleBackground_TileCount' in read('_definitions/s2.constants.asm').decode()
assert 'moveq\t#72-1,d1' in main and 'move.w\t#128-1,d1' in main and 'moveq\t#24-1,d1' in main
# Every cell in the upper waterfall is filled by opaque water art.
for part in (1,2):
    ts = words(decode(read(f'tilemaps/Title Background - {part}.kosp')))
    for t in ts[20*32:25*32]:
        assert t >> 13 & 3 == 3
        data = raw[2][((t&0x7ff)-0x3aa)*32:((t&0x7ff)-0x3aa+1)*32]
        assert all(v>>4 and v&15 for v in data)
# Both falls start with the original crest; alternating body tiles
# share their edge scanlines, so the repeated vertical texture has no jump.
for part in (1,2):
    ts = words(decode(read(f'tilemaps/Title Background - {part}.kosp')))
    rows = [ts[i*32:(i+1)*32] for i in range(28)]
    assert rows[20] == rows[25]
    assert rows[21] == rows[23] == rows[26]
    assert rows[22] == rows[24] == rows[27]
    assert rows[21] != rows[22]
    for a,b in zip(rows[21],rows[22]):
        assert a&0xf800 == b&0xf800
        assert (b&0x7ff)-(a&0x7ff) == 4
        aa=raw[2][((a&0x7ff)-0x3aa)*32:((a&0x7ff)-0x3aa+1)*32]
        bb=raw[2][((b&0x7ff)-0x3aa)*32:((b&0x7ff)-0x3aa+1)*32]
        assert aa[-4:] == bb[:4] and bb[-4:] == aa[:4]
        # The cyclic indices must progress forward in BOTH tiles. A vertical
        # reversal preserves the seam but reverses the animation direction.
        def nibbles(data): return [n for v in data for n in (v>>4,v&15)]
        p,q = nibbles(aa),nibbles(bb)
        for x in range(8):
            steps = [(v[y*8+x]-v[(y-1)*8+x])%4
                     for v in (p,q) for y in range(1,8)]
            assert all(d in (0,1) for d in steps)
            assert sum(steps) == 4
# Sprite-only bank: verify bounds, no accidental use of palette slots or
# off-screen wrapping, and H40 scanline budget across all 512 scroll phases.
islands = read('mappings/sprite/Title Islands.asm').decode()
entries = [(int(x),int(y)-128,int(size,16)>>8,int(t),int(w))
           for x,y,size,t,w in re.findall(
               r'dc\.w (\d+),(\d+),\$([0-9A-F]+),ArtTile_Title_Islands\+(\d+),(\d+)',islands)]
assert len(entries) == 17
used = set()
for x,y,size,t,w in entries:
    h = (size&3)+1
    assert w == ((size>>2)+1)*8 and 0 <= x < 512 and 160 <= y < 200
    assert y+h*8 <= 200 and t+w//8*h <= 46
    used.update(range(t,t+w//8*h))
assert used == set(range(46))
max_count=max_width=0
for scroll in range(512):
    for y in range(160,200):
        active = [w for x,sy,size,t,w in entries
                  if sy <= y < sy+8*((size&3)+1)
                  and ((x-scroll)%512 < 320 or (x-scroll)%512+w > 512)]
        max_count=max(max_count,len(active))
        max_width=max(max_width,sum(active))
assert max_count == 12 and max_width == 192
assert 'TitleIslands_Append' in main
print('Island-only worst scanline:',max_count,'sprites,',max_width,'pixels')
print('Shared emblem, SS4 background, font, palettes and chained VRAM verified.')
