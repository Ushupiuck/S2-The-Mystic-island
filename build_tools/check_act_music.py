#!/usr/bin/env python3
"""Verify per-act music selection, restoration priorities and live playback.

A disposable ROM assigns distinct IDs across acts; the source ROM is unchanged.
Native calls execute actual 68000 code and stop before the audio dispatch.
"""
from pathlib import Path
import argparse
import ctypes as C
import json

from genesis_test_core import Genesis
from check_object_course import boot_level
from check_companion_followup import spawn
from check_caterkiller import CpuPrefix
from check_music_sequences import current_music

ROOT = Path(__file__).resolve().parents[1]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--core', type=Path, required=True)
    p.add_argument('--rom', type=Path, default=ROOT / 's2built.bin')
    p.add_argument('--listing', type=Path, default=ROOT / 'md-main.lst')
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--pal', action='store_true')
    p.add_argument('--system-directory', type=Path)
    args = p.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    # Read symbols without creating another emulator instance.
    import re
    symbols = {name: int(value, 16) for name, value in re.findall(
        r'\*?([A-Za-z_][\w.]*)\s*:\s*([0-9A-F]+)\s+[C-]', args.listing.read_text())}
    count = symbols['LevelActCount']
    assert symbols['MusicList_End'] - symbols['MusicList'] == count * 2
    ids = list(range(1, count + 1))
    ids[:2] = [symbols['MusID_GHZ'], symbols['MusID_LBZ2_S3']]
    # Live cases use looping songs: default EHZ/SMZ music in act 1 and a
    # deliberately different, valid song in act 2. Other IDs are lookup probes.
    for zone, songs in (('id_EHZ', ('MusID_GRGZ1', 'MusID_LBZ2_S3')),
                        ('id_SMZ', ('MusID_SBZ', 'MusID_EHZ'))):
        start = symbols[zone] * symbols['ActsPerZone']
        ids[start:start+2] = [symbols[song] for song in songs]
    rom = bytearray(args.rom.read_bytes())
    rom[symbols['MusicList']:symbols['MusicList_End']] = b''.join(value.to_bytes(2, 'big') for value in ids)
    test_rom = args.output / 'different-act-music.bin'
    test_rom.write_bytes(rom)
    g = Genesis(args.core, test_rom, args.listing, args.output, args.pal,
                system_directory=args.system_directory)
    boot_level(g, zone=0, act=0)
    base = g.save()
    cpu = CpuPrefix.in_dll(g.core, 'm68k')
    g.core.m68k_set_reg.argtypes = [C.c_int, C.c_uint]
    g.core.m68k_run.argtypes = [C.c_uint]

    def act(label, stop=None, actor=None):
        g.core.m68k_set_reg(17, 0x2700)
        g.core.m68k_set_reg(0, 0x1234)
        if actor:
            g.core.m68k_set_reg(8, g.s[actor] & 0xFFFFFF)
        g.write(0x7E00, 0xFF7F00, 4)
        g.write(0x7F00, 0x60FE, 2)
        g.core.m68k_set_reg(15, 0xFF7E00)
        g.core.m68k_set_reg(16, g.s[label])
        for _ in range(20000):
            pc = g.core.m68k_get_reg(16)
            if pc == 0xFF7F00 or stop and pc == g.s[stop]:
                return pc, g.core.m68k_get_reg(0) & 65535
            g.core.m68k_run(cpu.cycles + 1)
        raise AssertionError(label)

    for index, expected in enumerate(ids):
        for routine, stop in (('GetLevelMusic', None), ('Level_PlayBgm', 'PlaySound'),
                              ('ResumeMusic', 'PlayMusic')):
            g.restore(base)
            g.write('Current_ZoneAndAct', (index // 4) * 256 + index % 4, 2)
            g.write('v_air', 5, 2)
            for who in ('v_player', 'v_player2'):
                g.put(who, 'obStatusSecondary', 0)
            g.write('f_lockscreen', 0)
            pc, result = act(routine, stop)
            assert result == expected, (routine, index, expected, result)
            assert pc == (g.s[stop] if stop else 0xFF7F00)
        for who in ('v_player', 'v_player2'):
            g.restore(base)
            g.write('Current_ZoneAndAct', (index // 4) * 256 + index % 4, 2)
            g.write('v_air', 30, 2)
            g.write('f_lockscreen', 0)
            g.write('Super_Sonic_flag', 0)
            for player in ('v_player', 'v_player2'):
                g.put(player, 'obStatusSecondary', 2 if player == who else 0)
            g.write('Timer_frames', 0, 2)
            g.put(who, 'invtime', 1, 1)
            actual = act('Player_ChkInvincibility', 'PlayMusic', who)
            assert actual == (g.s['PlayMusic'], expected), ('Invincibility restore', index, who, expected, actual)
            assert not g.get(who, 'invtime', 1)
            assert not g.get(who, 'obStatusSecondary') & 2
        g.restore(base)
        g.write('Current_ZoneAndAct', (index // 4) * 256 + index % 4, 2)
        g.write('f_lockscreen', 1)
        assert act('EHZBoss_PlayLevelMusic', 'PlayMusic') == (g.s['PlayMusic'], expected)
        assert not g.read('f_lockscreen')

    # Both byte timers count only on every eighth level update. Neither
    # timer may overwrite the other or the adjacent ground sensor angles.
    for who in ('v_player', 'v_player2'):
        for phase in range(8):
            g.restore(base)
            g.write('Timer_frames', phase, 2)
            g.put(who, 'obStatusSecondary', 6)
            g.put(who, 'invtime', 2, 1)
            g.put(who, 'shoetime', 3, 1)
            g.put(who, 'next_tilt', 0xA5, 1)
            g.put(who, 'tilt', 0x5A, 1)
            act('Player_ChkInvincibility', actor=who)
            assert g.get(who, 'invtime', 1) == 2-int(phase == 0)
            assert g.get(who, 'shoetime', 1) == 3
            act('Player_ChkSpeedShoes', actor=who)
            assert g.get(who, 'shoetime', 1) == 3-int(phase == 0)
            assert g.get(who, 'invtime', 1) == 2-int(phase == 0)
            assert g.get(who, 'next_tilt', 1) == 0xA5
            assert g.get(who, 'tilt', 1) == 0x5A
            assert g.get(who, 'obStatusSecondary') & 6 == 6

    # Expiry must not interrupt the partner, boss, Super or drowning themes.
    guards = ('partner', 'boss', 'super', 'drowning', 'timer_active', 'timer_zero', 'no_effect')
    for who, other in (('v_player', 'v_player2'), ('v_player2', 'v_player')):
        for guard in guards:
            g.restore(base)
            g.write('v_air', 12 if guard == 'drowning' else 30, 2)
            g.write('f_lockscreen', int(guard == 'boss'))
            g.write('Super_Sonic_flag', int(guard == 'super'))
            g.put(who, 'obStatusSecondary', 0 if guard == 'no_effect' else 2)
            g.put(other, 'obStatusSecondary', 2 if guard == 'partner' else 0)
            g.write('Timer_frames', 0, 2)
            g.put(who, 'invtime', {'timer_active': 2, 'timer_zero': 0}.get(guard, 1), 1)
            assert act('Player_ChkInvincibility', 'PlayMusic', who)[0] == 0xFF7F00, (who, guard)
    for invincible, boss, expected in ((True, False, g.s['MusID_Invincible']),
                                      (False, True, g.s['MusID_Boss']),
                                      (True, True, g.s['MusID_Boss'])):
        g.restore(base)
        g.write('v_air', 5, 2)
        g.put('v_player2', 'obStatusSecondary', 2 if invincible else 0)
        g.write('f_lockscreen', int(boss))
        assert act('ResumeMusic', 'PlayMusic') == (g.s['PlayMusic'], expected)
    g.restore(base)
    g.write('v_air', 13, 2)
    assert act('ResumeMusic', 'PlayMusic') == (0xFF7F00, 0x1234)

    # Resume complete emulator frames only from a genuine frame boundary.
    g.restore(base)
    zram = (C.c_uint8 * 8192).in_dll(g.core, 'zram')

    def playing_song():
        return current_music(g, rom, zram)

    for act_number in (0, 1):
        if act_number:
            g.write('v_gamemode', g.s['SegaScreen'], 2)
            g.run()
            boot_level(g, zone=0, act=act_number)
        g.run(120)
        assert playing_song() == ids[act_number], (act_number, playing_song(), ids[act_number])
        assert zram[g.s['zSongFM1.PlaybackControl']] & 0x80
        assert not g.read('v_errortype')
    assert ids[0] != ids[1]
    restores = []
    for zone in (g.s['id_EHZ'], g.s['id_SMZ']):
        for act_number in (0, 1):
            for player_mode in (0, g.s['PlayerMode_Tails']):
                g.write('v_gamemode', g.s['SegaScreen'], 2)
                g.run()
                boot_level(g, zone=zone, act=act_number, player=player_mode)
                expected = ids[zone*4+act_number]
                for who in ('v_player', 'v_player2'):
                    if g.get(who, 'code'):
                        g.put(who, 'obControl', 1)
                # A real monitor reward starts the effect and its music.
                obj = spawn(g, 'Monitor', g.get('v_player', 'obX', 2), g.get('v_player', 'obY', 2), 7)
                g.run()
                g.put(obj, 'code', g.s['Monitor_Break'])
                g.put(obj, 'obRoutine', 4)
                g.put(obj, 'obParent', g.s['v_player'] & 65535, 2)
                g.run(40)
                assert g.get('v_player', 'obStatusSecondary') & 2
                assert playing_song() == g.s['MusID_Invincible']
                for who in ('v_player', 'v_player2'):
                    if g.get(who, 'code'):
                        g.put(who, 'invtime', 1, 1)
                g.run(30)
                assert not g.read('v_errortype')
                assert not g.get('v_player', 'obStatusSecondary') & 2
                assert playing_song() == expected, (zone, act_number, player_mode, expected, playing_song())
                assert zram[g.s['zSongFM1.PlaybackControl']] & 0x80
                restores.append(dict(zone=zone, act=act_number+1, player=player_mode, music_id=expected))
    g.close()
    report = dict(region='PAL' if args.pal else 'NTSC', lookup_and_callers=count * 4,
                  invincibility_expiry_cases=count * 2, expiry_priority_cases=len(guards) * 2,
                  priority_cases=4, live_act_music_ids=ids[:2],
                  live_invincibility_restores=restores)
    (args.output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
    print(report, flush=True)


if __name__ == '__main__':
    main()
