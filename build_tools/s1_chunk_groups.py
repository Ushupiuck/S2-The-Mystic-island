"""Shared checks for regrouping Mystic Island's editable 128px terrain banks."""
from pathlib import Path
import struct
import subprocess

from convert_s1_ss_background import kosinski_plus, kosinski_plus_decode
from level_layout import decode, encode
from object_layout import ALL_TIMEZONES, decode as objects, encode as pack_objects

ROOT = Path(__file__).resolve().parents[1]
ERAS = ('', 'past', 'good future', 'bad future')
WORDS = struct.Struct('>64H')


def pair_paths(a, b):
	result = []
	for left, right in zip(WORDS.unpack(a), WORDS.unpack(b)):
		if (left ^ right) & 0xFFF or any((w >> 12 & 3) != w >> 14 for w in (left, right)):
			raise ValueError('Expected identical art and single-path source geometry')
		result.append((left & 0x3FFF) | (right & 0xC000))
	return WORDS.pack(*result)


def on_path(piece, secondary):
	bit = 14 if secondary else 12
	return WORDS.pack(*((w & 0xFFF) | ((w >> bit) & 3)*0x5000 for w in WORDS.unpack(piece)))


def gates(cx, cy, half_height=256, secondary=True):
	"""Ordinary all-era Obj $0A perimeter. Re-enter A on either exit."""
	for x, subtype in ((cx-256, 0x0B), (cx+256, 0x13)):
		y = cy-half_height
		while y < cy+half_height:
			length = min(512, 1 << ((cy+half_height-y).bit_length()-1))
			assert length >= 64
			settings = (subtype & ~3) | (length.bit_length()-7)
			yield x, (y+length//2) | 0x8000, 0x0A, ALL_TIMEZONES, settings if secondary else settings & 7
			y += length
	for y, subtype in ((cy-half_height, 0x0F), (cy+half_height, 0x17)):
		yield cx, y | 0x8000, 0x0A, ALL_TIMEZONES, subtype if secondary else subtype & 7


class Migration:
	"""Compute every file before writing. Never replace a subsequent editor save."""
	def __init__(self, reference):
		self.ref = subprocess.check_output(['git', 'rev-parse', '--verify', '--end-of-options',
			reference+'^{commit}'], cwd=ROOT, text=True).strip()
		self.inputs, self.outputs = {}, {}

	def read(self, path):
		if path not in self.inputs:
			self.inputs[path] = subprocess.check_output(['git', 'show', f'{self.ref}:{path.as_posix()}'], cwd=ROOT)
		return self.inputs[path]

	def bank(self, zone):
		path = Path(f'mappings/128x128/{zone}.unc')
		raw = self.read(path)
		if len(raw)%128 or kosinski_plus_decode(self.read(path.with_suffix('.kosp')))[0] != raw:
			raise ValueError(f'Stale source archive for {path}')
		return [raw[i:i+128] for i in range(0, len(raw), 128)]

	def pack(self, path, data):
		self.outputs[path] = bytes(kosinski_plus(data, optimal=True))
		if kosinski_plus_decode(self.outputs[path])[0] != data:
			raise ValueError(f'Failed to pack {path}')

	def save_bank(self, zone, chunks):
		path = Path(f'mappings/128x128/{zone}.unc')
		payload = b''.join(chunks)
		self.outputs[path] = payload
		self.pack(path.with_suffix('.kosp'), payload)

	def read_layout(self, name, era=''):
		path = Path('level/layout')/era/f'{name}.kosp'
		return decode(kosinski_plus_decode(self.read(path))[0])

	def layouts(self, name):
		for era in ERAS:
			path = Path('level/layout')/era/f'{name}.kosp'
			fg, bg = self.read_layout(name, era)
			yield fg, bg
			self.pack(path, encode(fg, bg))

	def switches(self, name, additions):
		path = Path(f'level/objects/{name}.bin')
		rows = objects(self.read(path))
		rows.extend(additions)
		self.outputs[path] = pack_objects(sorted(rows, key=lambda r: r[0]))

	def finish(self, write):
		for path, data in self.outputs.items():
			current = (ROOT/path).read_bytes()
			if current != data and not (write and current == self.inputs[path]):
				raise ValueError(f'{path} differs from the expected regrouping')
		if write:
			for path, data in self.outputs.items():
				if data != self.inputs[path]:
					(ROOT/path).write_bytes(data)
