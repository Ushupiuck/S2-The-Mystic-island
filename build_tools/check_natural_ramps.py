#!/usr/bin/env python3
"""Check authored GHZ/EHZ slopes and launching quarter-pipes.

Only the initial position and approach speed are staged. The ramps, objects,
collision paths and normal player movement execute in the loaded level.
"""
from pathlib import Path
from itertools import product
import argparse
import json

from check_companion_followup import place
from check_object_course import boot_level
from check_terrain_momentum import floor_surface, sample, shrink, signed, terrain_takeoffs
from genesis_test_core import Genesis


ROOT = Path(__file__).resolve().parents[1]
# Name, zone, left/right approach X, lower and upper floor Y.
RAMPS = (('GHZ', 0, 0x16E0, 0x17E0, 0x3C0, 0x380),
	('EHZ', 3, 0x13A0, 0x14B0, 0x5B0, 0x584))
# Name, zone, approach X, floor Y, allowed takeoff X interval.
LAUNCHES = (('GHZ', 0, 0x6E0, 0x5BC, 0x740, 0x780),
	('EHZ', 3, 0x460, 0x5C0, 0x4A0, 0x4E0))
# The bowl shown by the owner, and the deeper second bowl in EHZ Act 2.
BOWLS = (('EHZ2 first bowl', 0xF80, 0x5C0), ('EHZ2 lower bowl', 0x1380, 0x7C0))


def approach(g, player, miniature, rolling, x, floor, angle, direction, speed):
	# Odd profile angles are generic markers, not a player's incoming tilt.
	angle = 0 if angle & 1 else angle
	if rolling:
		height = g.s['Player_MiniRollHeight'] if miniature else g.s[
			'tails_roll_height' if player == 2 else 'sonic_roll_height']
		width = g.s['Player_MiniWidth'] if miniature else g.s[
			'tails_roll_width' if player == 2 else 'sonic_roll_width']
	else:
		height = g.get('v_player', 'default_y_radius')
		width = g.get('v_player', 'default_x_radius')
	place(g, 'v_player', x, floor-height-1, False)
	for field, value, size in (
		('obHeight', height, 1), ('obWidth', width, 1),
		('obStatus', int(direction < 0) | (4 if rolling else 0), 1),
		('obAnim', g.s['AniIDSonAni_Roll'] if rolling else 0, 1),
		('obAngle', angle, 1), ('obInertia', direction*speed, 2),
		('obVelX', direction*speed, 2), ('obStatusSecondary', 2, 1), ('invtime', 6000, 2)):
		g.put('v_player', field, value, size)
	g.write('Camera_X_pos', x-160, 2)
	g.write('Camera_Y_pos', floor-112, 2)
	g.write('Screen_redraw_flag', 1)
	return width


def traverse(g, output, ramp, player, miniature, rolling, direction, speed):
	name, zone, left, right, low, high = ramp
	x, end = (left, right) if direction > 0 else (right, left)
	floor, angle = floor_surface(g, x, first=high-16, last=low+16)
	width = approach(g, player, miniature, rolling, x, floor, angle, direction, speed)
	g.buttons = {7 if direction > 0 else 6} | ({5} if rolling else set())
	trace = [sample(g, -1)]
	for tick in range(240):
		g.run()
		assert not g.read('v_errortype'), (name, player, tick, 'CPU exception')
		row = sample(g, tick)
		trace.append(row)
		if (row['obX']-end)*direction >= 0 or row['obRoutine'] >= 6:
			break
	stem = f'{name.lower()}-player-{player}-mini-{int(miniature)}-roll-{int(rolling)}-{direction}-{speed:X}'
	g.video.save(output/(stem+'.png'))
	(output/(stem+'.json')).write_text(json.dumps(trace)+'\n')
	exit_floor, _ = floor_surface(g, row['obX'], first=high-16, last=low+16)
	feet = row['obY'] + g.get('v_player', 'obHeight') + 1
	airborne = sum(bool(r['obStatus'] & 2) for r in trace)
	pushes = sum(bool(r['obStatus'] & 32) for r in trace)
	angles = sorted({r['obAngle'] for r in trace})
	takeoffs = terrain_takeoffs(g, trace)
	exit_height = feet <= exit_floor+width+2 if row['obStatus'] & 2 else abs(feet-exit_floor) <= width+2
	passed = ((row['obX']-end)*direction >= 0 and row['obRoutine'] == 2
		and exit_height and not pushes and all(event['passed'] for event in takeoffs)
		and signed(row['obInertia'])*direction >= 0x100 and 0 in angles
		and any(angles))
	return dict(scene='slope', ramp=name, player=player, miniature=miniature, rolling=rolling,
		direction=direction, speed=speed, passed=passed, frames=tick+1,
		airborne_frames=airborne, takeoffs=takeoffs, push_frames=pushes, angles=angles,
		exit_feet=feet, exit_floor=exit_floor, final=row)


def launch(g, output, ramp, player, miniature, rolling, held, speed):
	name, zone, x, low, left, right = ramp
	floor, angle = floor_surface(g, x, first=low-16, last=low+16)
	approach(g, player, miniature, rolling, x, floor, angle, 1, speed)
	g.buttons = ({7} if held else set()) | ({5} if rolling else set())
	trace, takeoff = [sample(g, -1)], None
	for tick in range(180):
		g.run()
		assert not g.read('v_errortype'), (name, player, tick, 'CPU exception')
		row = sample(g, tick)
		trace.append(row)
		if takeoff is None and row['obStatus'] & 2:
			takeoff = row
		if row['obRoutine'] >= 6 or (takeoff is not None and tick >= takeoff['tick']+8):
			break
	stem = f'{name.lower()}-launch-player-{player}-mini-{int(miniature)}-roll-{int(rolling)}-held-{int(held)}-{speed:X}'
	g.video.save(output/(stem+'.png'))
	(output/(stem+'.json')).write_text(json.dumps(trace)+'\n')
	ground_angles = sorted({r['obAngle'] for r in trace if not r['obStatus'] & 2})
	events = terrain_takeoffs(g, trace)
	passed = (takeoff is not None and left <= takeoff['obX'] <= right
		and signed(takeoff['obVelY']) < -0x100 and row['obY'] < takeoff['obY']-8
		and all(r['obStatus'] & 2 and r['obRoutine'] == 2
			for r in trace[takeoff['tick']+1:])
		and any(0xC0 <= angle < 0xE0 for angle in ground_angles)
		and all(event['passed'] for event in events)
		and not any(r['obStatus'] & 32 for r in trace))
	return dict(scene='launch', ramp=name, player=player, miniature=miniature,
		rolling=rolling, held=held, speed=speed, passed=passed,
		ground_angles=ground_angles, takeoff=takeoff, final=row)


def bowl(g, output, ramp, player, miniature, rolling, direction, speed):
	name, x, low = ramp
	floor, angle = floor_surface(g, x, first=low-16, last=low+16)
	approach(g, player, miniature, rolling, x, floor, angle, direction, speed)
	g.buttons = {5} if rolling else set()
	trace, takeoff = [sample(g, -1)], None
	for tick in range(180):
		g.run()
		assert not g.read('v_errortype'), (name, tick, 'CPU exception')
		row = sample(g, tick)
		trace.append(row)
		if takeoff is None and row['obStatus'] & 2:
			takeoff = row
		if (row['obRoutine'] >= 6 or (direction < 0 and row['obX'] <= x-128)
			or (takeoff is not None and tick >= takeoff['tick']+8)):
			break
	stem = f'{name.lower().replace(" ", "-")}-player-{player}-mini-{int(miniature)}-roll-{int(rolling)}-{direction}-{speed:X}'
	g.video.save(output/(stem+'.png'))
	(output/(stem+'.json')).write_text(json.dumps(trace)+'\n')
	events = terrain_takeoffs(g, trace)
	if speed <= 0x200:
		passed = takeoff is None and row['obRoutine'] == 2
	elif direction < 0:
		# This side keeps climbing beyond the bowl. It is the control for
		# a continuing incline, rather than a second horizontal launch lip.
		passed = takeoff is None and row['obX'] <= x-128 and row['obRoutine'] == 2
	else:
		flight = [] if takeoff is None else trace[takeoff['tick']+1:]
		flight = flight[:next((i for i, r in enumerate(flight) if not r['obStatus'] & 2), len(flight))]
		gravity = g.s['Player_AirGravity']
		ballistic = all(
			(signed(after['obVelY'])-signed(before['obVelY']) in (0, gravity))
			and abs(after['obY']-before['obY']-(signed(before['obVelY'])//256)) <= 1
			for before, after in zip(flight, flight[1:]))
		passed = (takeoff is not None and signed(takeoff['obVelX'])*direction > 0x100
			and signed(takeoff['obVelY']) < -0x100 and len(flight) >= 2
			and min(r['obY'] for r in flight) < takeoff['obY']
			and row['obRoutine'] == 2 and ballistic
			and all(event['passed'] for event in events))
	return dict(scene='bowl', ramp=name, player=player, miniature=miniature,
		rolling=rolling, direction=direction, speed=speed, passed=passed,
		takeoffs=events, takeoff=takeoff, final=row)


def miniature_form(g, x, floor):
	place(g, 'v_player', x, floor-g.get('v_player', 'default_y_radius')-1, False)
	g.write('Camera_X_pos', x-160, 2)
	g.write('Camera_X_pos_coarse_back', (x-160)&~127, 2)
	g.write('Camera_Y_pos', floor-112, 2)
	g.write('Screen_redraw_flag', 1)
	g.buttons = set()
	g.run(12)
	shrink(g)


def main():
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	parser.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	parser.add_argument('--core', type=Path, required=True)
	parser.add_argument('--system-directory', type=Path, required=True)
	parser.add_argument('--output', type=Path, required=True)
	parser.add_argument('--pal', action='store_true')
	args = parser.parse_args()
	g = Genesis(args.core, args.rom, args.listing, args.output, args.pal,
		system_directory=args.system_directory)
	title = g.save()
	report = []
	for ramp, player in product(RAMPS+LAUNCHES, (0, 2)):
		launching = ramp in LAUNCHES
		g.restore(title)
		boot_level(g, zone=ramp[1], act=0, player=player)
		stage = g.save()
		for miniature in (False, True):
			g.restore(stage)
			if miniature:
				if launching and ramp[1] == 3:
					# The first EHZ approach has an overhang above it. Use the
					# open slope for the real beam before staging the approach.
					miniature_form(g, 0x13A0, 0x5B0)
				else:
					miniature_form(g, ramp[2], ramp[3] if launching else ramp[4])
			form = g.save()
			check = launch if launching else traverse
			inputs = (False, True) if launching else (-1, 1)
			speeds = (0x600, 0x900, 0xC00) if launching else (0x600, 0x900)
			for rolling, input_mode, speed in product((False, True), inputs, speeds):
				g.restore(form)
				row = check(g, args.output, ramp, player, miniature, rolling, input_mode, speed)
				report.append(row)
				print(row, flush=True)
				(args.output/'report.json').write_text(json.dumps(report, indent=2)+'\n')
	for ramp, player in product(BOWLS, (0, 2)):
		g.restore(title)
		boot_level(g, zone=3, act=1, player=player)
		stage = g.save()
		for miniature in (False, True):
			g.restore(stage)
			if miniature:
				miniature_form(g, ramp[1], ramp[2])
			form = g.save()
			for rolling, direction, speed in product((False, True), (-1, 1), (0x100, 0x600, 0x900, 0xC00)):
				g.restore(form)
				row = bowl(g, args.output, ramp, player, miniature, rolling, direction, speed)
				report.append(row)
				print(row, flush=True)
				(args.output/'report.json').write_text(json.dumps(report, indent=2)+'\n')
	g.close()
	assert all(row['passed'] for row in report), 'See failing ramp traversals above'
	print(len(report), 'authored GHZ/EHZ slope and launch checks passed.')


if __name__ == '__main__':
	main()
