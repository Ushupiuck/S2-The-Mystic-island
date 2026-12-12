#!/usr/bin/env python3
"""Adapt the shared lives portraits and S&K HUD name strips.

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


def sk_lives(source, character):
	"""Read the pinned S&K source; its first four tiles are the portrait."""
	from import_ehz2_pp_background import nemesis
	raw = nemesis((source/f'General/Sprites/HUD Icon/{character} Life Icon.nem').read_bytes())
	assert len(raw) == 12*32
	return raw


def life_text(raw):
	"""Convert the common S&K name strip to the HUD palette line."""
	assert len(raw) == 12*32
	out = bytearray()
	for tile in range(8):
		# Three-tone name: white highlight, gold face, dark underside.
		# The multiply sign uses white and the dark gold shadow.
		# Map the source bevel/shadow to dark slot 1, not pale slot 7.
		lookup = {0:0, 1:6, 5:13, 14:1} if tile % 2 == 0 else {0:0, 1:6, 15:15}
		for value in raw[128+tile*32:128+(tile+1)*32]:
			out.append(lookup[value >> 4] << 4 | lookup[value & 15])
	return bytes(out)


def knuckles_lives(source):
	from sprite_palette import KNUCKLES_FROM_SK, remap_pixels
	raw = sk_lives(source, 'Knuckles')
	return remap_pixels(raw[:128], KNUCKLES_FROM_SK) + life_text(raw)


def build(source):
	# Existing Sonic/Tails portraits remain in the monitor bank. Only
	# their name strips change; Knuckles keeps one combined portrait/name bank.
	for character in ('Sonic', 'Tails'):
		(ROOT/f'art/uncompressed/{character} Life Text.unc').write_bytes(
			life_text(sk_lives(source, character)))
	(ROOT/'art/uncompressed/Knuckles Lives.unc').write_bytes(knuckles_lives(source))


if __name__ == '__main__':
	parser = ArgumentParser(description=__doc__)
	parser.add_argument('--skdisasm', type=Path, required=True,
		help='Pinned S&K source: 73de97c6b55055bcb8089c1d55d006b02136f163')
	build(parser.parse_args().skdisasm)
