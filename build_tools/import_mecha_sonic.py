#!/usr/bin/env python3
"""Import the complete standard Sky Sanctuary Mecha fight's indexed assets.

Source: skdisasm 73de97c6b55055bcb8089c1d55d006b02136f163.
Raw art/mapping outputs remain directly editable. The distinct Master Emerald
rematch is not selected by this standard-fight import.
"""
from pathlib import Path
import argparse,re,struct
from build_signpost_art import mapping_file
from build_end_art import pack_moduled
from sprite_palette import MECHA_FROM_SK, remap_pixels, remap_line
ROOT=Path(__file__).resolve().parents[1]

def blocks(path):
    result={};name=None
    for raw in path.read_text().splitlines():
        line=raw.split(';')[0].strip()
        if not line:continue
        m=re.match(r'(\w+):\s*(.*)',line)
        if m:name=m[1];result[name]=[];line=m[2]
        if line:result[name].append(line)
    return result

def num(s):return int(s.strip().replace('$','0x'),0)

def maps(path):
    b=blocks(path);root=next(iter(b));out=[]
    for line in b[root]:
        ref=re.match(r'dc.w\s+(\w+)-',line)[1];lines=b[ref]
        n=num(lines[0].split(None,1)[1]);data=[]
        for line in lines[1:]:data.extend(num(v)&255 for v in line.split(None,1)[1].split(','))
        assert len(data)==n*6
        out.append([struct.unpack('>bBHh',bytes(data[i:i+6])) for i in range(0,len(data),6)])
    return out

def standing_core_variant(art, rows, runs):
    """Compose frame $16 from standing $00 and open port $14; reuse other tiles."""
    art=bytearray(art)
    indices=[[i for w in run for i in range(w&0xFFF,(w&0xFFF)+(w>>12)+1)] for run in runs]
    def pixel(frame,x,y):
        for yy,size,tile,xx in rows[frame]:
            w,h=(size>>2&3)+1,(size&3)+1
            if not (xx<=x<xx+w*8 and yy<=y<yy+h*8):continue
            sx,sy=x-xx,y-yy
            if tile&0x800:sx=w*8-1-sx
            if tile&0x1000:sy=h*8-1-sy
            i=indices[frame][(tile&0x7FF)+(sx//8)*h+sy//8]
            b,shift=(sy%8)*4+(sx%8)//2,0 if sx%2 else 4
            return i,b,shift,(art[i*32+b]>>shift)&15
        raise ValueError((frame,x,y))
    patched={}
    for y in range(-14,-4):
        for x in range(-12,-1):
            _,_,_,src=pixel(0x14,x,y)
            i,b,shift,dst=pixel(0,x,y+6)
            if src==dst:continue
            tile=patched.setdefault(i,bytearray(art[i*32:(i+1)*32]))
            tile[b]=(tile[b]&~(15<<shift))|(src<<shift)
    assert sorted(patched)==[3,7,17,18]
    replacements={}
    for i,tile in sorted(patched.items()):
        replacements[i]=len(art)//32
        art.extend(tile)
    sequence=[replacements.get(i,i) for i in indices[0]]
    assert len(sequence)==35
    packed=[]
    for i in sequence:
        if packed and packed[-1][1]<16 and packed[-1][0]+packed[-1][1]==i:
            packed[-1][1]+=1
        else:packed.append([i,1])
    rows.append(rows[0].copy())
    runs.append([((n-1)<<12)|i for i,n in packed])
    return art

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',type=Path,required=True);p.add_argument('--extra-raw',type=Path,required=True);a=p.parse_args()
    src=a.source/'General/Sprites/Mecha Sonic'
    art=remap_pixels((src/'Mecha Sonic.unc').read_bytes(),MECHA_FROM_SK)
    rows=maps(src/'Map - Mecha Sonic.asm');assert len(rows)==22
    source_effects=maps(src/'Map - Mecha Sonic Extra.asm')
    effects=source_effects[:8]
    # Preserve the released laser, not the charge sphere or radial fake ring.
    # Pack the required source tile runs; frame $19 mirrors $0C.
    runs=((0x5A,0x6E,22),(0x77,0x8B,42))
    for frame in (0x0D,0x16,0x0C,0x19):
        pieces=[]
        for y,size,tile,x in source_effects[frame]:
            index=tile&0x7FF
            count=((size>>2&3)+1)*((size&3)+1)
            lo,hi,base=next(r for r in runs if r[0]<=index and index+count<=r[1])
            pieces.append((y,size,(tile&0xF800)|(index-lo+base),x))
        effects.append(pieces)
    (ROOT/'mappings/sprite/Mecha Sonic effects.bin').write_bytes(mapping_file(effects))
    source_extra=a.extra_raw.read_bytes()
    extra=source_extra[:22*32];assert len(extra)==22*32
    extra=extra[:9*32]+remap_pixels(extra[9*32:],MECHA_FROM_SK)
    for lo,hi,base in runs:
        assert len(extra)==base*32
        extra+=remap_pixels(source_extra[lo*32:hi*32],MECHA_FROM_SK)
    assert len(extra)==62*32
    (ROOT/'art/uncompressed/Mecha Sonic effects.unc').write_bytes(extra)
    (ROOT/'art/moduled kosinski/Mecha Sonic effects.kospm').write_bytes(pack_moduled(extra))
    b=blocks(src/'DPLC - Mecha Sonic.asm');base=next(iter(b));runs=[]
    for line in b[base]:
        ref=re.match(r'dc.w\s+(\w+)-',line)[1];v=[num(x.split(None,1)[1]) for x in b[ref]]
        assert len(v)==v[0]+2
        runs.append([((w&15)<<12)|(w>>4) for w in v[1:]])
    art=standing_core_variant(art,rows,runs)
    (ROOT/'art/uncompressed/Mecha Sonic.unc').write_bytes(art)
    (ROOT/'mappings/sprite/Mecha Sonic.bin').write_bytes(mapping_file(rows))
    text=['; Standard Mecha fight DPLCs, converted from the pinned skdisasm source.\nDPLC_MechaSonic:\n']
    for i in range(len(runs)):text.append(f'\tdc.w .frame{i:02X}-DPLC_MechaSonic\n')
    for i,run in enumerate(runs):text.append(f'.frame{i:02X}:\tdc.w {len(run)}\n\tdc.w '+','.join(f'${w:04X}' for w in run)+'\n')
    (ROOT/'mappings/spriteDPLC/Mecha Sonic.asm').write_text(''.join(text)+'\teven\n')
    for name in ('Flash 1','Flash 2'):(ROOT/f'palette/Mecha Sonic {name}.bin').write_bytes(struct.pack('>16H',*remap_line(struct.unpack('>16H',(src/f'Palettes/{name}.bin').read_bytes()),MECHA_FROM_SK)))
    (ROOT/'palette/Mecha Sonic.bin').write_bytes(struct.pack('>16H',*remap_line(struct.unpack('>16H',(src/'Palettes/Main.bin').read_bytes()),MECHA_FROM_SK)))
    for short,file,prefix in [('Land','96 - Mecha Land.asm','Sound_96'),('Spark','5C - Mecha Spark.asm','Sound_5C'),('Thump','49 - Thump.asm','Sound_49')]:
        text=(a.source/'Sound/SFX'/file).read_text().replace(prefix,'Mecha'+short)
        (ROOT/f'sound/SFX/Mecha {short}.asm').write_text('; From pinned skdisasm; legacy SMPS voice format 0.\n'+text.rstrip()+'\n')
    laser=(a.source/'Sound/SFX/54 - Boss Laser.asm').read_text().replace('Sound_54','Sfx_BossLaser')
    (ROOT/'sound/SFX/BossLaser.asm').write_text('; From pinned skdisasm; legacy SMPS voice format 0.\n'+laser.rstrip()+'\n')
    print('Imported 23 body frames (22 original + standing core), 12 effect frames, 39-tile body buffer and 62 resident effect tiles.')
if __name__=='__main__':main()
