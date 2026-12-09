from native_test_core import Native, UC_M68K_REG_D0, UC_M68K_REG_D1, UC_M68K_REG_D2, UC_M68K_REG_A6

m = Native()
s = m.s
m.start()
for difficulty in range(3):
    m.act('MenuScreen_SetDifficulty', regs={UC_M68K_REG_D0: difficulty})
    assert m.read('Game_difficulty', 2) == difficulty
    assert m.read('v_bsph_campaign_policy') == (s['BSph_CampaignRandom'] if difficulty == 2 else s['BSph_CampaignOfficial'])
    m.write('v_bsph_entry', 0)
    m.write('v_emeralds', 0)
    m.act('BlueSpheres_ChooseStage')
    assert m.cpu.reg_read(UC_M68K_REG_D0) == (14 if difficulty == 2 else 0)
m.act('MenuScreen_SetDifficulty', regs={UC_M68K_REG_D0: 1})
m.write('v_emeralds', 7)
seen = set()
for seed in range(1, 65):
    m.write('v_random', seed*0x1234567 & 0xffffffff, 4)
    m.act('BlueSpheres_ChooseStage')
    seen.add(m.cpu.reg_read(UC_M68K_REG_D0))
assert seen <= set(range(14)) and any(index >= 7 for index in seen)
for value in range(3):
    for bit, step in ((s['btnL'], -1), (s['btnR'], 1)):
        m.act('MenuScreen_AdjustValue', regs={UC_M68K_REG_D0: value, UC_M68K_REG_D1: bit, UC_M68K_REG_D2: 2})
        assert m.cpu.reg_read(UC_M68K_REG_D0) & 0xffff == (value + step) % 3
m.write('v_levselsound', 0x17a, 2)
m.act('MenuScreen_AdjustSound', regs={UC_M68K_REG_D1: s['btnA']})
assert m.read('v_levselsound', 2) == (0x18a % s['SoundTest_IDCount'])
m.write('v_bsph_entry', s['BSph_EntryStandalone'])
m.write('BSph_StandaloneLevel', 123456, 4)
m.act('BlueSpheres_ChooseStage')
assert m.cpu.reg_read(UC_M68K_REG_D0) == 14
m.act('BlueSpheres_ChooseRandom')
assert m.cpu.reg_read(UC_M68K_REG_D0) == 123456
for failed, cleared, rings, progress, gain in ((0,1,5,1,1),(0,1,0,1,10),(1,1,0,1,0),(0,0,0,1,0),(0,1,0,0,0)):
    m.write('BSph_StandaloneLevel', 0x7ffffff, 4)
    m.write('BSph_StandaloneProgress', progress)
    for field,value,size in (('Failed',failed,1),('Cleared',cleared,1),('RingsLeft',rings,2)):
        m.cpu.mem_write((s['BSph_State']+s['BSph_'+field])&0xffffff, value.to_bytes(size,'big'))
    m.act('BlueSpheres_AdvanceStandalone')
    assert m.read('BSph_StandaloneLevel', 4) == (0x7ffffff+gain)&0x7ffffff
print('Menu difficulty, wrapping, A shortcut, standalone stage selection and progression passed.')
