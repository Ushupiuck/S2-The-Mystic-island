#!/usr/bin/env python3
from pathlib import Path
import argparse
import configparser
import ctypes as C
import hashlib
import json
import struct
import sys
import wave

import numpy as np

project = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(project / 'build_tools'))
from genesis_test_core import Genesis, Z80Registers
from check_music_sequences import current_music

p = argparse.ArgumentParser(description='Play music, effects and 1-up restoration on a Genesis Plus GX libretro core.')
p.add_argument('--core', type=Path, required=True)
p.add_argument('--rom', type=Path, default=project / 's2built.bin')
p.add_argument('--listing', type=Path, default=project / 'md-main.lst')
p.add_argument('--output', type=Path)
p.add_argument('--effects', action='store_true')
p.add_argument('--jingles', action='store_true')
p.add_argument('--priority', action='store_true', help='Check bumper/Continue SFX arbitration and priority release.')
p.add_argument('--startup', action='store_true', help='Check cold/cached starts and the 1,3,5,7 confirmation ring cadence.')
p.add_argument('--switches', action='store_true', help='Trace DPCM continuity while rapidly selecting different songs.')
p.add_argument('--demos', action='store_true', help='Trace music and SFX through a full attract-mode rotation with Nuked OPN2.')
p.add_argument('--timing', action='store_true', help='Trace Z80 IRQ completion through two loops of selected songs (default: every paged song).')
p.add_argument('--pal', action='store_true')
p.add_argument('--system-directory', type=Path)
p.add_argument('--songs', nargs='*')
p.add_argument('--frames', type=int, default=600)
args = p.parse_args()
source = project
output = args.output or project / '.sound-build' / ('playback-pal' if args.pal else 'playback-ntsc')
output.mkdir(parents=True, exist_ok=True)
g = Genesis(args.core, args.rom, args.listing, output, args.pal,
	core_options={b'genesis_plus_gx_ym2612': b'nuked (ym2612)'} if args.demos else None,
	system_directory=args.system_directory)

class Geometry(C.Structure):
	_fields_ = [('base_width', C.c_uint), ('base_height', C.c_uint), ('max_width', C.c_uint), ('max_height', C.c_uint), ('aspect_ratio', C.c_float)]
class Timing(C.Structure):
	_fields_ = [('fps', C.c_double), ('sample_rate', C.c_double)]
class AVInfo(C.Structure):
	_fields_ = [('geometry', Geometry), ('timing', Timing)]
av = AVInfo()
g.core.retro_get_system_av_info(C.byref(av))
print('Audio configuration:', av.timing.fps, av.timing.sample_rate, flush=True)

chunks = []
capture = False
def batch(data, frames):
	if capture:
		chunks.append(C.string_at(data, frames * 4))
	return frames
def sample(left, right):
	if capture:
		chunks.append(struct.pack('<hh', left, right))
Batch = C.CFUNCTYPE(C.c_size_t, C.c_void_p, C.c_size_t)
Sample = C.CFUNCTYPE(None, C.c_int16, C.c_int16)
g.callbacks[2] = Sample(sample)
g.callbacks[3] = Batch(batch)
g.core.retro_set_audio_sample(g.callbacks[2])
g.core.retro_set_audio_sample_batch(g.callbacks[3])

def step(count=1):
	for _ in range(count):
		g.run()
		assert not g.read('v_errortype'), ('CPU exception', g.frame, g.read('v_errortype'))


def demo_rotation(rom):
	"""Follow the title loop without state loads, including the title-card flag."""
	regs = Z80Registers.in_dll(g.core, 'Z80')
	write = C.CFUNCTYPE(None, C.c_uint, C.c_uint8)
	slot = C.c_void_p.in_dll(g.core, 'z80_writemem')
	original = slot.value
	forward = write(original)
	writes, edges = [], []

	@write
	def trace(address, value):
		if 0x4000 <= address <= 0x4003:
			writes.append((regs.cycles, address, value, regs.ix.d))
		elif address == g.s['zMusicTickBusy']:
			edges.append(value)
		forward(address, value)

	demos = []
	entry = None
	register = pending = None
	clocks = 3420 * (313 if args.pal else 262)
	slot.value = C.cast(trace,C.c_void_p).value
	try:
		for frame in range(20000):
			writes.clear()
			edges.clear()
			step()
			if g.read('v_gamemode',2) & 0x7FFF == g.s['Demo']:
				if entry is None:
					index = g.s['Demo_Levels'] + 2*len(demos)
					zone, act = rom[index:index+2]
					assert g.read('Current_ZoneAndAct',2) == (zone<<8 | act)
					row = g.s['MusicList'] + 2*(zone*g.s['ActsPerZone']+act)
					entry = dict(zone=zone, act=act, song=int.from_bytes(rom[row:row+2],'big'),
						frames=0, music_patches=0, effect_patches=0, minimum_hold=clocks)
				entry['frames'] += 1
				assert edges == [1,0], ('Demo IRQ',entry,edges)
				if entry['frames'] == 180:
					assert current_music(g,rom,g.zram) == entry['song'], ('Wrong demo theme',entry)
			elif entry is not None:
				assert entry['frames'] >= 180 and entry['music_patches'] and entry['effect_patches'], entry
				demos.append(entry)
				print('Demo passed',entry,flush=True)
				entry = None
			# Check the next address on either port, even at a title transition.
			for cycle, address, value, owner in writes:
				now = frame*clocks + cycle
				if not address & 1:
					if pending is not None:
						hold = now-pending
						assert hold >= 12*42, ('Short YM operator write',g.frame,hex(register),hold)
						if entry is not None:
							entry['minimum_hold'] = min(entry['minimum_hold'],hold)
						pending = None
					register = value
				elif register is not None and 0x30 <= register < 0xA0:
					pending = now
				elif entry is not None and register in (0xB0,0xB1,0xB2):
					if g.s['zTracksStart'] <= owner < g.s['zTracksEnd']:
						entry['music_patches'] += 1
					elif g.s['zTracksSFXStart'] <= owner < g.s['zTracksSFXEnd']:
						entry['effect_patches'] += 1
			if demos and entry is None and not g.read('v_demonum',2) and g.title_ready():
				assert len(demos) == 4 and all(d['minimum_hold'] < clocks for d in demos)
				return demos
		raise AssertionError(('Demo rotation never returned to title',demos,entry))
	finally:
		slot.value = original


for _ in range(1800):
	step()
	if g.title_ready():
		break
else:
	raise AssertionError('Title did not start')
rom = args.rom.read_bytes()
if args.demos:
	demos = demo_rotation(rom)
g.write('f_levselcheat', 1)
g.enter_level_select()
g.write('v_levselitem', g.s['LevelSelect_SoundItem'], 2)
step(5)
g.video.save(output / 'sound-test.png')
menu = g.save()
ini = configparser.ConfigParser(interpolation=None)
ini.read(source / 'sound/music/music.ini')
streamed = 'Music_Index' in g.s
report = {'region': 'PAL' if args.pal else 'NTSC', 'sample_rate': av.timing.sample_rate, 'emulator': g.emulator, 'rom_sha256': hashlib.sha256(rom).hexdigest(), 'songs': []}

if args.demos:
	report['demos'] = demos

for index, name in enumerate(ini.sections(), 1):
	if args.songs and name not in args.songs:
		continue
	g.restore(menu)
	g.write('v_levselsound', index, 2)
	step(2)
	g.buttons = {0}
	step(2)
	g.buttons = set()
	step(15)
	chunks.clear()
	capture = True
	before = g.read('Vint_runcount', 4)
	step(args.frames)
	after = g.read('Vint_runcount', 4)
	capture = False
	pcm = b''.join(chunks)
	values = np.frombuffer(pcm, dtype='<i2').astype(np.float64)
	assert values.size > av.timing.sample_rate * 2, ('No audio callback output', name)
	if ini[name].getboolean('Reserved', fallback=False):
		assert not np.count_nonzero(values), ('Reserved stage plays audio', name)
	else:
		assert np.count_nonzero(values) > 1000, ('Silent music', name)
	assert before != after, ('Game stalled', name)
	assert g.read('v_levselitem', 2) == g.s['LevelSelect_SoundItem'], ('Sound test exited', name)
	if streamed:
		bank = None
		flags = rom[g.s['Music_Index'] + (index - 1) * 8 + 6]
	else:
		bank, low, high, flags = rom[g.s['zMasterPlaylist'] + (index - 1) * 4:g.s['zMasterPlaylist'] + index * 4]
	entry = {'id': index, 'name': name, 'title': ini[name]['Title'], 'bank': bank, 'compressed_in_rom': not bool(flags & 0x10), 'frames': args.frames, 'pcm_sha256': hashlib.sha256(pcm).hexdigest(), 'sample_frames': len(pcm) // 4, 'rms': float(np.sqrt(np.mean(values * values))), 'peak': int(np.max(np.abs(values))), 'nonzero_samples': int(np.count_nonzero(values))}
	report['songs'].append(entry)
	if name in ['GHZ', 'SBZ', 'LBZ2_S3', 'EHZ', 'ExtraLife']:
		with wave.open(str(output / (name + '.wav')), 'wb') as wav:
			wav.setnchannels(2)
			wav.setsampwidth(2)
			wav.setframerate(round(av.timing.sample_rate))
			wav.writeframes(pcm)
	print(f'{report["region"]}: {index:02X} {name} {"streamed" if streamed else f"bank {bank}"} {"Kos+" if entry["compressed_in_rom"] else "raw"} RMS={entry["rms"]:.1f}', flush=True)
	(output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')

zram = g.zram


def zr(name, size=1):
	address = g.s[name] if isinstance(name, str) else name
	return int.from_bytes(bytes(zram[address:address + size]), 'little')


def play(sound_id):
	g.write('v_levselsound', sound_id, 2)
	step(2)
	g.buttons = {0}
	step(2)
	g.buttons = set()
	step(1)


if args.timing:
	# Sampling the busy bit only at frame end can miss an entire IRQ.
	# Count the actual entry and exit stores, including the first note.
	from check_music_sequences import music, playback_frames, current_music
	scores = music(args.rom, args.listing, source/'sound/music/music.ini')
	selected = args.songs or [name for name,(raw,_,_) in scores.items()
		if len(raw) > g.s['Music_CacheSlots'] * g.s['Music_PageSize']]
	assert selected and set(selected) <= scores.keys(), ('Invalid timing selection', selected)
	report['timing'] = {}
	regs = Z80Registers.in_dll(g.core, 'Z80')
	busy, page = g.s['zMusicTickBusy'], g.s['zMusicPageRequest']
	Write = C.CFUNCTYPE(None, C.c_uint, C.c_uint8)
	writer_slot = C.c_void_p.in_dll(g.core, 'z80_writemem')
	original_address = writer_slot.value
	original_writer = Write(original_address)
	def trace_tick(address, value):
		global stack_low
		# A stack write at SP can overwrite the last byte of a split
		# patch even when all the IRQs finish within their frames.
		if address < stack_low and address == regs.sp.d:
			stack_low = address
		if address == busy:
			edges.append((bool(value), regs.cycles))
		elif address == page:
			requests.append(value)
		original_writer(address, value)
	watcher = Write(trace_tick)
	for name in selected:
		g.restore(menu)
		song_id = list(scores).index(name)+1
		play(song_id)
		frames = playback_frames(scores[name][0])+8
		edges, requests = [], []
		stack_low = g.s['zStack']
		longest = request_count = burst = 0
		writer_slot.value = C.cast(watcher,C.c_void_p).value
		try:
			for frame in range(frames):
				edges.clear()
				requests.clear()
				step()
				assert [active for active,_ in edges] == [True,False], (name,'IRQ overrun or missed tick',frame,edges,requests)
				longest = max(longest, edges[1][1]-edges[0][1])
				request_count += len(requests)
				burst = max(burst, len(requests))
				if frame == 8:
					assert current_music(g,rom,zram) == song_id, (name,'Wrong timing target')
		finally:
			writer_slot.value = original_address
		assert stack_low >= g.s['zMusicCacheEndRAM'], (name,'Stack overlaps music data',hex(stack_low))
		report['timing'][name] = dict(frames=frames, longest_master_clocks=longest, stack_low=stack_low,
			page_requests=request_count, max_requests_per_frame=burst)
		print(f'{name} passed {frames} consecutive Z80 IRQs, peak {longest} master clocks.', flush=True)
		(output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')

if args.startup:
	from check_music_sequences import current_music
	report['startup'] = []
	baseline = None
	for case, prior, last in (
			('ring-alone', [], g.s['SndID_Ring']),
			('code-1357', [1, 3, 5], 7), ('4-to-7', [4], 7),
			('5-to-7', [5], 7), ('6-to-7', [6], 7), ('7-cached', [7, 5], 7),
			('dense-cold', [5, 6], g.s['MusID_GRGZ1'])):
		g.restore(menu)
		for song in prior:
			play(song)
			step(90)
		# The MD keeps alternating across scenes. A completed demo run
		# can leave the right channel next even on the title screen.
		right_ring = bool(g.read('RingSoundToggle'))
		ring_track = g.s['zSFX_FM5' if right_ring else 'zSFX_FM4']
		rows = []
		chunks.clear()
		capture = True
		g.write('v_levselsound', last, 2)
		g.buttons = {0}
		for frame in range(48):
			step()
			g.buttons = set()
			rows.append({'busy': zr('zMusicTickBusy'), 'starting': zr('zMusicStarting'),
				'ring_active': bool(zr(ring_track) & 128),
				'ring_duration': zr(ring_track + g.s['zTrack.DurationTimeout'])})
		capture = False
		durations = [row['ring_duration'] for row in rows if row['ring_active']]
		if case == 'ring-alone':
			baseline = durations
			# Ring.asm holds the first note one tick longer than RingLeft.asm.
			lengths = (5 if right_ring else 4, 5, 27)
			expected = [t for length in lengths for t in range(length,0,-1)]
			assert baseline == expected, ('Ring reference cadence', baseline)
		elif case == 'code-1357':
			assert durations == baseline, ('Held confirmation note', durations, baseline)
			assert g.read('f_debugcheat'), 'The real sound-test cheat did not unlock'
		else:
			assert not durations, ('Unexpected ring', case)
		if last < g.s['MusID__End']:
			assert current_music(g, rom, zram) == last, ('Wrong startup song', case)
			assert not any(row['busy'] for row in rows[:20]), ('Startup crossed a frame', case)
			assert not any(row['starting'] for row in rows[15:]), ('Startup never finished', case)
		with wave.open(str(output / (case + '.wav')), 'wb') as wav:
			wav.setnchannels(2)
			wav.setsampwidth(2)
			wav.setframerate(round(av.timing.sample_rate))
			wav.writeframes(b''.join(chunks))
		report['startup'].append({'case': case, 'ring_active_frames': len(durations), 'frames': rows})
		print('Startup:', case, len(durations), flush=True)
	# Clown exposes the cache-wait phase at an output-frame boundary. Queue
	# a cached 1-up through B while the new song has no initialized tracks.
	g.restore(menu)
	play(g.s['MusID_GHZ']);step(90)
	play(g.s['MusID_ExtraLife']);step(450)
	assert current_music(g, rom, zram)==g.s['MusID_GHZ'] and not zr('zAbsVar.1upPlaying')
	g.write('v_levselsound',7,2);g.buttons={0};step();g.buttons=set()
	for frame in range(12):
		step()
		if zr('zMusicStarting'):
			g.write('v_levselsound',g.s['MusID_ExtraLife'],2)
			g.buttons={0};step();g.buttons=set();step(12)
			assert zr('zAbsVar.1upPlaying'), 'The startup-time jingle was lost'
			for _ in range(900):
				step()
				if not zr('zAbsVar.1upPlaying'):break
			else:raise AssertionError('Startup-time jingle never restored')
			step(8)
			assert current_music(g, rom, zram)==7, 'Wrong song restored after startup-time jingle'
			assert zr('zSongFM1.PlaybackControl')&128, 'Jingle backed up uninitialized music tracks'
			pointer=zr('zSongFM1.DataPointerLow',2)
			base=zr('zMusicReadBase',2)
			size=int.from_bytes(rom[g.s['Music_Index']+6*8+4:g.s['Music_Index']+6*8+6],'big')
			assert base<=pointer<base+size
			report['startup_jingle']='restored the initialized score after an actual cache-wait interruption'
			print('Startup-time 1-up restoration passed.',flush=True)
			break
	else:
		report['startup_jingle']='cache wait did not cross an observable frame boundary on this core'
	(output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')

if args.switches:
	# AF' is the running DPCM accumulator between interrupts. Check each real
	# DAC write against the previous accumulator plus the current delta-table
	# byte; a newly queued sample explicitly resets the accumulator to $80.
	g.restore(menu)
	regs = Z80Registers.in_dll(g.core, 'Z80')
	Write = C.CFUNCTYPE(None, C.c_uint, C.c_uint8)
	writer_slot = C.c_void_p.in_dll(g.core, 'z80_writemem')
	original_address = writer_slot.value
	original_writer = Write(original_address)
	state = {'accumulator': (regs.af2.d >> 8) & 255, 'requested': 'menu',
		'samples': 0, 'restarts': 0, 'dac_enabled': bool(zr('zDACEnabled') & 128)}
	corruptions = []; loads = []
	def trace_write(address, value):
		pc = regs.pc.d
		if address == g.s['zCurDAC'] and not value & 128 and g.s['zUpdateDAC'] <= pc < g.s['zloc_104']:
			state['accumulator'] = 0x80
			state['restarts'] += 1
		if address == g.s['zDACEnabled']:
			state['dac_enabled'] = bool(value & 128)
		if address == g.s.get('zAbsVar.MusicSlot' if streamed else 'zMusicData') and (not streamed or value):
			loads.append({'frame': g.frame, 'song': state['requested']})
		if address == 0x4001 and g.s['zWriteDPCMtoDAC'] <= pc < g.s['zDPCMWaitLoop']:
			expected = (state['accumulator'] + zram[regs.hl.d & 0x1FFF]) & 255
			if value != expected:
				corruptions.append({'frame': g.frame, 'song': state['requested'],
					'expected': expected, 'actual': value, 'audible': state['dac_enabled'], 'pc': pc})
			state['accumulator'] = value
			state['samples'] += 1
		original_writer(address, value)
	writer = Write(trace_write)
	writer_slot.value = C.cast(writer, C.c_void_p).value
	chunks.clear(); capture = True; selections = 0
	try:
		for interval in (2, 5, 12, 24):
			for index, name in enumerate(ini.sections(), 1):
				state['requested'] = name
				if interval == 2:
					g.write('v_levselsound', index, 2)
					g.buttons = {0}
					step()
					g.buttons = set()
					step()
				else:
					play(index)
					step(interval - 5)
				selections += 1
		state['requested'] = 'GHZ settle'
		play(g.s['MusID_GHZ']); step(120)
	finally:
		writer_slot.value = original_address
		capture = False
	with wave.open(str(output / 'rapid-switches.wav'), 'wb') as wav:
		wav.setnchannels(2); wav.setsampwidth(2); wav.setframerate(round(av.timing.sample_rate))
		wav.writeframes(b''.join(chunks))
	report['switches'] = {'selections': selections, 'dpcm_samples': state['samples'],
		'sample_restarts': state['restarts'], 'ram_loads': loads, 'corruptions': corruptions}
	(output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
	assert state['samples'] > 1000 and state['restarts'] > 10, 'Rapid switching did not exercise DPCM playback'
	assert len(loads) > 100, 'Rapid switching did not exercise music decoding'
	assert not corruptions, ('DPCM accumulator changed outside sample playback', corruptions[:3])
	assert zr('zSongFM1.PlaybackControl') & 128, 'Final song did not settle'
	assert current_music(g, rom, zram) == g.s['MusID_GHZ'], 'Wrong song after rapid selections'
	print('Rapid music switching:', selections, 'selections;', state['samples'], 'DPCM writes; accumulator continuity passed.', flush=True)


if args.priority:
	# Both real bumper callers must use PlaySound's priority queue. The
	# PlaySound_Special fast path writes QueueToPlay and bypasses arbitration.
	request=bytes.fromhex('303C')+g.s['SndID_Bumper'].to_bytes(2,'big')
	for opcode in ('4EB9','4EF9'):
		assert request+bytes.fromhex(opcode)+g.s['PlaySound'].to_bytes(4,'big') in rom,'Bumper bypasses SFX priority'
	start,end=g.s['zTracksSFXStart'],g.s['zTracksSFXEnd']
	tracks=[g.s[name] for name in ('zSFX_FM3','zSFX_FM4','zSFX_FM5')]
	def active():return [bool(zram[p]&128) for p in tracks]
	def priority():return zr('zAbsVar.SFXPriorityVal')
	def queue(name):
		address=g.s['zAbsVar.SFXUnknown']
		width=2 if 'SoundID_Mask' in g.s else 1
		zram[address:address+width]=g.s['SndID_'+name].to_bytes(width,'little')
	def blocked(saved,delay):
		g.restore(saved);step(delay);point=g.save();step(3)
		expected=bytes(zram[start:end])
		g.restore(point);queue('Bumper');step(3)
		assert bytes(zram[start:end])==expected,('Bumper interrupted Continue',delay)
		if any(active()):assert priority()==0x7F,('Continue lost priority',delay)
	g.restore(menu);play(g.s['CmdID_Stop']);step(30)
	queue('ContinueJingle');step(2);assert priority()==0x7F and all(active())
	jingle=g.save();tail=None;finished=None
	for tick in range(350):
		if any(active()):
			assert priority()==0x7F,('Priority dropped before the final channel stopped',tick,active())
			if not all(active()) and tail is None:tail=tick
		else:
			assert priority()==0;finished=tick;break
		step()
	assert tail is not None and finished is not None
	for delay in (0,40,100,200,tail,tail+2):blocked(jingle,delay)
	# A short PSG effect may end while the higher-priority FM jingle remains.
	g.restore(jingle);queue('Jump');step(2)
	assert zr('zSFX_PSG1.PlaybackControl')&128,'Higher-priority Jump was rejected'
	for _ in range(100):
		step()
		if not zr('zSFX_PSG1.PlaybackControl')&128:break
	else:raise AssertionError('Jump never stopped')
	assert priority()==0x7F and any(active())
	blocked(g.save(),0)
	# Equal priority can still retrigger the jingle.
	g.restore(jingle);step(40);queue('ContinueJingle');step(2)
	assert all(active()) and priority()==0x7F
	assert zr('zSFX_FM3.Volume')==6,'Equal-priority jingle did not restart'
	# Once all jingle channels stop, ordinary bumpers must work again.
	g.restore(jingle);step(finished+2);queue('Bumper');step(2)
	assert all(active()) and priority()==0x70,'Bumper stayed blocked after Continue'
	step(40);assert not any(active()) and priority()==0,'SFX priority did not clear'
	report['priority']={'protected_delays':[0,40,100,200,tail,tail+2],'tail_start':tail,'finished':finished,
		'psg_stop_preserved_priority':True,'equal_priority_retrigger':True,'bumper_after_jingle':True}
	(output/'report.json').write_text(json.dumps(report,indent=2)+'\n')
	print('Continue/bumper priority: early/middle/tail, PSG stop, retrigger and release passed.',flush=True)


if args.effects:
	effects = configparser.ConfigParser(interpolation=None)
	effects.read(project / 'sound/SFX/SFX.ini')
	report['effects'] = []
	for name in effects.sections():
		g.restore(menu)
		play(g.s['CmdID_Stop'])
		step(30)
		chunks.clear()
		capture = True
		play(g.s['SndID_' + name])
		step(180)
		capture = False
		pcm = b''.join(chunks)
		values = np.frombuffer(pcm, dtype='<i2').astype(np.float64)
		assert np.count_nonzero(values) > 100, ('Silent sound effect', name)
		report['effects'].append({'name': name, 'pcm_sha256': hashlib.sha256(pcm).hexdigest(), 'rms': float(np.sqrt(np.mean(values * values))), 'frames': 185})
		print('SFX:', name, flush=True)
	(output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')

if args.jingles:
	report['restoration'] = []
	# Include both small and large scores in the 1-up restoration cases.
	for name, jingle in (('GHZ', 'ExtraLife'), ('LBZ2_S3', 'ExtraLife'),
			('S3Menu', 'ExtraLife'), ('S3Menu', 'DoubleLife')):
		g.restore(menu)
		play(g.s['MusID_' + name])
		step(120)
		music_context = 'zAbsVar.MusicSlot' if streamed else 'zAbsVar.MusicBankNumber'
		bank = zr(music_context)
		voice = zr('zSongFM1.VoicePtrLow', 2)
		is_compressed = ini[name].getboolean('IsCompressed', fallback=bool(ini[name].get('OutputFile')))
		raw_size = ini[name].getint('UncompressedSize', fallback=0)
		if streamed:
			stage = g.s['Music_StageData'] + (bank - 1) * g.s['Music_StageCapacity']
			before = bytes(g.ram[stage & 0xFFFF:(stage & 0xFFFF) + raw_size])
		else:
			before = bytes(zram[g.s['zMusicData']:g.s['zMusicData'] + raw_size]) if is_compressed else None
		play(g.s['MusID_' + jingle])
		assert zr('zAbsVar.1upPlaying'), ('1-up did not start', name)
		for elapsed in range(900):
			step()
			if not zr('zAbsVar.1upPlaying'):
				break
		else:
			raise AssertionError(('1-up did not restore music', name))
		step(200)
		assert zr(music_context) == bank, ('Wrong restored music context', name)
		assert zr('zSongFM1.VoicePtrLow', 2) == voice, ('Wrong restored instruments', name)
		assert zr('zSongFM1.PlaybackControl') & 0x80, ('Restored FM track is stopped', name)
		if streamed:
			assert before == bytes(g.ram[stage & 0xFFFF:(stage & 0xFFFF) + raw_size]), ('Saved song was overwritten', name)
		elif is_compressed:
			assert before == bytes(zram[g.s['zMusicData']:g.s['zMusicData'] + raw_size]), ('Compressed music buffer was not restored', name)
		chunks.clear()
		capture = True
		step(180)
		capture = False
		values = np.frombuffer(b''.join(chunks), dtype='<i2')
		assert np.count_nonzero(values) > 1000, ('Restored music is silent', name)
		report['restoration'].append({'name': name, 'jingle': jingle, 'compressed': is_compressed, 'restored_after_frames': elapsed + 1, 'bank': bank})
		print('1-up restoration:', jingle, 'to', name, flush=True)
	(output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')

g.close()
print('Playback checks passed:', len(report['songs']), 'music,', len(report.get('effects', [])), 'effects,', len(report.get('restoration', [])), 'restoration cases.', flush=True)
