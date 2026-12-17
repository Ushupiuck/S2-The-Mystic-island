"""Drive the actual title/Options/password menu and procedural stage with joypad input."""
import argparse
from pathlib import Path
from genesis_test_core import Genesis
from check_blue_spheres_game import await_playable, check_results_loader

p = argparse.ArgumentParser()
for name in ('core', 'rom', 'listing', 'output'):
    p.add_argument('--'+name, type=Path, required=True)
a = p.parse_args()
# Same Mode 1 identification fixture used by the existing stage tests.
bios = a.output/'identification-fixture'
bios.mkdir(parents=True, exist_ok=True)
data = bytearray(0x20000)
data[0x100:0x104] = b'SEGA'
for region in 'UEJ':
    (bios/f'bios_CD_{region}.bin').write_bytes(data)
g = Genesis(a.core, a.rom, a.listing, a.output, system_directory=bios)
s = g.s
def press(button, settle=4):
    g.buttons = {button}
    g.run(2)
    g.buttons = set()
    g.run(settle)
def word(addr):
    return (g.vram[addr^1] << 8) | g.vram[(addr+1)^1]
def line(row, col, width, font):
    vals = [word(s['vram_fg']+128*row+2*(col+i))&0x7ff for i in range(width)]
    return ''.join(chr(32+v-font) if font <= v < font+96 else ' ' for v in vals)
try:
    for _ in range(1800):
        g.run()
        if g.title_ready():
            break
    else:
        raise AssertionError('Title did not initialize')
    assert g.read('Game_difficulty',2) == 1
    assert g.read('v_bsph_campaign_policy') == s['BSph_CampaignOfficial']
    intro = g.get('v_titlesonic','code')
    press(3)
    assert g.get('v_titlesonic','code') == intro, 'Selector rebuilt title'
    title_font = s['ArtTile_Title_MenuFont']
    play_row = s['TitleMenu_PlayTitleRow']
    options_row = s['TitleMenu_OptionsTitleRow']
    debug_row = s['TitleMenu_DebugTitleRow']
    def title_line(row):
        return line(row,12,16,title_font).strip()
    def expect_normal(selection):
        assert title_line(play_row) == ('* 1 PLAYER *' if selection == 0 else '1 PLAYER')
        assert title_line(options_row) == ('* OPTIONS *' if selection == 1 else 'OPTIONS')
        assert title_line(debug_row) == ''
        for y in range(options_row*8, options_row*8+8):
            assert g.read(s['v_hscrolltablebuffer']+y*4,2) == 4
    def expect_debug():
        assert g.read('Player_option',2) == s['TitleMenu_LevelSelect']
        assert title_line(play_row) == ''
        assert title_line(options_row) == ''
        assert title_line(debug_row) == '* LEVEL SELECT *'
        for y in range(debug_row*8, debug_row*8+8):
            assert g.read(s['v_hscrolltablebuffer']+y*4,2) == 0
    expect_normal(0)
    press(4) # No cheat: Up wraps directly to Options.
    expect_normal(1)
    press(5)
    expect_normal(0)
    g.write('f_levselcheat',1)
    expect_normal(0) # Unlocking does not make the third entry visible.
    press(4)
    expect_debug()
    g.video.save(a.output/'title-level-select.png')
    press(5)
    expect_normal(0)
    press(5)
    expect_normal(1)
    g.video.save(a.output/'title-selector.png')
    press(5)
    expect_debug()
    press(4)
    expect_normal(1)
    press(3,100)
    assert g.read('Player_option',2) == s['Options_Difficulty']
    font = s['ArtTile_LevelSelect_MenuFont']
    assert 'DIFFICULTY' in line(4,8,24,font)
    assert 'BLUE SPHERES' in line(12,8,24,font)
    assert 'SOUND TEST' in line(18,8,24,font)
    g.video.save(a.output/'options.png')
    press(6) # Left
    assert g.read('Game_difficulty',2) == 0
    press(7) # Right
    assert g.read('Game_difficulty',2) == 1
    press(7)
    assert g.read('Game_difficulty',2) == 2
    assert g.read('v_bsph_campaign_policy') == s['BSph_CampaignRandom']
    press(5)
    press(5)
    assert g.read('Player_option',2) == s['Options_SoundTest']
    old = g.read('v_levselsound',2)
    press(1) # A, not playback
    assert g.read('v_levselsound',2) == (old+16)%s['SoundTest_IDCount']
    press(4) # Up to Blue Spheres
    press(3,100)
    assert 'GET BLUE SPHERES!' in line(5,0,40,font)
    assert g.read('BSph_StandaloneLevel',4) == 0
    g.video.save(a.output/'blue-spheres-menu.png')
    press(1)
    assert g.read('Player_option',2) == 1
    press(7)
    assert g.read('BSph_CodeCursor') == 1
    press(0) # B cancels editing
    assert g.read('Player_option',2) == 0
    press(3)
    await_playable(g,14)
    assert g.read('v_bsph_entry') == s['BSph_EntryStandalone']
    assert g.read(s['BSph_State']+s['BSph_LevelNumber'],4) == 0
    g.video.save(a.output/'standalone-playable.png')
    assert g.read(s['BSph_State']+s['BSph_StandaloneRules'])
    check_results_loader(g, a.rom.read_bytes())
    assert not g.read('v_errortype')
    print('Live title, three Options fields, difficulty, A shortcut, password edit and standalone board passed.')
finally:
    g.close()
