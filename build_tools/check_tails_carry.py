#!/usr/bin/env python3
"""Exercise Tails pursuit and carrying in GHZ, SMZ and MMZ game frames.

The GHZ3 route uses only pad 1 after boot. Other fixtures position actors
and an electrocuter. Pickup, zap timing, damage, recoil, release, gravity,
landings and graphics execute in the built ROM.
--probe records older-ROM failures without treating them as passes.
"""
from pathlib import Path
import argparse
import json

from genesis_test_core import Genesis
from check_object_course import boot_level
from check_ehz_terrain import clear_scene
from check_companion_followup import isolate, place, reset_cpu, spawn


def flight_cases(g, title, finish):
	lead, fox = 'v_player', 'v_player2'
	def scene(mode):
		g.restore(title)
		boot_level(g, zone=g.s['id_SMZ'], player=mode)
		isolate(g)
		reset_cpu(g)
		g.write('v_rings', 2, 2)
		g.write('Camera_X_pos', 0, 2)
		g.write('Camera_Y_pos', 470, 2)
		return g.save()

	def jump(actor, x, y, wet=0):
		place(g, actor, x, y)
		g.put(actor, 'obStatus', 6 | wet)
		g.put(actor, 'obHeight', 0x0E07, 2)
		g.put(actor, 'obAnim', g.s['AniIDSonAni_Roll'])
		g.put(actor, 'jumping', 1)

	def following():
		return (g.read('Tails_CPU_reach_state', 2) == (g.s['Tails_CPU_FollowFlight'] & 65535)
			and g.get(fox, 'tails_flight_flag') and not g.get(fox, 'obControl'))

	twins = scene(g.s['PlayerMode_TailsAndTails'])
	for carrier, passenger, grip in ((lead, fox, 2), (fox, lead, 1)):
		g.restore(twins)
		jump(carrier, 160, 564)
		place(g, passenger, 160, 600)
		control = 'buttons' if carrier == lead else 'buttons2'
		setattr(g, control, {0})
		g.run_level_updates(3)
		setattr(g, control, set())
		g.run_level_updates(4)
		setattr(g, control, {0})  # carrier flaps, passenger stays put
		g.run_level_updates(3)
		finish(f'Twins, P{grip} passenger', g.read('Tails_CarryingPlayer_flag') == grip and
			g.get(passenger, 'obControl') == 3 and g.get(passenger, 'obFrame', 2) == 0x50 and
			g.get(passenger, 'obX', 2) == g.get(carrier, 'obX', 2) and
			g.get(passenger, 'obY', 2) - g.get(carrier, 'obY', 2) == 24 and
			g.get(passenger, 'obVelX', 4) == g.get(carrier, 'obVelX', 4))
		g.video.save(g.output / f'twins-p{grip}-passenger.png')
		attached = g.save()
		setattr(g, 'buttons2' if passenger == fox else 'buttons', {0, 7})
		g.run_level_updates()
		finish(f'Twins, P{grip} directed release', not g.read('Tails_CarryingPlayer_flag') and
			not g.get(passenger, 'obControl') and g.get(passenger, 'jumping') and
			g.get(passenger, 'obVelX', 2) == 0x200 and g.get(passenger, 'obVelY', 2) == 0xFC80 and
			g.read('Tails_Carry_RegrabDelay') == 60)
		g.restore(attached)
		g.put(carrier, 'obControl', 1)
		g.run_level_updates(2)
		finish(f'Twins, P{grip} released on carrier lock', not g.read('Tails_CarryingPlayer_flag')
			and not g.get(passenger, 'obControl') and g.get(carrier, 'obControl') == 1)

	for label, initial in (('flight', twins), ('glide', scene(g.s['PlayerMode_KnucklesAndTails']))):
		g.restore(initial)
		jump(lead, 160, 500)
		place(g, fox, 78, 612)
		g.buttons = {0}
		g.run_level_updates(18)
		finish(label + ' pursuit', following() and g.get(fox, 'obY', 2) < 560 and
			g.get(fox, 'obX', 2) > 78 and not g.get(fox, 'jumping') and
			0 < g.get(fox, 'tails_flight_energy') < g.s['Tails_FlightBudget'])
		g.video.save(g.output / (label + '-pursuit.png'))
		in_air = g.save()
		g.buttons2 = {6}
		g.run_level_updates(2)
		finish(label + ' manual takeover', not following() and g.read('Tails_CPU_idle_timer', 2)
			and g.get(fox, 'tails_flight_flag') and g.read('v_jpadholdlogical2') & 4)
		if label == 'glide':
			g.restore(in_air)
			g.run_level_updates(2)
			finish('glide release ends pursuit', not following() and not g.get(fox, 'tails_flight_flag'))

	sonic = scene(0)
	for shield, label in ((0, 'insta'), (0x11, 'fire'), (0x21, 'lightning')):
		g.restore(sonic)
		jump(lead, 160, 500)
		place(g, fox, 78, 612)
		g.put(lead, 'obStatusSecondary', shield)
		g.buttons = {0}
		g.run_level_updates(4)
		finish(label + ' at large separation', bool(following()) == (shield == 0x21)
			and g.get(lead, 'double_jump_flag'))

	# Keep the first CPU jump tick away from the fixture's landing. The real
	# floor reverses the dive, with the underwater speed and gravity in use.
	g.restore(sonic)
	g.write('Timer_frames', 1, 2)
	g.write('Camera_Y_pos', 1030, 2)
	g.write('Water_flag', 1)
	g.write('v_waterpos1', 280, 2)
	jump(lead, 248, 1140, 64)
	g.put(lead, 'obStatusSecondary', 0x41)
	place(g, fox, 206, 1180)
	g.put(fox, 'obStatus', 66)
	g.buttons = {0}
	dived = swam = False
	for _ in range(70):
		g.run_level_updates()
		if g.get(lead, 'double_jump_flag'):
			dived = True
			assert not g.get(fox, 'tails_flight_flag')
		if following():
			assert not g.get(lead, 'double_jump_flag') and g.get(lead, 'obVelY', 2) & 0x8000
			swam = g.get(fox, 'obAnim') == 0x26 and g.get(fox, 'obVelY', 2) & 0x8000
			break
	finish('underwater dive ignored, high rebound followed', dived and swam)

	for subtype, dx, dy in ((0, 0, 28), (0x30, 12, 49)):
		g.restore(sonic)
		g.write('Camera_Y_pos', 1030, 2)
		spring = spawn(g, 'Springs', 270, 1152, subtype)
		g.run_level_updates(2)
		place(g, lead, 270 + dx, 1152 - dy)
		place(g, fox, 200, 1180)
		g.put(lead, 'obVelY', 0x300, 2)
		launched = False
		for _ in range(14):
			g.run_level_updates()
			# Diagonal springs retain a component of the incoming velocity.
			launched |= bool(g.get(spring, 'Spring_sfxTimer') and g.get(lead, 'obVelY', 2) & 0x8000
				and (not subtype or g.get(lead, 'obVelX', 2) > 0x800))
			assert not g.get(fox, 'tails_flight_flag')
		finish(f'spring {subtype:02X} keeps ordinary pursuit', launched and
			g.get(fox, 'obY', 2) - g.get(lead, 'obY', 2) > g.s['Tails_CPU_DirectJumpHeight'])


def twin_bridge(g, title, finish):
	"""Take the upper route back from the GHZ3 wall without staging actors."""
	g.restore(title)
	boot_level(g, zone=0, act=2, player=g.s['PlayerMode_TailsAndTails'])
	lead, fox = 'v_player', 'v_player2'
	jump, up, left, right = 0, 4, 6, 7

	def hold(updates, *buttons):
		g.buttons = set(buttons)
		g.run_level_updates(updates)

	def present(code, x):
		return next(a for a, handler in g.live_slots()
			if handler == g.s[code] and g.get(a, 'obX', 2) == x)

	# Collect invincibility, jump the gap and wait against the breakable wall.
	hold(10, right)
	hold(23, right, jump)
	hold(50, right)
	hold(39, right, jump)
	hold(278, right)
	hold(20)
	newtron = present('Newtron', 0x820)
	score = g.read('v_score', 4)
	assert g.get(lead, 'invtime')
	hold(5, jump)
	hold(1)
	hold(5, jump)
	hold(30)
	assert g.get(newtron, 'code') != g.s['Newtron'] and g.read('v_score', 4) > score
	hold(51, left)
	hold(15, right)
	assert g.read('Tails_CarryingPlayer_flag') == 2
	# The passenger touches the yellow spring first, then the carrier.
	launched = []
	for _ in range(33):
		hold(1)
		for actor in (lead, fox):
			if g.get(actor, 'obVelY', 2) == 0xF600:
				launched.append(actor)
	assert launched == [fox, lead] and not g.read('Tails_CarryingPlayer_flag')

	# Jump from the crumbling ledge. P1 drops below P2 before reaching
	# the bridge. Looking up keeps a stranded fox visible on the old ROM.
	hold(63, left)
	hold(32, left, jump)
	hold(20, left)
	ledge = present('Obj1A', 0x5D0)
	hold(38, left, jump)
	assert g.get(ledge, 'obRoutine') == g.s['ledge_fragment_routine']
	marker = g.s['Tails_CPU_CrumbleFlight'] & 0xFFFF
	assert g.read('Tails_CPU_reach_state', 2) == marker
	hold(6, left)
	hold(43, right)
	descent = 0
	for _ in range(245):
		y = g.get(fox, 'obY', 2)
		hold(1, up)
		if g.read('Tails_CPU_reach_state', 2) == marker:
			step = g.get(fox, 'obY', 2) - y
			assert abs(step) <= 1 and g.get(fox, 'obControl') == 0x81
			descent += int(step > 0)
	bridge = present('Bridge', 0x468)
	together = (g.get(bridge, 'obStatus') & 0x18) == 0x18
	finish('GHZ3 twins descend from the broken ledge onto the bridge',
		descent > 0 and together and g.read('Tails_CPU_routine', 2) == 6
		and not g.read('Tails_CPU_reach_state', 2) and not g.get(fox, 'obControl'),
		descent=descent, both_riding=together, height_gap=g.get(lead, 'obY', 2)-g.get(fox, 'obY', 2))


def main():
	p = argparse.ArgumentParser(description=__doc__)
	for name in ('core', 'rom', 'listing', 'output'):
		p.add_argument('--' + name, type=Path, required=True)
	p.add_argument('--system-directory', type=Path)
	p.add_argument('--pal', action='store_true')
	p.add_argument('--probe', action='store_true')
	args = p.parse_args()
	g = Genesis(args.core, args.rom, args.listing, args.output, args.pal,
		system_directory=args.system_directory)
	title = g.save()
	def pickup(player):
		boot_level(g, zone=8, player=player)
		isolate(g)
		place(g, 'v_player', 160, 600)
		place(g, 'v_player2', 160, 564)
		reset_cpu(g)
		g.write('Camera_X_pos', 0, 2)
		g.write('Camera_Y_pos', 470, 2)
		g.put('v_player2', 'tails_flight_flag', 1)
		g.put('v_player2', 'tails_flight_energy', g.s['Tails_FlightBudget'])
		g.write('Tails_CPU_idle_timer', 600, 2)

	pickup(0)
	g.run()
	assert g.read('Flying_carrying_Sonic_flag') == 1, 'Fixture never picked up Sonic'
	picked = g.save()
	rows = []

	# Repeat pickup with the other Object 01 passenger. Keep Sonic's more
	# extensive release/collision fixtures below on the original state.
	g.restore(title)
	pickup(g.s['PlayerMode_KnucklesAndTails'])
	g.run()
	assert g.read('Flying_carrying_Sonic_flag') == 1
	assert g.get('v_player', 'obFrame') == 0x62, 'S&K carry center pose on pickup'
	assert g.get('v_player', 'obMap', 4) == g.s['Map_Knuckles']
	# Exercise the exact remapped S&K sequence, including its loop sentinel.
	# Advance the visual timer explicitly rather than requiring a long flight.
	g.put('v_player', 'obAniFrame', 0)
	for expected in [0x62]*2 + [0xDE]*6 + [0xDF]*6 + [0x62]*3:
		g.put('v_player', 'obTimeFrame', 0)
		# A VBlank while waiting for the CD can pass without a player update.
		tick = g.read('Timer_frames', 2)
		for _ in range(4):
			g.run()
			if g.read('Timer_frames', 2) != tick:
				break
		assert g.read('Timer_frames', 2) == (tick + 1) & 0xFFFF, 'Expected one carry update'
		assert g.read('Flying_carrying_Sonic_flag') == 1
		assert g.get('v_player', 'obFrame') == expected
		assert g.get('v_player', 'obTimeFrame') == g.s['Sonic_CarriedFrameDelay']
	g.video.save(args.output / 'knuckles-carry.png')
	g.buttons = {0}
	g.run(2)
	assert not g.read('Flying_carrying_Sonic_flag') and g.get('v_player', 'jumping')
	rows.append({'case': 'Knuckles pickup, hanging and jump-off', 'passed': True})
	g.restore(picked)

	def sample():
		fields = (('obX', 2), ('obY', 2), ('obVelY', 2), ('obRoutine', 1),
			('obControl', 1), ('obStatus', 1), ('obAnim', 1), ('tails_flight_flag', 1))
		return {'carry': g.read('Flying_carrying_Sonic_flag'), **{
			actor: {field: g.get(actor, field, size) for field, size in fields}
			for actor in ('v_player', 'v_player2')}}

	def finish(label, ok, **detail):
		rows.append({'case': label, 'passed': bool(ok), **detail})
		print(rows[-1], flush=True)
		assert not g.read('v_errortype'), (label, 'ROM exception')
		if not args.probe:
			assert ok, rows[-1]

	attached = True
	for _ in range(48):
		g.run()
		attached &= (g.read('Flying_carrying_Sonic_flag') == 1 and
			g.get('v_player', 'obControl') == 3 and
			g.get('v_player', 'obY', 2) - g.get('v_player2', 'obY', 2) == g.s['Tails_CarriedYOffset'])
	finish('ordinary carry remains attached', attached)

	for label, victim, rings in (('carrier hurt', 'v_player2', 99),
			('carrier killed', 'v_player2', 0), ('passenger hurt', 'v_player', 99)):
		g.restore(picked)
		g.write('v_rings', rings, 2)
		spawn(g, 'SMZ_Electro', g.get(victim, 'obX', 2),
			g.get(victim, 'obY', 2) - (12 if victim == 'v_player2' else -8), 1)
		trace = []
		for tick in range(40):
			g.run()
			trace.append(sample())
			if g.get(victim, 'obRoutine') >= 4:
				break
		else:
			(args.output / 'missed-shock.json').write_text(json.dumps(trace))
			raise AssertionError((label, 'Electrocuter never hit the intended actor', sample()))
		expected = 6 if not rings else 4
		assert g.get(victim, 'obRoutine') == expected, (label, sample())
		g.video.save(args.output / (label.replace(' ', '-') + '-hit.png'))
		g.run()  # the next player update must detach before Tails's recoil moves
		after = sample()
		ok = after['carry'] == 0 and after['v_player']['obControl'] == 0
		if victim == 'v_player2':
			ok &= after['v_player']['obRoutine'] == 2 and bool(after['v_player']['obStatus'] & 2)
			start_y = g.get('v_player', 'obY', 2)
			g.run(12)
			ok &= g.get('v_player', 'obY', 2) > start_y
			g.video.save(args.output / (label.replace(' ', '-') + '-fall.png'))
			g.run(150)
			ok &= g.get('v_player', 'obRoutine') == 2 and not g.get('v_player', 'obStatus') & 2
		else:
			ok &= after['v_player']['obRoutine'] == 4 and after['v_player']['obAnim'] == g.s['AniIDSonAni_Hurt']
		(args.output / (label.replace(' ', '-') + '-trace.json')).write_text(json.dumps(trace))
		finish(label, ok, hit_tick=tick, after=after)

	g.restore(picked)
	g.buttons = {0}
	g.run(2)
	finish('passenger jumps off', not g.read('Flying_carrying_Sonic_flag') and
		not g.get('v_player', 'obControl') and g.get('v_player', 'jumping') == 1 and
		g.get('v_player', 'obAnim') == g.s['AniIDSonAni_Roll'] and
		g.get('v_player', 'obVelY', 2) == 0xFC80, after=sample())
	g.buttons = set()

	g.restore(picked)
	spawn(g, 'Obj18', 160, 670)
	for tick in range(120):
		g.run()
		if not g.read('Flying_carrying_Sonic_flag'):
			break
	finish('passenger reaches a platform', tick < 119 and
		not g.get('v_player', 'obControl') and g.get('v_player', 'obRoutine') == 2)

	for control in (1, 3, 0x81):
		g.restore(picked)
		g.put('v_player2', 'obControl', control)
		g.run(2)
		locked = sample()
		ok = not g.get('v_player2', 'tails_flight_flag') and not g.read('Flying_carrying_Sonic_flag')
		ok &= not g.get('v_player', 'obControl') and g.get('v_player2', 'obControl') == control
		g.put('v_player2', 'obControl', 0)
		velocity = g.get('v_player2', 'obVelY', 2)
		# A video frame can end before this actor's next movement update.
		for _ in range(4):
			g.run()
			if g.get('v_player2', 'obVelY', 2) != velocity:
				break
		ok &= g.get('v_player2', 'obVelY', 2) == (velocity + 0x38) & 0xFFFF
		finish(f'carrier object lock ${control:02X}', ok, velocity=velocity, locked=locked, after=sample())

	# A normal hurt companion has no passenger; the early return preserves Sonic.
	g.restore(picked)
	g.write('Flying_carrying_Sonic_flag', 0, 2)
	g.put('v_player', 'obControl', 0x81)
	g.put('v_player2', 'obRoutine', 4)
	g.put('v_player2', 'obAnim', g.s['AniIDSonAni_Hurt'])
	g.run(2)
	finish('unrelated hurt preserves Sonic lock', g.get('v_player', 'obControl') == 0x81)

	# The MMZ room uses independent collision paths. Clear a patch of terrain
	# so either lane puts the same two actors in reach of one another.
	g.restore(title)
	boot_level(g, zone=15, act=1)
	clear_scene(g)
	stage = g.save()

	def set_path(actor, lane):
		g.put(actor, 'obTopSolidBit', 0x0E0F if lane else 0x0C0D, 2)
		gfx = g.get(actor, 'obGfx', 2) & 0x7FFF
		g.put(actor, 'obGfx', gfx if lane else gfx|0x8000, 2)

	for sonic_path in (0, 1):
		for tails_path in (0, 1):
			g.restore(stage)
			place(g, 'v_player', 640, 608)
			place(g, 'v_player2', 640, 572)
			reset_cpu(g)
			g.write('Flying_carrying_Sonic_flag', 0, 2)
			g.write('Tails_CPU_idle_timer', 600, 2)
			g.put('v_player2', 'tails_flight_flag', 1)
			g.put('v_player2', 'tails_flight_energy', g.s['Tails_FlightBudget'])
			set_path('v_player', sonic_path)
			set_path('v_player2', tails_path)
			g.run(2)
			expected = sonic_path == tails_path
			finish(f'MMZ pickup on paths {sonic_path}/{tails_path}',
				g.read('Flying_carrying_Sonic_flag') == expected and
				g.get('v_player', 'obControl') == (3 if expected else 0), after=sample())
			if not expected:
				continue
			grip = g.save()
			for switched in (('v_player',), ('v_player2',), ('v_player', 'v_player2')):
				g.restore(grip)
				for actor in switched:
					set_path(actor, 1-sonic_path)
				g.run(2)
				still_together = len(switched) == 2
				finish(f'MMZ path {sonic_path} grip changes for {" and ".join(switched)}',
					g.read('Flying_carrying_Sonic_flag') == still_together and
					g.get('v_player', 'obControl') == (3 if still_together else 0) and
					(still_together or g.read('Tails_Carry_RegrabDelay') > 0) and
					bool(g.get('v_player2', 'tails_flight_flag')), after=sample())

	if 'Tails_CPU_FollowFlight' in g.s:
		flight_cases(g, title, finish)
		twin_bridge(g, title, finish)
	elif not args.probe:
		raise AssertionError('Missing companion flight support')

	(args.output / 'report.json').write_text(json.dumps({'passed': all(row['passed'] for row in rows),
		'region': 'PAL' if args.pal else 'NTSC', 'checks': rows}, indent=2) + '\n')
	g.close()


if __name__ == '__main__':
	main()
