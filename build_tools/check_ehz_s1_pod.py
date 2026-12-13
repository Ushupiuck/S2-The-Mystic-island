#!/usr/bin/env python3
"""Exercise the S1-pod EHZ boss in real Mode 1 gameplay.

Arena/player placement is staged. Eight hits use actual rolling collisions;
entry, terrain driving, hop, ignition, escape and capsule use normal game code.
"""
from pathlib import Path
import argparse,json,struct
from PIL import Image
from check_boss_shared_art import raster,unpack,face_banks
from check_sprite_assets import frames
from check_ehz_boss import symbols
from check_ehz_boss_palette import environment,LivePalette
ROOT=Path(__file__).resolve().parents[1]


def check_art(rom,s):
	for old,new,n in (('Map_Eggman','Map_EHZBoss_Vehicle',1),('Map_GHZBoss_Cockpit','Map_EHZBoss_Cockpit',s['BossFace_FrameCount'])):
		for pose,(original,adapted) in enumerate(zip(frames(rom,s[old],n),frames(rom,s[new],n))):
			banks=face_banks(rom,s,pose)
			expected={(x,y-4):c for (x,y),c in raster(original,banks,s['ArtTile_Eggman']).items()}
			assert raster(adapted,banks,s['ArtTile_Eggman'])==expected,(old,new)
	plc=s['PLC_Boss']
	n=struct.unpack_from('>H',rom,plc)[0]+1
	entries=[struct.unpack_from('>IH',rom,plc+2+6*i) for i in range(n)]
	assert (s['Kospm_OldEggPod'],s['ArtTile_Eggman']*32) in entries
	assert not {'Kospm_EggPod','Kospm_EggChopper','Map_EHZBoss_Propeller'} & s.keys()


def save_gif(images,path,stride=2,pal=False):
	if not images:
		return
	colors=sorted({c for im in images for c in im.get_flattened_data()})
	assert len(colors)<=256,len(colors)
	p=Image.new('P',(1,1))
	flat=[v for c in colors for v in c]
	p.putpalette(flat+[0]*(768-len(flat)))
	indexed=[im.quantize(palette=p,dither=Image.Dither.NONE) for im in images]
	tick_ms=1000*stride/(50 if pal else 60)
	durations=[round((i+1)*tick_ms/10)*10-round(i*tick_ms/10)*10 for i in range(len(indexed))]
	indexed[0].save(path,save_all=True,append_images=indexed[1:],duration=durations,loop=0,optimize=False,disposal=2)


def flower_priority(g,car,rom):
	"""Render the real chassis over a real flower, using low priority as a control."""
	from check_companion_followup import isolate,spawn
	s=g.s;original=g.save()
	fields={name:g.get(car,name,size) for name,size in
		(('obMap',4),('obGfx',2),('obFrame',1),('width_pixels',1),('height_pixels',1))}
	assert fields['obGfx']&0x8000, 'Chassis is behind high-priority foreground foliage'
	try:
		camx,camy=g.read('Camera_X_pos',2),g.read('Camera_Y_pos',2)
		isolate(g)
		for player in ('v_player','v_player2'):g.put(player,'code',0)
		g.write('Dynamic_Resize_Routine',0);g.write('f_timecount',0)
		for name,value in (('Camera_Min_X_pos',camx),('Camera_Max_X_pos',camx),('Camera_Max_X_pos_target',camx),
			('Camera_Min_Y_pos',camy),('Camera_Max_Y_pos',camy),('Camera_Max_Y_pos_target',camy)):
			g.write(name,value,2)
		g.run(4);base=g.save();g.run(3);background=g.video.copy()
		flowers=[]
		for y in range(140,194):
			for x in range(24,296):
				r,green,b=background.getpixel((x,y))
				if r>160 and r>green+50 and r>b+20 and b>32:flowers.append((x,y))
		assert flowers, 'No real flower pixels found for the priority scene'
		flowers.sort(key=lambda point:abs(point[0]-160)+abs(point[1]-172))
		pixels=raster(frames(rom,fields['obMap'],8)[fields['obFrame']],
			[(s['ArtTile_ArtNem_EHZBoss'],unpack(rom,s['Kospm_EHZ_Boss']))],s['ArtTile_ArtNem_EHZBoss'])
		white=[point for point,(_,color) in pixels.items() if color==6]
		px,py=min(white,key=lambda point:abs(point[0])+abs(point[1]+8))
		checks=[]
		for flip in (0,1):
			for flower in flowers[:24]:
				samples=[];images=[]
				for gfx in (fields['obGfx']&0x7FFF,fields['obGfx']):
					g.restore(base)
					actor=spawn(g,'DisplaySprite',camx+flower[0]-(-px-1 if flip else px),camy+flower[1]-py)
					for name,value,size in (('obMap',fields['obMap'],4),('obGfx',gfx,2),('obFrame',fields['obFrame'],1),
						('width_pixels',fields['width_pixels'],1),('height_pixels',fields['height_pixels'],1),
						('obPriority',0x180,2),('obRender',4|flip,1),('obStatus',flip,1)):
						g.put(actor,name,value,size)
					g.run(3);samples.append(g.video.getpixel(flower));images.append(g.video.copy())
				if samples[0]==background.getpixel(flower):
					assert min(samples[1])>=224 and samples[1]!=samples[0], ('Flower still covers the chassis',flip,flower,samples)
					for label,im in zip(('low','high'),images):im.save(g.output/f'flower-priority-facing{flip}-{label}.png')
					checks.append(flip);break
			else:raise AssertionError(('Priority control did not overlap high-priority flowers',flip))
		return {'facings':checks,'foreground_flower_samples':len(checks),'chassis_in_front':True}
	finally:
		g.restore(original)


def live(a,act):
	from genesis_test_core import Genesis
	from check_object_course import boot_level,objects
	from check_companion_followup import isolate,place,spawn
	out=a.output/f'ehz{act+1}'
	out.mkdir(parents=True,exist_ok=True)
	g=Genesis(a.core,a.rom,a.listing,out,a.pal,system_directory=a.system_directory)
	s=g.s
	pilot=getattr(a,'pilot',0)
	palette_monitor=None
	pilot_poses=set()
	attachment_frames=set()
	rom=a.rom.read_bytes()
	boot_level(g,zone=s['id_EHZ'],act=act,player=a.player)
	def vram(first, count):
		return bytes(g.vram[(first*32+i)^1] for i in range(count*32))
	monitor_tiles = s['ArtTile_Monitor_End']-s['ArtTile_Monitor']
	monitor_art = vram(s['ArtTile_Monitor'],monitor_tiles)
	assert monitor_art[:24*32] == unpack(rom,s['Kospm_MonitorBodies'])
	isolate(g)
	g.put('v_player2','code',0)
	for name,value in (
		('Camera_X_pos',s['EHZBoss_CameraLeft']),
		('Camera_Y_pos',s['EHZBoss_CameraY']),
		('Camera_Min_X_pos',s['EHZBoss_CameraLeft']),
		('Camera_Max_X_pos',s['EHZBoss_CameraFightRight']),
		('Camera_Min_Y_pos',s['EHZBoss_CameraY']),
		('Camera_Max_Y_pos',s['EHZBoss_CameraY']),
		('Camera_Max_Y_pos_target',s['EHZBoss_CameraY']),
	):
		g.write(name,value,2)
	g.write('Screen_redraw_flag',1)
	g.write('Dynamic_Resize_Routine',6 if act else 0)
	if act==0:
		# This otherwise-unplaced Act-1 boss fixture must suppress the ordinary
		# end-of-act signpost loader, which would lower Min_X below the arena.
		g.write('f_timecount',0)
	def park():
		place(g,'v_player',s['EHZBoss_LandingX']-64,s['EHZBoss_LandingY']-30,False)
		g.put('v_player','obControl',0x81)
		g.hold_flash('v_player', 6000)
	def valid():
		assert vram(s['ArtTile_Monitor'],monitor_tiles) == monitor_art, 'Boss/capsule PLC replaced monitor art'
		if palette_monitor is not None:
			palette_monitor.sample()
			if g.get(body,'code')==s['EHZBoss'] and g.get(body,'obRoutine')==2:
				heads=[p for p in objects(g,0x55) if g.get(p,'obRoutine')==14]
				assert len(heads)==1,('Missing or duplicate cockpit',g.frame,heads)
				head=heads[0]
				for field in ('obX','obY'):
					assert g.get(head,field,2)==g.get(body,field,2),('Pilot detached during movement',g.frame,field)
				assert g.get(head,'obRender')&1==g.get(body,'obStatus')&1,('Pilot facing lags behind pod',g.frame)
				pilot_poses.add(g.get(head,'obFrame'))
				attachment_frames.add(g.frame)
		assert not g.read('v_errortype'),hex(g.core.m68k_get_reg(16))
		assert g.read('v_gamemode',2)==s['Level']
		assert g.get('v_player','obRoutine')<6, ('Player died',g.frame,g.get('v_player','obX',2),g.get('v_player','obY',2),g.read('Camera_Y_pos',2),g.read('Camera_Max_Y_pos',2),[(p,g.get(p,'obRoutine'),g.get(p,'obY',2)) for p in objects(g,0x55)])
		assert not any(g.get(p,'obRoutine') in (4,12) for p in objects(g,0x55)),'Rotor child exists'
	park()
	g.run(120)
	valid()
	assert not g.read('v_plc_buffer',4)
	plc=s['PLC_Boss']
	n=struct.unpack_from('>H',rom,plc)[0]+1
	payload=bytearray(rom[plc+2:plc+2+n*6]+bytes(6))
	for i in range(n):
		payload[6*i]|=0x80
	for i,v in enumerate(payload):
		g.write(s['v_plc_buffer']+i,v)
	for _ in range(600):
		g.run()
		valid()
		if not g.read('v_plc_buffer',4) and not g.read('v_plc_patternsleft',2):
			break
	else:
		raise AssertionError('Boss PLC did not finish')
	for label,base in (
		('Kospm_OldEggPod','ArtTile_Eggman'),
		('Kospm_EHZ_Boss','ArtTile_ArtNem_EHZBoss'),
		('Kospm_Exhaust','ArtTile_Eggman_Exhaust'),
	):
		raw=unpack(rom,s[label])
		assert bytes(g.vram[(s[base]*32+i)^1] for i in range(len(raw)))==raw,label
	environment_report=environment(g)
	body=spawn(g,'EHZBoss',s['EHZBoss_LandingX'],s['EHZBoss_LandingY']+8,pilot)
	palette_monitor=LivePalette(g,body,act)
	entry=[]
	entry_flames=set()
	cycles=set()
	for tick in range(500):
		g.run()
		valid()
		cycles.add(tuple(g.read(s['v_palette']+0x24+2*i,2) for i in range(4)))
		flames=[p for p in objects(g,0x55) if g.get(p,'obRoutine')==16]
		if tick>2 and g.get(body,'EHZBoss_phase')==0:
			assert len(flames)==1
			entry_flames.add(g.get(flames[0],'obFrame'))
			assert g.get(flames[0],'obX',2)==g.get(body,'obX',2)+34
			assert g.get(flames[0],'obY',2)==g.get(body,'obY',2)-4
		if tick%2==0:
			entry.append(g.video.copy())
		if g.get(body,'EHZBoss_phase')==4:
			break
	else:
		raise AssertionError('Boss did not dock')
	assert entry_flames=={0,1},entry_flames
	assert len(cycles)>1,'EHZ animated palette stopped'
	face=next(p for p in objects(g,0x55) if g.get(p,'obRoutine')==14)
	flame=next(p for p in objects(g,0x55) if g.get(p,'obRoutine')==16)
	assert g.get(flame,'obFrame')==4,'Flame stayed on while docked'
	assert all(g.get(part,'obGfx',2)&0x8000 for part in objects(g,0x55)), 'A boss part can be covered by foreground flowers'
	g.run(4)
	g.video.save(out/'docked.png')
	save_gif(entry,out/'landing.gif',pal=a.pal)
	from check_boss_shared_art import live_gallery
	live_gallery(g,a,act)
	if act==0:
		# Act 1 has no authored EHZ fight arena. Its fixture verifies entry,
		# docking, palette animation and every pose/facing; Act 2 owns the fight.
		g.close()
		return {'act':1,'pilot':pilot,'attachment_frames':len(attachment_frames),'pilot_poses':sorted(pilot_poses),'landing_and_docking':True,'poses_and_facings':22,'animated_palette_phases':len(cycles),'no_rotor':True,'authored_fight':False,'environment':environment_report,'palette':palette_monitor.report()}
	facings=set()
	drive=[]
	for tick in range(750):
		g.run()
		valid()
		flip=g.get(body,'obStatus')&1
		facings.add(flip)
		car=next(p for p in objects(g,0x55) if g.get(p,'obRoutine')==6)
		assert g.get(car,'obY',2)==g.get(body,'obY',2)+8
		assert g.get(flame,'obFrame')==4
		if tick%4==0:
			drive.append(g.video.copy())
		if 30<=g.get(body,'obX',2)-g.read('Camera_X_pos',2)<=290:
			g.video.save(out/f'drive-facing{flip}.png')
	assert facings=={0,1}
	save_gif(drive,out/'driving.gif',stride=4,pal=a.pal)
	flower_report=flower_priority(g,car,rom)
	hits=[]
	score=g.read('v_score',4)
	normal=g.read(s['v_palette']+0x22,2)
	for hit in range(8):
		for _ in range(400):
			if 32<=g.get(body,'obX',2)-g.read('Camera_X_pos',2)<=288:
				break
			g.run()
			valid()
		hp=g.get(body,'obColProp')
		for field,value,size in (
			('obControl',0,1),
			('obX',g.get(body,'obX',2),2),
			('obY',g.get(body,'obY',2)-24,2),
			('obVelX',0,2),
			('obVelY',0x300,2),
			('obInertia',0,2),
			('obStatus',6,1),
			('obHeight',14,1),
			('obWidth',7,1),
			('obAnim',s['AniIDSonAni_Roll'],1),
		):
			g.put('v_player',field,value,size)
		g.hold_flash('v_player', 6000)
		for _ in range(10):
			g.run()
			valid()
			if g.get(body,'obColProp')==hp-1:
				break
		else:
			raise AssertionError(('Rolling collision missed',hit,hp))
		hits.append(g.get(body,'obColProp'))
		park()
		if hit<7:
			for _ in range(34):
				g.run()
				valid()
			assert g.get(body,'obColType')==15
			assert g.read(s['v_palette']+0x22,2)==normal
	assert hits==list(range(7,-1,-1))
	assert g.read('v_score',4)==score+100
	burst_base = s['ArtTile_BossExplosion']*32
	burst_art = unpack(rom, s['Kospm_BossExplosion'])
	burst_frames = set()
	escape=[]
	hop=[]
	flare=set()
	defeat_faces=set()
	ignition_y=None
	before_hop=None
	lift_x=None
	chassis_y=None
	ignition_screen_y=None
	lift_start_screen_y=None
	pod_gap=None
	for tick in range(800):
		g.run()
		valid()
		bursts = [p for p in objects(g) if g.get(p, 'code') == s['BossExplosion']]
		if bursts:
			assert bytes(g.vram[(burst_base+i)^1] for i in range(len(burst_art))) == burst_art, (tick, 'live burst bank overwritten')
			burst_frames.update(g.get(p, 'obFrame') for p in bursts)
		if g.get(body,'code'):
			phase=g.get(body,'EHZBoss_phase')
			ter=g.get(body,'objoff_30')
			if phase in (6,8) or (phase==10 and ter<4):
				assert g.get(face,'obFrame')==(10 if pilot else 6), ('Expected defeated face',phase,ter)
				defeat_faces.add((phase,ter))
			elif phase==10:
				assert g.get(face,'obAnim')==s['BossFace_Panic'] and g.get(face,'obFrame') in ((10,) if pilot else (0,5))
				defeat_faces.add((phase,ter))
			if phase==10 and ter==2:
				hop.append(g.get(body,'obY',2))
				assert g.get(flame,'obFrame')==4
				if before_hop is None:
					before_hop=g.get(body,'obY',2)
					lift_start_screen_y=before_hop-g.read('Camera_Y_pos_copy',2)
					lift_x=g.get(body,'obX',2)
					chassis_y=g.get(car,'obY',2)
				assert g.get(body,'obX',2)==lift_x and not g.get(body,'obVelX',2), 'Pod moved sideways before ignition'
				assert g.get(car,'obY',2)==chassis_y, 'Chassis rose with the detached pod'
			if phase==10 and ter==4:
				if ignition_y is None:
					ignition_y=g.get(body,'obY',2)
					ignition_screen_y=ignition_y-g.read('Camera_Y_pos_copy',2)
					assert g.get(body,'obX',2)==lift_x and g.get(car,'obY',2)==chassis_y
					pod_pixels=raster(frames(rom,s['Map_EHZBoss_Vehicle'],1)[0],
						[(s['ArtTile_Eggman'],unpack(rom,s['Kospm_OldEggPod']))],s['ArtTile_Eggman'])
					car_pixels=raster(frames(rom,s['Map_EHZBoss_Ground'],8)[g.get(car,'obFrame')],
						[(s['ArtTile_ArtNem_EHZBoss'],unpack(rom,s['Kospm_EHZ_Boss']))],s['ArtTile_ArtNem_EHZBoss'])
					pod_gap=chassis_y+min(y for x,y in car_pixels)-ignition_y-max(y for x,y in pod_pixels)-1
					assert pod_gap>=16, ('Pod left too close to the chassis',pod_gap)
					g.video.save(out/'ignition.png')
				flare.add(g.get(flame,'obFrame'))
				assert g.get(flame,'obX',2)==g.get(body,'obX',2)-34
				assert g.get(flame,'obY',2)==g.get(body,'obY',2)-4
		if tick%2==0:
			escape.append(g.video.copy())
		if not g.get(body,'code'):
			break
	else:
		raise AssertionError('Boss did not leave')
	assert ({7,8,9,10} if pilot else {0,1,4,6})<=pilot_poses,('Missing live pilot poses',pilot_poses)
	assert {6,8} <= {phase for phase,ter in defeat_faces} and {(10,2),(10,4)} <= defeat_faces
	assert before_hop-min(hop)==s['EHZBoss_EscapeHop'],(before_hop,hop)
	# Restoring level art can hold a video frame; each moving update is one pixel.
	steps=[y for i,y in enumerate(hop) if not i or y!=hop[i-1]]
	assert steps==list(range(before_hop,before_hop-s['EHZBoss_EscapeHop']-1,-1)), ('Vertical lift path',hop)
	assert ignition_y==min(hop)
	assert {0,1,2,3}<=flare,flare
	assert burst_frames == set(range(7)), burst_frames
	assert not g.get(face,'code') and not g.get(flame,'code')
	save_gif(escape,out/'escape.gif',pal=a.pal)
	if act==1:
		place(g,'v_player',0x2B50,0x6D0,False)
		g.put('v_player','obControl',1)
		g.run(90)
		buttons=[p for p in objects(g,0x3E) if g.get(p,'obSubtype')==1]
		assert len(buttons)==1
		button=buttons[0]
		for f,v,n in (
			('obControl',0,1),
			('obX',g.get(button,'obX',2),2),
			('obY',g.get(button,'obY',2)-40,2),
			('obVelX',0,2),
			('obVelY',0x100,2),
			('obStatus',2,1),
			('obAnim',0,1),
		):
			g.put('v_player',f,v,n)
		for _ in range(180):
			g.run()
			valid()
			if g.read('Boss_defeated_flag')==2:
				break
		else:
			raise AssertionError('Capsule did not open')
		g.run(4)
		assert any(g.get(p,'code')==s['Flicky'] for p in objects(g))
		from import_ehz2_pp_background import nemesis
		for source, bank in (('Nem_Pig','ArtTile_Animal_1'),('Nem_Flicky','ArtTile_Animal_2')):
			art = nemesis(rom[s[source]:])
			first = s[bank]*32
			assert bytes(g.vram[(first+i)^1] for i in range(len(art))) == art, source
		g.video.save(out/'capsule.png')
		capsule_art = unpack(rom,s['Kospm_Prison'])
		explosion_art = unpack(rom,s['Kospm_Explosion'])
		for _ in range(1200):
			g.run()
			assert not g.read('v_errortype')
			assert vram(s['ArtTile_Monitor'],monitor_tiles) == monitor_art
			if g.get('v_endcard','code') == s['GotThrough']:
				assert not any(g.get(p,'code')==s['Flicky'] for p in objects(g)), 'Results started before the last animal left'
				break
			assert vram(s['ArtTile_Prison_Capsule'],len(capsule_art)//32) == capsule_art
			assert vram(s['ArtTile_Explosion'],len(explosion_art)//32) == explosion_art
		else:
			raise AssertionError('Capsule release did not reach results')
		g.video.save(out/'capsule-results.png')
	g.close()
	return {'act':act+1,'pilot':pilot,'attachment_frames':len(attachment_frames),'pilot_poses':sorted(pilot_poses),'hits':hits,'facings':sorted(facings),'hop_pixels':before_hop-ignition_y,'lift_start_screen_y':lift_start_screen_y,'ignition_screen_y':ignition_screen_y,'pod_chassis_gap':pod_gap,'flower_priority':flower_report,'entry_flame':sorted(entry_flames),'escape_flare':sorted(flare),'animated_palette_phases':len(cycles),'no_rotor':True,'capsule_tested':act==1,'monitor_art_preserved':True,'explosions_preserved_until_last_animal':act==1,'environment':environment_report,'palette':palette_monitor.report()}


def main():
	p=argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom',type=Path,default=ROOT/'s2built.bin')
	p.add_argument('--listing',type=Path,default=ROOT/'md-main.lst')
	p.add_argument('--core',type=Path,required=True)
	p.add_argument('--system-directory',type=Path,required=True)
	p.add_argument('--output',type=Path,required=True)
	p.add_argument('--pal',action='store_true')
	p.add_argument('--player',type=int,default=0)
	p.add_argument('--pilot',type=int,choices=(0,1),default=0,help='Eggman (0) or EggRobo (1), through the real boss constructor')
	p.add_argument('--act',type=int,choices=(0,1))
	a=p.parse_args()
	a.output.mkdir(parents=True,exist_ok=True)
	check_art(a.rom.read_bytes(),symbols(a.listing))
	reports=[]
	for act in ((a.act,) if a.act is not None else (0,1)):
		reports.append(live(a,act))
		print(json.dumps(reports[-1]),flush=True)
	(a.output/'report.json').write_text(json.dumps(reports,indent=2)+'\n')


if __name__=='__main__':
	main()
