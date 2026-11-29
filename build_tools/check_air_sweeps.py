#!/usr/bin/env python3
"""Check narrow terrain contacts, fast falls and stopped rolls in game frames.

The disposable live scene uses actual shared-bank profiles. Initial actors,
camera, one chunk and its collision indices are staged; movement, CD queries
and landing callbacks execute normally. No source level assets are changed.
"""
from pathlib import Path
from itertools import product
import argparse
import json

from check_companion_followup import place
from check_ehz_terrain import clear_scene
from check_natural_ramps import miniature_form
from check_object_course import boot_level
from check_terrain_momentum import sample
from genesis_test_core import Genesis


ROOT = Path(__file__).resolve().parents[1]
CASES = (('floor', 0x900), ('floor', 0x2400), ('left', 0x900),
	('right', 0x900), ('ceiling', 0x900), ('empty', 0x2400))


def contact(g, output, player, miniature, rolling, path, kind, speed, cached=None):
	if kind != 'empty':
		g.layout_cell(4, 4, 1)
		index = 0xAE if kind in ('left', 'right') else 2
		for name in ('MCD_TerrainPath1_Sub', 'MCD_TerrainPath2_Sub'):
			pointer = g.read(0x420000+g.s[name], 4)
			g.write(0x420000+pointer+2, index)
		for y, x in product(range(8), repeat=2):
			occupied = x == 4 if kind in ('left', 'right') else y == 4
			flip = 0x400 if kind == 'left' else 0x800 if kind == 'ceiling' else 0
			g.write(g.terrain_address('chunks')+128+(y*8+x)*2,
				0xF001|flip if occupied else 0, 2)
	if rolling:
		height = g.s['Player_MiniRollHeight'] if miniature else g.s[
			'tails_roll_height' if player == 2 else 'sonic_roll_height']
		width = g.s['Player_MiniWidth'] if miniature else g.s[
			'tails_roll_width' if player == 2 else 'sonic_roll_width']
	else:
		height = g.get('v_player', 'default_y_radius')
		width = g.get('v_player', 'default_x_radius')
	x, y, vx, vy = 560, 591-height-3, 0, speed
	if kind == 'right':
		x, y, vx, vy = 590-width-4, 560, speed, 0
	elif kind == 'left':
		x, y, vx, vy = 578+width+3, 560, -speed, 0
	elif kind == 'ceiling':
		y, vy = 579+height, -speed
	elif kind == 'empty':
		x, y = 640, 420
		if cached is not None:
			vx = 0x600
			y = 512-height-(speed>>8)
	place(g, 'v_player', x, y, True)
	for field, value, size in (
		('obHeight', height, 1), ('obWidth', width, 1),
		('obStatus', 2 | (4 if rolling else 0), 1),
		('obAnim', g.s['AniIDSonAni_Roll'] if rolling else 0, 1),
		('obVelX', vx, 2), ('obVelY', vy, 2),
		('obAngle', 0, 1), ('obInertia', vx if cached is not None else 0, 2),
		('jumping', int(cached is not None), 1),
		('obTopSolidBit', path, 1), ('obLRBSolidBit', path+1, 1),
		('obStatusSecondary', 2, 1), ('invtime', 6000, 2)):
		g.put('v_player', field, value, size)
	if cached is not None:
		for name in ('MCD_TerrainPrimary_Sub', 'MCD_TerrainSecondary_Sub'):
			g.write(0x420000+g.s[name], cached)
	g.write('Screen_redraw_flag', 1)
	g.buttons = set()
	trace = []
	passed = False
	for tick in range(12):
		g.run()
		assert not g.read('v_errortype'), (kind, tick, 'CPU exception')
		row = sample(g, tick)
		trace.append(row)
		height, width = g.get('v_player', 'obHeight'), g.get('v_player', 'obWidth')
		if kind == 'floor':
			passed = not row['obStatus'] & 2 and row['obY']+height+1 == 591 and not row['obVelY']
		elif kind == 'ceiling':
			passed = row['obY']-height == 577 and not row['obVelY'] and row['obX'] == x
		elif kind in ('left', 'right'):
			expected_x = 590-width-2 if kind == 'right' else 578+width+1
			passed = row['obX'] == expected_x and not row['obVelX'] and abs(row['obY']-y) <= 1
		if kind != 'empty' and passed:
			break
		if row['obRoutine'] != 2 or (kind == 'empty' and cached is None and not row['obStatus'] & 2):
			break
	if kind == 'empty':
		passed = (row['obY'] > y+2*(speed>>8) and all(r['obRoutine'] == 2 and r['obStatus'] & 2
			and r['obVelY'] >= speed for r in trace))
	if cached is not None:
		passed = passed and all(r['obAnim'] == g.s['AniIDSonAni_Roll'] and r['obStatus']&4
			and r['obAngle'] == 0 and 0 < r['obVelX'] <= 0x600 and r['obInertia'] == 0x600 for r in trace)
	stem = f'{kind}-{speed:X}-player-{player}-mini-{int(miniature)}-roll-{int(rolling)}-path-{path}'
	if cached is not None:
		stem += f'-cached-{cached:02X}'
	g.video.save(output/(stem+'.png'))
	(output/(stem+'.json')).write_text(json.dumps(trace)+'\n')
	return dict(case=stem, passed=bool(passed), frames=len(trace), final=row)


def stopped_roll(g, output, player, miniature, path, kind):
	"""Stop against either wall or below a one-pixel roof, then try walking."""
	g.layout_cell(4, 4, 1)
	for name in ('MCD_TerrainPath1_Sub', 'MCD_TerrainPath2_Sub'):
		pointer = g.read(0x420000+g.s[name], 4)
		g.write(0x420000+pointer+2, 0xFF)
		g.write(0x420000+pointer+4, 2)
	for y, x in product(range(8), repeat=2):
		cell = 0xF001 if y >= 6 else 0
		if kind == 'roof' and y == 4:
			cell = 0xF802
		elif kind == 'left' and x < 4:
			cell = 0xF001
		elif kind == 'right' and x >= 4:
			cell = 0xF001
		g.write(g.terrain_address('chunks')+128+(y*8+x)*2, cell, 2)
	height = g.s['Player_MiniRollHeight'] if miniature else g.s['sonic_roll_height']
	width = g.s['Player_MiniWidth'] if miniature else g.s['sonic_roll_width']
	stand = g.get('v_player', 'default_y_radius')
	direction = -1 if kind == 'left' else 1
	x = 592 if kind == 'left' else 560
	place(g, 'v_player', x, 607-height, False)
	for field, value, size in (('obHeight', height, 1), ('obWidth', width, 1),
		('obAngle', 0, 1), ('obStatus', 4 | int(direction < 0), 1),
		('obAnim', g.s['AniIDSonAni_Roll'], 1),
		('obVelX', 0x40 if kind == 'roof' else direction*0x600, 2),
		('obInertia', 0x40 if kind == 'roof' else direction*0x600, 2),
		('obTopSolidBit', path, 1), ('obLRBSolidBit', path+1, 1),
		('obStatusSecondary', 2, 1), ('invtime', 6000, 2)):
		g.put('v_player', field, value, size)
	g.buttons = set()
	g.write('Screen_redraw_flag', 1)
	trace = []
	for tick in range(16):
		g.run()
		assert not g.read('v_errortype')
		trace.append(sample(g, tick))
	row = trace[-1]
	blocked = kind == 'roof' and stand == g.s['sonic_height']
	passed = (row['obRoutine'] == 2 and not row['obStatus'] & 6
		and row['obY']+g.get('v_player', 'obHeight') == 607
		and (row['obAnim'] == g.s['AniIDSonAni_Duck']) == blocked)
	if kind != 'roof':
		stop_x = row['obX']
		g.buttons = {7 if direction < 0 else 6}
		for tick in range(16, 32):
			g.run()
			assert not g.read('v_errortype')
			trace.append(sample(g, tick))
		passed = passed and direction*(trace[-1]['obX']-stop_x) < -1
	stem = f'roll-stop-{kind}-player-{player}-mini-{int(miniature)}-path-{path}'
	g.video.save(output/(stem+'.png'))
	(output/(stem+'.json')).write_text(json.dumps(trace)+'\n')
	return dict(case=stem, passed=bool(passed), frames=len(trace), final=trace[-1])


def grounded_strip(g, output, player, miniature, rolling, path, speed, direction):
	"""Approach a real two-pixel wall while supported by ordinary terrain."""
	g.layout_cell(4, 4, 1)
	for name in ('MCD_TerrainPath1_Sub', 'MCD_TerrainPath2_Sub'):
		pointer = g.read(0x420000+g.s[name], 4)
		g.write(0x420000+pointer+2, 0xFF)
		g.write(0x420000+pointer+4, 0xAE)
	for y, x in product(range(8), repeat=2):
		cell = 0xF001 if y >= 6 else (0xF002 | (0x400 if direction < 0 else 0)) if x == 4 else 0
		g.write(g.terrain_address('chunks')+128+(y*8+x)*2, cell, 2)
	height = g.get('v_player', 'default_y_radius')
	width = g.get('v_player', 'default_x_radius')
	if rolling:
		height = g.s['Player_MiniRollHeight'] if miniature else g.s['sonic_roll_height']
		width = g.s['Player_MiniWidth'] if miniature else g.s['sonic_roll_width']
	x = 584-direction*(width+1)
	place(g, 'v_player', x, 607-height, False)
	for field, value, size in (('obHeight', height, 1), ('obWidth', width, 1),
		('obAngle', 0, 1), ('obStatus', (4 if rolling else 0) | int(direction < 0), 1),
		('obAnim', g.s['AniIDSonAni_Roll'] if rolling else 0, 1),
		('obVelX', direction*speed, 2), ('obInertia', direction*speed, 2),
		('obTopSolidBit', path, 1), ('obLRBSolidBit', path+1, 1),
		('obStatusSecondary', 2, 1), ('invtime', 6000, 2)):
		g.put('v_player', field, value, size)
	g.buttons = set()
	g.write('Screen_redraw_flag', 1)
	trace, upstream = [], True
	for tick in range(16):
		g.run()
		assert not g.read('v_errortype')
		row = sample(g, tick)
		trace.append(row)
		width = g.get('v_player', 'obWidth')
		upstream &= row['obX']+width+1 < 590 if direction > 0 else row['obX']-width-1 >= 578
	passed = (upstream and row['obRoutine'] == 2 and not row['obStatus']&2
		and not row['obVelX'] and row['obY']+g.get('v_player', 'obHeight') == 607)
	stem = f'ground-strip-{direction}-{speed:X}-player-{player}-mini-{int(miniature)}-roll-{int(rolling)}-path-{path}'
	g.video.save(output/(stem+'.png'))
	(output/(stem+'.json')).write_text(json.dumps(trace)+'\n')
	return dict(case=stem, passed=bool(passed), frames=len(trace), final=row)


def main():
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	parser.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	parser.add_argument('--core', type=Path, required=True)
	parser.add_argument('--system-directory', type=Path, required=True)
	parser.add_argument('--output', type=Path, required=True)
	parser.add_argument('--pal', action='store_true')
	parser.add_argument('--probe', action='store_true')
	args = parser.parse_args()
	g = Genesis(args.core, args.rom, args.listing, args.output, args.pal,
		system_directory=args.system_directory)
	title = g.save()
	report = []
	for player in (0, 2):
		g.restore(title)
		boot_level(g, zone=3, act=0, player=player)
		stage = g.save()
		for miniature in (False, True):
			g.restore(stage)
			if miniature:
				miniature_form(g, 0x13A0, 0x5B0)
			clear_scene(g)
			form = g.save()
			for rolling, path, (kind, speed) in product((False, True), (12, 14), CASES):
				g.restore(form)
				row = contact(g, args.output, player, miniature, rolling, path, kind, speed)
				report.append(row)
				print(row['case'], row['passed'], flush=True)
				(args.output/'report.json').write_text(json.dumps(report, indent=2)+'\n')
			for path, kind in product((12, 14), ('left', 'right', 'roof')):
				g.restore(form)
				row = stopped_roll(g, args.output, player, miniature, path, kind)
				report.append(row)
				print(row['case'], row['passed'], flush=True)
				(args.output/'report.json').write_text(json.dumps(report, indent=2)+'\n')
			for rolling, path, speed, direction in product((False, True), (12, 14),
					(0x600, 0x900, 0x1000), (-1, 1)):
				g.restore(form)
				row = grounded_strip(g, args.output, player, miniature, rolling, path, speed, direction)
				report.append(row)
				print(row['case'], row['passed'], flush=True)
				(args.output/'report.json').write_text(json.dumps(report, indent=2)+'\n')
			for path, cached, speed in product((12, 14), (0, 0x40, 0x80, 0xC0), (0x1080, 0x1100, 0x2400)):
				g.restore(form)
				row = contact(g, args.output, player, miniature, True, path, 'empty', speed, cached)
				report.append(row)
				print(row['case'], row['passed'], flush=True)
				(args.output/'report.json').write_text(json.dumps(report, indent=2)+'\n')
	g.close()
	if not args.probe:
		assert all(row['passed'] for row in report), 'See failing swept contacts above'
	print(sum(row['passed'] for row in report), '/', len(report), 'live airborne, grounded and stopped-roll contact checks passed.')


if __name__ == '__main__':
	main()
