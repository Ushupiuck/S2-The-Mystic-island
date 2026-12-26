#!/usr/bin/env python3
"""Execute shield rewards, S3&K abilities, bank DMA and magnetic ring lifetimes.

Native mode exercises assembled game code with sound/DMA hardware stubbed.
Core mode uses real monitor rewards, controls, rendering and VBlank DMA in GHZ4.
Fixtures position players/objects; this does not claim a complete playthrough.
"""
from argparse import ArgumentParser
from pathlib import Path
import json
import struct

ROOT = Path(__file__).resolve().parents[1]
KINDS = ((1, 'Shield', 'Monitor_Shield', 0, 1),
	(0x11, 'Fire Shield', 'Monitor_FireShield', 1, 0x10),
	(0x21, 'Lightning Shield', 'Monitor_LightningShield', 2, 0x30),
	(0x41, 'Bubble Shield', 'Monitor_BubbleShield', 3, 0x50))


def native(a):
	from native_test_core import (Native, UC_M68K_REG_A0, UC_M68K_REG_A1,
		UC_M68K_REG_A2, UC_M68K_REG_A4, UC_M68K_REG_A5, UC_M68K_REG_A6,
		UC_M68K_REG_D0, UC_M68K_REG_D2, UC_M68K_REG_D3,
		UC_M68K_REG_D5, UC_M68K_REG_D6, UC_M68K_REG_D7)
	m=Native(a.rom,a.listing);s=m.s;rom=a.rom.read_bytes()
	root=s['v_lvlobjspace'];d7=0x13572468
	def reset():
		m.start();m.uploads.clear()
		m.write('VDP_Command_Buffer_Slot',s['VDP_Command_Buffer']&65535,2)
		m.put('v_player2','character_id',1)
		for who in ('v_player','v_player2'):
			m.put(who,'obX',600,2);m.put(who,'obY',400,2)
			m.put(who,'jumping',1);m.put(who,'obStatus',6)
			m.put(who,'obAnim',s['AniIDSonAni_Roll'])
	def effect(who,status,anim=0):
		m.put(who,'obStatusSecondary',status)
		m.act('Shield_CreateEffect',regs={UC_M68K_REG_A2:s[who]&0xFFFFFFFF})
		slot='v_shieldobj' if who=='v_player' else 'v_shieldobj2'
		m.put(slot,'obAnim',anim)
		return slot
	def tick(slot):
		m.write('v_spritequeue',0,s['v_spritequeue_end']-s['v_spritequeue'])
		m.act(m.get(slot,'code'),slot,{UC_M68K_REG_D7:d7})
		assert m.cpu.reg_read(UC_M68K_REG_D7)==d7
	pickups=0
	for collector,partner in (('v_player','v_player2'),('v_player2','v_player')):
		for old in (0,1,0x11,0x21,0x41):
			for other in (0,1,0x11,0x21,0x41):
				for value,_,label,_,_ in KINDS:
					reset();m.put(collector,'obStatusSecondary',old|6);m.put(partner,'obStatusSecondary',other|6)
					m.act(label,root,{UC_M68K_REG_A1:s[collector]&0xFFFFFFFF,UC_M68K_REG_D7:d7})
					assert m.get(collector,'obStatusSecondary')==value|6,(collector,label)
					assert m.get(partner,'obStatusSecondary')==(other or value)|6,(partner,label,old,other)
					assert m.cpu.reg_read(UC_M68K_REG_D7)==d7
					pickups+=1
	# The normal/two elemental pickups must be independent of an absent actor.
	for value,_,label,_,_ in KINDS:
		reset();m.put('v_player2','code',0)
		m.act(label,root,{UC_M68K_REG_A1:s['v_player']&0xFFFFFFFF})
		assert m.get('v_player','obStatusSecondary')==value
		assert m.get('v_player2','code')==0
	# Type/frame identity, both banks and all imported animation frames.
	frames=0
	for who in ('v_player','v_player2'):
		for value,name,_,kind,bias in KINDS:
			reset();slot=effect(who,value);tick(slot)
			assert m.get(slot,'shield_kind')==kind
			for f in range(130):
				tick(slot)
				assert m.get(slot,'code')==s['Shield_Update']
				frame=m.get(slot,'obFrame');tag=m.get(slot,'effect_loaded_frame')
				assert tag==bias+frame,(name,frame,tag)
				m.uploads.clear();frames+=1
	# Identical frame numbers from different kinds must cause an upload.
	reset();slot=effect('v_player',0x11);tick(slot);old=m.get(slot,'effect_loaded_frame')
	m.uploads.clear();slot=effect('v_player',0x41);tick(slot)
	assert old!=m.get(slot,'effect_loaded_frame') and m.uploads
	# Atomic refusal must retain both metadata and visible frame until retry.
	reset();slot=effect('v_player',0x21);m.put(slot,'effect_loaded_frame',0x80)
	m.write('VDP_Command_Buffer_Slot',s['VDP_Command_Buffer_Slot']&65535,2);tick(slot)
	assert m.get(slot,'effect_loaded_frame')==0x80 and not m.uploads
	m.write('VDP_Command_Buffer_Slot',s['VDP_Command_Buffer']&65535,2);tick(slot)
	assert m.get(slot,'effect_loaded_frame')==0x30 and len(m.uploads)==4
	# Borrowing the primary bank for partner stars sends every Sonic kind to aux.
	for value,_,_,_,_ in KINDS:
		reset();slot=effect('v_player',value);m.put('v_player2','obStatusSecondary',2);tick(slot)
		assert m.get(slot,'obGfx',2)&2047==s['ArtTile_Shield_2']
		m.put('v_player2','obStatusSecondary',0);tick(slot)
		assert m.get(slot,'obGfx',2)&2047==s['ArtTile_Shield']
	# Damage clears a shield kind, including all elemental bits.
	for value,_,_,_,_ in KINDS:
		reset();m.put('v_player','obStatusSecondary',value)
		m.act('HurtSonic','v_player',{UC_M68K_REG_A2:root})
		assert not m.get('v_player','obStatusSecondary')&s['PlayerShield_AllMask']
	# A selected stage source survives changing game mode for the exit fade.
	for value,_,_,_,_ in KINDS:
		reset();m.write('v_gamemode',s['BonusStage'],2);slot=effect('v_player',value);tick(slot)
		source=m.get(slot,'shield_art',4);assert source>=s['Art_S1SS_Shields']
		m.write('v_gamemode',s['Level'],2);tick(slot)
		assert m.get(slot,'shield_art',4)==source
	# Returning copies only live shield bits; suspended timed powers survive.
	reset();m.write('Starpost_BonusActive',1);m.write('Starpost_BonusPlayers',0x47)
	m.put('v_player','obStatusSecondary',0x21);m.act('S1SS_SaveShield')
	assert m.read('Starpost_BonusPlayers')==0x27
	# Native A/B/C ability presses: blue has no provisional homing action.
	abilities=[]
	for status,vx,vy in ((0,None,None),(1,0,0),(0x11,0x800,0),(0x21,0,0xFA80),(0x41,0,0x800)):
		for facing in (0,1):
			reset();m.put('v_player','obStatusSecondary',status);m.put('v_player','obStatus',6|facing)
			m.write('v_jpadpresslogical',s['btnABC'])
			m.act('Player_JumpAbility','v_player')
			if status==1:
				assert not m.get('v_player','double_jump_flag');continue
			assert m.get('v_player','double_jump_flag')==1
			if vx is not None:
				assert m.get('v_player','obVelX',2)==((-vx if facing else vx)&65535)
				assert m.get('v_player','obVelY',2)==vy
			abilities.append((status,facing))
			before=(m.get('v_player','obVelX',2),m.get('v_player','obVelY',2))
			m.act('Player_JumpAbility','v_player')
			assert before==(m.get('v_player','obVelX',2),m.get('v_player','obVelY',2))
	# An early edge must neither fire nor queue a dash. Test both release limits.
	for wet,limit in ((0,0x400),(0x40,0x200)):
		reset();m.put('v_player','obStatus',6|wet);effect('v_player',0x11)
		for vy,press,used in ((-limit-1,16,0),(-limit,0,0),(-limit,16,1)):
			m.put('v_player','obVelY',vy,2);m.write('v_jpadpresslogical',press)
			m.act('Player_JumpAbility','v_player')
			assert m.get('v_player','double_jump_flag')==used
			assert m.get('v_shieldobj','obAnim')==used
			assert m.get('v_player','obVelY',2)==(0 if used else vy&65535)
			assert m.read('Horiz_scroll_delay_val')==32*used
	# Track the real camera through a history wrap. Sonic moves on the press.
	camera={UC_M68K_REG_A1:s['Camera_X_pos'],UC_M68K_REG_A4:s['Camera_X_pos_diff'],
		UC_M68K_REG_A5:s['Horiz_scroll_delay_val'],UC_M68K_REG_A6:s['Sonic_Pos_Record_Buf']}
	for facing,step in ((0,8),(1,-8)):
		reset();m.put('v_player','obStatus',6|facing);effect('v_player',0x11)
		m.write('MCD_TerrainReady',0);m.write('Camera_Max_X_pos',0x4000,2)
		m.write('Camera_Max_Y_pos',0x1000,2)
		start=600-(144 if facing else 160)
		m.write('Camera_X_pos',start,2)
		m.write('Sonic_Pos_Record_Index',0xFC,2);m.act('Sonic_RecordPos','v_player')
		# Hold for 16 updates, then scroll at twice dash speed until caught up.
		for frame in range(1,34):
			m.write('v_jpadpresslogical',16 if frame in (1,8) else 0)
			m.act('Obj01_MdJump','v_player');m.act('Sonic_RecordPos','v_player')
			m.act('ScrollHoriz','v_player',camera)
			assert m.get('v_player','obX',2)==600+frame*step
			assert m.read('Horiz_scroll_delay_val')==max(32-frame,0)
			tracked=max(0,2*(frame-16)) if frame<=32 else frame
			assert m.read('Camera_X_pos',2)==start+step*tracked
	# Insta attack has a finite window and never clears an existing invincibility.
	reset();m.write('v_jpadpresslogical',s['btnABC']);m.act('Player_JumpAbility','v_player')
	insta_frames=[]
	while m.get('v_shieldobj','code'):
		tick('v_shieldobj');insta_frames.append(m.get('v_shieldobj','obFrame'))
		assert len(insta_frames)<32
	assert set(range(8))<=set(insta_frames),insta_frames
	assert m.get('v_player','double_jump_flag')==2
	# Bubble rebound is terrain-directed and works through shared platform landing.
	for underwater,power in ((False,0x780),(True,0x400)):
		reset();effect('v_player',0x41);m.put('v_player','double_jump_flag',1)
		m.put('v_player','obStatus',6|(64 if underwater else 0));m.put('v_player','obHeight',14)
		m.act('Player_ResetOnFloor','v_player')
		assert m.get('v_player','obVelY',2)==(-power)&65535
		assert m.get('v_player','obStatus')&2 and not m.get('v_player','double_jump_flag')
		assert m.get('v_player','obHeight')==14
	# The direct reset must skip even an otherwise eligible bubble rebound.
	reset();effect('v_player',0x41);m.put('v_player','double_jump_flag',1)
	m.act('Player_ResetOnFloor2','v_player')
	assert not m.get('v_player','obStatus')&2 and not m.get('v_player','double_jump_flag')
	assert not m.get('v_player','obVelY',2)
	reset();effect('v_player',0x41);m.put('v_player','double_jump_flag',1)
	m.act('RideObject_SetRide',root,{UC_M68K_REG_A1:s['v_player']&0xFFFFFFFF,UC_M68K_REG_D6:3})
	assert m.get('v_player','obStatus')&2 and not m.get('v_player','obStatus')&8
	# Fire/lightning vanish in actual underwater status; bubble suspends both airs.
	for who in ('v_player','v_player2'):
		for status in (0x11,0x21,0x41):
			reset();slot=effect(who,status);m.put(who,'obStatus',0x46);tick(slot)
			assert bool(m.get(who,'obStatusSecondary')&1)==(status==0x41)
	# Ring magnet claims are per actor and survive neither unload nor suspension.
	magnets=0
	for who in ('v_player','v_player2'):
		reset();m.put(who,'obStatusSecondary',0x21)
		entry=(s['Ring_Positions']+6)&0xFFFFFF
		m.cpu.mem_write(entry,struct.pack('>HHH',0,650,400))
		for suffix in ('','_P2'):
			m.write('Ring_start_addr'+suffix,entry&65535,2);m.write('Ring_end_addr'+suffix,(entry+6)&65535,2)
		m.act('Touch_Rings',who)
		body=next(obj for obj in range(s['v_lvlobjspace'],s['v_lvlobjend'],s['object_size']) if m.get(obj,'code')==s['AttractedRing'])
		assert m.get(body,'obParent',2)==s[who]&65535 and int.from_bytes(m.cpu.mem_read(entry,2),'big')==s['RingStatus_Attracted']
		m.act('AttractedRing',body)
		assert m.get(body,'obVelX',2)>0
		m.act('Object_SuspendPlacements')
		assert m.cpu.mem_read(entry,2)==b'\0\0'
		magnets+=1
	# Every imported source run fits its art, and every mapping fits its bank.
	from check_sprite_assets import frames as mappings
	asset_frames=0
	for name,label in (('Insta-Shield','InstaShield'),('Fire Shield','FireShield'),
		('Lightning Shield','LightningShield'),('Bubble Shield','BubbleShield')):
		rows=mappings((ROOT/('mappings/sprite/'+name+'.bin')).read_bytes())
		raw=(ROOT/('art/uncompressed/'+name+'.unc')).read_bytes()
		table=s['DPLC_'+label]
		for f,row in enumerate(rows):
			cue=table+int.from_bytes(rom[table+f*2:table+f*2+2],'big')
			count=int.from_bytes(rom[cue:cue+2],'big');tiles=0
			for j in range(count):
				run=int.from_bytes(rom[cue+2+j*2:cue+4+j*2],'big');n=(run>>12)+1
				assert ((run&4095)+n)*32<=len(raw),(name,f,run)
				tiles+=n
			assert tiles<=32,(name,f,tiles)
			for y,z,t,x in row:
				end=(t&2047)+((z>>2)+1)*((z&3)+1)
				assert end<=32,(name,f,end)
			asset_frames+=1
	# The same attack window protects direct hurt calls and reaches farther
	# than the normal body without introducing an enemy bounce.
	reset();m.put('v_player','double_jump_flag',1)
	m.act('Touch_Hurt','v_player',{UC_M68K_REG_A1:root&0xFFFFFFFF})
	assert m.get('v_player','obRoutine')==2
	m.put(root,'code',s['MS_Return']);m.put(root,'obColType',7)
	m.put(root,'obX',628,2);m.put(root,'obY',400,2)
	m.write('Collision_response_list',2,2)
	m.cpu.mem_write((s['Collision_response_list']+2)&0xFFFFFF,(root&65535).to_bytes(2,'big'))
	m.put('v_player','obVelY',0x100,2);m.act('TouchResponse','v_player')
	assert m.get(root,'code')==s['Explosion'] and m.get('v_player','obVelY',2)==0x100
	# Real shared projectile filtering accepts only explicitly deflectable shots.
	for dense in (False,True):
		reset();m.put('v_player','obStatusSecondary',0x41)
		m.put(root,'code',s['MS_Return']);m.put(root,'obColType',0x87)
		m.put(root,'shield_reaction',8);m.put(root,'obX',628,2);m.put(root,'obY',400,2)
		m.write('Collision_response_list',65535 if dense else 2,2)
		m.cpu.mem_write((s['Collision_response_list']+2)&0xFFFFFF,(root&65535).to_bytes(2,'big'))
		m.act('Shield_TouchProjectiles','v_player')
		assert not m.get(root,'obColType') and m.get(root,'obVelX',2)>0
	# Dense deflection must never treat packed child coordinates as hitboxes.
	reset();m.put('v_player','obStatusSecondary',0x11)
	m.put(root,'code',s['MS_Return']);m.put(root,'obRender',0x40)
	m.put(root,'obColType',0x87);m.put(root,'shield_reaction',8)
	m.put(root,'obX',600,2);m.put(root,'obY',400,2);m.write('Collision_response_list',65535,2)
	before=bytes(m.cpu.mem_read(root&0xFFFFFF,s['object_size']))
	m.act('Shield_TouchProjectiles','v_player')
	assert bytes(m.cpu.mem_read(root&0xFFFFFF,s['object_size']))==before
	# An elemental immunity is actor-local; untyped damage remains legacy.
	for who in ('v_player','v_player2'):
		reset();m.put(who,'obStatusSecondary',0x11);m.put(root,'shield_reaction',16)
		m.act('Touch_Hurt',who,{UC_M68K_REG_A1:root&0xFFFFFFFF})
		assert m.get(who,'obRoutine')==2 and m.get(who,'obStatusSecondary')==0x11
	# Checked contact entry, independent of the projectile-area scan.
	for who in ('v_player','v_player2'):
		for status,reaction,expected in (
				(1,8,'deflect'),(0x11,8,'deflect'),(0x21,0x18,'deflect'),
				(0x11,0x18,'immune'),(0x41,0x40,'immune'),
				(0x11,0x20,'hurt'),(0,8,'hurt'),(2,8,'immune')):
			reset();m.write('v_rings',20,2)
			m.put(who,'obStatusSecondary',status)
			m.put(root,'code',s['MS_Return']);m.put(root,'obColType',0x87)
			m.put(root,'shield_reaction',reaction)
			m.put(root,'obX',610,2);m.put(root,'obY',400,2)
			m.act('Touch_ChkHurt',who,{UC_M68K_REG_A1:root&0xFFFFFFFF})
			assert m.get(who,'obRoutine')==(4 if expected=='hurt' else 2)
			assert m.get(who,'obStatusSecondary')==(0 if expected=='hurt' else status)
			assert m.get(root,'obColType')==(0 if expected=='deflect' else 0x87)
			if expected=='deflect':assert m.get(root,'obVelX',2)==0x800
	# Shared gate: check the ability fast path, including stale element bits,
	# non-Sonic aerial states and the exact unsigned flash-timer boundary.
	for char,state,status,reaction,flash,expected in (
			(0,0,0,8,0,'hurt'),(0,1,0,0,0,'immune'),
			(0,1,0,8,0,'deflect'),(0,1,0x10,0,0,'hurt'),
			(1,1,0,8,0,'hurt'),(2,1,0,8,0,'deflect'),
			(2,2,0,8,0,'hurt'),(2,1,0,0,0,'hurt'),
			(0,0,0,0,1,'immune'),(0,0,0,0,255,'immune'),
			(2,1,0,8,255,'deflect')):
		reset();m.write('v_rings',20,2)
		m.put('v_player','character_id',char)
		m.put('v_player','double_jump_flag',state)
		m.put('v_player','obStatusSecondary',status)
		m.put('v_player','flashtime',flash)
		m.put(root,'code',s['MS_Return']);m.put(root,'obColType',0x87)
		m.put(root,'shield_reaction',reaction)
		m.put(root,'obX',610,2);m.put(root,'obY',400,2)
		m.act('Touch_ChkHurt','v_player',{UC_M68K_REG_A1:root&0xFFFFFFFF})
		assert m.get('v_player','obRoutine')==(4 if expected=='hurt' else 2)
		assert m.get(root,'obColType')==(0 if expected=='deflect' else 0x87)
	# Signed deflection in all four quadrants and both axis directions.
	for x,y in ((610,400),(590,400),(600,410),(600,390),
			(610,410),(590,410),(590,390),(610,390)):
		reset()
		m.put(root,'code',s['MS_Return']);m.put(root,'obColType',0x87)
		m.put(root,'obX',x,2);m.put(root,'obY',y,2)
		m.act('Shield_DeflectProjectile','v_player',{UC_M68K_REG_A1:root&0xFFFFFFFF})
		vx=m.get(root,'obVelX',2);vy=m.get(root,'obVelY',2)
		vx=vx-65536 if vx&32768 else vx
		vy=vy-65536 if vy&32768 else vy
		assert (vx>0)-(vx<0)==(x>600)-(x<600)
		assert (vy>0)-(vy<0)==(y>400)-(y<400)
		assert abs(vx)<=0x800 and abs(vy)<=0x800
	# Eggman monitor damage uses an embedded sprite header, not an SST.
	# A neighboring object's data must not turn the reward into a projectile
	# or grant elemental immunity. The icon itself must remain untouched.
	reset();m.write('v_rings',20,2)
	m.put('v_player','obStatusSecondary',0x11)
	m.put(root,'code',s['Monitor_Broken'])
	alias=root+s['Monitor_Icon']+s['shield_reaction']
	assert alias>=root+s['object_size']
	m.cpu.mem_write(alias&0xFFFFFF,b'\x18')
	before=bytes(m.cpu.mem_read(root&0xFFFFFF,s['object_size']))
	m.act('Monitor_Eggman',root,{UC_M68K_REG_A1:s['v_player']&0xFFFFFFFF})
	assert m.get('v_player','obRoutine')==4 and not m.get('v_player','obStatusSecondary')
	assert bytes(m.cpu.mem_read(root&0xFFFFFF,s['object_size']))==before
	assert bytes(m.cpu.mem_read(alias&0xFFFFFF,1))==b'\x18'
	# Insta-Shield protects against solid spikes without rewinding the actor,
	# and can deflect an opted-in projectile on direct contact.
	reset();m.put('v_player','character_id',0);m.put('v_player','double_jump_flag',1)
	m.put(root,'code',s['Spikes']);m.put('v_player','obVelY',0x200,2)
	y=m.get('v_player','obY',4)
	m.act('Spike_HurtCharacter',root,{UC_M68K_REG_A1:s['v_player']&0xFFFFFFFF})
	assert m.get('v_player','obRoutine')==2 and m.get('v_player','obY',4)==y
	m.put(root,'code',s['MS_Return']);m.put(root,'obColType',0x87)
	m.put(root,'shield_reaction',8);m.put(root,'obX',610,2);m.put(root,'obY',400,2)
	m.act('Touch_ChkHurt','v_player',{UC_M68K_REG_A1:root&0xFFFFFFFF})
	assert m.get('v_player','obRoutine')==2 and not m.get(root,'obColType')
	# No visual SST available: a primary hit still loses the shared rings.
	for who in ('v_player','v_player2'):
		reset();m.write('v_rings',20,2)
		for slot in range(s['v_lvlobjspace'],s['v_lvlobjend'],s['object_size']):
			m.put(slot,'code',s['MS_Return'])
		m.act('Touch_ChkHurt',who,{UC_M68K_REG_A1:root&0xFFFFFFFF})
		assert m.get(who,'obRoutine')==4
		assert m.read('v_rings',2)==(0 if who=='v_player' else 20)
	# The existing electrical hazard opts into thunder immunity as well.
	for who in ('v_player','v_player2'):
		for status in (1,0x11,0x21,0x41):
			reset();m.put(root,'code',s['SMZ_Electro']);m.put(root,'obX',600,2);m.put(root,'obY',400,2)
			m.put(root,'obSubtype',1,2);m.act('SMZ_Electro',root)
			assert m.get(root,'shield_reaction')==32
			m.put(who,'obStatusSecondary',status);m.write('v_rings',20,2)
			m.act('Touch_Hurt',who,{UC_M68K_REG_A1:root&0xFFFFFFFF})
			assert m.get(who,'obRoutine')==(2 if status==0x21 else 4)
	# Water flash restores the complete palette, even when a pickup replaces it.
	palette=bytes((i*7)&255 for i in range(128))
	for replace in (False,True):
		reset();m.cpu.mem_write(s['v_palette_water']&0xFFFFFF,palette)
		slot=effect('v_player',0x21);m.put('v_player','obStatus',0x46);tick(slot)
		assert m.get(slot,'code')==s['Shield_WaterFlash']
		if replace:effect('v_player',0x41)
		else:
			for _ in range(4):tick(slot)
		assert bytes(m.cpu.mem_read(s['v_palette_water']&0xFFFFFF,128))==palette
	# Bubble shield suspends each actual countdown object indefinitely.
	for who,mouth in (('v_player','v_sonicbubbles'),('v_player2','v_tailsbubbles')):
		reset();m.put(who,'obStatusSecondary',0x41);m.put(who,'obStatus',0x46)
		m.put(mouth,'obParent',s[who]&65535,2)
		m.write('v_air',5,2);m.put('v_player2','air_left',5)
		for _ in range(120):m.act('MouthBubbles_Countdown',mouth)
		assert m.read('v_air',2)==5 and m.get('v_player2','air_left')==5
	# Pool exhaustion falls back to one ordinary ring award instead of loss.
	reset();m.put('v_player','obStatusSecondary',0x21)
	for obj in range(s['v_lvlobjspace'],s['v_lvlobjend'],s['object_size']):m.put(obj,'code',s['MS_Return'])
	entry=(s['Ring_Positions']+6)&0xFFFFFF;m.cpu.mem_write(entry,struct.pack('>HHH',0,650,400))
	m.write('Ring_start_addr',entry&65535,2);m.write('Ring_end_addr',(entry+6)&65535,2)
	m.act('Touch_Rings','v_player');assert m.read('v_rings',2)==1
	# Era-save can skip an unawarded magnetic reservation in-place.
	reset();m.cpu.mem_write(entry,struct.pack('>HHHHHH',s['RingStatus_Attracted'],650,400,0,65535,0))
	m.act('TimeWarp_SaveRings')
	assert not int.from_bytes(m.cpu.mem_read(s['TimeWarp_RingFlags']&0xFFFFFF,1),'big')&1

	# Stage atlas is an offline conversion of the current editable level art.
	from sprite_palette import PLAYER_TO_S1_STAGE_TAILS,remap_pixels
	stage_raw=b''.join(remap_pixels((ROOT/('art/uncompressed/'+name+'.unc')).read_bytes(),PLAYER_TO_S1_STAGE_TAILS)
		for name in ('Shield','Fire Shield','Lightning Shield','Bubble Shield','Insta-Shield'))
	assert stage_raw==(ROOT/'art/uncompressed/Special stage Shields.unc').read_bytes()
	reset();m.write('v_gamemode',s['BonusStage'],2);m.put('v_player','obStatusSecondary',0x21)
	m.put('v_player','obX',60*24-20,2);m.put('v_player','obY',60*24-68,2)
	cell=(s['v_ssbuffer1']+60*128+62)&0xFFFFFF;m.cpu.mem_write(cell,bytes([s['S1SS_RingItem']]))
	m.act('S1SS_AttractRings','v_player',{UC_M68K_REG_D7:d7})
	assert m.cpu.reg_read(UC_M68K_REG_D7)==d7 and m.cpu.mem_read(cell,1)==b'\xff'
	body=next(obj for obj in range(s['v_lvlobjspace'],s['v_lvlobjend'],s['object_size']) if m.get(obj,'code')==s['S1SS_MagneticRing'])
	assert m.get(body,'S1SS_ring_cell',4)==cell
	# A claimed ring's original cell must behave exactly like empty space.
	# Exercise the real Fall path from within the reserved cell, including
	# both motion axes, all four gravity directions and the aerial action gate.
	for angle,vx,vy in ((0,0x100,0x100),(64,0x100,-0x100),
		(128,-0x100,-0x100),(192,-0x100,0x100)):
		states=[]
		for item in (0,s['S1SS_RingItem'],0xFF):
			m.cpu.mem_write(cell,bytes([item]))
			m.write('v_ssangle',angle<<8,2)
			m.put('v_player','obX',62*24-20,2);m.put('v_player','obY',60*24-68,2)
			m.put('v_player','obVelX',vx&65535,2);m.put('v_player','obVelY',vy&65535,2)
			m.put('v_player','obStatus',0x86);m.put('v_player','double_jump_flag',1)
			m.put('v_player','jumping',1);m.put('v_player','ost_ss_item',0)
			m.act('BonusPlayer_Fall','v_player',{UC_M68K_REG_D7:d7})
			states.append((m.get('v_player','obVelX',2),m.get('v_player','obVelY',2),
				m.get('v_player','obStatus'),m.get('v_player','double_jump_flag'),
				m.get('v_player','ost_ss_item')))
			assert states[-1][2:] == (0x86,1,0),(angle,item,states[-1])
		assert states[0]==states[1]==states[2],(angle,states)
	assert m.cpu.mem_read(cell,1)==b'\xff'
	m.put('v_player','obStatusSecondary',1);m.act('S1SS_MagneticRing',body)
	assert m.cpu.mem_read(cell,1)==bytes([s['S1SS_RingItem']]) and not m.get(body,'code')
	# Projection never overwrites the logical position or aliases a cell pointer.
	# Restore the projection origin after moving the player into the ring cell.
	m.put('v_player','obX',60*24-20,2);m.put('v_player','obY',60*24-68,2)
	def sine(a):
		return struct.unpack_from('>h', rom, s['Sine_Data']+2*(a&255))[0]
	projection=0
	for angle in range(256):
		m.write('v_ssangle',angle<<8,2)
		sn,cs=sine(angle),sine(angle+64)
		for x,y in ((48,-24),(-70,70),(0,0),(1536,1536),(-1536,-1536)):
			ring_x=((60*24-20+x)<<16)&0xFFFFFFFF
			m.put(root,'S1SS_ring_x',ring_x,4)
			m.put(root,'S1SS_ring_y',(60*24-68+y)<<16,4)
			m.act('S1SS_ProjectRing',root,{UC_M68K_REG_D7:d7})
			dx=(x*cs-y*sn)>>8
			dy=(x*sn+y*cs)>>8
			assert m.get(root,'obX',2)==(60*24-20+dx)&65535
			assert m.get(root,'obY',2)==(60*24-68+dy)&65535
			assert m.get(root,'S1SS_ring_x',4)==ring_x
			assert m.cpu.reg_read(UC_M68K_REG_D7)==d7
			projection+=1

	stage_actions=0;stage_bounces=0
	def signed(v):return v-65536 if v&32768 else v
	for angle in range(256):
		sn,cs=sine(angle),sine(angle+64)
		for character in (0,s['CharacterID_Tails'],s['CharacterID_Knuckles']):
			for status in (0,1,0x11,0x21,0x41):
				for facing in (0,1):
					reset();m.write('v_gamemode',s['BonusStage'],2);m.write('v_ssangle',angle<<8,2)
					m.put('v_player','code',s['BonusPlayer']);m.put('v_player','obStatusSecondary',status)
					m.put('v_player','character_id',character)
					m.put('v_player','obStatus',0x86|facing);m.put('v_player','jumping',1)
					m.put('v_player','obVelX',0x123,2);m.put('v_player','obVelY',0xFF80,2)
					m.write('v_jpadpresslogical',s['btnABC'])
					m.act('S1SS_ShieldMoves','v_player',{UC_M68K_REG_D7:d7})
					assert m.cpu.reg_read(UC_M68K_REG_D7)==d7
					assert not m.read('Horiz_scroll_delay_val',2)
					if status in (0,1):expected=(0x123,0xFF80)
					else:
						x,y=(((-0x800 if facing else 0x800),0) if status==0x11 else
							(((0x123*cs-(-128)*sn)>>8),-0x580) if status==0x21 else (0,0x800))
						expected=(((x*cs+y*sn)>>8)&65535,((y*cs-x*sn)>>8)&65535)
					assert (m.get('v_player','obVelX',2),m.get('v_player','obVelY',2))==expected,(angle,status,facing,expected)
					assert m.get('v_player','double_jump_flag')==(0 if status==1 or (character and not status) else 1)
					stage_actions+=1
			# A real collision plane on the dominant gravity axis; 1px clearance
			# starts outside the wall, then the bubble's down attack reaches it.
			reset();m.write('v_gamemode',s['BonusStage'],2);m.write('v_ssangle',angle<<8,2)
			m.put('v_player','code',s['BonusPlayer']);m.put('v_player','obStatusSecondary',0x41)
			m.put('v_player','character_id',character)
			m.put('v_player','double_jump_flag',1);m.put('v_player','jumping',1);m.put('v_player','obStatus',0x86)
			x,y=60*24-20,60*24-68
			if abs(sn)>abs(cs):
				axis='X';direction=1 if sn>0 else -1;wall=61 if direction>0 else 59;x-=direction
				for row in range(32,96):m.cpu.mem_write((s['v_ssbuffer1']+row*128+wall)&0xFFFFFF,b'\1')
			else:
				axis='Y';direction=1 if cs>0 else -1;wall=61 if direction>0 else 59;y-=direction
				for col in range(32,96):m.cpu.mem_write((s['v_ssbuffer1']+wall*128+col)&0xFFFFFF,b'\1')
			m.put('v_player','obX',x,2);m.put('v_player','obY',y,2)
			m.put('v_player','obVelX',(sn*0x800)>>8,2);m.put('v_player','obVelY',(cs*0x800)>>8,2)
			m.act('BonusPlayer_Fall','v_player',{UC_M68K_REG_D7:d7})
			actual=signed(m.get('v_player','obVel'+axis,2))
			assert actual==-direction*0x780,(angle,axis,direction,actual)
			assert not m.get('v_player','double_jump_flag') and m.get('v_player','obStatus')&2
			assert m.cpu.reg_read(UC_M68K_REG_D7)==d7
			stage_bounces+=1
	# Active Insta-Shield interacts through a bounded logical radius, not
	# through the solid collision probes. Each glass hit gets its own record.
	def stage_cell(row,col):
		return (s['v_ssbuffer1']+row*128+col)&0xFFFFFF
	def setup_insta():
		reset();m.write('v_gamemode',s['BonusStage'],2);m.write('v_ssrotate',0x40,2)
		# Normal path selectors at $3E/$3F alias the rotating-stage cooldowns.
		m.put('v_player','ost_ss_updown_time',0,2)
		m.put('v_player','code',s['BonusPlayer']);m.put('v_player','obRoutine',2)
		m.put('v_player','obX',60*24-20,2);m.put('v_player','obY',60*24-68,2)
		m.put('v_player','obStatus',0x86);m.put('v_player','double_jump_flag',1)
		m.put('v_player','ost_ss_item',0);m.put('v_player','ost_ss_item_address',0,4)
	def place_stage(items):
		for pos,item in items.items():m.cpu.mem_write(stage_cell(*pos),bytes([item]))
	def stage_updates():
		out=[]
		for off in range(0,s['v_ssitembuffer_end']-s['v_ssitembuffer'],8):
			raw=m.cpu.mem_read((s['v_ssitembuffer']+off)&0xFFFFFF,8)
			if raw[0]:out.append((raw[0],int.from_bytes(raw[4:8],'big')&0xFFFFFF))
		return out
	setup_insta()
	items={(59,59):0x2D,(59,60):0x2E,(59,61):0x30,(60,59):0x2B,
		(60,61):0x25,(61,59):0x29,(61,60):0x27,(61,61):0x41,(60,62):0x2D}
	place_stage(items)
	m.act('S1SS_InstaInteract','v_player',{UC_M68K_REG_D7:d7})
	assert m.cpu.reg_read(UC_M68K_REG_D7)==d7
	updates=stage_updates()
	assert len(updates)==5 and set(updates)=={(6,stage_cell(59,c)) for c in (59,60,61)}|{(4,stage_cell(60,59)),(2,stage_cell(60,61))}
	assert m.read('v_ssrotate',2)==0xFF80 and m.cpu.mem_read(stage_cell(61,59),1)==b'\x2a'
	assert m.get('v_player','obVelX',2)==0xF900 and m.get('v_player','obVelY',2)==0
	assert m.get('v_player','obRoutine')==2 and m.get('v_player','ost_ss_item')==0
	for pos in ((61,60),(61,61),(60,62)):assert m.cpu.mem_read(stage_cell(*pos),1)==bytes([items[pos]])
	m.act('SS_AniItems');m.act('S1SS_InstaInteract','v_player')
	assert stage_updates()==updates,'an active animation or cooldown must not queue the same hit again'
	# Direct contact is processed once even though its cell is still inside
	# the shield. Non-interactive items cannot be collected or activated.
	setup_insta()
	place_stage({(60,61):0x2D,(59,60):0x2E,(60,59):0x4A,(59,59):0x3A,
		(59,61):0x3B,(61,59):0x28,(61,60):0x2C,(61,61):0xFF})
	m.put('v_player','ost_ss_item',0x2D)
	m.put('v_player','ost_ss_item_address',s['v_ssbuffer1']+60*128+62,4)
	m.act('SSS_ChkItems2','v_player');m.act('S1SS_InstaInteract','v_player')
	assert len(stage_updates())==2 and set(stage_updates())=={(6,stage_cell(60,61)),(6,stage_cell(59,60))}
	assert m.get('v_player','ost_ss_item')==0x2D and m.get('v_player','obRoutine')==2
	assert not m.read('v_rings',2) and not m.get('v_player','ost_ss_ghost')
	# A real bumper takes precedence over nearby candidates.
	setup_insta();place_stage({(60,61):0x25,(60,59):0x25})
	m.put('v_player','ost_ss_item',0x25)
	m.put('v_player','ost_ss_item_address',s['v_ssbuffer1']+60*128+62,4)
	m.act('SSS_ChkItems2','v_player');m.act('S1SS_InstaInteract','v_player')
	assert stage_updates()==[(2,stage_cell(60,61))]
	assert m.get('v_player','obVelX',2)==0xF900
	# Both edges of each half-open attraction axis, on actual grid cells.
	ring = s['S1SS_RingItem']
	magnet_edges = 0
	for axis in ('obX', 'obY'):
		origin = 60*24-(20 if axis == 'obX' else 68)
		for delta in (-71, -70, 69, 70):
			setup_insta()
			m.put('v_player', 'obStatusSecondary', 0x21)
			m.put('v_player', axis, origin-delta, 2)
			place_stage({(60, 60): ring})
			m.act('S1SS_AttractRings', 'v_player')
			assert m.cpu.mem_read(stage_cell(60, 60), 1) == bytes([255 if -70 <= delta < 70 else ring])
			magnet_edges += 1
	# A nearly full pool must consume free slots in order, then leave the
	# rest of the layout available. Losing the shield releases only its claims.
	setup_insta()
	m.put('v_player','obStatusSecondary',0x21)
	slots = list(range(root, s['v_lvlobjend'], s['object_size']))
	first, second = slots[2], slots[-1]
	for slot in slots:
		if slot not in (first, second):
			m.put(slot,'code',s['MS_Return'])
	cells = ((59,59), (59,60), (60,59))
	place_stage({p: ring for p in cells})
	m.act('S1SS_AttractRings','v_player')
	for slot, pos in zip((first,second), cells):
		assert m.get(slot,'code') == s['S1SS_MagneticRing']
		assert m.get(slot,'S1SS_ring_cell',4) == stage_cell(*pos)
	assert m.cpu.mem_read(stage_cell(*cells[2]),1) == bytes([ring])
	place_stage({cells[1]: 0x28})
	m.put('v_player','obStatusSecondary',0)
	for slot in (first,second):
		m.act('S1SS_MagneticRing',slot)
		assert not m.get(slot,'code')
	assert m.cpu.mem_read(stage_cell(*cells[0]),1) == bytes([ring])
	assert m.cpu.mem_read(stage_cell(*cells[1]),1) == bytes([0x28])
	# Exercise the authored ghost, tag and blank sequence from Stage 1.
	setup_insta()
	m.act('BonusStage_Load', limit=250000)
	assert not m.read('v_sscontrol_count',2) and not m.read('v_ssghost_solid')
	ghost, solid_ghost = s['S1SS_GhostItem'], s['S1SS_SolidGhostItem']
	def ghost_maps():
		base = s['v_ssblocktypes']
		return tuple(m.cpu.mem_read(base+item*8,8) for item in (ghost,solid_ghost))
	def probe_ghost(row,col):
		x,y = (col*24-20)<<16,(row*24-68)<<16
		m.act('SSS_FindWall','v_player',{UC_M68K_REG_D3:x,UC_M68K_REG_D2:y})
		return m.cpu.reg_read(UC_M68K_REG_D5) == 0xFFFFFFFF
	ghost_cells = ((54,46),(67,51))
	# Native mode leaves the CD decoder stubbed. Copy these authored cells
	# into the live grid after its real mapping and state initialization.
	stage_one = (ROOT/'Bonus & Special Stages/1.unc').read_bytes()
	place_stage({(row,col): stage_one[(row-32)*64+col-32]
		for row,col in (*ghost_cells,(54,45),(60,60))})
	assert ghost_maps()[0] != ghost_maps()[1]
	assert all(not probe_ghost(*p) for p in ghost_cells)
	for row,col,tag in ((54,45,0),(54,46,1),(54,45,2),(60,60,0)):
		m.put('v_player','obX',col*24-20,2)
		m.put('v_player','obY',row*24-68,2)
		m.act('SSS_ChkItems','v_player')
		assert m.get('v_player','ost_ss_ghost') == tag, (row,col,tag,m.cpu.mem_read(stage_cell(row,col),1))
	assert m.read('v_ssghost_solid') and all(probe_ghost(*p) for p in ghost_cells)
	for _ in range(16):
		m.act('SS_AniWallsRings')
		assert ghost_maps()[0] == ghost_maps()[1]
	m.write('v_lastbonus',0)
	m.act('BonusStage_Load', limit=250000)
	place_stage({ghost_cells[0]: ghost})
	assert not m.read('v_ssghost_solid') and not probe_ghost(*ghost_cells[0])
	# Exact reciprocal across the entire word domain, not just stage coordinates.
	assert all(((n>>2)*0x2AAB)>>16 == n//24 for n in range(65536))
	cols=(ROOT/'Bonus & Special Stages/BS Precalculated Columns.bin').read_bytes()
	rows=(ROOT/'Bonus & Special Stages/BS Precalculated Rows.bin').read_bytes()
	assert len(rows)==2*len(cols)
	assert all(cols[n]==n//24 and int.from_bytes(rows[2*n:2*n+2],'big')==(n//24)*128
		for n in range(len(cols)))
	assert rom[s['BS_ColLUT']:s['BS_ColLUT_End']]==bytes(
		n//s['S1SS_CellSize'] for n in range(s['S1SS_LayoutStride']*s['S1SS_CellSize']))
	reset();m.write('v_gamemode',s['BonusStage'],2)
	stage_div_boundaries=0
	for cell_index in range(32,95):
		for delta in (-1,0,1,23,24):
			n=cell_index*24+delta
			row=col=n//24
			m.act('SSS_FindWall','v_player',{UC_M68K_REG_D2:((n-68)<<16)|0xFFFF,
				UC_M68K_REG_D3:((n-20)<<16)|0xFFFF,UC_M68K_REG_D7:d7})
			assert m.cpu.reg_read(UC_M68K_REG_D7)==d7
			assert m.cpu.reg_read(UC_M68K_REG_A1)&0xFFFFFF in range(stage_cell(row,col)-129,stage_cell(row,col)+131)
			assert m.cpu.reg_read(UC_M68K_REG_D7)==d7
			m.put('v_player','obX',n-32,2);m.put('v_player','obY',n-80,2)
			m.act('SSS_ChkItems','v_player')
			assert m.cpu.reg_read(UC_M68K_REG_A1)&0xFFFFFF==stage_cell(row,col)
			stage_div_boundaries+=1
	# Native renderer grid coordinates must match the old quotient/remainder
	# path at all 24 subcell offsets and multiple rotations.
	stage_render_offsets=0
	for angle in (0,37,64,128,192,255):
		for rem in range(24):
			reset();m.write('v_gamemode',s['BonusStage'],2);m.write('v_ssangle',angle<<8,2)
			x=24*40+rem;y=24*44+(23-rem)
			m.write('Camera_X_pos',x,2);m.write('Camera_Y_pos',y,2)
			m.write('v_spritecount',s['Sprite_Table_Max'])
			m.act('BS_ShowLayout')
			sn,cs=sine(angle),sine(angle+64)
			grid=m.cpu.mem_read(s['v_ssbuffer3']&0xFFFFFF,16*16*4)
			for row in range(16):
				for col in range(16):
					dx=24*col-180-x%24;dy=24*row-180-y%24
					assert struct.unpack_from('>hh',grid,(row*16+col)*4)==((dx*cs-dy*sn)>>8,(dx*sn+dy*cs)>>8),(angle,rem,row,col)
			stage_render_offsets+=1
	# A six-piece bumper followed by a ring tests row order and the sprite
	# limit, including running out of room halfway through a mapping.
	sat = s['Sprite_Table'] & 0xFFFFFF
	capacity = s['Sprite_Table_Max']
	ring = s['S1SS_RingItem']
	stage_sat_limits = 0
	for existing in (0, capacity - 7, capacity - 2, capacity):
		reset()
		m.act('BonusStage_Load', limit=250000)
		m.write('Camera_X_pos', 24 * 40, 2)
		m.write('Camera_Y_pos', 24 * 44, 2)
		for row in range(44, 60):
			m.cpu.mem_write(stage_cell(row, 40), bytes(16))
		place_stage({(49, 40): ring, (49, 43): 0xFF, (49, 44): 0x33, (49, 45): ring})
		# BS_ShowLayout appends to the initialized SAT and reuses its links.
		guard = bytearray([0xA5]) * ((capacity + 1) * 8)
		guard[3:capacity*8:8] = bytes(range(1, capacity))+bytes(1)
		if existing < capacity:
			guard[existing*8:existing*8+4] = bytes(4)
		m.cpu.mem_write(sat, bytes(guard))
		m.write('v_spritecount', existing)
		m.act('BS_ShowLayout')

		expected = bytearray(guard)
		count = existing
		for col, item in ((4, 0x33), (5, ring)):
			record = m.cpu.mem_read(s['v_ssblocktypes'] + item * 8, 8)
			mapping, frame, tile = struct.unpack('>IHH', record)
			mapping &= 0xFFFFFF	# the high byte holds the initial frame
			at = mapping + struct.unpack_from('>h', rom, mapping + 2 * frame)[0]
			for piece in range(rom[at]):
				if count == capacity:
					break
				dy, size, art, dx = struct.unpack_from('>bBHb', rom, at + 1 + piece * 5)
				x = ((col * 24 - 180 + 288 + dx) & 0x1FF) or 1
				y = 5 * 24 - 180 + 240 + dy
				struct.pack_into('>HBBHH', expected, count * 8, y, size, count + 1, (tile + art) & 0xFFFF, x)
				count += 1
		if count == capacity:
			expected[count * 8 - 5] = 0
		else:
			expected[count * 8:count * 8 + 4] = bytes(4)
		assert m.read('v_spritecount') == count
		assert m.cpu.mem_read(sat, len(expected)) == expected, existing
		stage_sat_limits += 1
	# Precise geometry: all offsets around a single solid tile, including
	# fractional boundary equality. Test the assembled routine, not a copy.
	reset();m.write('v_gamemode',s['BonusStage'],2)
	place_stage({(60,60):1})
	r=s['S1SS_BodyRadius'];stage_precise_probes=0
	for dx in range(-24,25):
		for dy in range(-24,25):
			for frac in (0,0x8000):
				x=((60*24-20+dx)<<16)|frac;y=((60*24-68+dy)<<16)|frac
				m.act('SSS_FindWall','v_player',{UC_M68K_REG_D3:x,UC_M68K_REG_D2:y,UC_M68K_REG_D7:d7})
				# Use the documented result register across Unicorn translation blocks.
				hit=m.cpu.reg_read(UC_M68K_REG_D5)==0xFFFFFFFF
				assert hit==(-((12+r)<<16)<(dx<<16)+frac<((12+r)<<16) and
					-((12+r)<<16)<(dy<<16)+frac<((12+r)<<16)),(dx,dy,frac,hit)
				assert m.cpu.reg_read(UC_M68K_REG_D7)==d7
				stage_precise_probes+=1
	# Single-cell corridors on both axes; traverse the real movement/fall
	# path at each gravity quadrant, with all three characters.
	stage_narrow_passages=0
	for character in (0,s['CharacterID_Tails'],s['CharacterID_Knuckles']):
		for horizontal in (False,True):
			for direction in (-1,1):
				setup_insta();m.put('v_player','character_id',character)
				m.put('v_player','double_jump_flag',0);m.put('v_player','jumping',0)
				angle=(64 if direction>0 else 192) if horizontal else (0 if direction>0 else 128)
				m.write('v_ssangle',angle<<8,2);m.write('v_ssrotate',0,2)
				for pos in range(54,67):
					for side in (59,61):
						place_stage({(side,pos) if horizontal else (pos,side):1})
				axis='obX' if horizontal else 'obY';velocity='obVelX' if horizontal else 'obVelY'
				m.put('v_player',velocity,(direction*0x400)&65535,2)
				start=m.get('v_player',axis,2)
				for tick in range(12):m.act('BonusPlayer_ChkDebug','v_player',{UC_M68K_REG_D7:d7})
				assert direction*(m.get('v_player',axis,2)-start)>=48,(character,horizontal,direction)
				stage_narrow_passages+=1
	# Adjacent plain wall and interactive cell in both traversal orders,
	# plus multiple bricks contacted in the same probe and across probes.
	stage_contact_orders=0
	for side in (-1,1):
		for item in (0x25,0x27,0x29,0x2A,0x2B,0x2D):
			setup_insta();m.write('v_ssrotate',0x80 if item==0x2A else 0x40,2)
			place_stage({(60,60):1,(60+side,60):item})
			x=(60*24-20)<<16;y=(60*24-68+side*12)<<16
			for _ in range(3):m.act('SSS_FindWall','v_player',{UC_M68K_REG_D3:x,UC_M68K_REG_D2:y})
			assert m.read('v_sscontact_count',2)==4
			m.act('S1SS_DispatchContacts','v_player')
			if item==0x27:assert m.get('v_player','obRoutine')==4
			elif item==0x29:assert m.read('v_ssrotate',2)==0x80
			elif item==0x2A:assert m.read('v_ssrotate',2)==0x40
			elif item==0x2B:assert m.read('v_ssrotate',2)==0xFFC0
			else:assert stage_updates()==[(2 if item==0x25 else 6,stage_cell(60+side,60))]
			stage_contact_orders+=1
	setup_insta()
	place_stage({(60,60):0x2D,(60,61):0x2E,(61,60):0x2F,(61,61):0x30})
	x=(60*24-20+12)<<16;y=(60*24-68+12)<<16
	for _ in range(3):m.act('SSS_FindWall','v_player',{UC_M68K_REG_D3:x,UC_M68K_REG_D2:y})
	assert m.read('v_sscontact_count',2)==16
	m.act('S1SS_DispatchContacts','v_player');m.act('S1SS_InstaInteract','v_player')
	assert set(stage_updates())=={(6,stage_cell(row,col)) for row in (60,61) for col in (60,61)}
	return dict(pickup_matrix=pickups,animation_ticks=frames,aerial_actions=abilities,
		fire_dash_rise_limits=True,fire_dash_camera_wrap=True,
		insta_frames=insta_frames,magnet_owners=magnets,atomic_queue=True,stage_aerial_vectors=stage_actions,stage_contact_rebounds=stage_bounces,stage_projection_angles=256,stage_projection_cases=projection,stage_magnet_edges=magnet_edges,stage_magnet_pool_order=True,stage_ghost_transition=True,stage_grid_reservation_and_release=True,stage_magnetic_cell_passable=True,stage_insta_block_interactions=True,stage_div24_words=65536,stage_div_boundaries=stage_div_boundaries,stage_render_offsets=stage_render_offsets,stage_sat_limits=stage_sat_limits,stage_precise_probes=stage_precise_probes,stage_narrow_passages=stage_narrow_passages,stage_contact_orders=stage_contact_orders,asset_frames=asset_frames,projectile_deflection=True,
		water_flash_restoration=True,bubble_breathing_both_actors=True,
		bank_migration=True,bubble_terrain_and_solid_rebound=True)



def game(a):
	from genesis_test_core import Genesis
	from check_object_course import boot_level
	from check_companion_followup import isolate,place,spawn
	g=Genesis(a.core,a.rom,a.listing,a.output.with_suffix(''),a.pal,system_directory=a.system_directory)
	s=g.s;rom=a.rom.read_bytes()
	try:
		boot_level(g,zone=0,act=3,player=0,vram_clear=1);isolate(g)
		g.placement_write(0,int.from_bytes(b'\x80'*g.placement_capacity(),'big'),g.placement_capacity())
		for actor,x in (('v_player',600),('v_player2',664)):
			place(g,actor,x,400);g.put(actor,'obControl',0x81)
		g.write('Camera_X_pos',440,2);g.write('Camera_X_pos_coarse_back',256,2);g.write('Camera_Y_pos',288,2)
		base=g.save()
		def run(frames=1):
			g.run(frames);assert not g.read('v_errortype')
		def reward(kind,actor):
			obj=spawn(g,'Monitor',g.get(actor,'obX',2),g.get(actor,'obY',2),kind)
			run();g.put(obj,'code',s['Monitor_Break']);g.put(obj,'obRoutine',4)
			g.put(obj,'obParent',s[actor]&65535,2);run(40)
		def vram(dest,n):return bytes(g.vram[(dest+i)^1] for i in range(n))
		def art(slot):
			descriptor=g.get(slot,'shield_data',4)
			table,source=struct.unpack_from('>II',rom,descriptor+8)
			frame=g.get(slot,'obFrame')
			if g.get(slot,'shield_kind')==0:frame+=1
			cue=table+int.from_bytes(rom[table+2*frame:table+2*frame+2],'big')
			count=int.from_bytes(rom[cue:cue+2],'big')
			data=bytearray()
			for index in range(count):
				word=int.from_bytes(rom[cue+2+2*index:cue+4+2*index],'big')
				start=source+(word&4095)*32;length=((word>>12)+1)*32
				if source&0xFF0000==0xFF0000:
					data.extend(g.read(start+i) for i in range(length))
				else:data.extend(rom[start:start+length])
			return bytes(data)
		mixed=[];sampled=0
		for first,second in ((4,3),(3,5),(5,4),(2,5),(5,2)):
			g.restore(base);reward(first,'v_player');reward(second,'v_player2')
			expected={2:1,3:0x41,4:0x11,5:0x21}
			assert g.get('v_player','obStatusSecondary')==expected[first]
			assert g.get('v_player2','obStatusSecondary')==expected[second]
			seen={slot:set() for slot in ('v_shieldobj','v_shieldobj2')}
			for frame in range(145):
				previous={slot:g.get(slot,'effect_loaded_frame') for slot in seen}
				run()
				for slot in seen:
					tag=g.get(slot,'effect_loaded_frame')
					if tag!=previous[slot]:continue
					data=art(slot)
					bank=(g.get(slot,'obGfx',2)&2047)*32
					assert vram(bank,len(data))==data,(first,second,slot,tag)
					if g.get(slot,'shield_kind')==2:
						assert vram(bank+27*32,5*32)==(ROOT/'art/uncompressed/Lightning Shield.unc').read_bytes()[-160:]
					seen[slot].add(g.get(slot,'obFrame'));sampled+=1
				run(0)
			assert all(len(v)>=3 for v in seen.values()),seen
			g.video.save(g.output/f'mixed-{first}-{second}.png')
			mixed.append(dict(sonic=first,tails=second,frames={k:sorted(v) for k,v in seen.items()}))
		# Real controller B requests each action; no calls into the player code.
		actions=[]
		for kind,status in ((None,0),(2,1),(3,0x41),(4,0x11),(5,0x21)):
			g.restore(base)
			if kind is not None:reward(kind,'v_player')
			place(g,'v_player',600,340);g.put('v_player','obControl',0)
			g.put('v_player','obStatus',6);g.put('v_player','obAnim',s['AniIDSonAni_Roll'])
			g.put('v_player','jumping',1);g.put('v_player','obHeight',14);g.put('v_player','obWidth',7)
			run(2);g.buttons={8};run(1);g.buttons=set();run(1)
			assert g.get('v_player','double_jump_flag')==(0 if status==1 else 1),(kind,g.get('v_player','double_jump_flag'))
			vx=g.get('v_player','obVelX',2);vy=g.get('v_player','obVelY',2)
			if status==0x11:assert vx==0x800 and vy<0x100,(vx,vy)
			if status==0x21:assert vy&0x8000,vy
			if status==0x41:assert vy>=0x800,vy
			g.video.save(g.output/f'ability-{kind}.png')
			actions.append(dict(kind=kind,velocity=[vx,vy]))
			if status==0:
				run(20);assert g.get('v_player','double_jump_flag')==2
			if status==0x21:
				run(10)
				assert any(g.get(obj,'code')==s['Shield_Spark'] for obj in range(s['v_lvlobjspace']&65535,s['v_lvlobjend']&65535,s['object_size']))
				g.write('Camera_Y_pos',max(0,g.get('v_player','obY',2)-100),2);run()
				g.video.save(g.output/'lightning-sparks.png')
		# Freeze the two former overflow poses long enough to inspect the actual
		# converted pixels in view. Only the fixture animation clock is held.
		poses=[]
		for kind,animation,target in ((4,1,11),(3,2,12)):
			g.restore(base);reward(kind,'v_player')
			g.put('v_shieldobj','obAnim',animation);g.put('v_shieldobj','obPrevAni',255)
			g.put('v_shieldobj','obTimeFrame',0)
			for _ in range(40):
				run()
				if g.get('v_shieldobj','obFrame')==target:break
			else:raise AssertionError(('Pose was not reached',kind,target))
			g.put('v_shieldobj','obTimeFrame',127)
			g.write('Camera_X_pos',440,2);g.write('Camera_Y_pos',288,2)
			g.write('Screen_redraw_flag',1);run(32)
			g.video.save(g.output/f'compact-pose-{kind}-{target}.png')
			data=art('v_shieldobj')
			assert len(data)<=32*32 and vram(s['ArtTile_Shield']*32,len(data))==data
			poses.append(dict(kind=kind,frame=target,tiles=len(data)//32))
		# Shared invincibility keeps different underlying shields. Expiring one
		# actor first sends the visible shield to auxiliary, then back to primary.
		g.restore(base);reward(4,'v_player');reward(3,'v_player2');reward(7,'v_player')
		assert g.get('v_player','obStatusSecondary')==0x13
		assert g.get('v_player2','obStatusSecondary')==0x43
		g.put('v_player','invtime',1,1);g.put('v_player2','invtime',13,1);run(12)
		assert g.get('v_player','obStatusSecondary')==0x11
		assert g.get('v_shieldobj','obGfx',2)&2047==s['ArtTile_Shield_2']
		assert g.get('v_shieldobj','effect_loaded_frame')==s['PlayerEffects_StarsLoaded']
		g.put('v_player2','invtime',1,1);run(12)
		assert g.get('v_player2','obStatusSecondary')==0x41
		assert g.get('v_shieldobj','obGfx',2)&2047==s['ArtTile_Shield']
		g.video.save(g.output/'mixed-after-invincibility.png')
		# Actual layout ring: attraction creates a body, then awards one ring once.
		g.restore(base);reward(5,'v_player');entry=(s['Ring_Positions']+6)&0xFFFFFF
		g.write(entry,0,2);g.write(entry+2,650,2);g.write(entry+4,400,2)
		g.write(entry+6,0,2);g.write(entry+8,65535,2);g.write(entry+10,0,2)
		for suffix in ('','_P2'):
			g.write('Ring_start_addr'+suffix,entry&65535,2);g.write('Ring_end_addr'+suffix,(entry+6)&65535,2)
		g.put('v_player','obControl',1)
		before=g.read('v_rings',2);run(2)
		assert g.read(entry,2)==s['RingStatus_Attracted']
		g.video.save(g.output/'magnetic-ring.png')
		for _ in range(90):
			run()
			if g.read('v_rings',2)>before:break
		assert g.read('v_rings',2)==before+1,(before,g.read('v_rings',2))
		return dict(region='PAL' if a.pal else 'NTSC',mixed_shields=mixed,stable_DMA_samples=sampled,
			real_button_abilities=actions,former_overflow_poses=poses,
			mixed_invincibility_bank_migration=True,magnetic_ring_collection=True)
	finally:g.close()

def main():
	p=ArgumentParser(description=__doc__)
	p.add_argument('--rom',type=Path,default=ROOT/'s2built.bin')
	p.add_argument('--listing',type=Path,default=ROOT/'md-main.lst')
	p.add_argument('--core',type=Path);p.add_argument('--system-directory',type=Path)
	p.add_argument('--pal',action='store_true');p.add_argument('--output',type=Path,required=True)
	a=p.parse_args();report=game(a) if a.core else native(a)
	a.output.parent.mkdir(parents=True,exist_ok=True)
	a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))


if __name__=='__main__':main()
