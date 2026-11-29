#!/usr/bin/env python3
"""Check AutoSpin crossings and both ways through the first GHZ1 S-tunnel."""
import argparse
from pathlib import Path

from check_companion_followup import place
from check_object_course import boot_level
from genesis_test_core import Genesis
from native_test_core import Native
from check_terrain_momentum import shrink, floor_surface, sample

ACTORS = ('v_player', 'v_player2')
UPPER = (0x17F0, 0x0480)
LOWER = (0x1910, 0x0580)


def crossing(n, vertical, leftward, case):
	n.start()
	gate = n.s['v_lvlobjspace']
	x, y = 600, 700
	direction = -1 if leftward else 1
	along, across = ('obY', 'obX') if vertical else ('obX', 'obY')
	start, end = (-direction*10, direction*10)
	will_roll = case in ('normal', 'air-enabled')
	if case == 'outward':
		start, end = end, start
	for actor, constructor, radius in zip(ACTORS, ('Obj01', 'Obj02'), (19, 15)):
		for field, value, size in (
				('code', n.s[constructor], 4), ('obX', x, 2), ('obY', y, 2),
				('obHeight', radius, 1), ('obVelX', direction*0x580, 2),
				('obVelY', 0x140, 2), ('obInertia', direction*0x590, 2)):
			n.put(actor, field, value, size)
		n.put(actor, along, n.get(actor, along, 2)+start, 2)
		if case == 'out-of-span':
			n.put(actor, across, n.get(actor, across, 2)+40, 2)
		if case in ('ground-only', 'air-enabled'):
			n.put(actor, 'obStatus', 2)
		if case == 'charging':
			n.put(actor, 'spindash_flag', 1)
		if case == 'flight':
			n.put(actor, 'tails_flight_flag', 1)
		if case == 'locked':
			n.put(actor, 'obControl', 0x81)
		if case == 'death':
			n.put(actor, 'obRoutine', 6)
	if case == 'debug':
		n.write('Debug_placement_mode', 1, 2)
	for field, value, size in (
			('obX', x, 2), ('obY', y, 2), ('obStatus', int(leftward), 1),
			('obSubtype', (4 if vertical else 0) | (0 if case == 'air-enabled' else 0x20), 2)):
		n.put(gate, field, value, size)
	n.write('Camera_X_pos_coarse_back', x-128, 2)
	n.act('AutoSpin', gate)
	assert all(not n.get(actor, 'obStatus') & 4 for actor in ACTORS)
	for actor in ACTORS:
		n.put(actor, along, n.get(actor, along, 2)+end-start, 2)
		foot = n.get(actor, 'obY', 2)+n.get(actor, 'obHeight')
		n.act('AutoSpin_Run', gate)
		assert bool(n.get(actor, 'obStatus') & 4) == will_roll, (vertical, leftward, case, actor)
		assert n.get(actor, 'spindash_flag') == (n.s['Player_TunnelRollFlag'] if will_roll else int(case == 'charging'))
		assert n.get(actor, 'obY', 2)+n.get(actor, 'obHeight') == foot
		assert n.get(actor, 'obVelX', 2) == direction*0x580 & 0xFFFF
		assert n.get(actor, 'obVelY', 2) == 0x140
		assert n.get(actor, 'obInertia', 2) == direction*0x590 & 0xFFFF
	if will_roll:
		# Either actor may leave first; an airborne exit also releases a gate
		# whose inward setting requires ground. Crossing does not alter speed.
		for actor in ACTORS:
			line = y if vertical else x
			n.put(actor, along, line-direction, 2)
			n.act('AutoSpin_Run', gate)
			assert n.get(actor, 'spindash_flag') == n.s['Player_TunnelRollFlag'], 'Center-only false exit'
			n.put(actor, along, line-direction*32, 2)
			n.put(actor, 'obStatus', n.get(actor, 'obStatus')|2)
			n.act('AutoSpin_Run', gate)
			assert n.get(actor, 'spindash_flag') == 0
			assert n.get(actor, 'obStatus') & 4
			assert n.get(actor, 'obVelX', 2) == direction*0x580 & 0xFFFF
			if actor == ACTORS[0]:
				assert n.get(ACTORS[1], 'spindash_flag') == n.s['Player_TunnelRollFlag']


def traverse(g, base, returning, walking=False):
	g.restore(base)
	g.buttons = set()
	mouth, exit_mouth = (LOWER, UPPER) if returning else (UPPER, LOWER)
	direction = -1 if returning else 1
	x, floor = mouth[0]-direction*24, mouth[1]
	actor = 'v_player'
	place(g, actor, x, floor-g.get(actor, 'default_y_radius'), False)
	for field, value, size in (('obStatus', int(returning), 1), ('obControl', 0x81, 1),
			('obStatusSecondary', 2, 1), ('invtime', 6000, 2)):
		g.put(actor, field, value, size)
	g.write('Camera_X_pos', x-152, 2)
	g.write('Camera_Y_pos', floor-125, 2)
	g.write('Screen_redraw_flag', 1)
	g.run(20)
	g.put(actor, 'obControl', 0)
	if returning:
		g.buttons = {5}
		g.run(4)
		for _ in range(12):
			g.buttons = {5, 0}
			g.run()
			g.buttons = {5}
			g.run()
		assert g.get(actor, 'spindash_flag') == 1
		g.buttons = set()
	else:
		g.put(actor, 'obInertia', 0 if walking else 0x580, 2)
		g.put(actor, 'obVelX', 0 if walking else 0x580, 2)
		g.buttons = {7}
	entered_in_a_ball = False
	for _ in range(600 if walking else 180):
		g.run()
		assert not g.read('v_errortype')
		assert g.get(actor, 'obRoutine') < 6
		x = g.get(actor, 'obX', 2)
		y = g.get(actor, 'obY', 2)
		if (x-mouth[0])*direction >= 0 and not entered_in_a_ball:
			assert g.get(actor, 'obStatus') & 4
			assert g.get(actor, 'obHeight') == 14
			assert g.get(actor, 'spindash_flag') == g.s['Player_TunnelRollFlag']
			entered_in_a_ball = True
		if entered_in_a_ball and (x-exit_mouth[0])*direction < -16:
			assert g.get(actor, 'obStatus') & 4, ('Tunnel uncurled', x, y, walking)
		if ((x-exit_mouth[0])*direction > max(g.get(actor, 'obHeight'), g.get(actor, 'obWidth'))
			and abs(y-exit_mouth[1]) < 32):
			assert entered_in_a_ball
			assert g.get(actor, 'spindash_flag') == 0
			g.video.save(g.output / f'player{g.read("Player_mode", 2)}-return{int(returning)}-walk{int(walking)}.png')
			return
	raise AssertionError(('Tunnel exit not reached', returning, x, y))


def hpz_mouths(g, base, miniature, spindash):
	"""Enter the real lower HPZ1 mouth from the right, then climb its bend."""
	g.restore(base)
	if miniature:
		shrink(g)
	x = 0x540
	floor, angle = floor_surface(g, x, 0x570, 0x5C0)
	height = g.get('v_player', 'default_y_radius')
	place(g, 'v_player', x, floor-height-1, False)
	g.put('v_player', 'obAngle', angle)
	g.put('v_player', 'obStatus', 1)
	g.put('v_player', 'obControl', 0x81)
	for field, value in (('Camera_X_pos', 0x480), ('Camera_X_pos_coarse_back', 0x400),
		('Camera_Y_pos', 0x500), ('Screen_redraw_flag', 1)):
		g.write(field, value, 1 if field == 'Screen_redraw_flag' else 2)
	g.run(12)
	g.put('v_player', 'obControl', 0)
	if spindash:
		g.buttons = {5}
		g.run(4)
		for _ in range(12):
			g.buttons = {5, 0}
			g.run(2)
			g.buttons = {5}
			g.run(2)
		assert g.get('v_player', 'spindash_flag') == 1
		g.buttons = set()
	else:
		g.put('v_player', 'obInertia', -0x580, 2)
		g.put('v_player', 'obVelX', -0x580, 2)
		g.buttons = {6}
	entered = False
	for tick in range(150):
		g.run()
		assert not g.read('v_errortype')
		assert g.get('v_player', 'obRoutine') == 2
		x, y = g.get('v_player', 'obX', 2), g.get('v_player', 'obY', 2)
		if x <= 0x510 and not entered:
			assert g.get('v_player', 'obStatus') & 4, ('HPZ lower mouth did not curl', miniature, spindash, x, y)
			assert g.get('v_player', 'obHeight') == (8 if miniature else 14)
			assert g.get('v_player', 'obInertia', 2) & 0x8000, 'Enforcer reversed the incoming roll'
			entered = True
		if entered and y < 0x550:
			g.video.save(g.output/f'hpz-player{g.read("Player_mode", 2)}-mini{int(miniature)}-dash{int(spindash)}.png')
			return
	raise AssertionError(('HPZ lower bend not climbed', miniature, spindash, x, y, entered))


def retention(n):
	"""Tunnel retention changes no velocity and keeps ordinary fast friction."""
	for actor, routine in (('v_player', 'Sonic_RollSpeed'), ('v_player2', 'Tails_RollSpeed')):
		for direction in (-1, 1):
			for speed in (0, 1, 0x40, 0x80, 0x86, 0x100, 0x600, 0xC00):
				n.start()
				for name in ('Sonic_acceleration', 'Tails_acceleration'):
					n.write(name, 12, 2)
				for field, value, size in (('obStatus', 4, 1), ('obHeight', 14, 1),
					('obWidth', 7, 1), ('obInertia', direction*speed, 2),
					('spindash_flag', n.s['Player_TunnelRollFlag'], 1)):
					n.put(actor, field, value, size)
				n.act(routine, actor)
				expected = direction*(speed-6 if speed > 0x86 else speed)&65535
				assert bool(n.get(actor, 'obStatus') & 4) == bool(speed)
				assert n.get(actor, 'spindash_flag') == (n.s['Player_TunnelRollFlag'] if speed else 0)
				assert n.get(actor, 'obInertia', 2) == expected, (actor, direction, speed)
				assert n.get(actor, 'obVelX', 2) == expected
				assert n.get(actor, 'obVelY', 2) == 0
		for direction in (-1, 1):
			n.start()
			for name in ('Sonic_acceleration', 'Tails_acceleration'):
				n.write(name, 12, 2)
			logical = 'v_jpadholdlogical2' if actor == 'v_player2' else 'v_jpadholdlogical'
			n.write(logical, n.s['button_left_mask' if direction > 0 else 'button_right_mask'])
			for field, value, size in (('obStatus', 4, 1), ('obHeight', 14, 1),
				('obWidth', 7, 1), ('obInertia', direction*0x600, 2),
				('spindash_flag', n.s['Player_TunnelRollFlag'], 1)):
				n.put(actor, field, value, size)
			n.act(routine, actor)
			assert n.get(actor, 'obInertia', 2) == direction*(0x600-n.s['Sonic_RollBraking']-6)&65535
	print('36 tunnel friction, braking and stop checks pass without an added impulse.', flush=True)


def hpz_walk(g, base, miniature):
	"""Walk from rest into HPZ's real top mouth and retain the ball to exit."""
	import json
	# This authored pipe uses primary-path solidity; independent plane fixtures
	# exercise the alternate path without treating absent flags as terrain.
	path = 12
	g.restore(base)
	g.buttons = g.buttons2 = set()
	if miniature:
		shrink(g)
	height = g.get('v_player', 'default_y_radius')
	place(g, 'v_player', 0x6BC, 383-height, False)
	for field, value, size in (('obControl', 0x81, 1), ('obStatusSecondary', 2, 1),
		('invtime', 6000, 2), ('obTopSolidBit', path, 1), ('obLRBSolidBit', path+1, 1)):
		g.put('v_player', field, value, size)
	for field, value in (('Camera_X_pos', 0x600), ('Camera_X_pos_coarse_back', 0x580),
		('Camera_Y_pos', 0x100), ('Screen_redraw_flag', 1)):
		g.write(field, value, 1 if field == 'Screen_redraw_flag' else 2)
	g.buttons = set()
	g.run(12)
	g.put('v_player', 'obControl', 0)
	g.buttons = {7}
	trace, entered, passed = [], False, False
	for tick in range(600):
		g.run()
		assert not g.read('v_errortype')
		row = sample(g, tick)
		row['tunnel_flag'] = g.get('v_player', 'spindash_flag')
		trace.append(row)
		if row['obStatus'] & 4 and row['obY'] >= 0x180:
			entered = True
		if entered and abs(row['obY']-0x570) < 32 and row['obX'] >= 0x510 and not row['tunnel_flag']:
			passed = True
			break
		if entered:
			assert row['obStatus'] & 4, ('HPZ walked entry uncurled', miniature, path, row)
			assert row['tunnel_flag'] == g.s['Player_TunnelRollFlag'], (miniature, path, trace[-4:])
		assert row['obRoutine'] == 2, (miniature, path, trace[-6:])
	stem = f'hpz-walk-player{g.read("Player_mode", 2)}-mini{int(miniature)}-path{path}'
	(g.output/(stem+'.json')).write_text(json.dumps(trace)+'\n')
	g.video.save(g.output/(stem+'.png'))
	assert passed, (stem, 'Lower exit not reached', trace[-1])
	print(stem, 'retained the ball to the open exit', flush=True)


def main():
	p = argparse.ArgumentParser(description=__doc__)
	for flag in ('rom', 'listing'):
		p.add_argument('--'+flag, type=Path, required=True)
	for flag in ('core', 'output', 'system-directory'):
		p.add_argument('--'+flag, type=Path)
	p.add_argument('--pal', action='store_true')
	args = p.parse_args()
	n = Native(args.rom, args.listing)
	for vertical in (False, True):
		for leftward in (False, True):
			for case in ('normal', 'outward', 'out-of-span', 'ground-only', 'air-enabled',
					'charging', 'flight', 'locked', 'death', 'debug'):
				crossing(n, vertical, leftward, case)
	print('40 AutoSpin gate cases pass for both actor slots.', flush=True)
	retention(n)
	if args.core:
		assert args.output, '--core needs --output'
		g = Genesis(args.core, args.rom, args.listing, args.output, args.pal,
			system_directory=args.system_directory)
		initial = g.save()
		for player in (1, 2):
			g.restore(initial)
			g.buttons = set()
			boot_level(g, zone=0, act=0, player=player)
			base = g.save()
			for returning in (False, True):
				traverse(g, base, returning)
			traverse(g, base, False, walking=True)
		for player in (1, 2):
			g.restore(initial)
			boot_level(g, zone=4, act=0, player=player)
			base = g.save()
			for miniature in (False, True):
				for spindash in (False, True):
					hpz_mouths(g, base, miniature, spindash)
				hpz_walk(g, base, miniature)
		g.close()
		print('Sonic and Tails cross the authored GHZ1 tunnel in both directions.', flush=True)
		print('Both sizes enter HPZ1\'s authored lower mouth by running or spindashing and climb its return bend.', flush=True)


if __name__ == '__main__':
	main()
