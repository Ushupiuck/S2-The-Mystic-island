#!/usr/bin/env python3
"""Check Chemical Plant terrain art, crossings and their two-player trigger."""
import argparse
import json
from itertools import product
from pathlib import Path

from check_companion_followup import isolate, place
from object_layout import decode
from check_object_course import boot_level, objects
from convert_s1_ss_background import moduled_art
from check_terrain_momentum import sample, shrink, signed, terrain_takeoffs
from genesis_test_core import Genesis
from native_test_core import Native

ROOT = Path(__file__).resolve().parents[1]

# Start X, floor Y, finish X, expected finish floor, initial path, full turns.
# A few reverse climbs use speed from the preceding descent. A speed of zero
# starts from rest and charges a real spindash using only controller input.
PROTOTYPE_ROUTES = (
	('top loop',             0x0D60, 0x140, 0x1050, 0x296, 12, 1, 0x900),
	('top loop reverse',     0x0FD0, 0x280, 0x0DF0, 0x140, 14, 1, 0xD00),
	('west stacked loops',   0x0DE0, 0x580, 0x1000, 0x640, 12, 2, 0x900),
	('west lower loop',      0x0DE0, 0x680, 0x1000, 0x640, 12, 1, 0x900),
	('west lower reverse',   0x1040, 0x640, 0x0E20, 0x680, 14, 1, 0xD00),
	('east stacked loops',   0x15D0, 0x380, 0x1800, 0x580, 12, 2, 0x900),
	('east lower loop',      0x1630, 0x480, 0x1800, 0x580, 12, 1, 0x900),
	('east lower reverse',   0x18A0, 0x580, 0x1600, 0x480, 14, 1, 0xD00),
	('last loop',            0x1810, 0x580, 0x19C0, 0x534, 12, 1, 0x900),
	('last loop reverse',    0x1A70, 0x500, 0x1800, 0x580, 14, 1, 0x900),
	('east braid high',      0x15A0, 0x180, 0x1860, 0x1A0, 14, 0, 0x900),
	('east braid low',       0x1500, 0x244, 0x1860, 0x27C, 12, 0, 0x900),
	('east high reverse',    0x19D0, 0x200, 0x15D0, 0x180, 14, 0, 0x900),
	('east low reverse',     0x1920, 0x280, 0x15D0, 0x204, 12, 0, 0x900),
	('lower braid low',      0x0AC0, 0x440, 0x0DC0, 0x480, 12, 0, 0x900),
	('lower braid high',     0x0A90, 0x380, 0x0DC0, 0x400, 14, 0, 0x900),
	('central braid high',   0x0FC0, 0x280, 0x1210, 0x280, 14, 0, 0x900),
	('central braid low',    0x0F60, 0x300, 0x1520, 0x3DC, 12, 0, 0x900),
	('west braid high',      0x03B0, 0x200, 0x0850, 0x200, 14, 0, 0x900),
	('west braid low',       0x0350, 0x24C, 0x0900, 0x2BD, 12, 0, 0x900),
	('west descent',         0x07B0, 0x600, 0x0960, 0x680, 12, 0, 0x900),
	('west ascent',          0x09B0, 0x680, 0x07A0, 0x600, 14, 0, 0x900),
	('central underpass',    0x10E0, 0x500, 0x1250, 0x580, 12, 0, 0x900),
	('central under reverse',0x1270, 0x580, 0x10D0, 0x500, 12, 0, 0x900),
	('east ascent',          0x1A70, 0x600, 0x1C00, 0x580, 12, 0, 0x900),
	('east descent',         0x1C50, 0x580, 0x1A60, 0x600, 12, 0, 0x900),
	('last fork slope',      0x1C70, 0x380, 0x1E90, 0x280, 14, 0, 0x900),
	('last fork high',       0x1CA0, 0x280, 0x1E90, 0x280, 12, 0, 0x900),
	('last fork low return', 0x1ED8, 0x380, 0x1CB0, 0x380, 12, 0, 0x900),
	('last fork high return',0x1F00, 0x280, 0x1CB0, 0x280, 14, 0, 0x900),
	('charged west descent', 0x07B0, 0x600, 0x0960, 0x680, 12, 0, 0),
	('charged east return',  0x1920, 0x280, 0x15D0, 0x204, 12, 0, 0),
)


# Final uses the other path on the forward loop entrances. Each route
# starts on the actual approach and checks the height beyond the exit.
FINAL_ROUTES = (
	(
		('high chute',          0x0DF8, 0x200, 0x0F08, 0x348, 14, 1, 0xC00),
		('west stacked loops',  0x1278, 0x570, 0x1408, 0x640, 14, 2, 0xC00),
		('west lower loop',     0x12F8, 0x680, 0x1408, 0x640, 14, 1, 0xC00),
		('west lower reverse',  0x1408, 0x640, 0x12F8, 0x680, 12, 1, 0xC00),
		('east stacked loops',  0x1C78, 0x380, 0x1E08, 0x580, 14, 2, 0xC00),
		('east lower loop',     0x1CF8, 0x480, 0x1E08, 0x580, 14, 1, 0xC00),
		('east loop',           0x1E78, 0x580, 0x1F88, 0x540, 14, 1, 0xC00),
		('east reverse',        0x1F88, 0x540, 0x1E78, 0x580, 12, 1, 0xC00),
		('last loop',           0x21F8, 0x580, 0x2308, 0x540, 14, 1, 0xC00),
		('last reverse',        0x2308, 0x540, 0x21F8, 0x580, 12, 1, 0xC00),
		('west braid high',     0x03E0, 0x200, 0x0850, 0x200, 14, 0, 0x900),
		('west braid low',      0x0350, 0x24C, 0x0900, 0x2BD, 12, 0, 0x900),
	),
	(
		('west return',         0x0550, 0x600, 0x0478, 0x500, 12, 1, 0xC00),
		('west lower return',   0x0650, 0x700, 0x0578, 0x600, 12, 1, 0xC00),
		('west upper return',   0x06D0, 0x480, 0x05F8, 0x380, 12, 1, 0xC00),
		('central descent',     0x0B78, 0x500, 0x0C88, 0x600, 14, 1, 0xC00),
		('bottom loop',         0x0EF8, 0x700, 0x1008, 0x6C0, 14, 1, 0xC00),
		('bottom reverse',      0x1008, 0x6C0, 0x0EF8, 0x700, 12, 1, 0xC00),
		('stacked loops',       0x15F8, 0x480, 0x1788, 0x680, 14, 2, 0xC00),
		('lower loop',          0x1678, 0x580, 0x1788, 0x680, 14, 1, 0xC00),
		('water trigger loop',  0x1CF8, 0x400, 0x1E08, 0x3C0, 14, 1, 0xC00),
		('water trigger return',0x1E08, 0x3C0, 0x1CF8, 0x400, 12, 1, 0xC00),
		('east chute',          0x1EF8, 0x400, 0x2008, 0x4D0, 14, 1, 0xC00),
		('high chute',          0x20F8, 0x200, 0x2208, 0x2AA, 14, 1, 0xC00),
	),
)


def switch_lines(rom, listing):
	n = Native(rom, listing)
	gate = n.s['v_lvlobjspace']
	players = ('v_player', 'v_player2')
	cases = 0
	for axis, length, ground_only in product(range(2), range(4), (False, True)):
		n.start()
		n.write('Camera_X_pos', 0x180, 2)
		n.put(gate, 'obX', 0x200, 2)
		n.put(gate, 'obY', 0x200, 2)
		n.put(gate, 'obSubtype', 0x48 | axis << 2 | length | int(ground_only) << 7)
		along, across = ('obX', 'obY') if axis == 0 else ('obY', 'obX')
		span = 0x20 << length
		def position(who, side, offset):
			n.put(who, along, 0x200+side, 2)
			n.put(who, across, 0x200+offset, 2)
		def state(who):
			return n.get(who, 'obTopSolidBit', 2), n.get(who, 'obGfx', 2)
		def step():
			n.act(n.get(gate, 'code'), gate)
		for who, side in zip(players, (-32, 32)):
			n.put(who, 'obGfx', 0x2345, 2)
			position(who, side, 0)
		n.act('CollisionSwitcher', gate)
		assert all(state(who) == (0x0C0D, 0x2345) for who in players)
		# Equality is right/down. Both actors skip the old narrow band.
		position(players[0], 0, -span)
		position(players[1], -32, span-1)
		step()
		assert state(players[0]) == (0x0E0F, 0x2345)
		assert state(players[1]) == (0x0C0D, 0xA345)
		# Exiting past the exclusive endpoint must not fire on re-entry
		# from that same side. Only the next actual crossing can fire.
		position(players[0], -32, span)
		step()
		position(players[0], -32, 0)
		step()
		assert state(players[0]) == (0x0E0F, 0x2345)
		position(players[1], 32, -span-1)
		step()
		position(players[1], 32, 0)
		step()
		assert state(players[1]) == (0x0C0D, 0xA345)
		n.put(players[1], 'obStatus', 2)
		position(players[1], -32, 0)
		step()
		position(players[1], 32, 0)
		step()
		assert state(players[1]) == ((0x0C0D, 0xA345) if ground_only else (0x0E0F, 0x2345))
		# A debug teleport or a newly occupied partner slot needs a fresh side.
		n.write('Debug_placement_mode', 1, 2)
		step()
		position(players[0], 32, 0)
		n.put(players[0], 'obTopSolidBit', 0x0C0D, 2)
		n.write('Debug_placement_mode', 0, 2)
		step()
		assert state(players[0]) == (0x0C0D, 0x2345)
		n.put(players[1], 'code', 0)
		step()
		n.put(players[1], 'layout_id', 2)
		n.put(players[1], 'obStatus', 0)
		n.put(players[1], 'obGfx', 0x2345, 2)
		position(players[1], -32, 0)
		step()
		assert n.get(players[1], 'obGfx', 2) == 0x2345
		# X-flipped lines only set the priority bit, on both sides.
		n.put(gate, 'obStatus', 1)
		n.put(players[1], 'obTopSolidBit', 0x0C0D, 2)
		position(players[1], 32, 0)
		step()
		assert state(players[1]) == (0x0C0D, 0x2345)
		position(players[1], -32, 0)
		step()
		assert state(players[1]) == (0x0C0D, 0xA345)
		cases += 1
	return cases


def check_plant_art(g):
	"""Observe the vent over a complete cycle and check the active art banks."""
	def visit(x, y):
		place(g, 'v_player', x, y, False)
		g.put('v_player', 'obControl', 0x81)
		g.write('Camera_X_pos', x-160, 2)
		g.write('Camera_X_pos_coarse_back', (x-288)&0xFF80, 2)
		g.write('Camera_Y_pos', y-96, 2)
		g.write('Screen_redraw_flag', 1)
		g.run(10)

	act = g.read('Current_Act')
	vx, vy = ((0x7C0, 0x3A0), (0x4C0, 0x220))[act] if act < 2 else (0xDA0, 0x3A0)
	visit(vx+0x50, vy+0x10)
	colors = set()
	for _ in range(21):
		g.run_level_updates(8)
		x = vx - g.read('Camera_X_pos', 2)
		y = vy - g.read('Camera_Y_pos', 2)
		image = g.video
		gray = image.getpixel((x, y+8))  # First solid line of the grille.
		assert min(gray) > 128 and max(gray)-min(gray) < 8, gray
		assert image.crop((x, y, x+32, y+8)).getcolors() == [(256, gray)], 'Flashing vent cover'
		colors.add(image.getpixel((x+9, y+0x52)))
	assert len(colors) == 21, ('CPZ indicator cycle', len(colors))

	doors = []
	if act < 2:
		camera = g.read('Camera_X_pos', 2)
		assert g.read('Camera_BG_X_pos', 2) == camera//8
		assert g.read('Camera_BG2_X_pos', 2) == camera//2
		assert g.read('Camera_BG_Y_pos', 2) == g.read('Camera_Y_pos', 2)//4
		assert [g.read(g.s['v_palette']+(16+c)*2, 2) for c in (9,5,8,7)] == [0x866,0xA88,0xCAA,0xECC]
		for sheet, symbol in (('CPZ Tilt', 'ArtTile_CPZ_Tilt'), ('CPZ Objects', 'ArtTile_CPZ_Block')):
			raw = (ROOT/'art/uncompressed'/f'{sheet}.unc').read_bytes()
			assert g.read_vram(g.s[symbol]*32, len(raw)) == raw, sheet
	else:
		visit(0x1080, 0x498)
		doors = objects(g, 0x0D)
		assert len(doors) == 6, doors
		base = g.s['ArtTile_CPZ_Flapping_Door']
		assert all(g.get(obj, 'obGfx', 2) == (0x4000 | base) for obj in doors)
		door = moduled_art(ROOT/'art/moduled kosinski/Flapping Door.kospm')
		assert g.read_vram(base*32, len(door)) == door, 'CPZ flap door art'
	terrain = (ROOT/'art/kosinski/level/8x8 - CPZ.unc').read_bytes()
	assert len(terrain) <= g.s['ArtTile_CPZ_Tilt']*32, 'Bridges overlap CPZ terrain'
	live = g.read_vram(0, len(terrain))
	anim = g.s['ArtTile_ArtUnc_CPZAnimBack']*32
	start = 17*32 if act == 1 else 0  # Act 2 water surface animation
	assert live[start:anim] == terrain[start:anim] and live[anim+64:] == terrain[anim+64:], 'CPZ static tiles'
	return dict(indicator_colors=len(colors), doors=len(doors), terrain_tiles=len(terrain)//32)


def traverse(g, route):
	name, x, floor, end, exit_floor, path, crowns, speed = route
	who = 'v_player'
	direction = 1 if end > x else -1
	key = 7 if direction > 0 else 6
	height = g.get(who, 'default_y_radius')
	y = floor-height-1
	g.buttons = set()
	place(g, who, x, y, False)
	g.put(who, 'obControl', 0x81)
	g.put(who, 'obTopSolidBit', path << 8 | (path+1), 2)
	g.write('Camera_X_pos', x-160, 2)
	g.write('Camera_X_pos_coarse_back', (x-288)&0xFF80, 2)
	g.write('Camera_Y_pos', floor-112, 2)
	g.write('Screen_redraw_flag', 1)
	g.run(12)
	place(g, who, x, y, False)
	g.put(who, 'obAngle', 0)
	g.put(who, 'obStatus', int(direction < 0))
	if speed:
		g.put(who, 'obInertia', direction*speed, 2)
		g.put(who, 'obVelX', direction*speed, 2)
	else:
		g.buttons = {5}
		g.run(4)
		for _ in range(12):
			g.buttons = {5, 0}
			g.run(2)
			g.buttons = {5}
			g.run(2)
		assert g.get(who, 'spindash_flag') == 1, (name, 'failed to charge')
	g.buttons = {key}
	turns = airborne = pushes = 0
	upside_down = False
	crossings = []
	trace = [sample(g, -1)]
	for tick in range(360):
		g.run()
		row = sample(g, tick)
		trace.append(row)
		assert not g.read('v_errortype') and row['obRoutine'] == 2, (name, tick, row)
		current = g.get(who, 'obTopSolidBit')
		if current != path:
			crossings.append((row['obX'], row['obY'], current))
			path = current
		airborne += bool(row['obStatus'] & 2)
		pushes += bool(row['obStatus'] & 32)
		ceiling = 0x60 <= row['obAngle'] <= 0xA0 and not row['obStatus'] & 2
		turns += ceiling and not upside_down
		upside_down = ceiling
		if (row['obX']-end)*direction >= 0:
			break
	feet = row['obY'] + g.get(who, 'obHeight') + 1
	takeoffs = terrain_takeoffs(g, trace)
	# A convex uphill exit may carry the actor above the route's floor.
	# Grounded exits still require that floor; falling below it is a miss.
	exit_height = feet <= exit_floor+18 if row['obStatus'] & 2 else abs(feet-exit_floor) <= 18
	passed = ((row['obX']-end)*direction >= 0 and exit_height
		and signed(row['obInertia'])*direction >= 0x200 and turns == crowns
		and all(event['passed'] for event in takeoffs) and not pushes)
	return dict(route=name, passed=passed, frames=tick+1, exit_feet=feet,
		exit_x=row['obX'], inertia=signed(row['obInertia']), upside_down_passes=turns,
		airborne_frames=airborne, takeoffs=takeoffs, push_frames=pushes, path_changes=crossings)


def stage_camera(g, x, y):
	place(g, 'v_player', x, y, False)
	g.put('v_player', 'obControl', 0x81)
	g.write('Camera_X_pos', x-160, 2)
	g.write('Camera_X_pos_coarse_back', (x-288)&0xFF80, 2)
	g.write('Camera_Y_pos', max(0, min(y-112, 0x720)), 2)
	g.write('Screen_redraw_flag', 1)


def check_tubes(g, act):
	"""Take the top entrance at every placement. A fork can have two destinations."""
	isolate(g)
	start = g.save()
	times = {}
	for x, packed_y, kind, _, sub in decode((ROOT/f'level/objects/CPZ_{act}.bin').read_bytes()):
		if kind != 0xC5:
			continue
		g.restore(start)
		x += 0x10 if sub & 3 == 1 else 0x90
		y = (packed_y & 4095)+0x10
		stage_camera(g, x, y)
		g.run(16)
		place(g, 'v_player', x, y, False)
		g.put('v_player', 'obStatus', 2)
		locked = 0
		for _ in range(900):
			g.run()
			assert not g.read('v_errortype'), ('tube exception', sub)
			if g.get('v_player', 'obControl') == 0x81:
				locked += 1
			elif locked:
				break
		else:
			raise AssertionError(('failed to enter or leave tube', sub))
		px = g.get('v_player', 'obX', 2)
		py = g.get('v_player', 'obY', 2)
		assert locked > 100 and abs(x-px)+abs(y-py) >= 0x80, (sub, locked, px, py)
		assert not g.get('v_player', 'obControl') and g.get('v_player', 'obRoutine') == 2
		times[f'{sub:02X}'] = locked
	assert len(times) == (9 if act == 1 else 7)
	return times


def check_arena(g):
	"""Stage the approach and the attacking player. Never write the boss's state."""
	isolate(g)
	player = 'v_player'
	stage_camera(g, 0x1DE0+160, 0x3F0)
	g.run(18)
	assert g.read('v_waterpos3', 2) == 0x510
	assert 0x510 < g.read('v_waterpos2', 2) < 0x710
	g.run(610)
	assert g.read('v_waterpos2', 2) == 0x510
	bubble_base = g.s['ArtTile_Bubbles']*32
	bubbles = g.read_vram(bubble_base, g.s['ArtTile_Bubbles_Count']*32)
	assert any(bubbles)
	x, y = 0x2AC0, 0x4EF
	stage_camera(g, x, y)
	slots = range(g.s['v_lvlobjspace'] & 65535, g.s['v_lvlobjend'] & 65535, g.s['object_size'])
	ship = None
	hits, shots, intakes = [], set(), set()
	wreckage, smoke = set(), set()
	for tick in range(2200):
		# Remain in the firing line for both refills. The first two attacks
		# hit the player's invincibility, then we stage contacts with the hull.
		g.put(player, 'obStatusSecondary', 2)
		g.put(player, 'invtime', 30)
		g.run()
		assert not g.read('v_errortype') and g.get(player, 'obRoutine') == 2, ('arena', tick)
		if ship is None:
			ship = next((a for a in slots if g.read(a, 4) == g.s['CPZBoss']), None)
			if ship is None:
				assert tick < 200, 'boss did not spawn'
				continue
		if g.read('Boss_defeated_flag'):
			puff = next((a for a in slots if g.read(a, 4) == g.s['CPZBoss_Smoke']), None)
			if puff is not None:
				smoke.add(g.get(puff, 'obFrame', 2))
			g.put(player, 'obX', min(0x2CD0, g.get(player, 'obX', 2)+2), 2)
			if g.read('Camera_Max_X_pos', 2) == 0x2C30 and g.read(ship, 4) != g.s['CPZBoss']:
				break
			continue
		phase = g.get(ship, 'cpzb_phase')
		if phase == 10 and not wreckage:
			wreckage = {g.get(a, 'obFrame', 2) for a in slots if g.read(a, 4) == g.s['CPZBoss_Debris']}
		facing = g.get(ship, 'obStatus') & 1
		if phase == 4 and g.get(ship, 'cpzb_pipe') == 12 and facing not in intakes:
			parts = {g.get(a, 'cpzb_part'):a for a in slots if g.read(a, 4) == g.s['CPZBoss_Part']}
			assert len(parts) == 17
			sx, sy = g.get(ship, 'obX', 2), g.get(ship, 'obY', 2)
			assert g.get(parts[0], 'obX', 2) == sx+(3 if facing else -3)
			assert g.get(parts[0], 'obY', 2) == sy+2
			for i in range(12):
				assert g.get(parts[i+5], 'obX', 2) == sx
				assert g.get(parts[i+5], 'obY', 2) == sy+24+i*8
			for label, sheet in (('ArtTile_CPZ_Tilt', 'CPZ Tilt'), ('ArtTile_BossWeapons', 'CPZ boss weapons'),
					('ArtTile_CPZBossSmoke', 'CPZ boss smoke')):
				raw = (ROOT/f'art/uncompressed/{sheet}.unc').read_bytes()
				assert g.read_vram(g.s[label]*32, len(raw)) == raw, sheet
			assert g.read_vram(bubble_base, len(bubbles)) == bubbles
			intakes.add(facing)
		if phase == 8 and facing not in shots:
			drop = next((a for a in slots if g.read(a, 4) == g.s['CPZBoss_Drop']), None)
			if drop is not None:
				assert abs(g.get(drop, 'obX', 2)-x) <= 12
				shots.add(facing)
		if phase < 10 and g.get(ship, 'obColType') and (hits or (len(shots) == 2 and phase == 2)):
			hits.append(g.get(ship, 'obColProp'))
		else:
			g.put(player, 'obX', x, 2)
			g.put(player, 'obY', y, 2)
			g.put(player, 'obControl', 0x81)
			g.put(player, 'obStatus', 2)
			continue
		g.put(player, 'obX', g.get(ship, 'obX', 2), 2)
		g.put(player, 'obY', g.get(ship, 'obY', 2)-24, 2)
		g.put(player, 'obStatus', 6)
		g.put(player, 'obAnim', 2)
		g.put(player, 'obVelY', 0x300, 2)
	else:
		raise AssertionError(('arena did not unlock', hits, shots, intakes))
	assert hits == list(range(8, 0, -1)) and shots == intakes == {0, 1}, (hits, shots, intakes)
	assert set(range(32, 37)) <= wreckage and smoke == set(range(4)), (wreckage, smoke)
	assert g.read_vram(bubble_base, len(bubbles)) == bubbles
	# Mystic Island's capsule has two independently placed objects.
	pieces = {g.get(a, 'obSubtype'):a for a in objects(g, 0x3E)}
	assert set(pieces) == {0, 1}, 'capsule body or switch missing'
	button = pieces[1]
	place(g, player, g.get(button, 'obX', 2), g.get(button, 'obY', 2)-40)
	g.put(player, 'obVelY', 0x100, 2)
	wait_results(g)
	assert g.read('Boss_defeated_flag') == 2
	return dict(intakes=len(intakes), shots=len(shots), hits=len(hits),
		debris=sorted(wreckage), smoke=sorted(smoke), capsule=True)


def wait_results(g):
	for _ in range(900):
		g.run()
		assert not g.read('v_errortype')
		if g.read('v_endcard', 4):
			return
	raise AssertionError(('missing results', g.read('Boss_defeated_flag'), g.get('v_player', 'obRoutine')))


def check_sign(g):
	isolate(g)
	stage_camera(g, 0x2800, 0x418)
	g.run(30)
	sign, = objects(g, 0x7E)
	assert g.get(sign, 'obX', 2) == 0x2840
	place(g, 'v_player', 0x2820, 0x418)
	g.buttons = {7}
	g.run(35)
	assert g.get(sign, 'obRoutine') >= 4
	g.buttons = set()
	wait_results(g)
	return True


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	p.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	p.add_argument('--core', type=Path)
	p.add_argument('--system-directory', type=Path)
	p.add_argument('--output', type=Path, required=True)
	p.add_argument('--act', type=int, choices=range(1, 5), default=1)
	p.add_argument('--timezone', type=int, choices=range(4), default=0)
	p.add_argument('--pal', action='store_true')
	args = p.parse_args()
	args.output.mkdir(exist_ok=True, parents=True)
	report = dict(line_configurations=switch_lines(args.rom, args.listing), routes=[])
	if args.core:
		g = Genesis(args.core, args.rom, args.listing, args.output, args.pal, system_directory=args.system_directory)
		title = g.save()
		for player in (0, 2):
			g.restore(title)
			boot_level(g, zone=2, act=args.act-1, player=player, timezone=args.timezone)
			stage = g.save()
			if player == 0:
				report['plant_art'] = check_plant_art(g)
				if args.act <= 2:
					g.restore(stage)
					report['tube_frames'] = check_tubes(g, args.act)
					g.restore(stage)
					if args.act == 1:
						report['sign'] = check_sign(g)
					else:
						report['arena'] = check_arena(g)
			for miniature in (False, True):
				g.restore(stage)
				if miniature:
					# Charge the beam on a loaded flat near the act start.
					x, floor = ((0x60, 0x200), (0x60, 0x140))[args.act-1] if args.act <= 2 else (0x7B0, 0x600)
					place(g, 'v_player', x, floor-g.get('v_player', 'default_y_radius')-1, False)
					g.put('v_player', 'obTopSolidBit', 0x0C0D, 2)
					g.write('Camera_X_pos', max(x-160, 0), 2)
					g.write('Camera_X_pos_coarse_back', max(x-288, 0)&0xFF80, 2)
					g.write('Camera_Y_pos', floor-112, 2)
					g.write('Screen_redraw_flag', 1)
					g.run(12)
					shrink(g)
				form = g.save()
				for route in FINAL_ROUTES[args.act-1] if args.act <= 2 else PROTOTYPE_ROUTES:
					g.restore(form)
					result = traverse(g, route)
					report['routes'].append(dict(player=player, miniature=miniature, **result))
					if not result['passed']:
						print(report['routes'][-1], flush=True)
		g.close()
	(args.output/'report.json').write_text(json.dumps(report, indent=2)+'\n')
	assert all(r['passed'] for r in report['routes']), 'See failing routes above'
	print(report['line_configurations'], 'two-player switch configurations;', len(report['routes']), 'route traversals passed.')


if __name__ == '__main__':
	main()
