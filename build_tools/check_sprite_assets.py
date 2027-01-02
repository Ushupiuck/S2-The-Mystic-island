#!/usr/bin/env python3
"""Check the sprite ABI and imported art against a built ASL ROM/listing.

Optional --skdisasm compares Tails pixels to the pinned S&K source art after
applying Mystic Island's palette-slot permutation. This tool does not edit assets.
"""
from argparse import ArgumentParser
from pathlib import Path
import re
import struct
import asm_listing

ROOT = Path(__file__).resolve().parents[1]
from sprite_palette import PLAYER_FROM_SK as TAILS_PALETTE_REMAP
from reorder_tails_assets import source_assets as reordered_tails_source, make_plc, FRAME_ORDER, tail_source_assets


def frames(data, base=0, count=None):
	if count is None:
		boundary, offset = len(data) - base, 0
		while offset < boundary:
			target = struct.unpack_from('>h', data, base + offset)[0]
			assert target > 0 and target % 2 == 0
			boundary = min(boundary, target)
			offset += 2
			assert offset <= boundary and offset <= 512
		count = offset // 2
	assert 0 < count <= 256
	result = []
	for frame in range(count):
		offset = struct.unpack_from('>h', data, base + frame * 2)[0]
		assert offset >= count * 2 or offset < 0
		start = base + offset
		pieces = struct.unpack_from('>H', data, start)[0]
		assert pieces <= 64
		row = [struct.unpack_from('>bBHh', data, start + 2 + i * 6)
			   for i in range(pieces)]
		assert all(size < 16 for _, size, _, _ in row)
		result.append(row)
	return result


def plc_span(rom, offset, module_sources):
	"""Decode the ROM PLC's Nemesis/KosM+ header or packed raw length."""
	source, dest = struct.unpack_from('>IH', rom, offset)
	tag, source = source >> 24, source & 0xFFFFFF
	if 0x40 <= tag < 0x80:
		length = ((((tag & 0x3F) << 5) | (dest & 31)) + 1) * 32
		dest &= 0xFFE0
	else:
		header = struct.unpack_from('>H', rom, source)[0]
		length = header if source in module_sources else (header & 0x7FFF) * 32
	assert length and length % 32 == 0 and dest % 32 == 0
	assert dest + length <= 0x10000 and source % 2 == 0
	return source, dest, dest + length


def main():
	from import_ehz2_pp_background import nemesis
	parser = ArgumentParser(description=__doc__)
	parser.add_argument('--skdisasm', type=Path)
	args = parser.parse_args()
	binaries = sorted((ROOT / 'mappings/sprite').glob('*.bin'))
	for path in binaries:
		frames(path.read_bytes())

	rom = (ROOT / 's2built.bin').read_bytes()
	symbols = asm_listing.symbols(ROOT / 'md-main.lst')
	module_sources = {value for name,value in symbols.items() if name.startswith("Kospm_")}
	# The VDP DMA source is a word address; an odd ROM pointer silently
	# uploads the preceding byte and shifts every pixel in the frame.
	for label in ('Art_Sonic', 'Art_Tails', 'Art_Tails_Extra', 'Art_Tails_Tails',
			'Art_SpindashDust', 'Art_WaterSplash', 'Art_AirCountdown',
			'Art_Points', 'Art_Shield', 'Art_Invincibility', 'Art_Ring',
			'Art_BigRing', 'Art_BigFlash', 'Art_SpecialStageSonic',
			'Art_SpecialStageTailsTail'):
		assert symbols[label] % 2 == 0, f'{label}: DMA source needs word alignment'
	if 'Player_Art_Buffer_Start' in symbols:
		for label, packed, source in (
				('Art_Shield', 'Nem_Shield_Dynamic', 'Shield.unc'),
				('Art_Invincibility', 'Nem_Invincibility', 'Invincibility.unc'),
				('Art_Ring', 'Nem_Ring', 'Ring.bin')):
			size = (ROOT / 'art/uncompressed' / source).stat().st_size
			assert symbols[label + '_End'] - symbols[label] == size, label
			assert (struct.unpack_from('>H', rom, symbols[packed])[0] & 0x7FFF) * 32 == size
			assert 0xFF0000 <= symbols[label] & 0xFFFFFF < symbols['Main_RAM_Start'] & 0xFFFFFF
		assert symbols['Player_Art_Buffer_End'] == symbols['BossFace_ArtReady']
		assert symbols['BossFace_ArtReady'] < symbols['BossFace_RAM_End'] == symbols['Render_Sprites_RAM_Start']
		assert symbols['Render_Sprites_RAM_End'] == symbols['f_twintailscheat']
		assert symbols['RingSoundToggle'] + 2 == symbols['HUD_Cue_TimeBonus']
		assert symbols['HUD_Cue_End'] == symbols['Free_RAM_Start']
		assert symbols['Free_RAM_Start'] <= symbols['Free_RAM_End'] == symbols['Main_RAM_Start']
	assert symbols['code'] == 0 and symbols['height_pixels'] == 6
	assert symbols['object_size'] == 0x50
	assert symbols['vram_hscroll'] == 0xF000
	assert symbols['ArtTile_Ring'] * 32 == 0xD720
	assert symbols['ArtTile_HUD'] == symbols['ArtTile_Sparkles'] + 4
	assert symbols['ArtTile_SS_Rings'] == symbols['ArtTile_SS_Emerald'] + 24
	assert symbols['ArtTile_SS_Sparkles'] == symbols['ArtTile_SS_Rings'] + 4

	# The $24 preview and runtime share a single four-tile frame at the origin.
	assert frames(rom, symbols['Map_BlueBalls'], symbols['Map_BlueBalls_frames']) == [[(-8, 5, 0, -8)]]
	assert struct.unpack_from('>H', rom, symbols['Nem_BlueBalls'])[0] & 0x7FFF == 4

	# The selected life monitor icon reuses the HUD, outside the monitor bank.
	monitor_frames = frames(rom, symbols['Map_MonitorHUD'], symbols['Map_Obj26_frames'])
	assert (monitor_frames[symbols['MonitorType_DoubleLife']+1][0][2] + symbols['ArtTile_Monitor']) & 0x7FF == symbols['ArtTile_Lives_Counter']

	# LZ and HPZ keep all frames resident through the boss transition. Decode
	# the actual PLCs, including the raw harpoon and the per-act KosM banks.
	count = struct.unpack_from('>H', rom, symbols['Nem_WaterBubbles'])[0] & 0x7FFF
	assert count == symbols['ArtTile_Bubbles_Count'] == 56
	assert symbols['ArtTile_Bubbles'] + count == symbols['ArtTile_Eggman']
	bubbles = (symbols['ArtTile_Bubbles'] * 32, symbols['ArtTile_Eggman'] * 32)

	def spans(label):
		base = symbols[label]
		for i in range(struct.unpack_from('>h', rom, base)[0] + 1):
			yield plc_span(rom, base + 2 + i * 6, module_sources)

	for zone, modules in (('LZ', 'RRZ'), ('HPZ', 'CVZ'), ('CPZ', 'AWZ')):
		for act in range(1, 5):
			if zone == 'CPZ' and act != 2:
				continue
			lists = (f'PLC_{zone}{act}_Main', f'PLC_{zone}{act}_Extra', f'PLCKosM_{modules}{act}')
			resident = sorted((lo, hi, src) for label in lists for src, lo, hi in spans(label))
			assert (*bubbles, symbols['Nem_WaterBubbles']) in resident, lists
			for left, right in zip(resident, resident[1:]):
				assert left[1] <= right[0], (lists, left, right)
	for label in ('PLCKosM_LZBoss', 'PLCKosM_CPZBoss', 'PLCKosM_Boss', 'PLCKosM_GHZBoss', 'PLCKosM_Capsule'):
		for _, lo, hi in spans(label):
			assert hi <= bubbles[0] or lo >= bubbles[1], (label, hex(lo), hex(hi))
	assert {src for src, _, _ in spans('PLCKosM_LZBoss')} == {
		symbols['Kospm_OldEggPod'], symbols['Kospm_Exhaust'], symbols['Kospm_Prison']}
	assert symbols['ArtTile_EggmanFace'] + symbols['BossFace_VRAMTiles'] <= symbols['ArtTile_HangingSurface']
	assert symbols['ArtTile_Sonic_Dust'] * 32 == 0xFC00
	assert symbols['ArtTile_Tails_Dust'] * 32 == 0xFE00
	# The two bubble tables share their frame data, but select separate banks
	# for the six-tile numbers. Supply their assembled frame count explicitly.
	for label,bank in [('Map_Bubbles','ArtTile_Sonic_Dust'),('Map_Bubbles2','ArtTile_Tails_Dust')]:
		bubble_frames=frames(rom,symbols[label],symbols['Map_Bubbles_frames'])
		assert len(bubble_frames)==23
		for index,row in enumerate(bubble_frames):
			for _,size,tile,_ in row:
				tile=(tile+symbols['ArtTile_Bubbles'])&0x7FF
				length=((size>>2)+1)*((size&3)+1)
				if 9<=index<19:
					assert tile==symbols[bank] and length==6
				else:
					assert symbols['ArtTile_Bubbles']<=tile and tile+length<=symbols['ArtTile_Eggman']
	for mapping,table,art,end,capacity in [('Map_Splash','DPLC_Splash','Art_WaterSplash','Art_WaterSplash_End',16)]:
		for index,row in enumerate(frames(rom,symbols[mapping],symbols[mapping+'_frames'])):
			pointer=symbols[table]+struct.unpack_from('>h',rom,symbols[table]+index*2)[0]
			runs=struct.unpack_from('>H',rom,pointer)[0];loaded=0
			for run in range(runs):
				packed=struct.unpack_from('>H',rom,pointer+2+run*2)[0]
				length=(packed>>12)+1;loaded+=length
				assert ((packed&0xFFF)+length)*32<=symbols[end]-symbols[art]
			assert loaded<=capacity
			assert all((tile&0x7FF)+((size>>2)+1)*((size&3)+1)<=loaded for _,size,tile,_ in row)
	assert symbols['Art_AirCountdown_End']-symbols['Art_AirCountdown']==10*6*32

	points_banks = [(symbols['ArtTile_Points'] * 32, (symbols['ArtTile_Points'] + 2) * 32),
					(symbols['ArtTile_Points_2'] * 32, (symbols['ArtTile_Points_2'] + 2) * 32)]
	assert points_banks == [(0xF780, 0xF7C0), (0xF7C0, 0xF800)]
	assert symbols['ArtTile_HUD_Numbers'] + 17 == symbols['ArtTile_HUD_End']
	assert symbols['ArtTile_HUD_End'] + 14 == symbols['ArtTile_PrimaryTailsTail']
	assert symbols['ArtTile_PrimaryTailsTail'] + 9 == symbols['vram_bg']//32
	# Each HUD cue selects one tile through a byte offset into the pointer table.
	def hud_table(name):
		return rom[symbols[name]:symbols[name+'_End']]
	glyphs = '0123456789ABCDEF:.'
	assert struct.unpack('>18I', hud_table('DPLC_HUD_Glyphs')) == tuple(
		symbols['Art_HUD'] + i*32 for i in range(len(glyphs)))
	def hud_cues(text):
		return bytes(0x80 if c == ' ' else glyphs.index(c)*4 for c in text)
	assert hud_table('DPLC_HUD_Base') == hud_cues('      00:00.00  0')
	for name, values in [('DPLC_HUD_Pairs', range(100)), ('DPLC_HUD_Frames', [n*100//60 for n in range(60)])]:
		assert hud_table(name) == hud_cues(''.join(f'{n:02}' for n in values)), name
	assert symbols['ArtTile_Hidden_Points']+28 == symbols['ArtTile_Signpost']
	assert symbols['ArtTile_Signpost'] + 26 == symbols['ArtTile_Giant_Ring']
	assert symbols['ArtTile_HUD_Debug_Numbers'] + 16 == symbols['ArtTile_HUD_Time']
	assert struct.unpack_from('>H', rom, symbols['Nem_HUD'])[0] & 0x7FFF == 10, 'HUD must load only its ten label letters'
	menu = (ROOT/'art/kosinski/level/Menu Font.unc').read_bytes()
	def glyph(c):
		offset = (ord(c)-32)*32
		return menu[offset:offset+32]
	digits = b''.join(map(glyph, '0123456789ABCDEF:.'))
	assert rom[symbols['Art_HUD']:symbols['Art_Text']] == digits
	assert (ROOT/'art/uncompressed/HUD Numbers.bin').read_bytes() == digits
	def gold(text):
		source = b''.join(map(glyph, text))
		return bytes.fromhex(source.hex().translate(str.maketrans('789','def')))
	assert nemesis(rom[symbols['Nem_HUD']:]) == gold('SCORTIMENG')
	assert (ROOT/'art/uncompressed/SS Results Labels.unc').read_bytes() == gold('BONU')
	for row in frames(rom, symbols['Map_obj21'], 8):
		for _, size, word, _ in row:
			tile = (symbols['ArtTile_HUD']+word) & 0x7FF
			if symbols['ArtTile_HUD'] <= tile < symbols['vram_bg'] // 32:
				assert tile+((size>>2)+1)*((size&3)+1) <= symbols['ArtTile_HUD_End'], 'HUD mapping enters reclaimed VRAM'
	assert 'Art_SSResultsRing' not in symbols
	assert points_banks[-1][1] == symbols['VRAM_Sprite_Attribute_Table']

	# One finish PLC and one destination in every act; startup never loads it.
	bonus_tiles = struct.unpack_from('>H', rom, symbols['Kospm_Bonus'])[0] // 32
	first = symbols['ArtTile_Hidden_Points']
	assert first == 0x47D and first+bonus_tiles == symbols['ArtTile_Signpost']
	assert symbols['ArtTile_Giant_Ring']+64 == symbols['ArtTile_Spring_Vertical']
	for plc in ('THZ1', 'THZ2', 'SMZ1'):
		list_start = symbols[f'PLCKosM_{plc}']
		count = struct.unpack_from('>h', rom, list_start)[0]+1
		entries = struct.iter_unpack('>IH', rom[list_start+2:list_start+2+count*6])
		assert all(source != symbols['Kospm_Bonus'] for source, _ in entries), plc
	base = symbols['PLCKosM_Signpost']
	assert struct.unpack_from('>h', rom, base)[0] == 0
	source, low, high = plc_span(rom, base+2, {symbols['Kospm_Bonus']})
	assert (source, low, high) == (symbols['Kospm_Bonus'], first*32, (first+bonus_tiles)*32)
	signpost_table = symbols['DPLC_Signpost']
	for frame in range(symbols['Map_Signpost_frames']):
		start = signpost_table + struct.unpack_from('>h', rom, signpost_table + frame * 2)[0]
		runs = struct.unpack_from('>H', rom, start)[0]
		loaded = sum((struct.unpack_from('>H', rom, start + 2 + run * 2)[0] >> 12) + 1
					 for run in range(runs))
		assert symbols['ArtTile_Signpost'] + loaded <= symbols['ArtTile_Giant_Ring']
	for row in frames(rom, symbols['Map_Obj7D'], symbols['Map_Obj7D_frames']):
		for _, size, tile, _ in row:
			assert (tile & 0x7FF) + ((size >> 2) + 1) * ((size & 3) + 1) <= bonus_tiles

	points_frames = frames(rom, symbols['Map_Points'])
	assert len(points_frames) == symbols['Points_HiddenFrame'] + 1
	for frame, row in enumerate(points_frames):
		table = symbols['DPLC_Points']
		start = table + struct.unpack_from('>h', rom, table + (frame + symbols['Points_FrameBias']) * 2)[0]
		count = struct.unpack_from('>H', rom, start)[0]
		loaded = 0
		for i in range(count):
			run = struct.unpack_from('>H', rom, start + 2 + i * 2)[0]
			length = (run >> 12) + 1
			assert ((run & 0xFFF) + length) * 32 <= symbols['Art_Points_End'] - symbols['Art_Points']
			loaded += length
		assert loaded <= 2, ('Points bank overflow', frame, loaded)
		for _, size, tile, _ in row:
			assert (tile & 0x7FF) + ((size >> 2) + 1) * ((size & 3) + 1) <= loaded

	assert symbols['ArtTile_Shield'] == symbols['ArtTile_Invincibility']
	assert symbols['ArtTile_Shield'] * 32 == 0xF380
	effect_banks = [(symbols['ArtTile_Shield'] * 32, symbols['VRAM_Sprite_Attribute_Table']),
					(symbols['ArtTile_Shield_2'] * 32, symbols['ArtTile_Shield_2_End'] * 32)]
	stars_size = symbols['Art_Invincibility_End'] - symbols['Art_Invincibility']
	assert effect_banks[0][0] + stars_size == points_banks[0][0]

	shield_frames = frames(rom, symbols['Map_obj38'])
	for frame, row in enumerate(shield_frames):
		table = symbols['DPLC_Shield']
		start = table + struct.unpack_from('>h', rom, table + (frame + symbols['PlayerEffects_ShieldFrameBias']) * 2)[0]
		count = struct.unpack_from('>H', rom, start)[0]
		loaded = 0
		for i in range(count):
			run = struct.unpack_from('>H', rom, start + 2 + i * 2)[0]
			length = (run >> 12) + 1
			assert ((run & 0xFFF) + length) * 32 <= symbols['Art_Shield_End'] - symbols['Art_Shield']
			loaded += length
		assert all(loaded * 32 <= high - low for low, high in effect_banks)
		for _, size, tile, _ in row:
			assert (tile & 0x7FF) + ((size >> 2) + 1) * ((size & 3) + 1) <= loaded

	# Level and boss PLCs must leave both effect banks intact. Game-over
	# lettering deliberately replaces the dead primary player's bank.
	act_lists = tuple(label for label in symbols
					  if re.fullmatch(r'PLC_[A-Z0-9]+[1-4]_(Main|Extra)', label))
	act_count = symbols['LevelActCount']
	assert act_count == symbols['LevelCount'] * symbols['ActsPerZone']
	assert len(act_lists) == act_count * 2
	base_ids = [rom[symbols['LevelArtPointers']+act*12+offset] for act in range(act_count) for offset in (0,4)]
	for table in ('LevelArtPointers', 'LevelArtPointersP', 'LevelArtPointersGF', 'LevelArtPointersBF'):
		assert symbols[table + '_End'] - symbols[table] == act_count * 12, table
		ids = [rom[symbols[table]+act*12+offset] for act in range(act_count) for offset in (0,4)]
		targets = [symbols['ArtLoadCues'] + (struct.unpack_from(
			'>h', rom, symbols['ArtLoadCues']+ident*2)[0]&~symbols['PLCKos_IndexFlag']) for ident in ids]
		assert len(set(ids)) == len(set(targets)) == act_count * 2, table
		expected_targets = {symbols[label] for label in act_lists}
		assert set(targets) == expected_targets, table
		assert ids == base_ids, table  # Era-dependent banks are queued separately.
	assert symbols['KosMLevelCues_End'] - symbols['KosMLoadCues'] == act_count * 2
	module_targets = [symbols['KosMLoadCues'] + struct.unpack_from(
		'>h', rom, symbols['KosMLoadCues']+act*2)[0] for act in range(act_count)]
	assert len(set(module_targets)) == act_count
	animal_lists = tuple('PLC_' + zone + 'Animals' for zone in ('GHZ', 'LZ', 'CPZ', 'EHZ', 'HPZ', 'HTZ', 'MMZ'))
	for label in act_lists + ('PLC_Main', 'PLC_Main2', 'PLC_Explode', 'PLC_Boss', 'PLCKosM_LZBoss', 'PLCKosM_CPZBoss', 'PLC_Capsule') + animal_lists:
		base = symbols[label]
		count = struct.unpack_from('>h', rom, base)[0] + 1
		assert 0 <= count <= 16, (label, count)
		if label.endswith('_Main'):
			assert count + symbols['ActPLC_Main_Reserve'] <= 16, (label, count)
		for i in range(count):
			source, low, high = plc_span(rom, base + 2 + i * 6, module_sources)
			assert all(high <= a or low >= b for a, b in effect_banks + points_banks), (label, hex(low), hex(high))
	variants = ('PLCKosM_MMZ1_Saw', 'PLCKosM_MMZ1_SawGF',
		'PLCKosM_MMZ_Generator', 'PLCKosM_MMZ_GeneratorPast')
	for base in module_targets + [symbols[label] for label in variants]:
		count = struct.unpack_from('>h', rom, base)[0] + 1
		assert 0 <= count <= 16, hex(base)
		for i in range(count):
			source, low = struct.unpack_from('>IH', rom, base + 2 + i * 6)
			high = low + struct.unpack_from('>H', rom, source)[0]
			assert all(high <= a or low >= b for a, b in effect_banks + points_banks), (hex(base), hex(low), hex(high))

	# The complete level explosion/animal group ends at Plane A. Read the
	# actual art headers so a future larger asset cannot spill into its neighbor.
	group_limits = {
		symbols['ArtTile_Explosion'] * 32: symbols['ArtTile_Animal_1'] * 32,
		symbols['ArtTile_Animal_1'] * 32: symbols['ArtTile_Animal_2'] * 32,
		symbols['ArtTile_Animal_2'] * 32: symbols['vram_fg'],
	}
	assert sorted(group_limits) == [0xB040, 0xBC00, 0xBE40]
	for label in ('PLC_Explode',) + animal_lists:
		base = symbols[label]
		count = struct.unpack_from('>H', rom, base)[0] + 1
		for i in range(count):
			source, low = struct.unpack_from('>IH', rom, base + 2 + i * 6)
			header = struct.unpack_from('>H', rom, source)[0]
			high = low + (header if source in module_sources else (header & 0x7FFF) * 32)
			assert low in group_limits and high <= group_limits[low], (label, hex(low), hex(high))
	explosion_tiles = struct.unpack_from('>H', rom, symbols['Kospm_Explosion'])[0] // 32
	for label in ('Map_Explosion', 'Map_FExplosion'):
		for frame, row in enumerate(frames(rom, symbols[label])):
			for _, size, tile, _ in row:
				assert (tile & 0x7FF) + ((size >> 2) + 1) * ((size & 3) + 1) <= explosion_tiles, (label, frame)

	imported_frames = 0
	for mapping, dplc, regular, extra, capacity in (
		('Map_Tails', 'TailsDynPLC', "Tails' art.bin", 'Tails extra.bin', symbols['ArtTile_Ring'] - symbols['ArtTile_Tails']),
		('Map_Tails_Tail', 'TailsTailsDynPLC', 'Tails tails.bin', None, symbols['ArtTile_Ring'] - symbols['ArtTile_TailsTails']),
	):
		table = symbols[dplc]
		for frame, pieces in enumerate(frames(rom, symbols[mapping])):
			start = table + struct.unpack_from('>h', rom, table + frame * 2)[0]
			count = struct.unpack_from('>H', rom, start)[0]
			art = extra if extra and frame >= symbols['Tails_ExtraFirstFrame'] else regular
			art_length = (ROOT / 'art/uncompressed' / art).stat().st_size
			loaded = 0
			for i in range(count):
				run = struct.unpack_from('>H', rom, start + 2 + i * 2)[0]
				tiles = (run >> 12) + 1
				assert ((run & 0xFFF) + tiles) * 32 <= art_length, (art, frame, run)
				loaded += tiles
			assert loaded <= capacity, (mapping, frame, loaded)
			for _, size, tile, _ in pieces:
				assert (tile & 0x7FF) + ((size >> 2) + 1) * ((size & 3) + 1) <= loaded
			imported_frames += 1

	# Frame 1 is the first physical pose in the reordered full-size body bank.
	assert not frames(rom, symbols['Map_Tails'])[0]
	assert frames(rom, symbols['Map_Tails'])[1]
	assert len(frames(rom, symbols['Map_Tails'])) == len(FRAME_ORDER) == 249
	assert symbols['Tails_ExtraFirstFrame'] == 0xCF
	# Both live slide cues remain intact; the discarded aliases used these
	# same source tiles. The complete source banks are deliberately retained.
	for frame, cue in ((0x48, 0xF3FB), (0x49, 0xF40B)):
		address = symbols['TailsDynPLC']
		start = address + struct.unpack_from('>H', rom, address+2*frame)[0]
		assert struct.unpack_from('>HH', rom, start) == (1, cue)
	standing_cue = symbols['TailsDynPLC'] + struct.unpack_from('>H', rom, symbols['TailsDynPLC']+2)[0]
	assert struct.unpack_from('>HH', rom, standing_cue) == (1, 0xB000)
	assert symbols['TailsFrame_RollFirst'] == 0x3D
	assert symbols['TailsFrame_RollEnd'] == 0x40

	# The carry animation activates existing Sonic poses. Validate their art
	# ranges and destination bank too, rather than merely checking frame IDs.
	carry_script = rom[symbols['AniRaw_Tails_Carry']:symbols['AniRaw_Tails_Carry'] + 256]
	assert 0xFF in carry_script, 'Unterminated carry animation'
	carry_frames = set(carry_script[:carry_script.index(0xFF)])
	sonic = frames(rom, symbols['Map_Sonic'])
	table = symbols['SonicDynPLC']
	art_length = (ROOT / "art/uncompressed/Sonic's art.unc").stat().st_size
	for frame in carry_frames:
		assert frame < len(sonic)
		start = table + struct.unpack_from('>h', rom, table + frame * 2)[0]
		count = struct.unpack_from('>H', rom, start)[0]
		loaded = 0
		for i in range(count):
			run = struct.unpack_from('>H', rom, start + 2 + i * 2)[0]
			tiles = (run >> 12) + 1
			assert ((run & 0xFFF) + tiles) * 32 <= art_length, (frame, run)
			loaded += tiles
		assert loaded <= 32, ('Sonic carry bank overflow', frame, loaded)
		for _, size, tile, _ in sonic[frame]:
			assert (tile & 0x7FF) + ((size >> 2) + 1) * ((size & 3) + 1) <= loaded

	if args.skdisasm:
		source = args.skdisasm / 'General/Sprites/Tails/Art'
		banks, cues = reordered_tails_source(args.skdisasm)
		assert (ROOT/'mappings/spriteDPLC/Tails.asm').read_text() == make_plc(cues, FRAME_ORDER)
		for name, expected in zip(("Tails' art.bin", 'Tails extra.bin'), banks):
			assert expected == (ROOT / 'art/uncompressed' / name).read_bytes(), name
		tail_art, tail_table = tail_source_assets(args.skdisasm)
		assert tail_art == (ROOT/'art/uncompressed/Tails tails.bin').read_bytes()
		assert tail_table == (ROOT/'mappings/spriteDPLC/Tails tails.asm').read_text()
		for original,remapped in [('Dash Dust/Dash Dust.unc','Water splash.unc'),('Bubbles/Air Countdown.unc','Drowning countdown.unc')]:
			pixels=(args.skdisasm/'General/Sprites'/original).read_bytes()
			if remapped=='Water splash.unc':pixels=pixels[:98*32]
			expected=bytes(TAILS_PALETTE_REMAP[b>>4]<<4|TAILS_PALETTE_REMAP[b&15] for b in pixels)
			assert expected==(ROOT/'art/uncompressed'/remapped).read_bytes(),remapped

	print(f'{len(binaries)} ordinary binary mappings, {imported_frames} Tails frames '
		  f'and {len(carry_frames)} Sonic carry frames pass.')
	print(f'{len(shield_frames)} shield DPLC frames, the shared star bank and auxiliary shield bank pass, including level/boss PLC exclusions.')
	print(f'{len(points_frames) - 1} points values fit both two-tile banks; hidden-frame and HUD/plane/PLC boundaries pass.')
	print('Explosion/fiery and all seven animal PLC pairs fit the reordered $B040-$BFFF group.')
	print('Life-monitor icon, 56 resident bubble tiles and both streamed splash/countdown banks pass.')
	print('Contiguous finish banks end at vertical springs; ring/flash reuse the diagonal/support bank.')
	if args.skdisasm:
		print('Tails body and separate-tail banks match reordered S&K source pixels.')


if __name__ == '__main__':
	main()
