#!/usr/bin/env python3
"""Pack resident object and end-of-act art from the editable sources.

--import-nemesis imports untouched legacy banks; shared boss art comes from
build_boss_shared_art.py. Ordinary packing reads the editable .unc files.
"""
from pathlib import Path
import argparse
import json
import struct
from convert_s1_ss_background import kosinski_plus, kosinski_plus_decode, unpack_bank
from import_ehz2_pp_background import nemesis

ROOT = Path(__file__).resolve().parents[1]
BANKS = (
	('OldEggPod', 'Old Eggpod', 'Nem_OldEggPod'),
	('EggmanFace', 'Eggman face', 'Nem_OldEggPod'),
	('EggRoboHead', 'Egg Robo head', None),
	('Weapons', 'Boss weapons', 'Nem_Weapons'),
	('Exhaust', 'Boss exhaust', 'Nem_Exhaust'),
	('Prison', 'Prison Capsule', 'Nem_Prison'),
	('EHZ_Boss', 'EHZ boss', 'Nem_EHZ_Boss'),
	('CPZBossWeapons', 'CPZ boss weapons', None),
	('ARZBossWeapons', 'ARZ boss weapons', None),
	('CNZBossWeapons', 'CNZ boss weapons', None),
	('MCZBossWeapons', 'MCZ boss weapons', None),
	('MTZBossWeapons', 'MTZ boss weapons', None),
	('CPZBossSmoke', 'CPZ boss smoke', None),
	('MCZBossDebris', 'MCZ boss debris', None),
	('BossExplosion', 'Large explosion', 'Nem_BossExplosion'),
	('MechaEffects', 'Mecha Sonic effects', 'Nem_MechaEffects'),
	('Bonus', 'Hidden bonus', 'Nem_Bonus'),
	('Explosion', 'Explosion', 'Nem_Explosion'),
	('Bomb', 'Enemy Bomb', None),
	('BallhogH', 'Enemy Ballhog (Horizontal)', None),
	('IndustrialFloor', 'Collapsing Floor (Industrial)', None),
	('SwingSpikeball', 'Swinging Spikeball', None),
	('IndustrialBlock', 'Moving Block (Industrial)', None),
)


# Common MMZ art is stored once. Each act fills the same three private ranges.
MMZ_BANKS = (
	('MMZ Crusher and floor', 'MMZ1 Sprite Atlas', 38, 72),
	('MMZ Mecha-Bu', 'MMZ1 Sprite Atlas', 270, 48),
	('MMZ Time post heads', 'MMZ1 Sprite Atlas', 432, 22),
	('MMZ Generator', 'MMZ1 Sprite Atlas', 454, 23),
	('MMZ Generator Past', 'MMZ1 Generator Past', 0, 23),
	('MMZ1 Platforms', 'MMZ1 Sprite Atlas', 0, 38),
	('MMZ1 Saws and seesaw', 'MMZ1 Sprite Atlas', 110, 160),
	('MMZ1 Enemies', 'MMZ1 Sprite Atlas', 318, 114),
	('MMZ2 Emitters and doors', 'MMZ2 Emitters and doors', 0, 38),
	('MMZ2 Bomb and crushers', 'MMZ2 Bomb and crushers', 0, 121),
	('MMZ2 Dango and doors', 'MMZ2 Dango and doors', 0, 102),
)


def pack_moduled(raw, *, optimal=False):
	assert 0 < len(raw) <= 0xFFFF and not len(raw) % 32
	packed = bytearray(struct.pack('>H', len(raw)))
	for start in range(0, len(raw), 0x1000):
		module = raw[start:start+0x1000]
		stream = bytes(kosinski_plus(module, optimal=optimal))
		assert kosinski_plus_decode(stream)[0] == module
		packed += stream
	return bytes(packed)


def write_packed(path, raw, packed):
	"""Keep an optimized archive only if it still decodes to the editable art."""
	if path.exists() and path.stat().st_size <= len(packed):
		current = path.read_bytes()
		try:
			decoded = unpack_bank(current) if path.suffix == '.kospm' else kosinski_plus_decode(current)[0]
		except (IndexError, struct.error, AssertionError):
			pass  # Replace an incomplete or damaged archive.
		else:
			if decoded == raw:
				return current
	path.write_bytes(packed)
	return packed


def main():
	p = argparse.ArgumentParser(description=__doc__)
	p.add_argument('--import-nemesis', action='store_true')
	p.add_argument('--rom', type=Path)
	p.add_argument('--listing', type=Path)
	p.add_argument('--report', type=Path)
	a = p.parse_args()
	cache = {}
	if a.import_nemesis:
		assert a.rom and a.listing
		import native_test_core as n
		m = n.Native(a.rom, a.listing)
		rom = a.rom.read_bytes()

	def decode(original):
		if original not in cache:
			count = struct.unpack_from('>H', rom, m.s[original])[0] & 0x7FFF
			m.act('NemDecToRAM', regs={n.UC_M68K_REG_A0:m.s[original],
				n.UC_M68K_REG_A4:0xFF0000}, limit=2000000)
			cache[original] = bytes(m.cpu.mem_read(0xFF0000, count*32))
		return cache[original]

	report = []

	def pack(name, raw, label, *, optimal=False):
		path = ROOT / f'art/moduled kosinski/{name}.kospm'
		packed = write_packed(path, raw, pack_moduled(raw, optimal=optimal))
		report.append(dict(label=label, raw=len(raw), packed=len(packed), odd=bool(len(packed) & 1)))

	for label, name, original in BANKS:
		source = ROOT / f'art/uncompressed/{name}.unc'
		if a.import_nemesis and original is not None and label not in ('OldEggPod','EggmanFace','Exhaust'):
			raw = decode(original)
			if source.exists():
				assert source.read_bytes() == raw, source
			else:
				source.write_bytes(raw)
		raw = source.read_bytes()
		pack(name, raw, 'Kospm_'+label)

	# Keep the Nemesis sheet used by SonLVL. Only the module is linked.
	spikes = nemesis((ROOT/'art/nemesis/Spikes.nem').read_bytes())
	assert len(spikes) == 16*32
	pack('Spikes', spikes, 'Kospm_Spikes', optimal=True)

	# The wheel DPLC streams four frames. Only frame zero seeds the resident bank.
	path = ROOT / 'art/moduled kosinski/LZ conveyor.unc'
	resident = path.read_bytes()
	wheels = (ROOT / 'art/uncompressed/LZ conveyor wheels.unc').read_bytes()
	assert len(resident) == 32 * 32 and len(wheels) == 64 * 32
	if resident[:512] != wheels[:512]:
		resident = wheels[:512] + resident[512:]
		path.write_bytes(resident)
	pack('LZ conveyor', resident, 'Kospm_LzWheel')

	# One immutable source contains every MCZ drill phase. A plain archive
	# lets the ordinary RAM decoder prepare it without a one-module limit.
	drills = (ROOT/'art/uncompressed/MCZ boss drills.unc').read_bytes()
	packed = bytes(kosinski_plus(drills))
	assert kosinski_plus_decode(packed)[0]==drills
	packed = write_packed(ROOT/'art/kosinski/MCZ boss drills.kosp', drills, packed)
	report.append(dict(label='Kos_MCZBossDrills',raw=len(drills),packed=len(packed),odd=bool(len(packed)&1)))
	# The Act 2 door module has exactly twelve tiles free before the time heads.
	goal=(ROOT/'art/uncompressed/MMZ2 Goal.unc').read_bytes()
	assert len(goal)==12*32
	for name,master,start,count in MMZ_BANKS:
		raw=(ROOT/f'art/uncompressed/{master}.unc').read_bytes()[start*32:(start+count)*32]
		assert len(raw)==count*32,(name,'master range')
		if name=='MMZ2 Dango and doors':
			raw+=goal
		pack(name, raw, name)
	good=(ROOT/'art/uncompressed/MMZ1 Saw Good Future.unc').read_bytes()+(ROOT/'art/uncompressed/MMZ1 Seesaw Good Future.unc').read_bytes()
	assert len(good)==160*32
	pack('MMZ1 Saws and seesaw Good Future', good, 'MMZ1 Good Future saws/seesaw')
	# Editor-only composite: edit the ordinary shared master or private sources,
	# then rebuild. The common 165 tiles are never duplicated in the ROM.
	preview=bytearray((ROOT/'art/uncompressed/MMZ1 Sprite Atlas.unc').read_bytes())
	for name,start,count in (('MMZ2 Emitters and doors',0,38),('MMZ2 Bomb and crushers',110,121),('MMZ2 Dango and doors',318,102)):
		preview[start*32:(start+count)*32]=(ROOT/f'art/uncompressed/{name}.unc').read_bytes()
	preview[420*32:432*32]=goal
	(ROOT/'art/uncompressed/MMZ2 Editor Atlas.unc').write_bytes(preview)
	# Final Zone's already-converted reserved banks are retained as authored.
	if a.report:
		a.report.write_text(json.dumps(report, indent=2)+'\n')
	print(f'{len(report)} art banks: {sum(x["raw"] for x in report)} raw '
		f'-> {sum(x["packed"] for x in report)} Kosinski+ bytes.')


if __name__ == '__main__':
	main()
