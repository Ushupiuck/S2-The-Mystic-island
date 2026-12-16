#!/usr/bin/env python3
"""Exercise the assembled sprite builder's signed offsets and flip attributes."""
import struct
from native_test_core import Native
from unicorn.m68k_const import (UC_M68K_REG_A1, UC_M68K_REG_A2, UC_M68K_REG_A3,
	UC_M68K_REG_D0, UC_M68K_REG_D4, UC_M68K_REG_D6)


def word_frames(m):
	# Sparse word-indexed table with signed offsets to pieces before the table.
	# High indices exercise the full index even when doubling it overflows a word.
	table = 0x3C2000
	obj = m.s['v_lvlobjspace']
	base = obj & 0xFFFFFF
	frames = (0, 1, 0xFF, 0x100, 0x101, 0x4000, 0x8001, 0xFFFF)
	for tile, frame in enumerate(frames, 1):
		m.cpu.mem_write(table + frame * 2, struct.pack('>h', -8 * tile))
		m.cpu.mem_write(table - 8 * tile, struct.pack('>HBBHh', 1, 0, 0, tile, 0))

	def draw(flags, frame):
		m.start()
		for name, value, size in (
			('code', m.s['Obj01'], 4), ('obRender', flags, 1),
			('obX', 160, 2), ('obY', 112, 2), ('obMap', table, 4),
			('width_pixels', 32, 1), ('height_pixels', 32, 1),
			('respawn_addr', 0x1234, 2), ('obAngle', 0x5678, 2),
			('obRoutine', 0x2A, 1), ('mapping_frame', frame, 2),
		):
			m.put(obj, name, value, size)
		if flags == 0x44:
			m.put(obj, 'mainspr_mapframe', 1)
		m.cpu.mem_write(m.s['v_spritequeue'] & 0xFFFFFF, struct.pack('>HH', 2, obj & 0xFFFF))
		m.act('Render_Sprites')
		assert m.read('v_spritecount') == 1, (flags, frame)
		assert m.cpu.mem_read(base + 0x22, 6) == struct.pack('>HHH', 0x1234, frame, 0x5678)
		assert m.get(obj, 'obRoutine') == (1 if flags == 0x44 else 0x2A)
		return struct.unpack('>H', m.cpu.mem_read((m.s['Sprite_Table'] & 0xFFFFFF) + 4, 2))[0]

	for flags in (4, 0x64):  # ordinary and independent-attachment parents
		for tile, frame in enumerate(frames, 1):
			assert draw(flags, frame) == tile, (flags, frame)
	# A packed main uses $05. Its fourth X coordinate must never select its art.
	assert draw(0x44, 0x101) == 2
	assert m.get(obj, 'sub4_x_pos', 2) == 0x101

	# A byte script replaces both bytes of the last pose. Its command advances
	# only the routine, leaving that pose and the adjacent display bounds intact.
	m.start()
	m.cpu.mem_write(table, struct.pack('>HBBB', 2, 0, 0x61, m.s['afRoutine']))
	m.put(obj, 'obFrame', 0xABCD)
	m.put(obj, 'obRoutine', 2)
	m.put(obj, 'height_pixels', 32)
	for routine in (2, 4):
		m.act('AnimateSprite', obj, {UC_M68K_REG_A1: table})
		assert m.get(obj, 'obFrame') == 1 and m.get(obj, 'obRender') == 3
		assert m.get(obj, 'obRoutine') == routine and m.get(obj, 'height_pixels') == 32
	m.put(obj, 'obFrame', 0xABCD)
	m.put(obj, 'obAniFrame', 0)
	m.act('PlayerAnim_NextFrame', obj, {UC_M68K_REG_A1: table + 2})
	assert m.get(obj, 'obFrame') == 0x61


	# The last word of each scenery row is the frame, including high bits.
	for i, frame in enumerate((3, 0, 1, 1, 3, 4, 1, 0x101)):
		m.start()
		index = i % 7
		if i == 7:
			m.cpu.mem_write(m.s['Scen_Conf'] + 10, struct.pack('>H', frame))
		m.put(obj, 'obSubtype', index)
		m.put(obj, 'obFrame', 0xABCD)
		m.act('Scenery', obj)
		assert m.get(obj, 'obFrame') == frame
		assert m.get(obj, 'code') == m.s['Scen_Display']
	m.cpu.mem_write(m.s['Scen_Conf'] + 10, struct.pack('>H', 3))


def word_art(m):
	# An invalid byte tag cannot suppress $FF, nor may $101 alias frame 1.
	m.start()
	table = 0x3C2000
	cache = 'Sonic_LastLoadedDPLC'
	m.write(cache, 1)
	# Test the caller-visible carry through an actual BCS, before returning
	# to Python. Reading SR from Unicorn can expose lazy/stale CCR bits.
	# JSR Load_DynamicPLC; BCS.s failed; MOVEQ #0,D0; RTS;
	# failed: MOVEQ #1,D0; RTS.
	probe = table - 0x40
	m.cpu.mem_write(probe, struct.pack('>HI', 0x4EB9, m.s['Load_DynamicPLC'])
		+ bytes.fromhex('6504 7000 4E75 7001 4E75'))
	for frame in (1, 0xFF, 0x101, 0x8001):
		offset = -4 * (1, 0xFF, 0x101, 0x8001).index(frame) - 4
		m.cpu.mem_write(table + frame * 2, struct.pack('>h', offset))
		m.cpu.mem_write(table + offset, struct.pack('>HH', 1, -offset))
	end = m.s['VDP_Command_Buffer_Slot'] & 0xFFFF
	start = m.s['VDP_Command_Buffer'] & 0xFFFF
	entry = m.s['DMAEntry.len']
	# Cache hit even with a full queue; reject misses with fewer than two
	# free entries; retry the same frame with exactly enough space.
	for frame, slot, deferred, tile, tag in (
			(1, end, False, 0, 1),
			(0x101, end, True, 0, 1),
			(0x101, end-entry, True, 0, 1),
			(0x101, end-2*entry, False, 12, 0xFF),
			(0xFF, start, False, 8, 0xFF),
			(0x8001, start, False, 16, 0xFF),
			(1, start, False, 4, 1),
			(1, start, False, 0, 1)):
		m.uploads.clear()
		m.write('VDP_Command_Buffer_Slot', slot, 2)
		m.act(probe, regs={UC_M68K_REG_D0: 0xABCD0000 | frame,
			UC_M68K_REG_A2: table, UC_M68K_REG_A3: m.s[cache] & 0xFFFFFF,
			UC_M68K_REG_D4: 0, UC_M68K_REG_D6: 0x10000})
		actual = m.cpu.reg_read(UC_M68K_REG_D0)
		context = (hex(frame), hex(slot), deferred, tile)
		assert actual == int(deferred), ('DPLC carry', context, actual)
		assert m.read(cache) == tag, ('DPLC cache', context, m.read(cache), tag)
		expected = [(0x10000 + tile * 32, 0, 16)] if tile else []
		actual_dma = [(source, dest & 0xFFFF, words & 0xFFFF)
			for source, dest, words in m.uploads]
		assert actual_dma == expected, ('DPLC DMA', context, actual_dma, expected)

def ram_dispatch(m):
	# Consecutive groups select different loops within one pass. Move the
	# camera without reloading the renderer, including across the Y seam.
	m.start()
	s = m.s
	table = 0x3E8000
	m.cpu.mem_write(table, struct.pack('>HHHbbHh', 4, 4, 1, 2, 0, 0x30, 5))
	actors = [s['v_lvlobjspace'] + i * s['object_size'] for i in range(5)]
	for camera, flips in ((0x321, (1, 3, 2, 0)), (0x7FFF, (0, 2, 1, 3)), (0, (3, 0, 2, 1))):
		m.write('Camera_X_pos_copy', camera, 2)
		m.write('Camera_Y_pos_copy', 0x7F0, 2)
		expected = []
		for i, obj in enumerate(actors):
			mode = (0x44, 0x40, 0x48, 0x44, 4)[i]
			flip = flips[i] if i < 4 else 0
			x, y = (160, 240) if mode == 0x40 else (camera + 32, 0x60)
			for name, value, size in (('code', s['Obj01'], 4), ('obMap', table, 4),
					('width_pixels', 24, 1), ('height_pixels', 24, 1),
					('obRender', mode | flip, 1), ('obX', x, 2), ('obY', y, 2)):
				m.put(obj, name, value, size)
			if i < 4:
				m.put(obj, 'mainspr_mapframe', 1)
				m.put(obj, 'mainspr_childsprites', 2)
				for j in range(2):
					m.cpu.mem_write((obj & 0xFFFFFF) + s['subspr_data'] + 6*j,
						struct.pack('>HHBB', (x+8+j*8) & 65535, y, 0xA5, 1))
			for j in range(3 if i < 4 else 1):
				px = 160 + 8*j + (-13 if flip & 1 else 5)
				py = 240 + (-10 if flip & 2 else 2)
				expected.append(struct.pack('>HBBHH', py, 0, len(expected)+1, 0x30 | flip << 11, px))
		m.cpu.mem_write(s['v_spritequeue'] & 0xFFFFFF, struct.pack('>6H', 10, *(a & 65535 for a in actors)))
		m.act('Render_Sprites')
		assert m.read('v_spritecount') == len(expected)
		assert m.cpu.mem_read(s['Sprite_Table'] & 0xFFFFFF, 8*len(expected)) == b''.join(expected)
		assert all(m.get(a, 'obRender') & 128 for a in actors)
		assert not m.get(actors[2], 'obRender') & 4	# preserve the original BG flags
		assert m.cpu.mem_read(s['Render_Sprites_WorldX'] + 2, 2) == struct.pack('>H', camera)
		operand = s['Render_Sprites_Composite.draw'] + 2
		target = s['Render_Composite_' + ('NoFlip', 'FlipX', 'FlipY', 'FlipXY')[flips[-1]]]
		assert m.cpu.mem_read(operand, 2) == struct.pack('>h', target - operand)


def main():
    m = Native()
    word_frames(m)
    word_art(m)
    ram_dispatch(m)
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
                    ('obMap', mapping, 4), ('obGfx', gfx, 2), ('obFrame', 0, 2),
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
            ('obMap', addr, 4), ('obGfx', gfx, 2), ('obFrame', 0, 2),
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
    # The shared Sonic/Tails poses must shift only for grounded slides.
    # Compare actual SAT entries, including facing and miniature variants.
    for map_name, frame in (('Map_Sonic', 0x4E), ('Map_Sonic', 0x4F),
                            ('Map_MiniSonic', 0x4E), ('Map_MiniSonic', 0x4F),
                            ('Map_Tails', 0x48), ('Map_Tails', 0x49),
                            ('Map_MiniTails', 0x48), ('Map_MiniTails', 0x49),
                            ('Map_Tails', 0x4E), ('Map_Knuckles', 0x4F),
                            ('Map_Sonic', 1)):
        for flip in (0, 1, 2, 3):
            def render(animation, status, routine=2, actor='v_player'):
                m.start()
                m.write('Level_started_flag', 0)
                obj = m.s[actor]
                for field, value, size in (
                    ('code', m.s['Obj01'], 4), ('obRoutine', routine, 1),
                    ('obRender', 4 | flip, 1), ('obStatus', status, 1),
                    ('obX', 160, 2), ('obY', 112, 2),
                    ('width_pixels', 32, 1), ('height_pixels', 32, 1),
                    ('obMap', m.s[map_name], 4), ('obGfx', 0x220, 2),
                    ('obFrame', frame, 2), ('obAnim', animation, 1),
                ):
                    m.put(obj, field, value, size)
                m.act('Render_SetSlideProfile', actor)
                m.cpu.mem_write(m.s['v_spritequeue'] & 0xFFFFFF,
                                struct.pack('>HH', 2, obj & 0xFFFF))
                m.act('Render_Sprites')
                assert m.get(obj, 'obX', 2) == 160 and m.get(obj, 'obY', 2) == 112
                count = m.read('v_spritecount')
                assert count
                return list(struct.iter_unpack('>HBBHH', m.cpu.mem_read(base, count * 8)))
            hurt = render(0x19, 2, 4)
            assert render(0x1B, 2) == hurt, 'airborne slide frame shifted'
            assert render(0x1B, 0, 4) == hurt, 'hurt routine shifted'
            dx = dy = 0
            if frame in (0x4E, 0x4F) and map_name in ('Map_Sonic', 'Map_MiniSonic'):
                dy = -4 if flip & 2 else 4
                if map_name == 'Map_Sonic':
                    dx = 4 if flip & 1 else -4
            if frame in (0x48, 0x49) and map_name in ('Map_Tails', 'Map_MiniTails'):
                dy = (8 if map_name == 'Map_Tails' else 3) * (-1 if flip & 2 else 1)
            shifted = [(y + dy, size, link, tile, ((x + dx) & 0x1FF) or 1)
                       for y, size, link, tile, x in hurt]
            assert render(0x1B, 0) == shifted, (map_name, frame, flip)
            assert render(0x1B, 0, actor='v_player2') == shifted
            cases += 1
    # A non-player with the same animation/frame must fall straight through,
    # even while both player profiles are enabled in the same render pass.
    m.start()
    m.write('Level_started_flag', 0)
    actors = [('v_player', 'Map_Sonic', 0x4E, -4, 4),
              ('v_player2', 'Map_Tails', 0x48, 0, 8),
              ('v_lvlobjspace', 'Map_Sonic', 0x4E, 0, 0)]
    pointers, expected = [], []
    for actor, map_name, frame, dx, dy in actors:
        obj = m.s[actor]
        pointers.append(obj & 0xFFFF)
        for field, value, size in (
            ('code', m.s['Obj01'], 4), ('obRoutine', 2, 1),
            ('obRender', 4, 1), ('obStatus', 0, 1),
            ('obX', 160, 2), ('obY', 112, 2),
            ('width_pixels', 32, 1), ('height_pixels', 32, 1),
            ('obMap', m.s[map_name], 4), ('obGfx', 0x220, 2),
            ('obFrame', frame, 2), ('obAnim', 0x1B, 1),
        ):
            m.put(obj, field, value, size)
        m.act('Render_SetSlideProfile', actor)
        addr = m.s[map_name]
        offset = int.from_bytes(m.cpu.mem_read(addr + frame * 2, 2), 'big')
        count = int.from_bytes(m.cpu.mem_read(addr + offset, 2), 'big')
        for y, size, tile, x in struct.iter_unpack('>bBHh', m.cpu.mem_read(addr + offset + 2, count * 6)):
            expected.append(struct.pack('>HBBHH', origin_y + y + dy, size,
                                        len(expected) + 1, (tile + 0x220) & 0xFFFF,
                                        ((origin_x + x + dx) & 0x1FF) or 1))
    m.cpu.mem_write(m.s['v_spritequeue'] & 0xFFFFFF,
                    struct.pack('>HHHH', 6, *pointers))
    m.act('Render_Sprites')
    assert bytes(m.cpu.mem_read(base, len(expected) * 8)) == b''.join(expected)
    assert m.read('v_spritecount') == len(expected)
    cases += 1
    # Verify the boot copy, execution address and writable allocation.
    m.start()
    start = m.s['Render_Sprites_RAM_Start'] & 0xFFFFFF
    end = m.s['Render_Sprites_RAM_End'] & 0xFFFFFF
    source, source_end = m.s['Render_Sprites_ROM_Start'], m.s['Render_Sprites_ROM_End']
    length = source_end - source
    assert start <= m.s['Init_SpriteTable'] < m.s['Render_Sprites'] < start + length <= end
    assert bytes(m.cpu.mem_read(start, length)) == bytes(m.cpu.mem_read(source, length))
    # Reset reloads a modified instruction image, not just the SAT links.
    m.cpu.mem_write(start, b'\x00\x00')
    m.act('Init_Renderer')
    assert bytes(m.cpu.mem_read(start, length)) == bytes(m.cpu.mem_read(source, length))
    # Each slot's executable template is independently specialized; a scene
    # clear resets both, and a form transition overwrites just the owner.
    slots = [m.s['Render_Sprites_Player1Slide'], m.s['Render_Sprites_Player2Slide']]
    def template(name):
        return bytes(m.cpu.mem_read(m.s['Render_SlideProfile_' + name], 6))
    for actor, form, slot in (('v_player', 'Sonic', 0), ('v_player2', 'Tails', 1),
                             ('v_player', 'MiniSonic', 0), ('v_player2', 'MiniTails', 1),
                             ('v_player', 'Knuckles', 0)):
        other = bytes(m.cpu.mem_read(slots[1-slot], 6))
        m.put(actor, 'obMap', m.s['Map_' + form], 4)
        m.act('Render_SetSlideProfile', actor)
        assert bytes(m.cpu.mem_read(slots[slot], 6)) == template('None' if form == 'Knuckles' else form)
        assert bytes(m.cpu.mem_read(slots[1-slot], 6)) == other
    m.act('Init_SpriteTable')
    assert all(bytes(m.cpu.mem_read(slot, 6)) == template('None') for slot in slots)
    # Test the actual animation interpreter as well as synthetic SAT fixtures.
    for animation, expected in ((0x19, 0x49), (0x1A, 0x49), (0x1B, 0x48)):
        m.start()
        for field, value in (('obAnim', animation), ('obPrevAni', 0xFF), ('character_id', 1)):
            m.put('v_player', field, value)
        m.put('v_player', 'obMap', m.s['Map_Tails'], 4)
        m.act('Tails_Animate', 'v_player')
        assert m.get('v_player', 'obFrame') == expected
    print(f'{cases} assembled sprite flip/packed-write cases passed: signed edges, tile carry, mixed groups, clipping, SAT capacity and player slide offsets.')


if __name__ == '__main__':
    main()
