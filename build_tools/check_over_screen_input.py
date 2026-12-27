#!/usr/bin/env python3
"""Exercise real timeouts and zero-ring monitor deaths through both Over cards.

Physical buttons must still advance the cards. Hurt/death Debug entry before
the cards is covered independently by check_debug_states.py.
"""
from pathlib import Path
import argparse
import json

from genesis_test_core import Genesis
from check_debug_states import check_clock
from check_object_course import boot_level
from check_companion_followup import isolate, spawn, place
from import_ehz2_pp_background import nemesis


def check_over_v(g):
	"""Check the loaded quartet and its opaque pixels in the rendered OVER."""
	base = (g.s['ArtTile_Game_Over']+24)*32
	raw = bytes(g.vram[(base+i)^1] for i in range(4*32))
	colors = {c for byte in raw for c in (byte>>4, byte&15)}
	assert colors == {0,6,10,11,12}, ('Loaded V contains stray colors', colors)
	word = 'v_gameovertext2'
	frame = g.get(word, 'obFrame')
	assert frame in (1, 3)
	x0 = g.get(word, 'obX', 2)-128+(8 if frame == 1 else 12)+16
	y0 = g.get(word, 'obScreenY', 2)-128-8
	visible = white = 0
	for y in range(16):
		for x in range(16):
			tile = x//8*2+y//8
			packed = raw[tile*32+y%8*4+x%8//2]
			color = packed&15 if x&1 else packed>>4
			if not color:
				continue
			r, green, b = g.video.getpixel((x0+x,y0+y))
			assert not (r > green+8 and r > b+8), ('Red V pixel on screen', frame,x,y,(r,green,b))
			visible += 1
			white += min(r,green,b) >= 224
	assert white > 20, ('V was not visibly rendered', frame,white)
	return visible


def main():
	p = argparse.ArgumentParser(description=__doc__)
	for name in ('rom', 'listing', 'core', 'output'):
		p.add_argument('--' + name, type=Path, required=True)
	p.add_argument('--pal', action='store_true')
	p.add_argument('--player', type=int, choices=(0, 2, 3), default=0)
	p.add_argument('--system-directory', type=Path)
	args = p.parse_args()
	g = Genesis(args.core, args.rom, args.listing, args.output, args.pal,
				system_directory=args.system_directory)
	boot_level(g, item=0, player=args.player)
	isolate(g)
	g.put('v_player2', 'code', 0)
	baseline = g.save()
	rows = []
	def tiles(first, count):
		return bytes(g.vram[(first*32+i)^1] for i in range(count*32))

	# Include a timeout during a monitor death so it cannot restart the fall.
	for cause, lives in (('monitor', 3), ('monitor', 1), ('timeout', 3), ('timeout', 1), ('during-fall', 3)):
		timeout = cause != 'monitor'
		time_over = timeout and lives > 1
		show_card = timeout or lives == 1
		g.restore(baseline)
		g.write('Debug_mode_flag', 0)
		g.write('v_rings', 0, 2)
		g.write('v_lives', lives)
		g.write('v_continues', 0)
		if cause == 'timeout':
			g.write('v_time', 9 << 16 | 59 << 8 | 58, 4)
			g.write('f_timecount', 0x80)  # redraw the staged minute and seconds
		else:
			spawn(g, 'Monitor', 80, 860, 0)
			place(g, 'v_player', 80, 730)
			for f, v, n in [('obStatus', 6, 1), ('obAnim', g.s['AniIDSonAni_Roll'], 1),
							('obStatusSecondary', 0, 1),
							('obHeight', g.s['tails_roll_height' if args.player == 2 else 'sonic_roll_height'], 1),
							('obWidth', g.s['tails_roll_width' if args.player == 2 else 'sonic_roll_width'], 1)]:
				g.put('v_player', f, v, n)
		died = False
		for tick in range(360):
			g.run()
			if not died and g.get('v_player', 'obRoutine') == 6:
				died = True
				if cause == 'during-fall':
					g.run(8)
					velocity = g.get('v_player', 'obVelY', 2)
					g.write('v_time', 9 << 16 | 59 << 8 | 59, 4)
					g.write('f_timecount', 0x80)
					g.run(2)
					assert g.read('f_timeover') and not g.read('f_timecount')
					assert g.get('v_player', 'obVelY', 2) > velocity, 'Death fall restarted'
			if g.get('v_player', 'obRoutine') == 8:
				break
		assert died and g.get('v_player', 'obRoutine') == 8
		assert g.read('v_lives') == lives-1 and not g.read('f_timecount')
		assert bool(g.read('f_timeover')) == time_over
		if timeout:
			assert g.read('v_time', 4) == 0x093B3B
			check_clock(g, g.rom[g.s['Art_HUD']:], tiles)
		if not show_card:
			assert g.get('v_player', 'restart_countdown', 2) == 60
			assert not g.get('v_gameovertext1', 'code')
			for _ in range(120):
				g.run()
				if g.get('v_player', 'restart_countdown', 2) == 0:
					break
			assert g.read('Level_Inactive_flag', 2) or g.get('v_player', 'obRoutine') != 8
			continue
		assert not g.get('v_player', 'restart_countdown', 2)
		assert g.read('f_lockctrl') == g.s['PlayerInputLock_Over']
		frames = tuple(g.get(word, 'obFrame', 2) for word in ('v_gameovertext1', 'v_gameovertext2'))
		assert frames == ((2, 3) if time_over else (0, 1)), frames
		assert not g.read('v_jpadholdlogical', 2)
		g.write('Debug_mode_flag', 1)
		g.buttons = {0}  # B while words are still entering
		g.run(1)
		assert not g.read('Debug_placement_mode', 2)
		assert not g.read('v_jpadholdlogical', 2)
		g.buttons = set()
		for tick in range(120):
			g.run()
			if g.get('v_gameovertext1', 'obRoutine') == 4:
				break
		assert g.get('v_gameovertext1', 'obRoutine') == 4
		g.run(2)  # present the settled words in the VDP before checking pixels
		v_pixels = check_over_v(g)
		# TIME OVER uses the first two point tiles. A late primary
		# award must retire before it can upload into that lettering.
		popup = spawn(g, 'Points', 80, 840)
		g.put(popup, 'points_parent', g.s['v_player'] & 0xFFFF, 2)
		g.run(3)
		assert not g.get(popup, 'code')
		art = nemesis(g.rom[g.s['Nem_GameOver']:])
		base = g.s['ArtTile_Game_Over']*32
		assert bytes(g.vram[(base+i)^1] for i in range(len(art))) == art
		card = 'time-over' if time_over else 'game-over'
		image = 'last-life-timeout' if timeout and lives == 1 else card
		if cause == 'during-fall':
			image = cause
		g.video.save(args.output / (image+'.png'))
		g.buttons2 = {8}  # physical controller 2 C still advances the card
		g.run(1)
		g.buttons2 = set()
		assert not g.read('Debug_placement_mode', 2)
		if time_over:
			for tick in range(600):
				g.run()
				if (g.read('v_vbla_routine', 2) == g.s['Vint_Level'] and
						g.get('v_player', 'obRoutine') == 2 and
						g.read('f_timecount') and not g.read('f_lockctrl')):
					break
			else:
				raise AssertionError('Time Over did not restart with unlocked input')
		else:
			assert g.read('v_gamemode', 2) == g.s['SegaScreen']
			assert not g.read('f_lockctrl')
			g.run(3)
			assert not g.read('f_lockctrl')
		assert not g.read('v_errortype')
		rows.append({'card': card, 'cause': cause, 'starting_lives': lives,
						'v_opaque_pixels_checked': v_pixels,
						'debug_blocked': True, 'raw_controller2_advance': True,
						'input_unlocked_after_exit': True})
	(args.output / 'report.json').write_text(json.dumps(rows, indent=2) + '\n')
	print({'player': args.player, 'pal': args.pal, 'cases': rows})
	g.close()


if __name__ == '__main__':
	main()
