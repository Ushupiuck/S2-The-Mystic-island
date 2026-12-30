#!/usr/bin/env python3
"""Build a disposable LZ2 object course without changing the gameplay sources.

The course uses real S3 placements, the real manager, renderer and PLC queues.
Only this copied build gets a flat floor, the course placements/art banks, and
an execution recorder in free RAM. Run with --output /absolute/path, then
check_object_course.py. Add --keep-source to inspect the instrumented copy.
"""
from pathlib import Path
import argparse
import json
import re
import shutil
import struct
import subprocess
import sys
import tempfile

import asm_listing

ROOT = Path(__file__).resolve().parent.parent
COURSE = ROOT / 'build_tools/object_course.json'


def replace_once(text, before, after):
	if text.count(before) != 1:
		raise ValueError(f'Course hook changed: {before[:100]!r}')
	return text.replace(before, after, 1)


def instrument_entries(root):
	"""Record dispatch through one cached hook, preserving object code layout."""
	p = root/'md-main.asm'
	text = p.read_text()
	before = '\t\tmovea.l\td0,a1\n\t\tjsr\t(a1)'
	assert text.count(before)==2, 'Review ordinary and touch dispatch hooks'
	text = text.replace(before, '\t\tjsr\t(ObjectTest_RecordExecution).l\n'+before)
	# Experimental dispatches ordinary active slots through this unrolled
	# macro. Record after selecting a0, before the pointer load restores CCR.
	live = '\t\tlea\t(slotaddr).w,a0\n'
	if 'RunLiveObjectSlot macro' in text:
		text = replace_once(text, live, live+'\t\tjsr\t(ObjectTest_RecordExecution).l\n')
	# The extra call pushes the dense fallback out of short-branch range.
	text = replace_once(text, 'bmi.s\tRunTouchObject_RunDense', 'bmi.w\tRunTouchObject_RunDense')
	p.write_text(text, newline='\r\n')


def generate(root, banks):
	records = []
	asm = ["; Generated test-only LZ2 course. Not included by normal builds.",
			"ObjectTest_Executed = Free_RAM_Start",
			"ObjectTest_Bank = ObjectTest_Executed+$100",
			"ObjectTest_Active = ObjectTest_Bank+1",
			"ObjectTest_Enable = ObjectTest_Bank+2",
			"ObjectTest_LastCode = ObjectTest_Executed+$104",
			"ObjectTest_StorageEnd = ObjectTest_LastCode+(v_objspace_end-v_objspace)/object_size*4",
			"\tif ObjectTest_StorageEnd>Free_RAM_End",
			"\t\tfatal \"Object course coverage exceeds the free RAM area.\"",
			"\tendif",
			"ObjectTest_FloorY = $500",
			"ObjectTest_Initialize:",
			"\tmove.b #1,(ObjectTest_Active).l",
			"\tmove.b #1,(ObjectTest_Enable).l",
			"\tmove.b #$FF,(ObjectTest_Bank).l",
			"\trts",
			"ObjectTest_Dynamic:",
			"\ttst.b (ObjectTest_Enable).l",
			"\tbeq.s .return",
			"\tmove.w (Camera_X_pos).w,d0",
			"\tlsr.w #8,d0",
			"\tlsr.w #2,d0 ; $400 bytes of horizontal course per art bank",
			"\tandi.w #$F,d0",
			"\tcmp.b (ObjectTest_Bank).l,d0",
			"\tbeq.s .return",
			"\tmove.b d0,(ObjectTest_Bank).l",
			"\tlsl.w #2,d0",
			"\tmove.l d0,-(sp)",
			"\tjsr (ClearPLC).l",
			"\tmove.l (sp),d0 ; ClearPLC's DBF leaves d0.w = $FFFF",
			"\tlea ObjectTest_NemLists(pc),a1",
			"\tmovea.l (a1,d0.w),a1",
			"\tbsr.w ObjectTest_LoadNem",
			"\tmove.l (sp)+,d0",
			"\tlea ObjectTest_KosLists(pc),a1",
			"\tmovea.l (a1,d0.w),a6",
			"\tjsr (QuickKosPLC).l",
			"\tmoveq #0,d0",
			"\tmove.b (ObjectTest_Bank).l,d0",
			"\tlsl.w #2,d0",
			"\tlea ObjectTest_RawLists(pc),a1",
			"\tmovea.l (a1,d0.w),a4",
			".raw: move.l (a4)+,d1",
			"\tbeq.s .return",
			"\tmove.w (a4)+,d2",
			"\tmove.w (a4)+,d3",
			"\tjsr (QueueDMATransfer).l",
			"\tbra.s .raw",
			".return: rts",
			"ObjectTest_LoadNem:",
			"\tmovem.l a1-a2,-(sp) ; Raw is the tail entry after LoadPLC's save",
			"\tjmp (LoadPLC_Raw).l"]
	asm.extend([
			'ObjectTest_RecordExecution:',
			'\tmove.w sr,-(sp)',
			'\tmovem.l d0-d2/a1-a2,-(sp)',
			'\tmoveq #0,d0',
			'\tmove.w a0,d0',
			'\tsubi.w #v_objspace&$FFFF,d0',
			'\tcmpi.w #v_objspace_end-v_objspace,d0',
			'\tbhs.s .done',
			'\tdivu.w #object_size,d0',
			'\tswap d0',
			'\ttst.w d0',
			'\tbne.s .done',
			'\tswap d0',
			'\tlsl.w #2,d0',
			'\tlea (ObjectTest_LastCode).l,a2',
			'\tmove.l code(a0),d1',
			'\tcmp.l (a2,d0.w),d1',
			'\tbeq.s .done',
			'\tmove.l d1,(a2,d0.w)',
			'\tcmpi.l #ObjNull,d1',
			'\tbeq.s .done',
			'\tlea (Obj_Index).l,a1',
			'\tlea (ObjectTest_Executed).l,a2',
			'\tmoveq #0,d0',
			'\tmove.w #256-1,d2',
			'.next:',
			'\tcmp.l (a1)+,d1',
			'\tbne.s .advance',
			'\tst (a2,d0.w)',
			'.advance:',
			'\taddq.w #1,d0',
			'\tdbf d2,.next',
			'.done:',
			'\tmovem.l (sp)+,d0-d2/a1-a2',
			'\tmove.w (sp)+,ccr',
			'\trts',
	])
	for fmt in ('Nem', 'Kos', 'Raw'):
		asm.append(f'ObjectTest_{fmt}Lists:')
		asm.extend(f'\tdc.l ObjectTest_{fmt}{i}' for i in range(16))
	for i, bank in enumerate(banks):
		base = i * 0x400
		for obj in bank['objects']:
			y = obj.get('y', 0x4C0) | obj.get('flags', 0)
			x = base + obj['x']
			records.append((x, y, int(obj['id'], 16), obj.get('subtype', 0)))
			obj.update(bank=i, world_x=x, world_y=y & 0xFFF, index=len(records)-1)
		for fmt in ('Nem', 'Kos', 'Raw'):
			entries = [a for a in bank.get('art', []) if a[0] == fmt.lower()]
			asm.append(f'ObjectTest_{fmt}{i}:')
			if fmt == 'Nem':
				asm.append(f'\tdc.w {len(entries)-1}')
				asm.extend(f'\tplcm {a[1]},{a[2]}' for a in entries)
			elif fmt == 'Kos':
				asm.append(f'\tdc.w {len(entries)-1}')
				asm.extend(f'\tdc.l {a[1]}\n\tdc.w ({a[2]})*32' for a in entries)
			else:
				asm.extend(f'\tdc.l {a[1]}\n\tdc.w ({a[2]})*32,{a[3]}/2' for a in entries)
				asm.append('\tdc.l 0')
	placements = ['ObjectTest_Placements:']
	placements.extend(f'\tdc.w ${x:04X},${y:04X}\n\tdc.b ${oid:02X},ObjectTime_All\n\tdc.w ${sub:04X}'
						for x,y,oid,sub in sorted(records))
	placements.append('\tdc.w $FFFF,0,0,0')
	(root / '_inc/Object Test Placements.asm').write_text('\n'.join(placements)+'\n', newline='\r\n')
	asm.extend([
				'ObjectTest_LZArt: binclude "art/kosinski/level/8x8 - LZ.unc"',
				'ObjectTest_GHZArt: binclude "art/kosinski/level/8x8 - GHZ.unc"',
				'ObjectTest_CPZArt: binclude "art/kosinski/level/8x8 - CPZ.unc"',
				'\teven'])
	(root / '_inc/Object Test Course.asm').write_text('\n'.join(asm)+'\n', newline='\r\n')
	return banks


def main():
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument('--output', required=True, type=Path)
	parser.add_argument('--keep-source', action='store_true',
			help='Keep the instrumented checkout under a new source directory')
	args = parser.parse_args()
	output = args.output.resolve()
	if output == ROOT or ROOT in output.parents:
		parser.error('--output must be outside the checkout (the builder copies it)')
	output.mkdir(parents=True, exist_ok=True)
	if args.keep_source:
		root = output/'source'
		if root.exists():
			parser.error(f'{root} already exists. Choose a fresh output directory to keep the source.')
		build(output, root)
	else:
		with tempfile.TemporaryDirectory(prefix='course-', dir=output) as work:
			build(output, Path(work))


def build(output, root):
	shutil.copytree(ROOT, root, dirs_exist_ok=True, ignore=shutil.ignore_patterns(
		'.git', 'test-results', '*.lst', 's2built*.bin', '*-pass.bin', '__pycache__'))
	banks = generate(root, json.loads(COURSE.read_text())['banks'])
	# Prepare real CD decoder inputs; MD staging is not resident terrain.
	from level_layout import save
	from convert_s1_ss_background import kosinski_plus_decode, kosinski_plus
	fg = [[255 if y >= 10 else 0 for _ in range(128)] for y in range(16)]
	for path in (root/'level/layout').rglob('LZ_2.kosp'):
		save(path, fg, [[0]])
	path = root/'mappings/128x128/LZ.kosp'
	chunks = bytearray(kosinski_plus_decode(path.read_bytes())[0])
	chunks.extend(bytes(max(0,32768-len(chunks))))
	chunks[:128] = bytes(128)
	chunks[255*128:256*128] = bytes.fromhex('F001')*64
	path.write_bytes(kosinski_plus(bytes(chunks)))
	path.with_suffix('.unc').write_bytes(chunks)
	mainfile = root/'md-main.asm'
	source = mainfile.read_text()
	source = replace_once(source, 'LevelLayoutLoad:\n', 'LevelLayoutLoad:\n'
		'\t\tcmpi.w #$0101,(Current_ZoneAndAct).w\n'
		'\t\tbne.s +\n\t\tjsr (ObjectTest_Initialize).l\n+\n')
	source = replace_once(source, 'DynResize_LZ2:\n\t\trts',
							'DynResize_LZ2:\n\t\tjmp (ObjectTest_Dynamic).l')
	source = replace_once(source, 'ObjPos_LZ2:\tObjectLayoutFile "level/objects/LZ_2.bin"',
							'ObjPos_LZ2:\tinclude "_inc/Object Test Placements.asm"')
	source = replace_once(source, 'RingPos_LZ2:\tbinclude\t"level/rings/LZ_2.bin"',
							'RingPos_LZ2:\tdc.w RingLayout_End,0')
	source = replace_once(source, '\t\tbinclude\t"startpos/LZ_2.bin"\t; LZ2',
							'\t\tdc.w $80,$4ED\t; test-course LZ2')
	# The compressed span table tests defined(label) as it is assembled.
	# Both course-only Nemesis inputs must already have labels at that point.
	table = '\t\tinclude "_definitions/Compressed Assets.asm"'
	source = replace_once(source, table,
		'ObjectTest_DoorArt: binclude "build_tools/object_course_art/door.nem"\n\t\teven\n'
		'ObjectTest_FloorArt: binclude "build_tools/object_course_art/floor.nem"\n\t\teven\n'+table)
	source = replace_once(source, 'EndOfRom:\n',
							'\t\tinclude "_inc/Object Test Course.asm"\nEndOfRom:\n')
	mainfile.write_text(source, newline='\r\n')
	instrument_entries(root)
	for original in (ROOT/'objects').rglob('*.asm'):
		assert original.read_bytes()==(root/original.relative_to(ROOT)).read_bytes(), original
	# These prototype water enemies still use old banks which overlap today's
	# universal assets. Relocate their art only in the disposable course ROM.
	constants = root/'_definitions/s2.constants.asm'
	text = constants.read_text()
	for symbol, value in [('ArtTile_BFish', '$400'), ('ArtTile_Aquis', '$350'),
							('ArtTile_Aquis_Child', '$390'), ('ArtTile_Octus','$440'),
							('ArtTile_Splats','$418')]:
		text, count = re.subn(r'('+symbol+r':\s*equ\s+)[^;\n]+',r'\g<1>'+value+' ',text)
		assert count == 1, symbol
	constants.write_text(text, newline='\r\n')
	# The copy excludes all existing build outputs. Let the normal build
	# select its host tools and keep assembler, symbols and header in sync.
	# Rename only the completed pair exported from this disposable checkout.
	if sys.platform == 'win32':
		lua = str(root/'build_tools/lua/lua.exe')
	else:
		lua = shutil.which('lua5.4') or shutil.which('lua') or shutil.which('texlua')
		if not lua:
			raise SystemExit('Install Lua 5.4 or texlua for the disposable build')
	with (output/'build.log').open('wb') as log:
		result = subprocess.run([lua, 'build.lua'], cwd=root, stdout=log, stderr=subprocess.STDOUT)
	rom = root/'s2built.bin'
	listing = root/'md-main.lst'
	if result.returncode or not listing.exists() or not rom.exists():
		raise SystemExit(f'Build failed. See {output}/build.log')
	symbols = asm_listing.symbols(listing, require_table=True)
	image = rom.read_bytes()
	expected=b''.join(struct.pack('>HHBBH',o['world_x'],o.get('y',0x4C0)|o.get('flags',0),
						int(o['id'],16),0xE0,o.get('subtype',0)) for b in banks for o in b['objects'])+bytes.fromhex('FFFF000000000000')
	spans = dict(struct.iter_unpack('>II', image[symbols['MCD_CompressedAssets']:symbols['MCD_CompressedAssets_End']]))
	for kind in ('Door', 'Floor'):
		start = symbols[f'ObjectTest_{kind}Art']
		size = (root/f'build_tools/object_course_art/{kind.lower()}.nem').stat().st_size
		assert spans.get(start) == start+size, f'{kind} missing from the course CD decompressor table'
	base=symbols['ObjPos_LZ2']
	assert image[base:base+len(expected)]==expected,'Built ROM does not match course placements'
	assert len(image)>=symbols['EndOfRom'],'Built ROM does not match its listing extent'
	shutil.copyfile(rom, output/'object-course.bin')
	shutil.copyfile(listing, output/'object-course.lst')
	(output/'course.json').write_text(json.dumps({'banks':banks},indent=2)+'\n', newline='\r\n')
	print(f'Object course: {output}/object-course.bin ({sum(len(b["objects"]) for b in banks)} placements)')


if __name__ == '__main__':
	main()
