#!/usr/bin/env python3
"""Exercise the assembled shared player geometry against independent planes.

The fixtures use real MD/CD terrain executors. Actor position/shape and the
resident test planes are staged; controller-only playthroughs are separate.
"""
import argparse
import json
from itertools import product
from pathlib import Path
import struct

from level_layout import encode
from native_test_core import (Native, UC_M68K_REG_D0, UC_M68K_REG_D1,
	UC_M68K_REG_D2, UC_M68K_REG_D3, UC_M68K_REG_D4, UC_M68K_REG_D5, UC_M68K_REG_D7)

ROOT = Path(__file__).resolve().parents[1]


def native_checks(rom, listing):
	n = Native(rom, listing)
	n.start()
	s = n.s
	n.resident_terrain = True
	n.sub.mem_write(s['MCD_TerrainLayout_Sub'], encode([[1]*8 for _ in range(8)], [[0]]))
	n.cpu.mem_write(0x3E0000, bytes([255])*s['MCD_TerrainIndexCapacity'])
	n.write('v_colladdr1', 0x3E0000, 4)
	n.write('v_colladdr2', 0x3E0001, 4)
	counts = dict(pairs=0, clearance=0, anchors=0, shafts=0, growth=0,
		attachment_angles=0, clearance_angles=0, forward=0, wall_response=0,
		air_walls=0, air_planes=0, air_slopes=0, air_thin_floors=0,
		crest_release=0, inclines=0, continuing_curves=0, smooth_normals=0,
		air_empty=0, air_thin_walls=0, air_thin_ceilings=0, air_stacked=0,
		growth_thin=0, growth_empty=0, roll_wall=0, forward_thin=0, forward_empty=0, air_cached_angles=0,
		convex_empty=0, duck=0)
	# The last two shapes are deliberately outside the character presets.
	shapes = ((19, 9), (15, 9), (14, 7), (10, 5), (8, 5), (12, 3), (23, 11))
	actors = ('v_player', 'v_player2')

	def geometry(cells):
		n.sub.mem_write(s['MCD_ChunkTable_SubStart']+128, struct.pack('>64H', *cells))

	def plane(quadrant, mask=0xF000):
		geometry([mask|1 if ((quadrant == 0 and y >= 4) or
			(quadrant == 1 and x < 4) or (quadrant == 2 and y < 4) or
			(quadrant == 3 and x >= 4)) else 0 for y in range(8) for x in range(8)])

	def center(quadrant, height, gap):
		return ((560, 576-height-1-gap), (576+height+gap, 560),
			(560, 576+height+gap), (576-height-1-gap, 560))[quadrant]

	def actor(who, h, w, x, y, angle=0, path=12, status=0):
		for f, v, z in (('obX', x, 2), ('obY', y, 2), ('obXSub', 0x3579, 2),
			('obYSub', 0x2468, 2), ('obHeight', h, 1), ('obWidth', w, 1),
			('obAngle', angle, 1), ('obTopSolidBit', path, 1),
			('obLRBSolidBit', path+1, 1), ('obStatus', status, 1),
			('obRoutine', 2, 1), ('obControl', 0, 1), ('spindash_flag', 0, 1),
			('jumping', 0, 1), ('obVelX', 0, 2), ('obVelY', 0, 2),
			('obAnim', s['AniIDSonAni_Roll' if status&4 else 'AniIDSonAni_Wait'], 1),
			('default_y_radius', h, 1), ('default_x_radius', w, 1)):
			n.put(who, f, v, z)

	for q in range(4):
		plane(q)
		for who in actors:
			for h, w in shapes:
				for path in (12, 14):
					for gap in (-3, -1, 0, 1, 3, 7, 14):
						x, y = center(q, h, gap)
						actor(who, h, w, x, y, path=path)
						n.act('sub_13102', who, {UC_M68K_REG_D0: q*64, UC_M68K_REG_D7: 0x24681357})
						assert n.cpu.reg_read(UC_M68K_REG_D1)&65535 == gap&65535, (q, who, h, w, path, gap)
						assert n.cpu.reg_read(UC_M68K_REG_D0)&65535 == gap&65535
						assert n.cpu.reg_read(UC_M68K_REG_D7) == 0x24681357
						assert (n.get(who, 'obX', 2), n.get(who, 'obY', 2)) == (x, y)
						counts['pairs'] += 1
						n.act('Player_ProbeShapeRoom', who, {UC_M68K_REG_D0: h<<8|w,
							UC_M68K_REG_D1: q*64, UC_M68K_REG_D2: y, UC_M68K_REG_D3: x})
						assert n.cpu.reg_read(UC_M68K_REG_D1)&65535 == gap&65535
						counts['clearance'] += 1

	# Top-only terrain must not prevent expansion away from a support, in any
	# orientation. L/R/B and full solidity must obstruct exactly the same shape.
	for q in range(4):
		for mask in (0x5000, 0xA000, 0xF000):
			plane(q, mask)
			for who in actors:
				for h, w in shapes:
					for path in (12, 14):
						x, y = center(q, h, -2)
						actor(who, h, w, x, y, path=path)
						n.act('Player_ProbeShapeRoom', who, {UC_M68K_REG_D0: h<<8|w,
							UC_M68K_REG_D1: q*64, UC_M68K_REG_D2: y, UC_M68K_REG_D3: x})
						blocked = bool(n.cpu.reg_read(UC_M68K_REG_D1)&0x8000)
						assert blocked == (mask != 0x5000), (q, mask, who, h, w, path)
						counts['clearance'] += 1

	# Cardinal plane contacts at every incoming angle expose rounding drift
	# between probe dispatch, angle fallback and jump/resize clearance.
	def quadrant(angle):
		return min((0, 2, 1, 3), key=lambda q: abs((q*64-angle+128)%256-128))

	for angle in range(256):
		q = quadrant(angle)
		plane(q)
		for who in actors:
			for h, w in shapes:
				for path in (12, 14):
					x, y = center(q, h, 0)
					actor(who, h, w, x, y, angle=angle, path=path)
					n.act('AnglePos', who)
					assert n.get(who, 'obAngle') == q*64, ('attachment angle', who, h, w, path, angle, q, n.get(who, 'obAngle'))
					assert (n.get(who, 'obX', 2), n.get(who, 'obY', 2)) == (x, y)
					counts['attachment_angles'] += 1
		outward = (angle+128)&255
		q = quadrant(outward)
		plane(q)
		for who in actors:
			for h, w in shapes:
				for path in (12, 14):
					x, y = center(q, h, 3)
					actor(who, h, w, x, y, angle=angle, path=path)
					n.act('sub_13102', who, {UC_M68K_REG_D0: outward})
					assert n.cpu.reg_read(UC_M68K_REG_D1)&65535 == 3, ('jump clearance angle', who, h, w, path, angle)
					counts['clearance_angles'] += 1

	# Forward probes return their actual outward normal. The MD resolver must
	# use that result instead of independently rounding the requested angle.
	for angle in range(256):
		for direction in (-1, 1):
			probe = (angle-direction*64)&255
			q = quadrant(probe)
			plane(q)
			for who in actors:
				for h, w in shapes:
					for path in (12, 14):
						x, y = center(q, w+1, -1)
						actor(who, h, w, x, y, angle=angle, path=path)
						n.act('CalcRoomInFront', who, {UC_M68K_REG_D0: probe})
						assert n.cpu.reg_read(UC_M68K_REG_D1)&65535 == 65535
						assert n.cpu.reg_read(UC_M68K_REG_D2)&255 == q*64
						counts['forward'] += 1
						# Both facings must stop. Only facing into the wall counts as pushing.
						for facing in (0, 1):
							actor(who, h, w, x, y, angle=angle, path=path, status=facing)
							n.put(who, 'obInertia', direction*0x300&65535, 2)
							n.act('Player_CheckWallsOnGround', who)
							eligible = not (angle&63) or not ((angle+64)&128)
							deferred = ((q*64-angle+32)&255) < 64
							vx, vy, status, inertia = 0, 0, facing, direction*0x300&65535
							if eligible and not deferred:
								vx, vy = ((0, -256), (256, 0), (0, 256), (-256, 0))[q]
								if q&1:
									inertia = 0
									if facing == (q == 1):
										status |= 32
							actual = tuple(n.get(who, field, size) for field, size in (
								('obVelX', 2), ('obVelY', 2), ('obStatus', 1), ('obInertia', 2)))
							assert actual == (vx&65535, vy&65535, status, inertia), ('forward response', who, h, w, path, angle, direction, q, actual)
							counts['wall_response'] += 1

	# Exercise the documented support-directed bias independently of the
	# requested normal too; otherwise equal cardinal masks hide bad rounding.
	normals = ((0, 1), (-1, 0), (0, -1), (1, 0))
	for angle in range(256):
		qs = quadrant(angle)
		for q in range(4):
			plane(q)
			for who in actors:
				for h, w in shapes:
					for path in (12, 14):
						x, y = center(q, w+1, 0)
						actor(who, h, w, x, y, angle=angle, path=path)
						n.act('CalcRoomInFront', who, {UC_M68K_REG_D0: q*64})
						bias = max(h-w-1, 0)
						dot = sum(a*b for a, b in zip(normals[qs], normals[q]))
						expected = -bias*dot
						assert n.cpu.reg_read(UC_M68K_REG_D1)&65535 == expected&65535, ('support bias', who, h, w, path, angle, q, expected, n.cpu.reg_read(UC_M68K_REG_D1)&65535)
						counts['forward'] += 1

	# Shrinking/unrolling on either wall and the ceiling keeps the supported
	# world point, both fractional coordinates, velocities and the other axis.
	for angle in range(256):
		q = quadrant(angle)
		assert n.sub.mem_read(s['MCD_SubTerrainQuadrants']+angle, 1)[0] == q*64
		for who in actors:
			for old in shapes:
				for new in shapes:
					actor(who, *old, 600, 600, angle=angle)
					x, y = 600, 600
					axis, sign = ((1, 1), (0, -1), (1, -1), (0, 1))[q]
					before = (x, y)[axis] + sign*old[0]
					n.act('Player_Resize', who, {UC_M68K_REG_D0: new[0]<<8|new[1]})
					point = (n.get(who, 'obX', 2), n.get(who, 'obY', 2))
					assert point[axis] + sign*new[0] == before, (q, who, old, new, point)
					assert point[1-axis] == 600
					assert n.get(who, 'obXSub', 2) == 0x3579 and n.get(who, 'obYSub', 2) == 0x2468
					assert n.get(who, 'obHeight', 2) == new[0]<<8|new[1]
					counts['anchors'] += 1

	# A 16-pixel shaft admits mini standing/rolling bodies with margin. A wider
	# actor must still hit the walls; vertical speed must not create lateral pull.
	geometry([0xF001 if x<4 or x>=5 else 0 for y in range(8) for x in range(8)])
	for who in actors:
		for h, w in ((10, 5), (8, 5), (12, 3), (19, 9)):
			for vy in (-0x600, 0x600):
				for path in (12, 14):
					actor(who, h, w, 584, 560, path=path, status=2)
					n.put(who, 'obVelY', vy, 2)
					n.act('Sonic_DoLevelCollision' if who == 'v_player' else 'Tails_DoLevelCollision', who)
					if w <= 5:
						assert (n.get(who, 'obX', 2), n.get(who, 'obY', 2)) == (584, 560)
						assert n.get(who, 'obVelY', 2) == vy&65535
					else:
						assert n.get(who, 'obX', 2) != 584
					counts['shafts'] += 1

	# An overlap at one head corner of a vertical wall used to send the actor
	# down by up to 32 pixels. Run the real landing callbacks for both slots.
	def air(who, vx, vy):
		n.put(who, 'obVelX', vx&65535, 2)
		n.put(who, 'obVelY', vy&65535, 2)
		n.act('Sonic_DoLevelCollision' if who == 'v_player' else 'Tails_DoLevelCollision', who)
		assert (n.get(who, 'obXSub', 2), n.get(who, 'obYSub', 2)) == (0x3579, 0x2468)
		return tuple(n.get(who, field, 2) for field in ('obX', 'obY', 'obVelX', 'obVelY'))

	for q in (1, 3):
		plane(q)
		for who, (h, w), path, phase, toward in product(actors, shapes, (12, 14), range(16), (False, True)):
			direction = 1 if q == 3 else -1
			x, _ = center(q, w+1, -3)
			y = 544+phase
			actor(who, h, w, x, y, path=path, status=2)
			vx = direction*(0x600 if toward else -0x600)
			result = air(who, vx, -0x100)
			assert result == (x-direction*3, y, 0 if toward else vx&65535, 0xFF00), (
				'wall contact', q, who, h, w, phase, toward, result)
			assert n.get(who, 'obStatus')&2
			counts['air_walls'] += 1

	# Deep contacts with both feet below a top-only floor must not teleport
	# the actor onto it when horizontal speed is the larger component.
	for q in (0, 2):
		for who, (h, w), path, vx in product(actors, shapes, (12, 14), (-0x600, 0, 0x600)):
			for gap in (-10, -2, 3) if q == 0 else (-3, 3):
				# If the waist itself is below the floor, L/R/B solidity
				# also presents a wall. Isolate the deep foot probe on
				# top-only terrain in that case.
				masks = (0x1000, 0x4000) if q == 0 and -gap > h else (0x1000, 0x2000, 0x4000, 0x8000, 0xF000)
				for mask in masks:
					plane(q, mask)
					x, y = center(q, h, gap)
					actor(who, h, w, x, y, path=path, status=2)
					vy = 0x100 if q == 0 else -0x100
					result = air(who, vx, vy)
					hit = bool(mask & (1 << (path+(q == 2)))) and -9 <= gap < 0
					delta = gap if q == 0 else -gap
					assert result == (x, y+delta if hit else y, vx&65535, 0 if hit else vy&65535), (
						'air plane', q, who, h, w, path, vx, gap, mask, result)
					assert bool(n.get(who, 'obStatus')&2) == (q == 2 or not hit)
					counts['air_planes'] += 1

	# Reflect one real 45-degree floor profile in both axes. Independently
	# rasterize its columns to find the first contacting foot or head sensor.
	index = 197
	column = bytes(n.cpu.mem_read(s['ColArray1']+index*16, 16))
	angle = n.cpu.mem_read(s['AngleMap']+index, 1)[0]
	assert angle == 0x20 and column == bytes(range(16, 0, -1))
	n.cpu.mem_write(0x3E0002, bytes((index, index)))
	for flip, who, (h, w), path in product(range(4), actors, shapes, (12, 14)):
		up = bool(flip&2)
		# Each foot/head sees a different phase of the same ramp tile.
		geometry([(0xF001 | flip << 10) if y == 4 else 0 for y in range(8) for x in range(8)])
		x = 600
		def edge(sensor):
			col = sensor%16
			height = column[15-col if flip&1 else col]
			return 576+height if up else 576+16-height
		edges = (edge(x-w), edge(x+w))
		y = max(edges)+h if up else min(edges)-h-1
		actor(who, h, w, x, y+(-2 if up else 2), path=path, status=2)
		result = air(who, 0, -0x500 if up else 0x500)
		assert result[:2] == (x, y), ('mirrored slope', flip, who, h, w, path, result, y)
		counts['air_slopes'] += 1
	n.cpu.mem_write(0x3E0002, b'\xff\xff')

	# A flat contact within an ongoing wave must not become a launch lip.
	# Both feet currently see level ground, but the next foot span curves down.
	n.cpu.mem_write(0x3E0004, bytes((0xC5, 0xC5)))
	for direction in (-1, 1):
		column = 5 if direction > 0 else 4
		geometry([0xF002 | (0x400 if direction < 0 else 0) if y == 4 and x == column
			else 0xF001 if y >= 4 else 0 for y in range(8) for x in range(8)])
		for who, (h, w), path, speed in product(actors, shapes, (12, 14), (0x600, 0x900)):
			x = 591-w if direction > 0 else 592+w
			angle = 0xE0 if direction > 0 else 0x20
			actor(who, h, w, x, 575-h, angle=angle, path=path)
			n.put(who, 'stick_to_convex', 0)
			n.put(who, 'obVelX', direction*speed&65535, 2)
			n.put(who, 'obVelY', -speed&65535, 2)
			n.act('AnglePos', who)
			assert not n.get(who, 'obStatus')&2, ('continuing wave', who, h, w, direction, speed)
			assert (n.get(who, 'obX', 2), n.get(who, 'obY', 2)) == (x, 575-h)
			assert (n.get(who, 'obVelX', 2), n.get(who, 'obVelY', 2)) == (direction*speed&65535, -speed&65535)
			counts['continuing_curves'] += 1
	n.cpu.mem_write(0x3E0004, b'\xff\xff')

	# A high-speed ray in completely empty terrain must never mistake the
	# empty-distance sentinel for a surface, at any tile phase or orientation.
	geometry([0]*64)
	for who, (h, w), path, q, speed, phase in product(actors, shapes, (12, 14),
			range(4), (0xFC0, 0x1000, 0x1080, 0x1100, 0x1800, 0x2400, 0x4000), range(16)):
		x, y = 560+phase, 600+phase
		vx, vy = ((0, speed), (-speed, 0), (0, -speed), (speed, 0))[q]
		actor(who, h, w, x, y, path=path, status=2)
		result = air(who, vx, vy)
		assert result == (x, y, vx&65535, vy&65535), ('empty sweep', who, h, w, path, q, speed, phase, result)
		assert n.get(who, 'obStatus')&2
		counts['air_empty'] += 1

	# Real two-pixel wall profile, reflected horizontally. Side correction
	# must happen before head probes can reinterpret a crossed strip as a roof.
	index = 0xAE
	assert bytes(n.cpu.mem_read(s['ColArray2']+index*16, 16)) == bytes([2])*16
	n.cpu.mem_write(0x3E0002, bytes((index, index)))
	for direction, mask in product((-1, 1), (0x1000, 0x2000, 0x4000, 0x8000, 0xF000)):
		geometry([mask|1|(0x400 if direction < 0 else 0) if x == 4 else 0
			for y in range(8) for x in range(8)])
		for who, (h, w), path, speed, vy, depth in product(actors, shapes, (12, 14),
				(0x100, 0x180, 0x600, 0x2400), (-0x100, 0, 0x100), (0, 1, 2, 3, 4, 16, 24, 40)):
			step = (speed+255)//256
			if 2 < depth <= 2*w+3 and depth > step:
				continue  # the fixture would already begin embedded in the strip
			baseline = 590-w-2 if direction > 0 else 578+w+1
			x, y = baseline+direction*depth, 560
			actor(who, h, w, x, y, path=path, status=2)
			result = air(who, direction*speed, vy)
			hit = bool(mask & (1 << (path+1))) and 0 < depth <= max(2, step)
			assert (result[0], result[2]) == (baseline if hit else x, 0 if hit else direction*speed&65535), (
				'thin wall', who, h, w, path, direction, mask, speed, vy, depth, result)
			if hit:
				assert (result[1], result[3]) == (y, vy&65535), ('wall became roof', direction, depth, result)
			counts['air_thin_walls'] += 1

	# Reflect the one-pixel floor into a roof. Upward velocity is the value
	# after the normal gravity update; the previous movement includes that step.
	index = 2
	n.cpu.mem_write(0x3E0002, bytes((index, index)))
	for mask in (0x1000, 0x2000, 0x4000, 0x8000, 0xF000):
		geometry([mask|0x801 if y == 4 else 0 for y in range(8) for x in range(8)])
		for who, (h, w), path, vx, vy, depth in product(actors, shapes, (12, 14),
				(-0x600, 0, 0x600), (-0x100, -0x180, -0x600, -0xFC0, -0x2400), (0, 1, 2, 4, 8, 16, 24, 40)):
			x, y = 560, 577+h-depth
			actor(who, h, w, x, y, path=path, status=2)
			result = air(who, vx, vy)
			step = (-vy+s['Player_AirGravity']+255)//256
			hit = bool(mask & (1 << (path+1))) and 0 < depth <= step
			expected = (x, 577+h if hit else y, vx&65535, 0 if hit else vy&65535)
			assert result == expected, ('thin ceiling', who, h, w, path, mask, vx, vy, depth, result, expected)
			assert n.get(who, 'obStatus')&2
			counts['air_thin_ceilings'] += 1
	n.cpu.mem_write(0x3E0002, b'\xff\xff')

	# Smooth normal changes through horizontal retain the original attachment,
	# even with substantial upward speed. They are not discontinuous ramp lips.
	plane(0)
	for who, (h, w), path, angle, speed in product(actors, shapes, (12, 14),
			(*range(2, 32, 2), *range(226, 256, 2)), (0x600, 0x900)):
		x, y = center(0, h, 0)
		actor(who, h, w, x, y, angle=angle, path=path)
		n.put(who, 'stick_to_convex', 0)
		n.put(who, 'obVelX', speed if angle > 128 else -speed&65535, 2)
		n.put(who, 'obVelY', -speed&65535, 2)
		n.act('AnglePos', who)
		assert not n.get(who, 'obStatus')&2, ('smooth normal', who, h, w, path, angle, speed)
		assert n.get(who, 'obAngle') == 0
		counts['smooth_normals'] += 1

	# A one-pixel floor occupies the last row of its tile. Falling feet can
	# pass directly into the empty tile below, including with miniature radii.
	# Only a surface crossed on this downward step may supply the landing.
	index = 2
	assert bytes(n.cpu.mem_read(s['ColArray1']+index*16, 16)) == bytes([1])*16
	n.cpu.mem_write(0x3E0002, bytes((index, index)))
	for mask in (0x1000, 0x2000, 0x4000, 0x8000, 0xF000):
		geometry([mask|1 if y == 4 else 0 for y in range(8) for x in range(8)])
		for who, (h, w), path, vx, vy, depth in product(actors,
				((19, 9), (14, 7), (10, 5), (8, 5)), (12, 14),
				(-0x600, 0, 0x600), (0x100, 0x180, 0xFC0, 0x1800, 0x2400, 0x4000), (-2, 0, 1, 2, 4, 16, 20, 24, 40, 64)):
			x, floor = 600, 591
			y = floor-h-1+depth
			actor(who, h, w, x, y, path=path, status=2)
			result = air(who, vx, vy)
			step = (vy+255)//256
			hit = bool(mask & (1 << path)) and 0 < depth <= step
			expected = (x, floor-h-1 if hit else y, vx&65535, 0 if hit else vy)
			assert result == expected, ('thin floor', who, h, w, path, mask, vx, vy, depth, result, expected)
			assert bool(n.get(who, 'obStatus')&2) != hit
			counts['air_thin_floors'] += 1
	n.cpu.mem_write(0x3E0002, b'\xff\xff')

	# When a miss spans several isolated strips, use the first real surface
	# along the travelled segment, not a later strip or an empty sentinel.
	n.cpu.mem_write(0x3E0002, bytes((2, 2)))
	for ceiling in (False, True):
		geometry([0xF001 | (0x800 if ceiling else 0) if y in (3, 4) else 0
			for y in range(8) for x in range(8)])
		for who, (h, w), path in product(actors, shapes, (12, 14)):
			x = 560
			y = 553+h if ceiling else 610-h
			vy = -0x2400 if ceiling else 0x2400
			actor(who, h, w, x, y, path=path, status=2)
			result = air(who, 0, vy)
			expected = (x, 577+h if ceiling else 574-h, 0, 0)
			assert result == expected, ('first swept surface', who, h, w, path, ceiling, result, expected)
			counts['air_stacked'] += 1
	n.cpu.mem_write(0x3E0002, b'\xff\xff')

	# The supporting surface becomes horizontal while the incoming motion is
	# still uphill. Gravity may hold a very small upward component; larger
	# components must leave with their original velocity and angle. Continuing
	# diagonal surfaces and the disc override retain contact at the same speeds.
	plane(0)
	for who, (h, w), path, stick, water, vy in product(actors, shapes, (12, 14),
			(0, 1), (False, True), (-0x600, -0x101, -57, -56, -17, -16, -1, 0, 0x600)):
		x, y = center(0, h, 0)
		actor(who, h, w, x, y, angle=0xE0, path=path, status=64 if water else 0)
		n.put(who, 'stick_to_convex', stick)
		n.put(who, 'obVelX', 0x675, 2)
		n.put(who, 'obVelY', vy&65535, 2)
		n.act('AnglePos', who)
		gravity = s['Player_WaterGravity' if water else 'Player_AirGravity']
		leave = not stick and vy < -gravity
		assert bool(n.get(who, 'obStatus')&2) == leave, ('crest release', who, h, w, path, stick, water, vy)
		assert n.get(who, 'obAngle') == (0xE0 if leave else 0)
		assert (n.get(who, 'obVelX', 2), n.get(who, 'obVelY', 2)) == (0x675, vy&65535)
		assert bytes(n.sub.mem_read(s['MCD_TerrainObject_Sub']+s['obVelY'], 2)) == struct.pack('>h', vy)
		counts['crest_release'] += 1

	# The same upward motion on a continuous 45-degree floor must stay
	# attached. Lay actual diagonal profiles across their matching tile rows.
	index = 0xC5
	assert bytes(n.cpu.mem_read(s['ColArray1']+index*16, 16)) == bytes(range(16, 0, -1))
	n.cpu.mem_write(0x3E0002, bytes((index, index)))
	for direction in (-1, 1):
		geometry([0xF001 | (0x400 if direction > 0 else 0)
			if y == (7-x if direction > 0 else x)
			else 0xF002 if y > (7-x if direction > 0 else x) else 0
			for y in range(8) for x in range(8)])
		for who, (h, w), path, speed in product(actors, shapes, (12, 14), (0x600, 0x900)):
			x = 560
			floor = 1151-x-w if direction > 0 else x-w
			angle = 0xE0 if direction > 0 else 0x20
			actor(who, h, w, x, floor-h-1, angle=angle, path=path)
			n.put(who, 'stick_to_convex', 0)
			n.put(who, 'obVelX', direction*speed&65535, 2)
			n.put(who, 'obVelY', -speed&65535, 2)
			n.act('AnglePos', who)
			assert not n.get(who, 'obStatus')&2, ('continuing incline', who, h, w, direction, speed)
			assert n.get(who, 'obAngle') == angle
			assert (n.get(who, 'obVelX', 2), n.get(who, 'obVelY', 2)) == (direction*speed&65535, -speed&65535)
			counts['inclines'] += 1
	n.cpu.mem_write(0x3E0002, b'\xff\xff')

	# Probe growth toward a roof/wall from both a fitting compact pose and an
	# oversized proposed pose. No actor mutation is allowed on the rejected query.
	for support in range(4):
		opposite = (support+2)%4
		plane(opposite)
		for who in actors:
			for path in (12, 14):
				for current, new, margin in (((8, 5), (10, 5), 1), ((8, 5), (10, 5), -1),
					((14, 7), (19, 9), 1), ((14, 7), (19, 9), -1)):
					x, y = center(opposite, new[0], margin)
					# Invert the desired support-preserving resize to obtain the old
					# center, then query the independent obstacle at the destination.
					axis, sign = ((1, 1), (0, -1), (1, -1), (0, 1))[support]
					point = [x, y]
					point[axis] -= sign*(current[0]-new[0])
					actor(who, *current, *point, angle=support*64, path=path)
					n.act('Player_ResizeRoom', who, {UC_M68K_REG_D0: new[0]<<8|new[1]})
					assert bool(n.cpu.reg_read(UC_M68K_REG_D1)&0x8000) == (margin<0)
					assert [n.get(who, 'obX', 2), n.get(who, 'obY', 2)] == point
					assert n.get(who, 'obHeight', 2) == current[0]<<8|current[1]
					counts['growth'] += 1
	# The destination head can be past a thin obstruction and in empty space.
	# Growing must test the whole outward expansion, independently of velocity.
	profiles = (2, 0xAE, 2, 0xAE)
	for q, who, path, (old, new), masks in product(range(4), actors, (12, 14),
			(((14, 7), (19, 9)), ((14, 7), (15, 9)), ((8, 5), (10, 5)),
			((10, 5), (19, 9)), ((10, 5), (15, 9))), ((0, 0), (1, 1), (2, 2), (3, 0), (0, 3))):
		index = profiles[q]
		n.cpu.mem_write(0x3E0002, bytes((index, index)))
		mask = masks[0]<<12 | masks[1]<<14
		flip = 0x400 if q == 1 else 0x800 if q == 2 else 0
		geometry([mask|flip|1 if (y == 4 if not q&1 else x == 4) else 0
			for y in range(8) for x in range(8)])
		travel = 2*(new[0]-old[0])
		for gap in (0, 1, travel//2, travel-1, travel, travel+1, 32):
			x, y = ((560, 590-old[0]-gap), (578+old[0]+gap, 560),
				(560, 577+old[0]+gap), (589-old[0]-gap, 560))[q]
			actor(who, *old, x, y, angle=((q+2)%4)*64, path=path)
			n.act('Player_ResizeRoom', who, {UC_M68K_REG_D0: new[0]<<8|new[1]})
			blocked = bool(n.cpu.reg_read(UC_M68K_REG_D1)&0x8000)
			expected = bool(masks[(path-12)//2]&2) and gap < travel
			assert blocked == expected, ('thin growth', q, who, path, old, new, masks, gap, blocked)
			assert (n.get(who, 'obX', 2), n.get(who, 'obY', 2)) == (x, y)
			assert n.get(who, 'obXSub', 2) == 0x3579 and n.get(who, 'obYSub', 2) == 0x2468
			assert n.get(who, 'obHeight', 2) == old[0]<<8|old[1]
			counts['growth_thin'] += 1
	n.cpu.mem_write(0x3E0002, b'\xff\xff')

	# Stopping beside a wall must allow the wider upright body to fit. A real
	# low roof, or the opposite wall in a narrow shaft, must still keep a duck.
	for who, path, (stand, roll, width, ball_width), direction, low_roof in product(
			actors, (12, 14), ((19, 14, 9, 7), (15, 14, 9, 7), (10, 8, 5, 5)),
			(-1, 1), (False, True)):
		geometry([0xF001 if y >= 6 or (x < 4 if direction < 0 else x >= 4)
			or (low_roof and y < 4) else 0 for y in range(8) for x in range(8)])
		x, y = 576-direction*(ball_width+1), 607-roll
		if direction < 0:
			x -= 1
		actor(who, roll, ball_width, x, y, path=path, status=4)
		n.put(who, 'default_y_radius', stand)
		n.put(who, 'default_x_radius', width)
		n.act('Player_StopRolling', who)
		blocked = low_roof and 2*stand > 31
		assert n.get(who, 'obAnim') == s['AniIDSonAni_Duck' if blocked else 'AniIDSonAni_Wait']
		assert not n.get(who, 'obStatus')&4
		assert n.get(who, 'obY', 2)+n.get(who, 'obHeight') == 607
		assert abs(n.get(who, 'obX', 2)-x) <= width-ball_width+1
		if blocked:
			assert n.get(who, 'obX', 2) == x
		else:
			assert (n.get(who, 'obX', 2)+width < 576 if direction > 0
				else n.get(who, 'obX', 2)-width >= 576)
		assert n.get(who, 'obXSub', 2) == 0x3579 and n.get(who, 'obYSub', 2) == 0x2468
		counts['roll_wall'] += 1
	# Even a growth spanning more than one tile must remain clear in empty
	# terrain at every sensor phase. Empty distances are not physical surfaces.
	geometry([0]*64)
	for who, path, q, phase, (old, new) in product(actors, (12, 14), range(4), range(16),
			(((14, 7), (19, 9)), ((10, 5), (19, 9)), ((8, 5), (10, 5)))):
		actor(who, *old, 560+phase, 600+phase, angle=q*64, path=path)
		n.act('Player_ResizeRoom', who, {UC_M68K_REG_D0: new[0]<<8|new[1]})
		assert not n.cpu.reg_read(UC_M68K_REG_D1)&0x8000, ('empty growth', who, path, q, phase, old, new)
		counts['growth_empty'] += 1

	# Full-size bodies cannot stand in the sixteen-pixel shaft even after a
	# side-wall correction trial. Its failed trial must leave the center alone.
	geometry([0xF001 if y >= 6 or x < 4 or x >= 5 else 0 for y in range(8) for x in range(8)])
	for who, path, stand in product(actors, (12, 14), (19, 15)):
		actor(who, 14, 7, 584, 593, path=path, status=4)
		n.put(who, 'default_y_radius', stand)
		n.put(who, 'default_x_radius', 9)
		n.act('Player_StopRolling', who)
		assert n.get(who, 'obAnim') == s['AniIDSonAni_Duck']
		assert n.get(who, 'obX', 2) == 584
		counts['roll_wall'] += 1

	# Down on landing must not test an unnecessary standing pose, turn the
	# duck into an attack or move the feet. Check a shaft that fits only a ball.
	for who, path, stand in product(actors, (12, 14), (19, 15)):
		actor(who, 14, 7, 584, 593, path=path, status=6)
		n.put(who, 'default_y_radius', stand)
		n.put(who, 'default_x_radius', 9)
		n.put(who, 'jumping', 1)
		pad = 'v_jpadholdlogical' + ('2' if who == 'v_player2' else '')
		n.write(pad, s['btnDn'])
		n.act('Player_ResetOnFloor2', who)
		n.write(pad, 0)
		assert n.get(who, 'obAnim') == s['AniIDSonAni_Duck']
		assert not n.get(who, 'obStatus') & 6 and not n.get(who, 'player_unfolding')
		assert n.get(who, 'obHeight', 2) == 0x0E07 and n.get(who, 'obY', 2) == 593
		counts['duck'] += 1

	# A held duck can fit closer to either wall. Keep its X and camera look
	# while Down is held, then make the standing correction once on release.
	for who, path, stand, direction in product(actors, (12, 14), (19, 15), (-1, 1)):
		plane(1 if direction < 0 else 3)
		x = 576+7 if direction < 0 else 575-7
		actor(who, 14, 7, x, 600, path=path, status=8)
		n.put(who, 'default_y_radius', stand)
		n.put(who, 'default_x_radius', 9)
		n.put(who, 'obAnim', s['AniIDSonAni_Duck'])
		n.put(who, 'player_unfolding', 0)
		n.put(who, 'scroll_delay_counter', s['Camera_LookDelay']-1)
		n.write('Camera_Y_pos_bias', s['Camera_LookCenter'], 2)
		n.act('Player_KeepDuckUnderRoof', who, {UC_M68K_REG_D0: s['btnDn']})
		assert n.get(who, 'obX', 2) == x and not n.get(who, 'player_unfolding'), (who, path, direction)
		pan = s['Camera_LookPanSpeed'] if who == 'v_player' else 0
		assert n.read('Camera_Y_pos_bias', 2) == s['Camera_LookCenter']-pan
		n.act('Player_KeepDuckUnderRoof', who, {UC_M68K_REG_D0: 0})
		assert n.get(who, 'player_unfolding') and n.get(who, 'obX', 2) == x-direction*3
		assert n.get(who, 'obY', 2) == 614-stand and n.get(who, 'obHeight', 2) == stand<<8 | 9
		counts['roll_wall'] += 1

	# Compact bodies and their touch rectangles share the same foot anchor.
	# In particular, Tails's touch area must end above his feet after ducking.
	geometry([0]*64)
	for who, (stand, width, roll, ball_width), q in product(actors,
			((19, 9, 14, 7), (15, 9, 14, 7), (10, 5, 8, 5)), range(4)):
		actor(who, stand, width, 560, 600, angle=q*64)
		n.act('Player_EnterDuck', who)
		delta = stand-roll
		x, y = ((560, 600+delta), (560-delta, 600), (560, 600-delta), (560+delta, 600))[q]
		assert n.get(who, 'obHeight', 2) == roll<<8 | ball_width
		assert n.get(who, 'obX', 2) == x and n.get(who, 'obY', 2) == y
		assert n.get(who, 'obXSub', 2) == 0x3579 and n.get(who, 'obYSub', 2) == 0x2468
		assert not n.get(who, 'obStatus') & 4
		n.act('Player_TouchBounds', who)
		bounds = tuple(n.cpu.reg_read(reg) & 0xFFFF for reg in
			(UC_M68K_REG_D2, UC_M68K_REG_D3, UC_M68K_REG_D4, UC_M68K_REG_D5))
		assert bounds == ((x-5, y-5, 10, 12) if stand == 10 else (x-8, y-9, 16, 20)), bounds
		n.act('Player_KeepDuckUnderRoof', who, {UC_M68K_REG_D0: 0})
		assert n.get(who, 'obHeight', 2) == stand<<8 | width
		assert n.get(who, 'obX', 2) == 560 and n.get(who, 'obY', 2) == 600
		counts['duck'] += 1

	# A blocked roll exit must keep sweeping from the compact head on every retry.
	n.cpu.mem_write(0x3E0002, b'\x02\x02')
	geometry([0xF001 if y >= 6 else 0xF802 if y == 4 else 0 for y in range(8) for x in range(8)])
	for who, path in product(actors, (12, 14)):
		actor(who, 14, 7, 560, 593, path=path, status=4)
		n.put(who, 'default_y_radius', 19)
		n.put(who, 'default_x_radius', 9)
		n.act('Player_StopRolling', who)
		assert n.get(who, 'obAnim') == s['AniIDSonAni_Duck']
		for _ in range(8):
			n.act('Player_KeepDuckUnderRoof', who, {UC_M68K_REG_D0: 0})
			assert n.cpu.reg_read(UC_M68K_REG_D1)&0x8000
			assert n.get(who, 'obHeight', 2) == 0x0E07 and n.get(who, 'obY', 2) == 593
			assert n.get(who, 'obX', 2) == 560
		counts['roll_wall'] += 1
	# Grounded forward probes must find the first thin barrier crossed by
	# their projected contact point, on floors, walls and ceilings alike.
	for q, who, (h, w), path, masks in product(range(4), actors, shapes, (12, 14),
			((0, 0), (1, 1), (2, 2), (3, 0), (0, 3))):
		index = 0xAE if q&1 else 2
		n.cpu.mem_write(0x3E0002, bytes((index, index)))
		mask = masks[0]<<12 | masks[1]<<14
		flip = 0x400 if q == 1 else 0x800 if q == 2 else 0
		geometry([mask|flip|1 if (x == 4 if q&1 else y == 4) else 0
			for y in range(8) for x in range(8)])
		for speed, gap in product((0x180, 0x600, 0x900, 0x1000, 0x2400, 0x4000),
				(0, 1, 3, 7, 16, 40, 64)):
			reach = w+1
			x, y = ((560, 590-reach-gap), (578+reach+gap, 560),
				(560, 577+reach+gap), (589-reach-gap, 560))[q]
			vx, vy = ((0, speed), (-speed, 0), (0, -speed), (speed, 0))[q]
			actor(who, h, w, x, y, angle=0 if q&1 else 0xC0, path=path)
			n.put(who, 'obVelX', vx, 2)
			n.put(who, 'obVelY', vy, 2)
			n.write('MCD_MainToken', 0x1357, 2)
			n.act('CalcRoomInFront', who, {UC_M68K_REG_D0: q*64, UC_M68K_REG_D7: 0x24681357})
			result = (n.cpu.reg_read(UC_M68K_REG_D1)+32768)%65536-32768
			fraction = 0x3579 if q&1 else 0x2468
			motion = vx if q&1 else vy
			step = abs((fraction+(motion<<8))//65536)
			crossed = bool(masks[(path-12)//2]&2) and step > gap
			assert (result < 0) == crossed, ('forward thin', q, who, h, w, path, masks, speed, gap, step, result)
			if crossed:
				assert result == gap-step, ('forward depth', q, speed, gap, result, step)
			assert n.cpu.reg_read(UC_M68K_REG_D2)&255 == q*64
			assert n.cpu.reg_read(UC_M68K_REG_D7) == 0x24681357
			assert n.read('MCD_MainToken', 2) == 0x1357
			assert (n.get(who, 'obX', 2), n.get(who, 'obY', 2)) == (x, y)
			assert n.get(who, 'obXSub', 2) == 0x3579 and n.get(who, 'obYSub', 2) == 0x2468
			counts['forward_thin'] += 1
	n.cpu.mem_write(0x3E0002, b'\xff\xff')

	geometry([0]*64)
	for q, who, (h, w), path, speed, phase in product(range(4), actors, shapes, (12, 14),
			(0xFC0, 0x1800, 0x2400, 0x4000), range(16)):
		x, y = 560+phase, 600+phase
		vx, vy = ((0, speed), (-speed, 0), (0, -speed), (speed, 0))[q]
		actor(who, h, w, x, y, angle=0 if q&1 else 0xC0, path=path)
		n.put(who, 'obVelX', vx, 2)
		n.put(who, 'obVelY', vy, 2)
		n.act('CalcRoomInFront', who, {UC_M68K_REG_D0: q*64})
		assert not n.cpu.reg_read(UC_M68K_REG_D1)&0x8000, ('forward empty', q, who, h, w, path, speed, phase)
		counts['forward_empty'] += 1
	# A missed ray must never call the player's landing callback with a stale
	# floor/wall/ceiling angle. The old false landing unfolded a ball in empty
	# space and could cancel horizontal speed while giving it a running pose.
	geometry([0]*64)
	# A disc's force-attachment flag can extend reach to real terrain, but an
	# empty primary/neighbor pair must detach without moving the actor by the
	# empty scan's distance. Cover all quadrant seams and arbitrary live radii.
	for who, (h, w), path, angle in product(actors, shapes, (12, 14), range(256)):
		x, y = 600+angle%16, 600+(angle//16)%16
		actor(who, h, w, x, y, angle=angle, path=path)
		n.put(who, 'stick_to_convex', 1)
		n.put(who, 'obVelX', 0x678, 2)
		n.put(who, 'obVelY', -0x3AB, 2)
		n.act('AnglePos', who)
		assert n.get(who, 'obStatus') & 2, ('convex empty', who, h, w, path, angle)
		assert tuple(n.get(who, f, z) for f, z in (('obX', 2), ('obY', 2),
			('obXSub', 2), ('obYSub', 2), ('obAngle', 1), ('obVelX', 2), ('obVelY', 2))) == (
			x, y, 0x3579, 0x2468, angle, 0x678, -0x3AB & 65535)
		n.put(who, 'stick_to_convex', 0)
		counts['convex_empty'] += 1
	for who, miniature, path, cached, vx, vy in product(actors, (False, True),
			(12, 14), (0, 0x40, 0x80, 0xC0), (-0x600, 0x600), (0x1000, 0x1080, 0x1100, 0x2400, 0x4000)):
		h, w = (8, 5) if miniature else (14, 7)
		stand = 10 if miniature else 15 if who == 'v_player2' else 19
		actor(who, h, w, 600, 608-h, path=path, status=6)
		for field, value, size in (('default_y_radius', stand, 1),
			('default_x_radius', 5 if miniature else 9, 1), ('jumping', 1, 1),
			('obVelX', vx, 2), ('obVelY', vy, 2), ('obInertia', vx, 2)):
			n.put(who, field, value, size)
		n.write('Primary_Angle', cached)
		n.write('Secondary_Angle', cached)
		routine = 'Tails_DoLevelCollision' if who == 'v_player2' else 'Sonic_DoLevelCollision'
		n.act(routine, who)
		assert tuple(n.get(who, f, z) for f, z in (('obVelX', 2), ('obVelY', 2),
			('obInertia', 2), ('obAngle', 1), ('obStatus', 1), ('obAnim', 1),
			('jumping', 1), ('obHeight', 1), ('obWidth', 1))) == (
			vx&65535, vy, vx&65535, 0, 6, s['AniIDSonAni_Roll'], 1, h, w), (who, miniature, path, cached, vx, vy)
		assert not n.read('MCD_SubFlags') & (1 << s['MCD_ServiceLanded'])
		counts['air_cached_angles'] += 1
	return counts


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	p.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	p.add_argument('--output', type=Path)
	args = p.parse_args()
	report = native_checks(args.rom, args.listing)
	print(report)
	if args.output:
		args.output.parent.mkdir(parents=True, exist_ok=True)
		args.output.write_text(json.dumps(report, indent=2)+'\n')


if __name__ == '__main__':
	main()
