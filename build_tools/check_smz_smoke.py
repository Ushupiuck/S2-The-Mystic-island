#!/usr/bin/env python3
"""Check continuously looping SMZ1 smoke and its independence from signposts."""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def native_checks(args):
	from native_test_core import Native
	n = Native(args.rom, args.listing)
	n.start()
	s = n.s
	banks = (s['ArtTile_SMZ_Smoke1']*32, s['ArtTile_SMZ_Smoke2']*32)
	art = s['Art_SMZSmoke']
	assert s['ArtTile_SMZ_Smoke1'] == (ROOT/'art/kosinski/level/8x8 - SMZ1.unc').stat().st_size//32 == 0x283
	assert s['ArtTile_SMZ_Smoke2'] == s['ArtTile_SMZ_Smoke1']+12
	assert s['ArtTile_SMZ_Smoke2']+12 <= s['ArtTile_SMZ_Atlas']
	expected = [(art+0x54*32, 192)] + [(art+i*384, 192) for i in range(7)]

	def run(x, y, act=0):
		n.write('Current_ZoneAndAct', 0x800+act, 2)
		n.put('v_player', 'obX', x, 2)
		n.put('v_player', 'obY', y, 2)
		n.write('Anim_Counters', 0, 4)
		n.cpu.mem_write((s['Anim_Counters']+4)&0xFFFFFF, bytes([0xA5])*12)
		n.uploads.clear()
		for _ in range(600):
			n.write('VDP_Command_Buffer_Slot', s['VDP_Command_Buffer'] & 65535, 2)
			n.act('Animate_Tiles')
		assert bytes(n.cpu.mem_read((s['Anim_Counters']+4)&0xFFFFFF, 12)) == bytes([0xA5])*12
		return list(n.uploads), n.read('Anim_Counters', 4)

	baseline = run(0x100, 0x500)
	for bank in banks:
		uploads = [(src, size) for src, dst, size in baseline[0] if dst&65535 == bank]
		assert len(uploads) >= 16
		assert uploads == [expected[i%8] for i in range(len(uploads))]
	cases = ((0x1E07,0x34C), (0x1E08,0x34D), (0x1E08,0x34C),
		(0x2200,0x100), (0x2200,0x500), (0x2200,0xFFFF))
	for x, y in cases:
		assert run(x,y) == baseline, (x,y)
	assert run(0x2200,0x100,1) == ([],0), 'Act 2 must not upload smoke'
	return dict(position_cases=len(cases), act2_cases=1)


def game_checks(args):
	from genesis_test_core import Genesis
	from check_object_course import boot_level
	from check_companion_followup import isolate, place, spawn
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
		return [tiles(s[bank],12) for bank in ('ArtTile_SMZ_Smoke1','ArtTile_SMZ_Smoke2')]

	for label, x, y, sign in (('lower-route',0x1E80,0x500,False),
			('upper-route',0x1E08,0x34C,False), ('signpost',0x1E08,0x34C,True), ('finish-ring',0x1E08,0x34C,True)):
		g.restore(base)
		isolate(g)
		for who in ('v_player','v_player2'):
			place(g,who,x,y)
			g.put(who,'obControl',0x81)
		g.write('Camera_X_pos',x-160,2)
		g.write('Camera_Y_pos',y-112,2)
		for axis in ('X','Y'):
			for bound in ('Min','Max'):
				g.write(f'Camera_{bound}_{axis}_pos',g.read(f'Camera_{axis}_pos',2),2)
		# Settle the relocated authored signpost, then remove it while keeping
		# its placement marked loaded. The three cases choose their own post.
		g.run(16)
		isolate(g)
		if sign:
			post = spawn(g,'Signpost',g.read('Camera_X_pos',2)+240,g.read('Camera_Y_pos',2)+128,4)
		ring = label == 'finish-ring'
		if ring:
			g.write('v_rings', 60, 2)
			spawn(g, 'GiantRing', g.read('Camera_X_pos',2)+208, g.read('Camera_Y_pos',2)+112)
		g.run(12)
		if sign:
			assert g.get(post, 'signpost_loaded') != 255
		overlay = tiles(s['ArtTile_Signpost'],26)
		seen = [set(),set()]
		ring_frames = set()
		ring_art = (ROOT/'art/uncompressed/Giant Ring.bin').read_bytes()
		valid_ring = {ring_art[i:i+0x800] for i in range(0,len(ring_art),0x800)}
		guards = [(s['ArtTile_Spring_Vertical'],24), (s['ArtTile_Spikes'],16), (s['ArtTile_Monitor'],24)]
		before = [tiles(first,count) for first,count in guards]
		for _ in range(600):
			g.run()
			assert not g.read('v_errortype')
			for i,data in enumerate(smoke()):
				assert data in art
				seen[i].add(art.index(data))
			if sign:
				assert tiles(s['ArtTile_Signpost'],26) == overlay
			if ring:
				assert g.read('v_gfxbigring') == 1
				ring_frame = tiles(s['ArtTile_Giant_Ring'],64)
				assert ring_frame in valid_ring, 'Smoke or signpost overwrote giant-ring art'
				ring_frames.add(ring_frame)
				assert [tiles(first,count) for first,count in guards] == before
		assert all(len(frames)==len(art) for frames in seen), (label,seen)
		if ring:
			assert len(ring_frames) == 8, 'Giant-ring animation did not complete all frames'
		g.video.save(args.output/(label+'.png'))
	g.close()
	return ['lower and upper routes loop', 'signpost, all eight giant-ring frames and both vents coexist; straight springs/spikes/monitors remain intact']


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
