#!/usr/bin/env python3
"""Check badnik attachments, body touch response and optional live smoke banks."""
import argparse
from itertools import product
import json
from pathlib import Path
import struct

from check_sprite_assets import frames
from native_test_core import Native

ROOT = Path(__file__).resolve().parents[1]


def attachment_checks(args):
	n = Native(args.rom, args.listing)
	s = n.s
	rom = args.rom.read_bytes()
	smoke = frames(rom, s['Map_BadnikSmoke'], 4)
	assert smoke[0] == [] and all(len(row) == 1 for row in smoke[1:])
	pool = list(range(s['v_lvlobjspace'], s['v_lvlobjend'], s['object_size']))
	scratch = 0x3E0000
	positions = ((-24, 112), (-23, 112), (0, 112), (160, 112), (343, 112),
		(344, 112), (160, -20), (160, -19), (160, 239), (160, 240), (160, 2047))
	cases = 0
	for mapping, art, count in (('Map_obj40', 'ArtTile_Moto_Bug', 3),
			('Map_Anton', 'ArtTile_Anton', 4)):
		body = frames(rom, s[mapping], count)
		variants = list(product(range(count), range(4), range(4), positions, (0,)))
		variants += list(product(range(count), (0, 3), range(4), ((160, 112),), (75, 79, 80)))
		for frame, smoke_frame, flip, (x, y), fill in variants:
			results = []
			for attached in (False, True):
				n.start()
				n.act('Init_SpriteTable')
				n.write('Camera_X_pos_copy', 1000, 2)
				n.write('Camera_Y_pos_copy', 400, 2)
				obj = pool[0]
				base = s[art] | 0xA000
				smoke_base = s['ArtTile_BadnikSmoke'] | 0x4000
				pieces = list(body[frame])
				pieces += [(dy, size, (word + smoke_base - base) & 0xFFFF, dx)
					for dy, size, word, dx in smoke[smoke_frame]]
				raw = struct.pack('>HH', 2, len(pieces)) + b''.join(
					struct.pack('>bBHh', *piece) for piece in pieces)
				n.cpu.mem_write(scratch, raw)
				for field, value, size in (('obX', (1000+x) & 65535, 2),
						('obY', (400+y) & 65535, 2), ('obXSub', 0x4567, 2), ('obYSub', 0x89AB, 2),
						('obVelX', 0x1234, 2), ('obVelY', 0xFEDC, 2),
						('obColType', 0x12, 1), ('obHeight', 19, 1), ('obWidth', 24, 1),
						('obActWid', 24, 1), ('height_pixels', 24, 1), ('obPriority', 0x200, 2),
						('obGfx', base, 2), ('obFrame', frame if attached else 0, 1),
						('obMap', s[mapping] if attached else scratch, 4),
						('obRender', (0x64 if attached else 0x14) | flip, 1),
						('attached_map', s['Map_BadnikSmoke'], 4), ('attached_gfx', smoke_base, 2),
						('attached_frame', smoke_frame, 1)):
					n.put(obj, field, value, size)
				before = bytes(n.cpu.mem_read(obj & 0xFFFFFF, s['object_size']))
				for filler in pool[2:2+fill]:
					n.put(filler, 'obX', 1140, 2)
					n.put(filler, 'obY', 500, 2)
					n.put(filler, 'obRender', 4)
					n.put(filler, 'obMap', s['Map_Ring'], 4)
					n.put(filler, 'height_pixels', 8)
					n.put(filler, 'obActWid', 8)
					n.put(filler, 'obPriority', 0x100, 2)
					n.act('DisplaySprite', filler)
				n.act('DisplaySprite', obj)
				n.act('Render_Sprites')
				after = bytes(n.cpu.mem_read(obj & 0xFFFFFF, s['object_size']))
				render = s['obRender']
				assert before[:render] + before[render+1:] == after[:render] + after[render+1:], 'Renderer changed SST state'
				results.append((n.get(obj, 'obRender') & 0x80, n.read('v_spritecount'),
					bytes(n.cpu.mem_read(s['Sprite_Table'] & 0xFFFFFF, 80*8))))
			assert results[0] == results[1], (mapping, frame, smoke_frame, flip, x, y, fill)
			cases += 1
	# The trail keeps stationary puffs with independent lifetimes and flips.
	n.start()
	obj = pool[0]
	n.put(obj, 'code', s['Wanderer_Patrol'], 4)
	n.put(obj, 'obRender', 4)
	n.act('BadnikSmoke_Init', obj)
	n.put(obj, 'objoff_30', s['Ani_MotoBug'], 4)
	n.cpu.mem_write(s['MarkObjGone'], bytes.fromhex('4E75'))
	puffs = (s['BadnikSmoke_puff1'], s['BadnikSmoke_puff2'])
	def records():
		return [struct.unpack('>HHBB', n.cpu.mem_read((obj+off)&0xFFFFFF, 6)) for off in puffs]
	expected = []
	for tick in range(80):
		x, y, flip = 1000-tick, 400+tick//3, (tick//8)&3
		n.put(obj, 'obX', x, 2)
		n.put(obj, 'obY', y, 2)
		n.put(obj, 'obRender', 0x64|flip)
		n.act('Wanderer_AnimateSmoke', obj)
		expected = [(x0,y0,age-1,f0) for x0,y0,age,f0 in expected if age>1]
		if tick%16 == 0:
			expected.append((x,y,22,flip))
		assert sorted(r for r in records() if r[2]) == sorted(expected)
	assert not any(n.get(slot, 'code') for slot in pool[1:])
	for _ in range(22):
		n.act('Wanderer_AnimateIdle', obj)
	assert not any(r[2] for r in records())
	for flip in range(4):
		n.start()
		n.put(obj, 'obRender', flip)
		for off in puffs:
			n.cpu.mem_write((obj+off)&0xFFFFFF, bytes([255])*6)
		n.act('BadnikSmoke_Init', obj)
		assert n.get(obj, 'obRender') == 0x64 | flip
		assert n.get(obj, 'attached_frame', 2) == 0x8000
		assert not any(r[2] for r in records())
	# Two visible puffs must render even when the parent is culled.
	n.start()
	n.act('Init_SpriteTable')
	n.write('Camera_X_pos_copy', 1000, 2)
	n.write('Camera_Y_pos_copy', 400, 2)
	n.put(obj, 'code', s['Wanderer_Patrol'], 4)
	n.put(obj, 'obRender', 0x64)
	n.put(obj, 'obX', 990, 2)
	n.put(obj, 'obY', 350, 2)
	n.put(obj, 'obActWid', 24)
	n.put(obj, 'height_pixels', 24)
	n.put(obj, 'obPriority', 0x200, 2)
	n.put(obj, 'obMap', s['Map_obj40'], 4)
	n.put(obj, 'attached_map', s['Map_BadnikSmoke'], 4)
	n.put(obj, 'attached_gfx', s['ArtTile_BadnikSmoke'], 2)
	n.put(obj, 'attached_frame', 0x80)
	for off, record in zip(puffs, ((1050,450,22,0),(1090,460,2,1))):
		n.cpu.mem_write((obj+off)&0xFFFFFF, struct.pack('>HHBB', *record))
	n.act('DisplaySprite', obj)
	n.act('Render_Sprites')
	sat = s['Sprite_Table'] & 0xFFFFFF
	rows = [struct.unpack('>4H', n.cpu.mem_read(sat+8*j, 8)) for j in range(2)]
	bank = s['ArtTile_BadnikSmoke']
	assert [(row[0],row[2],row[3]) for row in rows] == [(172,bank,194),(182,bank+2|0x800,194)]
	assert not n.get(obj, 'obRender') & 0x80
	return dict(sat_cases=cases, trail_updates=80, two_stationary_puffs=True,
		preserves_sst=True, saturated_sat=True)


def collision_checks(args):
	"""Keep attachment bodies touchable in list and dense registration modes."""
	from native_test_core import UC_M68K_REG_D7

	n = Native(args.rom, args.listing)
	s = n.s
	obj = s['v_lvlobjspace']
	cases = 0
	for code, collision in (('Wanderer_Patrol', 0xC), ('Wanderer_Patrol', 0x12)):
		# The fixture retains the real touch handler and isolates object motion.
		n.cpu.mem_write(s[code], b'\x4e\x75')
		for actor, flags, mode, attack in product(('v_player', 'v_player2'),
				(4, 0x44, 0x64), ('explicit', 'update', 'dense'), (False, True)):
			n.start()
			for field, value, size in (('code', s['Obj01' if actor == 'v_player' else 'Obj02'], 4),
					('obX', 160, 2), ('obY', 112, 2), ('obRoutine', 2, 1),
					('obHeight', 19, 1), ('obWidth', 9, 1), ('obVelY', 0x100, 2),
					('obAnim', s['AniIDSonAni_Roll'] if attack else s['AniIDSonAni_Walk'], 1)):
				n.put(actor, field, value, size)
			n.put(obj, 'code', s[code])
			n.put(obj, 'obRender', flags)
			n.put(obj, 'obX', 160, 2)
			n.put(obj, 'obY', 112, 2)
			n.put(obj, 'obColType', collision)
			n.write('v_rings', 1, 2)
			if mode == 'dense':
				n.write('Collision_response_list', 0xFFFF, 2)
			else:
				n.act('RunTouchObject' if mode == 'update' else 'Add_SpriteToCollisionResponseList',
					obj, regs={UC_M68K_REG_D7: 0})
				assert n.read('Collision_response_list', 2) == (0 if flags == 0x44 else 2)
			n.act('TouchResponse', actor)
			context = code, actor, flags, mode, attack
			if flags == 0x44:
				assert n.get(obj, 'code') == s[code] and n.get(actor, 'obRoutine') == 2, context
				assert n.read('v_score', 4) == 0, context
			elif attack:
				assert n.get(obj, 'code') == s['Explosion'] and n.read('v_score', 4) > 0, context
			else:
				assert n.get(actor, 'obRoutine') == 4 and n.get(obj, 'code') == s[code], context
			cases += 1

	# The rolling census must count attachment bodies while skipping overlays.
	for flags, expected in ((4, 1), (0x44, 0), (0x64, 1)):
		n.start()
		n.put(obj, 'code', s['Wanderer_Patrol'])
		n.put(obj, 'obColType', 0xC)
		n.put(obj, 'obRender', flags)
		n.write('Collision_response_list', 0xFFFF, 2)
		n.cpu.mem_write((s['Collision_response_list'] & 0xFFFFFF) + 2, struct.pack('>H', obj & 65535))
		n.act('Touch_ProbeDense')
		assert int.from_bytes(n.cpu.mem_read((s['Collision_response_list'] & 0xFFFFFF) + 4, 2), 'big') == expected
	return dict(touch_cases=cases, dense_census_modes=3)


def smoke_contact_checks(args):
	"""Smoke-only overlap must neither hurt actors nor defeat the body."""
	from native_test_core import UC_M68K_REG_D7

	n = Native(args.rom, args.listing)
	s, rom = n.s, args.rom.read_bytes()
	smoke = frames(rom, s['Map_BadnikSmoke'], 4)
	obj = s['v_lvlobjspace']
	cases = 0
	for code, collision, mapping, count in (('Wanderer_Patrol', 0xC, 'Map_obj40', 3),
			('Wanderer_Patrol', 0x12, 'Map_Anton', 4)):
		n.cpu.mem_write(s[code], b'\x4e\x75')  # Isolate motion, retain real contact code.
		body = [piece for row in frames(rom, s[mapping], count) for piece in row]
		body_radius = rom[s['Touch_Sizes']+(collision-1)*2]
		body_extent = max(body_radius, max(max(abs(x), abs(x+((size>>2)+1)*8))
			for _, size, _, x in body))
		for actor, flip, smoke_frame, mode, attack, trail in product(('v_player', 'v_player2'),
				range(4), (1, 2, 3), ('explicit', 'update', 'dense'), (False, True), (False, True)):
			direction = -1 if flip & 1 else 1
			# Keep the actor one pixel beyond both the body art and its hitbox.
			actor_x = 160 + direction*(body_extent+8+1)
			_, size, tile, smoke_x = smoke[smoke_frame][0]
			smoke_width = ((size>>2)+1)*8
			smoke_left = 160 + (-smoke_x-smoke_width if flip & 1 else smoke_x)
			smoke_right = smoke_left + smoke_width
			assert actor_x-8 < smoke_right and actor_x+8 > smoke_left
			assert actor_x-8 > 160+body_radius or actor_x+8 < 160-body_radius
			# Require visible smoke pixels, rather than just transparent tile padding.
			art = s['Art_BadnikSmoke'] + tile*32
			opaque_columns = {column for row in range(8) for column in range(8)
				if rom[art+row*4+column//2] >> (0 if column & 1 else 4) & 15}
			assert any(actor_x-8 <= smoke_left+(7-column if flip & 1 else column) < actor_x+8
				for column in opaque_columns)
			for body_contact in (False, True):
				n.start()
				for field, value, size in (('code', s['Obj01' if actor == 'v_player' else 'Obj02'], 4),
						('obX', 160 if body_contact else actor_x, 2), ('obY', 112, 2),
						('obRoutine', 2, 1), ('obHeight', 19, 1), ('obWidth', 9, 1),
						('obVelY', 0x100, 2), ('obAnim', s['AniIDSonAni_Roll'] if attack else s['AniIDSonAni_Walk'], 1)):
					n.put(actor, field, value, size)
				for field, value, size in (('code', s[code], 4), ('obX', 160, 2), ('obY', 112, 2),
						('obRender', 0x64 | flip, 1), ('obColType', collision, 1),
						('obMap', s[mapping], 4), ('attached_map', s['Map_BadnikSmoke'], 4),
						('attached_gfx', s['ArtTile_BadnikSmoke'], 2), ('attached_frame', smoke_frame, 1)):
					n.put(obj, field, value, size)
				if trail:
					n.put(obj, 'attached_frame', 0x80)
					age = {1:22, 2:10, 3:1}[smoke_frame]
					n.cpu.mem_write((obj+s['BadnikSmoke_puff1']) & 0xFFFFFF,
						struct.pack('>HHBB', 160, 112, age, flip))
				n.write('v_rings', 99, 2)
				before = bytes(n.cpu.mem_read(s[actor] & 0xFFFFFF, s['object_size']))
				if mode == 'dense':
					n.write('Collision_response_list', 0xFFFF, 2)
				else:
					n.act('RunTouchObject' if mode == 'update' else 'Add_SpriteToCollisionResponseList',
						obj, regs={UC_M68K_REG_D7: 0})
					assert n.read('Collision_response_list', 2) == 2, 'Body was not registered'
				n.act('TouchResponse', actor)
				context = code, actor, flip, smoke_frame, mode, attack, body_contact, trail
				if not body_contact:
					assert n.get(obj, 'code') == s[code] and n.read('v_score', 4) == 0, context
					assert n.read('v_rings', 2) == 99, context
					assert bytes(n.cpu.mem_read(s[actor] & 0xFFFFFF, s['object_size'])) == before, context
				elif attack:
					assert n.get(obj, 'code') == s['Explosion'] and n.read('v_score', 4) > 0, context
				else:
					assert n.get(actor, 'obRoutine') == 4 and n.get(obj, 'code') == s[code], context
				cases += 1
	return dict(smoke_only_cases=cases//2, body_contact_controls=cases//2,
		no_player_damage=True, no_enemy_defeat_or_score=True, trail_and_same_origin=True)


def patrol_checks(args):
	"""Execute the shared constructor and patrol with exact prospective floor samples."""
	n = Native(args.rom, args.listing)
	s = n.s
	obj = s['v_lvlobjspace']
	sample = 0x3E0000
	# Record the supplied integer X, then return the fixture's signed floor delta.
	# D4 is preserved just as in the real ObjHitFloor2 ABI.
	n.cpu.mem_write(s['ObjHitFloor2'], bytes.fromhex('3143') +
		struct.pack('>H', s['obAngle']) + bytes.fromhex('3239') +
		struct.pack('>I', sample) + bytes.fromhex('4E75'))
	n.cpu.mem_write(s['MarkObjGone'], bytes.fromhex('4E75'))
	def floor(delta):
		n.cpu.mem_write(sample, struct.pack('>h', delta))
	def run():
		n.act(n.get(obj, 'code'), obj)
	cases = 0
	for subtype, flip, delta in product((1, 0, 0x80), (0, 1),
			(-32, -16, -9, -8, -7, 0, 7, 8, 9, 11, 16, 32)):
		n.start()
		if subtype != 1:
			n.write('Current_Zone', 0xA)
		x, y = 0x02564000, 0x00C08000
		for field, value, size in (
			('code', s['Wanderer'], 4), ('obSubtype', subtype, 2),
			('obX', x, 4), ('obY', y, 4),
			('obStatus', flip, 1), ('obRender', flip, 1)):
			n.put(obj, field, value, size)
		floor(-1)
		run()
		assert n.get(obj, 'obX', 4) == x
		assert n.get(obj, 'obY', 4) == (y & 0xFFFF0000) - 0x10000
		assert n.get(obj, 'obVelY', 2) == 0
		assert n.get(obj, 'obColType') == (0x12 if subtype != 1 else 0xC)
		assert n.get(obj, 'attached_frame') == 0x80
		assert n.get(obj, 'attached_gfx', 2) == s['ArtTile_BadnikSmoke']
		if subtype == 1:
			assert n.get(obj, 'code') == s['Wanderer_Start']
			run()
		assert n.get(obj, 'code') == s['Wanderer_Patrol']
		speed = (0x80 if subtype == 0x80 else 0x100) * (1 if flip else -1)
		assert n.get(obj, 'obVelX', 2) == speed & 0xFFFF
		assert n.get(obj, 'obAnim') == (1 if subtype in (1, 0x80) else 0)
		y = n.get(obj, 'obY', 4)
		floor(delta)
		run()
		proposed = x + (speed << 8)
		assert n.get(obj, 'obAngle', 2) == proposed >> 16
		if -8 <= delta <= 8:
			assert n.get(obj, 'obX', 4) == proposed
			assert n.get(obj, 'obY', 4) == y + (delta << 16)
			assert n.get(obj, 'code') == s['Wanderer_Patrol']
			assert n.get(obj, 'obVelX', 2) == speed & 0xFFFF
			assert n.get(obj, 'obStatus') & 1 == flip
		else:
			assert n.get(obj, 'obX', 4) == x and n.get(obj, 'obY', 4) == y
			if subtype != 1:
				assert n.get(obj, 'code') == s['Wanderer_Patrol']
				assert n.get(obj, 'obVelX', 2) == (-speed) & 0xFFFF
				assert n.get(obj, 'obStatus') & 1 == flip ^ 1
			else:
				assert n.get(obj, 'code') == s['Wanderer_Pause']
				assert n.get(obj, 'objoff_34', 2) == 59
				assert n.get(obj, 'obVelX', 2) == 0
				for _ in range(59):
					run()
					assert n.get(obj, 'code') == s['Wanderer_Pause']
					assert not (n.get(obj, 'BadnikSmoke_age1') or n.get(obj, 'BadnikSmoke_age2'))
					assert n.get(obj, 'obX', 4) == x and n.get(obj, 'obY', 4) == y
				run()
				assert n.get(obj, 'code') == s['Wanderer_Patrol']
				assert n.get(obj, 'obVelX', 2) == (-speed) & 0xFFFF
				assert n.get(obj, 'obStatus') & 1 == flip ^ 1
				assert n.get(obj, 'obX', 4) == x and n.get(obj, 'obY', 4) == y
		assert n.get(obj, 'obRender') & 1 == n.get(obj, 'obStatus') & 1
		assert n.get(obj, 'attached_frame') == 0x80
		cases += 1
	# A smokeless variant can use the common body animation/display exit
	# without initializing or advancing any attachment state.
	n.start()
	n.put(obj, 'obRender', 4)
	n.put(obj, 'objoff_30', s['Ani_MotoBug'], 4)
	n.put(obj, 'obAnim', 1)
	n.put(obj, 'attached_frame', 0x000B, 2)
	for _ in range(32):
		n.act('Wanderer_Animate', obj)
		assert n.get(obj, 'attached_frame', 2) == 0x000B
		assert n.get(obj, 'obRender') & 0x60 == 0
	for subtype in (3, 0x81, 0x82, 0x100, 0xFFFF):
		n.start()
		n.put(obj, 'code', s['Wanderer'])
		n.put(obj, 'obSubtype', subtype)
		run()
		assert not n.get(obj, 'code'), subtype
	return dict(patrol_cases=cases, invalid_subtypes=5, rejected_steps_preserve_xy=True,
		motobug_pause_updates=60, anton_immediate_turn=True, smokeless_exit=True)


def yadrin_checks(args):
	"""Use the real shared wall scheduler with instrumented floor/wall results."""
	from native_test_core import UC_M68K_REG_D7
	n = Native(args.rom, args.listing)
	s = n.s
	obj = s['v_lvlobjspace']
	sample = 0x3E0000
	def stub(address, field, value_address):
		n.cpu.mem_write(address, bytes.fromhex('3143') + struct.pack('>H', s[field]) +
			bytes.fromhex('3239') + struct.pack('>I', value_address) + bytes.fromhex('4E75'))
	stub(s['ObjHitFloor2'], 'obAngle', sample)
	# The terrain-call entries are eight bytes apart; use six-byte JMPs so
	# instrumenting one cannot overwrite the neighboring entry.
	for i, label in enumerate(('ObjHitWallLeft', 'ObjHitWallRight')):
		address = sample + 0x100 + i*16
		stub(address, 'objoff_36', sample+2)
		n.cpu.mem_write(s[label], bytes.fromhex('4EF9') + struct.pack('>I', address))
	n.cpu.mem_write(s['MarkObjGone'], bytes.fromhex('4E75'))
	def run(slot):
		n.act(n.get(obj, 'code'), obj, regs={UC_M68K_REG_D7: slot})
	cases = 0
	for flip, slot, tick, delta, wall in product(range(2), range(4), range(4),
			(-16, -8, 0, 8, 16), (-1, 0)):
		n.start()
		n.write('Current_Zone', 0)
		n.write('Current_Act', 3)
		x, y = 0x02564000, 0x00C08000
		for field, value, size in (('code', s['Wanderer'], 4), ('obSubtype', 2, 2),
				('obX', x, 4), ('obY', y, 4), ('obStatus', flip, 1), ('obRender', flip, 1)):
			n.put(obj, field, value, size)
		n.cpu.mem_write(sample, struct.pack('>hh', -1, wall))
		run(slot)
		assert n.get(obj, 'obMap', 4) == s['Map_Yad']
		assert n.get(obj, 'obGfx', 2) == s['ArtTile_Yadrin']
		assert n.get(obj, 'obColType') == 0xCC
		assert n.get(obj, 'obHeight') == 17 and n.get(obj, 'obWidth') == 8
		assert n.get(obj, 'obActWid') == 20 and n.get(obj, 'height_pixels') == 20
		assert n.get(obj, 'obRender') & 0x60 == 0
		assert n.get(obj, 'code') == s['Wanderer_Start']
		run(slot)
		assert n.get(obj, 'code') == s['Wanderer_Patrol']
		y = n.get(obj, 'obY', 4)
		n.put(obj, 'objoff_36', 0x7FFF, 2)  # sentinel: no wall probe yet
		n.write('v_framecount', tick, 2)
		n.cpu.mem_write(sample, struct.pack('>hh', delta, wall))
		run(slot)
		valid = -8 <= delta <= 8
		checked = valid and (tick+slot) % 4 == 0
		blocked = not valid or (checked and wall < 0)
		step = 0x10000 if flip else -0x10000
		assert n.get(obj, 'objoff_36', 2) == ((20 if flip else -21) & 0xFFFF if checked else 0x7FFF)
		assert n.get(obj, 'obX', 4) == x + (step if valid else 0)
		assert n.get(obj, 'obY', 4) == y + ((delta << 16) if valid else 0)
		assert n.get(obj, 'code') == s['Wanderer_Pause' if blocked else 'Wanderer_Patrol']
		assert n.get(obj, 'attached_map', 4) == 0 and n.get(obj, 'attached_frame', 2) == 0
		if blocked:
			assert n.get(obj, 'objoff_34', 2) == 59
			for _ in range(59):
				run(slot)
				assert n.get(obj, 'code') == s['Wanderer_Pause']
			run(slot)
			assert n.get(obj, 'code') == s['Wanderer_Patrol']
			assert n.get(obj, 'obStatus') & 1 == flip ^ 1
			assert n.get(obj, 'obVelX', 2) == ((-step >> 8) & 0xFFFF)
		assert n.get(obj, 'obRender') & 0x60 == 0
		assert n.get(obj, 'attached_frame', 2) == 0
		cases += 1
	return dict(yadrin_cases=cases, staggered_wall_probe=True, smoke_free=True)


def game_checks(args):
	"""Use actual act loads, enemy constructors and linked VDP sprites."""
	from check_companion_followup import isolate, spawn
	from check_object_course import boot_level
	from check_rising_crushers import seek
	from check_terrain_momentum import floor_surface
	from genesis_test_core import Genesis

	output = args.output.with_suffix('')
	g = Genesis(args.core, args.rom, args.listing, output, args.pal,
		system_directory=args.system_directory)
	raw = (ROOT/'art/uncompressed/Badnik Smoke.unc').read_bytes()
	stages = {}
	loads, poses = [], []
	try:
		cold = g.save()
		for zone, count in ((0, 3), (3, 4), (0xA, 4)):
			for act in range(count):
				g.restore(cold)
				boot_level(g, zone=zone, act=act)
				bank = g.s['ArtTile_BadnikSmoke']
				assert bytes(g.vram[(bank*32+i)^1] for i in range(len(raw))) == raw, (zone, act)
				loads.append((zone, act))
				if zone in (0, 0xA) and act == 0:
					stages[zone] = g.save()

		def hardware():
			rows, link = [], 0
			for _ in range(80):
				at = g.s['vram_sprites'] + link*8
				row = struct.unpack('>4H', bytes(g.vram[(at+i)^1] for i in range(8)))
				if not row[0] and not row[1]:
					break  # hidden terminator can retain old tile/X words
				rows.append(row)
				link = row[1] & 127
				if not link:
					break
			return rows

		for zone, name, subtype, x, radius in ((0, 'Motobug', 1, 0x620, 14), (0xA, 'Anton', 0, 480, 19)):
			g.restore(stages[zone])
			floor, _ = floor_surface(g, x, 0, 2048)
			seek(g, x, floor-radius)
			isolate(g)
			capacity = g.placement_capacity()
			g.placement_write(0, int.from_bytes(b'\x80'*capacity, 'big'), capacity)
			obj = spawn(g, 'Wanderer', x, floor-radius+1, subtype)
			g.run(24)
			assert g.get(obj, 'obRender') & 0x60 == 0x60
			assert g.get(obj, 'code') in {g.s['Wanderer_Patrol'], g.s['Wanderer_Pause']}
			if subtype == 1:
				g.put(obj, 'code', g.s['Wanderer_Patrol'])
				g.put(obj, 'obAnim', 1)
			g.put(obj, 'obVelX', 0, 2)
			unit = g.save()
			bank = g.get(obj, 'attached_gfx', 2)
			for flip in range(4):
				g.restore(unit)
				g.put(obj, 'obRender', 0x64 | flip)
				g.put(obj, 'obStatus', flip)
				g.run(4)  # Retire the saved state's already prepared SAT upload.
				seen = set()
				for _ in range(64):
					g.run()
					assert not g.read('v_errortype'), (name, flip)
					for _, size_link, tile, _ in hardware():
						if bank <= tile & 2047 < bank+3:
							assert size_link >> 8 == 0, (name, flip, tile)
							seen.add((tile & 2047)-bank)
				assert seen == {0, 1, 2}, (name, flip, seen)
				poses.append((name, flip))
				g.video.save(output/f'{name}-flip-{flip}.png')
			if subtype == 1:
				g.restore(unit)
				g.put(obj, 'code', g.s['Wanderer_StopMoving'])  # use the real pause transition
				g.run(24)
				assert not (g.get(obj, 'BadnikSmoke_age1') or g.get(obj, 'BadnikSmoke_age2'))
				assert not any(bank <= tile & 2047 < bank+3 for _, _, tile, _ in hardware())
		trails = moving_smoke_checks(g, stages, hardware)
		# The GHZ4 bank exposes Yadrin's shared-palette body without smoke.
		g.restore(cold)
		boot_level(g, zone=0, act=3)
		floor, _ = floor_surface(g, 0x620, 0, 2048)
		seek(g, 0x620, floor-17)
		isolate(g)
		capacity = g.placement_capacity()
		g.placement_write(0, int.from_bytes(b'\x80'*capacity, 'big'), capacity)
		obj = spawn(g, 'Wanderer', 0x620, floor-16, 2)
		g.run(24)
		assert g.get(obj, 'obColType') == 0xCC and g.get(obj, 'obGfx', 2) == g.s['ArtTile_Yadrin']
		seen = set()
		for _ in range(96):
			g.run()
			assert not g.read('v_errortype') and g.get(obj, 'obRender') & 0x60 == 0
			seen.add(g.get(obj, 'obFrame'))
		assert seen <= set(range(6)) and len(seen) >= 3, ('Yadrin patrol', seen)
		patrol_frames = sorted(seen)
		# Hold the body in view to sample the whole animation independently of
		# the authored terrain's wall/ledge pauses.
		g.put(obj, 'code', g.s['Wanderer_Animate'])
		g.put(obj, 'obAnim', 1)
		g.put(obj, 'obPrevAni', 0xFF)
		seen = set()
		for _ in range(80):
			g.run()
			seen.add(g.get(obj, 'obFrame'))
		assert seen == set(range(6)), ('Yadrin animation', seen)
		g.video.save(output/'Yadrin-ghz4.png')
		return dict(region='PAL' if args.pal else 'NTSC', act_loads=loads,
			live_flip_poses=poses, moving_trails=trails, stopped_motobug_smoke_expires=True, yadrin_live_frames=sorted(seen), yadrin_patrol_frames=patrol_frames)
	finally:
		g.close()


def exhaust_checks(args):
	"""Keep the original Motobug outlet and expose the first puff outside its body."""
	n = Native(args.rom, args.listing)
	s, rom = n.s, args.rom.read_bytes()
	smoke = frames(rom, s['Map_BadnikSmoke'], 4)
	assert smoke[0] == []
	assert smoke[1:] == [[(-6, 0, tile, 16)] for tile in range(3)]
	art = rom[s['Art_BadnikSmoke']:s['Art_BadnikSmoke']+32]
	opaque_x = {x+16 for y in range(8) for x in range(8)
		if art[y*4+x//2] >> (0 if x & 1 else 4) & 15}
	for row in frames(rom, s['Map_obj40'], 3):
		body_right = max(x+((size >> 2)+1)*8-1 for _, size, _, x in row)
		assert max(opaque_x) > body_right, 'First puff is entirely inside the body'
	return dict(original_motobug_offset=[16, -6], first_puff_outside_body=True)


def moving_smoke_checks(g, stages, hardware):
	"""Follow emitted puffs through motion and a disposable, real terrain ledge."""
	from check_companion_followup import isolate, place, spawn
	from check_rising_crushers import seek
	from check_terrain_momentum import floor_surface

	s, report = g.s, []
	bank = s['ArtTile_BadnikSmoke']
	def advance():
		for _ in range(12):
			g.run()
			assert not g.read('v_errortype'), 'Moving smoke exception'
			if g.read('v_vbla_counter') == 1:
				return
		raise AssertionError('Moving smoke object pass did not finish')

	def records(obj):
		return [tuple(g.read(obj+offset+delta, size)
			for delta, size in ((0, 2), (2, 2), (4, 1), (5, 1)))
			for offset in (s['BadnikSmoke_puff1'], s['BadnikSmoke_puff2'])]

	for zone, name, subtype, x, radius in (
		(0, 'Motobug', 1, 0x628, 14), (0xA, 'Anton', 0, 488, 19),
		(0xA, 'Anton-damaged', 0x80, 488, 19)):
		for flip in (0, 1):
			context = name, flip
			g.restore(stages[zone])
			floor, _ = floor_surface(g, x, 0, 2048)
			seek(g, x, max(176, floor-radius))
			advance()  # Finish terrain work before clearing its owning SSTs.
			isolate(g)
			capacity = g.placement_capacity()
			g.placement_write(0, int.from_bytes(b'\x80'*capacity, 'big'), capacity)
			g.put('v_player2', 'code', 0)
			place(g, 'v_player', x, floor-96)
			g.put('v_player', 'obControl', 0x81)
			g.run(32)
			advance()

			# Clone the crossed cells before removing one tile column. Include
			# neighboring rows because GHZ's authored floor crosses a chunk seam.
			cut = x+(16 if flip else -16)
			for i, row in enumerate(range(max(0, floor//128-1), floor//128+2)):
				chunk = g.layout_cell(row, cut//128)
				clone = s['PlaneLayout_ChunkCount']-1-i
				assert chunk < clone, ('Reserved fixture chunk already in use', chunk)
				data = g.read(g.terrain_address('chunks')+chunk*128, 128)
				base = g.terrain_address('chunks')+clone*128
				g.write(base, data, 128)
				g.layout_cell(row, cut//128, clone)
				for tile_y in range(8):
					g.write(base+(tile_y*8+cut//16%8)*2, 0, 2)

			obj = spawn(g, 'Wanderer', x, floor-radius-8, subtype)
			g.put(obj, 'obStatus', flip)
			g.put(obj, 'obRender', flip)
			for _ in range(80):
				advance()
				if g.get(obj, 'code') == s['Wanderer_Patrol']:
					break
			else:
				raise AssertionError((*context, 'Did not settle'))
			previous = records(obj)
			previous_x = g.get(obj, 'obX', 4)
			camera = g.read('Camera_X_pos_copy', 2), g.read('Camera_Y_pos_copy', 2)
			births, seen, captured = [], set(), set()
			moves = turns = paused = max_live = max_drawn = 0
			last_flip, live_turn = flip, False
			for tick in range(115):
				advance()
				current = records(obj)
				current_x = g.get(obj, 'obX', 4)
				moved = current_x != previous_x
				if moved:
					assert abs(current_x-previous_x) == (0x8000 if subtype == 0x80 else 0x10000)
					moves += 1
				facing = g.get(obj, 'obRender') & 3
				if facing & 1 != last_flip:
					turns += 1
					live_turn |= any(record[2] for record in current)
					last_flip = facing & 1
				if g.get(obj, 'code') == s['Wanderer_Pause']:
					paused += 1
				assert (g.read('Camera_X_pos_copy', 2), g.read('Camera_Y_pos_copy', 2)) == camera
				for old, puff in zip(previous, current):
					px, py, age, puff_flip = puff
					if age == 22:
						assert old[2] <= 1 and moved, (*context, 'Emission without movement')
						assert (px, py) == (g.get(obj, 'obX', 2), g.get(obj, 'obY', 2))
						assert puff_flip == facing
						assert moves == (births[-1][1]+16 if births else 1)
						births.append((tick, moves))
					elif age:
						assert old[:2] == puff[:2] and old[3] == puff_flip, (*context, 'Dragged puff')
						assert age == old[2]-1, (*context, 'Puff did not age')
				max_live = max(max_live, sum(bool(puff[2]) for puff in current))
				# VBlank may still display the preceding completed object pass.
				origins = {(px, py, pf) for px, py, age, pf in previous+current if age}
				positions = {((py-6-camera[1]+128) & 511,
					(px+(-24 if pf & 1 else 16)-camera[0]+128) & 511, pf)
					for px, py, pf in origins}
				drawn = 0
				for sy, size, tile, sx in hardware():
					if bank <= tile & 2047 < bank+3:
						drawn += 1
						seen.add((tile & 2047)-bank)
						assert size >> 8 == 0
						assert (sy & 511, sx & 511, tile >> 11 & 3) in positions, (
							*context, tick, 'Hardware puff lost its emission origin/flip')
				max_drawn = max(max_drawn, drawn)
				pose = 'two-puffs' if drawn == 2 else 'turn' if turns and drawn else 'emission'
				if drawn and pose not in captured:
					g.video.save(g.output/f'{name}-moving-flip{flip}-{pose}.png')
					captured.add(pose)
				previous, previous_x = current, current_x
			assert turns == 1 and seen == {0, 1, 2}, (*context, turns, seen)
			assert max_live == max_drawn == 2, (*context, 'Missing overlapping puffs')
			assert paused == (60 if subtype == 1 else 0), (*context, 'Pause length', paused)
			assert subtype == 1 or live_turn, (*context, 'Turn did not retain live smoke')
			report.append(dict(enemy=name, flip=flip, updates=115, emissions=len(births),
				turns=turns, paused_updates=paused, stationary_world_puffs=True,
				preserved_emission_flips=True, two_hardware_puffs=True, tiles=sorted(seen)))
	return report


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	p.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	p.add_argument('--output', type=Path, required=True)
	p.add_argument('--core', type=Path)
	p.add_argument('--system-directory', type=Path)
	p.add_argument('--pal', action='store_true')
	args = p.parse_args()
	report = dict(renderer=attachment_checks(args), exhaust=exhaust_checks(args), collision=collision_checks(args),
		smoke_contact=smoke_contact_checks(args), patrol=patrol_checks(args), yadrin=yadrin_checks(args))
	if args.core:
		report['game'] = game_checks(args)
	args.output.parent.mkdir(parents=True, exist_ok=True)
	args.output.write_text(json.dumps(report, indent=2) + '\n', newline='\r\n')
	print(report)


if __name__ == '__main__':
	main()
