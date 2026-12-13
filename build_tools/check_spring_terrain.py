#!/usr/bin/env python3
"""Check spring approaches, landings and passive plates on authored GHZ terrain.

Only the starting actors and springs are staged. Ordinary game frames handle
terrain, input, contacts, animation and sound. Source layouts stay unchanged.
"""
from itertools import product
from pathlib import Path
import argparse
import json

from check_companion_followup import isolate, place, spawn
from check_object_course import boot_level
from check_rising_crushers import hold, seek
from check_terrain_momentum import floor_surface, signed
from genesis_test_core import Genesis

ROOT = Path(__file__).resolve().parents[1]
SCENES = (('bump', 0x150), ('downhill', 0x6A0), ('ledge', 0x840))
FIELDS = (('obX', 2), ('obY', 2), ('obVelX', 2), ('obVelY', 2),
	('obStatus', 1), ('obAngle', 1), ('obRoutine', 1))


def state(g, actor, spring):
	return dict((field, g.get(actor, field, size)) for field, size in FIELDS) | {
		'spring_code': g.get(spring, 'code'),
		'sound_timer': g.get(spring, 'Spring_sfxTimer'),
		'spring_status': g.get(spring, 'obStatus')}


def advance(g, actor, spring, trace):
	for _ in range(12):
		g.run()
		assert not g.read('v_errortype'), 'ROM exception'
		if g.read('v_vbla_counter') == 1:
			break
	else:
		raise AssertionError('Object pass did not finish')
	row = state(g, actor, spring)
	trace.append(row)
	assert row['spring_code'], 'Fixture spring unloaded'
	assert row['obRoutine'] == 2, row
	return row


def actor_at(g, actor, x, y, path, airborne=True):
	place(g, actor, x, y, airborne)
	g.put(actor, 'obTopSolidBit', 12 + path * 2)
	g.put(actor, 'obLRBSolidBit', 13 + path * 2)
	g.put(actor, 'invtime', 6000, 2)
	g.put(actor, 'obStatusSecondary', 2)
	hold(g, actor)


def setup(g, stage, actor, x, ground, subtype, flags, path):
	g.restore(stage)
	isolate(g)
	# Mark placed objects as loaded so only this fixture owns local contacts.
	g.placement_write(0, int.from_bytes(b'\x80' * g.placement_capacity(), 'big'), g.placement_capacity())
	for other in ('v_player', 'v_player2'):
		place(g, other, x - 100, ground - 100)
		g.put(other, 'obControl', 0x81)
	y = ground - (48 if flags & 2 else 16)
	spring = spawn(g, 'Springs', x, y, subtype)
	g.put(spring, 'obStatus', flags)
	g.put(spring, 'obRender', flags | 4)
	g.write('f_playerctrl', 0)
	actor_at(g, actor, x - 80, ground - 100, path)
	trace = []
	advance(g, actor, spring, trace)
	assert g.get(spring, 'obRoutine') in (2, 4, 6, 8, 10)
	return spring, y


def check_launch(row, orientation, color, flags):
	strength = (0x740 if color else 0xB40) if orientation == 0x30 else (0xA00 if color else 0x1000)
	vx, vy = signed(row['obVelX']), signed(row['obVelY'])
	if orientation == 0x10:
		assert vx == (-strength if flags & 1 else strength), row
	elif orientation == 0:
		assert vy == (strength if flags & 2 else -strength), row
	else:
		normal = ((-vx if flags & 1 else vx) + (vy if flags & 2 else -vy)) // 2
		# A VBlank boundary may include one airborne gravity update.
		assert abs(normal - strength) <= 0x38, (normal, strength, row)
		assert row['obStatus'] & 2 and not row['obStatus'] & 8, row


def walk(g, stage, actor, x, ground, color, flip, path, cross_top=False):
	spring, y = setup(g, stage, actor, x, ground, 0x10 | color, flip, path)
	direction = -1 if flip else 1
	start = x + direction * 80
	floor, angle = floor_surface(g, start, 0x300, 0x700)
	profile = [floor_surface(g, px, 0x300, 0x700)[0]
		for px in range(min(start, x), max(start, x) + 1, 8)]
	assert max(profile) - min(profile) >= 2, 'Approach missed uneven terrain'
	actor_at(g, actor, start, floor - g.get(actor, 'default_y_radius') - 1, path, False)
	g.put(actor, 'obAngle', angle & 0xFE)
	g.put(actor, 'obInertia', -direction * 0x400, 2)
	hold(g, actor, 6 if direction > 0 else 7)
	trace = []
	for _ in range(64):
		row = advance(g, actor, spring, trace)
		if cross_top:
			assert not row['sound_timer'], ('Walking across the top launched the actor', row)
			if row['obX'] < x - 32:
				assert any(r['obStatus'] & 8 for r in trace), 'Missed the horizontal spring top'
				break
		elif row['sound_timer']:
			check_launch(row, 0x10, color, flip)
			break
	else:
		raise AssertionError(('Unfinished horizontal approach', cross_top, trace[-1]))
	return trace


def drop(g, stage, actor, x, ground, orientation, color, flip, path, match):
	subtype = orientation | color | 0x1000 | (path * 0x800 if match else (1 - path) * 0x800)
	spring, y = setup(g, stage, actor, x, ground, subtype, flip, path)
	target = x + ((-12 if flip else 12) if orientation == 0x30 else 0)
	actor_at(g, actor, target, y - g.get(actor, 'default_y_radius') - 56, path)
	g.put(actor, 'obVelY', 0x180, 2)
	trace = []
	for _ in range(48):
		row = advance(g, actor, spring, trace)
		if row['sound_timer']:
			assert match, ('Wrong-path spring launched the actor', row)
			check_launch(row, orientation, color, flip)
			break
		if not match:
			assert not row['obStatus'] & 8, ('Wrong-path spring retained support', row)
			if not row['obStatus'] & 2:
				break
	else:
		raise AssertionError(('Spring or terrain landing did not occur', trace[-1]))
	if match:
		assert trace[-1]['sound_timer'], 'Actor landed on terrain without touching the spring'
	else:
		assert not trace[-1]['sound_timer'] and not trace[-1]['obStatus'] & 2
	return trace


def backing(g, stage, actor, x, ground, orientation, color, flip, path):
	spring, y = setup(g, stage, actor, x, ground, orientation | color, flip | 2, path)
	target = x + ((12 if flip else -12) if orientation == 0x30 else 0)
	top = y - (16 if orientation == 0x30 else 9)
	actor_at(g, actor, target, top - g.get(actor, 'default_y_radius') - 40, path)
	g.put(actor, 'obVelY', 0x100, 2)
	trace = []
	for _ in range(40):
		row = advance(g, actor, spring, trace)
		assert not row['sound_timer'], ('Passive plate triggered a launch', row)
		if row['obStatus'] & 8:
			break
	else:
		raise AssertionError(('Backing plate did not catch the falling actor', trace[-1]))
	for _ in range(8):
		row = advance(g, actor, spring, trace)
		assert row['obStatus'] & 8 and not row['sound_timer'], row
		assert row['obY'] + g.get(actor, 'obHeight') == top, row
	# Walk off the back onto the authored bump, slope or ledge.
	hold(g, actor, 7 if flip else 6)
	for _ in range(64):
		row = advance(g, actor, spring, trace)
		assert not row['sound_timer'], ('Walking off the backing plate triggered a launch', row)
		if not row['obStatus'] & 10:
			break
	else:
		raise AssertionError(('Actor did not leave the plate and land on terrain', trace[-1]))
	return trace


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom', type=Path, default=ROOT / 's2built.bin')
	p.add_argument('--listing', type=Path, default=ROOT / 'md-main.lst')
	p.add_argument('--core', type=Path, required=True)
	p.add_argument('--system-directory', type=Path, required=True)
	p.add_argument('--output', type=Path, required=True)
	p.add_argument('--pal', action='store_true')
	p.add_argument('--smoke', action='store_true', help='Sonic on the bump, primary path and red springs')
	args = p.parse_args()
	args.output.mkdir(parents=True, exist_ok=True)
	g = Genesis(args.core, args.rom, args.listing, args.output, args.pal, system_directory=args.system_directory)
	report = []
	case = None
	try:
		for player in ((0,) if args.smoke else (0, 2)):
			g.core.retro_reset()
			g.buttons = g.buttons2 = set()
			boot_level(g, zone=0, player=player)
			entry = g.save()
			for scene, x in (SCENES[:1] if args.smoke else SCENES):
				g.restore(entry)
				ground, _ = floor_surface(g, x, 0x300, 0x700)
				seek(g, x, ground - 64)
				stage = g.save()
				actors = ('v_player',) if args.smoke or player == 2 else ('v_player', 'v_player2')
				paths = (0,) if args.smoke else (0, 1)
				colors = (0,) if args.smoke else (0, 2)
				for actor, path, color, flip in product(actors, paths, colors, (0, 1)):
					case = dict(scene=scene, player=player, actor=actor, path=path, color=color, flip=flip)
					# The step at $880 is 32 pixels high. A spring flush with it
					# catches feet on top. Leave a runway for a separate side hit.
					if scene == 'ledge' and not flip:
						top_x = 0x860
						top_floor, _ = floor_surface(g, top_x, 0x300, 0x700)
						trace = walk(g, stage, actor, top_x, top_floor, color, flip, path, cross_top=True)
						report.append(dict(case, kind='cross-top', frames=len(trace)))
					trace = walk(g, stage, actor, x, ground, color, flip, path)
					report.append(dict(case, kind='walk', frames=len(trace)))
					for orientation in (0, 0x30):
						for match in (True, False):
							trace = drop(g, stage, actor, x, ground, orientation, color, flip, path, match)
							report.append(dict(case, kind='drop', orientation=orientation, match=match, frames=len(trace)))
							if match and path == color == 0 and actor == 'v_player':
								g.video.save(args.output / f'{scene}-player{player}-flip{flip}-launch-{orientation:02X}.png')
						trace = backing(g, stage, actor, x, ground, orientation, color, flip, path)
						report.append(dict(case, kind='backing', orientation=orientation, frames=len(trace)))
					if path == color == 0 and actor == 'v_player':
						g.video.save(args.output / f'{scene}-player{player}-flip{flip}.png')
				print(f'Passed {scene}, player mode {player}', flush=True)
	finally:
		if case is not None:
			g.video.save(args.output / 'last-scene.png')
			(args.output / 'last-case.json').write_text(json.dumps(case, indent=2) + '\n', newline='\r\n')
		g.close()
	(args.output / 'report.json').write_text(json.dumps(dict(pal=args.pal, cases=report), indent=2) + '\n', newline='\r\n')
	print(f'Passed {len(report)} uneven-terrain spring cases.', flush=True)


if __name__ == '__main__':
	main()
