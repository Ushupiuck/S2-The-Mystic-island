#!/usr/bin/env python3
"""Validate GHZ animated terrain and regenerate the stalk and packed blocks.

Original flower .unc sources: sonicretro/s1disasm 89c0e0e06b51fd9ebac44d988e4a89bd643fd031.
The sunflower uses the project P1 green and yellow ramps. The stalk comes from GHZ Flower Stalk.nem.
Heads and stalk occupy $381-$3A0. Two 32x8 waterfall crests alternate in $3A1-$3A4.
Block .unc definitions are the editable source for all four effects.
"""
from pathlib import Path
from convert_s1_ss_background import kosinski_plus
from import_ehz2_pp_background import nemesis

ROOT = Path(__file__).resolve().parents[1]


def main():
	for name, count, frames in (
			('GHZ Flower Large', 16, 2), ('GHZ Flower Small', 12, 3),
			('GHZ Waterfall Top', 4, 2)):
		raw = (ROOT/f'art/uncompressed/{name}.unc').read_bytes()
		assert len(raw) == count*32*frames
	stalk = nemesis((ROOT/'art/nemesis/GHZ Flower Stalk.nem').read_bytes())
	assert len(stalk) == 4*32
	(ROOT/'art/uncompressed/GHZ Flower Stalk.unc').write_bytes(stalk)
	blocks = ROOT/'mappings/16x16/GHZ'
	blocks.with_suffix('.kosp').write_bytes(kosinski_plus(blocks.with_suffix('.unc').read_bytes()))
	print('GHZ: flower heads and waterfall validated; four stalk tiles and packed blocks regenerated.')


if __name__ == '__main__':
	main()
