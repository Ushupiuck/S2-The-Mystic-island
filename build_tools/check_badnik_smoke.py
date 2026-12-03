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
			('Map_PP_Anton', 'ArtTile_PP_Anton', 4)):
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
	# The shared phase has four updates per frame and does not allocate a child.
	n.start()
	obj = pool[0]
	n.put(obj, 'obRender', 4)
	n.act('BadnikSmoke_Init', obj)
	for phase in range(36):
		n.act('BadnikSmoke_Update', obj)
		assert n.get(obj, 'attached_frame') == (phase % 12) // 4 + 1
		assert n.get(obj, 'BadnikSmoke_phase') == (phase + 1) % 12
	assert not any(n.get(slot, 'code') for slot in pool[1:])
	return dict(sat_cases=cases, phase_updates=36, preserves_sst=True, saturated_sat=True)


def collision_checks(args):
	"""Keep attachment bodies touchable in list and dense registration modes."""
	from native_test_core import UC_M68K_REG_D7

	n = Native(args.rom, args.listing)
	s = n.s
	obj = s['v_lvlobjspace']
	cases = 0
	for code, collision in (('MotoBug', 0xC), ('PP_Anton_Main', 0x12)):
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
		n.put(obj, 'code', s['MotoBug'])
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
	for code, collision, mapping, count in (('MotoBug', 0xC, 'Map_obj40', 3),
			('PP_Anton_Main', 0x12, 'Map_PP_Anton', 4)):
		n.cpu.mem_write(s[code], b'\x4e\x75')  # Isolate motion, retain real contact code.
		body = [piece for row in frames(rom, s[mapping], count) for piece in row]
		body_radius = rom[s['Touch_Sizes']+(collision-1)*2]
		body_extent = max(body_radius, max(max(abs(x), abs(x+((size>>2)+1)*8))
			for _, size, _, x in body))
		for actor, flip, smoke_frame, mode, attack in product(('v_player', 'v_player2'),
				range(4), (1, 2, 3), ('explicit', 'update', 'dense'), (False, True)):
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
				n.write('v_rings', 99, 2)
				before = bytes(n.cpu.mem_read(s[actor] & 0xFFFFFF, s['object_size']))
				if mode == 'dense':
					n.write('Collision_response_list', 0xFFFF, 2)
				else:
					n.act('RunTouchObject' if mode == 'update' else 'Add_SpriteToCollisionResponseList',
						obj, regs={UC_M68K_REG_D7: 0})
					assert n.read('Collision_response_list', 2) == 2, 'Body was not registered'
				n.act('TouchResponse', actor)
				context = code, actor, flip, smoke_frame, mode, attack, body_contact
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
		no_player_damage=True, no_enemy_defeat_or_score=True)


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
				bank = g.s['ArtTile_PP_BadnikSmoke' if zone == 0xA else 'ArtTile_BadnikSmoke']
				assert bytes(g.vram[(bank*32+i)^1] for i in range(len(raw))) == raw, (zone, act)
				loads.append((zone, act))
				if zone in (0, 0xA) and act == 0:
					stages[zone] = g.save()

		def hardware():
			rows, link = [], 0
			for _ in range(80):
				at = g.s['vram_sprites'] + link*8
				row = struct.unpack('>4H', bytes(g.vram[(at+i)^1] for i in range(8)))
				rows.append(row)
				link = row[1] & 127
				if not link:
					break
			return rows

		for zone, code, x, radius in ((0, 'MotoBug', 0x620, 14), (0xA, 'PP_Anton', 480, 19)):
			g.restore(stages[zone])
			floor, _ = floor_surface(g, x, 0, 2048)
			seek(g, x, floor-radius)
			isolate(g)
			capacity = g.placement_capacity()
			g.placement_write(0, int.from_bytes(b'\x80'*capacity, 'big'), capacity)
			obj = spawn(g, code, x, floor-radius+1)
			g.run(24)
			assert g.get(obj, 'obRender') & 0x60 == 0x60
			if code == 'MotoBug':
				assert g.get(obj, 'obRoutine') == 2
				g.put(obj, 'ob2ndRout', 2)
				g.put(obj, 'obAnim', 1)
			else:
				assert g.get(obj, 'code') == g.s['PP_Anton_Main']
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
					assert not g.read('v_errortype'), (code, flip)
					for _, size_link, tile, _ in hardware():
						if bank <= tile & 2047 < bank+3:
							assert size_link >> 8 == 0 and tile >> 11 & 3 == flip, (code, flip, tile)
							seen.add((tile & 2047)-bank)
				assert seen == {0, 1, 2}, (code, flip, seen)
				poses.append((code, flip))
				g.video.save(output/f'{code}-flip-{flip}.png')
			if code == 'MotoBug':
				g.restore(unit)
				g.put(obj, 'ob2ndRout', 0)
				g.put(obj, 'obAnim', 0)
				g.put(obj, 'objoff_34', 0x7FFF, 2)
				g.run(12)
				assert g.get(obj, 'attached_frame') == 0 and g.get(obj, 'BadnikSmoke_phase') == 0
				assert not any(bank <= tile & 2047 < bank+3 for _, _, tile, _ in hardware())
		return dict(region='PAL' if args.pal else 'NTSC', act_loads=loads,
			live_flip_poses=poses, stopped_motobug_hides_smoke=True)
	finally:
		g.close()


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	p.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	p.add_argument('--output', type=Path, required=True)
	p.add_argument('--core', type=Path)
	p.add_argument('--system-directory', type=Path)
	p.add_argument('--pal', action='store_true')
	args = p.parse_args()
	report = dict(renderer=attachment_checks(args), collision=collision_checks(args),
		smoke_contact=smoke_contact_checks(args))
	if args.core:
		report['game'] = game_checks(args)
	args.output.parent.mkdir(parents=True, exist_ok=True)
	args.output.write_text(json.dumps(report, indent=2) + '\n', newline='\r\n')
	print(report)


if __name__ == '__main__':
	main()
