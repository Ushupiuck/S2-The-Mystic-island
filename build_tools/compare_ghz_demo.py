#!/usr/bin/env python3
"""Compare GHZ attract-mode route against an unmodified Sonic 1 REV01 build.
No player positions, speeds, timers or controller inputs are written.
"""
import argparse
import json
import re
import subprocess
import sys
from pathlib import Path
from genesis_test_core import Genesis


def symbols(path):
    return {name:int(value,16) for name,value in re.findall(
        r'\*?([A-Za-z_][\w.]*)\s*:\s*([0-9A-F]+)\s+[C-]',path.read_text())}


def capture(a, reference):
    tag = 's1' if reference else 'mystic'
    out = a.output/tag
    out.mkdir(parents=True,exist_ok=True)
    listing = a.reference_listing if reference else a.listing
    rom = a.reference_rom if reference else a.rom
    s = symbols(listing)
    if reference:
        # Genesis's fixture object-ID table is only needed for Mystic Island.
        # Give the generic emulator wrapper a harmless dummy table, and the
        # original ROM's actual RAM symbols for direct, read-only observation.
        names = ['v_player','v_gamemode','v_zone','v_act','v_framecount',
                 'v_btnpushtime1','v_btnpushtime2','v_rings','f_demo',
                 'obX','obY','obVelX','obVelY','obInertia','obRoutine','obStatus',
                 'obAnim','v_generictimer','v_jpadhold1','v_jpadpress1']
        listing = out/'reference-symbols.lst'
        listing.write_text('Obj_Index: 0 C\n'+''.join(f'{n}: {s[n]:X} C\n' for n in names))
    bios = out/'identification-fixture'
    bios.mkdir(exist_ok=True)
    if not reference:
        data = bytearray(0x20000)
        data[0x100:0x104] = b'SEGA'
        for region in 'UEJ':
            (bios/f'bios_CD_{region}.bin').write_bytes(data)
    g = Genesis(a.core,rom,listing,out,system_directory=bios,check_exceptions=False)
    mode = 8 if reference else s['Demo']
    frame = 'v_framecount' if reference else 'Timer_frames'
    index = 'v_btnpushtime1' if reference else 'Demo_button_index'
    counter = 'v_btnpushtime2' if reference else 'Demo_press_counter'
    rows=[]; last=-1; lastidx=-1
    def signed(n): return n-65536 if n&32768 else n
    try:
        for _ in range(10000):
            g.run()
            active = (g.read('v_gamemode',1 if reference else 2)==mode
                      and g.read('f_demo',2)==1)
            if not active:
                if rows: break
                continue
            t=g.read(frame,2)
            if not t or t==last: continue
            if t<last: raise AssertionError((tag,'demo restarted',last,t))
            last=t
            idx=g.read(index,2)//2
            p='v_player'
            row=dict(t=t,emu=g.frame,index=idx,remaining=g.read(counter),
                x=g.get(p,'obX',2),y=g.get(p,'obY',2),
                vx=signed(g.get(p,'obVelX',2)),vy=signed(g.get(p,'obVelY',2)),
                inertia=signed(g.get(p,'obInertia',2)),
                status=g.get(p,'obStatus'),routine=g.get(p,'obRoutine'),
                anim=g.get(p,'obAnim'),rings=g.read('v_rings',2),
                timer=g.read('v_generictimer',2))
            rows.append(row)
            if idx!=lastidx:
                print(tag,'boundary',json.dumps(row,separators=(',',':')),flush=True)
                lastidx=idx
            if t%120==0 and g.video is not None:
                g.video.save(out/f'{t:04}.png')
        assert rows and rows[-1]['t']>=100,(tag,'no complete capture',rows[-1:] )
        (out/'trace.json').write_text(json.dumps(rows,indent=2)+'\n')
        print(tag,'final',json.dumps(rows[-1]),flush=True)
    finally:
        g.close()
    return rows


def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in ('core','rom','listing','reference-rom','reference-listing','output'):
        p.add_argument('--'+n,type=Path,required=True)
    p.add_argument('--capture',choices=('s1','mystic'))
    a=p.parse_args()
    if a.capture:
        capture(a,a.capture=='s1')
        return
    # Libretro cores are not guaranteed to survive unload/re-init in one process.
    for tag in ('s1','mystic'):
        subprocess.run([sys.executable,__file__,*sys.argv[1:],'--capture',tag],check=True)
    ref=json.loads((a.output/'s1'/'trace.json').read_text())
    current=json.loads((a.output/'mystic'/'trace.json').read_text())
    byframe={r['t']:r for r in current}
    matched=[(r,byframe[r['t']]) for r in ref if r['t'] in byframe]
    yoff=current[0]['y']-ref[0]['y']
    print('stage vertical offset',yoff,flush=True)
    for r,c in matched:
        if abs(r['x']-c['x'])>16 or abs(r['y']+yoff-c['y'])>16:
            print('first spatial divergence',json.dumps({'reference':r,'current':c}),flush=True)
            break
    print('Compared',len(matched),'game ticks; no gameplay RAM writes',flush=True)


if __name__=='__main__':
    main()
