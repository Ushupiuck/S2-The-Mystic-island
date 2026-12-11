#!/usr/bin/env python3
"""Execute the assembled direct-code palette tasks in the 68000 fixture."""
import struct
import native_test_core as m68k

from native_test_core import (
    Native, UC_M68K_REG_A0, UC_M68K_REG_A1, UC_M68K_REG_A2,
    UC_M68K_REG_A3, UC_M68K_REG_A4, UC_M68K_REG_D0, UC_M68K_REG_D1,
    UC_M68K_REG_D2, UC_M68K_REG_D7,
)

m = Native()
m.start()
s = m.s
first = s['v_lvlobjspace']
stride = s['object_size']
slots = list(range(first, s['v_lvlobjend'], stride))
normal = s['v_palette']
water = s['v_palette_water']
target = s['v_palette_fading']
update = s['PaletteTransition_Update']
assert update not in m.object_codes
assert m.object_codes[0x92] == s['TitleEmblem']


def write(addr, values):
    m.cpu.mem_write(addr & 0xFFFFFF, struct.pack('>' + 'H' * len(values), *values))


def read(addr, count):
    return struct.unpack('>' + 'H' * count, bytes(m.cpu.mem_read(addr & 0xFFFFFF, count * 2)))


def start(dest, src, count, interval, steps, callback, success=True):
    m.act('PaletteTransition_Start', 'v_player', {
        UC_M68K_REG_A2: dest, UC_M68K_REG_A3: src,
        UC_M68K_REG_A4: s[callback], UC_M68K_REG_D0: count,
        UC_M68K_REG_D1: interval, UC_M68K_REG_D2: steps,
    })
    assert m.cpu.reg_read(UC_M68K_REG_A0) & 0xFFFFFF == s['v_player'] & 0xFFFFFF
    assert m.cpu.reg_read(UC_M68K_REG_D0) == (0 if success else 0xFFFFFFFF)
    if success:
        slot = m.cpu.reg_read(UC_M68K_REG_A1)
        assert m.get(slot, 'code') == update
        assert m.get(slot, 'obColType') == 0
        assert m.get(slot, 'obRender') == 0
        return slot


def frame():
    m.act('RunObject', first, {UC_M68K_REG_D7: 1})


# Concurrent independently timed tasks. Mixed RGB directions and a black fade,
# unrelated palette colors, and global fade settings must remain untouched.
write(normal, [0x246, 0xE00, 0x00E, 0x246])
write(water, [0x002, 0x000, 0x246])
write(target, [0x0EE, 0xE00])
m.write('v_pfade_start', 0x34)
m.write('v_pfade_size', 9)
a = start(normal + 2, target, 2, 2, 7, 'Pal_TransitionRGB')
b = start(water, 0, 1, 3, 1, 'Pal_DecColor')
assert (a & 0xFFFFFF, b & 0xFFFFFF) == (first & 0xFFFFFF, (first + stride) & 0xFFFFFF)
frame()
assert read(normal, 4) == (0x246, 0xE00, 0x00E, 0x246)
assert read(water, 3) == (2, 0, 0x246)
frame()
assert read(normal, 4) == (0x246, 0xC22, 0x20C, 0x246)
frame()
assert read(water, 3) == (0, 0, 0x246)
assert not m.get(b, 'code')
for _ in range(11):
    frame()
assert read(normal, 4) == (0x246, 0x0EE, 0xE00, 0x246)
assert not m.get(a, 'code')
assert m.read('v_pfade_start') == 0x34 and m.read('v_pfade_size') == 9

# Legacy black->colour callback, exact last palette colour, and cancellation.
write(normal + 126, [0])
write(target, [0xEEE])
a = start(normal + 126, target, 1, 1, 21, 'Pal_AddColor')
for _ in range(21):
    frame()
assert read(normal + 126, 1) == (0xEEE,)
assert not m.get(a, 'code')
a = start(normal + 126, 0, 1, 1, 21, 'Pal_DecColor')
m.act('DeleteObject2', 'v_player', {UC_M68K_REG_A1: a})
frame()
assert read(normal + 126, 1) == (0xEEE,)

# Invalid spans and parameters cannot allocate or mutate a task.
for dest, src, count, interval, steps in [
    (normal + 126, target, 2, 1, 7),
    (normal + 1, target, 1, 1, 7),
    (water + 126, target, 2, 1, 7),
    (normal, target, 0, 1, 7),
    (normal, target, 65, 1, 7),
    (normal, target, 1, 0, 7),
    (normal, target, 1, 1, 0),
    (normal, target + 1, 1, 1, 7),
    (normal, 0, 1, 1, 7),
]:
    start(dest, src, count, interval, steps, 'Pal_TransitionRGB', False)
assert not any(m.get(slot, 'code') for slot in slots)
for slot in slots:
    m.put(slot, 'code', s['ObjNull'])
start(normal, target, 1, 1, 7, 'Pal_TransitionRGB', False)
assert all(m.get(slot, 'code') == s['ObjNull'] for slot in slots)
# Every one of the 512 possible MD colors, including neutral gray, must
# converge independently per component in seven steps. Use ranges of 64.
m.start()
water_target = s['v_palette_water_fading']
colors = [r | g << 4 | b << 8 for r in range(0, 16, 2)
          for g in range(0, 16, 2) for b in range(0, 16, 2)]
def components(color, fn):
    return sum(fn((color >> sh) & 14) << sh for sh in (0, 4, 8))
m.write('Water_flag', 1)
m.write('v_pfade_start', 0)
m.write('v_pfade_size', 63)
for start_idx in range(0, 512, 64):
    chunk = colors[start_idx:start_idx + 64]
    for origin in (0, 0xeee):
        write(normal, [origin] * 64)
        write(water, [origin] * 64)
        write(target, chunk)
        write(water_target, chunk[::-1])
        for phase in range(1, 8):
            m.act('Pal_FadeInTimed', regs={m68k.UC_M68K_REG_D4: (8 - phase) * 2})
            remaining = 2 * (7 - phase)
            fn = (lambda c: max(0, c - remaining)) if origin == 0 else (lambda c: min(14, c + remaining))
            assert read(normal, 64) == tuple(components(c, fn) for c in chunk)
            assert read(water, 64) == tuple(components(c, fn) for c in chunk[::-1])
    for routine, white in (('Pal_FadeOut', False), ('Pal_ToWhite', True)):
        write(normal, chunk)
        write(water, chunk[::-1])
        for phase in range(1, 8):
            m.act(routine)
            fn = (lambda c: min(14, c + phase * 2)) if white else (lambda c: max(0, c - phase * 2))
            assert read(normal, 64) == tuple(components(c, fn) for c in chunk)
            assert read(water, 64) == tuple(components(c, fn) for c in chunk[::-1])

# Prepared palette: mixed directions, partial range, no dry-level water writes.
m.write('Water_flag', 0)
m.write('v_pfade_start', 2)
m.write('v_pfade_size', 0)
write(normal, [0x246, 0xe0e, 0x246])
write(target, [0, 0x0e4, 0])
write(water, [0x246] * 64)
for phase in range(1, 8):
    m.act('Pal_FadeInTimed', regs={m68k.UC_M68K_REG_D4: (8 - phase) * 2})
assert read(normal, 3) == (0x246, 0x0e4, 0x246)
assert read(water, 64) == (0x246,) * 64

# Blocking transitions keep 22 VBlank/PLC calls and submit the final color.
# Stub hardware waits, observe the RAM palette at each transfer.
m.cpu.mem_write(s['WaitForVint'], b'\\x4e\\x75')
m.cpu.mem_write(s['RunPLC_RAM'], b'\\x4e\\x75')
frames = []
plc = []
def observe_fade(cpu, address, size, unused):
    if address == s['WaitForVint']:
        frames.append((read(normal, 64), read(water, 64)))
    elif address == s['RunPLC_RAM']:
        plc.append(address)
hook = m.cpu.hook_add(m68k.UC_HOOK_CODE, observe_fade)
m.write('Water_flag', 1)
for routine, initial, goal in (
    ('Pal_FadeFromBlack', 0, 0x6e4),
    ('Pal_MakeWhite', 0xeee, 0x6e4),
    ('Pal_FadeToBlack', 0x6e4, 0),
    ('Pal_MakeFlash', 0x6e4, 0xeee),
):
    frames.clear()
    plc.clear()
    write(normal, [initial] * 64)
    write(water, [initial] * 64)
    write(target, [goal] * 64)
    write(water_target, [goal] * 64)
    m.act(routine, limit=300000)
    assert len(frames) == len(plc) == 22, (routine, len(frames), len(plc))
    assert frames[-1] == ((goal,) * 64, (goal,) * 64)
    assert read(normal, 64) == read(water, 64) == (goal,) * 64
m.cpu.hook_del(hook)
print('RGB fades: exhaustive MD colors, all four directions, partial ranges, water, and 22-frame final transfer passed.')

# Every descriptor must copy exactly its declared span to each destination.
# Distinct sentinel bytes in all four banks detect writes into the wrong bank.
m.start()
banks = ('v_palette_fading', 'v_palette', 'v_palette_water', 'v_palette_water_fading')
loaders = ('PalLoad1', 'PalLoad2', 'PalLoad3_Water', 'PalLoad4_Water')
count = (s['PalPointers_End'] - s['PalPointers']) // 8
assert count >= 38
for palette_id in range(count):
    desc = s['PalPointers'] + palette_id * 8
    source, offset, last = struct.unpack('>IHH', bytes(m.cpu.mem_read(desc, 8)))
    size = (last + 1) * 4
    assert offset % 2 == 0 and offset + size <= 128
    data = bytes(m.cpu.mem_read(source, size))
    for i, loader in enumerate(loaders):
        for j, bank in enumerate(banks):
            m.cpu.mem_write(s[bank] & 0xFFFFFF, bytes([0x50 + j]) * 128)
        m.act(loader, regs={UC_M68K_REG_D0: palette_id})
        for j, bank in enumerate(banks):
            expected = bytearray([0x50 + j] * 128)
            if i == j:
                expected[offset:offset + size] = data
            assert bytes(m.cpu.mem_read(s[bank] & 0xFFFFFF, 128)) == expected, (palette_id, loader, bank)
    m.cpu.mem_write(s['v_palette'] & 0xFFFFFF, bytes([0x5A]) * 128)
    m.act('PalLoad', regs={UC_M68K_REG_D0: palette_id, UC_M68K_REG_A3: s['v_palette']})
    expected = bytearray([0x5A] * 128)
    expected[offset:offset + size] = data
    assert bytes(m.cpu.mem_read(s['v_palette'] & 0xFFFFFF, 128)) == expected
print('Palette loaders: every descriptor, four destination banks and explicit destination passed.')
print('Direct palette transitions: concurrent timing, range isolation, RGB, legacy fade, cancellation and allocation passed.')
