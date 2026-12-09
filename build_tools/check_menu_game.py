"""Drive the actual title/Options/password menu and procedural stage with joypad input."""
import argparse
from pathlib import Path
from genesis_test_core import Genesis
from check_blue_spheres_game import await_playable

p = argparse.ArgumentParser()
for name in ('core', 'rom', 'listing', 'output'):
    p.add_argument('--'+name, type=Path, required=True)
a = p.parse_args()
g = Genesis(a.core, a.rom, a.listing, a.output)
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
    assert '*1 PLAYER*' in line(22,12,16,s['ArtTile_Title_MenuFont'])
    assert 'OPTIONS' in line(23,12,16,s['ArtTile_Title_MenuFont'])
    g.video.save(a.output/'title-selector.png')
    press(5) # Down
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
    assert not g.read('v_errortype')
    print('Live title, three Options fields, difficulty, A shortcut, password edit and standalone board passed.')
finally:
    g.close()
