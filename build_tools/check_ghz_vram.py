#!/usr/bin/env python3
"""Check built GHZ art loads, cross-bank mappings and common sprite banks."""
import argparse
from pathlib import Path
import re
import struct

from check_sprite_assets import frames
from convert_s1_ss_background import kosinski_plus_decode

ROOT = Path(__file__).resolve().parents[1]


def check_boss(rom, symbols, cues):
	boss = cues('PLC_GHZBoss')
	assert [source for source, _, _ in boss] == [symbols[name] for name in (
		'Kospm_OldEggPod', 'Kospm_Weapons', 'Kospm_Exhaust', 'Kospm_Prison', 'Kospm_BossExplosion')]
	protected = [(symbols['ArtTile_GHZ_Big_Flower_1']*32,
				  (symbols['ArtTile_GHZ_Flower_Stalk']+4)*32),
				 (symbols['ArtTile_Shield_2'] * 32, symbols['ArtTile_Shield_2_End'] * 32),
				 (symbols['vram_fg'], 0x10000)]
	for i, (_, low, high) in enumerate(boss):
		assert all(high <= a or low >= b for _, a, b in boss[:i]), (
			'GHZ boss/capsule overlap', hex(low), hex(high))
		assert all(high <= a or low >= b for a, b in protected), (
			'GHZ boss overwrote fixed bank', hex(low), hex(high))
	resident = [(a, b) for _, a, b in boss + cues('PLC_GHZ3_Main')]
	head = (symbols['ArtTile_EggmanFace']*32,(symbols['ArtTile_EggmanFace']+symbols['BossFace_VRAMTiles'])*32)
	assert all(head[1]<=low or head[0]>=high for low,high in resident+protected), 'Streamed head overlaps a resident/protected bank'
	resident.append(head)
	for mapping, base in (('Map_Eggman', 'ArtTile_Eggman'),
						  ('Map_GHZBoss_Cockpit', 'ArtTile_Eggman'),
						  ('Map_BossExhaust', 'ArtTile_Eggman_Exhaust'),
						  ('Map_BossItems', 'ArtTile_Eggman_Weapons'),
						  ('Map_GBall', 'ArtTile_GHZ_Giant_Ball'),
						  ('Map_BossExplosion', 'ArtTile_BossExplosion'),
						  ('Map_Pri', 'ArtTile_Prison_Capsule')):
		for row in frames(rom, symbols[mapping]):
			for _, size, tile, _ in row:
				low = ((symbols[base] + tile) & 0x7FF) * 32
				high = low + ((size >> 2) + 1) * ((size & 3) + 1) * 32
				assert any(a <= low < high <= b for a, b in resident), (
					'unloaded GHZ boss art', mapping, hex(low), hex(high))


def main():
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument('--rom', type=Path, default=ROOT / 's2built.bin')
	parser.add_argument('--listing', type=Path, default=ROOT / 'md-main.lst')
	args = parser.parse_args()
	rom = args.rom.read_bytes()
	symbols = {name: int(value, 16) for name, value in re.findall(
		r'\*?([A-Za-z_][\w.]*)\s*:\s*([0-9A-F]+)\s+[C-]',
		args.listing.read_text())}

	module_sources = {value for name,value in symbols.items() if name.startswith("Kospm_")}

	def cues(label):
		start = symbols[label] if isinstance(label, str) else label
		count = struct.unpack_from('>h', rom, start)[0] + 1
		assert 0 <= count <= 16, (label, count)
		result = []
		for i in range(count):
			source, dest = struct.unpack_from('>IH', rom, start + 2 + i * 6)
			source &= 0xFFFFFF		# strip any per-entry KosM tag
			header = struct.unpack_from('>H', rom, source)[0]
			length = header if source in module_sources else (header & 0x7FFF) * 32
			assert length and length % 32 == 0 and dest % 32 == 0, (label, hex(dest), length)
			result.append((source, dest, dest + length))
		return result

	check_boss(rom, symbols, cues)
	print('GHZ boss/capsule art, protected banks and mappings pass.', flush=True)

	common = sum((cues(label) for label in ('PLC_Main2', 'PLC_Explode',
										  'PLC_GHZAnimals')), [])
	# The one resident atlas has no inter-orientation padding. Its support is
	# shared by all diagonal poses and immediately precedes the spike bank.
	expected = {
		'ArtTile_Springs': 0x4DD,
		'ArtTile_Spring_Vertical': 0x4DD,
		'ArtTile_Spring_Horizontal': 0x4E9,
		'ArtTile_Spring_Diagonal': 0x4F5,
		'ArtTile_Spring_Support': 0x507,
		'ArtTile_Springs_End': 0x50B,
		'ArtTile_Spikes': 0x50B,
		'ArtTile_Monitor': 0x529,
		'ArtTile_Lamppost': 0x563,
	}
	for name, tile in expected.items():
		assert symbols[name] == tile, (name, hex(symbols[name]))
	assert symbols['ArtTile_Chopper'] + 32 <= symbols['ArtTile_Springs']
	tiles = struct.unpack_from('>H', rom, symbols['Nem_Springs'])[0] & 0x7FFF
	assert tiles == 46
	assert symbols['ArtTile_Springs'] + tiles == symbols['ArtTile_Spikes']
	assert symbols['ArtTile_Spikes'] + 16 <= symbols['ArtTile_Monitor']
	for mapping in ('Map_obj41','Map_obj41a'):
		for index,row in enumerate(frames(rom,symbols[mapping])):
			for _, size, tile, _ in row:
				assert (tile & 0x7FF) + ((size >> 2)+1)*((size & 3)+1) <= tiles
			if index >= 7:
				assert row[-1][2] & 0x7FF == symbols['ArtTile_Spring_Support']-symbols['ArtTile_Springs']
				assert row[-1][1] == 5 and row[-1][2] & 0x6000 == 0
	newtron_tiles = struct.unpack_from('>H', rom, symbols['Kospm_Newtron'])[0] // 32
	assert newtron_tiles == 85
	assert symbols['ArtTile_Newtron'] + newtron_tiles == symbols['ArtTile_Chopper']
	assert 'Nem_NewtronTail' not in symbols and 'ArtTile_Newtron_Tail' not in symbols
	for row in frames(rom, symbols['Map_Newtron']):
		for _, size, tile, _ in row:
			assert (tile & 0x7FF) + ((size >> 2) + 1) * ((size & 3) + 1) <= newtron_tiles
	assert symbols['ArtTile_GHZ_Hidden_Points'] + 28 == symbols['ArtTile_GHZ_Edge_Wall']
	assert symbols['ArtTile_GHZ_Edge_Wall'] + 8 <= symbols['ArtTile_Springs']

	assert struct.unpack_from('>H', rom, symbols['Nem_VSpikes'])[0] & 0x7FFF == 16
	spike_frames = frames(rom, symbols['Map_Obj36'])
	assert len(spike_frames) == 14
	for row in spike_frames:
		for _, size, tile, _ in row:
			assert (tile & 0x7FF) + ((size >> 2) + 1) * ((size & 3) + 1) <= 16
			assert tile & 0x6000 == 0  # player palette, including side pieces
	# New editor placements may mix the eight S3 arrangements with the six
	# imported S1 arrangements. Every subtype must name a resident frame.
	spikes_id = 0x15
	assert struct.unpack_from('>I', rom, symbols['Obj_Index'] + spikes_id * 4)[0] == symbols['Spikes']
	for act in range(1, 5):
		pos = symbols[f'ObjPos_GHZ{act}']
		while struct.unpack_from('>H', rom, pos)[0] != 0xFFFF:
			_, _, obj, eras, subtype = struct.unpack_from('>HHBBH', rom, pos)
			if obj == spikes_id:
				assert subtype >> 4 < len(spike_frames), ('GHZ spike arrangement', act, hex(subtype))
			pos += symbols['omSize']

	level_end = len((ROOT / 'art/kosinski/level/8x8 - GHZ.unc').read_bytes())
	assert level_end <= symbols['ArtTile_GHZ_Bridge'] * 32
	flowers = (symbols['ArtTile_GHZ_Big_Flower_1']*32,
			   (symbols['ArtTile_GHZ_Flower_Stalk']+4)*32)
	assert flowers == (0x7020,0x7420)
	assert flowers[1] <= symbols['ArtTile_Giant_Ring']*32
	for act in range(1, 5):
		loaded = (common + cues(f'PLC_GHZ{act}_Main') + cues(f'PLC_GHZ{act}_Extra')
				  + cues(f'PLCKosM_THZ{act}'))
		for i, (source, low, high) in enumerate(loaded):
			assert high <= flowers[0] or low >= flowers[1], ('flower bank overwritten', act, hex(low))
			# Dry GHZ acts intentionally lend the surface bank to the wall.
			# check_ghz_boss executes the real water initializer for all acts;
			# enabling water requires relocating this borrowed allocation.
			borrowed_surface = (source == symbols['Nem_GHZ_BWall'] and
								symbols['ArtTile_Water_Surface'] * 32 <= low < high <=
								(symbols['ArtTile_Water_Surface'] + 16) * 32)
			assert low >= level_end or borrowed_surface, ('GHZ terrain overwritten', act, hex(low))
			assert all(high <= a or low >= b for _, a, b in loaded[:i]), (
				'GHZ art overlap', act, hex(low), hex(high))
			assert high <= symbols['ArtTile_Shield_2'] * 32 or (
				symbols['ArtTile_Explosion'] * 32 <= low < high <= symbols['vram_fg']) or (
				low == symbols['ArtTile_GHZ_Edge_Wall'] * 32 and high == 0xDFE0), (
					'fixed bank overwritten', act, hex(low), hex(high))
		# Check actual sprite tile references against resident banks, including
		# the complete Newtron and the wall cap borrowed from terrain.
		available = [(0, level_end)] + [(a, b) for _, a, b in loaded]
		mappings = [('Map_Obj36', 'ArtTile_Spikes'),
					('Map_obj41', 'ArtTile_Springs'),('Map_obj41a', 'ArtTile_Springs')]
		if act < 4:
			mappings += [('Map_Newtron', 'ArtTile_Newtron'),
						 ('Map_obj44', 'ArtTile_GHZ_Edge_Wall')]
		else:
			assert cues('PLCKosM_THZ4') == [(symbols['Kospm_Yadrin'], symbols['ArtTile_Yadrin']*32,
				symbols['ArtTile_Yadrin']*32+61*32)]
			assert [src for src, _, _ in cues('PLC_GHZ4_Main')] == [symbols[n] for n in ('Nem_Swing','Nem_GHZ_Ball','Nem_PlatformButton')]
			assert [src for src, _, _ in cues('PLC_GHZ4_Extra')] == [symbols[n] for n in ('Nem_Springs','Nem_HangingSurface')]
			mappings += [('Map_Yad','ArtTile_Yadrin'), ('Map_PullChain','ArtTile_HangingSurface'),
						 ('Map_HangingSurface','ArtTile_HangingSurface'),
						 ('Map_PlatformButton','ArtTile_PlatformButton')]
		for mapping, base in mappings:
			for row in frames(rom, symbols[mapping]):
				for _, size, tile, _ in row:
					low = ((symbols[base] + tile) & 0x7FF) * 32
					high = low + ((size >> 2) + 1) * ((size & 3) + 1) * 32
					assert any(a <= low < high <= b for a, b in available), (
						'unloaded mapping art', act, mapping, hex(low), hex(high))
		if act == 4:
			# The act's curated Debug entries must use art its own PLCs load.
			available += [(symbols['ArtTile_Ring']*32, symbols['ArtTile_HUD']*32),
				(symbols['ArtTile_Monitor_Icons']*32, symbols['ArtTile_Monitor_Free']*32)]
			# Monitor previews stream into these declared slots; the monitor
			# checker executes the actual atomic DPLCs and compares their pixels.
			assert struct.unpack_from('>h',rom,symbols['DebugList']+6)[0]+symbols['DebugList']==symbols['Debug_GHZ4']
			pos=symbols['Debug_GHZ4']
			count=struct.unpack_from('>H',rom,pos)[0]
			for i in range(count):
				obj,mapping,sub,frame,unused,gfx=struct.unpack_from('>IIHBBH',rom,pos+2+i*symbols['DebugEntry_size'])
				assert obj not in (symbols['Crabmeat'],symbols['Newtron'],symbols['Obj22'],symbols['Obj2B'])
				if obj == symbols['Wanderer']:
					assert sub == 2 and mapping == symbols['Map_Yad'] and gfx == symbols['ArtTile_Yadrin'] | 0x2000
				offset=struct.unpack_from('>h',rom,mapping+frame*2)[0]
				pieces=struct.unpack_from('>H',rom,mapping+offset)[0]
				for j in range(pieces):
					y,size,tile,x=struct.unpack_from('>bBHh',rom,mapping+offset+2+j*6)
					low=((gfx+tile)&0x7FF)*32
					high=low+((size>>2)+1)*((size&3)+1)*32
					assert any(a<=low<high<=b for a,b in available),('GHZ4 Debug art',i,hex(low),hex(high))
	# General-object slots coexist with the other live zone loads too. Boss
	# and capsule lists are intentionally excluded: they reuse these slots.
	shared = cues('PLC_Main2')
	act_lists = [name for name in symbols if re.fullmatch(r'PLC_\w+_(Main|Extra)', name)]
	assert len(act_lists) == symbols['LevelActCount'] * 2
	assert len({symbols[name] for name in act_lists}) == len(act_lists), 'Acts share physical PLC lists'
	for label in act_lists:
		count = len(cues(label))
		reserved = symbols['ActPLC_Main_Reserve'] if label.endswith('_Main') else 0
		assert count + reserved <= 16, ('Act request queue overflow', label, count, reserved)
		index = symbols['plcid_' + label[4:]]
		assert 0 <= index <= 255, ('PLC ID exceeds header byte', label, index)
		ptr = symbols['ArtLoadCues'] + index * 2
		assert symbols['ArtLoadCues'] + (struct.unpack_from('>h', rom, ptr)[0]&~symbols['PLCKos_IndexFlag']) == symbols[label], (
			'PLC ID resolves to another list', label, index)
	# Follow the live per-act module index and the mutually exclusive MMZ banks.
	module_index = symbols['KosMLoadCues']
	module_lists = [module_index + struct.unpack_from('>h', rom, module_index + act * 2)[0]
		for act in range(symbols['LevelActCount'])]
	supplements = ['PLCKosM_MMZ1_Saw', 'PLCKosM_MMZ1_SawGF',
		'PLCKosM_MMZ_Generator', 'PLCKosM_MMZ_GeneratorPast']
	for label in act_lists + module_lists + supplements:
		for source, low, high in cues(label):
			assert all(source == s or high <= a or low >= b for s, a, b in shared), (
				'common sprite bank overwritten', label, hex(low), hex(high))
	hpz = cues('PLC_HPZ1_Main') + cues('PLC_HPZ1_Extra') + cues('PLCKosM_CVZ1') + shared
	for i, (_, low, high) in enumerate(hpz):
		assert all(high <= a or low >= b for _, a, b in hpz[:i]), (
			'HPZ art overlap', hex(low), hex(high))
	for zone,name in ((3,'EHZ'),(5,'HTZ')):
		for act in range(1,5):
			header = symbols['LevelArtPointers']+(zone*4+act-1)*12
			source = struct.unpack_from('>I',rom,header)[0]&0xFFFFFF
			level_end = len(kosinski_plus_decode(rom[source:])[0])
			loaded = cues(f'PLC_{name}{act}_Main')+cues(f'PLC_{name}{act}_Extra')+cues(f'PLCKosM_{name}{act}')
			for i,(_,low,high) in enumerate(loaded):
				assert low>=level_end, ('Object PLC overlaps terrain',name,act,hex(low),hex(level_end))
				assert all(high<=a or low>=b for _,a,b in loaded[:i]), ('Act object banks overlap',name,act,hex(low),hex(high))
			base = symbols[f'ArtTile_{name}_Seesaw']
			assert (symbols['Nem_Seesaw'],base*32,(base+62)*32) in loaded
			for mapping in ('Map_obj5E','Map_obj5Eb'):
				for row in frames(rom,symbols[mapping]):
					for _,size,tile,_ in row:
						assert not tile&0xE000, ('Seesaw borrows a level palette',mapping)
						assert (tile&2047)+((size>>2)+1)*((size&3)+1)<=62
	# Retired LZ Ballhog fixtures do not reserve either of its art banks.
	assert not {src for src,_,_ in cues('PLCKosM_THZ1')}&{symbols['Kospm_BallhogV'],symbols['Kospm_BallhogH']}
	pos=symbols['ObjPos_GHZ1']
	while struct.unpack_from('>H',rom,pos)[0]!=0xFFFF:
		assert rom[pos+4]!=0x21,'temporary GHZ1 Ballhog placement'
		pos+=symbols['omSize']
	for act in range(1,5):
		assert not {src for src,_,_ in cues(f'PLCKosM_RRZ{act}')}&{symbols['Kospm_BallhogV'],symbols['Kospm_BallhogH']}
		pos=symbols[f'ObjPos_LZ{act}']
		while struct.unpack_from('>H',rom,pos)[0]!=0xFFFF:
			assert rom[pos+4]!=0x21,('temporary LZ Ballhog placement',act)
			pos+=symbols['omSize']
	print('GHZ/HPZ/common art and every EHZ/HTZ act bank pass, including full-height seesaw mappings and terrain exclusions.')


if __name__ == '__main__':
	main()
