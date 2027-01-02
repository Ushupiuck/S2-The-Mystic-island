#!/usr/bin/env python3
"""Import both Metallic Madness acts' four terrain eras and resident art banks.

Read-only source: Ushupiuck/scddisasm test-1, 791253ba1922d7c4142a40975860d1b3bb37b9f7.
Every 256px source chunk retains all four 128px quadrants, including unplaced
and duplicate pieces. Sixteen exact CD collision profiles fill unused shared
slots. Act 2 uses the shared $69 ramp, including its standard angle.
"""
from pathlib import Path
import argparse
import json
import re
import struct

from convert_s1_ss_background import kosinski_plus,kosinski_plus_decode
from import_ehz2_pp_background import nemesis
from level_layout import encode as encode_layout
from ring_layout import RingGroup, PRIMARY, SECONDARY, SHARED, encode as encode_rings
from sprite_palette import PLAYER_FROM_S1,remap_line,remap_tile_bank
from terrain_collision import BANK_FILES,read_bank,remap_geometry,reflect

ROOT=Path(__file__).resolve().parents[1]
SOURCE_REVISION='791253ba1922d7c4142a40975860d1b3bb37b9f7'
ERAS=(('a','Present','present',''),('b','Past','past','past/'),
	('c','Good Future','good Future','good future/'),
	('d','Bad Future','bad future','bad future/'))
# CD MMZ uses gray slots 5/7/8 and green slots 9/A. It does not have the
# legacy S2 slot arrangement: blindly replacing slots 7-9 loses dark green.
ENEMY_FROM_MMZ=(0,1,12,11,10,7,6,8,9,2,5,4,13,14,15,3)
CD_PROFILES={0x40:0xCC,0x7A:0xCD,0x7B:0xCE,0x7D:0xCF,
	0x7F:0xD0,0x80:0xD8,0xB5:0xD9,0x4C:0xDA,0x6F:0xDB,
	0x70:0xDC,0xA1:0xF5,0xC4:0xF6,0xD1:0xF7,0xD2:0xF8,0xD3:0xF9,0xD4:0xFA}
CD_BANK=('collision_columns.bin','collision_rows.bin','collision_angles.bin')
WATER_TILES=16
ERA_MASKS = (0x40, 0x20, 0x80, 0x80)
# Same source spacing in S1 and CD, including the diagonal ring chains.
RING_STEPS = (
	(16, 0), (24, 0), (32, 0), (0, 16), (0, 24), (0, 32),
	(16, 16), (24, 24), (32, 32), (-16, 16), (-24, 24), (-32, 32),
	(16, 8), (24, 16), (-16, 8), (-24, 16),
)


def pack(raw):
	encoded=bytes(kosinski_plus(raw))
	assert kosinski_plus_decode(encoded)[0]==raw
	return encoded


def expand_chunks(raw):
	assert len(raw)%512==0
	chunks=[bytes(128)]
	for base in range(0,len(raw),512):
		for qy in range(2):
			for qx in range(2):
				words=[]
				for by in range(8):
					for bx in range(8):
						w=struct.unpack_from('>H',raw,base+(qy*8+by)*32+(qx*8+bx)*2)[0]
						assert w&0x7FF<1024,'CD block ID exceeds the resident block format'
						words.append((w&0x3FF)|(w&0x1800)>>1|(w&0x6000)>>1|(w&0x6000)<<1)
				chunks.append(struct.pack('>64H',*words))
	assert len(chunks)<=1024
	return b''.join(chunks)


def expand_layout(raw,source_chunks,layer_chunks=None):
	width,height=raw[0]+1,raw[1]+1
	assert len(raw)==width*height+2
	rows=[]
	for y in range(height*2):
		row=[]
		for x in range(width*2):
			chunk=raw[2+(y//2)*width+x//2]
			flag=chunk&128;chunk&=127
			if flag and layer_chunks is None:raise ValueError('Layered foreground needs paired collision paths')
			assert chunk<=source_chunks,(chunk,source_chunks)
			quarter=(y&1)*2+(x&1)
			row.append(layer_chunks[chunk][quarter] if flag else 1+(chunk-1)*4+quarter if chunk else 0)
		rows.append(row)
	return rows


# CD's alternate collision chunks. Ordinary foreground art stays unchanged;
# each layer-marked placement selects paired primary/secondary block profiles.
MMZ2_LAYER_CHUNKS={0x46:0x6A,0x48:0x6B,0x4A:0x6C,0x10:0x6D,0x63:0x6E,0x43:0x6F}


def paired_layers(raw,blocks,chunks,indices,bank):
	width,height=raw[0]+1,raw[1]+1
	assert width<=64 and height<=8
	flags=bytearray(64)
	for i,chunk in enumerate(raw[2:]):
		if chunk&128:flags[(i//width)*8+(i%width)//8]|=1<<((i%width)&7)
	blocks=bytearray(blocks);indices=bytearray(indices)
	parts=[chunks[i:i+128] for i in range(0,len(chunks),128)]
	original_count=len(parts)
	chunk_lookup={data:i for i,data in enumerate(parts)}
	block_lookup={(bytes(blocks[i*8:i*8+8]),bytes(indices[i*2:i*2+2])):i for i in range(len(blocks)//8)}
	layers={};created=0
	for normal in sorted({c&127 for c in raw[2:] if c&128}):
		alternate=MMZ2_LAYER_CHUNKS.get(normal,normal)
		if alternate==normal:
			layers[normal]=tuple(1+(normal-1)*4+q for q in range(4));continue
		assert 1+(alternate-1)*4+3<original_count,('Missing authored alternate chunk',normal,alternate)
		converted=[]
		for q in range(4):
			front=struct.unpack('>64H',parts[1+(normal-1)*4+q])
			back=struct.unpack('>64H',parts[1+(alternate-1)*4+q]);row=[]
			for w,v in zip(front,back):
				b=w&1023;c=indices[(v&1023)*2]
				if c:
					profile=reflect(bank[c],((w^v)>>10)&3)
					matches=[i for i,p in enumerate(bank) if reflect(p,0)[:2]==profile[:2] and (bool(p[2]&1) if profile[2]&1 else p[2])==(True if profile[2]&1 else profile[2])]
					assert matches,('A layer needs an exact reflected collision profile',normal,b,c,profile)
					c=matches[0]
				pair=bytes((indices[b*2],c));pixels=bytes(blocks[b*8:b*8+8]);key=pixels,pair
				if key not in block_lookup:
					block_lookup[key]=len(blocks)//8;blocks+=pixels;indices+=pair;created+=1
				row.append((w&0x3C00)|((v&0x3000)<<2)|block_lookup[key])
			payload=struct.pack('>64H',*row)
			if payload not in chunk_lookup:chunk_lookup[payload]=len(parts);parts.append(payload)
			converted.append(chunk_lookup[payload])
		layers[normal]=tuple(converted)
	assert len(blocks)//8<=768 and len(parts)<=1024,(len(blocks)//8,len(parts))
	return bytes(blocks),b''.join(parts),bytes(indices),layers,bytes(flags),dict(paired_blocks=created,paired_chunks=len(parts)-original_count)



def collision_bank(source):
	original=read_bank(ROOT/'collision')
	bank=list(original)
	cd=read_bank(source/'src/maps',CD_BANK)
	for old,new in CD_PROFILES.items():
		if bank[new]!=cd[old]:
			assert not any(bank[new][0]+bank[new][1]),f'Collision slot ${new:X} is occupied'
			for path in (ROOT/'collision').glob('*/*.bin'):
				assert new not in path.read_bytes(),f'Collision slot ${new:X} is referenced by {path}'
			bank[new]=cd[old]
	for i in range(256):
		if i not in CD_PROFILES.values():assert bank[i]==original[i]
	arrays=(b''.join(bytes(v&255 for v in p[0]) for p in bank),
		b''.join(bytes(v&255 for v in p[1]) for p in bank),bytes(p[2] for p in bank))
	return cd,bank,dict(zip(('collision/'+name for name in BANK_FILES),arrays))


def table_values(text,label,kind):
	body=re.split(r'^\S[^\n]*:',text.split(label+':',1)[1],maxsplit=1,flags=re.M)[0]
	values=[]
	for line in body.splitlines():
		line=line.split(';',1)[0]
		m=re.search(r'\bdc\.'+kind+r'\s+(.+)',line)
		if m:values.extend(v.strip() for v in m[1].split(','))
	return values


def number(value):return int(value.replace('$','0x'),0)


def animations(source,constants,act=1):
	"""Retain CD timing while sharing equal raw frame payloads across eras."""
	atlas=bytearray();unique={};text=[f'; Imported MMZ{act} palette/terrain animation data; see import_metallic_madness.py.',
		f'; Pixel art is editable in art/uncompressed/MMZ{act} Animated.unc.','']
	specs={
		'a':('Present',(('byte_20EB0C',0x1FD,8),('byte_20EB1E',0x205,8),
			('byte_20EB30',0x20D,16),('byte_20EA96',0x1ED,16),('byte_20EB42',0x21D,4))),
		'd':('BadFuture',(('unk_20EC56',0x228,8),('unk_20EC68',0x230,8),
			('unk_20EC7A',0x238,16),('unk_20EC8C',0x248,4))),
		'c':('GoodFuture',(('unk_20EADA',0x216,8),('unk_20EAEC',0x21E,8),
			('unk_20EAFE',0x226,16)))}
	if act==2:
		specs={
			'a':('Present',(('byte_20FA18',0x222,8),('byte_20FA2A',0x22A,8),('byte_20FA3C',0x232,16),('byte_20FA4E',0x242,4),('byte_20FA6C',0x246,4))),
			'b':('Past',(('unk_20FBD8',0x23A,4),)),
			'c':('GoodFuture',(('unk_20FD3A',0x21E,8),('unk_20FD4C',0x226,8),('unk_20FD5E',0x22E,16),('unk_20FD70',0x242,4))),
			'd':('BadFuture',(('unk_20FC40',0x235,8),('unk_20FC52',0x23D,8),('unk_20FC64',0x245,16),('unk_20FC76',0x255,4),('unk_20FC94',0x259,4)))}
	report=[]
	for era,(title,entries) in specs.items():
		data=(source/f'src/r8/data_{act}{era}.asm').read_text()
		files=dict(re.findall(r'^(\w+):\s*\n\s*incbin\s+"([^"]+)"',data,re.M))
		anim=(source/f'src/r8/stage_gfx_animate_{act}{era}.asm').read_text()
		text.append(f'AnimCue_MMZ{act}_{title}:\tzoneanimstart')
		for i,(label,target,count) in enumerate(entries,1):
			values=[number(v) for v in table_values(anim,label,'b')]
			pointers=table_values(anim,label,'l')
			if len(values)>2:
				assert len(values)==2+values[0]*2
				steps=list(zip(values[2::2],values[3::2]))
			else:
				assert values[1]==len(pointers)
				steps=[(values[0],i) for i in range(len(pointers))]
			offsets=[]
			for pointer in pointers:
				frame=(source/files[pointer]).read_bytes()
				assert len(frame)>=count*32,(pointer,len(frame),count)
				frame=frame[:count*32]
				if frame not in unique:
					unique[frame]=len(atlas)//32
					atlas.extend(frame)
				offsets.append(unique[frame])
			base=min(offsets)
			assert max(offsets)-base<=255,'Animation byte offset requires a local frame bank'
			target+=WATER_TILES
			dest=f'ArtTile_MMZ{act}_{title}_Anim{i}'
			decl=re.search(r'^'+dest+r':\s*equ\s+\$([\da-fA-F]+)\b',constants,re.M)
			assert decl and int(decl[1],16)==target,('Animation allocation',dest)
			# CD starts with step 1; Dynamic_Normal starts at 0. Rotate the
			# declarative script, preserving frame order and all hold durations.
			steps=steps[1:]+steps[:1]
			text.append(f'\t\tzoneanimdecl -1,Art_MMZ{act}Animated+{base}*32,{dest},{len(steps)},{count}')
			for duration,frame in steps:
				assert 0<=duration<128 and frame<len(offsets)
				text.append(f'\t\tdc.b {offsets[frame]-base},{duration}')
			text.append('\t\teven')
			report.append(dict(era=title,slot=i,tile=target,count=count,
				steps=[dict(duration=d,frame=f) for d,f in steps],source=pointers,offsets=offsets))
		text.extend(('\t\tzoneanimend',''))
	if 'b' not in specs:
		text.extend((f'AnimCue_MMZ{act}_Past:\tdc.w -1',''))
	for era,title,_,_ in ERAS:
		key=title.replace(' ','')
		pal=(source/f'src/r8/palette_cycle_{era}.asm').read_text()
		initial=pal.split('\nCycleColor:',1)[0]
		pairs=re.findall(r'lea\s+(\w+),a1\s*\n\s*lea\s+(\w+),a2',initial)
		# CyclePalette always updates $26-$28. The act branch then selects
		# its own background scripts. Good Future returns early in Act 2.
		first,second={'a':(3,3),'b':(2,2),'c':(1,0),'d':(3,3)}[era]
		assert act in (1,2) and len(pairs)==3+first+second+(3 if era=='d' else 0)
		if act==1:
			pairs=pairs[:3+first]
		else:
			pairs=pairs[:3]+pairs[3+first:3+first+second]
		text.append(f'MMZ{act}_Pal{key}:')
		text.append(f'\t\tdc.w {len(pairs)-1}')
		cycles=[]
		for j,(script,colors) in enumerate(pairs):
			steps=[number(v) for v in table_values(pal,script,'b')]
			values=[number(v) for v in table_values(pal,colors,'w')]
			slot,count=steps[:2];steps=list(zip(steps[2::2],steps[3::2]))
			assert len(steps)==count
			if era=='c' and slot==0x31:
				# The source pairs are displaced at the long holds, indexing
				# code as colors $16/$42. Restore the six in-range flash steps.
				assert steps==[(2,0),(2,1),(2,0x16),(0,2),(1,0x42),(2,0)]
				steps=[(2,0),(2,1),(0x16,0),(2,1),(0x42,2),(2,0)]
			assert all(0<=d<128 and 0<=c<len(values) for d,c in steps),(era,slot,steps)
			text.extend((f'\t\tdc.w v_palette+${slot:X}*2,{count-1}',f'\t\tdc.l .cycle{j}'))
			cycles.append((steps,values))
		for j,(steps,values) in enumerate(cycles):
			text.append(f'.cycle{j}:')
			for duration,color in steps:
				text.extend((f'\t\tdc.b {duration},0',f'\t\tdc.w ${values[color]:03X}'))
		text.append('')
	text.append('')
	outputs={f'art/uncompressed/MMZ{act} Animated.unc':bytes(atlas),
		f'_inc/Metallic Madness'+('' if act==1 else ' 2')+' Animation Data.asm':('\r\n'.join(text).rstrip()+'\r\n').encode()}
	return outputs,dict(tiles=len(atlas)//32,bytes=len(atlas),streams=report)


def bare_saw_frames(rows):
	"""Reuse the blade tiles from the two repeating faces of the rail saw."""
	blade_pair = [row[-8:] for row in rows[:2]]
	assert len(rows) == 18 and all(row[-8:] == blade_pair[i % 2] for i, row in enumerate(rows))
	return rows + blade_pair


def sprites(source,constants):
	"""Keep one resident atlas and load only the art differing in Past/GF."""
	from import_palmtree_enemies import mapping as cd_mapping
	from check_sprite_assets import frames
	from build_seesaw_art import encode as encode_sprites
	from build_end_art import pack_moduled
	from sprite_art import pack_rectangles,find_tiles
	from sprite_palette import remap_pixels
	from check_boss_shared_art import raster
	base=int(re.search(r'^ArtTile_MMZ_Atlas:\s*equ\s+\$([\da-fA-F]+)',constants,re.M)[1],16)
	limit=int(re.search(r'^ArtTile_MMZ_Atlas_End:\s*equ\s+\$([\da-fA-F]+)',constants,re.M)[1],16)
	identity=tuple(range(16));palettes=(PLAYER_FROM_S1,ENEMY_FROM_MMZ,identity,identity)
	# Each tuple is mapping file, root, selected frames, palette by frame.
	specs=(('Vanish','vanish_platform',[('vanish_platform','.Sprites',None,0)]),
		('Spin','rotate_platform',[('spin_platform','.Sprites',None,0)]),
		('Crusher','crusher',[('crusher','.Sprites',None,0)]),
		('Floor','collapse_floor',[('collapse_floor','.Sprites',None,2)]),
		('Saw','buzzsaw_abd',[('buzzsaw_ab','.Sprites',None,2),('buzzsaw_handle','.Sprites',None,2)]),
		('Seesaw','seesaw_abd',[('seesaw','.Sprites',None,lambda f:2 if 5<=f<=7 else 0)]),
		('MechaBu','mecha_bu',[('mecha_bu','.Sprites',None,1),('mecha_bu_saw','.Sprites',None,1)]),
		('PohBee','poh_bee',[('poh_bee','.Sprites1',None,1),('poh_bee','.Sprites2',None,1)]),
		('Scarab','scarab',[('scarab','.Sprites',None,1)]),
		('TimePost','../monitor_time',[('../monitor_time','.Sprites',slice(10,16),0)]),
		('Generator','../robot_transport_b',[('../robot_transport','.Sprites',None,0)]))
	atlas=bytearray();overlays={};outputs={};report=[]
	for family,art,maps in specs:
		folder=source/'src'
		paths=[folder/f'gfx/r8/{art}.nem']*3
		if family in ('Saw','Seesaw'):paths[2]=folder/f'gfx/r8/{art.removesuffix("_abd")}_c.nem'
		if family=='Generator':paths=[folder/'gfx/robot_transport_a.nem',folder/'gfx/robot_transport_b.nem',folder/'gfx/robot_transport_a.nem']
		banks=[nemesis(p.read_bytes()) for p in paths]
		# Present/GF never select the Past-only generator frames. Their missing
		# tiles stay transparent at matching indices rather than reading neighbors.
		if family=='Generator':banks=[b+bytes(23*32-len(b)) for b in banks]
		patterns=[];families=[]
		for mi,(name,root,selection,palette) in enumerate(maps):
			text=(folder/f'sprites/r8/{name}.asm').read_text()
			rs=frames(cd_mapping(text,root))
			if selection is not None:rs=rs[selection]
			# Signs borrow the global S1 post; only the first CD head piece survives.
			if family=='TimePost':rs=[row[:1] for row in rs]
			if family=='Saw' and mi==0:
				gf=frames(cd_mapping((folder/'sprites/r8/buzzsaw_cd.asm').read_text(),'.Sprites'))
				assert rs==gf,'Era-specific saw geometry needs separate mappings'
			packed=[]
			for fi,row in enumerate(rs):
				pal=palette(fi) if callable(palette) else palette
				pieces=[]
				for y,size,word,x in row:
					first=word&2047;count=((size>>2)+1)*((size&3)+1)
					assert all((first+count)*32<=len(b) for b in banks),(family,fi,first,count)
					pattern=tuple(tuple(remap_pixels(b[t*32:(t+1)*32],palettes[pal]) for b in banks)
						for t in range(first,first+count))
					patterns.append(pattern);pieces.append((y,size,(word&0x1800)|(pal<<13),x,pattern))
				packed.append(pieces)
			families.append((mi,name,packed,rs,palette))
		tiles=pack_rectangles(patterns);offset=len(atlas)//32
		if family in ('Saw','Seesaw','Generator'):
			assert re.search(r'^ArtTile_MMZ_'+family+r':\s*equ ArtTile_MMZ_Atlas\+'+str(offset)+r'\b',constants,re.M),('Overlay destination',family,offset)
		payloads=[b''.join(t[e] for t in tiles) for e in range(3)]
		atlas.extend(payloads[0])
		if family=='TimePost':
			assert len(tiles)==22
			assert all(find_tiles(tiles,p)==t for p,t in zip(patterns,(0,0,8,8,16,20)))
		for era,index in (('Past',1),('Good Future',2)):
			if payloads[index]!=payloads[0]:
				filename=f'MMZ1 {family} {era}'
				outputs[f'art/uncompressed/{filename}.unc']=payloads[index]
				overlays[family,era]=(offset,len(tiles))
		for mi,name,packed,original,palette in families:
			rows=[]
			for row in packed:
				rows.append([(y,size,word|(offset+find_tiles(tiles,pattern)),x) for y,size,word,x,pattern in row])
			label=family if len(families)==1 else family+(' Saw' if family=='MechaBu' and mi else ' Handle' if family=='Saw' and mi else ' Alternate' if mi else '')
			if family=='Seesaw':
				# Complete resting device for Debug and SonLVL.
				rows.append(rows[0]+rows[5]+[(y-44,size,word,x) for y,size,word,x in rows[8]])
			if family=='PohBee':
				preview=rows[0].copy()
				for links,dx,dy in ((10,5,6),) if mi else ((10,5,6),(4,-5,6)):
					for i in range(1,links+2):
						preview.extend((y+12+i*dy,size,word,x+i*dx)
							for y,size,word,x in rows[2+(i>links)])
				rows.append(preview)
			outputs[f'mappings/sprite/MMZ {label}.bin']=encode_sprites(bare_saw_frames(rows) if label=='Saw' else rows)
			# Compare visible indexed pixels in every era, independent of the
			# rectangle packer's storage order and complete mapping-piece overlap.
			for era in range(3):
				for fi,(before,after) in enumerate(zip(original,rows)):
					pal=palette(fi) if callable(palette) else palette
					expected=raster(before,[(0,banks[era])])
					expected={xy:(pal,palettes[pal][c]) for xy,(_,c) in expected.items()}
					actual=raster(after,[(offset,payloads[era])])
					assert actual==expected,(family,era,fi,'sprite pixels or attributes')
		report.append(dict(family=family,offset=offset,tiles=len(tiles)))
	assert base+len(atlas)//32<=limit,('MMZ sprite atlas overlaps common objects',len(atlas)//32,limit-base)
	outputs['art/uncompressed/MMZ1 Sprite Atlas.unc']=bytes(atlas)
	return outputs,dict(tiles=len(atlas)//32,base=base,end=base+len(atlas)//32,
		families=report,overlays=[dict(family=f,era=e,offset=o,tiles=n) for (f,e),(o,n) in overlays.items()])


def sprites2(source):
	"""Act 2's private art fills the three holes between shared Act 1 families.

	The 72 crusher/floor, 48 Mecha-Bu, 22 sign-head and 23 generator tiles retain
	their existing addresses. New mapping families share those same bank bases.
	Only the three private ranges are stored; the editor composite is generated.
	"""
	from import_palmtree_enemies import mapping as cd_mapping
	from check_sprite_assets import frames
	from build_seesaw_art import encode
	from sprite_art import pack_rectangles,find_tiles
	from sprite_palette import remap_pixels
	from check_boss_shared_art import raster
	identity=tuple(range(16));palettes=(PLAYER_FROM_S1,ENEMY_FROM_MMZ,identity,identity)
	# family, art, mapping file/root pairs, source base palette, fixed offset/capacity
	specs=(('Laser','laser',(('r8/laser','.Sprites1'),('r8/laser','.Sprites2')),0,0,16),
		('Door','door',(('r8/door_1','.Sprites'),('r8/door_2','.Sprites'),('r8/door_3','.Sprites')),0,16,10),
		('TubeDoor','tube_cover',(('r8/tube_door','.Sprites'),),0,26,4),
		('BigBom','bigbom',(('r8/bigbom','.Sprites'),('r8/bigbom_fuse','.Sprites'),('r8/bigbom_debris','.Sprites')),0,110,94),
		('SpikeCrusher','spike_crusher',(('r8/spike_crusher','.Sprites'),),0,204,27),
		('TwinWalker','twin_walker',(('r8/twin_walker','.Sprites'),),0,0,17),
		('Dango','dango',(('r7/dango','.Sprites1'),('r7/dango','.Sprites2')),1,318,78),
		('RevolveDoor','revolve_door',(('r8/revolve_door','.Sprites'),),0,396,24))
	outputs={};atlas=bytearray(477*32);report=[]
	for family,art,maps,basepal,offset,capacity in specs:
		raw=nemesis((source/f'src/gfx/r8/{art}.nem').read_bytes());patterns=[];families=[]
		# The walker's original blues at 2-5 already select our four oranges.
		lookup = (identity, *palettes[1:]) if family == 'TwinWalker' else palettes
		for name,label in maps:
			rows=frames(cd_mapping((source/f'src/sprites/{name}.asm').read_text(),label,allow_palettes=True));packed=[]
			for row in rows:
				pieces=[]
				for y,size,word,x in row:
					first=word&2047;count=((size>>2)+1)*((size&3)+1);pal=(basepal+(word>>13&3))&3
					assert (first+count)*32<=len(raw),(family,first,count,len(raw)//32)
					pattern=tuple(remap_pixels(raw[t*32:(t+1)*32],lookup[pal]) for t in range(first,first+count))
					patterns.append(pattern);pieces.append((y,size,(word&0x1800)|(pal<<13),x,pattern))
				packed.append(pieces)
			families.append((name,label,rows,packed))
		tiles=pack_rectangles(patterns);assert len(tiles)<=capacity,(family,len(tiles),capacity)
		payload=b''.join(tiles)
		if family == 'TwinWalker':
			outputs['art/uncompressed/MMZ2 Twin Walker.unc'] = payload
			runs = [((min(16, len(tiles)-start)-1)<<12)|start for start in range(0, len(tiles), 16)]
			outputs['mappings/spriteDPLC/MMZ TwinWalker.bin'] = struct.pack(f'>{len(runs)+2}H', 2, len(runs), *runs)
		else:
			atlas[offset*32:(offset+len(tiles))*32]=payload
		for i,(name,label,original,packed) in enumerate(families):
			rows=[[(y,z,word|(offset+find_tiles(tiles,pattern)),x) for y,z,word,x,pattern in row] for row in packed]
			filename=family+(' '+str(i+1) if len(families)>1 else '')
			if family == 'Door':
				# Debug/SonLVL draw the closed pair around the placement anchor.
				rows.append([(y + offset, size, tile, x) for offset in (-16, 16)
					for y, size, tile, x in rows[0]])
			if family == 'TubeDoor':
				caps = [(y, size, tile ^ flip, x + dx)
					for dx, flip in ((-24, 0), (24, 0x800)) for y, size, tile, x in rows[0]]
				rows.extend(caps + row for row in rows[1:6])
			if family == 'TwinWalker':
				# Static preview of the two feet and seven links.
				rows.append([(y, size, tile, x + dx) for dx in (0, 64)
					for y, size, tile, x in rows[0]] + [(y, size, tile, x + dx)
					for dx in range(8, 64, 8) for y, size, tile, x in rows[1]])
			if family == 'SpikeCrusher':
				rows.append([(y,size,word,x+dx) for frame,dx in ((1,-52),(3,0),(2,52))
					for y,size,word,x in rows[frame]])
			if family == 'RevolveDoor':
				# Runtime caps and independent rails share art; frame 5 previews all three.
				for cap in rows[:2]:
					rows.append([(y + dy, size, tile, x) for dy in (-88, 88)
						for y, size, tile, x in cap])
				rows.append(rows[3] + [(y, size, tile, x + dx)
					for dx in (0, 20, -21) for y, size, tile, x in rows[2]])
			outputs[f'mappings/sprite/MMZ {filename}.bin']=encode(rows)
			for fi,(before,after) in enumerate(zip(original,rows)):
				expected={(x,y):((basepal+pal)&3,lookup[(basepal+pal)&3][c]) for (x,y),(pal,c) in raster(before,[(0,raw)]).items()}
				assert raster(after,[(offset,payload)])==expected,(family,i,fi,'visible pixels/attributes')
		report.append(dict(family=family,offset=offset,tiles=len(tiles),capacity=capacity))
	button=(ROOT/'art/uncompressed/Platform button.unc').read_bytes();assert len(button)==8*32
	atlas[30*32:38*32]=button
	for name,start,count in (('MMZ2 Emitters and doors',0,38),('MMZ2 Bomb and crushers',110,121),('MMZ2 Dango and doors',318,102)):
		outputs[f'art/uncompressed/{name}.unc']=bytes(atlas[start*32:(start+count)*32])
	# The local marker face is packed by build_end_art.py, outside CD's atlas.
	goal_tiles = len((ROOT/'art/uncompressed/MMZ2 Goal.unc').read_bytes())//32
	return outputs,dict(families=report,private_tiles=261+goal_tiles,goal_tiles=goal_tiles,
		streamed_tiles=17,shared_tiles=165)


def vanishing_members(x, y, eras, subtype):
	"""Translate a source formation into independent Mystic Island placements."""
	formations = (
		((0, 0, 2),),
		((0, 0, 2), (32, 0, 2)),
		((0, 0, 3), (32, 16, 6), (64, 32, 9)),
	)
	for dx, dy, delay in formations[subtype]:
		new_y = (y & 0xFFF) + dy
		assert new_y <= 0xFFF
		yield x + dx, (y & 0xF000) | new_y, 0xA6, eras, 0x100 | delay


def tunnel_paths(source):
	text = (source/'src/objects/r8/tunnel_path.asm').read_text().split('TunnelPaths:\n', 1)[1]
	index = re.findall(r'dc\.w\s+(\.TunnelPath_[0-9A-F]+)-TunnelPaths', text)
	paths = {}
	for label, data in re.findall(r'^(\.TunnelPath_[0-9A-F]+):\s*\n((?:\s*dc\.w[^\n]*\n)+)', text, re.M):
		words = [number(word.strip()) for line in re.findall(r'dc\.w\s+([^;\n]+)', data)
			for word in line.split(',')]
		assert words[0] == (len(words)-1)*2
		paths[label] = struct.pack('>'+str(len(words))+'H', *words)
	table = bytearray(len(index)*2)
	offsets = {}
	path_count = len(index)
	for index, label in enumerate(index):
		if label not in offsets:
			offsets[label] = len(table)
			table.extend(paths[label])
		struct.pack_into('>H', table, index*2, offsets[label])
	return {'level/objects/MMZ2 Tunnel Paths.bin': struct.pack('>H', path_count) + table}


# Act 2 alignment edits from the SonLVL layout. Key by CD family and exact
# source anchor so a nearby placement never inherits another object's offset.
# Two shared time-pole anchors have separate era records at the same point.
# (source X, source Y): (delta X, delta Y) in pixels.
MMZ2_PLACEMENT_OFFSETS = {
	'CheckpointObject': {
		(0x14FF, 0x00E9): (0, -1), (0x15F0, 0x05D9): (0, -1),
		(0x1950, 0x03C9): (0, -1),
	},
	'CrusherObject': {
		(0x00F0, 0x0244): (0, -4), (0x0141, 0x049E): (-1, 1),
		(0x01B0, 0x049E): (0, 1), (0x0DA1, 0x064F): (-1, 0),
		(0x0E7E, 0x064F): (2, 0), (0x1382, 0x074F): (-2, 0),
		(0x1C7F, 0x0292): (1, 0), (0x1D61, 0x02AD): (-1, 0),
	},
	'MonitorTimeObject': {
		(0x0011, 0x02E9): (0, -1), (0x0040, 0x0189): (0, -1),
		(0x00C8, 0x04A9): (0, -1), (0x014F, 0x0049): (0, -1),
		(0x029F, 0x0089): (0, -1), (0x03AF, 0x0136): (1, -5),
		(0x050F, 0x06B0): (1, 1), (0x0560, 0x00C9): (0, -1),
		(0x056C, 0x06E0): (0, 1), (0x057A, 0x0590): (0, 1),
		(0x05E0, 0x06B0): (0, 1), (0x0710, 0x04B0): (0, 1),
		(0x0720, 0x03C9): (0, -1), (0x0750, 0x04E0): (0, 1),
		(0x07B0, 0x04E0): (0, 1), (0x07F0, 0x04B0): (0, 1),
		(0x0A50, 0x0590): (0, 1), (0x0A70, 0x0590): (0, 1),
		(0x0A91, 0x0591): (-1, 0), (0x0C40, 0x05B0): (0, 1),
		(0x0C80, 0x05A9): (0, -1), (0x0CBF, 0x05A9): (0, -1),
		(0x0D71, 0x07D0): (-1, 1), (0x11DE, 0x00C9): (0, -1),
		(0x1240, 0x0289): (0, -1), (0x13B0, 0x0449): (0, -1),
		(0x13D1, 0x07D1): (-1, 0), (0x1420, 0x01C9): (0, -1),
		(0x1431, 0x06F1): (-1, 0), (0x14D1, 0x06F1): (-1, 0),
		(0x14D1, 0x07D1): (-1, 0), (0x14EF, 0x04E9): (1, -1),
		(0x15D0, 0x0370): (0, 1), (0x15EF, 0x00E9): (0, -1),
		(0x1630, 0x0669): (0, -1), (0x1B71, 0x0491): (-1, 0),
	},
	'SpikesObject': {
		(0x16AF, 0x0450): (1, 0),
	},
	'SpringObject': {
		(0x1D10, 0x04FC): (0, -4), (0x1D11, 0x02F8): (-1, 0),
		(0x1D64, 0x04FC): (0, -4), (0x1E13, 0x0458): (1, 0),
		(0x1E21, 0x0658): (-1, 0),
	},
}


def placements(source, act):
	"""Import completed families while preserving other editable placements."""
	from object_layout import decode, encode, legacy_disc_subtype, legacy_saw_subtype
	path = f'level/objects/LV0F_{act}.bin'
	# Expand this explicit ownership list only after runtime, art and editor data
	# exist. Reimporting a completed family resets its authored source settings.
	ids = {'BigbomObject': 0xAE, 'MechaBuObject': 0xB8, 'DangoObject': 0xBA, 'TwinWalkerObject': 0xBB, 'SpikesObject': 0x15,
		'CollapseFloorObject': 0x1B, 'CrusherObject': 0xA5, 'SeesawObject': 0xBC,
		'SpikeCrusherObject': 0xBD, 'PohBeeObject': 0xBE, 'LaserObject': 0xBF,
		'BuzzsawObject': 0xA4, 'VanishPlatformObject': 0xA6,
		'SpinPlatformObject': 0xA9, 'MoveSpringObjectR8': 0xB0,
		'HVPlatformObject': 0x20, 'PropellerObject': 0xB7,
		'CheckpointObject': 0x79, 'SpringObject': 0x14, 'DoorObject': 0x30,
		'RobotGeneratorObject': 0xB9, 'SignpostObject': 0x7E,
		'BigRingObject': 0x7B, 'InvisibleBlockObject': 0xAC,
		'RevolveDoorObject': 0x0A, 'TunnelPathObject': 0xAB,
		'TubeDoorObject': 0x30, 'SwitchObject': 0xAF, 'SpinDiscObject': 0xA1}
	if act == 2:
		ids.update(AnimalObject=0x0E, GoalObject=0xC3)
	owned = (set(ids.values()) - {0x0A, 0x0E, 0x15}) | {0x12}
	previous = decode((ROOT/path).read_bytes())
	rows = [row for row in previous if row[2] not in owned
		and (act != 2 or row[2] != 0x0E or row[4] not in (1, 2))
		and (row[2] != 0x0A or not row[4] & 0x8000)
		# Own the imported stationary frame-0 spikes, including legacy layouts.
		and (row[2] != 0x15 or row[4] not in (0, 0x1000, 0x1800, 0xE0, 0x10E0, 0x18E0))]
	index = re.findall(r'^\s*dc\.l\s+(\w+)',
		(source/f'src/r8/object_index_{act}.asm').read_text(), re.M)
	counts = dict.fromkeys(ids, 0)
	counts.update(monitor=0, time_pole=0, layer_platform=0)
	rings = [[] for _ in ERAS]
	for x, y, oid, sub, eras, variant in struct.iter_unpack('>HHBBBB',
		(source/f'src/maps/r8/objects_{act}.bin').read_bytes()):
		if x == 0xFFFF:
			break
		oid &= 0x7F
		assert 0 < oid <= len(index), ('Source placement ID', act, x, oid)
		family = index[oid-1]
		if family == 'RingObject':
			assert y < 0x800 and eras & 0xE0 and 0 <= variant <= (act == 2)
			dx, dy = RING_STEPS[sub >> 4]
			chain = [(x + dx*i, y + dy*i, variant) for i in range(1 + min(sub & 7, 6))]
			for era, mask in enumerate(ERA_MASKS):
				if eras & mask:
					rings[era].extend(chain)
			continue
		if family not in ids and family != 'MonitorTimeObject':
			assert act != 2, ('Unhandled MMZ2 object', family, x, y)
			continue
		assert not y & 0x3000 and eras & 0xE0, ('Placement flags', act, x, y, eras)
		y = (y & 0xFFF) | ((y & 0xC000) >> 1)
		if act == 2 and family in MMZ2_PLACEMENT_OFFSETS:
			dx, dy = MMZ2_PLACEMENT_OFFSETS[family].get((x, y), (0, 0))
			x += dx
			y += dy
		if family == 'MonitorTimeObject':
			assert 0 <= variant <= (act == 2)
			layer = (0x1000 | (variant << 11)) if act == 2 else 0
			if sub in (8, 9):
				rows.append((x, y, 0x79, eras & 0xE0, layer | ((sub-7) << 8)))
				counts['time_pole'] += 1
			else:
				# Extra life, ten rings, shield, invincibility and shoes.
				item = (9, 1, 2, 7, 6)[sub]
				rows.append((x, y, 0x12, eras & 0xE0, layer | item))
				counts['monitor'] += 1
			continue
		if family == 'AnimalObject':
			assert sub in (0, 1) and variant == 0 and eras == 0x80
			sub += 1  # $0E reserves zero for animals released by badniks
		elif family == 'BigbomObject':
			assert act == 2 and sub == 0 and variant <= 2
			sub = (variant << 8) | 0x10
		elif family == 'DangoObject':
			assert act == 2 and sub in (0, 1) and variant == 0
		elif family == 'PohBeeObject':
			assert act == 1 and sub in (0, 1) and variant == 0
		elif family == 'SeesawObject':
			assert act == 1 and sub == variant == 0
		elif family == 'SpikeCrusherObject':
			assert act == 2 and sub == variant == 0
		elif family == 'LaserObject':
			assert act == 2 and sub in (0, 1) and variant == 0
		elif family == 'SpikesObject':
			assert variant == 0 and sub & 0x80
			assert y & 0x6000 == 0
			if act == 2 and sub == 0xF8:
				# CD uses the same three-block slab as the fixed floor,
				# solid on the secondary path only.
				rows.append((x, y, 0x1B, eras & 0xE0, 0x1983))
				counts['layer_platform'] += 1
				continue
			path_flags = 0
			if act == 2:
				if sub >= 0xFE:
					path_flags = 0x1000
				elif sub < 0xFC:
					path_flags = 0x1800
			inverted = sub != 0xFF if act == 1 else not (sub & 1)
			if inverted:
				y |= 0x4000
			# Only these two 64px pits have ledges flush with the original
			# spike tips. Recess the ordinary spikes to retain their clearance.
			if act == 2 and (x, y) in ((0x0490, 0x00B0), (0x04B0, 0x00B0),
												(0x0D90, 0x02B0), (0x0DB0, 0x02B0)):
				y += 8
			sub = path_flags
		elif family == 'MechaBuObject':
			assert sub in (0, 1) and variant in (0, 1)
			y |= 0x2000 if variant else 0
		elif family == 'CollapseFloorObject':
			assert variant == 0 and (1 <= sub <= 8 or sub in (254, 255))
			sub = 0x100 | (sub if sub < 128 else (0x80 | (256-sub)))
		elif family == 'BuzzsawObject':
			assert variant == 0 and sub & 0x7C == 0
			y |= (sub & 3) << 13
			sub = legacy_saw_subtype(sub, metal=True)
		elif family == 'DoorObject':
			assert act == 2 and variant == 0 and sub in (1, 2) and (y & 0xFFF) >= 16
			y -= 16  # source Y is the lower panel's center
			sub |= 0x80
		elif family == 'CrusherObject':
			assert variant == 0 and sub & 3 <= 2
			sub |= 0x100
		elif family == 'VanishPlatformObject':
			assert variant == 0 and sub <= 2
			members = tuple(vanishing_members(x, y, eras & 0xE0, sub))
			rows.extend(members)
			counts[family] += len(members)
			continue
		elif family == 'SpinPlatformObject':
			assert sub in (0, 1) and variant in (0, 1)
			# A fixed pair uses word bit 1; bit 0 remains the moving curve.
			sub = 0x100 | (1 if sub else variant << 1)
		elif family == 'MoveSpringObjectR8':
			assert variant == 0 and sub in (0, 2, 128)
			# CD's spring $02 is yellow-up; our carrier preset 2 is sideward.
			sub = 0x100 | (sub & 0x80) | (1 if sub & 0xF == 2 else 0)
		elif family == 'SpringObject':
			assert variant == 0 and sub & ~0xF == 0
			# Source bit 2 selects sideward before bit 3 selects diagonal;
			# bit 0 is unused, so it must not accidentally enable our twirl.
			if sub & 4:
				orientation = 0x10
			elif sub & 8:
				orientation = 0x30  # diagonal direction comes from placement Y-flip
			else:
				orientation = 0  # vertical direction comes from placement Y-flip
			sub = orientation | (sub & 2)
		elif family == 'CheckpointObject':
			assert variant == 0 and 1 <= sub <= 8
		elif family == 'TunnelPathObject':
			assert act == 2 and variant == 0 and 0x80 <= sub <= 0xBC
			sub |= 0x100
		elif family in ('TubeDoorObject', 'SwitchObject'):
			assert act == 2 and variant == 0 and 3 <= sub <= 17
			sub -= 3  # map the source channels into fifteen of the shared slots
			if family == 'TubeDoorObject':
				x += 24  # center between the cover's two caps
				sub |= 0x100
			else:
				assert (y & 0xF) in (8, 9)
				y = (y & ~0xF) + 16 - 5  # shared switch mapping ends at the next floor row
		else:
			assert sub == variant == 0
			if family == 'SignpostObject':
				assert (y & 0xFFF) >= 20
				y -= 20  # CD's foot is Y+11, the shared sign's foot is Y+31
				sub = 4  # exclude lower passages while allowing flight above the finish
			elif family == 'SpinDiscObject':
				assert y & 15 in (0, 1, 13)
				y = (y + 8) & ~15  # collision cross-sections put the gear centers on this grid
				sub = legacy_disc_subtype(0x100)  # the disc is already drawn by the terrain
			elif family == 'InvisibleBlockObject':
				sub = 0x11  # 32 by 32 pixels
			elif family == 'RevolveDoorObject':
				assert act == 2 and (y & 0xFFF) >= 88
				y -= 88  # source anchors the bottom cap
				sub = 0x8030  # shared switch: left secondary/low, right primary/high
		rows.append((x, y, ids[family], eras & 0xE0, sub))
		counts[family] += 1
	if act == 2:
		# Preserve the editor's load order within each X column. Insert new
		# records after existing neighbors, in CD order.
		order = {row:i for i, row in enumerate(previous)}
		rows.sort(key=lambda row: (row[0], order.get(row, len(previous))))
	else:
		rows.sort(key=lambda row: row[0])
	outputs = {path: encode(rows)}
	for (_, title, _, folder), chain in zip(ERAS, rings):
		chain.sort()
		assert len({(x, y) for x, y, _ in chain}) == len(chain)
		paths = (PRIMARY, SECONDARY) if act == 2 else (SHARED,)
		outputs[f'level/rings/{folder}LV0F_{act}.bin'] = encode_rings(
			RingGroup(x, y, paths[layer]) for x, y, layer in chain)
		counts[title+' rings'] = len(chain)
	return outputs, counts


def build(source):
	constants=(ROOT/'_definitions/s2.constants.asm').read_text()
	limit=re.search(r'^ArtTile_MMZ_Atlas:\s*equ\s+\$([0-9A-Fa-f]+)\b',constants,re.M)
	assert limit,'Review the shared terrain/sprite allocation before importing'
	static_limit=int(limit[1],16)
	cd,shared,outputs=collision_bank(source)
	grays=(ROOT/'palette/SonicAndTails.bin').read_bytes()[14:20]
	report=[]
	layer_flags=bytearray()
	for act in (1,2):
		for key,title,col_folder,layout_folder in ERAS:
			name=f'MMZ{act} '+title
			maps=source/'src/maps/r8'
			art=nemesis((maps/f'gfx_{act}{key}.nem').read_bytes())
			blocks=nemesis((maps/f'blocks_{act}{key}.nem').read_bytes())
			original_blocks=blocks
			assert not any(art[:32]),'Terrain tile zero must remain transparent'
			chunks=expand_chunks((maps/f'chunks_{act}{key}.bin').read_bytes())
			count=max(len(blocks)//8,1+max(w&1023 for w, in struct.iter_unpack('>H',chunks)))
			assert count<=768
			blocks+=bytes(count*8-len(blocks))
			indices=(maps/f'collision_{act}{key}.bin').read_bytes()
			assert len(indices)>=count
			indices=b''.join(bytes((v,v)) for v in indices[:count])
			art,blocks=remap_tile_bank(art,blocks,{0:PLAYER_FROM_S1,1:ENEMY_FROM_MMZ})
			# Reserve the same transparent/water prefix as every other terrain bank.
			art=art[:32]+bytes(WATER_TILES*32)+art[32:]
			words=list(struct.unpack('>'+str(len(blocks)//2)+'H',blocks))
			words=[(w&0xF800)|((w&2047)+WATER_TILES if w&2047 else 0) for w in words]
			blocks=struct.pack('>'+str(len(words))+'H',*words)
			assert len(art)//32<=static_limit
			assert all((w&2047)<static_limit for w, in struct.iter_unpack('>H',blocks))
			# CD $6E and shared $69 have the same height/width geometry.
			# The shared bank's angle is $D0 instead of CD's $C8.
			blocks,chunks,(indices,),flips=remap_geometry(
				blocks,chunks,[indices],cd,shared,max_angle_change=8 if act==2 else 0)
			source_count=(len(chunks)-128)//512
			foreground=(maps/f'foreground_{act}{key}.bin').read_bytes()
			layer_stats={};layers=None
			if act==2:
				blocks,chunks,indices,layers,flags,layer_stats=paired_layers(foreground,blocks,chunks,indices,shared)
				layer_flags+=flags
			fg=expand_layout(foreground,source_count,layers)
			bg=expand_layout((maps/f'background_{act}{key}.bin').read_bytes(),source_count)
			palette=bytearray((source/f'src/palettes/r8/stage_{act}{key}.pal').read_bytes())
			assert len(palette)==96
			assert tuple(struct.unpack('>16H',palette[:32])[i] for i in (5,7,8))==(0xAAA,0x888,0x444)
			palette[:32]=struct.pack('>16H',*remap_line(struct.unpack('>16H',palette[:32]),ENEMY_FROM_MMZ))
			palette[14:20]=grays
			for prefix,data in ((f'art/kosinski/level/8x8 - {name}',art),
				(f'mappings/16x16/{name}',blocks),(f'mappings/128x128/{name}',chunks)):
				outputs[prefix+'.unc']=data
				outputs[prefix+'.kosp']=pack(data)
			outputs[f'palette/{name}.bin']=bytes(palette)
			outputs[f'collision/{col_folder}/LV0F{act}.bin']=indices
			outputs[f'level/layout/{layout_folder}LV0F_{act}.kosp']=pack(encode_layout(fg,bg))
			start=(maps/f'spawn_{act}{key}.bin').read_bytes()
			assert len(start)==4
			if key=='a':outputs[f'startpos/LV0F_{act}.bin']=start
			else:assert start==outputs[f'startpos/LV0F_{act}.bin'],'Era-specific starts need explicit runtime selection'
			report.append(dict(act=act,era=title,**layer_stats,tiles=len(art)//32,source_blocks=len(original_blocks)//8,
				blocks=len(blocks)//8,chunks=len(chunks)//128,fg=[len(fg[0]),len(fg)],
				bg=[len(bg[0]),len(bg)],start=list(struct.unpack('>HH',start)),
				compensated_blocks=sum(bool(f) for f in flips.values())))
	outputs['mappings/128x128/MMZ2 Layer Flags.bin']=bytes(layer_flags)
	animated,animation_report=animations(source,constants)
	outputs.update(animated)
	animated2,animation2_report=animations(source,constants,2)
	outputs.update(animated2)
	animation_report['act2']=animation2_report
	sprite_outputs,sprite_report=sprites(source,constants)
	outputs.update(sprite_outputs)
	sprite2_outputs,sprite2_report=sprites2(source)
	outputs.update(sprite2_outputs)
	sprite_report['act2']=sprite2_report
	outputs.update(tunnel_paths(source))
	for act in (1, 2):
		placed, counts = placements(source, act)
		outputs.update(placed)
		sprite_report['placements'+str(act)] = counts
	return outputs,report,animation_report,sprite_report


def main():
	p=argparse.ArgumentParser(description=__doc__)
	p.add_argument('--source',type=Path,required=True)
	p.add_argument('--report',type=Path)
	p.add_argument('--check',action='store_true',help='Verify committed outputs without writing them')
	args=p.parse_args()
	outputs,report,animation_report,sprite_report=build(args.source)
	for name,data in outputs.items():
		path=ROOT/name
		if args.check:
			assert path.read_bytes()==data,('Generated asset differs',name)
		else:
			path.parent.mkdir(parents=True,exist_ok=True)
			path.write_bytes(data)
	result=dict(source=SOURCE_REVISION,eras=report,exact_collision_profiles=CD_PROFILES,animations=animation_report,sprites=sprite_report)
	if args.report:
		args.report.parent.mkdir(parents=True,exist_ok=True)
		args.report.write_text(json.dumps(result,indent=2)+'\n')
	print(json.dumps(result))


if __name__=='__main__':main()
