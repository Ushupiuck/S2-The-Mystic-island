# Building and testing

Run commands from the repository root. Windows uses `build.bat`; Linux/BSD use
`lua build.lua`, the matching bundled native tools and Mono for the sound
packers. The sole target is Mega-CD Mode 1. A successful build produces
`s2built.bin`, `md-main.lst` and generated sprite bounds. Keep each ROM with its
matching listing. See [AGENTS.md](../AGENTS.md) for Windows compatibility checks
and [the sound guide](../build_tools/sound/README.md) for packer builds.
The default advanced-handler build also produces `s2built.debug.bin` with its
own `md-main.debug.lst` and appends debugger symbols to both ROMs.

## Windows build download

In GitHub Actions, open **Windows sound build** and choose **Run workflow**
to build a branch on demand. When the run passes both builds and the sound
tool checks, download **s2built.bin** from **Artifacts**. Open the downloaded
Mode 1 cartridge image directly in ClownMDEmu.
Object-source changes on the workflow's configured branches also trigger the
build automatically, so an object-only fix gets its own downloadable ROM.

## Dependencies and fixture boundaries

Linux x86-64 includes a static `build_tools/Linux-x86_64/convsym` for the
advanced handler; Windows retains its bundled `convsym.exe`. The Linux tool is
from [md-modules](https://github.com/vladikcomper/md-modules), revision
`f08223bb35f95c5e3a94225fe325f77de5a73740`; its MIT notice is alongside the binary.
To rebuild, install a C++23 compiler and PCRE2's static development library.
In `utils/convsym/src/main.cpp`, cast `pcre2ErrorMessage` to
`reinterpret_cast<const char*>(pcre2ErrorMessage)` in the regex-error logger;
this adapts PCRE2's unsigned-byte string to the formatter without changing the
symbol format. From `utils/convsym`, run:

```sh
g++ -std=c++23 -fno-plt -O2 -ffunction-sections -fdata-sections -I../lib src/main.cpp -static -Wl,--gc-sections -lpcre2-8 -s -o ../../build/utils/convsym
make test
```

Python checks require Python 3. Native 68000 fixtures need Unicorn. Emulator
runners need NumPy, Pillow and a Genesis Plus GX libretro library exporting the
RAM/VRAM and CPU symbols used by `genesis_test_core.py`; ordinary distributed
cores may omit them. No graphical frontend is needed.

The shared runner keeps a copy of the most recent video buffer and converts it
to RGB on the first access to `g.video`. A duplicate frame keeps the previous
image. Use `g.read_bytes(address, size)` and `g.read_vram(address, size)` for
contiguous reads in bus order. `g.live_slots()` takes a snapshot of the dynamic
object pool. Start a new scan after advancing the game or changing RAM.

Native fixtures intercept DMA and CD request boundaries. Use
`machine.watch_code(callback, *labels)` for additional addresses. Subclasses
that override `hook` or `dispatch_hook` still receive every instruction.
Memory access checks remain active in both modes. The listing reader caches
the symbol table by content and returns a separate dictionary to each fixture.

The shared libretro runner also reads stock ClownMDEmu's advertised RAM maps.
Its VRAM API exposes bytes in VDP order; `WordSwappedVRAM` preserves the existing
fixtures' Genesis Plus GX word-storage indexing for both reads and writes.
Clown also expands normal CRAM colors to the full four-bit range before RGB565
conversion; exact pixel checks account for that difference explicitly.
Sound-test `--startup` and the GHZ pilot scene run there in NTSC; CPU/bus tracing
still requires Genesis Plus GX exports. This does not make every existing
fixture core-independent: ClownMDEmu 1.6.12 cannot complete this project's PAL
stopwatch wait. The full Mecha fight remains verified in Genesis Plus GX;
it has not been rerun in Clown since correcting the harness's VRAM byte order.
See the sound guide for audio-specific boundaries. Word-ID, global-command,
ONCHI and universal-bank checks are in `check_sound_driver.py`; its expanded
playlist is built in a disposable project copy. Existing-song regression checks
compare actual musical states, while the final Hydrocity 1 import exercises
the UVB through a complete score.

For music and SFX sharing channels, run `check_sound_playback.py` with
`--demos --songs SBZ --timing --startup` in both regions on Genesis Plus GX.
The [sound checks](../build_tools/sound/README.md#validation) follow the full
title demo rotation, including YM2612 operator writes across scene changes.
The native driver checks compare held pitches before and after an interruption.

For streaming changes, add `--timing` to `check_sound_playback.py` and run
again with `--pal`. With no song filter it traces every score larger than
the cache. For a focused run use `--songs GHZ EHZ ALZ GRGZ1 GRGZ2 GGZ1 RRZ1 Credits`.
It watches the real Z80 busy stores and requires one IRQ entry and exit
per video frame over an introduction and two loop lengths. It reports peak
master clocks, lowest stack address and page requests. This checks the sound-test scene. Level
reloads and real hardware need separate testing. The native driver test
also verifies both YM ports, FM6 drum arbitration and PSG owner restoration.

Use a fresh process for each ROM/region: this core cannot reliably unload and
reload different cartridges in one process. Give every run its own output
folder. Runners have different interfaces; inspect `--help` before copying
options. Fixtures that press Start on the title use `Genesis.title_ready()`
to wait until Start opens the menu. Most use `--player 0`/`2` for Sonic/Tails,
while card and rotating-stage player checks use `1`/`2`. Only pass
`--pal` or `--system-directory` where offered.

`native_test_core.py` owns reusable `Native`/`Manager` fixtures without executing
a test suite on import. Its second Unicorn CPU executes CD terrain/placement
requests at the mailbox boundary. This checks algorithms and caller ABI, not
bus scheduling. Native sound, allocation or DMA stubs are documented in each
runner. Whole-frame measurements must advance both emulated CPUs and include
mailbox waits, registration, reset and transfer work.

RAM writes usually establish scenes, initial state or fault injection; movement,
collision and rendering then execute the built game. Such fixtures are not
complete controller-only level playthroughs. A Git/ROM reference must match the
operation being compared, not merely be the parent commit. Historical migration
comparisons cannot forbid later intentional art, palette or layout edits.

## Gameplay exception diagnostics

`AdvancedHandler = 1` in `md-main.asm` and `advanced_error_handler = true` in
`build.lua` are enabled together. Keep both settings synchronized when choosing
the legacy handler. The bundled MD Debugger 2.6 is distributed as preassembled
data in `ErrorHandler.asm`; `_definitions/Debugger.asm` configures it, and
`SampleDebugger.asm` owns its game-state page. That page reads Sonic's frame
as a byte and displays the SST's actual code pointers as six-digit, 24-bit
addresses, five slots per row so the complete pool fits on the page. The debugger
reads its appended symbol table through the `EndOfRom` pointer. This keeps
symbol lookup working with the sprite mappings at the end of the ROM.

For an address error, record the first page's **Address** (bad memory access)
and **Offset** (stacked exception PC), including the symbol names. A opens
address-register symbols, B the backtrace and C the game-state page. C does
not resume gameplay with this handler. Retain the exact ROM and matching
listing; an Offset may point after the instruction that failed.

With Genesis Plus GX, `Genesis.run()` stops on either handler and saves
`cpu-error.json`, `.state`, `.ram` and `.png` in the runner's output folder.
The JSON identifies the ROM hash and current handler registers; it does not
pretend those registers are the original fault's register dump. RAM is saved
in Mega Drive address order, and the state includes both emulated CPUs.
Genesis Plus GX checks the PC from `SampleDebugger` up to `AdvancedHandler_End`
after each video frame. The mappings and live object loop follow that range.
ClownMDEmu does not provide automatic exception capture. Deliberate handler tests
may set `check_exceptions=False` to inspect the error UI.

```sh
python build_tools/check_error_handler.py --rom s2built.bin --listing md-main.lst --core /path/to/genesis_plus_gx_libretro.so --system-directory /path/to/mode1-fixture --output test-results/handler
python build_tools/check_ghz_loading.py --rom s2built.bin --listing md-main.lst --core /path/to/genesis_plus_gx_libretro.so --system-directory /path/to/mode1-fixture --output test-results/ghz-loading
```

The handler check injects an odd word read in RAM, verifies automatic capture
and state restoration, then opens C and requires the original Address/Offset
to survive. The GHZ probe first runs a deterministic queued-slot reuse case:
RAM orchestration calls the real display service, Bomb fuse teardown, allocator
and renderer in sequence. The freed fuse slot must be reusable for an object
with a nonzero code pointer and null mappings without reaching the renderer.
This does not change ROM instructions or depend on reproducing a rare timing.
The subsequent gameplay probe starts with Sonic and Tails before either power-up,
varies idle/pickup order, fills none/some/most free dynamic slots with valid
ring objects, and collects invincibility and speed shoes. Act 1 uses Debug
placement and real collisions; `--act 2`/`3` stage each monitor break instead.
The following controller run retains character physics, companion AI, level
placements, CD jobs and VBlank. It records the last 120 frames on failure.
Use `--pal`, `--trials N` and `--frames N` for other run budgets. Passing this
gameplay probe alone does not establish that every lifetime bug is fixed; pair
it with the deterministic regressions and source review below.

## GHZ Act 2 bridges

At `$05A8,$0318` and `$05C8,$03A8`, both bridges are visible together.
Stand near the middle of each to check bending. With a second controller,
put Sonic on one and Tails on the other, then swap them. Each occupied bridge
should bend, and leaving one should let it straighten while the other stays
loaded. The former upper bridge had three coincident placement records.
Each reclaimed the rider before the preceding copy could advance its bend.

## Source and asset checks

After a normal build, the common checks are:

```sh
python build_tools/check_ram_ranges.py
python build_tools/check_object_layouts.py
python build_tools/check_word_subtypes.py
python build_tools/check_render_flips.py
python build_tools/check_sprite_bounds.py
python build_tools/check_sprite_assets.py
python build_tools/check_ghz_vram.py
python build_tools/check_ehz_boss.py
python build_tools/check_object_manager.py
```

| Runner in `build_tools/` | What it checks / special inputs |
| --- | --- |
| `check_ram_ranges.py` | Checks packed RAM, time-warp buffers, palette aliases and native `clearRAM` boundaries. Tests exact fills and overflow from 0 through 16 occupied staging slots, slot reuse, a full module queue, cancellation and a 17th request with guards after both queues. Runs every act and era with the largest shared load. `--core CORE --system-directory BIOS` also compares the pole, monitor bodies and spikes to their sources at the first playable frame, then drains 16 archives through CD decoding and VBlank DMA and checks each VRAM guard. Supports `--pal`. |
| `check_object_layouts.py`, `check_word_subtypes.py` | Eight-byte records, word settings, era masks, MD/CD loaders and Debug; rejects duplicate bridge placements; optional `--before-ref`/`--before-listing` audit a specific migration |
| `check_object_manager.py` | Loading/dispatch/deletion, all 768 placements per era, indices above 255, Debug, collision and effect-bank behavior |
| `check_scattered_rings.py` | Original sine reference versus 216 allocation/count/water cases, both-player single rewards and exact sparkle timing, goddess proximity/fifty-emission/full-pool behavior, both-character cage phases, single-piece SAT parity and batched-floor/update parity |
| `check_render_flips.py` | Assembled SAT output for ordinary and attached word frames through `$FFFF`, packed fourth-child X, byte scripts, scenery rows, art cache misses and retries, mixed flips, changing cameras, RAM patch operands, scene resets and slide profiles |
| `check_sprite_bounds.py`, `check_sprite_assets.py` | Compiled mapping geometry, initialization bounds, SST operands and art/DPLC ranges; static scans cannot prove register aliases/runtime indices |
| `check_ghz_vram.py` | All 64 act PLC selections, sprite-bank overlap, spring/support/spike order, seesaws, boss banks and optional mounted-button art |
| `check_sprite_palettes.py` | Shared slots, spring attributes, underwater regeneration, private stage/results art and emeralds. `--s1disasm SOURCE` compares decoded Basaran and SMZ2 Eggman pixels. `--reference REV` checks migration-specific RGB values. |
| `check_card_art.py` | Card/signpost glyphs and DPLCs, queue backpressure, all 600 finish times, secret-bonus tally and Mecha's masked palette load |
| `check_raw_plc.py` | Raw PLC size and address boundaries, DMA queue backpressure, ordered transfers and queue drain |
| `check_end_art.py` | Typed resident PLC admission, codec tags, register preservation, yield/retry and final-DMA ownership; `--native` or `--core CORE` |
| `check_fire_art.py` | Source masks, warm slots, six mappings, pipe/atlas isolation and eight EHZ/HTZ module lists; optional `--s1disasm SOURCE` and `--reference REV` |

Regenerate assets with their owning `build_*`/`import_*` tool, then check the
diff and reproduce it a second time. An unreferenced importer may still be the
authoritative producer of checked-in art. Source ownership and palette/VRAM
contracts belong in [Sprites and VRAM](Sprites-and-VRAM.md); level import
commands and pinned revisions belong in [Levels](Levels.md#sources-and-regeneration).

Useful non-writing generator checks include:

```sh
python build_tools/build_player_effect_art.py --check
python build_tools/build_spring_art.py --check
python build_tools/build_seesaw_art.py --check
python build_tools/build_ehz_waterfall_art.py --check
python build_tools/build_ehz_reflection_art.py --check
python build_tools/build_ehz2_waterfall_art.py --check
python build_tools/pack_scrap_sprites.py --source /path/to/s1disasm --rom s2built.bin --listing md-main.lst --check
```

The atlas check decodes legacy Nemesis source sheets; the runtime atlas
uses moduled Kosinski+. `build_seesaw_art.py --source
/path/to/s1disasm --check` additionally compares original art/mappings. The
life-portrait/name producer is `build_life_art.py`; the life HUD PLCs reuse
portraits from `build_monitor_art.py`'s raw icon bank and load raw name strips.
`check_monitor_art.py` verifies their queue records and exact ROM pixels;
`check_card_screens.py --case normal` checks the rendered HUD and results.
`check_sprite_assets.py` verifies the [HUD cues](Sprites-and-VRAM.md#hud-pattern-cues)
against all 18 glyph pointers, 100 decimal pairs, 60 frame pairs and the
startup field layout. `check_card_art.py` runs the assembled HUD in Unicorn
and counts data-port writes for startup, clock rollovers, forced refresh,
score carries, ring spills, changing bonuses and Debug entry, movement
and re-entry.
It checks that these updates enqueue no DMA. The counts measure tile
traffic only. Use the emulator checks for the resulting display.
`check_debug_states.py` compares all seven timer tiles through every frame of
a second, minute rollover, the final hundredths and Debug transitions.
It checks a full seven-digit score and the column positions of all three
counters in the live sprite table. The card checks distinguish the small
gold captions from the single-color ACT digit. The Blue Spheres campaign
check compares live tally tiles with the level-select glyphs.
`check_over_screen_input.py` tests Debug immediately before and after a
void death removes the player, a monitor death near timeout, and spike
contact on either side of the timeout tick. It checks the frozen timer
tiles, the 60-tick restart and both cards. `check_drowning_input.py` covers
air expiry at 9:58 and 9:59 with one or three lives and verifies that
companion drowning leaves the clock running. The drowning check accepts
`--player 0`, `2` or `3`. The Over check accepts all six party modes. In
paired modes it keeps CPU Tails active during the void test, checks his
target against the last recorded history during the countdown and verifies
that he resumes following after both a restart and a Debug rescue.
Shared UI regeneration runs
`build_hud_art.py`, then `build_card_art.py` and `build_special_results_art.py`.
These write outputs; do not invoke them just to inspect source.

`check_ring_spill_performance.py --core CORE --system-directory BIOS --output OUTPUT`
collects fifty real pickup objects, then takes a real spike hit on authored SMZ
terrain. The spike and pickups are test fixtures; no level placements are saved.
It compares the same hurt state with and without its 32 scattered objects,
leaving Tails AI, sound, terrain and VBlank scheduling active. It records the hit
frame, game updates per video frame and ring lifetime, stopping at death/scene
exit rather than counting reloads as gameplay stalls. Use `--scene girders` or
`--scene stompers` for SMZ1's lower route, `--act 2 --scene start`, `--player 2`
and `--pal` for the other variants. The stomper fixture starts on the authored
slope near `$0940,$0600` and can still miss updates with a full spill. Use
`--probe` to record that known limitation or an older ROM's trace. The start
and girder scenes require zero missed updates.

Use `--scene bridge --player 5` for Tails & Tails on GHZ1's final bridge.
This fixture seeds 50 rings and places P1 above the resident left Chopper
at X `$1F80`, with the companion 48 pixels behind and no controller input.
Both runs must last 330 video frames after contact. The full spill allows up
to three missed updates on NTSC or one with `--pal`. The control removes the
rings after contact, so both runs can include a delayed frame from allocation.
These checks measure the game scheduler in the emulator. Host presentation
timing and performance on hardware can differ.

For the ring-spill/monitor scene, run `check_scattered_rings.py` with `--core`,
`--system-directory` and `--output test-results/rings/report.json`, then add
`--pal` for PAL. Sonic's no-pickup flashing interval stays active while Tails
recovers a real 32-ring spill. The scene also checks all four loaded monitor
icons. Native cases execute all 256 act/preset Debug placements.

`python build_tools/check_checkpoint.py --output test-results/checkpoint.json`
checks all three functions of `$79`, both actors, contact boundaries, full pools,
recycled parent/child slots, zero handles, independent path filtering, persistent
consumption, red after a touch below 20 rings, and the complete orbit/spin lifetimes. It compares the compact
editor pixels against the real runtime art banks. With `--core`,
`--system-directory` and optional `--pal`, it visits every MMZ1 era plus solo
Tails in GHZ, checks real seed/head VRAM, verifies all five heads in the linked
hardware SAT, and activates both time-post directions without changing the
checkpoint snapshot. The travel scenes verify all 20 Act-1 and 18 Act-2 resident
sprite banks after eight cold era entries and twelve complete era reloads.
Before each transition, fixture writes corrupt the outgoing banks; the actual
loader must restore HUD/sparkles, pole, monitor bodies, spikes, primary, Extra,
per-act module, explosion and animal art with VRAM CLEAR ON.
Those twelve cases preset the final charge update. An additional MMZ2 Present
scene touches the authored FUTURE post at `$0011,$02E8`, drops onto the wheel at
`$0170,$02D0`, holds Right through the full charge and verifies Bad Future art
after arrival. Coordinates and damage flashing establish that approach; wheel,
terrain, charge and reload execute normally. This remains a focused route fixture.
`python build_tools/build_checkpoint_art.py --check` checks generated outputs.

`python build_tools/check_starpost_bonus.py --output test-results/starpost-native.json`
checks the 20-ring threshold, portal-driven orb color, full pools, all 2,048 star
positions against S3&K source arithmetic, main/companion touch gating, lifetime,
shared-bank cache and DMA refusal. Add `--core`, `--system-directory` and optionally `--pal` in a
**separate process** for real stage round trips. Those fixtures break an authored
GHZ1 monitor, defeat an authored Buzz Bomber through player touch, collect a
real layout ring, and activate the authored checkpoint,
verify all three star poses in VRAM and four linked SAT entries, enter the S1
stage with its carried shield, then exercise its actual exit, results and reload.
The return cases check the visible act title card, the first music track,
speed-shoe tempo, and the switch to act music when the last invincibility timer
expires. They cover solo Sonic, solo Tails and Sonic with Tails in Present and
Bad Future, retained time/rings/switches, and death resetting consumed placements.
Native cases also distinguish live owner handles, retired loaded bits, lingering explosions
and composite child data before the suspended CD load.
Fixture writes arrange contacts, monitor break, and the stage's exit state;
these are targeted loader/ownership checks, not full stage playthroughs.

`python build_tools/check_monitor_art.py --output test-results/monitor-art.json`
checks every four-kind combination in both allocation orders for each loaded
HUD portrait (4,032 cache cases), hits/reuse, queue refusal, prior-pass pins,
16-bit wrap, one/two-life awards, icon ascent and expiry across all four flips,
rewards through carrier cleanup, invincibility under a boss lock and authored
viewport demand for both HUD selections. It also checks all 60 slot/HUD poses
against the editor geometry,
shared frame records and the loader's recorded identity after a `Player_mode` change.
Add `--core CORE --system-directory BIOS_DIR`
for all four eras of the selected act in Sonic-and-Tails and solo-Tails modes,
plus solo Sonic. It checks actual SAT tile/position output, simultaneous cached
contents and both life portraits, and ball-breaks both life monitors to verify
their floating images and distinct rewards. A VRAM marker confirms that the
reclaimed four tiles remain untouched. It defaults to Scrap Madness 1; `--zone N --act N`
selects another zero-based act. Add `--pal` for PAL. These are staged rendering and
interaction fixtures, not a level playthrough.

A labelled shared-bank reference and raw dump can be captured from a real
ordinary level without editing its art or ROM:

```sh
python build_tools/dump_level_vram.py --core /path/to/genesis_plus_gx_libretro.so --system-directory /path/to/mode1-fixture --output test-results/shared-vram
```

This tool requires Genesis Plus GX's exported VRAM/packed-CRAM arrays. It defaults
to GHZ Act 1, Sonic + Tails and VRAM CLEAR ON; `--zone`, one-based `--act` (1–4),
`--timezone`, `--pal`, `--frames` and `--palette` select another snapshot. Outputs
are `shared-vram.png`, `scene.png`, VDP-address-order `vram.bin` (65,536 bytes),
MD-word-order `cram.bin` (128 bytes), allocation CSV/JSON and a ZIP containing all
six. The manifest records the ROM hash, source commit, level clock and all phase
PLCs entering reclaimed banks; common spring pixels are compared to their source
to ensure the snapshot finished loading. This is an allocation reference, not a
proof that a visually empty bank is unused. [Sprites and VRAM](Sprites-and-VRAM.md#shared-level-allocations)
owns the shared bank lifetimes and overlay limits.

## Knuckles on Experimental

Run these with the current release ROM and matching listing in the repository
root. The optional source comparison uses the revision in the
[reference notes](S3K-player-reference.md).

```sh
python build_tools/check_knuckles_assets.py --skdisasm /path/to/skdisasm
python build_tools/build_mini_player_art.py --check
python build_tools/check_knuckles.py
```

The asset check compares the assembled maze cues against recolored level
pixels. The native test executes both 68000 programs. It stages player states
and inputs, then checks jumping, turns, dropping, sliding, ledge clearance,
wall jumps, displacement and the two EHZ paths. For every climbing frame,
both sizes, both walls and both paths, it uses the SAT and DPLC pixels to
verify contact with the last empty column. It checks the four-update cadence
in both directions, shared tile runs and the wall-jump origin. It covers monitor solidity
and touch, bosses, projectiles, breakable walls, Dango, time generators,
overhead grips, launch and tunnel interruptions, dust and the full and mini
DPLC sequences. DMA is recorded at the queue boundary. The sound check
records requests for both slide directions at all eight starting phases,
a release on the sound tick and a drop landing. Use sound test `$0ED` and
`$0EE` to hear the effects.

The glide release test loads the actual SMZ1 terrain on both paths with
objects omitted. It checks both sides of the first two trapdoors. Separate
fixtures cover both sizes, the last supported foot, a low tunnel, an upward
rebound and a one-way floor above the feet.

For a controller replay, run `check_player_interactions.py` with `--core`.
After `boot_level` starts Knuckles alone in SMZ1 Present, hold Right for the
entire approach. Run 64 level updates, hold B for 6, release B for 7, then
hold B for 69. Release B at X=469, Y=1172. Knuckles should land on terrain
at Y=1164 and stay there throughout recovery. Waiting 30 updates before
moving repeats the approach with the first door closed instead of open.

For hardware output use the existing core runners. `check_level_pages.py`
selects both new modes and starts a glide. Its 64 act boots use the default
party. `check_special_stage_players.py --player 3` and `--player 4` cover
rolling, palette, Debug modes and exit. `check_magnetic_ring_paths.py --player 4`
uses the authored MMZ2 curtain rings and revolving door in all four eras.
The real stage fixtures position actors or arrange entry conditions. They
do not certify every climbable seam or a full controller-only playthrough.

## Elemental shields and typed hurt regions

Build first. `python build_tools/check_invisible_hazards.py --output test-results/hazards.json` runs all 256 sizes, four damage types, reserved
high-byte fallback, both actors' shield matrix, edges, invincibility/flashing,
Debug suppression, complete shield loss and checkpoint snapshot restoration.
The unchanged `$AC` wall remains harmless. Add the ordinary `--core`,
`--system-directory` and optional `--pal` arguments in a separate process for
GHZ4 contact/DMA/render fixtures. Elemental status injection isolates region
semantics; pickup and abilities have their own check below.

`python build_tools/check_elemental_shields.py --output test-results/shields.json`
executes the 200-case pickup-sharing matrix, all shield animation ticks and
source/bank bounds, one-use abilities in both directions, Fire Shield press
timing at both release speeds, camera tracking across a position buffer wrap,
finite Insta-Shield reach/immunity, bubble rebound on terrain and object tops,
direct landings that skip the rebound, both actors' breathing,
water-flash restoration including replacement, tagged projectile filtering,
queue refusal, bank migration and magnetic ring consumption/release/full pools.
Its native hardware boundaries are sound/DMA; actual instructions execute.
It also compares the stage atlas to the shared palette conversion and projects
magnetic positions through all 256 angles against the grid's sine table.
Stage cases check the half-open attraction edges, ring order with a nearly
full SST pool, release with a later cell edit, and the ghost tag's collision
and animated art before and after solidification.
Stage actions cover 2,560 exact input/vector cases across all angles, shield
kinds and facings; 256 actual wall-probe bubble contacts cover all four normals.

Add `--core PATH --system-directory PATH [--pal]` in a **separate process**
for real monitor rewards, jump-button abilities, mixed shields, original fire
and bubble overflow poses, asymmetric invincibility expiry, stable VRAM bytes
and one-time layout-ring collection. Positions and some animation clocks are
fixtures. These are focused scenes, not complete controller-only playthroughs.
Internal captures must be inspected before reporting visual validation.

`python build_tools/check_magnetic_ring_paths.py --output test-results/magnetic-paths.json`
executes both actors' shared/primary/secondary ring scans, full pools, render
priority, moving/falling pickup filters and collection across a plane change,
including a touch before the ring's own update. Native cases cover pursuit loss
without source teleportation, loose-ring capture edges/guards/full pools,
remaining lifetimes and all fifty real statue emissions for both owners. Locked
pickup bounds match ordinary touches for normal, rolling, ducking and miniature
actors, including the flashing cutoff. Falling pickup sparkles retain foreground
priority.
Add `--core PATH --system-directory PATH [--pal]` in a separate process for
MMZ2's authored foreground/curtain ring clusters and a real revolving-door turn,
with Sonic and Tails in all four eras. The fixture positions actors and isolates
unrelated enemies; a genuinely claimed ring waits until the turn's last two
ticks to exercise the timing-dependent path handoff, then finishes its journey
and awards once. A second run lets it arrive while the real door still locks
the owner's controls. Both actors also attract and collect all fifty statue
emissions in real game updates. These are positioned fixtures, not uninterrupted
controller-only playthroughs. Inspect the internal curtain/foreground and statue
captures.

`check_starpost_bonus.py`'s core cases carry blue/fire/lightning/bubble into the
actual rotating stage and back, across both character selections and eras.
They check the stage's private-palette DMA and live shield state, attract three
real grid rings while the board rotates, verify single awards, exercise real
second button presses at all four cardinal orientations and bubble rebound
against floor/ceiling/side walls, then verify
saved level effects/progress after exit and consumption reset after death.
`check_player_effects.py` retains blue/invincibility/ring regressions;
`check_tunnel_shields.py` verifies the direct shield update at the final owner
position. `import_elemental_shields.py --source PATH --check` includes exact
pixel comparisons for compacted poses and reproducible palette imports.
Audio validation can exercise the appended shield SFX through
`check_sound_playback.py --songs ShieldOnly --effects` with its usual core/BIOS
arguments; the placeholder song filter skips music and checks all SFX for
non-silent PCM. No driver/tool ABI change is needed for these new sources.

## Terrain and independent planes

```sh
python build_tools/check_terrain_collision.py --reference OLD_REF --output test-results/terrain
python build_tools/check_smz_art.py --reference OLD_REF --rom s2built.bin --listing md-main.lst --output test-results/smz-art/report.json
python build_tools/check_plane_engine.py --rom s2built.bin --listing md-main.lst --output test-results/planes/report.json
python build_tools/check_plane_streaming.py --rom s2built.bin --listing md-main.lst --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/planes/game
```

To check the original 256×256 groups, use the AS checkout of
`Ushupiuck/s1disasm` at `05d86b9af90b01d68b53a3e5e1d15aaca8cec953` with
`map256/GHZ.unc`, `map256/SBZ (JP1).unc` and `map256/LZ.unc`. Keep the
associated `levels/` files, including `sbz3.bin` for the fourth LZ act.
The references are Mystic Island revisions before the respective migrations.

```sh
python build_tools/regroup_ghz_chunks.py --s1disasm /path/to/s1disasm --reference 3a046069
python build_tools/regroup_smz_chunks.py --s1disasm /path/to/s1disasm --reference 737777ff
python build_tools/regroup_lz_chunks.py --s1disasm /path/to/s1disasm --reference 737777ff
python build_tools/check_ghz4_loops.py --rom s2built.bin --listing md-main.lst --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/ghz-loops
```

The three migration checks compare the editable banks, archives, layouts
and affected object lists byte for byte. Use each zone's historical check
across the renumbering since equal slot numbers can name different pieces.
Only use `--write` with untouched inputs. Later edits belong in the assets.

- [GHZ](Levels.md#green-hill-chunk-groups) checks unplaced definitions, block
  remaps, seven earlier solidity edits, loop, wall and water paths. The last
  command stages wall approaches and runs the loop on the current build.
  Add `--player 2` for solo Tails or `--pal` for 50 Hz.
- [SMZ](Levels.md#scrap-madness) checks the common groups, industrial
  backgrounds and individual arena overrides. With reference `737777ff`,
  `check_smz_art.py` compares both stored paths to the old pieces and checks
  the selected path at each placement, allowing the shared girder correction.
  `check_rising_crushers.py` walks the ledges at all twelve girders.
- [LZ](Levels.md#labyrinth-art) checks the four edited foregrounds in every
  era and the repeating Tidal Tempest background. Run
  `python build_tools/build_underwater_palettes.py --check` for the palette.
  Check the flood beyond camera X `$0600` in Act 3 and the waterline in Act 4.

The terrain audit compares reusable chunks, tile pixels/attributes, both
collision paths and all act/era selections through remapped IDs. Protected
`$FB-$FF` solids and cells beyond available source block definitions must remain
verbatim. Angle tolerance defaults to zero; supply `--max-angle-change N` only
for an intentional reviewed normalization. `--zones GHZ --reference-ghz-bank S1`
supports a pre-switch GHZ bank. `--previous-rom`/`--previous-listing` add actual
old/new floor/wall execution around distinct affected orientations, both paths,
scan directions and tile edges; distances and odd-angle marker semantics must
match. SMZ comparisons pair chunks through every layout position in all four
eras and check source/archive, SonLVL and compiled header selection independently.

The plane audit executes 256 layout and 64 plane-record selections, compressed
span/loaded-bank checks and an independent tile oracle. Cases include word IDs
through 1023, unequal/non-power-of-two planes, flips, reverse traversal, camera
jumps, 512-pixel bands, blank FG borders, cache reuse, live edits and Y clamps/seams.
The ordinary build also runs the Lua file/offset validator. SonLVL's released-API
checker separately round-trips word IDs 768/1023 and unequal plane dimensions.

The streaming runner checks actual visible FG/BG tile words across eight terrain
sets. `--zone 3 --act 2` selects EHZ2/PP; camera excursions obey authored bounds.
After a terrain repack also run `check_y_wrap_terrain.py`, `check_mecha_sonic.py`
and the affected EHZ/platform checks: successful decompression alone cannot
certify collision seams, object mappings or the Mecha arena.

`check_metallic_madness2.py --source /path/to/scddisasm --output test-results/mmz2`
compares all authored source-quadrant pixels and both collision paths, then
executes the real Act-2 headers, parallax providers and palette/tile animation.
Both MMZ runners also decode the linked terrain archives, require exact equality
with the editable sheets and reject any span crossing the object-art boundary.
For each act and era the palette test follows the CD routine's act branch and
checks 1,200 updates alongside the tile DMA sequence. With Genesis Plus GX,
`--core` and `--system-directory`, both runners also move the camera through
1,100 video frames per era using player targets. They check all 224 horizontal
scroll entries, vertical parallax and the visible background tiles including
partial edges. The sweeps visit X 0–7831 and Y 0–1808, reverse direction and
allow normal streaming without forced redraws. Act 2 Good Future must retain
`$200` at palette entry `$31`. Use `--pal` for the PAL run.

The Act 2 runner checks all 256 low bytes for both switch variants, actors, incoming paths
and destination sides (4,096 cases). The six imported door records must match
CD’s bottom anchors and era masks after centering, with five doors in each era.
Native turns check every player frame, facing, lamp pose and pole position
and priority for both axes, paths, facings and body sizes. The idle budget
traces the root with no riders, including the support probe and three pole
queue calls. It excludes the individual helper updates. The size check ends
at `CollisionSwitcher_End`. The composite maps must retain both source plates
176 pixels apart and the three idle pole offsets. SonLVL edits must preserve
`$8000` independently of every low-byte setting and preview the full assembly.
`--core CORE --system-directory BIOS` adds 24 actual era/camera scenes;
`--pal` selects PAL. Bad Future's full 621-tile bank must remain contiguous.
These are positioned terrain fixtures, not a complete playthrough.

The scenery check regenerates the Act 2 object layout, tunnel paths and
four ring layouts in memory and compares the bytes. It also checks the
eight animals and goal marker directly against the R8 records. Native fixtures cover 508 flight updates, both release
profiles, the setup and post-card waits, and the goal's X and Y boundaries.
The core follows hardware sprite links from the first playable frame through
the post-card upload and repeats the check after a cardless Good Future warp
with deliberately invalid animal tiles. It visits each pair in all four eras,
tracks both poses and directions, and walks through the upper marker under
normal physics with a time pole armed.

The MMZ2 curtain fixture compares VDP frames with and without each covered
player over the authored Bigbom near `$09BF,$00BD`. It also checks SAT order
on the same update as a real collision-path switch in both directions.

The Act-1 runner also loads both actual ROM placement tables through the MD/CD
manager in all four eras, with a fresh camera window around every adopted root.
It compares every resulting placement handle, constructor, word subtype and
flip against an independent geometric/era window model. It also follows the
eight ring pointers and verifies the distinct editor files and ring capacity. This covers the
currently adopted families listed in [Levels](Levels.md#metallic-madness-import-experimental),
not the remaining unported source objects. The generic object-manager check
uses the Present era mask when checking all 64 act tables.

The morphing-platform cases retain the existing CD art/mapping provenance and
check both owners and approach directions through all twelve phases/seven
authored shapes. Grounded and airborne actors approach while the other rides;
retained riders release immediately outside the raw visible standing radius.
Opposed contacts retain both pushing flags, and leaving one side clears only
that character's flag. Both riders follow a complete shrinking/expanding cycle.
The core suite repeats these contacts in every era with positioned, held actors.
It also runs sixty frames of opposing controller inputs on a flat RAM terrain
fixture, with normal Sonic/Tails movement, in the full horizontal and vertical
poses and with their sides exchanged. These remain contact fixtures rather than
a controller playthrough of the authored level.

`check_metallic_enemies.py --output test-results/mmz-enemies.json` executes
8,000 Mecha-Bu motion/attachment updates in both slot orders and checks full-pool
retry, placement release, recycled links, both collision shapes and Good Future
suppression. Its native floor distance, sound and DMA boundaries are stubbed.
`--core CORE --system-directory BIOS` adds actual terrain/PLC scenes in both
acts and all eras, both facings, linked hardware SAT checks, both actors' rolling
hits, blade damage and post-defeat cleanup. `--pal` repeats PAL. Positioned
contact fixtures hold actor movement while the real touch handler runs; they do
not establish a controller playthrough. Dango cases check both patrol rates,
foot position through curling and wall-triggered uncurling, and shell rebound
for both actors and facings. Each shell must continue for 180 clear-ground
updates (720 pixels fast, 180 slow), beyond the former 120-pixel animation
cutoff. A 520-case detection sweep checks both actors/facings, exact horizontal
and vertical boundaries, vertical wrapping and actor eligibility. Core visits
find all eight authored era placements, including Good Future suppression,
and verify both shells in the hardware SAT.

The grounded-step fixture checks cosine projection from the current support
angle, a separate candidate-floor angle, and exact fractional rollback after
a blocked step. Candidate angle alone cannot reject a valid wall/floor probe,
as in Sonic CD's `src/objects/r7/dango.asm` and `r8/dango.asm`; their finite
animation 3 precedes movement, while moving shells loop animation 4.
Additional core cases use authored Present MMZ2 terrain for both primary
characters and shell subtypes. Near `$0188,$00A6`, a left-facing Dango must
notice a target uphill without first reversing. From `$0300,$0096`, the shell
must roll over 128 pixels along the flat/downhill floor before uncurling at
its actual obstruction. Positioned targets freeze physics with positive
`obControl`; negative control would deliberately exclude them from detection.
These fixtures exercise actual collision and CD scheduling, with camera/actor
positioning rather than a controller playthrough.

`check_badnik_smoke.py --output test-results/badnik-smoke.json` compares 1,400
Motobug/Anton attachment cases against ordinary clipped mappings, including
every body/smoke frame, all flips, screen edges and SAT exhaustion. It checks
the shared phase and preserves ordinary SST fields. Seventy-two touch cases
cover both actors, hurt/defeat, explicit/automatic registration and dense scans;
legacy composite overlays remain excluded. The rolling census checks all three
render modes too. Another 576 contacts overlap the smoke while remaining clear
of the body art and hitbox: neither actor takes damage, the enemy stays alive
and no score is awarded, including rolling attacks. Paired body-contact controls
verify damage and defeat still work across all smoke frames, flips and list/dense
registration paths, in both same-origin attachment and world-space trail modes.
`--core CORE --system-directory BIOS` verifies the raw smoke
bank in all eleven applicable act loads, both bodies' three smoke frames in the
linked hardware SAT with all flips, and stopped Motobug smoke suppression.
`--pal` repeats PAL. The positioned flip poses hold the enemy's X velocity at
zero; separate moving cases run normal/damaged Anton and Motobug in both
directions for 115 completed object updates. A disposable tile-column gap in
cloned terrain forces the real ledge response: Anton turns immediately while
old smoke retains its emission flip; Motobug pauses for 60 updates. The cases
check a new puff every 16 successful movement steps, 22-update ageing even
during the pause/turn, both simultaneous puffs, all three hardware tiles, and
VDP coordinates against current/preceding world-space records. The native
exhaust check preserves Motobug's original mapping offset (`+16,-6` before
flipping) and requires visible pixels of its first puff outside every body
frame's bounds. Visual QA uses the captured emission, turn and two-puff poses.
These are positioned emulator fixtures with a disposable ledge, not a full
controller playthrough.

`check_palmtree_enemies.py --rom s2built.bin --listing md-main.lst --core CORE
--system-directory BIOS --output test-results/palmtree` checks the imported PP
enemies on LV0A terrain, including Anton's high falls, fall-speed cap, exact
fractional patrol steps, floor rejection and current-position unloading. Pass
`--pal` to repeat PAL. Exact-step Anton fixtures wait for a completed object
pass because CD terrain requests can split an update across video frames.

`check_bomb.py --output test-results/bomb.json` checks all speed nibbles,
floor/ceiling edge rollback, both actors, original patrol/charge/fuse clocks,
slot-order-independent fuse attachment, reciprocal cleanup and full-pool
explosions. Its controlled-distance cases stub terrain; four additional cases
run the assembled MD/CD floor and roof solvers against real solid-edge fixtures.
`--core CORE --system-directory BIOS` checks exact resident module bytes and
hardware SAT output in SMZ1/2 and both MMZ acts/all eras, both body orientations,
independent actor/path damage, burning fuses and four/seven debris pieces.
For both sizes, the fuse must follow its body in the linked hardware SAT;
floor and ceiling fixtures reject a fuse that draws over the body.
It also stages four visible Bigboms in distinct poses without changing the
resident bank. These are deliberate positioned cases, not proof that four
source origins share a viewport. `--pal` repeats PAL. Internal screenshots
cover body, fuse and detonation; contact fixtures hold actor movement while
the ordinary touch handler runs. The C# editor checker still needs a released
SonLVL API and .NET/Mono environment; ROM tests do not compile that editor code.

## Touch-response checks

`check_monitor_edges.py --core CORE --system-directory BIOS --player 0` checks
Sonic and companion Tails; `--player 2` checks solo Tails. Positioned single-box
fixtures exercise rising/falling diagonals, vertical and horizontal rolling
attacks. Three boxes with a fourth above the middle reproduce stacked-monitor
approaches from both sides. After initial position/velocity setup, the real
player movement and touch/solid handlers run. Side/top targets must break and
retain the correct collector; straight and drifting underside hits must bounce
the player and drop the intact box. The same runner retains held-charge landings
and harmful-reward cases. Every angle/stack case repeats after the real shrink
beam creates the character's miniature form, checking its smaller rolling body
and miniature mappings. `--probe` records the older pass-through failures.
Ring-monitor fixtures also begin at 989, 990, 998 and 999 rings, break the box
through real contact, and verify the delayed reward never exceeds 999 and the
three live HUD tiles contain `999`. Native manager checks cover both award
paths from every legal starting count and repeated awards at the cap.

```sh
python build_tools/check_collision_response.py --rom s2built.bin --listing md-main.lst --previous-rom /path/to/before.bin --previous-listing /path/to/before.lst --output test-results/collision/native.json
python build_tools/check_collision_response_game.py --rom s2built.bin --listing md-main.lst --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/collision/game
```

Native checks cover insertion ordering/duplicates, overflow, the full dynamic pool,
both actors, invisible hitboxes, composite/deleted/disabled rejection and late
children. A matching previous pair compares every size at inside/touching/outside
boundaries, rolling/ducking and response categories in list/dense modes; sound
and DMA are stubbed. The native census check allows a bounded full pool sweep and then requires
complete live registration when density drops. Scattered-ring checks compare
one/two/three-point floor packets, both paths and signed radii with individual
queries. Full ring movement is compared with forced individual queries across
contiguous/gapped clouds, wrap modes and an interrupt between ring turns.
The game fixture checks dispatcher capacity/lifetime,
final-slot ring collection and live hitbox changes in GHZ4. Mounted objects,
monitors, enemies and boss suites exercise the same collision path in context.

## Runtime checks

`check_object_lifetimes.py` covers all six SMZ1 conveyor loops, atomic helper
allocation, late parent slots, vertical travel, horizontal reloads, translated
origins and individual phases in a full pool. It checks all placement mirrors,
both rectangular directions, fixed and curved MMZ forms in SMZ, synchronized
reload during a turn, two-player contact height and release through the
flat-looking poses. `--previous-rom OLD --previous-listing OLD_LISTING`
compares 600 updates per loop and direction, including fixed-point positions,
velocities and the supporting segment. Two builds with the shared MMZ
animation also compare the spin accumulator, pose and flags.
`--core CORE --system-directory BIOS_DIR` adds actual GHZ and SMZ camera
travel in separate processes.

`check_companion_sbz.py --core CORE --system-directory BIOS_DIR --output DIR`
checks 64 conveyor transfer timings, a shared ride and the recorded catch-up
flight. Use `--scene conveyor` for just the moving platforms. The fixture
sets the coarse camera bound before spawning its own group, suppresses
authored placements and advances complete level updates. In the game, check
the SMZ1 fixed rows near X `$640`, the conveyor around (`$F80`, `$558`) and
the SMZ2 row near X `$570`. On a supported frame the lowest shoe pixel should
touch the next row of platform pixels. Check both axes and the return run.

The native checks also cover all queue lengths in all eight priority tiers,
both queue-aware deletion entries, full-SST boundaries, preserved registers,
Mosqui's terminal wait, both players shattering a wall, Aquis/Skyhorse projectile
hits and debris expiry in empty/full pools, and independently drawn children
deleted by their owners in either allocation order. Direct Aquis wing/cling
deletion and live projectiles/debris must retain their normal return paths.
The owner-teardown cases immediately reuse the SST with a live code pointer and
null mappings, then run the actual renderer. The Mecha exit test exercises full-pool spark
recycling for the trap controller. See [Objects](Objects.md#display-queues-and-object-lifetime) for
the lifetime contract.

```sh
python build_tools/check_object_lifetimes.py --rom s2built.bin --listing md-main.lst --output test-results/lifetimes.json
python build_tools/check_wip_lifetimes.py --rom s2built.bin --listing md-main.lst --output test-results/wip-lifetimes
```

`check_wip_lifetimes.py` separately assembles the numbered object drafts in
`objects/W.I.P Objects` and the retained unused spike helix against the current
listing. Player prototypes have separate dependencies. The fixture exercises
culling and display order, priority bounds, every button
subtype and both players, the pressure spring's low subtype byte, plus animal
initialization and terminal states. Nearby JMP bridges preserve real ROM
services for old short-range calls. Missing draft assets use empty fixture
mappings and tile zero; this validates control flow and ownership, not artwork,
complete behavior or an in-game port. These drafts remain unlinked and their
generated fixture stays in the output folder.

The same runner executes the promoted `$78` staircase from the actual ROM,
including all modes/flips, incremental construction in crowded/fragmented pools, departure cleanup
and missing/recycled roots. Its artwork is real; it no longer uses draft
fixture mappings. The dedicated staircase runner below adds motion and live
contact/rendering checks.

Most game runners take `--rom ROM --listing LISTING --core CORE --output OUTPUT`
and `--system-directory BIOS`. Exceptions and useful scene selectors are below.
For implementation settings, follow the owning guide rather than reproducing
its subtype/VRAM tables here.

| Area | Runners in `build_tools/` | Distinct coverage / options |
| --- | --- | --- |
| Menus and act data | `check_level_pages.py`, `check_act_music.py` | Shared prompt font, opening blip, star brackets, Options, 1 PLAYER, real cheat-gated Level Select, all 64 act launches and act music restoration |
| HUD, portraits, smoke and flash | `check_debug_states.py`, `check_visual_followup.py`, `check_smz_smoke.py` | Debug HUD/clock restoration; both smoke banks through eight looping frames, route positions and a nearby signpost with neighboring-bank guards; lives/monitor colors and EHZ flash restoration |
| Checkpoint bonus entry | `check_starpost_bonus.py` | Four-tile DPLCs, S3&K motion/touch, actual stage round trip, consumption retained until death |
| Shared poles | `check_checkpoint.py` | Both actors, checkpoint snapshot and red/yellow cadence, time-post consumption/spin, pool/reuse safety, path filtering, editor/runtime pixels and real NTSC/PAL SAT/VRAM |
| Monitors | `check_monitor_state.py`, `check_monitor_edges.py`, `check_monitor_art.py` | Rider/collector ownership, held charge, contact boundaries, exact blink/break timing, in-slot rewards with a full or fragmented pool, 4,032 four-slot cache cases, queue deferral, timestamp wrap, selected HUD/opposite cached portraits and real SAT/VRAM checks |
| Player interactions | `check_player_interactions.py` | All ground angles/held-frame delays for pushing, character tumble ranges and independent wall speeds/contacts; `--core` adds EHZ corkscrews, controller-2 Tails wall breaks in both acts and the SMZ1 glide release replay |
| Top-only platforms | `check_smz_vanishing.py` | Rise/side pass-through, landing/ride height, disappearing support and adjacent-platform transfers for Sonic, primary Tails and sidekick Tails. Both slot orders/directions and rolling radii; shared flat/alternate/sloped support entries. `--core` checks actual foot and camera Y through the seam; repeat with `--pal`. |
| Companion | `check_companion_followup.py`, `check_companion_hpz.py`, `check_companion_sbz.py` | Ledges/bridges/collapse, manual takeover, real HPZ routes, SMZ carrier transfer/captured catch-up; see fixture limits below |
| Flight and carrying | `check_tails_carry.py` | Both twin carry directions, grip poses, jump-off, real electrocuter hurt/death, release, MMZ paths and locks. Controller-triggered glide, flight, takeover, shield moves, underwater rebound and straight/diagonal springs. `--probe` can run the older carry cases on earlier builds. |
| Shields, stars and water | `check_elemental_shields.py`, `check_magnetic_ring_paths.py`, `check_invisible_hazards.py`, `check_player_effects.py`, `check_water_effects.py`, `check_shared_followup.py` | Exact RAM/VRAM sources, regular/lost-ring frames, effect transitions, splashes/countdown cleanup, water DMA sharing/retry/pause, disc, one-way spring and trapdoor contacts, plus carrier/tail alignment |
| Late effect positions | `check_tunnel_shields.py` | Shared automatic-path math across nine speeds/all signs and both actors; `--previous-rom/--previous-listing` compares all eight full routes, staggered entry and death cancellation. Exactly one update for all 113 slots, final-owner shields/stars and live SMZ2 tunnels; `--stars`, `--player 2`, `--tunnel 2` (horizontal route; default crosses Y wrap) |
| Lifetime and giant ring | `check_object_lifetimes.py`, `check_giant_ring_entry.py` | Unload/delete, capsule terminal and collapsing-ledge cleanup, complete conveyor groups and actual giant-ring contact through the last flash frame |
| Debug unlock and pause | `check_debug_cheat.py` | Native title/sound sequences and optional real button entry; both players, hold/step/resume, A/Start exit and unlock persistence; selectable VRAM CLEAR with Left/Right, selection highlight, ignored playback buttons and the actual status row, level/title/menu persistence, patterned VRAM surviving EHZ2-to-EHZ1 and rotating-stage entry when off and clearing when on, resident HUD/sparkle pixels restored on level reload, plus console-reset ON defaults |
| Debug placement and restoration | `check_debug_states.py` | Placement cursor through left- and right-facing springs, HUD and timer rules, and recovery from recoil/death with both Debug modes |
| Input locks | `check_over_screen_input.py`, `check_drowning_input.py` | Real monitor deaths/drowning, Debug lock/unlock and rendered GAME/TIME OVER V pixels |
| Imported enemies | `check_palmtree_enemies.py`, `check_caterkiller.py`, `check_kemusi.py` | Both-actor damage, terrain, construction/lifetime, art isolation and actual Debug spawning |
| Propeller and carriers | `check_propeller.py`, `check_terrain_conveyors.py`, `check_wheel_carriers.py` | Triggers, terrain motion, riders/payloads and unload/reload |
| SMZ route/objects | `check_scrap_madness.py`, `check_smz_vanishing.py`, `check_sbz_doors.py` | Real placements, hazards and transport/ride boundaries; `--companion-only` on the SMZ runner holds both players on the disc for 750 updates before controller-2 release |
| Running discs | `check_running_disc_shape.py`, `check_sbz_discs.py` | Native ellipse boundaries, signed speed/orbit arithmetic and owner release; real SMZ2/MMZ2 laps, rolling and jumping, with both characters/sizes, all MMZ eras and optional reversed/resized controllers |
| Clearance/trapdoors | `check_duck_clearance.py`, `check_smz_trapdoor.py` | Native solid-object head clearance, Tails's roll-to-flight/swim transition on both collision paths as either player, and first-closed-frame trapdoor overlaps |
| Terrain walls during carry | `check_rider_walls.py`, `check_rider_walls_game.py` | Native thick/thin walls, both directions/paths, partial-height corners, compact and miniature poses, combined own/carry motion, unchanged momentum/fractions, empty sweeps and bidirectional flush floor seams (including a one-pixel raised obstruction). The live fixture uses the representative SMZ1 girder at `$06A0,$0618`, compares the monitor at `$0697,$05F1`, and checks standing/ducking at the right wall with or without a disposable barrier. Shorter poses that first fit below the overhang must still be crushed when the girder raises them into it. `--walking-only` settles Sonic at the corner, then presses Left during the diagonal return and purely vertical rise on both paths, including reversing to walk away. `--smoke` checks Present Sonic only; `--probe` records an older ROM's failures. |
| Rising terrain crushers | `check_rising_crushers.py`, `check_floating_platforms.py` | The native fixture checks ordinary position-driven lifts in both solidity modes and the GHZ4 rising trap. The live fixture stages Sonic, Knuckles, solo Tails and controller-2 Tails on the authored MMZ pistons. Both paths and all four eras cover a snug release on the first blocked frame, planted feet during charge and launch, fatal compact overlap, an open rise, and top-only versus side/bottom solidity. Where Tails fits standing on the corrected surface, the release fixture raises that piston one pixel. The Scrap Madness pass stages the same riders on the real return stroke of the 12 girders and eight stompers in act 1, plus the stomper at `$11E0,$01E0` in act 2. It uses the authored roofs and checks both collision paths in every era. Pass `--core`, `--system-directory` and optionally `--pal`. |
| SMZ backgrounds | `check_smz_background.py` | Both acts, REV01 parallax rates, actual VDP scroll/tile words, camera wraps, pause and PAL timing |
| Rolling tunnel entrances | `check_autospin.py` | Both actors, crossing axes and flips, with direction, speed and foot anchoring checks. `--core` walks into a real GHZ1 mouth and spindashes back through from the other side with Sonic and Tails. |
| GHZ flowers and waterfalls | `check_ghz_flowers.py` | `--native` checks DMA timing, color indices and both crest priorities. `--core` checks uploads, neighboring banks, pause and both crest poses. Use `--act 1` through `4` and optional pre-change `--reference`. |
| Metallic Madness Act 1 terrain/scenery | `check_metallic_madness.py` | Four era headers/collision bindings, 445 chunks, 1,160 native parallax/provider cases; `--source` adds 1,200 palette/tile updates per era against CD data. `--core --system-directory` visits 24 real scenes and checks visible VDP tiles/animated VRAM; `--pal` repeats PAL. Camera/timezone writes are fixtures, not a complete controller playthrough. |
| EHZ terrain | `check_ehz_terrain.py` | All three characters in both acts' S-tunnels on both paths, five platform landings/all flips, actual Debug wall placement and breaks, return loading, S1 seesaw tilts/landings/launches in EHZ/HTZ |
| EHZ waterfalls | `check_ehz_waterfalls.py` | Baked PP/reflection pixels, queue deferral, independent palette clocks and SAT pressure with a three-piece Buzzer frame; `--core`, `--act 0`/`1`, optional `--before-rom`/`--before-listing` |
| S1 fireballs | `check_s1_fireballs.py` | Mirrored fixed-point arcs, independent settings/flips, eight housing lens/emission variants read from live VRAM, maker offsets/intervals, offscreen/full/end-of-pool behavior, placement release, real CD impacts, both-player damage and all six controller-selected maker/projectile Debug presets |
| Flame rendering | `check_fire_art.py --core CORE` | Eight EHZ/HTZ loads, six poses/four flips, both launcher orientations/four flips with exact SAT pieces, springs/spikes/monitors intact; both emitters through all 22 SMZ frames in both acts and original harmful-frame gating |

`check_running_disc_shape.py` executes the assembled controller across all 256
size pairs, both actor slots, ellipse boundaries, every signed speed setting,
all marker angles, overlap ownership, jump/hurt/death release and unloading.
`--before-ref REV` additionally audits migration from the matching old subtype
format, retaining other placements and permitting the MMZ center corrections.
The placement/word auditors follow the live 64-act index, excluding the separate
MMZ waypoint payload. Explicit subtype bitfields retain their byte-level tests.

`check_sbz_discs.py --core CORE --system-directory BIOS --zone all --sizes both
--output REPORT --captures OUTPUT` runs normal game frames at every active
SMZ2/MMZ2 placement. Debug stages the approach and waits for both camera axes
and object loading; it then switches off. Damage flashing isolates hazards.
The real shrink beam supplies miniature forms. Each scene checks repeated laps,
a rolling lap and normal jump release. `--zone mmz` selects all four eras;
`--era 0..3`, `--wheel INDEX` and `--player 1/2` restrict the scenes. Repeat with
`--pal`. `--reverse`, `--width` and `--height` configure a loaded controller and
let its ordinary constructor decode those settings once before the ride.
These are focused placement fixtures, not controller-only act playthroughs.

The native player-shape sweep also covers an empty forced-convex contact at
every angle, both paths and arbitrary radii. It requires a release with unchanged
position, fractions and velocity when neither adjacent quadrant has terrain.

`check_metallic_madness.py --source /path/to/scddisasm --output test-results/mmz`
also compares platform timelines, the complete curve, saw states and crusher
heights/pauses. The runtime traces go through the shared object runners. Native cases check
the object-loop counter, full-pool atomicity and stale ownership. Shared saw
cases also exercise every speed/timer value on all three axes with both
blade banks, including exact endpoints at fractional speeds. Optional
`--before-rom PATH --before-listing PATH` compares retained S1 saw/stomper
variants against a matching older build. With `--core` and `--system-directory`,
the checker enters all four eras, checks exact sprite-bank VRAM bytes, lands
both actors, releases either independently, checks saw contact/clearance in all
four orientations and launches both riders at both strengths. `--pal` repeats
the actual frame checks in PAL. These are staged interaction/rendering visits,
not a complete controller-only MMZ playthrough; the placement port is unfinished.
`check_metallic_madness2.py` exercises the shared vertical door with the SBZ,
Scrap Madness and MMZ2 art. Two players retain their position and momentum
against separate panels from the first opening step, are blocked when fully
closed, hold the door open from the exit side and reopen it while it closes.
The same checks cover both approach directions, paired unloading and slot
allocation retry. Authored visits exercise each revolving door and automatic
pipe in its available eras and both characters. Revolving-door visits cover
both facings on each path at both sizes, held poses and the delayed path and
priority change. Native cases also cover simultaneous and staggered boarding,
DMA backpressure, atomic pole allocation, recycled helpers and unload release.
The pipe visits verify path and sprite
priority changes, exact exit points, handoffs at adjacent entrances, steering
junctions and cover opening. The pipe switch visits check every live `$AF`
placement in all four eras and place a switch with the Debug controls to verify
that it keeps the cursor's Y.
`check_sbz_doors.py` reads the actual panel travel and partner handle in the
shared door fixture. It checks the approach and hold windows from both sides.
Twin Walker checks cover pool retry and recycled helpers in native 68000 code.
They verify the object loop returns on the root
and the shared DPLC retries without a partial upload. Core visits at
`$16B2,$0658` check each rider alone and both ends together through alternating
steps in every era. They verify the exact art upload and preview it from Debug
before the authored walker has loaded.
The MMZ1 seesaw fixture stages Sonic and controller-2 Tails on each of the
three authored caps in every era. It checks the drop, the armed ball in
flight and the final resting positions.
At the MMZ2 spike crusher (`$1A80,$010C`), both actors trigger the descent and
take damage from the armed undersides. Native cases check the four follow-up
intervals, pool-pressure retry, hitbox expiry and group cleanup.
`check_metallic_enemies.py` compares both Poh Bee patrols and their pendulums
against the integer motion, and visits all five authored placements to check
era filtering and visible tips.
Hurt Sonic and controller-2 Tails exercise every
available route and junction. Solo Tails and both carry handoffs use the
all-era entrance at `$1880,$02D0`; the carry fixtures open its authored hatch
and lower Sonic using the live carry update. `check_metallic_madness.py` checks
the editor files, ROM index and expanded X-sorted rings for all 256 act/era
slots. Its mixed-path groups, world edges and full-buffer fixtures exercise
the loader directly. The SonLVL check round-trips each layout and exercises
the Collision Path property and clipboard. Live MMZ checks cover both pickup
paths, time poles, all 21 timed bursts at
each Past generator and finish crossings at the sign and 160 pixels above it.
A crossing 160 pixels below must leave the clock running. Its spike fixtures check both characters' floor, side and inverted
contacts on each collision path, the safe ceiling-spike backing, path flags
through every arrangement/movement dispatcher, and every authored spike in both acts. The Act 2 terrain
check samples all six Past panel frames in VRAM and the rendered panel at
`$0730,$0050`. The MMZ2 laser fixtures visit all five emitters in the 18
placements across eras. They transform Sonic, solo Tails and controller-2
Tails at the authored beams and compare the miniature player VRAM bytes. The
visits verify pulse gaps and floor contact for both beam colors. A staged
jump and a real second press send Knuckles through a shrink pulse at
`$1B79` and a growth pulse at `$1830`. Both must interrupt the glide and
change the mapping and radii without taking rings.
Native cases check the shape underneath a roof on either path, retry with
a full DMA queue and preserve mixed forms through checkpoint and era saves.

The floor/carrier cases cover 32 floor configurations, all 6,400 flat-patrol
updates, full-pool loss of fragments, shared fragment gravity and the stationary
support edge. Real NTSC/PAL visits let either actor trigger the floor, check
both riders at a breaking edge and use both moving-spring strengths in every
era. Retained-floor behavior is included in the optional historical comparison.

`check_wheel_carriers.py` samples a completed game pass (`v_vbla_counter=1`),
since a Mode 1 wall/terrain mailbox may cross a video frame between carrier
movement and payload positioning. Its RAM wall chooses a full-solid profile
from the live act bank; natural-terrain probes include GHZ's authored `$200`
vertical translation. Video frames are not assumed to equal object updates.

`check_debug_states.py --zone 3 --act 2` covers EHZ2's private palette and HUD.
`check_water_effects.py --player 2` selects primary Tails; `--companion` selects
following Tails.

Run `check_water_effects.py --labyrinth` with the usual ROM, listing, core,
BIOS and output arguments. Holding Right from Act 3's start must wrap and
land on the return slope. The air checks stage the player and water level,
then use the real boss trigger, countdown and surface code. They check for
an active FM channel on the expected song after 1, 2, 160 and 700 updates
from the warning, both before and inside the boss area.

The chase fixture parks the leader at checkpoints and disables the CPU
partner for deterministic hit counts. It checks all 56 resident tiles,
breathing from a growing bubble during the warning, eight rolling contacts,
both palette restores, the no-hit escape, rising water and the capsule
through Act 4 entry. A second finish puts the player at the capsule before
the ship arrives and checks that the tally survives. Act 2 then checks
the authored bats' VRAM, first palette row and FM5 voice. Repeat with
`--player 2` and `--pal` for Tails and PAL coverage.

`check_shared_followup.py` checks the current ROM without a
fixed historical art snapshot. Its moving LZ camera compares the palette split
with the displayed foreground scroll and water height. `--probe` records failures.

`check_spring_terrain.py --core CORE --system-directory BIOS --output OUTPUT`
adds normal-frame spring contacts on GHZ1's bump, downhill and stepped ledge.
It covers Sonic, controller-2 Tails and solo Tails, both paths and spring
colors, mirrored approaches, upright cap landings, rejection on the other
path, and inverted backing-plate landings followed by walking onto terrain.
The test stages actors and springs while retaining the authored terrain.
The `$880` step is 32 pixels high. At `$860` the runner crosses the top
of a horizontal spring without launching. At `$840` the runner has room
to drop and hit the side. Both cases must pass.
Repeat with `--pal`. `--smoke` selects Sonic, red springs and the primary
path on the bump.

For EHZ2 mountain smoothness, hold Right from the start and inspect distant
cliffs; their VDP horizontal offset should be `floor(3 * camera_X / 16)`. Live
waterfall/reflection checks compare actual VRAM against hardware CRAM through
both palette clocks, catching cloud pulses that CPU palette-buffer checks miss.
When counting sprites use the linked SAT through its terminator, not stale
entries after it. Also inspect spring colors, flips and diagonal support motion.

### Platforms, swings and hanging surfaces

```sh
python build_tools/check_floating_platforms.py --rom s2built.bin --listing md-main.lst --output test-results/platforms/native
python build_tools/check_platform_mounts.py --rom s2built.bin --listing md-main.lst --output test-results/mounts/native --all-words
python build_tools/check_wheel_carriers.py --rom s2built.bin --listing md-main.lst --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/wheels/game
python build_tools/check_floating_platforms_game.py --rom s2built.bin --listing md-main.lst --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/platforms/game
python build_tools/check_swing_motion.py --output test-results/swings/native --all-words --s3-source /path/to/skdisasm/sonic3k.asm
python build_tools/check_swing_motion.py --output test-results/swings/game --core /path/to/core.so --system-directory /path/to/mode1-fixture
python build_tools/check_staircase.py --output test-results/staircase/native
python build_tools/check_staircase.py --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/staircase/game
python build_tools/check_hanging.py --output test-results/hanging/native
python build_tools/check_hanging_game.py --rom s2built.bin --listing md-main.lst --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/hanging/game
```

| Runner | Coverage / additional selectors |
| --- | --- |
| `check_floating_platforms.py` | Word settings, all movements, riders/solidity, falling/switch timers, all channels, crushing/ceiling correction, long paths, falling-after-arrival and no-rider safety |
| `check_floating_platforms_game.py` | Normal executor, all movement families, sag/riders and rendered output; `--placements --zone Z --act A` sweeps real converted placements |
| `check_swing_motion.py` | Twelve interaction profiles, exact SOZ/DEZ/rotator motion, ICZ input/return, full-pool/retry, same-SST release, relay, orphan/reused-slot protection and terrain/water behavior |
| `check_swing_families.py` | Both-actor top/side/underside hazards, flashing/stars, switches and harmless Debug entry/exit; choose the explicit artwork constructor for ICZ rails |
| `check_staircase.py` | All eight modes, full-word setting preservation, exact fractional motion/delays/endpoints and every block's top/underside contacts for both players; `--core` adds 48 GHZ4 mode/flip/player scenes, resident art, real Debug placement and departure cleanup. `--pal` repeats the game cases at 50 Hz. Native and core modes run in separate processes. |
| `check_hanging.py`, `check_hanging_game.py` | D9 grips and DA chain/lift: both players, grab/release, clipped mapping coordinates, pool/ownership/retry, standing/hanging combinations, terrain and moving support, live art/DMA |
| `check_platform_mounts.py`, `check_platform_mounts_game.py` | Six platform constructors, 64 mount values, eras/flags, both allocation orders, partial/full pools, rider/payload rewards, persistent broken monitors, button state across unload, mount cleanup and detach, empty display queues on ordinary/released-body cull frames, suspension queue retirement in both SST orders |
| `check_lz_conveyor.py`, `check_lz_conveyor_game.py` | All eight routes, reversal, construction/unload/reload, fragmented pools, both riders and live wheels/platforms; `--spiked` uses an output-only ROM fixture |
| `check_harpoon.py` | Labyrinth harpoon art, four animation modes, delay encodings, hitboxes and the shared damage gate |
| `check_lz_wheel_dplc.py` | One/70 wheels, exact DMA records and registers, reversal, queue pressure/retry, timestamp wrap and level-entry invalidation |
| `check_ghz4_loops.py` | GHZ3/4 shared groups and switches, GHZ4 loop traversal through all four quadrants and both paths to grounded exit, independent four-way wall crossings for both players and live side contacts |
| `check_ghz4_playtest.py` | Authored entrance route, carried button into water; positioned visits to placed springs, monitor, spikes and both-player detach; water palettes/cycle |

Run `check_platform_mounts.py --all-words` to construct all 65,536 subtype
words once each on `$18` and `$B0`. The sweep varies flips and mount codes and
guards unused SST space. The regular run follows a sagging long path through
turnaround, gravity and grip release with all four payload families. It checks
the CD state read count, child storage, wheel retry and spent-child behavior.
The swing sweep guards both the root and its physical body. The chain helper
has its own eight-link test.

Ordinary platforms, mounted objects and wheel carriers use
`Genesis.run_level_updates` to sample completed passes at `v_vbla_counter=1`.
This keeps a monitor blink or a moving spring in step with its carrier even
when a CD query takes an extra video frame. Repeat the mounted-object game
fixtures with `--pal` for 50 Hz. `check_companion_followup.py`
accepts `--system-directory` and applies GHZ1's `$200` foreground translation
to the platform, actors and camera. Its moving ledge installs the cached
movement displacement after the lead player boards.

The companion checks distinguish recovery (CPU state 4) from local flight
in state 6. `check_object_manager.py` covers the signed Y boundary, both
directions across the wrap seam, the boost threshold and interruptions.
For collapse rescues it checks the one-pixel descent limit and rejects a
stale lower sample when the live leader is level or higher.

`check_tails_carry.py` replays GHZ3 in Tails & Tails from the act start with
only controller 1. It collects invincibility, carries P2 through the Newtron
at the breakable wall, hits the yellow spring and doubles back over the
collapsing ledge at `$05D0`. Looking up on the bridge at `$0468` keeps P2
visible. The check requires a controlled descent and both rider bits on the
bridge after normal following resumes. Run it in NTSC and with `--pal`.

`check_scrap_madness.py --companion-only` checks the shared disc and all three
two-jump approaches to the center ledge with flight disabled by the route
conditions. `check_companion_hpz.py` checks the real chute's forced roll
(`$80`) on both ramp approaches. A separate stopped movement lock at spawn
exercises the CPU's actual spindash charge (`$01`) and release. Both scripts
support `--pal`. Supply `--system-directory` for the HPZ runner or place the
system files in the output directory for the Scrap Madness runner.

Hanging gameplay fixtures retain the real GHZ4 terrain while consuming placement
flags to keep unrelated hazards out of the controlled scene. Camera bounds keep
both players visible above/below full-solid bodies, and the complete actor/camera
setup moves together for floor/crush scenes. Native floor checks require a real
nearby surface; an empty two-tile probe distance is not a contact target.

The propeller phase/patrol model advances with `Timer_frames`, rather than video
frames which can include Mode 1 loading/terrain waits. Its Debug path decodes the
current `DebugEntry_size` record, holds inputs through logical updates, and checks
the actual authored floor heights before dropping the mast onto uneven terrain.

Optional upstream motion oracles use skdisasm
`73de97c6b55055bcb8089c1d55d006b02136f163`; ordinary platforms verify source blob
`0f10a373ff0e3d5c0033ed7d13c678bcb927c7b0`. These assemble unchanged source
instructions and compare motion/flags/RNG, with explicit fixture boundaries.
The ordinary-platform oracle currently uses bundled Linux x86-64 tools.
Swing `--before-rom` and `--before-listing` compare half-swing positions with
an earlier matching build that exports the swing entry points. The optional
`--all-words` sweep constructs every subtype on all five artwork IDs and checks
presets, clamping, orientation, owner and untouched root bytes. The regular
suite exercises simultaneous relay/release during rollback, pauses and ICZ
breakup. Use the real GHZ4 wall at `$7F0,$500` for the outward hold. The
controller route in `check_ghz4_playtest.py` jumps before the first monitor.
Platform `--before-ref` audits the preceding placement encoding.

Late reversal cannot cancel already-queued wheel DMA. Regenerate rails with
`build_swing_rails.py` and the mounted button with `build_platform_button.py`;
repeat shared platform/hanging/wheel tests after changing payload handlers.
SonLVL checks property/layout round trips independently of runtime behavior.

### Water and the Y seam

```sh
python build_tools/check_water_tables.py --rom s2built.bin --listing md-main.lst --output test-results/water/native.json
python build_tools/check_y_wrap_terrain.py --rom s2built.bin --listing md-main.lst --output test-results/y-terrain
python build_tools/check_y_wrap.py --rom s2built.bin --listing md-main.lst --output test-results/y-actors
```

The table check executes water enable/height/routine selection for all 64 acts
and temporarily enables the final slot to catch hardcoded limits. Terrain seam
checks load HTZ2/SMZ2 in all eras and compare addresses, floor/wall distances,
angles and foreground output across negative Y/`$800`, both paths/directions,
live edits and a non-wrapping 32-row control.

Add `--core CORE --system-directory BIOS` to the seam runners for real SMZ2
pit/ceiling contacts, all eight transporters, actual camera seams/visible planes,
companion recovery/death/flight and 32-ring scatter/expiry. The secret-route
fixture checks 49 rings rejected/50 admitted. Ring native checks also cover
signed trajectories, independent lifetimes, all timers, collection and ordinary
non-wrapping bottom culling. `--pal` changes region; `--probe` records old failures.

## Blue Spheres

| Runner | Useful cases / scope |
| --- | --- |
| `check_blue_spheres_game.py` | Level Select campaigns, linked sprite order (in mode 5 each tail precedes its own body, companion pair first), independent tail animation banks, selected reward and first-act inventory after a clear or miss, RANDOM history, both debug exits, continued movement, seven RGB steps and a shadow-free white frame |
| `check_menu_game.py` | Title, Options, password entry and the standalone congratulations screen |
| `check_giant_ring_entry.py` | Modes 0–5, both Continue poses, actual giant-ring and signpost path, campaign debug exit, clear/miss and seventh-emerald tallies, score and Continue, emerald art in VRAM and next-act loading with HUD and sparkle art |

The Level Select and giant-ring tally fixtures arrange the last blue sphere
or a red sphere under the player. The opening tests seed stale campaign data
before launch and check the selected character, emerald color and score in Act 1. The actual contact handler, fade, award, tally and next-act
loader run in Genesis Plus GX. The checks cover the 49/50-ring threshold,
aligned labels, a seven-digit score and right-aligned zeros. They compare
each rendered Continue pose against its six VRAM tiles and check clearance
below PERFECT BONUS. Use `--pal --player 2` for solo Tails or `--player 5`
for the hidden pair. The giant-ring fixture sets the player mode directly.
See [the stage guide](Special-stage.md#blue-spheres)
for the score rules and RAM/VRAM allocations.

## Cards and rotating stage

| Runner | Useful cases / scope |
| --- | --- |
| `check_card_screens.py` | `--case normal` uses solo `--player 1`/`2`. `--case special` accepts all five modes. `--vram-clear 0`/`1` selects retention/clear before entry (default ON), with exact resident HUD/sparkle bytes checked on normal entry and results; actual glyph VRAM/rendering, heading/oval centers, CONTINUE spacing and both portrait poses |
| `check_fast_clear.py` | Controller shoes-monitor to signpost/results/next-act path |
| `check_special_stage_players.py` | Real menu entry, cloud/transition uploads before display enable, all three bodies, directional tail art, live palette/SAT, four tail directions, Debug modes and goal exit |
| `check_seventh_emerald.py` | Native seven awards/duplicates/896 selection cases and result positions/blink; `--core` adds real pickups/results with `--player 1`/`2`, `--pickup-count 1` or `--fail` |
| `check_special_stage_overlap.py` | Stage 1 bumper approaches, DOWN/GOAL callbacks, R/UP/DOWN held for 120 updates and rearmed by jumping away, plus controller movement against an independent half-open collision oracle |
| `check_elemental_shields.py` | Without `--core`, assembled stage collision, 24-pixel corridors, contact ordering, Insta-Shield, magnetic reservations, renderer offsets, sprite-table limits and shield vectors for all three characters at all 256 angles |
| `check_ss_debug.py`, `check_ss_debug_game.py` | Native fixed-point ties, free/full-grid bounds, padding and collection; game checks twelve placements, occupied-cell skips and cursor/camera alignment on taps, acceleration, stops and reversals |
| `check_signpost.py`, `check_signpost_game.py` | Both entry modes, crossing/landing, hit boundaries, cooldown, full pools, popups, sparkles, giant-ring results and Debug transitions; native terrain/sound/DMA boundaries are stubbed |

Special-results reproduction examples:

```sh
python build_tools/check_card_screens.py --case special --emeralds 1 --collected --rings 63 --player 3 --rom s2built.bin --listing md-main.lst --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/cards/knuckles
python build_tools/check_card_screens.py --case special --emeralds 6 --rings 50 --player 1 --rom s2built.bin --listing md-main.lst --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/cards/partial
python build_tools/check_card_screens.py --case special --emeralds 7 --collected --rings 999 --record-transition --player 2 --rom s2built.bin --listing md-main.lst --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/cards/super
```

With six emeralds, no `--collected` gives SPECIAL STAGE; the flag selects the
successful character heading. Seven plus the flag exercises GOT THEM ALL and
the delayed Super announcement. Test `--rings 0`, `50` and `999` for no Continue,
Continue and a long tally. The fixture resets tally inputs after stage exit so
incidental pickups do not alter the requested case. `--record-transition`
captures both opposed entry/exit halves, fixed oval and full announcement hold.
Native card checks pin S3&K's 120/270/240-update delays and reject the announcement
on failed/partial results; this does not implement transformation gameplay.
`--case normal --time-seconds 599` checks the five-digit 100,000 secret bonus.

The native signpost check visits every placed sign in each enabled era with
the camera outside the usual Y band. It checks bit 15 in the saved layout,
verifies the unchanged Y word in CD RAM and tests single exits with a
crossing that skips the 32-pixel window. Three-exit fixtures cover
reversed placement order, exact midpoints, far crossings,
vertical wrap, staggered X, a single bonus PLC, queued sprites, consumed
placement handles and a late retry after a fast launch.

The game runner stages a GHZ1 approach 460 pixels above the sign
with 60 rings. Knuckles glides, and Tails flies alone or carries Sonic or
Knuckles. Each crossing must stop the clock while the sign is still below
the normal loading band. The real giant ring removes the player before
results, then Blue Spheres must become playable. Holding the glide five
more frames clears the ring and must lead to Act 2. Both regions use the
same inputs. Those five cases use the act's own placements. Three additional
cases temporarily replace the sign and two nearby bonus rows in CD RAM with
three alternate signs at the same X. Each route must leave its expected
sign alone, stop the clock and reach playable Blue Spheres via the real ring.

The runner also visits MMZ1 Present's authored signpost and giant ring.
It positions the primary character at the finish, crosses using real movement,
then enters the ring before or after landing; the slow stationary finish is
also covered. Both `--player 0` (Sonic with Tails) and `--player 2` (solo Tails)
must display the matching results and reach the special stage after the ring
removes the primary actor. Active placement/frame-cycle Debug also runs through
the normal tally and next-act load; placement during the ring flash must reach
the special stage. These scenes use the real loaders and do not recreate the
removed actor. Native cases additionally check airborne, hurt and dead actors.
Separate flat-floor fixtures cross a stationary sign, launch a placed sign and
spawn a sky-drop sign. Real left/jump input must work throughout the spin;
results must then supply only rightward input to both actors even while both
controllers hold left/jump. Both Debug modes are entered and exited during
results to verify the automatic walk resumes. Native checks also preserve
drowning/Game Over input ownership over the scripted walk.
Ordinary `$0600` running must retain the stationary spin; launch-boundary
fixtures reject `$07FF` and accept `$0800`. Art fixtures verify the adjacent
bonus/signpost/ring buffers are contiguous and end at vertical springs. The
giant ring replaces only the intended finish-phase banks, including diagonal
springs/support, while both relocated SMZ smoke strips loop and straight
springs, spikes, monitor bodies and the free HUD tail remain intact. Hidden-award
cases verify no startup preload in GHZ1/2, SMZ1 and MMZ1/2, real CD/PLC/DMA
loads on approach, ordinary pickup timers and re-entry. The retreat must
move the camera at least `$200` pixels left of the sign. Check the last GHZ2
monitor and the Newtron farther left, then compare the resident sheets
with their original bytes. A separate solo Tails case flies back over the
cliff with controller input after positioning at the sign. MMZ2 visits
Twin Walker before and after the finish to exercise its shared cache.

Native cases compare both complete restore queues with the ROM records
for all 64 act slots in all four eras. They also cover busy queues, nearby
owners, the entry flash, repeated updates and either bonus collector.
Both finish modes still reach their normal next act or special stage
without recreating the removed primary actor.
The runner's separate short fast-crossing fixture stops the clock to disable
unrelated end-art approach work. Stage goal/direction states and most pickup
scenes are positioned fixtures, not full-stage controller routes.

`check_smz_smoke.py` checks both looping vents at independent animation
phases across route positions in assembled MD code. With `--core` and
`--system-directory`, it visits the lower and upper routes and verifies that
a nearby signpost and all eight giant-ring frames leave both relocated smoke
banks intact. Native checks pin the first smoke tile to the end of SMZ1 terrain
at `$283`. `check_smz_art.py` compares external animation source offsets across
relocations while keeping terrain pixels, attributes and collision paths exact.

## Boss runtime checks

Prepared CPZ/ARZ/CNZ/MCZ/MTZ assets have a separate source/mapping check:

```sh
python build_tools/import_s2_boss_weapons.py --source /path/to/s2disasm --skdisasm /path/to/skdisasm --check
python build_tools/check_s2_boss_weapons.py --source /path/to/s2disasm --skdisasm /path/to/skdisasm --output test-results/s2-weapons
python build_tools/check_s2_boss_weapons.py --source /path/to/s2disasm --skdisasm /path/to/skdisasm --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/s2-weapons/game
```

The checker compares source indexed pixels with all 135 compiled frames,
checks tile bounds and the packing sprite budgets, and executes the CD RAM
decoder plus generic DPLC loader for all 49 independent MCZ drill-phase pairs.
It also checks unchanged-phase caching, rejection of a full DMA queue and
all five compiled palettes' shared black/gray/yellow slots. The options
`--reference-rom BEFORE.bin --reference-listing BEFORE.lst` compare unchanged
frames' CRAM colors with the prior build, allowing only CPZ's opaque-black
normalization and excluding the six replaced MTZ egg poses. CNZ comparisons
allow the removed mast and baked four-pixel body/claw translation. Against the
former cutout revision, restored shell rows are checked against the original
source rather than its cutout. The same reference
comparison checks every color in CNZ cycles 2/3 at their relocated destinations.
CPZ's chemical frames are checked with both ordinary and alternate palettes.
`--core` adds 612 frame/palette/flip cases through the real renderer/VDP with exact
pixel samples. The gallery's actors, positions, prepared palettes and raw
cache uploads are fixtures; uploads use the real DMA queue. These checks do
not implement or validate new boss controllers, arena colors or CNZ cycling.
Add `--pal` for PAL; both Genesis Plus GX and ClownMDEmu are supported.

The same gallery assembles CNZ's intact shell, actual shared S1 hull/cockpit
and both claws in their required layers, without a decorative topper. All eleven
Eggman/EggRobo poses, both facings, three prepared CNZ cycle phases and four
independent claw-frame combinations give 264 composite cases. It compares every
visible VDP pixel, independently checks complete lower-hull coverage and pilot
head visibility, and measures peak scanline sprite count/width. Shared
head-cache and static uploads are fixtures through the real DMA queue; this
does not implement CNZ's controller or execute its future palette-cycle code.

```sh
python build_tools/check_ghz_boss.py --rom s2built.bin --listing md-main.lst --output test-results/ghz-boss/native
python build_tools/check_boss_shared_art.py --ghz-faces-only --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/ghz-boss/faces
python build_tools/check_ghz_boss.py --rom s2built.bin --listing md-main.lst --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/ghz-boss/game
python build_tools/check_ehz_s1_pod.py --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/ehz-boss
python build_tools/check_mecha_sonic.py --rom s2built.bin --listing md-main.lst --native --skdisasm /path/to/skdisasm --output test-results/mecha/native
python build_tools/check_mecha_sonic.py --rom s2built.bin --listing md-main.lst --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/mecha/game
```

| Runner | Distinct checks / options |
| --- | --- |
| `check_boss_shared_art.py` | Both pilots in both boss constructors, expressions/facings, source decompression, pod/head/exhaust pixels, DPLC capacity/cache/full-queue retry, scanline allowance, persistent exhaust and cleanup; `--reference-rom`/`--reference-listing` accepts pre-sharing `21c233e` or pre-DPLC `c13db77`; `--skdisasm` compares all four EggRobo source poses and palette roles |
| `check_ehz_boss.py`, `check_ehz_boss_palette.py` | Compiled simultaneous mappings/banks; optional `--s2disasm SOURCE` for all original chassis tiles/frames, one-word masked load, pool retry and palette-clock preservation |
| `check_ehz_s1_pod.py` | Both act loaders, docking, all eleven pilot poses in both facings, exact pod/glass VDP pixels, live palette/CRAM and foreground priority; `--pilot 1` uses EggRobo through the real constructor. Act 2 checks fight/hits, breakup, lift/ignition clearance, live burst art through all seven frames, escape cleanup, animal art at capsule release, all monitor tiles throughout the fight and capsule, and ordinary explosion art until the last animal leaves for results |
| `check_ghz_boss.py` | Native pool/retry, deployment, timed flight, hits, breakup clock/debris, explosions, palette/music cleanup; `--core` adds the actual GHZ3 fight, capsule, pit boundaries and reset on entering GHZ1 |
| `check_mecha_sonic.py` | Native floor/facing/counters, both actors, pool failures and projectiles; real SMZ2 trap/attacks, three uninterrupted head bounces, sixteen staged hits, music fade, one time/ring tally, all seven pieces clearing before unlock, exit VRAM and palette, Eggpod lens comparison, both switch heights, controller-driven walk, eight blocks and EHZ1 entry without losing a life |

Run the GHZ3 game check with `--player 0`, `2` and `3` for Sonic, Tails
and Knuckles. Add `--pal` for the other region. The fixture saves the arena
before and after the defeat event and tests normal movement and recoil at
Y `$5E0`, `$5E1` and `$600`. It presses Down from the last safe center,
checks the left clamp, restores the fight, opens the capsule and requests
a fresh act through the level loop. These probes stage the starting positions.

`check_boss_shared_art.py --ghz-faces-only` enters GHZ3's real arena and lets
its normal boss/music transition run. It compares the immutable decoded Eggman
source and all five resident boss PLC banks with their source data, then uses
the actual EggRobo constructor and verifies both source buffers remain intact.
A burst emitted through the actual GHZ controller is staged over the pod and
the arena's existing foreground-plane waterfall. All seven held explosion
frames must appear behind opaque foreground pixels and over visible head
pixels. The high-VDP-priority control must reveal those covered burst pixels;
baseline and control runs start from the same saved frame. This tests rendered
overlap with staged positions, not the whole defeat sequence.
A fixture without the waterfall checks the streamed VRAM contents and every
visible pod/head pixel for all eleven poses in both directions. Whole cockpits also
have independent indexed-pixel/reference comparisons. The native source oracle
preserves Eggman's pixels outside the intentionally changed glass region and
all four EggRobo helmets/jaws at the original horizontal anchor, four pixels
lower. The source shirt fragment must be transparent, revealing the resident
S1 collar immediately below the jaw without a background gap across any pose.
The complete source black jaw outline must remain visible, including the extra
row in the lowered idle pose. Every glass frame/reflection pixel retains its
reference color; its openings remain transparent, and every frame puts glass
first.
A controlled opaque rider is uploaded through the real DMA queue behind the
glass. Both facings must show its color through the holes while retaining the
glass highlights; reversing the two hardware pieces is the opaque control.
The probe uses a temporary RAM mapping/cache fixture, not a game character.
Add `--pal` for Genesis
Plus GX PAL. This focused check passes in Genesis Plus GX NTSC/PAL and stock
ClownMDEmu NTSC; it does not run the full fight or the EHZ suites.

EHZ `--act 0`/`1` narrows the run. Act 1 suppresses its ordinary signpost loader
with the clock and ends after docking/rendering because it has no authored boss
arena. `--pilot 0`/`1` selects Eggman/EggRobo for the actual encounter; the gallery
initializes the other source through its real constructor before checking all
22 pose/facing combinations, then restores the original fight state. Entry,
driving, damage recovery and escape also check the cockpit position/facing
against its live parent and report observed pilot poses and attachment frames.
Act 2 uses the real arena. Positions establish attacks; HP is changed by actual
collision. Palette tests compare environment pixels with/without the
masked load and observe fixed entries, both clocks and escape restoration.

GHZ `--s1disasm SOURCE` assembles the original movement, sine and pendulum code
from the pinned source in [Objects](Objects.md#ghz-boss-and-boss-explosions).
Allocation/hits and deliberately changed deployment are reference boundaries.
The native burst tests cover GHZ/EHZ profiles; `--explosion-wall --core CORE`
instead stages the unused wall in EHZ1 and checks finite emitter/visual cleanup
without animals. A full-pool case must not advance the breakup clock early.

Mecha's optional skdisasm oracle compares original attack states/animation/RNG;
local grounded/dive flags and sound/children/flat-floor boundaries are excluded.
The source jet constructor at `loc_7C902` also plays Roll. Native cases check
one start per maintained pair, kind changes, pool recovery and no maintenance
retrigger. The real fight checks that the Roll voice reaches the FM4 SFX track
and produces PCM, with actual YM2612 key-on writes on Genesis Plus GX.
Game `--approach above`/`below` exercises camera entry, `--companion` selects
second-actor hits in modes 0, 4 and 5. Use `--player` with any of the six modes
(0 through 5) and add `--pal` for PAL timing. Counter
scenes retain real charges and contact; the repeated-bounce sequence repairs
neither position nor cooldown after its initial setup. The separate defeat
test stages each attacker and parks both actors clear of the counter laser
between hits. After positioning them near the wreck, controller input takes
the lead through the switch room. Native checks also cover an early fall,
a fall left of the gap and the companion falling first.

## Mega-CD checks

```sh
python build_tools/check_mode1.py --core /path/to/core.so --rom s2built.bin --listing md-main.lst --art-cache-gameplay --output test-results/mode1
python build_tools/check_cd_dispatch.py --rom s2built.bin --listing md-main.lst
python build_tools/check_cd_terrain.py --core /path/to/core.so --system-directory test-results/mode1/identification-fixture --output test-results/cd-terrain
python build_tools/check_cd_ring_jobs.py --core /path/to/core.so --system-directory test-results/mode1/identification-fixture --rom s2built.bin --listing md-main.lst --output test-results/cd-rings
```

`check_mode1.py` creates a zero-filled `SEGA` identification fixture enabling the
core's CD model; it contains/executes no Sega BIOS code. The cartridge still
performs its own upload/handshake. This runner checks required-hardware handling,
commands/timeouts, ownership, queued/immediate Word/PRG-RAM DMA, negative control,
bank edges, wrap, full/mixed queues, registers and palette/vertical-scroll DMA. Word-RAM source spans stay within
`$600000-$63FFFF`; the final-window fixture ends exactly at that boundary.
The wrap cases exercise the VDP destination, not CPU staging beyond mapped RAM.
`--assembler`/`--p2bin` override bundled probe tools.

`--art-cache-gameplay` preserves free-RAM canaries through 600 controller frames,
poisons the player-art cache, enters the rotating stage, verifies its private ring
source and live VRAM frame, then stages an exit and checks ordinary results/level
return reloads shield/star/regular-ring sources. `--stack-gameplay` independently
watermarks unused MD stack during HPZ loading, both player modes and water HBlank,
keeping live return frames and a 32-byte lower guard. Depth samples do not prove
a worst case on every call path.

The dispatch check runs every command/high-byte/request combination with job
stubs destroying all registers except SP/result. Optional `--core CORE
--system-directory BIOS --output report.json` measures isolated sub-CPU overhead
for all routed commands, including headroom and batch floor probes.
`--baseline-rom`/`--baseline-listing` compare a prior dispatcher. Frozen MD/fixed
jobs do not measure full RPC or game performance.

The object-loading executor has a separate hardware-core comparison:

```sh
python build_tools/check_cd_objects.py --core /path/to/genesis_plus_gx_libretro.so --system-directory /path/to/mode1-fixture --before-rom /path/to/old.bin --before-listing /path/to/old.lst --output test-results/cd-objects
```

It stages mixed-era placements, free-slot snapshots and subroutine return
boundaries, then executes the real sub-68000 instructions in Genesis Plus GX.
The listing supplies the dynamic capacity. A comparison uses the smaller
capacity for both runs so the two executors receive identical slot masks.
Cases cover both X directions, vertical strips/jumps, Y seams, all four eras,
Good/Bad Future's shared state bank, pool exhaustion/retry, preserved-table
reloads, disabled jobs and changing wrap permission. It asserts the actual
self-modified opcode/operand bytes and compares complete spawn replies plus
all three persistent-state banks against the old ROM. The comparison also
requires a strictly lower total sub-CPU cycle count. A tie fails even when
the Python runner itself is faster. Omit both `--before-*` arguments for a
current-build smoke run; add `--pal` for that region. Costs
include the executor's slot scan and setup, but exclude main-CPU transport,
terrain drawing, frame scheduling and real hardware bus contention. Camera-read
counts come from the executed instructions, not static source occurrences.
Use `check_object_manager.py` for the broader native manager/Debug suite and
`check_ghz_loading.py` for full-frame fast-movement loading probes.

For old/new terrain execution, run `check_cd_terrain.py --baseline --rom OLD
--listing OLD_LISTING`, then pass its `report.json` as `--reference` to the new
run. Keep collision assets equal; shape-remap comparison belongs to the terrain
audit above. `--zone 0`/`1`/`2` covers GHZ/LZ/CPZ. Calls and complete planes include
mailbox waits; full frames also check jumping and free-RAM canaries without
requiring random/NPC phases to match. Prepared art DMA drains through VBlank
before a plane probe takes Word RAM.

Current-ROM runs also execute 20,480 native ground-attachment boundaries: both
actors' standing/rolling and miniature radii, both collision paths, all four surface orientations, signed X/Y
speeds, penetration limits, exact attachment thresholds and the running-disc
override. `--zone 4` adds the HPZ1 cliff at `$C00,$300`: Sonic and manually
controlled sidekick Tails walk left off its edge, fall onto the lower slope and
turn right for 240 frames each. The check rejects stepping down with a flat angle,
missing landing angles and false uphill pushing. Run with and without `--pal`;
the fixture stages initial positions, then uses ordinary controller input.

`--time-executors` additionally records `sub_cpu_cycles` from real CD instruction
execution in the selected zone. It times ground, forward, overhead, paired
floor, headroom, lateral sweeps and airborne operations across both paths and
standing, rolling and miniature shapes. It also times explicit floor and wall
points on both paths. Run GHZ (`--zone 0`) and SMZ (`--zone 8`)
to compare distinct and matching shape indices. It records the one-time path
patch cost and checks that the level loader installed the expected instructions.
The native reload check alternates between matching and distinct tables in the
same program, then changes chunk solidity on each path while the patch is live.
It covers player probes and explicit points whose shape lane can differ from
their requested solidity bit.
These slices exclude RPC waits; `md_cpu_cycles`
still includes the complete MD mailbox call. Input positions may take different
contact branches after a geometry correction, so compare the recorded samples
and behavior before attributing a change to instruction savings. Neither clock
measurement establishes a whole-frame or hardware speedup.

`check_player_shape.py --output test-results/player-shape.json` checks the actual
MD/CD executors against independent floor/wall/ceiling planes, both solidity
paths, miniature shafts and proposed growth. Non-character radii catch accidental
preset assumptions. Resizing covers every pair of tested shapes at all 256
angles, preserving the supported coordinate and both fractional coordinates.
Duck checks cover the physical and touch rectangles, all four anchors,
stationary rolling landings in a narrow shaft and blocked release retries.
The independently computed angle rounding must match the assembled CD table.
The same sweep covers attachment, jump clearance, the forward probe and wall
response. Airborne fixtures cover left/right waist contact at all 16 tile
phases, both solidity paths, top-only floors, ceilings and reflected slopes.
Thin-floor cases cover both actors, standing/rolling and miniature radii,
both collision paths, individual solidity flags, approach speeds through 64
pixels/update, and positions before/after the crossed surface. The floor occupies
only its tile's last pixel row, with empty space below. Two-pixel walls and
one-pixel roofs repeat the approach/solidity/shape checks, including fast diagonal
approaches, stacked strips and unchanged fractional coordinates. Empty scenes
at every tile phase reject false contacts during long falls or side/upward steps.
Growth cases cover thin obstructions on all four normals, empty expansion,
stopping beside either wall, narrow shafts and repeated duck release under a
thin roof. Holding Down at a compact wall contact preserves X and camera look
on either side. Releasing Down then permits the standing correction. The live
SMZ1 fixture requires steady X while the girder pushes a standing or ducking
rider against the bare right wall. Forward checks cover thin barriers on all four normals, both paths,
individual solidity flags, fractional motion and empty long steps. Separate
empty-fall cases seed previous floor/wall/ceiling angles and call each player's
actual landing entry, checking unchanged pose, velocity, angle and airborne flag.
The boundary cases include just over sixteen pixels/update with the feet at a
tile boundary, where an empty two-tile distance used to become a false landing.
These native checks execute assembled MD/CD contact code; they do not measure
hardware scheduling.
Another 1,008 crest cases cover the unchanged incoming velocity/angle, both
actors/paths, arbitrary radii, the disc override, air/water gravity and fractional
vertical speeds around the exact gravity boundary. The ground-attachment
boundary sweep also verifies that the twelve-byte packet retains Y-speed
fractions without overwriting the mailbox token.
Another 112 cases build continuous diagonal floors from the actual collision
profiles and verify attachment at the same upward speeds in both directions.
An additional 112 wave cases have level support under both feet but curved
terrain immediately ahead; both directions must remain attached. Smooth changes
below the existing discontinuity threshold also retain contact; the sharp-crest
matrix uses a 45-degree incoming tangent.

`check_air_sweeps.py --core CORE --system-directory BIOS --output OUTPUT`
adds actual game frames for both characters, sizes, rolling/standing poses and
collision paths. Its disposable RAM scene uses the shared bank's real one-pixel
floor/roof and two-pixel wall profiles. Normal movement, CD collision, landing
callbacks and subsequent input execute unchanged. It checks narrow contacts,
fast empty falls, rolling into either wall and walking away without a spindash,
and stopping/releasing under a thin roof. Grounded approaches repeat the real
two-pixel wall at six/nine/sixteen pixels per update in both directions. Empty
roll-jumps with cached floor/wall/ceiling angles check velocity, inertia and pose
through actual rendered frames. `--probe --rom OLD --listing OLD_LST`
records a matching-geometry baseline without asserting success. Repeat with
`--pal`. These scenes stage actors and RAM terrain, not source assets or a
complete controller-only level playthrough.

`check_cpz_paths.py --core CORE --system-directory BIOS --output OUTPUT` runs
12 routes per Final act and 32 per prototype act with Sonic and Tails,
full size and mini. The runner checks the vent cover against its grille
through 21 indicator colors. It verifies the metal ramp, both horizontal
cameras and active sprite sheets in Acts 1 and 2, and the six flap doors in
Acts 3 and 4. Static terrain excludes animated background tiles and the Act 2
water surface.

The Final checks visit the top entrance of every tube and require a release
at a different position. They exercise the Act 1 sign and Act 2 water trigger,
both pump directions, mount and intake positions, retained bubbles and
bridge art, eight staged attacks through player collision, all five tank,
rail and pump breakup frames, all four smoke phases, the camera unlock and
the capsule switch. Both exits must reach results. Actor staging and
invincibility isolate the fight. These tests cover selected routes, without
claiming continuous playthroughs or every timed fork.

The only staged state for each route is
the starting position/form, path and approach speed. Two prototype routes charge a
spindash from rest. Each route checks the exit elevation, retained speed,
number of loop crowns and absence of false pushing. An uphill crest may carry
the actor above its exit floor; a grounded exit must match that floor and an
airborne exit may not have fallen through it. Every unassisted takeoff must
retain the preceding ground tangent at the current inertia, including the
existing rolling X-speed limit.
`--act 1..4`, `--timezone 0..3` and `--pal` select the stage and region.
The native portion exercises both actors, both line axes, all lengths, the
grounded-only flag, priority-only flips, span boundaries, missing partners and Debug re-entry.

`check_mini_players.py --core CORE --system-directory BIOS --output OUTPUT`
first checks standing, ducking, release and charging at full size. It then
uses the real shrink beam and ordinary inputs for walking, ducking, charging, rolling,
jumping and Knuckles gliding, as well as Tails flight and tired poses for
both solo and controller-2 Tails.
It reads the hardware SAT and uploaded body tiles to check grounded feet;
CPU mapping fields can already describe the following VBlank's frame. It also
checks hidden oversized dust, both mixed-size carry pairings, both-mini carrying
and the passenger's real jump-off radii. Visual captures remain in the output.

`check_terrain_momentum.py --core CORE --system-directory BIOS --output OUTPUT`
repeats HPZ1's first green-rimmed chute at ten integer/subpixel alignments around
`$6C0,$180`, from rest with feet at the mouth. Neutral input and held Down run
separately. Clearing requires reaching the lower exit near `$600,$580` with at
least six pixels/update of rightward speed. It records entrance/exit velocity,
angle, inertia changes and terrain pushing stops. The MMZ1 Present bowl around
the time post at `$F91,$6C8` repeats both directions, three starting speeds and
two subpixel phases. Sonic and solo Tails repeat both scenes at their standing
and rolling radii; the real size laser creates each miniature form before its
runs. Only the initial state is staged; original terrain and placed objects stay
loaded. `--scene chute`/`bowl`, `--player 0`/`2`, `--full-only` and `--pal` narrow or
repeat the checks. `--probe` records an older ROM's failures without asserting
success; compare matching collision geometry. These fixtures do not measure
complete controller-only act playthroughs.
The chute run also checks that its authored entrance curls either character
without held Down. `check_autospin.py` retains the GHZ1 two-way traversal and
adds walking in from rest through its upper mouth. HPZ1's actual lower mouth
checks both sizes running or spindashing in from the right and climbing its
return bend. Walking into HPZ1's top chute from rest checks both sizes on its
authored primary collision path, retaining the ball until the lower exit.
Native checks cover either actor leaving first, center-only recrossing versus
a fully clear body, airborne exit release, retained slow momentum, ordinary
fast friction, braking/reversal input and zero-speed release without an impulse. Repeat the live routes with `--pal`.

`check_natural_ramps.py --core CORE --system-directory BIOS --output OUTPUT`
checks authored GHZ1/EHZ1 slopes and launching quarter-pipes as Sonic and solo
Tails, standing/rolling and full/miniature. The gentle routes run both directions
at six and nine pixels per update near GHZ `$16E0-$17E0` and EHZ `$13A0-$14B0`.
The quarter-pipes begin near GHZ `$6E0,$5BC` and EHZ `$460,$5C0`, with six, nine
and twelve pixels per update and neutral/held-Right input. They must release the
actor with upward velocity and sustained airborne ascent. The check stages only
initial approach state/form/camera. EHZ2's bowls at `$F80,$5C0` and `$1380,$7C0`
add a one-pixel/update slow control and six/nine/twelve-pixel approaches. Their
right side levels out and must produce a diagonal, tangent-preserving launch
followed by normal gravity; the left side continues climbing and must retain
contact through the tested incline. Takeoff vectors are checked directly
against the incoming angle and current inertia. The fixtures retain authored
terrain and placed objects, and the actual size laser creates miniatures.
Run again with `--pal`.
The regions are bounded fixtures, not complete controller-only act playthroughs.

Ring-job tests cover sparse/all-active timers, staggered collection, bank pauses,
reset and guards in HPZ/SMZ with both player modes. Their `--baseline` is a boolean
recording mode, not a path. Use the current word-ID plane audit for exhaustive
chunk/stream behavior.

```sh
python build_tools/check_cd_decompression.py --baseline /path/to/old.bin --baseline-listing /path/to/old.lst --output test-results/cd-codecs
```

The codec comparison needs a matching ROM/listing from before CD offload. It
executes every compressed span with the former MD decoder and current CD code,
including Kosinski modules, Nemesis XOR and Enigma attributes, with input/output
guards. Resumed PLC batches interleave unrelated decodes and yield across timer
wrap. Add `--core CORE --system-directory BIOS` for real PLC uploads under HPZ
water HBlank, exact VRAM output and resident block/chunk guards. Native results
do not certify hardware scheduling.

Audio macro/codec/stream/playback commands and branch-specific streaming tests
have one home: [sound validation](../build_tools/sound/README.md#validation).
Its `--priority` case checks bumper/Continue arbitration and `--switches` checks
rapid-switch DPCM continuity. After ROM bank-layout changes compare payloads and
playlist flags against the preceding ROM, then run audio, all act launches,
plane streaming in both acts and compiled VRAM checks in both regions.

## Disposable object course

The builder copies the checkout and replaces LZ2 with a flat course in the copy.
Choose an output directory **outside the checkout**. The builder uses the
normal platform tools and keeps the ROM, listing, placement manifest and build
log. The temporary checkout is removed on exit. Add `--keep-source` to retain
the instrumented copy in a new `source` subdirectory for inspection. Windows
uses the bundled Lua interpreter. Other hosts look for `lua5.4`, `lua` or `texlua`.

The recorder observes the ordinary, touch and unrolled live dispatch paths.
It preserves registers and CCR and caches the last routine pointer per slot.
The sweep checks each selected placement and requires execution evidence
for every distinct placement ID. Use the regular game build for timing and
for checking art banks in populated levels.

```sh
python build_tools/build_object_course.py --output /tmp/mystic-object-course
python build_tools/check_object_course.py --build /tmp/mystic-object-course --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/course/sweep
python build_tools/check_object_interactions.py --build /tmp/mystic-object-course --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/course/contacts
python build_tools/check_object_contexts.py --build /tmp/mystic-object-course --core /path/to/core.so --system-directory /path/to/mode1-fixture --output test-results/course/stage --case stage
```

The sweep and contact runners support `--pal` and `--player 2`. Use `--bank N`
to narrow the sweep or `--filter REGEX` to select contacts. Each writes one
report at the end. Keep each region and player combination in its own directory.
Contexts also offers `--case warp --player 2`; stage success/ownership is staged,
while real emerald pickup is covered by `check_seventh_emerald.py`.

Test-only floor/door art provenance is in `build_tools/object_course_art/sources.json`.
Prototype banks move only in the copied image; the legacy wall's `$590` overlap
is isolated and snapshots restore explosion art. LZ palettes do not certify
zone colors. Later SMZ/PP imports need their native-level checks. `layout_id` is
a test-side routine-pointer projection, not the SST dispatch format.

## Reports and evidence

Keep JSON, screenshots, WAVs, ROM hashes and matrices in explicit output folders;
`test-results/` is ignored. Retain matching ROM/listing, source/core identity and
region/player options with evidence. Do not commit generated snapshots to docs.

```sh
python build_tools/summarize_object_course.py --run Sonic-NTSC=test-results/course/sweep/report.json --run contacts=test-results/course/contacts/report.json --output test-results/course/coverage
```

The summarizer matches recorded IDs to the ordered `Obj_Index` in `md-main.asm`.
Supply reports from the matching build. It rejects failed cases and missing
execution evidence for listed placements. It reports partial coverage for files
that define several constructors. Add `--require-all` to fail if any placement
ID in the included object sources lacks evidence, even outside the selected runs.

Repeat `--run name=path` for other regions, players or contexts. Supplementary
`--boss GHZ-name=path` or `EHZ-name=path`, `--demo name=path` and
`--conveyor name=path` reports retain their own checks. Only the recorder
contributes to the executed ID set. Directly dispatched helpers and W.I.P.
sources remain visible in the inventory.

Known limits:

- `check_companion_sbz.py` offers `--probe` and lacks a PAL flag.
- Full revised-AI low/normal/high routes and the rare solo-Tails/backtracking
  monitor route remain incomplete. Focused tests do not establish those outcomes.
- Gator lifecycle/rendering does not certify its broken gameplay. Use
  `check_title_palette_controller.py` for the fixed title palette slot. Multi-body chains, controller handover
  and custom released-body recipes are not implemented/covered by platform tests.
- Source/editor API checks do not certify an interactive SonLVL desktop run.
  Emulation does not establish physical Mega-CD or commercial-BIOS compatibility.
