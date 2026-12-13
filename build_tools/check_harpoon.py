#!/usr/bin/env python3
"""Labyrinth harpoon art, animation, hitboxes and shared damage gate."""
import argparse
from pathlib import Path
import native_test_core as c

def check(rom, listing):
    m = c.Native(rom, listing)
    s = m.s
    assert s['Art_Harpoon_End'] - s['Art_Harpoon'] == 18*32
    assert bytes(m.cpu.mem_read(s['Art_Harpoon'],18*32)) == (c.ROOT/'art/uncompressed/LZ Harpoon.unc').read_bytes()
    for subtype in range(4):
        m.start()
        obj = s['v_lvlobjspace']
        m.put(obj,'code',s['Harpoon'])
        m.put(obj,'obSubtype',subtype,2)
        m.put(obj,'obX',0x100,2)
        m.put(obj,'obY',0x100,2)
        m.write('Camera_X_pos_coarse_back',0,2)
        observed = set()
        for tick in range(160):
            m.write('v_spritequeue',0,s['v_spritequeue_end']-s['v_spritequeue'])
            m.act('Harpoon',obj)
            frame = m.get(obj,'obFrame')
            observed.add(frame)
            assert frame in (range(3,6) if subtype&2 else range(3))
            assert m.get(obj,'obColType') == 0x9B+frame
            assert not m.get(obj,'shield_reaction')
            assert m.get(obj,'code') == s['Harpoon']
        assert len(observed)==3, (subtype,observed)
    # Every low-byte encoding, with independent upper-byte placement flags.
    for subtype in range(256):
        m.start()
        obj = s['v_lvlobjspace']
        m.put(obj,'code',s['Harpoon'])
        m.put(obj,'obSubtype',0xA500|subtype,2)
        m.put(obj,'obX',0x100,2)
        m.put(obj,'obY',0x100,2)
        m.write('Camera_X_pos_coarse_back',0,2)
        m.act('Harpoon',obj)
        delay = (subtype & 0xFC) or 60
        assert m.get(obj,'obAnim') == subtype & 3
        assert m.get(obj,'obSubtype',2) == 0xA500|subtype
        assert m.get(obj,'harp_delay') == delay
        assert m.get(obj,'harp_time') == delay
        assert m.get(obj,'height_pixels',2) == 0x2828
        assert not m.get(obj,'shield_reaction')
    # Count through both ends, including unsigned values above $7F.
    for delay in (0,4,60,124,128,252):
        for mode in range(4):
            m.start()
            obj = s['v_lvlobjspace']
            m.put(obj,'code',s['Harpoon'])
            m.put(obj,'obSubtype',delay|mode,2)
            m.put(obj,'obX',0x100,2)
            m.put(obj,'obY',0x100,2)
            m.write('Camera_X_pos_coarse_back',0,2)
            m.act('Harpoon',obj)
            reload = delay or 60
            # Exercise the actual wait routine at both ends of travel.
            for motion in (mode,mode^1):
                m.put(obj,'obRoutine',4)
                m.put(obj,'obAnim',motion)
                for remaining in range(reload-1,-1,-1):
                    m.write('v_spritequeue',0,s['v_spritequeue_end']-s['v_spritequeue'])
                    m.act('Harp_Wait',obj)
                    assert m.get(obj,'harp_time') == remaining
                    assert m.get(obj,'obRoutine') == 4
                    assert m.get(obj,'obAnim') == motion
                m.write('v_spritequeue',0,s['v_spritequeue_end']-s['v_spritequeue'])
                m.act('Harp_Wait',obj)
                assert m.get(obj,'harp_time') == reload
                assert m.get(obj,'obRoutine') == 2
                assert m.get(obj,'obAnim') == motion^1
    for status, expected in ((0,4),(1,4),(0x11,4),(0x21,4),(0x41,4),(2,2)):
        m.start()
        obj=s['v_lvlobjspace']
        m.put(obj,'code',s['Harpoon'])
        m.put(obj,'obX',610,2)
        m.put(obj,'obY',400,2)
        m.act('Harpoon',obj)
        m.put('v_player','code',s['MS_Return'])
        m.put('v_player','obRoutine',2)
        m.put('v_player','obX',600,2)
        m.put('v_player','obY',400,2)
        m.put('v_player','obStatusSecondary',status)
        m.write('v_rings',20,2)
        m.act('Touch_Hurt','v_player',{c.UC_M68K_REG_A1:obj|0xFF000000})
        assert m.get('v_player','obRoutine')==expected
    print('Harpoon art, four animation modes, all delay encodings and shared damage gate passed')

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--rom',type=Path,default=c.ROOT/'s2built.bin')
    p.add_argument('--listing',type=Path,default=c.ROOT/'md-main.lst')
    a=p.parse_args()
    check(a.rom,a.listing)
