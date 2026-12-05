#!/usr/bin/env python3
"""Keep magnetic/falling rings on their authored path through MMZ2 curtains.

Native fixtures exercise actual touch/movement/priority helpers. Core fixtures
use authored MMZ2 era rings and a complete real revolving-door turn; a claimed
ring's update is held until the last two turn ticks to isolate that transition.
Other enemies are isolated, while terrain, curtain tiles, door art/animation,
player collision, path writing and rendering run normally.
"""
from argparse import ArgumentParser
from pathlib import Path
import json
import struct

ROOT=Path(__file__).resolve().parents[1]


def native(a):
	from native_test_core import Native,UC_M68K_REG_D7
	m=Native(a.rom,a.listing);s=m.s;entry=(s['Ring_Positions']+6)&0xFFFFFF
	pool=range(s['v_lvlobjspace'],s['v_lvlobjend'],s['object_size'])
	def setup(actor='v_player',tag=0x4000,path=0,lightning=True,full=False):
		m.start();m.put('v_player2','character_id',1);m.write('Camera_Max_Y_pos',0x7FF,2)
		for who in ('v_player','v_player2'):
			m.put(who,'obX',900,2);m.put(who,'obY',400,2)
		m.put(actor,'obX',600,2);m.put(actor,'obTopSolidBit',12+2*path)
		m.put(actor,'obStatusSecondary',0x21 if lightning else 0)
		m.cpu.mem_write(entry,struct.pack('>HHH',0,650 if lightning else 600,400|tag))
		for suffix in ('','_P2'):
			m.write('Ring_start_addr'+suffix,entry&65535,2);m.write('Ring_end_addr'+suffix,(entry+6)&65535,2)
		if full:
			for obj in pool:m.put(obj,'code',s['MS_Return'])
		return actor
	def status():return int.from_bytes(m.cpu.mem_read(entry,2),'big')
	def body():return next(obj for obj in pool if m.get(obj,'code')==s['AttractedRing'])
	def touch(actor,obj):
		m.put(actor,'obX',m.get(obj,'obX',2),2);m.put(actor,'obY',m.get(obj,'obY',2),2)
		m.write('Collision_response_list',2,2)
		m.cpu.mem_write((s['Collision_response_list']+2)&0xFFFFFF,(obj&65535).to_bytes(2,'big'))
		m.act('TouchResponse',actor,{UC_M68K_REG_D7:0x12345678})
		assert m.cpu.reg_read(UC_M68K_REG_D7)==0x12345678
	matrix=0
	for actor in ('v_player','v_player2'):
		for tag in (0,0x4000,0x8000):
			for path in (0,1):
				for lightning in (False,True):
					for full in (False,True):
						setup(actor,tag,path,lightning,full);m.act('Touch_Rings',actor)
						match=tag==0 or tag==(0x8000 if path else 0x4000)
						expected=0 if not match else s['RingStatus_Attracted'] if lightning and not full else 0x601
						assert status()==expected,(actor,tag,path,lightning,full,status())
						if expected==s['RingStatus_Attracted']:
							obj=body();m.act('AttractedRing',obj)
							assert bool(m.get(obj,'obGfx',2)&0x8000)==(tag==0x4000)
						matrix+=1
	transitions=0
	for owner,other in (('v_player','v_player2'),('v_player2','v_player')):
		for tag,path in ((0x4000,0),(0x8000,1),(0,0)):
			setup(owner,tag,path);m.act('Touch_Rings',owner);obj=body();m.act('AttractedRing',obj)
			m.put(other,'obTopSolidBit',14-2*path);touch(other,obj)
			if tag:
				assert m.get(obj,'code')==s['AttractedRing_Move'] and m.get(obj,'obRoutine')==0
				m.put(other,'obTopSolidBit',12+2*path);touch(other,obj)
			assert m.get(obj,'code')==s['Ring_Collect'];m.act('Ring_Collect',obj)
			assert status()==65535 and m.read('v_rings',2)==1
			setup(owner,tag,path);m.act('Touch_Rings',owner);obj=body();m.act('AttractedRing',obj)
			m.put(owner,'obTopSolidBit',14-2*path);m.act('AttractedRing_Move',obj)
			assert (not m.get(obj,'code') and status()==0) if tag else (m.get(obj,'code')==s['AttractedRing_Move'] and status()==s['RingStatus_Attracted'])
			if tag:
				setup(owner,tag,path);m.act('Touch_Rings',owner);obj=body();m.act('AttractedRing',obj)
				m.put(owner,'obStatusSecondary',0);m.act('AttractedRing_Move',obj)
				assert m.get(obj,'code')==s['LostRing_Move']
				assert bool(m.get(obj,'obGfx',2)&0x8000)==(tag==0x4000)
				m.put(other,'obTopSolidBit',14-2*path);touch(other,obj)
				assert m.get(obj,'code')==s['LostRing_Move']
				m.put(other,'obTopSolidBit',12+2*path);touch(other,obj)
				assert m.get(obj,'code')==s['LostRing_Collect']
				m.act('LostRing_Collect',obj)
				assert status()==65535 and m.read('v_rings',2)==1
				assert bool(m.get(obj,'obGfx',2)&0x8000)==(tag==0x4000)
			transitions+=1
	return dict(scan_matrix=matrix,owner_partner_transitions=transitions,
		initial_path_filter=True,source_priority=True,plane_change_releases_unawarded=True,
		moving_and_falling_pickups_filtered=True,shared_rings_cross_paths=True)


def game(a):
	from genesis_test_core import Genesis
	from check_object_course import boot_level
	from check_companion_followup import place
	from ring_layout import decode,expand
	g=Genesis(a.core,a.rom,a.listing,a.output.with_suffix(''),a.pal,system_directory=a.system_directory)
	s=g.s;cold=g.save();pool=range(s['v_lvlobjspace']&65535,s['v_lvlobjend']&65535,s['object_size']);report=[]
	def run(n=1):
		g.run(n);assert not g.read('v_errortype')
	def entry(x,y):
		return next((s['Ring_Positions']+(i+1)*6)&0xFFFFFF for i in range(300)
			if g.read(s['Ring_Positions']+(i+1)*6+2,2)==x and g.read(s['Ring_Positions']+(i+1)*6+4,2)==y)
	def scene(x,y,actor):
		for who in ('v_player','v_player2'):
			place(g,who,x,y-100);g.put(who,'obControl',0x81)
		place(g,actor,x,y);g.put(actor,'obControl',0x81)
		g.write('Camera_X_pos',max(0,x-152),2)
		camera_y=max(0,y-112)
		for limit in ('Camera_Y_pos','Camera_Min_Y_pos','Camera_Max_Y_pos','Camera_Max_Y_pos_target'):g.write(limit,camera_y,2)
		g.write('Screen_redraw_flag',1);run(32)
		# Keep the real loaded door and rails; suppress unrelated enemy contacts.
		g.placement_write(0,int.from_bytes(b'\x80'*g.placement_capacity(),'big'),g.placement_capacity())
		keep={s[n] for n in ('CollisionSwitcher_Revolve','CollisionSwitcher_Rail','SpindashDust')}
		for obj in pool:
			if g.get(obj,'code') not in keep:g.write(obj,0,s['object_size'])
	def claim(actor,record,tag,path):
		g.put(actor,'obTopSolidBit',0xC0D+0x202*path,2)
		g.put(actor,'obStatusSecondary',0x21);g.put(actor,'obControl',1)
		slot='v_shieldobj' if actor=='v_player' else 'v_shieldobj2'
		g.put(slot,'code',s['Obj38']);g.put(slot,'obParent',s[actor]&65535,2)
		g.put(slot,'obAnim',0);g.put(slot,'obPrevAni',255);g.put(slot,'obRoutine',0)
		run(2)
		assert g.read(record,2)==s['RingStatus_Attracted'],(actor,hex(record),hex(g.read(record,2)))
		obj=next(obj for obj in pool if g.get(obj,'code')==s['AttractedRing_Move'] and g.get(obj,'attracted_ring_record',2)==record&65535)
		assert bool(g.get(obj,'obGfx',2)&0x8000)==(tag==0x4000)
		return obj
	try:
		for era,directory in enumerate(('', 'past/', 'good future/', 'bad future/')):
			g.restore(cold);boot_level(g,zone=15,act=1,timezone=era,vram_clear=1);level=g.save()
			positions=expand(decode((ROOT/('level/rings/'+directory+'LV0F_2.bin')).read_bytes()))
			rx,ry=max(((x,y) for x,y in positions if y&0xC000==0x8000 and x<0x848),key=lambda p:p[0])
			for actor,partner in (('v_player','v_player2'),('v_player2','v_player')):
				g.restore(level);g.buttons=set();g.buttons2={4};scene(rx+56,ry&4095,actor);record=entry(rx,ry);ready=g.save()
				g.put(actor,'obTopSolidBit',0xC0D,2);g.put(actor,'obStatusSecondary',0x21);g.put(actor,'obControl',1)
				run(3);assert not g.read(record,2),('wrong-plane attraction',era,actor)
				g.restore(ready);body=claim(actor,record,0x8000,1)
				g.video.save(g.output/f'era{era}-{actor}-behind-curtain.png')
				place(g,partner,g.get(body,'obX',2),g.get(body,'obY',2));g.put(partner,'obTopSolidBit',0xC0D,2);g.put(partner,'obControl',1)
				run(2);assert g.read(record,2)==s['RingStatus_Attracted']
				assert g.get(body,'code')==s['AttractedRing_Move'],('wrong-plane partner',era,actor)
				g.put(partner,'obControl',0x81)
				# Freeze this genuinely claimed body until the actual half-turn's
				# last two ticks; this isolates the otherwise timing-dependent handoff.
				g.put(body,'code',s['MS_Return'])
				door=next(obj for obj in pool if g.get(obj,'code')==s['CollisionSwitcher_Revolve'] and g.get(obj,'obX',2)==0x848)
				x,y=g.get(door,'obX',2),g.get(door,'obY',2)
				place(g,actor,x-2,y+78-g.get(actor,'default_y_radius'))
				g.put(actor,'obVelY',0x100,2);g.put(actor,'obStatus',3);g.put(actor,'obTopSolidBit',0xE0F,2)
				g.buttons=set();g.buttons2={4}
				for _ in range(16):
					run()
					if g.get(actor,'obControl')==0x83:break
				else:raise AssertionError(('door entry',era,actor))
				poses=set()
				for _ in range(90):
					poses.add(g.get(actor,'obFrame'))
					if g.get(door,'switch_turn')==2:break
					run()
				else:raise AssertionError(('turn timing',era,actor))
				assert len(poses)>=3 and g.get(actor,'obTopSolidBit')==14
				g.put(body,'code',s['AttractedRing_Move']);run(4)
				assert g.get(actor,'obTopSolidBit')==12 and not g.get(actor,'obControl')
				assert not g.read(record,2),('reserved source not released',era,actor,g.read(record,2))
				assert g.get(body,'code')!=s['AttractedRing_Move']
				g.video.save(g.output/f'era{era}-{actor}-after-revolving-door.png')
				# A real primary-path cluster on the far side must remain above
				# the curtain while the same secondary-path cluster stays behind it.
				px,py=min((x,y) for x,y in positions if y&0xC000==0x4000 and 0x900<x<0xA00 and y&4095<0x100)
				g.restore(level);scene(px+56,py&4095,actor);primary_record=entry(px,py)
				claim(actor,primary_record,0x4000,0)
				g.video.save(g.output/f'era{era}-{actor}-foreground-ring.png')
				report.append(dict(era=era,actor=actor,authored_secondary_ring=[rx,ry&4095],
					authored_primary_ring=[px,py&4095],primary_priority=True,door=[x,y],
					turn_poses=len(poses),wrong_plane_scan_and_partner_blocked=True,unawarded_source_restored=True))
				print(report[-1],flush=True)
		return report
	finally:g.close()


def main():
	p=ArgumentParser(description=__doc__);p.add_argument('--rom',type=Path,default=ROOT/'s2built.bin')
	p.add_argument('--listing',type=Path,default=ROOT/'md-main.lst');p.add_argument('--core',type=Path)
	p.add_argument('--system-directory',type=Path);p.add_argument('--pal',action='store_true');p.add_argument('--output',type=Path,required=True)
	a=p.parse_args();report=game(a) if a.core else native(a)
	a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))


if __name__=='__main__':main()
