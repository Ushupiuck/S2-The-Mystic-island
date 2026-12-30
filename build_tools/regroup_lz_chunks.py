#!/usr/bin/env python3
"""Restore LZ foreground groups without replacing edited blocks or the TT background."""
import argparse
from collections import Counter, defaultdict
from pathlib import Path

from s1_chunk_groups import Migration


def quartet(plane, x, y):
	return tuple(plane[y][x:x+2]+plane[y+1][x:x+2])


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--s1disasm', type=Path, required=True)
	p.add_argument('--reference', required=True, help='Pre-migration Mystic Island commit')
	p.add_argument('--write', action='store_true', help='Migrate untouched inputs instead of verifying')
	args = p.parse_args()
	migration = Migration(args.reference)
	old = migration.bank('LZ')
	source = (args.s1disasm/'map256/LZ.unc').read_bytes()
	if len(source) != 77*512 or len(old) != 256 or any(old[0]):
		raise ValueError('Unexpected LZ bank')
	# Pair placements, not block numbers. Several S1 blocks changed appearance
	# and the project already shares the edited quarters between definitions.
	counts = defaultdict(Counter)
	for act in range(1, 5):
		name = f'lz{act}' if act < 4 else 'sbz3'
		data = (args.s1disasm/f'levels/{name}.bin').read_bytes()
		width, height = data[0]+1, data[1]+1
		if len(data) != width*height+2:
			raise ValueError('Invalid LZ layout')
		fg, _ = migration.read_layout(f'LZ_{act}')
		assert (len(fg[0]), len(fg)) == (2*width, 2*height)
		for i, n in enumerate(data[2:]):
			counts[n & 127][quartet(fg, 2*(i%width), 2*(i//width))] += 1
	# $07 is unplaced. Its top row is also used by $4B. The other two
	# quarters stayed in their original first-use slots between $06 and $08.
	groups = {n: choices.most_common(1)[0][0] for n, choices in counts.items() if n}
	groups[7] = (0x15, 0x16, 0x17, 0x18)
	assert groups[7][:2] == groups[0x4B][:2]
	assert source[6*512:6*512+256] == source[0x4A*512:0x4A*512+256]
	assert set(groups) == set(range(1, 78))-set(range(0x32, 0x3A))
	assert {n for slots in groups.values() for n in slots} == set(range(0xE0))
	order = [0]
	first = {(0, 0, 0, 0): 0}
	for n in sorted(groups):
		first[groups[n]] = len(order)
		order.extend(groups[n])
	assert len(first) == 70
	# The two 256px TT groups and the unplaced editor piece follow the FG.
	order.extend(range(0xE0, 0xE8))
	order.append(0xFF)
	new = [old[i] for i in order]
	assert set(new) == set(old)
	assert len({tuple(new[i:i+4]) for i in range(1, 0x11D, 4)}) == 71
	# Resolve individually edited cells to the first available matching slot.
	individual = {}
	for i, cell in enumerate(order):
		individual.setdefault(cell, i)
	migration.save_bank('LZ', new)
	_, tempest = migration.read_layout('LZ_1')
	assert tempest == [[0xE0, 0xE1, 0xE4, 0xE5], [0xE2, 0xE3, 0xE6, 0xE7]]
	for act in range(1, 5):
		for fg, bg in migration.layouts(f'LZ_{act}'):
			for y in range(0, len(fg), 2):
				for x in range(0, len(fg[0]), 2):
					ids = quartet(fg, x, y)
					start = first.get(ids)
					for q, cell in enumerate(ids):
						dest = start+q if start else individual[cell]
						assert new[dest] == old[cell]
						fg[y+q//2][x+q%2] = dest
			assert bg == (tempest if act <= 2 else [[0]])
			bg[:] = [[individual[i] for i in row] for row in tempest]
	migration.finish(args.write)
	print('LZ verified 69 foreground groups, two TT groups and all 16 layouts.')


if __name__ == '__main__':
	main()
