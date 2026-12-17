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
    'zMusicReadySlot': 0x27,
    'zMusicPageMapBase': 0x1B80,
}
tables = {'zMusicTrackOffs': 16, 'zSFXTrackOffs': 16}
names = list(fixed) + list(tables) + ['coordflagLookup',
    'zGetROMVoice', 'zVolTLMaskTbl', 'zMusicPageRequest',
    'zMusicCacheValid', 'zMusicSongRequest', 'zMusicSlotBusy',
    'zMusicStarting', 'zMusicData', 'zMusicVoiceScratch', 'zStack',
]
print('Assembled Z80 layout (md-main.lst):')
for name in sorted(names, key=s.__getitem__):
    print(f'  ${s[name]:04X}  {name}')
for name, expected in fixed.items():
    assert s[name] == expected, (name, hex(s[name]), hex(expected))
for name, size in tables.items():
    assert (s[name] & 255) + size <= 256, (name, hex(s[name]), size)
assert s['zSFXTrackOffs'] == s['zMusicTrackOffs'] + 16
assert s['zSpecialTrackOffs'] == s['zSFXTrackOffs'] + 16
assert (s['zMusicTrackOffs'] & 255) + 48 <= 256
assert s['SFX_NORMAL_TRACK_COUNT'] == 7 and s['SFX_TRACK_COUNT'] == 10
assert s['zTracksSFXEnd'] == s['zTracksSaveEnd']
# ROM tables contain Z80 addresses (little-endian), not 68K pointers.
# Validate every mapping and actual encoded entry from the assembled ROM.
def romtable(zname, rname, size):
    addr = s[rname]
    assert addr >> 15 == (addr+size-1) >> 15 == s['SoundIndex'] >> 15
    assert s[zname] == 0x8000 | (addr & 0x7FFF), zname
    return rom[addr:addr+size]
def words(names):
    return b''.join((s[n] if n else 0).to_bytes(2,'little') for n in names)
assert romtable('zMusicTrackOffs','RomMusicTrackOffs',16) == words([
    'zSongFM3','zSongFM6','zSongFM4','zSongFM5','zSongPSG1','zSongPSG2','zSongPSG3','zSongPSG3'])
assert romtable('zSFXTrackOffs','RomSFXTrackOffs',16) == words([
    'zSFX_FM3','zSFX_FM6','zSFX_FM4','zSFX_FM5','zSFX_PSG1','zSFX_PSG2','zSFX_PSG3','zSFX_PSG3'])
assert romtable('zSpecialTrackOffs','RomSpecialTrackOffs',16) == words([
    None,None,'zSpecial_FM4','zSpecial_FM5',None,None,'zSpecial_PSG3','zSpecial_PSG3'])
assert romtable('zCommandIndex','RomCommandIndex',14) == words([
    'zToggleDistortion','zStopSoundEffects','zFadeOutMusic','zPlaySegaSound',
    'zSpeedUpMusic','zSlowDownMusic','zStopSoundAndMusic'])
assert romtable('zFMDACInitBytes','RomFMDACInitBytes',7) == bytes((6,0,1,2,4,5,6))
assert romtable('zPSGInitBytes','RomPSGInitBytes',3) == bytes((0x80,0xA0,0xC0))
assert romtable('zDistortionNotes','RomDistortionNotes',11) == bytes(x&255 for x in (-1,5,4,2,6,-2,3,-1,4,1,3))
assert romtable('coordflagLookup','RomCoordflagLookup',56) == words([
    'cfPanningAMSFMS','cfDetune','cfSetCommunication','cfJumpReturn',
    'cfFadeInToPrevious','cfSetTempoDivider','cfChangeFMVolume','cfPreventAttack',
    'cfNoteFill','cfChangeTransposition','cfSetTempo','cfSetTempoMod',
    'cfChangePSGVolume','cfFMHardware','cfStopTrack','cfSetVoice',
    'cfModulation','cfEnableModulation','cfStopTrack','cfSetPSGNoise',
    'cfDisableModulation','cfSetPSGTone','cfJumpTo','cfRepeatAtPos',
    'cfJumpToGosub','cfOpF9','cfNoteFillS3K','cfSetVolume'])
# Every eligible compressed asset must still have exactly its original bytes.
catalog = (ROOT / '_definitions/Sound Bank Art.txt').read_text()
for label, path in re.findall(r'^\s*(\w+)\s+"([^"]+)"', catalog, re.M):
    blob = (ROOT / path).read_bytes()
    assert rom[s[label]:s[label]+len(blob)] == blob, label
    assert s[label] % 2 == 0, label
    for start in ('SndSFX1_Start','SndDAC1_Start','SndDAC2_Start','SndDAC3_Start'):
        if start in s and s[start] <= s[label] < s[start]+0x8000:
            assert s[label]+len(blob) <= s[start]+0x8000, (label,start)
            break

assert bytes(driver[0x100:0x110]) == bytes(
    (0,1,2,4,8,16,32,64,128,255,254,252,248,240,224,192))
# Both profile arrays are read through the currently mapped SFX ROM bank.
for begin, end, size in (
    ('SSGEG_SynthesisProfiles', 'SSGEG_SynthesisProfiles_End', 32 * 4),
    ('FM3_SynthesisOffsets', 'FM3_SynthesisOffsets_End', 16 * 8),
):
    assert s[end] - s[begin] == size, (begin, end)
    assert s[begin] >> 15 == (s[end]-1) >> 15 == s['SoundIndex'] >> 15, begin
# These public state symbols name immediate operands, not separate data.
# MD writes the ready flags/base bytewise under bus ownership.
for name, opcode in (('zDACPan', 0x0E), ('zMusicReadyFlags', 0x3E),
                     ('zMusicReadBase', 0x21)):
    assert driver[s[name]-1] == opcode, (name, hex(s[name]))
assert driver[s['zDACPan']] == 0xC0
assert driver[s['zMusicReadyFlags']] == 0
assert int.from_bytes(driver[s['zMusicReadBase']:s['zMusicReadBase']+2],
                      'little') == s['Music_ScoreBase']
assert s['Music_PageSize'] == 64
assert s['Music_CacheSlots'] == 26, 'Preserve the 26-page cache'
assert s['Music_VoicePageSlots'] == 4
assert s['zMusicData'] == 0x1500
assert s['zMusicPageMapBase'] - s['zMusicData'] == s['Music_CacheSlots'] * s['Music_PageSize']
assert s['zMusicCache'] == s['zMusicData']
assert s['zMusicCacheEnd'] == s['zMusicPageMapBase']
assert s['zMusicVoiceScratch'] == 0x1C00 and s['zStack'] == 0x1C48
assert s['zStack'] - s['zMusicCacheEndRAM'] >= s['zMusicStackReserve'] >= 44
# Check the exact packed map representation for every cache slot. Bit 5
# is the clock reference flag; bits 6-7 carry the physical page offset.
for slot in range(s['Music_CacheSlots']):
    addr = s['zMusicCache'] + slot * s['Music_PageSize']
    page = addr // 64
    tag = ((page >> 2) | (page << 6)) & 255
    assert tag and not tag & 0x20
    for ref in (0, 0x20):
        packed = tag | ref
        assert ((packed & 0x1F) << 8) | (packed & 0xC0) == addr
print(f'Cache: {s["Music_CacheSlots"]} x {s["Music_PageSize"]} bytes; '
      f'{s["Music_VoicePageSlots"]} reserved voice slots')
assert len(driver) <= s['zMusicData'], (len(driver), s['zMusicData'])
print(f'Driver: ${len(driver):04X}; free before cache: '
      f'${s["zMusicData"]-len(driver):X} bytes')
