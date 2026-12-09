#!/usr/bin/env python3
"""Compare the assembled rotating maze SAT appender with its scalar reference."""
import struct
from native_test_core import Native, ROOT


def main():
    m = Native()
    s = m.s
    rom = (ROOT / 's2built.bin').read_bytes()
    sat = s['Sprite_Table'] & 0xFFFFFF
    table = s['v_ssblocktypes'] & 0xFFFFFF
    layout = s['v_ssbuffer1'] & 0xFFFFFF
    grid = s['v_ssbuffer3'] & 0xFFFFFF
    sines = struct.unpack_from('>256h', rom, s['Sine_Data'])
    m.start()
    m.write('Level_started_flag', 0)
    m.cpu.mem_write(layout, bytes((s['v_ssscroll_buffer'] & 0xFFFFFF) - layout))
    for n, pos in enumerate(range(s['S1SS_MapIndex'], s['S1SS_MapIndex_End'], 6), 1):
        ptr, tile = struct.unpack_from('>IH', rom, pos)
        m.cpu.mem_write(table + n * 8, struct.pack('>IHH', ptr, ptr >> 24, tile))

    # Consecutive frames deliberately alternate empty, dense and sparse maps
    # and starting SAT occupancies, including exactly one available entry.
    cases = 0
    for angle in (0, 1, 31, 64, 95, 128, 191, 255):
        for mode, initial in ((0, 0), (1, 0), (2, 17), (1, 79), (2, 80), (0, 3), (2, 0)):
            cx, cy = 24 * 8 + angle % 24, 24 * 7 + (angle * 3) % 24
            m.write('Camera_X_pos', cx, 2)
            m.write('Camera_Y_pos', cy, 2)
            m.write('v_ssangle', angle)
            start = layout + (cy // 24) * 128 + cx // 24
            cells = []
            for row in range(16):
                line = bytes(
                    0 if mode == 0 else
                    (1 + (row * 16 + col) % 0x4E) if mode == 1 else
                    (0 if (row + col) % 3 else (0xFF if col == 0 else 1 + (row * 16 + col) % 0x4E))
                    for col in range(16))
                cells.extend(line)
                m.cpu.mem_write(start + row * 128, line)

            # Restore the previous maze terminator via the real object builder.
            m.act('Render_Sprites')
            prefix = b''.join(struct.pack('>HBBHH', 160 + n, 0,
                                        n + 1 if n < 79 else 0, 0x400, 128 + n)
                              for n in range(initial))
            if prefix:
                m.cpu.mem_write(sat, prefix)
            if initial < 80:
                m.cpu.mem_write(sat + initial * 8, bytes(4))
            m.write('v_spritecount', initial)
            m.act('BS_ShowLayout')

            sine, cosine = sines[angle], sines[(angle + 64) & 255]
            coords = []
            expected = bytearray(prefix)
            for n, item in enumerate(cells):
                row, col = divmod(n, 16)
                dx, dy = col * 24 - 180 - cx % 24, row * 24 - 180 - cy % 24
                x = (dx * cosine - dy * sine) >> 8
                y = (dx * sine + dy * cosine) >> 8
                coords.append(struct.pack('>hh', x, y))
                if len(expected) == 640 or not 1 <= item <= 0x4E:
                    continue
                x += 288
                y += 240
                if not (112 <= x < 464 and 112 <= y < 368):
                    continue
                ptr, frame, tile = struct.unpack('>IHH', m.cpu.mem_read(table + item * 8, 8))
                ptr &= 0xFFFFFF
                pos = ptr + struct.unpack_from('>h', rom, ptr + frame * 2)[0]
                count = rom[pos]
                for p in range(count):
                    yo, size, art, xo = struct.unpack_from('>bBHb', rom, pos + 1 + p * 5)
                    link = len(expected) // 8 + 1
                    expected.extend(struct.pack('>HBBHH', (y + yo) & 65535,
                                    size, link if link < 80 else 0,
                                    (art + tile) & 65535, ((x + xo) & 511) or 1))
                    if len(expected) == 640:
                        break
            assert bytes(m.cpu.mem_read(grid, 1024)) == b''.join(coords), (angle, mode, 'grid')
            assert m.read('v_spritecount') == len(expected) // 8, (angle, mode, initial, 'count')
            assert bytes(m.cpu.mem_read(sat, len(expected))) == expected, (angle, mode, initial, 'SAT')
            if len(expected) < 640:
                assert bytes(m.cpu.mem_read(sat + len(expected), 4)) == bytes(4)
            # Every other link remains ready for a later, longer frame.
            data = bytes(m.cpu.mem_read(sat, 640))
            for n in range(80):
                assert data[n * 8 + 3] == (0 if n in (79, len(expected) // 8) else n + 1), (angle, mode, initial, n)
            cases += 1
    print(f'{cases} rotating maze SAT cases passed: exact coordinates, mixed item mappings, clipping, capacity and consecutive-frame link repair.')


if __name__ == '__main__':
    main()
