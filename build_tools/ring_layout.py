"""Mystic Island's interleaved ring records. See docs/Levels.md."""
import struct
from typing import NamedTuple

SHARED = 0
PRIMARY = 0x4000
SECONDARY = 0x8000
PATH_MASK = PRIMARY | SECONDARY
GROUP = 0x8000
VERTICAL = 0x0100
COUNT_MASK = 7
END = 0xFFFF
STEP = 24
CAPACITY = 300
PAIR = struct.Struct('>HH')
WORD = struct.Struct('>H')


class RingGroup(NamedTuple):
	x: int
	y: int
	path: int = SHARED
	count: int = 1
	vertical: bool = False

	def positions(self):
		dx, dy = (0, STEP) if self.vertical else (STEP, 0)
		for i in range(self.count):
			yield self.x + i * dx, self.y + i * dy


def validate(groups):
	for group in groups:
		x, y, path, count, vertical = group
		if not 1 <= count <= COUNT_MASK + 1 or path not in (SHARED, PRIMARY, SECONDARY):
			raise ValueError(f'Invalid ring count or path: {group}')
		last = (count - 1) * STEP
		if not (0 <= x < 0x8000 and x + (0 if vertical else last) < 0x8000
				and 0 <= y < 0x1000 and y + (last if vertical else 0) < 0x1000):
			raise ValueError(f'Ring group leaves the 32768 x 4096 world: {group}')
	if sum(group.count for group in groups) > CAPACITY:
		raise ValueError(f'Ring layout exceeds the {CAPACITY}-ring buffer')


def decode(data):
	groups = []
	offset = 0
	while offset + PAIR.size <= len(data):
		x, y = PAIR.unpack_from(data, offset)
		offset += PAIR.size
		if x == END and y == 0 and offset == len(data):
			validate(groups)
			return groups
		count, vertical = 1, False
		if x & GROUP:
			prefix, x = x, y
			if prefix & ~(GROUP | VERTICAL | COUNT_MASK) or offset + WORD.size > len(data):
				raise ValueError(f'Invalid ring group prefix at byte {offset - PAIR.size}')
			y, = WORD.unpack_from(data, offset)
			offset += WORD.size
			count, vertical = (prefix & COUNT_MASK) + 1, bool(prefix & VERTICAL)
		if y & 0x3000:
			raise ValueError(f'Reserved ring Y bits set at byte {offset - WORD.size}')
		groups.append(RingGroup(x, y & 0xFFF, y & PATH_MASK, count, vertical))
	raise ValueError('Ring layout needs a complete $FFFF,$0000 end record')


def encode(groups):
	groups = list(groups)
	validate(groups)
	data = bytearray()
	for x, y, path, count, vertical in groups:
		if count != 1 or vertical:
			data.extend(WORD.pack(GROUP | (VERTICAL if vertical else 0) | (count - 1)))
		data.extend(PAIR.pack(x, y | path))
	data.extend(PAIR.pack(END, 0))
	return bytes(data)


def expand(groups):
	return [(x, y | group.path) for group in groups for x, y in group.positions()]
