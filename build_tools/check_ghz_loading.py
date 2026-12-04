#!/usr/bin/env python3
"""Probe the intermittent GHZ address error with both actors and real rewards.

Boot/monitor selection and transient ring objects are fixtures. Debug placement,
GHZ1 monitor collisions, rewards, companion AI and subsequent movement execute
normally. Acts 2/3 stage the monitor break because their starting terrain does
not support the same controller pickup route. Passing does not disprove a race.
"""
import argparse
from collections import deque
import ctypes as C
import json
from pathlib import Path
import random
import struct

from genesis_test_core import Genesis
from check_object_course import boot_level
from check_companion_followup import spawn


def check_queued_reuse(g, pool):
	"""Run a previously displayed fuse's teardown/reuse through the real VDP core.

	RAM code orders real ROM calls in one update. The allocator must reclaim the
	first free SST, then rendering must ignore its retired pointer even though the
	new object has a nonzero code pointer and still has no mappings.
	"""
	state = g.save()
	try:
		child, root = [slot for slot in pool if not g.get(slot, 'code')][:2]
		g.put(root, 'code', g.s['Bomb'])
		g.put(root, 'Bomb_child', child, 2)
		g.put(child, 'code', g.s['Bomb_Fuse'])
		g.put(child, 'Bomb_parent', root, 2)
		g.put(child, 'obPriority', 0x200, 2)
		for tier in range(8):
			g.write(g.s['v_spritequeue']+tier*0x80, 0, 2)
		g.write('Level_started_flag', 0)
		assert g.s['code'] == 0
		script = bytearray.fromhex('46FC2700')  # mask interrupts for this isolated update
		def call(name):
			script.extend(bytes.fromhex('4EB9')+struct.pack('>I', g.s[name]))
		script.extend(bytes.fromhex('41F9')+struct.pack('>I', child | 0xFF0000))
		call('DisplaySprite')
		script.extend(bytes.fromhex('41F9')+struct.pack('>I', root | 0xFF0000))
		call('Bomb_DeleteFuse')
		call('FindFreeObj')
		script.extend(bytes.fromhex('22BC')+struct.pack('>I', g.s['Explosion']))
		call('Render_Sprites')
		script.extend(bytes.fromhex('13FC00A500FF00F060FE'))  # completion marker, then loop
		g.write(0xFF0000, int.from_bytes(script, 'big'), len(script))
		g.write(0xFF00F0, 0)
		g.core.m68k_set_reg.argtypes = [C.c_uint, C.c_uint]
		g.core.m68k_set_reg(16, 0xFF0000)
		g.run(3)
		assert g.read(0xFF00F0) == 0xA5, 'renderer did not finish queued-slot reuse'
		assert g.get(child, 'code') == g.s['Explosion'] and not g.get(child, 'obMap', 4)
		assert g.read(g.s['v_spritequeue']+0x200, 2) == 0
	finally:
		g.restore(state)


def main():
	p = argparse.ArgumentParser(description=__doc__)
	for name in ('rom', 'listing', 'core', 'output'):
		p.add_argument('--'+name, type=Path, required=True)
	p.add_argument('--system-directory', type=Path)
	p.add_argument('--pal', action='store_true')
	p.add_argument('--act', type=int, choices=(1, 2, 3), default=1)
	p.add_argument('--trials', type=int, default=12)
	p.add_argument('--frames', type=int, default=1500)
	a = p.parse_args()
	if a.trials < 1 or a.frames < 1:
		p.error('--trials and --frames must be positive')
	g = Genesis(a.core, a.rom, a.listing, a.output, a.pal,
		core_options={b'genesis_plus_gx_addr_error': b'enabled'},
		system_directory=a.system_directory)
	if 'Genesis Plus GX' not in g.emulator:
		g.close()
		p.error('this exception probe requires Genesis Plus GX CPU exports')
	pool = range(g.s['v_lvlobjspace'] & 65535, g.s['v_lvlobjend'] & 65535, g.s['object_size'])
	recent = deque(maxlen=120)
	rows = []
	scenario = {}

	def step(n=1):
		for _ in range(n):
			g.run()
			recent.append(dict(frame=g.frame, buttons=sorted(g.buttons), actors={
				who: {f: g.get(who, f, size) for f, size in (
					('obX', 2), ('obY', 2), ('obVelX', 2), ('obVelY', 2),
					('obRoutine', 1), ('obStatus', 1), ('obStatusSecondary', 1))}
				for who in ('v_player', 'v_player2')}))

	def spindash():
		g.buttons = {5}
		step(3)
		for _ in range(4):
			g.buttons = {5, 8}
			step(2)
			g.buttons = {5}
			step(3)
		g.buttons = {7}

	def reward(order):
		x, y = g.get('v_player', 'obX', 2), g.get('v_player', 'obY', 2)
		if a.act != 1:
			for kind in order:
				obj = spawn(g, 'Monitor', x, y-64, kind)
				step()
				g.put(obj, 'code', g.s['Monitor_Break'])
				g.put(obj, 'obRoutine', 4)
				g.put(obj, 'obParent', g.s['v_player'] & 65535, 2)
				step(40)
			return
		g.buttons = {0}
		for _ in range(12):
			step()
			if g.read('Debug_placement_type') == g.s['DebugType_Placement']:
				break
		g.buttons = set()
		step(4)
		assert g.read('Debug_placement_type') == g.s['DebugType_Placement']
		rom = g.rom.raw
		base = g.s['DebugList']
		base += struct.unpack_from('>h', rom, base+(a.act-1)*2)[0]
		for column, kind in enumerate(order, 1):
			for index in range(struct.unpack_from('>H', rom, base)[0]):
				entry = base+2+index*g.s['DebugEntry_size']
				if (struct.unpack_from('>I', rom, entry)[0] == g.s['Monitor'] and
					struct.unpack_from('>H', rom, entry+8)[0] == kind):
					break
			else:
				raise AssertionError(('monitor missing from Debug list', kind))
			g.write('Debug_object', index)
			g.put('v_player', 'obX', x+48*column, 2)
			g.put('v_player', 'obY', y, 2)
			step(4)
			g.buttons = {8}
			step(4)
			g.buttons = set()
			step(4)
		g.put('v_player', 'obX', x, 2)
		g.put('v_player', 'obY', y, 2)
		g.buttons = {0}
		for _ in range(12):
			step()
			if not g.read('Debug_placement_mode', 2):
				break
		g.buttons = set()
		step(15)
		assert not g.read('Debug_placement_mode', 2)
		spindash()
		for _ in range(300):
			step()
			if g.get('v_player', 'obStatusSecondary') & 6 == 6:
				break
		else:
			raise AssertionError(('fixture monitors were not collected', order, list(recent)[-1]))
		g.buttons = set()
		step(8)

	try:
		boot_level(g, zone=0, act=a.act-1, player=0)
		check_queued_reuse(g, pool)
		print('Displayed fuse teardown, immediate SST reuse and real renderer: passed', flush=True)
		g.write('Debug_mode_flag', 1)
		baseline = g.save()  # before either reward: vary their actual execution phase
		for trial in range(a.trials):
			g.restore(baseline)
			recent.clear()
			rng = random.Random(trial)
			scenario = dict(act=a.act, trial=trial, idle=trial*7,
				pickup='debug-collision' if a.act == 1 else 'staged-break',
				order=[7, 6] if trial % 2 == 0 else [6, 7])
			(a.output/'scenario.json').write_text(json.dumps(scenario, indent=2)+'\n')
			step(scenario['idle'])
			free = sum(not g.get(slot, 'code') for slot in pool)
			pressure = (0, min(32, free-3), max(0, free-3))[trial % 3]
			x, y = g.get('v_player', 'obX', 2), g.get('v_player', 'obY', 2)
			for _ in range(pressure):
				spawn(g, 'Ring', x+96, max(16, y-128))
			scenario['extra_rings'] = pressure
			(a.output/'scenario.json').write_text(json.dumps(scenario, indent=2)+'\n')
			reward(scenario['order'])
			assert all(g.get(who, 'obStatusSecondary') & 6 == 6 for who in ('v_player', 'v_player2'))
			peak, stuck, last = 0, 0, g.get('v_player', 'obX', 2)
			spindash()
			for tick in range(a.frames):
				g.buttons = {7}
				if trial and tick % (35+trial*9) < (2 if trial % 2 else 15):
					g.buttons.add(8)
				if trial >= 6 and rng.randrange(20) == 0:
					g.buttons = {8}
				step()
				x = g.get('v_player', 'obX', 2)
				peak = max(peak, abs((g.get('v_player', 'obVelX', 2)+32768) % 65536-32768))
				stuck = stuck+1 if x == last else 0
				last = x
				if (g.read('v_gamemode', 2) != g.s['Level'] or
					g.get('v_player', 'obRoutine') >= 6 or not g.read('f_timecount')):
					break
				if stuck > 35:
					spindash()
					stuck = 0
			row = dict(**scenario, ticks=tick+1, x=x, peak_velocity=peak,
				routine=g.get('v_player', 'obRoutine'), mode=g.read('v_gamemode', 2))
			rows.append(row)
			print(row, flush=True)
	except BaseException:
		(a.output/'recent.json').write_text(json.dumps(dict(scenario=scenario,
			recent=list(recent)), indent=2)+'\n')
		raise
	finally:
		(a.output/'report.json').write_text(json.dumps(rows, indent=2)+'\n')
		g.close()


if __name__ == '__main__':
	main()
