# KeH sound tools

In the KeH streaming experiment, `KEHmusic.exe` assembles songs and chooses
headerless Kosinski+ or raw storage. It writes a flat music table with 32-bit
ROM pointers and decoded sizes. DAC samples still use `$8000`-byte banks.
`KEHsfx.exe` generates the banked sound-effect tables.

The normal `build.bat`/`build.lua` build runs both tools before assembling the
ROM. The packer uses the AS assembler and `p2bin` in the platform's `build_tools`
directory. The obsolete `win32` toolchain has been removed. Windows runs the
prebuilt EXEs directly; Linux/BSD require Mono. Python and a C# compiler are only needed when
rebuilding or checking the tools themselves.

## Rebuilding

From the project root:

```sh
python3 build_tools/sound/build.py
```

The script supports Mono's `mcs`, the Windows .NET Framework C# compiler, and
Roslyn `csc`. It targets .NET Framework 4 and uses the existing `IniFile.dll`.
The retired KensSharp Saxman/Common DLLs are no longer required.

Keep the explicit character array when splitting `ExportVoices`. With a lone
comma character, Mono can emit a call to `Split(char, StringSplitOptions)`
that Windows .NET Framework cannot resolve when writing music IDs.

For a separately installed Roslyn compiler/reference set:

```sh
python3 build_tools/sound/build.py --compiler /path/to/csc.exe \
  --mono /path/to/mono --framework /path/to/mono/4.0-api --check
```

`CSC` and `MONO` environment variables are also accepted. Roslyn builds use
deterministic output and portable PDBs when available. Older compilers use their
supported debug format instead. `--check` runs the bounded Kosinski+ decoder
fixtures and macro/packer checks after compilation.

## Generated files

The packers write playlists, sample tables, ID constants and name tables to
`sound/*.gen.asm`. `musicinfo.gen.asm` indexes `musicdata.gen.asm`.
DAC bank includes and generated compressed scores stay in `sound/generated/`.
Run the tools from the project root so ASM paths resolve. Shared sound macros
live in `_definitions/_smps2asm_inc.asm`.

Rebuild the distributed `KEHmusic.exe` and `KEHsfx.exe` after changing their
source; the build script invokes those binaries. Do not hand-edit generated
outputs or keep duplicate copies at the project root.

## Sound IDs and requests

Global requests use `d0.w`: bits 0-11 select `$000-$FFF`; bits 12-15 are
reserved flags. Queues, deferred requests, stage identities and saved return
identities preserve the full ID. Dispatch masks the reserved nibble. Priority,
DAC sample indices, FM voice indices and coordination bytecode remain bytes.
The 68000 holds the Z80 bus across two byte accesses per word: the Z80 RAM
window does not support ordinary 68000 word transfers. Use `WriteZ80Word` and
`ReadZ80Word`, with little-endian Z80 storage.
Register operands are data registers. Writes preserve every register, use two
temporary stack bytes and restore SP; byte postincrement of A7 advances by two.
Reads replace only the destination's low word and preserve its upper word.
Both macros clobber CCR. Their assembled sizes/base 68000 costs are 16 bytes/52
cycles for writes and 14 bytes/54 cycles for reads, before hardware wait states.
Z80 words remain packed, with no even-address padding requirement.

| IDs (hex) | Current role |
| --- | --- |
| `$000` | No request |
| `$001-$040` | 64 stage-music slots |
| `$041-$05B` | Shared themes, menus and jingles |
| `$05C-$07F` | Reserved music expansion |
| `$080-$0E1` | 98 named SFX |
| `$0E2-$0EC` | 11 spindash revs |
| `$0ED-$0EE` | Knuckles ground slide and glide landing |
| `$0EF` | Basaran flap (S1 effect C0, FM5) |
| `$0F0-$179` | Available SFX / DAC SFX expansion |
| `$17A` | `CmdID_Distortion`: toggle Ristar sound-test ONCHI |
| `$17B` | `CmdID_StopSFX` |
| `$17C` | `CmdID_FadeOut` |
| `$17D` | `CmdID_SegaSound` |
| `$17E` | `CmdID_SpeedUp` |
| `$17F` | `CmdID_SlowDown` |
| `$180` | `CmdID_Stop`: stop music and SFX, reset ONCHI |

Sound test displays three hexadecimal digits and wraps modulo `$181` (the
inclusive range `$000-$180`); A advances by `$10`, so `$17A` becomes `$009`. Its 1,3,5,7 code compares complete words. Higher valid IDs can be
queued by game code, while unused holes are ignored. Assembly rejects catalogs
that overlap the reserved command range or exceed 12 bits. Commands are checked
independently of catalog order, including when SFX occupy a higher page.

Edit `sound/music/music.ini` and `sound/SFX/SFX.ini`; generated IDs follow their
entry order. Music uses `MusID_*`, SFX use `SndID_*`, and global commands use
`CmdID_*`. The misleading legacy `bgm_*`/`sfx_*` aliases have been removed.
SFX source files and private labels have descriptive names, not obsolete ID
numbers. Production SFX begin at fixed `SFXCatalogBase = $80`; music must
not overlap this base. A catalog contained in one ID page uses byte indexing.
The page-zero priority lookup trades the old high-byte compare for a low-byte
subtraction; playback biases the mapped sound table at assembly time. Both
retain the old page-aligned lookup timing on the accepted SFX path. A catalog
crossing a page boundary uses the generic word index path. The expanded-ID
regression fixture deliberately overrides the base to `$200`.

The first 64 music entries are reserved even when unassigned. `Reserved=True`
labels silent placeholders, which share `Reserved Stage.asm`; repeated source
files share one ROM payload while retaining independent playlist flags.
Replace a placeholder in place to fill its stage slot. Shared themes begin
with `Title` at `$041`; `MusicList` selects songs independently for every act.
Final-release Hydrocity act 1 (`HCZ1`, `$020`) uses the universal bank.
Shadow Dancer stage 1-1 and 3-1 (`ShadowDancerStage`, `$021`) is available
through Sound Test alongside [Crystal Egg Zone](#nineko-pack) (`CrystalEgg`,
`$022`), [Star Light Zone](#star-light-zone) (`SLZ`, `$023`) and
[Star Light Zone Act 2](#star-light-zone-act-2) (`SLZ2`, `$024`).
`LBZ1_S3` and `LBZ2_S3` are prototype arrangements.
Basaran's horizontal flight requests `BasaranFlap` every 16 VBlanks.
Its two FM5 pulses and local patch come from the project's S1 C0 effect.
The old waterfall request had no SFX entry; its callers now explicitly queue
`SoundID_None` until an actual effect is supplied.

ONCHI applies Ristar's eleven-note offset sequence to new FM and melodic PSG
music notes. FM and PSG advance independently so introducing PSG offsets
preserves the FM sequence. The toggle retargets the existing PSG pitch jump.
PSG offsets stay inside the tone table. Noise-mode
PSG, DAC drum samples, sound effects and held-note timing follow their ordinary
paths. Toggling or stopping resets both sequences.

## Importing music

Add the song to `sound/music/music.ini`. For modern SMPS2ASM instrument data,
retain **both** arguments, for example:

```asm
Song_Header:
	smpsHeaderStartSong 3,1
```

The first argument identifies the source driver (S1, S2, or S3-family); the
second identifies the SMPS2ASM instrument format. An omitted second argument
means legacy format 0. Format 1 has single-bit AM arguments and literal total
level bytes. Five-argument `smpsVcUnusedBits` also preserves the reserved D1R
bits. Legacy syntax remains supported, alongside names such as `smpsFMvoice`,
`smpsMaxRelRate`, `smpsPSGAlterVolS2`, `smpsDcb`, and enharmonic note aliases.

The destination is **KeH**, not the original song's driver. Its music headers,
jumps, calls, and loops contain relative little-endian pointers. Those pointers
remain valid when a score page moves to another physical Z80 slot. Its SFX channel headers omit the
stock S2 `$80` byte and use absolute bank-window pointers. Do not replace the
macro file with stock S2 macros: those contracts must be preserved.

KeH already has `$FA` for S3-style note fill, including multiplication by the
channel tempo divider. The macro emits that command alone. S1 modulation waits
are adjusted for S2 semantics, and S3's two-argument `smpsFMAlterVol` uses its
second argument. KeH selects carrier operators from the algorithm; it does not
use the generic S3 driver's total-level marker interpretation.

`smpsHeaderVoiceUVB` (a zero voice-table offset) selects the 35 shared patches
in `sound/UniBank.asm`, for music or SFX. `smpsSetvoice` still takes a byte
index. Local nonzero voice offsets retain their original meaning. The shared
bank lives beside SFX in ROM; it consumes no dedicated Z80 RAM and can be read
alongside cached score pages.

### Conditional jumps and shared FM patches

`smpsSetCommunication value` writes the existing shared byte ($E2). The
legacy `smpsNop` spelling still emits the same bytes. `smpsJumpIf value,label`
($ED 06) branches on equality and `smpsJumpIfNot value,label` ($ED 07)
on inequality. A signed little-endian word follows the comparison byte
and is relative to its own high byte, like F6. All tracks read the live
byte when they reach the command. The MD prefetcher stops at a conditional.
The offline sequence interpreter follows a track's own writes starting
from zero. Use live playback to test interaction between tracks.

To share a local FM instrument, list its zero-based decimal index in the
donor's `sound/music/music.ini` section, for example `ExportVoices=2,0` in
`[GHZ]`. The consumer can then use `smpsSetvoice 2,MusID_GHZ` or
`smpsFMvoice 2,MusID_GHZ`. The packer generates the bindings before
assembling any consumer. It extracts each exported 25-byte patch from
the decoded donor into `sound/generated/shared-voices.gen.asm`. The SFX
ROM bank holds one copy per export for all consumers. Up to 256 exports
fit the index, subject to the existing ROM bank size check.

The selector ($ED 08) uses the compact export index. Full song IDs stay
in the build-time mapping, so no extra song is loaded or pinned at runtime.
Bit 6 of the carrier byte records the bank for attenuation and restoration.
An ordinary one-argument EF switches back to the track's own bank, including
when the two indices are equal. The existing catalog exports no patches.
The expanded driver fixture exercises a donor at $100 and a conditional
whose displacement straddles a page boundary.

`smpsSetVol` emits `$FB,value` and implements S3 absolute loudness: zero is
silent and `$7F` is full volume. FM stores `(~value)&$7F`; PSG stores
`(~(value>>3))&$0F`. It shares the existing volume-store tails. An FM track that
uses `$FB` keeps carrier attenuation saturated at `$7F` until the track is
initialized again. Other tracks retain the legacy seven-bit sum. Existing
patches can intentionally wrap that sum, including the bass in Egg Utopia.
`$EC` retains its PSG attenuation-delta meaning. `$ED` now takes two bytes
(selector, data) for advanced FM hardware control. The streaming prefetcher
recognizes its three-byte length. Push and Gloop are ordinary effects. The push
score matches S3&K's two-note effect; Gloop is a self-terminating ten-tick
score, scheduled by the lead chemical droplet. The MD-side `PlaySound_Continuous` gates
repeating movement requests every 16 VBlanks, while discrete requests remain
unrestricted. Ring alternation lives in the MD queue helpers; the Z80 sees
ordinary FM4/left and FM5/right IDs. Spindash uses the player's actual 8.8
charge to select one of twelve transpositions (0–11 semitones), with eleven
extra SFX headers sharing the original note stream and voice. Existing SFX IDs
are unchanged; no gameplay-specific ID dispatch remains in the Z80. `smpsStopSpecial` emits `$EE` and uses the normal channel
stop/priority/restoration path. The streaming lookahead parser recognizes
these command boundaries. Other unsupported imports still fail explicitly.

### Converting a 68k rip

The utilities are in `Music & SFX from other games`. Each rip's `DefDrv.txt`
describes its pointer and tempo formats, and `DefCFlag.txt` describes its
coordination flags. Select the converter mode from those definitions.

| Utility | Input and output |
| --- | --- |
| `Tools/_misc/SMPSConv.exe` | Converts binary scores between driver formats, rebasing pointers and converting tempo and patch order. It reads optional `DACMap.ini` and `PSGMap.ini` from the working directory. Missing maps leave the indices unchanged. |
| `mdtools-v0.2.0.20211206/smps2asm.exe` | Disassembles a binary score into editable ASM. Match `--sonicver` to the binary's driver. The last argument is the label prefix. |
| `Tools/_misc/SMPSOpt.exe` | Optionally optimizes a score within its current format. Compare the expanded events if using it. |
| `Tools/dpcm2pcm/dpcm2pcm.exe` | Decodes a DPCM sample to unsigned 8-bit PCM. Pass one input path to write a sibling file with `.snd` appended. The default accumulator starts at `$80` and uses the standard 16-entry delta table. |

Shadow Dancer stores 68k header pointers as big-endian song offsets, with
relative branches in the track data. Its `$F9` returns from a call and
`$FB` changes transposition. `prepare_shadow_dancer.py` follows the channel
entry points, jumps, loops and calls, rewriting those two opcodes to Sonic 1's
`$E3` and `$E9` while preserving the offsets. The profile reports the offset of
any unhandled command. The converter's `Trs` profile reads a parameter after
`$F4`. Shadow Dancer's `$F4` has no parameter.

Run this example from the repository root in PowerShell. Use a scratch
directory so another import's mapping files cannot change the IDs.

```powershell
$archive = Join-Path $PWD 'Music & SFX from other games'
$rip = Join-Path $archive 'Rips\68k\Shadow Dancer\01 Stage 1-1, 3-1.mmw'
$conv = Join-Path $archive 'Tools\_misc\SMPSConv.exe'
$disasm = Join-Path $archive 'mdtools-v0.2.0.20211206\smps2asm.exe'
$work = Join-Path $PWD 'test-results\shadow-dancer\import'
New-Item -ItemType Directory -Force $work | Out-Null
py -3 build_tools/sound/prepare_shadow_dancer.py $rip (Join-Path $work 'shadow-s1.bin')
Push-Location $work
try {
	'8000', 'Y' | & $conv S1-S2 shadow-s1.bin shadow-s2.bin
	& $disasm --sonicver 2 shadow-s2.bin shadow.asm ShadowDancerStage
}
finally {
	Pop-Location
}
```

At bank address `$8000`, the disassembler uses its default offset of zero
because it masks off the bank-window bit. Check that the disassembly contains
six DAC/FM entries, two PSG entries, loop targets and seven local FM patches.
The converter reports six unreachable bytes for this rip. `S1-S2` converts
tempo divider/modifier `$02,$05` to `$02,$CD`. Keep the result's
`smpsHeaderStartSong 2,1` and the original modulation arguments.

| Channel data | KeH changes for this score |
| --- | --- |
| FM | Shadow Dancer calls `RefreshFMVol` after every patch upload. It assigns the track attenuation directly to the carriers. In KeH, preserve the original header attenuation and signed volume changes, and zero each local patch's carrier TL so KeH's addition produces the original level. Keep the modulator TLs as recorded, including Voice `$04`'s level in register `$44`. |
| PSG | Replace `fTone_07` with `fTone_ShadowDancer`. Envelope 7 comes from `VolEnvPtrs` at `byte_62AE0` in the Shadow Dancer driver disassembly in `SMPS_Research_Pack_v5_DriverDisasm.7z`. Translate its hold byte `$83` to KeH's `$80`. KeH's extended low-note table covers PSG2's low A. |
| DAC | Rename the disassembler's `dKick` and `dSnare` to `dShadowDancerKick` and `dShadowDancerSnare`. Reference the rip's original `DAC_81.bin` and `DAC_82.bin` in `sound/DAC/DAC.ini`. The standard DPCM table matches KeH's. From the rip's `DAC.ini`, use `round(BaseRate / (Rate + RateDiv))` in Hz, giving 11,792 and 7,372 for rates `$08` and `$16`. |

The editable score fills stage slot `$021` in `sound/music/music.ini`. A normal
build updates the DAC banks and the score used by Sound Test. Each channel
repeats every 2,400
duration ticks after its opening notes. A loop takes about 3,000 NTSC frames
at the converted tempo. The audio check below runs past three wraps. Check the
bass, stereo FM parts, both PSG parts and both drums across each wrap.
For volume comparisons, trace the YM2612 total-level registers at key-on
over a full loop. This captures the source driver's carrier overwrite and
track volume changes.

```sh
python3 build_tools/check_sound_playback.py --core /path/to/genesis_plus_gx_libretro.so \
  --system-directory /path/to/bios --songs ShadowDancerStage --frames 9200 \
  --output test-results/shadow-dancer/playback
```

#### Reusing the Shadow Dancer PSG and DAC data

The World driver has 69 tuned PSG periods. KeH contains all of them in the
same order after its 12 low slots. For volume envelopes, use the mappings
from the same revision's `VolEnvPtrs` table.

| Shadow Dancer tone | KeH tone |
| --- | --- |
| `$01`, `$02` | `fTone_01`, `fTone_02` |
| `$03` | `fTone_ShadowDancer03` |
| `$04`, `$05` | `fTone_04`, `fTone_05` |
| `$06` | `fTone_ShadowDancer06` |
| `$07` | `fTone_ShadowDancer` |
| `$08` | `fTone_ShadowDancer08` |

Compare DAC sources by decoding each driver's format to PCM. Account for
the source clock, gain and silence when aligning clips. Match the waveform
across its attack and tail before reusing a sample. Multiple entries in
`sound/DAC/DAC.ini` can share a `File` and retain their own `Rate` and
`Priority`. The packer stores each shared file once. An optional
`StartOffset` skips that many stored bytes and plays through the end of
the file. DPCM starts with an accumulator of `$80`. When cutting a
lead-in, use a byte boundary that leaves the accumulator at `$80`.

`dKick` and `dShadowDancerKick` share the original `DAC_81.bin`. `dKick`
starts 57 bytes in to preserve its immediate attack. The Shadow Dancer
entry retains the full lead-in and its own playback rate. In a rendered
comparison at `dKick`'s rate, the shared file matches its attack and
level, with a shorter final decay. The two clap recordings have distinct
decays and use separate files.

Shadow Dancer's two drums from the stage import match its `$81` and `$82`
exports. `dShadowDancerDrum83` through `dShadowDancerDrum86` use the four
other drum files. The `$87` alias `dShadowDancerDrum83Fast` plays `$83`'s
file at the faster rate. The four voice DAC exports in the source INI's
`$88`–`$8B` sections are `dShadowDancerVoice0` through
`dShadowDancerVoice3`. The voice entries have priority over music drums.
In a song's DAC track, source notes `$88`–`$8F` are pitch overrides for
`$85`. Their delay values are listed in `DefDrum.txt`.

### Nineko Pack

For soniNeko imports, use the original Sonic 1 SMPS sequence in the
[Nineko Pack](https://www.dropbox.com/s/o4paup9camdgwq6/Nineko%20Pack.zip?dl=1)
as the source of truth. The [Free Assets Thread](https://board.mddc.dev/threads/the-free-assets-thread.31/)
links the archive. Its SHA-256 is
`bcd6d89eb3c852b1828a63c20562b409bcd0557d9faab0c771aafe2c56e6ee89`.
Keep the source files intact. Use VGZ captures for listening checks. Their
loop cuts can omit a note or shorten a release. Check each member's header
before importing it. The archive also uses the `.smp` extension for driver
and sample data.

Crystal Egg Zone (`CrystalEgg`, Sound Test `$022`) comes from `crystal.smp`.
Its editable KeH score is [Crystal Egg.asm](../../sound/music/Crystal%20Egg.asm).
The score keeps the original channel settings and instrument indices.
Use `smpsHeaderStartSong 1, 1` with the S1 tempo arguments. Convert the
big-endian S1 pointers to KeH labels and swap the middle two operators
of each four-byte group when comparing the assembled voice bank with S1.
Keep carrier total levels literal, including the `$7F` values that wrap when
the channel attenuation is added. FM6 plays all three drums. The DAC stops.

Compare the expanded loops of all six FM and three PSG parts with the SMP.
Each duration unit takes four music updates. The intro lasts 512 updates
and the loop lasts 3584. FM4 follows FM3 by 12 updates during their shared
phrases, so its own loop starts at 524. Check the four-update G on FM2 at
512 and the low D on FM4 at 4100. The HD VGZ cuts the G short and
misses that D.
Use `--songs CrystalEgg --timing` with the [playback check](#validation)
in both regions to trace the intro and two repeats.

### Star Light Zone

[SLZ.asm](../../sound/music/SLZ.asm) uses the Sonic 1 release sequence
[04 Star Light Zone.smp](../../Music%20%26%20SFX%20from%20other%20games/Rips/68k/Sonic%20The%20Hedgehog/04%20Star%20Light%20Zone.smp).
For a KeH reference build, assemble the archived
[Mus84 - SLZ.asm](../../sound-NA-Old/music/Mus84%20-%20SLZ.asm) in the same
slot in a separate checkout. Both scores use six local FM patches, the
shared `dKick` sample and PSG tones 4, 5 and 8. The bass writes `$01` to the
communication byte at startup and on each repeat.

FM1 and FM5 share the verse. FM3/PSG1 and FM4/PSG2 each read one harmony
part. The upper pair's header transposes the shared endings a minor third
above the lower pair. The bass climbs C, D, E by adding two semitones twice
and restoring its pitch before each fill. Compare the resulting pitches
and durations when checking against the archive. The literal header pitches
and `smpsAlterPitch` commands differ, so a direct command comparison will fail.

The melody has a 48-unit intro and a 1056-unit loop with a divider of two.
The kick repeats every 12 units. Grouping four kicks per jump and delaying
the inner verse call until the long E ends reduce work at the loop boundary.
Check both wraps with `--songs SLZ --timing` in NTSC and PAL. Compare FM and
PSG writes by frame and each kick's onset and sample values. The Z80 can
write individual samples at different points within a tick.

### Star Light Zone Act 2

[Night Shift](../../sound/music/SLZ2.asm) (`SLZ2`, Sound Test `$024`) combines
the Star Light pickup and descending bell calls with the A–B–D–E figure
and low D pedal from the supplied *Robotic Emergence* track *Twilight Fields*.
Edit the notes in the score. The build uses the universal FM bank and existing
DAC samples. It has no dependency on a recording.

The three bell notes over a held E and G take 36 duration units (96 NTSC
frames). All nine tracks then loop together. Each bar takes 48 units, so
the 32-bar loop lasts 1536 units (4096 NTSC frames at normal speed).

FM5 loads the whistle during the pickup and again just before the loop.
The A–B–D–E slide starts on the first downbeat. Its pitch increments use
native FM frequency units and depend on the divider. `SLZ2_ChimeAnswer`
shapes the volume of the whistle in the verse and the piano in the reprise.
Its volume changes must balance before returning.

PSG1 echoes selected notes a sixteenth late. Keep `SLZ2_Fields` free of FM
commands. PSG2 uses it in the half-time passage and PSG1 echoes FM5 with
it in the reprise.

For playback checks, use `--songs SLZ2 --timing` in both regions, then
check the whistle and the return from the half-time passage after a 1-up.
If you move the opening phrases, trigger the bumper sound on the first
downbeat (96 NTSC frames or 80 PAL frames after the first bell). Check
that the Z80 finishes the sound update within that frame.

### Optimizing music sequences

The handwritten song ASM remains the editable source. Repeated note phrases
use ordinary `smpsCall` / `smpsReturn`; larger repeated sections may call those
phrases. Counted loops use separate indices when nested. KeH shares ten bytes
between loop counters and its downward-growing return stack, so a counter
must stay below the active stack. Do not split a note from its duration or
remove a duration-only event: that event can retrigger the previous note.

An explicit note duration can be omitted only when it inherits the same
computed duration. Labels, calls and divider changes require checking entry
state. Local prototype voice banks retain instrument zero; unused instruments
are removed and selectors compacted, with their original S3 indices noted in
the source. Selected 25-byte YM patches must remain identical.

Measure both assembled and Kosinski+ sizes. A smaller sequence can have a
larger compressed encoding. The packer compares the stored lengths directly,
and music can cross a `$8000` ROM boundary.

### SFX priority and bumpers

`PlaySound` writes the normal priority queue. `PlaySound_Special` / `PlayMusic`
can write the immediate queue directly, bypassing priority arbitration; sound
test also uses that immediate path. Both the level and rotating-stage bumper
callers use `PlaySound`, so a `$70` bumper cannot replace the `$7F` Continue
jingle. Priority clears when all seven ordinary FM/PSG effect slots have stopped.
Continue's FM4 lasts seven ticks longer than FM3/FM5; stopping another FM or PSG
channel must preserve its priority. Equal-priority effects may still retrigger.

Ordinary effects can use FM6. Music DAC yields to them, while explicit DAC
effects retain their priority. `smpsHeaderSpecialSFX count` sets bit 7 of the
channel count for lower-priority tracks on FM4, FM5 or PSG3/noise. These keep
sequencing silently under ordinary effects and never take global priority.
The seven ordinary and three special tracks share the ten saved-song slots
with the 1-up backup. The MD handles continuous retriggers.

When an ordinary effect ends, `zRestoreEffectOwner` first checks for an active
special track. A sustained special note or PSG music note resumes at its
current pitch, including detune and the last modulation offset. Reading the
offset between steps must leave the duration and modulation counters alone.
FM music gets its patch back and waits for the next note to key on.

### FM instrument writes

FM commands on the same event accumulate attenuation and patch changes.
KeH commits them before key-off or a direct operator write. A patch upload
contains the final total levels. Repeating a clean EF skips the upload.
Direct operator writes and deferred negative attenuation force the next
EF to reload. Bits 4–5 of the FM carrier byte mark pending writes and
bit 7 marks a modified patch. PSG uses this byte only for noise.

`zSendVoiceRegisters` must leave the data in place until the selected operator
can read it. In Nuked OPN2 a complete scan takes 12 × 42 master clocks. The
next address on **either** port can cut that short, leaving a multiplier,
detune or envelope setting from the previous instrument. Check the interval
from **data to next address** even when the register values all look correct.

Keep the address increment after `LDI`. Two `DEC E` instructions, `ADD A,4`,
a taken `DJNZ` and the next address store give 35 Z80 T-states (525 master
clocks). B counts the operators and C starts at the same value so `LDI` never
borrows from B. This timing check covers the operator scan in the emulator.
It does not establish a general YM2612 busy time on hardware.

### Binary inputs

A `.bin` is **raw by default**. It must already use KeH's relative music format.
The packer compresses it if the encoding saves space.
For an already compressed, headerless Kosinski+ file, specify:

```ini
[Imported]
Title=Imported song
File=Imported.bin
BinaryFormat=KosinskiPlus
```

Ordinary ASM and raw inputs can decode to at most `$2000` bytes, the size of
one MD staging slot. An encoding must be strictly smaller than the decoded
score for the packer to choose it automatically.

Explicit `BinaryFormat=KosinskiPlus` inputs must decode to between 1 and
`$2000` bytes. Invalid backreferences, truncated streams, trailing data and
output overflow fail the build. Decode legacy Saxman inputs before importing.
The playlist's compression flag follows the encoding. Generated Kosinski+
output is round-trip checked against the raw song.

Generated compressed songs live in `sound/generated/<music ID>_cmp.bin`;
`OutputFile`, `Size`, `UncompressedSize`, `IsCompressed`, and `MD5` in the INI are
computed metadata. The superseded compressed copies beside the sources have
been removed.

### Experimental score streaming

The main 68000 prepares a requested score in one of three `$2000` MD RAM
slots. The slots protect the live score, a saved 1-up return, and the next
score being prepared. Compressed scores use the existing CD Kosinski+ job
and output copy. Raw scores copy from ROM. The live slot stays immutable
while KeH reads it.

The restart/interrupt vector block is packed without alignment directives:
all spare bytes hold existing driver state, and fixed addresses are asserted.
The coordination dispatch and channel tables use low-byte indexing in
the SFX window. Assembly verifies that each table fits within a page. Fade-in
and fade-out share a single melodic-track loop, with separate legacy FM/PSG
limits. Speed-shoe commands share live/saved state selection. Music/SFX channel
selection and override marking use shared helpers, as do the fixed-volume
PSG fade/resume writes and FM key command tail. FM note preparation falls
through directly into the frequency writer before the key-on command. The IRQ-to-DPCM
gap is filled by the ROM-voice helper, FM carrier-mask table and six bytes
of streaming state. The DPCM table stays at $100, with an exact-address
assertion instead of page alignment.

The DAC pan shadow, MD-published ready flags, and resident/paged score base
are stored in the immediate operands of their consuming instructions.
The MD streaming code writes the latter two by symbol under bus ownership;
other readers still address the same operand bytes. The vacated DAC pan
vector byte holds the ready slot, preserving all fixed restart addresses.
DAC request setup retains the sample number in B instead of rereading its
pending-byte shadow. No sample playback loop is changed.

Seven immutable driver tables (123 bytes) reside in the SFX ROM window:
track pointers, command/coordination dispatch, default channel IDs and ONCHI
sequence. The IRQ selects this bank before fades/dispatch; SEGA sample exit
selects it before instrument restoration. The DAC decode table and fixed
restart-vector data stay in RAM. All audio banks, including the last DAC
bank, accept the existing generated largest-first compressed-art catalog;
no asset has a fixed bank assignment. Audio takes precedence and placement
flags prevent duplicate archives. The last bank still has no forced padding.

The cache stays at 26 × 64 bytes ($680) including four voice slots.
GHZ, EHZ and ALZ stream at this size. The extra $100 bytes before the
cache are available for driver code. Keep the $1500 boundary when adding
commands.

The 128 PSG periods and twelve FM F-numbers live in the existing SFX ROM
bank, in little-endian order. No additional bank switch is needed in the
normal sequencing path. This releases 280 bytes of uncompressed driver RAM;
the compressed ROM reservation is independent of the $1500 RAM limit.

Phase 4 begins with one three-byte coordination command ($ED), shared by
`smpsSetLFO` (YM $22), `smpsSetPanAMSFMS` ($B4), and `smpsFMCommand`
(operator bases $30–$8C, channel selected by the current track). Global LFO
is music-owned, reset on song changes/full stops, and saved/restored by the
extra-life context. Full pan/AMS/FMS replaces all bits and uses the existing
override/DAC-aware pan writer. Direct operator writes are transient, skipped
on DAC/PSG or overridden tracks; arbitrary global, frequency, key-on,
algorithm and SSG-EG writes are intentionally not exposed by this command.
The latter use `smpsFMSynthesis id` (ED 05). IDs 0–31 select ROM-backed
four-operator SSG-EG profiles; 16–31 also select FM3 special mode with
three signed frequency offsets, leaving operator 4 at the base pitch.
Profiles are authored in `sound/PSG Envelopes.asm`. They persist in the
track's packed PanEnv field, including across override and 1-up restore;
panning and literal-frequency bits are independent. Every voice upload
writes all four SSG-EG registers, including the disabled profile. FM3
reasserts the current mode and all three special frequencies on each
frequency update before key-on. The instrument supplies suitable AR values.
This is a preset-based implementation, not arbitrary inline four-operator
parameters or CSM/timer control. Literal
frequency mode is available with `smpsAltFreqMode 1` and `smpsRawFrequency
frequency,duration`; signed transpose is added in native frequency units.
Zero is rest, and normal coordination flags remain valid between raw events.
The original four-byte slide event format is not used: pitch sliding is
controlled by the independent ED slide command.

Phase 3 articulation extends ED with selectors 0–3: FM volume envelopes
(`smpsFMVolEnv id,mask`), modulation envelopes (`smpsModEnv id`), signed
one-way frequency sliding (`smpsPitchSlide delta`), and panning envelopes
(`smpsPanEnv id`). Each table offers three initial curves. FM envelope
attenuation saturates independently of legacy carrier-volume wrap; panning
preserves AMS/FMS and supports looping and held final values. Modulation
envelopes and pitch slides are alternative modes of the original modulation
engine, not simultaneous effects. Slides are native frequency-unit bends,
not semitone-target portamento. Four track bytes store FM and pan state;
modulation modes reuse existing fields. The ten-byte loop/gosub region is unchanged.

Phase 3 starts with a shared ROM volume-envelope pointer lookup and interpreter.
Existing PSG IDs 1–17 and `$80` hold semantics remain unchanged. `$81` restarts
at index zero, `$82,index` jumps within the current envelope, and `$83` mutes
the remainder of the note. A 16-control-command budget prevents malformed
loops from hanging playback. The new tone aliases are `fTone_PulseLoop` ($12),
`fTone_IndexedLoop` ($13), and `fTone_DecayRest` ($14). These use the existing
`smpsPSGvoice` command, so no score encoding or streaming-parser changes are
needed. The shared interpreter is intended for subsequent FM envelope support;
FM envelopes now use the same reader, with independent operator masks. Reset and jump semantics are
inspired by Flamedriver, without changing KeH's existing hold opcode.

KeH keeps the FM, PSG, DAC and SFX updates on the Z80. Read-only PSG envelopes
live in `sound/PSG Envelopes.asm` in the SFX ROM bank. One bank switch before
the track updates serves envelopes, universal patches and SFX; the DAC path
selects its own bank afterward. This reclaims 454 Z80 bytes without adding a
bank switch to an ordinary tick. ROM envelope reads incur the cartridge's
normal wait states. Larger scores use logical pointers and a 26-slot cache of
64-byte pages (previously 30). Four slots retain the
first instrument pages across section changes. Scores that fit the cache use
direct reads and invalidate only the slots they overwrite.

When a page misses, the Z80 writes its number to a byte in MD RAM through
its banked window. VBlank exits, frame waits and longer CD operations check
that byte before requesting the Z80 bus. A grant copies the requested page
and clears the mailbox before releasing the Z80. The MD never waits for the
rest of a normal sound tick. PAL can also refill during its existing VBlank
delay. CD decode word copies check for requests between 256-byte blocks.

A held note can leave a branch or page boundary ahead of a track. The Z80
sends a lookahead hint in that case. Only the idle frame wait uses it, and
only if the Z80 has finished its tick with time before the next VBlank or
water-palette split. A hint held near the split remains pending until the
split runs or a new tick replaces it. The MD follows a bounded number of
upcoming commands and can preload up to six missing pages, including an
instrument that crosses a page boundary. A short PAL tick can finish in
VBlank or on the preceding $FF scanline. Both leave the hint pending.
The grant has a scanline deadline and a six-page cap. An unfinished sweep
requests another pass after the next sound tick.

For paged tracks with 1–16 ticks remaining the idle MD can advance up to
eight leading F6 jumps, F7 counted loops, F8 calls and E3 returns. It holds
the bus, checks the tick is idle, and updates the live cursor, loop counters
and return stack using byte accesses. It stops before any musical command.
Live modulation and cross-page instrument reads still use local Z80 state.

The drowning warning and the return after refilling air use
`Music_QueueAir`. It publishes the song hint and writes the full
`zMusicSongRequest` while holding the bus. The request survives a simultaneous
splash or inhalation and the clearing of the immediate queue at song startup.
While `zMusicStarting` is set, `zFinishMusicTick` leaves the page-zero request
in the shared mailbox. A deferred song or lookahead hint can be posted once
the header is ready.

Fresh starts are asynchronous. KeH retires the outgoing music without muting
active SFX, requests its initial cache, and returns to the ordinary SFX/DAC
update instead of waiting inside the IRQ. The MD batches the header, opening
command spans and selected instruments after KeH has released the old cache.
The header tick can prime a leading pan, modulation and voice on FM1 and FM2,
which have no SFX owners. All channels begin their first notes together on
the next tick. SFX keep updating while the cache is pending. Preparing an MD staging slot never writes
over the live Z80 cache. Saved 1-up restoration retains its existing refill path.

Song requests and cache refills share the mailbox. Publishing a staged score
checks the short Z80 slot-change lock, so note playback can keep running
while the MD prepares a different score.

## Reusing bank padding

The SFX bank starts at `$8000` and the three DAC banks follow at `$10000`,
`$18000` and `$20000`. The Sega PCM sample follows the last DAC bank.
`_inc/ROM Audio Banks.asm` assembles this block after the low-address scene
entry points. Palette payloads live with the later assets so they leave room
for those entry points to grow. Compressed music uses full ROM pointers.

Add independently addressed Nemesis or moduled Kosinski Plus archives to
`_definitions/Sound Bank Art.txt` to make them eligible for packing. The ROM
build reads their file sizes and emits the placement list and CD decompression
spans from that catalog. The assembler fills the gap before the first bank and
each tail before a subsequent bank, using the largest remaining archive that
fits. Remaining art assembles with the ordinary assets. Sprite mappings
assemble at the end of `md-main.asm` in object ID order.

The `SoundBankAssets kind,bank` hook runs before `finishBank` checks the audio
and art together. The packer reserves any alignment byte along with the
archive, so changes to the generated audio banks can shift the art between
tails without delaying the next bank.

## Cache and failures

`.sound-build/music-cache.ini` hashes the song, literal transitive source/binary
includes, shared macros, DAC IDs, assembler, converter and packer. A changed dependency triggers a rebuild; missing compressed output also
triggers one. The local cache is ignored by Git. `KEHmusic /clean` or
`KEHmusic --clean` rebuilds every song.

`KEHmusic --tools-dir PATH` or `KEH_TOOLS_DIR` overrides native tool selection.
Assembler/converter failures stop the packer and the ROM build with a nonzero
exit status. Each rebuilt song uses a new `.sound-build/music-<id>/` directory
so an open handle to a previous wrapper cannot block the next song on Windows.
Successful builds try to remove the directory. Failures report its path and
leave the `music.*` assembly and `music-kos.*` compression files for diagnosis.
The build also stops for invalid or oversized music or DAC data.

## Pause and frame advancement

The FM and PSG note/coordination parser is shared, without adding a stack
frame (stop commands unwind the parser directly). DAC parsing stays separate.
FM carrier masks and PSG noise settings overlay one byte; the 45-byte track
retains the full ten-byte loop/subroutine region. Native checks cover both
melodic parsers and verify the unchanged cache boundary.

The Z80's uncompressed code must end at or before `zMusicData = $1500`;
26 64-byte cache slots remain reserved. The page map, voice scratch and
stack stay at $1B80, $1C00 and $1C48. Reserve at least 44 bytes for the
stack above the last patch byte. `--timing` reports the lowest stack write
and rejects an overlap with voice scratch. `Size_of_Snd_driver_guess` is
only the cartridge's compressed-driver reservation and is independent of
that RAM boundary.

The experimental driver uses a persistent MD-owned pause request and a
separate Z80-owned applied state. Resume restores panning and continues
sequencing in the same interrupt. Pause mutes and keys off FM without
destroying instruments. Resume retriggers sounding FM notes without changing
their score, note-fill or no-attack state, and restores fixed-volume PSG
tracks. Enveloped PSG tracks resume normal updates. PCM/DPCM pause redirects
the existing loop targets to retain unfinished samples and priority flags.
The DAC pan shadow preserves FM6 routing. The destructive SEGA PCM restore
path remains separate. PAL already doubles every fifth eligible music tick.
The design draws on [Flamedriver](https://github.com/flamewing/flamedriver)
(BSD-0-Clause). In-game slow-motion and audio validation is still required.

## Validation

The `Windows sound build` workflow checks the shipped Lua launcher and ROM build
from a directory containing spaces, then rebuilds the tools, runs their checks,
and builds the ROM again on a native Windows runner.

```sh
python3 build_tools/sound/build.py --check
python3 build_tools/check_sound_tools.py --mono /path/to/mono --bus-macros
python3 build_tools/check_sound_playback.py --core /path/to/genesis_plus_gx_libretro.so \
	--effects --jingles --priority --switches --startup
python3 build_tools/check_sound_playback.py --core /path/to/genesis_plus_gx_libretro.so \
	--pal --songs GHZ EHZ GGZ1 RRZ1 HTZ HPZ GRGZ2 LBZ2_S3 EndLevel ExtraLife
python3 build_tools/check_sound_playback.py --core CORE --system-directory BIOS \
	--demos --songs SBZ --timing --startup
```

`check_sound_driver.py --core CORE --system-directory BIOS --mono MONO
--output test-results/sound-driver` exercises the compiled Z80 handlers and a
disposable expanded project in a path containing spaces. It checks all 256
absolute-volume arguments for FM and PSG, both carrier volume modes,
unchanged modulator levels, all 35 UVB patch resolutions, Ristar's offset
sequence and unaffected SFX notes. It also executes the SEGA PCM loop at its
original sample cadence and checks interrupts from either request byte. The
pause fixture executes the actual IRQ dispatch and frozen DAC wait loops,
checks FM/PSG restoration, track/priority/fade state and 1-up ownership, and
counts 60 music updates from 50 PAL ticks. It measures operator write spacing
on all six FM channels and compares a resumed bend with uninterrupted playback
on special FM4/FM5, special noise and music PSG1. The PSG fixture checks the period used for Egg Utopia's transposed noise note. The live fixture assigns
music `$100`, its 1-up `$101` and SFX `$200`, preserves reserved flag bits,
checks three-digit cursor rendering/wrapping, all seven global commands,
UVB music/SFX with the first and last patches, special-stop restoration and
invalid IDs. Its generated scores and ROM stay in the supplied output folder.

The optional playback check uses the existing libretro harness, NumPy, and
Pillow. Genesis Plus GX must expose the `work_ram`, `vram`, and `zram` symbols.
The shared runner also accepts unmodified ClownMDEmu libretro cores, using their
advertised memory maps and actual audio sample rate; enable the CD add-on,
overseas region and selected TV standard through core options. `--switches`
still requires Genesis Plus GX's exported Z80 CPU/bus callbacks. Reports and selected WAVs go under
`.sound-build`. It boots the real game, enters sound test, and plays through the
actual 68000/Z80/YM2612/PSG paths.

For source optimization, retain the preceding ROM, matching listing and
`music.ini`, then compare against the rebuilt checkout:

```sh
python3 build_tools/check_music_sequences.py \
  --reference-rom /path/to/before.bin --reference-listing /path/to/before.lst \
  --reference-ini /path/to/music.ini --output test-results/music-sequences/report.json
```

This independently reads each ROM's playlist and compressed data, expands relative
calls/jumps/counted loops, checks stack/counter overlap, and compares complete
channel streams past their loop boundaries. Headers, playlist behavior flags,
computed note durations, bare duration events, commands and selected instruments
must match. Finite tracks must terminate at the same event.

Add `--core CORE --system-directory BIOS` for real Mode 1 playback comparisons
of every changed song. The default budget covers the introduction and two
complete channel loops; `--pal` repeats in PAL and `--songs` restricts selection.
Use `--include-unchanged` for codec/driver changes whose decoded songs remain
identical. The listing selects the Kosinski+ decoder or the retained historical
Saxman reader for each ROM. Select looping tracks for long runtime comparisons;
use the jingle checks below for finite 1-up tracks that restore another song.
`--frames` is a shorter diagnostic override. Each frame's musical Z80 state,
including tempo, duration, pitch, modulation and the actual instrument patch,
must match after at most eight frames of load-start alignment. Relocated data,
voice/modulation pointers, return addresses and loop counters are excluded.
Audio callbacks must also produce non-silent output. These checks establish
musical equivalence; they do not claim identical sub-frame YM/DAC write timing
or reduced Z80 execution cost. Reports/state captures stay in the supplied
ignored output directory.

`check_sound_playback.py --demos` selects Nuked OPN2 in Genesis Plus GX and
lets the title run through GHZ, CPZ, EHZ and HPZ before entering sound test.
Run again with `--pal`. Each demo must use its listed zone, act and theme,
load both music and effect patches and complete one sound IRQ per frame.
The trace checks operator timing across scene changes using the same Z80
exports as `--switches`. The report records patch counts and minimum spacing.
This checks bus timing. Inspecting internal operator values requires separate
core instrumentation.

`check_sound_playback.py --startup` checks the actual 1,3,5,7 sound-test code,
4/5/6 to entry 7, and a staged return to 7. The confirmation ring must have the
same complete per-frame duration sequence as the ring played alone.
`RingSoundToggle` survives scene changes. The left ring lasts 36 SFX updates
and the right lasts 37 because its first note lasts one extra tick.
The startup must finish and the Z80 IRQ must not remain busy across
an output-frame boundary in the opening window. WAV headers use the core's
reported sample rate. These frame checks complement cycle-level diagnostics;
they do not establish a worst-case IRQ budget for every score and gameplay load.
The NTSC check also runs on stock ClownMDEmu 1.6.12. When that core exposes a
cache wait across a frame boundary, it also queues a cached 1-up via B during
that wait and requires restoration of initialized FM tracks in the new score.
Later music requests wait for header initialization before a jingle can back up
the current tracks.

ClownMDEmu 1.6.12 PAL Mode 1 boot cannot reach sound test because the pre-existing PAL wait polls the unimplemented CD
stopwatch register; use Genesis Plus GX for PAL validation.

`check_sound_playback.py --priority` checks the compiled bumper callers, normal
queue arbitration throughout Continue, its staggered final channel stops, an
unrelated PSG effect finishing, equal-priority retriggering, and priority release.
Its `--jingles` cases exercise Extra Life and Double Life with GHZ, Launch
Base 2 and S3 Menu, checking the restored score, voice and data.

`check_sound_playback.py --switches` selects every song through the actual
level-select input path in four uninterrupted playlist passes, at
2/5/12/24-frame intervals. It traces real Z80 DAC writes and checks each DPCM delta against the
previous accumulator, with explicit `$80` resets for new samples. It exercises
compressed/raw transitions and interrupted 1-ups, then checks that music settles.
This trace also requires the core's exported `Z80` registers and `z80_writemem`
bus callback. Reports include discontinuities and a local audio capture.

The tool fixtures check original instrument dumps, relative music pointers,
compact SFX headers, modern command conversions, dependency invalidation,
flat music placement, remaining SFX and DAC bank limits, unsupported imports
and invalid or oversized input. Automatic storage fixtures cover an exact
`$2000` fit, `$2001` overflow, incompressible data and a compressed/raw size tie. Every compressed project
song is compared with fresh assembly through an independent Python decoder.
`--bus-macros` also requires Unicorn. It executes the actual 68000 word-transfer
macros across all data registers and odd/even Z80 addresses, exhausts all 65536
word values on D0/even and D7/odd, and checks exact byte accesses, byte order,
source/upper-word preservation, other registers and stack guards. This is a CPU
and access-width check; it does not emulate Z80 bus arbitration or wait states.

For streamed music, use `check_cd_decompression.py` for the codec and
`check_sound_playback.py --timing` for live playback. The Z80 driver consumes
the pages delivered by the streaming service.

Scheduling validation also needs active gameplay. Queue dense scores such as
`GRGZ2`, `DDZ2`, `S3Menu`, `LBZ2_S3` and `Credits` in Scrap Madness acts 1/2,
then exercise water entry, the air countdown and resurfacing in GHZ4/HPZ.
Trace actual page requests and sound-tick completion, including song reloads
after death. A resident score should make no `Music_Service` calls once loaded.
Measure complete service calls through their return, including any interrupt
work, and account for the emulator's cycle counter wrapping between frames.

Cold starts deliberately separate preparation/initialization from their first
notes. The focused sound-test checks do not cover every heavy level reload or
water-music restore. Compare those transitions separately from established
playback; the regular music-state comparison allows startup alignment and
cannot prove first-note latency. The MD has no note-playing fallback.

These are playback and encoding checks, not a claim that every imported song
now duplicates its source game's sound. PSG envelope approximations inherited
from KeH remain, and the macro corrections intentionally change some output.

## Source history

- Packer/SFX source and the enhanced driver contract:
  [MainMemory/s2-sound-driver-plus, `57edda88`](https://github.com/MainMemory/s2-sound-driver-plus/tree/57edda88ae502cbb8c3bb425a00b52ea798e8b76/build_source/KEHmusic).
  The earlier test-branch commit verified that recompiling its packer source
  reproduced the original managed method code, generated ROM, and track audio.
- Final Hydrocity act 1 and S3 absolute-volume reference:
  [sonicretro/skdisasm, `73de97c6`](https://github.com/sonicretro/skdisasm/tree/73de97c6b55055bcb8089c1d55d006b02136f163).
  Final Launch Base 1 references its local shared Launch Base bank; none of its
  four used patches duplicates the current UVB. Local `$03` is closest to UVB
  `$06`, but differs in one detune value and two TL values, even ignoring TL
  marker bits. Hydrocity 1 explicitly selects the UVB. KeH retains its cache-aware voice resolver; S3&K's
  repeated-add instrument indexing is not a faster replacement.
- Ristar ONCHI reference: `SMPS_FMExtraKeyDelta` / `FMKeyDeltaArray` in
  [the annotated disassembly, `8165556e`](https://github.com/Ushupiuck/ristar/blob/8165556e3b9fe082b9065d293d6676e52369d273/Ristar%20(UE)%20%5B!%5D%2020240228.asm).
- Modern macro formats/names:
  [sonicretro/s2disasm, `4ef457c1`](https://github.com/sonicretro/s2disasm/blob/4ef457c18fc4902396c43ab06fabc119ac6ecb64/sound/_smps2asm_inc.asm).
- Kosinski+ format and 68000 reference:
  [`_inc/KosinskiPlus.asm`](../../_inc/KosinskiPlus.asm) and its internal include,
  originally by Flamewing/vladikcomper with Clownacy's improvements. The Z80
  implementation ports that format with sentinel-bit parsing and a
  self-modified displacement; it does not embed 68000 machine code.
- Host compression uses the project's bundled
  [Clownacy/p2bin](https://github.com/Clownacy/p2bin). The C# and Python readers
  independently validate its streams.

The runtime retains the fix for restoring uncompressed music after a 1-up.
Its multi-channel SFX priority lifetime is described above.

### Blue Spheres

The existing `SpecialStage` entry is Sonic 2's tune, not S3&K's. `BlueSpheres`
appends the original S3&K song without shifting existing IDs. The S3-family
score uses the existing DAC entries `dKickS3`, `dQuickLooseSnare` and
`dElectricHighTom`/`MidTom`/`LowTom`, and existing S3 PSG envelope aliases.
The editable SFX entries `BlueSphere`, `AllSpheres` and `Perfect` are the
original S3&K effects 65, 66 and 68, appended after existing SFX. The two
multi-channel fanfares are high-priority effects, not replacement background
music. Source: sonicretro/skdisasm 5ce792968973cdf6a5b4858a01d28af9d9f151b7.
