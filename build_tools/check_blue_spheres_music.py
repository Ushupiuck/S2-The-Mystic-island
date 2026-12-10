"""Verify optimized Blue Spheres music against the pre-refactor nine-track event stream."""
from pathlib import Path
import configparser
import struct
from check_sound_tools import kosinski_plus

root = Path(__file__).resolve().parent.parent
ini = configparser.ConfigParser(interpolation=None)
ini.read(root / 'sound/music/music.ini')
ids = ini.sections()
assert ids[0x4e:0x51] == ['SpecialStage', 'BlueSpheres', 'Invincible']
assert ids[-1] == 'Countdown'
row = ini['BlueSpheres']
assert row['File'] == '50 - Blue Spheres.asm'
packed = (root / 'sound/music' / row['OutputFile']).read_bytes()
raw = kosinski_plus(packed)
assert len(raw) == row.getint('UncompressedSize') < 2200
assert len(packed) == row.getint('Size') < 1482
def u16(p):
    return struct.unpack_from('<H', raw, p)[0]
def s16(p):
    return struct.unpack_from('<h', raw, p)[0]
def fnv(data):
    h = 0x811c9dc5
    for v in data:
        h = ((h ^ v) * 0x1000193) & 0xffffffff
    return h

# Baseline: original committed packed score, decoded before the transformation.
# Event markers distinguish duration-only events from notes and coordination
# commands. Effective duration and PSG envelope are compared, not encoding.
expected = [2818638394,1340005185,888625104,149904939,2496923750,994507161,1348071001,1103589219,4149898547]
assert fnv(raw[u16(0):]) == 1365420506, 'voice bank changed'
for i, offset in enumerate((6,10,14,18,22,26,30,36,42)):
    p = offset + 2 + s16(offset)
    stack, loops = [], [0]*10
    out = []
    dur, voice, events, steps = 0, raw[offset+5] if i >= 6 else 0, 0, 0
    while events < 30000:
        steps += 1
        assert steps < 300000
        assert 48 <= p < u16(0), (i,p)
        op = raw[p]
        if op == 0xf8:
            stack.append(p+3)
            p += 3+s16(p+1)
            assert len(stack) <= 4
        elif op == 0xe3:
            p = stack.pop()
        elif op == 0xf6:
            p += 2+s16(p+1)
        elif op == 0xf7:
            index = raw[p+1]
            assert index+1+2*len(stack) <= 10
            loops[index] = (loops[index] or raw[p+2])-1
            p += 4+s16(p+3) if loops[index] else 5
        elif op == 0xf5:
            voice = raw[p+1]
            p += 2
        elif op >= 0xe0:
            size = 5 if op == 0xf0 else 2 if op in (0xe0,0xe1,0xe6,0xec,0xef,0xf3) else 1
            assert size > 1 or op == 0xe7, hex(op)
            out.extend([0x100, *raw[p:p+size]])
            p += size
        else:
            p += 1
            if op < 0x80:
                dur = op
                out.extend([0x102, op, voice])
            else:
                if raw[p] < 0x80:
                    dur = raw[p]
                    p += 1
                assert dur
                out.extend([0x101, op, dur, voice])
            events += 1
    assert fnv(out) == expected[i], ('Expanded channel changed', i)
print(f'Blue Spheres $50: all nine tracks match 30,000 events each; {len(raw)} raw / {len(packed)} packed bytes.')
