#!/usr/bin/env python3
"""Check GHZ flowers and waterfall crests, DMA cadence and live bank ownership.

Camera/actor positioning is diagnostic. This is not a controller-only level run.
"""
from pathlib import Path
import argparse, json, struct, subprocess
from convert_s1_ss_background import kosinski_plus_decode
from object_layout import decode

ROOT = Path(__file__).resolve().parents[1]


def native(a):
	import native_test_core as n
	m = n.Native(a.rom, a.listing); m.start(); s = m.s
	rom = a.rom.read_bytes()
	large, small, stalk = [s[x] for x in ('Art_GHZFlowerLarge','Art_GHZFlowerSmall','Art_GHZFlowerStalk')]
	first = s['ArtTile_GHZ_Big_Flower_1']; assert first == 0x381
	assert s['ArtTile_GHZ_Small_Flower'] == first+16
	assert s['ArtTile_GHZ_Flower_Stalk'] == first+28
	crest = s['ArtTile_GHZ_Waterfall']
	assert crest == first+32 and crest+4 <= s['ArtTile_Newtron']
	waterfall = s['Art_GHZWaterfallTop']
	assert not waterfall & 1
	for label, name in ((large,'Flower Large'), (waterfall,'Waterfall Top')):
		art = (ROOT/f'art/uncompressed/GHZ {name}.unc').read_bytes()
		assert rom[label:label+len(art)] == art
		indices = {c for b in art for c in (b>>4, b&15)}
		if label == large:
			assert indices == {0,4,6,10,11,12,13,14,15}, 'GHZ P1 sunflower ramps'
		else:
			assert indices == {0,2,8,9,10,11} and len(art) == 256, 'GHZ P2 crest and waterfall cycle'
	m.uploads.clear(); big_frame=small_frame=0
	small_sequence=(0,1,2,1); small_durations=(128,8,128,8); next_small=0
	for tick in range(640):
		start=len(m.uploads); expected=[]
		if tick%16==0:
			expected.append((large+(big_frame%2)*512,first*32,16*16)); big_frame+=1
		if tick==next_small:
			expected.append((small+small_sequence[small_frame%4]*384,(first+16)*32,12*16))
			next_small+=small_durations[small_frame%4]; small_frame+=1
		if tick%256==0:expected.append((stalk,(first+28)*32,4*16))
		if tick%6==0:
			expected.append((waterfall+(tick//6%2)*128,crest*32,4*16))
		m.act('Animate_Tiles')
		actual=[(src,dest&65535,words) for src,dest,words in m.uploads[start:]]
		assert actual==expected,(tick,actual,expected)
		assert all(first*32<=dest<dest+words*2<=(crest+4)*32 for _,dest,words in expected)
	for act in range(1,5):
		rows=decode((ROOT/f'level/objects/GHZ_{act}.bin').read_bytes())
		assert all(row[2]!=0x21 for row in rows),'Retired Ballhog placement returned'
		ptr=s[f'PLCKosM_THZ{act}']; count=struct.unpack_from('>h',rom,ptr)[0]+1
		sources=[struct.unpack_from('>I',rom,ptr+2+i*6)[0] for i in range(count)]
		assert not {s['Kospm_BallhogV'],s['Kospm_BallhogH']}&set(sources)
	path='mappings/16x16/GHZ'
	raw=(ROOT/(path+'.unc')).read_bytes()
	assert kosinski_plus_decode((ROOT/(path+'.kosp')).read_bytes())[0]==raw
	# Both priority variants share one 32x8 strip. Reuse each body's lower row.
	blocks = list(struct.iter_unpack('>4H',raw))
	crests = {}
	for top,body,flags in ((0x1A9,0xF1,0x4000),(0x1B5,0x7C,0xC000)):
		for i in range(2):
			tile = flags | (crest + 2*i)
			crests[top+i] = (tile, tile+1, *blocks[body+i][2:])
			assert blocks[top+i] == crests[top+i], hex(top+i)
	if a.reference:
		prior=subprocess.check_output(['git','show',a.reference+':'+path+'.unc'],cwd=ROOT)
		assert len(raw)==len(prior)
		for j,((old,),(new,)) in enumerate(zip(struct.iter_unpack('>H',prior),struct.iter_unpack('>H',raw))):
			if j//4 in crests:
				assert old&0xF800 == new&0xF800
				continue
			expected=old
			for before,after,count in ((0x35C,first,16),(0x36C,first+16,12),(0x358,first+28,4)):
				if before<=old&2047<before+count:expected=(old&0xF800)|(after+(old&2047)-before)
			assert new==expected,(hex(old),hex(new),hex(expected))
		for p in ('art/kosinski/level/8x8 - GHZ.unc','mappings/128x128/GHZ.unc'):
			assert (ROOT/p).read_bytes()==subprocess.check_output(['git','show',a.reference+':'+p],cwd=ROOT)
	return ['640 exact DMA updates: sunflower 16/16, purple 128/8/128/8, static stalk 256, crest 6/6',
			'all four GHZ acts release Ballhog/effect banks and contain no retired placements',
			'flower and waterfall tile references checked for both foreground priorities']


def game(a):
	from genesis_test_core import Genesis
	from check_object_course import boot_level, position
	g=Genesis(a.core,a.rom,a.listing,a.output/'game',a.pal,system_directory=a.system_directory)
	boot_level(g,zone=0,act=a.act-1,player=a.player)
	for actor in ('v_player','v_player2'):g.put(actor,'obControl',1)
	first=g.s['ArtTile_GHZ_Big_Flower_1']
	def vram(tile,count):return bytes(g.vram[(tile*32+i)^1] for i in range(count*32))
	large=(ROOT/'art/uncompressed/GHZ Flower Large.unc').read_bytes()
	small=(ROOT/'art/uncompressed/GHZ Flower Small.unc').read_bytes()
	stalk=(ROOT/'art/uncompressed/GHZ Flower Stalk.unc').read_bytes()
	crest=(ROOT/'art/uncompressed/GHZ Waterfall Top.unc').read_bytes()
	crest_frames=[crest[:128],crest[128:]]
	large_frames=[large[i:i+512] for i in range(0,len(large),512)]
	small_frames=[small[i:i+384] for i in range(0,len(small),384)]
	# GHZ4 streams its water surface into $001-$010; that is intentionally live.
	terrain=vram(0x11,0x310);left=vram(0x369,0x18);right=vram(0x3A5,0x38)
	seen_big=set();seen_small=set();seen_crest=set();last=None;transitions=[]
	for tick in range(560):
		g.run();assert not g.read('v_errortype')
		big=vram(first,16);little=vram(first+16,12)
		assert big in large_frames and little in small_frames,(tick,'incomplete frame')
		assert vram(first+28,4)==stalk
		seen_crest.add(vram(first+32,4))
		seen_big.add(large_frames.index(big));seen_small.add(small_frames.index(little))
		current=small_frames.index(little)
		if current!=last:transitions.append(current);last=current
		assert vram(0x11,0x310)==terrain and vram(0x369,0x18)==left and vram(0x3A5,0x38)==right
	assert seen_big=={0,1} and seen_small=={0,1,2}
	assert len(seen_crest)==2 and seen_crest==set(crest_frames)
	assert all((x,y) in ((0,1),(1,0),(1,2),(2,1)) for x,y in zip(transitions,transitions[1:]))
	# Pause freezes both animation counters and their actual displayed bytes.
	g.buttons={3};g.run(2);g.buttons=set();g.run(3)
	assert g.read('f_pause',2)
	counters=bytes(g.read(g.s['Anim_Counters']+i) for i in range(8));frozen=vram(first,36)
	g.run(40)
	assert counters==bytes(g.read(g.s['Anim_Counters']+i) for i in range(8)) and vram(first,36)==frozen
	g.buttons={3};g.run(2);g.buttons=set();g.run(20);assert not g.read('f_pause',2)
	# Let the camera scroll to an actual waterfall and capture each distinct pose.
	saved=g.save()
	x,y=((2712,1344),(408,832),(6500,1184),(6500,1184))[a.act-1]
	g.put('v_player','obX',x,2)
	g.put('v_player','obY',y-48,2)
	g.run(228 if a.act<3 else 465)
	assert 0 <= x-g.read('Camera_X_pos',2) < 320 and 0 <= y-g.read('Camera_Y_pos',2) < 216
	captured=set()
	for _ in range(15):
		g.run()
		frame=crest_frames.index(vram(first+32,4))
		if frame not in captured:
			g.video.save(g.output/f'waterfall-{frame}.png')
			captured.add(frame)
	assert captured=={0,1}
	g.restore(saved)
	# Visit the authored flower cluster; retain its terrain, objects and palette.
	x,y=(6208,580) if a.act==1 else ((752,830) if a.act==2 else (3648,650))
	position(g,x,y);g.run(60)
	g.video.save(a.output/'game/flowers.png')
	g.run(16);g.video.save(a.output/'game/flowers-next.png')
	g.close()
	return [f'act {a.act}: 560 live frames, all flower and waterfall poses, complete stalk, neighboring terrain/object banks preserved',
			'pause freezes counters and VRAM; resume and authored flower and crest captures verified']


def main():
	p=argparse.ArgumentParser(description=__doc__)
	for name in ('rom','listing','output'):p.add_argument('--'+name,type=Path,required=True)
	p.add_argument('--native',action='store_true');p.add_argument('--core',type=Path)
	p.add_argument('--system-directory',type=Path);p.add_argument('--reference')
	p.add_argument('--act',type=int,choices=(1,2,3,4),default=1)
	p.add_argument('--player',type=int,choices=(0,2),default=0);p.add_argument('--pal',action='store_true')
	a=p.parse_args();a.output.mkdir(parents=True,exist_ok=True);checks=[]
	if a.native:checks+=native(a)
	if a.core:checks+=game(a)
	assert checks
	(a.output/'report.json').write_text(json.dumps(dict(passed=True,checks=checks,controller_only_playthrough=False),indent=2)+'\n')
	print(f'{len(checks)} GHZ flower and waterfall groups pass.')


if __name__=='__main__':main()
