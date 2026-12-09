#!/usr/bin/env python3
"""Retiming search for GHZ demo; candidates only, never changes checked-in inputs.

The search changes only the demo input duration counter at a run boundary.
The resulting RLE is then replayed from cold boot in a patched ROM, without
any RAM writes, to distinguish a real improvement from a fixture artifact.
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

from compare_ghz_demo import symbols
from genesis_test_core import Genesis


def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in ('core','rom','listing','reference-rom','reference-listing','output'):
        p.add_argument('--'+n,type=Path,required=True)
    p.add_argument('--beam',type=int,default=4)
    a=p.parse_args()
    reference=json.loads((a.output/'s1'/'trace.json').read_text())
    baseline=json.loads((a.output/'mystic'/'trace.json').read_text())
    targets={}
    for row in reference:
        targets.setdefault(row['index'],row)
    yoff=baseline[0]['y']-reference[0]['y']
    s=symbols(a.listing)
    rom=bytearray(a.rom.read_bytes())
    start=s['Demo_GHZ']
    original=list(rom[start:start+128])
    durations=[original[i]+1 for i in range(1,128,2)]
    bios=a.output/'mystic'/'identification-fixture'
    g=Genesis(a.core,a.rom,a.listing,a.output/'search',system_directory=bios,check_exceptions=False)
    mode=s['Demo']
    def active():
        return g.read('v_gamemode',2)==mode and g.read('f_demo',2)==1
    def snap():
        def get(f,z=2): return g.get('v_player',f,z)
        def signed(v): return v-65536 if v&32768 else v
        return dict(t=g.read('Timer_frames',2),index=g.read('Demo_button_index',2)//2,
                    x=get('obX'),y=get('obY')-yoff,vx=signed(get('obVelX')),
                    vy=signed(get('obVelY')),inertia=signed(get('obInertia')),
                    status=get('obStatus',1),routine=get('obRoutine',1),
                    rings=g.read('v_rings',2))
    def cost(r,t):
        return (abs(r['x']-t['x'])+1.4*abs(r['y']-t['y'])
                +abs(r['vx']-t['vx'])/32+abs(r['vy']-t['vy'])/32
                +abs(r['inertia']-t['inertia'])/96
                +45*bool((r['status']^t['status'])&2)
                +12*bool((r['status']^t['status'])&1)
                +30*bool(r['status']&32 and not t['status']&32)
                +3*abs(r['rings']-t['rings'])+.08*abs(r['t']-t['t']))
    def advance(index,duration):
        # At the boundary, the new run has been loaded but not consumed yet.
        g.write('Demo_press_counter',duration-1)
        for _ in range(duration*3+30):
            g.run()
            if not active(): return None
            r=snap()
            if r['routine']>=6: return None
            if r['index']==index+1: return r
            if r['index']!=index: return None
        return None
    try:
        for _ in range(7000):
            g.run()
            if active() and g.read('Demo_button_index',2)==14:
                break
        else:
            raise AssertionError('Could not reach initial calibration boundary')
        initial=snap()
        assert abs(initial['x']-targets[7]['x'])<=4 and abs(initial['y']-targets[7]['y'])<=4,initial
        beams=[(0.0,durations[:7],g.save(),initial)]
        for i in range(7,max(targets)):
            target=targets[i+1]
            original_duration=durations[i]
            candidates=[]
            for oldscore,history,state,last,*_ in beams:
                radius=min(36,max(6,original_duration//4))
                step=3 if radius>14 else 1 if radius<=8 else 2
                values={original_duration}
                if i in (10,11,36,37,38):
                    # Exhaustive single-frame adjustment around the critical takeoffs.
                    values.update(range(max(1,original_duration-16),min(256,original_duration+16)+1))
                values.update(range(max(1,original_duration-radius),min(256,original_duration+radius)+1,step))
                # A separate center compensates for displacement inherited from
                # the previous segment; only input timing, not position, changes.
                correction=round((targets[i]['x']-last['x'])/max(2,abs(last['vx'])/256))
                center=max(1,min(256,original_duration+correction))
                values.update(max(1,min(256,center+j)) for j in (-4,-2,0,2,4))
                for n in sorted(values):
                    g.restore(state)
                    r=advance(i,n)
                    if r is None: continue
                    local=cost(r,target)+.05*abs(n-original_duration)
                    score=oldscore+local
                    state_after=g.save()
                    # The first crab ledge and the yellow spring are route
                    # constraints, not just positions. Look beyond the takeoff:
                    # a locally accurate X can still miss the next object.
                    lookahead=0
                    if i in (10,11,36,37):
                        end=min(max(targets), i+(3 if i in (10,36) else 2))
                        for j in range(i+1,end):
                            future=advance(j,durations[j])
                            if future is None:
                                lookahead+=5000
                                break
                            weight=2 if i in (36,37) else 1.2
                            lookahead+=weight*cost(future,targets[j+1])
                    candidates.append((score,history+[n],state_after,r,lookahead))
            if not candidates:
                print('search stopped at run',i,flush=True)
                break
            candidates.sort(key=lambda q:q[0]+q[4])
            # Avoid retaining identical route/velocity states from multiple paths.
            beams=[]; seen=set()
            for q in candidates:
                r=q[3]
                key=(r['x'],r['y'],r['vx'],r['vy'],r['status'],r['t'])
                if key in seen: continue
                seen.add(key);beams.append(q)
                if len(beams)>=a.beam: break
            q=beams[0]
            print('calibrated',i,'duration',q[1][-1],'original',original_duration,
                  'actual',json.dumps(q[3],separators=(',',':')),
                  'target',json.dumps(target,separators=(',',':')),
                  'score',round(q[0],2),flush=True)
        history=beams[0][1]
    finally:
        g.close()
    candidate=bytearray(original)
    for i,n in enumerate(history):
        candidate[2*i+1]=n-1
    path=a.output/'candidate-ghz.bin'
    path.write_bytes(candidate)
    print('candidate input hex',candidate.hex(),flush=True)
    rom[start:start+128]=candidate
    checksum=sum(int.from_bytes(rom[i:i+2],'big') for i in range(0x200,len(rom),2))&65535
    rom[0x18e:0x190]=checksum.to_bytes(2,'big')
    patched=a.output/'candidate-rom.bin'
    patched.write_bytes(rom)
    # Independent cold boot: no duration/position/state overrides.
    replay=a.output/'candidate-replay'
    subprocess.run([sys.executable,str(Path(__file__).with_name('compare_ghz_demo.py')),
        '--core',str(a.core),'--rom',str(patched),'--listing',str(a.listing),
        '--reference-rom',str(a.reference_rom),'--reference-listing',str(a.reference_listing),
        '--output',str(replay),'--capture','mystic'],check=True)
    current=json.loads((replay/'mystic'/'trace.json').read_text())
    def evaluate(rows):
        by={r['t']:r for r in rows}
        matched=[(r,by[r['t']]) for r in reference if r['t'] in by]
        return dict(frames=len(matched),mean_x_error=sum(abs(r['x']-c['x']) for r,c in matched)/len(matched),
                    mean_y_error=sum(abs(r['y']+yoff-c['y']) for r,c in matched)/len(matched),
                    final=rows[-1])
    report={'baseline':evaluate(baseline),'candidate':evaluate(current),
            'durations':history,'vertical_offset':yoff}
    (a.output/'calibration-report.json').write_text(json.dumps(report,indent=2)+'\n')
    print('calibration report',json.dumps(report,separators=(',',':')),flush=True)
    patched.unlink() # Do not publish a ROM in diagnostic artifacts.


if __name__=='__main__':
    main()
