#!/usr/bin/env python3
"""Pack the editable DEZ stair block; --source imports skdisasm's original art."""
import argparse
from pathlib import Path

from build_end_art import pack_moduled
from import_ehz2_pp_background import nemesis
from sprite_palette import remap_pixels

ROOT = Path(__file__).resolve().parents[1]
# DEZ level line 1 -> shared player line: gray metal, blue trim and red lights.
DEZ_COLORS = (0, 6, 13, 13, 14, 5, 1, 10, 11, 12, 7, 8, 9, 9, 1, 1)


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--source', type=Path, help='sonicretro/skdisasm checkout')
	a = p.parse_args()
	master = ROOT/'art/uncompressed/Staircase.unc'
	if a.source:
		raw = nemesis((a.source/'Levels/DEZ/Nemesis Art/Misc Art.nem').read_bytes())
		master.write_bytes(remap_pixels(raw[0x133*32:0x143*32], DEZ_COLORS))
	raw = master.read_bytes()
	assert len(raw) == 16*32, 'the original DEZ mapping uses one 4x4-tile piece'
	packed = pack_moduled(raw)
	(ROOT/'art/moduled kosinski/Staircase.kospm').write_bytes(packed)
	print(f'DEZ staircase: 16 tiles; {len(raw)} editable bytes; {len(packed)} KosM+ bytes.')


if __name__ == '__main__':
	main()
