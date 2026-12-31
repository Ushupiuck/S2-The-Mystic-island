#!/usr/bin/env python3
"""Full-frame signpost fixtures: both entries, jumping hits, terrain and results.

RAM creates each scene; subsequent controller input/ROM physics and VDP DMA
execute normally. Focused actor repositioning is explicit, not a playthrough.
"""
import argparse
import json
import struct
from pathlib import Path
from genesis_test_core import Genesis
from check_object_course import boot_level
from check_companion_followup import isolate, spawn, place, reset_cpu
from check_sprite_assets import frames
from check_rising_crushers import seek


def fly_back_from_ghz2(g, x, y, resident):
	# Set down beside the waiting post, then use controller input all the
	# way past the last monitor and back up the cliff.
	near = g.save()
	place(g, 'v_player', x-125, y-56)
	g.run_level_updates(28)
	for tick in range(380):
		flap = tick < 10 or tick % 10 in (2, 3)
		g.buttons = {0, 6} if flap else {6}
		g.run_level_updates()
		if g.get('v_player', 'obX', 2) < 0x1D00 and g.get('v_player', 'obY', 2) < 0x400:
			break
	else:
		raise AssertionError('Tails did not clear the cliff on retreat')
	assert g.get('v_player', 'tails_flight_flag') and g.read('f_timecount')
	for name, art in resident.items():
		assert g.read_vram(g.s[name]*32, len(art)) == art, (name, 'flight retreat')
	g.buttons = set()
	g.restore(near)


def check_approach(g, player):
	from check_boss_shared_art import unpack

	def tiles(bank, count):
		return g.read_vram(g.s[bank]*32, count*32)

	def drain_art():
		for _ in range(120):
			if not g.read('v_plc_buffer', 4) and not g.read('Kos_modules_left', 2):
				g.run_level_updates(8)  # final DMA and two giant-ring animation ticks
				return
			g.run()
		raise AssertionError((zone, act, 'art queues stalled'))

	baseline = g.save()
	rom = bytes(g.rom)
	bank = 'ArtTile_Hidden_Points'
	bonus = unpack(rom, g.s['Kospm_Bonus'])
	slots = range(g.s['v_lvlobjspace'] & 0xFFFF, g.s['v_lvlobjend'] & 0xFFFF, g.s['object_size'])
	for zone, act, x, y, enemies, has_ring in (
			(0, 0, 0x2560, 0x6A2, ('Newtron', 'Chopper'), True),
			(0, 1, 0x1F60, 0x5A2, ('Newtron', 'Chopper'), False),
			(8, 0, 0x2260, 0x300, ('Bomb',), False),
			(15, 0, 0x1F40, 0x540, (), True),
			(15, 1, 0x1F40, 0xC0, (), True)):
		g.restore(baseline)
		boot_level(g, zone=zone, act=act, player=player, vram_clear=1)
		drain_art()
		# Check entire resident sheets, including Newtron's prefix below $47D.
		resident = {'ArtTile_'+name: unpack(rom, g.s['Kospm_'+name]) for name in enemies}
		for name, art in resident.items():
			assert tiles(name, len(art)//32) == art, (zone, act, name, 'level entry')
		if zone == 0:
			resident['ArtTile_GHZ_Edge_Wall'] = tiles('ArtTile_GHZ_Edge_Wall', 8)
		if zone == 15:
			resident['ArtTile_Wheel'] = tiles('ArtTile_Wheel', 8)
			if act == 0:
				resident['ArtTile_MMZ_HVPlatform'] = tiles('ArtTile_MMZ_HVPlatform', 8)
				resident['ArtTile_MMZ_Propeller'] = tiles('ArtTile_MMZ_Propeller', 49)
			else:
				# Warm a shared on-demand DPLC before the finish overwrites it.
				seek(g, 0x16B2-80, 0x658)
				assert g.read('TwinWalker_ArtFrame') == 0
				walker = tiles('ArtTile_MMZ2_TwinWalker', 17)
		resident['ArtTile_Springs'] = tiles('ArtTile_Springs', g.s['ArtTile_Springs_End']-g.s['ArtTile_Springs'])
		if has_ring:
			g.write('v_rings', 50, 2)
		assert tiles(bank, len(bonus)//32) != bonus, (zone, act, 'early bonus preload')
		camera_min = g.read('Camera_Min_X_pos', 2)
		monitor = tiles('ArtTile_Monitor', 24)
		seek(g, x-340, y)
		sign = next(slot for slot in slots if g.get(slot, 'code') == g.s['Signpost'])
		assert g.get(sign, 'signpost_loaded') == 255
		seek(g, x-125, y)
		for _ in range(120):
			if tiles(bank, len(bonus)//32) == bonus:
				break
			g.run()
		assert tiles(bank, len(bonus)//32) == bonus, (zone, act, 'finish PLC did not load')
		assert g.get(sign, 'signpost_loaded') != 255
		assert g.read('f_timecount') and g.read('Camera_Min_X_pos', 2) == camera_min
		assert tiles('ArtTile_Monitor', 24) == monitor
		near_x = g.read('Camera_X_pos', 2)
		g.video.save(g.output/f'bonus-approach-{zone}-{act}.png')
		if (zone, act) == (0, 1) and player == g.s['PlayerMode_Tails']:
			fly_back_from_ghz2(g, x, y, resident)
		if zone in (0, 8):
			# The finish PLC owns the art; popups only award and draw it.
			collector = 'v_player2' if player == 0 else 'v_player'
			for who in ('v_player', 'v_player2'):
				if g.get(who, 'code'):
					place(g, who, x-80, y)
					g.put(who, 'obControl', 0x81)
			place(g, collector, x-70, y-50)
			popup = spawn(g, 'Obj7D', x-70, y-50, 3)
			score = g.read('v_score', 4)
			g.run(8)
			assert g.get(popup, 'obRoutine') == 2 and g.get(popup, 'objoff_34', 2) >= 110
			assert g.read('v_score', 4) == score+10
			assert tiles(bank, len(bonus)//32) == bonus
			g.video.save(g.output/f'bonus-popup-{zone}-{act}.png')
		assert g.read('v_gfxbigring') == int(has_ring)
		for name in enemies:
			art = resident['ArtTile_'+name]
			assert tiles('ArtTile_'+name, len(art)//32) != art, (zone, act, name, 'overlay never exercised')
		seek(g, x-340, y)
		assert g.read('Camera_X_pos', 2) < near_x-125
		assert x-g.read('Camera_X_pos', 2) < 0x200 and g.get(sign, 'signpost_art_owned')
		assert tiles(bank, len(bonus)//32) == bonus

		# Back up past the release threshold, to the last monitor in GHZ2.
		seek(g, x-448, 0x607 if (zone, act) == (0, 1) else y)
		assert x-g.read('Camera_X_pos', 2) >= 0x200
		drain_art()
		assert not any(g.get(a, 'code') == g.s['Signpost'] and g.get(a, 'signpost_art_owned') for a in slots)
		assert not g.read('v_gfxbigring')
		for name, art in resident.items():
			assert tiles(name, len(art)//32) == art, (zone, act, name, 'retreat')
		assert tiles('ArtTile_Monitor', 24) == monitor
		if (zone, act) == (0, 1):
			seek(g, 0x1BA0, 0x510)
			g.run_level_updates(60)
			g.video.save(g.output/'ghz2-retreat-newtron.png')
		if (zone, act) == (15, 1):
			assert g.read('TwinWalker_ArtFrame') == 255
			assert tiles('ArtTile_MMZ2_TwinWalker', 17) != walker
			seek(g, 0x16B2-80, 0x658)
			assert g.read('TwinWalker_ArtFrame') == 0
			assert tiles('ArtTile_MMZ2_TwinWalker', 17) == walker
		seek(g, x-125, y)
		drain_art()
		assert tiles(bank, len(bonus)//32) == bonus, (zone, act, 'return to finish')
		assert g.read('v_gfxbigring') == int(has_ring)
		assert g.read('f_timecount') and not g.read('v_errortype')
	g.restore(baseline)


def park_fixture_camera(g):
	# GHZ1's flat stretch is at Y $5C0 after the terrain shift.
	for name in ('Camera_X_pos', 'Camera_Min_X_pos', 'Camera_Max_X_pos'):
		g.write(name, 0, 2)
	for name in ('Camera_Y_pos', 'Camera_Min_Y_pos', 'Camera_Max_Y_pos', 'Camera_Max_Y_pos_target'):
		g.write(name, 0x500, 2)
	g.write('Screen_redraw_flag', 1)


def check_ground_contact(g, sign, label):
	if label in ('sky', 'fast-launch') and g.get(sign, 'obRoutine') in (12, 14, 8):
		assert g.get(sign, 'obX', 2) == 248
		assert g.get(sign, 'obY', 2) + 31 == 0x5BF, (label, 'signpost foot')


def wait_for_destination(g, case, ring_entry, next_act):
	from check_blue_spheres_game import await_playable
	s = g.s
	for _ in range(2300):
		g.run()
		assert not g.read('v_errortype'), (case, 'ROM exception')
		if ring_entry:
			if g.read('v_vbla_routine', 2) == s['Vint_BlueSpheres']:
				stage = 0 if g.read('v_bsph_campaign_policy') == s['BSph_CampaignOfficial'] else s['BSph_StageCount']
				await_playable(g, stage)
				break
		elif (g.read('Current_ZoneAndAct', 2) == next_act and g.read('v_gamemode', 2) == s['Level']
				and g.read('v_vbla_routine', 2) == s['Vint_Level'] and g.read('f_timecount')
				and g.get('v_player', 'obRoutine') == 2):
			break
	else:
		raise AssertionError((case, 'finish did not reach its destination'))
	assert not g.read('Debug_placement_mode', 2) and not g.read('f_pause', 2)


def check_ghz1_high_crossings(g):
	# Five authored approaches, plus three alternate-exit layouts staged in
	# CD RAM. Each uses real flight/glide physics, the ring and the results.
	s = g.s
	initial = g.save()
	pool = range(s['v_lvlobjspace'] & 65535, s['v_lvlobjend'] & 65535, s['object_size'])
	post_x, post_y = 0x2560, 0x6A2
	routes = {
		'upper': (post_y-240, post_y-120, post_y),
		'middle': (post_y-880, post_y-460, post_y),
		'lower': (post_y-1280, post_y-1056, post_y),
	}
	for mode, case in ((s['PlayerMode_Knuckles'], 'glide-ring'), (s['PlayerMode_Knuckles'], 'glide-ground'),
			(s['PlayerMode_Tails'], 'fly'), (s['PlayerMode_SonicAndTails'], 'carry-sonic'),
			(s['PlayerMode_KnucklesAndTails'], 'carry-knuckles'), (s['PlayerMode_Tails'], 'upper'),
			(s['PlayerMode_Knuckles'], 'middle'), (s['PlayerMode_KnucklesAndTails'], 'lower')):
		g.restore(initial)
		boot_level(g, zone=0, act=0, player=mode)
		g.write('v_rings', 60, 2)
		expected = post_y
		if case in routes:
			# Reuse two nearby bonus rows. Include the old restriction bit
			# to prove the multi-exit rule takes precedence at any altitude.
			base = 0x420000 + s['MCD_ObjectPlacements_Sub']
			row = next(base+i*8 for i in range(g.placement_capacity()) if g.read(base+i*8+4) == 0x7E)
			assert [g.read(row+i*8+4) for i in range(3)] == [0x7E, 0x7D, 0x7D]
			for i, height in enumerate(reversed(routes[case])):
				g.write(row+i*8, post_x << 16 | 0x8000 | height, 4)
				g.write(row+i*8+4, 0x7EE0000C, 4)
			expected = routes[case][('upper', 'middle', 'lower').index(case)]
		glide = mode == s['PlayerMode_Knuckles']
		x, y = post_x - (182 if glide else 32), post_y - 460
		seek(g, x, y+56)
		signs = {g.get(a, 'obY', 2): a for a in pool if g.get(a, 'code') == s['Signpost']
			and g.get(a, 'obX', 2) == post_x}
		assert signs.keys() == set(routes.get(case, (post_y,))), (case, 'missing exit', signs)
		sign = signs[expected]
		assert all(g.get(a, 'obRoutine') == 2 for a in signs.values()) and g.read('f_timecount'), (case, 'premature finish')
		place(g, 'v_player', x, y)
		if glide:
			for field, value in (('obStatus', 6), ('jumping', 1), ('obAnim', s['AniIDSonAni_Roll']),
					('obHeight', s['sonic_roll_height']), ('obWidth', s['sonic_roll_width'])):
				g.put('v_player', field, value)
			g.buttons = {0, 7}  # jump + right initiates the glide
		else:
			tails = 'v_player' if mode == s['PlayerMode_Tails'] else 'v_player2'
			if tails == 'v_player2':
				place(g, tails, x, y-36)
				reset_cpu(g)
				g.write('Tails_CPU_idle_timer', 600, 2)
			g.put(tails, 'tails_flight_flag', 1)
			g.put(tails, 'tails_flight_energy', s['Tails_FlightBudget'])
			# Coast into the ring without steering or moving either actor after pickup.
			g.put(tails, 'obVelX', 0xA8, 2)
		for _ in range(100):
			g.run()
			if g.get('v_player', 'obX', 2) >= post_x:
				break
			assert g.read('f_timecount'), (case, 'sign triggered before crossing')
		else:
			raise AssertionError((case, 'missed crossing'))
		band = g.read('Camera_Y_pos', 2) & s['Object_Load_CoarseMask']
		assert band + s['Object_Load_YBelow'] < post_y, (case, 'sign inside normal load band')
		if glide:
			assert g.get('v_player', 'knuckles_glide_flag') == 1
		elif mode == s['PlayerMode_Tails']:
			assert g.get('v_player', 'tails_flight_flag')
		else:
			assert g.read('Flying_carrying_Sonic_flag'), (case, 'passenger lost before crossing')
		assert [a for a in pool if g.get(a, 'code') == s['Signpost']] == [sign], (case, 'wrong exit', signs)
		assert g.get(sign, 'obRoutine') == 4 and not g.read('f_timecount'), (case, 'missed high finish')
		ring_entry = case != 'glide-ground'
		if not ring_entry:
			g.run(5)  # glide a little farther to clear the ring
		g.buttons = set()
		for _ in range(300):
			g.run()
			if g.get('v_endcard', 'code') == s['GotThrough']:
				break
		else:
			raise AssertionError((case, 'no results after high crossing'))
		if ring_entry:
			assert g.read('f_bigring') and not g.get('v_player', 'code'), (case, 'missed ring')
		else:
			assert not g.read('f_bigring') and g.get('v_player', 'code'), (case, 'unexpected ring entry')
			assert not g.get('v_player', 'obStatus') & 2, (case, 'missed ground')
		wait_for_destination(g, case, ring_entry, 0x001)
		print(f'GHZ1 {case}: high crossing, results and destination passed.', flush=True)
	g.restore(initial)


def check_finish_transitions(g, player):
	from check_debug_states import press_debug
	s = g.s
	initial = g.save()
	pool = range(s['v_lvlobjspace'] & 65535, s['v_lvlobjend'] & 65535, s['object_size'])
	cases = ('fast-ring', 'classic-ring', 'classic-ring-debug', 'late-ring', 'ring-debug', 'placement-next', 'frames-next')

	def run(count=1):
		for _ in range(count):
			g.run()
			assert not g.read('v_errortype'), (case, 'ROM exception', g.read('v_errortype'))

	for case in cases:
		g.restore(initial)
		boot_level(g, zone=15, act=0, player=player)
		ring_entry = case in cases[:5]
		g.write('v_rings', 60 if ring_entry else 0, 2)
		seek(g, 0x1F10, 0x540)
		sign = next(slot for slot in pool if g.get(slot, 'code') == s['Signpost'])
		place(g, 'v_player', 0x1F30, 0x55F-g.get('v_player', 'default_y_radius'), False)
		speed = 0x300 if case.startswith('classic-') else s['Signpost_LaunchSpeed']
		g.put('v_player', 'obVelX', speed, 2)
		g.put('v_player', 'obInertia', speed, 2)
		g.buttons = {7}
		for _ in range(12):
			run()
			if g.get(sign, 'obRoutine') in (4, 10):
				break
		else:
			raise AssertionError((case, 'signpost did not activate'))
		g.buttons = set()
		assert g.get(sign, 'obRoutine') == (4 if case.startswith('classic-') else 10)
		if case == 'late-ring':
			for _ in range(500):
				run()
				if g.get(sign, 'obRoutine') == 8:
					break
			else:
				raise AssertionError((case, 'signpost did not settle'))
		if ring_entry:
			ring = next(slot for slot in pool if g.get(slot, 'code') == s['GiantRing'])
			place(g, 'v_player', g.get(ring, 'obX', 2), g.get(ring, 'obY', 2))
			for _ in range(60):
				run()
				if g.read('f_bigring'):
					break
			else:
				raise AssertionError((case, 'ring did not queue the stage'))
			if case.endswith('-debug'):
				g.write('Debug_mode_flag', 1)
				press_debug(g, s['DebugType_Placement'])
			for _ in range(30):
				run()
				if not g.get('v_player', 'code'):
					break
			else:
				raise AssertionError((case, 'ring did not remove the primary player'))
			assert g.get('v_player', 'obStatus') & 2
		for _ in range(500):
			run()
			if g.get('v_endcard', 'code') == s['GotThrough'] and g.get('v_endcard', 'obRoutine'):
				break
		else:
			raise AssertionError((case, 'no results after signpost finish'))
		run(60)
		expected = s['Map_Got_Tails' if player == 2 else 'Map_Obj3A']
		assert g.get('v_endcard', 'obMap', 4) == expected
		g.video.save(g.output / f'{case}-results.png')
		if not ring_entry:
			g.write('Debug_mode_flag', 1)
			press_debug(g, s['DebugType_Placement'] if case == 'placement-next' else s['DebugType_FrameCycle'])
			run(3)
			assert g.read('Debug_placement_mode', 2)
		wait_for_destination(g, case, ring_entry, 0xF01)
		run(30)
		g.video.save(g.output / f'{case}-destination.png')
		print(f'MMZ1 {case}: results and destination passed for player mode {player}.', flush=True)
	g.restore(initial)
	return ['MMZ1 real sign/ring: early, late and classic entries reach results and the special stage',
		'MMZ1 transitions: active placement/frame Debug retires before the new player runs']


def check_input_policy(g, player, fixture, run):
	from check_debug_states import press_debug

	s = g.s
	actors = ('v_player', 'v_player2') if player == 0 else ('v_player',)
	right = s['btnR'] << 8

	def walking():
		assert g.read('f_lockctrl') == s['PlayerInputLock_Automatic']
		assert g.read('v_jpadholdlogical', 2) == g.read('v_jpadholdlogical2', 2) == right

	for label, subtype, speed, state in (('stationary', 0, 0, 4), ('ordinary-run', 0, 0x600, 4),
		('fast', 0, s['Signpost_LaunchSpeed'], 10), ('sky', 1, 0, 10)):
		sign = fixture(subtype)
		for who in actors:
			x = (230 if speed else 260) if who == 'v_player' else 180
			place(g, who, x, 0x5BF-g.get(who, 'default_y_radius'), False)
			g.put(who, 'obAngle', 0)  # this fixture starts on a flat floor, not the spawn's cached slope
		g.put('v_player', 'obVelX', speed, 2)
		g.put('v_player', 'obInertia', speed, 2)
		g.buttons = {7} if speed else set()
		for _ in range(12):
			run()
			if g.get(sign, 'obRoutine') == state:
				break
		else:
			raise AssertionError((label, 'activation', g.get(sign, 'obRoutine')))
		# Prove real input works before either spin finishes.
		g.buttons2 = {6, 8}
		g.buttons = {6}
		for _ in range(40):
			run()
			assert not g.read('f_lockctrl'), (label, 'locked during braking')
			if g.get('v_player', 'obVelX', 2) & 0x8000:
				break
		else:
			raise AssertionError((label, 'left input did not reverse momentum'))
		x = g.get('v_player', 'obX', 4)
		run(4)
		assert not g.read('f_lockctrl') and g.get('v_player', 'obX', 4) < x, (label, 'free left input')
		g.buttons = {6, 8}
		run(3)
		assert g.get('v_player', 'obVelY', 2) & 0x8000, (label, 'free jump input')
		g.buttons = g.buttons2 = set()
		for _ in range(900):
			run()
			if g.get('v_endcard', 'code') == s['GotThrough']:
				break
			assert not g.read('f_lockctrl'), (label, 'locked before results')
		else:
			raise AssertionError((label, 'spin did not start results'))
		assert g.get(sign, 'obRoutine') == 8
		walking()
		before = {who: g.get(who, 'obX', 4) for who in actors}
		g.buttons = g.buttons2 = {6, 8}
		for _ in range(30):
			run()
			walking()
		for who, x in before.items():
			after = g.get(who, 'obX', 4)
			edge = (g.read('Camera_Max_X_pos', 2)+0x168) << 16
			assert after > x or after >= edge, (label, who, 'automatic rightward movement', x, after)
		g.video.save(g.output / f'{label}-automatic-walk.png')
		# A Debug round trip must restore the same script, not free controls.
		g.write('Debug_mode_flag', 1)
		for debug in (s['DebugType_Placement'], s['DebugType_FrameCycle']):
			g.buttons = set()
			run(2)
			press_debug(g, debug)
			run(3)
			press_debug(g, 0)
			run(3)
			assert not g.read('Debug_placement_mode', 2)
			g.buttons = g.buttons2 = {6, 8}
			run(4)
			walking()
		print(f'{label}: free input, results walk and both Debug round trips passed for player mode {player}.', flush=True)
	g.buttons = g.buttons2 = set()


def check_object_art_overlay(g, player):
	s = g.s
	initial = g.save()
	rom = bytes(g.rom)
	assert s['ArtTile_Hidden_Points']+28 == s['ArtTile_Signpost']
	assert s['ArtTile_Signpost']+26 == s['ArtTile_Giant_Ring']
	assert s['ArtTile_Giant_Ring']+64 == s['ArtTile_Spring_Vertical']

	def tiles(first, count):
		return bytes(g.vram[(first*32+i)^1] for i in range(count*32))

	def frame_art(frame):
		root = s['DPLC_Signpost']
		ptr = root+struct.unpack_from('>h', rom, root+frame*2)[0]
		data = bytearray()
		for i in range(struct.unpack_from('>H', rom, ptr)[0]):
			word = struct.unpack_from('>H', rom, ptr+2+i*2)[0]
			first = s['Art_Signpost']+(word & 4095)*32
			data += rom[first:first+((word >> 12)+1)*32]
		return bytes(data)

	for zone, act in ((8, 0), (8, 1), (15, 0)):
		g.restore(initial)
		boot_level(g, zone=zone, act=act, player=player)
		isolate(g)
		for who in ('v_player', 'v_player2'):
			g.put(who, 'obControl', 1)  # hold the art fixture's actors while uploads run
		smoke = set()
		for _ in range(70):
			g.run()
			assert not g.read('v_errortype')
			smoke.add(tiles(s['ArtTile_SMZ_Smoke1'], 24))
		if zone == 8 and act == 0:
			assert len(smoke) > 1, 'Outdoor smoke must animate before the end overlay'
		guards = [(s['ArtTile_Springs'], s['ArtTile_Spikes']+16-s['ArtTile_Springs']),
			(s['ArtTile_Monitor'], s['ArtTile_Monitor_End']-s['ArtTile_Monitor']),
			(s['ArtTile_HUD_End'], s['vram_bg']//32-s['ArtTile_HUD_End'])]
		before = [tiles(first, count) for first, count in guards]
		if zone == 8 and act == 0:
			# Enter the former retirement region while retaining this isolated
			# camera and sign placement; smoke must keep looping.
			for axis in ('X', 'Y'):
				for bound in ('Min', 'Max'):
					g.write(f'Camera_{bound}_{axis}_pos', g.read(f'Camera_{axis}_pos', 2), 2)
			g.put('v_player', 'obX', 0x1E08, 2)
			g.put('v_player', 'obY', 0x34C, 2)
		sign = spawn(g, 'Signpost', g.read('Camera_X_pos', 2)+240, g.read('Camera_Y_pos', 2)+128)
		# Sign and finish awards replace retired act-object art, clear of smoke and monitors.
		for _ in range(80 if zone == 8 and act == 0 else 10):
			g.run()
			if g.get(sign, 'signpost_loaded') != 255:
				break
		else:
			raise AssertionError((zone, act, 'sign did not claim object art'))
		g.run(4)  # drain the first frame's queued DMA
		frame = g.get(sign, 'obFrame')
		expected = frame_art(frame)
		post_smoke = set()
		for _ in range(300):
			g.run()
			if zone == 8 and act == 0:
				post_smoke.add(tiles(s['ArtTile_SMZ_Smoke1'], 24))
			assert not g.read('v_errortype')
			assert g.get(sign, 'obFrame') == frame
			assert tiles(s['ArtTile_Signpost'], len(expected)//32) == expected, (zone, act, 'overlay overwritten')
			assert [tiles(first, count) for first, count in guards] == before, (zone, act, 'overlay escaped into resident art')
		if zone == 8 and act == 0:
			assert len(post_smoke) > 1, 'Outdoor smoke stopped after signpost claim'
		g.video.save(g.output / f'z{zone}-a{act+1}-object-art-overlay.png')
	g.restore(initial)


def main():
	p=argparse.ArgumentParser(description=__doc__)
	for name in ('rom','listing','core','output'):p.add_argument('--'+name,type=Path,required=True)
	p.add_argument('--system-directory',type=Path)
	p.add_argument('--player',type=int,choices=(0,2),default=0)
	p.add_argument('--pal',action='store_true')
	args=p.parse_args()
	g=Genesis(args.core,args.rom,args.listing,args.output,args.pal,system_directory=args.system_directory)
	check_ghz1_high_crossings(g)
	check_object_art_overlay(g,args.player)
	transitions=check_finish_transitions(g,args.player)
	check_approach(g,args.player)
	boot_level(g,zone=0,act=0,player=args.player)
	isolate(g);base=g.save();rom=args.rom.read_bytes()
	checks=transitions+['GHZ1 high crossings: glide, solo flight and both passengers reach Blue Spheres or Act 2',
		'upper, middle and lower exits each win once and reach Blue Spheres with the other signs retired',
		'finish buffers: springs, spikes, all monitor slots and reclaimed HUD tail stay intact',
		'GHZ1/2, SMZ1 and MMZ1/2: approach, pickup, retreat past release, restored act art and re-entry']
	actors=['v_player','v_player2'] if args.player==0 else ['v_player']
	def run(n=1):
		for _ in range(n):
			g.run();assert not g.read('v_errortype'),('CPU exception',g.frame)
	def fixture(sub=1):
		g.restore(base)
		park_fixture_camera(g)
		for who in actors:
			place(g,who,80 if who=='v_player' else 48,1452)
		g.write('Tails_CPU_idle_timer',6000,2);g.buttons2={4}
		return spawn(g,'Signpost',248,1440,sub)
	def verify_dplc(sign):
		frame=g.get(sign,'obFrame');root=g.s['DPLC_Signpost']
		ptr=root+struct.unpack_from('>h',rom,root+frame*2)[0];data=bytearray()
		for i in range(struct.unpack_from('>H',rom,ptr)[0]):
			word=struct.unpack_from('>H',rom,ptr+2+i*2)[0]
			start=g.s['Art_Signpost']+(word&4095)*32
			data+=rom[start:start+((word>>12)+1)*32]
		actual=bytes(g.vram[(g.s['ArtTile_Signpost']*32+i)^1] for i in range(len(data)))
		assert actual==data,('signpost DPLC',frame)
	def finish(sign,label):
		states=set()
		for t in range(900):
			run();states.add(g.get(sign,'obRoutine'));check_ground_contact(g,sign,label)
			if t in (4,40,80):g.video.save(args.output/f'{label}-{t}.png')
			if g.get('v_endcard','code')==g.s['GotThrough'] and g.get('v_endcard','obRoutine'):
				run(80);verify_dplc(sign)
				assert g.get(sign,'obFrame')==(1 if args.player==2 else 0)
				g.video.save(args.output/f'{label}-results.png')
				return states
		raise AssertionError((label,'no results',g.get(sign,'obRoutine'),g.get(sign,'obX',2),g.get(sign,'obY',2),g.get('v_player','obStatus'),g.get('v_player','obY',2)))

	check_input_policy(g,args.player,fixture,run)
	checks.append('stationary, fast and sky signs: free movement/jumps until results, shared rightward walk and both Debug exits')

	# Event-selected portrait: scene setup owns palette line two; the actual
	# signpost animation, DPLC service, renderer and VBlank run normally.
	sign=fixture(0);g.write('f_timecount',0)
	# The approach waits for any level PLCs before it claims the scratch tiles.
	for _ in range(120):
		run()
		if g.get(sign, 'signpost_art_owned') and g.get(sign, 'signpost_loaded') != 255:
			break
	else:
		raise AssertionError('Signpost did not stream its first portrait')
	g.put(sign,'obRoutine',8)
	mecha=rom[g.s['Pal_MechaSonic']:g.s['Pal_MechaSonic']+32]
	for i,colour in enumerate(mecha):g.write(g.s['v_palette']+32+i,colour)
	g.put(sign,'obAnim',5);run(6)
	assert g.get(sign,'obFrame')==6 and g.get(sign,'signpost_loaded')==6
	assert bytes(g.read(g.s['v_palette']+32+i) for i in range(32))==mecha
	verify_dplc(sign)
	attributes=[]
	for i in range(80):
		offset=0xF800+i*8+4
		word=int.from_bytes(bytes(g.vram[(offset+j)^1] for j in range(2)),'big')
		tile=(word & 0x7FF)-g.s['ArtTile_Signpost']
		if 0<=tile<26:attributes.append((tile,word & 0x6000))
	expected={(tile&0x7FF,tile&0x6000) for _,_,tile,_ in frames(rom,g.s['Map_Signpost'],7)[6]}
	assert expected<=set(attributes),(expected,attributes)
	g.video.save(args.output/'mecha-portrait.png')
	for animation,frame in [(3,0),(5,6),(4,1),(0,2)]:
		g.put(sign,'obAnim',animation);run(6)
		assert g.get(sign,'obFrame')==frame and g.get(sign,'signpost_loaded')==frame
		verify_dplc(sign)
	checks.append('Mecha head: line-two palette/SAT attributes, DPLC DMA, and portrait cache transitions')

	sign=fixture()
	for _ in range(4):
		run()
		if g.get(sign,'obRoutine'):break
	assert g.get(sign,'obRoutine')==10 and g.get(sign,'obY',2)==g.read('Camera_Y_pos',2)-32, ('sky init',g.get(sign,'obRoutine'),g.get(sign,'obY',2),g.read('Camera_Y_pos',2))
	assert not g.read('f_timecount')
	states=finish(sign,'sky')
	assert {10,12,14,8}<=states,states
	checks.append('sky drop: real terrain landing, landing spin, final portrait/DMA and results')

	# Use real horizontal movement for the threshold crossing. The initial
	# position/speed establishes the focused scene, then only hold right.
	sign=fixture(0)
	place(g,'v_player',228,1451,False)
	g.put('v_player','obAngle',0)
	g.put('v_player','obVelX',g.s['Signpost_LaunchSpeed'],2);g.put('v_player','obInertia',g.s['Signpost_LaunchSpeed'],2)
	g.buttons={7};run(12);g.buttons=set()
	assert g.get(sign,'obRoutine')==10 and g.get(sign,'obSubtype')&1
	assert g.get(sign,'obVelY',2)&0x8000 and g.get(sign,'obX',2)==248
	# Brake after crossing so the actor stays in the scene while it lands.
	g.buttons={6};run(10);g.buttons=set()
	states=finish(sign,'fast-launch')
	assert 12 in states
	checks.append('normal placed sign launches vertically on a real fast crossing, then reaches results')

	# Actual upward player motion into a descending sign, once for each actor.
	for who in actors:
		sign=fixture();run(48)
		assert g.get(sign,'obRoutine')==10
		x=g.get(sign,'obX',2);y=g.get(sign,'obY',2)
		for actor in actors:
			place(g,actor,48,1452)
		place(g,who,x-8,y+20)
		for f,v,n in [('obVelY',0xFC00,2),('obStatus',6,1),('obAnim',2,1),('obHeight',14,1),('obWidth',7,1),('jumping',1,1)]:g.put(who,f,v,n)
		score=g.read('v_score',4);run()
		assert g.read('v_score',4)==score+10,(who,'hit score')
		assert g.get(sign,'obVelY',2)==0xFE0C and g.get(sign,'obVelX',2)>0
		pops=[a for a in range(g.s['v_lvlobjspace']&65535,g.s['v_lvlobjend']&65535,g.s['object_size']) if g.get(a,'code')==g.s['Points']]
		assert any(g.get(a,'points_parent',2)==g.s[who]&65535 for a in pops)
		run(4);g.video.save(args.output/f'hit-{who}.png')
		# Cooldown is real game time; keep the actor safely away afterward.
		place(g,who,80,1412)
		run(30);assert g.read('v_score',4)==score+10
		# Exercise the screen-edge reflection with an actual moving sign.
		g.put(sign,'obX',297,2);g.put(sign,'obVelX',0x100,2)
		run();assert g.get(sign,'obVelX',2)==0xFF00
		g.put(sign,'obX',23,2);g.put(sign,'obVelX',0xFF00,2)
		run();assert g.get(sign,'obVelX',2)==0x100
		finish(sign,'hit-'+who)
		checks.append(who+': upward roll bounce, owned 100-point popup, cooldown, both screen edges and results')

	args.output.joinpath('report.json').write_text(json.dumps({'passed':True,'player':args.player,'pal':args.pal,'checks':checks,'controller_only_playthrough':False},indent=2)+'\n')
	print(f'{len(checks)} full-frame signpost groups passed')

if __name__=='__main__':main()
