"""Exercise the assembled Blue Spheres board and perspective code.

This is a CPU fixture, not an emulator/VDP timing test.
"""
from pathlib import Path
import random
import struct
from native_test_core import Native, UC_M68K_REG_A6, UC_M68K_REG_D0, UC_M68K_REG_D1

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

print(f'Blue Spheres: 14 fixed boards, {len(levels)} generated boards, contacts, loop conversion and 512 perspective frames passed.')
