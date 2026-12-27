#!/usr/bin/env python3
"""Check Debug HUD switching and real monitor-inflicted recoil/death in GX.

Fixtures only place the hazard and position the player. The collision,
damage, button handling, Debug entry and restoration use the real ROM code.
"""
from pathlib import Path
import argparse
import json
import struct

from genesis_test_core import Genesis
from check_object_course import boot_level
from check_companion_followup import place, spawn


def press_debug(g, debug_type):
    # Recoil can lag a displayed frame. Hold the press until the engine handles it.
    g.buttons = {0, 8} if debug_type == 2 else {0}
    for _ in range(4):
        g.run()
        if g.read('Debug_placement_type') == debug_type:
            break
    else:
        raise AssertionError(('Debug button was not handled', debug_type))
    g.buttons = set()


def check_horizontal_springs(g, output):
	baseline = g.save()
	cursor = 'v_player'
	x = g.get(cursor, 'obX', 2) + 112
	y = max(32, g.get(cursor, 'obY', 2) - 64)

	def crossing(button):
		g.buttons = {button}
		trace = []
		for _ in range(72):
			g.run()
			trace.append((g.get(cursor, 'obX', 4), g.get(cursor, 'obVelX', 2)))
		assert g.read('Debug_placement_type') == g.s['DebugType_Placement']
		assert not g.read('v_errortype')
		return trace

	for flip, button, direction in ((0, 7, 1), (1, 6, -1)):
		g.restore(baseline)
		place(g, cursor, x - 50 * direction, y, airborne=False)
		g.write('Debug_mode_flag', 1)
		press_debug(g, g.s['DebugType_Placement'])
		g.run(2)
		assert not g.get(cursor, 'obStatus') & 2
		spring = spawn(g, 'Springs', x, y, 0x10 | (flip << 1))
		g.put(spring, 'obStatus', flip)
		g.put(spring, 'obRender', flip)
		at_spring = g.save()

		g.put(spring, 'code', 0)
		clear = crossing(button)
		assert (clear[-1][0] - (x << 16)) * direction > (40 << 16)
		g.restore(at_spring)
		through_spring = crossing(button)
		assert g.get(spring, 'obRoutine') == 4
		for tick, (actual, expected) in enumerate(zip(through_spring, clear), 1):
			assert actual == expected, ('horizontal spring moved the placement cursor',
				flip, tick, actual, expected)
		g.video.save(output / f'placement-spring-{"left" if flip else "right"}.png')

	g.restore(baseline)
	return {'crossed_both_horizontal_spring_directions': True}


def check_clock(g, art, tiles):
	"""Compare all seven live timer cells, including both separator glyphs."""
	minute, second, frame = (g.read(field) for field in ('v_timemin', 'v_timesec', 'v_timecent'))
	cc = 99 if (minute, second, frame) == (9, 59, 59) else frame*100//60
	text = f'{minute}:{second:02}.{cc:02}'
	expected = b''.join(art[i*32:(i+1)*32] for i in map('0123456789:.'.index, text))
	assert tiles(g.s['ArtTile_HUD_Time'], 7) == expected, ('stale clock', text, frame)


def check_clock_rollover(g, art, tiles):
	# One forced refresh, then all 60 phases up through the minute boundary.
	g.write('v_time', 1 << 16 | 59 << 8, 4)
	g.write('f_timecount', 0x80)
	for tick in range(61):
		g.run()
		expected = (1 << 16 | 59 << 8 | tick) if tick < 60 else 2 << 16
		assert g.read('v_time', 4) == expected, ('minute rollover', tick)
		check_clock(g, art, tiles)
	g.write('v_time', 9 << 16 | 59 << 8 | 58, 4)
	g.write('f_timecount', 0x80)
	g.run(2)
	assert g.read('v_time', 4) == 0x093B3B and not g.read('f_timeover')
	check_clock(g, art, tiles)


def check_hud(g, rom, output):
    baseline = g.save()
    if g.read('Current_ZoneAndAct', 2) == 0x0301:
        # EHZ2's private scenery palette must preserve shared HUD ink/shading.
        # Read live colors after the real palette loader, not the importer report.
        palette = struct.unpack('>48H', (Path(__file__).resolve().parents[1]/'palette/EHZ.bin').read_bytes())
        for index in (1, 6, 7, 8, 9, 13, 14, 15):
            assert g.read(g.s['v_palette']+(16+index)*2, 2) == palette[index], (
                'EHZ2 background overwrote a shared HUD color', index)
    art = rom[g.s['Art_HUD']:]
    font = rom[g.s['Art_DebugDigits']:g.s['Art_DebugDigits'] + 16 * 32]
    glyphs = [font[i:i + 32] for i in range(0, len(font), 32)]
    assert {n for b in font for n in (b >> 4, b & 15)} == {0, 6}
    shared = rom[g.s['Art_Text']:g.s['Art_Text_End']]
    expected = shared[:10 * 32] + shared[17 * 32:23 * 32]
    assert font == bytes(b & 0x66 for b in expected), 'HUD changed the shared Ristar glyph shapes'

    def tiles(first, count):
        address = first * 32
        return bytes(g.vram[(address + i) ^ 1] for i in range(count * 32))

    def digits(text):
        return b''.join(art[int(c) * 32:(int(c) + 1) * 32] for c in text)

    free_first = g.s['ArtTile_HUD_End']
    free_count = g.s['vram_bg']//32-free_first
    assert free_count == 23
    free_before = tiles(free_first, free_count)

    def check_mapping(placement):
        # Debug keeps SCOR in one piece; normal SCORE uses the shared E tile.
        relative = g.s['Map_Obj21_DebugDigits'] if placement else 0xA007
        expected = (g.s['ArtTile_HUD'] + relative) & 0xFFFF
        assert g.read(g.s['Sprite_Table'] + 12, 2) == expected, (
            'Wrong HUD mapping for active Debug type', placement)

    def check_numbers():
        assert tiles(free_first, free_count) == free_before, 'HUD wrote beyond its packed bank'
        first = g.s['ArtTile_HUD_Numbers']
        assert tiles(first, 7) == digits('1234560'), 'Score not restored'
        check_clock(g, art, tiles)
        assert tiles(g.s['ArtTile_HUD_Rings'], 3) == digits('123'), 'Rings not restored'

    check_clock_rollover(g, art, tiles)
    cases = []
    for running in (0, 1):
        for frame_cycle in (False, True):
            g.restore(baseline)
            g.write('Debug_mode_flag', 1)
            g.write('v_score', 123456, 4)
            g.write('v_rings', 123, 2)
            g.write('v_time', 1 << 16 | 37 << 8 | 20, 4)
            for flag in ('f_scorecount', 'f_ringcount', 'f_timecount'):
                g.write(flag, 0x80)
            g.run(3)
            g.write('f_timecount', running)
            before = g.read('v_time', 4)
            g.run(3)
            check_mapping(False)
            check_numbers()
            assert (g.read('v_time', 4) != before) == bool(running), (
                'Enabling Debug changed normal clock rules', running)
            label = f"hud-{'running' if running else 'stopped'}-{'cycle' if frame_cycle else 'placement'}"
            g.video.save(output / f'{label}-play.png')
            before = g.read('v_time', 4)
            press_debug(g, 2 if frame_cycle else 1)
            g.run(3)
            assert g.read('Debug_placement_type') == (2 if frame_cycle else 1)
            assert g.read('v_rings', 2) == 123, 'Debug clock wrote outside the timer'
            check_mapping(not frame_cycle)
            if frame_cycle:
                check_numbers()
                assert (g.read('v_time', 4) != before) == bool(running)
            else:
                assert tiles(g.s['ArtTile_HUD_Numbers'], 7) != digits('1234560')
                first = g.s['ArtTile_HUD_Debug_Numbers']
                assert all(tiles(first + i, 1) in glyphs for i in range(16)), (
                    'Coordinates did not use the white hexadecimal font')
                assert g.read('v_time', 4) != before, 'Placement clock stopped'
            g.video.save(output / f'{label}-debug.png')
            press_debug(g, 0)
            g.run(3)
            assert not g.read('Debug_placement_mode', 2)
            assert g.read('f_timecount') == running, 'Debug exit restarted a stopped clock'
            check_mapping(False)
            check_numbers()
            assert not g.read('v_errortype')
            g.video.save(output / f'{label}-exit.png')
            cases.append({'running_clock': bool(running), 'frame_cycle': frame_cycle,
                          'normal_hud_restored': True})

    for debug_type in (0, 1, 2):
        g.restore(baseline)
        g.write('Debug_mode_flag', 1)
        if debug_type:
            press_debug(g, debug_type)
            g.run(3)
        g.write('v_time', 9 << 16 | 59 << 8 | 59, 4)
        g.write('f_timecount', 1)
        g.run(3)
        assert bool(g.read('f_timeover')) == (debug_type != 1), (
            'Time Over must be bypassed only in placement', debug_type)
        if debug_type == 1:
            assert g.read('v_time', 4) == (9 << 16 | 2), 'Placement failed to wrap at 9:59'
        else:
            assert not g.read('Debug_placement_mode', 2)
            assert g.get('v_player', 'obRoutine') == 6, 'Time Over did not kill the player'
    g.restore(baseline)
    return {'switches': cases, 'time_over_only_bypassed_in_placement': True}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ('rom', 'listing', 'core', 'output'):
        p.add_argument('--' + name, type=Path, required=True)
    p.add_argument('--pal', action='store_true')
    p.add_argument('--player', type=int, choices=(0, 2), default=0)
    p.add_argument('--zone', type=int, default=0)
    p.add_argument('--act', type=int, choices=range(1, 5), default=1)
    p.add_argument('--system-directory', type=Path)
    args = p.parse_args()
    g = Genesis(args.core, args.rom, args.listing, args.output, args.pal,
                system_directory=args.system_directory)
    boot_level(g, zone=args.zone, act=args.act-1, player=args.player)
    g.put('v_player2', 'code', 0)
    baseline = g.save()
    slots = range(g.s['v_lvlobjspace'] & 0xFFFF,
                  g.s['v_lvlobjend'] & 0xFFFF, g.s['object_size'])
    report = {'region': 'PAL' if args.pal else 'NTSC',
              'player': 'Tails' if args.player else 'Sonic', 'cases': []}
    report['hud'] = check_hud(g, args.rom.read_bytes(), args.output)
    report.update(check_horizontal_springs(g, args.output))
    for routine, rings, label in ((4, 40, 'hurt'), (6, 0, 'dying')):
        for frame_cycle in (False, True):
            g.restore(baseline)
            g.write('Debug_mode_flag', 0)  # zero-ring Debug immunity is intentional
            g.write('v_rings', rings, 2)
            x = g.get('v_player', 'obX', 2)
            y = g.get('v_player', 'obY', 2) - 64
            obj = next(a for a in slots if not g.get(a, 'code'))
            for field, value, size in [('code', g.s['Monitor'], 4),
                    ('obX', x, 2), ('obY', y, 2), ('obSubtype', 0, 1)]:
                g.put(obj, field, value, size)
            for field, value, size in [('obY', y - 110, 2), ('obStatus', 6, 1),
                    ('obAnim', g.s['AniIDSonAni_Roll'], 1),
                    ('obPrevAni', 0xFF, 1), ('obStatusSecondary', 0, 1),
                    ('flashtime', 0, 1), ('obVelX', 0, 2), ('obVelY', 0, 2),
                    ('obHeight', g.s['tails_roll_height' if args.player else 'sonic_roll_height'], 1),
                    ('obWidth', g.s['tails_roll_width' if args.player else 'sonic_roll_width'], 1)]:
                g.put('v_player', field, value, size)
            for tick in range(180):
                g.run()
                if g.get('v_player', 'obRoutine') == routine:
                    break
            else:
                raise AssertionError(('Monitor did not produce the real state', label))
            code = g.get('v_player', 'code')
            mapping = g.get('v_player', 'obMap', 4)
            g.write('Debug_mode_flag', 1)
            expected = 2 if frame_cycle else 1
            press_debug(g, expected)
            assert g.read('Debug_placement_type') == expected, (label, frame_cycle)
            g.run(3)
            assert g.get('v_player', 'code') == code
            if frame_cycle:
                before = g.get('v_player', 'obFrame')
                g.run(2)
                assert g.get('v_player', 'obFrame') != before
            else:
                assert g.get('v_player', 'obMap', 4) != mapping
            g.video.save(args.output / f'{label}-{expected}-debug.png')
            press_debug(g, 0)
            assert not g.read('Debug_placement_mode', 2)
            assert g.get('v_player', 'code') == code
            assert g.get('v_player', 'obMap', 4) == mapping
            if not frame_cycle:
                assert g.get('v_player', 'obRoutine') == 2
                assert g.get('v_player', 'obHeight') == g.get('v_player', 'default_y_radius')
                assert g.get('v_player', 'obWidth') == g.get('v_player', 'default_x_radius')
                assert not g.get('v_player', 'obVelX', 2)
                assert not g.get('v_player', 'obVelY', 2)
                g.buttons = set()
                g.run(45)
                assert g.get('v_player', 'obRoutine') == 2
            assert not g.read('v_errortype')
            row = {'state': label, 'debug_type': expected, 'entered': True,
                   'code_preserved': True, 'mappings_restored': True,
                   'exit_routine': g.get('v_player', 'obRoutine')}
            report['cases'].append(row)
            g.video.save(args.output / f'{label}-{expected}-exit.png')
    (args.output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
    print(report)
    g.close()


if __name__ == '__main__':
    main()
