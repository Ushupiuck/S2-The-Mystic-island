#!/usr/bin/env python3
"""Import S3&K shield pixels, mappings, DPLCs, animations and seven SFX.

The converted raw sheets and ASM tables become editable runtime sources.
--check compares an import against the pinned source without replacing edits.
Player effect DPLCs stream raw ROM directly, avoiding four new RAM sheets or
pickup-time decompression. Packed-size comparisons document that tradeoff.
"""
from argparse import ArgumentParser
from pathlib import Path
import re
import struct
from sprite_palette import PLAYER_FROM_SK, remap_pixels
from build_seesaw_art import encode
from import_scrap_madness import nemesis_compress
from convert_s1_ss_background import kosinski_plus

ROOT = Path(__file__).resolve().parents[1]
REVISION = '5ce792968973cdf6a5b4858a01d28af9d9f151b7'
KINDS = ('Insta-Shield', 'Fire Shield', 'Lightning Shield', 'Bubble Shield')
SOUNDS = (('3E', 'Fire Shield', 'FireShield'), ('3F', 'Bubble Shield', 'BubbleShield'),
	('41', 'Lightning Shield', 'LightningShield'), ('42', 'Insta Shield Attack', 'InstaAttack'),
	('43', 'Fire Shield Attack', 'FireAttack'), ('44', 'Bubble Shield Attack', 'BubbleAttack'),
	('45', 'Lightning Shield Attack', 'LightningAttack'))


def records(text):
	base = text.split(':')[0]
	labels = re.findall(r'dc.w\s+(\w+)-' + base, text)
	bodies = dict(re.findall(r'^(\w+):([^:]*?)(?=^\w+:|\Z)', text, re.M | re.S))
	rows = []
	for label in labels:
		data = bytearray()
		for size, values in re.findall(r'dc\.([bw])\s+([^;\n]+)', bodies[label]):
			for value in values.split(','):
				value = value.strip()
				n = int(value[1:], 16) if value.startswith('$') else int(value)
				data.extend(n.to_bytes(1 if size == 'b' else 2, 'big'))
		rows.append(bytes(data))
	return rows


def emit(label, rows):
	lines = ['; Imported from skdisasm ' + REVISION + '.', label + ':']
	lines += ['\t\tdc.w .frame%d-%s' % (i, label) for i in range(len(rows))]
	seen = {}
	for i, row in enumerate(rows):
		if row in seen:
			lines[2+i] = '\t\tdc.w .frame%d-%s' % (seen[row], label)
			continue
		seen[row] = i
		lines.append('.frame%d:\tdc.w %d' % (i, int.from_bytes(row[:2], 'big')))
		if len(row) > 2:
			lines.append('\t\tdc.w ' + ','.join('$%04X' % int.from_bytes(row[j:j+2], 'big')
				for j in range(2, len(row), 2)))
	return '\n'.join(lines) + '\n'



def compact_pose(raw, row, cue):
	"""Fit stock's overflow poses by sharing equal whole sprite columns.

	VDP tiles are column-major. Preserve each column's height/flips, pack equal
	columns once, then merge consecutive columns back into wide hardware pieces.
	No pixel changes, new runtime decoder or larger shield bank is needed.
	"""
	indices=[]
	for j in range(int.from_bytes(cue[:2],'big')):
		run=int.from_bytes(cue[2+j*2:4+j*2],'big')
		indices.extend(range(run&4095,(run&4095)+(run>>12)+1))
	if len(indices)<=32:return row,cue,raw
	bank=[];sources=[];pieces=[]
	for j in range(int.from_bytes(row[:2],'big')):
		y,size,attr,x=struct.unpack_from('>bBHh',row,2+j*6)
		width,height=(size>>2)+1,(size&3)+1
		columns=[]
		for col in range(width):
			ids=indices[(attr&2047)+col*height:(attr&2047)+(col+1)*height]
			pixels=[raw[t*32:(t+1)*32] for t in ids]
			pos=next((k for k in range(len(bank)-height+1) if bank[k:k+height]==pixels),None)
			if pos is None:
				pos=len(bank);bank+=pixels;sources+=ids
			columns.append(pos)
		col=0
		while col<width:
			n=1
			while col+n<width and columns[col+n]==columns[col]+n*height:n+=1
			dx=(width-col-n)*8 if attr&0x800 else col*8
			pieces.append((y,(n-1)*4+height-1,(attr&0xF800)|columns[col],x+dx))
			col+=n
	if len(bank)>32:
		# Preserve large hardware pieces. Search the tiny 4x4 piece grids for
		# transparent rectangles we can omit, choosing the fewest sprites which
		# fit 32 tiles. Repack that one pose contiguously for at most two DMA runs.
		from functools import lru_cache
		def frontier(options):
			best={}
			for tiles,rects in options:
				if tiles not in best or len(rects)<len(best[tiles]):best[tiles]=rects
			return [(tiles,rects) for tiles,rects in best.items() if not any(
				other<=tiles and len(parts)<=len(rects) and (other<tiles or len(parts)<len(rects))
				for other,parts in best.items())]
		choices=[(0,[])]
		for j in range(int.from_bytes(row[:2],'big')):
			y,size,attr,x=struct.unpack_from('>bBHh',row,2+j*6)
			width,height=(size>>2)+1,(size&3)+1
			@lru_cache(None)
			def partition(col,line,w,h):
				if all(not any(raw[indices[(attr&2047)+(col+c)*height+line+r]*32:
					(indices[(attr&2047)+(col+c)*height+line+r]+1)*32]) for c in range(w) for r in range(h)):
					return [(0,[])]
				options=[(w*h,[(col,line,w,h)])]
				for c in range(1,w):
					options += [(a+b,ar+br) for a,ar in partition(col,line,c,h)
						for b,br in partition(col+c,line,w-c,h)]
				for r in range(1,h):
					options += [(a+b,ar+br) for a,ar in partition(col,line,w,r)
						for b,br in partition(col,line+r,w,h-r)]
				return frontier(options)
			options=[]
			for tiles,rects in partition(0,0,width,height):
				parts=[]
				for col,line,w,h in rects:
					dx=(width-col-w)*8 if attr&0x800 else col*8
					dy=(height-line-h)*8 if attr&0x1000 else line*8
					ids=[indices[(attr&2047)+(col+c)*height+line+r] for c in range(w) for r in range(h)]
					parts.append((y+dy,(w-1)*4+h-1,attr&0xF800,x+dx,ids))
				options.append((tiles,parts))
			choices=frontier([(a+b,ar+br) for a,ar in choices for b,br in options if a+b<=36])
		_,parts=min((choice for choice in choices if choice[0]<=32),key=lambda p:(len(p[1]),p[0]))
		bank=[];pieces=[]
		for y,z,attr,x,ids in parts:
			pieces.append((y,z,attr|len(bank),x))
			bank += [raw[t*32:(t+1)*32] for t in ids]
		start=len(raw)//32
		raw+=b''.join(bank)
		sources=list(range(start,start+len(bank)))

	assert len(bank)<=32,(len(bank),pieces)
	def pixels(mapping,tiles):
		result={}
		for j in range(int.from_bytes(mapping[:2],'big')):
			y,z,t,x=struct.unpack_from('>bBHh',mapping,2+j*6)
			w,h=(z>>2)+1,(z&3)+1
			for dx in range(w*8):
				for dy in range(h*8):
					sx=w*8-1-dx if t&0x800 else dx;sy=h*8-1-dy if t&0x1000 else dy
					data=tiles[(t&2047)+(sx//8)*h+sy//8]
					byte=data[(sy&7)*4+(sx&7)//2];color=(byte&15) if sx&1 else (byte>>4)
					if color:result.setdefault((x+dx,y+dy),color)
		return result
	runs=[]
	for source in sources:
		if runs and runs[-1][0]+runs[-1][1]==source and runs[-1][1]<16:runs[-1][1]+=1
		else:runs.append([source,1])
	new_row=struct.pack('>H',len(pieces))+b''.join(struct.pack('>bBHh',*p) for p in pieces)
	new_cue=struct.pack('>H',len(runs))+b''.join(struct.pack('>H',((n-1)<<12)|source) for source,n in runs)
	assert pixels(row,[raw[t*32:(t+1)*32] for t in indices])==pixels(new_row,bank), 'Compaction changed pixels'
	print('Compacted overflow pose: %d -> %d tiles, %d pieces, %d DMA runs' % (len(indices),len(bank),len(pieces),len(runs)))
	return new_row,new_cue,raw

def main():
	p = ArgumentParser(description=__doc__)
	p.add_argument('--source', type=Path, required=True)
	p.add_argument('--check', action='store_true')
	args = p.parse_args()
	folder = args.source / 'General/Sprites/Shields'
	outputs = {}
	for kind in KINDS:
		name = kind.replace(' ', '').replace('-', '')
		raw = remap_pixels((folder / (kind + '.unc')).read_bytes(), PLAYER_FROM_SK)
		maps = records((folder / ('Map - ' + kind + '.asm')).read_text())
		cues = records((folder / ('DPLC - ' + kind + '.asm')).read_text())
		if kind == 'Lightning Shield':
			# Stock sparks start at tile 31 and spill past a 32-tile shield bank.
			# Keep their five resident tiles at 27..31; no third VRAM allocation.
			raw += remap_pixels((folder / 'Sparks.unc').read_bytes(), PLAYER_FROM_SK)
			for f in (12, 13):
				row = bytearray(maps[f])
				tile = int.from_bytes(row[4:6], 'big') - 4
				row[4:6] = tile.to_bytes(2, 'big')
				maps[f] = bytes(row)
			cues += [b'\0\0']  # stock blank spark frame has no cue
		assert len(maps) == len(cues)
		for f in range(len(maps)):
			maps[f],cues[f],raw=compact_pose(raw,maps[f],cues[f])
		if kind == 'Bubble Shield':
			# The packed rebound replaces the old 36-tile source pose. Retain
			# only tiles referenced by live cues; do not carry both in ROM.
			used=set()
			for cue in cues:
				for j in range(int.from_bytes(cue[:2],'big')):
					run=int.from_bytes(cue[2+j*2:4+j*2],'big')
					used.update(range(run&4095,(run&4095)+(run>>12)+1))
			ids=sorted(used);lookup={old:new for new,old in enumerate(ids)}
			raw=b''.join(raw[t*32:(t+1)*32] for t in ids)
			for f,cue in enumerate(cues):
				data=bytearray(cue)
				for j in range(int.from_bytes(cue[:2],'big')):
					run=int.from_bytes(cue[2+j*2:4+j*2],'big')
					data[2+j*2:4+j*2]=((run&0xF000)|lookup[run&4095]).to_bytes(2,'big')
				cues[f]=bytes(data)
		# Empty mappings must not replace useful bank art. Insta cues for frames
		# 0..2 and 3..5 are complete sets, so bank migrations need no history.
		cues = [cue if int.from_bytes(row[:2], 'big') else b'\0\0' for row, cue in zip(maps, cues)]
		outputs['art/uncompressed/' + kind + '.unc'] = raw
		outputs['mappings/sprite/' + kind + '.bin'] = encode([
			[struct.unpack_from('>bBHh', row, 2+j*6) for j in range(int.from_bytes(row[:2], 'big'))]
			for row in maps])
		outputs['mappings/spriteDPLC/' + kind + '.asm'] = emit('DPLC_' + name, cues).encode()
		text = (folder / ('Anim - ' + kind + '.asm')).read_text()
		labels = re.findall(r'^(\w+):', text, re.M)
		for i, label in enumerate(labels):
			text = re.sub(r'\b' + label + r'\b', 'Ani_' + name if i == 0 else '.sequence' + str(i), text)
		outputs['mappings/sprite/' + kind + ' animation.asm'] = ('; Imported from skdisasm ' + REVISION + '.\n' + text).encode()
		kos = 2 + len(kosinski_plus(raw))
		nem = len(nemesis_compress(raw))
		print('%s: raw %d, KosM+ %d, Nemesis %d; raw direct DPLC, no added RAM' % (kind, len(raw), kos+(kos&1), nem+(nem&1)))
	shared = (args.source / 'Sound/SFX/3E - Fire Shield.asm').read_text()
	shared = re.search(r'; FM5 Data\n(.*?)(?=Sound_3E_Voices:)', shared, re.S)[1]
	for sid, title, name in SOUNDS:
		text = (args.source / ('Sound/SFX/' + sid + ' - ' + title + '.asm')).read_text()
		if sid in ('3F', '41'):
			text = text.replace('Sound_' + sid + '_Voices:', shared + 'Sound_' + sid + '_Voices:')
		text = re.sub(r'Sound_[A-Za-z0-9_]+', lambda m: 'Sfx_' + name + '_' +
			(m[0].split('_')[-1]), text)
		outputs['sound/SFX/' + name + '.asm'] = ('; S3&K ' + REVISION + '; editable imported SFX.\n' + text.rstrip() + '\n').encode()
	for path, data in outputs.items():
		file = ROOT / path
		if file.suffix == '.asm':
			data = data.replace(b'\r\n', b'\n').replace(b'\n', b'\r\n')
		if args.check:
			assert file.read_bytes() == data, path
		else:
			file.write_bytes(data)
	print('Imported four shield sheets/animations, complete DPLCs and seven SFX.')


if __name__ == '__main__':
	main()
