#!/usr/bin/env python3
"""Assemble retained object drafts separately and exercise their lifetime paths.

Draft sources stay unlinked from the game. Missing art uses empty fixture mappings
and tile zero; this checks control flow, SST ownership and queue ABI, not artwork
or complete gameplay. Nearby JMP bridges retain real ROM services for old BSRs.
"""
import argparse
import json
from pathlib import Path
import platform
import re
import subprocess

import native_test_core as c

ROOT = Path(__file__).resolve().parents[1]


def assemble(n, out):
	# Numbered object drafts only. The player prototypes use a separate source tree.
	files = sorted((ROOT/'objects/W.I.P Objects').glob('[0-9A-F][0-9A-F] *.asm'))
	files.append(ROOT/'objects/Unused Objects/XX Spiked Pole Helix.asm')
	body = '\n'.join(p.read_text() for p in files)
	body = '\n'.join(line.split(';', 1)[0] for line in body.splitlines())
	macros = '\n'.join((ROOT/'_definitions'/name).read_text()
		for name in ('s2.macros.asm', 's2.macrosetup.asm'))
	definitions = set(re.findall(r'^\s*([A-Za-z_][\w.]*)\s*(?::|=|\bequ\b|\bset\b|\bfunction\b|\bmacro\b)',
		body+'\n'+macros, re.M))
	tokens = set(re.findall(r'[A-Za-z_][\w.]*', body+'\n'+macros))
	branches = set(re.findall(r'\b(?:b(?:ra|sr|cc|cs|hi|hs|lo|ls|eq|ne|pl|mi|gt|ge|lt|le)|'
		r'j(?:mp|sr|cc|cs|hi|hs|lo|ls|eq|ne|pl|mi|gt|ge|lt|le)|out_of_range[23]?)'
		r'(?:\.[bwl])?\s+\(?([A-Za-z_][\w.]*)', body))
	external = sorted((branches & n.s.keys())-definitions)
	source = ['\tCPU 68000', '\tinclude "_definitions/s2.macrosetup.asm"',
		'\tinclude "_definitions/s2.macros.asm"']
	for name in sorted((tokens & n.s.keys())-definitions-set(external)-{'MOMCPU', 'MOMPASS'}):
		source.append(f'{name}: equ ${n.s[name]:X}')
	for name in ('Map_Fan', 'Obj13_MapUnc_265F4'):
		source.append(name+': equ TestMapping')
	for name in ('ArtTile_ArtNem_LeverSpring',
			'ArtTile_ArtNem_S1EndFlicky', 'ArtTile_ArtNem_S1EndRabbit', 'ArtTile_ArtNem_S1EndPenguin',
			'ArtTile_ArtNem_S1EndSeal', 'ArtTile_ArtNem_S1EndPig', 'ArtTile_ArtNem_S1EndChicken',
			'ArtTile_ArtNem_S1EndSquirrel'):
		if name not in n.s:
			source.append(name+': equ 0')
	source += ['\t!org 0', '\tphase $300000']
	for name in external:
		source += [name+':', f'\tjmp (${n.s[name]:X}).l']
	source += ['TestMapping: dc.w 2,0']
	source += [f'\tinclude "{p.relative_to(ROOT).as_posix()}"' for p in files]
	source.append('\tdephase')
	(out/'_maps').mkdir(parents=True, exist_ok=True)
	(out/'_maps/Button.asm').write_bytes(b'\tdc.w 2,0\r\n')
	asm = out/'wip.asm'
	asm.write_bytes(('\r\n'.join(source)+'\r\n').encode())
	win = platform.system() == 'Windows'
	tools = ROOT/'build_tools'/('Windows-x86' if win else 'Linux-'+platform.machine())
	commands = ([str(tools/('asw.exe' if win else 'asl')), '-xx', '-n', '-q', '-A', '-L', '-U',
		'-i', str(out), '-i', str(ROOT), str(asm)],
		[str(tools/('p2bin.exe' if win else 'p2bin')), '-p=FF', str(asm.with_suffix('.p')), str(asm.with_suffix('.bin'))])
	for index, command in enumerate(commands):
		result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True)
		(out/f'assembler-{index}.log').write_text(result.stdout+result.stderr)
		assert result.returncode == 0, result.stdout+result.stderr
	labels = {name: int(value, 16) for name, value in re.findall(
		r'\*?([A-Za-z_][\w.]*)\s*:\s*([0-9A-F]+)\s+[C-]', asm.with_suffix('.lst').read_text())}
	n.cpu.mem_write(0x300000, asm.with_suffix('.bin').read_bytes())
	n.s.update(labels)
	return [str(p.relative_to(ROOT)) for p in files]


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom', type=Path)
	p.add_argument('--listing', type=Path)
	p.add_argument('--output', type=Path, required=True)
	a = p.parse_args()
	a.output.mkdir(parents=True, exist_ok=True)
	n = c.Manager(a.rom, a.listing)
	core = dict(n.s)
	files = assemble(n, a.output.resolve())
	pool = list(n.pool())
	queue = n.s['v_spritequeue'] & 0xFFFFFF
	queued, deleted = set(), set()

	def trace(cpu, address, size, unused):
		if address == core['DisplaySprite']:
			queued.add(cpu.reg_read(c.UC_M68K_REG_A0) & 0xFFFFFF)
		elif address == core['DisplaySprite2']:
			queued.add(cpu.reg_read(c.UC_M68K_REG_A1) & 0xFFFFFF)
		elif address == core['DeleteObject2']:
			deleted.add(cpu.reg_read(c.UC_M68K_REG_A1) & 0xFFFFFF)

	n.cpu.hook_add(c.UC_HOOK_CODE, trace)
	count = 0

	def fresh_frame():
		queued.clear()
		deleted.clear()
		n.cpu.mem_write(queue, bytes(0x400))
		n.cpu.mem_write(queue+0x400, bytes.fromhex('000000005A5A5A5A'))

	def act(entry, obj):
		nonlocal count
		n.act(entry, obj)
		assert not queued & deleted, (entry, 'display and delete in the same update', queued & deleted)
		assert bytes(n.cpu.mem_read(queue+0x400, 8)) == bytes.fromhex('000000005A5A5A5A'), 'priority overflow'
		count += 1

	def setup(entry, subtype=0):
		n.start()
		fresh_frame()
		obj = pool[0]
		for field, value, size in (('code', n.s[entry], 4), ('obX', 0x100, 2),
				('obY', 0x300, 2), ('obSubtype', subtype, 2)):
			n.put(obj, field, value, size)
		n.put('v_player', 'code', 0, 4)
		n.put('v_player2', 'code', 0, 4)
		return obj

	for entry, subtypes in (('Fan', range(4)), ('Button', range(256)),
			('Obj13', range(0xA500, 0xA504)), ('Spiked_Pole', (1, 4, 8))):
		for subtype in subtypes:
			obj = setup(entry, subtype)
			act(entry, obj)
			if entry == 'Fan':
				assert n.get(obj, 'obPriority', 2) == 0x200
			if entry == 'Obj13':
				assert n.get(obj, 'PressureSpring_Strength', 2) == (-0x400-0x200*(subtype & 3)) & 65535
			if entry == 'Button':
				fresh_frame()
				n.put(obj, 'obRender', 0x84)
				act(entry, obj)
				if not n.get(obj, 'code'):
					assert subtype & 0x60 == 0x60 and not queued
					continue
			fresh_frame()
			n.write('Camera_X_pos_coarse_back', 0x1800, 2)
			act(entry, obj)
			assert not n.get(obj, 'code'), entry
			assert not queued, (entry, queued)

	# The per-player standing path must reach the same tail without stale
	# status aliases or out-of-range short branches in the retained draft.
	for subtype in (0, 0x20, 0x40, 0x80, 0xA0, 0xC0):
		for who, player_id in (('v_player', 1), ('v_player2', 2)):
			obj = setup('Button', subtype)
			act('Button', obj)
			n.put(obj, 'obRender', 0x84)
			n.put(who, 'code', n.object_codes[player_id], 4)
			n.put(who, 'obX', n.get(obj, 'obX', 2), 2)
			n.put(who, 'obY', n.get(obj, 'obY', 2)-24, 2)
			fresh_frame()
			act('Button', obj)
			assert n.get(obj, 'obFrame') == 1 and n.read('f_switch') & 1, (subtype, who)

	for subtype in range(8):
		for flip in (0, 1):
			obj = setup('Obj78', subtype)
			n.put(obj, 'obStatus', flip)
			act('Obj78', obj)
			members = [int.from_bytes(n.cpu.mem_read((obj+n.s['stair_members']+i*2) & 0xFFFFFF, 2), 'big') | 0xFF0000
				for i in range(4)]
			assert len(set(members)) == 4
			fresh_frame()
			for member in members:
				act('Obj78', member)
			assert len(queued) == 4
			fresh_frame()
			n.write('Camera_X_pos_coarse_back', 0x1800, 2)
			act('Obj78', obj)
			for member in members:
				if member != obj & 0xFFFFFF:
					act('Obj78', member)
			assert all(not n.get(member, 'code') for member in members)
			assert not queued
			assert bytes(n.cpu.mem_read(obj & 0xFFFFFF, n.s['object_size'])) == bytes(n.s['object_size'])

	for replacement in (0, n.s['Explosion'], n.s['Obj78']):
		obj = setup('Obj78')
		act('Obj78', obj)
		child = pool[1]
		n.cpu.mem_write(obj & 0xFFFFFF, bytes(n.s['object_size']))
		n.put(obj, 'code', replacement, 4)
		n.put(obj, 'obRoutine', 2)
		before = bytes(n.cpu.mem_read(obj & 0xFFFFFF, n.s['object_size']))
		fresh_frame()
		act('Obj78', child)
		assert not n.get(child, 'code') and not queued
		assert bytes(n.cpu.mem_read(obj & 0xFFFFFF, n.s['object_size'])) == before

	# Keep S3&K's incremental construction, including fragmented/full pools.
	# A failed child allocation keeps the created blocks and does not retry.
	for free_count in range(4):
		obj = setup('Obj78')
		for member in pool[1:]:
			n.put(member, 'code', n.s['ObjNull'], 4)
		available = pool[1:7:2][:free_count]
		for member in available:
			n.put(member, 'code', 0, 4)
		act('Obj78', obj)
		members = [obj]+available
		assert sum(n.get(member, 'code') == n.s['Obj78'] for member in pool) == len(members)
		assert n.get(obj, 'obRoutine') == 2
		# Later room in the pool must not restart the completed constructor.
		for member in pool[1:7]:
			if member not in members:
				n.put(member, 'code', 0, 4)
		fresh_frame()
		for member in members:
			act('Obj78', member)
		assert sum(n.get(member, 'code') == n.s['Obj78'] for member in pool) == len(members)
		assert len(queued) == len(members)
		fresh_frame()
		n.write('Camera_X_pos_coarse_back', 0x1800, 2)
		for member in members:
			act('Obj78', member)
		assert not queued and all(not n.get(member, 'code') for member in members)

	obj = setup('ObjAnimal')
	act('ObjAnimal', obj)
	assert n.get(obj, 'obRoutine') == 2 and n.get(obj, 'obMap', 4)

	for routine in range(2, 0x34, 2):
		obj = setup('ObjAnimal')
		n.put(obj, 'obRoutine', routine)
		n.put(obj, 'obRender', 4)
		act('ObjAnimal', obj)

	report = dict(files=files, updates=count, active_staircase='real ROM and DEZ artwork',
		artwork='draft mappings are fixture-only; remaining drafts stay unlinked')
	(a.output/'report.json').write_text(json.dumps(report, indent=2)+'\n')
	print(json.dumps(report))


if __name__ == '__main__':
	main()
