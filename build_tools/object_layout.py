"""Mystic Island's eight-byte, big-endian object placement format.

Importers reading an original game's six-byte data must still decode that
source format, then write their converted rows through encode().
"""
import argparse
from pathlib import Path
import struct

RECORD = struct.Struct('>HHBBH')
SIZE = RECORD.size
ALL_TIMEZONES = 0xE0  # Sonic CD: Past=$20, Present=$40, Future=$80
TERMINATOR = bytes.fromhex('FFFF000000000000')


def object_index(data, symbols):
	"""Resolve placement IDs across constructor and update routines in both test runners."""
	codes = list(struct.unpack_from('>256I', data, symbols['Obj_Index']))
	ids_by_code = {pointer: oid for oid, pointer in enumerate(codes)}
	# A null SST pointer remains distinct from the ObjNull constructor.
	ids_by_code[0] = 0
	# Ordinary platforms replace their constructor pointer after spawning.
	# Keep the fixture-only ID projection useful throughout their lifetime.
	for constructor, states in (
			('Obj19', ('CPZLift', 'CPZLift_Move')),
			('CPZSquare', ('CPZSquare_Move',)),
			('CPZGate', ('CPZGate_Move',)),
			('CPZBooster', ('CPZBooster_Move',)),
			('CPZCap', ('CPZCap_Main',)),
			('CPZTube', ('CPZTube_Run',)),
			('CPZExit', ('CPZExit_Main',)),
			('CPZFloat', ('CPZFloat_Main',)),
			('Grabber', ('Grabber_Main',)),
			('Flicky', ('MMZ_Dove', 'MMZ_Sheep')),
			('MMZ_Goal', ('MMZ_Goal_Wait', 'MMZ_Goal_Draw')),
			('Wanderer', ('Wanderer_Place', 'Wanderer_Start', 'Wanderer_Patrol', 'Wanderer_Pause')),
			('Springs', ('Springs_Up', 'Springs_Horizontal', 'Springs_Down',
				'Springs_DiagonallyUp', 'Springs_DiagonallyDown')),
			('SMZ_RunningDisc', ('SMZ_Disc_Action', 'SMZ_Disc_Hidden')),
			('Ring', ('Ring_Animate', 'Ring_Collect', 'Ring_Sparkle')),
			('Monitor', ('Monitor_Active', 'Monitor_Break', 'Monitor_Broken', 'Monitor_ShellAndIcon',
				'Monitor_DrawShell', 'Monitor_Carried', 'Monitor_Retired')),
			('CollisionSwitcher', ('CollisionSwitcher_Line', 'CollisionSwitcher_Revolve')),
			('Obj79', ('Checkpoint_Main','Checkpoint_WaitBall','Pole_Active','TimePole_Main','TimePole_Spin')),
			('LostRings', ('LostRing_Move', 'LostRing_Collect')),
			('TwistingPathway', ('TwistingPathway_Main', 'TwistingPathway_Cage')),
			('SMZ_SpinConvey', ('SMZ_SpinC_Move',)),
			('MorphingPlatform', ('MorphingPlatform_Run',)),
			('Obj1B', ('Obj1B_Dispatch','MMZ_Floor_Idle','MMZ_Floor_Delay','MMZ_Floor_Break','MMZ_Floor_Static',
				'Floor_Wait','Floor_Delay','Floor_BreakSlab','Floor_BreakColumn','Floor_Static','FloorPiece_Run')),
			('WheelCarrier', ('MMZ_Wheel_Fall','MMZ_Wheel_Roll')),
			('MMZ_MechaBu', ('MMZ_MechaBu_Fall','MMZ_MechaBu_Walk')),
			('Bomb', ('Bomb_Fall','Bomb_SmallWait','Bomb_SmallWalk','Bomb_SmallBurn','Bomb_BigWalk','Bomb_BigWaitCharge','Bomb_BigCharge','Bomb_BigWaitTarget','Bomb_BigPreFuse','Bomb_BigBurn','Bomb_BigDetonate','Bomb_BigScatter','Bomb_BigRemove')),
			('SMZ_Saws', ('SMZ_Saw_Action','MMZ_Saw_HoldIn','MMZ_Saw_Extend','MMZ_Saw_HoldOut','MMZ_Saw_Retract',
				'Saw_Draw','Saw_OscillateX','Saw_OscillateY','Saw_WaitLeft','Saw_WaitRight','Saw_Projectile','Saw_DiagonalHold','Saw_DiagonalTravel',
				'Saw_ClockSweep','Saw_Hold','Saw_Travel')),
			('SMZ_ScrapStomp', ('SMZ_Sto_Action','MMZ_Crusher_Run','Stomper_Run')),
			('SMZ_Teleport', ('SMZ_Teleport_Main',))):
		if constructor in symbols:
			for label in states:
				if label in symbols:
					ids_by_code[symbols[label]] = ids_by_code[symbols[constructor]]
	for label in ('Plat_Top', 'Plat_Full', 'Plat_FallingIntangible', 'Platform_SuspendedBody'):
		if label in symbols:
			ids_by_code[symbols[label]] = ids_by_code[symbols['Obj18']]
	return codes, ids_by_code


def layout_id(runner, obj, value):
	"""Recover the placed object type when several objects share a routine."""
	if value in (runner.s.get('Spiny_Move'), runner.s.get('Spiny_Aim')):
		return 0xCA if runner.get(obj, 'obAnim') else 0xC9
	# Mounted springs and monitors share the ownership-only manager entry.
	if value == runner.s.get('PlatformMount_Child'):
		kind = runner.get(obj, 'Mount_kind', 2)
		return {0: 0x14, 2: 0x12}.get(kind, value)
	if value in (runner.s.get('MMZ_Platform_Run'), runner.s.get('PlatformGroup_Run')):
		mapping = runner.get(obj, 'obMap', 4)
		# Only synchronized singles came from $A3. The same offsets hold
		# member links in larger groups, so inspect the fixed states first.
		if 'spin_syncmask' in runner.s and runner.get(obj, 'platgroup_state', 4) in (
				runner.s['SpinPlatform_Fixed'], runner.s['SpinPlatform_Turn']) and runner.get(obj, 'spin_syncmask', 2):
			return 0xA3
		return 0xA6 if mapping in (runner.s.get('Map_MMZ_Vanish'), runner.s.get('Map_SMZ_VanP')) else 0xA9
	if value == runner.s.get('SwingingPtfm') and 'swing_body_shape' in runner.s and runner.get(obj, 'obRoutine'):
		return {0: 0xDB, 1: 0xDC, 2: 0x17, 3: 0xDD, 4: 0xDE}[runner.get(obj, 'swing_body_shape')]
	return runner.ids_by_code.get(value, value)


def decode(data):
    if len(data) < SIZE or len(data) % SIZE or data[-SIZE:] != TERMINATOR:
        raise ValueError('Object layout needs complete eight-byte records and a final terminator')
    rows = list(RECORD.iter_unpack(data[:-SIZE]))
    previous = 0
    for x, y, object_id, timezones, subtype in rows:
        if not previous <= x < 0xFFFF or (y & 0x1000 and object_id not in (0x17, 0x18, 0xDB, 0xDC, 0xDD, 0xDE)):
            raise ValueError('Invalid coordinate, ordering or Y flags')
        previous = x
    return rows


def encode(rows):
	# Signs must be visible to the loader before their first update.
	data = b''.join(RECORD.pack(x, y | 0x8000 if oid == 0x7E else y, oid, eras, subtype)
		for x, y, oid, eras, subtype in rows) + TERMINATOR
	decode(data)
	return data


def with_timezones(row):
    """Accept legacy four-field importer/fixture rows, or full five-field rows."""
    if len(row) == 4:
        x, y, object_id, subtype = row
        return x, y, object_id, ALL_TIMEZONES, subtype
    if len(row) != 5:
        raise ValueError('Expected X/Y/ID/time-mask/subtype')
    return tuple(row)


def legacy_saw_subtype(subtype, metal=False):
	"""Translate a pre-sweep $A4 subtype while preserving its old motion."""
	reserved = subtype & 0xF000
	if metal or subtype & 0x100:
		return reserved | 0x0216 | (subtype & 0x80)
	return reserved | (0, 0x0301, 0x0401, 0x0501, 0x0601, 0, 0, 0)[subtype & 7]


def legacy_disc_subtype(subtype):
	"""Keep S1's two gear sizes, signed speed and the shared hidden-spot bit."""
	return (subtype & 0x100) | ((subtype & 0xF0) << 8) | (0x66 if subtype & 15 else 0x88)


def convert_legacy_saws(data, metal=False):
	rows = decode(data)
	legacy_mask = 0xF180 if metal else 0xF007
	for x, _, object_id, _, subtype in rows:
		if object_id == 0xA4 and subtype & ~legacy_mask:
			raise ValueError(f'Saw at X=${x:04X} has a non-legacy subtype ${subtype:04X}')
	return encode((*row[:4], legacy_saw_subtype(row[4], metal)) if row[2] == 0xA4 else row
		for row in rows)


def convert_s3k(data):
    if len(data) < 6 or len(data) % 6 or data[-6:] != bytes.fromhex('FFFF00000000'):
        raise ValueError('Input is not a terminated six-byte S3&K layout')
    return encode(with_timezones(row) for row in struct.iter_unpack('>HHBB', data[:-6]))


def mount_settings(row):
    """Six platform payload bits; presence and coordinates retain their masks."""
    _, y, oid, eras, _ = row
    return ((eras & 31) | ((y & 0x1000) >> 7)) if oid in (0x17, 0x18, 0xDB, 0xDC, 0xDD, 0xDE) else 0


def with_mount(row, settings):
    x, y, oid, eras, subtype = row
    if oid not in (0x17, 0x18, 0xDB, 0xDC, 0xDD, 0xDE) or not 0 <= settings < 64:
        raise ValueError('Mount settings require a platform and a six-bit value')
    return x, (y & ~0x1000) | ((settings & 32) << 7), oid, (eras & 0xE0) | (settings & 31), subtype


if __name__ == '__main__':
	parser = argparse.ArgumentParser(description='Convert supported object layouts in place.')
	mode = parser.add_mutually_exclusive_group(required=True)
	mode.add_argument('--from-s3k', action='store_true')
	mode.add_argument('--legacy-saws', choices=('scrap', 'metal'), help='Translate legacy $A4 records')
	parser.add_argument('files', nargs='+', type=Path)
	args = parser.parse_args()
	# Validate every input before replacing any of them.
	if args.from_s3k:
		converted = [(path, convert_s3k(path.read_bytes())) for path in args.files]
		message = f'Converted {len(converted)} layouts; existing objects appear in every era.'
	else:
		converted = [(path, convert_legacy_saws(path.read_bytes(), args.legacy_saws == 'metal'))
			for path in args.files]
		message = f'Updated saw subtypes in {len(converted)} layouts.'
	for path, data in converted:
		path.write_bytes(data)
	print(message)
