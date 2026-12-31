#!/usr/bin/env python3
"""Execute both signpost modes, fast launch and S3&K airborne edge cases.

Native fixtures stub sound/DMA and provide explicit floor/wall distances.
The companion game runner checks actual terrain, rendering and results.
"""
import argparse
import json
import struct
from pathlib import Path
import native_test_core as c
from check_object_layouts import ZONES


class SignpostNative(c.Manager):
	floor = 1
	wall = 1
	ceiling = 1
	def hook(self, cpu, address, size, unused):
		for name, distance in (('ObjHitFloor', self.floor), ('ObjHitWallLeft', self.wall), ('ObjHitWallRight', self.wall), ('ObjHitCeiling', self.ceiling)):
			if address == self.s[name]:
				if callable(distance):
					actor=cpu.reg_read(c.UC_M68K_REG_A0)
					distance=distance(self.get(actor,'obX',2),self.get(actor,'obY',2))
				cpu.reg_write(c.UC_M68K_REG_D1, distance & 65535)
				sp=cpu.reg_read(c.UC_M68K_REG_A7)&0xFFFFFF
				target=int.from_bytes(cpu.mem_read(sp,4),'big')
				cpu.reg_write(c.UC_M68K_REG_A7,sp+4)
				cpu.reg_write(c.UC_M68K_REG_PC,target)
				return
		super().hook(cpu,address,size,unused)


def check_finish_player_states(m, setup, act):
	for mode in (0, 2):
		for routine in (6, 14):
			for state in ('grounded', 'airborne', 'missing', 'hurt', 'dead', 'placement', 'frames'):
				obj = setup()
				m.write('Player_mode', mode, 2)
				m.put(obj, 'obRoutine', routine)
				m.put('v_player', 'obStatus', 0 if state == 'grounded' else 2)
				if state == 'missing':
					m.put('v_player', 'code', 0)
				if state in ('hurt', 'dead'):
					m.put('v_player', 'obRoutine', 4 if state == 'hurt' else 6)
				if state in ('placement', 'frames'):
					m.write('Debug_placement_mode', 1 if state == 'placement' else 2, 2)
				act('Signpost_EndLevel', obj)
				assert m.get(obj, 'obRoutine') == 8 and m.get('v_endcard', 'code') == m.s['GotThrough'], (mode, routine, state)
				assert m.read('f_lockctrl') == m.s['PlayerInputLock_Automatic']
				for logical in ('v_jpadholdlogical', 'v_jpadholdlogical2'):
					assert m.read(logical, 2) == m.s['btnR'] << 8
			# Debug entry/exit clears the lock; the completed sign owns its return.
			m.write('f_lockctrl', 0)
			m.write('v_jpadholdlogical', 0xFFFF, 2)
			m.write('v_jpadholdlogical2', 0xFFFF, 2)
			act('Signpost_RunRight', obj)
			assert m.read('f_lockctrl') == m.s['PlayerInputLock_Automatic']
			assert m.read('v_jpadholdlogical', 2) == m.read('v_jpadholdlogical2', 2) == m.s['btnR'] << 8
			for lock in ('PlayerInputLock_Over', 'PlayerInputLock_Drowning'):
				m.write('f_lockctrl', m.s[lock])
				m.write('v_jpadholdlogical', 0, 2)
				m.write('v_jpadholdlogical2', 0, 2)
				act('Signpost_RunRight', obj)
				assert m.read('f_lockctrl') == m.s[lock]
				assert not m.read('v_jpadholdlogical', 2) and not m.read('v_jpadholdlogical2', 2)


def check_restore_queues(m, rom, zone, act, era):
	"""Compare both complete queues to the selected act's ROM records."""
	s = m.s
	slot = zone*s['ActsPerZone']+act
	def requests(base):
		count = struct.unpack_from('>h', rom, base)[0]+1
		return list(struct.iter_unpack('>IH', rom[base+2:base+2+count*6]))

	def verify(start, end, expected):
		size = s[end]-s[start]
		assert len(expected)*6 <= size, (zone, act, era, start, 'queue overflow')
		data = m.cpu.mem_read(s[start] & 0xFFFFFF, size)
		actual = list(struct.iter_unpack('>IH', data))
		assert actual[:len(expected)] == expected, (zone, act, era, start, actual, expected)
		assert not any(src for src, _ in actual[len(expected):]), (zone, act, era, start, 'stale requests')

	table = struct.unpack_from('>I', rom, s['LevelArt_TimezoneTable']+4*era)[0]
	header = table+slot*12
	ids = [rom[header]]
	if zone == s['id_MMZ'] and act < 2:
		if act == 0:
			ids.append(s['plcid_MMZ1_SawGF' if s['TimeTravel'] and era == 2 else 'plcid_MMZ1_Saw'])
		ids.append(s['plcid_MMZ_GeneratorPast' if s['TimeTravel'] and era == 1 else 'plcid_MMZ_Generator'])
	ids.append(rom[header+4])
	staged = []
	for ident in ids:
		if ident:
			offset = struct.unpack_from('>h', rom, s['ArtLoadCues']+2*ident)[0]
			tag = 1 << s['PLCKos_SourceBit'] if offset & s['PLCKos_IndexFlag'] else 0
			base = s['ArtLoadCues']+(offset & ~s['PLCKos_IndexFlag'])
			staged.extend((src | tag, dest) for src, dest in requests(base))
	verify('v_plc_buffer', 'v_plc_buffer_only_end', staged)

	index = s['KosMLoadCues']
	modules = requests(index+struct.unpack_from('>h', rom, index+2*slot)[0])
	if modules:
		src, dest = modules[0]
		modules[0] = (src+2, dest)  # initialization consumes the first archive's size word
	verify('Kos_module_queue', 'Kos_module_queue_End', modules)


def check_bonus_loading(m, setup, act, rom):
	s = m.s
	for slot in range(s['LevelActCount']):
		zone, current_act = divmod(slot, s['ActsPerZone'])
		for era in range(4):
			obj = setup()
			m.write('Current_ZoneAndAct', zone*256+current_act, 2)
			m.write('Current_Timezone', era)
			act('Signpost', obj)
			assert m.get(obj, 'signpost_art_owned')
			assert m.read('v_plc_buffer', 4) == s['Kospm_Bonus'] | 0x80000000
			assert m.read('v_plc_buffer', 6) & 65535 == s['ArtTile_Hidden_Points']*32
			second = (s['v_plc_buffer']+6) & 0xFFFFFF
			assert not any(m.cpu.mem_read(second, 4)), (zone, current_act, era, 'duplicate finish request')
			if era == 0:
				for _ in range(12):
					act('Signpost', obj)
				assert not any(m.cpu.mem_read(second, 4)), 'updates requeued the approach PLC'

			# At exactly $200 the sign must wait for both busy queues,
			# keeping ownership until it can submit the complete restore.
			m.write('Camera_X_pos', 0x600, 2)
			m.write('Camera_X_pos_coarse_back', 0x580, 2)
			act('Signpost', obj)
			assert m.get(obj, 'signpost_art_owned')
			m.write('v_plc_buffer', 0, 6)
			m.write('Kos_modules_left', 1, 2)
			act('Signpost', obj)
			assert m.get(obj, 'signpost_art_owned') and not m.read('v_plc_buffer', 4)
			m.write('Kos_modules_left', 0, 2)
			act('Signpost', obj)
			assert not m.get(obj, 'signpost_art_owned') and m.get(obj, 'signpost_loaded') == 255
			check_restore_queues(m, rom, zone, current_act, era)

	for who in ('v_player', 'v_player2'):
		obj = setup(px=0x600)
		m.put(obj, 'code', m.s['Obj7D']); m.put(obj, 'obSubtype', 3)
		m.put(who, 'obX', 0x800, 2)
		act('Obj7D', obj)
		assert m.read('v_score', 4) == 10 and m.get(obj, 'obRoutine') == 2
		assert m.get(obj, 'obGfx', 2) == m.s['ArtTile_Hidden_Points'] | 0x8000
		initial = m.get(obj, 'objoff_34', 2)
		for update in range(1, 13):
			act('Obj7D', obj)
			assert m.get(obj, 'objoff_34', 2) == initial-update
			assert m.read('v_score', 4) == 10
		assert not m.read('v_plc_buffer', 4), 'popup duplicated the signpost PLC'


def check_layouts(m, act):
	"""Exercise the MD upload and the CD loader for every authored finish."""
	visits = 0
	for zone, name in enumerate(ZONES):
		for number in range(1, 5):
			rows = m.rows(f'{name}_{number}.bin')
			for i, (x, flags, oid, eras, subtype) in enumerate(rows):
				if oid != 0x7E:
					continue
				assert flags & 0x8000, (name, number, i, 'missing any-Y in layout')
				y = flags & 0xFFF
				for era, mask in enumerate((0x40, 0x20, 0x80, 0x80)):
					if not eras & mask:
						continue
					m.start()
					m.write('Current_ZoneAndAct', zone << 8 | (number-1), 2)
					m.write('Current_Timezone', era)
					# Keep the origin outside the ordinary loading strip.
					m.cam(max(0, x-160), 0 if y > 512 else 0x600)
					m.act('ObjectsManager')
					live = m.verify(rows, m.s[f'ObjPos_{name}{number}'])
					assert m.placement_handle(i) in live, (name, number, era, 'missing finish')
					sign = live[m.placement_handle(i)]
					assert m.get(sign, 'code') == m.s['Signpost']
					address = m.s['MCD_ObjectPlacements_Sub'] + i*m.s['omSize'] + m.s['omY']
					assert int.from_bytes(m.sub.mem_read(address, 2), 'big') == flags
					visits += 1
					if subtype & 9:
						continue  # sky drops and multi-exit selection have dedicated cases
					m.write('f_timecount', 1)
					m.put('v_player', 'obStatus', 2)
					m.put('v_player', 'obY', max(0, y-460), 2)
					m.put('v_player', 'obX', x-1, 2)
					act('Signpost_Init', sign)
					assert m.read('f_timecount') and m.get(sign, 'obRoutine') == 2
					m.put('v_player', 'obX', x+48, 2)
					act('Signpost_Main', sign)
					assert m.get(sign, 'obRoutine') == 4 and not m.read('f_timecount'), (name, number, era)
	assert visits
	return visits


def check_routes(m, act):
	# Give the writer unflagged Y words. Only the three Present signs
	# should load outside the strip, even with another era and ID nearby.
	s = m.s
	queue = (s['v_spritequeue'] + 0x200) & 0xFFFFFF
	def approach(heights, wrap=False, stagger=False):
		rows = [(0x240, 0x400, 0x7E, 0x20, 8), (0x240, 0x480, 0x15, 0xE0, 0)]
		rows += [(0x240 + (i*64 if stagger else 0), y, 0x7E, 0xE0, 0xA50C) for i, y in enumerate(heights)]
		base = m.fixture(rows)
		for i, (_, y, oid, _, _) in enumerate(rows):
			address = base + i*s['omSize'] + s['omY']
			assert int.from_bytes(m.cpu.mem_read(address, 2), 'big') == (y | 0x8000 if oid == 0x7E else y)
		m.write('Camera_Min_Y_pos', 0xFF00 if wrap else 0, 2)
		m.cam(0x180, 0)
		m.act('ObjectsManager')
		live = m.verify(rows, base)
		assert set(live) == {m.placement_handle(i) for i in range(2, len(rows))}, live
		m.write('f_timecount', 1)
		m.put('v_player', 'obX', 0x230, 2)
		m.put('v_player', 'obStatus', 2)
		for a in live.values():
			act('Signpost', a)
		assert m.read('v_plc_buffer', 4) == s['Kospm_Bonus'] | 0x80000000
		assert not any(m.cpu.mem_read((s['v_plc_buffer']+6) & 0xFFFFFF, 4)), 'duplicate bonus art'
		return list(live.values())

	# Only the last waiting exit releases the shared art. A running flash
	# retains its clock even then.
	for ring in (1, 2):
		first, last = approach((0x100, 0x400))
		m.write('v_plc_buffer', 0, 6)
		m.write('v_gfxbigring', ring)
		m.cam(0x40, 0)
		m.write('Camera_X_pos_coarse_back', 0xFF80, 2)
		act('Signpost', first)
		assert not m.get(first, 'signpost_art_owned') and m.get(last, 'signpost_art_owned')
		assert not m.read('v_plc_buffer', 4) and not m.read('Kos_modules_left', 2)
		assert m.read('v_gfxbigring') == ring and not m.read('TwinWalker_ArtFrame')
		act('Signpost', last)
		assert not m.get(last, 'signpost_art_owned')
		assert m.read('v_plc_buffer', 4) and m.read('Kos_modules_left', 2)
		assert m.read('v_gfxbigring') == (0 if ring == 1 else 2)
		assert m.read('TwinWalker_ArtFrame') == 255

	for heights in ((0x100, 0x400, 0x700), (0x700, 0x400, 0x100)):
		for player_y, expected in ((0, 0x100), (0x280, 0x100), (0x281, 0x400),
				(0x400, 0x400), (0x580, 0x400), (0x581, 0x700), (0x7FF, 0x700)):
			signs = approach(heights)
			winner = signs[heights.index(expected)]
			m.put('v_player', 'obX', 0x280, 2)  # skip the old 32-pixel window
			m.put('v_player', 'obY', player_y, 2)
			# Earlier slots may already be queued when a later sign wins.
			for a in signs:
				act('DisplaySprite', a)
			assert int.from_bytes(m.cpu.mem_read(queue, 2), 'big') == 6
			for a in signs:
				if m.get(a, 'code'):
					act('Signpost_Main', a)
					assert bool(m.read('f_timecount')) == (a != winner), (heights, player_y, a)
			assert list(m.live().values()) == [winner] and m.get(winner, 'obRoutine') == 4
			assert m.get(winner, 'obSubtype') == 0xA50C
			assert int.from_bytes(m.cpu.mem_read(queue, 4), 'big') == 0x20000 | (winner & 65535)
			assert m.placement_data(5) == bytes((0, 0, 128, 128, 128))
			for x in (0x800, 0x180):
				m.cam(x, 0)
				m.act('ObjectsManager')
			assert list(m.live().values()) == [winner], 'discarded route respawned'

	# The nearest sign across the vertical seam wins even before a later slot
	# initializes. A late sign after a launch cannot steal the finish.
	first, last = approach((0x7C0, 0x200), wrap=True)
	m.put(last, 'obRoutine', 0)
	m.put('v_player', 'obX', 0x240, 2)
	m.put('v_player', 'obY', 0x10, 2)
	m.put('v_player', 'obStatus', 0)
	m.put('v_player', 'obInertia', s['Signpost_LaunchSpeed'], 2)
	act('Signpost_Main', first)
	assert m.get(first, 'obRoutine') == 10 and not m.get(last, 'code')
	m.put(last, 'code', s['Signpost'])
	m.put(last, 'obSubtype', 8)
	act('Signpost', last)
	assert not m.get(last, 'code') and m.get(first, 'obRoutine') == 10

	# The bottom exit comes first in X, but the middle path ends later.
	low, middle, top = approach((0x700, 0x400, 0x100), stagger=True)
	# A separate sign and a sky drop are neither candidates nor cleanup targets.
	independent = list(m.pool())[-2:]
	for post, subtype in zip(independent, (0, 9)):
		m.put(post, 'code', s['Signpost'])
		m.put(post, 'obSubtype', subtype)
		m.put(post, 'obY', 0x3FF, 2)
	m.put('v_player', 'obY', 0x3FF, 2)
	m.put('v_player', 'obX', 0x241, 2)
	act('Signpost_Main', low)
	assert m.read('f_timecount') and len(m.live()) == 3
	m.put('v_player', 'obX', 0x281, 2)
	act('Signpost_Main', middle)
	assert not m.read('f_timecount') and list(m.live().values()) == [middle]
	assert all(m.get(post, 'code') == s['Signpost'] for post in independent)


def main():
	p=argparse.ArgumentParser(description=__doc__)
	for name in ('rom','listing','output'):p.add_argument('--'+name,type=Path,required=True)
	args=p.parse_args();m=SignpostNative(args.rom,args.listing);checks=[]
	guard=0x12345678
	def act(label,obj):
		m.write('VDP_Command_Buffer_Slot',m.s['VDP_Command_Buffer']&65535,2)
		m.act(label,obj,{c.UC_M68K_REG_D7:guard})
		assert m.cpu.reg_read(c.UC_M68K_REG_D7)==guard,(label,'d7')
	def setup(subtype=0,px=0x7F0):
		m.start();m.floor=m.wall=m.ceiling=1
		m.write('Camera_X_pos',0x780,2);m.write('Camera_Y_pos',0x200,2)
		m.write('Camera_X_pos_coarse_back',0x700,2);m.write('Camera_Max_X_pos',0x780,2)
		m.write('v_scorelife',5000,4);m.write('f_timecount',1)
		obj=next(iter(m.pool()))
		for f,v,n in [('code',m.s['Signpost'],4),('obX',0x800,2),('obY',0x300,2),('obSubtype',subtype,2)]:m.put(obj,f,v,n)
		for who in ('v_player','v_player2'):
			for f,v,n in [('code',m.s['Obj01'],4),('obX',px,2),('obY',0x300,2),('obRoutine',2,1),('obAnim',2,1),('obVelY',0xFF00,2)]:m.put(who,f,v,n)
		return obj
	visits = check_layouts(m, act)
	checks.append(f'{visits} sign placements across all acts and eras load outside the vertical band')
	for delta in (-460, -129, 127, 128, 160):
		obj = setup(4)
		m.put('v_player', 'obY', 0x300+delta, 2)
		act('Signpost_Init', obj)
		m.put('v_player', 'obX', 0x801, 2)
		act('Signpost_Main', obj)
		assert m.get(obj, 'obRoutine') == (4 if delta < 128 else 2)
		assert bool(m.read('f_timecount')) == (delta >= 128)
	checks.append('MMZ finish accepts high approaches and excludes lower paths from +128')
	check_bonus_loading(m, setup, act, args.rom.read_bytes())
	checks.append('hidden bonuses: one approach PLC, no update/popup reload, either collector and ordinary visible lifetime')
	checks.append('all acts and eras: wait at the retreat boundary and restore both complete queues')
	for word in (0,0xFFFC):
		obj=setup(word);act('Signpost_Init',obj)
		assert m.get(obj,'obRoutine')==2 and m.get(obj,'obY',2)==0x300 and m.read('f_timecount')
		m.put('v_player','obX',0x801,2);act('Signpost_Main',obj)
		assert m.get(obj,'obRoutine')==4 and not m.read('f_timecount')
		assert m.get(obj,'obSubtype')==word
	checks.append('placed entry remains stationary and preserves the complete subtype word')
	obj=setup();act('Signpost_Init',obj);m.put('v_player','obX',0x801,2)
	act('Signpost_Main',obj)
	# A jump uses the rolling animation and upward velocity but must not
	# uproot a placed sign in its ordinary stationary spin.
	m.put('v_player2','code',0)
	act('Signpost_Spin',obj)
	assert m.get(obj,'obRoutine')==4 and m.get(obj,'obVelY',2)==0
	assert not m.read('v_score',4)
	m.write('v_rings',37,2)
	m.put('v_player','obVelY',0,2);m.put('v_player2','obVelY',0,2);act('Signpost_Spin',obj)
	sparkle=next(a for a in m.pool() if m.get(a,'code')==m.s['Ring_Sparkle'])
	assert m.get(sparkle,'obGfx',2)==m.s['ArtTile_Ring']
	assert not m.get(sparkle,'obColType') and m.get(sparkle,'obFrame')==1
	for _ in range(24):act('Ring_Sparkle',sparkle)
	assert m.get(sparkle,'code')==m.s['DeleteObject'] and m.read('v_rings',2)==37
	act('DeleteObject',sparkle);assert not m.get(sparkle,'code')
	checks.append('stationary sign emits non-collectible four-frame sparkles, never real rings')
	for speed,air,launched in ((0x600,0,False),(0x7FF,0,False),(0x800,0,True),(0x1000,0,True),(0x800,2,False),(0xF800,0,False)):
		obj=setup();act('Signpost_Init',obj)
		m.put('v_player','obX',0x830,2) # deliberately skip old 32px trigger window
		m.put('v_player','obInertia',speed,2);m.put('v_player','obStatus',air)
		act('Signpost_Main',obj)
		assert m.get(obj,'obRoutine')==(10 if launched else 4),(speed,air)
		assert m.get(obj,'obVelY',2)==(0xFC00 if launched else 0)
		assert m.get(obj,'obX',2)==0x800 and m.get(obj,'obVelX',2)==0
		assert m.get(obj,'obSubtype')==int(launched)
	checks.append('fast crossing threshold, negative speed, airborne pass and skipped-window crossing')
	for word in (1,0xFFFF):
		obj=setup(word);act('Signpost_Init',obj)
		assert m.get(obj,'obRoutine')==10 and m.get(obj,'obY',2)==0x1E0
		assert m.get(obj,'obAnim')==1 and not m.read('f_timecount')
		assert m.read('Camera_Min_X_pos',2)==m.read('Camera_Max_X_pos',2)==0x780
	checks.append('sky subtype starts camera-relative, spinning and arena/clock locked')
	# Only airborne signs accept hit checks, even when called directly.
	for routine in (0,2,4,6,8,12,14,16,18):
		obj=setup(px=0x800);m.put(obj,'obRoutine',routine)
		act('Signpost_CheckPlayerHit',obj)
		assert m.get(obj,'obRoutine')==routine and not m.read('v_score',4)
		assert not m.get(obj,'obVelX',2) and not m.get(obj,'obVelY',2)
	checks.append('only routine 10 accepts upward hits; all other states remain immune')
	# Range boundaries, valid animation/upward speed, live and unhurt only.
	for who in ('v_player','v_player2'):
		for dx,dy,anim,vy,routine,live,hit in (
			(-32,-24,2,0xFF00,2,1,True),(31,23,2,0xFFFF,2,1,True),
			(-33,0,2,0xFF00,2,1,False),(32,0,2,0xFF00,2,1,False),
			(0,-25,2,0xFF00,2,1,False),(0,24,2,0xFF00,2,1,False),
			(0,0,2,0,2,1,False),(0,0,2,1,2,1,False),
			(0,0,0,0xFF00,2,1,False),(0,0,2,0xFF00,4,1,False),
			(0,0,2,0xFF00,2,0,False),(0,0,2,0xFF00,2,1,True)):
			obj=setup();m.put(obj,'obRoutine',10);other='v_player2' if who=='v_player' else 'v_player'
			m.put(other,'code',0)
			for f,v,n in [('code',m.s['Obj01'] if live else 0,4),('obX',0x800+dx,2),('obY',0x300+dy,2),('obAnim',anim,1),('obVelY',vy,2),('obRoutine',routine,1)]:m.put(who,f,v,n)
			act('Signpost_CheckPlayerHit',obj)
			assert m.read('v_score',4)==(10 if hit else 0),(who,dx,dy,anim,vy,routine)
			pops=[a for a in m.pool() if m.get(a,'code')==m.s['Points']]
			assert len(pops)==int(hit)
			if hit:
				assert m.get(pops[0],'points_parent',2)==m.s[who]&65535
				assert m.get(obj,'obVelX',2)==((-dx if dx else 8)*16)&65535
				assert m.get(obj,'obVelY',2)==0xFE00 and m.get(obj,'signpost_hit_delay')==32
				for _ in range(32):act('Signpost_CheckPlayerHit',obj)
				assert m.read('v_score',4)==10 and m.get(obj,'signpost_hit_delay')==0
				act('Signpost_CheckPlayerHit',obj);assert m.read('v_score',4)==20
	checks.append('both actors: exact hit boundaries, upward roll, owner popup, velocity and 32-update cooldown')
	obj=setup();m.put(obj,'obRoutine',10);act('Signpost_CheckPlayerHit',obj)
	assert m.read('v_score',4)==20
	assert {m.get(a,'points_parent',2) for a in m.pool() if m.get(a,'code')==m.s['Points']}=={m.s['v_player']&65535,m.s['v_player2']&65535}
	checks.append('simultaneous player hits both score, preserving the second actor across allocations')
	obj=setup();m.put(obj,'obRoutine',10)
	for a in m.pool():
		if a!=obj:m.put(a,'code',m.s['ObjNull'])
	act('Signpost_CheckPlayerHit',obj);assert m.read('v_score',4)==20 and m.get(obj,'obVelY',2)==0xFE00
	act('Signpost_SpawnAirSparkle',obj)
	checks.append('full pool preserves physics and awards without popup/sparkle allocations')
	for x,vx,wall,bounce in ((0x8A9,0x100,1,True),(0x797,0xFF00,1,True),(0x800,0x100,-1,True),(0x800,0xFF00,-1,True),(0x800,0x100,1,False),(0x800,0xFF00,1,False)):
		obj=setup();m.wall=wall;m.put(obj,'obX',x,2);m.put(obj,'obVelX',vx,2)
		act('Signpost_CheckWall',obj);assert m.get(obj,'obVelX',2)==((-vx if bounce else vx)&65535)
	checks.append('both camera edges and both terrain wall sensors reflect horizontal speed')
	for y,vy,floor,land in ((0x24F,0, -2,False),(0x260,0xFF00,-2,False),(0x260,0,1,False),(0x260,0,0,True),(0x260,0,-2,True)):
		obj=setup();m.put('v_player','code',0);m.put('v_player2','code',0)
		m.put(obj,'obRoutine',10);m.put(obj,'obY',y,2);m.put(obj,'obVelY',vy,2);m.floor=floor;m.write('Vint_runcount',1,4)
		m.put(obj,'signpost_sky_pending',int(y<0x250))
		act('Signpost_Fall',obj)
		assert m.get(obj,'obRoutine')==(12 if land else 10)
		assert m.get(obj,'obVelY',2)==(0 if land else (vy+12)&65535)
		if land:assert m.get(obj,'obY',2)==y+floor and m.get(obj,'objoff_34',2)==64
	for mode in (0,1,2):
		obj=setup();m.write('Player_mode',mode,2);m.put(obj,'objoff_34',64,2);m.put(obj,'obRoutine',12)
		m.put('v_player','code',0);m.put('v_player2','code',0)
		for _ in range(64):act('Signpost_Landed',obj)
		assert m.get(obj,'obRoutine')==12
		act('Signpost_Landed',obj)
		assert m.get(obj,'obRoutine')==14 and m.get(obj,'obAnim')==(4 if mode==2 else 3)
		assert not m.read('f_lockctrl'), 'Controls locked before results began'
	checks.append('gravity $C, ascending/high-screen floor rejection, 65-update landing spin and character portraits')
	# Corners only collide on one of the three probes. Deepest penetration
	# must be corrected and the orthogonal coordinate restored.
	for vx,corrected in ((0x100,0x7fb),(0xff00,0x805)):
		obj=setup();m.put(obj,'obVelX',vx,2)
		m.wall=lambda x,y: -5 if y==0x2e8 else (-2 if y==0x318 else 1)
		act('Signpost_CheckWall',obj)
		assert m.get(obj,'obX',2)==corrected and m.get(obj,'obY',2)==0x300
		assert m.get(obj,'obVelX',2)==(-vx)&65535
	obj=setup();m.put(obj,'obVelY',0xfe00,2)
	m.ceiling=lambda x,y: -4 if x==0x810 else 1
	act('Signpost_CheckCeiling',obj)
	assert m.get(obj,'obX',2)==0x800 and m.get(obj,'obY',2)==0x304
	assert m.get(obj,'obVelY',2)==0x200
	# Fake fast launch and slow spin never create a boss or results until
	# settlement. Both stationary and landed signs stay anchored.
	for speed,routine in ((0x800,10),(0x600,4)):
		obj=setup(2)
		m.write('Current_ZoneAndAct',m.s['id_SMZ']*256+1,2)
		act('Signpost_Init',obj)
		m.put('v_player','obX',0x801,2);m.put('v_player','obInertia',speed,2);m.put('v_player','obStatus',0)
		act('Signpost_Main',obj)
		assert m.get(obj,'obRoutine')==routine and not any(m.get(a,'code')==m.s['MechaSonic'] for a in m.pool())
		assert not m.get('v_endcard','code') and not m.read('Dynamic_Resize_Routine')
		if routine==4:
			act('Signpost_Spin',obj)
			assert m.get(obj,'obRoutine')==4 and m.get(obj,'obVelY',2)==0
			assert not m.read('v_score',4)
		m.put(obj,'obRoutine',12);m.put(obj,'signpost_hit_delay',0)
		m.put(obj,'obVelX',0,2);m.put(obj,'obVelY',0,2)
		m.put(obj,'objoff_34',1,2)
		act('Signpost_Landed',obj)
		assert m.get(obj,'obRoutine')==12 and not m.get(obj,'objoff_34',2)
		assert not m.get(obj,'obVelX',2) and not m.get(obj,'obVelY',2)
		assert not m.read('v_score',4) and not any(m.get(a,'code')==m.s['MechaSonic'] for a in m.pool())
		m.put(obj,'obRoutine',12);m.put(obj,'objoff_34',0,2)
		m.put(obj,'obX',0x840,2);m.put(obj,'obY',0x320,2)
		act('Signpost_Landed',obj);assert m.get(obj,'obRoutine')==14
		act('Signpost_EndLevel',obj)
		boss=next(a for a in m.pool() if m.get(a,'code')==m.s['MechaSonic'])
		assert m.get(boss,'obX',2)==0x800 and m.get(boss,'MS_sign_y',2)==0x320
		assert m.get(obj,'obRoutine')==16 and m.read('Dynamic_Resize_Routine')==1
		assert not m.get('v_endcard','code')
	checks.append('grounded and landed spins remain anchored, trap fast launch, deferred boss, arena anchor and rebounds')
	# Mecha uses the real floor callback at his own X, not the sign's Y.
	# Model the local sensor's bounded range (including empty tiles).
	obj=setup();m.put(obj,'obHeight',31);m.put(obj,'obY',0x300,2)
	for x,surface in ((0x800,0x344),(0x808,0x338),(0x810,0x2e0),(0x818,0x390)):
		m.put(obj,'obX',x,2)
		m.floor=lambda px,y: max(-31,min(31,surface-y-32))
		act('MS_TrackSurface',obj)
		assert m.get(obj,'obY',2)==surface-32,(x,surface,m.get(obj,'obY',2))
		assert not int.from_bytes(m.cpu.mem_read((obj+m.s['obY']+2)&0xffffff,2),'big')
	old=m.get(obj,'obY',2)
	m.floor=31
	act('MS_TrackSurface',obj)
	assert m.get(obj,'obY',2)==old,'Empty column must not pull the boss down indefinitely'
	# Execute the actual strike state across a changing surface.
	obj=setup();other=next(a for a in m.pool() if a!=obj)
	m.put(obj,'code',m.s['MechaSonic']);m.put(obj,'MS_phase',3)
	m.put(obj,'MS_sign',other,2);m.put(obj,'obHeight',31)
	m.put(obj,'obX',0x860,2);m.put(obj,'obY',0x300,2);m.put(obj,'obVelX',0xf800,2)
	m.put(other,'code',m.s['Signpost']);m.put(other,'obX',0x780,2)
	m.floor=lambda x,y: max(-31,min(31,(0x330 if x>=0x840 else 0x370)-y-32))
	for _ in range(8):
		act('MS_Strike',obj)
		x=m.get(obj,'obX',2)
		assert m.get(obj,'obY',2)==(0x310 if x>=0x840 else 0x350)
		assert m.get(obj,'MS_phase')==3 and m.get(other,'code')==m.s['Signpost']
	checks.append('Mecha follows raised/lowered terrain during entrance, with bounded empty-column fallback')
	check_finish_player_states(m,setup,act)
	checks.append('both spins: unconditional results, shared rightward input, Debug recovery and death-lock precedence')
	obj=setup();act('Signpost_SpawnAirSparkle',obj)
	sparkle=next(a for a in m.pool() if m.get(a,'code')==m.s['Signpost_AirSparkle'])
	assert m.get(sparkle,'obGfx',2)==m.s['ArtTile_Ring']
	xs=[];tiers=set()
	for _ in range(32):
		act('Signpost_AirSparkle',sparkle);assert 1<=m.get(sparkle,'obFrame')<m.s['Map_Ring_frames'];xs.append(m.get(sparkle,'obX',2));tiers.add(m.get(sparkle,'obPriority',2))
	assert min(xs)<0x800<max(xs) and tiers=={0x280,0x380}
	act('Signpost_AirSparkle',sparkle);assert not m.get(sparkle,'code')
	checks.append('32-update orbit sparkle alternates depth, crosses its origin and deletes cleanly')
	check_routes(m, act)  # fixtures replace the layout pointer
	checks.append('alternate exits, both slot orders, midpoint ties, wrap, staggered X, queue cleanup and late arrivals')
	args.output.parent.mkdir(parents=True,exist_ok=True)
	args.output.write_text(json.dumps({'passed':True,'checks':checks},indent=2)+'\n')
	print(f'{len(checks)} signpost groups passed')

if __name__=='__main__':main()
