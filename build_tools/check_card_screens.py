#!/usr/bin/env python3
"""Exercise title/results screens in Genesis Plus GX with the selected leader.

These are explicit UI/VRAM fixtures, not natural route or companion-AI runs.
Normal results use the real signpost object and its complete spin sequence.
Special results use the special stage's real Start+A Debug exit.
"""
from pathlib import Path
import argparse
import json
import struct
from genesis_test_core import Genesis
from check_object_course import boot_level
from check_sprite_assets import frames
from import_ehz2_pp_background import nemesis

ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser(description=__doc__)
for name in ('rom','listing','core','output'):
	p.add_argument('--'+name,type=Path,required=True)
p.add_argument('--case',choices=('intro','normal','special'),required=True)
p.add_argument('--player',type=int,choices=range(5),default=1)
p.add_argument('--act',type=int,choices=range(4),default=0)
p.add_argument('--emeralds',type=int,choices=range(8),default=0)
p.add_argument('--rings',type=int,default=122)
p.add_argument('--time-seconds',type=int,choices=range(600),default=112)
p.add_argument('--collected',action='store_true',help='Stage a successful emerald result for typography/VRAM checks')
p.add_argument('--pal',action='store_true')
p.add_argument('--vram-clear',type=int,choices=(0,1),default=1)
p.add_argument('--record-transition',action='store_true',help='Record the complete all-seven heading transition as an emulator GIF')
p.add_argument('--system-directory',type=Path)
args=p.parse_args()
if args.case == 'normal' and args.player not in (1,2):
	p.error('The normal signpost fixture supports solo Sonic and Tails')
g=Genesis(args.core,args.rom,args.listing,args.output,args.pal,system_directory=args.system_directory)
rom=args.rom.read_bytes()
transition_state=None
report={'case':args.case,'player_mode':args.player,'pal':args.pal,
		'vram_clear':args.vram_clear,
		'natural_playthrough':False,'companion_ai_run':False}


def step(n=1):
	g.run(n)
	assert not g.read('v_errortype'),('CPU exception',g.read('v_errortype'),g.frame)


def vram(start,size):
	return bytes(g.vram[(start+i)^1] for i in range(size))


def assert_common_art():
	for source,bank in (('Nem_HUD','ArtTile_HUD'),('Nem_Sparkles','ArtTile_Sparkles')):
		expected=nemesis(rom[g.s[source]:])
		assert vram(g.s[bank]*32,len(expected))==expected,('resident art lost',source,args.vram_clear)
	assert g.read('f_vramclear')==args.vram_clear


def card_data(scene):
	root=g.s['DPLC_Cards']
	ptr=root+struct.unpack_from('>h',rom,root+scene*2)[0]
	count=struct.unpack_from('>H',rom,ptr)[0]
	out=bytearray()
	for i in range(count):
		word=struct.unpack_from('>H',rom,ptr+2+i*2)[0]
		source=g.s['Art_CardFont']+(word&0xFFF)*32
		out+=rom[source:source+((word>>12)+1)*32]
	return bytes(out)


def assert_card(scene):
	data=card_data(scene)
	assert vram(g.s['ArtTile_Results_Card' if scene>=64 else 'ArtTile_Title_Card']*32,len(data)) == data,('card VRAM',scene)


def assert_ink_color(actor, frame, pieces, count, expected=None):
	rows=frames(rom,g.get(actor,'obMap',4),count)
	base=g.get(actor,'obGfx',2)
	for index in pieces:
		_,size,word,_=rows[frame][index]
		tile=(base+word)&65535
		data=vram((tile&2047)*32,((size>>2)+1)*((size&3)+1)*32)
		colors={n for b in data for n in (b>>4,b&15)}-{0,1}
		actual={g.read(g.s['v_palette']+((tile>>13&3)*16+n)*2,2) for n in colors}
		if expected is None:
			assert tile>>13&3 == 1 and {13,14,15} <= colors <= {6,13,14,15}, ('gold label', actor,frame,index,colors)
		else:
			assert actual=={expected},('label colors',actor,frame,index,actual)


def text_pixels(actor, frame, selected=None):
	rows=frames(rom,g.get(actor,'obMap',4),10)[frame]
	base=g.get(actor,'obGfx',2)
	ax=g.get(actor,'obX',2)-128
	ay=g.get(actor,'obScreenY',2)-128
	out=[]
	for index,(y,size,word,x) in enumerate(rows):
		if selected is not None and index not in selected:
			continue
		effective=(base+word)&65535
		assert not effective&0x1800, 'Text fixture expects unflipped glyphs'
		width,height=((size>>2)+1)*8,((size&3)+1)*8
		first=effective&2047
		data=vram(first*32,width*height//2)
		for py in range(height):
			for px in range(width):
				tile=px//8*(height//8)+py//8
				packed=data[tile*32+py%8*4+px%8//2]
				color=packed&15 if px&1 else packed>>4
				if color:
					out.append((index,px,ax+x+px,ay+y+py,color))
	return out


def assert_special_heading(state,announcement=False):
	frame=7 if announcement else 0
	rows=frames(rom,g.get('v_endcard','obMap',4),10)[frame]
	top=g.get('v_endcard','obScreenY',2)-128+min(y for y,_,_,_ in rows)
	assert top == (40 if announcement else (52,40,52)[state]), ('Heading height',state,top)
	pixels=text_pixels('v_endcard',frame)
	if state==2:
		pixels+=text_pixels('v_bsresright',9 if announcement else 8)
	oval=frames(rom,g.get('v_bsresoval','obMap',4),10)[3]
	xs=[x for _,_,_,x in oval]+[x+((size>>2)+1)*8 for _,size,_,x in oval]
	ys=[y for y,_,_,_ in oval]+[y+((size&3)+1)*8 for y,size,_,_ in oval]
	oval_center=(g.get('v_bsresoval','obX',2)-128+(min(xs)+max(xs))/2,
		g.get('v_bsresoval','obScreenY',2)-128+(min(ys)+max(ys))/2)
	xs=[x for _,_,x,_,_ in pixels];ys=[y for _,_,_,y,_ in pixels]
	ink_center=((min(xs)+max(xs)+1)/2,(min(ys)+max(ys)+1)/2)
	# Native checks also center the complete glyph rectangles exactly; ink
	# side bearings differ by up to one pixel between the original letters.
	assert abs(ink_center[0]-oval_center[0])<=1 and ink_center[1]==oval_center[1], ('Heading ink not centered on oval',frame,ink_center,oval_center)
	white=[(x,y) for _,_,x,y,color in pixels if color==6]
	assert white, 'Heading has no white ink'
	for x,y in white[::max(1,len(white)//20)]:
		assert min(g.video.getpixel((x,y)))>=224, ('Heading not rendered at its mapping position',x,y)
	return top


def split_path(center, incoming):
	# Both headings share one displacement. Entry eases toward the oval.
	# Departure accelerates until both groups clear the visible width.
	distance=g.s['SSR_HeadingEntryOffset'] if incoming else 0
	limit=0xC0 if args.player>=3 else g.s['SSR_HeadingExitOffset']
	path=[]
	while True:
		if incoming:
			distance-=1+distance//8
		else:
			distance+=1+distance//4
			if distance>=limit:
				return path,distance
		path.append((center-distance,center+distance))
		if not distance:
			return path,distance


def heading_ink():
	return {(x,y) for actor in ('v_bsrestext','v_bsresright')
		for _,_,x,y,color in text_pixels(actor,g.get(actor,'obFrame'))
		if color==6 and 0<=x<320 and 0<=y<80}


def assert_heading_video(expected):
	actual={(i%320,i//320) for i,rgb in enumerate(g.video.crop((0,0,320,80)).getdata()) if min(rgb)>=224}
	assert actual==expected, ('Moving heading pixels differ from their clipped mapping positions',
		len(actual-expected),len(expected-actual),g.frame)


def assert_continue_spacing():
	actor='v_ssrescontinue'
	frame=g.get(actor,'obFrame')
	assert frame in (4,5,6)
	pixels=text_pixels(actor,frame,{0,1,2})
	t=[x for piece,px,x,_,color in pixels if piece==0 and px>=24 and color in (6,13,14,15)]
	i=[x for piece,px,x,_,color in pixels if piece==1 and px<8 and color in (6,13,14,15)]
	gap=min(i)-max(t)-1
	assert gap == 1, ('CONTINUE T-I spacing',gap)
	for _,_,x,y,color in pixels:
		if color==13:
			r,green,b=g.video.getpixel((x,y))
			assert min(r,green)>=224 and b<64, ('Continue ink missing at joined text pieces',x,y)
	return gap


def assert_bonus():
	source=(ROOT/'art/uncompressed/HUD Numbers.bin').read_bytes()
	for offset,name,width in ((0,'v_timebonus',5),(5,'v_ringbonus',4)):
		value=g.read(name,2)
		leading=True;expected=bytearray()
		for digit in f'{value:0{width}d}':
			leading=leading and digit=='0'
			expected += bytes(32) if leading else source[int(digit)*32:(int(digit)+1)*32]
		actual=vram((g.s['ArtTile_Bonuses']+offset)*32,width*32)
		assert actual == expected,(name,value,'numeric VRAM')


def assert_score():
	source=(ROOT/'art/uncompressed/HUD Numbers.bin').read_bytes()
	leading=True;expected=bytearray()
	for digit in f"{g.read('v_score',4):06d}":
		leading=leading and digit=='0'
		expected += bytes(32) if leading else source[int(digit)*32:(int(digit)+1)*32]
	assert vram(g.s['ArtTile_HUD_Numbers']*32,len(expected))==expected, 'score VRAM'


def menu():
	for _ in range(1800):
		step()
		if g.title_ready():
			break
	else:
		raise AssertionError('Title did not start')
	g.write('f_vramclear',args.vram_clear)
	g.write('f_levselcheat',1);g.write('f_debugcheat',1)
	g.enter_level_select()
	g.write('Player_mode',args.player,2)


if args.case == 'intro':
	menu();saved=g.save();checks=[]
	for zone in range(16):
		for act in range(4):
			g.restore(saved)
			g.write('v_levselitem',(zone//8)*256+(zone%8)*4+act,2)
			g.buttons={3};step(2);g.buttons=set()
			for _ in range(700):
				step()
				if (g.get('v_ttlcardact','code')==g.s['TitleCards'] and
					g.get('v_ttlcardact','obX',2)==g.get('v_ttlcardact','card_mainX',2)):
					break
			else:
				raise AssertionError(('intro did not settle',zone,act))
			assert_card(zone*4+act)
			assert g.get('v_ttlcardname','obFrame')==zone
			assert g.get('v_ttlcardact','obFrame')==17+act
			assert_ink_color('v_ttlcardact',17+act,(1,),22,0x0EE)
			if zone in (0,2,4,7,8,10,15) and act in (0,3):
				step();g.video.save(args.output/f'zone-{zone:02X}-act-{act+1}.png')
			for _ in range(700):
				step()
				if g.get('v_ttlcardact','code')==g.s['TitleCards']:
					assert_ink_color('v_ttlcardact',17+act,(1,),22,0x0EE)
				if g.read('Water_flag') and g.read('v_vbla_routine',2) in (
						g.s['Vint_LevelLoad'],g.s['Vint_Level'],g.s['Vint_Fade']):
					actual=g.read(g.s['v_palette_water']+0x3A,2)
					target=g.read(g.s['v_palette_water_fading']+0x3A,2)
					assert actual==target,('underwater ACT color during fade',zone,act,actual,target)
				if (g.read('v_gamemode',2)==g.s['Level'] and
					g.read('v_vbla_routine',2)==g.s['Vint_Level'] and g.read('f_timecount')):
					break
			else:
				raise AssertionError(('intro did not reach gameplay',zone,act))
			checks.append({'zone':zone,'act':act+1,'passed':True})
	report['checks']=checks
elif args.case == 'normal':
	boot_level(g,zone=0,act=args.act,player=args.player,vram_clear=args.vram_clear)
	assert_common_art()
	assert g.get('v_player2','code')==0, 'Solo fixture unexpectedly spawned a companion'
	from build_life_art import sonic_lives
	portrait=((ROOT/'art/uncompressed/Monitor and contents.unc').read_bytes()[56*32:60*32]
		if args.player==2 else sonic_lives()[:128])
	assert vram(g.s['ArtTile_Lives_Counter']*32,4*32)==portrait
	if args.player == 2:
		name=(ROOT/'art/uncompressed/Tails Life Text.unc').read_bytes()
		for tile in (0,2,4,6):
			assert vram((g.s['ArtTile_Lives_Counter']+4+tile)*32,32)==name[tile*32:(tile+1)*32]
	# Each normal, blinking and Debug label uses its character's mapping.
	for i,row in enumerate(frames(rom,g.s['Map_Obj21_internal'],8)):
		# The icon and three label pieces precede two separate digit sprites.
		x=17 if i>=4 else 16
		assert [(y,dx) for y,_,_,dx in row[-6:]]==[
			(64,0),(64,x),(64,x+16),(64,x+24),(72,x+16),(72,x+24)],(i,row[-6:])
	for field,value,size in [('obX',272,2),('obControl',1,1),('obStatus',0,1),
							  ('obVelX',0,2),('obVelY',0,2),('obInertia',0,2)]:
		g.put('v_player',field,value,size)
	for field in ('Camera_X_pos','Camera_Min_X_pos','Camera_Max_X_pos'):
		g.write(field,0,2)
	g.write('Debug_placement_mode',0,2)
	g.write('v_score',800,4);g.write('f_scorecount',1)
	g.write('v_rings',args.rings,2);g.write('f_ringcount',1)
	g.write('v_timemin',args.time_seconds//60);g.write('v_timesec',args.time_seconds%60);g.write('f_timecount',1)
	actor=next(a for a in range(g.s['v_lvlobjspace']&65535,g.s['v_lvlobjend']&65535,g.s['object_size'])
			   if not g.get(a,'code'))
	g.put(actor,'code',g.s['Signpost']);g.put(actor,'obX',248,2)
	g.put(actor,'obY',g.get('v_player','obY',2)-13,2)
	seen=set()
	for _ in range(170):
		step()
		assert g.get(actor,'code')==g.s['Signpost'], 'Signpost unexpectedly unloaded'
		seen.add(g.get(actor,'obFrame'))
		assert vram(g.s['ArtTile_Lives_Counter']*32,4*32)==portrait, 'Signpost overwrote the selected HUD portrait'
		if g.get(actor,'obRoutine')==6:
			break
	else:
		g.video.save(args.output/'signpost-stalled.png')
		raise AssertionError(('Signpost did not finish spinning',
							  {n:g.get(actor,n,z) for n,z in [('obRoutine',1),('obFrame',1),('obAnim',1),('objoff_34',2),('obX',2),('obY',2)]},
							  'player',g.get('v_player','obX',2),'seen',sorted(seen)))
	expected_spin={1,2,4,7,8} if args.player==2 else {0,2,3,4,5}
	assert seen==expected_spin,seen
	expected_frame=1 if args.player==2 else 0
	assert g.get(actor,'obAnim')==(4 if args.player==2 else 3), 'Wrong signpost final animation'
	assert g.get(actor,'obFrame')==expected_frame, 'Wrong signpost final portrait'
	step(2)  # Present the final portrait after its queued DMA reaches VBlank.
	assert g.get(actor,'signpost_loaded')==expected_frame
	g.video.save(args.output/'signpost.png')
	g.put('v_player','obX',300,2)
	for _ in range(150):
		step()
		if g.get('v_endcard','code')==g.s['GotThrough'] and g.get('v_endcard','obRoutine'):
			break
	else:
		raise AssertionError('Normal results did not start')
	step(80)
	assert_common_art()
	scene=64+args.act*2+(args.player==2)
	assert_card(scene);assert_bonus();assert_score()
	expected=g.s['Map_Got_Tails'] if args.player==2 else g.s['Map_Obj3A']
	assert g.get('v_endcard','obMap',4)==expected
	assert g.get('v_endcardact','obFrame')==6+args.act
	# The large ACT digit still uses a single foreground color.
	# GHZ4's water sample deliberately has a different color from GHZ1.
	normal_ink=g.read(g.s['v_palette']+0x20+13*2,2)
	assert_ink_color('v_endcard',2,(0,1),10)
	assert_ink_color('v_endcard',3,(0,1,2),10)
	assert_ink_color('v_endcard',4,(0,1,2,3,4,5),10)
	assert_ink_color('v_endcardact',6+args.act,(1,),10,normal_ink)
	assert vram(g.s['ArtTile_Lives_Counter']*32,4*32)==portrait
	g.video.save(args.output/'results.png')
	assert g.get(actor,'obFrame')==expected_frame, 'Signpost portrait changed during results'
	if args.time_seconds==599:assert g.read('v_timebonus',2)==10000
	report.update(signpost_frames=sorted(seen),signpost_final_frame=expected_frame,portrait_preserved=True,
				  time_bonus=g.read('v_timebonus',2),ring_bonus=g.read('v_ringbonus',2),act=args.act+1)
else:
	menu();g.write('v_levselitem',g.s['LevelSelect_BonusItem'],2)
	g.buttons={3};step(2);g.buttons=set()
	for _ in range(800):
		step()
		if g.read('v_vbla_routine',2)==g.s['Vint_S1SS']:
			break
	else:
		raise AssertionError('Special stage did not start')
	step(100)
	g.write('v_emeralds',args.emeralds)
	g.write('v_ss_emerald_collected',int(args.collected))
	for i in range(args.emeralds):
		g.write(g.s['v_emldlist']+i,i)
	g.write('v_rings',args.rings,2);g.write('v_score',800,4)
	g.write('Current_ZoneAndAct',0x300,2)
	g.write('Debug_mode_flag',1);g.write('f_slomocheat',1)
	g.buttons={3};step(2);g.buttons=set();step(2)
	assert g.read('f_pause',2)==1
	g.buttons={1};step(2);g.buttons=set()
	# Start+A is only the fixture's exit mechanism. Disable coordinate Debug
	# before HUD_Base builds the ordinary results score strip.
	g.write('Debug_mode_flag',0);g.write('f_slomocheat',0)
	staged_results=False
	for _ in range(1000):
		step()
		if g.get('v_endcard','code')==g.s['BonusGotThrough']:
			if not staged_results:
				assert not g.get('v_endcard','obRoutine'), 'Fixture missed the pre-constructor results frame'
				# Real stage pickups during the exit must not alter the intended UI case.
				g.write('v_rings',args.rings,2);g.write('v_ringbonus',args.rings*10,2)
				g.write('v_score',800,4);g.write('f_scorecount',1);g.write('f_endactbonus',1)
				staged_results=True
			if g.get('v_endcard','obRoutine'):
				break
	else:
		raise AssertionError('Special results did not start')
	state=0 if not args.collected or not args.emeralds else 2 if args.emeralds==7 else 1
	if args.record_transition and state==2:
		transition_state=g.save()
	entry=[]
	for _ in range(80):
		if state==2:
			entry.append((g.get('v_endcard','obX',2),g.get('v_bsresright','obX',2)))
			expected=heading_ink()
		step()
		if state==2:assert_heading_video(expected)
	if state==2:
		main_x=g.get('v_endcard','ssr_mainX',2)
		approach,_=split_path(main_x,True)
		departure,clearance=split_path(main_x,False)
		assert entry[:len(approach)]==approach, ('Initial two-sided assembly',entry[:len(approach)])
		report['opposed_initial_assembly']=True
	scene=82+state if args.player>=3 else 72+state*2+(args.player==2)
	leader=2 if args.player>=3 else int(args.player==2)
	assert_card(scene);assert_bonus();assert_score()
	assert g.get('v_endcard','obMap',4)==g.s[f'Map_SSR_{state}_{leader}']
	heading_top=assert_special_heading(state)
	assert_ink_color('v_endcard',1,(0,1),7)
	assert_ink_color('v_endcard',2,(0,1,2,3,4,5),7)
	g.video.save(args.output/'results.png')
	announcement=False
	if state==2:
		g.video.save(args.output/'got-them-all.png')
		oval_position=(g.get('v_bsresoval','obX',2),g.get('v_bsresoval','obScreenY',2))
		rows=frames(rom,g.get('v_endcard','obMap',4),10)
		old_left_right=max(x+((size>>2)+1)*8 for _,size,_,x in rows[0])
		old_right_left=min(x for _,_,_,x in rows[8])
		outgoing=[];incoming=[];timing={}
		for _ in range(args.rings+g.s['SSR_PostTallyDelay']+g.s['SSR_ContinueDelay']+600):
			expected=heading_ink()
			step();assert_heading_video(expected)
			assert (g.get('v_bsresoval','obX',2),g.get('v_bsresoval','obScreenY',2))==oval_position, 'Oval moved with its departing heading'
			assert_card(scene)
			frame=g.get('v_endcard','obFrame');x=g.get('v_endcard','obX',2);right_x=g.get('v_bsresright','obX',2)
			if g.read('v_ringbonus',2):
				assert frame==0 and x==right_x==main_x, 'Heading left before the bonus tally finished'
			if 'tally' not in timing and g.get('v_bsresring','obRoutine') in (8,0xC):
				timing['tally']=g.frame
				assert g.read('v_score',4)==800+args.rings*10 and not g.read('v_ringbonus',2)
				assert g.get('v_bsresring','objoff_38',2)==120
			if 'tally' in timing and g.frame==timing['tally']+2:
				assert_bonus();assert_score()
			if 'continue' not in timing and g.get('v_ssrescontinue','obFrame') in (4,5):
				timing['continue']=g.frame
				assert g.frame-timing['tally']==121
				assert g.get('v_bsresring','objoff_38',2)==270
			if 'departure' not in timing and g.get('v_endcard','obRoutine')==0x18:
				timing['departure']=g.frame
				assert g.frame-timing['continue' if args.rings>=50 else 'tally']==(271 if args.rings>=50 else 121)
			if frame==0 and x!=main_x:
				outgoing.append((x,right_x))
			elif frame==7:
				assert g.get('v_bsresright','obFrame')==9
				if not incoming:
					timing['announcement']=g.frame
					assert g.frame-timing['departure']==len(departure)+1 and g.get('v_bsresring','objoff_38',2)==240
					assert main_x-clearance-128+old_left_right<=0 and main_x+clearance-128+old_right_left>=320, 'New heading started before both old groups cleared'
				incoming.append((x,right_x))
				if x==right_x==main_x:
					timing['settled']=g.frame
					break
		else:
			raise AssertionError('All-seven heading did not finish its Super announcement transition')
		assert outgoing==departure, ('Opposed outgoing path',outgoing)
		assert incoming==[(main_x-g.s['SSR_HeadingEntryOffset'],main_x+g.s['SSR_HeadingEntryOffset'])]+approach, ('Opposed incoming path',incoming)
		report['announcement_motion']={'exit_updates':len(departure)+1,'entry_updates':len(approach),
			'old_clears_before_new':True,'oval_stays_put':True,'opposed_groups':True}
		report['announcement_timing']=timing
		step()  # present the settled new header's SAT
		# Capture the visible half of the existing emerald blink for review.
		for _ in range(4):
			backdrop=g.video.getpixel((0,80))
			if all(g.video.getpixel(point)!=backdrop for point in
				((112,100),(144,100),(176,100),(208,100),(128,124),(160,124),(192,124))):
				break
			step()
		assert_special_heading(state,announcement=True)
		assert_card(scene)
		assert not g.read('Super_Sonic_flag'), 'Results UI enabled unfinished transformation gameplay'
		g.video.save(args.output/'super-announcement.png')
		announcement=True
	poses=set()
	if args.rings>=50:
		character=('Sonic','Tails','Knuckles')[leader]
		sprite_start=18 if leader==0 else 0
		if leader==2:
			from reorder_knuckles_assets import cue_tiles
			art=(ROOT/'art/uncompressed/Mini Knuckles.unc').read_bytes()
			cues=(ROOT/'mappings/spriteDPLC/Mini Knuckles.bin').read_bytes()
			sprite_art=b''.join(art[i*32:i*32+32] for pose in (0x0E,0x12) for i in cue_tiles(cues,pose))
		else:
			continue_art=(ROOT/f'art/uncompressed/Results continue {character}.unc').read_bytes()
			sprite_art=continue_art[sprite_start*32:]
		assert len(sprite_art)==12*32 and sprite_art[:6*32]!=sprite_art[6*32:], 'Continue lost its two distinct poses'
		for _ in range(800):
			step()
			frame=g.get('v_ssrescontinue','obFrame')
			if frame in (4,5):
				tile=g.s[f'ArtTile_Mini_{character}']+sprite_start+(frame-4)*6
				expected=sprite_art[(frame-4)*6*32:(frame-3)*6*32]
				assert vram(tile*32,6*32)==expected,('Continue sprite VRAM',character,frame)
				if frame not in poses:
					step()  # The video callback presents the preceding SAT.
					g.video.save(args.output/f'continue-{frame-4}.png')
					portrait=text_pixels('v_ssrescontinue',frame,{3})
					if leader==2:
						reds=[(x,y) for _,_,x,y,color in portrait if color==13]
						assert reds and all(g.video.getpixel(point)[0]>=224 and
							max(g.video.getpixel(point)[1:])<64 for point in reds), ('Knuckles ink',frame)
					if leader==0:
						dark_red=[(x,y) for _,_,x,y,color in portrait if color==15]
						assert dark_red and not any(color==4 for *_,color in portrait), 'S1 shoe shadow became S2 orange'
						for x,y in dark_red:
							r,green,b=g.video.getpixel((x,y))
							assert r>0 and green==b==0, ('Continue shoe shadow is not dark red',frame,x,y)
				poses.add(frame)
				if poses=={4,5}:
					break
		assert poses=={4,5},poses
		assert_ink_color('v_endcard',4,(0,1),7)
		continue_gap=assert_continue_spacing()
	if announcement:
		for _ in range(1200):
			step()
			if g.frame<timing['announcement']+g.s['SSR_AnnouncementHold']:
				assert not g.read('Level_Inactive_flag',2), 'Announcement display window was cut short'
			if g.read('v_vbla_routine',2)==g.s['Vint_Level'] and g.read('f_timecount'):
				break
		else:
			raise AssertionError('Super announcement stalled the normal results exit')
		assert not g.get('v_bsresright','code'), 'Split heading survived the return to gameplay'
		report['returns_to_level']=True
		report['split_heading_retired']=True
	report.update(emeralds=args.emeralds,collected=args.collected,rings=args.rings,continue_poses=sorted(poses),
		heading_top=heading_top,continue_gap=continue_gap if args.rings>=50 else None,super_announcement=announcement)

if args.record_transition:
	assert transition_state is not None, '--record-transition requires a collected seventh emerald result'
	g.restore(transition_state)
	step()  # present the opening assembly, including both approaching groups
	images=[g.video.copy()];announcement_start=None
	for tick in range(1,args.rings+1200):
		step()
		if g.get('v_endcard','obFrame')==7 and announcement_start is None:
			announcement_start=tick
		if not tick%2:images.append(g.video.copy())
		if announcement_start is not None and tick-announcement_start>=g.s['SSR_AnnouncementHold']-1:
			break
	else:raise AssertionError('Preview did not reach the complete announcement display window')
	durations=[40]*len(images) if args.pal else [10*((i+1)*100//30-i*100//30) for i in range(len(images))]
	images[0].save(args.output/'announcement-transition.gif',save_all=True,
		append_images=images[1:],duration=durations,loop=0,optimize=True)
	report['transition_recording_frames']=len(images)

report['passed']=True
(args.output/'report.json').write_text(json.dumps(report,indent=2)+'\n')
print({k:v for k,v in report.items() if k!='checks'} | {'checks':len(report.get('checks',[]))},flush=True)
g.close()
