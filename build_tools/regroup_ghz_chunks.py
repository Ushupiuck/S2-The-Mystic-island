#!/usr/bin/env python3
"""Reproduce or check the GHZ regrouping against the pre-migration Git tree.

S1 supplies the original group boundaries. The project supplies the actual
128px pieces, including two-path loops, unplaced pieces and local corrections.
The resulting .unc, layouts and objects remain directly editable.
"""
import argparse
from pathlib import Path
import struct
from s1_chunk_groups import Migration, WORDS, gates, on_path, pair_paths

WALL, CLOSED = 0x14, 0x2C
LOOP, BACK = 0x35, 0x36
# Original quarter in the new bank -> old Act 4 bank fix.
WATER = {0xD3: 0xC4, 0x39: 0xC5, 0x3B: 0xC6, 0x57: 0xC7, 0x51: 0xE6, 0x53: 0xE7}
# The raft's object wall probes always read A. Keep the dry geometry
# on B around other occurrences, clear of the loop entrances.
DRY = {
	1: ((0x1B30, 0x480, 512), (0x2000, 0x600), (0x2330, 0x600)),
	2: ((0x0200, 0x400), (0x0600, 0x400), (0x0830, 0x400), (0x1D30, 0x480)),
	3: ((0x0180, 0x600), (0x0EA0, 0x380, 512), (0x2100, 0x600), (0x2530, 0x600)),
	4: ((0x0EA0, 0x380, 512), (0x2100, 0x600), (0x2530, 0x600)),
}


def quadrants(chunk):
	# Sixteen 16-bit words per row in S1, eight in each destination piece.
	for start in (0, 16, 256, 272):
		yield b''.join(chunk[y:y+16] for y in range(start, start+256, 32))


def legacy_groups(raw):
	if len(raw) != 63*512:
		raise ValueError('Expected 63 full GHZ chunks from s1disasm AS')
	# Replay the original first-use deduplication on the S1 words, before
	# local art and collision edits. The four old back-loop slots were reused.
	seen = {bytes(128): 0}
	groups = {}
	for n in range(1, 64):
		if n == BACK:
			continue
		ids = []
		for piece in quadrants(raw[(n-1)*512:n*512]):
			i = seen.setdefault(piece, len(seen))
			ids.append(i if i < 0xC4 else i+4)
		groups[n] = ids
	if len(seen) != 226 or groups[LOOP] != [0xC0, 0xC1, 0xC2, 0xC3]:
		raise ValueError('Unexpected GHZ source ordering')
	return groups


def regroup(old, groups):
	# Slot zero always stays empty. Each subsequent group is TL, TR, BL, BR.
	new = [old[0]]
	first = {}
	for n, ids in groups.items():
		if n == CLOSED:
			continue
		first[n] = len(new)
		if n == WALL:
			new.extend(pair_paths(old[a], old[b]) for a, b in zip(ids, groups[CLOSED]))
			first[CLOSED] = first[WALL]
		else:
			new.extend(old[i] for i in ids)
	# Keep the unused tail and the editor piece at $FF.
	if len(new) != 0xF5 or any(old[0]) or any(any(p) for p in old[0xE8:0xFF]):
		raise ValueError('Expected the original GHZ bank and empty spare range')
	for slot, fix in WATER.items():
		new[slot] = pair_paths(old[fix], new[slot])
	new.extend([old[0]]*10)
	new.append(old[0xFF])
	if len({b''.join(new[i:i+4]) for i in set(first.values())}) != 61:
		raise ValueError('Repeated full GHZ group')
	return new, first


def check_bank(raw, new, first):
	# Independent row-major walk of every S1 definition, including unplaced
	# terrain. The loop already has dedicated two-path art and collision.
	# These seven solidity edits predate regrouping. Keys are (ID, x, y).
	edits = {(0x02, 1, 9): 0, (0x1F, 8, 6): 0, (0x20, 9, 5): 2}
	edits.update({(0x20, 8, y): 0 for y in range(4)})
	for n, chunk in enumerate(struct.iter_unpack('>256H', raw), 1):
		if n in (LOOP, BACK):
			continue
		for i, word in enumerate(chunk):
			y, x = divmod(i, 16)
			slot = first[n]+2*(y//8)+x//8
			actual = struct.unpack_from('>H', new[slot], 16*(y%8)+2*(x%8))[0]
			# Account for the project's compacted blocks and shared profile
			# orientations. Never rebuild a block or a collision index.
			block = word & 0x3FF
			flip = (word & 0x1800) >> 1
			if block in (0x9D, 0x9E, 0x9F, 0xA4, 0xA8, 0xAF, 0xB1, 0xB2, 0x17E):
				flip ^= 0xC00
			elif block in (0xAB, 0xAC):
				flip ^= 0x400
			elif 0x17B <= block <= 0x181:
				flip ^= 0x800
			if 0x15B <= block <= 0x18D:
				block -= 2
			solid = edits.get((n, x, y), (word >> 13) & 3)
			bit = 14 if n == CLOSED or slot in WATER else 12
			if (actual & 0xFFF) != (block | flip) or (actual >> bit) & 3 != solid:
				raise ValueError(f'Unexpected S1 difference at ${n:02X} ({x},{y})')


def source_plane(source, act):
	data = (source/f'levels/ghz{act}.bin').read_bytes()
	width, height = data[0]+1, data[1]+1
	if len(data) != 2+width*height:
		raise ValueError('Invalid S1 layout')
	return [data[i:i+width] for i in range(2, len(data), width)]


def check_water_path(piece, x, y, dry_areas, use_b):
	# All edited blocks, including the ones at a shared quarter's edge,
	# must lie on the intended side of the dry-area switchers.
	for i, word in enumerate(WORDS.unpack(piece)):
		if (word >> 12) & 3 == word >> 14:
			continue
		px, py = x*128+(i%8)*16+8, y*128+(i//8)*16+8
		inside = any(abs(px-cx) < 256 and abs(py-cy) < (height[0] if height else 256)
			for cx, cy, *height in dry_areas)
		assert inside == use_b, ('Unexpected water path', px, py)


def convert(plane, original, shift, old, new, groups, first, dry_areas=()):
	# Intact quadrants retain their own slot even when identical or blank.
	# The custom GHZ3 ending and GHZ4 basin override individual cells.
	result = []
	for y, row in enumerate(plane):
		out = []
		for x, cell in enumerate(row):
			n = original[(y-shift)//2][x//2] & 0x7F if y >= shift else 0
			q = (y%2)*2+x%2
			if n and (groups[n][q] == cell or WATER.get(first[n]+q) == cell):
				dest = first[n]+q
			else:
				dest = new.index(old[cell])
			before, after = old[cell], new[dest]
			if before != after:
				# Every old word, with its active solidity mirrored to both
				# lanes, must be recoverable on the selected path.
				use_b = n == CLOSED or (dest in WATER and cell != WATER[dest])
				if dest in WATER and shift:
					check_water_path(after, x, y, dry_areas, use_b)
				if on_path(after, use_b) != before:
					raise ValueError(f'Unexpected geometry change at {x},{y}')
			out.append(dest)
		result.append(out)
	return result


def switches(original, act):
	# A 512px perimeter around the lower half. Each line loads at any Y so
	# fast jumps, glides and returning partners can approach from either side.
	for y, row in enumerate(original):
		for x, n in enumerate(row):
			if n not in (WALL, CLOSED):
				continue
			cx, cy = x*256+128, y*256+512+192
			yield from gates(cx, cy, secondary=n == CLOSED)
	for area in DRY[act]:
		yield from gates(*area)


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--s1disasm', type=Path, required=True)
	p.add_argument('--reference', required=True, help='Pre-migration Git commit')
	p.add_argument('--write', action='store_true', help='Migrate untouched inputs instead of verifying')
	args = p.parse_args()
	migration = Migration(args.reference)
	source = (args.s1disasm/'map256/GHZ.unc').read_bytes()
	groups = legacy_groups(source)
	old = migration.bank('GHZ')
	new, first = regroup(old, groups)
	check_bank(source, new, first)
	migration.save_bank('GHZ', new)
	back = source_plane(args.s1disasm, 'bg')
	for act in range(1, 5):
		original = source_plane(args.s1disasm, min(act, 3))
		for fg, bg in migration.layouts(f'GHZ_{act}'):
			fg[:] = convert(fg, original, 4, old, new, groups, first, DRY[act])
			bg[:] = convert(bg, back, 0, old, new, groups, first)
		migration.switches(f'GHZ_{act}', switches(original, act))
	migration.finish(args.write)
	print(f'{len(set(first.values()))} groups, {len(new)} slots, all 16 layouts and 4 object lists checked.')


if __name__ == '__main__':
	main()
