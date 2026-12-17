"""Small optional libretro runner for Genesis Plus GX or ClownMDEmu.

Uses the core's real 68000/VDP/Z80 and saves RGB screenshots. RAM writes are
explicit test-fixture positioning/state setup, never replacements for code.
"""
from pathlib import Path
import ctypes as C
import hashlib
import re
import json
import numpy as np
from PIL import Image


class GameInfo(C.Structure):
	_fields_ = [('path', C.c_char_p), ('data', C.c_void_p),
				('size', C.c_size_t), ('meta', C.c_char_p)]


class SystemInfo(C.Structure):
	_fields_ = [('library_name', C.c_char_p), ('library_version', C.c_char_p),
				('valid_extensions', C.c_char_p), ('need_fullpath', C.c_bool),
				('block_extract', C.c_bool)]


class AVInfo(C.Structure):
	class Geometry(C.Structure):
		_fields_ = [('base_width', C.c_uint), ('base_height', C.c_uint),
					('max_width', C.c_uint), ('max_height', C.c_uint), ('aspect_ratio', C.c_float)]
	class Timing(C.Structure):
		_fields_ = [('fps', C.c_double), ('sample_rate', C.c_double)]
	_fields_ = [('geometry', Geometry), ('timing', Timing)]


class Variable(C.Structure):
	_fields_ = [('key', C.c_char_p), ('value', C.c_char_p)]


class MemoryDescriptor(C.Structure):
	_fields_ = [('flags', C.c_uint64), ('ptr', C.c_void_p),
				('offset', C.c_size_t), ('start', C.c_size_t),
				('select', C.c_size_t), ('disconnect', C.c_size_t),
				('length', C.c_size_t), ('addrspace', C.c_char_p)]


class RetroMemoryMap(C.Structure):
	_fields_ = [('descriptors', C.POINTER(MemoryDescriptor)),
				('num_descriptors', C.c_uint)]


class WordSwappedVRAM:
	"""Keep fixture byte indexing consistent with Genesis Plus GX's word storage.

	ClownMDEmu's libretro video-memory API exposes bytes in VDP address order.
	The existing fixtures undo a word swap with address ^ 1, for reads and writes.
	"""
	def __init__(self, memory):
		self.memory = memory

	def __len__(self):
		return len(self.memory)

	def __getitem__(self, index):
		if isinstance(index, slice):
			return bytes(self[i] for i in range(*index.indices(len(self))))
		if index < 0:
			index += len(self)
		if not 0 <= index < len(self):
			raise IndexError(index)
		return self.memory[index ^ 1]

	def __setitem__(self, index, value):
		if index < 0:
			index += len(self)
		if not 0 <= index < len(self):
			raise IndexError(index)
		self.memory[index ^ 1] = value


class Genesis:
	def __init__(self, core, rom, listing, output, pal=False, core_options=None, system_directory=None, check_exceptions=True):
		self.s = {name:int(value,16) for name,value in re.findall(
			r'\*?([A-Za-z_][\w.]*)\s*:\s*([0-9A-F]+)\s+[C-]',listing.read_text())}
		# Current builds put mappings and the live object loop after the debugger.
		# Older listings have either the mapping bank or ROM end immediately after it.
		if self.s.get('AdvancedHandler'):
			end = self.s.get('Map_obj21', 0)
			if end <= self.s['SampleDebugger']:
				end = self.s['EndOfRom']
			self.handler_end = self.s.get('AdvancedHandler_End', end)
		self.output = output
		output.mkdir(parents=True,exist_ok=True)
		self.frame, self.buttons, self.buttons2 = 0, set(), set()
		self._flash_fixtures = {}
		self.check_exceptions = check_exceptions
		self.video, self.pixel_format = None, 0
		self.directory = str(system_directory or output).encode()
		self.memory_domains = {}
		self.region = b'pal' if pal else b'ntsc-u'
		self.core = C.CDLL(str(core))
		info = SystemInfo()
		self.core.retro_get_system_info(C.byref(info))
		self.emulator = info.library_name.decode()
		clown = 'ClownMDEmu' in self.emulator
		options = dict(core_options or {})
		if clown:
			options = {b'clownmdemu_cd_addon': b'enabled',
				b'clownmdemu_overseas_region': b'elsewhere',
				b'clownmdemu_lowpass_filter': b'enabled', b'clownmdemu_ladder_effect': b'enabled',
				b'clownmdemu_tv_standard': b'pal' if pal else b'ntsc', **options}
		ENV = C.CFUNCTYPE(C.c_bool,C.c_uint,C.c_void_p)
		VIDEO = C.CFUNCTYPE(None,C.c_void_p,C.c_uint,C.c_uint,C.c_size_t)
		AUDIO = C.CFUNCTYPE(None,C.c_int16,C.c_int16)
		BATCH = C.CFUNCTYPE(C.c_size_t,C.c_void_p,C.c_size_t)
		POLL = C.CFUNCTYPE(None)
		INPUT = C.CFUNCTYPE(C.c_int16,C.c_uint,C.c_uint,C.c_uint,C.c_uint)

		def environment(cmd,data):
			if cmd == (36 | 0x10000):  # RETRO_ENVIRONMENT_SET_MEMORY_MAPS
				maps = C.cast(data, C.POINTER(RetroMemoryMap)).contents
				for i in range(maps.num_descriptors):
					desc = maps.descriptors[i]
					if desc.ptr and desc.addrspace:
						self.memory_domains[desc.addrspace.decode()] = (
							C.c_uint8 * desc.length).from_address(desc.ptr + desc.offset)
				return True
			if cmd in (9,31,30):
				C.cast(data,C.POINTER(C.c_char_p))[0] = self.directory
				return True
			if cmd == 10:
				self.pixel_format = C.cast(data,C.POINTER(C.c_uint))[0]
				return True
			if cmd == 15:
				var = C.cast(data,C.POINTER(Variable)).contents
				var.value = self.region if var.key == b'genesis_plus_gx_region_detect' else options.get(var.key)
				return var.value is not None
			if cmd == 52:  # GET_CORE_OPTIONS_VERSION: select legacy variables.
				C.cast(data, C.POINTER(C.c_uint))[0] = 0
				return True
			if cmd == 17:
				C.cast(data,C.POINTER(C.c_bool))[0] = False
				return True
			if cmd == 3:
				C.cast(data,C.POINTER(C.c_bool))[0] = True
				return True
			return cmd in (6,8,11,16,18,32,35,37,42,44,52)

		def video(data,width,height,pitch):
			if not data:
				return
			if self.pixel_format == 1:
				pixels = np.frombuffer(C.string_at(data,pitch*height),'<u4').reshape(height,pitch//4)[:,:width]
				rgb = np.stack([(pixels>>16)&255, (pixels>>8)&255, pixels&255], -1)
				self.video = Image.fromarray(rgb.astype('uint8'))
				return
			pixels = np.frombuffer(C.string_at(data,pitch*height),'<u2').reshape(height,pitch//2)[:,:width]
			if self.pixel_format == 2:
				rgb = np.stack([(pixels>>11 &31)*255//31,
								(pixels>>5 &63)*255//63,(pixels&31)*255//31],-1)
			else:
				rgb = np.stack([(pixels>>10 &31)*255//31,
								(pixels>>5 &31)*255//31,(pixels&31)*255//31],-1)
			self.video = Image.fromarray(rgb.astype('uint8'))

		self.callbacks = [ENV(environment),VIDEO(video),AUDIO(lambda a,b:None),
							BATCH(lambda data,frames:frames),POLL(lambda:None),
							INPUT(lambda port,device,index,button:
								int(button in (self.buttons if port==0 else self.buttons2)))]
		for name, callback in zip(('environment','video_refresh','audio_sample',
									'audio_sample_batch','input_poll','input_state'),self.callbacks):
			getattr(self.core,'retro_set_'+name)(callback)
		self.core.retro_init()
		self.core.retro_load_game.argtypes = [C.POINTER(GameInfo)]
		self.core.retro_load_game.restype = C.c_bool
		self.rom = C.create_string_buffer(rom.read_bytes())
		# Fixtures name objects by their placement byte IDs. Resolve
		# those IDs at the fixture boundary; real RAM contains code pointers.
		import struct
		self.object_codes = list(struct.unpack_from(
			'>256I', rom.read_bytes(), self.s['Obj_Index']))
		self.ids_by_code = {pointer: oid for oid, pointer in
							enumerate(self.object_codes)}
		# A null SST pointer remains distinct from the ObjNull constructor.
		self.ids_by_code[0] = 0
		# Test-only identity survives the platform's direct update transitions.
		for constructor, states in (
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
			if constructor in self.s:
				for label in states:
					if label in self.s:
						self.ids_by_code[self.s[label]] = self.ids_by_code[self.s[constructor]]
		for label in ('Plat_Top', 'Plat_Full', 'Plat_FallingIntangible', 'Platform_SuspendedBody'):
			if label in self.s:
				self.ids_by_code[self.s[label]] = self.ids_by_code[self.s['Obj18']]
		info = GameInfo(str(rom).encode(),C.cast(self.rom,C.c_void_p),len(self.rom)-1,None)
		assert self.core.retro_load_game(C.byref(info))
		if clown:
			self.ram = self.memory_domains['68KRAM']
			self.zram = self.memory_domains['Z80RAM']
			self.core.retro_get_memory_data.restype = C.c_void_p
			self.vram = WordSwappedVRAM((C.c_uint8*65536).from_address(self.core.retro_get_memory_data(3)))
		else:
			self.ram = (C.c_uint8*65536).in_dll(self.core,'work_ram')
			self.vram = (C.c_uint8*65536).in_dll(self.core,'vram')
			self.zram = (C.c_uint8*8192).in_dll(self.core,'zram')
			self.core.m68k_get_reg.argtypes = [C.c_int]
			self.core.m68k_get_reg.restype = C.c_uint
		# Clown also uses this call to install its software video fallback.
		av = AVInfo()
		self.core.retro_get_system_av_info(C.byref(av))
		self.sample_rate, self.fps = av.timing.sample_rate, av.timing.fps
		self.core.retro_serialize_size.restype = C.c_size_t
		self.core.retro_serialize.argtypes = [C.c_void_p,C.c_size_t]
		self.core.retro_unserialize.argtypes = [C.c_void_p,C.c_size_t]
		self.core.retro_serialize.restype = C.c_bool
		self.core.retro_unserialize.restype = C.c_bool

	def memory(self, name):
		address = (self.s[name] if isinstance(name, str) else name) & 0xFFFFFF
		# Fixture-only address window for all 512 KiB of physical PRG RAM.
		if 0x420000 <= address < 0x4A0000:
			if 'PRGRAM' not in self.memory_domains:
				raise AssertionError('CD PRG-RAM access requires the CD hardware model')
			return self.memory_domains['PRGRAM'], address - 0x420000
		return self.ram, address & 65535

	def terrain_address(self, table):
		"""Address the live table explicitly, without redirecting MD staging."""
		sub = {'layout': 'MCD_TerrainLayout_Sub',
				'chunks': 'MCD_ChunkTable_SubStart'}[table]
		return 0x420000 + self.s[sub]

	def layout_cell(self, row, column, value=None, background=False):
		"""Read/edit an authored cell in the live layout, with word IDs in Mode 1."""
		base = self.terrain_address('layout')
		table = base + self.s['PlaneLayout_BG' if background else 'PlaneLayout_FG']
		address = table + self.read(table+row*2,2) + self.read(table+64+column*2,2)
		size = 2
		if value is not None:
			self.write(address,value,size)
		return self.read(address,size)

	def read(self, name, size=1):
		memory, address = self.memory(name)
		return int.from_bytes(bytes(memory[(address+i)^1] for i in range(size)), 'big')

	def write(self, name, value, size=1):
		memory, address = self.memory(name)
		for i,b in enumerate((value&((1<<(size*8))-1)).to_bytes(size,'big')):
			memory[(address+i)^1] = b

	def placement_handle(self, index):
		return index + 1

	def placement_read(self, index=0, size=1):
		memory = self.memory_domains['PRGRAM']
		pointer = self.s['MCD_ObjectRespawnBase_Sub']
		base = int.from_bytes(bytes(memory[(pointer+i)^1] for i in range(4)), 'big')
		address = (base or self.s['MCD_ObjectRespawn_Sub']) + index
		return int.from_bytes(bytes(memory[(address+i)^1] for i in range(size)), 'big')

	def placement_write(self, index, value, size=1):
		memory = self.memory_domains['PRGRAM']
		pointer = self.s['MCD_ObjectRespawnBase_Sub']
		base = int.from_bytes(bytes(memory[(pointer+i)^1] for i in range(4)), 'big')
		address = (base or self.s['MCD_ObjectRespawn_Sub']) + index
		for i, byte in enumerate(value.to_bytes(size, 'big')):
			memory[(address+i)^1] = byte

	def placement_capacity(self):
		return self.s['MCD_ObjectPlacementCount']

	def get(self,actor,field,size=1):
		projected=field=='layout_id'
		if projected: field,size='code',4
		elif field=='obSubtype' or (field in ('obFrame','mapping_frame') and self.s['obFrame']==0x24): size=2
		elif field in ('code','obID'): size=4
		value=self.read((self.s[actor] if isinstance(actor,str) else actor)+self.s[field],size)
		# Mounted springs and monitors share the ownership-only manager entry.
		if projected and value == self.s.get('PlatformMount_Child'):
			kind = self.get(actor, 'Mount_kind', 2)
			return {0: 0x14, 2: 0x12}.get(kind, value)
		if projected and value in (self.s.get('MMZ_Platform_Run'), self.s.get('PlatformGroup_Run')):
			mapping = self.get(actor, 'obMap', 4)
			# Only synchronized singles came from $A3. The same offsets hold
			# member links in larger groups, so inspect the fixed states first.
			if 'spin_syncmask' in self.s and self.get(actor, 'platgroup_state', 4) in (
					self.s['SpinPlatform_Fixed'], self.s['SpinPlatform_Turn']) and self.get(actor, 'spin_syncmask', 2):
				return 0xA3
			return 0xA6 if mapping in (self.s.get('Map_MMZ_Vanish'), self.s.get('Map_SMZ_VanP')) else 0xA9
		if projected and value == self.s.get('SwingingPtfm') and 'swing_body_shape' in self.s and self.get(actor, 'obRoutine'):
			return {0: 0xDB, 1: 0xDC, 2: 0x17, 3: 0xDD, 4: 0xDE}[self.get(actor, 'swing_body_shape')]
		return self.ids_by_code.get(value,value) if projected else value

	def put(self,actor,field,value,size=1):
		if field=='layout_id':
			# Legacy fixture ID 0 means clear the SST, not spawn placement $00.
			field,value,size='code',self.object_codes[value] if value else 0,4
		elif field=='obSubtype' or (field in ('obFrame','mapping_frame') and self.s['obFrame']==0x24): size=2
		elif field in ('code','obID'): size=4
		if field == 'flashtime':
			self._flash_fixtures.pop((self.s[actor] if isinstance(actor,str) else actor) & 0xFFFFFF, None)
		self.write((self.s[actor] if isinstance(actor,str) else actor)+self.s[field],value,size)

	def hold_flash(self, actor, frames):
		"""Synthetic long protection for tests, not an extended in-game timer."""
		assert frames > 255
		self.put(actor, 'flashtime', 240 + (frames & 15), 1)
		address = (self.s[actor] if isinstance(actor,str) else actor) & 0xFFFFFF
		self._flash_fixtures[address] = frames

	def title_ready(self):
		if self.read('v_vbla_routine', 2) != self.s['Vint_Title']:
			return False
		if 'TitleIntro_Complete' in self.s:
			return bool(self.get('v_titlesonic', 'TitleIntro_Complete'))
		# Legacy ROMs have no title intro or completion flag.
		return self.read('v_generictimer', 2) == 375

	def enter_level_select(self):
		"""Use the controller path from a ready title with Level Select unlocked."""
		assert self.read('f_levselcheat')
		self.buttons = {3}
		self.run(2)
		self.buttons = set()
		self.run(100 if 'LevelSelect_Names' in self.s else 5)
		if 'TitleMenu_LevelSelect' in self.s:
			self.buttons = {4 if 'TitleMenu_DebugTitleRow' in self.s else 7}
			self.run(2)
			self.buttons = set()
			self.run(2)
			assert self.read('Player_option', 2) == self.s['TitleMenu_LevelSelect']
			self.buttons = {3}
			self.run(2)
			self.buttons = set()
			self.run(100)

	def run(self, frames=1):
		for _ in range(frames):
			# Reproduce only the old synthetic long protection; keep its blink phase.
			# The actual byte timer handles the final 255 frames without intervention.
			for actor, remaining in tuple(self._flash_fixtures.items()):
				address = actor + self.s['flashtime']
				if remaining <= 255:
					self.write(address, remaining, 1)
					del self._flash_fixtures[actor]
				else:
					self.write(address, 240 + (remaining & 15), 1)
					self._flash_fixtures[actor] = remaining - 1
			self.core.retro_run()
			self.frame += 1
			if self.check_exceptions and 'Genesis Plus GX' in self.emulator:
				pc = self.core.m68k_get_reg(16) & 0xFFFFFF
				if self.s.get('AdvancedHandler'):
					active = self.s['SampleDebugger'] <= pc < self.handler_end
				else:
					active = self.read('v_errortype') != 0
				if active:
					self.capture_exception(pc)

	def run_level_updates(self, count=1):
		"""Advance active Mode 1 gameplay through complete object passes."""
		for _ in range(count):
			# A CD query can cross VBlank between a carrier and its child.
			for _ in range(12):
				self.run()
				assert not self.read('v_errortype'), ('CPU exception', self.frame)
				if self.read('v_vbla_counter') == 1:
					break
			else:
				raise AssertionError(('unfinished game pass', self.frame))

	def capture_exception(self, pc):
		"""Keep the first failing frame; advanced handlers do not set v_errortype."""
		registers = {name: self.core.m68k_get_reg(i) for i, name in
				enumerate([f'd{i}' for i in range(8)] + [f'a{i}' for i in range(8)])}
		report = dict(frame=self.frame, handler_pc=pc, handler_registers=registers,
			zone_act=self.read('Current_ZoneAndAct', 2), region=self.region.decode(),
			advanced=bool(self.s.get('AdvancedHandler')),
			rom_sha256=hashlib.sha256(self.rom.raw[:-1]).hexdigest())
		self.output.joinpath('cpu-error.json').write_text(json.dumps(report, indent=2)+'\n')
		self.output.joinpath('cpu-error.state').write_bytes(bytes(self.save()))
		self.output.joinpath('cpu-error.ram').write_bytes(bytes(self.ram[i^1] for i in range(65536)))
		if self.video is not None:
			self.video.save(self.output/'cpu-error.png')
		raise AssertionError(('Emulated CPU exception', self.frame, hex(pc), str(self.output/'cpu-error.json')))

	def save(self):
		state = C.create_string_buffer(self.core.retro_serialize_size())
		assert self.core.retro_serialize(state,len(state))
		state.flash_fixtures = self._flash_fixtures.copy()
		return state

	def restore(self,state):
		assert self.core.retro_unserialize(state,len(state))
		self._flash_fixtures = getattr(state, 'flash_fixtures', {}).copy()
		self.buttons,self.buttons2 = set(),set()

	def close(self):
		self.core.retro_unload_game()
		self.core.retro_deinit()
