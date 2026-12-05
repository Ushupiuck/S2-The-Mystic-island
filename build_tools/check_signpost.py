#!/usr/bin/env python3
"""Execute both signpost modes, fast launch and S3&K airborne edge cases.

Native fixtures stub sound/DMA and provide explicit floor/wall distances.
The companion game runner checks actual terrain, rendering and results.
"""
import argparse
import json
from pathlib import Path
import native_test_core as c


class SignpostNative(c.Manager):
	floor = 1
	wall = 1
	def hook(self, cpu, address, size, unused):
		for name, distance in (('ObjHitFloor', self.floor), ('ObjHitWallLeft', self.wall), ('ObjHitWallRight', self.wall)):
			if address == self.s[name]:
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


def check_bonus_loading(m, setup, act):
	for zone in range(16):
		for current_act in range(4):
			obj = setup()
			m.write('Current_ZoneAndAct', zone*256+current_act, 2)
			act('Signpost_LoadBonusArt', obj)
			wanted = zone == 0 and current_act < 2 or zone == 8 and current_act == 0
			assert m.read('HiddenBonus_ArtState') == int(wanted), (zone, current_act)
			if wanted:
				bank = 'ArtTile_'+('SMZ' if zone == 8 else 'GHZ')+'_Hidden_Points'
				assert m.read('v_plc_buffer', 4) == m.s['Kospm_Bonus'] | 0x80000000
				assert m.read('v_plc_buffer', 6) & 65535 == m.s[bank]*32

	obj = setup()
	queue, size = m.s['v_plc_buffer'] & 0xFFFFFF, m.s['v_plc_buffer_end']-m.s['v_plc_buffer']
	full = b'\x12'*size
	m.cpu.mem_write(queue, full)
	act('HiddenBonus_LoadArt', obj)
	assert not m.read('HiddenBonus_ArtState') and m.cpu.reg_read(c.UC_M68K_REG_SR) & 1
	assert bytes(m.cpu.mem_read(queue, size)) == full, 'cold request overflowed the busy PLC queue'
	m.cpu.mem_write(queue, bytes(size))
	act('HiddenBonus_LoadArt', obj)
	pending = bytes(m.cpu.mem_read(queue, size))
	assert m.read('HiddenBonus_ArtState') == 1 and m.cpu.reg_read(c.UC_M68K_REG_SR) & 1
	act('HiddenBonus_LoadArt', obj)
	assert bytes(m.cpu.mem_read(queue, size)) == pending, 'duplicate bonus PLC'
	act('ClearPLC', obj)
	assert not m.read('HiddenBonus_ArtState'), 'cancelled load became resident'
	act('HiddenBonus_LoadArt', obj)
	assert bytes(m.cpu.mem_read(queue, size)) == pending, 'cancelled load did not retry'
	# Only this fixture substitutes the completed PLC/VBlank boundary.
	m.cpu.mem_write(queue, bytes(size))
	act('HiddenBonus_LoadArt', obj)
	assert m.read('HiddenBonus_ArtState') == 255 and not m.cpu.reg_read(c.UC_M68K_REG_SR) & 1
	act('ClearPLC', obj)
	assert m.read('HiddenBonus_ArtState') == 255

	for who in ('v_player', 'v_player2'):
		obj = setup(px=0x600)
		m.put(obj, 'code', m.s['Obj7D']); m.put(obj, 'obSubtype', 3)
		m.put(who, 'obX', 0x800, 2)
		act('Obj7D', obj)
		assert m.read('v_score', 4) == 10 and m.get(obj, 'obRoutine') == 2
		initial = m.get(obj, 'objoff_34', 2)
		for _ in range(12):
			act('Obj7D', obj)
			assert m.get(obj, 'objoff_34', 2) == initial
			assert m.read('v_score', 4) == 10
		assert m.read('HiddenBonus_ArtState') == 1
		m.cpu.mem_write(queue, bytes(size))
		act('Obj7D', obj)
		assert m.get(obj, 'objoff_34', 2) == initial-1
		assert m.get(obj, 'obRoutine') == 4
		assert m.read('HiddenBonus_ArtState') == 255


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
		m.start();m.floor=m.wall=1
		m.write('Camera_X_pos',0x780,2);m.write('Camera_Y_pos',0x200,2)
		m.write('Camera_X_pos_coarse_back',0x700,2);m.write('Camera_Max_X_pos',0x780,2)
		m.write('v_scorelife',5000,4);m.write('f_timecount',1)
		obj=next(iter(m.pool()))
		for f,v,n in [('code',m.s['Signpost'],4),('obX',0x800,2),('obY',0x300,2),('obSubtype',subtype,2)]:m.put(obj,f,v,n)
		for who in ('v_player','v_player2'):
			for f,v,n in [('code',m.s['Obj01'],4),('obX',px,2),('obY',0x300,2),('obRoutine',2,1),('obAnim',2,1),('obVelY',0xFF00,2)]:m.put(who,f,v,n)
		return obj
	check_bonus_loading(m, setup, act)
	checks.append('hidden bonuses: all 64 act selectors, PLC pressure/cancellation/retry and either collector with full visible lifetime')
	for word in (0,0xFFFC):
		obj=setup(word);act('Signpost_Init',obj)
		assert m.get(obj,'obRoutine')==2 and m.get(obj,'obY',2)==0x300 and m.read('f_timecount')
		m.put('v_player','obX',0x801,2);act('Signpost_Main',obj)
		assert m.get(obj,'obRoutine')==4 and not m.read('f_timecount')
		assert m.get(obj,'obSubtype')==word
	checks.append('placed entry remains stationary and preserves the complete subtype word')
	obj=setup();act('Signpost_Init',obj);m.put('v_player','obX',0x801,2)
	act('Signpost_Main',obj);m.write('v_rings',37,2);act('Signpost_Spin',obj)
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
	# Range boundaries, valid animation/upward speed, live and unhurt only.
	for who in ('v_player','v_player2'):
		for dx,dy,anim,vy,routine,live,hit in (
			(-32,-24,2,0xFF00,2,1,True),(31,23,2,0xFFFF,2,1,True),
			(-33,0,2,0xFF00,2,1,False),(32,0,2,0xFF00,2,1,False),
			(0,-25,2,0xFF00,2,1,False),(0,24,2,0xFF00,2,1,False),
			(0,0,2,0,2,1,False),(0,0,2,1,2,1,False),
			(0,0,0,0xFF00,2,1,False),(0,0,2,0xFF00,4,1,False),
			(0,0,2,0xFF00,2,0,False),(0,0,2,0xFF00,2,1,True)):
			obj=setup();other='v_player2' if who=='v_player' else 'v_player'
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
	obj=setup();act('Signpost_CheckPlayerHit',obj)
	assert m.read('v_score',4)==20
	assert {m.get(a,'points_parent',2) for a in m.pool() if m.get(a,'code')==m.s['Points']}=={m.s['v_player']&65535,m.s['v_player2']&65535}
	checks.append('simultaneous player hits both score, preserving the second actor across allocations')
	obj=setup()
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
		act('Signpost_Fall',obj)
		assert m.get(obj,'obRoutine')==(12 if land else 10)
		assert m.get(obj,'obVelY',2)==(vy+12)&65535
		if land:assert m.get(obj,'obY',2)==y+floor and m.get(obj,'objoff_34',2)==64
	for mode in (0,1,2):
		obj=setup();m.write('Player_mode',mode,2);m.put(obj,'objoff_34',64,2);m.put(obj,'obRoutine',12)
		for _ in range(64):act('Signpost_Landed',obj)
		assert m.get(obj,'obRoutine')==12
		act('Signpost_Landed',obj)
		assert m.get(obj,'obRoutine')==14 and m.get(obj,'obAnim')==(4 if mode==2 else 3)
		assert not m.read('f_lockctrl'), 'Controls locked before results began'
	checks.append('gravity $C, ascending/high-screen floor rejection, 65-update landing spin and character portraits')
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
	args.output.parent.mkdir(parents=True,exist_ok=True)
	args.output.write_text(json.dumps({'passed':True,'checks':checks},indent=2)+'\n')
	print(f'{len(checks)} signpost groups passed')

if __name__=='__main__':main()
