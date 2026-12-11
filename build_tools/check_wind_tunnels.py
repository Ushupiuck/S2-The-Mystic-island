"""Native regression for the assembled current engine.

Inject regions into the mapped ROM index, never enable a real level's
placeholder coordinates. Use real bounds/movement and isolate terrain
collision with RTS stubs: this is not a terrain-layout/emulator test.
"""
import struct
from native_test_core import Native, UC_M68K_REG_D0, UC_M68K_REG_D4, UC_M68K_REG_D6

m = Native()
s = m.s
m.start()
p1, p2 = 'v_player', 'v_player2'
m.put(p1, 'character_id', 0)
m.put(p2, 'character_id', s['CharacterID_Tails'])
m.write('Camera_Max_X_pos', 0x1000, 2)
m.write('Camera_Max_Y_pos', 0x1000, 2)
m.write('Camera_Max_Y_pos_target', 0x1000, 2)
for name in ('Sonic_DoLevelCollision', 'Tails_DoLevelCollision'):
    m.cpu.mem_write(s[name], b'\x4e\x75')

def act(obj=p1, held=0):
    m.act('WindTunnel_Player', obj, regs={UC_M68K_REG_D6: held})
    return m.cpu.reg_read(UC_M68K_REG_D0) & 255

def pos(obj, x, y):
    m.put(obj, 'obX', x << 16, 4)
    m.put(obj, 'obY', y << 16, 4)

def checkpos(obj, x, y):
    assert m.get(obj, 'obX', 4) == x, (obj, 'X', hex(m.get(obj, 'obX', 4)), hex(x))
    assert m.get(obj, 'obY', 4) == y, (obj, 'Y', hex(m.get(obj, 'obY', 4)), hex(y))

# Every real act defaults to a zero-count list. Don't accidentally activate
# any of the old filler regions when the engine is linked into player updates.
for zone in range(s['LevelCount']):
    for act_id in range(s['ActsPerZone']):
        m.write('Current_ZoneAndAct', (zone << 8) | act_id, 2)
        m.act('WindTunnel_FindRegion', p1)
        assert m.cpu.reg_read(UC_M68K_REG_D0) == 0, (zone, act_id)
assert s['WindTunnel_Index_End'] - s['WindTunnel_Index'] == 128
assert s['wt_size'] == 14

index = s['WindTunnel_Index']
# Use unused entries at the end of the table as a test-only ROM data buffer.
fixture = index + 96
m.cpu.mem_write(index + 2 * (4 * 1 + 2), struct.pack('>h', fixture - index))
m.cpu.mem_write(fixture, struct.pack('>H4HhhH4HhhH', 2,
    600, 80, 640, 160, 0x180, -0x80, 0,
    640, 80, 700, 160, -0x80, 0x240, 1))
m.write('Current_ZoneAndAct', 0x0102, 2)
pos(p1, 600, 116)
pos(p2, 650, 116)
m.put(p1, 'double_jump_flag', 1)
m.put(p2, 'double_jump_flag', 1)

assert act(p1, s['btnDn']) == 1
checkpos(p1, (601 << 16) + 0x8000, (116 << 16) + 0x8000)
assert m.get(p1, 'obVelX', 2) == 0x180
assert m.get(p1, 'obVelY', 2) == 0x80
assert m.get(p1, 'double_jump_flag') == 0
assert m.read('f_wtunnelmode') == 1
assert act(p2, s['btnL']) == 1
checkpos(p2, (648 << 16) + 0x8000, (118 << 16) + 0x4000)
assert m.get(p2, 'double_jump_flag') == 0
assert m.read('f_wtunnelmode') == 3

# Exclusive upper bound, no state leakage between actors.
pos(p1, 700, 116)
assert act(p1) == 0
assert m.read('f_wtunnelmode') == 2
checkpos(p1, 700 << 16, 116 << 16)
pos(p1, 640, 116)
assert act(p1) == 1
checkpos(p1, (639 << 16) + 0x8000, (118 << 16) + 0x4000)

# A shared gate inhibits both, while P2's own flag only inhibits P2.
pos(p1, 600, 116)
pos(p2, 650, 116)
m.write('f_wtunnelallow_p2', 1)
assert act(p2) == 0
assert m.read('f_wtunnelmode') == 1
assert act(p1) == 1
m.write('f_wtunnelallow_p2', 0)
m.write('f_wtunnelallow', 1)
assert act(p1) == 0 and act(p2) == 0
assert m.read('f_wtunnelmode') == 0
m.write('f_wtunnelallow', 0)

# Scripted ownership and carrying take priority.
m.put(p1, 'obControl', 1)
before = m.get(p1, 'obX', 4)
assert act(p1) == 0 and m.get(p1, 'obX', 4) == before
m.put(p1, 'obControl', 0)
m.write('Flying_carrying_Sonic_flag', 1)
assert act(p2) == 0
m.write('Flying_carrying_Sonic_flag', 0)

# S1 suction and disabled steering are independent flags.
m.cpu.mem_write(fixture + 2 + 12, struct.pack('>H', 2 | 8))
pos(p1, 600, 116)
assert act(p1, s['btnUp']) == 1
checkpos(p1, (601 << 16) + 0x8000, (117 << 16) + 0x8000)

# Standalone Tails uses the primary bit, not the character's identity.
m.put(p1, 'character_id', s['CharacterID_Tails'])
m.write('Player_mode', s['PlayerMode_Tails'], 2)
pos(p1, 600, 116)
assert act(p1) == 1 and m.read('f_wtunnelmode') == 1

# Wrong act has no data, even at a matching coordinate.
m.write('Current_ZoneAndAct', 0x0101, 2)
pos(p1, 600, 116)
assert act(p1) == 0 and m.read('f_wtunnelmode') == 0
# Directional entrance suction: use a larger region to test the boundary
# of the 128-pixel entrance band in all four orientations, including ties.
m.write('Current_ZoneAndAct', 0x0102, 2)
m.put(p1, 'character_id', 0)
m.write('Player_mode', s['PlayerMode_Sonic'], 2)

def region(vx, vy, flags):
    m.cpu.mem_write(fixture, struct.pack('>H4HhhH', 1,
        400, 400, 700, 700, vx, vy, flags))

def direction_case(vx, vy, flags, x, y, dx, dy, held=0, facing=None):
    region(vx, vy, flags)
    pos(p1, x, y)
    if facing is not None:
        m.put(p1, 'obStatus', facing)
    before = m.get(p1, 'obStatus') & 1
    assert act(p1, held) == 1
    checkpos(p1, (x << 16) + dx * 256, (y << 16) + dy * 256)
    assert m.get(p1, 'obStatus') & 1 == (int(dx < 0) if dx else before)

# Signed X flow and both ends of the upstream band (max is exclusive).
for x, active in ((400, True), (527, True), (528, False), (699, False)):
    direction_case(0x400, 0, 2|8, x, 550, 0x400, 0x200 if active else 0, facing=1)
for x, active in ((699, True), (572, True), (571, False), (400, False)):
    direction_case(-0x400, 0, 4|8, x, 550, -0x400, -0x200 if active else 0, facing=0)
# Y-dominant flow: suction is transverse X, positive or negative.
for y, active in ((400, True), (527, True), (528, False), (699, False)):
    direction_case(0, 0x400, 2|8, 550, y, 0x200 if active else 0, 0x400, facing=1)
for y, active in ((699, True), (572, True), (571, False), (400, False)):
    direction_case(0, -0x400, 4|8, 550, y, -0x200 if active else 0, -0x400, facing=0)
# Equal magnitudes select X; a stronger Y component selects Y.
direction_case(-0x400, -0x400, 2|8, 699, 550, -0x400, -0x200)
direction_case(0x80, -0x400, 2|8, 550, 699, 0x280, -0x400)
direction_case(0, 0, 2|8, 400, 400, 0, 0, facing=1)
# Facing follows steering, including reversal/cancellation of weak flow.
direction_case(0x80, 0x400, 1, 550, 550, -0x80, 0x400, held=s['btnL'], facing=0)
direction_case(-0x80, 0x400, 1, 550, 550, 0x80, 0x400, held=s['btnR'], facing=1)
direction_case(0x100, 0x400, 1, 550, 550, 0, 0x400, held=s['btnL'], facing=1)
direction_case(0, -0x400, 1, 550, 550, 0, -0x400, facing=0)
# CD-style controls use the engine's existing 16 bit-0 switch channels.
enable, reverse, invert, both = 0x10, 0x20, 0x40, 0x80
channel = 15 << 8
def switch(state):
    m.cpu.mem_write((s['f_switch'] + 15) & 0xffffff, bytes([state]))

switch(0)
region(0x400, 0, enable|channel)
pos(p1, 550, 550)
assert act(p1) == 0
checkpos(p1, 550 << 16, 550 << 16)
switch(0x80) # unrelated flag bits must not activate a bit-0 channel
assert act(p1) == 0
switch(1)
direction_case(0x400, 0, enable|channel, 550, 550, 0x400, 0)
pos(p2, 550, 550)
assert act(p2) == 1
assert m.read('f_wtunnelmode') == 3
switch(0)
assert act(p1) == 0 and act(p2) == 0
assert m.read('f_wtunnelmode') == 0
direction_case(0x400, 0, enable|invert|channel, 550, 550, 0x400, 0)
switch(1)
assert act(p1) == 0

# Complementary currents can occupy exactly the same rectangle.
m.cpu.mem_write(fixture, struct.pack('>H4HhhH4HhhH', 2,
    400, 400, 700, 700, 0x400, 0, enable|channel,
    400, 400, 700, 700, -0x400, 0, enable|invert|channel))
for state, dx in ((0, -0x400), (1, 0x400), (0, -0x400)):
    switch(state)
    pos(p1, 550, 550)
    assert act(p1) == 1
    checkpos(p1, (550 << 16) + dx*256, 550 << 16)

# Reversal affects both components, upstream suction, facing and lookup
# output used by bubbles. No mutation of the ROM vectors.
for state, dx, dy in ((0, 0x400, -0x180), (1, -0x400, 0x180)):
    switch(state)
    direction_case(0x400, -0x180, reverse|channel, 550, 550, dx, dy)
    m.act('WindTunnel_FindRegion', p1)
    assert m.cpu.reg_read(UC_M68K_REG_D0) == 1
    assert m.cpu.reg_read(UC_M68K_REG_D4) == ((dx & 65535) << 16 | (dy & 65535))
switch(1)
direction_case(0x400, 0, reverse|channel|2, 699, 550, -0x400, 0x200)
direction_case(0x400, 0, reverse|channel|2, 400, 550, -0x400, 0)
direction_case(0, -0x400, reverse|channel|4, 550, 400, -0x200, 0x400)
switch(0)
direction_case(0x400, 0, reverse|invert|channel, 550, 550, -0x400, 0)

# Both axes (CD), including cancellation and explicit no-steering override.
direction_case(0x400, -0x400, both, 550, 550, 0x300, -0x300,
               held=s['btnL']|s['btnDn'])
direction_case(0x400, -0x400, both|8, 550, 550, 0x400, -0x400,
               held=s['btnL']|s['btnDn'])
direction_case(0x400, -0x400, both, 550, 550, 0x400, -0x400,
               held=s['btnL']|s['btnR']|s['btnUp']|s['btnDn'])
# Real AF button producer, isolating contact detection and drawing only.
# Scripted rider flags represent fresh contact/release from either actor.
for name in ('SolidObject', 'RememberState'):
    m.cpu.mem_write(s[name], b'\x4e\x75')
button, momentary = s['v_lvlobjspace'], s['v_lvlobjspace'] + s['object_size']
for obj, subtype in ((button, 0x10f), (momentary, 0x0f)):
    m.put(obj, 'code', s['SMZ_Button'], 4)
    m.put(obj, 'obRoutine', 2)
    m.put(obj, 'obSubtype', subtype, 2)
    m.put(obj, 'obFrame', 0)
    m.put(obj, 'Mount_parent', 0, 2)
count = (s['f_switch_count'] + 15) & 0xffffff
def press(obj, status):
    m.put(obj, 'obStatus', status)
    m.act('SMZ_Button_Behavior', obj)
def channel_state():
    return m.cpu.mem_read((s['f_switch'] + 15) & 0xffffff, 1)[0]
switch(0)
m.cpu.mem_write(count, b'\0')
region(0x400, 0, reverse|channel)
press(button, 8)
assert channel_state() == 0x21 and m.cpu.mem_read(count, 1) == b'\0'
for status in (8, 24, 16, 0):
    press(button, status)
    assert channel_state() == 0x21
pos(p1, 550, 550)
assert act(p1) == 1
checkpos(p1, (546 << 16), 550 << 16)
press(button, 16)
assert channel_state() == 0
press(button, 0)
pos(p1, 550, 550)
assert act(p1) == 1
checkpos(p1, (554 << 16), 550 << 16)
# A momentary hold and latch share a channel without clearing each other.
press(button, 8)
press(button, 0)
press(momentary, 8)
assert channel_state() == 0x21 and m.cpu.mem_read(count, 1) == b'\1'
press(momentary, 0)
assert channel_state() == 0x21 and m.cpu.mem_read(count, 1) == b'\0'
press(momentary, 16)
press(button, 16)
assert channel_state() == 1 and m.cpu.mem_read(count, 1) == b'\1'
press(button, 0)
press(momentary, 0)
assert channel_state() == 0 and m.cpu.mem_read(count, 1) == b'\0'
print('Current engine: signed motion, suction, independent players, switch activation/reversal, overlapping regions, both-axis steering and AF toggle edges passed.')
