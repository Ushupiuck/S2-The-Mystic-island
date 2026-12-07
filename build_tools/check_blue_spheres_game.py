#!/usr/bin/env python3
"""Full Blue Spheres scene entry through the real Level Select in Mode 1.

No loader, VDP, CD or fade routine is stubbed. On failure retain CPU/scene
state and screenshots rather than accepting an active mode as proof of play.
"""
import argparse
import json
from pathlib import Path

from genesis_test_core import Genesis


def snapshot(g):
    state = g.s['BSph_State']
    pc = g.core.m68k_get_reg(16) & 0xffffff
    labels = [(value, name) for name, value in g.s.items()
              if 0x200 <= value <= pc and value < 0x400000]
    location = max(labels, default=(0, '?'))
    return {
        'frame': g.frame, 'pc': hex(pc),
        'near': location[1] + '+' + hex(pc-location[0]),
        'sp': hex(g.core.m68k_get_reg(15)),
        'mode': hex(g.read('v_gamemode', 2)),
        'vint': hex(g.read('v_vbla_routine', 2)),
        'vint_count': g.read('Vint_runcount', 4),
        'vint_pending': g.read('v_vbla_counter'),
        'cd_status': g.read('MCD_status'),
        'cd_pending': g.read('MCD_TerrainPending', 2),
        'dma_pending': g.read('MCD_dma_pending'),
        'stage': g.read(state+g.s['BSph_StageIndex']),
        'fade': g.read(state+g.s['BSph_Fade']),
        'tick': g.read(state+g.s['BSph_Tick'], 2),
        'started': g.read(state+g.s['BSph_Started']),
        'blue': g.read(state+g.s['BSph_BlueLeft'], 2),
    }


def await_playable(g, index, timeout=1200):
    """Require actual main-loop progress, completed fade and a rendered scene."""
    trace = []
    state = g.s['BSph_State']
    for step in range(timeout):
        g.run()
        if step % 60 == 0:
            row = snapshot(g)
            trace.append(row)
            print(row, flush=True)
        if (g.read('v_gamemode', 2) == g.s['BlueSpheres']
                and g.read('v_vbla_routine', 2) == g.s['Vint_BlueSpheres']
                and not g.read(state+g.s['BSph_Fade'])
                and g.read(state+g.s['BSph_Tick'], 2) >= 210
                and g.read(state+g.s['BSph_Started'])):
            assert g.read(state+g.s['BSph_StageIndex']) == index
            assert g.read(state+g.s['BSph_BlueLeft'], 2) > 0
            assert g.video is not None
            assert len(g.video.getcolors(32768) or []) > 8, 'Flat/blank stage image'
            print('Playable Blue Spheres:', snapshot(g), flush=True)
            return
    row = snapshot(g)
    trace.append(row)
    g.output.joinpath('blue-spheres-stall.json').write_text(json.dumps(trace, indent=2)+'\n')
    g.output.joinpath('blue-spheres-stall.state').write_bytes(bytes(g.save()))
    if g.video is not None:
        g.video.save(g.output/'blue-spheres-stall.png')
    raise AssertionError(('Blue Spheres did not become playable', row))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ('core', 'rom', 'listing', 'output'):
        p.add_argument('--'+name, type=Path, required=True)
    p.add_argument('--pal', action='store_true')
    p.add_argument('--stage', type=int, choices=range(15), default=0)
    p.add_argument('--player', type=int, choices=(0, 1, 2), default=0)
    p.add_argument('--vram-clear', type=int, choices=(0, 1), default=1)
    a = p.parse_args()
    # Mode 1 identification fixture; no Sega BIOS program code is executed.
    bios = a.output/'identification-fixture'
    bios.mkdir(parents=True, exist_ok=True)
    data = bytearray(0x20000)
    data[0x100:0x104] = b'SEGA'
    for region in 'UEJ':
        (bios/f'bios_CD_{region}.bin').write_bytes(data)
    g = Genesis(a.core, a.rom, a.listing, a.output, a.pal, system_directory=bios)
    try:
        for _ in range(1800):
            g.run()
            if (g.read('v_vbla_routine', 2) == g.s['Vint_Title']
                    and g.read('v_generictimer', 2) == 375):
                break
        else:
            raise AssertionError('Title did not start')
        g.write('f_vramclear', a.vram_clear)
        g.write('f_levselcheat', 1)
        g.buttons = {3}
        g.run(2)
        g.buttons = set()
        g.run(90)
        g.write('Player_mode', a.player, 2)
        g.write('v_levselitem', g.s['LevelSelect_BlueItem'], 2)
        g.write('v_bsph_select', a.stage)
        g.run(5)
        g.buttons = {3}
        g.run(2)
        g.buttons = set()
        await_playable(g, a.stage)
        g.video.save(a.output/'blue-spheres-playable.png')
    finally:
        g.close()


if __name__ == '__main__':
    main()
