#!/usr/bin/env python3
"""Execute running-disc capture, ownership and orbit math in the assembled ROM.

The native fixture checks exact ellipse boundaries and both actor slots. It
does not replace the live terrain/lap checks in check_sbz_discs.py.
"""
from itertools import product
from math import isqrt
from pathlib import Path
import argparse
import json
import subprocess

from native_test_core import Native, UC_M68K_REG_A1, UC_M68K_REG_A3
from object_layout import decode, legacy_disc_subtype

ROOT = Path(__file__).resolve().parents[1]


def main():
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	parser.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	parser.add_argument('--output', type=Path)
	parser.add_argument('--before-ref', help='Audit settings against a pre-size-format Git revision')
	args = parser.parse_args()
	m = Native(args.rom, args.listing)
	m.start()
	s = m.s
	disc = s['v_objspace'] + 8*s['object_size']
	other = disc + s['object_size']
	center = (0x300, 0x400)
	actors = [s['v_player'], s['v_player2']]
	actor_data = [bytes(m.cpu.mem_read(actor & 0xFFFFFF, s['object_size'])) for actor in actors]
	counts = dict(shapes=0, capture=0, release=0, speeds=0, orbit=0, overlap=0, placements=0)

	def reset_actor(index, dx=0, dy=0, airborne=False, inertia=0x200):
		actor = actors[index]
		m.cpu.mem_write(actor & 0xFFFFFF, actor_data[index])
		for field, value, size in [('obX', center[0]+dx, 2), ('obY', center[1]+dy, 2),
				('obStatus', 2 if airborne else 0, 1), ('obInertia', inertia & 0xFFFF, 2),
				('stick_to_convex', 0, 1)]:
			m.put(actor, field, value, size)
		return actor

	def initialize(subtype, obj=disc):
		for index in range(2):
			reset_actor(index, -0x200, -0x200)
		m.cpu.mem_write(obj & 0xFFFFFF, bytes(s['object_size']))
		for field, value, size in [('code', s['SMZ_RunningDisc'], 4),
				('obX', center[0], 2), ('obY', center[1], 2), ('obSubtype', subtype | 0x100, 2)]:
			m.put(obj, field, value, size)
		m.write('Camera_X_pos', center[0]-160, 2)
		m.write('Camera_X_pos_coarse_back', (center[0]-160) & ~127, 2)
		m.act('SMZ_Disc_Main', obj)
		assert m.get(obj, 'code') == s['SMZ_Disc_Hidden']
		return obj

	def contact(index, obj=disc, label='SMZ_Disc_MoveSonic'):
		flag = obj+s['SMZ_disc_sonic_attached']+index
		m.act(label, obj, {UC_M68K_REG_A1: actors[index], UC_M68K_REG_A3: flag})
		return bool(m.cpu.mem_read(flag & 0xFFFFFF, 1)[0])

	# All 256 size pairs, including the 16px and 256px limits. Sample both
	# sides of the ellipse at each eighth-axis cut and the bounding rectangle.
	for xsize, ysize in product(range(16), repeat=2):
		rx, ry = (xsize+1)*8, (ysize+1)*8
		initialize((xsize << 4) | ysize)
		assert m.get(disc, 'SMZ_disc_radius_x') == rx
		assert m.get(disc, 'SMZ_disc_radius_y') == ry
		counts['shapes'] += 1
		points = {(0, 0), (rx-1, ry-1), (-rx, -ry), (rx+1, 0), (0, ry+1)}
		for x in sorted({rx*i//8 for i in range(9)}):
			y = isqrt(ry*ry*(rx*rx-x*x)//(rx*rx))
			for sx, sy, offset in product((-1, 1), (-1, 1), (-1, 0, 1)):
				points.add((sx*x, sy*(y+offset)))
		for y in sorted({ry*i//8 for i in range(9)}):
			x = isqrt(rx*rx*(ry*ry-y*y)//(ry*ry))
			for sx, sy, offset in product((-1, 1), (-1, 1), (-1, 0, 1)):
				points.add((sx*(x+offset), sy*y))
		for index, (dx, dy) in product(range(2), sorted(points)):
			actor = reset_actor(index, dx, dy)
			m.put(disc, 'SMZ_disc_sonic_attached', 0, 2)
			inside = dx*dx*ry*ry + dy*dy*rx*rx < rx*rx*ry*ry
			attached = contact(index)
			assert attached == inside, ('ellipse', rx, ry, index, dx, dy, attached)
			assert m.get(actor, 'stick_to_convex') == (m.get(disc, 'SMZ_disc_owner') if inside else 0)
			assert m.get(actor, 'obInertia', 2) == (0x400 if inside else 0x200)
			counts['capture'] += 1

	# Signed rotation nibble keeps the original clockwise/counterclockwise
	# speed limits, independently of dimensions, spot visibility and spare bits.
	for speed, index in product(range(-8, 8), range(2)):
		initialize(((speed & 15) << 12) | 0xE88)
		assert m.get(disc, 'SMZ_disc_spot_speed', 2) == (speed*0x80 & 0xFFFF)
		for inertia in (-0x2000, -0xF00, -0x400, -1, 0, 1, 0x400, 0xF00, 0x2000):
			actor = reset_actor(index, inertia=inertia)
			m.put(disc, 'SMZ_disc_sonic_attached', 0, 2)
			assert contact(index)
			expected = max(-0xF00, min(-0x400, inertia)) if speed < 0 else min(0xF00, max(0x400, inertia))
			assert m.get(actor, 'obInertia', 2) == expected & 0xFFFF
			counts['speeds'] += 1

	for sizes, index, reason in product((0, 0x88, 0xF8, 0x8F, 0xFF), range(2), ('air', 'outside', 'hurt', 'dead', 'removed')):
		initialize(sizes)
		actor = reset_actor(index)
		assert contact(index)
		if reason == 'air': m.put(actor, 'obStatus', 2)
		elif reason == 'outside': m.put(actor, 'obX', center[0]+256, 2)
		elif reason == 'removed': m.put(actor, 'code', 0, 4)
		else: m.put(actor, 'obRoutine', 4 if reason == 'hurt' else 6)
		assert not contact(index)
		assert not m.get(actor, 'stick_to_convex')
		counts['release'] += 1

	# Different sizes/directions may overlap. Keep the current owner's speed,
	# and never erase a replacement token from a stale attachment or unload.
	initialize(0xF8)
	initialize(0x808F, other)
	for index in range(2):
		actor = reset_actor(index)
		assert contact(index)
		assert not contact(index, other)
		assert m.get(actor, 'obInertia', 2) == 0x400
		m.put(actor, 'stick_to_convex', m.get(other, 'SMZ_disc_owner'))
		assert not contact(index, label='SMZ_Disc_DetachSonic')
		assert m.get(actor, 'stick_to_convex') == m.get(other, 'SMZ_disc_owner')
		assert contact(index, other)
		assert m.get(actor, 'obInertia', 2) == 0xFC00
		counts['overlap'] += 1
	m.write('Camera_X_pos', center[0]+0x400, 2)
	m.write('Camera_X_pos_coarse_back', center[0]+0x380, 2)
	m.act(m.get(other, 'code'), other)
	assert not m.get(other, 'code', 4)
	assert all(not m.get(actor, 'stick_to_convex') for actor in actors)
	counts['release'] += 1

	def sine(phase):
		return int.from_bytes(m.cpu.mem_read(s['Sine_Data']+(phase & 255)*2, 2), 'big', signed=True)
	for sizes, speed in product((0, 0x22, 0x66, 0x88, 0xF8, 0x8F, 0xFF), (-8, -1, 0, 1, 7)):
		initialize(sizes | ((speed & 15) << 12))
		rx, ry = ((sizes >> 4)+1)*8, ((sizes & 15)+1)*8
		ox, oy = max(0, rx//2-12), max(0, ry//2-12)
		for angle in range(256):
			initial = (angle << 8) | 0x7F
			updated = (initial+speed*0x80) & 0xFFFF
			m.put(disc, 'obAngle', initial, 2)
			m.act('SMZ_Disc_MoveSpot', disc)
			actual = tuple(m.get(disc, field, 2) for field in ('obX', 'obY'))
			expected = (center[0]+sine((updated >> 8)+64)*ox//256,
				center[1]+sine(updated >> 8)*oy//256)
			assert actual == expected and m.get(disc, 'obAngle', 2) == updated, (sizes, speed, angle, actual, expected)
			counts['orbit'] += 1

	if args.before_ref:
		for name in ('SMZ_2.bin', 'LV0F_2.bin'):
			path = 'level/objects/'+name
			before = decode(subprocess.check_output(['git', 'show', args.before_ref+':'+path], cwd=ROOT))
			after = decode((ROOT/path).read_bytes())
			assert len(before) == len(after)
			for old, new in zip(before, after):
				if old[2] == 0xA1:
					assert new[0] == old[0] and new[2:4] == old[2:4]
					assert new[4] == legacy_disc_subtype(old[4])
					assert new[1] == old[1] if name == 'SMZ_2.bin' else new[1]-old[1] in (-1, 0, 3)
				else:
					assert new == old
				counts['placements'] += old[2] == 0xA1
	print(counts)
	if args.output:
		args.output.parent.mkdir(parents=True, exist_ok=True)
		args.output.write_text(json.dumps(counts, indent=2)+'\n')


if __name__ == '__main__':
	main()
