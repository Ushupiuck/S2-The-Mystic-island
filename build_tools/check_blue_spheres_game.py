#!/usr/bin/env python3
"""Full Blue Spheres scene entry through the real Level Select in Mode 1.

No loader, VDP, CD or fade routine is stubbed. On failure retain CPU/scene
state and screenshots rather than accepting an active mode as proof of play.
"""
import argparse
import ctypes as C
import json
import struct
from pathlib import Path

from genesis_test_core import Genesis
from convert_s1_ss_background import kosinski_plus_decode


def check_asset_generators():
    """Regenerate in isolation, with no retired import archives available."""
    import tempfile
    import shutil
    import convert_s1_ss_background as bg
    import build_special_results_art as results
    import build_hud_art as hud

    root = Path(__file__).resolve().parents[1]
    inputs = (
        'tilemaps/BS Background 1.eni',
        'tilemaps/BS Background 2.eni',
        'art/Bonus & Special Stage/Bonus Clouds.kospm',
        'art/Bonus & Special Stage/Bonus BG Transition.kospm',
        'art/uncompressed/S1 Special Stage BG Animation.bin',
        'art/uncompressed/Results emeralds.unc',
        'palette/SonicAndTails.bin',
        'art/kosinski/level/Menu Font.unc',
        'art/moduled kosinski/Mini Sonic Continue.kospm',
        'art/moduled kosinski/Mini Tails continue.kospm',
    )
    outputs = (
        'mappings/16x16/S1 Special Stage BG.kosp',
        'mappings/128x128/S1 Special Stage BG.kosp',
        'level/layout/S1 Special Stage BG.bin',
        'palette/Special Stage Results.bin',
        'mappings/sprite/SSR Emeralds.bin',
        'art/moduled kosinski/Results emeralds.kospm',
        'art/uncompressed/Results continue Sonic.unc',
        'art/uncompressed/Results continue Tails.unc',
        'art/moduled kosinski/Results continue Sonic.kospm',
        'art/moduled kosinski/Results continue Tails.kospm',
    )
    with tempfile.TemporaryDirectory() as tmp:
        dest = Path(tmp)
        for name in inputs + outputs:
            (dest/name).parent.mkdir(parents=True, exist_ok=True)
        for name in inputs:
            shutil.copyfile(root/name, dest/name)
        old_bg, old_results, old_hud = bg.ROOT, results.ROOT, hud.ROOT
        try:
            bg.ROOT = results.ROOT = hud.ROOT = dest
            bg.convert()
            results.main()
        finally:
            bg.ROOT, results.ROOT, hud.ROOT = old_bg, old_results, old_hud
        for name in inputs:
            assert (dest/name).read_bytes() == (root/name).read_bytes(), name
        for name in outputs:
            if name.endswith('.kospm'):
                assert bg.moduled_art(dest/name) == bg.moduled_art(root/name), name
            elif name.endswith('.kosp'):
                assert kosinski_plus_decode((dest/name).read_bytes())[0] == kosinski_plus_decode((root/name).read_bytes())[0], name
            else:
                assert (dest/name).read_bytes() == (root/name).read_bytes(), name
        print('Special-stage generators reproduce assets without legacy inputs', flush=True)


def snapshot(g):
    state = g.s['BSph_State']
    pc = g.core.m68k_get_reg(16) & 0xffffff
    labels = [(value, name) for name, value in g.s.items()
              if 0x200 <= value <= pc and value < 0x400000]
    location = max(labels, default=(0, '?'))
    return {
        'frame': g.frame, 'pc': hex(pc),
        'near': location[1] + '+' + hex(pc-location[0]),
        'sp': hex(g.core.m68k_get_reg(15)),
        'mode': hex(g.read('v_gamemode', 2)),
        'vint': hex(g.read('v_vbla_routine', 2)),
        'vint_count': g.read('Vint_runcount', 4),
        'vint_pending': g.read('v_vbla_counter'),
        'cd_status': g.read('MCD_status'),
        'cd_pending': g.read('MCD_TerrainPending', 2),
        'dma_pending': g.read('MCD_dma_pending'),
        'stage': g.read(state+g.s['BSph_StageIndex']),
        'fade': g.read(state+g.s['BSph_Fade']),
        'tick': g.read(state+g.s['BSph_Tick'], 2),
        'started': g.read(state+g.s['BSph_Started']),
        'blue': g.read(state+g.s['BSph_BlueLeft'], 2),
    }


def await_playable(g, index, timeout=1200):
    """Require actual main-loop progress, completed fade and a rendered scene."""
    trace = []
    state = g.s['BSph_State']
    for step in range(timeout):
        g.run()
        if step % 60 == 0:
            row = snapshot(g)
            trace.append(row)
            print(row, flush=True)
        if (g.read('v_gamemode', 2) == g.s['BlueSpheres']
                and g.read('v_vbla_routine', 2) == g.s['Vint_BlueSpheres']
                and not g.read(state+g.s['BSph_Fade'])
                and g.read(state+g.s['BSph_Tick'], 2) >= 210
                and g.read(state+g.s['BSph_Started'])):
            assert g.read(state+g.s['BSph_StageIndex']) == index
            assert g.read(state+g.s['BSph_BlueLeft'], 2) > 0
            assert g.video is not None
            assert len(g.video.getcolors(32768) or []) > 8, 'Flat/blank stage image'
            print('Playable Blue Spheres:', snapshot(g), flush=True)
            return
    row = snapshot(g)
    trace.append(row)
    g.output.joinpath('blue-spheres-stall.json').write_text(json.dumps(trace, indent=2)+'\n')
    g.output.joinpath('blue-spheres-stall.state').write_bytes(bytes(g.save()))
    if g.video is not None:
        g.video.save(g.output/'blue-spheres-stall.png')
    raise AssertionError(('Blue Spheres did not become playable', row))


def check_actor_sprite_order(g):
    """Check linked hardware SAT order, not the unrelated tile priority bit."""
    expected = {
        0: ['tail', 'tails', 'sonic'],
        g.s['PlayerMode_Sonic']: ['sonic'],
        g.s['PlayerMode_Tails']: ['tail', 'tails'],
        g.s['PlayerMode_Knuckles']: ['sonic'],  # shared primary art bank
        g.s['PlayerMode_KnucklesAndTails']: ['tail', 'tails', 'sonic'],
        g.s['PlayerMode_TailsAndTails']: ['tail', 'primary_tail', 'tails', 'sonic'],
    }[g.read('Player_mode', 2)]
    base = g.s['vram_sprites']
    tail = g.s['ArtTile_BSph_TailsTail']
    sonic = g.s['ArtTile_BSph_Sonic']
    tails = g.s['ArtTile_BSph_Tails']
    dual = g.read('Player_mode', 2) == g.s['PlayerMode_TailsAndTails']
    primary_tail = g.s['ArtTile_BSph_PrimaryTail']
    for _ in range(12):
        g.run()
        order = []
        visited = set()
        link = 0
        while True:
            assert link not in visited and link < g.s['Sprite_Table_Max']
            visited.add(link)
            pos = base + link * 8
            tile = ((g.vram[(pos+4)^1] << 8) | g.vram[(pos+5)^1]) & 0x7ff
            name = ('tails' if tails <= tile else
                    'sonic' if sonic <= tile else
                    'tail' if tail <= tile else
                    'primary_tail' if dual and primary_tail <= tile < primary_tail+9 else None)
            if name is not None and (not order or order[-1] != name):
                order.append(name)
            link = g.vram[(pos+3)^1] & 0x7f
            if not link:
                break
        assert order == expected, (order, expected)
    print('Blue Spheres hardware SAT order:', expected, flush=True)


def check_dual_fox_art(g, rom):
    """Use independently phased tails; verify both actual VRAM banks."""
    s = g.s
    state = s['BSph_State']
    records = ('BSph_Tail', 'BSph_PrimaryTail')
    caches = ('BSph_TailFrame', 'BSph_PrimaryTailFrame')
    banks = ('ArtTile_BSph_TailsTail', 'ArtTile_BSph_PrimaryTail')
    table = s['PLC_SStageTailstails']
    art = s['BlueSpheres_TailArt']
    def cue(frame):
        at = table+int.from_bytes(rom[table+frame*2:table+frame*2+2], 'big')
        count = int.from_bytes(rom[at:at+2], 'big')
        raw = bytearray()
        for i in range(count):
            word = int.from_bytes(rom[at+2+i*2:at+4+i*2], 'big')
            start = art+(word&0xfff)*32
            raw.extend(rom[start:start+((word>>12)+1)*32])
        return bytes(raw)
    def frames():
        return tuple(g.read(state+s[name]) for name in caches)
    def match(tile, frame):
        if not 1 <= frame <= 14:
            return False
        expected = cue(frame)
        assert 0 < len(expected) <= 9*32
        start = tile*32
        return bytes(g.vram[(start+i)^1] for i in range(len(expected))) == expected
    assert s[banks[1]]*32 == 0xCE00
    saved = g.save()
    try:
        # Inject a phase offset, independently of the shared stage velocity.
        # A jump can occur at different times; identical source art must not
        # force the two hardware sprites to share animation state.
        g.write(state+s[records[1]]+0x22, 7)
        g.write(state+s[records[1]]+0x20, 0x8000, 2)
        different = False
        for _ in range(24):
            before = frames()
            g.run()
            after = frames()
            assert g.read('v_scrposy_vdp', 2) == 0
            for i, bank in enumerate(banks):
                assert any(match(s[bank], frame) for frame in (before[i], after[i])), (bank, before, after)
            different |= after[0] != after[1]
        assert different, 'The two tails unexpectedly shared animation state'
        g.video.save(g.output/'dual-tails-independent-art.png')
        print('Mode 5: independently phased tail frames in both VRAM banks', flush=True)
    finally:
        g.restore(saved)

def check_archive(g, rom, source, tile, expected_size=None):
    """Compare the complete uploaded bank against the independent host decoder."""
    start = g.s[source]
    size = int.from_bytes(rom[start:start+2], 'big')
    assert size and size % 32 == 0, (source, size)
    if expected_size is not None:
        assert size == expected_size, (source, size)
    raw = bytearray()
    position = start + 2
    while len(raw) < size:
        module, position = kosinski_plus_decode(rom, position)
        assert len(module) == min(0x1000, size-len(raw)), source
        raw.extend(module)
    dest = g.s[tile] * 32
    assert dest + size <= 0x10000, source
    actual = bytes(g.vram[(dest+i)^1] for i in range(size))
    assert actual == raw, (source, 'VRAM differs from reference', hex(dest))
    print(f'{source}: exact VRAM, {size} bytes, {(size+0xfff)//0x1000} modules',
          flush=True)


def check_continue_award(g):
    """Collect the 50th ring through live contact, not a sound-test request."""
    saved = g.save()
    state = g.s['BSph_State']
    def get(field, size=1):
        return g.read(state+g.s['BSph_'+field], size)
    def put(field, value, size=1):
        g.write(state+g.s['BSph_'+field], value, size)
    def zr(name):
        return g.zram[g.s[name]]

    try:
        assert not get('StandaloneRules')
        # A controlled board guarantees the next grounded contact is a ring.
        for i in range(0x400):
            g.write(state+g.s['BSph_Board']+i, 4)
        for i in range(0x100):
            g.write(state+g.s['BSph_Response']+i, 0)
        put('Rings', 49, 2)
        put('RingsLeft', 200, 2)
        put('LifeFlags', 0)
        put('Jumping', 0)
        continues = g.read('v_continues')
        music = zr('zAbsVar.MusicSlot')
        assert music, 'Blue Spheres music not loaded'
        heard = False
        for _ in range(60):
            g.run()
            assert zr('zAbsVar.MusicSlot') == music, '50 rings replaced stage music'
            if (zr('zAbsVar.SFXPriorityVal') == 0x7f
                    and all(zr('zSFX_FM'+str(ch)) & 0x80 for ch in (3, 4, 5))):
                heard = True
            if heard and get('Rings', 2) > 50:
                break
        assert heard, 'Continue award jingle did not activate all three FM tracks'
        assert get('Rings', 2) > 50
        assert g.read('v_continues') == (continues+1) & 0xff
        print('50 rings: one continue, three-channel award jingle, stage music retained',
              flush=True)
        # Hit an actual Blue Spheres bumper while the award is still active.
        for i in range(0x400):
            g.write(state+g.s['BSph_Board']+i, 3)
        for i in range(0x100):
            g.write(state+g.s['BSph_Response']+i, 0)
        put('BumperLock', 0)
        for _ in range(30):
            g.run()
            assert zr('zAbsVar.SFXPriorityVal') == 0x7f
            assert all(zr('zSFX_FM'+str(ch)) & 0x80 for ch in (3, 4, 5))
            if get('BumperLock'):
                break
        else:
            raise AssertionError('No bumper contact during continue award')
        g.run(3)
        assert zr('zAbsVar.SFXPriorityVal') == 0x7f
        assert all(zr('zSFX_FM'+str(ch)) & 0x80 for ch in (3, 4, 5))
        print('Blue Spheres bumper respects the active continue jingle', flush=True)
    finally:
        g.restore(saved)


def check_life_awards(g):
    """Exercise the intentional 100/200-ring Ring Spill reward SFX."""
    saved = g.save()
    state = g.s['BSph_State']
    def put(field, value, size=1):
        g.write(state+g.s['BSph_'+field], value, size)
    def zr(name):
        return g.zram[g.s[name]]

    try:
        for threshold, flags in ((100, 1), (200, 3)):
            g.restore(saved)
            assert not g.read(state+g.s['BSph_StandaloneRules'])
            for i in range(0x400):
                g.write(state+g.s['BSph_Board']+i, 4)
            for i in range(0x100):
                g.write(state+g.s['BSph_Response']+i, 0)
            put('Rings', threshold-1, 2)
            put('RingsLeft', 200, 2)
            put('LifeFlags', flags)
            put('Jumping', 0)
            lives = g.read('v_lives')
            continues = g.read('v_continues')
            music = zr('zAbsVar.MusicSlot')
            for _ in range(60):
                g.run()
                assert zr('zAbsVar.MusicSlot') == music
                assert not zr('zAbsVar.1upPlaying')
                if (zr('zAbsVar.SFXPriorityVal') == 0x70
                        and all(zr('zSFX_FM'+str(ch)) & 0x80 for ch in (4, 5))
                        and not zr('zSFX_FM3') & 0x80
                        and g.read('v_lives') == (lives+1) & 0xff):
                    break
            else:
                raise AssertionError((threshold, 'two-channel Ring Spill reward did not start'))
            assert g.read('v_lives') == (lives+1) & 0xff
            assert g.read('v_continues') == continues
            for i in range(0x400):
                g.write(state+g.s['BSph_Board']+i, 0)
            for i in range(0x100):
                g.write(state+g.s['BSph_Response']+i, 0)
            for _ in range(900):
                g.run()
                assert zr('zAbsVar.MusicSlot') == music
                assert not zr('zAbsVar.1upPlaying')
                if not any(zr('zSFX_FM'+str(ch)) & 0x80 for ch in (4, 5)):
                    break
            else:
                raise AssertionError((threshold, 'Ring Spill SFX never finished'))
            g.run(8)
            assert zr('zAbsVar.MusicSlot') == music
            assert g.read('v_lives') == (lives+1) & 0xff
            print(f'{threshold} rings: one extra life, Ring Spill SFX, stage music retained',
                  flush=True)
    finally:
        g.restore(saved)


def check_results_loader(g, rom):
    """Inject the cleared exit state; execute the real results loader and loop.

    This is a graphics/transport regression, not a full board-solving test.
    The scene's normal Finish path, CD jobs, DMA, fade and animation run.
    """
    state = g.s['BSph_State']
    def get(field, size=1):
        return g.read(state+g.s['BSph_'+field], size)

    for field, value, size in (
        ('Cleared', 0xff, 1), ('Failed', 0, 1), ('RingsLeft', 0, 2),
        ('Outcome', 4, 1), ('Fade', 0xff, 1), ('FadeDelay', 2, 1),
        ('ExitTimer', 1, 2),
    ):
        g.write(state+g.s['BSph_'+field], value, size)

    for _ in range(1200):
        g.run()
        if (g.read('v_vbla_routine', 2) == g.s['Do_ControllerPal']
                and get('ResultPhase') == 1
                and not get('ResultPerfect')
                and 0 < get('ResultWait', 2) < 300):
            assert not g.read('Kos_modules_left', 2)
            assert not g.read('Kos_decomp_queue_count', 2)
            assert not g.read('MCD_KosDMAWords', 2)
            for source, tile in (
                ('Kospm_ResultEm', 'ArtTile_SS_Results_Emeralds'),
                ('BlueSpheres_ResultLogoArt', 'ArtTile_BSResult_BG'),
                ('BlueSpheres_ResultLargeArt', 'ArtTile_BSResult_Title'),
                ('BlueSpheres_ResultNormalArt', 'ArtTile_BSResult_Misc'),
            ):
                check_archive(g, rom, source, tile)
            assert g.video is not None
            assert len(g.video.getcolors(32768) or []) > 8
            g.video.save(g.output/'blue-spheres-perfect-results.png')
            print('Playable perfect results: all four PLC banks match', flush=True)
            return
    g.output.joinpath('blue-spheres-results-stall.json').write_text(
        json.dumps(snapshot(g), indent=2)+'\\n')
    g.output.joinpath('blue-spheres-results-stall.state').write_bytes(bytes(g.save()))
    if g.video is not None:
        g.video.save(g.output/'blue-spheres-results-stall.png')
    raise AssertionError(('Blue Spheres results did not complete fade/animation', snapshot(g)))


def check_debug_fade(g):
	"""A+Start leaves a live stage running during its timed white fade."""
	saved = g.save()
	s = g.s
	state = s['BSph_State']
	def read(field, size=2):
		return g.read(state+s['BSph_'+field], size)
	def shadow_count():
		return sum((g.read(s['Sprite_Table']+8*i+4, 2) & 0x7FF) == s['ArtTile_BSph_Shadow']
			for i in range(g.read('v_spritecount')))
	def brightness():
		colors = (g.read(s['v_palette']+i*2, 2) for i in range(64))
		return sum((color >> shift) & 7 for color in colors for shift in (1, 5, 9))
	try:
		for already_paused in (False, True):
			g.restore(saved)
			g.write('f_debugcheat', 1)
			g.write('f_slomocheat', 1)
			g.write(state+s['BSph_Board'], 0, 0x400)
			g.write(state+s['BSph_Velocity'], 0x1000, 2)
			if already_paused:
				g.buttons = {3}
				g.run(3)
				g.buttons = set()
				g.run(3)
				assert g.read('f_pause', 2)
			assert shadow_count()
			start = brightness()
			rewards = (g.read('v_emeralds'), g.read('v_score', 4), g.read('v_continues'))
			g.buttons = {1} if already_paused else {1, 3}
			for _ in range(8):
				g.run()
				if read('ExitTimer'):
					break
			else:
				raise AssertionError('Debug exit skipped the live fade')
			g.buttons = set()
			first = read('ExitTimer')
			assert 58 <= first <= 60, first
			positions = set()
			levels = []
			expected = [g.read(s['v_palette']+i*2, 2) for i in range(64)]
			for remaining in range(first, 0, -1):
				assert read('ExitTimer') == remaining
				assert g.read('v_gamemode', 2) == s['TitleScreen']
				assert g.read('v_vbla_routine', 2) == s['Vint_BlueSpheres']
				assert read('FadeTimer', 1) == 0
				if remaining < 60:
					assert shadow_count() == 0
				positions.add((read('X'), read('Y')))
				levels.append(brightness())
				# Track the visible fade separately from the duration of the exit.
				elapsed = 60 - remaining
				current = [g.read(s['v_palette']+i*2, 2) for i in range(64)]
				if elapsed in range(4, 59, 9):
					expected = [c + sum(bit for bit in (2, 32, 512) if c & (7*bit) != 7*bit) for c in expected]
				assert current == expected, (remaining, current, expected)
				assert (current == [0xEEE]*64) == (elapsed >= 58)
				if remaining == 1:
					assert all(lo == hi and lo >= 224 for lo, hi in g.video.getextrema()), 'Shadow at whiteout'
				if remaining in (first, 30, 2) and not already_paused:
					g.video.save(g.output/f'debug-exit-{remaining:02}.png')
				g.run()
			assert len(positions) > 20
			assert levels == sorted(levels) and levels[-1] >= 64*20 > start
			assert rewards == (g.read('v_emeralds'), g.read('v_score', 4), g.read('v_continues'))
			for _ in range(1500):
				g.run()
				if g.title_ready():
					break
			else:
				raise AssertionError('White exit did not return to title')
			assert g.read('v_bsph_entry') == 0
	finally:
		g.restore(saved)
	print('Blue Spheres pause shortcuts reach white on frame 58 of 60 and return to title', flush=True)


def check_continue_pixels(g, x, y, tile):
	"""Compare the displayed pose with all six tiles, including its outer edges."""
	from check_boss_shared_art import display_color, raster

	s = g.s
	x, y = x-0x80, y-0x80
	below_bonus = (s['BSphTally_PerfectRow']+1)*8
	assert x+8 == (s['BSphTally_ValueColumn']+s['BSphTally_ValueDigits'])*8-4
	assert 0 <= x <= 320-16 and below_bonus+8 <= y <= 224-24, ('Continue bounds', x, y)
	raw = bytes(g.vram[(tile*32+i)^1] for i in range(6*32))
	pixels = raster([(y, 6, 0, x)], [(0, raw)])
	# Center the visible ink, allowing half a pixel for odd-height poses.
	ys = [py for _, py in pixels]
	assert abs(min(ys)+max(ys)+1-2*(s['BSphTally_ContinueRow']*8+4)) <= 1
	colors = [display_color(g, g.read(s['v_palette']+i*2, 2)) for i in range(16)]
	expected = {point: colors[ink] for point, (_, ink) in pixels.items()}
	video = g.video.load()
	actual = {(px, py): video[px, py] for py in range(below_bonus, 224)
		for px in range(s['BSphTally_ValueColumn']*8, 320) if video[px, py] != colors[0]}
	assert actual == expected, ('Continue pixels', tile, len(actual), len(expected))


def check_campaign_tally(g, rom, mode, opening_stage=None):
	"""Resolve real final-blue/red contacts and follow the tally into the next act."""
	from import_ehz2_pp_background import nemesis

	saved = g.save()
	s = g.s
	state = s['BSph_State']
	tails = mode in (s['PlayerMode_Tails'], s['PlayerMode_TailsAndTails'])
	knuckles = mode in (s['PlayerMode_Knuckles'], s['PlayerMode_KnucklesAndTails'])
	def put(field, value, size=2):
		g.write(state+s['BSph_'+field], value, size)
	def read(field, size=2):
		return g.read(state+s['BSph_'+field], size)
	def vram_word(address):
		return (g.vram[address^1] << 8) | g.vram[(address+1)^1]
	def text(row, column, width):
		address = s['vram_fg'] + row*128 + column*2
		words = (vram_word(address+i*2)&2047 for i in range(width))
		return ''.join(chr(0x20+tile-s['ArtTile_BSTally_Font']) if tile else ' ' for tile in words)
	def sprites():
		start = s['vram_sprites']
		return {(vram_word(root+6), vram_word(root), vram_word(root+4)&0x7ff)
			for root in range(start, start+8*g.read('v_spritecount'), 8)}

	try:
		cases = [('clear', True, 50, 0, 0), ('miss', False, 49, 10, 0)]
		if opening_stage is None:
			cases.append(('seventh', True, 32, 12, 6))
		else:
			assert g.read('Current_ZoneAndAct', 2) == s['id_GHZ'] << 8
			assert not read('StandaloneRules', 1) and read('StageIndex', 1) == opening_stage
			assert g.read('v_lives') == 3 and not g.read('v_score', 4)
			assert not g.read('v_emeralds') and not g.read('v_continues') and not g.read('BSph_CompletedCount', 2)
		for label, clear, rings, rings_left, owned in cases:
			g.restore(saved)
			assert not g.read('v_bsph_entry')
			g.write('f_vramclear', int(not clear))
			if owned:
				g.write('v_score', 123456, 4)  # Exercise all seven display columns.
				g.write('v_emeralds', owned)
				for gem in range(owned):
					g.write(s['v_emldlist']+gem, (3,1,2,0,5,4,6)[gem])
				put('Reward', owned+1, 1)
			g.write(state+s['BSph_Board'], 0, 0x400)
			g.write(state+s['BSph_Response'], 0, 0x100)
			# At $400,$300 a single red/blue cell exercises the actual collision.
			g.write(state+s['BSph_Board']+3*32+4, 2 if clear else 1)
			for field, value in (('X', 0x400), ('Y', 0x300), ('Angle', 0),
					('Velocity', 0), ('BlueLeft', 1), ('Rings', rings), ('RingsLeft', rings_left)):
				put(field, value)
			for field in ('Turning', 'TurnLock', 'Jumping', 'BumperLock'):
				put(field, 0, 1)
			initial = g.read('v_score', 4)
			continues = g.read('v_continues')
			emeralds = g.read('v_emeralds')
			reward = read('Reward', 1)
			next_act = g.read('Current_ZoneAndAct', 2)
			expected_reward = owned+1 if opening_stage is None else opening_stage%7+1
			assert reward == expected_reward, ('Blue Spheres reward stage', reward, expected_reward)
			level_id = read('LevelNumber', 4)
			color = (3,1,2,0,5,4,6)[reward-1]
			for _ in range(1000):
				g.run()
				if (read('TallyTimer') and read('TallySlide') == 0
						and g.read('v_vbla_routine', 2) == s['Do_ControllerPal']):
					break
			else:
				raise AssertionError(('Campaign tally did not open', label, snapshot(g)))
			assert g.read('v_emeralds') == emeralds+int(clear)
			assert bool(g.read('v_ss_emerald_collected')) == clear
			if clear:
				assert g.read(s['v_emldlist']+emeralds) == color
			assert not g.get('v_endcard', 'code'), 'Campaign entered the rotating-stage tally'
			assert g.read('HScroll_Mode') == s['HScroll_Line']
			g.run(2)  # The settled scroll and sprite table reach VRAM on VBlank.
			# S3&K's normal results use CRAM 0 = $0CCC, not the rotating
			# stage's dark backdrop. GX packs CRAM as BBBGGGRRR (6,6,6).
			assert g.read('v_palette', 2) == 0x0ccc
			assert g.read('v_palette_fading', 2) == 0x0ccc
			assert (C.c_uint16*64).in_dll(g.core, 'cram')[0] == 0x1b6
			# Check the live tiles in addition to their ASCII plane entries.
			menu = kosinski_plus_decode(rom, s['Kosp_MenuFont'])[0]
			for char in set('SCORE RING PERFECT BONUS CONTINUE0123456789'):
				offset = (ord(char)-32)*32
				expected = menu[offset:offset+32]
				if char.isalpha():
					expected = bytes.fromhex(expected.hex().translate(str.maketrans('789', 'def')))
				base = s['ArtTile_BSTally_Font']*32+offset
				assert bytes(g.vram[(base+i)^1] for i in range(32)) == expected, ('tally glyph', char)
			label_column = s['BSphTally_LabelColumn']
			value_column = s['BSphTally_ValueColumn']
			digits = s['BSphTally_ValueDigits']
			assert label_column == 40-value_column-digits == 8
			assert [s['BSphTally_'+row+'Row'] for row in ('Score', 'Ring', 'Perfect', 'Continue')] == [16, 18, 20, 23]
			for name, caption, value in (
					('ScoreRow', 'SCORE', initial*10), ('RingRow', 'RING    BONUS', rings*100),
					('PerfectRow', 'PERFECT BONUS', 50000 if not rings_left else 0)):
				row = s['BSphTally_'+name]
				assert text(row, label_column, len(caption)) == caption
				assert text(row, value_column, digits) == str(value).rjust(digits)
			continue_row = s['BSphTally_ContinueRow']
			assert text(continue_row, label_column, 8) == ('CONTINUE' if rings >= 50 else ' '*8)
			if rings >= 50:
				for i, char in enumerate('CONTINUE'):
					address = s['vram_fg'] + continue_row*128 + (label_column+i)*2
					assert vram_word(address) == s['BSphTally_Ink'] + ord(char)-0x20
			check_archive(g, rom, 'Kospm_ResultEm', 'ArtTile_SS_Results_Emeralds', 896)
			if clear:
				# The owned emeralds use the shared mapping frames and staggered
				# slots. Allow for the update where they all flicker off.
				expected = set()
				for gem in (*(3,1,2,0,5,4,6)[:emeralds], color):
					pos = s['BlueSpheres_TallyGemPositions']+gem*4
					x, y = struct.unpack_from('>HH', rom, pos)
					expected.add((x-8, y-8, s['ArtTile_SS_Results_Emeralds']+gem*4))
				for _ in range(6):
					if expected <= sprites():
						break
					g.run()
				else:
					raise AssertionError('Owned emerald missing from the hardware sprite table')
			g.video.save(g.output/f'campaign-tally-{label}.png')
			assert g.read('Player_mode', 2) == mode
			continue_seen = super_seen = False
			for _ in range(1500):
				g.run()
				phase = read('TallyPhase')
				if phase == s['BSphTally_Continue'] and not continue_seen:
					continue_seen = True
					g.run(2)
					check_archive(g, rom, 'Kospm_ResultsContinueSonic', 'ArtTile_Mini_Sonic')
					base = s['ArtTile_Mini_Sonic']+18
					if tails:
						check_archive(g, rom, 'Kospm_ResultsContinueTails', 'ArtTile_Mini_Tails')
						base = s['ArtTile_Mini_Tails']
					elif knuckles:
						from reorder_knuckles_assets import cue_tiles
						base = s['ArtTile_Mini_Knuckles']
						start = s['Art_MiniKnuckles']
						cues = rom[s['MiniKnucklesDynPLC']:]
						expected = b''.join(rom[start+i*32:start+i*32+32]
							for pose in (0x0E, 0x12) for i in cue_tiles(cues, pose))
						assert len(expected) == 12*32
						assert bytes(g.vram[(base*32+i)^1] for i in range(len(expected))) == expected
					for row in ('BSphTally_RingRow', 'BSphTally_PerfectRow'):
						assert text(s[row], value_column, digits) == '0'.rjust(digits)
					seen = set()
					for _ in range(20):
						g.run()  # Compare the displayed frame with its own hardware SAT.
						poses = [(x, y, tile) for x, y, tile in sprites() if tile in (base, base+6)]
						assert len(poses) == 1, ('Continue sprite', poses)
						x, y, tile = poses[0]
						if tile not in seen:
							check_continue_pixels(g, x, y, tile)
							seen.add(tile)
							name = 'campaign-tally-continue' if tile == base else 'campaign-tally-continue-alt'
							g.video.save(g.output/f'{name}.png')
						if len(seen) == 2:
							break
					assert seen == {base, base+6}, ('Continue poses', seen)
				if phase == s['BSphTally_Super'] and not super_seen:
					super_seen = True
					assert read('TallyMap', 4) == s[f'Map_SSR_2_{2 if knuckles else int(tails)}']
					g.run(2)
					g.video.save(g.output/'campaign-tally-super.png')
				if g.read('v_gamemode', 2) & 0x7fff == s['Level']:
					break
			else:
				raise AssertionError(('Campaign tally did not return', label, snapshot(g)))
			assert g.read('v_score', 4) == initial+rings*10+(5000 if not rings_left else 0)
			assert continue_seen == (rings >= 50)
			assert super_seen == (label == 'seventh')
			assert g.read('v_continues') == continues
			for _ in range(800):
				g.run()
				if g.read('f_timecount') and g.read('v_vbla_routine',2) == s['Vint_Level']:
					break
			else:
				raise AssertionError(('Next act did not load', label, snapshot(g)))
			assert g.read('Current_ZoneAndAct', 2) == next_act
			assert g.read('v_emeralds') == emeralds+int(clear)
			if opening_stage is not None:
				assert g.read('Player_mode', 2) == mode and not g.read('v_bsph_entry')
				assert g.read('v_score', 4) == initial+rings*10+(5000 if not rings_left else 0)
				assert not g.read('v_bsph_super_mask')
				if clear:
					assert g.read('v_emldlist') == color
				retired = clear and opening_stage == s['BSph_StageCount']
				assert g.read('BSph_CompletedCount', 2) == int(retired)
				if retired:
					assert g.read('BSph_CompletedIDs', 4) == level_id
				g.run(75)
				assert g.read('v_gamemode', 2) == s['Level'] and not g.read('v_errortype')
				assert g.read('v_emeralds') == int(clear)
				g.video.save(g.output/f'opening-{label}-act1.png')
			for source, bank in (('Nem_HUD', 'ArtTile_HUD'), ('Nem_Sparkles', 'ArtTile_Sparkles')):
				raw = nemesis(rom[s[source]:])
				start = s[bank]*32
				assert raw == bytes(g.vram[(start+i)^1] for i in range(len(raw))), source
			print(f'Campaign {label}: tally and next-act art verified', flush=True)
	finally:
		g.restore(saved)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ('core', 'rom', 'listing', 'output'):
        p.add_argument('--'+name, type=Path, required=True)
    p.add_argument('--pal', action='store_true')
    p.add_argument('--stage', type=int, choices=range(15), default=0)
    p.add_argument('--player', type=int, choices=(0, 1, 2, 3, 4, 5), default=0)
    p.add_argument('--vram-clear', type=int, choices=(0, 1), default=1)
    a = p.parse_args()
    if a.stage == 0:
        check_asset_generators()
    # Mode 1 identification fixture; no Sega BIOS program code is executed.
    bios = a.output/'identification-fixture'
    bios.mkdir(parents=True, exist_ok=True)
    data = bytearray(0x20000)
    data[0x100:0x104] = b'SEGA'
    for region in 'UEJ':
        (bios/f'bios_CD_{region}.bin').write_bytes(data)
    g = Genesis(a.core, a.rom, a.listing, a.output, a.pal, system_directory=bios)
    try:
        for _ in range(1800):
            g.run()
            if g.title_ready():
                break
        else:
            raise AssertionError('Title did not start')
        g.write('f_vramclear', a.vram_clear)
        g.write('f_levselcheat', 1)
        g.enter_level_select()
        if a.player == 5:
            assert not g.read('f_twintailscheat')
            g.write('v_levselitem', g.s['LevelSelect_SoundItem'], 2)
            g.run(3)
            for sound in (7, 0xA, 0x11, 5, 7, 6, 0xE, 0xF0, 8):
                g.write('v_levselsound', sound, 2)
                g.buttons = {0}
                g.run(2)
                g.buttons = set()
                g.run(2)
            assert g.read('f_twintailscheat') and g.read('Player_mode', 2) == 5
        else:
            g.write('Player_mode', a.player, 2)
        g.write('v_levselitem', g.s['LevelSelect_BlueItem'], 2)
        g.write('v_bsph_select', a.stage)
        # A new run must reset a previous campaign before loading the board.
        g.write('v_emeralds', 4)
        g.write('v_score', 123, 4)
        g.write('v_continues', 2)
        g.write('BSph_CompletedCount', 1, 2)
        g.run(5)
        g.buttons = {3}
        g.run(2)
        g.buttons = set()
        await_playable(g, a.stage)
        g.video.save(a.output/'blue-spheres-playable.png')
        check_actor_sprite_order(g)
        check_debug_fade(g)
        rom = a.rom.read_bytes()
        check_archive(g, rom, 'BlueSpheres_KosMLayout', 'ArtTile_BSph_Layout', 44000)
        if a.player == 5:
            check_dual_fox_art(g, rom)
        if a.stage == 0:
            check_continue_award(g)
            check_life_awards(g)
        check_campaign_tally(g, rom, a.player, opening_stage=a.stage)
    finally:
        g.close()


if __name__ == '__main__':
    main()
