#!/usr/bin/env python3
"""Check actual water crossings, streamed art and number cleanup in Genesis Plus GX."""
from pathlib import Path
import argparse,json,struct
from genesis_test_core import Genesis
from check_object_course import boot_level,objects


def labyrinth_chase(g,rom):
	"""Stage the two routes without editing the ship, its children or the event."""
	from check_companion_followup import place,spawn
	from check_music_sequences import current_music
	from import_ehz2_pp_background import nemesis
	s=g.s
	bank=s['ArtTile_Bubbles']*32
	art=nemesis(rom[s['Nem_WaterBubbles']:])
	player='v_player'
	def park(x,y):
		place(g,player,x,y)
		g.put(player,'obControl',1)
		g.put(player,'flashtime',100)
		g.write('Camera_X_pos',x-160,2)
		g.write('Camera_Y_pos',y-96,2)
		g.write('Screen_redraw_flag',1)
	def colors():
		return tuple(g.read(s[k]+0x22,2) for k in ('v_palette','v_palette_water'))

	assert g.read_vram(bank,len(art))==art
	g.put('v_player2','code',0)	# isolate the no-hit route from CPU attacks
	g.write('v_wtr_routine',3)
	park(0x1D80,0x5D0)
	g.run_level_updates(80)
	ship,face,jet=objects(g,0x77)
	assert [g.get(a,'obRoutine') for a in (ship,face,jet)]==[2,4,6]
	assert g.read('f_lockscreen') and g.read('v_waterpos3',2)==0x608
	assert g.get(ship,'obX',2)==0x1E10 and g.get(ship,'obY',2)==0x5C0
	assert g.read_vram(bank,len(art))==art
	ready=g.save()

	# A real growing bubble, underwater with the pod on screen. Collect it
	# while the warning owns the music, then rewind to take both routes.
	for key in ('v_waterpos1','v_waterpos2','v_waterpos3'):g.write(key,0x570,2)
	g.run_level_updates(4)
	g.write('v_air',12,2)
	g.put('v_sonicbubbles','objoff_3C',0,2)
	bubble=spawn(g,'Bubbles',0x1DC8,0x5F4,2)
	g.run_level_updates(66)
	assert current_music(g,rom,g.zram)==s['MusID_Countdown']
	assert g.get(bubble,'bub_inhalable') and g.get(bubble,'obGfx',2)&0x7FF==bank//32
	assert g.read_vram(bank,len(art))==art
	g.video.save(g.output/'chase-bubble.png')
	g.put(player,'obX',g.get(bubble,'obX',2),2)
	g.put(player,'obY',g.get(bubble,'obY',2)+7,2)
	g.run_level_updates()
	assert g.read('v_air',2)==30
	g.run_level_updates(30)
	assert current_music(g,rom,g.zram)==s['MusID_Boss']

	g.restore(ready)
	normal=colors()
	score=g.read('v_score',4)
	for hp in reversed(range(8)):
		place(g,player,g.get(ship,'obX',2),g.get(ship,'obY',2)-24)
		for key,value in (('obStatus',6),('obHeight',14),('obWidth',7),
				('obAnim',s['AniIDSonAni_Roll']),('flashtime',100)):
			g.put(player,key,value)
		g.put(player,'obVelY',0x300,2)
		for _ in range(8):
			g.run_level_updates()
			if g.get(ship,'obColProp')==hp:break
		assert g.get(ship,'obColProp')==hp and not g.get(ship,'obColType')
		park(0x1D94,0x5B0)
		if hp:
			assert colors()==(0xEEE,0xEEE)
			g.run_level_updates(31)
			assert colors()==normal and g.get(ship,'obColType')==15
	assert g.read('v_score',4)==score+100 and g.get(ship,'BLZ_Broken')
	park(0x1EB0,0x11A)
	g.run_level_updates(20)
	assert any(code==s['FieryExplosion'] for _,code in g.live_slots())
	g.run_level_updates(460)
	assert not objects(g,0x77) and not g.read('f_lockscreen')
	assert g.read('v_score',4)==score+100 and colors()==normal

	g.restore(ready)
	park(0x1DA0,0x5D0)
	g.run_level_updates(240)
	assert g.get(ship,'BLZ_Phase')==6
	y=g.get(ship,'BossPod_BaseY',4)
	g.run_level_updates(16)
	assert g.get(ship,'BossPod_BaseY',4)==y	# wait for the leader
	park(0x1EB0,0x90)	# above the departing pod, short of the exit
	g.run_level_updates(820)
	assert g.read('v_waterpos3',2)==0x128 and g.read('v_waterpos2',2)<0x608
	assert g.get(ship,'BLZ_Phase')==10 and g.get(ship,'obColProp')==8
	assert g.read('f_lockscreen') and g.read('v_score',4)==score
	g.video.save(g.output/'chase-exit.png')
	park(0x1EC8,0xF0)
	g.run_level_updates(50)
	assert not g.read('f_lockscreen') and g.get(ship,'BLZ_Phase')==12
	assert g.read('Boss_defeated_flag')==1
	entry=s['MusicList']+2*(s['id_LZ']*s['ActsPerZone']+2)
	assert current_music(g,rom,g.zram)==int.from_bytes(rom[entry:entry+2],'big')
	g.run_level_updates()
	assert g.get(ship,'BLZ_Phase')==14 and not g.get(ship,'obColType')
	g.run_level_updates(100)
	assert not objects(g,0x77)
	assert g.read('Camera_Max_X_pos',2)==g.read('Tails_Max_X_pos',2)==s['boss_lz_end']+1
	assert g.read_vram(bank,len(art))==art
	# Run from the normal exit, then beat the ship to the capsule. A late
	# arrival must never turn the broken body solid during the score tally.
	for early in (False,True):
		if early:g.restore(ready)
		park(0x20D0,0x86)
		g.run_level_updates(24)
		assert len(objects(g,0x3E))==2
		place(g,player,0x20D0,0x86)
		g.run_level_updates(90)
		assert g.read('Boss_defeated_flag')==2
		assert any(code==s['Flicky'] for _,code in g.live_slots())
		if not early:g.video.save(g.output/'chase-capsule.png')
		tally=False
		for _ in range(1800):
			g.run()
			if g.read('Current_ZoneAndAct',2)==s['id_LZ']*256+3:break
			assert g.get(player,'obRoutine')<6 and g.read('Boss_defeated_flag')==2
			if not tally:tally=current_music(g,rom,g.zram)==s['MusID_EndLevel']
		else:raise AssertionError('Labyrinth 3 capsule did not advance to Act 4')
		assert tally


def labyrinth(g,mode,rom):
	"""Use the real slide, then stage air timing and the Act 2 bat encounter."""
	from check_companion_followup import place
	from check_music_sequences import current_music
	from check_sprite_palettes import check_player_line
	from convert_s1_ss_background import moduled_art
	s=g.s
	boot_level(g,zone=s['id_LZ'],act=2,player=mode)
	start=g.save()
	lives=g.read('v_lives')
	g.buttons={7}
	wrapped=False
	for tick in range(520):
		prev=g.get('v_player','obY',2)
		g.run_level_updates()
		y=g.get('v_player','obY',2)
		assert g.get('v_player','obRoutine')<6 and g.read('v_lives')==lives,('waterfall death',tick,y)
		if prev>0x780 and y<0x80:wrapped=True
		if wrapped and y<0x200 and g.read('Camera_Y_pos',2)<0x180 and not g.get('v_player','obStatus')&2:
			break
	else:raise AssertionError('Did not wrap and land on the return slope')
	g.video.save(g.output/'return-slope.png')

	def song():
		return current_music(g,rom,g.zram)

	# Reach the real lock trigger and let the ordinary water/bubble objects
	# start the warning. Vary only the time spent waiting to surface.
	entry=s['MusicList']+2*(s['id_LZ']*s['ActsPerZone']+2)
	results=[]
	for boss,x,water,phase in ((False,0x1790,0x508,2),(True,0x1DA0,0x608,4)):
		g.restore(start)
		g.write('v_wtr_routine',phase)
		for name in ('v_waterpos1','v_waterpos2','v_waterpos3'):g.write(name,water,2)
		place(g,'v_player',x,water+42)
		g.put('v_player','obControl',1)
		g.write('Camera_X_pos',x-160,2)
		g.write('Camera_Y_pos',water+42-96,2)
		g.write('Screen_redraw_flag',1)
		g.run_level_updates(100)
		assert bool(g.read('f_lockscreen'))==boss
		expected=s['MusID_Boss'] if boss else int.from_bytes(rom[entry:entry+2],'big')
		assert song()==expected and g.get('v_player','obStatus')&64
		g.write('v_air',12,2)
		g.put('v_sonicbubbles','objoff_3C',0,2)
		previous=0
		for wait in (1,2,160,700):
			g.run_level_updates(wait-previous)
			previous=wait
			if wait>=160:assert song()==s['MusID_Countdown']
			if wait==160:assert g.zram[s['zSongFM1.PlaybackControl']]&128
			before=g.save()
			air=g.read('v_air',2)
			assert air<12 and g.get('v_player','obRoutine')==2
			g.put('v_player','obY',g.read('v_waterpos1',2)-32,2)
			g.put('v_player','obVelY',0xFA00,2)
			g.run_level_updates()
			assert g.read('v_air',2)==30 and not g.get('v_player','obStatus')&64
			assert g.get('v_splash','code')==s['Splash']
			g.run_level_updates(30)
			assert song()==expected and g.zram[s['zSongFM1.PlaybackControl']]&128,(boss,wait,air,expected,song())
			assert not g.zram[s['zMusicStarting']]
			results.append(dict(boss=boss,updates=wait,air=air,song=song()))
			g.restore(before)

	g.restore(start)
	labyrinth_chase(g,rom)
	g.restore(start)
	g.write('v_gamemode',s['SegaScreen'],2)
	g.run()
	boot_level(g,zone=s['id_LZ'],act=1,player=mode)
	place(g,'v_player',0x159,0x11C)
	g.put('v_player','obControl',1)
	g.put('v_player','flashtime',0xFF)
	g.write('Camera_X_pos',0xB9,2)
	g.write('Camera_Y_pos',0xBC,2)
	g.write('Screen_redraw_flag',1)
	bank=moduled_art(Path(__file__).resolve().parents[1]/'art/moduled kosinski/Enemy Basaran.kospm')
	address=s['Snd_BasaranFlap']
	voice=(address+int.from_bytes(rom[address:address+2],'little'))&0x7FFF|0x8000
	track=s['zSFX_FM5']
	ptr=track+s['zTrack.VoicePtrLow']
	for _ in range(130):
		g.run_level_updates()
		if not g.zram[track]&128 or int.from_bytes(bytes(g.zram[ptr:ptr+2]),'little')!=voice:continue
		assert any(g.get(b,'Basaran_phase')==4 and not g.get(b,'obGfx',2)&0x6000 for b in objects(g,0x62))
		assert g.read_vram(s['ArtTile_Basaran']*32,len(bank))==bank
		check_player_line(g)
		g.video.save(g.output/'basaran.png')
		break
	else:raise AssertionError('Basaran never played its FM5 flap')
	return dict(slide_landing_update=tick+1,music_returns=results,bat_fm5=True,chase=True)



p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--rom',type=Path,required=True);p.add_argument('--listing',type=Path,required=True)
p.add_argument('--core',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
p.add_argument('--pal',action='store_true');p.add_argument('--player',type=int,choices=(0,2),default=0)
p.add_argument('--labyrinth',action='store_true',help='Check the Act 3 waterfall, boss, air music and capsule, plus the Act 2 bat')
p.add_argument('--course',action='store_true');p.add_argument('--companion',action='store_true')
p.add_argument('--system-directory',type=Path,help='Optional BIOS directory for Mode 1 checks')
args=p.parse_args();pal=args.pal;mode=args.player;course=args.course
assert not args.companion or mode==0
player='v_player2' if args.companion else 'v_player'
splash='v_tsplash' if args.companion else 'v_splash'
breath='v_tailsbubbles' if args.companion else 'v_sonicbubbles'
bank=0xFE00 if args.companion else 0xFC00
label='Companion Tails' if args.companion else ('Tails' if mode else 'Sonic')
g=Genesis(args.core,args.rom,args.listing,args.output,pal,system_directory=args.system_directory)
if args.labyrinth:
	if args.companion or course:p.error('Use --labyrinth separately from --companion and --course')
	report=labyrinth(g,mode,args.rom.read_bytes())
	g.close()
	(args.output/'report.json').write_text(json.dumps(report,indent=2)+'\n')
	print(report)
	raise SystemExit
boot_level(g,item=10 if course else 6,player=mode)
if not args.companion:g.put('v_player2','layout_id',0)
rom=args.rom.read_bytes()
def vram(a,n):return bytes(g.vram[(a+i)^1] for i in range(n))
def bank_sprites():
    return [i for i in range(g.read('v_spritecount')) if bank//32<=g.read(g.s['Sprite_Table']+i*8+4,2)&0x7FF<bank//32+16]
def actor(a):return {f:g.get(a,f,n) for f,n in [('code',4),('obFrame',1),('obRoutine',1),('obX',2),('obY',2),('obGfx',2),('obStatus',1)]}
def number_actors():return [a for a in range(g.s['v_lvlobjspace']&65535,g.s['v_lvlobjend']&65535,g.s['object_size']) if g.get(a,'code')==g.s['MouthBubbles'] and 9<=g.get(a,'obFrame')<19]
def fixture(a,x,y,vy=0,status=2):
    for f,v,n in [('obX',x,2),('obY',y,2),('obVelX',0,2),('obVelY',vy,2),('obInertia',0,2),('obControl',0,1),('obStatus',status,1),('obAnim',0,1),('obRoutine',2,1),('obStatusSecondary',2,1),('invtime',255,1),('flashtime',0,1)]:g.put(a,f,v,n)
    g.write('Camera_X_pos',x-160,2);g.write('Camera_Y_pos',y-100,2)
water=g.read('v_waterpos1',2);test_x=0x280 if course else 0xE00
if args.companion:
    fixture('v_player',test_x,water+64);g.put('v_player','obControl',1)
    g.write('Tails_CPU_idle_timer',600,2)
fixture(player,test_x,water-2,0x600)
for tick in range(20):
    g.run()
    if g.get(splash,'code')==g.s['Splash']:break
else:raise AssertionError(('no entry splash',actor(player),water,g.read('v_waterpos1',2)))
frames=set();uploaded=set();rendered_splash=False
for tick in range(50):
    g.put(player,'obControl',1)
    g.put(player,'obY',g.read('v_waterpos1',2)+64,2)
    g.write('Camera_Y_pos',g.read('v_waterpos1',2)-100,2)
    g.run()
    if g.get(splash,'code'):
        rendered_splash|=bool(bank_sprites())
        frame=g.get(splash,'obFrame');frames.add(frame)
        p=g.s['DPLC_Splash'];off=struct.unpack_from('>h',rom,p+frame*2)[0]
        count=struct.unpack_from('>H',rom,p+off)[0]
        if count:
            run=struct.unpack_from('>H',rom,p+off+2)[0];length=((run>>12)+1)*32
            source=g.s['Art_WaterSplash']+(run&0xFFF)*32
            if vram(bank,length)==rom[source:source+length]:uploaded.add(frame)
        if frame==3:g.video.save(g.output/'entry-splash.png')
assert frames==set(range(1,10)),frames
assert uploaded==frames,('splash uploads',uploaded,frames)
assert rendered_splash,'splash never reached the sprite table'
assert not g.get(splash,'code'),'splash did not finish'

# The real air controller emits and transforms its own number objects.
if args.companion:g.put(player,'air_left',11)
else:g.write('v_air',11,2)
g.put(breath,'objoff_3C',0,2)
seen_numbers=set();number_uploads=set();captured_number=False;rendered_number=False
for tick in range(180):
    g.put(player,'obControl',1);g.put(player,'obY',g.read('v_waterpos1',2)+64,2)
    g.write('Camera_Y_pos',g.read('v_waterpos1',2)-100,2)
    g.run()
    for a in number_actors():
        rendered_number|=bool(bank_sprites())
        frame=g.get(a,'obFrame');seen_numbers.add(frame)
        source=g.s['Art_AirCountdown']+(frame-9)*6*32
        if vram(bank,6*32)==rom[source:source+6*32]:
            number_uploads.add(frame)
            if not captured_number:
                g.video.save(g.output/'countdown.png');captured_number=True
assert seen_numbers and number_uploads,('no numbers',seen_numbers,actor(breath),g.read('v_air',2))
assert rendered_number,'countdown never reached the sprite table'

# Surface exit/refilling air clears existing screen-space numbers.
fixture(player,test_x,g.read('v_waterpos1',2)+2,0xFA00,0x42)
for tick in range(20):
    g.run()
    if not g.get(player,'obStatus')&64:break
else:raise AssertionError('did not leave water')
assert (g.get(player,'air_left') if args.companion else g.read('v_air',2))==30
g.run(4)
assert not number_actors(),'number remained after resurfacing'
assert g.get(splash,'code')==g.s['Splash'],'missing exit splash'
g.video.save(g.output/'exit-splash.png')
report={'region':'PAL' if pal else 'NTSC','player':label,'bank':hex(bank),'entry_splash_frames':sorted(frames),'entry_uploads':sorted(uploaded),'number_frames':sorted(seen_numbers),'number_uploads':sorted(number_uploads),'resurfacing_clears_numbers':True,'exit_splash':True}
if 'ObjectTest_Executed' in g.s:
    report['executed_ids']=[f'{i:02X}' for i in range(1,256) if g.read(g.s['ObjectTest_Executed']+i)]
(g.output/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(report,flush=True)
