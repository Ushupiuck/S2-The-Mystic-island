"""Offline packing for sprite mappings, DPLCs and tile rectangles.

Rectangles remain contiguous in VDP column-major order. A tile may be bytes
or a tuple of era-specific bytes; the latter shares one mapping layout while
retaining independent art overlays. These helpers do not read/write files.
"""
import struct


def offset_table(rows):
	"""Pack word offsets relative to the table start, sharing identical records."""
	result = bytearray(len(rows)*2)
	offsets = {}
	for index, row in enumerate(rows):
		if row not in offsets:
			offsets[row] = len(result)
			result.extend(row)
		struct.pack_into('>H', result, index*2, offsets[row])
	return bytes(result)


def sprite_pixels(row, bank, gfx=0):
	"""Composite indexed SMZ pieces, preserving palette, priority and flips."""
	pixels = {}
	for y, size, tile, x in row:
		word = (tile + gfx) & 0xffff
		w, h = (size >> 2) + 1, (size & 3) + 1
		for px in range(w * 8):
			for py in range(h * 8):
				xx = w * 8 - 1 - px if word & 0x800 else px
				yy = h * 8 - 1 - py if word & 0x1000 else py
				cell = bank[(word & 2047) + (xx // 8) * h + yy // 8]
				pair = cell[(yy & 7) * 4 + (xx & 7) // 2]
				color = pair & 15 if xx & 1 else pair >> 4
				if color:
					pixels[x + px, y + py] = (word & 0xe000, color)
	return pixels


def find_tiles(sequence, pattern):
	"""Find an entire column-major sprite rectangle at a tile boundary."""
	return next((i for i in range(len(sequence)-len(pattern)+1)
				 if sequence[i:i+len(pattern)] == pattern), None)


def pack_rectangles(patterns):
	"""Share complete rectangles and overlapping ends; never split a piece."""
	strings = []
	for pattern in sorted(set(patterns), key=lambda p: (-len(p), p)):
		if not any(find_tiles(s, pattern) is not None for s in strings):
			strings.append(pattern)
	while True:
		best = (0, 0, 0)
		for i, a in enumerate(strings):
			for j, b in enumerate(strings):
				if i == j:
					continue
				for count in range(min(len(a), len(b)), 0, -1):
					if a[-count:] == b[:count]:
						if count > best[0]:
							best = count, i, j
						break
		count, i, j = best
		if not count:
			return tuple(tile for s in strings for tile in s)
		joined = strings[i] + strings[j][count:]
		strings = [s for k, s in enumerate(strings)
				   if k not in (i, j) and find_tiles(joined, s) is None]
		strings.append(joined)
