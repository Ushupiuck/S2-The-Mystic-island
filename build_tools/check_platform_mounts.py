#!/usr/bin/env python3
"""Execute platform payload placement, ownership, riding and persistence tests."""
import argparse
import json
import struct
from pathlib import Path

from object_layout import decode, encode, with_mount, mount_settings


def expected_offsets(setting, index):
	if 17 <= setting <= 20:
		return (16 if index == 0 else -16), -8
	return 0, -5 if setting <= 16 else -16 if setting == 21 else -15


def check_button_channels(m, act, fixture, children):
	channel = (m.s['f_switch'] + 15) & 0xFFFFFF
	press_count = (m.s['f_switch_count'] + 15) & 0xFFFFFF
	for cleanup in ('mounted', 'orphan', 'ordinary'):
		for pressed in (1, 2):
			_, body = fixture(16)
			child = children(body)[0]
			m.put(child, 'obFrame', 1)
			m.cpu.mem_write(channel, b'\x81')
			m.cpu.mem_write(press_count, bytes((pressed,)))
			if cleanup == 'mounted':
				act('PlatformMount_Delete', body)
			elif cleanup == 'orphan':
				m.put(body, 'code', m.s['ObjNull'])
				act('PlatformMount_Child', child)
			else:
				m.put(child, 'Mount_parent', 0, 2)
				m.put(child, 'obStatus', 16)
				m.put(child, 'obRender', 0x84)
				m.put('v_player', 'code', 0)
				m.put('v_player2', 'obX', m.get(child, 'obX', 2), 2)
				m.put('v_player2', 'obY', m.get(child, 'obY', 2) - 25, 2)
				m.put('v_player2', 'obStatus', 8)
				slot_index = (child - (m.s['v_objspace'] & 0xFFFFFF)) // m.s['object_size']
				m.put('v_player2', 'standonobject', slot_index)
				m.write('Camera_X_pos_coarse_back', 0xB00, 2)
				act('SMZ_Button', child)
			assert not m.get(child, 'code'), cleanup
			remaining = pressed if cleanup == 'ordinary' else pressed - 1
			assert m.cpu.mem_read(channel, 1)[0] == (0x80 | bool(remaining)), cleanup
			assert m.cpu.mem_read(press_count, 1)[0] == remaining, cleanup


def check_unload_display_queues(m, act, fixture, children):
	queue = m.s['v_spritequeue'] & 0xFFFFFF
	for label, entry in (('Obj18', 'Plat_Display'),
			('SwingingPtfm', 'Platform_BodyInteract')):
		for setting in (1, 18, 21, 23):
			_, body = fixture(setting, 0x20, label)
			group = children(body)
			assert group, (label, setting)
			if label == 'SwingingPtfm':
				m.put(body, 'Plat_flags', m.get(body, 'Plat_flags') & ~16)
				m.put(body, 'obRoutine', 10)
				m.put(body, 'Plat_previousX', m.get(body, 'obX', 2), 2)
			# Model the beginning of a fresh frame, not the constructor's draws.
			m.cpu.mem_write(queue, bytes(0x400))
			m.write('Camera_X_pos_coarse_back', 0x1800, 2)
			act(entry, body)
			assert all(not m.get(a, 'code') for a in [body] + group), (label, setting)
			for tier in range(8):
				assert m.cpu.mem_read(queue + tier * 0x80, 2) == b'\0\0', (label, setting, tier)


def check_swing_queue_retirement(m, act, fixture, children):
	queue = m.s['v_spritequeue'] & 0xFFFFFF
	foreign = m.s['v_player'] & 0xFFFF
	foreign2 = m.s['v_player2'] & 0xFFFF
	for root_index in (0, 10):
		for setting in (1, 18, 21, 23):
			root, body = fixture(setting, 0x26, 'SwingingPtfm', root_index)
			group = children(body)
			helper = m.get(root, 'swing_helper_ptr', 2)
			assert helper and group
			helper |= 0xFF0000
			victims = [body, helper] + group
			entries = [foreign] + [a & 0xFFFF for a in victims]
			if setting == 23:
				entries.append((group[0] + m.s['Monitor_Icon']) & 0xFFFF)
			entries += [foreign2, helper & 0xFFFF, foreign]
			m.cpu.mem_write(queue, bytes(0x400))
			# Seed two tiers, including repeated entries and an embedded header.
			for tier in (0, 7):
				data = [2 * len(entries)] + entries
				m.cpu.mem_write(queue + tier * 0x80,
					b''.join(v.to_bytes(2, 'big') for v in data))
			act('SwingingPtfm_HelperDisplay', helper)
			m.write('Camera_X_pos_coarse_back', 0x1800, 2)
			act('SwingingPtfm_SetSolid', root)
			assert all(not m.get(a, 'code') for a in [root] + victims), (root_index, setting)
			for tier in range(8):
				expected = [6, foreign, foreign2, foreign] if tier in (0, 7) else [0]
				address = queue + tier * 0x80
				assert bytes(m.cpu.mem_read(address, len(expected) * 2)) == b''.join(
					v.to_bytes(2, 'big') for v in expected), (root_index, setting, tier)
			# A newly initialized code pointer must not inherit a deleted owner's draw.
			m.put(body, 'code', m.s['Explosion'], 4)
			assert not m.get(body, 'obMap', 4)
			# The two synthetic unrelated entries need no actual player art.
			m.put('v_player', 'code', 0, 4)
			m.put('v_player2', 'code', 0, 4)
			m.act('Render_Sprites')
			assert all(m.cpu.mem_read(queue + i * 0x80, 2) == b'\0\0' for i in range(8))


def check_live_storage(m, act, children):
	from unicorn import UC_HOOK_CODE
	s = m.s
	size = s['object_size']
	queue = s['v_spritequeue'] & 0xFFFFFF
	empty = bytes(0x400)
	body_end = s['Plat_state'] + 1
	guard = bytes([0xA5]) * (size - body_end)
	reads = []
	entry = s['Object_RespawnRead']
	hook = m.cpu.hook_add(UC_HOOK_CODE, lambda *args: reads.append(1), begin=entry, end=entry)
	try:
		for setting in (1, 18, 21, 23):
			# Movement C with sag, a hanging grip and a fall at the turnaround.
			m.fixture([with_mount((0x800, 0x400, 0x18, 0xE0, 0x168C), setting)])
			m.cam(0x700, 0x300)
			m.write('Camera_Max_Y_pos', 0x1000, 2)
			m.act('ObjectsManager')
			body = next(iter(m.live().values())) & 0xFFFFFF
			m.cpu.mem_write(body + body_end, guard)
			reads.clear()
			act('Obj18', body)
			group = children(body)
			assert len(group) == (2 if setting == 18 else 1)
			child_end = s['Monitor_Falling'] + 1 if setting == 23 else s['Mount_next'] + 2
			child_guard = bytes([0x5A]) * (size - child_end)
			for child in group:
				m.cpu.mem_write(child + child_end, child_guard)
			grip = m.get(body, 'Plat_hanger', 2)
			assert grip
			m.put(body, 'PlatformMount_standing', 8)
			for tick in range(400):
				m.cpu.mem_write(queue, empty)
				act('Plat_Top', body)
				assert m.cpu.mem_read(body + body_end, len(guard)) == guard
				if m.get(body, 'code') == s['Plat_FallingIntangible']:
					break
				assert children(body) == group and m.get(body, 'Plat_hanger', 2) == grip
				assert all(m.cpu.mem_read(child + child_end, len(child_guard)) == child_guard for child in group)
			else:
				raise AssertionError(('long path failed to drop', setting))
			assert not children(body) and not m.get(body, 'Plat_hanger', 2)
			assert all(not m.get(child, 'code') for child in group)
			assert len(reads) == int(setting == 23), (setting, len(reads))
	finally:
		m.cpu.hook_del(hook)

	# Zero type allows retry. Keep the full routine when losing a link so
	# another allocation cannot resurrect a spent payload or claim a reused SST.
	m.start()
	pool = list(m.pool())
	wheel, child = pool[0], pool[-1]
	for obj in pool:
		m.put(obj, 'code', s['ObjNull'])
	m.put(wheel, 'code', s['WheelCarrier'])
	m.put(wheel, 'obSubtype', 5)
	m.put(wheel, 'respawn_addr', 1, 2)
	act('WheelCarrier', wheel)
	assert not m.get(wheel, 'wheel_child', 2) and not m.get(wheel, 'wheel_type', 4)
	m.put(child, 'code', 0)
	act('WheelCarrier.mount', wheel)
	assert m.get(wheel, 'wheel_child', 2) == child & 65535
	assert m.get(child, 'code') == s['Monitor_Carried'] and m.get(child, 'respawn_addr', 2) == 1
	m.put(child, 'respawn_addr', 2, 2)
	m.put(pool[1], 'code', 0)
	for _ in range(2):
		act('WheelCarrier.mount', wheel)
		assert not m.get(wheel, 'wheel_child', 2) and not m.get(wheel, 'respawn_addr', 2)
		assert m.get(wheel, 'wheel_type', 4) == s['Monitor_Carried']
		assert m.get(child, 'respawn_addr', 2) == 2 and not m.get(pool[1], 'code')


def check_carrier_words(m):
	"""Construct each 16-bit word once per carrier. Vary flips and mounts independently."""
	s = m.s
	size = s['object_size']
	root = s['v_lvlobjspace'] & 0xFFFFFF
	queue = s['v_spritequeue'] & 0xFFFFFF
	empty_queue = bytes(0x400)
	body_end = s['Plat_state'] + 1
	guard = bytes([0xA5]) * (size - body_end)
	slot = bytearray(4 * size)	# platform + spring pair + grip
	slot[0x25] = 0xA5	# spare in both layouts
	slot[body_end:size] = guard
	struct.pack_into('>H', slot, s['obX'], 0x1800)
	struct.pack_into('>H', slot, s['obY'], 0x400)

	def construct(entry, word):
		struct.pack_into('>H', slot, s['obSubtype'], word)
		m.cpu.mem_write(root, bytes(slot))
		m.cpu.mem_write(queue, empty_queue)
		m.act(entry, root)
		data = m.cpu.mem_read(root, len(slot))
		assert data[0x25] == 0xA5 and data[body_end:size] == guard, (entry, word)
		assert struct.unpack_from('>H', data, s['obSubtype'])[0] == word
		return data

	m.start()
	m.write('Camera_X_pos_coarse_back', 0x1700, 2)
	struct.pack_into('>I', slot, 0, s['Obj18'])
	modes = ('Stationary', 'Horizontal64', 'Horizontal128', 'Vertical64', 'Vertical128',
			'DiagonalUp', 'DiagonalDown', 'RisingTrap', 'Square32', 'Square96', 'Square160',
			'Square224', 'Horizontal256', 'Vertical96', 'SwitchWait', 'SwitchWait')
	for edge in range(4):
		rate = (s['v_oscillate'] + 0x2C + edge * 4) & 0xFFFFFF
		m.cpu.mem_write(rate, struct.pack('>h', -1 if edge & 1 else 1))
	for word in range(0x10000):
		mode = word & 15
		profile = word >> 8 & 15
		flip = (word ^ word >> 4 ^ word >> 8) & 3
		setting = (word >> 2 ^ word >> 10) & 63
		slot[s['obStatus']] = flip
		slot[s['PlatformMount_settings']] = setting
		data = construct('Obj18', word)
		phase = (word >> 13 & 3) ^ flip ^ int(mode in (9, 11))
		flags = int(bool(word & 0x80) and mode != 7) | ((word >> 10) & 4)
		assert data[s['Plat_phase']] == phase and data[s['Plat_flags']] == flags, word
		offset = struct.unpack_from('>h', data, s['Plat_movement'])[0]
		assert s['Plat_Movements'] + offset == s['Plat_' + modes[mode]], word
		assert bool(struct.unpack_from('>H', data, s['Plat_hanger'])[0]) == (6 <= profile <= 9), word
		count = 2 if 17 <= setting <= 20 else int(0 < setting < 32)
		assert data[s['PlatformMount_count']] == count, (word, setting)
		for child in range(1, count + 1):
			assert struct.unpack_from('>H', data, child * size + s['Mount_parent'])[0] == root & 0xFFFF

	m.start()
	m.write('Camera_X_pos_coarse_back', 0x1700, 2)
	struct.pack_into('>I', slot, 0, s['WheelCarrier'])
	slot[s['PlatformMount_settings']] = 0
	slot[s['Plat_state']] = 0xA5	# unused by wheels
	for word in range(0x10000):
		recipe = word & 15
		if recipe >= 8:
			recipe = 0
		slot[s['obStatus']] = word >> 4 & 3
		data = construct('WheelCarrier', word)
		assert data[s['Plat_state']] == 0xA5, word
		code = s['Springs' if recipe < 5 else 'Monitor_Carried' if recipe < 7 else 'Spikes']
		subtype = (0, 2, 0x10, 0x12, 0x30, s['MonitorType_Rings'], s['MonitorType_Shield'], 0xA0)[recipe]
		limit = (64 if word & 0x80 else 80) if word & 0x100 else 0
		assert data[s['wheel_limit']] == limit, word
		assert struct.unpack_from('>H', data, s['wheel_child'])[0] == (root + size) & 0xFFFF
		assert struct.unpack_from('>I', data, s['wheel_type'])[0] == code
		assert struct.unpack_from('>I', data, size)[0] == code
		assert struct.unpack_from('>H', data, size + s['obSubtype'])[0] == subtype, word
		assert data[size + s['obStatus']] == int(recipe == 3), word


def main():
    import native_test_core as c
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--rom', type=Path, required=True)
    p.add_argument('--listing', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--all-words', action='store_true', help='Exercise every ordinary platform and wheel subtype')
    args = p.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    m = c.Manager(args.rom, args.listing)
    checks = []
    guard = 0x3579006F

    def act(label, obj=None):
        m.act(label, obj, {c.UC_M68K_REG_D7: guard})
        assert m.cpu.reg_read(c.UC_M68K_REG_D7) == guard, (label, 'object loop counter')

    def fixture(setting=0, word=0x20, label='Obj18', root_index=0):
        m.start()
        m.write('Camera_X_pos_coarse_back', 0x700, 2)
        m.write('Camera_Max_Y_pos', 0x1000, 2)
        m.act('OscillateNumInit')
        obj = list(m.pool())[root_index]
        for f, v, n in [('code', m.s[label], 4), ('obX', 0x800, 2), ('obY', 0x400, 2),
                        ('obSubtype', word, 2), ('PlatformMount_settings', setting, 1)]:
            m.put(obj, f, v, n)
        act(label, obj)
        body = obj if label == 'Obj18' else m.get(obj, 'swing_body', 2) | 0xFF0000
        if label != 'Obj18': act('SwingingPtfm_Interact', obj)
        return obj, body

    def children(body):
        result = []
        ptr = m.get(body, 'PlatformMount_head', 2)
        while ptr:
            child = ptr | 0xFF0000
            assert child not in result and len(result) < 2
            assert m.get(child, 'Mount_parent', 2) == body & 65535
            result.append(child)
            ptr = m.get(child, 'Mount_next', 2)
        return result

    # Every selection is independent of raw settings, era and old Y flags.
    cases = 0
    for oid in (0x17, 0x18, 0xDB, 0xDC, 0xDD, 0xDE):
        for setting in range(64):
            for eras in range(8):
                row = with_mount((0x800, 0xE400, oid, eras << 5, 0xA5F3), setting)
                assert mount_settings(row) == setting
                assert decode(encode([row])) == [row]
                assert row[1] & 0xEFFF == 0xE400 and row[3] & 0xE0 == eras << 5 and row[4] == 0xA5F3
                cases += 1
    checks.append(f'{cases} complete record round trips: six payload bits, eras, flips, any-Y and full word')

    # Test both actual loaders, not a fixture-only decoding path.
    for oid in (0x17, 0x18, 0xDB, 0xDC, 0xDD, 0xDE):
        for setting in range(64):
            row = with_mount((0x800, 0xE400, oid, 0xE0, 0xA5F3), setting)
            m.fixture([row]);m.cam(0x700, 0x300);m.act('ObjectsManager')
            obj = next(iter(m.live().values()))
            assert m.get(obj, 'PlatformMount_settings') == setting, (oid, setting)
            assert m.get(obj, 'obSubtype') == 0xA5F3 and m.get(obj, 'obStatus') & 3 == 3
            assert m.get(obj, 'obY', 2) == 0x400
    checks.append('384 live loader cases: all platform art IDs and reserved payload codes, no render/status flag leakage')

    for label, shape in [('SwingingPtfm', 2), ('SwingingPtfm_ArtTerrain0', 0),
                         ('SwingingPtfm_ArtTerrain1', 1), ('SwingingPtfm_ArtRail', 3), ('SwingingPtfm_ArtBall', 4)]:
        for profile in range(16):
            for setting in range(m.s['PlatformMount_Count']):
                obj, body = fixture(setting, (profile << 8) | 0x26, label)
                assert m.get(body, 'obSubtype') == ((profile if profile < 12 else 0) << 8) | shape << 4
                assert m.get(body, 'PlatformMount_settings') == setting
                group = children(body)
                assert len(group) == (0 if setting == 0 else 2 if 17 <= setting <= 20 else 1), (label, profile, setting)
                for index, child in enumerate(group):
                    assert not m.get(child, 'respawn_addr', 2)
                    dx, dy = expected_offsets(setting, index)
                    assert m.get(child, 'obX', 2) == m.get(body, 'obX', 2) + dx
                    assert m.get(child, 'obY', 2) == m.get(body, 'obY', 2) - m.get(body, 'obHeight') + dy
                    before = (m.get(child, 'obX', 4), m.get(child, 'obY', 4), m.get(child, 'obRoutine'))
                    act(m.get(child, 'code') if 17 <= setting <= 20 else 'PlatformMount_Child', child)
                    assert before == (m.get(child, 'obX', 4), m.get(child, 'obY', 4), m.get(child, 'obRoutine'))
    checks.append(f"{5*16*m.s['PlatformMount_Count']} independent swing art/interaction/payload constructors; exact child count and no double update")

    for setting in range(1, m.s['PlatformMount_Count']):
        obj, body = fixture(setting)
        group = children(body)
        if setting <= 16: assert m.get(group[0], 'obSubtype') == setting - 1
        elif setting <= 20:
            by_x = sorted(group, key=lambda a: m.get(a, 'obX', 2))
            assert [m.get(a, 'obSubtype') for a in by_x] == [((setting - 17) >> 1) * 2, ((setting - 17) & 1) * 2]
            assert all(m.get(a, 'code') == m.s['PlatformMount_Child'] for a in by_x)
            assert all(m.get(a, 'Mount_kind', 2) == 0 for a in by_x)
            assert all(m.get(a, 'layout_id') == 0x14 for a in by_x)
            assert all(m.get(a, 'obRoutine') == 2 for a in by_x)
        elif setting == 21:
            assert m.get(group[0], 'obFrame') == 8 and m.get(group[0], 'obSubtype') == 0
        else:
            assert m.get(group[0], 'obAnim') == setting - 22
            assert m.get(group[0], 'Mount_kind', 2) == 2
            assert m.get(group[0], 'layout_id') == 0x12
        before = {a: (m.get(a, 'obX', 2), m.get(a, 'obY', 2)) for a in group}
        m.put(body, 'obX', 0x830, 2);m.put(body, 'obY', 0x412, 2)
        act('PlatformMount_Update', body)
        for child in group:
            assert (m.get(child, 'obX', 2), m.get(child, 'obY', 2)) == (before[child][0] + 48, before[child][1] + 18)
            if setting == 21:
                assert m.get(child, 'spikes_base_x_pos', 2) == m.get(child, 'obX', 2)
                assert m.get(child, 'spikes_base_y_pos', 2) == m.get(child, 'obY', 2)
        act('Plat_Unload', body)
        assert all(not m.get(a, 'code') for a in group)
    checks.append('all payload subtypes, independent spring colors, moving spike origins and group cleanup')

    check_unload_display_queues(m, act, fixture, children)
    checks.append('ordinary and released platform culls leave no queued payload sprites on the unload frame')
    check_swing_queue_retirement(m, act, fixture, children)
    checks.append('suspension teardown removes all queued child headers before reuse, in both allocation orders')

    # Either character can stand on a mounted monitor; carry and body sag/fall
    # must use that relationship rather than pretending they stand on the base.
    for who in ('v_player', 'v_player2'):
        obj, body = fixture(23, 0x10A0)
        child = children(body)[0]
        other = 'v_player2' if who == 'v_player' else 'v_player'
        m.put(other, 'code', 0)
        stand = (child - (m.s['v_objspace'] & 0xFFFFFF)) // m.s['object_size']
        m.put(child, 'obRender', 0x94)
        for f, v, n in [('obX', m.get(child, 'obX', 2), 2), ('obY', m.get(child, 'obY', 2) - 35, 2),
                        ('obStatus', 8, 1), ('standonobject', stand, 1)]:m.put(who, f, v, n)
        m.put(child, 'obStatus', 8 if who == 'v_player' else 16)
        x, y = m.get(who, 'obX', 2), m.get(who, 'obY', 2)
        m.put(body, 'obX', m.get(body, 'obX', 2) + 12, 2)
        m.put(body, 'obY', m.get(body, 'obY', 2) + 6, 2)
        act('PlatformMount_Update', body)
        assert m.get(who, 'obX', 2) == x + 12 and m.get(who, 'obY', 2) == y + 6, (who, hex(child), x, y, m.get(who, 'obX', 2), m.get(who, 'obY', 2), m.get(who, 'obStatus'), m.get(child, 'obStatus'))
        assert m.get(who, 'standonobject') == stand
        assert m.get(body, 'PlatformMount_standing') & (8 if who == 'v_player' else 16)
        act('Plat_Move', body)
        assert m.get(body, 'Plat_flags') & 8 and m.get(body, 'Plat_sag') == 4
    checks.append('both monitor riders translate once, retain standing indices, depress and arm the base platform')

    for setting in (1, 18, 21, 23):
        obj, body = fixture(setting, 0x1026, 'SwingingPtfm')
        group = children(body)
        for a in m.pool():
            if not m.get(a, 'code'):m.put(a, 'code', m.s['ObjNull'])
        m.put(obj, 'obStatus', 8);m.put(obj, 'swing_mode_timer', 29)
        spare = bytes([0xA5]) * (m.s['object_size'] - 0x3C)
        m.cpu.mem_write(body + 0x3C, spare)
        act('SwingingPtfm_DetachCheck', obj)
        assert m.get(body, 'obRoutine') == 10 and children(body) == group
        act('Platform_SuspendedBody', body)
        expected = bytearray(spare)
        expected[m.s['Plat_state'] - 0x3C] = 0  # detaching cancels sliding
        assert m.cpu.mem_read(body + 0x3C, len(spare)) == expected and children(body) == group
        act('SwingingPtfm_DelAll', obj)
        assert all(not m.get(a, 'code') for a in [obj, body] + group)
    checks.append('full-pool detachment retains all four payload families without new allocations')

    # Partial allocation must retry without duplicating the first spring. A
    # reused child slot belongs to its new owner, even if old metadata remains.
    obj, body = fixture(18)
    act('PlatformMount_Delete', body)
    for a in m.pool():
        if not m.get(a, 'code'):m.put(a, 'code', m.s['ObjNull'])
    act('PlatformMount_Update', body);assert not children(body)
    spare=[a for a in m.pool() if a != body][:2]
    for n,a in enumerate(spare,1):
        m.cpu.mem_write(a & 0xFFFFFF, bytes(m.s['object_size']))
        act('PlatformMount_Update',body)
        assert len(children(body))==n
    group=children(body);foreign=group[0];survivor=group[1]
    m.put(foreign,'code',m.s['ObjNull'])
    act('PlatformMount_Update',body)
    assert not children(body) and m.get(foreign,'code')==m.s['ObjNull']
    act(m.get(survivor,'code'),survivor);assert not m.get(survivor,'code')
    act('PlatformMount_Update',body);assert len(children(body))==1
    checks.append('full/partial pools retry; reused child survives and its orphan sibling retires')

    check_button_channels(m, act, fixture, children)
    checks.append('standalone buttons retain active channels on unload, and mount cleanup releases one hold')

    for who in ('v_player','v_player2'):
        for setting,strength in ((17,0xF000),(20,0xF600)):
            obj,body=fixture(setting);child=min(children(body),key=lambda a:m.get(a,'obX',2))
            m.put('v_player2' if who=='v_player' else 'v_player','code',0)
            for f,v,n in [('obX',m.get(child,'obX',2),2),('obY',m.get(child,'obY',2)-25,2),
                          ('obStatus',2,1),('obVelY',0x100,2)]:m.put(who,f,v,n)
            act('PlatformMount_Update',body)
            assert m.get(who,'obVelY',2)==strength, (who,setting,'spring launch')
            assert not m.get(who,'obStatus')&8
    checks.append('both actors launch from red/yellow mounted springs at the ordinary strengths')

    # Body metadata does not turn a broken monitor into a consumed platform.
    for oid in (0x18,0x17,0xDB,0xDC,0xDD,0xDE):
        row = with_mount((0x800, 0x400, oid, 0xE0, 0x20), 23)
        m.fixture([row]);m.cam(0x700, 0x300);m.act('ObjectsManager')
        root = next(iter(m.live().values()))
        entry = 'Obj18' if oid==0x18 else {0x17:'SwingingPtfm',0xDB:'SwingingPtfm_ArtTerrain0',0xDC:'SwingingPtfm_ArtTerrain1',0xDD:'SwingingPtfm_ArtRail',0xDE:'SwingingPtfm_ArtBall'}[oid]
        act(entry,root)
        body=root if oid==0x18 else m.get(root,'swing_body',2)|0xFF0000
        if oid!=0x18:act('SwingingPtfm_Interact',root)
        child = children(body)[0]
        m.put(child, 'obRoutine', 4);act('PlatformMount_Update', body)
        assert m.placement_read() == 0x82 and m.get(body,'code') in (m.s['Plat_Top'],m.s['Platform_SuspendedBody'])
        if oid==0x18:act('Plat_Unload',body)
        else:act('SwingingPtfm_DelAll',root)
        assert m.placement_read() == 2
        m.cam(0x1800,0x300);m.act('ObjectsManager');m.cam(0x700,0x300);m.act('ObjectsManager')
        root=next(a for a in m.pool() if m.get(a,'code')==m.s[entry])
        act(entry,root)
        body=root if oid==0x18 else m.get(root,'swing_body',2)|0xFF0000
        if oid!=0x18:act('SwingingPtfm_Interact',root)
        child=children(body)[0]
        assert m.get(child,'obRoutine')==8 and m.get(child,'obFrame')==11 and not m.get(child,'obColType'), (oid,m.placement_read(),m.get(body,'PlatformMount_flags'))
    checks.append('all six placement owners retain consumed-monitor state on backtracking, restoring their body with a broken box')
    assert m.s['object_size'] == 0x50
    check_live_storage(m, act, children)
    checks.append('long-path grip and mounts through falling, monitor-only state read, full-pool wheel retry and spent payload')
    if args.all_words:
        check_carrier_words(m)
        checks.append('131072 platform and wheel constructors, including reserved values, mount selection and SST guards')
    (args.output / 'native.json').write_text(json.dumps(checks, indent=2) + '\n')
    print('\n'.join('PASS ' + check for check in checks))


if __name__ == '__main__':
    main()
