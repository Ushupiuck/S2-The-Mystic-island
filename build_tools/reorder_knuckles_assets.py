#!/usr/bin/env python3
"""Reorder the pinned S&K Knuckles art, frame tables and animations together.

Run with --skdisasm pointing at sonicretro/skdisasm commit
73de97c6b55055bcb8089c1d55d006b02136f163. Without --write, verify the checked-in outputs.
"""
from argparse import ArgumentParser
from pathlib import Path
import re
import struct

from sprite_art import offset_table
from sprite_palette import KNUCKLES_FROM_SK, remap_pixels

ROOT = Path(__file__).resolve().parents[1]
FRAME_COUNT = 251
TILE_SIZE = 32

# New frame order, expressed as original S&K frame IDs. Keep the common
# Sonic frame groups aligned where possible; all other source poses survive.
COMMON_ORDER = (
	# Blank and idle, waiting, getting up, looking up
	0x00, 0x56, 0xD2, 0xD3, 0xD4, 0xD7, 0xD8, 0xD9, 0xDA, 0xDB, 0x8F, 0xD5, 0xD6,
	# Walk (four angle banks)
	0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19, 0x1A, 0x1B, 0x1C, 0x1D, 0x1E, 0x1F, 0x20,
	# Run (four angle banks)
	0x21, 0x22, 0x23, 0x24, 0x25, 0x26, 0x27, 0x28, 0x29, 0x2A, 0x2B, 0x2C, 0x2D, 0x2E, 0x2F, 0x30,
	# Roll
	0x96, 0x97, 0x98, 0x99, 0x9A,
	# Spindash
	0x86, 0x87, 0x88, 0x89, 0x8A, 0x8B,
	# Push
	0xCE, 0xCF, 0xD0, 0xD1,
	# Duck, hurt, hang
	0x9B, 0x9C, 0x8D, 0x8C, 0xAE, 0xAF,
	# Glide and glide turning
	0xC0, 0xC1, 0xC2, 0xC3, 0xC4, 0xC5, 0xC6, 0xC7, 0xC8, 0xC9, 0xCA, 0xCB,
	# Breathe, death, hanging, spring
	0xB0, 0xAB, 0xAC, 0xAD, 0x91, 0x8E,
	# Skid and balance
	0x9D, 0x9E, 0x9F, 0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5, 0xA6, 0xA7, 0xA8, 0xA9, 0xAA,
	# Dash and wall climbing
	0xB1, 0xB2, 0xB3, 0xB4, 0xB5, 0xB6, 0xB7, 0xB8, 0xB9, 0xBA, 0xBB, 0xBC, 0xBD, 0xBE, 0xBF,
	# Glide landing and remaining waiting frames
	0xCC, 0xCD, 0xDC, 0xDD, 0xDE,
	# Transformation
	0xEB, 0xEC, 0xED, 0xEE,
)
FRAME_ORDER = COMMON_ORDER + tuple(i for i in range(FRAME_COUNT) if i not in COMMON_ORDER)
OLD_TO_NEW = {old: new for new, old in enumerate(FRAME_ORDER)}
assert len(OLD_TO_NEW) == FRAME_COUNT and len(FRAME_ORDER) == FRAME_COUNT


# Two pairs have identical mappings and tile runs in both sizes. Keep the
# first occurrence for source animations. The player sets the new IDs directly.
ALIASES = {0x89: 0x88, 0xA1: 0x01}
for alias, original in ALIASES.items():
	OLD_TO_NEW[FRAME_ORDER[alias]] = original
CLIMB_RIGHT = (0x89, 0xA1, 0xFB, 0xFC, 0xFD, 0xFE)
CLIMB_LEFT = tuple(range(0x78, 0x7E))


def add_climb_poses(mappings, cues, mini=False):
	"""Index both wall faces without duplicating art or DPLC runs."""
	for alias, original in ALIASES.items():
		assert mappings[alias] == mappings[original] and cues[alias] == cues[original]
	# The last free column is X+11 (mini X+6). Hands reach X+10
	# (mini X+8) and hardware mirroring maps a pixel to -X-1.
	def shifted(row, dx):
		data = bytearray(row)
		for pos in range(6, len(data), 6):
			x, = struct.unpack_from('>h', data, pos)
			struct.pack_into('>h', data, pos, x + dx)
		return bytes(data)

	for left, right in zip(CLIMB_LEFT, CLIMB_RIGHT):
		pose = shifted(mappings[left], -2 if mini else 1)
		if right in ALIASES:
			mappings[right] = pose
			cues[right] = cues[left]
		else:
			assert right == len(mappings)
			mappings.append(pose)
			cues.append(cues[left])
		if mini:
			mappings[left] = shifted(mappings[left], -3)
	assert len(mappings) == len(cues) == 0xFF  # $FF invalidates the DPLC cache


def source_table(path, mapping):
	"""Assemble the original plain dc.w pointers and dc.b/dc.w records."""
	refs = []
	records = {}
	current = None
	for line in path.read_text().splitlines():
		line = line.split(';', 1)[0].strip()
		if not line or line in ('Map_Knuckles_:', 'PLC_Knuckles_:'):
			continue
		match = re.fullmatch(r'dc.w (word_\w+)-\w+', line)
		if match:
			refs.append(match[1])
			continue
		match = re.fullmatch(r'(word_\w+):\s*dc.w\s*(\d+)', line)
		if match:
			current = match[1]
			records[current] = bytearray(struct.pack('>H', int(match[2])))
			continue
		match = re.fullmatch(r'dc\.([bw])\s+(.+)', line)
		assert current is not None and match, line
		values = [int(v.strip().replace('$', '0x'), 0) for v in match[2].split(',')]
		records[current].extend(struct.pack('>' + ('B' if match[1] == 'b' else 'H') * len(values), *values))
	offsets = {}
	body = bytearray()
	for name, record in records.items():
		assert len(record) == 2 + struct.unpack_from('>H', record)[0] * (6 if mapping else 2)
		offsets[name] = len(refs) * 2 + len(body)
		body.extend(record)
	return struct.pack('>' + 'H' * len(refs), *(offsets[r] for r in refs)) + body


def word(data, offset):
	return struct.unpack_from('>H', data, offset)[0]


def cue_tiles(data, frame):
	ptr = word(data, frame * 2)
	return [tile for run in struct.unpack_from('>' + 'H' * word(data, ptr), data, ptr + 2)
			for tile in range(run & 0xFFF, (run & 0xFFF) + (run >> 12) + 1)]


def pack_cue(tiles):
	runs = []
	for tile in tiles:
		if runs and runs[-1] >> 12 < 15 and (runs[-1] & 0xFFF) + (runs[-1] >> 12) + 1 == tile:
			runs[-1] += 0x1000
		else:
			runs.append(tile)
	return struct.pack('>' + 'H' * (len(runs) + 1), len(runs), *runs)


def reorder(art, mapping, plc):
	"""Keep every source tile once and preserve the loaded VRAM tile sequence."""
	assert len(art) == 4092 * TILE_SIZE
	assert word(mapping, 0) == word(plc, 0) == FRAME_COUNT * 2
	cues = [cue_tiles(plc, old) for old in FRAME_ORDER]
	tile_order = tuple(dict.fromkeys(tile for cue in cues for tile in cue))
	used = set(tile_order)
	tile_order += tuple(i for i in range(len(art) // TILE_SIZE) if i not in used)
	tile_ids = {old: new for new, old in enumerate(tile_order)}
	new_art = b''.join(art[tile*TILE_SIZE:(tile+1)*TILE_SIZE] for tile in tile_order)
	mappings = []
	for old in FRAME_ORDER:
		ptr = word(mapping, old*2)
		mappings.append(mapping[ptr:ptr+2+word(mapping, ptr)*6])
	records = [pack_cue(tile_ids[tile] for tile in cue) for cue in cues]
	add_climb_poses(mappings, records)
	new_map, new_plc = offset_table(mappings), offset_table(records)
	# Check exact loaded pixel data, including tiles not visible in a mapping.
	for old, new in OLD_TO_NEW.items():
		ptr = word(mapping, old*2)
		assert mappings[new] == mapping[ptr:ptr+2+word(mapping, ptr)*6]
		before = cue_tiles(plc, old)
		after = cue_tiles(new_plc, new)
		assert len(before) == len(after)
		assert all(art[a*32:(a+1)*32] == new_art[b*32:(b+1)*32] for a, b in zip(before, after))
	assert len(new_art) == len(art) and cue_tiles(new_plc, 1)[0] == 0
	return new_art, new_map, new_plc


def remap_animation(source):
	"""Remap frame bytes, not delays, animation IDs or loop-back counts."""
	delay = operand = False
	def token(match):
		nonlocal delay, operand
		value = int(match[0].replace('$', '0x'), 0)
		if delay:
			delay = False
			return match[0]
		if operand:
			operand = False
			return match[0]
		if value >= 0xFC:
			operand = value in (0xFD, 0xFE)
			return match[0]
		return f'${OLD_TO_NEW[value]:02X}'
	lines = []
	for line in source.split('\n'):
		if re.match(r'^AniKnuckles[0-9A-F]{2}:', line):
			delay, operand = True, False
		match = re.match(r'^(.*?\bdc\.b\s+)(.*)$', line)
		if match:
			line = match[1] + re.sub(r'\$[0-9A-Fa-f]+|\b[0-9]+\b', token, match[2])
		lines.append(line)
	return (
		'; S3&K Knuckles animations, remapped to Mystic Island frame order.\n'
		'; Generated by build_tools/reorder_knuckles_assets.py; animation IDs unchanged.\n'
		'; Timing, loop/back/change commands and their operands retain their source values.\n\n'
		+ '\n'.join(lines)
	)


def import_assets(source):
	source = source / 'General/Sprites/Knuckles'
	art = remap_pixels((source / 'Art/Knuckles.unc').read_bytes(), KNUCKLES_FROM_SK)
	mapping = source_table(source / 'Map - Knuckles.asm', True)
	plc = source_table(source / 'DPLC - Knuckles.asm', False)
	art, mapping, plc = reorder(art, mapping, plc)
	animation = remap_animation((source / 'Anim - Knuckles.asm').read_text())
	return {
		'art/uncompressed/Knuckles.unc': art,
		'mappings/sprite/Knuckles.bin': mapping,
		'mappings/spriteDPLC/Knuckles.bin': plc,
		'animations/Knuckles.asm': animation.encode('utf-8'),
	}


def main():
	parser = ArgumentParser(description=__doc__)
	parser.add_argument('--skdisasm', type=Path, required=True)
	parser.add_argument('--write', action='store_true')
	args = parser.parse_args()
	for name, data in import_assets(args.skdisasm).items():
		path = ROOT / name
		if args.write:
			if path.suffix == '.asm':
				path.write_text(data.decode('utf-8'), newline='\r\n')
			else:
				path.write_bytes(data)
		else:
			actual = path.read_text().encode('utf-8') if path.suffix == '.asm' else path.read_bytes()
			assert actual == data, name
	print('Knuckles art, mappings, DPLCs and animations: source reproduction pass.')


if __name__ == '__main__':
	main()
