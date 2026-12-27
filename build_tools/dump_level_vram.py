#!/usr/bin/env python3
"""Capture Genesis Plus GX VRAM and label the ordinary-level shared allocations.

The atlas displays actual bytes through one selected CRAM line. Allocation
colors come from the built symbols, never from whether a tile looks blank.
Boss/capsule/results overlays are inventoried separately in the JSON manifest.
"""
import argparse
import csv
import ctypes as C
import hashlib
import json
from pathlib import Path
import re
import struct
import subprocess
import zipfile

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

from check_object_course import boot_level
from check_sprite_assets import plc_span
from genesis_test_core import Genesis
from import_ehz2_pp_background import nemesis

ROOT = Path(__file__).resolve().parents[1]
COLORS = dict(shared='#3AD4C3', dynamic='#79ACFF', hardware='#8C99B0',
	free='#A3E26B', conditional='#FFBD69', level='#59647D')


def allocations(s, zone=0, act=1):
	def bank(label, kind, first, end):
		return dict(label=label, kind=kind, start=first*32, end=end*32,
			tile_start=first, tile_end=end, tiles=end-first)

	t = lambda name: s['ArtTile_'+name]
	lower = [bank('Terrain / act art', 'level', 0, t('Hidden_Points')),
		bank('Hidden finish awards; signpost PLC', 'conditional', t('Hidden_Points'), t('Signpost')),
		bank('Signpost frame; finish overlay', 'conditional', t('Signpost'), t('Giant_Ring')),
		bank('Act art / giant-ring finish overlay', 'conditional', t('Giant_Ring'), t('Springs'))]
	if zone == 8 and act == 1:
		lower[:1] = [bank('SMZ1 terrain', 'level', 0, t('SMZ_Smoke1')),
			bank('SMZ1 smoke vent 1', 'dynamic', t('SMZ_Smoke1'), t('SMZ_Smoke2')),
			bank('SMZ1 smoke vent 2', 'dynamic', t('SMZ_Smoke2'), t('SMZ_Smoke2')+12),
			bank('Remaining act art', 'level', t('SMZ_Smoke2')+12, t('Hidden_Points'))]
	return lower+[

		bank('Diagonal springs / giant-ring finish overlay', 'shared', t('Spring_Diagonal'), t('Spring_Support')),
		bank('Spring support / giant-ring finish overlay', 'shared', t('Spring_Support'), t('Spring_Vertical')),
		bank('Vertical springs', 'shared', t('Spring_Vertical'), t('Spring_Horizontal')),
		bank('Horizontal springs', 'shared', t('Spring_Horizontal'), t('Spikes')),
		bank('Floor / side spikes', 'shared', t('Spikes'), t('FireballMaker')),
		bank('EHZ / HTZ launcher; otherwise reusable', 'conditional', t('FireballMaker'), t('Monitor')),
		bank('Monitor bodies', 'shared', t('Monitor'), t('Monitor_Icons')),
		bank('Four monitor-content DPLC slots', 'dynamic', t('Monitor_Icons'), t('Monitor_End')),
		bank('Checkpoint stem / orbs', 'shared', t('Lamppost'), t('CheckpointStars')),
		bank('Checkpoint bonus stars', 'dynamic', t('CheckpointStars'), t('CheckpointStars_End')),
		bank('Auxiliary shield', 'dynamic', t('Shield_2'), t('Shield_2_End')),
		bank('Title / large-explosion overlay seam', 'conditional', t('Shield_2_End'), t('Explosion')),
		bank('Normal explosion / fire effects', 'shared', t('Explosion'), t('Animal_1')),
		bank('Animal bank 1', 'shared', t('Animal_1'), t('Animal_2')),
		bank('Animal bank 2', 'shared', t('Animal_2'), s['vram_fg']//32),
		bank('Foreground plane table', 'hardware', s['vram_fg']//32, t('Sonic')),
		bank('Sonic body DPLC', 'dynamic', t('Sonic'), t('Tails')),
		bank('Tails body + tail; overlapping uploads', 'dynamic', t('Tails'), t('Ring')),
		bank('Rings / lost rings / sparkles', 'dynamic', t('Ring'), t('HUD')),
		bank('HUD / Debug glyphs / counters', 'dynamic', t('HUD'), t('HUD_End')),
		bank('Free after the HUD', 'free', t('HUD_End'), t('PrimaryTailsTail')),
		bank('Primary tail in Tails & Tails', 'conditional', t('PrimaryTailsTail'), s['vram_bg']//32),
		bank('Background plane table', 'hardware', s['vram_bg']//32, s['vram_hscroll']//32),
		bank('Horizontal-scroll table', 'hardware', s['vram_hscroll']//32, t('Shield')),
		bank('Primary shield / shared invincibility', 'dynamic', t('Shield'), t('Points')),
		bank('Primary / companion points', 'dynamic', t('Points'), s['vram_sprites']//32),
		bank('Hardware sprite table', 'hardware', s['vram_sprites']//32, t('Lives_Counter')),
		bank('Life art', 'dynamic', t('Lives_Counter'), t('Sonic_Dust')),
		bank('Primary dust / splash / countdown', 'dynamic', t('Sonic_Dust'), t('Tails_Dust')),
		bank('Companion dust / splash / countdown', 'dynamic', t('Tails_Dust'), 0x800),
	]


def cue_uses(rom, s, banks):
	"""Distinguish ordinary act PLCs from phase-specific writes to reclaimed banks."""
	sources = {v for n, v in s.items() if n.startswith('Kospm_')}
	locations = {n[4:]: s['ArtLoadCues']+(struct.unpack_from('>h', rom, value)[0] & ~s['PLCKos_IndexFlag'])
		for n, value in s.items() if n.startswith('ptr_PLC_')}
	locations.update({n: value for n, value in s.items()
		if re.fullmatch(r'PLCKosM_[A-Za-z0-9_]+', n) and not n.endswith('_End')})
	hits = []
	for label, base in sorted(locations.items()):
		count = struct.unpack_from('>h', rom, base)[0]+1
		assert 0 <= count <= 16, (label, count)
		for i in range(count):
			_, low, high = plc_span(rom, base+2+i*6, sources)
			for bank in banks:
				if bank['kind'] != 'free' and bank['tile_start'] != s['ArtTile_PrimaryTailsTail']:
					continue
				if low < bank['end'] and high > bank['start']:
					assert not re.fullmatch(r'PLC_[A-Z0-9]+_(?:Main|Extra)', label), (label, bank)
					hits.append(dict(plc=label, start=low, end=high, overlaps=bank['label']))
	return dict(lists_checked=len(locations), phase_overrides=hits)


def font(size, mono=False):
	for name in (('DejaVuSansMono.ttf', 'consola.ttf') if mono else ('DejaVuSans.ttf', 'arial.ttf')):
		try:
			return ImageFont.truetype(name, size)
		except OSError:
			pass
	return ImageFont.load_default()


def atlas(raw, palette, banks, metadata, output):
	image = Image.new('RGB', (1850, 2140), '#101725')
	draw = ImageDraw.Draw(image)
	white, muted = '#EDF2FC', '#B2BED4'
	draw.text((36, 28), 'MYSTIC ISLAND  /  SHARED LEVEL VRAM', font=font(34), fill=white)
	draw.text((36, 81), metadata['scene']+'  |  actual 64 KiB capture  |  palette line '+str(metadata['palette']),
		font=font(20), fill=muted)
	draw.text((36, 115), 'Translucent fills mark allocations. Blank or stale pixels do not mean free space.', font=font(20), fill=white)
	labels = dict(shared='Common object art', dynamic='Dynamic / shared effects', hardware='VDP tables',
		free='Reusable in ordinary play', conditional='Act / phase dependent', level='Terrain / act-specific')
	for i, (kind, label) in enumerate(labels.items()):
		x, y = 36+(i % 3)*600, 160+(i//3)*35
		draw.rectangle((x, y+3, x+18, y+21), fill=COLORS[kind])
		draw.text((x+29, y), label, font=font(18), fill=white)

	x0, y0, pitch = 132, 287, 26
	for column in range(32):
		draw.text((x0+column*pitch+2, y0-24), f'{column:02X}', font=font(13, True), fill=muted)
	for row in range(64):
		y = y0+row*pitch
		draw.text((25, y+2), f'${row*32:03X}', font=font(17, True), fill=white)
	for bank in banks:
		for tile in range(bank['tile_start'], bank['tile_end']):
			x, y = x0+(tile % 32)*pitch, y0+(tile//32)*pitch
			draw.rectangle((x, y, x+25, y+25), fill='#242E40')
			if bank['kind'] == 'hardware':
				draw.rectangle((x+1, y+1, x+24, y+23), fill='#263043')
				continue
			pattern = Image.new('RGB', (8, 8))
			pixels = pattern.load()
			for py in range(8):
				for px in range(8):
					value = raw[tile*32+py*4+px//2]
					index = (value >> 4) if px % 2 == 0 else (value & 15)
					pixels[px, py] = palette[index] if index else (7, 11, 18)
			image.paste(pattern.resize((24, 24), Image.Resampling.NEAREST), (x+1, y+1))

	# Tint each complete address range, with one exterior outline rather than
	# a colored square around every tile. Keep the original pixels readable.
	image = image.convert('RGBA')
	for bank in banks:
		mask = Image.new('L', (32*pitch+2, 64*pitch+2))
		shape = ImageDraw.Draw(mask)
		for row in range(bank['tile_start']//32, (bank['tile_end']-1)//32+1):
			first = max(bank['tile_start'], row*32)-row*32
			end = min(bank['tile_end'], (row+1)*32)-row*32
			shape.rectangle((first*pitch+1, row*pitch+1, end*pitch, (row+1)*pitch), fill=255)
		opacity = 20 if bank['kind'] == 'level' else 72
		layer = Image.new('RGBA', mask.size, COLORS[bank['kind']])
		layer.putalpha(mask.point(lambda value: value*opacity//255))
		image.alpha_composite(layer, (x0-1, y0-1))
		layer.putalpha(ImageChops.subtract(mask, mask.filter(ImageFilter.MinFilter(3))))
		image.alpha_composite(layer, (x0-1, y0-1))
	draw = ImageDraw.Draw(image)

	x, y = 990, 253
	draw.text((x, y), 'BANKS  /  END-EXCLUSIVE BYTE RANGES', font=font(22), fill=white)
	y += 45
	for bank in banks:
		draw.rectangle((x, y+5, x+10, y+42), fill=COLORS[bank['kind']])
		draw.text((x+22, y), bank['label'], font=font(19), fill=white)
		draw.text((x+22, y+25),
			f"${bank['tile_start']:03X}-${bank['tile_end']-1:03X}   ${bank['start']:04X}-${bank['end']:04X}   {bank['tiles']} tiles",
			font=font(16, True), fill=muted)
		y += 51

	notes = [
		'Tile IDs at left; add the hexadecimal column at the top.',
		'Green: 14 tiles free in every party. Modes 0-4 also have the nine tail tiles.',
		'Orange $51B-$528: 14 tiles used by EHZ/HTZ launchers.',
		'Boss, capsule and results phases replace inactive object banks.',
		'The terrain/object boundary depends on the act; it is not fixed at $260.',
		'VDP tables are reserved data, so their bytes are masked in this atlas.',
		'Water $001-$010 and end-sign overlays also live in the act-dependent region.',
	]
	for i, note in enumerate(notes):
		draw.text((36, 1980+i*19), note, font=font(15), fill=muted)
	image.convert('RGB').save(output/'shared-vram.png')


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--rom', type=Path, default=ROOT/'s2built.bin')
	p.add_argument('--listing', type=Path, default=ROOT/'md-main.lst')
	p.add_argument('--core', type=Path, required=True, help='Genesis Plus GX libretro core')
	p.add_argument('--system-directory', type=Path)
	p.add_argument('--zone', type=lambda x: int(x, 0), default=0)
	p.add_argument('--act', type=int, choices=range(1, 5), default=1, help='one-based act')
	p.add_argument('--timezone', type=int, choices=range(4), default=0)
	p.add_argument('--frames', type=int, default=60)
	p.add_argument('--palette', type=int, choices=range(4), default=0)
	p.add_argument('--pal', action='store_true')
	p.add_argument('--output', type=Path, required=True)
	a = p.parse_args()
	a.output.mkdir(parents=True, exist_ok=True)
	g = Genesis(a.core, a.rom, a.listing, a.output, a.pal, system_directory=a.system_directory)
	try:
		boot_level(g, zone=a.zone, act=a.act-1, timezone=a.timezone, vram_clear=1)
		g.run(a.frames)
		raw = bytes(g.vram[i ^ 1] for i in range(65536))
		# GX stores CRAM as native-endian packed BBBGGGRRR, not MD bus words.
		cram = list((C.c_uint16*64).in_dll(g.core, 'cram'))
		bus_colors = [((c & 7) << 1) | (((c >> 3) & 7) << 5) | (((c >> 6) & 7) << 9) for c in cram]
		palette = [tuple(((c >> shift) & 7)*255//7 for shift in (0, 3, 6))
			for c in cram[a.palette*16:a.palette*16+16]]
		banks = allocations(g.s, a.zone, a.act)
		assert banks[0]['start'] == 0 and banks[-1]['end'] == len(raw)
		assert all(left['end'] == right['start'] for left, right in zip(banks, banks[1:]))
		rom = a.rom.read_bytes()
		uses = cue_uses(rom, g.s, banks)
		springs = nemesis((ROOT/'art/nemesis/Springs.nem').read_bytes())
		start = g.s['ArtTile_Springs']*32
		assert raw[start:start+len(springs)] == springs, 'capture has not loaded the shared spring bank'
		try:
			commit = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()
		except (OSError, subprocess.CalledProcessError):
			commit = None
		metadata = dict(scene=f'Zone ${a.zone:02X}, act {a.act}, era {a.timezone}, '+('PAL' if a.pal else 'NTSC'),
			palette=a.palette, commit=commit, rom_sha256=hashlib.sha256(rom).hexdigest(),
			vram_sha256=hashlib.sha256(raw).hexdigest(), byte_order='VDP address order; packed 4bpp tiles',
			level_clock=g.read('Timer_frames', 2), vram_clear=True, banks=banks, plc_audit=uses,
			cram_md_words=bus_colors,
			notes=['Ordinary level contract; phase-specific PLCs may replace inactive object banks.',
				'Actual pattern pixels use one selected palette, so some level art appears recolored.',
				'Dynamic banks can be empty or stale until their first upload; they remain reserved.',
				'Tails body/tail share overlapping upload space; they are not two full independent banks.',
				'Finish art is contiguous: hidden awards, signpost, giant ring/flash; it ends at vertical springs.',
				'The giant ring replaces diagonal springs/support; SMZ smoke streams at $283 and monitors remain intact.',
				'Water uses tiles $001-$010 when active, within the act-dependent lower region.'])
		(a.output/'vram.bin').write_bytes(raw)
		(a.output/'cram.bin').write_bytes(struct.pack('>64H', *bus_colors))
		(a.output/'allocation.json').write_bytes((json.dumps(metadata, indent=2)+'\n').replace('\n', '\r\n').encode())
		with (a.output/'allocation.csv').open('w', newline='') as file:
			writer = csv.DictWriter(file, fieldnames=list(banks[0]))
			writer.writeheader()
			writer.writerows(banks)
		g.video.save(a.output/'scene.png')
		atlas(raw, palette, banks, metadata, a.output)
		with zipfile.ZipFile(a.output/'shared-vram-dump.zip', 'w', zipfile.ZIP_DEFLATED) as archive:
			for name in ('vram.bin', 'cram.bin', 'allocation.json', 'allocation.csv', 'scene.png', 'shared-vram.png'):
				archive.write(a.output/name, name)
		print(json.dumps(dict(bytes=len(raw), banks=len(banks), plc_lists=uses['lists_checked'],
			overrides=uses['phase_overrides'], output=str(a.output))))
	finally:
		g.close()


if __name__ == '__main__':
	main()
