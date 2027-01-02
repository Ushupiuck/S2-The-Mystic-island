#!/usr/bin/env python3
"""Check MMZ2's source pixels/collision paths, real headers, parallax and VRAM.

Source comparisons retain every authored chunk. Core visits use ordinary level
entry, PLCs, callbacks and rendering with positioned players, not a full run.
"""
from pathlib import Path
import argparse
import ctypes as C
import json
import struct
from native_test_core import Native,UC_M68K_REG_A2,UC_M68K_REG_D4,UC_M68K_REG_D5,UC_M68K_REG_D7
from terrain_collision import read_bank,reflect
from sprite_palette import PLAYER_FROM_S1,remap_pixels
from import_metallic_madness import ENEMY_FROM_MMZ,animations
from import_ehz2_pp_background import nemesis
from check_metallic_madness import ERAS,animation_checks,moving_background
from convert_s1_ss_background import kosinski_plus_decode
from level_layout import load

ROOT=Path(__file__).resolve().parents[1]


def rows(era):
	if era==2:
		# R8-2C fills the first gradient backwards, then the second
		# forwards. The final DBF count in the second gradient is nine.
		first=[step for step in range(4,-1,-1) for _ in range(4)]
		second=[step for step,n in enumerate((1,1,1,1,2,2,10),5) for _ in range(n)]
		return first+[22]*14+second+[21]*12
	if era==1:
		# Original CD reverse-fill repetitions, then its forward-fill gradient.
		first=sum(([g]*(n+1) for g,n in reversed(list(enumerate((1,1,1,3,3,1,1,1,1,1,1,1))))),[])
		second=sum(([(12+g)]*(n+1) for g,n in enumerate((0,0,0,0,0,0,1,1))),[])
		return first+[20]*4+second+[22]*10+[21]*12
	first=sum(([g]*(n+1) for g,n in enumerate((1,1,1,0,0,0,0))),[])
	second=sum(([g]*(n+1) for g,n in reversed(list(enumerate((1,9,1,0,0,0,0))))),[])
	return [9]*6+first+[10]*18+second+[9]*12


def values(x,era):
	far,near,base=x//4,x//2,x*3//16
	if era==2:
		def gradient(a,b,count):
			step=(b-a)*32//count
			return [-(a+i*step//32) for i in range(count)]
		return gradient(base,x,5)+gradient(far,near,7)+[0]*9+[-near,-far]
	if era==1:
		step=((x-base)*64//12)*1024
		first=[-((base*65536+i*step)//65536) for i in range(12)]
		step=((far-base)*64//8)*1024
		return first+[-((base*65536+i*step)//65536) for i in range(8)]+[-base,-near,-far]
	step=((near-far)*128//5)*512
	return [-((far*65536+i*step)//65536) for i in range(9)]+[-base,-near]


def native(a):
	n=Native(a.rom,a.listing);rom=a.rom.read_bytes();cases=0
	for era,(key,title,folder) in enumerate(ERAS):
		n.start();n.write('Current_ZoneAndAct',0xF01,2);n.write('Current_Timezone',era)
		n.act('GetLevelArtHeader');at=n.cpu.reg_read(UC_M68K_REG_A2)&0xffffff
		parts=struct.unpack_from('>3I',rom,at)
		assert [v&0xffffff for v in parts]==[n.s[p+key] for p in ('Kosp_MMZ2_','Map16_MMZ2_','Map128_MMZ2_')]
		terrain=kosinski_plus_decode(rom,parts[0]&0xFFFFFF)[0]
		assert terrain==(ROOT/f'art/kosinski/level/8x8 - MMZ2 {title}.unc').read_bytes(),(title,'terrain archive differs from editable art')
		assert len(terrain)<=n.s['ArtTile_MMZ_Atlas']*32,(title,'terrain overwrites sprite banks')
		assert parts[2]>>24==n.s['palid_MMZ2_'+key]
		assert parts[0]>>24==n.s['plcid_LVF2_Main']
		base=n.s['ArtLoadCues'];flag=n.s['PLCKos_IndexFlag']
		entry=struct.unpack_from('>H',rom,base+(parts[0]>>24)*2)[0]
		assert entry&flag;plc=base+(entry&~flag)
		assert struct.unpack_from('>h',rom,plc)[0]+1==6
		expected=[(n.s[label],(n.s['ArtTile_MMZ_Atlas']+offset)*32) for label,offset in (
			('Kospm_MMZ2_EmittersDoors',0),('Kospm_MMZ_CrusherFloor',38),('Kospm_MMZ2_BombCrushers',110),
			('Kospm_MMZ_MechaBu',270),('Kospm_MMZ2_DangoDoors',318),('Kospm_MMZ_TimePostHeads',432),
			('Kospm_MMZ_GeneratorPast' if era==1 else 'Kospm_MMZ_Generator',454))]
		# Exercise the actual title-card routine, not just the common list.
		queue=n.s['v_plc_buffer']&0xffffff
		n.cpu.mem_write(queue,bytes(16*6))
		n.act('LoadLevelPrimaryPLC')
		actual=[struct.unpack_from('>IH',n.cpu.mem_read(queue+i*6,6)) for i in range(8)]
		tag=1<<n.s['PLCKos_SourceBit']
		assert all(source&tag for source,_ in actual[:7])
		assert sorted((source&0xffffff,dest) for source,dest in actual[:7])==sorted(expected),(era,'primary PLC')
		assert actual[7]==(0,0)
		assert 7+n.s['ActPLC_Main_Reserve']<=16
		assert parts[1]>>24==n.s['plcid_LVF2_Extra']
		n.act('LoadCollisionIndexes');assert n.read('v_colladdr1',4)==n.s['Col_MMZ2_'+key]
		selectors=rows(era);assert len(selectors)==64
		for x in (0,1,15,16,127,128,1023,4095,5121,6000,7831):
			for y in (0,1,7,8,63,64,127,511,1023,1407,1808):
				n.write('Camera_X_pos',x,2);n.write('Camera_Y_pos',y,2);n.act('Deform_MMZ2')
				actual=struct.unpack('>448h',n.cpu.mem_read(n.s['v_hscrolltablebuffer']&0xffffff,224*4))
				v=values(x,era);expected=tuple(k for line in range(224) for k in (-x,v[selectors[(y//8+line)//8]]))
				assert actual==expected,(era,x,y,'MD hscroll')
				assert n.read('Camera_BG_Y_pos',2)==y//8
				cases+=1
		for label,val in (('MCD_TerrainBG_Sub',333),('MCD_TerrainBG2_Sub',888),('MCD_TerrainBG3_Sub',777)):
			n.sub.mem_write(n.s[label],struct.pack('>H',val))
		n.sub.mem_write(n.s['MCD_TerrainTimeZone_Sub'],bytes((era,)))
		for y in range(-16,769,8):
			n.sub.reg_write(UC_M68K_REG_D4,y&65535);n.sub_call('Plane_SourceMMZ2')
			idx=selectors[(y%512)//8]
			cams={20:333,21:888,22:777} if era in (1,2) else {9:333,10:888}
			expected=(cams[idx],0) if idx in cams else (0,1)
			assert (n.sub.reg_read(UC_M68K_REG_D5)&65535,n.sub.reg_read(UC_M68K_REG_D7)&65535)==expected
			cases+=1
	# Verify the reciprocal shortcut's complete authored camera domain against
	# the original unsigned DIVU quantization, including its far-right edge.
	for x in range(0x1E98):
		delta=x-x*3//16
		assert ((delta*0xAAAB)&0xFFFFE000)>>3==((delta*64)//12)<<10
	revolving_doors(n)
	revolving_turns(n)
	return dict(eras=4,header_parallax_cases=cases,reciprocal_domain=7832,max_initial_plcs=7+n.s['ActPLC_Main_Reserve'],door_axes=2,
		vertical_doors=vertical_doors(n))


def vertical_doors(n):
	"""Run both panels through the same controller with each resident art bank."""
	s = n.s
	slots = list(range(s['v_lvlobjspace'] & 0xFFFFFF, s['v_lvlobjend'] & 0xFFFFFF, s['object_size']))
	root = slots[5]
	actors = ('v_player', 'v_player2')
	def init(zone, subtype, flip):
		n.start()
		n.write('Current_Zone', zone)
		n.write('Camera_X_pos_coarse_back', 256, 2)
		for field, value, size in (('code', s['Obj30'], 4), ('obX', 600, 2), ('obY', 600, 2),
			('obSubtype', subtype, 2), ('obRender', 0x84 | flip, 1), ('obStatus', flip, 1)):
			n.put(root, field, value, size)
	def update():
		n.act('Obj30', root, regs={UC_M68K_REG_D7: 0x3579006F})
		assert n.cpu.reg_read(UC_M68K_REG_D7) == 0x3579006F
		return n.get(root, 'door_travel', 2)
	def place(actor, x, y, vx=0):
		for field, value, size in (('code', 1, 4), ('obRoutine', 2, 1), ('obRender', 0x84, 1),
			('obX', x, 2), ('obY', y, 2), ('obVelX', vx & 0xFFFF, 2), ('obInertia', vx & 0xFFFF, 2), ('obWidth', 9, 1),
			('obHeight', 19, 1), ('obStatus', 2, 1)):
			n.put(actor, field, value, size)

	banks = ((0, 0, 'Map_Obj30'), (8, 0, 'Map_SMZ_Door'),
		(15, 0x80, 'Map_MMZ_Door1'), (15, 0x81, 'Map_MMZ_Door2'), (15, 0x82, 'Map_MMZ_Door3'))
	for zone, subtype, mapping in banks:
		for flip in (0, 1):
			init(zone, subtype, flip)
			assert update() == 0
			child = 0xFF0000 | n.get(root, 'door_partner', 2)
			assert n.get(child, 'code') == s['ADoor_Upper']
			assert n.get(child, 'door_parent', 2) == root & 0xFFFF
			assert n.get(root, 'obMap', 4) == n.get(child, 'obMap', 4) == s[mapping]
			side = 1 if (subtype == 0x81) ^ bool(flip) else -1
			place(actors[0], 600 - side * 40, 600)
			assert update() == 0
			place(actors[0], 600 + side * 40, 649)
			assert update() == 0
			# A closed door still blocks approach from the wrong side.
			for actor, y in zip(actors, (568, 632)):
				place(actor, 600 - side * 12, y, side * 0x400)
			assert update() == 0
			assert all(n.get(actor, 'obX', 2) == 600 - side * 17 for actor in actors)
			assert all(n.get(actor, 'obVelX', 2) == 0 for actor in actors)

			# From the first opening step, neither sliding panel blocks a runner.
			place(actors[0], 600 + side * 12, 568, -side * 0x600)
			place(actors[1], 600 - side * 12, 632, side * 0x600)
			for gap in (2, 4, 6):
				assert update() == gap
				assert [n.get(actor, 'obX', 2) for actor in actors] == [600 + side * 12, 600 - side * 12]
				assert [n.get(actor, 'obVelX', 2) for actor in actors] == [(-side * 0x600) & 0xFFFF, (side * 0x600) & 0xFFFF]
				assert [n.get(actor, 'obInertia', 2) for actor in actors] == [(-side * 0x600) & 0xFFFF, (side * 0x600) & 0xFFFF]

			# The opening completes even if the first player leaves the sensor early.
			for actor in actors:
				place(actor, 400, 400)
			for gap in (*range(8, 33, 2), 33):
				assert update() == gap
				assert n.get(root, 'obY', 2) == 616 + gap
				assert n.get(child, 'obY', 2) == 584 - gap
				assert n.get(root, 'obFrame') == n.get(child, 'obFrame')
			place(actors[0], 600 - side * 22, 600)
			assert update() == 33
			place(actors[0], 400, 400)
			assert update() == 31 and update() == 29
			place(actors[1], 600 - side * 22, 600)
			assert update() == 31 and update() == 33
			place(actors[1], 400, 400)
			for gap in (*range(31, 0, -2), 0):
				assert update() == gap
			# Collision is restored after the last closing step.
			for actor, y in zip(actors, (568, 632)):
				place(actor, 600 - side * 12, y, side * 0x400)
			assert update() == 0
			assert all(n.get(actor, 'obVelX', 2) == 0 for actor in actors)
			n.write('Camera_X_pos_coarse_back', 1536, 2)
			update()
			assert not n.get(root, 'code') and not n.get(child, 'code')

	init(8, 0, 0)
	for a in slots:
		n.put(a, 'code', s['Obj30'])
	before = bytes(n.cpu.mem_read(root, s['object_size']))
	update()
	assert bytes(n.cpu.mem_read(root, s['object_size'])) == before
	n.put(slots[0], 'code', 0)
	update()
	assert n.get(root, 'door_partner', 2) == slots[0] & 0xFFFF
	n.put(root, 'code', 0)
	n.act('ADoor_Upper', slots[0])
	assert not n.get(slots[0], 'code')
	return dict(profiles=len(banks)*2, both_panels_non_solid_during_travel=True, closed_door_solid=True,
		both_players_open_and_hold=True, full_pool_retry=True, paired_unload=True)


def revolving_doors(n):
	"""Check both profiles, including two-path doors boarded facing either way."""
	from itertools import product
	from native_test_core import UC_M68K_REG_A1, UC_M68K_REG_D0, UC_M68K_REG_D1, UC_M68K_REG_D6
	s, root = n.s, n.s['v_lvlobjspace']
	n.start()
	n.put(root, 'obX', 512, 2)
	n.put(root, 'obY', 512, 2)
	for settings in range(256):
		for actor, bit in (('v_player', 7), ('v_player2', 6)):
			for incoming, positive in product((0x0C0D, 0x0E0F), (False, True)):
				path_bit, priority_bit = ((3, 5) if positive else (4, 6))
				expected_path = 0x0C0D+((settings >> path_bit) & 1)*0x202
				expected_gfx = 0x2345 | (((settings >> priority_bit) & 1) << 15)
				for metal in (False, True):
					n.put(root, 'obSubtype', settings | (s['PathSwitch_Door'] if metal else 0))
					n.put(root, 'switch_riders', 1 << bit)
					n.put(actor, 'obTopSolidBit', incoming, 2)
					n.put(actor, 'obGfx', 0xA345, 2)
					n.put(actor, 'obStatus', int(positive))
					n.put(actor, 'obY', 512+s['PathSwitch_DoorBaseY']+(16 if positive else -16), 2)
					entry = 'CollisionSwitcher_FinishTurn' if metal else 'CollisionSwitcher_ApplySide'
					n.act(entry, root, regs={UC_M68K_REG_A1:s[actor], UC_M68K_REG_D6:bit,
						UC_M68K_REG_D0:settings, UC_M68K_REG_D1:255 if positive else 0,
						UC_M68K_REG_D7:0x3579006F})
					path, gfx = expected_path, expected_gfx
					if metal and not settings & 4 and (settings & 0x18) in (8, 16):
						path = 0x0E0F if incoming == 0x0C0D else 0x0C0D
						right_path = 0x0E0F if settings & 8 else 0x0C0D
						high = settings & (0x20 if right_path == path else 0x40)
						gfx = 0xA345 if high else 0x2345
					assert n.get(actor, 'obTopSolidBit', 2) == path, (settings, actor, incoming, positive, metal)
					assert n.get(actor, 'obGfx', 2) == gfx, (settings, actor, incoming, positive, metal)
					assert n.cpu.reg_read(UC_M68K_REG_D7) == 0x3579006F


def revolving_turns(n):
	"""Board the actual half-turn with either actor, path, facing and body size."""
	from itertools import product
	s, root = n.s, n.s['v_lvlobjspace']
	from check_sprite_assets import frames as mapping_frames
	door_frames = mapping_frames(bytes(n.cpu.mem_read(0, 0x300000)),
		s['Map_MMZ_RevolveDoor'], 6)
	for pose in range(2):
		assert door_frames[3+pose] == [(y+offset, size, tile, x)
			for offset in (-88, 88) for y, size, tile, x in door_frames[pose]]
	assert door_frames[5] == door_frames[3] + [(y, size, tile, x+offset)
		for offset in (0, 20, -21) for y, size, tile, x in door_frames[2]]
	sine = struct.unpack('>320h', bytes(n.cpu.mem_read(s['Sine_Data'], 640)))
	def check_rails(rails, phase):
		for rail, start in zip(rails, (0xC0, 0x15, 0x6A)):
			angle = (start+phase) & 255
			x = 512 + (sine[angle+64]*24 >> 8)
			assert n.get(rail, 'obX', 2) == x, (angle, x, rail)
			assert n.get(rail, 'obY', 2) == 512
			assert n.get(rail, 'obPriority', 2) == (0x80 if angle >= 128 else 0x300)
	# Entering from the primary path shows the back. Returning shows the face.
	turns = {
		'Sonic': ((1, 0xF4, 0xF5, 0xF6, 1), (1, 0xF9, 0xF8, 0xF7, 1)),
		'Knuckles': ((1, 0xF9, 0xF8, 0xF7, 1), (1, 0xF1, 0xF2, 0xF3, 1)),
		'Tails': ((0x8E, 0x93, 0x94, 0x92, 0x8E), (0x8E, 0x90, 0x91, 0x90, 0x8E)),
		'MiniTails': ((1, 0xF7, 0xF7, 0xF6, 1), (1, 0xF8, 0xF5, 0xF4, 1)),
	}
	actors = ('v_player', 'v_player2')
	profiles = (('v_player', 'Sonic'), ('v_player2', 'Tails'), ('v_player', 'Knuckles'))
	for (actor, name), path, flip, mini, axis in product(profiles, range(2), range(2), range(2), (0, 4)):
		n.start()
		n.write('Camera_X_pos_coarse_back', 256, 2)
		for who in actors:
			n.put(who, 'obX', 450, 2)
			n.put(who, 'obY', 450, 2)
		n.put(root, 'code', s['CollisionSwitcher'])
		n.put(root, 'obX', 512, 2)
		n.put(root, 'obY', 512, 2)
		positive = bool(flip) and not axis
		settings = axis | ((1-path) << (3 if positive else 4)) | (path << (5 if positive else 6))
		n.put(root, 'obSubtype', s['PathSwitch_Door'] | settings)
		n.act('CollisionSwitcher', root)
		assert n.get(root, 'code') == s['CollisionSwitcher_Revolve']
		rails = [n.get(root, 'platgroup_members', 2), n.get(root+2, 'platgroup_members', 2),
			n.get(root+4, 'platgroup_members', 2)]
		rails = [rail | 0xFFFF0000 for rail in rails]
		assert len(set(rails)) == 3 and all(n.get(rail, 'code') == s['CollisionSwitcher_Rail'] for rail in rails)
		check_rails(rails, 0)
		companion = actor == 'v_player2'
		character = s['CharacterID_'+name]
		radius = 10 if mini else (15 if companion else 19)
		mapping = 'Map_'+('Mini' if mini else '')+name
		for field, value, size in (('character_id', character, 1), ('obX', 512, 2),
				('obY', 512+88-9-radius, 2), ('obStatus', 8|flip, 1), ('obRender', 4|flip, 1),
				('standonobject', (root-s['v_objspace'])//s['object_size'], 1),
				('obHeight', radius, 1), ('default_y_radius', radius, 1), ('obMap', s[mapping], 4),
				('obTopSolidBit', 0xC0D+path*0x202, 2)):
			n.put(actor, field, value, size)
		n.put(root, 'obStatus', 16 if companion else 8)
		profile = 'MiniTails' if mini and name == 'Tails' else name
		sequence = [frame for frame, duration in zip(turns[profile][path], (4, 8, 8, 8, 4))
			for _ in range(duration)]
		mirror_at = 20 if profile == 'Tails' and path else 28
		step = -4 if path ^ flip else 4
		for tick, frame in enumerate(sequence):
			n.act('CollisionSwitcher_Revolve', root)
			assert n.get(actor, 'obFrame') == frame, (profile, path, flip, tick)
			assert n.get(actor, 'obRender') & 1 == flip ^ (tick >= mirror_at)
			assert n.get(root, 'obFrame') == 3 + (tick//3 % 2)
			phase = ((tick+1)*step) & 255
			assert n.get(root, 'switch_phase') == phase
			check_rails(rails, phase)
			assert n.get(actor, 'obX', 2) == 512
			assert n.get(actor, 'obTopSolidBit', 2) == (0xC0D+path*0x202 if tick<31 else 0xE0F-path*0x202)
			assert n.get(actor, 'obControl') == (0x83 if tick<31 else 0)
		assert n.get(actor, 'obMap', 4) == s[mapping]
		assert n.get(actor, 'obStatus') & 1 == flip^1
		assert n.get(actor, 'obGfx', 2)>>15 == path
		for _ in range(8): n.act('CollisionSwitcher_Revolve', root)
		assert not n.get(root, 'switch_turn') and not n.get(actor, 'obControl')
		# Unloading during another turn releases the actor and all three rails.
		n.put(root, 'switch_inside', 0)
		n.act('CollisionSwitcher_Revolve', root)
		assert n.get(actor, 'obControl') == 0x83
		n.put(actor, 'obRoutine', 4)
		n.put(actor, 'obAnim', s['AniIDSonAni_Hurt'])
		n.act('CollisionSwitcher_RevolveUnload', root)
		assert n.get(actor, 'obAnim') == s['AniIDSonAni_Hurt']
		assert not n.get(actor, 'obControl') and not n.get(root, 'code')
		assert not any(n.get(rail, 'code') for rail in rails)

	# Hurt/support loss outside the shared interval still releases a held actor.
	for hurt in (False, True):
		n.start()
		n.write('Camera_X_pos_coarse_back', 256, 2)
		n.put(root, 'code', s['CollisionSwitcher'])
		n.put(root, 'obX', 512, 2)
		n.put(root, 'obY', 512, 2)
		n.put(root, 'obSubtype', s['PathSwitch_Door'] | 0xB0)
		n.act('CollisionSwitcher', root)
		for field, value, size in (('obX', 512, 2), ('obY', 572, 2),
			('obStatus', 8, 1), ('standonobject', (root-s['v_objspace'])//s['object_size'], 1),
			('obMap', s['Map_Sonic'], 4)):
			n.put('v_player', field, value, size)
		n.put(root, 'obStatus', 8)
		n.act('CollisionSwitcher_Revolve', root)
		assert n.get('v_player', 'obControl') == 0x83
		n.put('v_player', 'obY', 300, 2)
		n.put('v_player', 'obStatus', 2)
		if hurt:
			n.put('v_player', 'obRoutine', 4)
			n.put('v_player', 'obAnim', s['AniIDSonAni_Hurt'])
		n.act('CollisionSwitcher_Revolve', root)
		assert not n.get('v_player', 'obControl') and not n.get(root, 'switch_riders')
		assert n.get('v_player', 'obAnim') == s['AniIDSonAni_Hurt' if hurt else 'AniIDSonAni_Walk']

	# The physical assembly advances once with two riders and waits for DMA.
	n.start()
	n.write('Camera_X_pos_coarse_back', 256, 2)
	n.put(root, 'code', s['CollisionSwitcher'])
	n.put(root, 'obX', 512, 2)
	n.put(root, 'obY', 512, 2)
	n.put(root, 'obSubtype', s['PathSwitch_Door'] | 0x30)
	n.act('CollisionSwitcher', root)
	for i, actor in enumerate(actors):
		for field, value, size in (('obX', 512, 2), ('obY', 572, 2),
				('obStatus', 8|i, 1), ('character_id', i, 1),
				('standonobject', (root-s['v_objspace'])//s['object_size'], 1),
				('obMap', s['Map_Tails' if i else 'Map_Sonic'], 4),
				('obTopSolidBit', 0xC0D+i*0x202, 2)):
			n.put(actor, field, value, size)
	n.put(root, 'obStatus', 24)
	n.write('VDP_Command_Buffer_Slot', s['VDP_Command_Buffer_Slot'] & 0xFFFF, 2)
	n.act('CollisionSwitcher_Revolve', root)
	assert n.get(root, 'switch_turn') == 32 and n.get(root, 'switch_phase') == 0
	assert all(n.get(actor, 'obControl') == 0x83 for actor in actors)
	n.write('VDP_Command_Buffer_Slot', s['VDP_Command_Buffer'] & 0xFFFF, 2)
	for _ in range(32): n.act('CollisionSwitcher_Revolve', root)
	assert [n.get(actor, 'obTopSolidBit', 2) for actor in actors] == [0xE0F, 0xC0D]
	assert not n.get(root, 'switch_riders') and n.get(root, 'switch_phase') == 128
	# Both leave the center but stay on the base. The companion returns a
	# tick late and gets a full turn after the leader, never a partial one.
	for actor in actors:
		n.put(actor, 'obX', 492, 2)
	n.act('CollisionSwitcher_Revolve', root)
	assert not n.get(root, 'switch_inside')
	n.write('VDP_Command_Buffer_Slot', s['VDP_Command_Buffer'] & 0xFFFF, 2)
	n.put('v_player', 'obX', 512, 2)
	for tick in range(64):
		if tick == 1:
			n.put('v_player2', 'obX', 512, 2)
		n.act('CollisionSwitcher_Revolve', root)
		assert n.get(root, 'switch_turn') == 31-tick%32, tick
		assert n.get('v_player', 'obControl') == (0x83 if tick < 31 else 0)
		assert n.get('v_player2', 'obControl') == (0x83 if 32 <= tick < 63 else 0)
	assert [n.get(actor, 'obTopSolidBit', 2) for actor in actors] == [0xC0D, 0xE0F]
	n.act('CollisionSwitcher_Revolve', root)
	assert not n.get(root, 'switch_turn')

	# Retry atomically when only two of the three rail slots are available.
	n.start()
	pool = list(range(s['v_lvlobjspace'], s['v_lvlobjend'], s['object_size']))
	for slot in pool: n.put(slot, 'code', s['ObjNull'])
	for slot in pool[-2:]: n.put(slot, 'code', 0)
	n.put(root, 'code', s['CollisionSwitcher'])
	n.put(root, 'obX', 512, 2)
	n.put(root, 'obY', 512, 2)
	n.put(root, 'obSubtype', s['PathSwitch_Door'] | 0x30)
	n.act('CollisionSwitcher', root)
	assert n.get(root, 'code') == s['CollisionSwitcher'] and not n.get(root, 'platgroup_count')
	assert all(not n.get(slot, 'code') for slot in pool[-2:])
	n.put(pool[-3], 'code', 0)
	n.act('CollisionSwitcher', root)
	assert n.get(root, 'code') == s['CollisionSwitcher_Revolve']
	# A recycled child belongs to the new object and must survive cleanup.
	foreign = n.get(root, 'platgroup_members', 2) | 0xFFFF0000
	n.put(foreign, 'code', s['ObjNull'])
	n.act('CollisionSwitcher_Revolve', root)
	assert not n.get(root, 'code') and n.get(foreign, 'code') == s['ObjNull']


def switcher_budget(a):
	from native_test_core import UC_HOOK_CODE
	results = {}
	for paired, budget in ((True, 40), (False, 37)):
		n = Native(a.rom, a.listing)
		s, root = n.s, n.s['v_lvlobjspace']
		n.start()
		n.write('Camera_X_pos', 384, 2)
		for field, value, size in (('code', s['CollisionSwitcher'], 4), ('obX', 512, 2),
			('obY', 512, 2), ('obSubtype', 0x48, 2)):
			n.put(root, field, value, size)
		for actor, x in (('v_player', 480), ('v_player2', 544)):
			n.put(actor, 'obX', x, 2)
			n.put(actor, 'obY', 512, 2)
		if not paired:
			n.put('v_player2', 'code', 0)
		n.act('CollisionSwitcher', root)
		trace = []
		hook = n.cpu.hook_add(UC_HOOK_CODE, lambda cpu, at, size, unused: trace.append(at))
		n.act('CollisionSwitcher_Line', root, regs={UC_M68K_REG_D7:0x3579006F})
		n.cpu.hook_del(hook)
		assert len(trace) <= budget, ('Plain switcher added steady-state work', paired, len(trace))
		assert n.cpu.reg_read(UC_M68K_REG_D7) == 0x3579006F
		results['paired' if paired else 'solo'] = len(trace)
	# An empty door still checks support and queues all three rails.
	n.start()
	for actor in ('v_player', 'v_player2'):
		n.put(actor, 'obX', 450, 2)
		n.put(actor, 'obY', 450, 2)
	n.write('Camera_X_pos_coarse_back', 256, 2)
	n.put(root, 'code', s['CollisionSwitcher'])
	n.put(root, 'obX', 512, 2)
	n.put(root, 'obY', 512, 2)
	n.put(root, 'obSubtype', s['PathSwitch_Door'] | 0x30)
	n.act('CollisionSwitcher', root)
	trace = []
	hook = n.cpu.hook_add(UC_HOOK_CODE, lambda cpu, at, size, unused: trace.append(at))
	n.act('CollisionSwitcher_Revolve', root, regs={UC_M68K_REG_D7:0x3579006F})
	n.cpu.hook_del(hook)
	assert n.get(root, 'code') == s['CollisionSwitcher_Revolve']
	assert n.cpu.reg_read(UC_M68K_REG_D7) == 0x3579006F
	assert s['CalcSine'] not in trace and len(trace) <= 150, len(trace)
	assert trace.count(s['DisplaySprite2']) == 3
	results['idle_door'] = len(trace)
	results['code_bytes'] = s['CollisionSwitcher_End']-s['CollisionSwitcher']
	assert results['code_bytes'] < 1654, 'Consolidation did not reduce the original handler'
	return results


def source_doors(a):
	"""CD places one bottom cap per assembly. The MMZ switcher is centered."""
	from object_layout import decode
	source = (a.source/'src/maps/r8/objects_2.bin').read_bytes()
	expected = []
	for x, y, oid, subtype, eras, variant in struct.iter_unpack('>HHBBBB', source):
		if x == 0xFFFF:
			break
		if oid & 0x7F == 0x3E:
			assert not subtype and not variant
			expected.append((x, y-88, 0x0A, eras & 0xE0, 0x8030))
	doors = [row for row in decode((ROOT/'level/objects/LV0F_2.bin').read_bytes())
		if row[2] == 0x0A and row[4] & 0x8000]
	assert len(expected) == 6 and sorted(doors) == sorted(expected)
	for mask in (0x40, 0x20, 0x80):
		visible = [(x, y) for x, y, _, eras, _ in doors if eras & mask]
		assert len(visible) == len(set(visible)) == 5
	return dict(records=len(doors), assemblies_per_era=5)


def scenery_native(args):
	"""Compare the CD placements, exercise both animal paths and gate the exit."""
	from collections import Counter
	from import_metallic_madness import placements, tunnel_paths
	from object_layout import decode
	generated, _ = placements(args.source, 2)
	generated.update(tunnel_paths(args.source))
	for path, data in generated.items():
		assert data == (ROOT/path).read_bytes(), ('Act 2 placement regeneration', path)
	rows = decode(generated['level/objects/LV0F_2.bin'])
	expected = []
	for x, y, oid, kind, eras, variant in struct.iter_unpack('>HHBBBB',
			(args.source/'src/maps/r8/objects_2.bin').read_bytes()):
		if x == 0xFFFF:
			break
		if oid & 0x7F == 0x32:
			assert eras == 0x80 and kind <= 1 and variant == 0
			expected.append((x, y, 0x0E, eras, kind+1))
		elif oid & 0x7F == 0x16:
			assert not kind and not variant
			expected.append((x, y, 0xC3, eras, 0))
	assert [r for r in rows if r[2] in (0x0E, 0xC3)] == expected
	assert Counter((r[2], r[4]) for r in expected) == {(0x0E, 1):4, (0x0E, 2):4, (0xC3, 0):1}

	n = Native(args.rom, args.listing)
	s = n.s
	obj = s['v_lvlobjspace'] & 0xFFFFFF

	def init(oid, subtype=0, era=2):
		n.start()
		n.write('Current_ZoneAndAct', 0xF01, 2)
		n.write('Current_Timezone', era)
		n.put(obj, 'layout_id', oid)
		n.put(obj, 'obSubtype', subtype)
		n.put(obj, 'obX', 320, 2)
		n.put(obj, 'obY', 160, 2)

	def step():
		n.act(n.get(obj, 'code'), obj, regs={UC_M68K_REG_D7: 0x13572468})
		assert n.cpu.reg_read(UC_M68K_REG_D7) == 0x13572468

	for era in range(4):
		for sub, state in ((1, 'MMZ_Dove'), (2, 'MMZ_Sheep')):
			init(0x0E, sub, era)
			step()
			assert n.get(obj, 'code') == (s[state] if era == 2 else 0)
			assert not n.get(obj+s['object_size'], 'code'), 'Scenery spawned points'

	# Setup, live title card and busy post-card queue each delay the opening pair.
	for field, value, size in (('v_gamemode', 0x80, 1), ('v_ttlcardname', s['TitleCards'], 4),
			('v_plc_buffer', s['Nem_Dove'], 4)):
		init(0x0E, 1)
		n.write(field, value, size)
		step()
		assert n.get(obj, 'code') == s['Flicky']
		n.write(field, 0, size)
		step()
		assert n.get(obj, 'code') == s['MMZ_Dove']

	# The first four draws use wing 0. Both extrema repeat as the bird turns.
	init(0x0E, 1)
	step()
	sine = struct.unpack('>256h', (ROOT/'misc/sinewave.bin').read_bytes()[:512])
	angles = list(range(1, 128)) + list(range(127, 0, -1))
	for tick, angle in enumerate(angles*2):
		step()
		assert n.get(obj, 'obX', 2) == 320 + (sine[angle+64] >> 1)
		assert n.get(obj, 'obY', 2) == 160 + (sine[angle] >> 1)
		assert n.get(obj, 'obFrame') == (tick//4 & 1)
		assert n.get(obj, 'obRender') & 1 == (((tick+1)//127) % 2 == 0)

	# Subtype zero is the normal release and must still create the score.
	for seed, bank, mapping, profile in ((2, 1, 2, 'Bear'), (1, 2, 1, 'Bird')):
		init(0x0E, 0, 0)
		n.write('v_random', seed, 4)
		step()
		assert n.get(obj, 'obGfx', 2) == s[f'ArtTile_Animal_{bank}']
		assert n.get(obj, 'obMap', 4) == s[f'Map_Animals{mapping}']
		assert n.get(obj, 'animal_type') == s[profile]
		assert n.get(obj, 'obFrame') == 2 and n.get(obj, 'obRoutine') == 2
		assert n.get(obj+s['object_size'], 'code') == s['Points']

	for dx, dy in ((-1, 0), (0, -129), (0, -128), (0, 127), (1, 128), (64, 0)):
		init(0xC3)
		n.write('Camera_X_pos', 160, 2)
		n.write('TimeWarp_Direction', 0xFFCF, 2)
		n.write('f_timecount', 1)
		n.put('v_player', 'obX', 320+dx, 2)
		n.put('v_player', 'obY', 160+dy, 2)
		step()
		trigger = dx >= 0 and -128 <= dy < 128
		assert n.read('TimeWarp_Direction', 2) == (0 if trigger else 0xFFCF)
		assert n.read('f_timecount') == 1
		for field in ('Camera_Min_X_pos', 'Camera_Min_X_pos_target'):
			assert n.read(field, 2) == (160 if trigger else 0)
		n.write('Camera_X_pos', 200, 2)
		step()
		assert n.read('Camera_Min_X_pos', 2) == (160 if trigger else 0)
	return dict(records=len(rows), animals=8, goal=1, flight_updates=len(angles)*2,
		badnik_profiles=2, exit_cases=6)


def scenery_game(args):
	"""Visit actual MMZ2 placements with the live CD loader and terrain."""
	from check_companion_followup import place
	from check_object_course import boot_level
	from genesis_test_core import Genesis
	from object_layout import decode
	g = Genesis(args.core, args.rom, args.listing, args.output/'scenery', args.pal,
		system_directory=args.system_directory)
	s = g.s
	initial = g.save()
	rows = decode((ROOT/'level/objects/LV0F_2.bin').read_bytes())
	animals = {g.placement_handle(i):r for i, r in enumerate(rows) if r[2] == 0x0E}
	goal_x, goal_y, _, _, _ = next(r for r in rows if r[2] == 0xC3)
	slots = range(s['v_lvlobjspace'] & 65535, s['v_lvlobjend'] & 65535, s['object_size'])

	def visit(x, y):
		for actor in ('v_player', 'v_player2'):
			place(g, actor, x, y)
			g.put(actor, 'obControl', 0x81)
		g.write('Camera_X_pos', max(0, x-152), 2)
		g.write('Camera_Y_pos', max(0, y-112), 2)
		g.write('Screen_redraw_flag', 1)
		g.run(32)
		assert not g.read('v_errortype')

	vram = g.read_vram

	def animal_sprites():
		# Follow the hardware SAT links. An allocated SST is not a draw.
		link = 0
		drawn = set()
		for _ in range(80):
			_, link, tile, _ = struct.unpack('>4H', vram(s['vram_sprites']+link*8, 8))
			tile &= 0x7FF
			if s['ArtTile_Animal_1'] <= tile < s['vram_fg']//32:
				drawn.add(1 if tile < s['ArtTile_Animal_2'] else 2)
			link &= 0x7F
			if not link:
				break
		return drawn

	first = s['ArtTile_Animal_1']*32
	pair = b''.join(nemesis((ROOT/f'art/nemesis/Flicky/{name}.nem').read_bytes())
		for name in ('Sheep', 'Dove'))
	assert first == 0xBC00 and first+len(pair) == 0xC000

	def arrival(era, card):
		assert bool(g.get('v_ttlcardname', 'code')) == card
		assert vram(first, len(pair)) != pair, 'Animal art bypassed the post-card load'
		ready = None
		cues = []
		for tick in range(240):
			busy = g.get('v_ttlcardname', 'code')
			head = g.read('v_plc_buffer', 4) & 0xFFFFFF
			if head in (s['Nem_Sheep'], s['Nem_Dove']):
				assert not busy, 'Animal cues must follow the title card'
				if not cues or cues[-1] != head:
					cues.append(head)
			drawn = animal_sprites()
			if ready is None and vram(first, len(pair)) == pair:
				assert cues == [s['Nem_Sheep'], s['Nem_Dove']]
				ready = tick
			if drawn:
				assert era == 2 and ready is not None, (era, tick, drawn, 'early animal draw')
			if ready is not None and (era != 2 or drawn == {1, 2}):
				return dict(ready=ready, both_drawn=tick if drawn else None)
			g.run()
		raise AssertionError((era, card, 'animal load or drawing stalled'))

	report = []
	for era in range(4):
		g.restore(initial)
		g.buttons, g.buttons2 = set(), set()
		boot_level(g, zone=15, act=1, timezone=era, vram_clear=1, settle_frames=0)
		goal = (ROOT/'art/uncompressed/MMZ2 Goal.unc').read_bytes()
		assert vram(s['ArtTile_MMZ2_Goal']*32, len(goal)) == goal
		timing = arrival(era, True)
		if era == 0:
			present = g.save()
		seen = set()
		for x, y in ((160, 1130), (0x14DD, 0x8C), (0x1660, 0x284), (0x1B84, 0x1AC)):
			visit(x, y)
			live = {g.get(o, 'respawn_addr', 2):o for o in slots
				if g.get(o, 'code') in (s['MMZ_Dove'], s['MMZ_Sheep'])}
			if era != 2:
				assert not live
				continue
			assert len(live) == 2, (hex(x), live)
			frames = {h:set() for h in live}
			facings = {h:set() for h in live}
			for tick in range(280):
				g.run()
				for h, o in live.items():
					kind = animals[h][4]
					assert g.get(o, 'code') == s['MMZ_Dove' if kind == 1 else 'MMZ_Sheep']
					assert not g.get(o, 'obColType')
					frames[h].add(g.get(o, 'obFrame'))
					facings[h].add(g.get(o, 'obRender') & 1)
					if g.get(o, 'obRender') & 0x80:
						seen.add(h)
				if tick in (0, 64, 128):
					g.video.save(g.output/f'animals-{x:04X}-{tick}.png')
			assert all(v == {0, 1} for v in (*frames.values(), *facings.values()))
		assert seen == (set(animals) if era == 2 else set()), (era, seen)
		visit(goal_x-60, goal_y)
		marker = next(o for o in slots if g.get(o, 'code') == s['MMZ_Goal_Wait'])
		assert g.get(marker, 'obRender') & 0x80
		g.video.save(g.output/f'goal-{era}.png')
		# Approach from the flat floor with a time pole armed. Normal physics
		# and right input carry the player through the real trigger.
		place(g, 'v_player', goal_x-60, 0xE0-g.get('v_player', 'default_y_radius'), False)
		g.write('TimeWarp_Direction', 1)
		g.buttons = {7}
		for _ in range(120):
			g.run()
			if g.get(marker, 'code') == s['MMZ_Goal_Draw']:
				break
			assert g.read('TimeWarp_Direction') == 1
		else:
			raise AssertionError((era, 'missed goal marker', g.get('v_player', 'obX', 2)))
		lock = g.read('Camera_Min_X_pos', 2)
		assert goal_x-320 < lock < goal_x and g.read('Camera_Min_X_pos_target', 2) == lock
		assert not g.read('TimeWarp_Direction', 2) and g.read('f_timecount')
		g.run(12)
		assert g.read('Camera_Min_X_pos', 2) == lock and not g.read('v_errortype')
		report.append(dict(era=era, animals=len(seen), camera_lock=lock, **timing))

	# A cardless reload executes the constructor once before queuing the art.
	# Poison the previous pair so stale tiles cannot mask an early draw.
	g.restore(present)
	g.buttons, g.buttons2 = set(), set()
	for i in range(len(pair)):
		g.vram[first+i] = 0xA5
	g.put('v_player', 'obInertia', 0x800, 2)
	g.put('v_player', 'obStatus', 2)
	g.write('TimeWarp_Direction', 1)
	g.write('TimeWarp_GoodFuture', 1)
	g.write('TimeWarp_Frames', s['TimeWarp_CommitFrames']-1)
	for _ in range(1800):
		g.run()
		if (g.read('Current_Timezone') == 2 and not g.read('TimeWarp_Target')
				and g.read('v_gamemode', 2) == s['Level']):
			break
	else:
		raise AssertionError('Failed to travel to Good Future')
	report.append(dict(case='cardless Good Future', **arrival(2, False)))
	g.close()
	return report


def source_geometry(a):
	maps=a.source/'src/maps/r8';cd=read_bank(a.source/'src/maps',('collision_columns.bin','collision_rows.bin','collision_angles.bin'))
	bank=read_bank(ROOT/'collision')
	profiles=visuals=shared_ramps=0
	def profile_equal(p,q):
		return p[:2]==q[:2] and (not any(p[0]+p[1]) or (bool(p[2]&1) and bool(q[2]&1) if p[2]&1 else p[2]==q[2]))
	def flip_tile(data,f):
		pixels=[[((data[y*4+x//2]>>(4 if not x%2 else 0))&15) for x in range(8)] for y in range(8)]
		if f&1:pixels=[r[::-1] for r in pixels]
		if f&2:pixels=pixels[::-1]
		return bytes(r[x]<<4|r[x+1] for r in pixels for x in range(0,8,2))
	for era,(key,title,folder) in enumerate(ERAS):
		letter='abcd'[era];raw=(maps/f'foreground_2{letter}.bin').read_bytes();width=raw[0]+1
		original=(maps/f'chunks_2{letter}.bin').read_bytes();srcblocks=nemesis((maps/f'blocks_2{letter}.nem').read_bytes())
		srcindices=(maps/f'collision_2{letter}.bin').read_bytes();srcart=nemesis((maps/f'gfx_2{letter}.nem').read_bytes())
		chunks=(ROOT/f'mappings/128x128/MMZ2 {title}.unc').read_bytes();blocks=(ROOT/f'mappings/16x16/MMZ2 {title}.unc').read_bytes()
		indices=(ROOT/f'collision/{("present","past","good Future","bad future")[era]}/LV0F2.bin').read_bytes()
		fg,bg=load(ROOT/f'level/layout/{folder}LV0F_2.kosp');assert (len(fg[0]),len(fg))==(66,16)
		art=(ROOT/f'art/kosinski/level/8x8 - MMZ2 {title}.unc').read_bytes()
		cache={}
		def visual(words,f,source):
			cachekey=words,f,source
			if cachekey in cache:return cache[cachekey]
			out=[]
			for ty in range(2):
				for tx in range(2):
					w=words[((ty^bool(f&2))*2)+(tx^bool(f&1))];tile=w&2047;pal=w>>13&3
					if source:
						data=srcart[tile*32:(tile+1)*32]
						lookup=PLAYER_FROM_S1 if pal==0 else ENEMY_FROM_MMZ if pal==1 else tuple(range(16))
						data=remap_pixels(data,lookup)
					else:
						data=art[tile*32:(tile+1)*32]
					assert len(data)==32
					out.append((pal,w&0x8000,flip_tile(data,((w>>11)&3)^f)))
			cache[cachekey]=tuple(out);return tuple(out)
		# Every authored base chunk survives, including unplaced/alternate art.
		for c in range(len(original)//512):
			for by in range(16):
				for bx in range(16):
					sw=struct.unpack_from('>H',original,c*512+by*32+bx*2)[0]
					cid=1+c*4+(by//8)*2+bx//8
					dw=struct.unpack_from('>H',chunks,cid*128+(by&7)*16+(bx&7)*2)[0]
					sb=struct.unpack_from('>4H',srcblocks,(sw&2047)*8);db=struct.unpack_from('>4H',blocks,(dw&1023)*8)
					assert visual(sb,(sw>>11)&3,True)==visual(db,(dw>>10)&3,False),(era,c,by,bx,'terrain pixels')
					visuals+=1
		# Independently follow CD's flagged-chunk substitutions for each path.
		alternate={0x46:0x6A,0x48:0x6B,0x4A:0x6C,0x10:0x6D,0x63:0x6E,0x43:0x6F}
		for i,c in enumerate(raw[2:]):
			if not c:continue
			for by in range(16):
				for bx in range(16):
					cid=fg[(i//width)*2+by//8][(i%width)*2+bx//8]
					dw=struct.unpack_from('>H',chunks,cid*128+(by&7)*16+(bx&7)*2)[0]
					for path in (0,1):
						sc=alternate.get(c&127,c&127) if path and c&128 else c&127
						sw=struct.unpack_from('>H',original,(sc-1)*512+by*32+bx*2)[0]
						assert (sw>>13&3)==(dw>>(12+path*2)&3),(era,i,by,bx,path,'solidity')
						source = srcindices[sw&2047]
						dest = indices[(dw&1023)*2+path]
						p = reflect(cd[source], (sw>>11)&3)
						q = reflect(bank[dest], (dw>>10)&3)
						if (source, dest) == (0x6E, 0x69):
							assert p[:2] == q[:2] and abs((q[2]-p[2]+128)%256-128) == 8
							shared_ramps += 1
						else:
							assert profile_equal(p,q),(era,i,by,bx,path,'collision profile/angle')
						profiles+=1
	assert shared_ramps
	return dict(authored_block_pixels=visuals,path_profiles=profiles,original_chunks_preserved=True,
		shared_ramp_cells=shared_ramps,max_angle_difference=8)


def past_panel_frames(g, source):
	"""Check the original sequence on the visible panel at $0730,$0050."""
	from check_companion_followup import place
	from import_metallic_madness import table_values
	import re

	stage = source/'src/r8'
	pointers = table_values((stage/'stage_gfx_animate_2b.asm').read_text(), 'unk_20FBD8', 'l')
	files = dict(re.findall(r'^(\w+):\s*\n\s*incbin\s+"([^"]+)"', (stage/'data_2b.asm').read_text(), re.M))
	expected = [(source/files[label]).read_bytes()[:128] for label in pointers]
	assert len(set(expected)) == len(expected) == 6

	for actor in ('v_player', 'v_player2'):
		place(g, actor, 0x730, 132)
		g.put(actor, 'obControl', 0x81)
	g.write('Camera_X_pos', 0x690, 2)
	g.write('Camera_Y_pos', 0, 2)
	g.write('Screen_redraw_flag', 1)
	g.run(32)

	first = g.s['ArtTile_MMZ2_Past_Anim1']
	plane = g.s['vram_fg']+(0x50//8&31)*128+(0x730//8&63)*2
	word = (g.vram[plane^1]<<8) | g.vram[(plane+1)^1]
	assert first <= word & 0x7FF < first+4
	previous = None
	crops = {}
	for _ in range(90):
		raw = g.read_vram(first*32, 128)
		assert raw in expected, 'Past panel retained its numbered placeholder'
		frame = expected.index(raw)
		if previous is not None and frame != previous:
			assert frame == (previous+1)%6
		x = 0x730-g.read('Camera_X_pos', 2)
		y = 0x50-g.read('Camera_Y_pos', 2)
		assert 0 <= x <= 304 and 0 <= y <= 208
		crops[frame] = g.video.crop((x,y,x+16,y+16)).tobytes()
		previous = frame
		g.run()
	assert len(crops) == len(set(crops.values())) == 6
	g.video.save(g.output/'past-animated-panel.png')
	return len(crops)


def game(a):
	from genesis_test_core import Genesis
	from check_object_course import boot_level
	from check_companion_followup import place,spawn,isolate
	g=Genesis(a.core,a.rom,a.listing,a.output/'game',a.pal,system_directory=a.system_directory)
	initial=g.save();vsram=(C.c_uint8*128).in_dll(g.core,'vsram');result=[]
	def word(mem,at):return mem[at^1]*256+mem[(at+1)^1]
	for era,(key,title,folder) in enumerate(ERAS):
		g.restore(initial);boot_level(g,zone=15,act=1,timezone=era);isolate(g)
		assert not g.read('v_errortype') and g.read('Current_ZoneAndAct',2)==0xF01
		angles = (ROOT/'collision/Curve and resistance mapping.bin').read_bytes()
		assert bytes(g.read(0x420000+g.s['MCD_TerrainAngles_Sub']+i) for i in range(256)) == angles
		fg,bg=load(ROOT/f'level/layout/{folder}LV0F_2.kosp');chunks=(ROOT/f'mappings/128x128/MMZ2 {title}.unc').read_bytes();blocks=(ROOT/f'mappings/16x16/MMZ2 {title}.unc').read_bytes()
		def tile(plane,x,y):
			cid=(fg[y//128][x//128] if y//128<len(fg) and x//128<len(fg[0]) else 0) if not plane else bg[y//128%len(bg)][x//128%len(bg[0])]
			entry=struct.unpack_from('>H',chunks,cid*128+(y//16&7)*16+(x//16&7)*2)[0]
			bx=(x//8&1)^bool(entry&0x400);by=(y//8&1)^bool(entry&0x800)
			return struct.unpack_from('>H',blocks,(entry&1023)*8+(by*2+bx)*2)[0]^(0x800 if entry&0x400 else 0)^(0x1000 if entry&0x800 else 0)
		selectors=rows(era);samples=0
		fixed_limit=20 if era in (1,2) else 9
		motion=moving_background(g,2,era,bg,tile,selectors,lambda x:values(x,era),fixed_limit)
		for index,(x,y) in enumerate(((0,1068),(128,1408),(1800,0),(4800,448),(6000,896),(7831,1808))):
			for actor in ('v_player','v_player2'):
				place(g,actor,x+160,y+96);g.put(actor,'obControl',0x81)
			g.write('Camera_X_pos',x,2);g.write('Camera_Y_pos',y,2);g.write('Screen_redraw_flag',1);g.run(30)
			assert not g.read('v_errortype')
			for plane in (0,1):
				py=word(vsram,plane*2)&2047
				for sy in range(0,224,8):
					wy=py+sy;scroll=word(g.vram,g.s['vram_hscroll']+sy*4+plane*2);scroll=scroll-65536 if scroll&32768 else scroll
					fixed=plane and selectors[(wy//8)%64]<fixed_limit
					for sx in range(0,320,8):
						wx=(sx-scroll)&65535;actual=word(g.vram,(0xE000 if plane else 0xC000)+(wy//8&31)*128+(wx//8&63)*2)
						assert actual==tile(plane,wx%512 if fixed else wx,wy),(era,index,plane,sx,sy,'visible tilemap')
						samples+=1
			g.video.save(g.output/f'era{era}-pose{index}.png')
		row = dict(era=era,visible_tile_samples=samples,moving_frames=motion,
			terrain_tiles=(ROOT/f'art/kosinski/level/8x8 - MMZ2 {title}.unc').stat().st_size//32)
		if era == 1:
			row['animated_panel_frames'] = past_panel_frames(g, a.source)
		result.append(row)
	g.close();return result


def twin_allocation(a):
	from check_sprite_assets import frames
	from native_test_core import UC_M68K_REG_A0, UC_M68K_REG_SR

	n = Native(a.rom, a.listing)
	n.start()
	s = n.s
	slots = list(range(s['v_lvlobjspace'] & 0xFFFFFF, s['v_lvlobjend'] & 0xFFFFFF, s['object_size']))
	foot, mate, links = slots[-3:]
	for slot in slots:
		if slot != mate:
			n.put(slot, 'code', s['DisplaySprite'])
	n.put(foot, 'code', s['MMZ_TwinWalker'])
	n.put(foot, 'obX', 600, 2)
	n.put(foot, 'obY', 500, 2)
	n.write('Camera_X_pos_coarse_back', 384, 2)
	length = s['object_size']
	before = [bytes(n.cpu.mem_read(slot, length)) for slot in (foot, mate)]
	n.act('MMZ_TwinWalker', foot)
	assert [bytes(n.cpu.mem_read(slot, length)) for slot in (foot, mate)] == before
	n.put(links, 'code', 0)
	n.act('MMZ_TwinWalker', foot)
	assert n.get(foot, 'code') == s['MMZ_TwinWalker_Run']
	assert n.get(foot, 'twin_mate', 2) == mate & 0xFFFF and n.get(foot, 'twin_links', 2) == links & 0xFFFF
	assert n.get(mate, 'obX', 2) == 664 and n.get(links, 'mainspr_childsprites') == 6
	assert [n.get(links, f'sub{i}_x_pos', 2) for i in range(2, 8)] == list(range(656, 608, -8))
	assert n.get(links, 'obX', 2) == 608
	n.act('MMZ_TwinWalker_Run', foot, regs={UC_M68K_REG_D7: 0x13572468})
	assert n.cpu.reg_read(UC_M68K_REG_D7) == 0x13572468
	assert n.cpu.reg_read(UC_M68K_REG_A0) & 0xFFFFFF == foot

	raw = (ROOT/'art/uncompressed/MMZ2 Twin Walker.unc').read_bytes()
	rom = a.rom.read_bytes()
	assert len(raw) % 32 == 0
	cue, runs = twin_art_cue(raw)
	assert rom[s['DPLC_MMZ_TwinWalker']:s['DPLC_MMZ_TwinWalker']+len(cue)] == cue
	loaded_tiles = sum(size for _, size in runs) // 32
	assert s['ArtTile_MMZ2_TwinWalker'] + loaded_tiles <= s['ArtTile_Wheel']
	source = s['Art_TwinWalker']
	assert s['Art_TwinWalker_End'] - source == len(raw)
	assert 0 <= source < len(rom) and rom[source:source+len(raw)] == raw
	assert struct.unpack_from('>H', rom, s['Kospm_MMZ2_BombCrushers'])[0] == 121*32
	mapping = (ROOT/'mappings/sprite/MMZ TwinWalker.bin').read_bytes()
	assert all((word & 0x6000) == 0 and (word & 0x7FF) < loaded_tiles
		for row in frames(mapping) for _, _, word, _ in row)

	n.uploads.clear()
	n.write('TwinWalker_ArtFrame', 0xFF)
	queue_end = s['VDP_Command_Buffer_Slot'] & 0xFFFF
	n.write('VDP_Command_Buffer_Slot', queue_end-s['DMAEntry.len']*(2*len(runs)-1), 2)
	n.act('MMZ_TwinWalker_LoadArt', foot)
	assert n.cpu.reg_read(UC_M68K_REG_SR) & 1
	assert not n.uploads and n.read('TwinWalker_ArtFrame') == 0xFF
	n.write('VDP_Command_Buffer_Slot', s['VDP_Command_Buffer'] & 0xFFFF, 2)
	source, destination = s['Art_TwinWalker'] & 0xFFFFFFFF, s['ArtTile_MMZ2_TwinWalker']*32
	n.act('MMZ_TwinWalker_LoadArt', foot)
	assert not n.cpu.reg_read(UC_M68K_REG_SR) & 1
	expected = []
	for offset, size in runs:
		expected.append((source + offset, destination, size // 2))
		destination += size
	assert [(addr, dest & 0xFFFF, words & 0xFFFF) for addr, dest, words in n.uploads] == expected
	n.uploads.clear()
	n.act('MMZ_TwinWalker_LoadArt', mate)
	assert not n.uploads and n.read('TwinWalker_ArtFrame') == 0

	n.put(mate, 'code', s['DisplaySprite'])
	n.act('MMZ_TwinWalker_Run', foot)
	assert n.get(mate, 'code') == s['DisplaySprite']
	assert not n.get(foot, 'code') and not n.get(links, 'code')
	return dict(pool_retry=True, packed_links=7, recycled_slot_preserved=True,
		object_loop_preserved=True, packed_art_tiles=17, dma_queue_retry=True)


def spike_crusher_native(args):
	"""Verify the five groups' timing, placement and atomic allocation."""
	n = Native(args.rom, args.listing)
	n.start()
	s = n.s
	slots = list(range(s['v_lvlobjspace'] & 0xFFFFFF, s['v_lvlobjend'] & 0xFFFFFF, s['object_size']))
	root = slots[5]
	x, y = 600, 500
	n.write('Camera_X_pos_coarse_back', 384, 2)
	n.put(root, 'code', s['MMZ_SpikeCrusher'])
	n.put(root, 'obX', x, 2)
	n.put(root, 'obY', y, 2)
	for slot in slots:
		if slot != root and slot not in slots[-3:]:
			n.put(slot, 'code', s['DisplaySprite'])
	original = bytes(n.cpu.mem_read(root, s['object_size']))
	n.act('MMZ_SpikeCrusher', root)
	assert bytes(n.cpu.mem_read(root, s['object_size'])) == original
	for slot in slots:
		if slot != root:
			n.put(slot, 'code', 0)
	n.act('MMZ_SpikeCrusher', root)
	assert n.get(root, 'platgroup_count') == 4
	children = tuple(n.get(root+offset, 'platgroup_members', 2) | 0xFF0000 for offset in (0, 2, 4, 6))
	assert [n.get(part, 'obX', 2) for part in (root, *children)] == [x-52, x, x+52, x-52, x+52]
	assert [n.get(part, 'obColType') for part in children] == [0, 0, 0x9C, 0x9C]

	# Use Tails with Sonic far outside the activation band. Let the clock
	# run while the already-landed root is stationary.
	n.put(root, 'spikecrusher_landed', 0xFF)
	n.put('v_player', 'obX', x+256, 2)
	n.put('v_player2', 'obX', x, 2)
	n.put('v_player2', 'obY', y+256, 2)
	launches = {}
	for tick in range(1, 1082):
		n.act('MMZ_SpikeCrusher_Controller', root, regs={UC_M68K_REG_D7: 0x13572468})
		assert n.cpu.reg_read(UC_M68K_REG_D7) == 0x13572468
		for slot in slots:
			if n.get(slot, 'code') != s['MMZ_SpikeCrusher']:
				continue
			wave = n.get(slot, 'obSubtype')
			assert wave not in launches and n.get(slot, 'obX', 2) == x
			assert n.get(slot, 'obY', 2) == y-16*wave
			launches[wave] = tick
			n.act('MMZ_SpikeCrusher', slot)
			assert n.get(slot, 'spikecrusher_wave') == wave
			assert n.get(slot, 'spikecrusher_depth', 2) == wave*24
	assert launches == {1: 300, 2: 600, 3: 840, 4: 1080}, launches
	n.act('MMZ_SpikeCrusher_Touch', children[2])
	assert not n.get(children[2], 'code') and not n.get(root+4, 'platgroup_members', 2)
	n.act('PlatformGroup_Unload', root)
	n.act('MMZ_SpikeCrusher_Touch', children[3])
	assert all(not n.get(part, 'code') for part in (root, *children))
	# A different platform group reusing the end panel cannot keep its teeth.
	n.start()
	n.write('Camera_X_pos_coarse_back', 384, 2)
	n.put(root, 'code', s['MMZ_SpikeCrusher'])
	n.put(root, 'obX', x, 2)
	n.put(root, 'obY', y, 2)
	n.act('MMZ_SpikeCrusher', root)
	panel = n.get(root+2, 'platgroup_members', 2) | 0xFF0000
	teeth = n.get(root+6, 'platgroup_members', 2) | 0xFF0000
	n.put(panel, 'platgroup_owner', slots[-1], 2)
	n.act('MMZ_SpikeCrusher_Touch', teeth)
	assert not n.get(teeth, 'code') and not n.get(root+6, 'platgroup_members', 2)
	assert n.get(panel, 'code') == s['PlatformGroup_Run']
	return dict(launch_updates=list(launches.values()), atomic_group=True,
		landed_hitbox_removed=True, recycled_panel_detached=True)


def spike_crusher_game(g, era, output):
	from check_companion_followup import place, reset_cpu
	from check_rising_crushers import ACTORS, seek

	x, y = 0x1A80, 0x010C
	s = g.s
	seek(g, x, y)
	slots = range(s['v_lvlobjspace'] & 0xFFFF, s['v_lvlobjend'] & 0xFFFF, s['object_size'])
	root = next(slot for slot in slots if g.get(slot, 'platgroup_state', 4) == s['MMZ_SpikeCrusher_Controller']
		and (g.get(slot, 'platgroup_x', 2), g.get(slot, 'platgroup_y', 2)) == (x, y))
	panels = (root, *(g.get(root+offset, 'platgroup_members', 2) for offset in (0, 2)))
	touch = tuple(g.get(root+offset, 'platgroup_members', 2) for offset in (4, 6))
	scene = g.save()
	for actor, teeth in zip(ACTORS, touch):
		g.restore(scene)
		reset_cpu(g)
		g.buttons2 = {4}
		g.write('v_rings', 10, 2)
		place(g, actor, g.get(teeth, 'obX', 2), y+12+g.get(actor, 'default_y_radius')-5)
		g.put(actor, 'obControl', 1)
		g.put(actor, 'obRender', 0x84)
		for _ in range(10):
			g.run()
			if g.get(actor, 'obRoutine') == 4:
				break
		assert g.get(actor, 'obRoutine') == 4, (era, actor, 'crusher underside')
		g.restore(scene)
		reset_cpu(g)
		g.buttons2 = {4}
		place(g, actor, x, y+270)
		g.put(actor, 'obControl', 1)
		g.put(actor, 'obRender', 0x84)
		for _ in range(12):
			g.run()
			if all(g.get(panel, 'obY', 4) > y << 16 for panel in panels):
				break
		assert g.get(root, 'obRoutine') == 2 and all(g.get(panel, 'obY', 4) > y << 16 for panel in panels), (era, actor)
		g.video.save(output/f'spike-crusher-era{era}.png')
		for _ in range(440):
			g.run()
			if all(g.get(panel, 'spikecrusher_landed') for panel in panels):
				break
		assert all(g.get(panel, 'spikecrusher_landed') for panel in panels), (era, actor, 'terrain stops')
		assert not g.read('v_errortype')


def ride_twin_walker(g, era, output):
	from check_companion_followup import place
	from check_rising_crushers import ACTORS, seek

	x, y = 0x16B2, 0x0658
	s = g.s
	assert g.read('TwinWalker_ArtFrame') == 0xFF
	seek(g, x-80, y)
	check_twin_art_upload(g)
	slots = range(s['v_lvlobjspace'] & 0xFFFF, s['v_lvlobjend'] & 0xFFFF, s['object_size'])
	walker = next(slot for slot in slots if g.get(slot, 'code') == s['MMZ_TwinWalker_Run'])
	mate = g.get(walker, 'twin_mate', 2)
	assert g.get(walker, 'twin_steps') == 12 and g.get(mate, 'obX', 2) == x+64
	scene = g.save()
	for riders in (((ACTORS[0], walker),), ((ACTORS[1], walker),), tuple(zip(ACTORS, (walker, mate)))):
		g.restore(scene)
		g.buttons, g.buttons2 = set(), {4}
		for actor, foot in riders:
			radius = g.get(actor, 'default_y_radius')
			place(g, actor, g.get(foot, 'obX', 2), y-s['twin_foot_height']-radius-3)
			g.put(actor, 'obVelY', 0x300, 2)
		max_updates = len(riders)*(0x10000//s['twin_stride']) + 8
		for tick in range(max_updates):
			# Sample after both the sub-CPU floor result and the rider carry.
			for _ in range(12):
				g.run()
				if g.read('v_vbla_counter') == 1:
					break
			else:
				raise AssertionError('Twin Walker update did not complete')
			assert not g.read('v_errortype')
			if g.get(walker, 'twin_steps') == 12:
				continue
			for actor, foot in riders:
				case = era, tick, riders, actor
				assert g.get(actor, 'obRoutine') == 2 and g.get(actor, 'obStatus') & 8, case
				slot = ((foot-(s['v_objspace'] & 0xFFFF))//s['object_size'])
				assert g.get(actor, 'standonobject') == slot, case
				actor_foot = g.get(actor, 'obY', 2)+g.get(actor, 'obHeight')
				surface = g.get(foot, 'obY', 2)-s['twin_foot_height']
				assert actor_foot == surface, (case, actor_foot, surface)
			swinging = g.get(walker, 'obRoutine') == 4
			landed = 12-g.get(walker, 'twin_steps')-int(swinging)
			if landed >= len(riders):
				assert g.get(walker, 'twin_pivot') == landed & 1, (era, riders, landed)
				break
		else:
			raise AssertionError((era, riders, 'walker did not land'))
		if len(riders) == 2:
			g.video.save(output/f'twin-walker-era{era}.png')


def twin_art_cue(raw):
	cue = (ROOT/'mappings/spriteDPLC/MMZ TwinWalker.bin').read_bytes()
	offset, = struct.unpack_from('>H', cue)
	count, = struct.unpack_from('>H', cue, offset)
	assert count > 0
	runs = [((word & 0xFFF)*32, ((word >> 12)+1)*32)
		for word in struct.unpack_from(f'>{count}H', cue, offset+2)]
	assert all(start + size <= len(raw) for start, size in runs)
	return cue, runs


def check_twin_art_upload(g):
	raw = (ROOT/'art/uncompressed/MMZ2 Twin Walker.unc').read_bytes()
	_, runs = twin_art_cue(raw)
	raw = b''.join(raw[offset:offset+size] for offset, size in runs)
	base = g.s['ArtTile_MMZ2_TwinWalker']*32
	for _ in range(24):
		assert not g.read('v_errortype')
		uploaded = g.read_vram(base, len(raw))
		if g.read('TwinWalker_ArtFrame') == 0 and uploaded == raw:
			return
		g.run()
	raise AssertionError('Twin Walker art did not reach VRAM')


def mmz2_debug_entry(g, code):
	base = g.s['Debug_MMZ2']
	count = struct.unpack_from('>H', g.rom, base)[0]
	size = g.s['DebugEntry_size']
	index = next(i for i in range(count) if struct.unpack_from('>I', g.rom, base+2+i*size)[0] == code)
	return index, count


def twin_debug_preview(g):
	s = g.s
	assert g.read('TwinWalker_ArtFrame') == 0xFF
	g.write('Debug_mode_flag', 1)
	g.buttons = {0}
	g.run(2)
	g.buttons = set()
	g.run(3)
	assert g.read('Debug_placement_type') == s['DebugType_Placement']
	index, count = mmz2_debug_entry(g, s['MMZ_TwinWalker'])
	g.write('Debug_object', (index-1) % count)
	g.buttons = {1}
	g.run(2)
	g.buttons = set()
	check_twin_art_upload(g)
	assert g.read('Debug_object') == index
	assert g.get('v_player', 'obMap', 4) == s['Map_MMZ_TwinWalker']
	assert g.get('v_player', 'obFrame') == 2
	assert g.get('v_player', 'obGfx', 2) & 0x67FF == s['ArtTile_MMZ2_TwinWalker']


def switch_debug_placement(g):
	from check_companion_followup import place
	from check_debug_states import press_debug
	from check_object_course import objects
	from check_rising_crushers import seek
	x, y = 0x0710, 0x05DB  # Flat floor beside the authored switch at $0740.
	seek(g, x, y)
	place(g, 'v_player', x, y, False)
	g.write('Debug_mode_flag', 1)
	index, _ = mmz2_debug_entry(g, g.s['SMZ_Button'])
	g.write('Debug_object', index)
	press_debug(g, g.s['DebugType_Placement'])
	g.run(4)
	assert g.get('v_player', 'obMap', 4) == g.s['Map_PlatformButton']
	assert (g.get('v_player', 'obX', 2), g.get('v_player', 'obY', 2)) == (x, y)
	g.buttons = {8}  # C places the selected switch.
	g.run(2)
	g.buttons = set()
	g.run(3)
	switch = next(slot for slot in objects(g, 0xAF) if g.get(slot, 'obX', 2) == x)
	assert g.get(switch, 'obRoutine') == 2 and not g.get(switch, 'respawn_addr', 2)
	assert g.get(switch, 'obY', 2) == y, 'Placed switch moved off its Debug preview'


def transport_game(args):
	from check_companion_followup import place
	from check_object_course import boot_level
	from check_rising_crushers import ACTORS, seek
	from genesis_test_core import Genesis
	from object_layout import decode
	g = Genesis(args.core, args.rom, args.listing, args.output/'transport', args.pal,
		system_directory=args.system_directory)
	initial = g.save()
	s = g.s
	slots = range(s['v_lvlobjspace'] & 0xFFFF, s['v_lvlobjend'] & 0xFFFF, s['object_size'])
	placements = decode((ROOT/'level/objects/LV0F_2.bin').read_bytes())
	routes = (ROOT/'level/objects/MMZ2 Tunnel Paths.bin').read_bytes()[2:]
	report = []

	def visit(x, y, label):
		g.restore(level)
		g.buttons, g.buttons2 = set(), set()
		seek(g, x, max(y, 132))
		slot = next(slot for slot in slots if g.get(slot, 'code') == s[label]
			and g.get(slot, 'obX', 2) == x and g.get(slot, 'obY', 2) == y)
		return slot, g.save()

	def packet(actor, pipe):
		return pipe + s['objoff_30'] + ACTORS.index(actor)*s['smz_pipe_packet']

	def ride(pipe, actor, route, x, y, case):
		if route:
			entry = struct.unpack_from('>H', routes, route*2)[0]
			length = struct.unpack_from('>H', routes, entry)[0]
			waypoints = ((x, y), *struct.iter_unpack('>hh', routes[entry+2:entry+2+length]))
			exit_x, exit_y = waypoints[-1]
			ticks = sum(1+max(abs(bx-ax),abs(by-ay))//16
				for (ax,ay),(bx,by) in zip(waypoints,waypoints[1:]))
		else:
			ticks = 4
			assert g.read(packet(actor, pipe)) == 3, case
			exit_x, exit_y = x+(16 if actor == ACTORS[0] else -16), y
			g.buttons, g.buttons2 = ({7}, {0}) if actor == ACTORS[0] else (set(), {6})
		for _ in range(ticks*3+16):
			assert g.get(actor, 'obRoutine') == 2 and g.get(actor, 'obControl') == 0x81, case
			g.run()
			if not g.read(packet(actor, pipe)):
				break
		else:
			raise AssertionError(('no pipe exit', case))
		assert g.get(actor, 'obRoutine') == 2, case
		control = g.get(actor, 'obControl')
		current = g.get(actor, 'obX', 2), g.get(actor, 'obY', 2)
		if control:
			# A later slot can catch the rider on the same frame.
			next_pipe = next((slot for slot in slots if slot != pipe
				and g.get(slot, 'code') == s['SMZ_Teleport_Main'] and g.read(packet(actor, slot))), None)
			assert control == 0x81 and next_pipe, (case, control, current)
			assert current == (g.get(next_pipe, 'obX', 2), g.get(next_pipe, 'obY', 2)), case
			assert abs(current[0]-exit_x) <= 16 and abs(current[1]-(exit_y & 0x7FF)) <= 16, case
		else:
			assert current == (exit_x, exit_y & 0x7FF), (case, current)

	def enter(pipe, scene, actor, route, x, y, hurt):
		g.restore(scene)
		g.buttons, g.buttons2 = set(), {0}
		place(g, actor, x, y)
		if hurt:
			g.put(actor, 'obRoutine', 4)
			g.put(actor, 'obAnim', s['AniIDSonAni_Hurt'])
			g.put(actor, 'obVelX', 0x200, 2)
			g.put(actor, 'obVelY', -0x400, 2)
		case = title, hex(x), hex(y), actor, 'hurt' if hurt else 'normal'
		for _ in range(12):
			g.run()
			if g.read(packet(actor, pipe)):
				break
		else:
			raise AssertionError(('no pipe entry', case))
		if hurt:
			assert g.get(actor, 'flashtime') == s['Player_HurtFlashTime'], case
		ride(pipe, actor, route, x, y, case)

	def fly_to_pipe(x, y, pipe, scene, jump_off):
		sonic, tails = ACTORS
		case = title, 'jump off' if jump_off else 'carrier enters', hex(x), hex(y)
		g.restore(scene)
		g.buttons, g.buttons2 = set(), set()
		cover = next(slot for slot in slots if g.get(slot, 'code') == s['TubeCover_Update']
			and g.get(slot, 'obX', 2) == x and 0 < y-g.get(slot, 'obY', 2) < 32)
		g.write(s['f_switch']+(g.get(cover, 'obSubtype', 2)&15), 1)
		g.run(8)
		assert g.get(cover, 'obFrame') == s['TubeCover_Open'], case
		place(g, sonic, x, y-24)
		place(g, tails, x, y-60)
		g.put(tails, 'tails_flight_flag', 1)
		g.put(tails, 'tails_flight_energy', s['Tails_FlightBudget'])
		g.put(tails, 'obVelY', 0x100, 2)
		g.buttons, g.buttons2 = set(), {4}
		carried_into_range = carrier_entered = False
		for _ in range(64):
			g.run()
			if g.read('Flying_carrying_Sonic_flag'):
				in_range = -16 <= g.get(sonic, 'obY', 2)-y < 16
				carried_into_range |= in_range
				carrier_entered |= bool(g.read(packet(tails, pipe)))
				assert not g.read(packet(sonic, pipe)) and g.get(sonic, 'obControl') == 3, case
				if jump_off and in_range:
					g.buttons = {0}
			if g.read(packet(sonic, pipe)):
				break
		else:
			raise AssertionError(('no carry handoff', case))
		assert carried_into_range and carrier_entered != jump_off, case
		assert not g.read('Flying_carrying_Sonic_flag'), case
		g.buttons = set()
		route = g.get(pipe, 'obSubtype', 2) & 63
		ride(pipe, sonic, route, x, y, case)
		for _ in range(64):
			if not g.read(packet(tails, pipe)):
				break
			g.run()
		assert not g.read(packet(tails, pipe)) and g.get(tails, 'obControl') == 0, case

	for era, (_, title, _) in enumerate(ERAS):
		g.restore(initial)
		g.buttons, g.buttons2 = set(), set()
		boot_level(g, zone=15, act=1, timezone=era)
		level = g.save()
		mask = (0x40, 0x20, 0x80, 0x80)[era]
		doors = pipes = junctions = switches = 0
		for x, y, oid, presence, subtype in placements:
			if not presence & mask:
				continue
			if oid == 0x0A and subtype & 0x8000:
				door, scene = visit(x, y, 'CollisionSwitcher_Revolve')
				for actor in ACTORS:
					for mini in (False, True):
						for path, facing in ((0, 0), (0, 1), (1, 0), (1, 1)):
							g.restore(scene)
							g.buttons, g.buttons2 = set(), {4}
							camera_y = max(0, y-112)
							for limit in ('Camera_Y_pos', 'Camera_Min_Y_pos', 'Camera_Max_Y_pos', 'Camera_Max_Y_pos_target'):
								g.write(limit, camera_y, 2)
							g.write('Screen_redraw_flag', 1)
							if mini:
								g.put(actor, 'default_y_radius', 0xA05, 2)
								g.put(actor, 'obMap', s['Map_MiniSonic' if actor==ACTORS[0] else 'Map_MiniTails'], 4)
								g.write('Sonic_LastLoadedDPLC' if actor==ACTORS[0] else 'Tails_LastLoadedDPLC', 0xFF)
							place(g, actor, x-2, y+78-g.get(actor, 'default_y_radius'))
							g.put(actor, 'obVelY', 0x100, 2)
							g.put(actor, 'obStatus', 2|facing)
							g.put(actor, 'obTopSolidBit', 0xC0D+path*0x202, 2)
							for _ in range(16):
								g.run()
								if g.get(actor, 'obControl') == 0x83: break
							else: raise AssertionError((title, 'door entry', x, y, actor, path))
							assert g.get(actor, 'obTopSolidBit') == 0xC+2*path
							poses = set()
							for tick in range(90):
								poses.add(g.get(actor, 'obFrame'))
								g.run()
								if era==0 and doors==0 and path==facing==0 and tick in (5,13,21):
									g.video.save(args.output/'transport'/f'door-{actor}-mini{int(mini)}-{tick}.png')
								if not g.get(actor, 'obControl'): break
							else: raise AssertionError((title, 'door exit', x, y, actor, path))
							assert len(poses) >= 3 and g.get(actor, 'obTopSolidBit') == 0xE-2*path
							assert not g.get(door, 'switch_turn') and g.get(actor, 'obGfx', 2) >> 15 == path
				doors += 1
			elif oid == 0xAB:
				pipe, scene = visit(x, y, 'SMZ_Teleport_Main')
				route = subtype & 63
				for actor in ACTORS:
					for hurt in (False, True):
						enter(pipe, scene, actor, route, x, y, hurt)
				pipes += int(bool(route))
				junctions += int(not route)
			elif oid == 0xAF:
				switch, _ = visit(x, y, 'SMZ_Button')
				assert g.get(switch, 'obSubtype', 2) == subtype
				switches += 1
		x, y, _, _, subtype = next(row for row in placements if row[2] == 0x30 and row[4] & 0x100
			and row[3] & mask)
		cover, scene = visit(x, y, 'TubeCover_Update')
		assert g.get(cover, 'obFrame') == s['TubeCover_Closed']
		g.write(s['f_switch']+(subtype & 15), 1)
		g.run(8)
		assert g.get(cover, 'obFrame') == s['TubeCover_Open']
		g.restore(scene)
		place(g, ACTORS[0], x, y+32)
		g.put(ACTORS[0], 'obControl', 1)
		g.put(ACTORS[0], 'obVelY', 0xFC00, 2)
		g.run(8)
		assert g.get(cover, 'obFrame') == s['TubeCover_Open']
		assert not g.read('v_errortype')
		hatch = [x, y]
		x, y = 0x1880, 0x02D0
		pipe, scene = visit(x, y, 'SMZ_Teleport_Main')
		for jump_off in (True, False):
			fly_to_pipe(x, y, pipe, scene, jump_off)

		g.restore(level)
		g.buttons, g.buttons2 = set(), set()
		ride_twin_walker(g, era, args.output/'transport')
		g.restore(level)
		g.buttons, g.buttons2 = set(), set()
		spike_crusher_game(g, era, args.output/'transport')
		if era == 0:
			g.restore(level)
			g.buttons, g.buttons2 = set(), set()
			twin_debug_preview(g)
			g.restore(level)
			switch_debug_placement(g)
		g.restore(initial)
		g.buttons, g.buttons2 = set(), set()
		boot_level(g, player=s['PlayerMode_Tails'], zone=15, act=1, timezone=era)
		level = g.save()
		pipe, scene = visit(x, y, 'SMZ_Teleport_Main')
		assert g.get(ACTORS[0], 'character_id') == s['CharacterID_Tails']
		enter(pipe, scene, ACTORS[0], g.get(pipe, 'obSubtype', 2) & 63, x, y, True)
		assert not g.read('v_errortype')
		print(f'MMZ2 {title}: normal and hurt riders, solo Tails, carry handoffs, doors, covers and switches passed.', flush=True)
		report.append(dict(era=title, doors=doors, pipes=pipes, junctions=junctions, switches=switches,
			hatch=hatch, hurt_entries=(pipes+junctions)*2+1, carry_handoffs=2, twin_walker=True, spike_crusher=True))
	g.close()
	return report


def size_laser_native(args):
	from native_test_core import UC_M68K_REG_D0
	from level_layout import encode
	n = Native(args.rom, args.listing)
	s = n.s
	n.start()
	n.resident_terrain = True
	roof = 0x180
	layout = encode([[int(y == 2)]*8 for y in range(8)], [[0]])
	n.sub.mem_write(s['MCD_TerrainLayout_Sub'], layout)
	n.sub.mem_write(s['MCD_ChunkTable_SubStart']+128, (0xF001).to_bytes(2, 'big')*64)
	n.cpu.mem_write(0x3E0000, bytes([255])*(s['MCD_TerrainIndexCapacity']+1))
	n.write('v_colladdr1', 0x3E0000, 4)
	n.write('v_colladdr2', 0x3E0001, 4)
	dma = s['VDP_Command_Buffer'] & 0xFFFF
	full = s['VDP_Command_Buffer_Slot'] & 0xFFFF
	for actor, name in (('v_player', 'Sonic'), ('v_player', 'Knuckles'), ('v_player2', 'Tails')):
		tails = name == 'Tails'
		stand = s['tails_height' if tails else 'sonic_height']
		for field, value, size in (
				('character_id', s['CharacterID_'+name], 1), ('obMap', s['Map_'+name], 4),
				('obFrame', 1, 1), ('obHeight', stand, 1), ('default_y_radius', stand, 1),
				('obX', 600, 2), ('obY', roof+48-stand, 2)):
			n.put(actor, field, value, size)
		n.write('VDP_Command_Buffer_Slot', full, 2)
		n.act('Player_ChangeSize', actor, regs={UC_M68K_REG_D0: 1})
		assert n.get(actor, 'obHeight') == stand and n.get(actor, 'obMap', 4) == s['Map_'+name]
		n.write('VDP_Command_Buffer_Slot', dma, 2)
		n.act('Player_ChangeSize', actor, regs={UC_M68K_REG_D0: 1})
		assert n.get(actor, 'obHeight', 2) == 0x0A05 and n.get(actor, 'obMap', 4) == s['Map_Mini'+name]
		assert n.get(actor, 'obY', 2) + n.get(actor, 'obHeight') == roof+48
		n.act('Player_EnterRoll', actor)
		assert n.get(actor, 'obHeight', 2) == 0x0805
		assert n.get(actor, 'obY', 2) + n.get(actor, 'obHeight') == roof+48
		for path in range(2):
			n.put(actor,'obTopSolidBit',0xC0D+path*0x202,2)
			n.put(actor,'obY',roof+24-8,2)
			n.write('VDP_Command_Buffer_Slot', dma, 2)
			n.act('Player_ChangeSize', actor, regs={UC_M68K_REG_D0: 0})
			assert n.get(actor, 'default_y_radius') == 10, (actor,path,'grew into the roof')
		n.put(actor,'obY',roof+48-8,2)
		n.act('Player_ChangeSize', actor, regs={UC_M68K_REG_D0: 0})
		assert n.get(actor, 'obHeight') == stand and n.get(actor, 'obY', 2)+stand == roof+48

	# Save a mixed-size pair through the actual checkpoint and time-warp writers.
	n.write('VDP_Command_Buffer_Slot', dma, 2)
	n.act('Player_ChangeSize', 'v_player2', regs={UC_M68K_REG_D0: 1})
	n.put(s['v_lvlobjspace'],'obSubtype',1)
	n.act('Lamppost_StoreInfo', s['v_lvlobjspace'])
	assert n.read('v_lamp_size_flags') == 2
	n.put('v_player2','default_y_radius',s['tails_height'])
	n.act('Player_RestoreSize','v_player2')
	assert n.get('v_player2','default_y_radius') == 10
	n.write('f_timecount',1)
	n.write('TimeWarp_Direction',1)
	n.write('TimeWarp_Frames',s['TimeWarp_CommitFrames']-1)
	n.put('v_player','obInertia',0x700,2)
	n.act('TimeWarp_Tick')
	assert n.read('TimeWarp_Target') == 4 and n.read('TimeWarp_SizeFlags') == 2
	n.put('v_player2', 'default_y_radius', s['tails_height'])
	n.put('v_player2', 'obMap', s['Map_Tails'], 4)
	n.act('Player_RestoreSize', 'v_player2')
	assert n.get('v_player2','default_y_radius') == 10 and n.get('v_player','default_y_radius') == 19
	return dict(queue_retry=True, two_player_sizes=True, roof_both_paths=True, checkpoint_and_warp=True)


def size_laser_game(args):
	from genesis_test_core import Genesis
	from check_companion_followup import place
	from check_object_course import boot_level
	from check_rising_crushers import hold, seek
	from object_layout import decode
	g = Genesis(args.core,args.rom,args.listing,args.output/'size-lasers',args.pal,
		system_directory=args.system_directory)
	s = g.s
	pool = range(s['v_lvlobjspace']&0xFFFF,s['v_lvlobjend']&0xFFFF,s['object_size'])
	layout = decode((ROOT/'level/objects/LV0F_2.bin').read_bytes())
	emitters = [(x,y,flags,kind) for x,y,oid,flags,kind in layout if oid == 0xBF]
	floors = {0x1830:0x2E0, 0x19A8:0x3E0, 0x19B8:0x0E0, 0x1B79:0x5C0, 0x1D48:0x500}
	initial = g.save()
	placed = 0
	for era, mask in enumerate((0x40,0x20,0x80,0x80)):
		g.restore(initial)
		boot_level(g,zone=15,act=1,timezone=era)
		level = g.save()
		for x,y,flags,kind in emitters:
			if not flags & mask:
				continue
			g.restore(level)
			seek(g,x,max(y,132))
			root = next(a for a in pool if g.get(a,'code') == s['MMZ_Laser'] and g.get(a,'obX',2) == x)
			assert g.get(root,'obSubtype',2) == kind and g.get(root,'obFrame') == kind+1
			states, impact, sparks = set(), set(), set()
			gap_seen = False
			for _ in range(90):
				g.run()
				travelling = []
				for a in pool:
					if g.get(a,'obX',2) != x:
						continue
					code = g.get(a,'code')
					tip = g.get(a,'obY',2)+4
					if code == s['MMZ_LaserSpark']:
						sparks.add(tip)
						assert g.get(a,'obPriority',2) > g.get(root,'obPriority',2)
					if code != s['MMZ_LaserPulse']:
						continue
					assert g.get(a,'obPriority',2) > g.get(root,'obPriority',2)
					state = g.get(a,'obRoutine')
					states.add(state)
					if state == 2:
						impact.add(g.get(a,'laser_impact_y',2)+4)
						assert tip <= floors[x]
					elif g.get(a,'obFrame') >= 5:
						travelling.append((tip-(g.get(a,'obAnim')+1)*16,tip))
				travelling.sort()
				for upper, lower in zip(travelling, travelling[1:]):
					# A new slot can get its first update on this frame or the next.
					assert lower[0]-upper[1] >= 4, (era,x,travelling)
					gap_seen = True
			assert states == {0,2}, (era,x,y,states)
			assert impact == sparks == {floors[x]}, (era,x,impact,sparks)
			if x == 0x19B8:
				assert gap_seen, (era,x,'no separated travelling pulses')
			placed += 1
	assert placed == 18 and len(emitters) == 5

	for player, actor in ((0,'v_player'),(0,'v_player2'),(2,'v_player'),(3,'v_player')):
		g.restore(initial)
		g.buttons, g.buttons2 = set(), set()
		boot_level(g,zone=15,act=1,player=player)
		other = 'v_player2' if actor == 'v_player' else 'v_player'
		height = g.get(actor,'default_y_radius')
		other_height = g.get(other,'default_y_radius')
		for x,y,shrink in ((0x1B79,0x587,True),(0x1830,0x288,False)):
			seek(g,x,y)
			stage = g.save()
			place(g,actor,x,(y&~15)+22)
			hold(g,actor)
			g.put(actor,'obStatusSecondary',2)
			g.put(actor,'invtime',600,2)
			g.write('v_rings',42,2)
			expected = 10 if shrink else height
			for _ in range(45):
				g.run()
				assert not g.read('v_errortype')
				if g.get(actor,'default_y_radius') == expected:
					break
			else:
				raise AssertionError((player,actor,x,y,'no transformation'))
			assert g.get(actor,'obRoutine') == 4 and g.read('v_rings',2) == 42
			assert g.get(other,'default_y_radius') == other_height
			bank_name = 'Tails' if player == 2 or actor == 'v_player2' else 'Sonic'
			name = 'Knuckles' if player == 3 else bank_name
			prefix = 'Mini' if shrink else ''
			assert g.get(actor,'obMap',4) == s['Map_'+prefix+name]
			if shrink:
				g.run(5)
				g.video.save(args.output/'size-lasers'/f'{player}-{actor}-mini.png')
				frame = g.read(bank_name+'_LastLoadedDPLC')
				address = s['Mini'+name+'DynPLC']
				cue = address + struct.unpack_from('>H',g.rom,address+frame*2)[0]
				count, run = struct.unpack_from('>HH',g.rom,cue)
				assert count == 1
				start = s['Art_Mini'+name]+(run&0xFFF)*32
				bank = s['ArtTile_'+bank_name]*32
				length = ((run>>12)+1)*32
				assert g.read_vram(bank, length) == g.rom[start:start+length]
				mini = g.save()
				# Approach the authored 24-pixel tunnel on its real terrain.
				for state, small in ((stage,False),(mini,True)):
					g.restore(state)
					place(g,actor,0x1BA8,0x57F-g.get(actor,'default_y_radius'),False)
					g.put(actor,'obVelX',0x300,2)
					g.put(actor,'obInertia',0x300,2)
					hold(g,actor,7)
					g.run(40)
					x = g.get(actor,'obX',2)
					assert (x >= 0x1C20 if small else x < 0x1BC0), (player,actor,small,x)
				# Charge inside the same low passage in either direction. Every
				# frame uses normal input and must retain the compact hitbox.
				for direction in (-1, 1):
					g.restore(mini)
					x = 0x1C08 if direction < 0 else 0x1BC8
					place(g,actor,x,0x57F-g.get(actor,'default_y_radius'),False)
					g.put(actor,'obAngle',0)
					g.put(actor,'obStatus',int(direction < 0))
					hold(g,actor,5)
					g.run(4)
					hold(g,actor,5,0)
					g.run(2)
					hold(g,actor,5)
					g.run(4)
					assert g.get(actor,'spindash_flag') == 1, (player,actor,direction,'no charge')
					hold(g,actor)
					for _ in range(10):
						g.run()
						assert not g.read('v_errortype') and g.get(actor,'obRoutine') == 2
						assert g.get(actor,'obHeight',2) == 0x0805
					assert (g.get(actor,'obX',2)-x)*direction > 48, (player,actor,direction,'stalled spindash')
					g.video.save(args.output/'size-lasers'/f'{player}-{actor}-spindash-{direction}.png')
				g.restore(mini)
	# Fly through each actual pulse. Stage a jump, then use a fresh button
	# edge for gliding. The second encounter keeps the first beam's mini form.
	g.restore(initial)
	hold(g,'v_player')
	boot_level(g,zone=15,act=1,player=3)
	for x,y,shrink in ((0x1B79,0x587,True),(0x1830,0x288,False)):
		seek(g,x,y)
		ready = g.save()
		for delay in range(0,32,4):
			g.restore(ready)
			hold(g,'v_player')
			g.run(delay)
			place(g,'v_player',x-34,(y&~15)+(36 if shrink else 52))
			for field,value,size in (('obStatus',6,1),('obAnim',2,1),('jumping',1,1),
					('obHeight',0x0E07 if shrink else 0x0805,2),('obVelY',0xFE00,2)):
				g.put('v_player',field,value,size)
			g.write('v_rings',42,2)
			hold(g,'v_player',0)
			gliding = False
			for _ in range(16):
				g.run()
				assert not g.read('v_errortype')
				if g.get('v_player','obRoutine') == 4:
					break
				gliding = g.get('v_player','knuckles_glide_flag') == s['Knuckles_Gliding']
			if gliding and g.get('v_player','obRoutine') == 4:
				break
		else:
			raise AssertionError(('glider missed beam',x))
		assert not g.get('v_player','knuckles_glide_flag') and g.read('v_rings',2) == 42
		assert g.get('v_player','obHeight',2) == (0x0A05 if shrink else 0x1309)
		assert g.get('v_player','obMap',4) == s['Map_MiniKnuckles' if shrink else 'Map_Knuckles']
		assert g.get('v_player','obVelY',2) == 0xFC00
		g.run(6)
		g.video.save(args.output/'size-lasers'/f'glide-beam-{x:X}.png')
	g.close()
	print('Size lasers: five authored emitters and all three characters passed.',flush=True)
	return dict(placements=placed,sonic=True,knuckles=True,glide_beams=2,solo_tails=True,companion_tails=True,mini_art=True,low_tunnel=True,two_way_mini_spindash=True)



def curtain_sprites(args):
	"""Measure covered sprites against Bigbom in the actual animated room."""
	import numpy as np
	from check_companion_followup import place, reset_cpu, spawn
	from check_object_course import boot_level
	from check_rising_crushers import ACTORS, seek
	from genesis_test_core import Genesis

	output = args.output/'curtain'
	g = Genesis(args.core, args.rom, args.listing, output, args.pal,
		system_directory=args.system_directory)
	boot_level(g, zone=15, act=1)
	seek(g, 0x09BF, 0xBD)
	s = g.s
	slots = range(s['v_lvlobjspace']&0xFFFF, s['v_lvlobjend']&0xFFFF, s['object_size'])
	bomb = next(a for a in slots if g.get(a, 'layout_id') == 0xAE
		and abs(g.get(a, 'obX', 2)-0x09BF) < 100)
	assert g.get(bomb, 'obMap', 4) == s['Map_Bigbom']
	x, y = (g.get(bomb, field, 2) for field in ('obX', 'obY'))
	# Keep the authored body in view while the real tile animation runs.
	g.put(bomb, 'code', s['Bomb_BigBurn'], 4)
	g.put(bomb, 'Bomb_timer', 512, 2)
	g.put(bomb, 'obColType', 0)
	room = g.save()

	def path(actor, covered):
		g.put(actor, 'obTopSolidBit', 0x0E0F if covered else 0x0C0D, 2)
		gfx = g.get(actor, 'obGfx', 2)&0x7FFF
		g.put(actor, 'obGfx', gfx if covered else gfx|0x8000, 2)

	def sprite_order(actor):
		# The SAT in RAM reflects this update, before the next VBlank upload.
		table = s['Sprite_Table']
		tiles = [g.read(table+8*i+4, 2)&0x7FF for i in range(g.read('v_spritecount'))]

		def first(obj):
			maps = g.get(obj, 'obMap', 4)
			frame = maps + struct.unpack_from('>H', g.rom, maps+2*g.get(obj, 'obFrame'))[0]
			pieces = struct.unpack_from('>H', g.rom, frame)[0]
			gfx = g.get(obj, 'obGfx', 2)
			own = {(gfx+struct.unpack_from('>H', g.rom, frame+4+6*i)[0])&0x7FF
				for i in range(pieces)}
			return next(i for i, tile in enumerate(tiles) if tile in own)

		return first(actor), first(bomb)

	rows = []
	for actor, other in (ACTORS, ACTORS[::-1]):
		g.restore(room)
		place(g, actor, x, y)
		place(g, other, x+72, y-60)
		for player in ACTORS:
			g.put(player, 'obControl', 0x81)
			g.put(player, 'obStatusSecondary', 0)
			path(player, player == actor)
		reset_cpu(g)
		g.write('Tails_CPU_idle_timer', 600, 2)
		g.run(3)
		stage = g.save()
		for delay in (0, 8, 16):
			g.restore(stage)
			g.run(delay)
			phase = g.save()
			frames, cameras = [], []
			for show_actor, show_bomb in ((False, False), (False, True), (True, True)):
				g.restore(phase)
				if not show_actor:
					g.put(actor, 'flashtime', 11)	# hide body and any separate rotor
				if not show_bomb:
					g.put(bomb, 'code', 0, 4)
				g.run(3)
				assert not g.read('v_errortype')
				frames.append(g.video.copy())
				cameras.append((g.read('Camera_X_pos_copy', 2), g.read('Camera_Y_pos_copy', 2)))
			assert len(set(cameras)) == 1, cameras
			background, bigbom, both = map(np.asarray, frames)
			bomb_pixels = np.any(background != bigbom, axis=2)
			changed = bomb_pixels & np.any(bigbom != both, axis=2)
			assert int(bomb_pixels.sum()) > 300, (actor, delay, 'Bigbom offscreen')
			assert not changed.any(), (actor, delay, int(changed.sum()), 'covered sprite masks Bigbom')
			rows.append(dict(actor=actor, phase=delay, bigbom_pixels=int(bomb_pixels.sum())))
			if not delay:
				frames[-1].save(output/f'{actor}-behind-bigbom.png')

		# A real line switch executes after the actor queued its body. Verify
		# both crossing frames already have the correct order in the SAT.
		g.restore(stage)
		path(actor, False)
		spawn(g, 'CollisionSwitcher', x+2, y, 0x48)
		g.run(3)
		player_entry, bomb_entry = sprite_order(actor)
		assert player_entry < bomb_entry
		for covered in (True, False):
			g.put(actor, 'obX', ((x+4) if covered else x)<<16, 4)
			for _ in range(4):
				g.run()
				if (g.get(actor, 'obTopSolidBit') == 14) == covered:
					break
			else:
				raise AssertionError((actor, 'line did not switch path', covered))
			player_entry, bomb_entry = sprite_order(actor)
			assert (player_entry > bomb_entry) == covered, (actor, covered, player_entry, bomb_entry)
	g.close()
	print('MMZ2 curtain: both actors preserve Bigbom through three animation samples and both crossings.', flush=True)
	return rows


def main():
	p=argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom',type=Path,default=ROOT/'s2built.bin');p.add_argument('--listing',type=Path,default=ROOT/'md-main.lst');p.add_argument('--source',type=Path,required=True)
	p.add_argument('--output',type=Path,required=True);p.add_argument('--core',type=Path);p.add_argument('--system-directory',type=Path);p.add_argument('--pal',action='store_true');a=p.parse_args()
	a.output.mkdir(parents=True,exist_ok=True)
	report={'native':native(a),'switcher_budget':switcher_budget(a),'twin_walker':twin_allocation(a),'spike_crusher':spike_crusher_native(a),'source_geometry':source_geometry(a),'animations':animation_checks(a,2)}
	report['source_doors'] = source_doors(a)
	report['scenery'] = scenery_native(a)
	report['size_laser']=size_laser_native(a)
	if a.core:
		report['game']=game(a)
		report['scenery_game'] = scenery_game(a)
		report['curtain']=curtain_sprites(a)
		report['transport']=transport_game(a)
		report['size_laser_game']=size_laser_game(a)
	(a.output/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))


if __name__=='__main__':main()
