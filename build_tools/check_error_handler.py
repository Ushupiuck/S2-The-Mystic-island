#!/usr/bin/env python3
"""Inject an odd word read to validate the advanced handler and fault captures.

The RAM instruction is a deliberate test fault, never part of the built game.
"""
import argparse
import ctypes as C
import hashlib
import json
from pathlib import Path

from genesis_test_core import Genesis
from check_object_course import boot_level


def main():
	p = argparse.ArgumentParser(description=__doc__)
	for name in ('rom', 'listing', 'core', 'output'):
		p.add_argument('--'+name, type=Path, required=True)
	p.add_argument('--system-directory', type=Path)
	p.add_argument('--pal', action='store_true')
	a = p.parse_args()
	g = Genesis(a.core, a.rom, a.listing, a.output, a.pal,
		core_options={b'genesis_plus_gx_addr_error': b'enabled'},
		system_directory=a.system_directory)
	try:
		assert 'Genesis Plus GX' in g.emulator, 'requires Genesis Plus GX CPU exports'
		assert g.s.get('AdvancedHandler') == 1, 'build with the advanced handler enabled'
		boot_level(g, zone=0, player=0)
		# Disable interrupts, read a word from odd RAM, then loop if it failed to trap.
		g.write(0xFF0000, int('46FC2700303900FF000160FE', 16), 12)
		stack = g.core.m68k_get_reg(15) & 0xFFFFFF
		g.core.m68k_set_reg.argtypes = [C.c_uint, C.c_uint]
		g.core.m68k_set_reg(16, 0xFF0000)
		try:
			g.run(10)
		except AssertionError as error:
			assert error.args[0][0] == 'Emulated CPU exception', error
		else:
			raise AssertionError('deliberate address error escaped automatic capture')
		report = json.loads((a.output/'cpu-error.json').read_text())
		assert report['advanced'] and g.s['SampleDebugger'] <= report['handler_pc'] < g.s['EndOfRom']
		assert report['rom_sha256'] == hashlib.sha256(a.rom.read_bytes()).hexdigest()
		assert (a.output/'cpu-error.ram').stat().st_size == 65536
		assert (a.output/'cpu-error.state').stat().st_size == g.core.retro_serialize_size()
		assert (a.output/'cpu-error.png').is_file()
		state = (a.output/'cpu-error.state').read_bytes()
		g.restore(C.create_string_buffer(state, len(state)))
		g.check_exceptions = False  # deliberately remain in the handler to inspect its UI
		g.run(6)

		# The 68000's 14-byte address-error frame stores the access at SP+2
		# and exception PC at SP+10. Console code may freely reuse a4 afterward.
		assert (g.read(stack-12, 4), g.read(stack-4, 4)) == (0xFF0001, 0xFF000A)
		first_page = g.video.copy()
		g.video.save(a.output/'address-page.png')
		g.buttons = {8}  # C: current game state, including odd-address Sonic frame byte
		g.run(5)
		g.buttons = set()
		g.run(3)
		assert g.video.tobytes() != first_page.tobytes(), 'C did not open its game-state page'
		g.video.save(a.output/'game-state-page.png')
		g.buttons = {3}  # Start: redraw the original exception page
		g.run(5)
		g.buttons = set()
		g.run(3)
		assert g.video.tobytes() == first_page.tobytes(), 'C caused a nested fault or changed the original exception page'
		print('Forced address error captured with matching ROM hash, RAM and restorable state; C page preserves the original exception.')
	finally:
		g.close()


if __name__ == '__main__':
	main()
