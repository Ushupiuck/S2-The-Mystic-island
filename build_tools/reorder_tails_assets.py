#!/usr/bin/env python3
"""Reproduce Tails body and separate-tail art/DPLCs in standing-first order.

Source: sonicretro/skdisasm @ 73de97c6b55055bcb8089c1d55d006b02136f163.
The live mappings and animations are editable; the importer owns the art and DPLCs.
"""
from argparse import ArgumentParser
from pathlib import Path
import re
import struct
from sprite_palette import PLAYER_FROM_SK, remap_pixels

ROOT = Path(__file__).resolve().parents[1]
EXTRA_FIRST = 0xD1
SOURCE_FRAME_COUNT = 251
FRAME_COUNT = 249
# S&K's lowered slide aliases share art with $89/$8A. Ground offsets
# now come from the renderer; keep the source art, not the extra frame IDs.
REMOVED_SOURCE_FRAMES = (0xCB, 0xCC)
COMMON = (
	# Blank, standing, waiting, balance and looking up
	0, 0xAD, 0xAE, 0xAF, 0xB1, 0xB2, 0xB3, 0xB4, 0x82, 0x8D, 0x9A, 0x9B, 0xB0,
	# Walk and run, including all four angles
	*range(1, 0x31),
	# Roll, spindash, push, duck
	0x96, 0x97, 0x98, 0x86, 0x87, 0x88, 0xA9, 0xAA, 0xAB, 0xAC, 0x99,
	# Hurt, skid, spring, hang, breathe and death
	0x89, 0x8A, 0x8E, 0x8F, 0x8B, 0x8C, 0x9D, 0x9E, 0x91, 0x9F, 0x9C,
	# Flight, carry, tired and swimming
	0xA0, 0xA1, 0xA2, 0xA3, 0xA4, *range(0xBD, 0xC3), 0xCD, 0xCE, 0xCF, 0xD0,
	# Tumble and high-speed run
	*range(0x31, 0x3D), *range(0xC3, 0xCB),
)
FRAME_ORDER = COMMON + tuple(i for i in range(EXTRA_FIRST)
	if i not in COMMON and i not in REMOVED_SOURCE_FRAMES) + tuple(range(EXTRA_FIRST, SOURCE_FRAME_COUNT))
OLD_TO_NEW = {old: new for new, old in enumerate(FRAME_ORDER)}
assert len(OLD_TO_NEW) == FRAME_COUNT and len(FRAME_ORDER) == FRAME_COUNT


TAIL_FRAME_ORDER = (
	0, *range(0x22, 0x27), *range(5, 0x15), *range(1, 5),
	*range(0x1A, 0x22), 0x27, 0x28, *range(0x29, 0x2D), *range(0x15, 0x1A),
)
TAIL_DIRECTION_FIRST = 6
TAIL_DIRECTION_END = 0x16
assert sorted(TAIL_FRAME_ORDER) == list(range(45))


def source_cues(text, count=SOURCE_FRAME_COUNT):
	refs, records = [], {}
	current = None
	for raw in text.splitlines():
		line = raw.split(';')[0].strip()
		match = re.fullmatch(r'dc.w ((?:word_|Frame_)\w+)-\w+', line)
		if match:
			refs.append(match[1])
			continue
		match = re.fullmatch(r'((?:word_|Frame_)\w+):\s*dc.w\s*(\d+)', line)
		if match:
			current = match[1]
			records[current] = []
			continue
		match = re.fullmatch(r'dc.w\s+(.+)', line)
		if match:
			for token in match[1].split(','):
				run = int(token.strip().replace('$', '0x'), 0)
				records[current].extend(range(run & 0xFFF, (run & 0xFFF) + (run >> 12) + 1))
	assert len(refs) == count
	return [records[ref] for ref in refs]


def reorder_banks(banks, cues):
	orders = []
	for bank, art in enumerate(banks):
		assert len(art) % 32 == 0
		order = list(dict.fromkeys(tile for f in FRAME_ORDER
			if int(f >= EXTRA_FIRST) == bank for tile in cues[f]))
		used = set(order)
		order += [t for t in range(len(art)//32) if t not in used]
		assert len(order) == len(art)//32
		orders.append(order)
	new_art = [b''.join(art[t*32:(t+1)*32] for t in order)
		for art, order in zip(banks, orders)]
	indices = [{old: new for new, old in enumerate(order)} for order in orders]
	new_cues = [[indices[int(f >= EXTRA_FIRST)][t] for t in cue] for f, cue in enumerate(cues)]
	for f, cue in enumerate(cues):
		bank = int(f >= EXTRA_FIRST)
		assert all(banks[bank][a*32:(a+1)*32] == new_art[bank][b*32:(b+1)*32]
			for a,b in zip(cue,new_cues[f]))
	assert new_cues[0xAD][0] == 0
	return new_art, new_cues


def pack(tiles):
	runs = []
	for t in tiles:
		if runs and runs[-1] >> 12 < 15 and (runs[-1] & 0xFFF) + (runs[-1] >> 12) + 1 == t:
			runs[-1] += 0x1000
		else:
			runs.append(t)
	return tuple(runs)


def make_plc(cues, order):
	refs, defs, seen = [], [], {}
	for f in order:
		runs = pack(cues[f])
		if runs not in seen:
			label = f'TailsCue_{len(seen):02X}'
			seen[runs] = label
			defs.append(f'{label}:\tdc.w {len(runs)}')
			defs.extend(f'\t\tdc.w ${run:04X}' for run in runs)
		refs.append(f'\t\tdc.w {seen[runs]}-PLC_Tails_\t; ${len(refs):02X}')
	return '; Tails pattern load cues, packed against the reordered source art.\nPLC_Tails_:\n' + '\n'.join(refs) + '\n' + '\n'.join(defs) + '\n'


def reorder_binary(data, order=FRAME_ORDER):
	source_count = SOURCE_FRAME_COUNT if order == FRAME_ORDER else len(order)
	size = source_count*2
	assert struct.unpack_from('>H',data)[0] == size
	removed = size-len(order)*2
	return b''.join(struct.pack('>H', struct.unpack_from('>H',data,old*2)[0]-removed)
		for old in order) + data[size:]


def source_assets(skdisasm):
	src = skdisasm / 'General/Sprites/Tails'
	banks = [remap_pixels((src/'Art'/name).read_bytes(), PLAYER_FROM_SK)
		for name in ('Tails.unc','Tails Extra.unc')]
	return reorder_banks(banks, source_cues((src/'DPLC - Tails.asm').read_text()))


def tail_source_assets(skdisasm):
	src = skdisasm / 'General/Sprites/Tails'
	art = remap_pixels((src/'Art/Tails tails.unc').read_bytes(), PLAYER_FROM_SK)
	cues = source_cues((src/'DPLC - Tails tails.asm').read_text(), len(TAIL_FRAME_ORDER))
	order = list(dict.fromkeys(t for f in TAIL_FRAME_ORDER for t in cues[f]))
	used = set(order)
	order += [t for t in range(len(art)//32) if t not in used]
	assert len(order) == len(art)//32
	indices = {old: new for new, old in enumerate(order)}
	new_art = b''.join(art[t*32:(t+1)*32] for t in order)
	new_cues = [[indices[t] for t in cues[f]] for f in TAIL_FRAME_ORDER]
	for f, cue in zip(TAIL_FRAME_ORDER, new_cues):
		assert all(art[a*32:(a+1)*32] == new_art[b*32:(b+1)*32]
			for a,b in zip(cues[f],cue))
	refs, defs, seen = [], [], {}
	for f, cue in enumerate(new_cues):
		runs = pack(cue)
		if runs not in seen:
			label = f'TailCue_{len(seen):02X}'
			seen[runs] = label
			defs.append(f'{label}:\tdc.w {len(runs)}')
			defs.extend(f'\t\tdc.w ${run:04X}' for run in runs)
		refs.append(f'\t\tdc.w {seen[runs]}-PLC_Tails_Tail_\t; ${f:02X}')
	table = '; Tails tail cues, standing-first art order.\nPLC_Tails_Tail_:\n' + '\n'.join(refs) + '\n\n' + '\n'.join(defs) + '\n'
	return new_art, table


def main():
	parser = ArgumentParser(description=__doc__)
	parser.add_argument('--skdisasm', type=Path, required=True)
	parser.add_argument('--write', action='store_true')
	args = parser.parse_args()
	banks, cues = source_assets(args.skdisasm)
	tail_art, tail_table = tail_source_assets(args.skdisasm)
	files = {
		ROOT/'art/uncompressed/Tails tails.bin': tail_art,
		ROOT/'mappings/spriteDPLC/Tails tails.asm': tail_table,
		ROOT/"art/uncompressed/Tails' art.bin": banks[0],
		ROOT/'art/uncompressed/Tails extra.bin': banks[1],
		ROOT/'mappings/spriteDPLC/Tails.asm': make_plc(cues, FRAME_ORDER),
	}
	for path, value in files.items():
		if args.write:
			path.parent.mkdir(parents=True,exist_ok=True)
			if isinstance(value,str):
				path.write_text(value,newline='\r\n')
			else:
				path.write_bytes(value)
		else:
			assert (path.read_text() if isinstance(value,str) else path.read_bytes()) == value, path
	print('Tails body and separate-tail art/cues: source reproduction pass.')


if __name__ == '__main__':
	main()
