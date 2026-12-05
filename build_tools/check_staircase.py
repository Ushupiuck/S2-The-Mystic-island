#!/usr/bin/env python3
"""Exercise the promoted SLZ/CPZ/DEZ staircase; --core adds live GHZ4 scenes.

Run native and libretro modes in separate processes. Live scenes retain terrain
and player physics, with explicit camera/placement setup for the contact tests.
"""
import argparse
import json
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[1]


def native(a):
	import native_test_core as c
	n = c.Manager(a.rom, a.listing)
	pool = list(n.pool())
	queue = n.s['v_spritequeue'] & 0xFFFFFF
	checks = []

	def setup(mode, flips=0):
		n.start()
		root = pool[0]
		for field, value, size in (('code', n.s['Obj78'], 4), ('obX', 0x100, 2),
				('obY', 0x300, 2), ('obSubtype', 0xA500 | mode, 2),
				('obStatus', flips, 1), ('obRender', flips, 1)):
			n.put(root, field, value, size)
		n.act('Obj78', root)
		members = sorted((obj for obj in pool if n.get(obj, 'code') == n.s['Obj78']),
			key=lambda obj: n.get(obj, 'obX', 2))
		assert len(members) == 4
		for obj in members[1:]:
			n.act('Obj78', obj)
		return root, members

	def step(members):
		n.cpu.mem_write(queue, bytes(0x400))
		for obj in members:
			n.act('Obj78', obj)

	def positions(members, progress, flips):
		for i, obj in enumerate(members):
			slot = 3-i if flips & 1 else i
			assert n.get(obj, 'obX', 2) == 0x100+i*32
			assert n.get(obj, 'obY', 2) == 0x300+progress*(4-slot)//4, (i, progress, flips)
			assert n.get(obj, 'obMap', 4) == n.s['Map_Staircase']

	for mode in (1, 3, 5, 7):
		for flips in range(4):
			root, members = setup(mode, flips)
			for update in range(1, 161):
				positions(members, min(update, 128)*(-1 if mode & 4 else 1), flips)
				assert n.get(root, 'obSubtype') == 0xA500 | mode
				step(members)
			checks.append(['automatic, exact fractional steps and endpoints', mode, flips])

	for mode in (0, 2, 4, 6):
		for flips in range(4):
			root, members = setup(mode, flips)
			positions(members, 0, flips)
			n.put(root, 'stair_touch_flags', n.s['touch_bottom_mask' if mode & 2 else 'touch_top_mask'])
			step(members)
			delay = 60 if mode & 2 else 30
			assert n.get(root, 'stair_wait_time', 2) == delay
			for update in range(delay):
				assert n.get(root, 'obSubtype') == 0xA500 | mode
				step(members)
			assert n.get(root, 'obSubtype') == 0xA500 | (mode+1)
			for update in range(1, 130):
				step(members)
				positions(members, min(update, 128)*(-1 if mode & 4 else 1), flips)
			checks.append(['top/bottom trigger, exact delay and complete travel', mode, flips])

	for who, player in (('v_player', 1), ('v_player2', 2)):
		for below in (False, True):
			for index in range(4):
				root, members = setup(2 if below else 0)
				obj = members[index]
				# The full-solid broad phase ends four pixels above the underside.
				# Start inside that interval; live scenes approach through player motion.
				for field, value, size in (('code', n.object_codes[player], 4),
						('obX', n.get(obj, 'obX', 2), 2),
						('obY', 0x300+(30 if below else -34), 2),
						('obStatus', 2, 1), ('obVelY', -0x100 if below else 0x100, 2)):
					n.put(who, field, value, size)
				n.put(obj, 'obRender', 0x84)
				n.act('Obj78', obj)
				flag = n.s[f'p{player}_touch_'+('bottom' if below else 'top')]
				assert n.get(root, 'stair_touch_flags') & flag, (who, below, index)
				checks.append(['actual SolidObject contact', who, below, index])
	return checks


def game(a):
	from genesis_test_core import Genesis
	from check_object_course import boot_level
	from check_companion_followup import isolate, place, spawn
	g = Genesis(a.core, a.rom, a.listing, a.output, a.pal, system_directory=a.system_directory)
	checks = []
	pool = range(g.s['v_lvlobjspace'] & 65535, g.s['v_lvlobjend'] & 65535, g.s['object_size'])

	def step(count=1):
		for _ in range(count):
			previous = g.read('Timer_frames', 2)
			for wait in range(8):
				g.run()
				elapsed = (g.read('Timer_frames', 2)-previous) & 65535
				if elapsed:
					break
			assert elapsed == 1, ('level clock', elapsed)

	def stairs():
		return sorted((obj for obj in pool if g.get(obj, 'code') == g.s['Obj78']),
			key=lambda obj: g.get(obj, 'obX', 2))

	try:
		boot_level(g, zone=0, act=3, player=0)
		g.run(60)
		art = (ROOT/'art/uncompressed/Staircase.unc').read_bytes()
		base_tile = g.s['ArtTile_Staircase']*32
		assert bytes(g.vram[(base_tile+i) ^ 1] for i in range(len(art))) == art
		base = g.save()

		def scene(mode):
			g.restore(base)
			isolate(g)
			size = g.placement_capacity()
			g.placement_write(0, int.from_bytes(b'\x80'*size, 'big'), size)
			g.buttons2 = {4}
			g.write('Tails_CPU_routine', 6, 2)
			g.write('Tails_CPU_idle_timer', 600, 2)
			view = 0x300-(160 if mode & 4 else 64)
			for name in ('Camera_Y_pos', 'Camera_Y_pos_copy', 'Camera_Min_Y_pos', 'Camera_Max_Y_pos'):
				g.write(name, view, 2)
			for name in ('Camera_X_pos', 'Camera_X_pos_copy', 'Camera_Min_X_pos', 'Camera_Max_X_pos'):
				g.write(name, 0x3A0, 2)
			g.write('Camera_X_pos_coarse_back', 0x300, 2)
			for who in ('v_player', 'v_player2'):
				place(g, who, 0x3D0, 0x2E0)
				g.put(who, 'obControl', 0x81)

		for mode in range(8):
			for flips in range(4):
				for who in (('v_player',) if mode & 1 else ('v_player', 'v_player2')):
					scene(mode)
					root = spawn(g, 'Obj78', 0x400, 0x300, 0xA500 | mode)
					g.put(root, 'obStatus', flips)
					g.put(root, 'obRender', flips)
					step(2)
					members = stairs()
					assert len(members) == 4
					if not mode & 1:
						below = bool(mode & 2)
						height = g.get(who, 'default_y_radius')
						place(g, who, 0x440, 0x300+(16+height+4 if below else -16-height-4))
						g.put(who, 'obVelY', -0x400 if below else 0x100, 2)
						g.put(who, 'obRender', 0x84)
						for wait in range(16):
							step()
							if g.get(root, 'stair_wait_time', 2):
								break
						assert g.get(root, 'stair_wait_time', 2), (mode, flips, who, 'no contact trigger')
						if below:
							place(g, who, 0x3D0, 0x2E0)
							g.put(who, 'obControl', 0x81)
					step(195)
					members = stairs()
					assert len(members) == 4
					for i, obj in enumerate(members):
						slot = 3-i if flips & 1 else i
						expected = 0x300+(4-slot)*32*(-1 if mode & 4 else 1)
						assert g.get(obj, 'obY', 2) == expected, (mode, flips, who, i, expected, g.get(obj, 'obY', 2))
						render = int(bool(flips & 1) ^ bool(mode & 4) ^ bool(flips & 2)) | (flips & 2)
						assert g.get(obj, 'obRender') & 3 == render
					g.video.save(a.output/f'mode-{mode}-flips-{flips}-{who}.png')
					checks.append(['live contacts, endpoints, resident art and flips', mode, flips, who])

		# Real Debug selection/placement uses the current Debug entry layout.
		scene(0)
		g.put('v_player2', 'code', 0)
		g.write('Debug_mode_flag', 1)
		g.buttons = {0}; step(2); g.buttons = set(); step(2)
		assert g.read('Debug_placement_type') == g.s['DebugType_Placement']
		start = g.s['Debug_GHZ4']
		rom = a.rom.read_bytes()
		count = struct.unpack_from('>H', rom, start)[0]
		size = g.s['DebugEntry_size']
		entries = list(struct.iter_unpack('>IIHBBH', rom[start+2:start+2+count*size]))
		index = next(i for i, row in enumerate(entries) if row[0] == g.s['Obj78'] and row[2] == 0)
		g.write('Debug_object', (index-1) % count)
		g.buttons = {1}; step(2); g.buttons = set(); step(2)
		assert g.read('Debug_object') == index
		g.put('v_player', 'obX', 0x400, 2); g.put('v_player', 'obY', 0x300, 2)
		g.buttons = {8}; step(2); g.buttons = set(); step(4)
		assert len(stairs()) == 4
		g.video.save(a.output/'debug-placement.png')
		g.write('Camera_X_pos_coarse_back', 0x1800, 2)
		g.write('Camera_X_pos', 0x1800, 2)
		g.write('Camera_Min_X_pos', 0x1800, 2); g.write('Camera_Max_X_pos', 0x1800, 2)
		step(4)
		assert not stairs(), 'departed staircase leaked helpers'
		checks.append(['real Debug placement and complete departure cleanup'])
		return checks
	finally:
		g.close()


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	p.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	p.add_argument('--core', type=Path)
	p.add_argument('--system-directory', type=Path)
	p.add_argument('--pal', action='store_true')
	p.add_argument('--output', type=Path, required=True)
	a = p.parse_args()
	a.output.mkdir(parents=True, exist_ok=True)
	checks = game(a) if a.core else native(a)
	report = dict(passed=len(checks), mode='game' if a.core else 'native', checks=checks)
	(a.output/'report.json').write_text(json.dumps(report, indent=2)+'\n')
	print(json.dumps(report))


if __name__ == '__main__':
	main()
