#!/usr/bin/env python3
"""Exercise raw PLC encoding, DMA backpressure and real drain bookkeeping."""
import argparse
from pathlib import Path
from native_test_core import Native, ROOT

class RawNative(Native):
    def hook(self, cpu, address, size, unused):
        # Do not replace DMA registers with the ordinary fixture's sentinels.
        if address != self.s['QueueDMATransfer']:
            super().hook(cpu, address, size, unused)


def check(rom, listing):
    n = RawNative(rom, listing)
    s = n.s
    # Native normally stubs the DMA entry; here exercise the actual queue writer.
    addr = s['QueueDMATransfer']
    n.cpu.mem_write(addr, rom.read_bytes()[addr:addr+2])
    base, end = s['VDP_Command_Buffer'] & 0xffff, s['VDP_Command_Buffer_Slot'] & 0xffff
    stride = (end-base)//18
    q = s['v_plc_buffer'] & 0xffffff
    def read(addr, size):
        return int.from_bytes(n.cpu.mem_read(addr, size), 'big')
    def write(addr, value, size):
        n.cpu.mem_write(addr, value.to_bytes(size, 'big'))
    def encode(src, dst, tiles):
        t = tiles-1
        return ((0x40 | (t >> 5)) << 24) | src, dst | (t & 31)
    def cue(slot, src, dst, tiles):
        a,b = encode(src,dst,tiles)
        write(q+slot*6,a,4)
        write(q+slot*6+4,b,2)
    def head():
        return read(q,4), read(q+4,2)
    def slot():
        return n.read('VDP_Command_Buffer_Slot',2)
    def drain():
        n.act('ProcessDMAQueue')
        assert slot()==base
        assert not read(q,4)&1
    cases=0
    for src,dst,tiles in [(0x1fff0,0x1000,3),(0x20000,0x2000,1),
                          (0x20000,0x1000,49),(0x20000,0,2048)]:
        n.start()
        n.act('InitDMAQueue')
        cue(0,src,dst,tiles)
        original=head()
        n.write('VDP_Command_Buffer_Slot',end-stride,2)
        n.act('RunPLC_RAM')
        assert head()==original and slot()==end-stride
        n.write('VDP_Command_Buffer_Slot',base,2)
        remaining=tiles
        while remaining:
            batch=min(remaining,s['MCD_PLCTilesLevel'])
            expected_slots=2 if (src&0x1ffff)+batch*32>0x20000 else 1
            n.act('RunPLC_RAM')
            assert slot()==base+stride*expected_slots,(src,remaining)
            pending=head()
            assert pending[0]&1
            n.act('RunPLC_RAM')
            assert head()==pending and slot()==base+stride*expected_slots
            remaining-=batch
            src+=batch*32
            dst+=batch*32
            drain()
            if remaining:
                assert head()==encode(src,dst,remaining)
            else:
                assert read(q,4)>>24==s['PLCRaw_Final']
        n.act('RunPLC_RAM')
        assert not read(q,4)
        cases+=1
    # Two requests must remain ordered, including the final DMA drain.
    n.start()
    n.act('InitDMAQueue')
    cue(0,0x20000,0x1000,1)
    cue(1,0x20020,0x1020,1)
    n.act('RunPLC_RAM')
    drain()
    n.act('RunPLC_RAM')
    assert read(q,4)&1 and slot()==base+stride
    drain()
    n.act('RunPLC_RAM')
    assert not read(q,4)
    print(f'{cases} raw PLC size/boundary cases and ordered pair passed')

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--rom',type=Path,default=ROOT/'s2built.bin')
    p.add_argument('--listing',type=Path,default=ROOT/'md-main.lst')
    a=p.parse_args()
    check(a.rom,a.listing)
