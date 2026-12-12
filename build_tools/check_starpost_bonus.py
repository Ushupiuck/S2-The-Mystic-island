#!/usr/bin/env python3
"""Check starpost DPLCs, S3&K orbit/touch timing and real S1-stage round trips.

Native and Genesis Plus GX modes run in separate processes. Fixture writes
arrange contacts and stage exit; the actual constructors/loaders/results run.
"""
from pathlib import Path
import argparse
import json
import struct

ROOT = Path(__file__).resolve().parents[1]


def native(a):
	from native_test_core import Native, UC_M68K_REG_D7
	from check_sprite_assets import frames
	from convert_s1_ss_background import moduled_art
	m = Native(a.rom, a.listing)
	s, rom = m.s, a.rom.read_bytes()
	pool = list(range(s['v_lvlobjspace'], s['v_lvlobjend'], s['object_size']))
	assert s['ArtTile_Monitor_End'] == s['ArtTile_Lamppost'] == 0x551
	assert s['ArtTile_CheckpointStars'] == 0x55D
	assert s['ArtTile_Shield_2'] == 0x561
	assert s['ArtTile_Shield_2_End'] == 0x581
	assert s['ArtTile_Shield_End']-s['ArtTile_Shield'] == 32
	raw = (ROOT/'art/uncompressed/Starpost Stars 1.unc').read_bytes()
	assert len(raw) == 192 and moduled_art(ROOT/'art/moduled kosinski/Starpost Stars 1.kospm') == raw
	rows = frames(rom, s['Map_CheckpointStars'], 4)
	assert rows == [[], [(-8, 5, 0, -8)], [(-4, 0, 0, -4)], [(-4, 0, 0, -4)]]
	cues = []
	for frame in range(4):
		p = s['DPLC_CheckpointStars']+struct.unpack_from('>H', rom, s['DPLC_CheckpointStars']+frame*2)[0]
		count = struct.unpack_from('>H', rom, p)[0]
		cues.append(list(struct.unpack_from('>'+str(count)+'H', rom, p+2)))
	assert cues == [[], [0x3000], [4], [5]]

	def reset(rings=20, full=False):
		m.start()
		m.write('v_rings', rings, 2)
		m.write('f_timecount', 1)
		m.write('StarpostStars_ArtFrame', 255)
		for who in ('v_player', 'v_player2'):
			m.put(who, 'obX', 900, 2)
			m.put(who, 'obY', 600, 2)
		for f, v, n in (('code', s['Obj79'], 4), ('obX', 240, 2), ('obY', 240, 2), ('obSubtype', 1, 2)):
			m.put(pool[0], f, v, n)
		if full:
			for q in pool[1:]: m.put(q, 'code', s['ObjNull'])
		m.act('Obj79', pool[0])
		return pool[0]

	def activate(r, actor='v_player'):
		m.put(actor, 'obX', 240, 2)
		m.put(actor, 'obY', 224, 2)
		m.act('Checkpoint_Main', r)
		m.put(actor, 'obX', 900, 2)
		m.put(actor, 'obY', 600, 2)
		return [q for q in pool if m.get(q, 'code') == s['Checkpoint_Stars']]

	thresholds = 0
	for rings in (0, 19, 20, 35, 50, 999):
		for actor in ('v_player', 'v_player2'):
			for full in (False, True):
				r = reset(rings, full)
				groups = activate(r, actor)
				assert len(groups) == int(rings >= 20 and not full), (rings, actor, full)
				assert m.read('v_lastlamp') == 1
				thresholds += 1
	# The last free slot goes to the stars. The seated orb still flashes.
	r = reset(full=True)
	m.put(pool[1], 'code', 0)
	group, = activate(r)
	assert m.get(r, 'code') == s['Pole_Active'] and m.get(r, 'obFrame') == 1
	m.put(group, 'StarpostStars_age', 3, 2)
	m.act('Checkpoint_Stars', group)
	assert m.get(r, 'obFrame') == 2

	# The same portal phase colors the orbiting ball. Keep the configured yellow
	# first phase and test that expiration restores red even from yellow.
	r = reset()
	m.put(r, 'obSubtype', 1|s['Pole_Yellow'], 2)
	group, = activate(r)
	ball = m.get(r, 'Pole_child', 2)|0xFF0000
	assert m.get(ball, 'obFrame') == 5
	# Compare every star in the complete lifetime with S3&K's source arithmetic.
	sines = struct.unpack_from('>256h', rom, s['Sine_Data'])
	def source_position(phase, age):
		y = sines[phase&255] >> 5
		x = sines[(phase+64)&255] >> 3
		v, bend, part = x, 0, (phase&0x3E0)>>5
		if part > 16: v = -v
		part &= 15
		if part > 8: part = (-part)&7
		for _ in range(3):
			part >>= 1
			if part: bend += v
			v *= 2
		y += bend >> 4
		if age <= 128 or age > 384:
			scale = age if age <= 128 else 512-age
			x = (x*scale) >> 7
			y = (y*scale) >> 7
		return 240+x, 192+y
	poses = set()
	for age in range(1, 513):
		m.write('Timer_frames', age, 2)
		m.write('VDP_Command_Buffer_Slot', s['VDP_Command_Buffer']&65535, 2)
		m.act('Checkpoint_Stars', group, {UC_M68K_REG_D7: 0x12345678})
		assert m.cpu.reg_read(UC_M68K_REG_D7) == 0x12345678
		assert m.get(group, 'code') == s['Checkpoint_Stars']
		assert m.get(group, 'mainspr_childsprites') == 4
		assert m.get(ball, 'obFrame') == (4 if age&4 else 5)
		for i in range(4):
			p = group+s['subspr_data']+i*6
			actual = struct.unpack('>HH', m.cpu.mem_read(p&0xFFFFFF, 4))
			assert actual == source_position(age*10+i*64, age), (age, i, actual, source_position(age*10+i*64, age))
		poses.add(m.read('StarpostStars_ArtFrame'))
	assert poses == {1, 2, 3}
	m.act('Checkpoint_Stars', group)
	assert not m.get(group, 'code') and not m.get(r, 'Checkpoint_StarGroup', 2)
	assert m.get(ball, 'obFrame') == 4

	# No touch before expansion; only the primary may enter, including solo Tails.
	contacts = 0
	for actor in ('v_player', 'v_player2'):
		for age in (127, 128, 384, 500):
			for blocked in ('', 'debug', 'dead', 'missing', 'lock', 'control', 'finish'):
				r = reset()
				group, = activate(r)
				m.put(group, 'StarpostStars_age', age-1, 2)
				m.write('VDP_Command_Buffer_Slot', s['VDP_Command_Buffer']&65535, 2)
				m.act('Checkpoint_Stars', group)
				x = int.from_bytes(m.cpu.mem_read((group+s['subspr_data'])&0xFFFFFF, 2), 'big')
				y = int.from_bytes(m.cpu.mem_read((group+s['subspr_data']+2)&0xFFFFFF, 2), 'big')
				m.put(actor, 'obX', x, 2)
				m.put(actor, 'obY', y, 2)
				if blocked == 'debug': m.write('Debug_placement_mode', 1, 2)
				elif blocked == 'dead': m.put(actor, 'obRoutine', 6)
				elif blocked == 'missing': m.put(actor, 'code', 0)
				elif blocked == 'lock': m.write('f_lockctrl', 1)
				elif blocked == 'control': m.put(actor, 'obControl', 0x80)
				elif blocked == 'finish': m.write('f_timecount', 0)
				# Directly exercise the shared hit rectangle; the update gates age.
				if age >= 128:
					m.act('StarpostStars_CheckEntry', group)
				assert bool(m.read('Starpost_BonusActive')) == (actor == 'v_player' and age >= 128 and not blocked)
				contacts += 1

	# One global art cache serves differently-aged neighboring entrances. Queue
	# refusal may not publish a tag for art which never reached the queue.
	r = reset()
	group, = activate(r)
	m.write('VDP_Command_Buffer_Slot', s['VDP_Command_Buffer_Slot']&65535, 2)
	m.act('Checkpoint_Stars', group)
	assert m.read('StarpostStars_ArtFrame') == 255
	m.write('VDP_Command_Buffer_Slot', s['VDP_Command_Buffer']&65535, 2)
	m.act('Checkpoint_Stars', group)
	assert m.read('StarpostStars_ArtFrame') == 1
	other = pool[-1]
	m.cpu.mem_write(other&0xFFFFFF, bytes(m.cpu.mem_read(group&0xFFFFFF, s['object_size'])))
	m.put(other, 'StarpostStars_age', 180, 2)
	m.write('StarpostStars_ArtFrame', 255)
	m.uploads.clear()
	ball = m.get(r, 'Pole_child', 2)|0xFF0000
	m.act('Checkpoint_Stars', group)
	assert m.get(ball, 'obFrame') == 4
	m.act('Checkpoint_Stars', other) # copied backlink, but not the parent's portal
	assert m.get(ball, 'obFrame') == 4
	assert len(m.uploads) == 1, m.uploads
	m.uploads.clear()
	m.write('Camera_X_pos_coarse_back', 0x1000, 2)
	m.act('Checkpoint_Stars', group)
	assert not m.get(group, 'code') and not m.uploads, 'Offscreen groups must retire before uploading/drawing'
	assert not m.get(r, 'Checkpoint_StarGroup', 2) and m.get(ball, 'obFrame') == 4
	# A reused checkpoint slot can still carry old fields while its new state
	# runs. Expiration may only update a live checkpoint.
	r = reset()
	group, = activate(r)
	m.put(r, 'code', s['Ring'])
	m.put(r, 'obFrame', 7)
	m.put(group, 'StarpostStars_age', 512, 2)
	m.act('Checkpoint_Stars', group)
	assert not m.get(group, 'code') and m.get(r, 'obFrame') == 7
	# Suspend only real live placement owners. Retired bit-7 state must survive,
	# including an enemy still displaying its explosion and aliases in composites.
	m.start()
	for i, (code, render) in enumerate((('Pole_Active',4),('',0),('Explosion',4),
			('Checkpoint_Stars',0x44),('Pole_Active',0x64))):
		q = pool[i]
		m.put(q, 'code', s[code] if code else 0)
		m.put(q, 'obRender', render)
		m.put(q, 'respawn_addr', i+1, 2)
		m.placement_write(i, 0x81 if i in (0,4) else 0x80)
	m.act('Object_SuspendPlacements', regs={UC_M68K_REG_D7:0x12345678})
	assert m.cpu.reg_read(UC_M68K_REG_D7) == 0x12345678
	assert [m.placement_read(i) for i in range(5)] == [1,0x80,0x80,0x80,1]
	m.write('Respawn_table_keep', s['MCD_ObjectKeep_Suspended'])
	m.act('MCD_LoadObjectPlacements')
	assert [m.placement_read(i) for i in range(5)] == [1,0x80,0x80,0x80,1]
	m.write('Respawn_table_keep', s['MCD_ObjectKeep_State'])
	m.act('MCD_LoadObjectPlacements')
	assert [m.placement_read(i) for i in range(5)] == [1,0,0,0,1]
	return dict(threshold_and_pool_cases=thresholds, orbit_positions=512*4,
		contact_cases=contacts, shared_four_tile_slot=True, dma_backpressure=True,
		matching_32_tile_shield_banks=True, departure_cleanup=True,
		live_owner_suspension_and_retired_bits=True)


def game(a):
	from genesis_test_core import Genesis
	from check_object_course import boot_level
	from check_music_sequences import current_music
	from check_companion_followup import place
	from check_rising_crushers import seek
	from object_layout import decode
	g = Genesis(a.core, a.rom, a.listing, a.output.with_suffix(''), a.pal,
		system_directory=a.system_directory)
	s, rom, report = g.s, a.rom.read_bytes(), []
	cold = g.save()
	pool = list(range(s['v_lvlobjspace']&65535, s['v_lvlobjend']&65535, s['object_size']))
	rows = decode((ROOT/'level/objects/GHZ_1.bin').read_bytes())
	monitor_index, monitor = next((i, r) for i, r in enumerate(rows) if r[2] == 0x12)
	post_index, post = next((i, r) for i, r in enumerate(rows) if r[2] == 0x79)
	badnik_index, badnik = next((i, r) for i, r in enumerate(rows) if r[2] == 0x22)
	master = (ROOT/'art/uncompressed/Starpost Stars 1.unc').read_bytes()
	checkpoint = (ROOT/'art/uncompressed/Checkpoint.unc').read_bytes()
	def run(n=1):
		for _ in range(n):
			g.run()
			assert not g.read('v_errortype'), ('exception', g.frame)
	def owner(index):
		return next(q for q in pool if g.get(q, 'code') and not g.get(q, 'obRender')&0x40
			and g.get(q, 'respawn_addr', 2) == index+1)
	def bank(tile, count):
		return bytes(g.vram[(tile*32+i)^1] for i in range(count*32))
	def consumed():
		memory = g.memory_domains['PRGRAM']
		return bytes(memory[(s['MCD_ObjectRespawn_Sub']+i)^1]&127
			for i in range(s['MCD_ObjectRespawn_SubEnd']-s['MCD_ObjectRespawn_Sub']))
	def ring_status(index): return g.read(s['Ring_Positions']+(index+1)*6, 2)
	def park(x, y):
		for actor in ('v_player', 'v_player2'):
			place(g, actor, x+100, y-100)
			g.put(actor, 'obControl', 0x81)
	def sat():
		entries, link = [], 0
		for _ in range(80):
			p = s['vram_sprites']+link*8
			words = [int.from_bytes(bytes(g.vram[(p+i+j)^1] for j in range(2)), 'big') for i in (0,2,4,6)]
			entries.append(words)
			link = words[1]&127
			if not link: break
		return entries
	try:
		# Cover primary, companion and shared invincibility, alongside
		# solo returns whose absent partner's saved flags must be ignored.
		cases = ((0, 0, 1, 6, 0), (2, 0, 0x11, 2, 4), (0, 3, 0x21, 6, 6),
			(0, 0, 0x41, 4, 2), (1, 0, 1, 4, 2))
		for player, era, shield, primary_power, partner_power in cases:
			g.restore(cold)
			boot_level(g, zone=0, act=0, timezone=era, player=player, vram_clear=1)
			assert bank(s['ArtTile_Lamppost'], 12) == checkpoint
			assert bytes(g.read(s['Art_StarpostStars']+i) for i in range(192)) == master
			# Break the actual first placed monitor, through its ordinary break state.
			seek(g, monitor[0], monitor[1]&0xFFF)
			box = owner(monitor_index)
			g.put(box, 'code', s['Monitor_Break'])
			g.put(box, 'obRoutine', 4)
			g.put(box, 'obParent', s['v_player']&65535, 2)
			run(40)
			assert g.placement_read(monitor_index)&1
			# Collect an actual layout ring using the ordinary player/CD touch path.
			ring_index = next(i for i in range(1000) if not ring_status(i)
				and g.read(s['Ring_Positions']+(i+1)*6+2, 2) not in (0, 65535))
			ring = s['Ring_Positions']+(ring_index+1)*6
			rx, ry = g.read(ring+2, 2), g.read(ring+4, 2)&0xFFF
			seek(g, rx, ry+16)
			place(g, 'v_player', rx, ry)
			g.put('v_player', 'obControl', 1)
			run(8)
			assert ring_status(ring_index), ('ring was not collected', rx, ry)
			# Defeat the authored Buzz Bomber with ordinary invincible player touch.
			seek(g, badnik[0], badnik[1]&0xFFF)
			enemy = owner(badnik_index)
			place(g, 'v_player', g.get(enemy,'obX',2), g.get(enemy,'obY',2))
			g.put('v_player', 'obControl', 1)
			g.put('v_player', 'obStatusSecondary', 2)
			g.put('v_player', 'invtime', 113, 1)
			run(8)
			assert g.get(enemy,'code') == s['Explosion']
			park(badnik[0], badnik[1]&0xFFF)
			run(50)
			assert g.placement_read(badnik_index)&0x80 and not g.placement_read(badnik_index)&1
			seek(g, post[0], post[1]&0xFFF)
			pole = owner(post_index)
			g.write('v_rings', 45, 2)
			place(g, 'v_player', post[0], (post[1]&0xFFF)-16)
			g.put('v_player', 'obControl', 1)
			run(3)
			park(post[0], post[1]&0xFFF)
			group = next(q for q in pool if g.get(q, 'code') == s['Checkpoint_Stars'])
			assert g.read('v_lastlamp') == 1 and g.placement_read(post_index)&1
			# Trace all poses into real VRAM/SAT. Both neighboring banks stay owned.
			seen, sat_counts = set(), set()
			for _ in range(155):
				before = g.read('StarpostStars_ArtFrame')
				run()
				frame = g.read('StarpostStars_ArtFrame')
				if frame not in (1,2,3) or frame != before: continue
				expected = master[:128] if frame == 1 else master[(frame+2)*32:(frame+3)*32]
				assert bank(s['ArtTile_CheckpointStars'], len(expected)//32) == expected, frame
				assert bank(s['ArtTile_Lamppost'], 12) == checkpoint
				seen.add(frame)
				stars = [entry for entry in sat() if entry[2]&2047 == s['ArtTile_CheckpointStars']]
				sat_counts.add(len(stars))
				if frame == 1 and g.get(group, 'StarpostStars_age', 2) > 128:
					g.video.save(g.output/f'stars-player{player}-era{era}.png')
			assert seen == {1,2,3} and 4 in sat_counts, (seen, sat_counts)
			# Persistent channels and independently timed effects must survive too.
			g.write(s['f_switch']+7, 3)
			g.write(s['f_switch_count']+7, 2)
			g.write(s['f_switch']+8, 0x21)
			g.write(s['f_switch_count']+8, 1)
			g.write(s['f_switch']+9, 1)
			powers = {'v_player': primary_power, 'v_player2': partner_power}
			for actor, power in powers.items():
				g.put(actor, 'obStatusSecondary', shield|power)
				g.put(actor, 'invtime', 113 if power&2 else 0, 1)
				g.put(actor, 'shoetime', 138 if power&4 else 0, 1)
			g.write('v_time', 0x00020304, 4)
			expected_consumed = consumed()
			x, y = g.read(group+s['subspr_data'], 2), g.read(group+s['subspr_data']+2, 2)
			place(g, 'v_player', x, y)
			g.put('v_player', 'obControl', 1)
			for _ in range(900):
				run()
				if g.read('v_gamemode', 2) == s['BonusStage'] and g.read('v_vbla_routine', 2) == s['Vint_S1SS']:
					break
			else: raise AssertionError('Starpost contact did not enter the rotating stage')
			assert g.read('Starpost_BonusActive') == 1
			saved_rings, saved_time = g.read('Starpost_BonusRings', 2), g.read('Starpost_BonusTime', 4)
			run(20)
			assert g.get('v_player','obStatusSecondary')&s['PlayerShield_AllMask']==shield
			assert g.get('v_shieldobj','code')==s['Shield_Update']
			assert g.get('v_shieldobj','obGfx',2)&2047==s['ArtTile_Shield']
			# A stable frame must use the private S1-stage pixel atlas, with the
			# same mappings/DPLC/animation and the ordinary 32-tile physical bank.
			for _ in range(10):
				prior=g.get('v_shieldobj','effect_loaded_frame');run()
				if prior==g.get('v_shieldobj','effect_loaded_frame'):break
			descriptor=g.get('v_shieldobj','shield_data',4)
			table=int.from_bytes(rom[descriptor+8:descriptor+12],'big')
			source=int.from_bytes(rom[descriptor+24:descriptor+28],'big')
			frame=g.get('v_shieldobj','obFrame')+(1 if shield==1 else 0)
			cue=table+int.from_bytes(rom[table+frame*2:table+frame*2+2],'big')
			data=bytearray()
			for i in range(int.from_bytes(rom[cue:cue+2],'big')):
				word=int.from_bytes(rom[cue+2+i*2:cue+4+i*2],'big')
				start=source+(word&4095)*32;data.extend(rom[start:start+((word>>12)+1)*32])
			assert bank(s['ArtTile_Shield'],len(data)//32)==data
			g.video.save(g.output/f'stage-player{player}-era{era}-shield{shield}.png')
			if shield==0x21:
				stage_base=g.save();col=row=60
				for y in range(row-4,row+5):
					for x in range(col-4,col+5):g.write(s['v_ssbuffer1']+y*128+x,0)
				g.put('v_player','obX',(col*24-20)<<16,4);g.put('v_player','obY',(row*24-68)<<16,4)
				g.put('v_player','obVelX',0,2);g.put('v_player','obVelY',0,2);g.put('v_player','obInertia',0,2)
				g.put('v_player','obStatus',6);g.write('v_ssangle',0,2);g.write('v_ssrotate',0x400,2)
				cells=[s['v_ssbuffer1']+y*128+x for x,y in ((col-2,row),(col+2,row),(col,row-2))]
				for cell in cells:g.write(cell,s['S1SS_RingItem'])
				before=g.read('v_rings',2);run(2)
				assert all(g.read(cell)==255 for cell in cells)
				assert g.read('v_rings',2)==before
				g.video.save(g.output/'stage-lightning-magnetic-rings.png')
				for _ in range(120):
					run()
					if g.read('v_rings',2)==before+3:break
				assert g.read('v_rings',2)==before+3
				assert all(not g.read(cell) for cell in cells)
				g.video.save(g.output/'stage-lightning-rings-collected.png')
				g.restore(stage_base)

			if not player:
				ability_base=g.save();col=row=60
				def clear_room():
					for yy in range(row-4,row+5):
						for xx in range(col-4,col+5):g.write(s['v_ssbuffer1']+yy*128+xx,0)
				def stage_actor(angle,x=None,y=None):
					clear_room();g.write('Debug_mode_flag',0);g.write('Debug_placement_mode',0,2)
					g.put('v_player','obX',((col*24-20) if x is None else x)<<16,4)
					g.put('v_player','obY',((row*24-68) if y is None else y)<<16,4)
					for field in ('obVelX','obVelY','obInertia'):g.put('v_player',field,0,2)
					g.put('v_player','obStatus',0x86);g.put('v_player','jumping',1);g.put('v_player','double_jump_flag',0)
					g.write('v_ssangle',angle<<8,2);g.write('v_ssrotate',0,2)
				for angle in (0,64,128,192):
					g.restore(ability_base);stage_actor(angle)
					g.buttons={8};run();g.buttons=set();run()
					assert g.get('v_player','double_jump_flag')==(0 if shield==1 else 1),(shield,angle)
					if shield!=1:
						vx,vy=g.get('v_player','obVelX',2),g.get('v_player','obVelY',2)
						assert vx or vy
						run(3);g.video.save(g.output/f'stage-action-{shield}-angle{angle}.png')
				if shield==0x41:
					for angle,axis,direction in ((0,'Y',1),(64,'X',1),(128,'Y',-1),(192,'X',-1)):
						g.restore(ability_base)
						x,y=col*24-20,row*24-68
						if axis=='X':x-=direction
						else:y-=direction
						stage_actor(angle,x,y)
						wall=61 if direction>0 else 59
						for q in range(56,65):
							cell=s['v_ssbuffer1']+(q*128+wall if axis=='X' else wall*128+q)
							g.write(cell,1)
						g.buttons={8};run();g.buttons=set();run()
						value=g.get('v_player','obVel'+axis,2);value=value-65536 if value&32768 else value
						assert value*direction<0,(angle,axis,value)
						assert not g.get('v_player','double_jump_flag')
						run(3);g.video.save(g.output/f'stage-bubble-rebound-angle{angle}.png')
				g.restore(ability_base)
			# Arrange the real goal-exit state; rotation, fade, results and reload run.
			g.put('v_player', 'obRoutine', 4)
			g.write('v_ssrotate', 0x17C0, 2)
			level_music = struct.unpack_from('>H', rom, s['MusicList'])[0]
			invincible_music = s['MusID_Invincible']
			combined_power = primary_power | (0 if player else partner_power)
			opening_track = invincible_music if combined_power&2 else level_music
			return_seen = card_visible = False
			card_tracks = set()
			for _ in range(3500):
				run()
				if g.read('v_gamemode', 2) == (s['Level']|0x8000):
					return_seen = True
					card_tracks.add(current_music(g, rom, g.zram))
					if (not card_visible and g.get('v_ttlcardact', 'code') == s['TitleCards']
						and g.get('v_ttlcardact', 'obX', 2) == g.get('v_ttlcardact', 'card_mainX', 2)
						and g.get('v_ttlcardact', 'obRender')&0x80):
						assert g.get('v_ttlcardact', 'obFrame') == 17
						assert g.get('v_ttlcardname', 'obFrame') == 0
						card_visible = True
						g.video.save(g.output/f'return-card-player{player}-era{era}.png')
				if (return_seen and g.read('v_gamemode', 2) == s['Level']
					and not g.read('Starpost_BonusActive') and g.read('f_timecount')
					and g.read('v_vbla_routine', 2) == s['Vint_Level']): break
			else: raise AssertionError(('Stage did not return', g.read('v_gamemode', 2), g.read('Starpost_BonusActive')))
			assert card_visible and opening_track in card_tracks, (player, era, card_tracks, opening_track)
			assert (level_music in card_tracks) == (opening_track == level_music), card_tracks
			run(2) # complete the VBlank which consumes the one-shot HUD refresh
			assert current_music(g, rom, g.zram) == opening_track
			assert g.zram[s['zAbsVar.SpeedUpFlag']] == (8 if combined_power&4 else 0)
			assert g.read('Current_ZoneAndAct', 2) == 0 and g.read('Current_Timezone') == era
			assert g.read('v_rings', 2) == saved_rings
			assert 0 <= g.read('v_time', 4)-saved_time <= 2, (saved_time, g.read('v_time',4), g.read('v_lamp_time',4))
			minutes, seconds = (saved_time>>16)&255, (saved_time>>8)&255
			for tile, digit in ((s['ArtTile_HUD_Time'], minutes), (s['ArtTile_HUD_Time']+2, seconds//10), (s['ArtTile_HUD_Time']+3, seconds%10)):
				assert bank(tile, 1) == rom[s['Art_HUD']+digit*32:s['Art_HUD']+(digit+1)*32], ('stale time digit', tile, digit)
			assert consumed() == expected_consumed, 'Placement consumption changed across the round trip'
			assert ring_status(ring_index) == 65535
			assert g.placement_read(badnik_index)&0x80, 'Defeated Badnik lost its retained loaded bit'
			assert g.read(s['f_switch']+7) == 2 and g.read(s['f_switch_count']+7) == 0
			assert g.read(s['f_switch']+8) == 0x21 and g.read(s['f_switch_count']+8) == 0
			assert g.read(s['f_switch']+9) == 1 and g.read(s['f_switch_count']+9) == 0
			active_actors = ('v_player',) if player else ('v_player', 'v_player2')
			for actor in active_actors:
				power = powers[actor]
				assert g.get(actor, 'obStatusSecondary')&s['PlayerPowerup_Mask'] == shield|power
				inv, shoes = g.get(actor, 'invtime', 1)*8, g.get(actor, 'shoetime', 1)*8
				assert (848 <= inv <= 904) if power&2 else inv == 0
				assert (1048 <= shoes <= 1104) if power&4 else shoes == 0
			assert not any(g.get(q, 'code') == s['Checkpoint_Stars'] for q in pool)
			assert g.get(owner(post_index), 'obFrame') == 1
			g.video.save(g.output/f'return-player{player}-era{era}.png')
			if combined_power&2:
				# Stagger natural expiry so one player ending the effect cannot
				# interrupt their partner. Keep any remaining shoes in effect.
				for i, actor in enumerate(active_actors):
					if powers[actor]&2:
						g.put(actor, 'invtime', 1+i, 1)
				for _ in range(48):
					run()
					track = current_music(g, rom, g.zram)
					if any(g.get(actor, 'obStatusSecondary')&2 for actor in active_actors):
						assert track == invincible_music
					elif track == level_music:
						break
				else: raise AssertionError('Invincibility expired without resuming the act song')
				assert g.zram[s['zAbsVar.SpeedUpFlag']] == (8 if combined_power&4 else 0)
			# Reload that genuine monitor's placement: it must construct broken.
			seek(g, monitor[0], monitor[1]&0xFFF)
			box = owner(monitor_index)
			assert g.get(box, 'code') == s['Monitor_DrawShell']
			assert g.get(box, 'obFrame') == s['Monitor_BrokenFrame']
			assert not g.get(box, 'obColType')
			g.video.save(g.output/f'broken-after-return-player{player}-era{era}.png')
			seek(g, badnik[0], badnik[1]&0xFFF)
			assert not any(g.get(q,'code') and not g.get(q,'obRender')&0x40
				and g.get(q,'respawn_addr',2) == badnik_index+1 for q in pool), 'Defeated Badnik respawned after the bonus stage'
			# A subsequent real death/restart resets consumption as usual.
			g.put('v_player', 'obRoutine', 6)
			g.put('v_player', 'obControl', 0)
			g.put('v_player', 'obY', g.read('Camera_Y_pos',2)+512, 2)
			g.put('v_player', 'obVelY', 0, 2)
			g.put('v_player', 'obStatusSecondary', 0)
			g.put('v_player', 'invtime', 0, 2)
			reloaded = False
			for _ in range(1800):
				run()
				if g.read('v_gamemode', 2)&0x8000: reloaded = True
				if reloaded and g.read('v_gamemode', 2) == s['Level'] and g.read('f_timecount'): break
			else: raise AssertionError('Death did not restart the level')
			assert not g.placement_read(monitor_index)&1
			assert not g.placement_read(badnik_index)&0x80
			assert not ring_status(ring_index)
			seek(g, monitor[0], monitor[1]&0xFFF)
			assert g.get(owner(monitor_index), 'code') == s['Monitor_Active']
			seek(g, badnik[0], badnik[1]&0xFFF)
			assert g.get(owner(badnik_index), 'obColType'), 'Death must restore the defeated Badnik'
			report.append(dict(player=player, era=era, shield=shield, star_poses=sorted(seen), actual_four_star_sat=True,
				consumed_monitor_survived=True, collected_ring_survived=True, defeated_badnik_survived=True,
				death_reset=True, rings_timer_switches_and_effects_restored=True,
				return_title_card=True, opening_track=opening_track,
				level_music_after_invincibility=bool(combined_power&2)))
			print(report[-1], flush=True)
		return report
	finally: g.close()


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	p.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	p.add_argument('--core', type=Path)
	p.add_argument('--system-directory', type=Path)
	p.add_argument('--pal', action='store_true')
	p.add_argument('--output', type=Path, required=True)
	a = p.parse_args()
	report = game(a) if a.core else native(a)
	a.output.parent.mkdir(parents=True, exist_ok=True)
	a.output.write_text(json.dumps(report, indent=2)+'\n')
	print(json.dumps(report, indent=2), flush=True)


if __name__ == '__main__': main()
