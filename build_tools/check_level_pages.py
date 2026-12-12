#!/usr/bin/env python3
"""Exercise the title selector, Options, Level Select, and every four-act launch."""
from pathlib import Path
import argparse
import json
import struct
from convert_s1_ss_background import kosinski_plus_decode
from genesis_test_core import Genesis
from reorder_knuckles_assets import cue_tiles

p = argparse.ArgumentParser(description=__doc__)
for name in ('rom', 'listing', 'core', 'output'):
	p.add_argument('--' + name, type=Path, required=True)
p.add_argument('--pal', action='store_true')
p.add_argument('--system-directory', type=Path, help='Optional BIOS directory for Mode 1 checks')
args = p.parse_args()
g = Genesis(args.core, args.rom, args.listing, args.output, args.pal, system_directory=args.system_directory)
UP, DOWN, LEFT, RIGHT, A, B, C_BUTTON, START = 4, 5, 6, 7, 1, 0, 8, 3
PAGE, BONUS, SOUND, LAST = [g.s['LevelSelect_' + name + 'Item']
	for name in ('Page', 'Bonus', 'Sound', 'Blue')]
rom = args.rom.read_bytes()
font = kosinski_plus_decode(rom, g.s['Kosp_MenuFont'])[0]


def step(frames=1):
	for _ in range(frames):
		g.run()
		assert not g.read('v_errortype'), ('CPU exception', g.frame)


def press(button):
	g.buttons = {button}
	step()
	g.buttons = set()
	step(2)


def title():
	for _ in range(1800):
		step()
		if g.title_ready():
			return
	raise AssertionError('Title not reached')


def vram(start, length):
	return bytes(g.vram[(start+i)^1] for i in range(length))


def tile_at(row, column, plane='vram_fg'):
	start = g.s[plane]+row*128+column*2
	return int.from_bytes(vram(start, 2), 'big')


def expect_font(bank):
	start = g.s[bank]*32
	assert vram(start, len(font)) == font, bank


def expect_menu_art():
	assert vram(0, 32) == bytes(32), 'Menu blank tile was overwritten'
	expect_font('ArtTile_LevelSelect_MenuFont')


def expect_text(row, column, text, bank='ArtTile_LevelSelect_MenuFont'):
	actual = [tile_at(row,column+i)&0x7ff for i in range(len(text))]
	expected = [g.s[bank]+ord(c)-0x20 for c in text]
	assert actual == expected, (row, column, text, actual)


def expect_option(row, column, caption, selected):
	expect_text(row, column, caption)
	star = g.s['TitleMenu_Star'] if selected else 0
	assert tile_at(row,column-1) == star, (caption, 'left selection star')
	assert tile_at(row,column+len(caption)) == star, (caption, 'right selection star')


def enter_menu():
	g.enter_level_select()
	expect_menu_art()


def check_front_end():
	s = g.s
	width = len('PRESS START')
	column = (40-width)//2
	row = s['TitlePrompt_Row']
	for _ in range(70):
		if tile_at(row, column)&0x7ff == s['ArtTile_Title_MenuFont']+ord('P')-0x20:
			break
		step()
	else:
		raise AssertionError('The title prompt never appeared')
	expect_font('ArtTile_Title_MenuFont')
	expect_text(row, column, 'PRESS START', 'ArtTile_Title_MenuFont')
	assert not tile_at(row, column+width)&0x7ff
	scroll_base = s['vram_hscroll']
	for line in range(row*8, row*8+8):
		scroll = int.from_bytes(vram(scroll_base+line*4, 2), 'big')
		assert (column*8+scroll)*2+width*8 == 320, (line, scroll)
	g.video.save(args.output/'title-prompt.png')
	initial = g.save()

	# One held Start press can request the opening blip and show the selector.
	# Confirming the default box requires a fresh press.
	g.buttons = {START}
	requested = played = False
	for _ in range(100):
		step()
		requested |= (g.zram[s['zAbsVar.QueueToPlay']] == s['SndID_Blip']
			or g.zram[s['zAbsVar.SFXToPlay']] == s['SndID_Blip'])
		played |= bool(g.zram[s['zSFX_PSG3.PlaybackControl']] & 0x80)
	g.buttons = set()
	step(2)
	assert requested and played, 'Opening the selector did not play the menu blip'
	# The title keeps its own font. Only Options swaps to the menu bank.
	def title_rows(play, options, debug):
		for name, data in zip(('Play', 'Options', 'Debug'), (play, options, debug)):
			row = s['TitleMenu_'+name+'TitleRow']
			offset = s['TitleMenu_'+data]
			assert vram(s['vram_fg']+row*128+24, 32) == rom[offset:offset+32], data
	title_rows('PlaySelected', 'OptionsRow', 'BlankRow')
	g.video.save(args.output/'title-menu-locked.png')
	press(DOWN)
	title_rows('PlayRow', 'OptionsSelected', 'BlankRow')
	press(START)
	step(90)
	expect_menu_art()
	first, second, third = (s['TitleMenu_'+name+'Box'] for name in ('First', 'Second', 'Third'))
	expect_option(first+1, 15, 'DIFFICULTY', True)
	expect_option(second+2, 14, 'BLUE SPHERES', False)
	press(DOWN)
	press(DOWN)
	expect_option(third+1, 15, 'SOUND TEST', True)
	press(LEFT)
	expect_text(third+3, 18, f"{s['SoundTest_MaxID']:03X}")
	press(RIGHT)
	press(RIGHT)
	expect_text(third+3, 18, '001')
	press(C_BUTTON)
	assert not g.read('f_debugcheat')
	g.video.save(args.output/'title-options.png')
	press(B)
	title()
	g.restore(initial)
	press(START)
	press(START)
	wait_level(s['id_GHZ'], 0)
	assert g.read('Player_mode', 2) == s['PlayerMode_SonicAndTails']
	g.restore(initial)

	for button in (UP, DOWN, DOWN, DOWN, DOWN, UP):
		press(button)
	assert g.read('f_levselcheat') and not g.read('f_debugcheat')
	press(START)
	press(UP)
	title_rows('BlankRow', 'BlankRow', 'DebugSelected')
	g.video.save(args.output/'title-menu-unlocked.png')
	press(DOWN)
	title_rows('PlaySelected', 'OptionsRow', 'BlankRow')
	press(B)
	title()
	assert g.read('f_levselcheat')
	enter_menu()
	print('Title prompt, blip, star brackets, Options, single player and real Level Select unlock pass.', flush=True)


def item(expected):
	assert g.read('v_levselitem', 2) == expected, (g.read('v_levselitem', 2), expected)


def change_page():
	for _ in range(PAGE):
		press(DOWN)
	press(START)
	for _ in range(PAGE):
		press(UP)


def wait_level(zone, act):
	for _ in range(700):
		step()
		if g.read('v_vbla_routine', 2) == g.s['Vint_Level'] and g.read('f_timecount') and g.read('v_gamemode', 2) == g.s['Level']:
			assert g.read('Current_ZoneAndAct', 2) == zone * 256 + act
			return
	raise AssertionError((zone, act, 'Level boot timed out'))


title()
cd_status = g.read("MCD_status")
if args.system_directory:
	assert cd_status == 1, "Mode 1 bootstrap failed"
check_front_end()
item(0)
expect_text(1, 1, 'TWILIGHT HILL')
for row, text in ((22, 'NEXT'), (23, 'BONUS STAGE'), (24, 'SOUND TEST'), (25, '00 SONIC AND TAILS')):
	expect_text(row, 1, text)
menu = g.save()

# Up/Down must visit all 32 acts column-first, then each option, on both pages.
for page in (0, 0x100):
	g.restore(menu)
	if page:
		change_page()
		expect_text(1, 1, 'SCRAP MADNESS')
		expect_text(22, 1, 'PREVIOUS')
	expect_menu_art()
	item(page)
	for selected in range(1, LAST + 2):
		press(DOWN)
		item(page | (selected % (LAST + 1)))
	for selected in range(LAST, -1, -1):
		press(UP)
		item(page | selected)
	for _ in range(15):
		press(DOWN)
	press(RIGHT); item(page | 31)
	press(LEFT); item(page | 15)
	press(DOWN); item(page | 16)
print('Both pages: vertical cycles, wrap, column boundary and horizontal navigation pass.', flush=True)

# Preserve the existing held-direction repeat cadence.
g.restore(menu)
g.buttons = {DOWN}
step(); item(1)
step(11); item(1)
step(); item(2)
g.buttons = set()
step(2)
g.restore(menu)
for mode, label in ((1, '01 SONIC'), (2, '02 TAILS'), (3, '03 KNUCKLES'),
		(4, '04 KNUCKLES AND TAILS'), (0, '00 SONIC AND TAILS')):
	press(C_BUTTON)
	assert g.read('Player_mode', 2) == mode
	expect_text(25, 1, label)
	if mode in (2, 3, 4):
		g.video.save(args.output / f'player-{mode}-label.png')
	if mode in (3, 4):
		selected = g.save()
		press(START)
		wait_level(g.s['id_GHZ'], 0)
		step(90)
		assert g.get('v_player', 'code') == g.s['Obj01']
		assert g.get('v_player', 'character_id') == g.s['CharacterID_Knuckles']
		assert g.get('v_player2', 'code') == (g.s['Obj02'] if mode == 4 else 0)
		for buttons, count in (({RIGHT}, 28), ({RIGHT, C_BUTTON}, 7), ({RIGHT}, 7), ({RIGHT, C_BUTTON}, 20)):
			g.buttons = buttons
			step(count)
		assert g.get('v_player', 'knuckles_glide_flag') == g.s['Knuckles_Gliding']
		assert g.get('v_player', 'obFrame') == g.s['KnucklesFrame_Glide']
		g.video.save(args.output / f'player-{mode}-glide.png')
		g.restore(selected)
for button in (A, B, C_BUTTON, START):
	g.restore(menu)
	for _ in range(PAGE):
		press(DOWN)
	press(button); item(0x100 | PAGE)
	press(button); item(PAGE)

# Test all three-digit IDs and wrapping at the configured sound-test limit.
g.restore(menu)
for _ in range(LAST+1-SOUND):
	press(UP)
item(SOUND)
sound_count=g.s['SoundTest_MaxID']+1
for sound in range(sound_count):
	g.write('v_levselsound', sound, 2)
	press(A)
	assert g.read('v_levselsound', 2) == ((sound + 0x10) % sound_count), sound
	item(SOUND)
g.write('v_levselsound', 0, 2)
press(LEFT)
assert g.read('v_levselsound', 2) == sound_count-1
press(RIGHT)
assert g.read('v_levselsound', 2) == 0
zram = g.zram
playing = g.s['zSongFM1.PlaybackControl']
for button in (B, C_BUTTON, START):
	g.write('v_levselsound', g.s['CmdID_Stop'], 2)
	press(B); step(30)
	assert not zram[playing] & 0x80
	g.write('v_levselsound', 0xF6, 2)
	press(A); step(15)
	assert g.read('v_levselsound', 2) == 0x106
	assert not zram[playing] & 0x80, 'A played the sound instead of only changing its ID'
	g.write('v_levselsound', g.s['MusID_ALZ'], 2)
	press(button); step(30)
	assert zram[playing] & 0x80, ('Sound did not play', button)
	item(SOUND)
	assert g.read('Player_mode', 2) == 0
g.video.save(args.output / 'page-1.png')
print(f'All {sound_count} A increments, +/-1 wrap, B/C/Start playback and numbered characters pass.', flush=True)

# Exit actual levels through pause+A, then check the rendered menu after return.
returns = []
for zone, act in ((4, 1), (8, 1)):
	g.restore(menu)
	if zone >= 8:
		change_page()
	selected = (zone // 8) * 256 + (zone % 8) * 4 + act
	for _ in range(selected & 0xFF):
		press(DOWN)
	item(selected)
	press(START)
	wait_level(zone, act)
	g.write('f_slomocheat', 1)
	press(START)
	assert g.read('f_pause', 2) == 1
	press(A)
	title()
	enter_menu()
	item(selected)
	returns.append({'zone': zone, 'act': act + 1, 'selection': selected})
	if zone >= 8:
		expect_text(1, 1, 'SCRAP MADNESS')
		g.video.save(args.output / 'page-2-return.png')
print('Level -> title -> menu preserves the selected page and act on both pages.', flush=True)

# The moved special-stage option must still enter the real stage.
g.restore(menu)
for _ in range(LAST+1-BONUS):
	press(UP)
item(BONUS)
g.write('Player_mode', 4, 2)
press(START)
for _ in range(800):
	step()
	if g.read('v_vbla_routine', 2) == g.s['Vint_S1SS']:
		break
else:
	raise AssertionError('Special stage did not start')
item(BONUS)
step(6)
# The first VBlank after a new pose may still display the preceding DMA.
art = g.s['Art_SpecialStageKnuckles']
dplc = rom[g.s['DPLC_SpecialStageKnuckles']:]
poses = {f: b''.join(rom[art+32*t:art+32*(t+1)] for t in cue_tiles(dplc, f))
	for f in range(0x3D, 0x42)}
seen = set()
for _ in range(180):
	before = g.read('Sonic_LastLoadedDPLC')
	step()
	assert g.get('v_player', 'obMap', 4) == g.s['Map_Knuckles']
	seen.add(g.get('v_player', 'obFrame'))
	assert any(vram(g.s['ArtTile_Sonic']*32, len(poses[f])) == poses[f]
		for f in (before, g.read('Sonic_LastLoadedDPLC')) if f in poses)
assert seen == poses.keys()
checks = []
cd_chunks = g.s['Chunk_Table'] == 0x426000
free_start = g.s.get('Free_RAM_Start', 0) & 0xFFFF
free_end = g.s['Free_RAM_End'] & 0xFFFF
free_canary = bytes((i * 37 + 19) & 255 for i in range(free_end-free_start))
for zone in range(16):
	for act in range(4):
		g.restore(menu)
		if cd_chunks:
			g.ram[free_start:free_end] = free_canary
			if 'Player_Art_Buffer_Start' in g.s:
				start = g.s['Player_Art_Buffer_Start'] & 0xFFFF
				end = g.s['Player_Art_Buffer_End'] & 0xFFFF
				g.ram[start:end] = bytes([0xA5]) * (end-start)
		selected = (zone // 8) * 256 + (zone % 8) * 4 + act
		g.write('v_levselitem', selected, 2)
		press(START)
		wait_level(zone, act)
		for frame in range(90):
			step()
			assert g.get('v_player','obRoutine') < 6, (zone,act,frame,'death during idle level entry')
		item(selected)
		if cd_chunks:
			header = g.s['LevelArtPointers'] + (zone * 4 + act) * 12
			source = struct.unpack_from('>I', rom, header + 8)[0] & 0xFFFFFF
			expected = kosinski_plus_decode(rom[source:])[0]
			actual = bytes(g.read(g.s['Chunk_Table'] + i) for i in range(len(expected)))
			assert actual == expected, (zone, act, 'CD chunks differ from decompressed ROM')
			assert bytes(g.ram[free_start:free_end]) == free_canary, (zone, act, 'freed MD RAM was touched')
			if 'Player_Art_Buffer_Start' in g.s:
				for label, name in [('Art_Shield', 'Shield.unc'), ('Art_Invincibility', 'Invincibility.unc'), ('Art_Ring', 'Ring.bin')]:
					data = (Path(__file__).resolve().parents[1] / 'art/uncompressed' / name).read_bytes()
					assert bytes(g.read(g.s[label]+i) for i in range(len(data))) == data, (zone, act, label)
		assert g.read("MCD_status") == cd_status
		checks.append({'zone': zone, 'act': act + 1, 'passed': True})
	print('Four-act launch checks passed for zone ' + str(zone), flush=True)
print('Menu controls, layout, sound, return memory, special stage and all 64 act boots pass.', flush=True)
(args.output / 'report.json').write_text(json.dumps({'pal': args.pal, 'return_memory': returns, 'checks': checks}, indent=2) + '\n')
g.close()
