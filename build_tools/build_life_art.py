#!/usr/bin/env python3
"""Adapt the shared lives portrait and extract the raw Sonic HUD name strip.

The source already uses the shared slot order. Merge its legacy extra
blue (now $F) into blue $A; lit shoes use red $D, shadow corners red $E.
"""
from pathlib import Path
from argparse import ArgumentParser

ROOT = Path(__file__).resolve().parents[1]

def sonic_lives():
	raw = bytearray((ROOT/'art/uncompressed/Sonic Lives Source.unc').read_bytes())
	assert len(raw) == 12*32
	for i, value in enumerate(raw[:4*32]):
		hi, lo = value >> 4, value & 15
		raw[i] = (10 if hi == 15 else hi) << 4 | (10 if lo == 15 else lo)
	for x, y in ((7, 13), (12, 13), (8, 14), (9, 14), (10, 14)):
		offset = ((x//8)*2+y//8)*32+(y%8)*4+(x%8)//2
		shift = 0 if x & 1 else 4
		assert raw[offset] >> shift & 15 == 14
		raw[offset] = raw[offset] & ~(15 << shift) | 13 << shift
	return bytes(raw)


def knuckles_lives(source):
	"""S&K HUD portrait and KNU name, in the existing two palette lines."""
	from import_ehz2_pp_background import nemesis
	from sprite_palette import KNUCKLES_FROM_SK, remap_pixels
	raw = nemesis((source/'General/Sprites/HUD Icon/Knuckles Life Icon.nem').read_bytes())
	assert len(raw) == 12*32
	out = bytearray(remap_pixels(raw[:128], KNUCKLES_FROM_SK))
	for tile in range(8):
		# Top tiles use the HUD's yellow lettering slot D and shadow 1;
		# bottom tiles use white 6 and shadow 1 for the multiplication mark.
		lookup = {0:0, 1:13, 5:13, 14:1} if tile % 2 == 0 else {0:0, 1:6, 15:1}
		for value in raw[128+tile*32:128+(tile+1)*32]:
			out.append(lookup[value >> 4] << 4 | lookup[value & 15])
	return bytes(out)


def build(source=None):
	# The corrected portrait is already in the monitor icon bank. Keep only
	# its name strip here; both life HUDs use raw PLCs and share those portraits.
	(ROOT/'art/uncompressed/Sonic Life Text.unc').write_bytes(sonic_lives()[4*32:])

	if source is not None:
		(ROOT/'art/uncompressed/Knuckles Lives.unc').write_bytes(knuckles_lives(source))

if __name__ == '__main__':
	parser = ArgumentParser(description=__doc__)
	parser.add_argument('--skdisasm', type=Path, help='Pinned S&K source: 73de97c6b55055bcb8089c1d55d006b02136f163')
	build(parser.parse_args().skdisasm)
