#!/usr/bin/env python3
"""Build the results screen's own palette, emeralds and continue sprites.

The rotating stage keeps its own editable emerald sheet and palette. Results
use a dark blue backdrop, the shared player row, aligned gold/gray UI colors and two rows
of independent emerald ramps. The remapped, editable raw results emerald
sheet is the canonical pixel source; each color owns four tiles.
"""
from pathlib import Path
import struct
from build_end_art import pack_moduled, write_packed
from build_signpost_art import mapping_file
from build_hud_art import continue_text
from convert_s1_ss_background import kosinski_plus_decode, moduled_art
from sprite_palette import PLAYER_FROM_S1, remap_pixels

ROOT = Path(__file__).resolve().parents[1]


def main():
	player = list(struct.unpack('>16H', (ROOT/'palette/SonicAndTails.bin').read_bytes()))
	player[0] = 0x200
	# Preserve the results sheet's blue and red ramps across level palette edits.
	player[10:16] = [0xE66, 0xC42, 0x822, 0x00E, 0x008, 0x004]
	ui = player.copy()
	ui[13:16] = [0x0EE, 0x088, 0x044]
	# P2 keeps the existing blue shades at 2/3/4. Blue no longer needs 5;
	# previously unused 1/7 and released 5 supply cyan's intermediate shades.
	# Both gems share the dark-blue outline at 2 and white highlight at 6.
	gems = [
		[0x200,0xA60,0x822,0xC42,0xE66,0xEC4,0xEEE,0xEEA,
		 0x044,0x088,0x0CC,0x4EE,0x404,0x808,0xC4C,0xEAE],
		[0x200,0x222,0x040,0x080,0x0C6,0x8EA,0xEEE,0xECC,
		 0x004,0x008,0x00E,0x88E,0x444,0x888,0xAAA,0xECC],
	]
	# Canonical authored tiles already use the results palette. Do not remap
	# them again or regenerate an obsolete Nemesis copy.
	raw = (ROOT/'art/uncompressed/Results emeralds.unc').read_bytes()
	assert len(raw) == 7 * 4 * 32
	rows = [[(-8, 5, ((line+2)<<13) | i*4, -8)]
		for i, line in enumerate((0, 0, 0, 1, 1, 1, 0))]
	(ROOT/'palette/Special Stage Results.bin').write_bytes(struct.pack('>64H',*(player+ui+gems[0]+gems[1])))
	packed = ROOT/'art/moduled kosinski/Results emeralds.kospm'
	# Preserve an optimized existing encoding whenever its pixels still match.
	if not packed.exists() or moduled_art(packed) != raw:
		packed.write_bytes(pack_moduled(raw))
	(ROOT/'mappings/sprite/SSR Emeralds.bin').write_bytes(mapping_file(rows))
	# Sonic is the unchanged S1 Continue Screen Stuff sheet; Tails is S2 art.
	# S1 E is dark red, while S2 E/F are orange. Keep their conversions distinct.
	continue_from_s2 = (0,1,12,11,10,10,6,7,8,9,5,2,13,14,4,3)
	def poses(filename, lookup, skip=0):
		packed = (ROOT/f'art/moduled kosinski/{filename}.kospm').read_bytes()
		raw = kosinski_plus_decode(packed[2:])[0][skip*32:]
		assert len(raw) == 12*32
		return remap_pixels(raw,lookup)
	sonic = poses('Mini Sonic Continue',PLAYER_FROM_S1,18)
	tails = poses('Mini Tails continue',continue_from_s2)
	text = continue_text()
	for name, data in (('Sonic',text+sonic),('Tails',tails)):
		(ROOT/f'art/uncompressed/Results continue {name}.unc').write_bytes(data)
		write_packed(ROOT/f'art/moduled kosinski/Results continue {name}.kospm', data, pack_moduled(data, optimal=True))
	print('Independent results: navy/white/gold UI, seven four-tile emeralds, original animated continue sprites.')


if __name__ == '__main__':
	main()
