#!/usr/bin/env python3
"""Check the shared four-slot cache, selected HUD portrait and authored demand.

Native calls execute the assembled code with audio and DMA boundaries stubbed.
Real-core visits add visible four-kind boxes and floating rewards.
"""
from pathlib import Path
import argparse
import itertools
import json
import struct
from native_test_core import Native,UC_HOOK_CODE,UC_M68K_REG_D0,UC_M68K_REG_D7,UC_M68K_REG_A1,UC_M68K_REG_SR
from object_layout import decode,mount_settings
from check_object_layouts import ZONES
from check_sprite_assets import frames
from import_ehz2_pp_background import nemesis
from check_boss_shared_art import unpack
from build_life_art import sonic_lives

ROOT=Path(__file__).resolve().parents[1]


def native(args):
	m=Native(args.rom,args.listing);rom=args.rom.read_bytes();checks=0
	m.cpu.mem_write(m.s['ChangeMusicTempo'], b'\x4e\x75')
	art=(ROOT/'art/uncompressed/Monitor icons.unc').read_bytes()
	def reset(resident=8):
		m.start();m.write('HUD_LifeType',resident)
	def load(kind,full=False):
		m.uploads.clear()
		m.write('VDP_Command_Buffer_Slot',(m.s['VDP_Command_Buffer_Slot'] if full else m.s['VDP_Command_Buffer'])&65535,2)
		m.act('MonitorArt_Select',regs={UC_M68K_REG_D0:kind,UC_M68K_REG_D7:0x13572468})
		assert m.cpu.reg_read(UC_M68K_REG_D7)==0x13572468
		return not m.cpu.reg_read(UC_M68K_REG_SR)&1
	def tags():return bytes(m.cpu.mem_read(m.s['MonitorArt_Tags']&0xffffff,4))
	for resident in (8,9):
		active=[kind for kind in range(10) if kind!=resident]
		for group in itertools.combinations(active,4):
			for kinds in (group,group[::-1]):
				reset(resident)
				for slot,kind in enumerate(kinds):
					assert load(kind)
					assert len(m.uploads)==1
					source,dest,length=m.uploads[0];assert length&65535==64
					assert dest&65535==(m.s['ArtTile_Monitor_Icons']+slot*4)*32
					assert rom[source:source+128]==art[kind*128:(kind+1)*128]
					mapping=m.cpu.reg_read(UC_M68K_REG_A1)
					row=frames(rom,mapping,12)[kind+1]
					assert (row[0][2]+m.s['ArtTile_Monitor'])&2047==m.s['ArtTile_Monitor_Icons']+slot*4
					assert row[0][2]&0x6000==0
					checks+=1
				for kind in kinds:
					assert load(kind) and not m.uploads;checks+=1
				before=tags();fifth=next(k for k in active if k not in kinds)
				assert not load(fifth) and tags()==before and not m.uploads
				# The actual HUD portrait works even with all slots and the DMA queue full.
				assert load(resident,True) and tags()==before and not m.uploads
				assert m.cpu.reg_read(UC_M68K_REG_A1)==m.s['Map_MonitorHUD']
				m.write('Timer_frames',1,2);assert not load(fifth)
				m.write('Timer_frames',2,2);assert load(fifth) and tags()[0]==fifth
		# Whole-frame queue refusal also applies to the opposite life portrait.
		reset(resident);opposite=17-resident
		assert not load(opposite,True) and tags()==b'\xff'*4 and not m.uploads
		assert load(opposite) and len(m.uploads)==1
		assert load(opposite) and not m.uploads
		reset(resident);m.write('Timer_frames',65535,2)
		for kind in range(4):assert load(kind)
		m.write('Timer_frames',0,2);assert not load(4)
		m.write('Timer_frames',1,2);assert load(4)
	# Indexed callers of the direct common list must tag all three sources.
	kosm = 1 << m.s['PLCKos_SourceBit']
	queue = m.s['v_plc_buffer'] & 0xFFFFFF
	reset()
	m.act('LoadPLC',regs={UC_M68K_REG_D0:m.s['plcid_Main2']})
	assert struct.unpack('>IHIHIH',m.cpu.mem_read(queue,18)) == (
		m.s['Kospm_Lamppost']|kosm,m.s['ArtTile_Lamppost']*32,
		m.s['Kospm_MonitorBodies']|kosm,m.s['ArtTile_Monitor']*32,
		m.s['Kospm_Spikes']|kosm,m.s['ArtTile_Spikes']*32)
	# Use the loader's recorded identity, even if Player_mode changes afterwards.
	for mode,resident,text in ((0,8,'Art_SonicLifeText'),(1,8,'Art_SonicLifeText'),(2,9,'Art_TailsLifeText'),
			(3,8,'Art_KnucklesLifeText'),(4,8,'Art_KnucklesLifeText')):
		reset();m.write('Player_mode',mode,2);m.act('Load_LifeArtPLC')
		assert m.read('HUD_LifeType')==resident
		raw_tag=m.s['PLCRaw_Tag']<<24
		portrait=m.s['Art_KnucklesLives'] if mode in (3,4) else m.s['Art_MonitorIcons']+resident*128
		assert struct.unpack('>IHIH',m.cpu.mem_read(queue,12)) == (
			portrait|raw_tag,m.s['ArtTile_Lives_Counter']*32|3,
			m.s[text]|raw_tag,(m.s['ArtTile_Lives_Counter']+4)*32|7)
		m.write('Player_mode',0 if mode==2 else 2,2)
		assert load(resident,True) and not m.uploads
		assert load(17-resident) and len(m.uploads)==1
		if mode in (3,4):
			# Tails remains the cached single-life icon; subtype 8 is resident.
			assert m.cpu.reg_read(UC_M68K_REG_A1)!=m.s['Map_MonitorHUD']
			source,dest,length=m.uploads[0]
			assert rom[source:source+128]==art[9*128:10*128]
			assert length&65535==64
	# Both portraits retain their distinct rewards.
	for kind,label,count in ((8,'Monitor_SonicLife',2),(9,'Monitor_TailsLife',1)):
		reset();m.write('v_lives',3);m.act(label);assert m.read('v_lives')==3+count
	# Preserve the exact blink and break timing of the old animation scripts.
	animation_checks = 0
	for kind, flip in itertools.product(range(m.s['MonitorType_Count']), range(4)):
		reset()
		for actor in ('v_player', 'v_player2'):
			m.put(actor, 'code', 0)
		obj = m.s['v_lvlobjspace']
		for field, value, size in (
				('code', m.s['Monitor'], 4), ('obX', 160, 2), ('obY', 100, 2),
				('obSubtype', kind, 2), ('obStatus', flip, 1), ('obRender', flip, 1)):
			m.put(obj, field, value, size)
		for tick in range(26):
			m.write('Timer_frames', tick, 2)
			m.act(m.get(obj, 'code'), obj)
			pose = (tick//2)%6
			assert m.get(obj, 'obFrame') == (kind+1 if pose%3 else 0), (kind, flip, tick)
			assert m.get(obj, 'obAniFrame') == pose+1
			assert m.get(obj, 'obTimeFrame') == 1-tick%2 and m.get(obj, 'obRender')&3 == flip
			if kind != m.read('HUD_LifeType'):
				slot = tags().index(kind)
				address = (m.s['MonitorArt_Uses']+2*slot)&0xFFFFFF
				assert int.from_bytes(m.cpu.mem_read(address, 2), 'big') == tick
			animation_checks += 1
		m.put(obj, 'code', m.s['Monitor_Break'])
		m.put(obj, 'obRoutine', 4)
		m.act(m.get(obj, 'code'), obj)
		assert m.get(obj, 'code') == m.s['Monitor_Broken'] and not m.get(obj, 'obColType')
		for tick in range(15):
			m.act(m.get(obj, 'code'), obj)
			assert m.get(obj, 'obFrame') == (0 if tick < 6 else m.s['MonitorType_Count']+1)
			state = 'Monitor_Broken' if tick < 6 else 'Monitor_ShellAndIcon'
			assert m.get(obj, 'code') == m.s[state] and m.get(obj, 'obRender')&3 == flip
			assert m.get(obj + m.s['Monitor_Icon'], 'obRender')&3 == flip
			animation_checks += 1
	# A full pool keeps the in-slot reward. Only the explosion needs a vacancy.
	pool = list(range(m.s['v_lvlobjspace'], m.s['v_lvlobjend'], m.s['object_size']))
	box = pool[0]
	for free in ((), (pool[-1],), (pool[4], pool[-1]), (pool[-2], pool[-1])):
		reset()
		for slot in pool:
			if slot not in free:
				m.put(slot, 'code', m.s['ObjNull'])
		for field, value, size in (
				('code', m.s['Monitor_Break'], 4), ('obX', 160, 2), ('obY', 100, 2),
				('obAnim', 1, 1), ('obFrame', 2, 1), ('obRoutine', 4, 1),
				('obParent', m.s['v_player2'], 2), ('obPriority', 0x180, 2),
				('respawn_addr', m.respawn_base, 2)):
			m.put(box, field, value, size)
		m.placement_write(0, 0x80)
		m.act(m.get(box, 'code'), box)
		assert m.placement_read() == 0x81 and m.get(box, 'obRoutine') == 6
		assert m.get(box, 'Monitor_IconLive') and m.get(box, 'obParent', 2) == m.s['v_player2']&65535
		if free:
			assert m.get(free[0], 'code') == m.s['Explosion']
			assert all(not m.get(slot, 'code') for slot in free[1:])
		if not free:
			m.write('Camera_X_pos_coarse_back', 0x1000, 2)
		for tick in range(1, 63):
			m.write('Timer_frames', tick, 2)
			m.act(m.get(box, 'code'), box)
		assert m.read('v_rings', 2) == 10 and not m.get(box, 'Monitor_IconLive')
		if not free:
			m.act(m.get(box, 'code'), box)
			assert not m.get(box, 'code') and m.placement_read() == 1

	# Drive Obj12 through ascent, a single award and expiry with all four flips.
	# The icon ignores subsequent box motion. Both orientations hold 30 draws.
	content_checks = 0
	icon = box + m.s['Monitor_Icon']
	rewards = ((1, 10, 0), (8, 0, 2), (9, 0, 1))
	for flip, (kind, rings, lives) in itertools.product(range(4), rewards):
		reset()
		m.write('v_rings', 40, 2)
		m.write('v_lives', 3)
		x, y = 160, 100 << 16
		rise = 32
		velocity = -0x300
		for field, value, size in (
				('code', m.s['Monitor'], 4), ('obX', x, 2), ('obY', y | 0x5678, 4),
				('obStatus', flip, 1), ('obRender', flip, 1), ('obSubtype', kind, 2)):
			m.put(box, field, value, size)
		m.act(m.get(box, 'code'), box)
		m.put(box, 'code', m.s['Monitor_Break'])
		m.put(box, 'obRoutine', 4)
		for tick in range(rise + 31):
			m.write('Timer_frames', tick, 2)
			m.put(box, 'obX', x + tick, 2)
			m.act(m.get(box, 'code'), box, {UC_M68K_REG_D7: 0x13572468})
			assert m.cpu.reg_read(UC_M68K_REG_D7) == 0x13572468
			awarded = tick >= rise
			assert m.read('v_rings', 2) == (40 + rings if awarded else 40)
			assert m.read('v_lives') == (3 + lives if awarded else 3)
			if tick == rise + 30:
				assert not m.get(box, 'Monitor_IconLive') and m.get(box, 'code') == m.s['Monitor_DrawShell']
				continue
			if not awarded:
				y += (velocity << 8) * (-1 if flip & 2 else 1)
				velocity += 0x18
			state = 'Monitor_Broken' if tick < 7 else 'Monitor_ShellAndIcon'
			assert m.get(box, 'Monitor_IconLive') and m.get(box, 'code') == m.s[state]
			assert not m.get(box, 'obColType')
			assert m.get(icon, 'obX', 2) == x and m.get(icon, 'obY', 4) == y
			assert m.get(box, 'Monitor_IconVelY', 2) == velocity & 65535
			assert m.get(icon, 'obRender') & 3 == flip and m.get(icon, 'Monitor_IconFrame') == kind + 1
			assert m.get(box, 'Monitor_IconHold') == (30 - (tick-rise) if awarded else 0)
		content_checks += 1

	# Either carrier can retire the shell mid-ascent. The manager may see the
	# orphan later in the same update, so that call must not advance it again.
	for wheel in (False, True):
		reset()
		owner = pool[1]
		callback = 'Monitor_Carried' if wheel else 'PlatformMount_Child'
		m.put(owner, 'code', m.s['WheelCarrier' if wheel else 'Plat_Top'])
		m.put(box, 'code', m.s[callback])
		m.put(box, 'obSubtype', 1, 2)
		m.put(box, 'obX', 160, 2)
		m.put(box, 'obY', 100, 2)
		if wheel:
			m.put(owner, 'wheel_child', box, 2)
			m.put(owner, 'wheel_type', m.s[callback], 4)
		else:
			m.put(box, 'Mount_parent', owner, 2)
			m.put(box, 'Mount_kind', 2, 2)
			m.put(owner, 'PlatformMount_head', box, 2)
			m.put(owner, 'PlatformMount_count', 1)
		m.act('Monitor_Carried', box)
		m.put(box, 'obRoutine', 4)
		m.act('Monitor_Carried', box)
		first_y = m.get(icon, 'obY', 4)
		assert m.get(box, 'Monitor_IconLive') and m.get(icon, 'obX', 2) == 160
		m.act('WheelCarrier.unload' if wheel else 'PlatformMount_Delete', owner)
		assert m.get(box, 'code') == m.s['Monitor_Retired'] and not m.get(box, 'Mount_parent', 2)
		m.act(m.get(box, 'code'), box)
		assert m.get(icon, 'obY', 4) == first_y
		for tick in range(1, 63):
			m.write('Timer_frames', tick, 2)
			m.act(m.get(box, 'code'), box)
			assert m.read('v_rings', 2) == (10 if tick >= 32 else 0)
		assert not m.get(box, 'code')

	# Boss locks and low air keep their music and still grant both star effects.
	music = []
	def record_music(cpu, address, size, unused):
		music.append(cpu.reg_read(UC_M68K_REG_D0) & 65535)
	hook = m.cpu.hook_add(UC_HOOK_CODE, record_music, begin=m.s['PlayMusic'], end=m.s['PlayMusic'])
	for boss_lock, air, play_music in ((0, 30, True), (1, 30, False), (0, 12, False)):
		reset()
		music.clear()
		m.write('f_lockscreen', boss_lock)
		m.write('v_air', air, 2)
		m.put(box, 'code', m.s['Monitor_Break'])
		m.put(box, 'obRoutine', 4)
		m.put(box, 'obAnim', m.s['MonitorType_Invincibility'])
		m.put(box, 'obRender', 2)
		m.put(box, 'obParent', m.s['v_player'], 2)
		for tick in range(33):
			m.write('Timer_frames', tick, 2)
			m.act(m.get(box, 'code'), box)
		assert m.get(box, 'Monitor_IconHold') == 30
		assert m.get('v_starsobj', 'code') == m.s['Obj35']
		assert all(m.get(actor, 'invtime') == (20*60)//8 for actor in ('v_player', 'v_player2'))
		assert music == ([m.s['MusID_Invincible']] if play_music else [])
	m.cpu.hook_del(hook)

	# Every slot pose retains editor geometry/attributes; all content addresses
	# now depend on the cache slot. The separate HUD table shares its life row.
	editor=frames((ROOT/'mappings/sprite/Monitor.bin').read_bytes())
	shared={frame:set() for frame in (0,11)}
	labels=('Map_Obj26','Map_MonitorSlot1','Map_MonitorSlot2','Map_MonitorSlot3','Map_MonitorHUD')
	for slot,label in enumerate(labels):
		address=m.s[label]
		for frame,row in enumerate(frames(rom,address,m.s['Map_Obj26_frames'])):
			expected=list(editor[frame])
			if 1<=frame<=10:
				y,size,tile,x=expected[0]
				icon=(m.s['ArtTile_Lives_Counter']-m.s['ArtTile_Monitor'])&2047 if slot==4 and frame>=9 else 24+(slot%4)*4
				expected[0]=(y,size,(tile&0xF800)|icon,x)
			assert row==expected,(label,frame,'Monitor pose changed')
			if frame in shared:
				shared[frame].add(address+struct.unpack_from('>h',rom,address+frame*2)[0])
	assert all(len(addresses)==1 for addresses in shared.values()),'Monitor bodies must share their records'
	life=m.s['Map_MonitorHUD'];assert rom[life+18:life+20]==rom[life+20:life+22]
	mapping_bytes=m.s['Map_Monitor_End']-m.s['Map_Obj26']
	master=(ROOT/'art/uncompressed/Monitor and contents.unc').read_bytes()
	assert unpack(rom,m.s['Kospm_MonitorBodies'])==master[:24*32]
	assert art[8*128:9*128]==sonic_lives()[:128]
	assert art[9*128:]==master[56*32:]
	for label,expected in (('Art_SonicLifeText',(ROOT/'art/uncompressed/Sonic Life Text.unc').read_bytes()),
			('Art_TailsLifeText',(ROOT/'art/uncompressed/Tails Life Text.unc').read_bytes())):
		assert rom[m.s[label]:m.s[label+'_End']]==expected
	knuckles=(ROOT/'art/uncompressed/Knuckles Lives.unc').read_bytes()
	assert len(knuckles)==12*32
	assert rom[m.s['Art_KnucklesLives']:m.s['Art_KnucklesLives_End']]==knuckles
	assert m.s['Art_KnucklesLifeText']==m.s['Art_KnucklesLives']+128
	# The three S&K name strips share identical counter/multiplication-mark tiles.
	strips=[rom[m.s[label]:m.s[label+'_End']] for label in
		('Art_SonicLifeText','Art_TailsLifeText','Art_KnucklesLifeText')]
	assert all(len(strip)==8*32 for strip in strips)
	assert len(set(strips))==3
	# Preserve white/gold lettering and a dark underside, not a pale halo.
	for strip in strips:
		letters = b''.join(strip[tile*32:(tile+1)*32] for tile in range(0,8,2))
		assert {n for b in letters for n in (b >> 4,b & 15)} == {0,1,6,13}
	for tile in range(1,8,2):
		assert len({strip[tile*32:(tile+1)*32] for strip in strips})==1
	assert m.s['ArtTile_Monitor_End']==m.s['ArtTile_Lamppost']==0x551
	assert m.s['HUD_LifeType']==m.s['v_lives']+1,'Use the persistent former padding byte'
	return dict(cache_cases=checks,animation_checks=animation_checks,break_pool_cases=4,
		content_callback_cases=content_checks,retired_carrier_cases=2,invincibility_music_cases=3,
		content_slots=4,reclaimed_tiles=20,whole_queue_retry=True,
		prior_pass_pinning=True,timestamp_wrap=True,life_rewards_preserved=True,
		loaded_hud_identity=True,opposite_portrait_cached=True,mapping_bytes=mapping_bytes,
		shared_resident_frame_records=True)


def placements():
	maximum=0;witness=None;views=0
	# Use the live placement lists. The folder also holds route waypoints.
	objects = ROOT/'level/objects'
	layouts = [objects/f'{zone}_{act}.bin' for zone in ZONES for act in range(1,5)]
	for path in (*layouts, objects/'S1_Ending.bin'):
		rows=[]
		for row in decode(path.read_bytes()):
			x,y,oid,eras,kind=row;mount=mount_settings(row)
			if oid==0x12:assert kind&15<10
			elif 22<=mount<32:kind=mount-22
			elif oid==0xB0 and kind in (5,6):kind=1 if kind==5 else 2
			else:continue
			rows.append((x,y&4095,eras,kind&15))
		for resident,era in itertools.product((8,9),(32,64,128)):
			r=[(x,y,t) for x,y,e,t in rows if e&era and t!=resident]
			for x,_,_ in r:
				for _,y,_ in r:
					types={t for xx,yy,t in r if x<=xx<x+352 and y<=yy<y+288};views+=1
					assert len(types)<=4,(path,era,x,y,types,'visible monitor DPLC demand exceeds four slots')
					if len(types)>maximum:maximum=len(types);witness=(path.name,resident,era,x,y,sorted(types))
	return dict(maximum_visible_kinds=maximum,witness=witness,views=views)


def game(args):
	from genesis_test_core import Genesis
	from check_object_course import boot_level
	from check_companion_followup import isolate,spawn,place
	g=Genesis(args.core,args.rom,args.listing,args.output.parent/('monitor-pal' if args.pal else 'monitor-ntsc'),args.pal,system_directory=args.system_directory)
	initial=g.save();report=[];rom=args.rom.read_bytes()
	art=(ROOT/'art/uncompressed/Monitor icons.unc').read_bytes()
	body=(ROOT/'art/uncompressed/Monitor and contents.unc').read_bytes()[:24*32]
	def vram(first,size):return bytes(g.vram[(first*32+i)^1] for i in range(size))
	def sat():
		entries=[];index=0
		for _ in range(80):
			at=g.s['vram_sprites']+index*8
			data=bytes(g.vram[(at+i)^1] for i in range(8))
			y,link,tile,x=struct.unpack('>4H',data)
			entries.append(((x&511)-128,(y&511)-128,tile&2047))
			index=link&127
			if not index:break
		return entries
	for mode,era in (*itertools.product((0,2),range(4)),(1,0)):
		g.restore(initial);boot_level(g,zone=args.zone,act=args.act,timezone=era,player=mode);isolate(g)
		resident=9 if mode==2 else 8;opposite=17-resident
		assert g.read('HUD_LifeType')==resident
		assert vram(g.s['ArtTile_Monitor'],len(body))==body
		assert vram(g.s['ArtTile_Lives_Counter'],128)==art[resident*128:(resident+1)*128]
		g.placement_write(0,int.from_bytes(b'\x80'*g.placement_capacity(),'big'),g.placement_capacity())
		for actor in ('v_player','v_player2'):
			place(g,actor,600,520);g.put(actor,'obControl',0x81)
		g.write('Camera_X_pos',440,2);g.write('Camera_X_pos_coarse_back',256,2);g.write('Camera_Y_pos',424,2)
		kinds=(0,1,2,opposite,resident)
		objects=[spawn(g,'Monitor',504+i*48,600,kind) for i,kind in enumerate(kinds)]
		# Monitor DMAs must leave the new four-tile star bank intact.
		freed=g.s['ArtTile_CheckpointStars']
		marker=bytes((i*37+11)&255 for i in range(128))
		for i,value in enumerate(marker):g.vram[(freed*32+i)^1]=value
		g.run(30)
		tags=[g.read(g.s['MonitorArt_Tags']+i) for i in range(4)]
		assert set(tags)==set(kinds[:4]),(mode,era,tags)
		for slot,kind in enumerate(tags):assert vram(g.s['ArtTile_Monitor_Icons']+slot*4,128)==art[kind*128:(kind+1)*128],(mode,era,slot,kind)
		portrait=art[resident*128:(resident+1)*128]
		assert vram(g.s['ArtTile_Lives_Counter'],128)==portrait
		for _ in range(30):
			visible=sat();expected=[]
			for obj,kind in zip(objects,kinds):
				tile=g.s['ArtTile_Lives_Counter'] if kind==resident else g.s['ArtTile_Monitor_Icons']+tags.index(kind)*4
				expected.append((g.get(obj,'obX',2)-g.read('Camera_X_pos',2)-8,g.get(obj,'obY',2)-g.read('Camera_Y_pos',2)-11,tile))
			if all(entry in visible for entry in expected):break
			g.run()
		else:raise AssertionError(('monitor icons missing from real SAT',mode,era,expected,visible))
		g.video.save(g.output/f'era{era}-mode{mode}-four-slots-and-hud.png')
		# Ball-break both life types with the selected primary character. Their
		# floating pieces must keep the correct portrait and one/two-life reward.
		for target,kind in zip(objects[3:],kinds[3:]):
			before=g.read('v_lives')
			place(g,'v_player',g.get(target,'obX',2),g.get(target,'obY',2)-30)
			for field,value,size in (('obAnim',2,1),('obStatus',6,1),('obHeight',9,1),('obWidth',7,1),('jumping',1,1),('obVelY',0x100,2)):
				g.put('v_player',field,value,size)
			for _ in range(12):
				g.run()
				if g.get(target, 'Monitor_IconLive'):break
			else:raise AssertionError(('life monitor did not break',mode,era,kind))
			icon=target+g.s['Monitor_Icon'];g.run(12)
			tile=g.s['ArtTile_Lives_Counter'] if kind==resident else g.s['ArtTile_Monitor_Icons']+next(i for i in range(4) if g.read(g.s['MonitorArt_Tags']+i)==kind)*4
			assert vram(tile,128)==art[kind*128:(kind+1)*128]
			piece=g.get(icon,'obMap',4)
			assert (struct.unpack_from('>H',rom,piece+2)[0]+g.s['ArtTile_Monitor'])&2047==tile
			icon_pose=(g.get(icon,'obX',2)-g.read('Camera_X_pos_copy',2)-8,
				g.get(icon,'obY',2)-g.read('Camera_Y_pos_copy',2)-11,tile)
			g.run()		# VBlank uploads the prepared SAT on the next frame.
			assert icon_pose in sat(), (mode,era,kind,'embedded icon missing from SAT')
			g.video.save(g.output/f'era{era}-mode{mode}-floating-life-{kind}.png')
			g.run(44);assert g.read('v_lives')==before+(2 if kind==8 else 1),(mode,era,kind,'wrong life award')
			assert vram(g.s['ArtTile_Lives_Counter'],128)==portrait
		assert vram(freed,128)==marker,'A former permanent portrait overwrote reclaimed VRAM'
		assert not g.read('v_errortype')
		report.append(dict(mode=mode,era=era,four_distinct_contents=True,selected_hud_portrait=resident,
			opposite_portrait_cached=True,both_life_breaks=True,freed_four_tiles_untouched=True))
	g.close();return report


def main():
	p=argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom',type=Path,default=ROOT/'s2built.bin');p.add_argument('--listing',type=Path,default=ROOT/'md-main.lst')
	p.add_argument('--core',type=Path);p.add_argument('--system-directory',type=Path);p.add_argument('--pal',action='store_true')
	p.add_argument('--zone',type=int,choices=range(16),default=8,help='Fixture zone (default: Scrap Madness)')
	p.add_argument('--act',type=int,choices=range(4),default=0,help='Zero-based fixture act')
	p.add_argument('--output',type=Path,required=True);args=p.parse_args()
	report=dict(native=native(args),placements=placements())
	if args.core:report['game']=game(args)
	args.output.parent.mkdir(parents=True,exist_ok=True)
	args.output.write_bytes((json.dumps(report,indent=2)+'\n').replace('\n','\r\n').encode());print(json.dumps(report,indent=2))


if __name__=='__main__':main()
