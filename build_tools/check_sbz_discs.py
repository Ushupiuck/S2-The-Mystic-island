#!/usr/bin/env python3
"""Ride authored SMZ2/MMZ2 wheels with actual player and CD terrain physics.

Debug establishes each approach, then switches off. The real size laser creates
miniature forms. Damage flashing isolates nearby hazards; terrain, controllers,
input, animation and rendering remain live. These are focused placement scenes.
"""
from pathlib import Path
import argparse
import hashlib
import json
import tempfile

from genesis_test_core import Genesis
from object_layout import decode
from check_object_course import boot_level, objects
from check_terrain_momentum import shrink, signed

ROOT = Path(__file__).resolve().parents[1]


def sample(g, disc):
	return {field: g.get('v_player', field, size) for field, size in
		(('obX', 2), ('obY', 2), ('obVelX', 2), ('obVelY', 2), ('obInertia', 2),
		('obStatus', 1), ('obAngle', 1), ('obRoutine', 1), ('stick_to_convex', 1))} | {
		'attached': bool(g.get(disc, 'SMZ_disc_sonic_attached')),
		'path': g.get('v_player', 'obTopSolidBit')}


def ride(g, disc, frames, trace, minimum_laps=2):
	attached = False
	count = winding = 0
	previous = None
	direction = -1 if signed(g.get(disc, 'SMZ_disc_spot_speed', 2)) < 0 else 1
	for tick in range(frames):
		g.run()
		row = sample(g, disc)
		trace.append(row)
		assert not g.read('v_errortype'), ('ROM exception', row)
		if not attached and not row['attached']:
			continue
		attached = True
		assert row['attached'] and row['stick_to_convex'], ('Lost disc', trace[-5:])
		assert not row['obStatus'] & 2, ('Became airborne', trace[-5:])
		assert row['obRoutine'] == 2, ('Hurt/dead on disc', row)
		if previous is not None:
			winding += (row['obAngle']-previous+128) % 256-128
		previous = row['obAngle']
		count += 1
	assert count >= frames-60, ('Did not land on disc', count, trace[-5:])
	assert direction*winding >= minimum_laps*256, ('Incomplete laps', winding, count)
	return dict(riding_frames=count, net_laps=winding/256)


def main():
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument('--core', type=Path, required=True)
	parser.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	parser.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	parser.add_argument('--output', type=Path)
	parser.add_argument('--system-directory', type=Path)
	parser.add_argument('--captures', type=Path)
	parser.add_argument('--zone', choices=('smz', 'mmz', 'all'), default='smz')
	parser.add_argument('--era', type=int, choices=range(4), help='MMZ era; default checks all four')
	parser.add_argument('--sizes', choices=('full', 'mini', 'both'), default='both')
	parser.add_argument('--wheel', type=int, help='Only this placement index in the unfiltered layout')
	parser.add_argument('--player', type=int, choices=(1, 2), help='Solo Sonic or Tails; default checks both')
	parser.add_argument('--pal', action='store_true')
	parser.add_argument('--reverse', action='store_true', help='Reinitialize each controller in the opposite direction')
	parser.add_argument('--width', type=int, choices=range(16, 257, 16), help='Override capture width before the constructor')
	parser.add_argument('--height', type=int, choices=range(16, 257, 16), help='Override capture height before the constructor')
	parser.add_argument('--probe', action='store_true', help='Continue surveying failed placements')
	args = parser.parse_args()
	if args.output:
		args.output.parent.mkdir(parents=True, exist_ok=True)
	if args.captures:
		args.captures.mkdir(parents=True, exist_ok=True)
	checks = []
	with tempfile.TemporaryDirectory(prefix='running-discs-') as directory:
		g = Genesis(args.core, args.rom, args.listing, Path(directory), args.pal,
			system_directory=args.system_directory)
		try:
			title = g.save()
			zones = ('smz', 'mmz') if args.zone == 'all' else (args.zone,)
			for zone in zones:
				layout = ROOT/'level/objects'/('SMZ_2.bin' if zone == 'smz' else 'LV0F_2.bin')
				rows = [row for row in decode(layout.read_bytes()) if row[2] == 0xA1]
				eras = (0,) if zone == 'smz' else range(4) if args.era is None else (args.era,)
				for era in eras:
					for player in ((1, 2) if args.player is None else (args.player,)):
						for miniature in ((False, True) if args.sizes == 'both' else (args.sizes == 'mini',)):
							g.restore(title)
							boot_level(g, zone=8 if zone == 'smz' else 15, act=1, player=player, timezone=era)
							assert g.read('Current_Timezone') == era, 'Requested era did not load'
							if miniature:
								shrink(g)
							initial = g.save()
							for index, (x, yflags, _, presence, subtype) in enumerate(rows):
								if (args.wheel is not None and index != args.wheel) or not presence & (0x40, 0x20, 0x80, 0x80)[era]:
									continue
								y = yflags & 0xFFF
								stem = f'{zone}-era-{era}-player-{player}-mini-{int(miniature)}-wheel-{index}'
								trace = []
								row = dict(case=stem, x=x, y=y, subtype=subtype, passed=False)
								try:
									g.restore(initial)
									g.write('Debug_mode_flag', 1)
									g.buttons = {0}; g.run(); g.buttons = set(); g.run(2)
									assert g.read('Debug_placement_mode', 2), 'Debug did not start'
									g.put('v_player', 'obX', x, 2)
									g.put('v_player', 'obY', y-96, 2)
									# Wait for the normal camera/loading window. The far MMZ
									# wheel takes more than 240 updates to pan to from the start.
									for _ in range(600):
										g.run()
										if (abs(g.read('Camera_X_pos', 2)+160-x) <= 32
											and (y-g.read('Camera_Y_pos', 2)) & g.s['Level_YWrapMask'] < 224):
											break
									else:
										raise AssertionError('Camera did not reach the wheel')
									g.run(8)
									disc = next(a for a in objects(g, 0xA1) if
										g.get(a, 'SMZ_disc_origX', 2) == x and g.get(a, 'SMZ_disc_origY', 2) == y)
									if args.reverse or args.width or args.height:
										configured = subtype
										if args.reverse:
											configured = (configured & 0xFFF) | (0x4000 if subtype & 0x8000 else 0xC000)
										if args.width: configured = (configured & ~0xF0) | ((args.width//16-1) << 4)
										if args.height: configured = (configured & ~15) | (args.height//16-1)
										g.put(disc, 'obX', x, 2); g.put(disc, 'obY', y, 2)
										g.put(disc, 'obSubtype', configured, 2)
										g.put(disc, 'SMZ_disc_sonic_attached', 0, 2)
										g.put(disc, 'code', g.s['SMZ_RunningDisc'])
										g.run()	# ordinary object-manager construction, then normal game frames
										row['configured_subtype'] = configured
									g.buttons = {0}; g.run(); g.buttons = set(); g.run()
									assert not g.read('Debug_placement_mode', 2)
									g.put('v_player', 'flashtime', 1800, 2)
									row.update(ride(g, disc, 360, trace))
									if args.captures:
										g.video.save(args.captures/(stem+'-laps.png'))
									# Jump from the upper arc, using normal input/head clearance.
									for _ in range(160):
										if ((g.get('v_player', 'obAngle')+24) & 255) < 48:
											break
										g.run()
									else:
										raise AssertionError('Never returned to upper arc')
									before_jump = g.save()
									g.buttons = {8}; g.run(3); g.buttons = set()
									assert g.get('v_player', 'obStatus') & 2, 'Jump failed'
									assert not g.get('v_player', 'stick_to_convex'), 'Jump kept convex flag'
									assert not g.get(disc, 'SMZ_disc_sonic_attached'), 'Jump kept disc attachment'
									row['jump_release'] = True
									g.restore(before_jump)
									g.buttons = {5}; g.run(2); g.buttons = set()
									assert g.get('v_player', 'obStatus') & 4, 'Did not roll'
									row['rolling'] = ride(g, disc, 90, trace, minimum_laps=1)
									row['passed'] = True
								except (AssertionError, StopIteration) as error:
									row['error'] = str(error) or type(error).__name__
									row['state'] = dict(x=g.get('v_player', 'obX', 2), y=g.get('v_player', 'obY', 2),
										camera_x=g.read('Camera_X_pos', 2), camera_y=g.read('Camera_Y_pos', 2),
										era=g.read('Current_Timezone'), path=g.get('v_player', 'obTopSolidBit'))
									if args.captures:
										g.video.save(args.captures/(stem+'-failure.png'))
										(args.captures/(stem+'.state')).write_bytes(g.save())
								finally:
									if args.captures:
										(args.captures/(stem+'.json')).write_text(json.dumps(trace)+'\n')
								checks.append(row)
								print(row, flush=True)
		finally:
			g.close()
	report = dict(region='PAL' if args.pal else 'NTSC', passed=sum(row['passed'] for row in checks),
		rom_sha256=hashlib.sha256(args.rom.read_bytes()).hexdigest(), checks=checks)
	if args.output:
		args.output.write_text(json.dumps(report, indent=2)+'\n')
	print(f"{report['passed']} / {len(checks)} authored running-disc scenes passed.")
	assert args.probe or (checks and all(row['passed'] for row in checks))


if __name__ == '__main__':
	main()
