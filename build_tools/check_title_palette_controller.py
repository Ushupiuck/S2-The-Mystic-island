#!/usr/bin/env python3
"""Run the actual assembled title palette object, including skip and re-entry."""
from pathlib import Path
import struct
from native_test_core import Native

m = Native()
m.start()
s = m.s
root = Path(__file__).resolve().parents[1]
target = struct.unpack('>64H', (root/'palette/Title Background.bin').read_bytes() +
                       (root/'palette/Title Foreground.bin').read_bytes())
water = (50,60,61,62,63)
font = (49,54,55,56,57)
star = (51,52,53,54,59)
cycle_slots = {8,60,61,62,63}
def read(name):
    return struct.unpack('>64H', bytes(m.cpu.mem_read(s[name]&0xffffff,128)))
def write(name, values):
    m.cpu.mem_write(s[name]&0xffffff, struct.pack('>64H',*values))
def act(name):
    m.act(name,'v_titlepalette')
def tick(n=1):
    for _ in range(n):
        act('TitlePalette_Update')

def prepare():
    act('TitlePalette_Prepare')
    assert m.get('v_titlepalette','code') == s['TitlePalette_Update']
    expected = [0]*64
    for i in star:
        expected[i] = target[i-32]
    assert read('v_palette_fading') == tuple(expected)
    write('v_palette',expected)  # initial blocking fade completed
    tick(80)
    assert read('v_palette') == tuple(expected)
    return tuple(expected)

opening = prepare()
act('TitlePalette_StartEmblem')
def emblem_color(color, phase):
	result = 0
	for shift in (9, 5, 1):
		steps = min(phase, (color >> shift) & 7)
		result |= steps << shift
		phase -= steps
	return result


def scenery_color(color, phase):
	color ^= 0xeee
	out = sum((((color >> shift & 7)*(phase+offset)+10)//21) << shift
		for shift, offset in ((1, -1), (5, 0), (9, 1)))
	return out ^ 0xeee

for phase in range(1,22):
    before = read('v_palette')
    tick(2)
    assert read('v_palette') == before
    tick()
    p = read('v_palette')
    assert p[:16] == opening[:16]
    assert p[16:48] == tuple(emblem_color(c,phase) for c in target[16:48])
    assert p[48:] == opening[48:]
assert read('v_palette')[16:48] == target[16:48]
act('TitlePalette_Reveal')
assert read('v_palette')[16:48] == target[16:48]
act('TitlePalette_Flash')
flash = read('v_palette')
assert flash[:16] == (0xeee,)*16
assert all(flash[i] == 0xeee for i in water)
assert all(flash[i] == target[i] for i in font)
assert flash[16:48] == target[16:48]
for phase in range(1,22):
    before = read('v_palette')
    tick(0 if phase % 3 == 0 else 1)
    assert read('v_palette') == before
    tick()
    p = read('v_palette')
    for i in range(64):
        assert p[i] == (scenery_color(target[i],phase)
                        if i < 16 or i in water else target[i])
assert read('v_palette') == target
tick(8)
assert read('v_palette') == target
tick()
assert read('v_palette')[8] == 0xee8
tick(3)
assert read('v_palette')[60:64] == (0xec4,0xe20,0xe42,0xe84)
for _ in range(150):
    tick()
    p = read('v_palette')
    assert all(p[i] == target[i] for i in range(64) if i not in cycle_slots)

# Skip before fade, during fade, after reveal, or during flash: no stale task
# or timer may overwrite the completed palette.
for phase in range(4):
    prepare()
    if phase >= 1:
        act('TitlePalette_StartEmblem')
        tick(7)
    if phase >= 2:
        act('TitlePalette_Reveal')
    if phase >= 3:
        act('TitlePalette_Flash')
        tick(6)
    act('TitlePalette_Finish')
    assert read('v_palette') == target
    tick(9)
    assert read('v_palette')[8] == 0xee8
    assert all(read('v_palette')[i] == target[i] for i in range(64) if i not in cycle_slots)
print('Title palette object: opening, emblem fade, full scenery flash, independent cycles, skip and re-entry passed.')
