#!/usr/bin/env python3
"""Check real Mode 1 startup, handshakes, RAM ownership and DMA in Genesis Plus GX.

The all-zero identification fixture enables the CD hardware model; it contains
no Sega BIOS code. CPU probes run assembled instructions in MD RAM, with IRQs
masked. Production routines are called in the ROM, not reimplemented in Python.
"""
from pathlib import Path
import argparse
import ctypes as C
import json
import platform
import re
import subprocess
from genesis_test_core import Genesis

ROOT = Path(__file__).resolve().parents[1]
p = argparse.ArgumentParser(description=__doc__)
for name in ('core', 'rom', 'listing', 'output'):
	p.add_argument('--' + name, type=Path, required=True)
p.add_argument('--pal', action='store_true')
p.add_argument('--stack-gameplay', action='store_true', help='Watermark the MD stack through HPZ loading/gameplay/water')
p.add_argument('--art-cache-gameplay', action='store_true', help='Check free RAM and art-cache reloads through level/special-stage transitions')
p.add_argument('--assembler', type=Path)
p.add_argument('--p2bin', type=Path)
a = p.parse_args()
a.output = a.output.resolve()
win = platform.system() == 'Windows'
tools = ROOT / 'build_tools' / ('Windows-x86' if win else 'Linux-' + platform.machine())
assembler = a.assembler or tools / ('asw.exe' if win else 'asl')
p2bin = a.p2bin or tools / ('p2bin.exe' if win else 'p2bin')
bios = a.output / 'identification-fixture'
bios.mkdir(parents=True, exist_ok=True)
data = bytearray(0x20000); data[0x100:0x104] = b'SEGA'
for region in 'UEJ':
	(bios / f'bios_CD_{region}.bin').write_bytes(data)
g = Genesis(a.core, a.rom, a.listing, a.output, a.pal, system_directory=bios)
g.core.m68k_set_reg.argtypes = [C.c_int, C.c_uint]
g.core.s68k_get_reg.argtypes = [C.c_int]
g.core.s68k_get_reg.restype = C.c_uint
checks = []
stack_watermarks = []


def passed(name):
	checks.append(name)
	print(name + ': passed', flush=True)


def title():
	for _ in range(1600):
		g.run()
		assert not g.read('v_errortype')
		if g.title_ready():
			return
	raise AssertionError('Title timeout')


title()
assert C.c_uint8.in_dll(g.core, 'system_hw').value == 0x84
assert g.read('MCD_status') == 1
assert g.s['MCD_SubEntry'] <= g.core.s68k_get_reg(16) < g.s['MCD_SubProgramEnd'] - g.s['MCD_SubProgram']
g.video.save(a.output / 'mode1-title.png')
base = g.save()
passed('Upload verification, fresh sub-CPU reply and title')
if a.stack_gameplay:
	from check_object_course import boot_level
	# Preserve the live return frames. Only unused stack space receives the
	# watermark; sample writes and SP each frame, including inside boot_level.
	original_run = g.run
	for player in (0, 2):
		g.restore(base)
		bottom = g.s['System_Stack_Start'] & 0xFFFFFF
		top = g.s['v_systemstack'] & 0xFFFFFF
		sp = g.core.m68k_get_reg(15) & 0xFFFFFF
		assert bottom < sp <= top
		pattern = bytes((i * 73 + 0xA5) & 255 for i in range(sp - bottom))
		for i, byte in enumerate(pattern):
			g.ram[((bottom + i) & 65535) ^ 1] = byte
		watermark = dict(player_mode=player, capacity=top-bottom, maximum_written_depth=top-sp)
		def stack_run(frames=1):
			for _ in range(frames):
				original_run()
				assert not g.read('v_errortype') and g.read('MCD_status') == 1
				current_sp = g.core.m68k_get_reg(15) & 0xFFFFFF
				assert bottom <= current_sp <= top, ('MD stack pointer', hex(current_sp))
				actual = bytes(g.ram[((bottom + i) & 65535) ^ 1] for i in range(len(pattern)))
				assert actual[:32] == pattern[:32], 'MD stack reached its lower 32-byte guard'
				first = next((i for i, (x,y) in enumerate(zip(actual,pattern)) if x != y), len(pattern))
				watermark['maximum_written_depth'] = max(watermark['maximum_written_depth'], top-bottom-first, top-current_sp)
		g.run = stack_run
		boot_level(g, zone=4, act=0, player=player)
		g.buttons = {7};g.run(120);g.buttons = set()
		water = g.read('v_waterpos1',2)
		for field,value in (('obX',0xE00),('obY',water+64),('obVelX',0),('obVelY',0)):
			g.put('v_player',field,value,2)
		g.put('v_player','obControl',1)
		g.put('v_player','obRoutine',2)
		for field in ('Camera_Y_pos','Camera_Min_Y_pos','Camera_Max_Y_pos','Camera_Max_Y_pos_target'):
			g.write(field,water-64,2)
		g.run(120)
		assert g.read('Water_flag') and 0 < g.read('v_hbla_line') < 92
		g.video.save(a.output/f'hpz-stack-player-{player}.png')
		stack_watermarks.append(watermark)
		g.run = original_run
	g.restore(base)
	passed('MD stack watermark survives HPZ loading, Sonic/Tails gameplay and water HBlank')
if a.art_cache_gameplay:
	from check_object_course import boot_level
	from import_ehz2_pp_background import nemesis
	free_start = g.s['Free_RAM_Start'] & 65535
	free_end = g.s['Free_RAM_End'] & 65535
	assert 0 <= free_start < free_end <= 65535
	assert g.s['Free_RAM_End'] == g.s['Main_RAM_Start']
	assert g.s['MCD_MainWorkEnd'] == g.s['Player_Art_Buffer_Start']
	assert g.s['Player_Art_Buffer_End'] == g.s['BossFace_ArtReady']
	assert g.s['BossFace_RAM_End'] == g.s['Render_Sprites_RAM_Start']
	assert (g.s['Render_Sprites_RAM_End'] & 65535) <= free_start
	canary = bytes((i * 37 + 19) & 255 for i in range(free_end-free_start))
	g.restore(base)
	boot_level(g, zone=0, act=0)
	g.ram[free_start:free_end] = canary
	for tick in range(600):
		g.buttons = {7} | ({0} if tick % 120 < 20 else set())
		g.run()
		assert not g.read('v_errortype') and g.read('MCD_status') == 1
		assert bytes(g.ram[free_start:free_end]) == canary, tick
	passed('600 controller-driven level frames preserve free MD RAM')

	# Poison only cached art. Enter through the real menu, then let the stage
	# and results path rebuild their sources without depending on a prior level.
	g.restore(base)
	g.buttons = set()
	g.ram[free_start:free_end] = canary
	art_start = g.s['Player_Art_Buffer_Start'] & 65535
	art_end = g.s['Player_Art_Buffer_End'] & 65535
	g.ram[art_start:art_end] = bytes([0xA5]) * (art_end-art_start)
	g.write('f_levselcheat', 1)
	g.enter_level_select()
	g.write('v_levselitem', g.s['LevelSelect_BonusItem'], 2)
	g.run(3); g.buttons = {3}; g.run(2); g.buttons = set()
	for _ in range(800):
		g.run()
		if g.read('v_vbla_routine', 2) == g.s['Vint_S1SS']:
			break
	else:
		raise AssertionError('Bonus-stage timeout')
	first_angle = g.read('v_ssangle', 2)
	ring_art = (ROOT/'art/uncompressed/Ring.bin').read_bytes()
	assert bytes(g.read(g.s['Art_Ring']+i) for i in range(len(ring_art))) == ring_art
	for _ in range(180):
		g.run()
		assert not g.read('v_errortype')
		assert bytes(g.ram[free_start:free_end]) == canary
	assert g.read('v_ssangle', 2) != first_angle
	frame = g.read('v_ani1_prev')
	bank = g.s['ArtTile_SS_Rings'] * 32
	assert bytes(g.vram[(bank+i)^1] for i in range(128)) == ring_art[frame*128:(frame+1)*128]
	sparkles = nemesis((ROOT/'art/nemesis/Ring Sparkles.nem').read_bytes())
	bank = g.s['ArtTile_SS_Sparkles'] * 32
	assert bytes(g.vram[(bank+i)^1] for i in range(len(sparkles))) == sparkles
	g.video.save(a.output/'art-cache-stage.png')
	passed('Rotating stage restores its poisoned ring source and uploads the live frame')
	# Stage the exit request; subsequent tally, return and reload execute normally.
	g.write('v_gamemode', g.s['Level'], 2)
	for _ in range(2400):
		g.run()
		assert not g.read('v_errortype')
		if (g.read('v_vbla_routine', 2) == g.s['Vint_Level']
				and g.read('v_gamemode', 2) == g.s['Level'] and g.read('f_timecount')):
			break
	else:
		raise AssertionError('Special-stage results did not return to a level')
	for label, source in (('Art_Shield', 'Shield.unc'), ('Art_Invincibility', 'Invincibility.unc'),
						('Art_Ring', 'Ring.bin')):
		expected = (ROOT/'art/uncompressed'/source).read_bytes()
		assert bytes(g.read(g.s[label]+i) for i in range(len(expected))) == expected, label
	assert bytes(g.ram[free_start:free_end]) == canary
	passed('Results return rebuilds all three level art sources without touching free RAM')
	g.restore(base)
names = ('vdp_control_port', 'VDP_control_port', 'vdp_data_port', 'v_dma_thunk',
	'VDP_Command_Buffer', 'VDP_Command_Buffer_Slot', 'MCD_dma_pending', 'InitDMAQueue',
	'ProcessDMAQueue', 'QueueDMATransfer', 'MCD_Init', 'MCD_Command', 'MCD_AcquireWordRAM', 'MCD_ReleaseWordRAM')
prefix = '\tCPU 68000\n\tinclude "_definitions/s2.macrosetup.asm"\n\tinclude "_definitions/s2.macros.asm"\n'
for k in names:
	v = g.s[k] & 0xFFFFFFFF
	prefix += f'{k} equ {v - 0x100000000 if v >= 0x80000000 else v}\n'
prefix += (ROOT / '_inc/DMA Queue.asm').read_text().split('; sub_144E:')[0]


def probe(body, restore=True):
	if restore:
		g.restore(base)
	source = prefix
	source += '\n\tphase $FF0000\n\tmove.w #$2700,sr\n\tmove.w #$8114,($C00004).l\n\tmove.w #$8F02,($C00004).l\n'
	source += body + '\nTestDone:\n\tbra.s *\n\tEND\n'
	asm = a.output / 'probe.asm'; asm.write_text(source)
	for cmd in ([str(assembler), '-xx', '-n', '-q', '-A', '-L', '-U', '-i', str(ROOT), str(asm)],
		[str(p2bin), '-p=FF', str(asm.with_suffix('.p')), str(asm.with_suffix('.bin'))]):
		r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
		assert r.returncode == 0, r.stdout + r.stderr
	done = int(re.search(r'TestDone\s*:\s*([0-9A-F]+)\s+C', asm.with_suffix('.lst').read_text()).group(1), 16)
	code = asm.with_suffix('.bin').read_bytes()
	assert len(code) < 0x7000
	for i, v in enumerate(code):
		g.ram[i ^ 1] = v
	for reg, value in ((17, 0x2700), (15, (g.s['v_systemstack'] & 0xFFFFFF) - 4), (16, 0xFF0000)):
		g.core.m68k_set_reg(reg, value)
	for _ in range(100):
		g.run()
		if g.core.m68k_get_reg(16) == done:
			return g.core.m68k_get_reg(0) & 65535, g.core.m68k_get_reg(17) & 1
	raise AssertionError(('Probe stalled', hex(g.core.m68k_get_reg(16))))


def fill(source, words):
	return f'\tlea (${source:X}).l,a0\n\tmove.w #$1234,d0\n\tmove.w #${words-1:X},d7\n.fill:\n\tmove.w d0,(a0)+\n\taddi.w #$1F3D,d0\n\tdbf d7,.fill\n'


def pattern(words):
	return b''.join(((0x1234 + i * 0x1F3D) & 65535).to_bytes(2, 'big') for i in range(words))


def queue(source, dest, words):
	return f'\tmove.l #${source:X},d1\n\tmove.w #${dest:X},d2\n\tmove.w #${words & 65535:X},d3\n\tjsr (QueueDMATransfer).l\n'


def vram():
	return bytearray(g.vram[i ^ 1] for i in range(65536))


def written(before, dest, data):
	out = bytearray(before)
	for i, v in enumerate(data):
		out[(dest+i) & 65535] = v
	return out


body = ''
for i, value in enumerate((0, 65535, 0x1357, 0xABCD)):
	body += f'\tmoveq #1,d0\n\tmove.w #${value:X},d1\n\tjsr (MCD_Command).l\n\tmove.w d0,(${0xFF7000+i*2:X}).l\n'
probe(body)
assert [g.read(0x7000+i*2, 2) for i in range(4)] == [0, 65535, 0x1357, 0xABCD]
assert probe('\tmove.w #$7777,d0\n\tjsr (MCD_Command).l') == (65535, 0)
probe('\tjsr (MCD_Init).l'); assert g.read('MCD_status') == 1
assert probe('\tjsr (MCD_ReleaseWordRAM).l')[1] == 0
assert probe('\tjsr (MCD_AcquireWordRAM).l', restore=False)[1] == 0
# Fault injection only after genuine boot: replace the test instance's idle
# loop with a nonresponsive subprogram, then require a bounded timeout.
assert probe(f'\tmove.b #3,($A12001).l\n\tmove.w #$60FE,(${0x420000+g.s["MCD_SubEntry.wait"]:X}).l\n\tmove.b #1,($A12001).l\n\tmoveq #1,d0\n\tjsr (MCD_Command).l')[1] == 1
passed('Repeated commands, warm reset, ownership round trip and service timeout')

# The final span ends at $640000 (exclusive). $640000 onward is outside
# the mapped Word-RAM window; staging a wrapping pattern there was invalid.
for method in ('queued', 'immediate'):
	for source, words, dest in ((0x600000,1,0x1000),(0x600000,2,0x1000),(0x600080,17,0x3FFA),
		(0x61FFFE,1,0xFFFE),(0x61FFFE,17,0xFFFA),(0x63FFDE,17,0x1000),
		(0x600000,256,0x1000),(0x600000,32768,0),(0x600000,32769,0),(0x600000,65536,0)):
		g.restore(base); before = vram()
		body = fill(source, words)
		if method == 'queued':
			body += '\tjsr (InitDMAQueue).l\n' + queue(source,dest,words) + '\tjsr (ProcessDMAQueue).l\n'
		else:
			body += f'\tdma68kToVDP ${source:X},${dest:X},${words*2:X},VRAM\n'
		probe(body + '\tmove.w #$BEEF,($C00000).l', restore=False)
		assert vram() == written(before,dest,pattern(words)+b'\xBE\xEF'), (method,hex(source),words)
		assert not g.read('MCD_dma_pending')
	passed(method + ' Word RAM: single words, bank edges, VRAM wrap and 64/128 KB')
# Deliberately issue an uncorrected Word-RAM DMA as the negative control.
probe(fill(0x600000,4) + '\tmove.l #$94009304,($C00004).l\n'
	+ '\tmove.l #$96009500,($C00004).l\n\tmove.w #$9730,($C00004).l\n'
	+ '\tmove.l #vdpComm($1000,VRAM,DMA),($C00004).l\n')
assert vram()[0x1000:0x1008] != pattern(4)
passed('Negative control reproduces first-word delay')
for words in (1,32768,65536):
	g.restore(base); before=vram()
	probe(fill(0x600000,words)+'\tjsr (InitDMAQueue).l\n'+f'\tQueueStaticDMA $600000,${words*2:X},$1000\n\tjsr (ProcessDMAQueue).l',restore=False)
	assert vram() == written(before,0x1000,pattern(words))
passed('Static queue 1-word/64 KB/128 KB counts')
g.restore(base); before=vram(); rom=a.rom.read_bytes()
body=fill(0x600000,8)+'\tjsr (InitDMAQueue).l\n'+queue(0x10000,0x800,8)+queue(0x600000,0x1000,8)+queue(0x10100,0x1800,8)
body+='\tjsr (MCD_ReleaseWordRAM).l\n\tmove.w sr,($FF7010).l\n'
values=(0x12345678,0x23456789,0x3456789A,0x456789AB,0x56789ABC,0x6789ABCD)
for reg,value in zip(('d0','d1','d2','d3','a0','a2'),values): body+=f'\tmove.l #${value:X},{reg}\n'
body+='\tjsr (ProcessDMAQueue).l\n\tmovem.l d0-d3/a0/a2,($FF7020).l'
probe(body,restore=False)
assert g.read(0x7010,2)&1
assert [g.read(0x7020+i*4,4) for i in range(6)] == list(values)
expected=written(before,0x800,rom[0x10000:0x10010]);expected=written(expected,0x1000,pattern(8));expected=written(expected,0x1800,rom[0x10100:0x10110])
assert vram() == expected
assert probe('\tjsr (MCD_ReleaseWordRAM).l',restore=False)[1] == 0
probe('\tjsr (InitDMAQueue).l\n'+queue(0x10000,0x1000,1)*18+queue(0x600000,0x1000,1))
assert not g.read('MCD_dma_pending')
passed('Mixed/full queues, register contract and pending-DMA ownership lock')
for method in ('queued','immediate'):
	g.restore(base);before=vram()
	body='\tmove.b #3,($A12001).l\n.bus:\n\tbtst #1,($A12001).l\n\tbeq.s .bus\n\tmove.b #$41,($A12003).l\n'+fill(0x420000,17)
	body+=('\tjsr (InitDMAQueue).l\n'+queue(0x420000,0x1000,17)+'\tjsr (ProcessDMAQueue).l\n') if method=='queued' else '\tdma68kToVDP $420000,$1000,34,VRAM\n'
	probe(body+'\tmove.b #1,($A12003).l\n\tmove.b #1,($A12001).l',restore=False)
	assert vram() == written(before,0x1000,pattern(17))
passed('Banked PRG-RAM DMA under bus request')
for kind,command,values,mask in (('CRAM',0x20,[0,0x222,0x444,0xEEE],0xEEE),('VSRAM',0x10,[0x123,0x234,0x345,0x456],0x7FF)):
	body=''.join(f'\tmove.w #${v:X},(${0x600000+i*2:X}).l\n' for i,v in enumerate(values))
	body+=f'\tdma68kToVDP $600000,0,8,{kind}\n\tmove.l #${command:X},($C00004).l\n\tlea ($FF7000).l,a0\n'+'\tmove.w ($C00000).l,(a0)+\n'*4
	probe(body);assert [g.read(0x7000+i*2,2)&mask for i in range(4)] == values
passed('Word-RAM palette/vertical-scroll DMA')
g.restore(base);before=vram();probe('\tdma68kToVDP $1FFFA,$FFFA,32,VRAM',restore=False)
assert vram() == written(before,0xFFFA,rom[0x1FFFA:0x2001A])
passed('Ordinary ROM boundary split')
g.close()
g=Genesis(a.core,a.rom,a.listing,a.output/'no-cd',a.pal,core_options={b'genesis_plus_gx_add_on':b'none'})
for _ in range(120):
	g.run()
	if g.core.m68k_get_reg(16) == g.s['MCD_Unavailable.halt']:
		break
else:
	raise AssertionError('Missing-CD guard not reached')
assert C.c_uint8.in_dll(g.core,'system_hw').value != 0x84
assert g.read('MCD_status') == 0 and not g.read('v_errortype')
g.run(2)
g.video.save(a.output/'no-cd'/'required.png')
g.close();passed('Missing CD hardware shows requirement screen before accessing CD RAM')
(a.output/'report.json').write_text(json.dumps({'pal':a.pal,'checks':checks,'stack_watermarks':stack_watermarks,'bios':'Zero-filled identification fixture, no Sega BIOS code executed','limits':'Emulation only; physical hardware/BIOS revisions untested. Stack watermarks cover the selected fixtures, not every possible call path.'},indent=2)+'\n')
