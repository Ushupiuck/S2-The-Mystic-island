#!/usr/bin/env python3
"""Report the actual assembled Z80 addresses, rather than source estimates."""
from pathlib import Path
import re
from convert_s1_ss_background import kosinski_plus_decode

ROOT = Path(__file__).resolve().parents[1]
listing = (ROOT / 'md-main.lst').read_text()
assert 'Symbol Table' in listing, 'Assembler listing is incomplete'
s = {name: int(value, 16) for name, value in re.findall(
    r'\*?([A-Za-z_][\w.]*)\s*:\s*([0-9A-F]+)\s+[C-]', listing)}
rom = (ROOT / 's2built.bin').read_bytes()
driver, _ = kosinski_plus_decode(rom[s['Snd_Driver']:s['Snd_Driver_End']])
fixed = {
    'zWriteFMIorII': 0x08, 'zWriteFMI': 0x10, 'zWriteFMII': 0x18,
    'zMusicTickBusy': 0x1F, 'zReadScoreByte': 0x20,
    'zBankSwitchToSFX': 0x28, 'zDistortionIndex': 0x2E,
    'zPSGDistortionIndex': 0x2F, 'zBankSwitch': 0x30,
    'zMusicLookahead': 0x37, 'zVInt': 0x38, 'zDACDecodeTbl': 0x100,
    'zMusicData': 0x1400,
}
tables = {'zMusicTrackOffs': 16, 'zSFXTrackOffs': 16}
names = list(fixed) + list(tables) + ['coordflagLookup',
    'zGetROMVoice', 'zVolTLMaskTbl', 'zMusicPageRequest',
    'zMusicCacheValid', 'zMusicSongRequest', 'zMusicSlotBusy',
    'zMusicStarting', 'zMusicPageMapBase', 'zMusicVoiceScratch', 'zStack',
]
print('Assembled Z80 layout (md-main.lst):')
for name in sorted(names, key=s.__getitem__):
    print(f'  ${s[name]:04X}  {name}')
for name, expected in fixed.items():
    assert s[name] == expected, (name, hex(s[name]), hex(expected))
for name, size in tables.items():
    assert (s[name] & 255) + size <= 256, (name, hex(s[name]), size)
assert s['zSFXTrackOffs'] == s['zMusicTrackOffs'] + 16
assert (s['zMusicTrackOffs'] & 255) + 32 <= 256
assert bytes(driver[0x100:0x110]) == bytes(
    (0,1,2,4,8,16,32,64,128,255,254,252,248,240,224,192))
# Both profile arrays are read through the currently mapped SFX ROM bank.
for begin, end, size in (
    ('SSGEG_SynthesisProfiles', 'SSGEG_SynthesisProfiles_End', 32 * 4),
    ('FM3_SynthesisOffsets', 'FM3_SynthesisOffsets_End', 16 * 8),
):
    assert s[end] - s[begin] == size, (begin, end)
    assert s[begin] >> 15 == (s[end]-1) >> 15 == s['SoundIndex'] >> 15, begin
assert s['zMusicPageMapBase'] - s['zMusicData'] == 30 * 64
assert len(driver) <= s['zMusicData'], (len(driver), s['zMusicData'])
print(f'Driver: ${len(driver):04X}; free before cache: '
      f'${s["zMusicData"]-len(driver):X} bytes')
