"""Bake the S1 scenery into stamp art/maps for the Mega-CD compositor.

The Enigma maps and original packed art remain the editable sources. The
near checker repeats every 128 pixels. Each far texture uses complete motifs
from its authored map at the same scale, arranged on that same period.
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


def kosinski_plus(data):
    """Small greedy encoder; descriptors and bytes follow the game's decoder."""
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


def moduled_art(path):
    data = path.read_bytes()
    size = struct.unpack_from('>H', data)[0]
    art, position = bytearray(), 2
    while len(art) < size:
        module, position = kosinski_plus_decode(data, position)
        art.extend(module)
    assert len(art) == size
    return bytes(art)


def baked_tile(art, word):
    tile = art[(word & 0x7FF) * 32:((word & 0x7FF) + 1) * 32]
    rows = [[nibble for byte in tile[y * 4:y * 4 + 4] for nibble in (byte >> 4, byte & 15)] for y in range(8)]
    if word & 0x800:
        rows = [row[::-1] for row in rows]
    if word & 0x1000:
        rows.reverse()
    return bytes(row[x] << 4 | row[x + 1] for row in rows for x in range(0, 8, 2))


# The ASIC stamp index addresses Word RAM in $80-byte units. The eight
# 256x256 stamp maps occupy $1000-$1FFF, with the deduplicated art following.
STAMP_ART_OFFSET = 0x2000
STAMP_LIMIT = 0x9000
FAR_COLORS = (13, 13, 14, 14, 15, 15)
ART_BANKS = (0x3000, 0x5000)


def raster(art, words, columns):
	rows = [bytearray(columns*8) for _ in range(len(words)//columns*8)]
	for i, word in enumerate(words):
		x, y = i%columns*8, i//columns*8
		tile = baked_tile(art, word)
		for line in range(8):
			rows[y+line][x:x+8] = bytes(p for b in tile[line*4:line*4+4] for p in (b>>4, b&15))
	return rows


def far_texture(rows, patches):
	"""Place complete scenery motifs on a toroidal 128x128 texture."""
	texture = [bytearray(128) for _ in range(128)]
	colors = {0: 0, **dict(zip(range(7, 13), FAR_COLORS))}
	for x, y, w, h, dst_x, dst_y in patches:
		for dy, row in enumerate(rows[y:y+h]):
			for dx, pixel in enumerate(row[x:x+w]):
				if pixel:
					dest = texture[(dst_y+dy)&127]
					col = (dst_x+dx)&127
					assert not dest[col], 'Far scenery patches overlap'
					dest[col] = colors[pixel]
	return texture


def checker(rows, fish):
	texture = [bytearray(128) for _ in range(128)]
	for y in range(2):
		x = y ^ fish
		for line, row in enumerate(rows):
			texture[y*64+line][x*64:x*64+64] = row
	return texture


def stamp(texture, x, y):
	# The ASIC lays out the 8x8 cells in a stamp down each column.
	return bytes(texture[row][col]<<4 | texture[row][col+1]
		for cx in (x,x+8) for cy in (y,y+8)
		for row in range(cy,cy+8) for col in range(cx,cx+8,2))


def stamp_data(textures):
	stamps = {bytes(128): 0}
	patterns, maps = bytearray(), bytearray()
	for texture in textures:
		for y in range(0, 256, 16):
			for x in range(0, 256, 16):
				raw = stamp(texture, x&127, y&127)
				if raw not in stamps:
					stamps[raw] = (STAMP_ART_OFFSET+len(patterns))//128
					patterns.extend(raw)
				maps.extend(struct.pack('>H', stamps[raw]))
	assert len(maps) == STAMP_ART_OFFSET-0x1000
	assert STAMP_ART_OFFSET+len(patterns) <= STAMP_LIMIT
	return maps+patterns


def convert():
	frames = enigma((ROOT/'tilemaps/BS Background 1.eni').read_bytes(),0x4051)
	background = enigma((ROOT/'tilemaps/BS Background 2.eni').read_bytes(),0x4000)
	assert len(frames) == 8*64 and len(background) == 4096
	dir_art = ROOT/'art/Bonus & Special Stage'
	art = moduled_art(dir_art/'Bonus Clouds.kospm') + moduled_art(dir_art/'Bonus Birds & Fish.kospm')
	# Each rectangle names a complete source motif: x, y, width, height,
	# then its destination in the repeating texture. Keep empty gaps.
	far_patches = (
		((0,0,35,76,4,5), (126,168,38,77,75,61), (112,16,17,23,63,15),
			(174,100,19,19,49,83)),
		((0,0,81,49,5,6), (177,147,73,32,51,77)),
	)
	textures = [far_texture(raster(art,background[i*2048:(i+1)*2048],64),far_patches[i])
		for i in range(2)]
	for i in range(6):
		words = frames[(i+2)*64:(i+3)*64]
		assert all(word & 0xE000 == 0x6000 for word in words)
		textures.append(checker(raster(art,words,8),i>=3))
	payload = stamp_data(textures)
	(dir_art/'S1 Special Stage Stamps.bin').write_bytes(payload)
	transition = art[0x51*32:0x5A*32]
	assert all(byte>>4 and byte&15 for byte in transition)
	(dir_art/'Bonus BG Transition.kospm').write_bytes(struct.pack('>H',len(transition))+kosinski_plus(transition))
	maps = [frames[((x//8+y//8)&1 == 0)*64+(y&7)*8+(x&7)]
		for y in range(32) for x in range(64)]
	for bank in ART_BANKS:
		# ASIC output is cell-column major: sixteen tile rows per column.
		maps.extend(0x6000+bank//32+(x&15)*16+(y&15) for y in range(32) for x in range(64))
	(ROOT/'level/layout/S1 Special Stage BG.bin').write_bytes(struct.pack('>'+str(len(maps))+'H',*maps))
	print(f'{len(payload):#x} bytes of stamp maps/art and {len(maps)*2:#x} bytes of Plane B maps')


if __name__ == '__main__':
	convert()
