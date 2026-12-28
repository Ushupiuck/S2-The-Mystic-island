#!/usr/bin/env python3
"""Exercise word sound IDs, global commands, ONCHI and universal FM voices.

The expanded playlist and probe scores live in a disposable project copy.
The source ROM/catalog are unchanged. Requires Genesis Plus GX for the native
Z80 checks; the live cases execute the real MD/Z80/YM/PSG paths.
"""
from pathlib import Path
import argparse
import configparser
import ctypes as C
import json
import os
import shutil
import subprocess

from asm_listing import symbols
from check_music_sequences import current_music
from convert_s1_ss_background import kosinski_plus_decode
from genesis_test_core import Genesis, Z80Registers

ROOT = Path(__file__).resolve().parents[1]


class NativeZ80:
	"""Run the production driver on the core's Z80 with fixture-backed memory."""
	def __init__(self, core, program):
		self.core = C.CDLL(str(core))
		self.core.z80_init.argtypes = [C.c_void_p, C.c_void_p]
		self.core.z80_run.argtypes = [C.c_uint]
		self.core.z80_init(None, None)
		self.core.z80_reset()
		self.regs = Z80Registers.in_dll(self.core, 'Z80')
		self.ram = (C.c_uint8 * 65536)()
		for name in ('z80_readmap', 'z80_writemap'):
			mapping = (C.c_void_p * 64).in_dll(self.core, name)
			for i in range(64):
				mapping[i] = C.addressof(self.ram) + i * 1024
		read = C.CFUNCTYPE(C.c_uint8, C.c_uint)
		write = C.CFUNCTYPE(None, C.c_uint, C.c_uint8)
		self.reader = read(lambda addr: self.ram[addr & 65535])
		self.writer = write(lambda addr, value: self.ram.__setitem__(addr & 65535, value))
		C.c_void_p.in_dll(self.core, 'z80_readmem').value = C.cast(self.reader, C.c_void_p).value
		C.c_void_p.in_dll(self.core, 'z80_writemem').value = C.cast(self.writer, C.c_void_p).value
		self.ram[:len(program)] = program


def native(core, rom, listing):
	s = symbols(listing)
	image = rom.read_bytes()
	program, _ = kosinski_plus_decode(image[s['Snd_Driver']:s['Snd_Driver_End']])
	m = NativeZ80(core, bytes(program))
	bank = s['SoundIndex'] & ~0x7FFF
	m.ram[0x8000:0x10000] = image[bank:bank+0x8000]
	m.ram[0x3000] = 0x76

	def call(label, a=0, hl=0x3100, de=0, iy=0, bc=0, ix=None):
		C.memset(C.addressof(m.regs), 0, C.sizeof(m.regs))
		m.regs.pc.d = s[label]
		m.regs.sp.d = 0x3F00
		m.ram[0x3F00:0x3F02] = bytes((0, 0x30))
		m.regs.af.d = a << 8
		m.regs.hl.d = hl
		m.regs.de.d = de
		m.regs.bc.d = bc
		m.regs.iy.d = iy
		m.regs.ix.d = s[ix or 'zSongFM1']
		while not m.regs.halt and m.regs.cycles < 100000:
			m.core.z80_run(m.regs.cycles+32)
		assert m.regs.halt and m.regs.pc.d == 0x3000, (label, hex(m.regs.pc.d))

	track = s['zSongFM1']
	volume = track+s['zTrack.Volume']
	control = track+s['zTrack.PlaybackControl']
	absolute_flag = 1<<s['zPlayback_AbsoluteFMVolume']
	for psg in (False, True):
		m.ram[track+s['zTrack.VoiceControl']] = 0x80 if psg else 0
		for value in range(256):
			m.ram[control] = 4
			m.ram[0x3100] = value
			call('zCoordFlag', 0xFB)
			expected = (~(value >> 3)) & 15 if psg else (~value) & 127
			assert m.ram[volume] == expected, (psg, value, m.ram[volume], expected)
			assert m.regs.hl.d == 0x3101
			assert bool(m.ram[control]&absolute_flag) == (not psg)
	# Existing scores use the YM's 7-bit wrap, including unmarked $7F
	# carriers. The absolute command instead saturates each carrier.
	for absolute in (False, True):
		m.ram[control] = absolute_flag if absolute else 0
		for level in (0, 7, 16, 127):
			m.ram[0x3100:0x3104] = bytes((level,))*4
			for attenuation in range(128):
				call('zSetFMTLs', 0x40, de=(attenuation << 8) | 15, iy=0x3200)
				expected = min(127, level+attenuation) if absolute else (level+attenuation)&127
				assert m.ram[0x3201]&127 == expected
				call('zSetFMTLs', 0x40, de=attenuation << 8, iy=0x3200)
				assert m.ram[0x3201]&127 == level
	# The transposed PSG3 note in Egg Utopia uses noise clock $303.
	m.ram[track+s['zTrack.Transpose']] = 0x23
	for note,period in ((0xD1,0x303),(0xD0,0)):
		call('zPSGSetFreq',note)
		at=track+s['zTrack.FreqLow']
		assert int.from_bytes(bytes(m.ram[at:at+2]),'little')==period

	# Shared parser: resident scores, implicit duration, duration-only,
	# rests and no-attack coordination flag handling.
	# Fixed restart addresses, now with every spare byte occupied by state.
	for name, address in (
			('zWriteFMIorII',0x08),('zWriteFMI',0x10),('zWriteFMII',0x18),
			('zMusicTickBusy',0x1F),('zReadScoreByte',0x20),
			('zBankSwitchToSFX',0x28),('zDistortionIndex',0x2E),
			('zPSGDistortionIndex',0x2F),('zBankSwitch',0x30),
			('zMusicLookahead',0x37),('zVInt',0x38)):
		assert s[name] == address, (name,s[name])
	# The self-modifying low byte may not carry into the page above.
	assert s['RomCoordflagLookup'] >> 8 == (s['RomCoordflagLookup_End']-1) >> 8
	assert s['zDACDecodeTbl'] == 0x100
	assert bytes(m.ram[0x100:0x110]) == bytes((0,1,2,4,8,16,32,64,128,255,254,252,248,240,224,192))
	for name in ('zGetROMVoice','zVolTLMaskTbl','zMusicPageRequest','zMusicCacheValid','zMusicSongRequest','zMusicSlotBusy','zMusicStarting'):
		assert 0x38 < s[name] < 0x100, (name,s[name])
	assert s['zSFXTrackOffs'] == s['zMusicTrackOffs'] + 16
	assert (s['zMusicTrackOffs'] & 255) + 32 <= 256
	# Fade pass: simulate all melodic tracks with hardware writes overridden.
	fade_start, fade_end = s['zSongFM1'], s['zTracksEnd']
	fade_saved = bytes(m.ram[fade_start:fade_end])
	try:
		for delta in (1,255):
			for level in (0,1,15,16,17,126,127,128,255):
				for at in range(fade_start,fade_end,s['zTrack.len']):
					psg = at >= s['zSongPSG1']
					m.ram[at+s['zTrack.VoiceControl']] = 0x80 if psg else 0
					m.ram[at+s['zTrack.PlaybackControl']] = 0x84
					m.ram[at+s['zTrack.Volume']] = level
				call('zFadeTracks',bc=delta)
				for at in range(fade_start,fade_end,s['zTrack.len']):
					psg = at >= s['zSongPSG1']
					value = (level+delta)&255
					assert m.ram[at+s['zTrack.Volume']] == value
					assert bool(m.ram[at+s['zTrack.PlaybackControl']]&128) == (delta==255 or value <= (16 if psg else 127))
	finally:
		m.ram[fade_start:fade_end] = fade_saved
	# The music/SFX lookup is shared by BGM initialization and SFX dispatch.
	# All supported physical channels, including the PSG noise alias.
	for voice, offset in ((2,0),(6,2),(4,4),(5,6),(0x80,8),(0xA0,10),(0xC0,12),(0xE0,14)):
		call('zChannelTableOffset',a=voice,bc=0x1234,de=0x4567)
		assert (m.regs.af.d >> 8)&255 == offset
		assert m.regs.bc.d == 0x1234 and m.regs.de.d == 0x4567
		ptr = int.from_bytes(bytes(m.ram[s['zMusicTrackOffs']+offset:s['zMusicTrackOffs']+offset+2]),'little')
		old = m.ram[ptr]
		call('zMarkMusicOverride',a=offset,bc=0x1234,de=0x4567)
		assert m.regs.hl.d == ptr and m.ram[ptr] == old|4
		assert (m.regs.af.d >> 8)&255 == (s['zMusicTrackOffs']+offset)&255
		assert m.regs.bc.d == 0x1234 and m.regs.de.d == 0x4567
		m.ram[ptr] = old
		call('zGetSFXPair',a=offset,bc=0x1234,de=0x4567)
		assert m.regs.ix.d == int.from_bytes(bytes(m.ram[s['zSFXTrackOffs']+offset:s['zSFXTrackOffs']+offset+2]),'little')
		assert m.regs.hl.d == int.from_bytes(bytes(m.ram[s['zSpecialTrackOffs']+offset:s['zSpecialTrackOffs']+offset+2]),'little')
		assert (m.regs.af.d >> 8)&255 == offset
		assert m.regs.bc.d == 0x1234 and m.regs.de.d == 0x4567
	# FM note preparation must emit frequency before key-on. The previous
	# helper insertion broke this fall-through into zFMUpdateFreq.
	m.ram[track+s['zTrack.PlaybackControl']] = 0
	m.ram[track+s['zTrack.VoiceControl']] = 0
	m.ram[track+s['zTrack.Detune']] = 0
	m.ram[track+s['zTrack.FreqLow']:track+s['zTrack.FreqLow']+2] = bytes((0x34,2))
	call('zFMPrepareNote',iy=0x3200)
	assert m.ram[0x3200] == 0xA0 and m.ram[0x3201] == 0x34
	assert s['zTrack.len'] == 45
	assert s['zTrack.VolTLMask'] == s['zTrack.PSGNoise']
	assert s['zTrack.GoSubStack']-s['zTrack.LoopCounters'] == 10
	assert s['zMusicData'] == 0x1500
	assert s['Music_CacheSlots'] == 26 and s['Music_PageSize'] == 64
	assert s['zMusicPageMapBase'] == 0x1B80
	assert s['zFMDoNext'] == s['zPSGDoNext']
	old_track = bytes(m.ram[track:track+s['zTrack.len']])
	parser_cases = 0
	for psg in (False, True):
		for divider in (1, 2, 3):
			for score, consumed, duration, rest, tied in (
					(bytes((0xA5, 7)), 2, 7*divider, False, False),
					(bytes((0xA5, 0xA6)), 1, 9, False, False),
					(bytes((5,)), 1, 5*divider, False, False),
					(bytes((0x80, 6)), 2, 6*divider, True, False),
					(bytes((0xE7, 0xA5, 4)), 3, 4*divider, False, True)):
				m.ram[track:track+s['zTrack.len']] = bytes(s['zTrack.len'])
				def set_track(name, value):
					m.ram[track+s['zTrack.'+name]] = value
				set_track('PlaybackControl', 0x84)
				set_track('VoiceControl', 0x80 if psg else 0)
				set_track('TempoDivider', divider)
				set_track('SavedDuration', 9)
				set_track('DataPointerHigh', 0x31)
				set_track('FreqLow', 0x34)
				set_track('FreqHigh', 0x02)
				set_track('NoteFillMaster', 3)
				set_track('NoteFillTimeout', 8)
				set_track('VolFlutter', 6)
				m.ram[0x3100:0x3104] = score.ljust(4, b'\x00')
				call('zPSGDoNext' if psg else 'zFMDoNext')
				def get_track(name):
					return m.ram[track+s['zTrack.'+name]]
				assert get_track('DataPointerLow') == consumed
				assert get_track('DataPointerHigh') == 0x31
				assert get_track('DurationTimeout') == duration
				assert get_track('SavedDuration') == duration
				assert bool(get_track('PlaybackControl') & 2) == rest
				assert bool(get_track('PlaybackControl') & 0x10) == tied
				assert get_track('NoteFillTimeout') == (8 if tied else 3)
				assert get_track('VolFlutter') == (6 if tied else 0)
				freq = get_track('FreqLow') | get_track('FreqHigh') << 8
				if rest:
					assert freq == (0xFFFF if psg else 0)
				elif score[0] == 5:
					assert freq == 0x234
				else:
					if psg:
						at = s['zPSGFrequencies']+(0xA5-0x81+12)*2
						expected = int.from_bytes(bytes(m.ram[at:at+2]), 'little')
					else:
						note = 0xA5-0x80
						at = s['zFrequencies']+(note%12)*2
						expected = int.from_bytes(bytes(m.ram[at:at+2]), 'little') | (note//12)<<11
					assert freq == expected, (psg, score, freq, expected)
				parser_cases += 1
	m.ram[track:track+s['zTrack.len']] = old_track

	# Exercise the actual shared envelope reader. Old curves keep their IDs,
	# values and hold behaviour; new curves exercise reset, jump and rest.
	cursor = track+s['zTrack.VolFlutter']
	table = 0x8000+(s['PSG_EnvelopeIndex'] & 0x7FFF)
	envelope_cases = 0
	def envelope_step(tone, pointer_table=table):
		call('zReadVolumeEnvelope', tone, hl=pointer_table, bc=0x5A00)
		assert m.regs.bc.d >> 8 & 255 == 0x5A
		return (m.regs.af.d >> 8 & 255, bool(m.regs.af.d & 1))
	for tone in range(1,18):
		at = table+2*(tone-1)
		start = int.from_bytes(bytes(m.ram[at:at+2]), 'little')
		end = start
		while m.ram[end] != 0x80:
			end += 1
			assert end-start < 256
		values = list(m.ram[start:end])
		assert values
		m.ram[cursor] = 0
		for expected in values+[values[-1]]*4:
			assert envelope_step(tone) == (expected, False)
			envelope_cases += 1
		assert m.ram[cursor] == len(values)
	for tone, values in ((18,[1,12,3,15,2,7,3,15]*3),
			(19,[0,1]+[2,3,2,1]*5),
			(20,[0,2,4,6,8,16])):
		m.ram[cursor] = 0
		for expected in values:
			assert envelope_step(tone) == (expected, False)
			envelope_cases += 1
		if tone == 20:
			assert envelope_step(tone)[1]
			assert envelope_step(tone)[1]
	# Malformed command-only loops terminate within the tick.
	m.ram[0x3100:0x3102] = bytes((0x20,0x31))
	for data in (bytes((0x81,)),bytes((0x82,0)),bytes((0x80,))):
		m.ram[0x3120:0x3120+len(data)] = data
		m.ram[cursor] = 0
		assert envelope_step(1,0x3100)[1]
	# A rest also marks a PSG track at rest, without overriding a live SFX.
	m.ram[track+s['zTrack.VoiceControl']] = 0x80
	m.ram[track+s['zTrack.VoiceIndex']] = 20
	m.ram[control] = 0x84
	m.ram[cursor] = 6
	call('zPSGDoVolFX')
	assert m.ram[control] == 0x86
	m.ram[track:track+s['zTrack.len']] = old_track

	# Run the actual PCM loop with synthetic source bytes. Stop at its exit
	# before restarting the driver. Check timing and both request bytes.
	leave = s['zPCMLoopExit']
	original = m.ram[leave]
	m.ram[leave] = 0xC9
	pcm = bytes((1,33,65,97,129,161,193,225))
	m.ram[0x9000:0x9000+len(pcm)] = pcm
	writes = []
	Write = C.CFUNCTYPE(None,C.c_uint,C.c_uint8)
	slot = C.c_void_p.in_dll(m.core,'z80_writemem')
	original_writer = slot.value
	def trace_write(addr,value):
		if addr==0x4001:writes.append((m.regs.cycles,value))
		m.writer(addr,value)
	trace = Write(trace_write)
	slot.value = C.cast(trace,C.c_void_p).value
	try:
		queue = s['zAbsVar.QueueToPlay']
		delay = image[s['SegaSndTbl']]
		for pending in (0,1,0x100):
			writes.clear()
			m.ram[queue:queue+2] = pending.to_bytes(2,'little')
			call('zPCMLoop',hl=0x9000,de=len(pcm),bc=delay)
			assert bytes(v for _,v in writes)==(pcm[:1] if pending else pcm)
			if not pending:
				assert {b[0]-a[0] for a,b in zip(writes,writes[1:])}=={220*15},writes
	finally:
		slot.value = original_writer
		m.ram[leave] = original
		m.ram[queue:queue+2] = bytes(2)
	# Execute the real pause IRQ dispatch, stubbing only the two continuation
	# points. Each stub unwinds the four register pairs saved by zVInt.
	continuations = {}
	for label, marker in (('zUpdateEverything',1),('zUpdateDAC',2)):
		at = s[label]
		stub = bytes((0x3E,marker,0x32,0x00,0x31,0xE1,0xD1,0xC1,0xF1,0xC9))
		continuations[at] = bytes(m.ram[at:at+len(stub)])
		m.ram[at:at+len(stub)] = stub
	request, applied = s['zPauseRequest'], s['zAbsVar.StopMusic']
	track_start, track_end = s['zTracksStart'], s['zTracksSFXEnd']
	old_tracks = bytes(m.ram[track_start:track_end])
	m.ram[track_start:track_end] = bytes(track_end-track_start)

	def field(label, name, value):
		m.ram[s[label]+s['zTrack.'+name]] = value

	field('zSongFM1','PlaybackControl',0x90)
	field('zSongFM1','FreqLow',0x34)
	field('zSongFM1','AMSFMSPan',0x80)
	field('zSongFM3','PlaybackControl',0x84)
	field('zSongFM3','VoiceControl',2)
	field('zSFX_FM3','PlaybackControl',0x80)
	field('zSFX_FM3','VoiceControl',2)
	field('zSFX_FM3','FreqLow',0x56)
	field('zSFX_FM3','AMSFMSPan',0x40)
	field('zSongFM6','PlaybackControl',0x80)
	field('zSongFM6','VoiceControl',6)
	field('zSongFM6','FreqLow',0x45)
	field('zSongPSG1','PlaybackControl',0x80)
	field('zSongPSG1','VoiceControl',0x80)
	field('zSongPSG1','Volume',3)
	m.ram[s['zDACEnabled']] = 0x80
	m.ram[s['zDACPan']] = 0x40
	m.ram[s['zHighPriorityDACPlaying']] = 0xFF
	m.ram[s['zDACSFXPlaying']] = 0x80
	m.ram[s['zAbsVar.FadeOutCounter']] = 9
	m.ram[s['zPALUpdTick']] = 3
	tracks = bytes(m.ram[track_start:track_end])
	writes = []
	write_times = []

	def trace_pause(addr,value):
		if addr in (0x4000,0x4001,0x4002,0x4003,0x7F11):
			writes.append((addr,value))
			write_times.append(m.regs.cycles)
		m.writer(addr,value)

	trace = Write(trace_pause)
	slot.value = C.cast(trace,C.c_void_p).value
	try:
		for jingle in (0,1):
			m.ram[s['zAbsVar.1upPlaying']] = jingle
			for desired, marker, transition in ((1,2,True),(1,2,False),(0,1,True),(0,1,False)):
				writes.clear()
				m.ram[request] = desired
				call('zVInt',iy=0x4000)
				assert m.ram[applied] == desired and m.ram[0x3100] == marker
				assert bytes(m.ram[track_start:track_end]) == tracks
				assert m.ram[s['zAbsVar.FadeOutCounter']] == 9 and m.ram[s['zPALUpdTick']] == 3
				assert m.ram[s['zHighPriorityDACPlaying']] == 0xFF and m.ram[s['zDACSFXPlaying']] == 0x80
				for jump, loop, play in (('zDPCMWaitLoopJumpInstruction','zDPCMWaitLoop','zWriteDPCMtoDAC'),
						('zPCMWaitLoopJumpInstruction','zPCMWaitLoop','zWritePCMtoDAC')):
					at = s[jump]
					assert m.ram[at] == 0xC2
					assert int.from_bytes(bytes(m.ram[at+1:at+3]),'little') == s[loop if desired else play]
					if desired:
						# The actual paused wait loop must neither consume a
						# sample byte nor release priority/ownership.
						C.memset(C.addressof(m.regs),0,C.sizeof(m.regs))
						m.regs.pc.d = s[loop]
						m.regs.hl.d = 0x9000
						m.regs.de.d = 8
						m.core.z80_run(4096)
						assert m.regs.hl.d == 0x9000 and m.regs.de.d == 8
						assert m.ram[s['zHighPriorityDACPlaying']] == 0xFF
						assert m.ram[s['zDACSFXPlaying']] == 0x80
				if not transition:
					assert not writes, writes
				elif desired:
					assert len(writes) == 28, writes
				else:
					assert (0x4003,0x40) in writes and (0x7F11,0x93) in writes
					assert (0x4001,0xF0) in writes
					assert ((0x4001,0xF2) in writes) == (not jingle)
					assert (0x4001,0xF6) not in writes
	finally:
		slot.value = original_writer
		for at, data in continuations.items():
			m.ram[at:at+len(data)] = data
		m.ram[track_start:track_end] = old_tracks
		for label in ('zDACEnabled','zHighPriorityDACPlaying','zDACSFXPlaying','zAbsVar.FadeOutCounter',
				'zAbsVar.1upPlaying','zPALUpdTick','zMusicTickBusy'):
			m.ram[s[label]] = 0

	# Exercise the actual bus writes. The effects area aliases the saved
	# song during 1-up, so its high bits must not suppress jingle drums.
	baseline = bytes(m.ram)
	slot.value = C.cast(trace,C.c_void_p).value
	try:
		m.ram[track_start:track_end] = bytes(track_end-track_start)
		# Feed real one-channel headers through the SFX loader.
		def load_effect(voice, special=False):
			entry = 0x8000+(s['SoundIndex']&0x7FFF)
			m.ram[entry:entry+2] = bytes((0,0x34))
			m.ram[0x3400:0x3409] = bytes((0,0,1,0x81 if special else 1,voice,9,0x34,0,3))
			call('zPlaySound',bc=s['SndID__First'],iy=0x4000)
		field('zSongDAC','VoiceControl',6)
		load_effect(6)
		assert m.ram[s['zSFX_FM6']] == 0x80 and m.ram[s['zSongFM6']] == 4
		load_effect(0xC0)
		writes.clear()
		load_effect(0xE0,special=True)
		assert not writes and m.ram[s['zSpecial_PSG3']] == 0x84
		assert m.ram[s['zSFX_PSG3']] == 0x80 and m.ram[s['zSongPSG3']] == 4
		m.ram[s['zAbsVar.DACUpdating']] = 1
		m.ram[s['zDACPan']] = 0x80
		m.ram[s['zCurDAC']] = 0
		writes.clear()
		call('zStoreTrackPan',0x40,ix='zSongDAC',iy=0x4000)
		call('zPlayDAC',bc=0x8140,iy=0x4000)
		assert not writes and not m.ram[s['zCurDAC']] and m.ram[s['zDACPan']] == 0x80
		assert m.ram[s['zSongDAC']+s['zTrack.AMSFMSPan']] == 0x40
		m.ram[s['zAbsVar.1upPlaying']] = 1
		call('zStoreTrackPan',0x40,ix='zSongDAC',iy=0x4000)
		assert writes == [(0x4002,0xB6),(0x4003,0x40)], writes
		m.ram[s['zAbsVar.1upPlaying']] = m.ram[s['zAbsVar.DACUpdating']] = 0
		writes.clear()
		call('zPlayDAC',bc=0x8180,de=0x8000,iy=0x4000)
		assert writes[:2] == [(0x4002,0xB6),(0x4003,0x80)] and m.ram[s['zCurDAC']] == 0x81

		# Normal PSG3 overrides special noise, which overrides music.
		for label, voice, period, level in (('zSFX_PSG3',0xC0,1,1),
				('zSpecial_PSG3',0xE0,0x56,3),('zSongPSG3',0xC0,0x34,6)):
			field(label,'PlaybackControl',0x84)
			field(label,'VoiceControl',voice)
			field(label,'FreqLow',period)
			field(label,'DurationTimeout',9)
			field(label,'Volume',level)
		field('zSpecial_PSG3','PSGNoise',0xE7)
		writes.clear()
		call('zRestoreEffectOwner',ix='zSpecial_PSG3')
		assert not writes
		field('zSFX_PSG3','PlaybackControl',0)
		call('zRestoreEffectOwner',ix='zSFX_PSG3')
		assert writes == [(0x7F11,v) for v in (0xE7,0xC6,5,0xF3)], writes
		assert m.ram[s['zSpecial_PSG3']] == 0x80 and m.ram[s['zSongPSG3']] == 0x84
		field('zSpecial_PSG3','PlaybackControl',0)
		writes.clear()
		call('zRestoreEffectOwner',ix='zSpecial_PSG3')
		assert writes == [(0x7F11,v) for v in (0xC4,3,0xD6)], writes
		assert m.ram[s['zSongPSG3']] == 0x80 and m.ram[s['zSongPSG3']+s['zTrack.DurationTimeout']] == 9

		# A normal effect interrupts a bent, sustained note. The hidden
		# owner keeps modulating, then resumes between modulation steps.
		# Compare its pitch with the last write on an uninterrupted run.
		def handoff(channel, owner, normal, delta, noise=False):
			for label in (owner, normal):
				at = s[label]
				m.ram[at:at+s['zTrack.len']] = bytes(s['zTrack.len'])
			if owner.startswith('zSpecial'):
				load_effect(channel,special=True)
			else:
				field(owner,'PlaybackControl',0x80)
				field(owner,'VoiceControl',channel)
			field(owner,'PlaybackControl',0x88)
			field(owner,'DurationTimeout',12)
			field(owner,'FreqHigh',2)
			field(owner,'FreqLow',3)
			field(owner,'Detune',0xFC)
			field(owner,'ModulationCfgSpeed',4)
			field(owner,'ModulationSpeed',1)
			field(owner,'ModulationSteps',6)
			field(owner,'ModulationDelta',delta & 255)
			if noise:
				field(owner,'PSGNoise',0xE7)
			at = s[owner]
			initial = bytes(m.ram[at:at+s['zTrack.len']])
			def advance():
				writes.clear()
				call('zUpdateTrack',ix=owner,iy=0x4000)
				call('zUpdateTrack',ix=owner,iy=0x4000)
				return writes.copy()
			reference = advance()
			assert len(reference) == (2 if channel & 128 else 4), reference
			m.ram[at:at+s['zTrack.len']] = initial
			load_effect(0xC0 if noise else channel)
			assert not advance(), 'Muted track wrote to hardware'
			assert m.ram[at] == 0x8C and m.ram[at+s['zTrack.ModulationSpeed']] == 3
			call('zStopEffectTrack',ix=normal,iy=0x4000)
			if channel & 128:
				assert writes[-3:-1] == reference, (owner,reference,writes)
			else:
				assert writes[-6:-2] == reference, (owner,reference,writes[-6:])
				assert writes[-2:] == [(0x4000,0x28),(0x4001,0xF0|channel)]
			assert m.ram[at] == 0x88 and m.ram[at+s['zTrack.DurationTimeout']] == 10
			assert m.ram[at+s['zTrack.ModulationSpeed']] == 3
			m.ram[at] = 0

		handoff(4,'zSpecial_FM4','zSFX_FM4',9)
		handoff(5,'zSpecial_FM5','zSFX_FM5',-17)
		handoff(0xE0,'zSpecial_PSG3','zSFX_PSG3',-7,noise=True)
		handoff(0x80,'zSongPSG1','zSFX_PSG1',11)

		# One upload for a run of signed volume deltas and EF. Verify
		# every operator, TL, profile and pan byte on both YM ports.
		m.ram[0x3300:0x3319] = bytes([7]+list(range(1,25)))
		m.ram[s['zDACSFXPlaying']] = m.ram[s['zDACEnabled']] = 0
		minimum_gap = None
		for voice in (0,1,2,4,5,6):
			m.ram[track:track+s['zTrack.len']] = bytes(s['zTrack.len'])
			field('zSongFM1','VoiceControl',voice)
			field('zSongFM1','VoicePtrHigh',0x33)
			field('zSongFM1','AMSFMSPan',0xC0)
			port = 0x4002 if voice & 4 else 0x4000
			def event(code):
				writes.clear()
				write_times.clear()
				m.ram[0x3100:0x3100+len(code)] = bytes(code)
				field('zSongFM1','DataPointerLow',0)
				field('zSongFM1','DataPointerHigh',0x31)
				field('zSongFM1','TempoDivider',1)
				call('zFMDoNext',iy=0x4000)
				assert m.ram[track+s['zTrack.DataPointerLow']] == len(code)
				assert writes[-2:] == [(0x4000,0x28),(0x4001,voice)]
				return writes[:-2]
			regs = [0xB0]+list(range(0x30,0x40,4))+list(range(0x50,0xA0,4))+list(range(0x40,0x50,4))+[0xB4]
			values = [7]+list(range(1,21))+[0]*4+[0x80+v+3 for v in range(21,25)]+[0xC0]
			expected = []
			for reg, value in zip(regs,values):
				expected.extend(((port,reg+(voice&3)),(port+1,value)))
			assert event([0xE6,1,0xEF,0,0xE6,2,0xA5,7]) == expected, writes
			# A correct byte stream can still leave the previous instrument
			# audible. Each operator must see its data before the next
			# address replaces it, for every phase of the 12-slot scan.
			for i in range(0,len(expected),2):
				if 0x30 <= writes[i][1] < 0xA0:
					gap = write_times[i+2]-write_times[i+1]
					assert gap >= 12*42, ('YM operator write cut short',voice,hex(writes[i][1]),gap)
					minimum_gap = gap if minimum_gap is None else min(minimum_gap,gap)
			assert not event([0xEF,0,0xA5,7])
			assert event([0xED,0x30,0x64,0xEF,0,0xA5,7]) == [(port,0x30+(voice&3)),(port+1,0x64)]+expected
	finally:
		slot.value = original_writer
		m.ram[:] = baseline

	# Both branch selectors use F6's high-byte-relative displacement.
	# The operands below straddle two non-adjacent physical pages.
	baseline = bytes(m.ram)
	try:
		m.ram[track:track+s['zTrack.len']] = bytes(s['zTrack.len'])
		m.ram[0x3100] = 0xA5
		call('zCoordFlag',0xE2)
		assert m.ram[s['zAbsVar.Communication']] == 0xA5
		base = s['Music_ScoreBase']
		mapping = s['zMusicPageMap']
		m.ram[mapping:mapping+2] = bytes((0x15,0x16))
		for voice, dac in ((0,0),(0x80,0),(6,1)):
			field('zSongFM1','VoiceControl',voice)
			m.ram[s['zAbsVar.DACUpdating']] = dac
			for selector in (6,7):
				for value in (0xA5,0x5A):
					for offset in (37,-17):
						m.ram[0x153D:0x1540] = bytes((selector,value,offset&255))
						m.ram[0x1600] = (offset>>8)&255
						call('zCoordFlag',0xED,hl=base+61)
						taken = (value == 0xA5) == (selector == 6)
						assert m.regs.hl.d == base+64+(offset if taken else 1)
	finally:
		m.ram[:] = baseline

	# Count real PAL update dispatches, independently of music parsing.
	at = s['zUpdateMusic']
	stub = bytes((0x21,0x00,0x31,0x34,0xC9))  # INC (3100h); RET
	old = bytes(m.ram[at:at+len(stub)])
	m.ram[at:at+len(stub)] = stub
	try:
		m.ram[s['zPALUpdTick']] = 5
		m.ram[s['zPalModeByte']] = 1
		m.ram[s['zAbsVar.IsPalFlag']] = 1
		m.ram[0x3100] = 0
		for _ in range(50):
			call('zUpdateMusicTick')
		assert m.ram[0x3100] == 60
	finally:
		m.ram[at:at+len(stub)] = old
		m.ram[s['zPALUpdTick']] = 0
		m.ram[s['zPalModeByte']] = 0
		m.ram[s['zAbsVar.IsPalFlag']] = 0

	# ED consumes both arguments, writes only the intended channel/port,
	# and saves full panning even when the channel is overridden.
	entry = s['coordflagLookup'] + 2*(0xED-0xE0)
	assert int.from_bytes(bytes(m.ram[entry:entry+2]), 'little') == s['cfFMHardware']
	old_track = bytes(m.ram[track:track+s['zTrack.len']])
	lfo, pan = s['zAbsVar.LFOSetting'], track+s['zTrack.AMSFMSPan']
	old_lfo = m.ram[lfo]
	m.ram[s['zDoSFXFlag']] = 0
	m.ram[s['zAbsVar.DACUpdating']] = 0
	m.ram[s['zDACSFXPlaying']] = 0
	def hardware(reg, value, voice, playback=0x80, effect=False):
		m.ram[track+s['zTrack.VoiceControl']] = voice
		m.ram[control] = playback
		m.ram[s['zDoSFXFlag']] = 0x80 if effect else 0
		m.ram[0x3100:0x3102] = bytes((reg,value))
		m.ram[0x3200:0x3204] = bytes((0xCC,))*4
		call('zCoordFlag',0xED,iy=0x3200)
		assert m.regs.hl.d == 0x3102
		return bytes(m.ram[0x3200:0x3204])
	fm_command_cases = 0
	for voice in (0,1,2,4,5,6):
		port = 2 if voice & 4 else 0
		for reg in range(0x30,0x90,4):
			expected = bytearray((0xCC,)*4)
			expected[port:port+2] = bytes((reg+(voice&3),0x37))
			assert hardware(reg,0x37,voice) == expected
			assert hardware(reg,0x37,voice,0x84) == bytes((0xCC,))*4
			fm_command_cases += 2
	for reg in (0x09,0x21,0x27,0x28,0x2B,0x31,0x90,0xA0,0xB0):
		assert hardware(reg,0x37,0) == bytes((0xCC,))*4
	assert hardware(0x30,0x37,0x80) == bytes((0xCC,))*4
	assert hardware(0xB4,0xD7,5) == bytes((0xCC,0xCC,0xB5,0xD7))
	assert m.ram[pan] == 0xD7
	assert hardware(0xB4,0x40,5,0x84) == bytes((0xCC,))*4
	assert m.ram[pan] == 0x40
	assert hardware(0x22,0xFF,0) == bytes((0x22,0x0F,0xCC,0xCC))
	assert m.ram[lfo] == 0x0F
	assert hardware(0x22,0,0,effect=True) == bytes((0xCC,))*4
	assert m.ram[lfo] == 0x0F
	m.ram[lfo] = 8
	call('zRestoreLFO',iy=0x3200)
	assert bytes(m.ram[0x3200:0x3202]) == bytes((0x22,8))
	# Articulation selectors share ED's score length, without extra global state.
	m.ram[track+s['zTrack.FMEnvConfig']] = 0
	assert hardware(0,0x51,0) == bytes((0xCC,))*4
	assert m.ram[track+s['zTrack.FMEnvConfig']] == 0x51
	assert hardware(3,2,0) == bytes((0xCC,))*4
	assert m.ram[track+s['zTrack.PanEnv']] == 2
	assert hardware(1,1,0x80)[0] == 0xCC
	assert m.ram[control] & 0x48 == 0x48
	assert hardware(2,0xFE,0x80)[0] == 0xCC
	assert m.ram[control] & 0x49 == 9
	assert m.ram[track+s['zTrack.ModulationCfgDelta']] == 0xFE
	# Literal-frequency mode survives panning changes and parses raw events.
	for voice in (0,0x80):
		m.ram[track:track+s['zTrack.len']] = bytes(s['zTrack.len'])
		hardware(4,1,voice)
		assert m.ram[track+s['zTrack.PanEnv']] & 0x80
		m.ram[track+s['zTrack.TempoDivider']] = 1
		m.ram[track+s['zTrack.Transpose']] = 0xFE
		m.ram[track+s['zTrack.DataPointerLow']:track+s['zTrack.DataPointerLow']+2] = bytes((0,0x31))
		m.ram[0x3100:0x3103] = bytes((2,0x34,7))
		call('zReadMelodicNote')
		assert int.from_bytes(bytes(m.ram[track+s['zTrack.FreqLow']:track+s['zTrack.FreqLow']+2]),'little') == 0x232
		assert m.ram[track+s['zTrack.SavedDuration']] == 7
		assert m.ram[track+s['zTrack.DataPointerLow']] == 3
		hardware(4,0,voice)
		assert not m.ram[track+s['zTrack.PanEnv']] & 0x80
	# Profile selection is retained while music is overridden. Neither PSG
	# nor invalid profile IDs can change it; pan/raw mode bits survive.
	m.ram[track+s['zTrack.PanEnv']] = 0x82
	assert hardware(5,31,2,0x84) == bytes((0xCC,))*4
	assert m.ram[track+s['zTrack.PanEnv']] == 0xFE
	assert hardware(5,32,2,0x84) == bytes((0xCC,))*4
	assert hardware(5,1,0x80,0x84) == bytes((0xCC,))*4
	assert m.ram[track+s['zTrack.PanEnv']] == 0xFE
	# FM3 emits the last special operator's low frequency on part I.
	m.ram[track+s['zTrack.VoiceControl']] = 2
	m.ram[control] = 0x80
	m.ram[track+s['zTrack.Detune']] = 0
	call('zFMUpdateFreq',de=0x234,iy=0x3200)
	assert bytes(m.ram[0x3200:0x3202]) == bytes((0xAA,(0x234+0x18E)&255))
	# Check all three new table types through the same assembled VM.
	for name, values in (
			('FM_EnvelopeIndex',[48,32,16,8,4,0,0,0]),
			('Mod_EnvelopeIndex',[64,66,68,66,64,62,60,62,64]),
			('Pan_EnvelopeIndex',[2,2,2,2,1,1,1,1,2])):
		m.ram[cursor] = 0
		pointer = 0x8000+(s[name]&0x7FFF)
		for expected in values:
			assert envelope_step(1,pointer) == (expected, False)
	m.ram[lfo] = old_lfo
	m.ram[s['zDoSFXFlag']] = 0
	m.ram[track:track+s['zTrack.len']] = old_track

	# Resolve every UVB patch through the actual cache/ROM-aware voice helper.
	base = 0x8000+(s['UniversalVoiceBank'] & 0x7FFF)
	m.ram[track+s['zTrack.VoicePtrLow']:track+s['zTrack.VoicePtrLow']+2] = base.to_bytes(2, 'little')
	for voice in range(s['UniversalVoice_Count']):
		m.ram[track+s['zTrack.VoiceIndex']] = voice
		m.ram[s['zMusicSavedBank']+1] = 0
		call('zGetCurrentVoice')
		assert m.regs.hl.d == base+voice*25
		assert bytes(m.ram[m.regs.hl.d:m.regs.hl.d+25]) == image[s['UniversalVoiceBank']+voice*25:s['UniversalVoiceBank']+(voice+1)*25]
		assert m.ram[s['zMusicSavedBank']+1] == bank >> 15

	# Ristar's reachable sequence is eleven entries, shared by music FM tracks.
	offsets = (-1, 5, 4, 2, 6, -2, 3, -1, 4, 1, 3)
	assert m.ram[s['zDistortionGate']+1] == 3
	call('zToggleDistortion')
	assert m.ram[s['zDistortionGate']+1] == 0
	m.ram[track+s['zTrack.Transpose']] = 0
	for effect in (False, True):
		m.ram[s['zDoSFXFlag']] = 0x80 if effect else 0
		for i in range(22):
			call('zFMSetFreq', 0x80+37)
			note = 37+(0 if effect else offsets[i % 11])
			at = s['zFrequencies']+(note % 12)*2
			expected = int.from_bytes(bytes(m.ram[at:at+2]), 'little') | ((note // 12) << 11)
			at = track+s['zTrack.FreqLow']
			assert int.from_bytes(bytes(m.ram[at:at+2]), 'little') == expected
		assert m.ram[s['zDistortionIndex']] == 0
	# Both melodic PSG channels and a tone-mode PSG3 use the same offsets.
	index = s['zPSGDistortionIndex']
	freq = track+s['zTrack.FreqLow']
	table = s['zPSGFrequencies']
	count = s['zPSGToneCount']
	cases = 0
	gate = s['zPSGDistortionGate']+1
	assert int.from_bytes(bytes(m.ram[gate:gate+2]),'little') == s['zPSGSetDistortedTone']
	for old_note in (0,37,count-1,0x7F):
		m.ram[track+s['zTrack.Transpose']] = (old_note-12)&255
		for voice in (0x80,0xA0,0xC0,0xE0):
			m.ram[track+s['zTrack.VoiceControl']] = voice
			for effect in (False, True):
				m.ram[s['zDoSFXFlag']] = 0x80 if effect else 0
				for i,offset in enumerate(offsets):
					m.ram[index] = i
					call('zPSGSetFreq', 0x81)
					pitched = not effect and voice != 0xE0 and old_note < count
					note = min(count-1,max(0,old_note+offset)) if pitched else old_note
					assert m.ram[index] == ((i+1)%len(offsets) if pitched else i)
					assert bytes(m.ram[freq:freq+2]) == bytes(m.ram[table+note*2:table+note*2+2])
					assert m.ram[s['zDistortionIndex']] == 0
					cases += 1
	call('zToggleDistortion')
	assert m.ram[s['zDistortionGate']+1] == 3
	assert int.from_bytes(bytes(m.ram[gate:gate+2]),'little') == s['SetFMPSGFreq']
	assert m.ram[index] == 0
	return dict(shared_parser_cases=parser_cases, compact_track_bytes=s['zTrack.len'],
		volume_envelope_cases=envelope_cases, extended_volume_envelopes=3,
		absolute_volume_values=512, legacy_carrier_levels=512,
		absolute_carrier_levels=512, unaffected_modulator_levels=1024,
		fm6_dac_ownership=True, psg_effect_restoration=True, fm_patch_ports=2,
		minimum_operator_hold_clocks=minimum_gap, modulated_handoffs=4,
		sega_pcm_and_word_interrupt=True, pause_irq_dispatch=True, pal_music_ticks=60, psg_noise_period=0x303,
		universal_voices=s['UniversalVoice_Count'], onchi_music_notes=22,
		unaffected_sfx_notes=22, onchi_psg_note_cases=cases, fm_hardware_command_cases=fm_command_cases, music_owned_lfo=True)


def sfx_index_native(core, rom, listing):
	"""Execute the actual Z80 priority and playback table addressing."""
	s = symbols(listing)
	image = rom.read_bytes()
	program, _ = kosinski_plus_decode(image[s['Snd_Driver']:s['Snd_Driver_End']])
	m = NativeZ80(core, bytes(program))
	bank = s['SoundIndex'] & ~0x7FFF
	m.ram[0x8000:0x10000] = image[bank:bank+0x8000]
	m.ram[0x3000] = 0x76
	queue, request = s['zAbsVar.QueueToPlay'], s['zAbsVar.SFXToPlay']
	priority = s['zAbsVar.SFXPriorityVal']
	first, end = s['SndID__First'], s['SndID__End']

	def call(label, bc=0):
		C.memset(C.addressof(m.regs), 0, C.sizeof(m.regs))
		m.regs.pc.d = s[label]
		m.regs.sp.d = 0x3F00
		m.ram[0x3F00:0x3F02] = bytes((0, 0x30))
		m.regs.bc.d = bc
		while not m.regs.halt and m.regs.cycles < 100000:
			m.core.z80_run(m.regs.cycles+32)
		assert m.regs.halt and m.regs.pc.d == 0x3000, label
		return m.regs.cycles

	def queued(sound_id, initial):
		m.ram[queue:queue+2] = bytes(2)
		m.ram[request:request+6] = sound_id.to_bytes(2, 'little') + bytes(4)
		m.ram[priority] = initial
		clocks = call('zCycleQueue')
		return int.from_bytes(bytes(m.ram[queue:queue+2]), 'little'), m.ram[priority], clocks

	accepted, lookup = [], []
	for sound_id in range(first, end):
		entry = s['SoundIndex'] + 3*(sound_id-first)
		wanted = image[entry+2]
		for flags in (0, 0xB000):
			for initial in (0, 0x7F):
				word = flags | sound_id
				actual, after, clocks = queued(word, initial)
				allow = wanted >= initial
				assert actual == (word if allow else 0), (hex(word), initial, wanted)
				assert after == (wanted if allow and wanted < 0x80 else initial)
				if not flags and not initial:
					accepted.append(clocks)

		# Stop just after the actual playback index arithmetic.
		at = s['zSFXIndexResolved']
		old = m.ram[at]
		m.ram[at] = 0xC9
		try:
			lookup.append(call('zPlaySound', bc=sound_id))
			assert m.regs.hl.d == 0x8000+(entry & 0x7FFF), hex(sound_id)
		finally:
			m.ram[at] = old

	rejections = {}
	for sound_id in (1, s['MusID__End']-1, s['CmdID_Distortion'], s['CmdID_Stop'], end, 0xFFF):
		actual, after, clocks = queued(0xA000|sound_id, 0x55)
		assert actual == (0xA000|sound_id) and after == 0x55, hex(sound_id)
		rejections[hex(sound_id)] = clocks
	return dict(first=first, count=end-first, priority_clock_range=[min(accepted), max(accepted)],
		playback_lookup_clock_range=[min(lookup), max(lookup)], non_sfx_clocks=rejections)


def fixture(output, mono):
	d = output/'expanded sound catalog'
	if d.exists():
		shutil.rmtree(d)
	shutil.copytree(ROOT, d, ignore=shutil.ignore_patterns('.git', '.sound-build',
		'test-results', 's2built*', 'md-main.lst', 'sprite-bounds-pass*', '*.pdb'))
	ini = configparser.ConfigParser(interpolation=None)
	ini.optionxform = str
	path = d/'sound/music/music.ini'
	ini.read(path)
	for sound_id in range(len(ini.sections())+1, 0x100):
		ini[f'FixtureReserved{sound_id:03X}'] = dict(Title='Reserved fixture',
			File='Reserved Stage.asm', Reserved='True', NoSpeedUp='True')
	# Production starts SFX at $80. This disposable expanded fixture deliberately
	# relocates the bank to exercise full-width music and sound requests.
	constants = d/'_definitions/s2.constants.asm'
	source = constants.read_text()
	assert 'SFXCatalogBase = $80' in source
	constants.write_text(source.replace('SFXCatalogBase = $80', 'SFXCatalogBase = $200', 1))
	ini['HighGHZ'] = dict(Title='High GHZ', File='GHZ.asm', ExportVoices='2,0')
	ini['HighLife'] = dict(Title='High 1-up', File='Extra life.asm', ExtraLifeJingle='True', NoSpeedUp='True')
	ini['UVBProbe'] = dict(Title='Universal voice probe', File='UVB probe.asm')
	ini['ScriptProbe'] = dict(Title='Conditional shared voice probe', File='Script probe.asm')
	with path.open('w', newline='\r\n') as f:
		ini.write(f, space_around_delimiters=False)
	probe = '''Probe_Header:
	smpsHeaderStartSong 2
	smpsHeaderVoiceUVB
	smpsHeaderChan 2,1
	smpsHeaderTempo 1,$80
	smpsHeaderDAC Probe_Stop
	smpsHeaderFM Probe_FM,0,0
	smpsHeaderPSG Probe_PSG,0,0,0,0
Probe_Stop:
	smpsStop
Probe_FM:
	smpsSetvoice 0
	smpsSetVol $7F
	dc.b nC4,$18
	smpsSetVol 0
	dc.b nD4,$18
	smpsSetvoice 34
	smpsSetVol $60
	dc.b nE4,$18
	smpsJump Probe_FM
Probe_PSG:
	smpsSetVol $7F
	dc.b nC4,$18
	smpsSetVol 0
	dc.b nD4,$18
	smpsSetVol $60
	dc.b nE4,$18
	smpsJump Probe_PSG
'''
	(d/'sound/music/UVB probe.asm').write_bytes(probe.replace('\n', '\r\n').encode())
	# Force a paged score, with a branch displacement split at byte 64.
	script = '''Script_Header:
	smpsHeaderStartSong 2
	smpsHeaderVoiceUVB
	smpsHeaderChan 2,0
	smpsHeaderTempo 1,$80
	smpsHeaderDAC Script_Stop
	smpsHeaderFM Script_FM,0,0
Script_Stop:
	smpsStop
	rept 58-*
	dc.b 0
	endm
Script_FM:
	smpsSetCommunication $A5
	smpsJumpIf $A5,Script_Taken
	smpsStop
Script_Taken:
	smpsSetvoice 2,MusID_HighGHZ
	dc.b nC4,12
	smpsJumpIfNot $A5,Script_Stop
	smpsSetCommunication 0
	smpsJumpIfNot $A5,Script_Local
	smpsStop
Script_Local:
	smpsSetvoice 0
	dc.b nD4,12
	smpsJump Script_FM
	rept 1800
	dc.b 0
	endm
'''
	(d/'sound/music/Script probe.asm').write_bytes(script.replace('\n','\r\n').encode())
	sfx = '''ProbeSFX_Header:
	smpsHeaderStartSong 2
	smpsHeaderVoiceUVB
	smpsHeaderTempoSFX 1
	smpsHeaderChanSFX 1
	smpsHeaderSFXChannel cFM5,ProbeSFX_FM,0,0
ProbeSFX_FM:
	smpsSetvoice 0
	smpsSetVol $7F
	dc.b nC4,$10
	smpsSetvoice 34
	smpsSetVol $60
	dc.b nE4,$10
	smpsStopSpecial
'''
	(d/'sound/SFX/UVBProbe.asm').write_bytes(sfx.replace('\n', '\r\n').encode())
	with (d/'sound/SFX/SFX.ini').open('a', newline='\r\n') as f:
		f.write('\n[UVBProbe]\nTitle=Universal voice probe\nFile=UVBProbe.asm\nPriority=70\n')
	env = os.environ.copy()
	if mono:
		env['PATH'] = str(mono.resolve().parent)+os.pathsep+env['PATH']
	with (output/'fixture-build.log').open('w') as log:
		subprocess.run(['texlua', 'build.lua'], cwd=d, env=env, stdout=log, stderr=subprocess.STDOUT, check=True)
	return d


def live(a, d, production=False):
	g = Genesis(a.core, d/'s2built.bin', d/'md-main.lst', a.output/('production-live' if production else 'live'),
		a.pal, system_directory=a.system_directory)
	z = g.zram
	image = (d/'s2built.bin').read_bytes()
	def zr(name, size=1):
		address = g.s[name] if isinstance(name, str) else name
		return int.from_bytes(bytes(z[address:address+size]), 'little')
	def run(frames=1):
		g.run(frames)
		assert not g.read('v_errortype')
	for _ in range(1800):
		run()
		if g.title_ready():
			break
	else:
		raise AssertionError('Title did not start')
	g.write('f_levselcheat', 1)
	g.enter_level_select()
	g.write('v_levselitem', g.s['LevelSelect_SoundItem'], 2);run(5)
	def play(sound_id):
		g.write('v_levselsound', sound_id, 2);g.buttons={0};run(2);g.buttons=set();run(3)
	assert g.s['SndID_Jump'] == (0x80 if production else 0x200)
	assert g.s['CmdID_Distortion'] == 0x17A and g.s['CmdID_Stop'] == 0x180
	# Cursor wrapping and rendered three-digit hexadecimal through real input.
	for initial, button, expected in ((0, 6, 0x180), (0x180, 7, 0), (0xF8, 1, 0x108),
			(0x170, 1, 0x180), (0x171, 1, 0), (0x17A, 1, 9), (0x180, 1, 0xF)):
		g.write('v_levselsound', initial, 2);g.buttons={button};run();g.buttons=set();run()
		assert g.read('v_levselsound', 2) == expected
		at=g.s['vram_fg']+24*128+2+24
		glyphs=[int.from_bytes(bytes(g.vram[(at+i*2+j)^1] for j in range(2)), 'big') & 0x7FF for i in range(3)]
		wanted=[g.s['ArtTile_LevelSelect_MenuFont']+16+n+(7 if n>=10 else 0) for n in ((expected>>8)&15, (expected>>4)&15, expected&15)]
		assert glyphs == wanted, (glyphs, wanted)
	if production:
		# Compare tick-boundary occupancy while repeatedly queuing effects
		# during a dense streamed score.
		song = g.s['MusID_GRGZ1']
		play(song);run(120)
		assert current_music(g, image, z) == song
		assert zr('zMusicReadBase', 2) == g.s['Music_ScoreBase'], 'Fixture song is not paged'
		saved = g.save()
		results = {}
		for stress in (False, True):
			g.restore(saved)
			busy, longest, active_frames = 0, 0, 0
			request = g.s['zAbsVar.SFXUnknown']
			effects = ('Jump', 'Ring', 'SmallBumpers')
			consecutive = 0
			for frame in range(240):
				if stress and frame % 4 == 0:
					word = g.s['SndID_'+effects[(frame//4)%len(effects)]] | 0xB000
					z[request:request+2] = word.to_bytes(2, 'little')
				run()
				assert current_music(g, image, z) == song
				consecutive = consecutive+1 if zr('zMusicTickBusy') else 0
				busy += bool(consecutive)
				longest = max(longest, consecutive)
				active_frames += any(zr(g.s['zTracksSFXStart']+i*g.s['zTrack.len']) & 128 for i in range(g.s['SFX_TRACK_COUNT']))
			results['with_sfx' if stress else 'without_sfx'] = dict(busy_frames=busy,
				longest_busy_run=longest, sfx_active_frames=active_frames)
		assert results['with_sfx']['sfx_active_frames'] > 0
		assert results['with_sfx']['longest_busy_run'] <= max(1, results['without_sfx']['longest_busy_run'])
		g.close()
		return dict(sound_test_wrap=True, streamed_song=song, streaming_stress=results)
	assert g.s['MusID_HighGHZ'] == 0x100
	play(0xA100);run(120)
	assert current_music(g, image, z) == 0x100 and zr('zSongFM1') & 128
	play(0x101);run(450)
	assert current_music(g, image, z) == 0x100 and not zr('zAbsVar.1upPlaying')
	play(0xB200);run(2)
	assert zr('zSFX_PSG1') & 128, 'ID $200 was truncated to zero'
	play(g.s['CmdID_SpeedUp']);assert zr('zAbsVar.SpeedUpFlag')
	play(g.s['CmdID_SlowDown']);assert not zr('zAbsVar.SpeedUpFlag')
	play(g.s['CmdID_Distortion']);assert not zr(g.s['zDistortionGate']+1)
	run(60);assert zr(g.s['zDistortionIndex']) < 11 and zr(g.s['zPSGDistortionIndex']) < 11
	play(g.s['CmdID_Distortion']);assert zr(g.s['zDistortionGate']+1) == 3
	play(g.s['MusID_UVBProbe']);run(20)
	seen=set()
	for _ in range(220):
		run()
		seen.add((zr('zSongFM1.VoiceIndex'), zr('zSongFM1.Volume'), zr('zSongPSG1.Volume')))
	assert {(0, 0, 0), (0, 127, 15), (34, 31, 3)} <= seen, seen
	assert zr('zSongFM1.VoicePtrLow', 2) == 0x8000+(g.s['UniversalVoiceBank'] & 0x7FFF)
	from check_music_sequences import music, header
	donor = music(d/'s2built.bin',d/'md-main.lst',d/'sound/music/music.ini')['HighGHZ'][0]
	bank = header(donor)[2]
	assert image[g.s['SharedVoiceBank']:g.s['SharedVoiceBank_End']] == bank[50:75]+bank[:25]
	play(g.s['MusID_ScriptProbe']);run(12)
	assert zr('zMusicReadBase',2) == g.s['Music_ScoreBase']
	changes = []
	for _ in range(180):
		run()
		assert zr('zSongFM1') & 128 and zr('zSongFM1.VoiceIndex') == 0
		shared = bool(zr('zSongFM1.VolTLMask') & 0x40)
		assert zr('zAbsVar.Communication') == (0xA5 if shared else 0)
		if not changes or changes[-1] != shared:changes.append(shared)
	assert len(changes) >= 7, changes
	play(g.s['MusID_HCZ1']);run(90)
	assert zr('zSongFM5') & 128
	play(g.s['SndID_UVBProbe']);seen=set()
	for _ in range(40):
		if zr('zSFX_FM5') & 128:
			seen.add(zr('zSFX_FM5.VoiceIndex'))
		run()
	assert seen == {0, 34} and not zr('zSFX_FM5') & 128
	assert not zr('zSongFM5') & 4, 'Special stop left music overridden'
	play(0x100);run(90);play(g.s['SndID_Ring']);play(g.s['CmdID_StopSFX'])
	assert not any(zr(g.s['zTracksSFXStart']+i*g.s['zTrack.len']) & 128 for i in range(g.s['SFX_TRACK_COUNT']))
	assert zr('zSongFM1') & 128
	play(g.s['CmdID_FadeOut']);run(180)
	assert not zr('zSongFM1') & 128
	play(g.s['CmdID_SegaSound']);run(180)
	play(0x100);run(90);play(g.s['CmdID_Stop'])
	assert not zr('zSongFM1') & 128 and not zr('zMusicSongRequest', 2)
	# Invalid holes and the maximum 12-bit ID leave stopped playback stopped.
	for sound_id in (0, 0x170, 0x179, 0x181, 0xFFF):
		play(sound_id)
		assert not zr('zSongFM1') & 128
	g.close()
	return dict(high_music=0x100, high_jingle=0x101, high_sfx=0x200,
		reserved_flags=True, command_ids=list(range(0x17A, 0x181)),
		uvb_sfx_voices=sorted(seen), special_stop_restored=True, shared_voice_transitions=len(changes))


def main():
	p=argparse.ArgumentParser(description=__doc__)
	p.add_argument('--core', type=Path, required=True)
	p.add_argument('--system-directory', type=Path, required=True)
	p.add_argument('--mono', type=Path)
	p.add_argument('--output', type=Path, required=True)
	p.add_argument('--pal', action='store_true')
	a=p.parse_args();a.output=a.output.resolve();a.output.mkdir(parents=True, exist_ok=True)
	report={'native': native(a.core, ROOT/'s2built.bin', ROOT/'md-main.lst')}
	d=fixture(a.output, a.mono)
	report['live']=live(a,d)
	report['production_live']=live(a,ROOT,production=True)
	production=sfx_index_native(a.core, ROOT/'s2built.bin', ROOT/'md-main.lst')
	aligned=sfx_index_native(a.core, d/'s2built.bin', d/'md-main.lst')
	# Allow one 32-master-clock sampling slice of native-core quantization.
	for key in ('priority_clock_range', 'playback_lookup_clock_range'):
		assert all(abs(x-y)<=32 for x,y in zip(production[key],aligned[key])), (key, production, aligned)
	assert abs(production['non_sfx_clocks']['0x1']-aligned['non_sfx_clocks']['0x1'])<=32
	report['sfx_index_timing']=dict(production=production, aligned=aligned)
	(a.output/'report.json').write_text(json.dumps(report, indent=2)+'\n')
	print(json.dumps(report), flush=True)


if __name__ == '__main__':
	main()
