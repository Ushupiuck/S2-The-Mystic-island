#!/usr/bin/env python3
"""Exercise real timeouts and zero-ring monitor deaths through both Over cards.

Physical buttons must still advance the cards. Hurt/death Debug entry before
the cards is covered independently by check_debug_states.py.
"""
from pathlib import Path
import argparse
import json

from genesis_test_core import Genesis
from check_debug_states import check_clock, press_debug
from check_object_course import boot_level
from check_companion_followup import isolate, spawn, place, reset_cpu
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


def check_void_debug(g):
	"""Fall below the real level boundary, then try B on either side of the debit."""
	baseline = g.save()
	partner = g.get('v_player2', 'code') == g.s['Obj02']
	for running in (0, 1):
		g.restore(baseline)
		g.write('v_lives', 3)
		g.write('Debug_mode_flag', 1)
		g.write('f_timecount', running)
		x, y = (g.get('v_player', field, 2) for field in ('obX', 'obY'))
		bottom = max(g.read(field, 2) for field in ('Camera_Max_Y_pos', 'Camera_Max_Y_pos_target'))
		place(g, 'v_player', x, bottom + 225)
		if partner:
			reset_cpu(g)
			if running:
				place(g, 'v_player2', x + 90, y - 116)
				g.put('v_player2', 'obControl', 0x81)
				g.write('Tails_CPU_routine', 4, 2)  # already flying when the lead falls
		for _ in range(150):
			g.run()
			assert g.get('v_player', 'code') and g.read('v_lives') == 3
			if (g.get('v_player', 'obRoutine') == 6 and
					g.get('v_player', 'obY', 2) > g.read('Camera_Y_pos', 2) + g.s['Sonic_DeathScreenMargin']):
				break
		else:
			raise AssertionError('Player never fell below the camera')
		before = g.save()
		g.run()
		assert not g.get('v_player', 'code') and g.read('v_lives') == 2
		assert not g.read('f_lockctrl') and g.read('Debug_mode_flag')
		assert g.get('v_restarttimer', 'code') == g.s['Player_RestartCountdown']
		assert g.get('v_restarttimer', 'obTimeFrame') == 60
		if partner:
			history = g.read('Sonic_Pos_Record_Index', 2)
			# Flight tracks a recorded position 16 ticks behind the last sample.
			target = g.s['Sonic_Pos_Record_Buf'] + ((history - 17*4) & 0xFF)
			target_y = g.read(target + 2, 2)
			assert g.read(target, 2) == x and bottom <= target_y < bottom + 224
		for tick in range(59):
			g.buttons = ({0}, set(), {0, 8}, set())[tick % 4]
			g.run()
			assert not g.get('v_player', 'code') and not g.read('Debug_placement_mode', 2)
			assert g.read('v_lives') == 2 and not g.read('f_timecount')
			if partner:
				assert g.read('Sonic_Pos_Record_Index', 2) == history
				assert g.get('v_player2', 'code') == g.s['Obj02']
				assert g.get('v_player2', 'obRoutine') == 2
				assert g.read('Tails_CPU_routine', 2) == 4
				assert g.get('v_player2', 'obControl') == 0x81
				assert g.read('Tails_CPU_target_X', 2) == x
				assert g.read('Tails_CPU_target_Y', 2) == target_y
		g.buttons = set()
		assert g.get('v_restarttimer', 'obTimeFrame') == 1
		if partner:
			for _ in range(480):
				g.run()
				if (g.get('v_player', 'obRoutine') == 2 and g.read('f_timecount')
						and g.read('Tails_CPU_routine', 2) == 6):
					break
			else:
				raise AssertionError('Tails did not resume following after restart')
			assert g.read('v_lives') == 2
		g.restore(before)
		assert not g.read('f_timecount')
		press_debug(g, 1)
		g.run(3)
		g.put('v_player', 'obY', y - 32, 2)
		press_debug(g, 0)
		g.run(5)
		assert g.get('v_player', 'obRoutine') == 2 and g.read('v_lives') == 3
		assert g.read('f_timecount') == running and not g.read('f_timeover')
		if partner:
			g.run(120)
			assert g.read('Tails_CPU_routine', 2) == 6 and not g.get('v_player2', 'obControl')
			assert g.read('v_lives') == 3 and not g.read('v_errortype')
	g.restore(baseline)


def main():
	p = argparse.ArgumentParser(description=__doc__)
	for name in ('rom', 'listing', 'core', 'output'):
		p.add_argument('--' + name, type=Path, required=True)
	p.add_argument('--pal', action='store_true')
	p.add_argument('--player', type=int, choices=range(6), default=0)
	p.add_argument('--system-directory', type=Path)
	args = p.parse_args()
	g = Genesis(args.core, args.rom, args.listing, args.output, args.pal,
				system_directory=args.system_directory)
	boot_level(g, item=0, player=args.player)
	isolate(g)
	check_void_debug(g)
	g.put('v_player2', 'code', 0)
	baseline = g.save()
	rows = []
	def tiles(first, count):
		return bytes(g.vram[(first*32+i)^1] for i in range(count*32))

	# The spikes make lethal contact on tick 3. Test both sides of the HUD interrupt.
	for cause, lives in (('monitor', 3), ('monitor', 1), ('timeout', 3), ('timeout', 1),
						('spikes-first', 3), ('timeout-first', 3)):
		timeout = cause.startswith('timeout')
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
		elif cause.endswith('-first'):
			g.put('v_player', 'obStatusSecondary', 0)
			x, y = (g.get('v_player', f, 2) for f in ('obX','obY'))
			spawn(g, 'Spikes', x, y + g.get('v_player', 'obHeight') + 16)
			g.write('v_time', 9 << 16 | 59 << 8 | (58 if timeout else 57), 4)
			g.write('f_timecount', 0x80)
		else:
			g.write('v_time', 9 << 16 | 58 << 8 | 30, 4)
			g.write('f_timecount', 0x80)
			spawn(g, 'Monitor', 80, 860, 0)
			place(g, 'v_player', 80, 730)
			for f, v, n in [('obStatus', 6, 1), ('obAnim', g.s['AniIDSonAni_Roll'], 1),
							('obStatusSecondary', 0, 1),
							('obHeight', g.s['tails_roll_height' if args.player in (2, 5) else 'sonic_roll_height'], 1),
							('obWidth', g.s['tails_roll_width' if args.player in (2, 5) else 'sonic_roll_width'], 1)]:
				g.put('v_player', f, v, n)
		died = False
		for tick in range(360):
			g.run()
			if not died and g.get('v_player', 'obRoutine') == 6:
				died = True
				stopped = g.read('v_time', 4)
				assert bool(g.read('f_timeover')) == timeout, (cause, tick, stopped)
				assert not g.read('f_timecount')
				if cause.endswith('-first'):
					assert tick == 2 and stopped == 0x093B3B
			if died:
				assert g.read('v_time', 4) == stopped and not g.read('f_timecount')
			if g.get('v_player', 'obRoutine') == 8:
				break
		assert died and not g.get('v_player', 'code')
		assert g.read('v_lives') == lives-1 and not g.read('f_timecount')
		assert bool(g.read('f_timeover')) == time_over
		if timeout:
			assert g.read('v_time', 4) == 0x093B3B
		check_clock(g, g.rom[g.s['Art_HUD']:], tiles)
		if not show_card:
			assert g.get('v_restarttimer', 'obTimeFrame') == 60
			assert g.get('v_restarttimer', 'code') == g.s['Player_RestartCountdown']
			for _ in range(120):
				g.run()
				if g.get('v_restarttimer', 'obTimeFrame') == 0:
					break
			assert g.read('Level_Inactive_flag', 2) or g.get('v_player', 'obRoutine') != 8
			continue
		assert g.get('v_gameovertext1', 'code') == g.s['GameOver']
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
		if cause.endswith('-first'):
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
