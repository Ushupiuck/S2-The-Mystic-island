#!/usr/bin/env python3
"""Compare CD placement replies/state and executor cycles in Genesis Plus GX.

Inputs, free-slot snapshots and call/return boundaries are staged. The actual
CD instructions and self-modifying writes execute unchanged. Costs exclude
the MD transport, terrain drawing, frame scheduling and any real bus contention.
"""
import argparse
import ctypes as C
import json
from pathlib import Path
import struct

import asm_listing
from check_caterkiller import CpuPrefix
from check_object_course import boot_level
from genesis_test_core import Genesis
from object_layout import encode, TERMINATOR

ROOT = Path(__file__).resolve().parents[1]


class Executor:
	def __init__(self, a, rom, listing, output):
		self.g = g = Genesis(a.core, rom, listing, output, a.pal, system_directory=a.system_directory)
		boot_level(g, zone=0, act=0)
		self.initial = g.save()
		self.prg, self.word = (g.memory_domains[name] for name in ('PRGRAM', 'WORDRAM'))
		self.main, self.sub = (CpuPrefix.in_dll(g.core, name) for name in ('m68k', 's68k'))
		self.gate = (C.c_uint8*512).from_address(C.addressof(self.prg)+0x102000)
		g.core.s68k_set_reg.argtypes = [C.c_int, C.c_uint]
		g.core.s68k_get_reg.argtypes = [C.c_int]
		g.core.s68k_get_reg.restype = C.c_uint
		g.core.s68k_run.argtypes = [C.c_uint]
		self.stop, self.stack = g.s['MCD_SubStack_Top']-32, g.s['MCD_SubStack_Top']-4
		# Use the core's normal main-CPU Gate Array write handler to grant
		# Word RAM. Its map/ownership effects are outside the timed executor.
		self.give_word = C.CFUNCTYPE(None, C.c_uint, C.c_uint)(self.main.map[0xA1].write8)

	def write(self, name, value, size=1):
		address = self.g.s[name] if isinstance(name, str) else name
		data = value if isinstance(value, bytes) else value.to_bytes(size, 'big')
		if address >= 0xFF8000:
			memory, base = self.gate, address-0xFF8000
		else:
			memory = self.prg if address < 0x80000 else self.word
			base = address if address < 0x80000 else address-0x80000
		for i, byte in enumerate(data):
			memory[(base+i)^1] = byte

	def read(self, name, size):
		address = self.g.s[name] if isinstance(name, str) else name
		if address >= 0xFF8000:
			memory, base = self.gate, address-0xFF8000
		else:
			memory = self.prg if address < 0x80000 else self.word
			base = address if address < 0x80000 else address-0x80000
		if size == 2 and not base & 1:
			return bytes((memory[base+1], memory[base]))
		return Genesis.read_bus_bytes(memory, base, size)

	def word_to_cd(self):
		self.main.cycles = self.sub.cycles = 0
		self.main.end = 0xFFFFFFFF
		self.give_word(0xA12003, (self.gate[3^1] & 0xC0) | 2)
		assert self.sub.map[8].read16 is None, 'Word RAM was not granted to CD'

	def act(self, label):
		g = self.g
		g.core.s68k_pulse_reset()
		self.main.cycles = self.sub.cycles = 0
		self.main.end = 0xFFFFFFFF
		for cpu in (self.main, self.sub):
			for i in range(3):
				cpu.poll[i] = 0
		self.write(self.stack, self.stop, 4)
		self.write(self.stop, b'\x60\xFE')
		for reg, value in ((17, 0x2700), (15, self.stack), (16, g.s[label])):
			g.core.s68k_set_reg(reg, value)
		camera_reads = 0
		for _ in range(200000):
			pc = g.core.s68k_get_reg(16)
			if pc == self.stop:
				assert g.core.s68k_get_reg(15) == self.stack+4
				assert self.sub.cycles % 4 == 0
				return dict(cycles=self.sub.cycles//4, camera_reads=camera_reads)
			op = int.from_bytes(self.read(pc, 2), 'big')
			if op & 0xF1FF == 0x3039:  # MOVE.W (abs.l),Dn
				address = int.from_bytes(self.read(pc+2, 4), 'big')
				camera_reads += address in (g.s['MCD_TerrainCamera_Sub'], g.s['MCD_TerrainCamera_Sub']+4)
			g.core.s68k_run(self.sub.cycles+1)
		raise AssertionError((label, hex(g.core.s68k_get_reg(16))))

	def load(self, rows, keep=False):
		blob = TERMINATOR+encode(rows)
		self.word_to_cd()
		self.write('MCD_TerrainStage_Sub', blob)
		self.write('MCD_SubMainArgument', len(blob), 2)
		self.write('MCD_SubMainCommand', (int(keep)<<8)|self.g.s['MCD_CommandObjectsLoad'], 2)
		self.act('MCD_SubObjectsLoad')
		self.word_to_cd()

	def frame(self, x, y, era, wrap, free, enabled=True):
		s = self.g.s
		self.write('MCD_TerrainCamera_Sub', x, 2)
		self.write(s['MCD_TerrainCamera_Sub']+4, y, 2)
		self.write('MCD_ObjectFrameMinY_Sub', 0xFF00 if wrap else 0, 2)
		self.write('MCD_ObjectFrameTimeZone_Sub', era)
		self.write('MCD_ObjectFrameEnabled_Sub', int(enabled))
		assert 0 <= free <= s['MCD_ObjectSlotCount']
		bits = ((1 << free)-1).to_bytes(s['MCD_ObjectSlotBytes'], 'little')
		self.write('MCD_ObjectFrameSlots_Sub', bits)
		cost = self.act('MCD_SubObjectsFrame')
		count = int.from_bytes(self.read('MCD_ObjectReply_Sub', 2), 'big')
		assert count <= free
		reply = self.read('MCD_ObjectReply_Sub', 4+count*s['MCD_ObjectSpawnSize'])
		state = self.read('MCD_ObjectRespawn_Sub', s['MCD_ObjectPlacementCount']*s['MCD_ObjectTimeCount'])
		if enabled and 'MCD_SubObjects_Main.compare_x' in s:
			for label, expected, size in (
					('MCD_SubObjects_Main.compare_x', x & 0xFF80, 2),
					('MCD_SubObjects_CheckY.previous_y', y & 0xFF80, 2),
					('MCD_SubObjects_LoadInRange.time_mask', (0x40, 0x20, 0x80, 0x80)[era], 1),
					('MCD_SubObjects_LoadWrapped.time_mask', (0x40, 0x20, 0x80, 0x80)[era], 1)):
				opcode = int.from_bytes(self.read(s[label], 2), 'big')
				assert opcode == (0x0C46 if label.endswith('compare_x') else 0x0441 if size == 2 else 0x0201), (label, hex(opcode))
				actual = int.from_bytes(self.read(s[label]+(2 if size == 2 else 3), size), 'big')
				assert actual == expected, (label, actual, expected)
		return cost, (reply, state)

	def close(self):
		# Return the complete machine to its valid saved frame before teardown.
		self.g.restore(self.initial)
		self.g.close()


def run(a, rom, listing, name, capacity):
	e = Executor(a, rom, listing, a.output/name)
	result, costs = [], []
	# Dense mixed-era rows also carry full IDs, word subtypes, flips, bypass-Y
	# placements and platform mount bits. The old ROM is an independent oracle.
	rows = []
	for i in range(384):
		x, y = (i//12)*128, (i % 12)*128
		y |= (i % 4)<<13
		if i % 19 == 0:
			y |= 0x8000
		rows.append((x, y, 0x18 if i % 3 == 0 else 0xFE,
			(0x20, 0x40, 0x80, 0xE0)[i % 4] | (i % 32), 0xA500 | i))
	path = ((0, 0), (128, 0), (256, 128), (512, 256), (768, 384),
		(2048, 1536), (1920, 1920), (256, 0), (0, 1920), (0, 1792), (0, 640))
	try:
		for wrap in (False, True):
			e.load(rows)
			for era in (0, 1, 2, 3, 0, 2, 1, 3):
				for i, (x, y) in enumerate(path):
					free = (0, min(3, capacity), capacity, (capacity+1)//2)[i % 4]
					cost, reply = e.frame(x, y, era, wrap, free)
					result.append(reply)
					costs.append(dict(wrap=wrap, era=era, x=x, y=y, free=free, **cost))
				# An unchanged camera must still retry a pool that just acquired space.
				for free in (0, capacity):
					cost, reply = e.frame(x, y, era, wrap, free)
					result.append(reply)
					costs.append(dict(wrap=wrap, era=era, x=x, y=y, free=free, retry=True, **cost))
				# Disabled jobs must retain replies/state and patched operands even
				# when their unused snapshot contains another camera/era.
				cost, reply = e.frame(x+128, y+128, (era+1) % 4, wrap, capacity, enabled=False)
				result.append(reply)
				costs.append(dict(wrap=wrap, era=era, disabled=True, **cost))
				if era == 2:
					e.load(rows, keep=True)
			# Wrap permissions are a current-frame input, not a level-long patch.
			for x, y, era, live_wrap in ((256, 0, 0, True), (384, 1920, 1, False),
					(256, 1920, 1, True), (128, 0, 3, False)):
				cost, reply = e.frame(x, y, era, live_wrap, capacity)
				result.append(reply)
				costs.append(dict(wrap=live_wrap, era=era, wrap_change=True, **cost))
		return result, costs
	finally:
		e.close()


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--core', type=Path, required=True)
	p.add_argument('--system-directory', type=Path)
	p.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	p.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	p.add_argument('--before-rom', type=Path)
	p.add_argument('--before-listing', type=Path)
	p.add_argument('--pal', action='store_true')
	p.add_argument('--output', type=Path, required=True)
	a = p.parse_args()
	if bool(a.before_rom) != bool(a.before_listing):
		p.error('Supply both --before-rom and --before-listing')
	a.output.mkdir(parents=True, exist_ok=True)
	# Feed both executors identical snapshots even across a reserved-slot change.
	capacity = asm_listing.symbols(a.listing)['MCD_ObjectSlotCount']
	if a.before_listing:
		capacity = min(capacity, asm_listing.symbols(a.before_listing)['MCD_ObjectSlotCount'])
	current, costs = run(a, a.rom, a.listing, 'current', capacity)
	report = dict(frames=len(current), cycles=sum(row['cycles'] for row in costs), costs=costs,
		scope='CD executor only; staged inputs; excludes transport/frame scheduling/bus contention')
	if a.before_rom:
		previous, old_costs = run(a, a.before_rom, a.before_listing, 'before', capacity)
		assert current == previous, 'Placement replies or persistent state differ from the original loader'
		old_total = sum(row['cycles'] for row in old_costs)
		report.update(reference_cycles=old_total, cycles_saved=old_total-report['cycles'],
			camera_reads=sum(row['camera_reads'] for row in costs),
			reference_camera_reads=sum(row['camera_reads'] for row in old_costs), reference_costs=old_costs)
		if report['cycles_saved'] <= 0:
			raise SystemExit(f"Placement replies and state match, but the executor must use fewer "
							 f"cycles than the reference (before {old_total}, current {report['cycles']}).")
	(a.output/'report.json').write_bytes((json.dumps(report, indent=2)+'\n').replace('\n', '\r\n').encode())
	print(json.dumps({key: value for key, value in report.items() if key not in ('costs', 'reference_costs')}))


if __name__ == '__main__':
	main()
