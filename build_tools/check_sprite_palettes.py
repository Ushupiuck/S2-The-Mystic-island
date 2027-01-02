#!/usr/bin/env python3
"""Validate shared slots, spring pieces, private results and terrain colors.

--reference compares decoded terrain RGB against a pre-migration Git commit.
It checks both planes, except EHZ2's deliberately readapted PP background;
all EHZ2 foreground blocks still require exact RGB equality. No ROM is edited.
"""
from pathlib import Path
from functools import lru_cache
import argparse
import json
import struct
import subprocess
from check_sprite_assets import frames
from convert_s1_ss_background import kosinski_plus_decode, moduled_art
from import_ehz2_pp_background import nemesis
from level_layout import decode
from sprite_palette import PLAYER_FROM_LEGACY

ROOT = Path(__file__).resolve().parents[1]


def check_player_line(g):
	"""Compare the resident first row and, on GX, hardware CRAM with the editable palette."""
	expected=struct.unpack('>16H',(ROOT/'palette/SonicAndTails.bin').read_bytes())
	assert tuple(g.read(g.s['Normal_palette']+2*i,2) for i in range(16))==expected
	if g.emulator.startswith('Genesis Plus GX'):
		import ctypes as C
		cram=(C.c_uint16*64).in_dll(g.core,'cram')
		assert tuple(((v&7)<<1)|((v&0x38)<<2)|((v&0x1C0)<<3) for v in cram[:16])==expected


def check_s1_sprites(source):
	"""Check the two authored conversions against original S1 tile indices."""
	from sprite_palette import PLAYER_FROM_S1,remap_pixels
	bat=moduled_art(ROOT/'art/moduled kosinski/Enemy Basaran.kospm')
	pilot='Boss - Eggman in SBZ2 & FZ.nem'
	egg=nemesis((ROOT/'art/nemesis'/pilot).read_bytes())
	assert len(bat)==41*32 and len(egg)==144*32
	assert set(bat.hex())==set('0146789abcde')
	assert set(egg.hex())==set('012456789abcdef')
	if not source:return
	# Keep both endpoints, merging only the two middle wing blues.
	blues=list(PLAYER_FROM_S1)
	blues[4]=blues[3]
	assert bat==remap_pixels(nemesis((source/'artnem/Enemy Basaran.nem').read_bytes()),blues)
	original=nemesis((source/'artnem'/pilot).read_bytes())
	expected=bytearray(remap_pixels(original,PLAYER_FROM_S1))
	# Tile 3 is the profile lens. The laughing poses use their own three blues.
	lens=list(range(16))
	lens[12],lens[11]=11,10
	expected[3*32:4*32]=remap_pixels(expected[3*32:4*32],lens)
	assert egg==expected


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--reference')
	p.add_argument('--s1disasm',type=Path,help='Check Basaran and SMZ2 Eggman against the original Nemesis sheets')
	p.add_argument('--output', type=Path)
	args = p.parse_args()
	player = (ROOT/'palette/SonicAndTails.bin').read_bytes()
	assert not (ROOT/'palette/Sonic and Tails.bin').exists(), 'Obsolete duplicate player palette'
	assert struct.unpack('>16H', player) == (
		0,0x222,0x06C,0x08C,0x0AC,0x4CE,0xEEE,0xECC,
		0xCAA,0x866,0xE66,0xC42,0x820,0x42E,0x208,0x204)
	# Ordinary, scattered and rotating-stage rings share the eight-frame art.
	stage_palette = (ROOT/'palette/Special Stage.bin').read_bytes()
	assert stage_palette[36:46] == player[4:14], 'Stage line 2 shares the player orange/white ramp'
	rings = (ROOT/'art/uncompressed/Ring.bin').read_bytes()
	assert len(rings) == 8*4*32
	assert nemesis((ROOT/'art/nemesis/Ring.nem').read_bytes()) == rings
	assert {c for b in rings for c in (b>>4,b&15)} == {0,2,3,4,5,6}
	# The four mirrored pickup frames share the same four-tile player-palette art.
	sparkles = nemesis((ROOT/'art/nemesis/Ring Sparkles.nem').read_bytes())
	assert len(sparkles) == 4*32
	assert {c for b in sparkles for c in (b>>4,b&15)} == {0,2,3,5,6}
	# Giant ring and its entry flash use the same shared player palette.
	for name, expected in (('Giant Ring.bin', {0,2,3,4,5,6}),
	                       ('Giant Ring Flash.bin', {0,2,3,4,5,6})):
		giant = (ROOT/'art/uncompressed'/name).read_bytes()
		assert len(giant) == 8*0x800
		assert {c for b in giant for c in (b>>4,b&15)} == expected
	def ring_pixels(frame):
		data = rings[frame*128:(frame+1)*128]
		return [[(data[(x//8*2+y//8)*32+(y%8)*4+(x%8)//2] >>
				  (4 if x%2 == 0 else 0)) & 15 for x in range(16)] for y in range(16)]
	for frame in (1,2,3):
		assert ring_pixels(8-frame) == [row[::-1] for row in ring_pixels(frame)]
	over = nemesis((ROOT/'art/nemesis/Game Over.nem').read_bytes())
	assert len(over) == 34*32
	v_colors = {c for byte in over[24*32:28*32] for c in (byte>>4, byte&15)}
	assert v_colors == {0,6,10,11,12}, ('OVER V must retain its white/blue edge',v_colors)

	names = ('GHZ','LZ','CPZ','EHZ','EHZ2 PP','HPZ','HTZ','MTZ','LZ4','SMZ1','SMZ2')
	for name in names:
		row = struct.unpack('>48H', (ROOT/f'palette/{name}.bin').read_bytes())[:16]
		assert row[6:10] == (0xEEE,0xECC,0xCAA,0x866), (name,'gray slots')
		assert row[13:16] == (0x0EE,0x088,0x044), (name,'yellow slots')
		if name == 'CPZ':
			assert tuple(row[i] for i in (9,5,8,7)) == (0x866,0xA88,0xCAA,0xECC), 'CPZ column ramp'
	# CPZ vents share the same index with pink background trim. The
	# two yellow shades belong to separate tiles on the enemy line.
	cpz = ROOT/'art/kosinski/level/8x8 - CPZ.unc'
	terrain = cpz.read_bytes()
	assert kosinski_plus_decode(cpz.with_suffix('.kosp').read_bytes())[0] == terrain
	for tile, fill in ((0x20, 0x55), (0x32B, 0xFF), (0x32C, 0xEE)):
		assert terrain[tile*32:(tile+1)*32] == bytes([fill])*32, ('CPZ fill', hex(tile))
	# Every zone now uses the same independent Caterkiller bank.
	cat = kosinski_plus_decode((ROOT/'art/moduled kosinski/Enemy Caterkiller.kospm').read_bytes()[2:])[0]
	cat_frames = frames((ROOT/'mappings/sprite/Caterkiller.bin').read_bytes())
	assert len(cat) == 16*32 and len(cat_frames) == 24
	for row in cat_frames:
		for _,size,word,_ in row:
			assert (word&2047)+((size>>2)+1)*((size&3)+1) <= len(cat)//32

	from build_ghz4_water_palette import tint
	assert (ROOT/'palette/GHZ4 Underwater.bin').read_bytes() == tint(player+(ROOT/'palette/GHZ.bin').read_bytes())
	assert (ROOT/'palette/GHZ4 Underwater Cycle.bin').read_bytes() == tint((ROOT/'palette/GHZ Water.bin').read_bytes())
	from build_underwater_palettes import outputs
	for path, data in outputs():
		assert path.read_bytes() == data, path
	springs = [frames((ROOT/f'mappings/sprite/{name}').read_bytes())
			   for name in ('Spring.bin','Spring (Yellow).bin')]
	assert all(len(family)==9 for family in springs), 'Spring mappings retain obsolete inverted frames'
	for fi, (red,yellow) in enumerate(zip(*springs)):
		assert len(red) == len(yellow)
		for pi, (r,y) in enumerate(zip(red,yellow)):
			cap = pi == 0 if fi < 6 else pi < 3
			assert r[:2]+r[3:] == y[:2]+y[3:]
			assert y[2] == r[2] | (0x2000 if cap else 0), (fi,pi)
			assert (r[2]&2047)+((r[1]>>2)+1)*((r[1]&3)+1) <= 46
		if fi >= 6:
			assert red[-1] == yellow[-1] == (0,5,18,-20)
	for family in springs:
		mechanism,backing=family[6][-2:]
		def axis_center(piece):
			y,size,_,x=piece
			return x+y+((size>>2)+1)*4+((size&3)+1)*4-1
		assert axis_center(mechanism)==axis_center(backing),'Diagonal coil is off-center on its backing'
	raw = (ROOT/'art/uncompressed/Springs.unc').read_bytes()
	assert len(raw) == 46*32
	assert nemesis((ROOT/'art/nemesis/Springs.nem').read_bytes()) == raw
	colors = {c for byte in raw for c in (byte >> 4, byte & 15)}
	assert colors <= {0,1,6,7,8,9,13,14,15}, ('spring borrows per-act colors',colors)
	results = struct.unpack('>64H',(ROOT/'palette/Special Stage Results.bin').read_bytes())
	# The results screen retains its private blue and red ramps.
	result_player = list(struct.unpack('>16H', player))
	result_player[10:16] = (0xE66, 0xC42, 0x822, 0x00E, 0x008, 0x004)
	assert results[1:16] == tuple(result_player[1:])
	assert results[29:32] == (0x0EE,0x088,0x044)
	gems = frames((ROOT/'mappings/sprite/SSR Emeralds.bin').read_bytes())
	assert len(gems) == 7 and all(gems)
	assert {row[0][2]&2047 for row in gems[:6]} == set(range(0,24,4))
	assert gems[6][0][2]&2047 == 24 and gems[6][0][2]>>13&3 == 2
	assert [row[0][2]>>13&3 for row in gems[:6]] == [2,2,2,3,3,3]
	raw_gems = (ROOT/'art/uncompressed/Results emeralds.unc').read_bytes()
	assert len(raw_gems) == 28*32
	assert moduled_art(ROOT/'art/moduled kosinski/Results emeralds.kospm') == raw_gems
	check_s1_sprites(args.s1disasm)
	checks = dict(s1_sprite_sources=bool(args.s1disasm),shared_level_rows=len(names),spring_frames=len(springs[0]),
				  spring_tiles=46,results_emeralds=7,caterkiller_frames=len(cat_frames))
	if args.reference:
		@lru_cache(None)
		def read(path, prior=False):
			if prior:
				return subprocess.check_output(['git','show',args.reference+':'+path],cwd=ROOT)
			return (ROOT/path).read_bytes()
		def raw(path, prior=False):
			return kosinski_plus_decode(read(path,prior))[0]
		samples = []
		for name in ('GHZ','LZ','CPZ','EHZ','EHZ2','HPZ','HTZ','MTZ','SMZ1','SMZ2'):
			ap, bp = f'art/kosinski/level/8x8 - {name}.kosp', f'mappings/16x16/{name}.kosp'
			palname = 'EHZ2 PP' if name == 'EHZ2' else name
			art = [raw(ap,old) for old in (True,False)]
			blocks = [raw(bp,old) for old in (True,False)]
			palettes = [struct.unpack('>64H',read('palette/SonicAndTails.bin',old)+
									 read('palette/'+palname+'.bin',old)) for old in (True,False)]
			# The player ramp changed after the slot migration. Compare the
			# same roles in today's colors (the live row is checked above).
			legacy = tuple(palettes[1][slot] for slot in PLAYER_FROM_LEGACY)
			palettes[0] = legacy + palettes[0][16:]
			if name == 'CPZ':
				# The old enemy row colored original red/brown loop pixels blue.
				# Compare against the intentional correction, retaining this
				# project's gray ramp and synchronized yellow slots.
				restored = list(palettes[0])
				for slot, color in {2:0x008,3:0x02C,4:0x06E,5:0x044,
									10:0xA88,11:0x000,14:0x044,15:0x222}.items():
					restored[16+slot] = color
				palettes[0] = tuple(restored)
			count = min(len(b) for b in blocks)//8
			bids = set(range(count))
			if name == 'EHZ2':
				chunks = raw('mappings/128x128/EHZ2.kosp',True)
				cids = set()
				for era in ('','past/','good future/','bad future/'):
					fg,_ = decode(raw('level/layout/'+era+'EHZ_2.kosp',True))
					cids |= {v for row in fg for v in row}
				bids = set(range(6)) | {struct.unpack_from('>H',chunks,c*128+j*2)[0]&1023
									   for c in cids for j in range(64)}
			compared = 0
			for bid in sorted(bids):
				for piece in range(4):
					ws = [struct.unpack_from('>H',b,bid*8+piece*2)[0] for b in blocks]
					assert ws[0]&0xF800 == ws[1]&0xF800, (name,bid,piece,'attributes')
					tiles = [a[(w&2047)*32:((w&2047)+1)*32] for a,w in zip(art,ws)]
					# Before the split, the yellow shadow at $1E leaked into
					# both the pink background and the gray foreground.
					if name == 'CPZ' and (ws[0] & 0x67FF) in (0x4020, 0x6020):
						assert tiles[0] == bytes([0xEE])*32
						tiles[0] = bytes([0x55])*32
					if any(len(tile)!=32 for tile in tiles):
						continue  # External resident/animated banks have separate checks.
					def colors(tile, palette, word):
						return [palette[(word>>13&3)*16+c] if c else None
								for byte in tile for c in (byte>>4,byte&15)]
					assert colors(tiles[0],palettes[0],ws[0]) == colors(tiles[1],palettes[1],ws[1]), (
						name,bid,piece,hex(ws[0]),hex(ws[1]),'terrain RGB changed')
					compared += 64
			samples.append(dict(bank=name,blocks=len(bids),pixels=compared))
		# Bumpers retain their original stage art. Ring art is checked above.
		assert read('art/nemesis/Special stage bumper.nem') == read('art/nemesis/Bumper.nem',True)
		original_palette = bytearray(read('palette/Special Stage.bin',True))
		for slot,color in ((10,0x8CE),(11,0x26C),(15,0x0AE),(23,0xEEA),(24,0xEC4),(25,0xA60),(31,0x822)):
			struct.pack_into('>H',original_palette,slot*2,color)
		original_palette[36:46] = player[4:14]
		assert stage_palette == original_palette
		from sprite_palette import PLAYER_TO_S1_STAGE_TAILS
		fur = [PLAYER_TO_S1_STAGE_TAILS[i] for i in (2,3,4)]
		assert len(set(fur)) == 3, 'Stage fur shades collapsed'
		assert len({struct.unpack_from('>H',original_palette,i*2)[0] for i in fur}) == 3
		old_source = read("art/uncompressed/Sonic's art.unc",True)
		cues = read('mappings/spriteDPLC/Sonic DPLCs.bin',True)
		stage = read('art/uncompressed/Special stage Sonic.unc')
		stage_cues = read('mappings/spriteDPLC/Special stage Sonic.bin')
		for frame in range(0x3D,0x42):
			def payload(art,cues):
				start = struct.unpack_from('>h',cues,frame*2)[0]
				n = struct.unpack_from('>H',cues,start)[0]
				words = struct.unpack_from('>'+str(n)+'H',cues,start+2)
				return b''.join(art[(w&4095)*32:((w&4095)+(w>>12)+1)*32] for w in words)
			assert payload(old_source,cues) == payload(stage,stage_cues), frame
		checks.update(terrain=samples,rotating_stage_sonic_and_bumper_pixels_unchanged=True,rotating_stage_warm_slots=[10,11,15])
	if args.output:
		args.output.parent.mkdir(parents=True,exist_ok=True)
		args.output.write_text(json.dumps(checks,indent=2)+'\n')
	print(json.dumps(checks,indent=2))


if __name__ == '__main__':
	main()
