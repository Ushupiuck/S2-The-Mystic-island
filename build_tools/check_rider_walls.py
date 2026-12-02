#!/usr/bin/env python3
"""Check terrain walls during platform carry, including the SMZ1 girder corner.

Native fixtures execute the assembled MD/CD contact code against independent
planes and thin wall profiles. check_rider_walls_game.py uses the SMZ1 room.
"""
import argparse
from itertools import product
import json
from pathlib import Path
import struct

import native_test_core as c
from level_layout import encode

ROOT = Path(__file__).resolve().parents[1]
ACTORS = ('v_player', 'v_player2')
# Standing sprite radii, physical radii, animation and rolling status.
POSES = (
	((19, 9), (19, 9), 'Wait', False),
	((15, 9), (15, 9), 'Wait', False),
	((19, 9), (14, 7), 'Roll', True),
	((19, 9), (14, 7), 'Duck', False),
	((15, 9), (14, 7), 'Spindash', False),
	((10, 5), (10, 5), 'Wait', False),
	((10, 5), (8, 5), 'Roll', True),
	((10, 5), (8, 5), 'Duck', False),
	((23, 11), (23, 11), 'Wait', False),
)


def native_checks(args):
	n = c.Native(args.rom, args.listing)
	n.start()
	s = n.s
	n.resident_terrain = True
	n.sub.mem_write(s['MCD_TerrainLayout_Sub'], encode([[1]*8 for _ in range(8)], [[0]]))
	n.cpu.mem_write(0x3E0000, bytes([255])*s['MCD_TerrainIndexCapacity'])
	n.write('v_colladdr1', 0x3E0000, 4)
	n.write('v_colladdr2', 0x3E0001, 4)
	support = s['v_lvlobjspace']
	counts, failures = {}, []

	def check(ok, category, detail):
		counts[category] = counts.get(category, 0)+1
		if not ok:
			if not args.probe:
				raise AssertionError((category, detail))
			if len(failures) < 12:
				failures.append((category, detail))

	def geometry(direction, mask, thin=False, row=None):
		profile = 0xAE if thin else 255
		n.cpu.mem_write(0x3E0002, bytes((profile, profile)))
		flip = 0x400 if thin and direction < 0 else 0
		cells = [mask|flip|1 if
			((x == 4 if thin else x < 4 if direction < 0 else x >= 4)
			and (row is None or y == row)) else 0
			for y in range(8) for x in range(8)]
		n.sub.mem_write(s['MCD_ChunkTable_SubStart']+128, struct.pack('>64H', *cells))

	def carry(who, pose, path, x, y, dx, dy=0, own_dx=0):
		standing, physical, animation, rolling = pose
		h, w = physical if rolling else standing
		for field, value, size in (
				('obX', x+own_dx, 2), ('obY', y, 2), ('obXSub', 0x3579, 2),
				('obYSub', 0x2468, 2), ('obHeight', h, 1), ('obWidth', w, 1),
				('default_y_radius', standing[0], 1), ('default_x_radius', standing[1], 1),
				('obAnim', s['AniIDSonAni_'+animation], 1), ('obRoutine', 2, 1),
				('obStatus', 8 | (4 if rolling else 0), 1), ('obControl', 0, 1),
				('character_id', int(who == 'v_player2'), 1), ('player_support_x', x, 2),
				('standonobject', (support-s['v_objspace'])//s['object_size'], 1),
				('obTopSolidBit', path, 1), ('obLRBSolidBit', path+1, 1),
				('obVelX', 0x123, 2), ('obVelY', 0x456, 2), ('obInertia', 0x789, 2)):
			n.put(who, field, value, size)
		for field, value, size in (('code', s['Obj18'], 4), ('obX', 600, 2),
				('obY', y+dy+h+8, 2), ('obStatus', 8 << ACTORS.index(who), 1)):
			n.put(support, field, value, size)
		guard = 0x13572468
		n.act('MvSonicOnPtfm', support, {c.UC_M68K_REG_A1: s[who],
			c.UC_M68K_REG_D2: 600-dx, c.UC_M68K_REG_D3: 8,
			c.UC_M68K_REG_D4: guard, c.UC_M68K_REG_D5: guard,
			c.UC_M68K_REG_D6: 3+ACTORS.index(who), c.UC_M68K_REG_D7: guard})
		check(n.cpu.reg_read(c.UC_M68K_REG_D4) == guard and
			n.cpu.reg_read(c.UC_M68K_REG_D5) == guard and
			n.cpu.reg_read(c.UC_M68K_REG_D7) == guard, 'registers', (who, pose))
		check(n.get(who, 'obXSub', 2) == 0x3579 and
			n.get(who, 'obYSub', 2) == 0x2468, 'fractions', (who, pose))
		check((n.get(who, 'obVelX', 2), n.get(who, 'obVelY', 2),
			n.get(who, 'obInertia', 2)) == (0x123, 0x456, 0x789), 'momentum', (who, pose))
		return n.get(who, 'obX', 2), n.get(who, 'obY', 2), n.get(who, 'obRoutine')

	for thin, direction, mask in product((False, True), (-1, 1),
			(0x1000, 0x2000, 0x4000, 0x8000, 0xF000)):
		geometry(direction, mask, thin)
		for who, pose, path, step in product(ACTORS, POSES, (12, 14), (1, 4, 17, 36, 64)):
			width = pose[1][1]
			boundary = (578+width if direction < 0 else 589-width) if thin else (
				576+width if direction < 0 else 575-width)
			for gap in sorted({0, 1, step//2, step, step+1}):
				x = boundary-direction*gap
				result = carry(who, pose, path, x, 600, direction*step)
				hit = step > gap and bool(mask & (1 << (path+1)))
				expected = (boundary if hit else x+direction*step, 600, 2)
				check(result == expected, 'thin_wall' if thin else 'wall',
					(who, pose, path, direction, mask, step, gap, result, expected))

	# Upper-only and lower-only corners must be stopped by the physical body,
	# including the shifted center of a duck or charge. A rising side contact
	# must never get reclassified as a roof after sideways penetration.
	for who, pose, path, direction, dy in product(ACTORS, POSES, (12, 14), (-1, 1), (0, -1)):
		h, w = pose[1]
		sprite_h = h if pose[3] else pose[0][0]
		physical_y = 600+dy+sprite_h-h
		for sample in (physical_y-h, physical_y, physical_y+h-1):
			geometry(direction, 0xF000, row=(sample//16)&7)
			boundary = 576+w if direction < 0 else 575-w
			result = carry(who, pose, path, boundary, 600, direction, dy)
			check(result == (boundary, 600+dy, 2), 'corner',
				(who, pose, path, direction, dy, sample, result))

	# A rider may walk or roll before the support moves. Resolve the whole
	# displacement since its last contact, even when the lift moves only in Y.
	# Opposing movement can cancel or reverse the platform's horizontal carry.
	for who, pose, path, direction, dy, (own, support_step) in product(
			ACTORS, POSES, (12, 14), (-1, 1), (0, -1),
			((1, 0), (2, 1), (8, 1), (3, -1), (1, -3), (3, -3), (0, 1))):
		h, w = pose[1]
		sprite_h = h if pose[3] else pose[0][0]
		physical_y = 600+dy+sprite_h-h
		for sample in (physical_y-h, physical_y, physical_y+h-1):
			geometry(direction, 0xF000, row=(sample//16)&7)
			boundary = 576+w if direction < 0 else 575-w
			result = carry(who, pose, path, boundary, 600,
				direction*support_step, dy, own_dx=direction*own)
			expected_x = boundary+direction*min(0, own+support_step)
			check(result == (expected_x, 600+dy, 2), 'rider_motion',
				(who, pose, path, direction, dy, own, support_step, sample, result))

	# A fully solid floor starts exactly at the rider's foot-contact row.
	# The adjacent surface must not be read as a lateral wall. A floor one
	# pixel higher still intersects the body and must stop the lateral sweep.
	for who, pose, path, direction, step, penetration in product(
			ACTORS, POSES, (12, 14), (-1, 1), (1, 4, 8, 17), (0, 1)):
		h, w = pose[1]
		sprite_h = h if pose[3] else pose[0][0]
		foot = 608 + penetration
		y = foot - sprite_h
		geometry(direction, 0xF000, row=(608//16)&7)
		boundary = 576+w if direction < 0 else 575-w
		for own, carried in ((step, 0), (0, step), (step, 1)):
			result = carry(who, pose, path, boundary, y,
				direction*carried, own_dx=direction*own)
			expected_x = boundary if penetration else boundary+direction*(own+carried)
			check(result == (expected_x, y, 2), 'floor_seam',
				(who, pose, path, direction, step, penetration, own, carried, result))

	# Empty long steps at every tile phase reject the two-tile scan sentinel.
	geometry(1, 0)
	for who, pose, path, direction, phase, step in product(ACTORS, POSES[:3],
			(12, 14), (-1, 1), range(16), (1, 17, 64, 127)):
		x, y = 600+phase, 600+phase
		result = carry(who, pose, path, x, y, direction*step)
		check(result == (x+direction*step, y, 2), 'empty', (who, pose, path, direction, phase, step, result))
	return dict(counts=counts, failures=failures)


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	p.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	p.add_argument('--output', type=Path, required=True)
	p.add_argument('--probe', action='store_true')
	args = p.parse_args()
	args.output.mkdir(parents=True, exist_ok=True)
	report = native_checks(args)
	(args.output/'native.json').write_text(json.dumps(report, indent=2)+'\n')
	print(json.dumps(report, indent=2), flush=True)


if __name__ == '__main__':
	main()
