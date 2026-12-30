#!/usr/bin/env python3
"""Restore SBZ groups around Mystic Island's edits, including the two Mecha steps."""
import argparse
from pathlib import Path

from import_scrap_madness import act_slots, sbz_terrain, smz_gates
from s1_chunk_groups import Migration, on_path, pair_paths

# Pre-migration IDs. Each variant has identical block numbers and flips.
GIRDER = dict(zip(range(0xE4, 0xEF), (0x2A, 9, 10, 0x37, 0x36, 15, 16, 0x35, 0x38, 17, 18)))
STEEL = {0xBB: 0xA1}
# All four girder shafts share $03 and $05. The other fixes only apply
# to the surrounding steel at the first shaft.
SHAFT = {9, 10, 15, 16, 17, 18}


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--s1disasm', type=Path, required=True)
	p.add_argument('--reference', required=True, help='Pre-migration Mystic Island commit')
	p.add_argument('--write', action='store_true', help='Migrate untouched inputs instead of verifying')
	args = p.parse_args()
	migration = Migration(args.reference)
	source, layouts = sbz_terrain(args.s1disasm)
	selection = act_slots(len(source), {a: {'': pair} for a, pair in enumerate(layouts, 1)})
	for act, selected in selection.items():
		old = migration.bank(f'SMZ{act}')
		# Replay the old unique-quarter order. Three arena pieces were
		# inserted after the 185 foreground slots and before each background.
		seen, slots, order = {}, {}, []
		for i in selected:
			index = seen.setdefault(source[i], len(seen))
			legacy = index if index < 185 else index+3
			slots[i] = len(order)
			order.append(legacy)
		variants = GIRDER if act == 1 else STEEL
		corrected = {base: fix for fix, base in variants.items() if act == 1 and base in SHAFT}
		if act == 2:
			# Only the two half-steps actually change artwork.
			order.extend((0xB9, 0xBA))
		new = [old[i] for i in order]
		for fix, base in variants.items():
			assert order.count(base) == 1
			merged = pair_paths(old[base], old[fix])
			new[order.index(base)] = old[fix] if base in corrected else merged
		groups = {tuple(new[i:i+4]) for i in range(1, len(selected), 4)}
		if len(groups) != (69 if act == 1 else 65) or any(old[0]):
			raise ValueError(f'Unexpected SBZ group order for Act {act}')
		migration.save_bank(f'SMZ{act}', new)
		migration.switches(f'SMZ_{act}', smz_gates(act))
		for fg, bg in migration.layouts(f'SMZ_{act}'):
			for plane, original in zip((fg, bg), layouts[act-1]):
				assert (len(plane), len(plane[0])) == (len(original), len(original[0]))
				for y, row in enumerate(plane):
					for x, cell in enumerate(row):
						base = variants.get(cell, cell)
						dest = slots[original[y][x]]
						# The cleared area in Act 1 and Act 2's present-day
						# approach override the original layout, not the group.
						if order[dest] != base or (act == 1 and plane is fg and y >= 14 and x < 10):
							dest = order.index(base)
						expected = old[corrected.get(cell, cell)]
						if on_path(new[dest], cell in variants) != expected:
							raise ValueError(f'Changed SMZ{act} geometry at {x},{y}')
						row[x] = dest
		print(f'SMZ{act} verified {len(groups)} groups and {len(new)} slots.')
	migration.finish(args.write)


if __name__ == '__main__':
	main()
