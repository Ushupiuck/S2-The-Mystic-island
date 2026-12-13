#!/usr/bin/env python3
"""Prove the SMZ split retained every actual frame and the fixed DPLC bank."""
import argparse
import subprocess
from pathlib import Path
from check_sprite_assets import frames
from import_ehz2_pp_background import nemesis
from check_sprite_palettes import moduled_art
from optimize_smz_ballhog import render

ROOT = Path(__file__).resolve().parents[1]
EXCLUSIVE = ('Disc','Door','Elec','Flame','Gird','Jun','Saw','Stomp','Trap','VanP')
INDEPENDENT = {
    'Cat': ('Enemy Caterkiller','Caterkiller',0x2000),
    'Hog': ('Enemy Ballhog (Horizontal)','Horizontal Ballhog',0x2000),
    'Floor': ('Collapsing Floor (Industrial)','SMZ Floor',0),
    'Swing': ('Swinging Spikeball','SMZ Swing',0),
}


def tiles(raw):
    assert len(raw)%32 == 0
    return [raw[i:i+32] for i in range(0,len(raw),32)]


def check(reference):
    def old(path):
        return subprocess.check_output(['git','show',reference+':'+path],cwd=ROOT)
    def new(path):
        return (ROOT/path).read_bytes()
    def mapping(name, prior=False):
        return frames((old if prior else new)('mappings/sprite/'+name+'.bin'))
    def module(name):
        return moduled_art(ROOT/('art/moduled kosinski/'+name+'.kospm'))
    path = 'art/uncompressed/SMZ Sprite Atlas.unc'
    before, after = tiles(old(path)), tiles(new(path))
    assert len(before)==462 and len(after)==282
    assert module('SMZ Sprite Atlas')==new(path)
    assert not (ROOT/'art/nemesis/SMZ Sprite Atlas.nem').exists()
    count=0
    def compare(before_rows, after_rows, bank, gfx=0, old_bank=None):
        nonlocal count
        assert len(before_rows)==len(after_rows)
        for a,b in zip(before_rows,after_rows):
            b=[(y,s,(t+gfx)&65535,x) for y,s,t,x in b]
            assert render(a,before if old_bank is None else old_bank)==render(b,bank)
            count+=1
    for name in EXCLUSIVE:
        a,b=mapping('SMZ '+name,True),mapping('SMZ '+name)
        if name=='Jun':
            # Preserve the external DPLC references and verify all resident rectangles.
            assert len(a)==len(b)==17
            assert old('art/uncompressed/SMZ Junction Gap.unc')==new('art/uncompressed/SMZ Junction Gap.unc')
            assert old('mappings/spriteDPLC/SMZ Junction.asm').splitlines()==new('mappings/spriteDPLC/SMZ Junction.asm').splitlines()
            for i,(x,y) in enumerate(zip(a,b)):
                if i<16:
                    assert x[:2]==y[:2]
                    x,y=x[2:],y[2:]
                compare([x],[y],after)
        else:
            compare(a,b,after)
    # SBZ A3/A9 deliberately share MMZ's 38-tile spinner and mappings.
    spin=module('MMZ1 Platforms')
    assert len(spin)==38*32
    assert spin==new('art/uncompressed/MMZ1 Sprite Atlas.unc')[:38*32]
    spinframes=mapping('MMZ Spin')
    assert len(spinframes)==7
    for frame in spinframes:
        for y,size,tile,x in frame:
            assert (tile&0x7FF)+((size>>2)+1)*((size&3)+1)<=38
    for name,(asset,mapname,pal) in INDEPENDENT.items():
        data=module(asset)
        bank=tiles(data)
        raw=ROOT/('art/uncompressed/'+asset+'.unc')
        if raw.exists():
            assert raw.read_bytes()==data
        compare(mapping('SMZ '+name,True),mapping(mapname),bank,pal)
        if name=='Hog':
            assert len(bank)==42 and len(set(bank))==42
    button=tiles(new('art/uncompressed/Platform button.unc'))
    assert nemesis(new('art/nemesis/Platform button.nem'))==b''.join(button)
    compare(mapping('SMZ But',True),mapping('Platform button'),button)
    a=mapping('SMZ MBlock',True)
    red=mapping('SMZ MBlock')
    ordinary=mapping('Moving Block (Industrial)')
    block=module('Moving Block (Industrial)')
    assert block==new('art/uncompressed/Moving Block (Industrial).unc')
    for f in range(5):
        assert (ordinary if f==3 else red)[f]==[]
        compare([a[f]],[(red if f==3 else ordinary)[f]],after if f==3 else tiles(block))
    for name in ('Cat','Hog','But'):
        assert not (ROOT/('mappings/sprite/SMZ '+name+'.bin')).exists()
    print(f'{count} SMZ frames preserve indexed pixels, palette, priority and placement; 282 atlas tiles, 442 resident tiles total before Bomb.')


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--reference',required=True)
    check(p.parse_args().reference)
