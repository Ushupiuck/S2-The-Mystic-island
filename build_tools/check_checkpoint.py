#!/usr/bin/env python3
"""Verify the merged checkpoint/time pole, art banks, both actors and lifetimes.

Native checks execute the real 68000 states and CD placement-state executor.
Optional core scenes use ordinary PLCs/constructors and inspect the actual SAT.
"""
from pathlib import Path
import argparse
import json
import struct
from native_test_core import Native,UC_M68K_REG_D7
from check_sprite_assets import frames
from check_boss_shared_art import raster
from import_ehz2_pp_background import nemesis
from sprite_palette import remap_pixels

ROOT=Path(__file__).resolve().parents[1]


def native(a):
	m=Native(a.rom,a.listing);rom=a.rom.read_bytes();s=m.s
	pool=list(range(s['v_lvlobjspace'],s['v_lvlobjend'],s['object_size']))
	states=('Obj79','Checkpoint_Main','Checkpoint_WaitBall','Checkpoint_Ball','TimePole_Main','TimePole_Spin','Pole_Active')
	def tick(obj):
		label=next(n for n in states if s[n]==m.get(obj,'code'))
		m.act(label,obj,regs={UC_M68K_REG_D7:0x13572468})
		assert m.cpu.reg_read(UC_M68K_REG_D7)==0x13572468
	def setup(kind=1,handle=1,state=0x80,full=False):
		m.start();root=pool[0]
		for actor in ('v_player','v_player2'):
			m.put(actor,'obX',100,2);m.put(actor,'obY',100,2)
		for field,v,n in (('code',s['Obj79'],4),('obX',240,2),('obY',240,2),('obSubtype',kind,2),('respawn_addr',handle,2)):
			m.put(root,field,v,n)
		m.placement_write(0,state)
		if full:
			for q in pool[1:]:m.put(q,'code',s['Pole_Active'])
		tick(root);return root
	def contact(root,actor):
		m.put(actor,'obX',240,2);m.put(actor,'obY',224,2);tick(root)
	cases=0
	for who in ('v_player','v_player2'):
		for yellow in (0,0x400):
			for handle in (0,1):
				for full in (False,True):
					r=setup(1|yellow,handle,full=full)
					assert m.get(r,'obFrame')==0
					m.write('v_rings',19,2)
					contact(r,who)
					assert m.read('v_lastlamp')==1 and m.read('v_lamp_xpos',2)==240 and m.read('v_lamp_ypos',2)==240
					assert m.placement_read()==(0x81 if handle else 0x80)
					if not full:
						child=m.get(r,'Pole_child',2)|0xFF0000;assert child and m.get(child,'Pole_child',2)==r&65535
						positions=set()
						for _ in range(64):
							assert m.get(child,'obFrame')==4
							tick(r);tick(child);positions.add((m.get(child,'obX',2),m.get(child,'obY',2)))
						assert not m.get(child,'code') and len(positions)>=24
						visible = positions - {(0,0)}
						assert min(y for x,y in visible) == 240-32
						assert max(y for x,y in visible) == 240-16
						assert {(240-8,240-24),(240+8,240-24)} <= visible
					assert m.get(r,'code')==s['Pole_Active']
					for _ in range(8):
						assert m.get(r,'obFrame')==1
						tick(r)
					cases+=1
	# A consumed sign is still visible but cannot arm another trip or touch any
	# of the existing checkpoint snapshot, even in a different era.
	for era in range(4):
		for kind,direction,base in ((0x100,255,6),(0x200,1,8)):
			for who in ('v_player','v_player2'):
				for handle in (0,1):
					r=setup(kind,handle);m.write('Current_Timezone',era)
					m.write('v_lastlamp',5);m.write('v_lamp_xpos',0x9876,2);m.write('v_lamp_time',0x12345678,4)
					contact(r,who)
					assert m.read('TimeWarp_Direction')==direction and m.get(r,'code')==s['TimePole_Spin']
					seen={m.get(r,'obFrame')}
					for _ in range(60):tick(r);seen.add(m.get(r,'obFrame'))
					assert seen=={base,base+1,10,11} and m.get(r,'code')==s['Pole_Active']
					assert m.read('v_lastlamp')==5 and m.read('v_lamp_xpos',2)==0x9876 and m.read('v_lamp_time',4)==0x12345678
					m.write('TimeWarp_Direction',0);tick(r);assert m.read('TimeWarp_Direction')==0
					assert m.placement_read()==(0x81 if handle else 0x80);cases+=1
	for kind,frame in ((1,1),(0x401,1),(0x100,7),(0x200,9)):
		r=setup(kind,state=0x81);assert m.get(r,'obFrame')==frame
		assert m.get(r,'code')==s['Pole_Active']
		assert not m.read('TimeWarp_Direction')
		m.act('UnloadObject',r);assert m.placement_read()==1;cases+=1
	# Every proximity boundary and both independent actor paths. The other actor
	# is kept far away so the result cannot borrow that actor's state.
	for who in ('v_player','v_player2'):
		for kind,half in ((1,8),(0x100,22)):
			for dx in (-half-1,-half,half-1,half):
				for dy in (-65,-64,39,40):
					r=setup(kind);m.put(who,'obX',240+dx,2);m.put(who,'obY',240+dy,2);tick(r)
					hit=-half<=dx<half and -64<=dy<40
					assert bool(m.placement_read()&1)==hit,(kind,who,dx,dy);cases+=1
		for layer in (12,14):
			for required in (12,14):
				r=setup(0x1100|(0x800 if required==14 else 0));m.put(who,'obTopSolidBit',layer)
				contact(r,who);assert bool(m.read('TimeWarp_Direction'))==(layer==required);cases+=1
		for blocked in ('dead','empty','locked','debug','global'):
			r=setup(0x100)
			if blocked=='dead':m.put(who,'obRoutine',6)
			elif blocked=='empty':m.put(who,'code',0)
			elif blocked=='locked':m.put(who,'obControl',0x80)
			elif blocked=='debug':m.write('Debug_placement_mode',1,2)
			else:m.write('f_playerctrl',0x80)
			contact(r,who);assert not m.read('TimeWarp_Direction');cases+=1
	# Reused slots are never adopted as the old parent or ball.
	r=setup();contact(r,'v_player');child=m.get(r,'Pole_child',2)|0xFF0000
	m.put(child,'code',s['Ring']);tick(r);assert m.get(child,'code')==s['Ring'] and m.get(r,'code')==s['Pole_Active'] and m.get(r,'obFrame')==1
	r=setup();contact(r,'v_player');child=m.get(r,'Pole_child',2)|0xFF0000
	m.put(r,'code',s['Ring']);tick(child);assert not m.get(child,'code') and m.get(r,'code')==s['Ring']
	r=setup();contact(r,'v_player');child=m.get(r,'Pole_child',2)|0xFF0000
	m.put(r,'Pole_child',pool[-1]&65535,2);tick(child);assert not m.get(child,'code')
	# The runtime absolute-word maps and compact editor maps render the same
	# pixels, including mirrors, with the genuine loaded common/act banks.
	raw=(ROOT/'art/uncompressed/Checkpoint.unc').read_bytes()
	atlas=(ROOT/'art/uncompressed/MMZ1 Sprite Atlas.unc').read_bytes()
	assert nemesis(rom[s['Nem_Lamppost']:])==raw
	assert s['ArtTile_CheckpointYellow']==s['ArtTile_Lamppost']+10
	assert s['ArtTile_Lamppost']+12==s['ArtTile_CheckpointStars']
	assert s['ArtTile_CheckpointStars']+4==s['ArtTile_Shield_2']
	assert s['ArtTile_Shield_2_End']-s['ArtTile_Shield_2']==s['ArtTile_Shield_End']-s['ArtTile_Shield']==32
	assert raw[320:]==remap_pixels(raw[256:320], tuple(7 if i==5 else i for i in range(16)))
	editor=nemesis((ROOT/'art/nemesis/Checkpoint editor.nem').read_bytes())
	rows=frames(rom,s['Map_Obj79'],14)
	for i,row in enumerate(frames((ROOT/'mappings/sprite/Checkpoint editor.bin').read_bytes())):
		actual=raster(rows[i],[(s['ArtTile_Lamppost'],raw),(s['ArtTile_MMZ_Atlas'],atlas)])
		assert actual==raster(row,[(0,editor)]),(i,'bank crossing changed visible art')
		assert all((w&0x1800)==(v&0x1800) for (_,_,w,_),(_,_,v,_) in zip(rows[i],row))
	return dict(behavior_cases=cases,orbit_updates=512,recycled_slots=True,mapping_frames=14,atlas_tiles=477)


def game(a):
	from genesis_test_core import Genesis
	from check_object_course import boot_level
	from check_companion_followup import isolate,place,spawn
	g=Genesis(a.core,a.rom,a.listing,a.output.parent/('poles-pal' if a.pal else 'poles-ntsc'),a.pal,system_directory=a.system_directory)
	initial=g.save();report=[]
	def run(n):
		for _ in range(n):
			g.run();assert not g.read('v_errortype'),('CPU exception',g.frame)
	def vram(tile,count):return bytes(g.vram[(tile*32+i)^1] for i in range(count*32))
	for zone,era,mode in ((15,0,0),(15,1,0),(15,2,0),(15,3,0),(0,0,2)):
		g.restore(initial);boot_level(g,zone=zone,timezone=era,player=mode);isolate(g)
		g.placement_write(0,int.from_bytes(b'\x80'*g.placement_capacity(),'big'),g.placement_capacity())
		for actor in ('v_player','v_player2'):
			place(g,actor,500,520);g.put(actor,'obControl',0x81)
		g.write('Camera_X_pos',440,2);g.write('Camera_X_pos_coarse_back',256,2);g.write('Camera_Y_pos',424,2)
		for field in ('Camera_Min_Y_pos','Camera_Max_Y_pos','Camera_Max_Y_pos_target'):g.write(field,424,2)
		master=(ROOT/'art/uncompressed/Checkpoint.unc').read_bytes()
		assert vram(g.s['ArtTile_Lamppost'],12)==master
		blue=spawn(g,'Obj79',440,600,7);red=spawn(g,'Obj79',492,600,1);yellow=spawn(g,'Obj79',544,600,0x402)
		past=future=None
		if zone==15:
			past=spawn(g,'Obj79',596,600,0x100);future=spawn(g,'Obj79',648,600,0x200)
			atlas=(ROOT/'art/uncompressed/MMZ1 Sprite Atlas.unc').read_bytes()
			assert vram(g.s['ArtTile_TimePostHeads'],22)==atlas[432*32:454*32]
		run(4)
		for post,rings in ((red,19),(yellow,20)):
			g.write('v_rings',rings,2)
			place(g,'v_player',g.get(post,'obX',2),584);g.put('v_player','obControl',1);run(3)
			place(g,'v_player',500,520);g.put('v_player','obControl',0x81);run(70)
		assert g.get(blue,'obFrame')==0 and all(g.get(post,'code')==g.s['Pole_Active'] for post in (red,yellow))
		group=g.get(yellow,'Checkpoint_StarGroup',2)
		assert g.get(group,'code')==g.s['Checkpoint_Stars'] and not g.get(red,'Checkpoint_StarGroup',2)
		g.video.save(g.output/('heads-era%d-zone%d.png'%(era,zone)))
		# Verify the actual hardware SAT includes each selected head, not just an
		# SST frame which can be one video frame ahead of the displayed image.
		expected={g.s['ArtTile_Lamppost']+6,g.s['ArtTile_Lamppost']+8,g.s['ArtTile_CheckpointYellow']}
		if past:expected|={g.s['ArtTile_TimePostHeads'],g.s['ArtTile_TimePostHeads']+8}
		visible=set()
		colors = [set(), set()]
		for _ in range(30):
			link=0
			for __ in range(80):
				words=[int.from_bytes(bytes(g.vram[(g.s['vram_sprites']+link*8+j+k)^1] for k in range(2)),'big') for j in (0,2,4,6)]
				visible.add(words[2]&2047);link=words[1]&127
				if not link:break
			for post, seen in zip((red,yellow),colors):
				seen.add(g.get(post,'obFrame'))
			if expected<=visible and colors==[{1},{1,2}]:break
			run(1)
		else:raise AssertionError(('head art missing from SAT',zone,era,expected,visible, (g.read('Camera_X_pos',2),g.read('Camera_Y_pos',2)), [{f:g.get(q,f,n) for f,n in (('code',4),('obX',2),('obY',2),('obFrame',1),('obRender',1),('obGfx',2),('obMap',4),('width_pixels',1),('height_pixels',1),('obPriority',2))} for q in (blue,red,yellow,past,future) if q]))
		run(0x200-g.get(group,'StarpostStars_age',2))
		assert g.get(group,'code')==g.s['Checkpoint_Stars']
		run(1)
		assert not g.get(group,'code') and not g.get(yellow,'Checkpoint_StarGroup',2)
		for _ in range(8):
			assert g.get(yellow,'obFrame')==1 and g.get(red,'obFrame')==1
			run(1)
		g.video.save(g.output/('portal-closed-era%d-zone%d.png'%(era,zone)))
		if past:
			checkpoint=(g.read('v_lastlamp'),g.read('v_lamp_xpos',2),g.read('v_lamp_time',4))
			for who,post,direction in (('v_player',past,255),('v_player2',future,1)):
				place(g,who,g.get(post,'obX',2),584);g.put(who,'obControl',1);run(3)
				assert g.read('TimeWarp_Direction')==direction,(zone,era,who)
				place(g,who,500,520);g.put(who,'obControl',0x81);run(65)
				assert (g.read('v_lastlamp'),g.read('v_lamp_xpos',2),g.read('v_lamp_time',4))==checkpoint
				assert g.get(post,'code')==g.s['Pole_Active']
			g.video.save(g.output/('consumed-era%d.png'%era))
		report.append(dict(zone=zone,era=era,player_mode=mode,actual_sat_heads=True,portal_timeout_red=True))
	g.close();return report



def time_warp_native(a):
	m = Native(a.rom, a.listing)
	s = m.s
	cases = 0
	for era, direction, good_future, target in (
		(0, -1, 0, 2), (0, 1, 0, 4), (0, 1, 1, 3), (1, 1, 0, 1),
		(2, -1, 1, 1), (3, -1, 0, 1), (1, -1, 0, 0), (3, 1, 0, 0),
	):
		m.start()
		m.write('f_timecount', 1)
		m.write('Current_Timezone', era)
		m.write('TimeWarp_Direction', direction & 255)
		m.write('TimeWarp_Frames', s['TimeWarp_CommitFrames'] - 1)
		m.write('TimeWarp_GoodFuture', good_future)
		m.put('v_player', 'obInertia', -s['TimeWarp_MinSpeed'] & 65535, 2)
		m.act('TimeWarp_Tick')
		assert m.read('TimeWarp_Target') == target, (era, direction, good_future, target)
		if target:
			assert m.read('TimeWarp_ResumeX', 2) == m.get('v_player', 'obX', 2)
			assert m.read('TimeWarp_ResumeY', 2) == m.get('v_player', 'obY', 2)
		else:
			assert m.read('TimeWarp_Direction') == m.read('TimeWarp_Frames') == 0
		cases += 1
	for frames, remaining in ((89, 1), (90, 0)):
		m.start()
		m.write('f_timecount', 1)
		m.write('TimeWarp_Direction', 1)
		m.write('TimeWarp_Frames', frames)
		m.put('v_player', 'obInertia', s['TimeWarp_MinSpeed'] - 1, 2)
		m.act('TimeWarp_Tick')
		assert (m.read('TimeWarp_Frames'), m.read('TimeWarp_Direction')) == (0, remaining)
		cases += 1
	return cases


def time_warp_game(a):
	"""Check resident art after cold entry and real cardless era reloads."""
	from check_companion_followup import place
	from check_object_course import boot_level, objects
	from check_rising_crushers import seek
	from convert_s1_ss_background import kosinski_plus_decode
	from genesis_test_core import Genesis

	g = Genesis(a.core, a.rom, a.listing, a.output.with_suffix('')/'travel', a.pal,
		system_directory=a.system_directory)
	n = Native(a.rom, a.listing)
	s, rom, expected = g.s, a.rom.read_bytes(), {}
	cold, stages, report = g.save(), {}, []
	module_sources = {value for name, value in s.items() if name.startswith('Kospm_')}

	def banks(act, era):
		if (act, era) in expected:
			return expected[act, era]
		n.start()
		n.write('Current_ZoneAndAct', (s['id_MMZ']<<8)|act, 2)
		n.write('Current_Timezone', era)
		n.act('LoadLevelPrimaryPLC')
		queue_size = s['v_plc_buffer_only_end']-s['v_plc_buffer']
		requests = [(source, destination) for source, destination in struct.iter_unpack('>IH',
			n.cpu.mem_read(s['v_plc_buffer'] & 0xFFFFFF, queue_size)) if source]
		module_index = s['KosMLoadCues']
		act_index = s['id_MMZ']*s['ActsPerZone']+act
		act_list = module_index + struct.unpack_from('>h', rom, module_index+act_index*2)[0]
		animal_id = struct.unpack_from('>H', rom, s['Card_AnimalPLC']+s['id_MMZ']*2)[0]
		animal_list = s['ArtLoadCues'] + (struct.unpack_from('>H', rom,
			s['ArtLoadCues']+animal_id*2)[0] & ~s['PLCKos_IndexFlag'])
		for base in (s['PLC_Main'], act_list, s[f'PLC_LVF{act+1}_Extra'], s['PLC_Explode'], animal_list):
			count = struct.unpack_from('>h', rom, base)[0]+1
			requests.extend(struct.iter_unpack('>IH', rom[base+2:base+2+count*6]))
		result = []
		for source, destination in requests:
			source &= 0xFFFFFF
			if source in module_sources:
				size = struct.unpack_from('>H', rom, source)[0]
				data, offset = bytearray(), source+2
				while len(data) < size:
					module, offset = kosinski_plus_decode(rom, offset)
					data.extend(module)
				assert len(data) == size
				data = bytes(data)
			else:
				data = nemesis(rom[source:])
			result.append((source, destination, data))
		expected[act, era] = result
		return result

	def settle(era):
		for _ in range(1800):
			g.run()
			assert not g.read('v_errortype'), ('era reload exception', era)
			if (g.read('Current_Timezone') == era and not g.read('TimeWarp_Target')
					and g.read('v_gamemode', 2) == s['Level']):
				g.put('v_player', 'obControl', 0x81)
				g.put('v_player2', 'obControl', 0x81)
				if not any(g.read(name, size) for name, size in (
						('v_plc_buffer', 4), ('Kos_modules_left', 2), ('MCD_KosDMAWords', 2),
						('v_plc_framepatternsleft', 2), ('MCD_PLCPrepared', 2))):
					g.run(2)
					return
		raise AssertionError(('Era art did not finish', era))

	def check(act, era, case):
		for source, destination, data in banks(act, era):
			actual = bytes(g.vram[(destination+i)^1] for i in range(len(data)))
			assert actual == data, (case, hex(source), hex(destination), 'resident art differs')
		report.append(dict(case=case, act=act+1, era=era, banks=len(banks(act, era))))
		print(report[-1], flush=True)

	def poison(act, era):
		for _, destination, data in banks(act, era):
			for i in range(len(data)):
				g.vram[(destination+i)^1] = 0xA5

	try:
		for act in (0, 1):
			for era in range(4):
				g.restore(cold)
				boot_level(g, zone=s['id_MMZ'], act=act, timezone=era)
				settle(era)
				check(act, era, 'cold entry')
				stages[act, era] = g.save()
			for era, direction, good_future, target in (
					(0, -1, 0, 1), (0, 1, 0, 3), (0, 1, 1, 2),
					(1, 1, 0, 0), (2, -1, 1, 0), (3, -1, 0, 0)):
				g.restore(stages[act, era])
				poison(act, era)
				g.put('v_player2', 'code', 0)
				g.put('v_player', 'obControl', 0)
				g.put('v_player', 'obInertia', 0x800, 2)
				g.put('v_player', 'obStatus', 2)
				g.write('TimeWarp_Direction', direction & 255)
				g.write('TimeWarp_GoodFuture', good_future)
				g.write('TimeWarp_Frames', s['TimeWarp_CommitFrames']-1)
				# The final charge update, destination selection and reload run in ROM.
				settle(target)
				check(act, target, f'travel {era}->{target}')

		# Reproduce the authored Present future post and the nearby running wheel.
		g.restore(stages[1, 0])
		g.put('v_player2', 'code', 0)
		seek(g, 152, 0x2E8)
		place(g, 'v_player', 0x11, 0x2E8)
		g.put('v_player', 'obControl', 1)
		g.run(6)
		assert g.read('TimeWarp_Direction') == 1, 'Authored future post did not arm'
		seek(g, 0x170, 0x2D0)
		place(g, 'v_player', 0x170, 0x2D0-96)
		g.put('v_player', 'flashtime', 1800, 2)
		g.buttons = {7}
		disc = next(slot for slot in objects(g, 0xA1) if
			g.get(slot, 'SMZ_disc_origX', 2) == 0x170 and g.get(slot, 'SMZ_disc_origY', 2) == 0x2D0)
		ridden = poisoned = False
		for _ in range(1800):
			g.run()
			assert not g.read('v_errortype')
			ridden |= bool(g.get(disc, 'SMZ_disc_sonic_attached'))
			if g.read('TimeWarp_Frames') >= 200 and not poisoned:
				poison(1, 0)
				poisoned = True
			if g.read('TimeWarp_Target'):
				g.buttons = set()
				break
		else:
			raise AssertionError('Wheel did not complete the future charge')
		assert ridden and poisoned
		settle(3)
		check(1, 3, 'authored future post and wheel')
		g.video.save(g.output/'wheel-bad-future-arrival.png')
		return report
	finally:
		g.close()


def main():
	p=argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom',type=Path,default=ROOT/'s2built.bin');p.add_argument('--listing',type=Path,default=ROOT/'md-main.lst')
	p.add_argument('--core',type=Path);p.add_argument('--system-directory',type=Path);p.add_argument('--pal',action='store_true')
	p.add_argument('--output',type=Path,required=True);a=p.parse_args()
	report={'native':native(a), 'time_warp_cases':time_warp_native(a)}
	if a.core:
		report['game']=game(a)
		report['time_warp_game']=time_warp_game(a)
	a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))


if __name__=='__main__':main()
