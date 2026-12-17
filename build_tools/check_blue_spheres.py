"""Exercise the assembled Blue Spheres board and perspective code.

This is a CPU fixture, not an emulator/VDP timing test.
"""
from pathlib import Path
import random
import struct
from native_test_core import Native, UC_M68K_REG_A6, UC_M68K_REG_D0, UC_M68K_REG_D1, UC_M68K_REG_A0, UC_M68K_REG_D7, UC_HOOK_MEM_WRITE, UC_HOOK_CODE

n = Native()
s = n.s
base = s['BSph_State'] & 0xFFFFFF
assets = Path(__file__).resolve().parent.parent / 'Bonus & Special Stages' / 'Blue Spheres'

def get(field, size=2):
	return int.from_bytes(n.cpu.mem_read(base+s['BSph_'+field], size), 'big')

def put(field, value, size=2):
	n.cpu.mem_write(base+s['BSph_'+field], value.to_bytes(size, 'big'))

def call(name, arg=0):
	n.act('BlueSpheres_'+name, regs={UC_M68K_REG_A6:base, UC_M68K_REG_D0:arg}, limit=500000)

def board():
	return bytes(n.cpu.mem_read(base, 1024))

def reset(cells):
	n.cpu.mem_write(base, bytes(s['BSph_StateSize']))
	n.cpu.mem_write(base, bytes(cells))
	put('BlueLeft', cells.count(2))

for i in range(14):
	raw = (assets / (f'{i+1}.bin' if i<7 else f'Super {i-6}.bin')).read_bytes()
	call('LoadBoard', i)
	assert board() == raw[:1024], i
	assert get('BlueLeft') == raw[:1024].count(2), i
	assert tuple(get(k) for k in ('Angle','X','Y','RingsLeft')) == struct.unpack('>4H',raw[1024:1032]), i

q = (assets/'Quadrants.bin').read_bytes()
rng = random.Random(0)
levels = [0,1,127,128,65535,65536,128015999,134217727]+[rng.randrange(1<<27) for _ in range(128)]
for level in levels:
	ids = (level%128,(3*(level%127)+1)%127,(5*(level%126)+2)%126,(7*(level%125)+3)%125)
	expected = bytearray(1024)
	for i, idx in enumerate(ids):
		for y in range(16):
			for x in range(16):
				expected[(y+16*(i//2))*32+x+16*(i%2)] = q[256+idx*256+(15-y if i&2 else y)*16+(15-x if i&1 else x)]
	call('GenerateBoard',level)
	assert board()==expected, level
	assert get('BlueLeft')==expected.count(2), level
	assert get('RingsLeft')==sum(q[i] for i in ids), level
	assert get('Difficulty')==sum(q[128+i] for i in ids), level

cells=bytearray(1024)
cells[100]=2
cells[200]=2
reset(cells)
call('TouchCell',100)
assert board()[100]==1 and get('BlueLeft')==1 and get('Cleared',1)==0
call('TouchCell',100)
assert get('Failed',1)==255

cells=bytearray(1024)
cells[100]=4
cells[200]=2
reset(cells)
put('RingsLeft',1)
call('TouchCell',100)
assert board()[100]==0 and get('Rings')==1 and get('RingsLeft')==0

# Close a 3x3 perimeter with a blue sphere inside it.
cells=bytearray(1024)
for y in range(5,8):
	for x in range(5,8):
		cells[y*32+x]=1
cells[5*32+5]=2
cells[6*32+6]=2
reset(cells)
call('TouchCell',5*32+5)
assert all(board()[y*32+x]==4 for y in range(5,8) for x in range(5,8)), 'loop conversion'
assert get('BlueLeft')==0 and get('Cleared',1)==255

# Runtime contacts retain the original transient sphere and sparkle states.
def set_cell(x, y):
	put('X', x*256)
	put('Y', y*256)

cells=bytearray(1024)
cells[100]=cells[200]=2
reset(cells)
set_cell(4,3)
call('Contact')
assert board()[100]==2 and get('Response',1)==2
call('ProcessContacts')
assert board()[100]==10 and get('BlueLeft')==1
for _ in range(10):
	call('ProcessContacts')
assert board()[100]==10
put('X',0x420)
for _ in range(10):
	call('ProcessContacts')
assert board()[100]==1
set_cell(4,3)
call('Contact')
assert get('Failed',1)==255 and get('ExitTimer')==60

cells[100]=4
reset(cells)
set_cell(4,3)
put('RingsLeft',1)
call('Contact')
assert get('Rings')==1 and get('RingsLeft')==0
call('ProcessContacts')
assert board()[100]==6
for expected in (7,8,9,0):
	for _ in range(6):
		call('ProcessContacts')
	assert board()[100]==expected, expected

# Check the actual original S3&K sound requests at the 68000 entry points.
audio=[]
def capture_audio(cpu, address, size, unused):
	audio.append(cpu.reg_read(UC_M68K_REG_D0)&65535)
hooks=[n.cpu.hook_add(UC_HOOK_CODE,capture_audio,begin=addr,end=addr)
       for addr in {s['PlayMusic'],s['PlaySound_Special'],s['PlaySound']}]
reset(bytearray(1024))
cells=bytearray(1024)
cells[100]=2
cells[200]=2
reset(cells)
set_cell(4,3)
audio.clear()
call('Contact')
assert s['SndID_BlueSphere'] in audio,audio
cells[100]=4
reset(cells)
set_cell(4,3)
put('RingsLeft',1)
audio.clear()
call('Contact')
assert s['SndID_Perfect'] in audio,audio
reset(bytearray(1024))
put('Outcome',1,1)
audio.clear()
call('ClearStep')
call('ClearStep')
assert audio.count(s['SndID_AllSpheres'])==1,audio
for hook in hooks:
	n.cpu.hook_del(hook)

# Original standalone password wire format: independent reference plus
# assembled encode/decode and all 12 decimal digit positions.
def original_code(level,progress):
	adjusted=(level+(0x7654321 if progress else 0))&0x7ffffff
	checksum=0
	for word in (adjusted>>16,adjusted&65535):
		checksum^=word
		checksum=(checksum>>1)^(0x8810 if checksum&1 else 0)
	hi=((checksum&0x3f)|(0x40 if progress else 0))^0x55
	lo=((level+0x1234567)&0x7ffffff)|((checksum&0x7c0)<<21)
	lo=(((lo>>6)|(lo<<26))&0xffffffff)^0xaaaaaaaa
	return (hi<<32)|lo

for level in levels:
	for progress in (0,1):
		n.act('BlueSpheres_EncodeCode',regs={UC_M68K_REG_D0:level,UC_M68K_REG_D1:progress})
		hi=n.cpu.reg_read(UC_M68K_REG_D0)&65535
		lo=n.cpu.reg_read(UC_M68K_REG_D1)&0xffffffff
		code=(hi<<32)|lo
		assert code==original_code(level,progress),(level,progress,code)
		n.act('BlueSpheres_DecodeCode',regs={UC_M68K_REG_D0:hi,UC_M68K_REG_D1:lo})
		assert n.cpu.reg_read(UC_M68K_REG_D0)==level and n.cpu.reg_read(UC_M68K_REG_D1)==progress
		n.act('BlueSpheres_CodeToDigits',regs={UC_M68K_REG_D0:hi,UC_M68K_REG_D1:lo,UC_M68K_REG_A0:base})
		assert bytes(n.cpu.mem_read(base,12))==bytes(map(int,f'{code:012d}'))
		n.act('BlueSpheres_DigitsToCode',regs={UC_M68K_REG_A0:base})
		assert n.cpu.reg_read(UC_M68K_REG_D0)==hi and n.cpu.reg_read(UC_M68K_REG_D1)==lo
		# Flip one stored checksum bit, leaving the level intact.
		n.act('BlueSpheres_DecodeCode',regs={UC_M68K_REG_D0:hi^1,UC_M68K_REG_D1:lo})
		assert n.cpu.reg_read(UC_M68K_REG_D0)==0xffffffff
n.cpu.mem_write(base,bytes([10])+bytes(11))
n.act('BlueSpheres_DigitsToCode',regs={UC_M68K_REG_A0:base})
assert n.cpu.reg_read(UC_M68K_REG_D0)==0xffffffff

# Campaign stage policy, independent award, and canonical success history.
# Stage order is S3&K; persistent IDs and results art are S1-style.
order = (3,1,2,0,5,4,6)
n.write('v_bsph_entry',0)
n.write('v_bsph_campaign_policy',s['BSph_CampaignOfficial'])
for stage, color in enumerate(order):
	n.write('v_emeralds',stage)
	n.cpu.mem_write(s['v_emldlist']&0xFFFFFF,bytes(order[:stage])+bytes(7-stage))
	reset(bytearray(1024))
	call('ChooseStage')
	assert n.cpu.reg_read(UC_M68K_REG_D0)==stage and get('Reward',1)==stage+1
	call('DisplayEmerald')
	assert n.cpu.reg_read(UC_M68K_REG_D0)==stage
	put('Cleared',255,1)
	call('Award')
	assert n.read('v_emeralds')==stage+1
	assert n.cpu.mem_read((s['v_emldlist']&0xFFFFFF)+stage,1)==bytes([color])
	call('Award')
	assert n.read('v_emeralds')==stage+1
# Both stage families consult the same inventory. Exercise every ownership
# subset and every rotating-stage cursor, using the real selector but stopping
# before the unrelated layout decompression/VRAM setup.
load_data = s['S1SS_LoadData']
original = bytes(n.cpu.mem_read(load_data,2))
n.cpu.mem_write(load_data,b'\x4e\x75')  # RTS at the layout-load boundary
try:
	for mask in range(1<<7):
		owned = [color for color in range(7) if mask & (1<<color)]
		n.write('v_emeralds',len(owned))
		n.cpu.mem_write(s['v_emldlist']&0xFFFFFF,bytes(owned)+bytes(7-len(owned)))
		reset(bytearray(1024))
		call('ChooseStage')
		expected = next((stage for stage,color in enumerate(order) if color not in owned),7)
		assert get('Reward',1)==(expected+1 if expected<7 else 0), ('Blue Spheres',mask)
		if expected<7:
			assert n.cpu.reg_read(UC_M68K_REG_D0)==expected
		for cursor in range(7):
			n.write('v_lastbonus',cursor)
			n.act('BonusStage_Load')
			expected = next(((cursor+i)%7 for i in range(7) if (cursor+i)%7 not in owned),cursor)
			assert n.cpu.reg_read(UC_M68K_REG_D0)==expected, ('Rotating stage',mask,cursor)
			assert n.read('v_lastbonus')==(expected+1)%7
	# A green emerald earned in Blue Spheres appears in the rotating
	# results screen's fourth (green) slot, not its first (blue) slot.
	n.write('v_emeralds',0)
	reset(bytearray(1024))
	call('ChooseStage')
	put('Cleared',255,1)
	call('Award')
	assert n.read('v_emldlist')==3
	n.act('ChaosEmeralds','v_ssresemeralds')
	assert n.get('v_ssresemeralds','obFrame',2)==3
	assert n.get('v_ssresemeralds','obX',2)==0x150
	assert n.get('v_ssresemeralds','obScreenY',2)==0xE4
	n.write('v_lastbonus',3)
	n.act('BonusStage_Load')
	assert n.cpu.reg_read(UC_M68K_REG_D0)==4
	# Green acquired via the rotating-stage path has the same persistent ID.
	call('ChooseStage')
	assert n.cpu.reg_read(UC_M68K_REG_D0)==1 and get('Reward',1)==2
finally:
	n.cpu.mem_write(load_data,original)
	n.cpu.mem_write(s['v_ssresemeralds']&0xFFFFFF,bytes(s['object_size']))
	n.write('v_lastbonus',0)

n.write('v_bsph_entry',0)
n.write('v_bsph_campaign_policy',s['BSph_CampaignRandom'])
n.write('v_emeralds',2)
n.write('v_emldlist',0)
n.cpu.mem_write((s['v_emldlist']&0xFFFFFF)+1,b'\x03')
n.write('BSph_CompletedCount',0,2)
reset(bytearray(1024))
call('ChooseStage')
assert n.cpu.reg_read(UC_M68K_REG_D0)==14 and get('Reward',1)==2
assert get('StandaloneRules',1)==0
put('StageIndex',14,1)
put('LevelNumber',0x1234567,4)
put('Failed',255,1)
call('Award')
assert n.read('BSph_CompletedCount',2)==0 and n.read('v_emeralds')==2
put('Failed',0,1)
put('Cleared',255,1)
call('DisplayEmerald')
assert n.cpu.reg_read(UC_M68K_REG_D0)==1
call('Award')
assert n.read('BSph_CompletedCount',2)==1 and n.read('BSph_CompletedIDs',4)==0x1234567
assert n.read('v_emeralds')==3 and n.read('v_ss_emerald_collected')==255
assert n.cpu.mem_read((s['v_emldlist']&0xFFFFFF)+2,1)==b'\x01'
call('Award')
assert n.read('BSph_CompletedCount',2)==1 and n.read('v_emeralds')==3
# Force a collision with the first RNG result; the reroll must avoid it.
n.write('BSph_CompletedCount',0,2)
n.write('v_random',0x12345678,4)
call('ChooseRandom')
first=n.cpu.reg_read(UC_M68K_REG_D0)
n.write('BSph_CompletedIDs',first,4)
n.write('BSph_CompletedCount',1,2)
n.write('v_random',0x12345678,4)
call('ChooseRandom')
assert n.cpu.reg_read(UC_M68K_REG_D0)!=first
# All Chaos Emeralds: no reward, no Super stage before Hidden Palace.
n.write('v_emeralds',7)
call('ChooseStage')
assert n.cpu.reg_read(UC_M68K_REG_D0)==14 and get('Reward',1)==0
put('LevelNumber',0x1234567,4)
call('Award')
assert n.read('v_emeralds')==7 and n.read('BSph_CompletedCount',2) in (1,2)
n.write('v_emeralds',2)
n.write('v_bsph_campaign_policy',s['BSph_CampaignOfficial'])
call('ChooseStage')
assert n.cpu.reg_read(UC_M68K_REG_D0)==1 and get('Reward',1)==2
# Level Select chooses only the opener. Both fixed sets use the same Chaos
# colours, and a cleared random opener is retired just like a giant-ring board.
for index in range(15):
	reset(bytearray(1024))
	n.act('NewGame_ResetProgress')
	n.write('v_bsph_entry',s['BSph_EntryLevelSelect'])
	n.write('v_bsph_select',index)
	call('ChooseStage')
	assert n.cpu.reg_read(UC_M68K_REG_D0)==index and get('Reward',1)==index%7+1
	assert n.read('v_bsph_entry')==get('StandaloneRules',1)==0
	put('StageIndex',index,1)
	call('DisplayEmerald')
	assert n.cpu.reg_read(UC_M68K_REG_D0)==index%7 and n.cpu.reg_read(UC_M68K_REG_D1)==0
	put('Cleared',255,1)
	call('Award')
	assert n.read('v_emeralds')==1 and n.read('v_emldlist')==order[index%7]
	assert n.read('BSph_CompletedCount',2)==int(index==14)
	assert n.read('v_bsph_super_mask')==0
	call('ChooseStage')
	assert n.cpu.reg_read(UC_M68K_REG_D0)==int(index%7==0)
	assert get('Reward',1)==1+int(index%7==0)

# The standalone password game keeps its own HUD and progression.
n.act('NewGame_ResetProgress')
n.write('v_bsph_entry',s['BSph_EntryStandalone'])
call('ChooseStage')
assert n.cpu.reg_read(UC_M68K_REG_D0)==14 and get('Reward',1)==0 and get('StandaloneRules',1)
put('StageIndex',14,1)
put('Cleared',255,1)
call('Award')
assert n.read('v_emeralds')==n.read('BSph_CompletedCount',2)==0
n.write('v_bsph_entry',0)
n.write('v_bsph_campaign_policy',s['BSph_CampaignRandom'])

# Original actor-local projection and delayed Tails jump.
reset(bytearray(1024))
n.write('Player_mode',0,2)
put('Rate',0x1000)
call('InitActors')
def actor(field, offset, size=2):
	return int.from_bytes(n.cpu.mem_read(base+s['BSph_'+field]+offset,size),'big')
assert actor('Primary',0x24)==160
assert 150 <= actor('Primary',0x26) <= 190
assert actor('Companion',0x26)>actor('Primary',0x26)
assert actor('Tail',0x26)==actor('Companion',0x26)
initial_y=actor('Primary',0x26)
n.write('v_jpadpress1',s['btnA'])
call('Jump')
n.write('v_jpadpress1',0)
assert get('Jumping',1)==0x80
call('ProjectActors')
assert actor('Primary',0x26)<initial_y
for _ in range(9):
	n.act('BlueSpheres_CompanionTick',regs={UC_M68K_REG_A0:base+s['BSph_Companion']})
assert get('JumpingP2',1)==0x80

# Go through dispatch as well. Only the two partner modes replay a jump.
for mode in range(5):
	reset(bytearray(1024))
	n.write('Player_mode',mode,2)
	put('Rate',0x1000)
	call('InitActors')
	n.write('v_jpadpress1',s['btnA'])
	call('Jump')
	n.write('v_jpadpress1',0)
	for _ in range(9):
		call('UpdateActors')
	assert get('JumpingP2',1)==(0x80 if mode in (0,4) else 0),mode
n.write('Player_mode',0,2)

# All original primary frames use their own art and DPLCs, with no upload
# crossing the adjacent companion bank. Tails retains its separate palette.
for mode in (0,1,3,4):
	reset(bytearray(1024))
	n.write('Player_mode',mode,2)
	call('LoadPalette')
	patch = bytes(n.cpu.mem_read(s['BlueSpheres_KnucklesPalette'],16))
	main = bytes(n.cpu.mem_read(s['BlueSpheres_MainPalette']+16,16))
	assert bytes(n.cpu.mem_read((s['v_palette_fading']&0xFFFFFF)+16,16)) == (patch if mode>=3 else main)
	name = 'Knuckles' if mode>=3 else 'Sonic'
	art = s['BlueSpheres_'+name+'Art']
	plc = s['PLC_SStage'+name]
	mapping = s['Map_SStage'+name+'_']
	sat = s['Sprite_Table']&0xFFFFFF
	for frame in range(1,12):
		n.cpu.mem_write(base+s['BSph_Primary']+0x22,bytes([frame]))
		put('SonicFrame',255,1)
		n.uploads.clear()
		n.act('BlueSpheres_DrawPrimary',regs={UC_M68K_REG_A6:sat,UC_M68K_REG_D7:79})
		record = plc+int.from_bytes(n.cpu.mem_read(plc+2*frame,2),'big',signed=True)
		runs = struct.unpack('>H',n.cpu.mem_read(record,2))[0]
		expected = []
		dest = s['ArtTile_BSph_Sonic']*32
		for run in struct.unpack('>'+str(runs)+'H',n.cpu.mem_read(record+2,2*runs)):
			words = ((run>>12)+1)*16
			expected.append((art+(run&0xFFF)*32,dest,words))
			dest += words*2
		assert [(src,dst&65535,words&65535) for src,dst,words in n.uploads]==expected,(mode,frame)
		assert dest <= s['ArtTile_BSph_Tails']*32
		row = mapping+int.from_bytes(n.cpu.mem_read(mapping+2*frame,2),'big',signed=True)
		pieces = int.from_bytes(n.cpu.mem_read(row,2),'big')
		for i in range(pieces):
			word=int.from_bytes(n.cpu.mem_read(row+2+6*i+2,2),'big')
			assert int.from_bytes(n.cpu.mem_read(sat+i*8+4,2),'big') == (0x8000+s['ArtTile_BSph_Sonic']+word)&65535
n.write('Player_mode',0,2)

# Original fly-away acceleration and queued emerald art / approach.
reset(bytearray(1024))
put('Outcome',1,1)
for before,after in ((0,2),(0x3E,0x41),(0x7E,0x82)):
	put('ClearTimer',before)
	call('ClearStep')
	assert get('ClearTimer')==after,(before,after)
put('ClearTimer',0x100)
put('StageIndex',7,1)
put('Angle',0x4000)
set_cell(16,3)
call('ClearStep')
assert get('Outcome',1)==2 and get('EmeraldTimer',1)==120
assert board()[3*32+8]==13
assert n.read('Kos_modules_left',2)>0
n.write('Kos_modules_left',0,2)
n.write('Kos_module_queue',0,4)
for _ in range(120):
	call('ClearStep')
assert get('Outcome',1)==3 and get('ClearTimer')==0
set_cell(8,3)
call('ClearStep')
assert get('Outcome',1)==4 and get('ExitTimer')==60

# Original two-part GET BLUE SPHERES / PERFECT object state machine.
# Each update advances both independent records once, rendering alone never does.
reset(bytearray(1024))
put('RingsLeft',1)
call('InitMessages')
def msg(side, offset, size=2):
	return int.from_bytes(n.cpu.mem_read(base+s['BSph_Message'+side]+offset,size),'big')
def check_message(offset, frames, visible, timer=None):
	for side, sign, frame in (('Left',-1,frames[0]),('Right',1,frames[1])):
		assert msg(side,0x30)==offset,(side,'offset')
		assert msg(side,0x24)==0x120+sign*offset,(side,'x')
		assert msg(side,0x22,1)==frame,(side,'mapping')
		assert msg(side,0x28,1)==(255 if visible else 0),(side,'visible')
		if timer is not None:
			assert msg(side,0x32)==timer,(side,'timer')
check_message(0,(0,1),True,179)
for _ in range(179):
	call('UpdateMessages')
check_message(0,(0,1),True,0)
assert get('Started',1)==0
for step in range(1,13):
	call('UpdateMessages')
	check_message(step*16,(0,1),True)
	assert get('Started',1)==0
call('UpdateMessages')
check_message(192,(2,3),True)
assert get('Started',1)==get('Advancing',1)==1
call('UpdateMessages')
check_message(192,(2,3),False)
# No periodic respawn when the 16-bit stage clock wraps.
put('Tick',0)
call('UpdateMessages')
check_message(192,(2,3),False)
put('RingsLeft',0)
for step in range(11,-1,-1):
	call('UpdateMessages')
	check_message(step*16,(2,3),True)
check_message(0,(2,3),True,180)
# Verify the exact original sprite pieces, including both arrow tiles and H-flip.
msg_sat=s['Sprite_Table'] & 0xFFFFFF
before=bytes(n.cpu.mem_read(base+s['BSph_MessageLeft'],0x68))
n.act('BlueSpheres_DrawMessages',regs={UC_M68K_REG_A6:msg_sat,UC_M68K_REG_D7:79})
assert n.cpu.reg_read(UC_M68K_REG_A6)&0xFFFFFF==msg_sat+4*8
tiles=[int.from_bytes(n.cpu.mem_read(msg_sat+i*8+4,2),'big') for i in range(4)]
assert tiles==[0xA6F8,0xA57B,0xA583,0xAEF8],tiles
assert bytes(n.cpu.mem_read(base+s['BSph_MessageLeft'],0x68))==before
for _ in range(180):
	call('UpdateMessages')
check_message(0,(2,3),True,0)
for step in range(1,13):
	call('UpdateMessages')
	check_message(step*16,(2,3),True)
call('UpdateMessages')
check_message(192,(2,3),True)
# Already moving backwards/forwards: the intro must not overwrite movement.
reset(bytearray(1024))
put('RingsLeft',1)
put('Velocity',0xF000)
call('InitMessages')
for _ in range(192):
	call('UpdateMessages')
assert get('Started',1)==get('Advancing',1)==0
assert get('Velocity')==0xF000

# Procedural result presentation: actual stage ID, original number layout,
# orbit, pose and PERFECT controller. No new level progression policy.
reset(bytearray(1024))
call('GenerateBoard',12345678)
assert get('LevelNumber',4)==12345678
put('RingsLeft',0)
call('ResultInit')
assert get('ResultWait')==300
assert get('ResultPoseFrame',1)==0
assert get('ResultRadius')==0x4000
assert get('ResultOrbitPhase',1)==1
assert get('ResultAngles',1)==1
coords=bytes(n.cpu.mem_read(base+s['BSph_ResultCoords'],28))
assert struct.unpack_from('>HH',coords)==(0x160,0x100)
digits=bytes(n.cpu.mem_read(base+s['BSph_ResultDigits'],11))
assert digits==bytes([10,10,1,2,3,4,5,6,7,9,11]),digits
xs=struct.unpack('>11H',bytes(n.cpu.mem_read(base+s['BSph_ResultDigitX'],22)))
assert xs[0]==xs[1]==0xFB and xs[2]==0x103 and xs[-1]==0x143,xs
n.write('v_jpadpress1',0)
for _ in range(300):
	call('ResultStep')
assert get('ResultWait')==0 and get('ResultPerfect',1)==0
call('ResultStep')
assert get('ResultPhase',1)==1 and get('ResultPerfect',1)==255 and get('ResultWait')==300
for _ in range(300):
	call('ResultStep')
assert get('ResultExit',1)==0
call('ResultStep')
assert get('ResultExit',1)==255
# Non-perfect allows immediate exit; no auto exit before a button.
reset(bytearray(1024))
put('RingsLeft',1)
call('ResultInit')
n.write('v_jpadpress1',s['btnA'])
call('ResultStep')
assert get('ResultExit',1)==255 and get('ResultPerfect',1)==0
n.write('v_jpadpress1',0)
# Verify local emerald sprites and pose DMA targets rather than S3K's sheet.
reset(bytearray(1024))
put('LevelNumber',0,4)
call('ResultInit')
n.write('v_spritecount',0)
n.uploads.clear()
call('ResultRender')
assert get('ResultPoseCache',1)==0
assert len(n.uploads)==2,n.uploads
assert [x[1]&65535 for x in n.uploads]==[s['ArtTile_BSResult_Pose']*32,s['ArtTile_BSResult_Pose']*32+8*32]
result_sat=s['Sprite_Table'] & 0xFFFFFF
count=n.read('v_spritecount')
tiles=[int.from_bytes(n.cpu.mem_read(result_sat+i*8+4,2),'big') for i in range(count)]
assert tiles[-7:]==[0x4000+s['ArtTile_SS_Results_Emeralds']+4*i if i in (0,1,2,6) else 0x6000+s['ArtTile_SS_Results_Emeralds']+4*i for i in range(7)],tiles
for _ in range(8):
	call('ResultAnimate')
assert get('ResultPoseFrame',1)==2

# Check the actual inline VDP DMA words in the shared and fixed handlers.
# Native fixture captures writes, not hardware DMA timing.
commands=[]
def capture_vdp(cpu, access, address, size, value, unused):
	if size==4:
		commands.extend(((value>>16)&65535,value&65535))
	elif size==2:
		commands.append(value&65535)
def capture_scroll(handler, expected):
	commands.clear()
	start,end=s[handler+'.hscroll'],s[handler+'.hscrollEnd']
	n.cpu.emu_start(start,end,count=100)
	lengths={word>>8:word&255 for word in commands if word>>8 in (0x93,0x94)}
	assert (lengths[0x93]+256*lengths[0x94])*2==expected,(handler,commands)
	assert 0x7000 in commands and 0x83 in commands,(handler,commands)
	return tuple(commands)
hook=n.cpu.hook_add(UC_HOOK_MEM_WRITE,capture_vdp,begin=0xC00004,end=0xC00007)
for mode,expected,command in ((0,4,0x94009302),(2,0x364,0x940193B2),(3,0x380,0x940193C0)):
	n.write('HScroll_Mode',mode)
	n.write('HScroll_DMACommand',command,4)
	dynamic=capture_scroll('Do_ControllerPal',expected)
	if mode==0:
		plane=dynamic
# The fixed plane path must ignore even the last (line-mode) cached command.
assert capture_scroll('BlueSpheres_VBlank',4)==plane
n.cpu.hook_del(hook)

# Render dense boards through all turn and straight perspective phases.
sat=s['Sprite_Table'] & 0xFFFFFF
for i in (0,7):
	call('LoadBoard',i)
	n.cpu.mem_write(base+s['BSph_ExtraSprites'],bytes(n.cpu.mem_read(s['BlueSpheres_SpriteTypes'],14*8)))
	for angle in range(0,256,8):
		put('Angle',angle<<8)
		for step in range(0,256,32):
			put('X',0x1000+step)
			put('Y',0x1000+step)
			n.write('v_spritecount',0)
			call('DrawBoard')
			assert get('AnimFrame')<23
			end=n.cpu.reg_read(UC_M68K_REG_A6)&0xFFFFFF
			assert sat<=end<=sat+80*8 and (end-sat)%8==0

print(f'Blue Spheres: 14 fixed boards, {len(levels)} generated boards, contact animation, loop conversion, actor projection, clear sequence, intro/PERFECT message objects, procedural congratulations scene, three DMA spans and 512 perspective frames passed.')
