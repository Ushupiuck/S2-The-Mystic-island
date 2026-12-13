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
from sprite_palette import KNUCKLES_FROM_SK, PLAYER_TO_S1_STAGE_TAILS, remap_pixels
from reorder_knuckles_assets import import_assets, cue_tiles, FRAME_ORDER
from check_sprite_assets import frames

ROOT = Path(__file__).resolve().parents[1]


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
	assert len(poses) == 0xFF
	assert struct.unpack_from('>H', plc)[0] == len(poses) * 2
	maximum = 0
	for i, pieces in enumerate(poses):
		ptr = struct.unpack_from('>H', plc, i*2)[0]
		assert len(poses) * 2 <= ptr <= len(plc)-2 and ptr % 2 == 0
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
	assert FRAME_ORDER[1] == 0x56 and cue_tiles(plc, 1)[0] == 0
	assert not poses[0] and not cue_tiles(plc, 0)
	assert FRAME_ORDER[0x0D:0x2D] == tuple(range(1, 0x21))
	assert FRAME_ORDER[0x2D:0x3D] == tuple(range(0x21, 0x31))
	assert (ROOT / 'animations/Knuckles.asm').is_file()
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
	# The rotating maze uses the first stage line. Its fur ramp is one slot
	# earlier than in levels. Compare assembled DPLC output pixel for pixel.
	assert PLAYER_TO_S1_STAGE_TAILS[13:16] == (12, 13, 14)
	stage_art = symbols['Art_SpecialStageKnuckles']
	stage_plc = rom[symbols['DPLC_SpecialStageKnuckles']:]
	for frame in range(0x3D, 0x42):
		body = b''.join(art[t*32:t*32+32] for t in cue_tiles(plc, frame))
		rolling = b''.join(rom[stage_art+t*32:stage_art+t*32+32] for t in cue_tiles(stage_plc, frame))
		assert len(rolling) == 16*32 and rolling == remap_pixels(body, PLAYER_TO_S1_STAGE_TAILS), frame
	if args.skdisasm:
		for name, expected in import_assets(args.skdisasm).items():
			path = ROOT / name
			actual = path.read_text().encode('utf-8') if path.suffix == '.asm' else path.read_bytes()
			assert actual == expected, name
	print(f'{len(poses)} Knuckles poses, {len(art)//32} source tiles, maximum {maximum} loaded tiles: pass.')


if __name__ == '__main__':
	main()
