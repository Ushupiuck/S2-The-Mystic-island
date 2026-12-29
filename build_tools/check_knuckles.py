#!/usr/bin/env python3
"""Exercise Object 01, contact responses and the two assembled terrain CPUs.

Player and input setup is staged. Emerald Hill and Scrap Madness use real layouts,
chunks and interleaved collision indices without patching either path.
Run after assembling the release ROM and its matching listing.
"""
from itertools import product
from pathlib import Path
import struct

from unicorn import UC_HOOK_CODE

from level_layout import encode, kosinski_plus_decode
from native_test_core import (Native, UC_M68K_REG_A1, UC_M68K_REG_D0,
								UC_M68K_REG_D1, UC_M68K_REG_D2, UC_M68K_REG_D6)
from reorder_knuckles_assets import CLIMB_LEFT, CLIMB_RIGHT, cue_tiles

ROOT = Path(__file__).resolve().parents[1]
PLAYER = 'v_player'
JUMP, UP, DOWN, LEFT, RIGHT = 16, 1, 2, 4, 8


class Fixture(Native):
	def setup(self, solid=None, left=False, x=None, y=600, mini=False, path=12):
		self.start()
		self.resident_terrain = True
		self.sub.mem_write(self.s['MCD_TerrainLayout_Sub'], encode([[1]*8 for _ in range(8)], [[0]]))
		self.cpu.mem_write(0x3E0000, bytes([255])*self.s['MCD_TerrainIndexCapacity'])
		self.write('v_colladdr1', 0x3E0000, 4)
		self.write('v_colladdr2', 0x3E0001, 4)
		if solid:
			cells = [(3<<path)|1 if solid(bx, by) else 0 for by in range(8) for bx in range(8)]
			self.sub.mem_write(self.s['MCD_ChunkTable_SubStart']+128, struct.pack('>64H', *cells))
		for field, value in (('Camera_Max_X_pos', 0x4000), ('Camera_Max_Y_pos', 0x1000),
				('Camera_Y_pos_bias', 96), ('Player_mode', 3)):
			self.write(field, value, 2)
		self.act('Obj01_SetCharacter', PLAYER)
		if x is None:
			x = 590 if left else 560
		self.put(PLAYER, 'obX', x, 2)
		self.put(PLAYER, 'obY', y, 2)
		self.put(PLAYER, 'obTopSolidBit', path)
		self.put(PLAYER, 'obLRBSolidBit', path+1)
		self.put(PLAYER, 'obStatus', 6 | int(left))
		self.put(PLAYER, 'obAnim', 2)
		self.put(PLAYER, 'jumping', 1)
		if mini:
			self.put(PLAYER, 'default_y_radius', 0x0A05, 2)
			self.put(PLAYER, 'obMap', self.s['Map_MiniKnuckles'], 4)
		self.put(PLAYER, 'obHeight', 0x0805 if mini else 0x0E07, 2)

	def step(self, held=JUMP, press=0):
		self.write('v_jpadholdlogical', held)
		self.write('v_jpadpresslogical', press)
		self.act('Obj01_MdJump' if self.get(PLAYER, 'obStatus') & 4 else 'Obj01_MdAir', PLAYER)
		self.act('Sonic_Animate', PLAYER)
		state = self.get(PLAYER, 'knuckles_glide_flag')
		if state:
			assert self.get(PLAYER, 'obHeight', 2) == self.get(PLAYER, 'default_y_radius', 2)
		return state

	def terrain(self, zone, act, chunks):
		self.write('Current_Zone', self.s[f'id_{zone}'])
		self.write('Current_Act', act-1)
		layout = (ROOT/f'level/layout/{zone}_{act}.kosp').read_bytes()
		self.sub.mem_write(self.s['MCD_TerrainLayout_Sub'], kosinski_plus_decode(layout)[0])
		self.sub.mem_write(self.s['MCD_ChunkTable_SubStart'], (ROOT/f'mappings/128x128/{chunks}.unc').read_bytes())
		self.cpu.mem_write(0x3E0000, (ROOT/f'collision/present/{zone}{act}.bin').read_bytes())

	def emerald_hill(self, act):
		self.write('Camera_Min_Y_pos', 0x300, 2)
		self.terrain('EHZ', act, 'EHZ' if act == 1 else 'EHZ2')


def glide_sounds(n):
	# The native harness stubs the sound queue. Sample the actual requests at entry.
	requests = []
	def record(cpu, address, size, unused):
		requests.append((n.read('Level_frame_counter', 2), cpu.reg_read(UC_M68K_REG_D0) & 65535))
	sound = n.s['PlaySound_Special']
	hook = n.cpu.hook_add(UC_HOOK_CODE, record, begin=sound, end=sound)
	try:
		for left, phase in product((False, True), range(8)):
			n.setup(lambda x, y: y >= 4, left=left, x=549, y=565)
			n.write('Level_frame_counter', phase, 2)
			requests.clear()
			assert n.step(press=JUMP) == n.s['Knuckles_Sliding']
			assert not requests, 'Touching down should not start the running skid'
			expected = []
			for tick in range(phase + 1, phase + 48):
				n.write('Level_frame_counter', tick, 2)
				if n.step() != n.s['Knuckles_Sliding']:
					break
				if tick % 8 == 0:
					expected.append((tick, n.s['SndID_GroundSlide']))
			assert len(expected) >= 3 and requests == expected, (phase, left, requests, expected)
		# Letting go on an otherwise audible tick must be silent.
		n.setup(lambda x, y: y >= 4, x=549, y=565)
		requests.clear()
		assert n.step(press=JUMP) == n.s['Knuckles_Sliding']
		n.write('Level_frame_counter', 8, 2)
		assert not n.step(0) and not requests
		n.setup(lambda x, y: y >= 4, y=540)
		requests.clear()
		assert n.step(press=JUMP) == n.s['Knuckles_Gliding']
		assert n.step(0) == n.s['Knuckles_Dropping']
		for tick in range(20):
			n.write('Level_frame_counter', tick, 2)
			if not n.step(0):
				break
		assert requests == [(tick, n.s['SndID_GlideLand'])], requests
	finally:
		n.cpu.hook_del(hook)


def movement(n):
	for mode, wet in product(range(5), (0, 64)):
		n.setup()
		n.write('Player_mode', mode, 2)
		n.act('Obj01_SetCharacter', PLAYER)
		if mode == 2:
			n.put(PLAYER, 'character_id', 1)
		n.put(PLAYER, 'obStatus', wet)
		n.put(PLAYER, 'jumping', 0)
		n.put(PLAYER, 'obHeight', 0x1309, 2)
		n.put(PLAYER, 'obAnim', 5)
		n.write('v_jpadpresslogical2' if mode == 2 else 'v_jpadpresslogical', JUMP)
		n.act('Obj02_MdNormal' if mode == 2 else 'Obj01_MdNormal', PLAYER)
		speed = (0x600 if mode >= 3 else 0x680) - (0x300 if wet else 0)
		assert n.get(PLAYER, 'obVelY', 2) == -speed & 65535, (mode, wet)
		assert n.get(PLAYER, 'obHeight', 2) == 0x0E07
	n.setup()
	assert n.step() == 0	# holding the original jump is insufficient
	n.put(PLAYER, 'jumping', 0)
	assert n.step(press=JUMP) == 0
	for left in (False, True):
		n.setup(left=left)
		assert n.step(press=JUMP) == 1
		frames = set()
		for tick in range(64):
			assert n.step(JUMP | (RIGHT if left else LEFT) if tick == 0 else JUMP) == 1
			frames.add(n.get(PLAYER, 'obFrame'))
		assert frames == {0x52, 0x53, 0x54, 0x55}
		assert n.get(PLAYER, 'obStatus') & 1 == 1-left
		speed = n.get(PLAYER, 'obInertia', 2)+4
		assert n.step(0) == 2
		assert n.get(PLAYER, 'obVelX', 2) == ((speed if left else -speed) >> 2) & 65535
	n.setup(lambda x, y: y >= 4, y=540)
	assert n.step(press=JUMP) == 1
	assert n.step(0) == 2
	for _ in range(20):
		if n.step(0) == 0:
			break
	assert n.get(PLAYER, 'obAnim') == 0x23 and n.get(PLAYER, 'move_lock') == 15
	assert n.get(PLAYER, 'obY', 2) == 556
	for edge in (False, True):
		n.setup(lambda x, y: y >= 4 and (not edge or x < 4), x=549, y=565)
		assert n.step(press=JUMP) == 3
		assert n.get(PLAYER, 'obFrame') == 0x81
		speed = n.get(PLAYER, 'obVelX', 2)
		assert n.step() == 3 and n.get(PLAYER, 'obVelX', 2) == speed-0x20
		if edge:
			for _ in range(16):
				if n.step() != 3:
					break
			assert n.get(PLAYER, 'knuckles_glide_flag') == 2
		else:
			assert n.step(0) == 0 and n.get(PLAYER, 'obFrame') == 0x82
			assert n.get(PLAYER, 'obY', 2) == 556


def glide_release(n):
	def approach():
		n.put(PLAYER, 'obXSub', 0x8000, 2)
		n.put(PLAYER, 'obVelY', 0x60-0x200, 2)	# glide at $80, release at $60
		assert n.step(press=JUMP) == n.s['Knuckles_Gliding']

	# The invisible barriers at the first two SMZ1 doors stop a glider 43px
	# from each edge. Leave all objects out so only the terrain can catch us.
	for door, direction, path, gap in product((576, 832), (-1, 1), (12, 14), (0, 1, 2)):
		x = door - direction * (64 + 43)
		n.setup(left=direction < 0, x=x-8*direction, y=1183-10-gap, path=path)
		n.terrain('SMZ', 1, 'SMZ1')
		approach()
		state = n.step(DOWN if gap == 1 else 0)
		assert n.get(PLAYER, 'obX', 2) == x
		assert n.get(PLAYER, 'obHeight', 2) == 0x1309
		assert n.get(PLAYER, 'obY', 2) == 1164, (x, path, gap, state)
		assert state == 0 and not n.get(PLAYER, 'obStatus') & 0x0A
		assert n.get(PLAYER, 'obAnim') == n.s['KnucklesAni_Land']
		assert n.get(PLAYER, 'move_lock') == 15
		assert n.get(PLAYER, 'obVelX', 4) == 0 and n.get(PLAYER, 'obInertia', 2) == 0

	# Only ground crossed while unfolding should end the drop.
	for mini, path in product((False, True), (12, 14)):
		h, compact = (10, 5) if mini else (19, 10)
		for gap in range(h-compact+2):
			y = 575-compact-gap
			n.setup(lambda x, y: y >= 4, y=y, mini=mini, path=path)
			approach()
			state = n.step(0)
			if gap < h-compact:
				assert state == 0 and n.get(PLAYER, 'obY', 2) == 575-h
			else:
				assert state == n.s['Knuckles_Dropping'] and n.get(PLAYER, 'obY', 2) == y
				assert n.get(PLAYER, 'obVelX', 2) == 0x408 >> 2

	# The last supported standing foot is at X=575. One pixel farther,
	# only the wider glide sensor is still over the ledge.
	for x in (584, 585):
		n.setup(lambda x, y: x < 4 and y >= 4, x=x-8, y=564)
		approach()
		assert n.step(0) == (0 if x == 584 else n.s['Knuckles_Dropping'])
		assert n.get(PLAYER, 'obY', 2) == (556 if x == 584 else 564)

	# A 32px tunnel fits the skid but not an upright landing.
	n.setup(lambda x, y: y == 1 or y >= 4, y=564)
	approach()
	for _ in range(3):
		assert n.step(0) == n.s['Knuckles_Sliding']
		assert n.get(PLAYER, 'obY', 2) == 565
	n.sub.mem_write(n.s['MCD_ChunkTable_SubStart']+128+16, bytes(16))
	assert n.step(0) == 0 and n.get(PLAYER, 'obY', 2) == 556

	# Preserve an upward rebound and ignore a one-way floor above both feet.
	n.setup(lambda x, y: y >= 4, y=564)
	approach()
	n.put(PLAYER, 'obVelY', -0x100, 2)
	assert n.step(0) == n.s['Knuckles_Dropping'] and n.get(PLAYER, 'obVelY', 2) == 0xFF20
	n.setup(y=574)
	n.sub.mem_write(n.s['MCD_ChunkTable_SubStart']+128+4*16, struct.pack('>H', 0x1001)*8)
	approach()
	assert n.step(0) == n.s['Knuckles_Dropping'] and n.get(PLAYER, 'obY', 2) == 574


def walls(n):
	for left, mini, path in product((False, True), (False, True), (12, 14)):
		for jump in (False, True):
			n.setup(lambda x, y: (x < 4) == left and y >= 4, left, mini=mini, path=path)
			n.step(press=JUMP)
			for _ in range(3):
				n.step()
			assert n.step(0) == 4
			height = n.get(PLAYER, 'obY', 2)
			assert n.step(DOWN) == 4 and n.get(PLAYER, 'obY', 2) == height+1
			if jump:
				assert n.step(JUMP, JUMP) == 0
				reach = 7 if mini else 12
				assert n.get(PLAYER, 'obX', 2) == (575 + reach if left else 576 - reach)
				assert n.get(PLAYER, 'obVelX', 2) == (0x400 if left else 0xFC00)
				assert n.get(PLAYER, 'obVelY', 2) == 0xFC80
				assert n.get(PLAYER, 'obHeight', 2) == (0x0805 if mini else 0x0E07)
				continue
			poses = set()
			for _ in range(60):
				state = n.step(UP)
				if not state:
					break
				if state == 5:
					poses.add(n.get(PLAYER, 'obFrame'))
			assert poses == {0x7E, 0x7F, 0x80}
			assert n.get(PLAYER, 'obX', 2) == 576-left
			assert n.get(PLAYER, 'obY', 2) == (565 if mini else 556)
			assert not n.get(PLAYER, 'obStatus') & 6
	n.setup(lambda x, y: x >= 4 or y >= 4, x=562, y=564)
	assert n.step(press=JUMP) == 4 and n.step(0) == 4	# wall wins a simultaneous landing
	assert n.step(DOWN) == 0
	assert n.get(PLAYER, 'obAnim') == n.s['AniIDSonAni_Duck']
	assert n.get(PLAYER, 'obHeight', 2) == 0x0E07 and not n.get(PLAYER, 'obStatus') & 4
	assert n.get(PLAYER, 'obY', 2) + n.get(PLAYER, 'obHeight') == 575
	n.setup(lambda x, y: x >= 4, x=562)
	assert n.step(press=JUMP) == 4
	n.put(PLAYER, 'obX', 563, 2)
	assert n.step(UP) == 2	# external displacement
	n.setup(lambda x, y: x >= 4 and y >= 4 or y == 1, x=562)
	assert n.step(press=JUMP) == 4
	for _ in range(28):
		assert n.step(UP) == 4	# no room to pull up
	# The idle floor check must preserve the climbing pose. Bring a floor
	# up through the feet, then require a grounded landing at that surface.
	for mini, path in product((False, True), (12, 14)):
		n.setup(lambda x,y: x >= 4, x=562, y=590, mini=mini, path=path)
		n.step(press=JUMP)
		for _ in range(6):
			assert n.step(UP) == 4
		pose = n.get(PLAYER, 'obFrame')
		assert pose != CLIMB_RIGHT[0]
		for _ in range(12):
			assert n.step(0) == 4 and n.get(PLAYER, 'obFrame') == pose
		n.sub.mem_write(n.s['MCD_ChunkTable_SubStart']+128+5*16, struct.pack('>H',(3<<path)|1)*24)
		assert n.step(0) == 0
		assert n.get(PLAYER, 'obY', 2) == 592-1-n.get(PLAYER, 'default_y_radius')
		assert not n.get(PLAYER, 'obStatus') & 6
	# Matched coordinates on both real paths. A side-only strip must not
	# become a floor, and an opening on A must remain open alongside B.
	for path in (12, 14):
		for left, x, y, end in ((False, 1520, 1458, (1536, 1392)), (True, 3278, 1330, (3263, 1264))):
			n.setup(left=left, x=x, y=y, path=path)
			n.emerald_hill(1)
			n.step(press=JUMP)
			for _ in range(3):
				n.step()
			assert n.step(0) == 4
			for _ in range(70):
				if n.step(UP) == 0:
					break
			assert (n.get(PLAYER, 'obX', 2), n.get(PLAYER, 'obY', 2)) == end
		# EHZ2 present. Cross the previously broken seam from below.
		n.setup(x=0x12F0, y=0x420, path=path)
		n.emerald_hill(2)
		n.step(press=JUMP)
		for _ in range(4):
			n.step()
		for _ in range(300):
			assert n.step(UP) == 4
		assert n.get(PLAYER, 'obY', 2) == 0x310
		# On the opposite face the authored paths still differ.
		n.setup(left=True, x=0x148E, y=0x322, path=path)
		n.emerald_hill(2)
		n.step(press=JUMP)
		for _ in range(4):
			state = n.step()
		assert state == (1 if path == 12 else 4), (path, state)


def climb_pixels(n):
	# The wall meets the last opaque column, which can lie inside a padded
	# piece. Read the assembled SAT and the exact tiles selected by each DPLC.
	for left, mini, path in product((False, True), (False, True), (12, 14)):
		n.setup(lambda x, y: (x < 4) == left, left, mini=mini, path=path)
		n.step(press=JUMP)
		for _ in range(4):
			n.step()
		n.write('Camera_X_pos_copy', 416, 2)
		n.write('Camera_Y_pos_copy', 480, 2)
		name = 'Mini Knuckles' if mini else 'Knuckles'
		art = (ROOT/f'art/uncompressed/{name}.unc').read_bytes()
		cues = (ROOT/f'mappings/spriteDPLC/{name}.bin').read_bytes()
		n.put(PLAYER, 'obGfx', 0, 2)
		x = n.get(PLAYER, 'knuckles_wall_x', 2)
		assert abs(x - (575 if left else 576)) == (7 if mini else 12)
		poses = CLIMB_LEFT if left else CLIMB_RIGHT
		assert n.get(PLAYER, 'obFrame') == poses[0]
		initial_y = n.get(PLAYER, 'obY', 2)
		seen = set()
		for tick in range(1, 25):
			assert n.step(UP) == n.s['Knuckles_Climbing']
			frame = n.get(PLAYER, 'obFrame')
			phase = tick // 4 % len(poses)
			assert frame == poses[phase]
			if frame in seen:
				continue
			seen.add(frame)
			tiles = cue_tiles(cues, frame)
			assert tiles == cue_tiles(cues, CLIMB_LEFT[phase])
			n.act('DisplaySprite', PLAYER)
			n.act('Render_Sprites')
			assert n.get(PLAYER, 'obX', 2) == x
			columns = set()
			for i in range(n.read('v_spritecount')):
				addr = (n.s['Sprite_Table'] & 0xFFFFFF) + i * 8
				_, size, _, tile, sx = struct.unpack('>HBBHH', n.cpu.mem_read(addr, 8))
				width, height = (size >> 2) + 1, (size & 3) + 1
				for dx in range(width * 8):
					first = (tile & 0x7FF) + dx // 8 * height
					for index in tiles[first:first + height]:
						column = art[index * 32 + dx % 8 // 2:(index + 1) * 32:4]
						if any(b & (15 if dx & 1 else 240) for b in column):
							px = width * 8 - 1 - dx if tile & 0x800 else dx
							columns.add(sx - 128 + 416 + px)
			edge = min(columns) if left else max(columns)
			assert edge == (576 if left else 575), (name, frame, left, path, edge)
		assert seen == set(poses)
		for tick in range(1, 25):
			assert n.step(DOWN) == n.s['Knuckles_Climbing']
			assert n.get(PLAYER, 'obFrame') == poses[-(tick // 4)]
			assert n.get(PLAYER, 'obX', 2) == x
		assert n.get(PLAYER, 'obY', 2) == initial_y


def contacts(n):
	target = n.s['v_lvlobjspace']
	# The shared S2 hurt ID $19 is a sliding pose in the native S&K
	# animation table. Damage must select $1A and display frame $4E.
	for mini, left, wet in product((False, True), repeat=3):
		n.setup(left=left, mini=mini)
		n.put(PLAYER, 'obStatus', 6 | int(left) | (64 if wet else 0))
		n.put(PLAYER, 'obStatusSecondary', 1)
		n.put(target, 'obX', 585, 2)
		n.put(target, 'obY', 600, 2)
		n.put(target, 'code', n.s['Monitor_Active'], 4)
		n.act('Touch_Hurt', PLAYER, {UC_M68K_REG_A1: target})
		assert n.get(PLAYER, 'obRoutine') == 4
		assert n.get(PLAYER, 'obAnim') == 0x1A
		assert not n.get(PLAYER, 'knuckles_glide_flag')
		n.act('Sonic_Animate', PLAYER)
		assert n.get(PLAYER, 'obFrame') == 0x4E
		assert n.get(PLAYER, 'obMap', 4) == n.s['Map_MiniKnuckles' if mini else 'Map_Knuckles']

	for routine, state in product(('monitor', 'enemy', 'boss', 'projectile'), range(6)):
		n.setup()
		for field, value in (('knuckles_glide_flag', state), ('obAnim', 0x20),
				('obStatus', 2), ('obStatusSecondary', 1 if routine == 'enemy' else 0)):
			n.put(PLAYER, field, value)
		n.put(PLAYER, 'obVelX', 0x148, 2)
		n.put(PLAYER, 'obVelY', 0x80, 2)
		n.write('v_scorelife', 5000, 4)
		n.put(target, 'obX', 585, 2)
		n.put(target, 'obY', 600, 2)
		n.put(target, 'obColType', 9)
		n.put(target, 'code', n.s['Monitor_Active'], 4)
		if routine == 'boss':
			n.put(target, 'obColProp', 2)
		if routine != 'enemy' and not (routine == 'projectile' and state == 1):
			n.put(PLAYER, 'flashtime', 10)
		# A shield deflects any source with bit 3. Ordinary enemies
		# must still hurt a shielded player outside glide and slide.
		n.put(target, 'shield_reaction', 8 if routine == 'projectile' else 0)
		entry = {'monitor': 'loc_19926', 'projectile': 'Touch_Hurt'}.get(routine, 'Touch_Enemy')
		n.act(entry, PLAYER, {UC_M68K_REG_A1: target})
		attack = state in (1, 3)
		if routine == 'monitor':
			assert (n.get(target, 'code') == n.s['Monitor_Break']) == attack
			if attack:
				assert n.get(target, 'obParent', 2) == n.s[PLAYER] & 65535
		elif routine == 'boss':
			assert n.get(target, 'obColProp') == 2-attack
			assert n.get(PLAYER, 'obVelX', 2) == (0xFEB8 if attack else 0x148)
			assert n.get(PLAYER, 'knuckles_glide_flag') == (2 if state == 1 else state)
		elif routine == 'projectile':
			assert n.get(target, 'obVelX', 2) == (0x800 if state == 1 else 0)
			assert n.get(target, 'obColType') == (0 if state == 1 else 9)
		else:
			assert (n.get(target, 'code') == n.s['Explosion']) == attack
			assert n.get(PLAYER, 'knuckles_glide_flag') == (state if attack else 0)
			assert n.get(PLAYER, 'obRoutine') == (2 if attack else 4)

	for direction, gliding, top in product((1, -1), (False, True), (False, True)):
		n.setup()
		n.write('Camera_X_pos_coarse_back', 512, 2)
		n.put(PLAYER, 'obX', 585 if top else 585-direction*25, 2)
		n.put(PLAYER, 'obY', 551 if top else 600, 2)
		n.put(PLAYER, 'obStatus', 2 if gliding or top else 0)
		n.put(PLAYER, 'knuckles_glide_flag', int(gliding))
		n.put(PLAYER, 'obAnim', 32 if gliding else 0)
		n.put(PLAYER, 'obHeight', 0x1309, 2)
		n.put(PLAYER, 'obVelX', direction*0x148, 2)
		n.put(PLAYER, 'obVelY', 0x100 if top else 0, 2)
		n.put(target, 'code', n.s['Obj3C'], 4)
		n.put(target, 'obX', 585, 2)
		n.put(target, 'obY', 600, 2)
		n.act('Obj3C', target)
		n.put(target, 'obRender', 0x84)
		n.act('Obj3C', target)
		assert n.get(target, 'obRoutine') == (2 if top else 4)
		if not top:
			assert n.get(PLAYER, 'obVelX', 2) == direction*0x148 & 65535
			assert n.get(PLAYER, 'knuckles_glide_flag') == (2 if gliding else 0)
	# Fresh side flags are necessary but do not distinguish inward from
	# outward contact. Exercise both actor slots, exact edges and overlap.
	for actor, character in ((PLAYER, 'Sonic'), (PLAYER, 'Tails'),
			(PLAYER, 'Knuckles'), ('v_player2', 'Tails')):
		for direction, airborne, distance, motion in product(
				(1, -1), (False, True), (25, 27), (1, -1, 0)):
			n.setup()
			n.write('Camera_X_pos_coarse_back', 512, 2)
			other = 'v_player2' if actor == PLAYER else PLAYER
			n.put(other, 'obX', 400, 2)
			n.put(other, 'obY', 400, 2)
			n.put(actor, 'character_id', n.s['CharacterID_'+character])
			n.put(actor, 'obX', 585-direction*distance, 2)
			n.put(actor, 'obY', 600, 2)
			n.put(actor, 'obHeight', 0x1309, 2)
			n.put(actor, 'obStatus', (2 if airborne else 0) | int(direction*motion < 0))
			n.put(actor, 'obAnim', 0 if character == 'Knuckles' else n.s['AniIDSonAni_Roll'])
			speed = direction*motion*(1 if character == 'Knuckles' else 0x480)
			n.put(actor, 'obVelX', speed, 2)
			n.put(actor, 'obInertia', speed, 2)
			n.put(target, 'code', n.s['Obj3C'], 4)
			n.put(target, 'obX', 585, 2)
			n.put(target, 'obY', 600, 2)
			n.act('Obj3C', target)
			n.put(target, 'obRender', 0x84)
			# Simulate the stale pushing flag left by a player at the wall.
			n.put(target, 'obStatus', 1 << n.s['p1_pushing_bit' if actor == PLAYER else 'p2_pushing_bit'])
			n.act('Obj3C', target)
			assert n.get(target, 'obRoutine') == (4 if motion == 1 else 2), (
				actor, character, direction, airborne, distance, motion)
			if motion == 1:
				assert n.get(actor, 'obVelX', 2) == speed & 65535
				assert n.get(actor, 'obInertia', 2) == speed & 65535
			elif motion == -1:
				assert n.get(actor, 'obVelX', 2) == speed & 65535


def interruptions(n):
	board = n.s['v_lvlobjspace']
	ball = board + n.s['object_size']
	actor = {UC_M68K_REG_A1: n.s[PLAYER] & 0xFFFFFFFF, UC_M68K_REG_D6: 3}
	for mode in (0, 2, 4):
		n.setup()
		n.write('Player_mode', mode, 2)
		n.act('Obj01_SetCharacter', PLAYER)
		if mode == 2:
			n.put(PLAYER, 'character_id', n.s['CharacterID_Tails'])
		n.put('v_player2', 'character_id', n.s['CharacterID_Tails'])
		n.write('v_itembonus', 6, 2)
		n.act('Player_ResetOnFloor2', 'v_player2')
		assert n.read('v_itembonus', 2) == 6
		n.act('Player_ResetOnFloor2', PLAYER)
		assert n.read('v_itembonus', 2) == 0

	# A climber has zero velocity even when moving up a wall.
	n.setup(x=585, y=628)
	n.put(PLAYER, 'obStatus', 2)
	n.put(PLAYER, 'obHeight', 0x1309, 2)
	n.put(PLAYER, 'knuckles_glide_flag', 4)
	n.put(board, 'obX', 585, 2)
	n.put(board, 'obY', 600, 2)
	n.act('SolidObject_cont', board, {**actor, UC_M68K_REG_D1: 26, UC_M68K_REG_D2: 15})
	assert n.get(PLAYER, 'obY', 2) == 634
	for state in range(6):
		n.setup()
		n.put(PLAYER, 'obStatus', 2)
		n.put(PLAYER, 'obAnim', 32)
		n.put(PLAYER, 'obHeight', 0x1309, 2)
		n.put(PLAYER, 'knuckles_glide_flag', state)
		n.put(PLAYER, 'obVelX', 0x148, 2)
		n.put(board, 'obX', 585, 2)
		n.put(board, 'obY', 600, 2)
		n.act('Monitor_SolidCharacter', board, actor)
		assert n.get(PLAYER, 'obVelX', 2) == (0x148 if state in (1, 3) else 0), state

	for stale in (False, True):
		n.setup()
		n.write('Player_mode', 4, 2)
		n.put(board, 'obStatus', 0x18)
		n.put(ball, 'obVelY', 0x600, 2)
		n.put(ball, 'obRoutine', 10)
		index = (board-n.s['v_objspace']) // n.s['object_size']
		for obj in (PLAYER, 'v_player2'):
			n.put(obj, 'obStatus', 8)
			n.put(obj, 'standonobject', index + (stale and obj == 'v_player2'))
			n.put(obj, 'spindash_flag', 1)
			n.put(obj, 'spindash_counter', 0x500, 2)
			n.put(obj, 'double_jump_flag', 1)
			n.put(obj, 'player_air_follow', n.s['AirFollow_Sustained'])
		n.act('See_Spring', ball, {UC_M68K_REG_A1: board, UC_M68K_REG_D1: 2})
		assert n.get(board, 'obStatus') == 0
		for obj in (PLAYER, 'v_player2'):
			released = not (stale and obj == 'v_player2')
			assert n.get(obj, 'obVelY', 2) == (0xFA00 if released else 0)
			assert n.get(obj, 'obStatus') == (2 if released else 8)
			assert n.get(obj, 'double_jump_flag') == n.get(obj, 'spindash_flag') == int(not released)
			assert n.get(obj, 'spindash_counter', 2) == (0 if released else 0x500)
			assert bool(n.get(obj, 'player_air_follow')) == (not released)

	for mini, state in product((False, True), (1, 3)):
		n.setup(mini=mini)
		n.put(PLAYER, 'obStatus', 2)
		n.put(PLAYER, 'obHeight', n.get(PLAYER, 'default_y_radius', 2), 2)
		n.put(PLAYER, 'obAnim', 32)
		n.put(PLAYER, 'knuckles_glide_flag', state)
		n.put(PLAYER, 'obVelX', 0x148, 2)
		n.put(board, 'obX', 585, 2)
		n.act('MMZ_Dango_Touch', PLAYER, {UC_M68K_REG_A1: board})
		assert n.get(PLAYER, 'knuckles_glide_flag') == 0
		assert n.get(PLAYER, 'obHeight', 2) == (0x0805 if mini else 0x0E07)
		assert n.get(PLAYER, 'obStatus') & 4 and n.get(PLAYER, 'obVelX', 2) & 0x8000


def launches(n):
	target = n.s['v_lvlobjspace']
	# A glider at the shallow top corner may land without taking a side hit.
	for x in (562, 608):
		n.setup(x=x, y=566)
		n.put(PLAYER, 'obStatus', 2)
		n.put(PLAYER, 'knuckles_glide_flag', 1)
		n.put(PLAYER, 'obHeight', 0x1309, 2)
		n.put(PLAYER, 'obVelY', 0x80, 2)
		n.put(target, 'obX', 585, 2)
		n.put(target, 'obY', 600, 2)
		n.put(target, 'obActWid', 24)
		n.act('SolidObject_cont', target, {UC_M68K_REG_A1: n.s[PLAYER] & 0xFFFFFFFF,
				UC_M68K_REG_D1: 26, UC_M68K_REG_D2: 15, UC_M68K_REG_D6: 3})
		assert n.get(PLAYER, 'obStatus') & 10 == 8
		assert n.get(PLAYER, 'knuckles_glide_flag') == 0
		assert n.get(PLAYER, 'obY', 2) == 565
	for state in (1, 3, 4):
		n.setup()
		n.put(PLAYER, 'obStatus', 2)
		n.put(PLAYER, 'knuckles_glide_flag', state)
		n.put(target, 'obX', 585, 2)
		n.put(target, 'obY', 600, 2)
		n.write('v_scorelife', 5000, 4)
		n.act('Bumper_bump', target, {UC_M68K_REG_A1: n.s[PLAYER] & 0xFFFFFFFF})
		assert n.get(PLAYER, 'knuckles_glide_flag') == 2
		assert n.get(PLAYER, 'obVelX', 2) == 0xF900
		assert n.step() == 2 and n.get(PLAYER, 'obVelX', 2) & 0x8000
	for grounded_only in (False, True):
		n.setup(x=590)
		n.put(PLAYER, 'obStatus', 2)
		n.put(PLAYER, 'knuckles_glide_flag', 1)
		n.put(PLAYER, 'obHeight', 0x1309, 2)
		n.put(PLAYER, 'obVelX', 0x580, 2)
		n.put(target, 'obX', 600, 2)
		n.put(target, 'obY', 600, 2)
		n.put(target, 'obSubtype', 32 * grounded_only)
		n.write('Camera_X_pos_coarse_back', 512, 2)
		n.act('AutoSpin', target)
		n.put(PLAYER, 'obX', 610, 2)
		n.act('AutoSpin_Run', target)
		assert n.get(PLAYER, 'knuckles_glide_flag') == int(grounded_only)
		if not grounded_only:
			assert n.get(PLAYER, 'obHeight', 2) == 0x0E07
			assert n.get(PLAYER, 'obVelX', 2) == 0x580
			assert n.get(PLAYER, 'spindash_flag') == n.s['Player_TunnelRollFlag']
			assert n.step(press=JUMP) == 0


def dust(n):
	for state, wet, air, mini in product(range(1, 6), (0, 64), (10, 30), (False, True)):
		n.setup(mini=mini)
		n.put(PLAYER, 'obStatus', 2 | wet)
		n.put(PLAYER, 'knuckles_glide_flag', state)
		n.write('v_air', air, 2)
		n.act('CreatePlayerDust', PLAYER)
		ctrl = 0xFFFF0000 | n.get(PLAYER, 'player_dust_ptr', 2)
		particle = ctrl + n.s['object_size']
		n.act('SpindashDust', ctrl)
		emit = state == 3 and not wet and air == 30 and not mini
		assert (n.get(particle, 'obRoutine') == 4) == emit, (state, wet, air, mini)
		if emit:
			assert n.get(particle, 'obY', 2) == 606
			for tick in range(1, 5):
				n.act('SpindashDust', ctrl)
				assert n.get(particle+n.s['object_size'], 'obRoutine') == (4 if tick == 4 else 0)


def metallic_madness(n):
	target = n.s['v_lvlobjspace']
	for mini, path in product((False, True), (12, 14)):
		n.setup(x=512, y=512, mini=mini, path=path)
		n.write('Camera_X_pos_coarse_back', 256, 2)
		n.put(target, 'code', n.s['CollisionSwitcher'])
		n.put(target, 'obX', 512, 2)
		n.put(target, 'obY', 512, 2)
		n.put(target, 'obSubtype', n.s['PathSwitch_Door'] | 0xB0)
		assert n.step(press=JUMP) == 1
		n.act('CollisionSwitcher', target)
		for _ in range(5):
			n.act('CollisionSwitcher_Revolve', target)
			assert n.step() == 1
			assert not n.get(PLAYER, 'obControl') and not n.get(target, 'switch_riders')
			assert n.get(PLAYER, 'obTopSolidBit') == path

		# Only an air-enabled invisible switch changes a glider's path.
		for grounded in (False, True):
			n.setup(x=508, y=512, mini=mini, path=path)
			n.write('Camera_X_pos_coarse_back', 256, 2)
			n.put(target, 'obX', 512, 2)
			n.put(target, 'obY', 512, 2)
			n.put(target, 'obSubtype', (128 if grounded else 0) | (40 if path == 12 else 0))
			n.act('CollisionSwitcher', target)
			assert n.step(press=JUMP) == 1
			n.act('CollisionSwitcher_Line', target)
			assert n.get(PLAYER, 'obTopSolidBit') == (path if grounded else path^2)
			assert n.get(PLAYER, 'knuckles_glide_flag') == 1

		# Grabbing an overhead surface replaces a glide. Jumping off must
		# preserve the miniature mapping and use the matching ball radii.
		n.setup(x=512, y=512, mini=mini, path=path)
		n.write('Camera_X_pos_coarse_back', 256, 2)
		n.write('Camera_X_pos', 384, 2)
		n.put(target, 'code', n.s['HangingSurface'])
		n.put(target, 'obX', 512, 2)
		n.put(target, 'obY', 512, 2)
		n.act('HangingSurface', target)
		n.put(PLAYER, 'obY', 542, 2)
		n.put(PLAYER, 'obVelY', 0xFE00, 2)
		assert n.step(press=JUMP) == 1
		n.write('v_jpadpresslogical', 0)
		n.act('HangingSurface', target)
		assert n.get(PLAYER, 'obControl') == 3 and not n.get(PLAYER, 'knuckles_glide_flag')
		assert n.get(PLAYER, 'obFrame') == 0xE8
		n.write('v_jpadpresslogical', JUMP)
		n.act('HangingSurface', target)
		assert not n.get(PLAYER, 'obControl') and n.get(PLAYER, 'jumping')
		assert n.get(PLAYER, 'obMap', 4) == n.s['Map_MiniKnuckles' if mini else 'Map_Knuckles']
		assert n.get(PLAYER, 'obHeight', 2) == (0x0805 if mini else 0x0E07)

	for state in range(6):
		n.setup()
		n.put(PLAYER, 'obStatus', 2)
		n.put(PLAYER, 'obAnim', 32)
		n.put(PLAYER, 'knuckles_glide_flag', state)
		n.put(target, 'obRoutine', 2)
		n.act('TimeGenerator_Touch', PLAYER, {UC_M68K_REG_A1: target})
		assert n.get(target, 'obRoutine') == (4 if state in (1, 3) else 2), state


def graphics(n):
	n.setup()
	for mini, name in ((False, 'Knuckles'), (True, 'MiniKnuckles')):
		n.put(PLAYER, 'obMap', n.s['Map_'+name], 4)
		base = n.s['Art_'+name]
		table = (ROOT/'mappings/spriteDPLC'/('Mini Knuckles.bin' if mini else 'Knuckles.bin')).read_bytes()
		n.write('Sonic_LastLoadedDPLC', 255)
		for frame in range(n.s['Knuckles_FrameCount']):
			n.uploads.clear()
			n.put(PLAYER, 'obFrame', frame)
			n.act('LoadSonicDynPLC', PLAYER)
			tiles = []
			for source, dest, words in n.uploads:
				assert dest & 65535 == (n.s['ArtTile_Sonic']+len(tiles))*32
				offset = (source & 0xFFFFFF)-base
				assert not offset%32 and not words%16
				tiles.extend(range(offset//32, offset//32+(words & 65535)//16))
			assert tiles == cue_tiles(table, frame), (name, frame, tiles)
			n.uploads.clear()
			n.act('LoadSonicDynPLC', PLAYER)
			assert not n.uploads
	# A changed bank must upload even when the pose ID stays the same.
	n.setup()
	n.put(PLAYER, 'obFrame', 1)
	n.put(PLAYER, 'obHeight', 0x1309, 2)
	n.put(PLAYER, 'obStatus', 0)
	n.act('LoadSonicDynPLC', PLAYER)
	for small in (1, 0):
		n.uploads.clear()
		n.act('Player_ChangeSize', PLAYER, {UC_M68K_REG_D0: small})
		assert n.uploads and n.get(PLAYER, 'obMap', 4) == n.s['Map_MiniKnuckles' if small else 'Map_Knuckles']
		assert n.get(PLAYER, 'obY', 2) == (609 if small else 600)


def switch_lifetimes(n):
	"""Exercise the assembled shared save/restore path and SST stride."""
	n.setup()
	assert n.s['object_size'] == 0x50
	assert n.s['v_objend'] - n.s['v_objspace'] == 113*0x50
	n.act('TimeWarp_PrepareLoad')
	flags = n.s['f_switch'] & 0xFFFFFF
	counts = n.s['f_switch_count'] & 0xFFFFFF
	def channel(index, value, count=0):
		n.cpu.mem_write(flags+index, bytes([value]))
		n.cpu.mem_write(counts+index, bytes([count]))
	def state(index):
		return (n.cpu.mem_read(flags+index, 1)[0], n.cpu.mem_read(counts+index, 1)[0])
	def clear_live():
		for i in range(16):
			channel(i, 0)
	for era in (0, 1, 2):
		n.write('Current_Timezone', era)
		clear_live()
		channel(era, 1)			# ownerless persistent trigger
		channel(4+era, 0x21, 2)	# toggle plus temporary holders
		channel(7+era, 1, 2)		# pure momentary hold
		channel(10+era, 3, 1)		# independent flag bit survives
		n.act('TimeWarp_SaveSwitches')
	n.write('TimeWarp_Target', 1)
	for era in (0, 1, 2, 3, 0):
		n.write('Current_Timezone', era)
		clear_live()
		n.act('TimeWarp_RestoreSwitches')
		bank = min(era, 2)
		for i in range(16):
			assert state(i) == ({bank:1, 4+bank:0x21, 10+bank:2}.get(i, 0), 0), (era, i)
	n.write('TimeWarp_Target', 0)
	n.write('Starpost_BonusActive', 1)
	channel(15, 1, 1)
	n.act('TimeWarp_SaveSwitches')
	clear_live()
	n.act('TimeWarp_RestoreSwitches')
	assert state(15) == (0, 0) and state(0) == (1, 0)
	n.write('Starpost_BonusActive', 0)
	n.act('TimeWarp_PrepareLoad')
	n.write('TimeWarp_Target', 1)
	for era in range(4):
		n.write('Current_Timezone', era)
		n.act('TimeWarp_RestoreSwitches')
		assert all(state(i) == (0, 0) for i in range(16))


if __name__ == '__main__':
	machine = Fixture()
	for check in (switch_lifetimes, movement, glide_release, glide_sounds, walls, climb_pixels, contacts,
			interruptions, launches, dust, metallic_madness, graphics):
		check(machine)
		print(f'Knuckles {check.__name__} passed.')
