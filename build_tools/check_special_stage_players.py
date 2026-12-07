#!/usr/bin/env python3
"""Check rotating-stage parallax, shared ring/Tails art and the separate tail.

Direction/exit cases explicitly stage player state in an unchanged empty part
of the real layout; ordinary entry and the first 180 gameplay frames use the
actual menu, physics, renderer and CD/VDP upload paths.
"""
from pathlib import Path
import argparse
import ctypes as C
import json
import struct

from genesis_test_core import Genesis
from convert_s1_ss_background import FAR_COLORS, checker, enigma, moduled_art, raster

ROOT = Path(__file__).resolve().parents[1]
p = argparse.ArgumentParser(description=__doc__)
for name in ('rom','listing','core','output'):
    p.add_argument('--'+name,type=Path,required=True)
p.add_argument('--system-directory',type=Path)
p.add_argument('--player',type=int,choices=(1,2),default=2)
p.add_argument('--pal',action='store_true')
a = p.parse_args()
g = Genesis(a.core,a.rom,a.listing,a.output,a.pal,system_directory=a.system_directory)
rom = a.rom.read_bytes()
registers = (C.c_uint8*32).in_dll(g.core,'reg')
art_dir = ROOT/'art/Bonus & Special Stage'
transition = moduled_art(art_dir/'Bonus BG Transition.kospm')
map_size = g.s['plane_size_64x32']
maps = g.s['SSBG_PlaneMaps']
page_maps = {g.s[key]: rom[maps+i*map_size:maps+(i+1)*map_size]
	for i,key in enumerate(('vram_bg','SSBG_Plane0','SSBG_Plane1'))}
entry_checks = 0


def vram(tile,length):
	raw = C.string_at(C.addressof(g.vram)+tile*32,length)
	pixels = bytearray(length)
	pixels[::2],pixels[1::2] = raw[1::2],raw[::2]
	return bytes(pixels)


def step(n=1):
	global entry_checks
	for _ in range(n):
		g.run()
		assert not g.read('v_errortype'),('CPU exception',g.frame)
		if (not entry_checks and g.read('v_gamemode',2)==g.s['BonusStage'] and
				g.read('v_palbs_num',2)==1 and registers[1]&0x40):
			assert not g.read('Kos_module_queue',4),'Background modules still queued while the stage is visible'
			assert vram(g.s['ArtTile_SS_Background_Transition'],len(transition))==transition
			assert vram(0,32)==bytes(32),'Blank tile contains retained art'
			for address,data in page_maps.items():
				assert vram(address//32,map_size)==data,'Plane B map incomplete at entry'
			entry_checks += 1


def press(buttons):
    g.buttons=set(buttons);step(2);g.buttons=set();step(3)


def check_background(entry):
	g.restore(entry)
	g.write('Debug_mode_flag',1)
	press({0})
	assert g.read('Debug_placement_mode',2)
	# Holding the stage open lets the real VBlank and ASIC complete a cycle.
	source_tiles = moduled_art(art_dir/'Bonus Clouds.kospm') + moduled_art(art_dir/'Bonus Birds & Fish.kospm')
	frames = enigma((ROOT/'tilemaps/BS Background 1.eni').read_bytes(),0x4051)
	far_colors = {0,*FAR_COLORS}
	banks = {g.s['SSBG_Plane0']:g.s['SSBG_Pattern0'],
		g.s['SSBG_Plane1']:g.s['SSBG_Pattern1']}
	empty = bytes(map_size)
	checked = {}
	moving = set()
	previous = None
	first_phase = g.read('v_palbs_num',2)
	active = None

	def state():
		return (g.read('v_ssbg_display_pose',2),(registers[4]&7)<<13,
			g.read('v_ssbg_clock',2),g.read('v_palbs_time',2))

	for _ in range(2300):
		step()
		pose,address = state()[:2]
		assert g.read('v_gamemode',2)==g.s['BonusStage']
		assert pose==g.read('v_bsbganim',2),'Palette cycle and checker pose diverged'
		assert vram(g.s['vram_fg']//32,map_size)==empty,'Backdrop used Plane A'
		page = 'SSBG_Plane1' if g.read('v_ssbg_front_page') else 'SSBG_Plane0'
		assert address==g.s[page if pose else 'vram_bg']
		if (pose,address)!=previous:
			previous = (pose,address)
			assert vram(address//32,map_size)==page_maps[address],'Visible Plane B map changed'
			if pose and (pose not in checked or pose in (6,12) and pose not in moving):
				image = vram(banks[address]//32,g.s['SSBG_ImageBytes'])
				if pose in checked and checked[pose]==image:
					continue
				first = (pose//2+1)*64
				near = checker(raster(source_tiles,frames[first:first+64],8),pose>=8)
				far_visible = False
				pixels = (value for byte in image for value in (byte>>4,byte&15))
				for x in range(0,128,8):
					for y in range(0,128,8):
						for row in near[y:y+8]:
							for value in row[x:x+8]:
								drawn = next(pixels)
								if value:
									assert drawn==value,('Checker pixel changed',pose)
								else:
									assert drawn in far_colors,('Invalid far-layer pixel',pose)
									far_visible |= drawn!=0
				assert far_visible,('Missing far layer',pose)
				if pose in checked:
					moving.add(pose)
				checked[pose] = image
			elif not pose:
				checked[0] = transition
		if pose==12 and active is None:
			press({3})
			assert g.read('f_pause',2)==1
			frozen = state()
			step(20)
			assert state()==frozen,'Backdrop advanced while paused'
			press({3})
			assert not g.read('f_pause',2) and state()!=frozen,'Backdrop stalled after pause'
			active = g.save()
		if g.read('v_palbs_num',2)-first_phase>=32:
			break
	else:
		raise AssertionError('Palette cycle did not complete')
	assert set(checked)=={0,2,4,6,8,10,12} and moving=={6,12}
	assert active is not None
	return active, sorted(checked)


def cue(table,source,frame):
    base=g.s[table]
    start=base+struct.unpack_from('>H',rom,base+frame*2)[0]
    count=struct.unpack_from('>H',rom,start)[0]
    words=struct.unpack_from('>'+str(count)+'H',rom,start+2)
    return b''.join(rom[g.s[source]+(w&4095)*32:g.s[source]+((w&4095)+(w>>12)+1)*32] for w in words)


def tail_visible():
    first=g.s['ArtTile_TailsTails']
    index=0
    for _ in range(g.s['Sprite_Table_Max']):
        address=g.s['Sprite_Table']+index*8
        if first <= g.read(address+4,2)&2047 < first+9:
            assert g.read(address+4,2)&0x6000 == 0,'Tail must use palette line 1'
            return True
        index=g.read(address+3)&127
        if not index:
            break
    return False


for _ in range(1800):
    step()
    if g.read('v_vbla_routine',2)==g.s['Vint_Title'] and g.read('v_generictimer',2)==375:
        break
else:
    raise AssertionError('Title did not start')
g.write('f_levselcheat',1);g.write('f_debugcheat',1)
press({3});step(100)
g.write('Player_mode',a.player,2)
g.write('v_levselitem',g.s['LevelSelect_BonusItem'],2)
g.buttons={3};step(2);g.buttons=set()
for _ in range(800):
    step()
    if g.read('v_vbla_routine',2)==g.s['Vint_S1SS']:
        break
else:
    raise AssertionError('Rotating stage did not start')
step(5)
assert entry_checks,'Visible entry was not sampled'
assert g.get('v_player','code')==g.s['BonusPlayer']
assert g.get('v_player','obMap',4)==g.s['Map_Tails' if a.player==2 else 'Map_Sonic']
assert g.get('v_player','character_id')==int(a.player==2)
assert g.get('v_player','obGfx',2)&0x6000 == (0x2000 if a.player==2 else 0)
assert not g.get('v_player2','code'),'Rotating stage spawned a companion AI'
entry=g.save()
g.video.save(a.output/'entry.png')

body_range=range(0x96,0x99) if a.player==2 else range(0x3D,0x42)
name='Tails' if a.player==2 else 'Sonic'
base=g.s['ArtTile_Tails' if a.player==2 else 'ArtTile_Sonic']
cache='Tails_LastLoadedDPLC' if a.player==2 else 'Sonic_LastLoadedDPLC'
body_frames,tail_frames=set(),set()
body_table,body_source=('TailsDynPLC','Art_Tails') if a.player==2 else ('DPLC_SpecialStageSonic','Art_SpecialStageSonic')
ring_art=(ROOT/'art/uncompressed/Ring.bin').read_bytes()
ring_frames={ring_art[i:i+128] for i in range(0,len(ring_art),128)}
for tick in range(180):
    previous=g.read(cache)
    previous_tail=g.read('TailsTails_LastLoadedDPLC')
    step()
    frame=g.get('v_player','obFrame');body_frames.add(frame)
    assert frame in body_range,('Unexpected stage body frame',frame)
    candidates=[cue(body_table,body_source,f)
                for f in {previous,g.read(cache)} if f in body_range]
    assert any(vram(base,len(data))==data for data in candidates),'Body VRAM is not a complete frame from the selected source'
    assert g.get('v_player','obGfx',2)&0x6000 == (0x2000 if a.player==2 else 0)
    assert vram(g.s['ArtTile_SS_Rings'],128) in ring_frames,'Stage rings do not use shared ring art'
    if a.player==2:
        assert g.get('v_player2tails','code')==g.s['TailsTails'],'Tails lost his tail object'
        assert g.get('v_player2tails','obParent',2)==g.s['v_player']&65535
        for field in ('obX','obY'):
            assert g.get('v_player2tails',field,2)==g.get('v_player',field,2)
        frame=g.get('v_player2tails','obFrame');tail_frames.add(frame)
        assert frame in range(5,0x15),('Unexpected directional tail frame',frame)
        candidates=[cue('DPLC_SpecialStageTailsTail','Art_SpecialStageTailsTail',f)
                    for f in {previous_tail,g.read('TailsTails_LastLoadedDPLC')} if f in range(5,0x15)]
        assert any(vram(g.s['ArtTile_TailsTails'],len(data))==data for data in candidates),'Tail VRAM is not a complete compact frame'
        assert tail_visible(),'Tail did not reach the hardware sprite table'
    if tick==95:
        g.video.save(a.output/(name+'-in-stage.png'))

# Both character palette lines must survive the background cycles.
expected=(ROOT/'palette/Special Stage.bin').read_bytes()[:64]
normal=(ROOT/'palette/SonicAndTails.bin').read_bytes()
assert expected[36:46]==normal[4:14],'Stage line 2 must match the normal orange/white ramp'
assert bytes(g.read(g.s['v_palette']+i) for i in range(64))==expected

if a.player==2:
    g.restore(entry)
    empty=None
    for row in range(8,58):
        for col in range(8,58):
            if all(g.read(g.s['v_ssbuffer1']+(row+y)*128+col+x)==0
                   for y in range(5) for x in range(5)):
                empty=(col,row);break
        if empty:break
    assert empty,'No clear direction fixture area'
    groups=set()
    for i,(vx,vy) in enumerate(((768,0),(768,768),(0,768),(-768,768),(-768,0),(-768,-768),(0,-768),(768,-768))):
        g.restore(entry)
        g.put('v_player','obX',(empty[0]+2)*24-8,2)
        g.put('v_player','obY',(empty[1]+2)*24-56,2)
        g.put('v_player','obVelX',vx,2);g.put('v_player','obVelY',vy,2)
        g.put('v_player','obInertia',0,2);g.put('v_player','obStatus',6)
        g.write('v_ssangle',0,2);g.write('v_ssrotate',0,2)
        step(6)
        frame=g.get('v_player2tails','obFrame');groups.add((frame-5)//4)
        assert tail_visible()
        g.video.save(a.output/f'tail-direction-{i}.png')
    assert groups=={0,1,2,3},('Missing directional tail family',groups)

# Both Debug modes retain the selected body source and hide the tail.
for buttons,kind in (({0},1),({0,8},2)):
    g.restore(entry);g.write('Debug_mode_flag',1)
    press(buttons)
    assert g.read('Debug_placement_type')==kind
    if a.player==2:
        assert g.get('v_player2tails','code')==g.s['TailsTails']
        assert not tail_visible(),'Tail follows the Debug cursor/frame preview'
    if kind==2:
        seen=set()
        for _ in range(12):
            step();seen.add(g.get('v_player','obFrame'))
        assert seen==set(body_range),('Stage Debug escaped its compact body set',seen)
    press({0});step(6)
    assert not g.read('Debug_placement_mode',2)
    if a.player==2:
        assert tail_visible(),'Tail did not return after Debug'

# Exercise the real goal exit while a composite is in flight.
active,poses = check_background(entry)
g.restore(active)
press({0})
assert not g.read('Debug_placement_mode',2)
for _ in range(12):
	if g.read('v_ssbg_job_state')==g.s['SSBG_RenderFar']:
		break
	step()
else:
	raise AssertionError('No active composite before goal exit')
g.put('v_player','obRoutine',4)
step(12)
if a.player==2:assert tail_visible(),'Goal exit removed the tail too early'
for _ in range(450):
    step()
    if g.get('v_endcard','code')==g.s['BonusGotThrough'] and g.get('v_endcard','obRoutine'):
        break
else:
    raise AssertionError('Goal exit did not reach results')
assert not g.get('v_player2tails','code'),'Tail leaked into the results scene'
assert (registers[4]&7)<<13==g.s['vram_bg'],'Stage map leaked into results'
report=dict(passed=True,player=name,pal=a.pal,visible_entry_checks=entry_checks,
            gameplay_frames=180,body_frames=sorted(body_frames),tail_frames=sorted(tail_frames),
            directional_families=sorted(groups) if a.player==2 else [],
            stage_palette_matches_source=True,debug_modes=2,goal_exit=True,natural_playthrough=False,
			plane_b_poses=poses,empty_plane_a=True,layer_pixels_checked=True,parallax_pause=True)
(a.output/'report.json').write_text(json.dumps(report,indent=2)+'\n')
print(report,flush=True)
g.close()
