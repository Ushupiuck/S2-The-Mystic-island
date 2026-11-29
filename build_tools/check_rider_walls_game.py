#!/usr/bin/env python3
"""Compare the real SMZ1 girder corner with/without collision workarounds.

Object positions and rider ownership stage the real motion leg. The regular
game executor then carries the actor; terrain and collision code are untouched.
The monitor and barrier changes exist only in this disposable emulator state.
"""
import argparse
from itertools import product
import json
from pathlib import Path

from check_companion_followup import place, spawn
from check_object_course import boot_level
from check_rising_crushers import ACTORS, find_support, hold, seek, set_rider
from genesis_test_core import Genesis

ROOT = Path(__file__).resolve().parents[1]
ORIGIN = (0x06A0, 0x0618)


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	p.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	p.add_argument('--core', type=Path, required=True)
	p.add_argument('--system-directory', type=Path, required=True)
	p.add_argument('--output', type=Path, required=True)
	p.add_argument('--pal', action='store_true')
	p.add_argument('--probe', action='store_true')
	p.add_argument('--smoke', action='store_true', help='Check the representative Sonic scene in Present only')
	args = p.parse_args()
	g = Genesis(args.core, args.rom, args.listing, args.output, args.pal,
		system_directory=args.system_directory)
	initial, rows = g.save(), []
	x, y = ORIGIN
	for player, actors in ((0, ACTORS), (2, ACTORS[:1])):
		if args.smoke and player != 0:
			continue
		if args.smoke:
			actors = ACTORS[:1]
		for era in range(4):
			if args.smoke and era != 0:
				continue
			g.restore(initial)
			boot_level(g, zone=8, act=0, player=player, timezone=era)
			seek(g, x, y)
			support = find_support(g, 'SMZ_Girder', ('SMZ_gird_origX', 'SMZ_gird_origY'), x, y)
			loaded = g.save()
			for actor, path, duck, scene in product(actors, (0, 1), (False, True),
					('corner', 'monitor', 'barrier', 'bare-wall')):
				g.restore(loaded)
				for other in ACTORS:
					place(g, other, x+48, y-80)
					g.put(other, 'obControl', 0x81)
				if scene == 'monitor':
					spawn(g, 'Monitor', 0x0697, 0x05F1, g.s['MonitorType_Rings'])
					g.run(2)
				if scene in ('barrier', 'bare-wall'):
					barriers = [slot for slot in range(g.s['v_lvlobjspace']&65535,
						g.s['v_lvlobjend']&65535, g.s['object_size'])
						if g.get(slot, 'code') == g.s['SMZ_Invisibarrier'] and
						(g.get(slot, 'obX', 2), g.get(slot, 'obY', 2)) == (0x700, 0x5D8)]
					assert len(barriers) <= 1
					if scene == 'bare-wall':
						for barrier in barriers:
							g.put(barrier, 'code', 0)
					elif not barriers:
						spawn(g, 'SMZ_Invisibarrier', 0x700, 0x5D8, 0x17)
						g.run(2)
				right = scene in ('barrier', 'bare-wall')
				for field, value, size in (
						('obX', (x if right else x+96)<<16, 4),
						('obY', (y if right else y+48)<<16, 4),
						('obVelX', 0x100 if right else -0x100, 2),
						('obVelY', 0 if right else -0x40, 2),
						('SMZ_gird_time', 96, 2), ('SMZ_gird_set', 8 if right else 0x18, 1),
						('SMZ_gird_delay', 0, 2), ('obStatus', 0, 1), ('obRender', 0x84, 1)):
					g.put(support, field, value, size)
				set_rider(g, actor, support, x+(48 if right else 64),
					g.get(support, 'obY', 2)-25, path)
				hold(g, actor, *((5,) if duck else ()))
				trace, death = [], None
				for tick in range(88 if right else 120):
					g.run()
					assert not g.read('v_errortype'), 'ROM exception'
					px, py = g.get(actor, 'obX', 2), g.get(actor, 'obY', 2)
					trace.append((px, py, g.get(support, 'obX', 2), g.get(support, 'obY', 2)))
					if g.get(actor, 'obRoutine') >= 6:
						death = tick
						break
					assert g.get(actor, 'obStatus') & 8, (scene, actor, 'lost support')
					assert py+g.get(actor, 'obHeight') == g.get(support, 'obY', 2)-25
				# The bare terrain wall starts at X=$6F0, matching the original
				# invisible barrier's left edge. Upper corner ends at $6A0.
				width = 7 if duck else 9
				limit = 0x6F0-width-1 if right else 0x6A0+width
				blocked = max(point[0] for point in trace) <= limit if right else (
					min(point[0] for point in trace) >= limit)
				# Shorter poses fit below the overhang before reaching its side.
				# They genuinely get squeezed when the girder subsequently rises.
				# Keeping those deaths proves the corner fix has not disabled crush.
				tails = g.get(actor, 'character_id') == g.s['CharacterID_Tails']
				expect_crush = not right and (duck or tails)
				ok = death is not None and death > 0 if expect_crush else death is None and blocked
				row = dict(player=player, actor=actor, era=era, path=path, duck=duck,
					scene=scene, passed=ok, death=death, expect_crush=expect_crush, limit=limit, final=trace[-1],
					min_x=min(point[0] for point in trace), max_x=max(point[0] for point in trace))
				rows.append(row)
				if era == path == 0 and actor == ACTORS[0] and not duck:
					stem = f'player-{player}-{scene}'
					g.video.save(args.output/f'{stem}.png')
					(args.output/f'{stem}.json').write_text(json.dumps(trace)+'\n')
				if not args.probe:
					assert ok, row
			print(f'Player {player}, era {era}: authored corner, monitor and right wall checked.', flush=True)
	g.close()
	(args.output/'game.json').write_text(json.dumps(rows, indent=2)+'\n')
	print(f'{sum(row["passed"] for row in rows)}/{len(rows)} live wall scenes passed.', flush=True)


if __name__ == '__main__':
	main()
