#!/usr/bin/env python3
"""Execute clearRAM boundary cases and verify the packed work-RAM map."""
from pathlib import Path
import argparse
import platform
import re
import subprocess
import struct

from native_test_core import Native, UC_M68K_REG_D2

from unicorn import Uc, UC_ARCH_M68K, UC_MODE_BIG_ENDIAN
from unicorn.m68k_const import (UC_CPU_M68K_M68000, UC_M68K_REG_A1,
								UC_M68K_REG_PC)

ROOT = Path(__file__).resolve().parents[1]


def check_module_queue(rom, listing):
	"""Fill and retire all 16 archive slots; fixture the completed CD decode."""
	n = Native(rom, listing)
	n.start()
	base = n.s['Kos_module_queue'] & 0xFFFFFF
	end = n.s['Kos_module_queue_End'] & 0xFFFFFF
	assert end-base == 16*6
	assert n.s['Kos_decomp_queue_End']-n.s['Kos_decomp_queue'] == 4*8
	guard = b'\xA5'*8
	n.cpu.mem_write(end, guard)
	# Bomb fits one module; distinct destinations expose any lost/repeated slot.
	source = n.s['Kospm_Bomb']
	destinations = [0x2000+i*32 for i in range(16)]
	def entries():
		return list(struct.iter_unpack('>IH', n.cpu.mem_read(base, end-base)))
	for dest in destinations:
		n.act('Queue_Kos_Module', regs={UC_M68K_REG_A1:source, UC_M68K_REG_D2:dest})
	assert entries() == [(source+2, destinations[0])] + [(source,d) for d in destinations[1:]]
	assert n.cpu.mem_read(end, len(guard)) == guard
	for i, dest in enumerate(destinations):
		assert n.read('Kos_modules_left',2) == 1
		# The real final-module retirement runs; no codec or VDP is needed here.
		n.write('Kos_decomp_source',source+2,4)
		n.write('Kos_modules_left',0x8001,2)
		n.act('Process_Kos_Module_Queue')
		assert n.read('MCD_KosDMADest',2) == dest
		remaining = destinations[i+1:]
		expected = ([(source+2,remaining[0])] + [(source,d) for d in remaining[1:]]) if remaining else []
		assert entries() == expected + [(0,0)]*(16-len(remaining))
		assert n.cpu.mem_read(end,len(guard)) == guard
	assert n.read('Kos_modules_left',2) == 0
	# Another service call cannot resurrect the final request.
	n.write('MCD_KosDMAWords',0,2)
	n.act('Process_Kos_Module_Queue')
	assert n.read('MCD_KosDMAWords',2) == 0


def module_queue_game(args):
	"""Drain sixteen actual archives through the CD decoder and VBlank DMA."""
	from check_companion_followup import isolate
	from check_object_course import boot_level
	from convert_s1_ss_background import kosinski_plus_decode
	from genesis_test_core import Genesis

	n = Native(args.rom, args.listing)
	n.start()
	rom = args.rom.read_bytes()
	queue = n.s['Kos_module_queue'] & 0xFFFFFF
	length = n.s['Kos_module_queue_End'] - n.s['Kos_module_queue']
	requests = []
	for i in range(16):
		source = n.s[('Kospm_Bomb', 'Kospm_Motobug', 'Kospm_Anton', 'Kospm_Crabmeat')[i % 4]]
		size, = struct.unpack_from('>H', rom, source)
		raw, _ = kosinski_plus_decode(rom, source + 2)
		assert len(raw) == size <= 0x900
		destination = 0x2000 + i * 0x900
		n.act('Queue_Kos_Module', regs={UC_M68K_REG_A1: source, UC_M68K_REG_D2: destination})
		requests.append((destination, raw))
	g = Genesis(args.core, args.rom, args.listing, args.output/'modules-game', args.pal,
		system_directory=args.system_directory)
	try:
		# This starter act has no tile animation writing into the test destinations.
		boot_level(g, zone=0xB)
		isolate(g)
		for actor in ('v_player', 'v_player2'):
			g.put(actor, 'obControl', 0x81)
		assert not g.read('Kos_modules_left', 2) and not g.read('Kos_decomp_queue_count', 2)
		for destination, raw in requests:
			for i in range(len(raw) + 32):
				g.vram[(destination + i) ^ 1] = 0xA5
		g.write(queue, int.from_bytes(n.cpu.mem_read(queue, length), 'big'), length)
		for field in ('Kos_modules_left', 'Kos_last_module_size'):
			g.write(field, n.read(field, 2), 2)
		for frame in range(640):
			g.run()
			assert not g.read('v_errortype'), ('Module queue exception', frame)
			if not g.read('Kos_modules_left', 2) and not g.read('MCD_KosDMAWords', 2):
				break
		else:
			raise AssertionError('Sixteen archives did not finish')
		# Include the VBlank that publishes the final prepared transfer.
		g.run(2)
		assert not g.read('Kos_module_queue', 4) and not g.read('Kos_decomp_queue_count', 2)
		for destination, raw in requests:
			actual = bytes(g.vram[(destination + i) ^ 1] for i in range(len(raw)))
			assert actual == raw, ('Module DMA differs', hex(destination))
			assert bytes(g.vram[(destination + len(raw) + i) ^ 1] for i in range(32)) == b'\xA5' * 32
		print(f'Sixteen archives decoded and uploaded through CD/VBlank in {frame+3} video frames.')
	finally:
		g.close()


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom', type=Path, default=ROOT / 's2built.bin')
	p.add_argument('--listing', type=Path, default=ROOT / 'md-main.lst')
	p.add_argument('--output', type=Path, default=ROOT / 'test-results/ram-ranges')
	p.add_argument('--core', type=Path, help='Also drain the full module queue in Genesis Plus GX')
	p.add_argument('--system-directory', type=Path)
	p.add_argument('--pal', action='store_true')
	args = p.parse_args()
	symbols = {name: int(value, 16) for name, value in re.findall(
		r'\*?([A-Za-z_][\w.]*)\s*:\s*([0-9A-F]+)\s+[C-]', args.listing.read_text())}
	address = lambda name: symbols[name] & 0xFFFFFF
	assert address('Collision_response_list') == 0xFF0000
	assert address('Music_StageData') == address('Collision_response_list_end')
	assert address('TimeWarp_Target') == address('Music_RAM_End')
	if 'Starpost_BonusState_End' in symbols:
		assert address('Starpost_BonusActive') == address('TimeWarp_RingFlags_End')
		assert address('HScroll_DMACommand') == address('Starpost_BonusState_End')
		if 'TimeWarp_SwitchFlags' in symbols:
			assert address('TimeWarp_SwitchFlags_End') - address('TimeWarp_SwitchFlags') == 48
			assert address('TimeWarp_SwitchFlags_End') == address('Starpost_BonusPlayers')
			assert symbols['object_size'] == 0x50
			assert address('v_objend') - address('v_objspace') == 113*0x50
		assert address('HScroll_DMACommand') % 2 == 0
		assert address('BSph_CompletedCount') == address('HScroll_DMACommand') + 4
		assert address('BSph_CompletedIDs') == address('BSph_CompletedCount') + 2
		assert address('BSph_CompletedEnd') == address('BSph_CompletedIDs') + symbols['BSph_CompletedCapacity'] * 4
		assert address('Game_difficulty') == address('BSph_CompletedEnd')
		assert address('BSph_StandaloneLevel') == address('Game_difficulty') + 2
		assert address('BSph_StandaloneProgress') == address('BSph_StandaloneLevel') + 4
		assert address('BSph_CodeCursor') == address('BSph_StandaloneProgress') + 1
		assert address('BSph_CodeDigits') == address('BSph_CodeCursor') + 1
		assert address('MCD_MainWorkStart') == address('BSph_CodeDigits') + 12
	else:
		assert address('MCD_MainWorkStart') == address('TimeWarp_RingFlags_End')
	assert address('MCD_MainWorkStart') < 0xFF8000
	assert address('MCD_MainWorkEnd') - address('MCD_MainWorkStart') == 2 * symbols['MCD_RingSlots'] + 30
	assert address('MCD_MainWorkEnd') == address('Decompressed_Art_Start')
	assert address('Decompressed_Art_Start') == address('Player_Art_Buffer_Start') == address('Art_Shield')
	assert address('Art_Shield_End') - address('Art_Shield') == 0x360
	assert address('Art_Invincibility') == address('Art_Shield_End')
	assert address('Art_Invincibility_End') - address('Art_Invincibility') == 0x400
	assert address('Art_Ring') == address('Art_Invincibility_End') + 0x40
	assert address('Art_Ring_End') - address('Art_Ring') == 0x400
	assert address('Art_StarpostStars') == address('Art_Ring_End')
	assert address('Player_Art_Buffer_End') == address('BossFace_ArtReady')
	assert address('Art_EggmanFace') == address('BossFace_ArtReady') + 2
	assert address('Art_EggmanFace_End') - address('Art_EggmanFace') == 42*32
	assert address('Art_EggRoboHead') == address('Art_EggmanFace_End')
	assert address('Art_EggRoboHead_End') - address('Art_EggRoboHead') == 32*32
	assert address('BossFace_RAM_End') == address('Art_EggRoboHead_End')
	assert address('Decompressed_Art_End') == address('BossFace_RAM_End')
	assert address('Render_Sprites_RAM_Start') == address('Decompressed_Art_End')
	assert address('Render_Sprites_RAM_End') == address('Render_Sprites_RAM_Start') + 0xA00
	# Three persistent bytes and the even alignment follow the renderer.
	assert address('f_twintailscheat') == address('Render_Sprites_RAM_End')
	assert address('v_twintailscheat_count') == address('f_twintailscheat') + 1
	assert address('RingSoundToggle') == address('v_twintailscheat_count') + 1
	assert address('Free_RAM_Start') == (address('RingSoundToggle') + 2) & ~1
	assert address('Render_Sprites_RAM_Start') < 0xFF8000 < address('Render_Sprites_RAM_End')
	if 'v_sscontact_count' in symbols:
		assert address('v_sscontact_count') == address('v_ssitembuffer_end')
		assert address('v_sscontacts') == address('v_sscontact_count') + 2
		assert address('v_sscontacts_end') - address('v_sscontacts') == symbols['S1SS_ContactCapacity'] * 4
		assert address('v_sscontacts_end') <= address('v_ssbuffer3')
	assert address('Free_RAM_End') == address('Main_RAM_Start')
	assert address('Free_RAM_Start') < address('Free_RAM_End')
	assert address('Main_RAM_Start') >= 0xFF8000
	assert address('Main_RAM_End') == 0
	assert (address('f_vramclear')+1)&0xFFFFFF == address('Main_RAM_End')
	assert address('Kos_decomp_buffer') == symbols['MCD_DecompOutput']
	assert address('Kos_module_queue_End')-address('Kos_module_queue') == 16*6
	assert address('v_objspace') == address('Main_RAM_Start')
	assert address('v_objspace_end') == address('TempArray_LayerDef')
	assert address('v_16x16') == symbols['MCD_TerrainBlockStage']
	assert address('Level_Layout') == symbols['MCD_TerrainLayoutStage']
	assert symbols['MCD_Terrain_SubEnd'] <= symbols['MCD_SubStack_Start']
	assert symbols['MCD_SubStack_Top'] < 0x80000
	assert address('Debug_saved_height') + 1 == address('Object_Display_Lists')
	for palette in ('v_palette', 'v_palette_fading', 'v_palette_water', 'v_palette_water_fading'):
		for line in (2, 3, 4):
			assert address(f'{palette}_line_{line}') == address(palette) + (line-1)*32

	# Assemble the real macro with typed declarations; test both addressing
	# forms, odd starts, small tails, and the complete 64-KiB RAM clear.
	win = platform.system() == 'Windows'
	tools = ROOT / 'build_tools' / ('Windows-x86' if win else 'Linux-' + platform.machine())
	assembler = tools / ('asw.exe' if win else 'asl')
	p2bin = tools / ('p2bin.exe' if win else 'p2bin')
	out = args.output.resolve()
	out.mkdir(parents=True, exist_ok=True)
	cases = [(base+odd, size) for base in (0xFF0100, 0xFF8100)
				for odd in (0, 1) for size in range(1, 10)]
	cases += [(0xFF0000, 0x10000), (0xFF0001, 0xFFFF)]
	source = ['\tCPU 68000', '\tinclude "_definitions/s2.macrosetup.asm"',
				'\tinclude "_definitions/s2.macros.asm"']
	for index, (start, size) in enumerate(cases):
		source += [f'\tphase ramaddr(${start | 0xFF000000:X})',
					f'Range{index}:\tds.b ${size:X}', f'Range{index}_End:', '\tdephase']
	source += ['\t!org 0']
	for index in range(len(cases)):
		source += [f'Case{index}:', f'\tclearRAM Range{index},Range{index}_End',
					f'Done{index}:', '\tnop']
	asm = out / 'clear-ranges.asm'
	asm.write_text('\n'.join(source) + '\n')
	for command in ([str(assembler), '-xx', '-n', '-q', '-A', '-L', '-U', '-i', str(ROOT), str(asm)],
					[str(p2bin), '-p=FF', str(asm.with_suffix('.p')), str(asm.with_suffix('.bin'))]):
		result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True)
		assert result.returncode == 0, result.stdout + result.stderr
	labels = {name: int(value, 16) for name, value in re.findall(
		r'\*?((?:Case|Done)\d+)\s*:\s*([0-9A-F]+)\s+[C-]', asm.with_suffix('.lst').read_text())}
	cpu = Uc(UC_ARCH_M68K, UC_MODE_BIG_ENDIAN)
	cpu.ctl_set_cpu_model(UC_CPU_M68K_M68000)
	cpu.mem_map(0, 0x10000)
	cpu.mem_map(0xFF0000, 0x10000)
	cpu.mem_map(0xFFFF0000, 0x10000)
	cpu.mem_write(0, asm.with_suffix('.bin').read_bytes())
	for index, (start, size) in enumerate(cases):
		cpu.mem_write(0xFF0000, b'\xA5' * 0x10000)
		cpu.mem_write(0xFFFF0000, b'\xA5' * 0x10000)
		cpu.emu_start(labels[f'Case{index}'], labels[f'Done{index}'], count=100000)
		assert cpu.reg_read(UC_M68K_REG_PC) == labels[f'Done{index}'], (start, size, 'loop overran')
		expected = bytearray(b'\xA5' * 0x10000)
		offset = start & 0xFFFF
		expected[offset:offset+size] = bytes(size)
		# ramaddr emits sign-extended addresses in both operand forms.
		assert bytes(cpu.mem_read(0xFFFF0000, 0x10000)) == expected, (start, size, 'boundary write')
		assert cpu.reg_read(UC_M68K_REG_A1) & 0xFFFFFF == (start+size) & 0xFFFFFF
	check_module_queue(args.rom, args.listing)
	if args.core:
		module_queue_game(args)
	print(f'Packed RAM boundaries, palette aliases, {len(cases)} native clearRAM cases and 16-slot module queue pass.')


if __name__ == '__main__':
	main()
