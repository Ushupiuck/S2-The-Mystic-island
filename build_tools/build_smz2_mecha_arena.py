#!/usr/bin/env python3
"""Flatten the SMZ2 arena from $1E40 to $1F80 after importing geometry.

The steps change artwork. The last steel quarter only needs solid sides on
path B. Present also borrows that quarter on A at the start of the approach.
"""
from pathlib import Path
import struct

from convert_s1_ss_background import kosinski_plus, kosinski_plus_decode
from level_layout import CHUNKS, encode, load as load_layout

ROOT = Path(__file__).resolve().parents[1]
WORDS = struct.Struct('>64H')


def pack(path, data):
	if not path.exists() or kosinski_plus_decode(path.read_bytes())[0] != data:
		path.write_bytes(kosinski_plus(data, optimal=True))


def build():
	path = ROOT/'mappings/128x128/SMZ2.unc'
	raw = path.read_bytes()
	chunks = [raw[i:i+128] for i in range(0, len(raw), 128)]
	paths = sorted((ROOT/'level/layout').rglob('SMZ_2.kosp'))
	assert len(paths) == 4
	outputs = {}
	for file in paths:
		layout, bg = load_layout(file)
		row = layout[0x580//128]
		first, last = 0x1E00//128, 0x1F00//128
		steel = row[last]
		words = list(WORDS.unpack(chunks[steel]))
		if any(words[:32]) or any((w & 0xFFF) != 5 for w in words[32:40]):
			raise ValueError('Expected the shared steel floor at $1F00')
		words[32:40] = [w | 0xC000 for w in words[32:40]]
		chunks[steel] = WORDS.pack(*words)
		for cx in range(first, last):
			if cx == first and row[cx] == steel:
				continue
			words = list(WORDS.unpack(chunks[row[cx]]))
			for by in range(5):
				for bx in range(4 if cx == first else 0, 8):
					words[by*8+bx] = 0 if by < 4 else 0xF005
			chunk = WORDS.pack(*words)
			if chunk not in chunks:
				chunks.append(chunk)
			row[cx] = chunks.index(chunk)
		assert len(chunks) <= CHUNKS
		outputs[file] = encode(layout, bg)
	data = b''.join(chunks)
	if data != raw:
		path.write_bytes(data)
	pack(path.with_suffix('.kosp'), data)
	for file, data in outputs.items():
		pack(file, data)
	return len(chunks)


if __name__ == '__main__':
	print(f'SMZ2 Mecha floor uses {build()} total act slots.')
