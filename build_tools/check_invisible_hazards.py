#!/usr/bin/env python3
"""Check dynamic TTSS hurt regions and the S3&K shield-state foundation.

Native and core modes use separate processes. Elemental status is fixture data;
pickup/art/ability integration is covered by check_elemental_shields.py.
"""
from pathlib import Path
import argparse
import json

ROOT = Path(__file__).resolve().parents[1]


def native(a):
	from native_test_core import Native, UC_M68K_REG_A1, UC_M68K_REG_A2, UC_M68K_REG_D3, UC_M68K_REG_D7
	m = Native(a.rom, a.listing)
	s = m.s
	root = s['v_lvlobjspace']
	mask = (0, 64, 16, 32)
	kinds = (0, 1, 0x11, 0x21, 0x41)
	def setup(kind=0, size=0x11, status=0, who='v_player', rings=20):
		m.start()
		m.write('v_rings', rings, 2)
		for actor in ('v_player','v_player2'):
			m.put(actor,'obX',600,2)
			m.put(actor,'obY',500,2)
		m.put(root,'code',s['InvisibleHazard'])
		m.put(root,'obX',240,2)
		m.put(root,'obY',240,2)
		m.put(root,'obSubtype',(kind<<8)|size,2)
		m.act('InvisibleHazard',root)
		m.put(who,'obStatusSecondary',status)
		return root
	def tick():
		m.act('InvisibleHazard_Update',root,{UC_M68K_REG_D7:0x13572468})
		assert m.cpu.reg_read(UC_M68K_REG_D7)==0x13572468
	constructors = 0
	for kind in range(4):
		for size in range(256):
			setup(kind,size)
			assert m.get(root,'obActWid')==((size>>4)+1)*8
			assert m.get(root,'obHeight')==((size&15)+1)*8
			assert m.get(root,'InvisibleHazard_ShieldMask')==mask[kind]
			assert m.get(root,'code')==s['InvisibleHazard_Update']
			constructors += 1
	for kind in range(4,256):
		setup(kind,0xF1)
		assert m.get(root,'InvisibleHazard_ShieldMask')==0
		assert (m.get(root,'obActWid'),m.get(root,'obHeight'))==(128,16)
		constructors += 1
	contacts = 0
	for who in ('v_player','v_player2'):
		for size in (0,0x11,0xF0,0x0F,0xFF):
			for kind in range(4):
				for status in kinds:
					setup(kind,size,status,who)
					m.put(who,'obX',240,2)
					m.put(who,'obY',240,2)
					tick()
					immune = bool(status&mask[kind])
					assert m.get(who,'obRoutine')==(2 if immune else 4),(who,kind,size,status)
					assert m.get(who,'obStatusSecondary')==(status if immune else 0)
					assert not m.get(root,'obColType'), 'No NPC collision-size entry is used'
					contacts += 1
	# Edges extend by the actual actor's touch bounds; both dimensions span 16-256.
	edges = 0
	for who in ('v_player','v_player2'):
		for size in (0,0x11,0xF0,0x0F,0xFF):
			w,h = ((size>>4)+1)*8, ((size&15)+1)*8
			for dx,dy,hit in ((0,0,True),(-w-7,0,True),(w+7,0,True),
					(-w-9,0,False),(w+9,0,False),(0,-h-15,True),(0,h+15,True),
					(0,-h-17,False),(0,h+17,False)):
				setup(0,size,1,who)
				m.put(who,'obX',240+dx,2)
				m.put(who,'obY',240+dy,2)
				tick()
				assert (m.get(who,'obRoutine')==4)==hit,(who,size,dx,dy)
				edges += 1
	# Matching tags without the active-shield bit are not real protection.
	for kind in range(1,4):
		setup(kind,status=mask[kind],rings=0)
		m.put('v_player','obX',240,2);m.put('v_player','obY',240,2)
		tick()
		assert m.get('v_player','obRoutine')==6
		assert not m.get('v_player','obStatusSecondary')&s['PlayerShield_AllMask']
	guards = 0
	for who in ('v_player','v_player2'):
		for blocked in ('invincible','flash-high','dead','hurt','missing','locked','placement','frame-cycle'):
			setup(0,status=0x11,who=who)
			m.put(who,'obX',240,2);m.put(who,'obY',240,2)
			if blocked=='invincible':m.put(who,'obStatusSecondary',0x13)
			elif blocked=='flash-high':m.put(who,'flashtime',0x100,2)
			elif blocked=='dead':m.put(who,'obRoutine',6)
			elif blocked=='hurt':m.put(who,'obRoutine',4)
			elif blocked=='missing':m.put(who,'code',0)
			elif blocked=='locked':m.put(who,'obControl',0x80)
			else:m.write('Debug_placement_mode',1 if blocked=='placement' else 2,2)
			before=m.get(who,'obStatusSecondary')
			tick()
			assert m.get(who,'obStatusSecondary')==before,blocked
			guards += 1
	# Simultaneous actors cannot borrow their partner's immunity.
	setup(2,status=0x11)
	for actor,status in (('v_player',0x11),('v_player2',0x41)):
		m.put(actor,'obX',240,2);m.put(actor,'obY',240,2);m.put(actor,'obStatusSecondary',status)
	tick()
	assert m.get('v_player','obRoutine')==2 and m.get('v_player','obStatusSecondary')==0x11
	assert m.get('v_player2','obRoutine')==4 and not m.get('v_player2','obStatusSecondary')
	# Global damage, classic replacements and death clear every old shield-kind bit.
	for actor in ('v_player','v_player2'):
		for element in (0,16,32,64,112):
			setup()
			m.put(actor,'obStatusSecondary',1|element|4)
			m.act('HurtSonic',actor,{UC_M68K_REG_A2:root&0xFFFFFF})
			assert m.get(actor,'obStatusSecondary')==4
			m.put(actor,'obStatusSecondary',1|element|2)
			m.act('Player_ClearPowerUps',actor)
			assert not m.get(actor,'obStatusSecondary')&s['PlayerPowerup_Mask']
			m.put(actor,'obStatusSecondary',1|element|2)
			m.act('Monitor_SetShield',regs={UC_M68K_REG_A2:s[actor]&0xFFFFFFFF,UC_M68K_REG_D3:1})
			assert m.get(actor,'obStatusSecondary')==3
	# The stage snapshot retains the new bits without preserving transient locks.
	for status in (0x17,0x27,0x47):
		setup()
		m.write('Starpost_BonusActive',1)
		m.cpu.mem_write((s['Ring_Positions']+6)&0xFFFFFF,bytes.fromhex('0000FFFF0000'))
		m.put('v_player','obStatusSecondary',status|128)
		m.act('Starpost_BonusSave')
		assert int.from_bytes(m.cpu.mem_read(s['Starpost_BonusPlayers']&0xFFFFFF,1),'big')==status
		m.cpu.mem_write(s['ChangeMusicTempo'],bytes.fromhex('4E75')) # sound-port boundary
		m.put('v_player','obStatusSecondary',0)
		m.act('Starpost_BonusRestorePlayers')
		assert m.get('v_player','obStatusSecondary')==status, 'Recreating a shield effect must retain the saved element'
	rom=a.rom.read_bytes()
	entries=s['Debug_GHZ4']+2
	count=int.from_bytes(rom[s['Debug_GHZ4']:entries],'big')
	debug_types=[int.from_bytes(rom[p+s['DebugEntry_subtype']:p+s['DebugEntry_subtype']+2],'big') for p in range(entries,entries+count*s['DebugEntry_size'],s['DebugEntry_size']) if int.from_bytes(rom[p+s['DebugEntry_code']:p+s['DebugEntry_code']+4],'big')==s['InvisibleHazard']]
	assert debug_types==[0x11,0x111,0x211,0x311]
	# The original wall remains non-harmful and uses the same nibble geometry.
	for size in (0,0x11,0xFF):
		setup(status=1)
		m.put(root,'code',s['SMZ_Invisibarrier']);m.put(root,'obSubtype',size,2);m.put(root,'obRoutine',0)
		m.act('SMZ_Invisibarrier',root)
		assert m.get(root,'obActWid')==((size>>4)+1)*8 and m.get(root,'obHeight')==((size&15)+1)*8
	return dict(constructor_cases=constructors,contact_cases=contacts,edge_cases=edges,
		guard_cases=guards,independent_actor_immunity=True,complete_shield_loss_and_snapshot=True,
		harmless_wall_preserved=True)


def game(a):
	from genesis_test_core import Genesis
	from check_object_course import boot_level
	from check_companion_followup import isolate,place,spawn
	g=Genesis(a.core,a.rom,a.listing,a.output.with_suffix(''),a.pal,system_directory=a.system_directory)
	s=g.s;initial=g.save();report=[]
	try:
		for player in (0,2):
			g.restore(initial);boot_level(g,zone=0,act=3,player=player);isolate(g)
			g.placement_write(0,int.from_bytes(b'\x80'*g.placement_capacity(),'big'),g.placement_capacity())
			for actor in ('v_player','v_player2'):
				place(g,actor,600,400);g.put(actor,'obControl',0x81)
			g.write('Camera_X_pos',440,2);g.write('Camera_X_pos_coarse_back',256,2);g.write('Camera_Y_pos',424,2)
			base=g.save();cases=0
			actors=('v_player',) if player else ('v_player','v_player2')
			for who in actors:
				for kind in range(4):
					for status in (0,1,0x11,0x21,0x41):
						g.restore(base)
						region=spawn(g,'InvisibleHazard',600,540,(kind<<8)|0x31)
						place(g,who,600,540);g.put(who,'obControl',1);g.put(who,'obStatusSecondary',status)
						g.run(3)
						assert not g.read('v_errortype')
						immune=bool(status&(0,64,16,32)[kind])
						assert g.get(who,'obRoutine')==(2 if immune else 4),(player,who,kind,status,g.get(who,'obRoutine'))
						assert g.get(who,'obStatusSecondary')==(status if immune else 0)
						assert not g.get(region,'obColType')
						if status==0x11 and who=='v_player':g.video.save(g.output/f'player{player}-type{kind}-fire-tag.png')
						cases += 1
			# Debug preview updates retain all four types and the maximum dimensions.
			g.restore(base)
			g.write('Debug_placement_mode',1,2)
			g.run(2)
			seen=[]
			for kind in range(4):
				region=spawn(g,'InvisibleHazard',504+kind*48,520,(kind<<8)|0xFF)
				g.run(2)
				assert g.get(region,'obActWid')==128 and g.get(region,'obHeight')==128
				seen.append(g.get(region,'InvisibleHazard_ShieldMask'))
			assert seen==[0,64,16,32]
			g.video.save(g.output/f'player{player}-debug-regions.png')
			report.append(dict(player=player,contact_cases=cases,types=4,max_size_256=True))
			print(report[-1],flush=True)
		return report
	finally:g.close()


def main():
	p=argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom',type=Path,default=ROOT/'s2built.bin')
	p.add_argument('--listing',type=Path,default=ROOT/'md-main.lst')
	p.add_argument('--core',type=Path);p.add_argument('--system-directory',type=Path)
	p.add_argument('--pal',action='store_true');p.add_argument('--output',type=Path,required=True)
	a=p.parse_args();report=game(a) if a.core else native(a)
	a.output.parent.mkdir(parents=True,exist_ok=True)
	a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))


if __name__=='__main__':main()
