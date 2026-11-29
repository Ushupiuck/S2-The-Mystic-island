#!/usr/bin/env python3
"""Check SMZ1's final smoke cycle, route trigger and signpost bank handoff."""
import argparse
from itertools import product
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def native_checks(args):
	from native_test_core import Native
	n = Native(args.rom, args.listing)
	n.start()
	s = n.s
	n.write('Current_ZoneAndAct', 0x800, 2)
	n.write('VDP_Command_Buffer_Slot', s['VDP_Command_Buffer'] & 65535, 2)
	counts = dict(boundaries=0, phases=0, queue_retry=0)

	def seed(x=0x1E08, y=0x34C, phase1=1, phase2=1, timer1=179, timer2=119):
		n.put('v_player', 'obX', x, 2)
		n.put('v_player', 'obY', y, 2)
		n.write('Signpost_ArtActive', 0)
		n.write('Anim_Counters', timer1<<24 | phase1<<16 | timer2<<8 | phase2, 4)
		n.write('SMZ_SmokeStop1', 0, 2)
		n.cpu.mem_write((s['Anim_Counters']+6)&0xFFFFFF, bytes([0xA5])*10)
		n.uploads.clear()

	for x, y, requested in ((0x1E07, 0x34C, False), (0x1E07, 0, False),
			(0x1E08, 0x34D, False), (0x2200, 0x500, False),
			(0x1E08, 0x34C, True), (0x1E08, 0, True),
			(0x2200, 0x100, True), (0x2200, 0xFFFF, True)):
		seed(x, y)
		n.act('Animate_Tiles')
		assert bool(n.read('SMZ_SmokeStop1', 2)) == requested, (x, y, requested)
		counts['boundaries'] += 1

	blank = s['Art_SMZSmoke']+0x54*32
	banks = (s['ArtTile_SMZ_Smoke1']*32, s['ArtTile_SMZ_Smoke2']*32)
	for phase1, phase2, timer1, timer2 in product(range(9), range(9), (0, 7), (0, 7)):
		seed(phase1=phase1, phase2=phase2, timer1=timer1, timer2=timer2)
		for tick in range(64):
			n.act('Animate_Tiles')
			if n.read('SMZ_SmokeStop1', 2) == 0xFFFF:
				break
		else:
			raise AssertionError(('did not retire', phase1, phase2, timer1, timer2))
		for phase, bank in zip((phase1, phase2), banks):
			uploads = [(src, size) for src, dst, size in n.uploads if dst&65535 == bank]
			entries = list(range(max(1, phase), 8))+[0]
			expected = [(s['Art_SMZSmoke']+(entry-1)*384, 192) if entry else
				(blank, 192) for entry in entries]
			assert uploads == expected, (phase1, phase2, bank, uploads, expected)
		uploads = list(n.uploads)
		counters = n.read('Anim_Counters', 4)
		# Backtracking cannot resume the retired scripts.
		n.put('v_player', 'obX', 0x100, 2)
		n.put('v_player', 'obY', 0x600, 2)
		for _ in range(200):
			n.act('Animate_Tiles')
		assert n.uploads == uploads and n.read('Anim_Counters', 4) == counters
		assert bytes(n.cpu.mem_read((s['Anim_Counters']+6)&0xFFFFFF, 10)) == bytes([0xA5])*10
		counts['phases'] += 1

	for slots in (0, 1):
		seed(phase1=8, phase2=8, timer1=0, timer2=0)
		n.act('SMZ_RequestSmokeStop')
		before = n.read('Anim_Counters', 4)
		n.write('VDP_Command_Buffer_Slot', (s['VDP_Command_Buffer_Slot']-slots*s['DMAEntry.len'])&65535, 2)
		n.act('Animate_Tiles')
		assert not n.uploads and n.read('Anim_Counters', 4) == before
		assert n.read('SMZ_SmokeStop1', 2) == 0x101
		n.write('VDP_Command_Buffer_Slot', s['VDP_Command_Buffer']&65535, 2)
		n.act('Animate_Tiles')
		assert n.read('SMZ_SmokeStop1', 2) == 0x8080
		n.act('Animate_Tiles')
		assert n.read('SMZ_SmokeStop1', 2) == 0xFFFF
		assert len(n.uploads) == 2 and all(src == blank for src, _, _ in n.uploads)
		counts['queue_retry'] += 1
	return counts


def game_checks(args):
	from genesis_test_core import Genesis
	from check_object_course import boot_level
	from check_companion_followup import isolate, place, spawn
	from check_rising_crushers import seek
	from object_layout import decode
	g = Genesis(args.core, args.rom, args.listing, args.output, args.pal,
		system_directory=args.system_directory)
	boot_level(g, zone=8, player=0)
	base, s = g.save(), g.s
	raw = (ROOT/'art/uncompressed/SMZ Smoke.bin').read_bytes()
	art = [raw[i:i+384] for i in range(0, len(raw), 384)]
	assert art[-1] == bytes(384)

	def tiles(first, count):
		return bytes(g.vram[(first*32+i)^1] for i in range(count*32))

	def smoke():
		return [tiles(s[bank], 12) for bank in ('ArtTile_SMZ_Smoke1', 'ArtTile_SMZ_Smoke2')]

	# X alone on the lower path must leave both smoke vents looping.
	isolate(g)
	for who in ('v_player', 'v_player2'):
		place(g, who, 0x1E80, 0x500)
		g.put(who, 'obControl', 0x81)
	g.write('Camera_X_pos', 0x1DE0, 2)
	g.write('Camera_Y_pos', 0x480, 2)
	seen = [set(), set()]
	for _ in range(260):
		g.run()
		assert not g.read('SMZ_SmokeStop1', 2) and not g.read('v_errortype')
		for i, data in enumerate(smoke()):
			assert data in art
			seen[i].add(art.index(data))
	assert all(len(frames) > 1 for frames in seen)
	g.video.save(args.output/'lower-route.png')

	# The screenshot's upper route latches the final cycle, then stays blank.
	place(g, 'v_player', 0x1E08, 0x34C)
	g.put('v_player', 'obControl', 0x81)
	g.write('Camera_X_pos', 0x1D68, 2)
	g.write('Camera_Y_pos', 0x2EC, 2)
	g.write('Screen_redraw_flag', 1)
	for _ in range(68):
		g.run()
		assert all(frame in art for frame in smoke())
		assert not g.read('Signpost_ArtActive') and not g.read('v_errortype')
		if g.read('SMZ_SmokeStop1', 2) == 0xFFFF:
			break
	else:
		raise AssertionError('Upper route did not retire the smoke')
	g.run(2)
	assert smoke() == [bytes(384)]*2
	g.video.save(args.output/'upper-route-blank.png')
	g.run(200)
	assert smoke() == [bytes(384)]*2

	# Visit the actual authored post after retirement, through its normal loader.
	sx, sy, _, _, _ = next(row for row in decode((ROOT/'level/objects/SMZ_1.bin').read_bytes()) if row[2] == 0x7E)
	seek(g, sx-120, (sy&0xFFF)-32)
	g.run(16)
	assert g.read('Signpost_ArtActive') and g.read('SMZ_SmokeStop1', 2) == 0xFFFF
	overlay = tiles(s['ArtTile_Signpost'], 26)
	g.run(100)
	assert tiles(s['ArtTile_Signpost'], 26) == overlay
	g.video.save(args.output/'authored-signpost.png')

	# A visible early sign cannot bypass the route condition, even after X.
	g.restore(base)
	isolate(g)
	for who in ('v_player', 'v_player2'):
		g.put(who, 'obControl', 0x81)
	for axis in ('X', 'Y'):
		for bound in ('Min', 'Max'):
			g.write(f'Camera_{bound}_{axis}_pos', g.read(f'Camera_{axis}_pos', 2), 2)
	spawn(g, 'Signpost', g.read('Camera_X_pos', 2)+240, g.read('Camera_Y_pos', 2)+128, 4)
	g.run(70)
	assert not g.read('SMZ_SmokeStop1', 2) and not g.read('Signpost_ArtActive')
	g.put('v_player', 'obX', 0x1E08, 2)
	g.put('v_player', 'obY', 0x34D, 2)
	g.run(70)
	assert not g.read('SMZ_SmokeStop1', 2) and not g.read('Signpost_ArtActive')
	g.put('v_player', 'obY', 0x34C, 2)
	blank_seen = False
	for _ in range(80):
		g.run()
		assert not g.read('v_errortype')
		if g.read('Signpost_ArtActive'):
			assert blank_seen and g.read('SMZ_SmokeStop1', 2) == 0xFFFF
			break
		blank_seen |= smoke() == [bytes(384)]*2 and g.read('SMZ_SmokeStop1', 2) == 0xFFFF
	else:
		raise AssertionError('Early signpost did not claim the retired bank')
	g.close()
	return ['lower route loops', 'upper route finishes on blank', 'authored sign remains intact', 'early sign respects X/Y and waits for both blank uploads']


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	p.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	p.add_argument('--output', type=Path, required=True)
	p.add_argument('--core', type=Path)
	p.add_argument('--system-directory', type=Path)
	p.add_argument('--pal', action='store_true')
	args = p.parse_args()
	args.output.mkdir(parents=True, exist_ok=True)
	report = dict(native=native_checks(args))
	if args.core:
		report['game'] = game_checks(args)
	(args.output/'checks.json').write_text(json.dumps(report, indent=2)+'\n')
	print(json.dumps(report, indent=2), flush=True)


if __name__ == '__main__':
	main()
