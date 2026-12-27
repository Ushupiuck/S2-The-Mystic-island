"""Convert the original S1 background sources to normal blocks and chunks.

Run from any directory with Python 3. The two Enigma files remain the editable
conversion sources; the game loads only the generated Kosinski+ files/layout.
Blocks use four tile words (TL, TR, BL, BR), chunks use 8x8 block words, and
each 512x256 layout is four by two chunk IDs. Tile palette/flip flags survive.
The six baked bird/fish frames and opaque transition tiles are now the
canonical art assets. Only the opaque, bird and fish arrangements need
foreground layouts; the converter validates art and regenerates geometry.
"""
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parent.parent


def enigma(data, base):
    tile_bits, flags, increment, static = struct.unpack_from('>BBHH', data)
    increment = (increment + base) & 0xFFFF
    static = (static + base) & 0xFFFF
    position = 48

    def bits(count):
        nonlocal position
        value = 0
        for _ in range(count):
            value = (value << 1) | ((data[position // 8] >> (7 - position % 8)) & 1)
            position += 1
        return value

    def tile():
        properties = base
        for flag, value in zip((16, 8, 4, 2, 1), (0x8000, 0x4000, 0x2000, 0x1000, 0x800)):
            if flags & flag and bits(1):
                if flag in (16, 2, 1):
                    properties |= value
                else:
                    properties += value
        return (bits(tile_bits) + properties) & 0xFFFF

    output = []
    while True:
        if not bits(1):
            static_run = bits(1)
            count = bits(4) + 1
            if static_run:
                output.extend([static] * count)
            else:
                output.extend((increment + i) & 0xFFFF for i in range(count))
                increment = (increment + count) & 0xFFFF
        else:
            mode, count = bits(2), bits(4) + 1
            if mode == 3:
                if count == 16:
                    return output
                output.extend(tile() for _ in range(count))
            else:
                first = tile()
                step = (0, 1, -1)[mode]
                output.extend((first + step * i) & 0xFFFF for i in range(count))


def _optimal_kosinski_matches(data):
	"""Find the cheapest suffix at each byte, including descriptor bits."""
	# (cost in bits, length, distance). The end marker is common to all paths.
	best = [(0, 0, 0)] * (len(data) + 1)
	for pos in range(len(data) - 1, -1, -1):
		best[pos] = (9 + best[pos + 1][0], 1, 0)
		window = max(0, pos - 8192)
		for length in range(2, min(264, len(data) - pos) + 1):
			# The nearest match is cheapest. Permit overlapping copies but
			# exclude the current byte as a possible start.
			match = data.rfind(data[pos:pos + length], window, pos + length - 1)
			if match < 0:
				break
			distance = pos - match
			if distance <= 256 and length <= 5:
				bits = 12
			elif length >= 3:
				bits = 18 if length <= 9 else 26
			else:
				continue
			cost = bits + best[pos + length][0]
			best[pos] = min(best[pos], (cost, length, distance))
	return best


def kosinski_plus(data, *, optimal=False):
	"""Keep greedy encoding by default. Small banks can opt into a minimum-bit parse."""
	matches = _optimal_kosinski_matches(data) if optimal else None
	output = bytearray()
	descriptor = 0
	used = 8

	def bit(value):
		nonlocal descriptor, used
		if used == 8:
			descriptor = len(output)
			output.append(0)
			used = 0
		output[descriptor] |= value << (7 - used)
		used += 1

	position = 0
	while position < len(data):
		if optimal:
			_, best_count, best_offset = matches[position]
		else:
			best_count, best_offset = 0, 0
			# Two-byte matches also include overlapping runs of a single byte.
			match = data.rfind(data[position:position + 2], max(0, position - 8192), position + 1)
			candidates = 0
			while match >= max(0, position - 8192) and match < position and candidates < 64:
				count = 0
				while count < min(256, len(data) - position) and data[match + count] == data[position + count]:
					count += 1
				if count > best_count:
					best_count, best_offset = count, position - match
				candidates += 1
				match = data.rfind(data[position:position + 2], max(0, position - 8192), match + 1)
		if best_count >= 2 and best_offset <= 256 and best_count <= 5:
			bit(0)
			bit(0)
			output.append((-best_offset) & 0xFF)
			bit((best_count - 2) >> 1)
			bit((best_count - 2) & 1)
		elif best_count >= 3:
			bit(0)
			bit(1)
			offset = (-best_offset) & 0x1FFF
			output.extend(((offset >> 8) << 3 | (10 - best_count if best_count <= 9 else 0), offset & 0xFF))
			if best_count > 9:
				output.append(best_count - 9)
		else:
			best_count = 1
			bit(1)
			output.append(data[position])
		position += best_count
	bit(0)
	bit(1)
	output.extend((0, 0, 0))
	return output


def kosinski_plus_decode(data, position=0):
    descriptor = remaining = 0
    output = bytearray()

    def byte():
        nonlocal position
        value = data[position]
        position += 1
        return value

    def bit():
        nonlocal descriptor, remaining
        if remaining == 0:
            descriptor, remaining = byte(), 8
        value = descriptor >> 7
        descriptor = descriptor << 1 & 255
        remaining -= 1
        return value

    while True:
        if bit():
            output.append(byte())
            continue
        if bit():
            high, low = byte(), byte()
            offset = ((high & 0xF8) << 5 | low) - 8192
            count = 10 - (high & 7)
            if high & 7 == 0:
                count = byte()
                if not count:
                    return bytes(output), position
                count += 9
        else:
            offset = byte() - 256
            count = 2 + bit() * 2 + bit()
        for _ in range(count):
            output.append(output[offset])


def unpack_bank(data, address=0):
	"""Decode a size-prefixed Kosinski+ bank in a file or at a ROM offset."""
	size = struct.unpack_from('>H', data, address)[0]
	art, position = bytearray(), address + 2
	while len(art) < size:
		module, position = kosinski_plus_decode(data, position)
		art.extend(module)
	assert len(art) == size
	return bytes(art)


def moduled_art(path):
	return unpack_bank(path.read_bytes())


def convert():
    frames = enigma((ROOT / 'tilemaps/BS Background 1.eni').read_bytes(), 0x4051)
    background = enigma((ROOT / 'tilemaps/BS Background 2.eni').read_bytes(), 0x4000)
    assert len(frames) == 8 * 64 and len(background) == 4096
    planes = []
    for frame in range(7):
        plane = [0] * 2048
        for y in range(32):
            for x in range(64):
                alternate = ((x // 8 + y // 8) & 1) ^ (frame < 4)
                if alternate or frame == 0:
                    source = frame + 1 if alternate else 0
                    plane[y * 64 + x] = frames[source * 64 + (y & 7) * 8 + (x & 7)]
        planes.append(plane)
    # Art was baked once during the import. Edit the existing runtime assets
    # directly; rebuilding the maps must not recreate historical source art.
    animated = (ROOT / 'art/uncompressed/S1 Special Stage BG Animation.bin').read_bytes()
    transition = moduled_art(ROOT / 'art/Bonus & Special Stage/Bonus BG Transition.kospm')
    clouds = moduled_art(ROOT / 'art/Bonus & Special Stage/Bonus Clouds.kospm')
    assert len(animated) == 6 * 64 * 32
    assert len(transition) == 9 * 32
    assert len(clouds) == 0x51 * 32
    assert all(byte >> 4 and byte & 15 for byte in transition)
    template = []
    for fish in (False, True):
        template.append([0 if (((x // 8 + y // 8) & 1) ^ fish) else
                         0x605A + (y & 7) * 8 + (x & 7)
                         for y in range(32) for x in range(64)])
    planes = [planes[0], *template, background[:2048], background[2048:]]
    blocks = [(0, 0, 0, 0)]
    chunks = [(0,) * 64]
    layouts = bytearray()
    for plane in planes:
        for cy in range(2):
            for cx in range(4):
                chunk = []
                for by in range(8):
                    for bx in range(8):
                        index = (cy * 16 + by * 2) * 64 + cx * 16 + bx * 2
                        block = tuple(plane[index:index + 2] + plane[index + 64:index + 66])
                        if block not in blocks:
                            blocks.append(block)
                        chunk.append(blocks.index(block))
                chunk = tuple(chunk)
                if chunk not in chunks:
                    chunks.append(chunk)
                layouts.append(chunks.index(chunk))
    assert len(blocks) <= 0x300 and len(chunks) * 128 <= 0xA00
    block_data = b''.join(struct.pack('>4H', *block) for block in blocks)
    chunk_data = b''.join(struct.pack('>64H', *chunk) for chunk in chunks)
    (ROOT / 'mappings/16x16/S1 Special Stage BG.kosp').write_bytes(kosinski_plus(block_data))
    (ROOT / 'mappings/128x128/S1 Special Stage BG.kosp').write_bytes(kosinski_plus(chunk_data))
    (ROOT / 'level/layout/S1 Special Stage BG.bin').write_bytes(layouts)
    print(f'{len(blocks)} blocks ({len(block_data):#x} bytes), {len(chunks)} chunks ({len(chunk_data):#x} bytes), {len(layouts)} layout bytes')


if __name__ == '__main__':
    convert()
