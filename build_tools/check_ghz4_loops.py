#!/usr/bin/env python3
"""Check GHZ3/4 shared terrain and traverse the GHZ4 loop and wall switches."""
import argparse
import json
from pathlib import Path

from level_layout import load
from object_layout import decode
from genesis_test_core import Genesis
from check_object_course import boot_level
from check_companion_followup import place

ROOT = Path(__file__).resolve().parents[1]
p = argparse.ArgumentParser(description=__doc__)
for name in ('rom', 'listing', 'core', 'output'):
	p.add_argument('--' + name, type=Path, required=True)
p.add_argument('--system-directory', type=Path)
p.add_argument('--pal', action='store_true')
p.add_argument('--player', type=int, choices=(0, 2), default=0)
args = p.parse_args()


def group(plane, x, y):
	col, row = x//128, y//128
	return plane[row][col:col+2] + plane[row+1][col:col+2]


def check_walls(g, base, left):
	# Begin on the wrong path to catch stale B after a loop, too.
	closed = left == 0x1D00
	expected = 0x0E0F if closed else 0x0C0D
	initial = 0x0C0D if closed else 0x0E0F
	player = 'v_player'
	actors = [player] if args.player == 2 else [player, 'v_player2']
	for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
		g.restore(base)
		g.buttons = set()
		x, y = left+128-dx*280, 0x4C0-dy*280
		g.write('Camera_X_pos', x-160, 2)
		g.write('Camera_Y_pos', y-96, 2)
		for actor in actors:
			assert g.get(actor, 'code', 4)
			place(g, actor, x, y)
			g.put(actor, 'obControl', 0x81)
			g.put(actor, 'obTopSolidBit', initial, 2)
		g.run_level_updates(8)
		assert all(g.get(actor, 'obTopSolidBit', 2) == initial for actor in actors)
		# Cross and double back one actor at a time. The other must stay
		# on their own path until they cross the same line.
		bits = [initial]*len(actors)
		for offset, path in ((40, expected), (0, 0x0C0D)):
			for i, actor in enumerate(actors):
				place(g, actor, x+dx*offset, y+dy*offset)
				g.put(actor, 'obControl', 0x81)
				g.run_level_updates()
				bits[i] = path
				assert [g.get(a, 'obTopSolidBit', 2) for a in actors] == bits, (left, dx, dy, actor)
		if dy:
			continue
		# Release control outside the gate. Let the live wall stop the player
		# at column 4 or 15, or let them enter the open face on path A.
		place(g, player, x+8*dx, 0x4DE)
		g.put(player, 'obVelX', dx*0x600, 2)
		g.put(player, 'obVelY', -0x300, 2)
		g.buttons = {7 if dx > 0 else 6}
		g.run_level_updates(46)
		assert not g.read('v_errortype') and g.get(player, 'obRoutine') < 6
		assert g.get(player, 'obTopSolidBit', 2) == expected
		end = g.get(player, 'obX', 2)-left
		if closed:
			assert (end < 64 if dx > 0 else end >= 256), (left, dx, end)
		else:
			assert 64 < end < 256, (left, dx, end)


loops = []
walls = (0x0600, 0x1200, 0x1D00)
swappers = []
for act in (3, 4):
	plane = load(ROOT / f'level/layout/GHZ_{act}.kosp')[0]
	locations = [(x*128, y*128) for y in range(len(plane)-1) for x in range(len(plane[y])-1)
		if group(plane, x*128, y*128) == [0xCD, 0xCE, 0xCF, 0xD0]]
	assert (0x1000, 0x500) in locations
	if act == 3:
		loops = locations
	else:
		assert loops == locations
	for x in walls:
		assert group(plane, x, 0x400) == [0x4D, 0x4E, 0x4F, 0x50]
	rows = decode((ROOT / f'level/objects/GHZ_{act}.bin').read_bytes())
	swappers.append([(x, y, mask, subtype) for x, y, obj, mask, subtype in rows if obj == 0x0A])
# Act 3 switches to the dry path at the entrance. The Act 4 raft uses A.
assert [row for row in swappers[0] if row[0] >= 0x300] == swappers[1]
assert [(x, y, s) for x, y, mask, s in swappers[0] if x < 0x300] == [
	(0x80, 0x8600, 0x0B), (0x180, 0x8500, 0x0F), (0x180, 0x8700, 0x17), (0x280, 0x8600, 0x13)]
assert [(x, y, s) for x, y, mask, s in swappers[1] if 0x1000 <= x < 0x1180] == [
	(0x1080, 0x550, 0x91), (0x1108, 0x540, 0x11), (0x1108, 0x5A0, 0x10)]
assert all(row[2] == 0xE0 for row in swappers[1])
g = Genesis(args.core, args.rom, args.listing, args.output, args.pal,
			system_directory=args.system_directory)
boot_level(g, zone=0, act=3, player=args.player)
base = g.save()
checks = []
for ox, oy in loops:
	g.restore(base)
	x, floor = ox - 96, oy + 192
	for field, value, size in (
			('obX', x, 2), ('obY', floor - g.get('v_player', 'obHeight') - 1, 2),
			('obVelX', 0xB00, 2), ('obVelY', 0, 2), ('obInertia', 0xB00, 2),
			('obAngle', 0, 1), ('obStatus', 0, 1), ('obAnim', 0, 1),
			('obRoutine', 2, 1), ('obControl', 0, 1), ('obTopSolidBit', 12, 1),
			('obLRBSolidBit', 13, 1), ('obStatusSecondary', 2, 1), ('invtime', 255, 1)):
		g.put('v_player', field, value, size)
	g.write('Camera_X_pos', x - 160, 2)
	g.write('Camera_Y_pos', floor - 112, 2)
	g.write('Screen_redraw_flag', 1)
	quadrants, paths, trace = set(), set(), []
	for frame in range(100):
		g.buttons = {7}
		g.run()
		assert not g.read('v_errortype')
		assert g.get('v_player', 'obRoutine') < 6
		angle = g.get('v_player', 'obAngle') & 0xC0
		quadrants.add(angle)
		paths.add(g.get('v_player', 'obTopSolidBit'))
		if angle == 0x80:
			g.video.save(args.output / 'loop-ceiling.png')
		if frame % 4 == 0:
			trace.append([frame, g.get('v_player', 'obX', 2), g.get('v_player', 'obY', 2), angle, g.get('v_player', 'obTopSolidBit')])
	assert quadrants == {0, 0x40, 0x80, 0xC0}, quadrants
	assert paths == {12, 14}, paths
	assert g.get('v_player', 'obX', 2) > ox + 256
	assert not g.get('v_player', 'obStatus') & 2
	g.video.save(args.output / 'loop-exit.png')
	checks.append({'origin': [ox, oy], 'quadrants': sorted(quadrants), 'paths': sorted(paths), 'trace': trace})
for left in walls:
	check_walls(g, base, left)
(args.output / 'loops.json').write_text(json.dumps({'pal': args.pal, 'player': args.player, 'checks': checks, 'wall_origins': walls}, indent=2))
g.close()
print('GHZ4 loop: all quadrants, both collision paths, grounded exit. All three walls passed four-way entry, exit and side contact.')
