#!/usr/bin/env python3
"""Rebuild Scrap Madness assets from sonicretro/s1disasm (REV01).

The source checkout is read-only. Geometry keeps S1's tiles, blocks and
collision shapes. Each 256px group keeps four 128px slots. Ring groups
become the existing ring-manager format, while placement IDs/flags become
Mystic Island's eight-byte format with word subtypes and time masks.
"""
from pathlib import Path
import argparse
import json
import re
import struct
from collections import Counter
from convert_s1_ss_background import enigma, kosinski_plus, kosinski_plus_decode
from s1_chunk_groups import gates
from level_layout import CHUNKS, compact_background, save as save_layout
from ring_layout import RingGroup, encode as encode_rings
from sprite_palette import ENEMY_FROM_LEGACY, remap_line
from terrain_collision import read_bank, remap_geometry, S1_BANK_FILES

ROOT = Path(__file__).resolve().parents[1]
from object_layout import encode, legacy_disc_subtype, legacy_saw_subtype, with_timezones
# Source IDs which already have a compatible Mystic Island implementation.
OBJECTS = {0x0D: 0x7E, 0x15: 0x17, 0x1E: 0x21, 0x26: 0x12,
           0x2A: 0x30, 0x32: 0xAF, 0x41: 0x14, 0x52: 0xAD,
           0x53: 0x1B, 0x5F: 0xAE, 0x66: 0xA0, 0x67: 0xA1,
           0x68: 0xA2, 0x69: 0xA3, 0x6A: 0xA4, 0x6B: 0xA5,
           0x6C: 0xA6, 0x6D: 0xA7, 0x6E: 0xA8, 0x6F: 0xA9,
           0x70: 0xAA, 0x71: 0xAC, 0x72: 0xAB, 0x78: 0x60,
           0x79: 0x79, 0x7D: 0x7D}
RING_STEPS = ((16,0),(24,0),(32,0),(0,16),(0,24),(0,32),
              (16,16),(24,24),(32,32),(-16,16),(-24,24),(-32,32),
              (16,8),(24,16),(-16,8),(-24,16))


# Terrain supplies the crusher roofs and the girder tunnels' right walls.
# Match entire translated placements so unrelated barriers still import.
TERRAIN_BARRIERS = {
	1: {
		(0x0660, 0x05F8, 0xAC, 0x70),
		(0x0660, 0x0678, 0xAC, 0x70),
		(0x0660, 0x06F8, 0xAC, 0x70),
		(0x0700, 0x05D8, 0xAC, 0x17),
		(0x0700, 0x0658, 0xAC, 0x17),
		(0x0700, 0x06D8, 0xAC, 0x17),
		(0x0860, 0x04F8, 0xAC, 0x70),
		(0x0860, 0x0578, 0xAC, 0x70),
		(0x0860, 0x05F8, 0xAC, 0x70),
		(0x0900, 0x04D8, 0xAC, 0x17),
		(0x0900, 0x0558, 0xAC, 0x17),
		(0x0900, 0x05D8, 0xAC, 0x17),
		(0x09E0, 0x0730, 0xAC, 0xE1),
		(0x0AE0, 0x0730, 0xAC, 0xE1),
		(0x0BA0, 0x0730, 0xAC, 0x61),
		(0x15A0, 0x0630, 0xAC, 0x51),
		(0x1620, 0x0630, 0xAC, 0x51),
		(0x16A0, 0x0630, 0xAC, 0x51),
		(0x1760, 0x02F8, 0xAC, 0x70),
		(0x1760, 0x0378, 0xAC, 0x70),
		(0x1760, 0x03F8, 0xAC, 0x70),
		(0x1800, 0x02D8, 0xAC, 0x17),
		(0x1800, 0x0358, 0xAC, 0x17),
		(0x1800, 0x03D8, 0xAC, 0x17),
		(0x1A60, 0x01F8, 0xAC, 0x70),
		(0x1A60, 0x0278, 0xAC, 0x70),
		(0x1A60, 0x02F8, 0xAC, 0x70),
		(0x1B00, 0x01D8, 0xAC, 0x17),
		(0x1B00, 0x0258, 0xAC, 0x17),
		(0x1B00, 0x02D8, 0xAC, 0x17),
	},
	2: {
		(0x11E0, 0x41B0, 0xAC, 0x31),
	},
}


def classic_kosinski(data):
    position = 2
    descriptor = int.from_bytes(data[:2], 'little')
    remaining = 16
    output = bytearray()

    def byte():
        nonlocal position
        value = data[position]
        position += 1
        return value

    def bit():
        nonlocal descriptor, remaining, position
        value = descriptor & 1
        descriptor >>= 1
        remaining -= 1
        # The original 68000 routine refills before processing bit 16.
        if not remaining:
            descriptor = int.from_bytes(data[position:position+2], 'little')
            position += 2
            remaining = 16
        return value

    while True:
        if bit():
            output.append(byte())
            continue
        if bit():
            low, high = byte(), byte()
            offset = ((high & 0xF8) << 5 | low) - 8192
            count = (high & 7) + 2
            if not high & 7:
                count = byte()
                if not count:
                    return bytes(output)
                if count == 1:
                    continue
                count += 1
        else:
            count = 2 + bit() * 2 + bit()
            offset = byte() - 256
        assert -len(output) <= offset < 0
        for _ in range(count):
            output.append(output[offset])


def pack(path, raw):
    packed = bytes(kosinski_plus(raw))
    assert kosinski_plus_decode(packed)[0] == raw
    (ROOT/path).parent.mkdir(parents=True, exist_ok=True)
    (ROOT/path).write_bytes(packed)


def number(text):
    text = re.sub(r'\$([\da-fA-F]+)', r'0x\1', text.strip())
    assert re.fullmatch(r'[\dxa-fA-F+*/() \-]+', text), text
    return eval(text, {'__builtins__': {}}, {})


def mapping(source, frame_count=None):
    """Read the numeric S1 sprite macros and emit the normal six-byte ABI."""
    entries = re.findall(r'mappingsTableEntry\.w\s+(\.[\w]+)', source)
    if frame_count is not None:
        entries = entries[:frame_count]
    frames = {}
    for label, body in re.findall(r'^(\.[\w]+):\s*spriteHeader(.*?)(?=^\.[\w]+_End)',
                                 source, re.M | re.S):
        pieces = []
        for args in re.findall(r'^\s*spritePiece\s+([^;\n]+)', body, re.M):
            x,y,w,h,tile,xf,yf,pal,pri = map(number, args.split(','))
            pieces.append(struct.pack('>bBHh', y, (w-1)*4+h-1,
                                     tile | xf<<11 | yf<<12 | pal<<13 | pri<<15, x))
        frames[label] = struct.pack('>H', len(pieces)) + b''.join(pieces)
    assert entries and all(label in frames for label in entries)
    out = bytearray(len(entries)*2)
    offsets = {}
    for i, label in enumerate(entries):
        frame = frames[label]
        if frame not in offsets:
            offsets[frame] = len(out)
            out.extend(frame)
        struct.pack_into('>H', out, i*2, offsets[frame])
    return bytes(out)


def nemesis_inline(data):
    """Small deterministic Nemesis encoder; preserves source pixels exactly."""
    assert len(data) % 32 == 0
    pixels = [v for byte in data for v in (byte >> 4, byte & 15)]
    codes, i = [], 0
    while i < len(pixels):
        count = 1
        while count < 8 and i + count < len(pixels) and pixels[i + count] == pixels[i]:
            count += 1
        codes.append('111111' + format(count-1, '03b') + format(pixels[i], '04b'))
        i += count
    bits = ''.join(codes)
    bits += '0' * (-len(bits) % 8)
    return struct.pack('>H', len(data)//32) + b'\xff' + bytes(
        int(bits[i:i+8], 2) for i in range(0, len(bits), 8)) + b'\0\0'


def palette_lookup(source, target):
    def rgb(color):
        return (color & 14, (color >> 4) & 14, (color >> 8) & 14)
    def distance(a, b):
        return sum((x-y)**2 for x, y in zip(rgb(a), rgb(b)))
    lookup = [0] + [min(range(1, 16), key=lambda i: distance(c, target[i]))
                    for c in source[1:]]
    # These slots retain their role as the gray ramp. Their S3 shades are
    # intentional; nearest-color matching would shift every shade darker.
    for index in (7, 8, 9):
        lookup[index] = index
    return lookup


def remap_pixels(raw, lookup):
    return bytes(lookup[b >> 4] << 4 | lookup[b & 15] for b in raw)


def remap_stomper_art(raw):
	# Moving block body and stomper caps use the rearranged stage line 2.
	# The small block cap and tall stomper body use unchanged line 3.
	start = 4*32
	end = 0x13*32
	return raw[:start] + remap_pixels(raw[start:end], ENEMY_FROM_LEGACY) + raw[end:]


def remap_player_art(name, raw, lookup):
	"""Keep stage-palette parts intact in art shared with player-palette FX."""
	if name == 'SBZ Button':
		# Discard S1's four unused red tiles; retain the gray/blue up/down art.
		assert len(raw) == 12*32
		return remap_pixels(raw[4*32:], lookup)
	if name == 'SBZ Electrocuter':
		# First eight tiles: line 4 cyan dome and line 3 body. Only the
		# remaining discharge tiles use the shared player palette.
		return raw[:8*32] + remap_pixels(raw[8*32:], lookup)
	return remap_pixels(raw, lookup)


def sbz_terrain(source):
	"""Read full 256px records from either AS JP1 or the REV01 checkout."""
	path = source/'map256/SBZ (JP1).unc'
	raw = path.read_bytes() if path.exists() else classic_kosinski(
		(source/'map256/SBZ (REV01).kos').read_bytes())
	# $4C-$52 in JP1 are zero padding. Keep empty quadrants within all
	# actual groups, including the unplaced $23 and $33.
	if len(raw) % 512 or len(raw) < 0x4B*512 or any(raw[0x4B*512:]):
		raise ValueError('Expected the 75 nonempty Scrap Brain records')
	chunks = [bytes(128)]
	for record in struct.iter_unpack('>256H', raw[:0x4B*512]):
		for first in (0, 8, 128, 136):
			words = []
			for y in range(8):
				start = first + y*16
				for word in record[start:start+8]:
					# Keep the existing empty-block normalization, flips and
					# duplicated solidity bits. Every quadrant gets its own ID.
					value = (word & 0x3FF) | (word & 0x1800) >> 1 | ((word >> 13) & 3)*0x5000
					words.append(value if value & 0xF3FF else 0)
			chunks.append(struct.pack('>64H', *words))

	def plane(name):
		data = (source/f'levels/{name}.bin').read_bytes()
		width, height = data[0]+1, data[1]+1
		assert len(data) == 2+width*height
		rows = []
		for y in range(height*2):
			row = []
			for x in range(width*2):
				group = data[2+(y//2)*width+x//2] & 127
				assert group <= 0x4B
				row.append(1+4*(group-1)+2*(y%2)+x%2 if group else 0)
			rows.append(row)
		return rows

	layouts = [(plane(f'sbz{a}'), compact_background(plane(f'sbz{a}bg'))) for a in (1, 2)]
	return chunks, layouts


def act_slots(count, layouts):
	# Preserve every foreground definition, followed by only this act's
	# background. Include all four quadrants of each definition in order.
	foreground = {0}
	backgrounds = {1: set(), 2: set()}
	for act in (1, 2):
		for fg, bg in layouts[act].values():
			foreground.update(v for row in fg for v in row)
			backgrounds[act].update(v for row in bg for v in row)
	common = set(range(count)) - ((backgrounds[1] | backgrounds[2]) - foreground)
	return {a: sorted(common)+sorted(backgrounds[a]-common) for a in (1, 2)}


def smz_gates(act):
	# Keep B local to the first girder shaft or the last stretch of steel.
	return gates(0x660, 0x670, 192) if act == 1 else gates(0x1FC0, 0x5C0)


def girder_ledges(cells, chunk_map, fg):
	"""Restore the rider fixes to the bottom row beside each moving girder."""
	# The two central quarters repeat at all four shafts. The corners are
	# ordinary steel elsewhere, so only change B inside the first perimeter.
	for y in range(11, 14):
		columns = ((7,) if y == 12 else range(4, 8), range(8), (0, 1, 7), (0,))
		for x, positions in enumerate(columns, 11):
			slot = chunk_map[fg[y][x]]
			words = list(cells[slot])
			mask = 0x5000 if x in (12, 13) else 0x4000
			for col in positions:
				assert words[56+col] & 0xA000 == 0xA000
				words[56+col] |= mask
			cells[slot] = tuple(words)


def split_art(art, blocks, chunks, layouts, collisions, blank):
	"""Write act banks with the complete shared foreground authoring set.

	This is an import operation, not a normal build step. The resulting .unc
	sheets, layouts and collision indices are the editable sources. Tile zero
	and water slots 1..16 stay fixed, as do external animation/sprite banks.
	Blocks 0..5 retain their IDs for the starter floor and Mecha arena tool.
	"""
	constants = (ROOT/'_definitions/s2.constants.asm').read_text()
	smoke = int(re.search(r'^ArtTile_SMZ_Smoke1:\s*equ\s+\$([0-9A-Fa-f]+)', constants, re.M)[1],16)
	report = []
	for act, selected in act_slots(len(chunks)//128, layouts).items():
		assert selected[0] == 0 and len(selected) <= CHUNKS
		chunk_map = {old: new for new, old in enumerate(selected)}
		cells = [struct.unpack_from('>64H', chunks, old*128) for old in selected]
		if act == 1:
			girder_ledges(cells, chunk_map, next(iter(layouts[act].values()))[0])
		block_ids = sorted(set(range(6)) | {word & 0x3FF for row in cells for word in row})
		block_map = {old: new for new, old in enumerate(block_ids)}
		words = [struct.unpack_from('>4H', blocks, old*8) for old in block_ids]
		tile_ids = sorted(set(range(17)) | {
			word & 0x7FF for row in words for word in row if (word & 0x7FF)*32 < len(art)})
		tile_map = {old: new for new, old in enumerate(tile_ids)}
		def tile(word):
			old = word & 0x7FF
			# Place dynamic smoke after compaction; its destination can overlap
			# source terrain IDs which the packed act no longer retains there.
			new = smoke+old-0x448 if 0x448 <= old < 0x460 else tile_map.get(old, old)
			return (word & 0xF800) | new
		act_art = b''.join(art[old*32:(old+1)*32] for old in tile_ids)
		act_blocks = b''.join(struct.pack('>4H', *(tile(w) for w in row)) for row in words)
		act_chunks = b''.join(struct.pack('>64H', *(
			(w & 0xFC00) | block_map[w & 0x3FF] for w in row)) for row in cells)
		for path, raw in ((f'art/kosinski/level/8x8 - SMZ{act}', act_art),
						  (f'mappings/16x16/SMZ{act}', act_blocks),
						  (f'mappings/128x128/SMZ{act}', act_chunks)):
			(ROOT/(path+'.unc')).write_bytes(raw)
			pack(path+'.kosp', raw)
		for path, planes in layouts[act].items():
			save_layout(ROOT/path, *([[chunk_map[n] for n in row] for row in plane] for plane in planes))
		for path, data in collisions[act].items():
			(ROOT/path).write_bytes(b''.join(data[n*2:n*2+2] for n in block_ids))
		if act == 1:
			# The starter chunks share Act 1's block definitions, not its layout.
			values = [(w & 0xFC00) | block_map[w & 0x3FF]
					  for w, in struct.iter_unpack('>H', blank)]
			pack('mappings/128x128/SMZ Blank.kosp', struct.pack('>'+str(len(values))+'H', *values))
			for starter in (3, 4):
				for path, data in collisions[starter].items():
					(ROOT/path).write_bytes(b''.join(data[n*2:n*2+2] for n in block_ids))
		report.append(dict(act=act, tiles=len(tile_ids), blocks=len(block_ids), chunks=len(selected)))
	return report

def geometry(source, write_metadata=True):
	words = enigma((source/'map16/SBZ.eni').read_bytes(), 0)
	# Keep the original external smoke IDs until split_art has packed terrain.
	# Keep tile zero transparent; reserve the next sixteen tiles for water.
	words = [(word & 0xF800) | ((word & 0x7FF) + 16)
		if 0 < word & 0x7FF < 0x2A9 else word for word in words]
	blocks = struct.pack('>'+str(len(words))+'H', *words)
	chunks, layouts = sbz_terrain(source)
	assert len(blocks) <= 0x1800
	assert all(w & 0x3FF < len(blocks)//8 for chunk in chunks for w, in struct.iter_unpack('>H', chunk))
	collisions = (source/'collide/SBZ.bin').read_bytes()
	assert len(collisions) <= len(blocks)//8
	collisions += bytes(len(blocks)//8-len(collisions))
	indices = b''.join(bytes((v,v)) for v in collisions)
	blocks, chunk_data, (indices,), _ = remap_geometry(
		blocks, b''.join(chunks), [indices],
		read_bank(source/'collide', S1_BANK_FILES), read_bank(ROOT/'collision'),
		max_angle_change=4)
	if write_metadata:
		for act in (1,2):
			(ROOT/f'startpos/SMZ_{act}.bin').write_bytes((source/f'startpos/sbz{act}.bin').read_bytes())
			palette = bytearray((source/f'palette/SBZ Act {act}.bin').read_bytes())
			assert len(palette) == 96
			palette[14:20] = (ROOT/'palette/SonicAndTails.bin').read_bytes()[14:20]
			palette[:32] = struct.pack('>16H', *remap_line(struct.unpack('>16H', palette[:32]), ENEMY_FROM_LEGACY))
			(ROOT/f'palette/SMZ{act}.bin').write_bytes(palette)
	return blocks, chunk_data, indices, layouts


def placements(source):
	report = []
	for act in (1,2):
		name = 'sbz1 (REV01).bin' if act == 1 else 'sbz2.bin'
		data = (source/'objpos'/name).read_bytes()
		objects, rings = [], []
		for x,y,oid,subtype in struct.iter_unpack('>HHBB',data):
			if x == 65535:
				break
			oid &= 127
			if oid == 0x25:
				dx,dy = RING_STEPS[subtype>>4]
				for n in range(min(subtype&7,6)+1):
					rings.append((x+n*dx,(y&0xFFF)+n*dy))
				continue
			if oid == 0x6F and subtype & 128:
				group = (source/f'objpos/platforms/sbz1pf{(subtype&127)+1}.bin').read_bytes()
				count = struct.unpack_from('>H',group)[0]+1
				assert len(group) in (count*6+2,count*6+8)
				px,py,psub = struct.unpack_from('>HHH',group,2)
				# One placement owns the original loop. Its center is relative;
				# do not expand eight absolute-position children into the layout.
				objects.append((px+108,(py-24)|0x8000,OBJECTS[oid],0x80))
				continue
			assert oid in OBJECTS, hex(oid)
			if oid == 0x15:
				subtype = 0x70 | (subtype & 15)  # full spikeball; $5x retains a solid top
			if oid == 0x26:
				# S1 has unused high-nibble monitor variants; decode the item.
				subtype = {0:0,1:0,2:9,3:6,4:2,5:7,6:1,7:0,8:0}[subtype & 15]
			if oid == 0x32:
				subtype &= 15   # original SBZ switches use normal press behavior
				assert (y & 0xF) in (8, 11)
				y = (y & ~0xF) + 16 - 5  # shared switch mapping ends at the next floor row
			if act == 2 and oid == 0x0D:
				subtype = 2     # SMZ2's original sign now starts the Mecha trap
			if OBJECTS[oid] == 0xA4:
				subtype = legacy_saw_subtype(subtype)
			if OBJECTS[oid] == 0xA1:
				subtype = legacy_disc_subtype(subtype)
			# S1 flags are Y bits 14/15; S3&K uses bits 13/14.
			objects.append((x,(y&0xFFF)|((y&0xC000)>>1),OBJECTS[oid],subtype))
		objects = [row for row in objects if row not in TERRAIN_BARRIERS[act]]
		objects.extend((x, y, oid, sub) for x, y, oid, _, sub in smz_gates(act))
		objects.sort()
		rings = sorted(set(rings))
		assert len(objects) <= 768
		(ROOT/f'level/objects/SMZ_{act}.bin').write_bytes(
			encode(with_timezones(row) for row in objects))
		(ROOT/f'level/rings/SMZ_{act}.bin').write_bytes(encode_rings(RingGroup(*row) for row in rings))
		report.append({'act':act,'objects':len(objects),'rings':len(rings)})
	return report



def _nemesis_encode(raw,xor):
 data=raw
 if xor:
  prev=0;d=bytearray()
  for v, in struct.iter_unpack('>I',raw):d.extend((prev^v).to_bytes(4,'big'));prev=v
  data=bytes(d)
 ns=[n for b in data for n in (b>>4,b&15)];runs=[]
 for n in ns:
  if runs and runs[-1][0]==n and runs[-1][1]<8:runs[-1]=(n,runs[-1][1]+1)
  else:runs.append((n,1))
 freq=Counter(runs);tokens=sorted(freq);steps=[];cost={0:0}
 # Reserve the 111111 inline prefix: codewords consume <=252/256 leaves.
 for token in tokens:
  new={};back={}
  for unit,c in cost.items():
   for length in range(1,9):
    u=unit+(1<<(8-length));v=c+freq[token]*length
    if u<=252 and v<new.get(u,10**20):new[u]=v;back[u]=(unit,length)
  cost=new;steps.append(back)
 u=min(cost,key=cost.get);lengths={}
 for token,back in zip(tokens[::-1],steps[::-1]):u,L=back[u];lengths[token]=L
 code=0;previous=0;codes={}
 for token in sorted(tokens,key=lambda t:(lengths[t],t)):
  L=lengths[token];code <<= L-previous;assert code < 1<<L
  assert L<6 or code>>(L-6)!=63
  codes[token]=format(code,'0'+str(L)+'b');code+=1;previous=L
 table=bytearray();nibble=None
 for token in tokens:
  n,count=token
  if n!=nibble:table.append(0x80|n);nibble=n
  table.extend([((count-1)<<4)|lengths[token],int(codes[token],2)])
 table.append(255)
 bits=''.join(codes[t] for t in runs);bits+='0'*(-len(bits)%8)
 return struct.pack('>H',len(raw)//32|(0x8000 if xor else 0))+table+bytes(int(bits[i:i+8],2) for i in range(0,len(bits),8))+b'\0\0'


def nemesis_compress(raw):
    """Choose ordinary or XOR canonical prefix codes for the game decoder."""
    return min((_nemesis_encode(raw,False),_nemesis_encode(raw,True)),key=len)


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source',type=Path,required=True)
    p.add_argument('--rom',type=Path,required=True)
    p.add_argument('--listing',type=Path,required=True)
    args=p.parse_args()
    source=args.source
    # Execute the hack's real decoder instead of depending on a third-party codec.
    import native_test_core as m68k
    machine=m68k.Native(args.rom, args.listing)

    def nemesis(path):
        data=path.read_bytes()
        count=struct.unpack_from('>H',data)[0]&32767
        assert count*32 < 0x8000
        machine.cpu.mem_write(0x300000,data)
        machine.act('NemDecToRAM',limit=1000000,regs={m68k.UC_M68K_REG_A0:0x300000,
                                      m68k.UC_M68K_REG_A4:0xFF0000})
        return bytes(machine.cpu.mem_read(0xFF0000,count*32))

    blocks,chunks,indices,layouts=geometry(source)
    report={}
    report['acts']=placements(source)
    art=nemesis(source/'artnem/8x8 - SBZ.nem')
    assert not any(art[:32]) and len(art)==0x2A9*32
    art=art[:32]+bytes(16*32)+art[32:]
    from sprite_palette import remap_tile_bank
    art, blocks = remap_tile_bank(art, blocks, {1:ENEMY_FROM_LEGACY})
    era_dirs=('', 'past/', 'good future/', 'bad future/')
    act_layouts={act:{f'level/layout/{era}SMZ_{act}.kosp':layouts[act-1]
                     for era in era_dirs} for act in (1,2)}
    act_collisions={act:{f'collision/{era}/SMZ{act}.bin':indices
                        for era in ('present','past','good Future','bad future')}
                    for act in range(1,5)}
    blank=kosinski_plus_decode((ROOT/'mappings/128x128/SMZ Blank.kosp').read_bytes())[0]
    # Starter blocks 0/1 retain their source IDs, so the editable blank bank
    # works both after a previous split and after a fresh import.
    report['art']=split_art(art,blocks,chunks,act_layouts,act_collisions,blank)
    from build_smz2_mecha_arena import build as build_mecha_arena
    report['arena_chunks']=build_mecha_arena()
    maps={'Rotating Junction':'Jun','Running Disc':'Disc','Trapdoor':'Trap',
          'Saws and Pizza Cutters':'Saw',
          'SBZ Stomper and Door':'Stomp','SBZ Vanishing Platforms':'VanP',
          'Flamethrower':'Flame','Electrocuter':'Elec','Girder Block':'Gird',
          'Invisible Barriers':'Invis','Moving Blocks (MZ and SBZ)':'MBlock',
          'Bomb Enemy':'Bomb','Button':'But'}
    for filename,label in maps.items():
        (ROOT/f'mappings/sprite/SMZ {label}.bin').write_bytes(mapping((source/f'_maps/{filename}.asm').read_text(),
                    frame_count=2 if label == 'But' else None))
    # Spinners and conveyors share MMZ1's platform art and mappings.
    # Bomb and Flaming Pipe use independent authored UNC sheets. Do not
    # overwrite them or recreate old Nemesis intermediaries on re-import.
    art_names=('SBZ Running Disc','SBZ Junction Wheel','SBZ Pizza Cutter',
               'SBZ Stomper','SBZ Trapdoor',
               'SBZ Collapsing Floor','SBZ Electrocuter','SBZ Vanishing Block',
               'SBZ Small Vertical Door','SBZ Sliding Floor Trap',
               'SBZ Large Horizontal Door','SBZ Crushing Girder','SBZ Giant Spikeball',
               'SBZ Button')
    for name in art_names:
        filename = {'SBZ Giant Spikeball': 'SYZ Large Spikeball',
                    'SBZ Button': 'Switch'}.get(name, name)
        path=source/f'artnem/{filename}.nem'
        data = path.read_bytes()
        if name in ('SBZ Electrocuter', 'SBZ Button'):
            original = struct.unpack('>16H', (source/'palette/Sonic.bin').read_bytes())
            target = struct.unpack('>16H', (ROOT/'palette/SonicAndTails.bin').read_bytes()[:32])
            data = nemesis_inline(remap_player_art(name, nemesis(path),
                                                 palette_lookup(original, target)))
        if name == 'SBZ Stomper':
            data = nemesis_compress(remap_stomper_art(nemesis(path)))
        (ROOT/f'art/nemesis/{name}.nem').write_bytes(data)
    print(json.dumps(report,indent=2))


if __name__=='__main__':
    main()
