#!/usr/bin/env python3
"""Exercise real 68000 unloading and complete Sonic 1 conveyor groups.

Build with build.lua first. These are isolated CPU fixtures, not Tails route
samples. The expected conveyor positions are the original S1 REV01 data.
"""
from pathlib import Path
import argparse
import json
import sys

ROOT = Path(__file__).resolve().parents[1]
p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
p.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
p.add_argument('--output', type=Path)
p.add_argument('--previous-rom', type=Path, help='Compare all S1 loop phases against an earlier build')
p.add_argument('--previous-listing', type=Path)
p.add_argument('--core', type=Path, help='Also check real in-game camera travel with Genesis Plus GX')
p.add_argument('--system-directory', type=Path, help='Genesis Plus GX BIOS directory')
p.add_argument('--game-zone', type=int, choices=(0, 8), help=argparse.SUPPRESS)
args = p.parse_args()
checks = []
if bool(args.previous_rom) != bool(args.previous_listing):
	p.error('--previous-rom and --previous-listing must be supplied together')
if args.game_zone is not None and not args.core:
	p.error('--game-zone requires --core')
if args.game_zone is None:
	import native_test_core as m68k
	m = m68k.Manager(args.rom, args.listing)
	pool = list(m.pool())


	def owners():
		return [a for a in pool if m.get(a, 'code') in (m.s['SMZ_SpinConvey'], m.s['PlatformGroup_Run'])]


	# A walking enemy can cross the right edge before the camera reaches it.
	# Its original placement is still inside the retained band, so it must live.
	for routine in ('MarkObjGone', 'MarkObjGone2', 'MarkObjGone3'):
		for x in (-128, 640, 2048):
			base = m.fixture([(611, 128, 0x21, 0x10)])
			m.cam(0, 0)
			m.act('ObjectsManager')
			obj = next(iter(m.live().values()))
			pointer = m.get(obj, 'respawn_addr', 2)
			m.put(obj, 'obX', x, 2)
			m.act(routine, obj, {m68k.UC_M68K_REG_D0: x & 65535})
			assert m.get(obj, 'code') == m.s['Ballhog'], (routine, x, 'premature unload')
			assert m.placement_read(pointer-m.respawn_base) == 128
			# Once both the object and its spawn point are outside, release it.
			m.cam(4096, 0)
			m.act('ObjectsManager')
			m.act(routine, obj, {m68k.UC_M68K_REG_D0: x & 65535})
			assert not m.get(obj, 'code')
			assert m.placement_read(pointer-m.respawn_base) == 0
			checks.append([routine, x, 'placement lifetime and real unload'])

	# Cursor arithmetic must work on both sides of a placement and beyond byte
	# index 255, including multiple entries at one X and backward camera travel.
	rows = [(i*16, 128, 0x21, 0x10) for i in range(768)]
	base = m.fixture(rows)
	for x in (8192, 4096, 256, 0):
		m.cam(x, 0)
		m.act('ObjectsManager')
		for obj in list(m.live().values()):
			pointer = m.get(obj, 'respawn_addr', 2)
			index = pointer-m.respawn_base
			spawn_x = rows[index][0]
			m.put(obj, 'obX', 30000, 2)
			m.act('MarkObjGone2', obj)
			expected = ((spawn_x & 0xFF80) - ((x-128) & 0xFF80)) & 65535
			assert bool(m.get(obj, 'code')) == (expected <= 640), (x, index)
		checks.append(['cursor lookup', x])

	# Dynamic helpers retain their normal lifetime; explicit destruction still
	# consumes the placement rather than resurrecting a killed enemy.
	for routine in ('MarkObjGone', 'MarkObjGone2', 'MarkObjGone3'):
		m.start()
		obj = pool[0]
		m.put(obj, 'code', m.s['Ballhog'], 4)
		m.put(obj, 'obX', 2000, 2)
		m.act(routine, obj, {m68k.UC_M68K_REG_D0: 2000})
		assert not m.get(obj, 'code')
		checks.append([routine, 'dynamic object unload'])
	base = m.fixture([(611, 128, 0x21, 0x10)])
	m.cam(0, 0)
	m.act('ObjectsManager')
	obj = next(iter(m.live().values()))
	pointer = m.get(obj, 'respawn_addr', 2)
	m.act('DeleteObject', obj)
	assert m.placement_read(pointer-m.respawn_base) == 128
	m.act('ObjectsManager')
	assert not m.live()
	checks.append(['destroyed enemy stays consumed'])

	# Exercise every queue length, all eight fixed tiers, both deletion
	# entry points, and the exact inclusive/exclusive SST boundaries.
	for length in range(64):
		m.start()
		obj = pool[1]
		base = obj & 0xFFFF
		size = m.s['object_size']
		queue = m.s['v_spritequeue'] & 0xFFFFFF
		m.put(obj, 'code', m.s['Explosion'], 4)
		pattern = [base-2, base, base+2, base+0x28, base+size-2,
			base+size, base+size+2, base]
		expected = []
		for tier in range(8):
			entries = [pattern[(i+tier) % len(pattern)] for i in range(length)]
			words = [2*length] + entries
			m.cpu.mem_write(queue+tier*0x80,
				b''.join(v.to_bytes(2, 'big') for v in words))
			kept = [v for v in entries if not base <= v < base+size]
			expected.append([2*len(kept)]+kept)
		regs = {m68k.UC_M68K_REG_D4: 0x12345678, m68k.UC_M68K_REG_D7: 0x87654321,
			m68k.UC_M68K_REG_A2: 0xFFFF1234, m68k.UC_M68K_REG_D2: 0xFEDCBA98,
			m68k.UC_M68K_REG_D3: 0x13579BDF, m68k.UC_M68K_REG_A3: 0xFFFF2345,
			m68k.UC_M68K_REG_A4: 0xFFFF3456}
		if length & 1:
			m.act('DeleteQueuedObject2', pool[0],
				{**regs, m68k.UC_M68K_REG_A1: obj | 0xFF000000})
		else:
			m.act('DeleteQueuedObject', obj, regs)
		assert all(m.cpu.reg_read(reg)==value for reg,value in regs.items()), length
		assert bytes(m.cpu.mem_read(obj & 0xFFFFFF,size)) == bytes(size)
		for tier, words in enumerate(expected):
			assert bytes(m.cpu.mem_read(queue+tier*0x80,len(words)*2)) == b''.join(
				v.to_bytes(2,'big') for v in words), (length,tier)
	checks.append(['queued deletion: all 64 lengths, all eight tiers, both entries and preserved registers'])

	# A capsule waiting on animals must still draw, but its terminal
	# deletion must not return into the draw continuation.
	m.start()
	obj, animal = pool[:2]
	queue = m.s['v_spritequeue'] & 0xFFFFFF
	m.write('Camera_X_pos_coarse_back', 0, 2)
	m.put(obj, 'code', m.s['PrisonCapsule'], 4)
	m.put(obj, 'obX', 0x100, 2)
	m.act('PrisonCapsule', obj)
	m.put(obj, 'obRoutine', 10)
	m.put(animal, 'code', m.s['Flicky'], 4)
	m.cpu.mem_write(queue, bytes(0x400))
	m.act('PrisonCapsule', obj)
	assert m.get(obj, 'code') and any(
		m.cpu.mem_read(queue + i * 0x80, 2) != b'\0\0' for i in range(8))
	m.put(animal, 'code', 0, 4)
	m.put('v_endcard', 'code', m.s['GotThrough'], 4)
	m.cpu.mem_write(queue, bytes(0x400))
	m.act('PrisonCapsule', obj)
	assert bytes(m.cpu.mem_read(obj & 0xFFFFFF, m.s['object_size'])) == bytes(m.s['object_size'])
	assert all(m.cpu.mem_read(queue + i * 0x80, 2) == b'\0\0' for i in range(8))
	checks.append(['capsule wait draws; terminal deletion does not enqueue'])

	# The collapsing ledge's nested support call must not cull the SST
	# before its caller finishes the countdown.
	m.start()
	obj = pool[0]
	m.put(obj, 'code', m.s['Obj1A'], 4)
	m.put(obj, 'obX', 0x100, 2)
	m.put(obj, 'obY', 0x400, 2)
	m.act('Obj1A', obj)
	m.put(obj, 'obRoutine', 4)
	m.put(obj, 'ledge_collapse_flag', 1)
	m.put(obj, 'ledge_timedelay', 2)
	m.cpu.mem_write(queue, bytes(0x400))
	m.write('Camera_X_pos_coarse_back', 0x1800, 2)
	m.act('Obj1A', obj)
	assert bytes(m.cpu.mem_read(obj & 0xFFFFFF, m.s['object_size'])) == bytes(m.s['object_size'])
	assert all(m.cpu.mem_read(queue + i * 0x80, 2) == b'\0\0' for i in range(8))
	checks.append(['collapsing ledge cull leaves a completely cleared SST'])

	# A nested state must finish deletion without returning to its dispatcher
	# and queuing the now-cleared object. This is not specific to children.
	for visible in (False, True):
		m.start()
		obj = pool[0]
		m.put(obj, 'code', m.s['PP_Mosqui'], 4)
		m.put(obj, 'obX', 0x100, 2)
		m.put(obj, 'obY', 0x100, 2)
		m.act('PP_Mosqui', obj)
		m.put(obj, 'obRoutine', 8)
		m.put(obj, 'obRender', 0x84 if visible else 4)
		m.cpu.mem_write(queue, bytes(0x400))
		m.act('PP_Mosqui', obj)
		assert bool(m.get(obj, 'code')) == visible
		assert sum(int.from_bytes(m.cpu.mem_read(queue+i*0x80, 2), 'big')
			for i in range(8)) == (2 if visible else 0)
	checks.append(['Mosqui wait: live display and terminal offscreen deletion'])

	# Shattering enters the fragment path from TWO nested calls, whereas an
	# existing fragment enters from one. Both must bypass the intact draw tail.
	for who in ('v_player', 'v_player2'):
		for direction in (-1, 1):
			m.start()
			obj = pool[0]
			m.put(obj, 'code', m.s['Obj3C'], 4)
			m.put(obj, 'obX', 0x200, 2)
			m.put(obj, 'obY', 0x300, 2)
			m.act('Obj3C', obj)
			m.cpu.mem_write(queue, bytes(0x400))
			m.put('v_player2' if who == 'v_player' else 'v_player', 'code', 0, 4)
			for field, value, size in (('obX', 0x200-26*direction, 2),
					('obY', 0x300, 2), ('obVelX', 0x600*direction, 2),
					('obInertia', 0x600*direction, 2), ('obAnim', m.s['AniIDSonAni_Roll'], 1),
					('obStatus', 4, 1), ('obHeight', 14, 1), ('obWidth', 7, 1)):
				m.put(who, field, value, size)
			m.put(obj, 'obRender', 0x84)
			m.act('Obj3C', obj)
			assert m.get(obj, 'obRoutine') == 4
			assert sum(bool(m.get(slot, 'code')) for slot in pool) == 8
			assert sum(int.from_bytes(m.cpu.mem_read(queue+i*0x80, 2), 'big')
				for i in range(8)) == 2, (who, direction, 'duplicate shatter-frame display')
			m.put(obj, 'obRender', 4)
			m.cpu.mem_write(queue, bytes(0x400))
			m.act('Obj3C', obj)
			assert bytes(m.cpu.mem_read(obj & 0xFFFFFF, m.s['object_size'])) == bytes(m.s['object_size'])
			assert all(m.cpu.mem_read(queue+i*0x80, 2) == b'\0\0' for i in range(8))
	checks.append(['wall: both actors/directions draw each fragment once; terminal fragment deletion'])

	# Aquis and Skyhorse share hit and bouncing-debris helpers. Their delete
	# paths are one return frame deeper than direct wing/cling deletion.
	for entry, routine in (('Obj50', 6), ('Obj51', 4), ('Obj50', 8), ('Obj51', 8)):
		for full in (False, True):
			for terminal in (False, True):
				m.start()
				obj = pool[0]
				if full:
					for slot in pool[1:]:
						m.put(slot, 'code', m.s['ObjNull'], 4)
				for field, value, size in (('code', m.s[entry], 4), ('obRoutine', routine, 1),
						('obRender', 0x84, 1), ('obMap', m.s['Map_Obj50'], 4),
						('obPriority', 0x180, 2), ('obX', 0x200, 2), ('obY', 0x300, 2),
						('obColProp', 1 if terminal else 2 if routine == 8 else 0, 1)):
					m.put(obj, field, value, size)
				m.cpu.mem_write(queue, bytes(0x400))
				m.act(entry, obj)
				if terminal:
					assert bytes(m.cpu.mem_read(obj & 0xFFFFFF, m.s['object_size'])) == bytes(m.s['object_size']), (entry, routine, full)
				else:
					assert m.get(obj, 'code') == m.s[entry], (entry, routine, full)
				assert sum(int.from_bytes(m.cpu.mem_read(queue+i*0x80, 2), 'big')
					for i in range(8)) == (0 if terminal else 2), (entry, routine, full, terminal)
	for entry, routine in (('Obj50', 4), ('Obj50', 10), ('Obj51', 10)):
		m.start()
		obj = pool[0]
		m.put(obj, 'code', m.s[entry], 4)
		m.put(obj, 'obRoutine', routine)
		if routine == 10:
			m.put(obj, 'Aquis_clinging', 1)
			m.put(obj, 'objoff_30', 1, 2)
		m.cpu.mem_write(queue, bytes(0x400))
		m.act(entry, obj)
		assert bytes(m.cpu.mem_read(obj & 0xFFFFFF, m.s['object_size'])) == bytes(m.s['object_size'])
		assert all(m.cpu.mem_read(queue+i*0x80, 2) == b'\0\0' for i in range(8))
	checks.append(['Aquis/Skyhorse: hit and expired debris are terminal in empty/full pools; live and direct exits balance'])

	# These owners can reclaim an independently displayed SST in either slot
	# order. Initialization rollbacks and root-driven-only sprites do not need
	# queue scans. Include inner addresses to exercise whole-SST retirement.
	for owner_code, child_code, entry, owner_fields, child_fields in (
			('Bomb', 'Bomb_Fuse', 'Bomb_DeleteFuse', [('Bomb_child', 'child', 2)], [('Bomb_parent', 'root', 2)]),
			('MMZ_MechaBu_Walk', 'MMZ_MechaBu_Blade', 'MMZ_MechaBu_Unload',
				[('MMZ_bu_child', 'child', 2)], [('MMZ_bu_parent', 'root', 2)]),
			('MM_Propeller', 'MM_PropellerBlade', 'MM_Propeller_Unload',
				[('prop_upper', 'child', 2)], [('prop_parent', 'root', 2)]),
			('SMZ_Saws', 'Saw_Handle', 'Saw_Unload', [('saw_handle', 'child', 2)], [('saw_parent', 'root', 2)]),
			('WheelCarrier', 'Springs', 'WheelCarrier.unload',
				[('wheel_child', 'child', 2), ('wheel_type', 'Springs', 4)], []),
			('PlatformGroup_Run', 'PlatformGroup_Run', 'PlatformGroup_Unload',
				[('platgroup_count', 1, 1), ('platgroup_members', 'child', 2)],
				[('platgroup_owner', 'root', 2), ('platgroup_link', 'platgroup_members', 2)])):
		for reverse in (False, True):
			m.start()
			root, child = (pool[0], pool[10]) if reverse else (pool[10], pool[0])
			values = dict(m.s, root=root, child=child)
			m.put(root, 'code', m.s[owner_code], 4)
			m.put(child, 'code', m.s[child_code], 4)
			for obj, fields in ((root, owner_fields), (child, child_fields)):
				for field, value, size in fields:
					m.put(obj, field, values[value] if isinstance(value, str) else value, size)
			for tier in range(8):
				words = [8, m.s['v_player'] & 65535, child & 65535,
					(child+2) & 65535, m.s['v_player2'] & 65535]
				m.cpu.mem_write(queue+tier*0x80, b''.join(v.to_bytes(2, 'big') for v in words))
			m.act(entry, root)
			assert not m.get(child, 'code'), (entry, reverse)
			for tier in range(8):
				words = [4, m.s['v_player'] & 65535, m.s['v_player2'] & 65535]
				assert bytes(m.cpu.mem_read(queue+tier*0x80, 6)) == b''.join(
					v.to_bytes(2, 'big') for v in words), (entry, reverse, tier)
			# Reuse before construction: a live code pointer alone cannot make
			# this SST renderable. No retired queue entry may reach its null map.
			m.put(child, 'code', m.s['Explosion'], 4)
			assert not m.get(child, 'obMap', 4)
			m.put('v_player', 'code', 0, 4)
			m.put('v_player2', 'code', 0, 4)
			m.act('Render_Sprites')
	checks.append(['six independent-owner teardowns retire queued SSTs in both allocation orders'])

	for entry, child_code in (('Hanging_DeleteChild', 'Hanging_Child'), ('MS_BreakSign', 'Signpost')):
		m.start()
		root, child = pool[10], pool[0]
		for obj in pool:
			m.put(obj, 'code', m.s['ObjNull'], 4)
		m.put(child, 'code', m.s[child_code], 4)
		for tier in range(8):
			m.cpu.mem_write(queue+tier*0x80, b'\0\4'+(child & 65535).to_bytes(2, 'big')+
				((child+2) & 65535).to_bytes(2, 'big'))
		m.act(entry, child if entry == 'Hanging_DeleteChild' else root,
			{m68k.UC_M68K_REG_A1: child & 0xFFFFFFFF})
		assert not m.get(child, 'code')
		assert all(m.cpu.mem_read(queue+i*0x80, 2) == b'\0\0' for i in range(8)), entry
	checks.append(['hanging child and smashed Mecha sign retire every queued header'])

	# Mecha's full-pool fallback immediately reuses a formerly displayed spark
	# for a not-yet-initialized sign. A nonzero code check cannot catch this.
	m.start()
	root, child = pool[10], pool[0]
	for obj in pool:
		m.put(obj, 'code', m.s['ObjNull'], 4)
	m.put(root, 'code', m.s['MechaSonic'], 4)
	m.put(root, 'MS_spark', child, 2)
	m.put(child, 'code', m.s['MS_Spark'], 4)
	m.put(child, 'MS_parent', root, 2)
	m.cpu.mem_write(queue, b'\0\2'+(child & 65535).to_bytes(2, 'big'))
	m.act('MS_Reward', root)
	assert m.get(child, 'code') == m.s['Signpost'] and not m.get(child, 'obMap', 4)
	assert m.cpu.mem_read(queue, 2) == b'\0\0'
	checks.append(['Mecha full-pool sign fallback cannot inherit the retired spark display'])

	# One relative loop retains the positions of all six authored S1 groups.
	bases = [(0xE80, 0x358), (0xF80, 0x2C8), (0x1080, 0x258),
			 (0xF80, 0x558), (0x1B80, 0x658), (0x1C80, 0x5C8)]
	offsets = [(-108, 24, 0), (-38, -11, 1), (32, -46, 1),
			   (103, -81, 1), (111, -24, 2), (41, 11, 3),
			   (-29, 46, 3), (-100, 81, 3)]
	placements = [(x, y, sub) for x, y, oid, eras, sub in m.rows('SMZ_1.bin') if oid == 0xA9]
	assert sorted(placements) == sorted((x, y | 0x8000, 0x80) for x, y in bases)
	checks.append(['six authored relative centers, each owning one eight-platform loop'])


	def group_fixture(group):
		x, y = bases[group]
		base = m.fixture([(x, y | 0x8000, 0xA9, 0x80)])
		m.cam(x-384, y)
		m.act('ObjectsManager')
		parent = next(iter(m.live().values()))
		return parent, m.get(parent, 'respawn_addr', 2)


	for group, (x, y) in enumerate(bases):
		parent, pointer = group_fixture(group)
		m.act('SMZ_SpinConvey', parent, {m68k.UC_M68K_REG_D7: 0x12345678})
		assert m.cpu.reg_read(m68k.UC_M68K_REG_D7) == 0x12345678
		members = owners()
		actual = sorted((m.get(a, 'obX', 2), m.get(a, 'obY', 2),
						 m.get(a, 'obSubtype')) for a in members)
		expected = sorted((x+dx, y+dy, sub) for dx, dy, sub in offsets)
		assert len(members) == 8 and actual == expected, (group, actual, expected)
		assert [a for a in members if m.get(a, 'respawn_addr', 2)] == [parent]
		# Let every member initialize and complete more than one whole circuit.
		for tick in range(600):
			for obj in members:
				m.act('PlatformGroup_Run', obj)
			assert len(owners()) == 8
		# A vertical drop and return must not create a second copy or restart
		# any member. Y changes alone never unload a loop.
		before = [(a, m.get(a, 'obX', 4), m.get(a, 'obY', 4)) for a in members]
		for camera_y in (1920, 0, y):
			m.cam(x-384, camera_y)
			m.act('ObjectsManager')
			assert [(a, m.get(a, 'obX', 4), m.get(a, 'obY', 4)) for a in owners()] == before
		# Leave in X, remove every member, and return to spawn exactly one loop.
		m.cam(x+1024, y)
		m.act('ObjectsManager')
		for obj in members:
			if m.get(obj,'code'):m.act('PlatformGroup_Run', obj)
		assert not owners() and m.placement_read(pointer-m.respawn_base) == 0
		m.cam(x-384, y)
		m.act('ObjectsManager')
		parent = next(iter(m.live().values()))
		m.act('SMZ_SpinConvey', parent)
		assert len(owners()) == 8
		checks.append(['S1 group', group, 'positions, circuit, vertical return, X reload'])

	# Moving a placement must translate every member and target by the same
	# amount, retaining the original timing/rounding in both directions.
	route_fields = (('obX', 4), ('obY', 4), ('obVelX', 2), ('obVelY', 2), ('obAnim', 1))
	motion_fields = route_fields + (('spin_accum', 2), ('obFrame', 2), ('obRender', 1), ('obStatus', 1))
	for reverse in (0,1):
		original, pointer = group_fixture(0)
		m.write('f_conveyrev',reverse)
		m.act('SMZ_SpinConvey',original)
		members = owners()
		reference = []
		for tick in range(600):
			for obj in members:m.act('PlatformGroup_Run',obj)
			reference.append([[m.get(obj,f,z) for f,z in motion_fields] for obj in members])
		# The MMZ return run wraps after pose 5. A flat-looking frame on
		# that run still belongs to the spinning phase.
		for member in zip(*reference):
			spin = 0
			for row in member:
				spin = 0 if row[4] else (spin + 1) % 11
				assert row[6] == spin // 2 and row[7] & 3 == 0, (reverse, spin, row, member.index(row))
		for x,y in ((1024,512),(6144,1472),(320,1200)):
			m.fixture([(x,y|0x8000,0xA9,0x80)])
			m.cam(max(0,x-384),y)
			m.act('ObjectsManager')
			parent = next(iter(m.live().values()))
			m.write('f_conveyrev',reverse)
			m.act('SMZ_SpinConvey',parent)
			members = owners()
			assert len(members)==8
			for tick in range(600):
				for obj in members:m.act('PlatformGroup_Run',obj)
				actual = [[m.get(obj,f,z) for f,z in motion_fields] for obj in members]
				for row in actual:
					row[0]=(row[0]-((x-bases[0][0])<<16))&0xFFFFFFFF
					row[1]=(row[1]-((y-bases[0][1])<<16))&0xFFFFFFFF
				assert actual==reference[tick],('translated loop',reverse,x,y,tick)
			checks.append(['relative loop translation',reverse,x,y,600])
		# A mirror reflects the integer pixel and complements the fractional
		# word. Negating just the velocity loses a pixel at sloping corners.
		for flip in (1, 2, 3):
			x, y = bases[0]
			m.fixture([(x, y | 0x8000 | flip << 13, 0xA9, 0x80)])
			m.cam(x-384, y)
			m.act('ObjectsManager')
			parent = next(iter(m.live().values()))
			m.write('f_conveyrev', reverse)
			m.act('SMZ_SpinConvey', parent)
			members = owners()
			assert len(members) == 8 and m.get(parent, 'platgroup_count') == 7
			for tick, frame in enumerate(reference):
				for obj, base in zip(members, frame):
					m.act('PlatformGroup_Run', obj)
					expected = base.copy()
					for axis, origin in enumerate((x, y)):
						if flip & (1 << axis):
							expected[axis] = (origin << 17) + 65535 - base[axis]
							expected[2+axis] = -base[2+axis] & 65535
					expected[-1] |= flip
					expected[-2] |= flip
					actual = [m.get(obj, f, z) for f, z in motion_fields]
					assert actual == expected, ('mirror', reverse, flip, tick, obj, actual, expected)
			checks.append(['mirrored rectangle through all corners', reverse, flip, len(reference)])
		# Individual phases also work when no helper slot is available.
		for phase,(dx,dy,target) in enumerate(offsets):
			m.fixture([(1024,512|0x8000,0xA9,phase)])
			m.cam(640,512)
			m.act('ObjectsManager')
			parent=next(iter(m.live().values()))
			for obj in pool:
				if obj!=parent:m.put(obj,'code',m.s['ObjNull'],4)
			m.write('f_conveyrev',reverse)
			m.act('SMZ_SpinConvey',parent)
			assert owners()==[parent]
			assert (m.get(parent,'obX',2),m.get(parent,'obY',2))==(1024+dx,512+dy)
			m.act('PlatformGroup_Run',parent)
			checks.append(['individual phase in full pool',reverse,phase])
		if args.previous_rom:
			previous=m68k.Manager(args.previous_rom,args.previous_listing)
			# Legacy builds animate S1 mappings. Compare the complete state
			# when both builds use the new shared MMZ animation.
			fields = motion_fields if 'spin_accum' in previous.s else route_fields
			for group,(x,y) in enumerate(bases):
				samples=[]
				for machine in (previous,m):
					state = next(name for name in ('PlatformGroup_Run','SMZ_SpinC_Move','SMZ_SpinConvey') if name in machine.s)
					machine.fixture([(x,y|0x8000,0xA9,0x80+group if state=='SMZ_SpinConvey' else 0x80)])
					machine.cam(x-384,y)
					machine.act('ObjectsManager')
					parent=next(iter(machine.live().values()))
					machine.write('f_conveyrev',reverse)
					machine.act('SMZ_SpinConvey',parent)
					members=[obj for obj in machine.pool() if machine.get(obj,'code')==machine.s[state]]
					trace=[]
					for tick in range(600):
						for obj in members:machine.act(state,obj)
						trace.append([[machine.get(obj,f,z) for f,z in fields] for obj in members])
					samples.append(trace)
				assert samples[0]==samples[1],('reference loop motion changed',reverse,group)
				checks.append(['original loop subpixels, velocities and support phase',reverse,group,600])

	# Fixed spinners use the same MMZ poses under either clock. Loading a
	# synchronized row mid-turn must also recover the correct pose and dwell.
	def spinner(oid, sub, flip, clock=0):
		m.fixture([(1024, 512 | 0x8000 | flip << 13, oid, sub)])
		m.cam(640, 512)
		m.act('ObjectsManager')
		root = next(iter(m.live().values()))
		m.write('v_framecount', clock, 2)
		m.act('SMZ_SpinPlatform' if oid == 0xA3 else 'SMZ_SpinConvey', root)
		for obj in owners():
			assert m.get(obj, 'layout_id') == oid
			assert m.get(obj, 'obMap', 4) == m.s['Map_MMZ_Spin']
			assert m.get(obj, 'obGfx', 2) == m.s['ArtTile_SMZ_Spin']
			assert m.get(obj, 'obHeight', 2) == 0x0610
			assert m.get(obj, 'obRender') & 3 == flip
		return root


	turn = [0] + [pose for pose in (1, 2, 3, 4, 5, 6, 1, 2, 3, 4, 5) for _ in range(2)]
	for sub in (0x80, 0x81, 0x9E):
		period, delay = ((sub >> 4 & 7) + 1) * 64, (sub & 15) * 6
		for start in (0, 1, 12, 21, 23):
			root = spinner(0xA3, sub, 3, delay + start)
			for elapsed in range(start, period + len(turn) + 2):
				if elapsed != start:
					m.write('v_framecount', delay + elapsed, 2)
					m.act('PlatformGroup_Run', root)
				t = elapsed % period
				state = 'SpinPlatform_Turn' if t < len(turn) else 'SpinPlatform_Fixed'
				assert m.get(root, 'platgroup_state', 4) == m.s[state], (sub, start, elapsed)
				assert m.get(root, 'obFrame') == (turn[t] if t < len(turn) else 0)
				assert m.get(root, 'obRender') & 3 == 3
		checks.append(['synchronized MMZ turn, stagger and reload', sub])

	# Land both players, follow the supporting segment, then try to land on
	# every passing pose (including the two visually flat poses) after release.
	for oid, sub, release in ((0xA3, 0x80, 64), (0xA9, 3, 69)):
		for flip in range(4):
			root = spinner(oid, sub, flip, 60)
			actors = (('v_player', 19), ('v_player2', 15))
			for tick in range(61, 87):
				if tick == 61 or tick > release:
					for actor, radius in actors:
						m.put(actor, 'obHeight', radius)
						m.put(actor, 'default_y_radius', radius)
						m.put(actor, 'obX', m.get(root, 'obX', 2), 2)
						m.put(actor, 'obY', m.get(root, 'obY', 2) - radius - 6, 2)
						m.put(actor, 'obStatus', 2)
						m.put(actor, 'obVelY', 0x80, 2)
				m.write('v_framecount', tick, 2)
				m.act('PlatformGroup_Run', root)
				assert m.get(root, 'obStatus') == flip | (24 if tick < release else 0)
				for actor, radius in actors:
					assert m.get(actor, 'obStatus') & 10 == (8 if tick < release else 2)
					if tick < release:
						assert m.get(root, 'obY', 2) - m.get(actor, 'obY', 2) == radius + 6
		checks.append(['both riders, MMZ top, release and pass-through', oid, sub])

	for sub, count, duration in ((0x100, 1, 150), (0x102, 2, 150), (0x101, 5, 447)):
		reference = []
		for flip in range(4):
			root = spinner(0xA9, sub, flip)
			members = owners()
			assert len(members) == count
			for tick in range(duration):
				frame = []
				for obj in members:
					if tick:
						m.act('PlatformGroup_Run', obj)
					dx, dy = m.get(obj, 'obX', 2) - 1024, m.get(obj, 'obY', 2) - 512
					pose = m.get(obj, 'obFrame')
					if count <= 2:
						assert pose == (turn[tick-120] if 120 <= tick < 120 + len(turn) else 0)
					frame.append((-dx if flip & 1 else dx, -dy if flip & 2 else dy, pose))
				if flip:
					assert frame == reference[tick], ('mirrored MMZ group', sub, flip, tick)
				else:
					reference.append(frame)
		checks.append(['MMZ placement in SMZ, all mirrors', sub, count, duration])

	# Place the parent first, halfway through and last in a nearly full pool.
	# Zero through six free helper slots must produce no partial group. Making
	# the seventh available must recover without clearing/reloading the parent.
	for parent_index in (0, len(pool)//2, len(pool)-1):
		for free_count in range(7):
			original, pointer = group_fixture(3)
			parent = pool[parent_index]
			data = bytes(m.cpu.mem_read(original & 0xFFFFFF, m.s['object_size']))
			for a in pool:
				# DeleteObject clears a free SST, including its ownership.
				m.cpu.mem_write(a & 0xFFFFFF, bytes(m.s['object_size']))
				m.put(a, 'code', m.s['ObjNull'], 4)
			m.cpu.mem_write(parent & 0xFFFFFF, data)
			helpers = [a for a in pool if a != parent][:7]
			for a in helpers[:free_count]:
				m.put(a, 'code', 0, 4)
			m.act('SMZ_SpinConvey', parent)
			assert owners() == [parent] and m.get(parent, 'obSubtype') == 0x80
			assert m.get(parent, 'obRoutine') == 0
			assert m.placement_read(pointer-m.respawn_base) == 128
			assert sum(not m.get(a, 'code') for a in pool) == free_count
			for a in helpers:
				m.put(a, 'code', 0, 4)
			m.act('SMZ_SpinConvey', parent)
			assert len(owners()) == 8
			assert sum(bool(m.get(a, 'respawn_addr', 2)) for a in owners()) == 1, (parent_index, free_count)
			checks.append(['atomic group retry', parent_index, free_count])

	# A waiting group still releases its placement when the camera leaves.
	parent, pointer = group_fixture(3)
	for obj in pool[1:]:
		m.put(obj, 'code', m.s['ObjNull'], 4)
	m.act('SMZ_SpinConvey', parent)
	m.cam(6000, 1368)
	m.act('ObjectsManager')
	m.act('SMZ_SpinConvey', parent)
	assert not owners() and m.placement_read(pointer-m.respawn_base) == 0
	checks.append(['pending group unloads without leaking helpers'])

if args.core:
	if args.game_zone is None:
		# Keep Unicorn and Genesis Plus GX in separate processes: their
		# native 68000 libraries cannot safely share this Python process.
		import subprocess
		for zone in (0, 8):
			result = subprocess.check_output([
				sys.executable, str(Path(__file__).resolve()),
				'--rom', str(args.rom), '--listing', str(args.listing),
				'--core', str(args.core), '--game-zone', str(zone)] + (
				['--system-directory', str(args.system_directory)] if args.system_directory else []), text=True)
			checks.extend(json.loads(result)['checks'])
	else:
		import tempfile
		from genesis_test_core import Genesis
		from check_object_course import boot_level, objects

		with tempfile.TemporaryDirectory(prefix='object-lifetimes-') as directory:
			for zone in ((args.game_zone,) if args.game_zone is not None else (0, 8)):
				g = Genesis(args.core, args.rom, args.listing, Path(directory), system_directory=args.system_directory)
				boot_level(g, zone=zone, act=0)
				g.write('Debug_mode_flag', 1)
				g.buttons = {0}
				g.run(1)
				g.buttons = set()
				g.run(2)
				assert g.read('Debug_placement_mode', 2)

				def travel(x, y):
					# Debug only moves the actor/camera; no placements, flags,
					# dynamic slots or object routines are replaced here.
					g.put('v_player', 'obX', x, 2)
					g.put('v_player', 'obY', y, 2)
					g.run(240)
					assert not g.read('v_errortype')
					assert g.read('v_gamemode', 2) == g.s['Level']

				if zone == 0:
					# GHZ1 retired its temporary Ballhogs. Follow the three
					# monitors and spring now occupying its opening stretch.
					g.run(120)
					travel(600, 1360)
					table = g.placement_handle(0)
					expected = {(table+i, oid) for i, oid in enumerate((0x12, 0x12, 0x12, 0x14))}
					for x in (600, 2000, 600):
						travel(x, 1360)
						if x == 600:
							present = {(g.get(a, 'respawn_addr', 2), g.get(a, 'layout_id')) for a in objects(g)}
							assert expected <= present, ('GHZ missing placement', expected-present)
					checks.append(['in-game GHZ wait, approach and horizontal return'])
				else:
					def loop_members():
						return [a for a in objects(g, 0xA9)
								if g.get(a, 'platgroup_x', 2) == 0xF80 and g.get(a, 'platgroup_y', 2) == 0x558]

					travel(3200, 1356)
					g.buttons = {7}
					g.run(158)
					g.buttons = set()
					g.run(2)
					members = loop_members()
					assert len(members) == 8
					identity = [(a, g.get(a, 'respawn_addr', 2)) for a in members]
					for y in (1900, 1356):
						travel(4017, y)
						assert [(a, g.get(a, 'respawn_addr', 2)) for a in loop_members()] == identity
					travel(5500, 1356)
					assert not loop_members()
					travel(4017, 1356)
					assert len(loop_members()) == 8
					assert sum(bool(g.get(a, 'respawn_addr', 2)) for a in loop_members()) == 1
					checks.append(['in-game SBZ whole loop, vertical return and horizontal reload'])
				g.close()

report = {'passed': len(checks), 'checks': checks}
if args.output:
	args.output.write_text(json.dumps(report, indent=2)+'\n')
print(json.dumps(report))
