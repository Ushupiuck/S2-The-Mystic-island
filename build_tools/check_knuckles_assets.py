#!/usr/bin/env python3
"""Validate Knuckles' S&K asset import (no gameplay code or palette swap).

Source: sonicretro/skdisasm @ 73de97c6b55055bcb8089c1d55d006b02136f163
General/Sprites/Knuckles/{Art/Knuckles.unc,Map - Knuckles.asm,DPLC - Knuckles.asm}.
Optional --skdisasm points at that source checkout for pixel and table comparisons.
"""
from argparse import ArgumentParser
from pathlib import Path
import re
import struct
from sprite_palette import KNUCKLES_FROM_SK, remap_pixels
from check_sprite_assets import frames

ROOT = Path(__file__).resolve().parents[1]


def source_table(path, mapping):
    """Assemble the source's plain dc.w offsets and dc.b/dc.w records."""
    refs = []
    records = {}
    current = None
    for line in path.read_text().splitlines():
        line = line.split(';', 1)[0].strip()
        if not line or line in ('Map_Knuckles_:', 'PLC_Knuckles_:'):
            continue
        match = re.fullmatch(r'dc.w (word_\w+)-\w+', line)
        if match:
            refs.append(match[1])
            continue
        match = re.fullmatch(r'(word_\w+):\s*dc.w\s*(\d+)', line)
        if match:
            current = match[1]
            records[current] = bytearray(struct.pack('>H', int(match[2])))
            continue
        match = re.fullmatch(r'dc\.([bw])\s+(.+)', line)
        assert current is not None and match, line
        values = [int(v.strip().replace('$', '0x'), 0) for v in match[2].split(',')]
        records[current].extend(struct.pack('>' + ('B' if match[1] == 'b' else 'H') * len(values), *values))
    offsets = {}
    body = bytearray()
    for name, record in records.items():
        assert len(record) == 2 + struct.unpack_from('>H', record)[0] * (6 if mapping else 2)
        offsets[name] = len(refs) * 2 + len(body)
        body.extend(record)
    return struct.pack('>' + 'H' * len(refs), *(offsets[r] for r in refs)) + body


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('--skdisasm', type=Path)
    args = parser.parse_args()
    art = (ROOT / 'art/uncompressed/Knuckles.unc').read_bytes()
    mapping = (ROOT / 'mappings/sprite/Knuckles.bin').read_bytes()
    plc = (ROOT / 'mappings/spriteDPLC/Knuckles.bin').read_bytes()
    assert len(art) == 4092 * 32
    assert KNUCKLES_FROM_SK[0] == 0
    assert [KNUCKLES_FROM_SK[i] for i in (2,3,4,6,7)] == [13,14,15,13,14]
    assert KNUCKLES_FROM_SK[5] == 2
    assert all((b >> 4) in KNUCKLES_FROM_SK and (b & 15) in KNUCKLES_FROM_SK for b in art)
    poses = frames(mapping)
    assert len(poses) == 251
    assert struct.unpack_from('>H', plc)[0] == 251 * 2
    maximum = 0
    for i, pieces in enumerate(poses):
        ptr = struct.unpack_from('>H', plc, i*2)[0]
        assert 502 <= ptr <= len(plc)-2 and ptr % 2 == 0
        count = struct.unpack_from('>H', plc, ptr)[0]
        assert ptr+2+count*2 <= len(plc)
        loaded = 0
        for run in struct.unpack_from('>'+'H'*count, plc, ptr+2):
            length = (run >> 12) + 1
            assert ((run & 0xFFF) + length)*32 <= len(art), (i, run)
            loaded += length
        maximum = max(maximum, loaded)
        for _, size, word, _ in pieces:
            assert word & 0x6000 == 0, (i, 'not player palette')
            assert (word & 0x7FF) + ((size >> 2)+1)*((size & 3)+1) <= loaded, (i, word)
    assert maximum == 29
    rom = (ROOT/'s2built.bin').read_bytes()
    symbols = {name: int(value,16) for name,value in re.findall(
        r'\*?([A-Za-z_][\w.]*)\s*:\s*([0-9A-F]+)\s+[C-]', (ROOT/'md-main.lst').read_text())}
    assert symbols['Knuckles_FrameCount'] == len(poses)
    assert maximum <= symbols['ArtTile_Tails']-symbols['ArtTile_Sonic']
    assert symbols['EndOfRom'] <= 0x400000
    for label, data in (('Art_Knuckles',art),('Map_Knuckles',mapping),('KnucklesDynPLC',plc)):
        assert symbols[label] % 2 == 0
        assert symbols[label+'_End']-symbols[label] == len(data)
        assert rom[symbols[label]:symbols[label+'_End']] == data
    if args.skdisasm:
        src = args.skdisasm / 'General/Sprites/Knuckles'
        assert art == remap_pixels((src/'Art/Knuckles.unc').read_bytes(), KNUCKLES_FROM_SK)
        assert mapping == source_table(src/'Map - Knuckles.asm', True)
        assert plc == source_table(src/'DPLC - Knuckles.asm', False)
    print(f'{len(poses)} Knuckles poses, {len(art)//32} source tiles, maximum {maximum} loaded tiles: pass.')


if __name__ == '__main__':
    main()
