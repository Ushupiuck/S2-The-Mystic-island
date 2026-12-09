#!/usr/bin/env python3
"""Exercise the assembled sprite builder's signed offsets and flip attributes."""
import struct
from native_test_core import Native


def main():
    m = Native()
    mapping = 0x3E1000
    origin_x, origin_y = 288, 240
    gfx = 0x220
    # Every shape, both signs of each offset, all mapping-local flip bits.
    shapes = [(i - 8, i, 0x20 + (i & 3) * 0x800, (i - 8) * 5)
              for i in range(16)]
    edges = shapes + [
        (-128, 0, 0x1800, -32768), (127, 15, 0x800, 32767),
        (-128, 15, 0x1000, -128), (127, 0, 0, 127),
        (0, 0, 0, -origin_x), (0, 0, 0, origin_x - 8),
        (0, 15, 0x800, -192), (0, 15, 0, 160),
        (0, 0, 0, -192), (0, 0, 0, -191),
        (0, 0, 0, 159), (0, 0, 0, 160),
        (-120, 15, 0, 0), (-112, 0, 0, 0),
        # Carry out of the tile word and X wrap must remain independent.
        (0, 0, 0xFDE0, -origin_x), (0, 15, 0xFFFF, -1),
        (0, 8, 0xFFFE, -32768), (0, 4, 0xFDE1, 32767),
    ]
    # Rejecting a Y-flipped piece must still consume exactly six mapping bytes.
    # Alternate sizes to catch a stale/doubled index across loop iterations.
    alternating = [(y, size, (size & 3) << 11, x)
                   for size in range(16)
                   for y, x in ((-128, 16), (127, -16), (0, 24), (0, -24))]
    cases = 0
    for clipped in (False, True):
        for flip in range(4):
            for pieces in (edges, shapes * 6, alternating):
                m.start()
                m.write('Level_started_flag', 0)
                obj = m.s['v_lvlobjspace']
                for f, v, n in (
                    ('code', m.s['Obj01'], 4), ('obRender', 4 | flip | (16 if clipped else 0), 1),
                    ('obX', 160, 2), ('obY', 112, 2),
                    ('width_pixels', 32, 1), ('height_pixels', 32, 1),
                    ('obMap', mapping, 4), ('obGfx', gfx, 2), ('obFrame', 0, 1),
                ):
                    m.put(obj, f, v, n)
                data = struct.pack('>HH', 2, len(pieces)) + b''.join(
                    struct.pack('>bBHh', *p) for p in pieces)
                m.cpu.mem_write(mapping, data)
                m.cpu.mem_write(m.s['v_spritequeue'] & 0xFFFFFF,
                                struct.pack('>HH', 2, obj & 0xFFFF))
                m.act('Render_Sprites')
                expected = []
                for y, size, tile, x in pieces:
                    if flip & 1:
                        x = -x - ((size >> 2) + 1) * 8
                    if flip & 2:
                        y = -y - ((size & 3) + 1) * 8
                    x = (x + origin_x) & 0xFFFF
                    y = (y + origin_y) & 0xFFFF
                    if clipped:
                        if not (96 < x < 448 and 96 < y < 352):
                            continue
                    else:
                        x = (x & 0x1FF) or 1
                    tile = ((tile + gfx) ^ ((flip & 3) << 11)) & 0xFFFF
                    link = len(expected) + 1
                    if link == 80:
                        link = 0
                    expected.append(struct.pack('>HBBHH', y, size, link, tile, x))
                    if len(expected) == 80:
                        break
                base = m.s['Sprite_Table'] & 0xFFFFFF
                actual = bytes(m.cpu.mem_read(base, len(expected) * 8))
                assert actual == b''.join(expected), (clipped, flip, len(pieces), actual.hex(), b''.join(expected).hex())
                assert m.read('v_spritecount') == len(expected), (clipped, flip, len(pieces))
                if len(expected) < 80:
                    assert bytes(m.cpu.mem_read(base + len(expected) * 8, 4)) == bytes(4)
                assert m.read('v_spritequeue', 2) == 0
                cases += 1
    # A single queue mixes packed and ordinary loops, different base tiles,
    # and one-piece/multi-piece groups. D5 must be reloaded per object and
    # the loop backedge must not repeat the initial SWAP/CLR.
    m.start()
    m.write('Level_started_flag', 0)
    groups = [
        (0, 0xFDE0, [(0, 0, 0x220, -origin_x)]),
        (1, 0xE000, [(4, 15, 0x1800, -16), (-4, 1, 0x20, 16)]),
        (0, 0xE7FF, [(0, 0, 0x1801, -1), (0, 5, 0xFFFF, 32767),
                       (0, 12, 0, -32768)]),
        (3, 0x800, [(0, 5, 0x1800, 16)]),
        (0, 0x20, [(0, 3, 0xFFFF, -origin_x), (1, 0, 0, 0)]),
    ]
    pointers = []
    expected = []
    for n, (flip, gfx, pieces) in enumerate(groups):
        obj = m.s['v_lvlobjspace'] + n * m.s['object_size']
        addr = mapping + n * 0x100
        pointers.append(obj & 0xFFFF)
        for f, v, size in (
            ('code', m.s['Obj01'], 4), ('obRender', 4 | flip, 1),
            ('obX', 160, 2), ('obY', 112, 2),
            ('width_pixels', 32, 1), ('height_pixels', 32, 1),
            ('obMap', addr, 4), ('obGfx', gfx, 2), ('obFrame', 0, 1),
        ):
            m.put(obj, f, v, size)
        m.cpu.mem_write(addr, struct.pack('>HH', 2, len(pieces)) +
                        b''.join(struct.pack('>bBHh', *p) for p in pieces))
        for y, size, tile, x in pieces:
            if flip & 1:
                x = -x - ((size >> 2) + 1) * 8
            if flip & 2:
                y = -y - ((size & 3) + 1) * 8
            tile = ((tile + gfx) ^ (flip << 11)) & 0xFFFF
            expected.append(struct.pack('>HBBHH', (y + origin_y) & 0xFFFF,
                                        size, len(expected) + 1, tile,
                                        ((x + origin_x) & 0x1FF) or 1))
    m.cpu.mem_write(m.s['v_spritequeue'] & 0xFFFFFF,
                    struct.pack('>H' + 'H' * len(pointers), len(pointers) * 2, *pointers))
    m.act('Render_Sprites')
    base = m.s['Sprite_Table'] & 0xFFFFFF
    assert bytes(m.cpu.mem_read(base, len(expected) * 8)) == b''.join(expected), 'mixed packed/ordinary mapping groups'
    assert m.read('v_spritecount') == len(expected)
    assert m.read('v_spritequeue', 2) == 0
    cases += 1
    print(f'{cases} assembled sprite flip/packed-write cases passed: signed edges, tile carry, mixed groups, clipping and SAT capacity.')


if __name__ == '__main__':
    main()
