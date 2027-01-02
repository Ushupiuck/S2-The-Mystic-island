# Levels, act configuration and assets

Open Level Select from the [title selector’s unlocked page](Title-Background.md#title-selector-and-options).
Level Select exposes zones `$00-$0F`, four acts each, over two pages.
NEXT/PREVIOUS sits above SOUND TEST. Directions select entries, A/B/START
activates, and C cycles the [five player modes](Players-and-effects.md). Starter acts have valid
data and goals; they remain level-design templates.

On SOUND TEST, play `01`, `03`, `05`, `07` to unlock Debug with the ring jingle.
See [Debug controls](Objects.md#debug) for level-entry activation.
Select `VRAM CLEAR` and press Left or Right to switch `ON/OFF`. It defaults
ON for development and persists through level, era, special-stage and title/menu
changes until changed again. Console reset restores ON.
[Sprites and VRAM](Sprites-and-VRAM.md#scene-entry-pattern-retention) defines its scope.

| ID | Name | Current content |
| --- | --- | --- |
| 00 | Twilight Hill | GHZ-based acts |
| 01 | Rustic Ruins | LZ-based acts |
| 02 | Ancient Workbench | CPZ-based acts |
| 03 | Emerald Hill | EHZ-based acts |
| 04 | Crystal Valley | HPZ-based acts |
| 05 | Egg Mountain | HTZ-based acts |
| 06 | Metropolis | Unfinished act 1, starters 2-4 |
| 07 | Shocking Blizzard | Starters; final ice assets/layouts unfinished |
| 08 | Scrap Madness | S1 SBZ acts 1/2, starters 3/4 |
| 09 | Death Egg | Starters; final space assets/layouts unfinished |
| 0A | LEVEL 0A | Starters; act 1 tests PP enemies, wheel and propeller |
| 0B-0E | LEVEL 0B-0E | Starters |
| 0F | Metallic Madness | Experimental. Both acts have four eras. Act 2 covers all placed object families. Act 1 still has gaps. |

All 64 act entries have headers, placements, starts, bounds, collision,
cards, Debug lists and progression. SonLVL has matching present-day sections.
Outside the ported MMZ acts, timezone headers and layouts are prepared copies.
Object placements have era-presence masks and per-era state. Shared
[time poles](Objects.md#shared-checkpoint-and-time-poles) drive the era loader.

GHZ3's arena event `DynResize_GHZ3_End` sets `Pit_death_disabled` when
`Boss_defeated_flag` first becomes nonzero, after the explosion sequence.
Until then, the pit starts strictly below the larger of the current and
target camera Y limits plus 224. The event bypasses that check in both
ordinary movement and hurt recoil. Horizontal limits and other damage stay
active. `Level_ClrRam` clears the policy on each level load.

All four GHZ acts have paired [AutoSpin entrances](Objects.md#rolling-tunnel-entrances)
at their existing S-tunnel mouths. The gates load with the X band, including
the lower mouths below the camera's usual loading strip. The high Act 1
tunnel's lower mouth opens over a drop and also accepts an airborne crossing.
HPZ1's first green-rimmed chute has an airborne downward gate at `$06C0,$0180`
and a left-facing gate outside its lower mouth at `$0510,$0570`. Both load
independently of the camera's Y strip and exist in all eras. The lower gate
allows running or spindashing back into the pipe without reversing momentum.

### Chemical Plant and Ancient Workbench

Acts 1 and 2 use Sonic 2 Final in all four eras. The reference is
[sonicretro/s2disasm at 3195c1b](https://github.com/sonicretro/s2disasm/tree/3195c1bca23bfd39e9772182f1c8277bbf077ef3).
The foregrounds span 82×16 and 91×16 chunks after trimming the unused right
margin. The repeating 6×7 backgrounds keep the pink CPZ palette. Both planes
use the same 345-chunk bank. It retains the first 179 prototype entries.
Resolve tiles by pixels and flips and blocks by art, priority and both
collision indices. Final chunk IDs cannot be used directly in this bank.
The animated source block `$2FF` maps to `$1B7`. The empty block remains
Mystic Island's transparent block zero.

The skyline scrolls at X/8, the lower factory at X/2 and both at Y/4.
`Deform_CPZ` ripples the 16 lines from `$120` through `$12F` in background
coordinates. The CD provider switches horizontal cameras at `$130`.
Act 2 starts the water at `$710`. Crossing camera X `$1DE0` raises it to
`$510` and the arena locks at `$2A20`. The capsule exit opens to `$2C30`.

Act 1 contains 195 rings in 92 groups and 153 object records. Act 2 contains
157 rings in 108 groups and 202 source placements plus the capsule button.
Use the upstream Fixed Files variants for the one-way gates. The shared
object format translates IDs, monitor rewards and any-height flags.
See [Chemical Plant objects](Objects.md#chemical-plant-objects).

Acts 3 and 4 keep the 68×16 Nick Arcade foreground, earlier background
scrolling and flap doors. Their 84 switches include the two stacked loops
at `$0E80,$0480` and `$1680,$0280` and the crossing resets for the braids.

GHZ4 retains its sparse authored object layout for useful object-testing terrain.
Its loop at chunk origin `$1000,$0500` now has Act 3's matching three pathswappers
(`$1080,$0550/$0091`, `$1108,$0540/$0011`, `$1108,$05A0/$0010`), present in
all eras. The act also has four authored platform test stations: detachable
conveyor/grip/button at `$0180,$0520`, moving mixed spring pair at `$0400,$0480`,
ICZ rail/monitor swing at `$0680,$0380`, and square-moving spike platform at
`$0900,$0480`. These are ordinary SonLVL-editable placements; detailed stress
fixtures remain disposable. Act 4's lower camera limit is `$0700`, allowing
the entrance-gap water to be reached before the death plane. The [shared bank pieces](#green-hill-chunk-groups)
have side collision below the old wall edge to keep rafts out of the terrain.
Its act-specific art kit loads only the swinging platform/ball, the packed
spring atlas, the shared handhold/chain bank and the portable button, in addition to common
HUD/monitor/spike/effect/animal/player art. Its module list is explicitly empty;
bridge, rock, wall, ground-explosion and badnik loads from Acts 1–3 are omitted.
`Debug_GHZ4` lists the matching test objects independently of the earlier acts.
Add further art and Debug entries to this act's own lists when extending it.

LZ1's six Ballhog placements were temporary bomb/wall test fixtures and are
removed. The thirteen conveyor/wheel placements retain their original bytes.
All four LZ module lists omit the copied horizontal/vertical Ballhog loads;
the entries remain commented out for convenient act-specific reuse. GHZ1's four
starting Ballhog test placements are also removed, with its Ballhog module,
ground-explosion and shared Debug test entries commented out. Scrap Madness's
ten authored Ballhogs, their code and atlas are unchanged. Those two enemy banks total
71 tiles (2,272 bytes). GHZ now uses that space to move Newtron/Chopper below
the packed spring atlas; a future LZ act recipe needs its own compatible allocation.

The friends-demo route ends after EHZ Act 2's result card. Its `LevelOrder`
entry is `$0000`, the existing SEGA-screen sentinel; unfinished EHZ Acts 3/4
remain selectable for development but are outside normal progression.

## Green Hill chunk groups

Twilight Hill uses the original GHZ 256×256 boundaries in all four acts and
eras. In `mappings/128x128/GHZ.unc`, `$00` is empty. Slots `$01-$F4` hold 61
consecutive groups of four 128×128 chunks in top-left, top-right, bottom-left,
bottom-right order. Each quadrant has its own slot, even when empty or repeated
in another group. Unplaced definitions remain available. The engine still reads
individual 128×128 cells. See [planned editor support](#planned-layout-format).

| Sonic 1 definition | Mystic Island slots | Use |
|---|---|---|
| `$01-$2B` | `$01-$AC` | Original order, including `$14` at `$4D-$50` |
| `$2C` | `$4D-$50` | Same art as `$14`, with side and underside collision on path B |
| `$2D-$35` | `$AD-$D0` | Original order, ending with the loop |
| `$36` | `$CD-$D0` | Second path of the existing `$35` loop |
| `$37-$3F` | `$D1-$F4` | Remaining groups in original order |

The wall pair shares all 256 block placements. The 14 different solidity
flags are in columns 4 and 15 of the bottom half, counting from zero.
Keep the four all-era `$0A` lines with each placement when moving it. They
surround the lower half at X ±256 and Y ±256 from its center. Act 1 at
`$0F00` and Acts 3/4 at `$0600` and `$1200` select A even after a loop.
Acts 3/4 at `$1D00` select B on entry and A on exit. A line takes effect
when an actor crosses it. Starting inside in Debug can skip that crossing.

The groups keep Mystic Island's [block and collision data](#terrain-and-tile-animation),
including the existing solidity edits in `$02`, `$1F` and `$20`. The present
Act 3 arena retains its individual cell overrides. The raft's wall probes
always use A. Shared slots `$39`, `$3B`, `$51`, `$53`, `$57` and `$D3` therefore
carry the Act 4 bank fixes on A. Keep the matching `$0A` perimeters around
dry placements to select B there and return to A on exit. Slots `$F5-$FE`
are free. The unplaced piece at `$FF` remains available.
See [migration checks](Testing.md#terrain-and-independent-planes).

## Metallic Madness import (experimental)

Zone `$0F` Acts 1 and 2 select independent Present/Past/Good Future/Bad Future art,
blocks, chunks, layouts, palettes and collision indexes. The source is
[Ushupiuck/scddisasm `test-1`](https://github.com/Ushupiuck/scddisasm/tree/test-1),
revision `791253ba1922d7c4142a40975860d1b3bb37b9f7`.
`python build_tools/import_metallic_madness.py --source /path/to/scddisasm`
imports those sources; `--check` verifies regeneration without writing.
Ordinary builds preserve the editable `.unc` assets. An explicit import regenerates them.
Acts 3-4 still use their development terrain. The planned Act 3 keeps the full
terrain and chunk map, including the far-right segment. Omit the specified
lightbugs, special door, boss and entrance piston from the object placements.
The import continues directly on `Mystic-Island-(Experimental)`, which includes
the former MMZ branch and the latest shared fixes. Act 2 maps every family
in the pinned R8 placement file. The importer rejects unknown Act 2 families.
`MMZ2_PLACEMENT_OFFSETS` preserves 55 hand-aligned monitors, posts,
springs, spikes and crushers by CD family and source position. Existing
records at the same X retain their load order. Run the [Act 2 checks](Testing.md)
to compare the object layout, tunnel paths and four ring layouts without
overwriting edited terrain or Act 1 data.

Each Act-1 bank has 111 authored 256px chunks. All four quadrants are kept,
including unplaced/duplicate pieces: 445 runtime chunks with blank chunk zero.
Foreground is 64 by 16 cells; background is 48 by 6. Block sheets retain 551
entries, zero-filling the source bank's unprovided references so the full chunk
bank remains editable. Source collision paths share the original CD profile;
seven exact profiles occupy previously unused shared slots `$CC-$D0/$D8-$D9`.
Existing profile bytes and angles are unchanged. Imported nonzero terrain tiles
move past the common sixteen-tile water prefix. The importer checks the declared
sprite boundary and animation allocations before writing. Act 2 additionally
uses nine previously unused profiles at `$DA-$DC/$F5-$FA`. Its CD `$6E` ramp
matches the height and width of shared `$69`. It uses the shared `$D0` angle,
eight angle units from CD's `$C8`. Runtime and SonLVL read the same bank.

`_inc/Metallic Madness Events.asm` derives parallax directly from the camera:
Act-1 Y at 1/4, distant X at 1/4, near X at 1/2 and the intermediate layer at 3/16.
Present and both futures share one 96-row selector list; Past uses its own
longer gradients. MD hscroll and the CD row provider read the same ROM lists.
Nine gradient values replace the original expanded row scratch. Eight-line
writes use at most the declared hscroll padding. The unsigned interpolation
quotient avoids the source's sign extension at the far right of the stage.
Timezone travels in the formerly padded terrain-frame byte; packet size is
unchanged. Act 2 uses Y at 1/8 and 64 eight-pixel rows. Present and Bad
Future share a pattern. Past and Good Future each have two distinct gradients.
In Act 2 Good Future, the upper 20 rows interpolate from the 3/16 camera
toward the foreground in reverse order. Then 14 rows track the distant camera,
18 interpolate from distant toward near and 12 track the near camera. Both
gradients use 1/32-pixel steps and an unsigned quotient to avoid reversing
near the right edge. Only the two gradient regions repeat a fixed 512-pixel
strip. The CD streams the other rows from the appropriate moving camera.

`_inc/Metallic Madness Animation Data.asm` contains the per-era palette and tile
scripts. Present has five tile streams, Good Future three, Bad Future four and
Past none, matching the source's active callbacks. Equal raw frames share the
332-tile `art/uncompressed/MMZ1 Animated.unc` bank, including all Present/Bad
Future overlap. The raw bank follows the sound banks to avoid inflating their
alignment holes. Existing animation counters and twelve palette-state bytes
are reused; no new persistent MD RAM is needed. Act 2 has its own four-era
scripts in `_inc/Metallic Madness 2 Animation Data.asm` and a 292-tile raw bank.
The Past panel at `$24A-$24D` runs its six original five-update frames.
It shares the frame payloads already used in the other eras.
Acts 3-4 exit these callbacks.
Both acts cycle `$26-$28`. The subsequent background cycles depend on the
act as well as the era. Act 2 uses its own `$31-$33` scripts in Present and
Bad Future, and `$31-$32` in Past. In Good Future the CD routine returns
after the shared three, leaving Act 2's backdrop color `$31` at `$200`.
Only Act 1 uses the yellow/cyan Good Future flash. Its source `$31` script
has color indices `$16/$42` outside its three-word table. Its six flash steps are bounded, interpreting those two
values as 22/66-update holds instead of reading executable code as colors.

The first shared object families now have MMZ variants: `$A4` diagonal saw,
`$A5` crusher, `$A6` vanishing platforms, `$A9` fixed/curved spinning platforms,
`$1B` progressively crumbling floors/static blocks and `$B0` patrolling carriers.
Zone `$0F` selects them automatically; word-subtype bit 8 explicitly selects
one in another act loading compatible art. The F1 Debug list exposes these
variants, the existing morphing platform, propeller and wheeled carrier, plus
the common ring/shield/invincibility/speed monitors. Mecha-Bu is also implemented for both acts, including its independent blade
and both actors' touch responses. The shared `$AE` Bomb family also implements
Bigbom. The importer supplies 220 placements in act 1 and 366 in act 2
across the adopted families. It regenerates their translated settings and
preserves other editable rows. Unrelated invisible collision switches remain
in the act even though they share the rotating door's `$0A` slot.

| Adopted family | ID | Act 1 | Act 2 |
| --- | --- | --- | --- |
| Good Future doves and sheep | `$0E` | 0 | 8 |
| Goal marker | `$C3` | 0 | 1 |
| Mecha-Bu | `$B8` | 6 | 5 |
| Poh Bee | `$BE` | 5 | 0 |
| Bigbom | `$AE` | 0 | 12 |
| Dango | `$BA` | 0 | 8 |
| Twin Walker | `$BB` | 0 | 1 |
| Seesaw trap | `$BC` | 3 | 0 |
| Compound spike crusher | `$BD` | 0 | 1 |
| Crumbling floor / static block | `$1B` | 10 | 18 |
| Crusher / launcher | `$A5` | 10 | 15 |
| Vertical doors | `$30` | 0 | 14 |
| Diagonal buzzsaw | `$A4` | 12 | 0 |
| Vanishing platforms | `$A6` | 23 | 0 |
| Fixed / curved flippers | `$A9` | 18 | 0 |
| Spring carrier | `$B0` | 10 | 9 |
| Morphing platform | `$20` | 4 | 0 |
| Propeller | `$B7` | 9 | 0 |
| Checkpoint | `$79` | 8 | 7 |
| Spring | `$14` | 31 | 48 |
| Monitor | `$12` | 19 | 26 |
| PAST / FUTURE pole | `$79` | 16 | 25 |
| Robot generator | `$B9` | 1 | 1 |
| Finish signpost / giant ring | `$7E/$7B` | 2 | 2 |
| Revolving door | `$0A` | 0 | 6 |
| Tube cover / button | `$30/$AF` | 0 | 33 |
| Automatic pipe / steering junction | `$AB` | 0 | 41 |
| Running disc | `$A1` | 0 | 11 |
| Invisible block | `$AC` | 0 | 14 |
| Stationary spikes | `$15` | 33 | 55 |
| Size-changing laser | `$BF` | 0 | 5 |

In each act the Past generator has a solid body and a larger attack hitbox.
Either player's rolling, spindash or other supported attack can destroy it
from any side. The hit sets the Good Future flag and starts 21 timed bursts,
then the shell returns at the placement's original Y.

The two MMZ1 vanishing staircases use independent placements at the same
member coordinates. Their individual delays are 90, 180 and 270 updates.
The importer expands the source formation into those editable placements.

The importer translates signed CD floor widths to the explicit static flag,
moves diagonal-saw direction bits to placement flips, and translates CD's
moving yellow-up spring to carrier preset 1 (preset 2 is sideward here).
Act 2's vertical door placements move the source Y up 16 pixels to anchor the
[shared door](Objects.md#vertical-doors) at its closed seam. The original era
masks and lamp sides carry through to the placement records.
Act 2 keeps CD's primary, secondary and shared spike placements using the
ordinary stationary arrangement `$00`. The source `$FB` secondary spikes face upward.
The two 64-pixel pits at X `$0490/$04B0` and `$0D90/$0DB0` have
spikes recessed eight pixels to preserve their original upper contact
boundary without a special hitbox. The Act 2 spike at X `$16AF` also moves one pixel right. The Past's two `$F8` placements at
`$0A18,$03F0` and `$0C18,$03F0` reuse the 48-pixel static slab and
are solid on the secondary path.
Ordinary springs translate CD's direction/color bits and placement flips to
the existing `$14` subtypes. They retain Mystic Island's shared art, strengths
and behavior, including diagonal speed; the unused CD low bit does not enable
S3&K's twirl option.
The original time poles and generators use their authored era masks.
The generator is at `$1A47,$0481` in act 1 and `$0548,$0580` in act 2.
Both are active in Past and have dormant shells in Present. The time poles
and monitors in act 2 use the same per-player collision-path filter.

Metallic Madness uses independent ring layouts for each era in both acts.
Act 1 has 151 shared rings in each era. Act 2 has 157 rings in Present and
156 in each other era. Its secondary-path counts are 16 in Present, 29 in Past,
and 16 in each Future. Adjust their paths in the
[SonLVL ring properties](../SonLVL%20INI%20Files/README.md#ring-layouts).

Act 2 has a separate [goal marker](Objects.md#mmz2-animals-and-goal-marker)
at `$1C11,$00C6` on the upper route in all eras. It disarms a time pole and
limits backtracking. The player still has to reach the finish sign.

Both finish signs keep the source X at `$1F40` and the same foot position.
The shared sprite's taller lower half places its origin at `$0540` in act 1
and `$00C0` in act 2. Both use the [single-exit lower path guard](Objects.md#signpost)
to exclude passages below the finish while allowing flight above it.
Each act also has its original giant-ring placement, which uses the shared
special-stage entry and threshold.

The Act-1 sprite atlas occupies `$26D-$449`; the complete 41-tile Bomb bank
follows at `$44A-$472`, leaving five tiles before the reused morphing bank at
`$478`. Each act selects seven primary Moduled Kosinski+
banks: 165 tiles shared between acts (crusher/floor, Mecha-Bu, time-post heads
and generator), plus three private ranges. All four era headers select the
same primary list for a given act. Act 1 queues five invariant banks and one
saw/seesaw variant; Act 2 queues six invariant banks. Both then select one
shared generator variant in `LoadLevelPrimaryPLC`. The mutually exclusive
supplements occupy identical VRAM destinations; the default is not uploaded
before its alternative. Act 1 has 312 private tiles and
Act 2 has 273, including the 12-tile goal face. Twin Walker
streams its 17 tiles into the Act-1 propeller window when needed. Past uses
the separate generator bank; Act-1 Good Future selects its own saw/seesaw bank.
Full atlas archives are no longer linked into the ROM.
Shared morphing (8 tiles), propeller (49 tiles) and wheel art retain their
existing files. Ordinary builds repack editable sprite masters through
`build_end_art.py`; an explicit import regenerates source conversions.
Mappings bake each source rectangle's palette role. MMZ's enemy ramp uses
`ENEMY_FROM_MMZ`, not the earlier S2 palette permutation. The time-post bank
now contains only 22 sign-head tiles; checkpoints and time poles share the
common Sonic 1 stem and blue/red/yellow heads. `$79` exposes all three functions
in Debug and SonLVL. The shared `$B9` generator uses the existing 23-tile bank
at the same atlas offset in both acts. Destroying it in Past enables Good
Future for the current act. Moving to the next act starts in Present and
clears the generator state.

Act-2 terrain preparation keeps every authored source-chunk quadrant. The
following counts describe the current checkpoint; paired collision paths append
only the necessary block/chunk copies.

| Era | Low tiles | Blocks | Chunks |
| --- | --- | --- | --- |
| Present | 602 | 560 | 445 |
| Past | 590 | 532 | 451 |
| Good Future | 598 | 611 | 445 |
| Bad Future | 621 | 556 | 445 |

Act-2 foreground/background dimensions are 66x16 and 48x4 cells. Bad Future
keeps all 621 tiles contiguous at `$000-$26C`, including its animated tail.
The bank covers both foreground and background after the reserved water
prefix. Across the four eras, Act 1 reaches `$25B` in Bad Future. Act 2 reaches
`$26C` in Bad Future, so the shared object atlas starts at `$26D`, leaving
seventeen unused tiles in Act 1. PLCs, mappings, time-post heads and editor
previews share that base. Each MMZ primary list stages seven requests.
With VRAM CLEAR and the two-entry life list, the opening uses 11 of 16
staging slots and three of 16 direct Kosinski+ module slots.

`$260` is a customary suggestion, not a fixed hardware boundary. For a given
act the object region normally begins where its terrain ends. Moving that
boundary requires updating its actual object consumers and checking shared
banks, but level-specific/shared object art can occupy the available space.

The [revolving door variant of `$0A`](Objects.md#collision-path-switches-and-doors)
uses the resident Act-2 door sprites and the shared per-actor path and priority
switch. Each CD `$3E` record anchors the bottom plate. One `$0A` placement
with subtype `$8030` sits 88 pixels above it at the assembly center. There
are six Act 2 records and five doors per era. At X `$0A48`, the Past uses
center Y `$0691` and the other eras use `$0790`. An individual turn changes
the rider’s path, priority and facing together. CD’s moving spike wall is a
separate Act 3 placement.

The source route pairs and three steering junctions
use the shared [automatic pipe](Objects.md#automatic-transport-paths).
Pressure buttons and passage from below open the pipe covers.

Act 2 has three grow emitters and two shrink emitters. The shrink emitter
at `$1D48,$048B` is present in both Futures. The others are present in all
four eras. [Size-changing lasers](Objects.md#size-changing-lasers) use the art
already resident in the Act 2 atlas.

`art/nemesis/Flicky/Sheep.nem` is the complete editable sheep archive. Its
front uses the upright release pose with a bare black head, a blunt muzzle
and compact gold horn curls. Fleece begins at the neck. Its side poses use tiles
`$08-$13` of the same `test-1` animal archive and use the palette conversion
described below for the dove. Player palette slots `$2` and `$4` supply gold,
with `$6-$9` supplying fleece shades and the horns' inner shadow.

The sheep shares `Map_Animals2` with Pig, Squirrel, Mouse, Monkey and Bear.
Its six-tile 16x24 front rectangle occupies tiles `$00-$05`, followed by the
two six-tile 24x16 side rectangles at `$06-$0B` and `$0C-$11`. All 18 tiles
fit `ArtTile_Animal_1`.

`art/nemesis/Flicky/Dove.nem` is the complete editable dove archive. It uses
the existing `Map_Animals1` family shared by Chicken, Flicky and Eagle. The
front release pose occupies tiles `$00-$05`, followed by the two side poses
at `$06-$09` and `$0A-$0D`. All 14 tiles fit `ArtTile_Animal_2`.

The side poses come from tiles `$00-$07` of `src/gfx/r8/animals.nem` in
[Ushupiuck/scddisasm, branch test-1](https://github.com/Ushupiuck/scddisasm/tree/test-1),
revision `791253ba1922d7c4142a40975860d1b3bb37b9f7`. Their palette indices
use `PLAYER_FROM_S1` from `build_tools/sprite_palette.py`. The front copies
the first six tiles of `art/nemesis/Flicky/Flicky.nem` with `$A` changed to
`$6`, `$B` to `$7`, `$C` to `$8` and `$D` to `$8`. These slots supply the
white/gray plumage and gray cheeks on player palette line 0.

MMZ uses the sheep and dove for badnik releases. Act 2 also places four
of each in the Good Future. The opening pair waits for the ordinary post-card
load, including the equivalent load on a cardless arrival. Neither bank adds
a primary request.

Act 1 still lacks Scarab, its four Good Future animals and its goal marker.
Act 3 and an uninterrupted controller traversal of Act 2 remain pending.

## Ring layouts

Every act reads a single ring layout from `level/rings/` per distinct era.
`RingPos_Index` in `md-main.asm` selects the layout through a signed word offset
from the index, with four slots per act in Present, Past, Good Future, Bad Future
order. Acts with shared rings point all four slots at the same file. An empty
layout contains an explicit end record.

All words are big-endian. X occupies 15 bits and Y occupies the low 12 bits
of its word. Y bits 12–13 are reserved. Y bits 14–15 carry the collision path
and are copied directly into the active ring entry.

| Record | Words | Meaning |
| --- | --- | --- |
| Single ring | `XXXX YYYY` | One ring at X/Y on the encoded path. |
| Horizontal group | `800n XXXX YYYY` | `n + 1` rings at 24-pixel X intervals. |
| Vertical group | `810n XXXX YYYY` | `n + 1` rings at 24-pixel Y intervals. |
| End | `FFFF 0000` | End marker, including for empty layouts. |

Group count-minus-one `n` is 0–7. Each ring in a group has the same path.
The Y tag is `$0000` for Shared, `$4000` for Primary, or `$8000` for
Secondary. Shared rings can be collected on either path. Primary and secondary
rings use each actor's current collision path independently. Primary rings draw
above the foreground. A layout may expand to at most 300 rings between the
RAM sentinels. The manager uses a stable, sentinel-bounded insertion sort on
the populated X/Y records. Already ordered entries require no writes; rings
with equal X keep their layout expansion order for Time Warp bookkeeping.

`build_tools/ring_layout.py` is the shared importer and placement-tool codec.
The editor uses [its custom ring layout reader/writer](../SonLVL%20INI%20Files/README.md#ring-layouts).

## Foreground vertical placement

All four GHZ acts have moved down `$200` pixels (four 128-pixel rows); all four
EHZ acts have moved down `$300` (six rows). MTZ1 has moved down `$500` (ten rows),
using its existing `startpos/006_1.bin` source. All era foregrounds, object/ring
placements and starts use those authored coordinates. Camera bounds, dynamic
GHZ limits, boss anchors and GHZ4's water basin/editor height move with them.
Foreground top bounds are now `$200` for GHZ and `$300` for EHZ. Background
layouts remain independent; EHZ2's 1/8 vertical parallax exposes up to 96 more pixels
of its PP panorama at the equivalent route position.

`build_tools/shift_level_foreground.py LEVEL... --dy 0x80` previews a relative
translation of binary foreground/placement/ring/start sources; `--write` applies
it after validating the complete selection. It preserves packed Y flags and
ring-group counts, all X coordinates and background cells. Coordinate-dependent
ASM events, water and editor settings must be updated alongside the binary data;
the tool does not infer them. Do not repeat an already-applied shift.
Use `--start-file startpos/006_1.bin` for MTZ1's differently named start source.

All 64 acts were surveyed. LZ, CPZ, HPZ, HTZ and SMZ1/2 already have authored
terrain reaching row 15. The remaining starter acts fill rows 3–15 with solid
terrain chunks; those rows are not empty padding. They retain their coordinates.

Camera seam arithmetic uses `Level_YWrapMask` consistently. A negative top bound
enables the existing `$0800` seam (including SMZ2); ordinary acts clamp at their
authored bounds, even beyond `$0800`. The 32-row Mode 1 layout capacity is
independent of whether a particular act wraps.
At level load, negative-top acts fold the resident foreground row lookups
above `$800` onto the first sixteen rows. Rendering, floor/ceiling/wall sensors
and layout edits therefore address the same terrain on either side of the seam,
including negative sensor coordinates before the player's position wraps.
This changes only runtime lookup offsets: authored layouts and independent
background dimensions stay intact. Ordinary acts keep all 32 foreground rows.

## Per-act art

`_inc/Pattern Load Cues.asm` contains the pointer table, IDs, and separate
Nemesis Main/Extra lists for all 64 acts, including starter slots.
Each has an independent **unsigned-byte** ID; IDs above `$7F` are valid.
The four `LevelHeaders*.asm` tables choose act IDs independently, but reuse
the same IDs when the art list is shared. MMZ's typed primary lists and
small timezone-specific supplements live in the Kosinski+ section.

Edit the desired act's `plcm ArtLabel, ArtTile_Destination` entries directly.
Each list follows the ordinary count/entries/end-label format; `plccheck`
checks its queue budget. Empty lists use `dc.w -1`; when adding their first
entry, use the computed count header shown by the populated lists.
Art, mappings and [VRAM lifetimes](Sprites-and-VRAM.md) must agree.
SMZ act 2's Kemusi load is an example of a differing act list.

Main loads during the title card. Its 16 staging slots include four reserved
for the largest life-art list (two) and the HUD and sparkles restored by VRAM
CLEAR (two). That leaves twelve for the act. Extra runs after terrain and has
all 16 slots. Assembly rejects overflow. An empty list has count `-1`.

`Level_LoadCommonArt` submits `PLC_Main2` directly to the module queue via
`QuickKosPLC`. The checkpoint pole, monitor bodies and spikes take three slots
there. Both the title card and same-act era reload wait for both queues and
the following VBlank. Era travel skips the card itself and still loads Main
and Extra. The per-act module list, explosion art and animals stay in the
shared post-card phase. Animal art retains slots `$5E0` and `$5F2`.

Shared HUD, monitors and checkpoints retain their own lifecycle. Resident boss,
capsule, explosion, signpost bonus and Mecha effect art use the named
`PLCKosM_Boss`, `GHZBoss`, `LZBoss`, `Capsule`, `Explode`, `ExplosionWall`, `Signpost` and
`MechaSonic` lists in the same file. Edit their explicit `plreqKosM` entries.
The old `plcid_*` event IDs still address these lists through typed index entries;
there is one payload per list, with `PLC_*` labels retained as address aliases. The Kosinski module index also has separately named act lists,
including distinct empty recipes ready for later additions. The direct module
queue holds 16 archives, matching the 16-entry Nemesis staging queue. Its
capacity is independent of the four-entry decompression job queue.
Typed module requests retire only after the final DMA crosses an actual VBlank.
They use `Vint_runcount`, which advances during loading/title cards as well as
gameplay, rather than the level-only `Timer_frames`. Repeated service calls
within one VBlank cannot retire a pending request.
The Mode 1 build decodes both on the sub-CPU and queues prepared RAM output for
DMA. Its resumable PLC and module ownership contracts live in
[Mega-CD](Mega-CD.md#asset-decompression-and-plcs); the editable lists keep their
existing format.

Objects still select named art bases in their own code. A per-act logical
asset-to-tile binding/allocation system was discussed but is not implemented;
these PLCs do not dynamically allocate object VRAM or encode allocation in mappings.

## Per-act music

Edit `MusicList` in `md-main.asm`: each zone row holds four independent IDs in act
1-4 order as **words**. Use the generated `MusID_*` names. For example:

```asm
		dc.w MusID_GHZ, MusID_EHZ, MusID_GRGZ1, MusID_GRGZ2 ; GHZ
```

Defaults repeat each zone's existing song. Assembly checks all 64 entries
against `LevelActCount` (`LevelCount * ActsPerZone`). Level entry, drowning
recovery, invincibility expiry and GHZ/EHZ boss cleanup share `GetLevelMusic`,
preserving act selection. Invincibility/boss music retains
priority; one-up jingles restore the driver's saved context. Sound formats
and importing belong in [the sound guide](../build_tools/sound/README.md).
When the primary player regains air during the warning, the locked boss
theme takes precedence over invincibility and the act track. The return
request survives both the splash and a countdown still starting up.
GHZ, EHZ and Mecha Sonic request the driver's fade-out command on defeat,
before their existing escape, reward or results handoffs.

## Water configuration

`_inc/WaterFeatures.asm` owns four explicit tables covering all 64 acts:
`WaterFlags` enables water, `WaterHeight` supplies the initial surface Y,
`WaterPaletteIDs` selects the underwater palette, and `DynWater_Index` selects
the target-height routine. Each zone has four entries
in act order. This provides the full-table coverage of s2disasm's
`useFullWaterTables`, adapted to this project's sixteen four-act zones; there
is no reduced-table build mode. Level entry, height initialization and dynamic
dispatch all use the same zone/act index. Assembly checks every table's length.

LZ and HPZ retain their previous four heights and dynamic routines. GHZ4
enables a stationary target at `$0600` for its entrance-gap raft test. Other
slots start dry, with editable `$600` heights and `DynWater_Null`. Enabling a
slot also enables its water surface, palette split and player water behavior;
set the act's WaterPaletteIDs entry (dry slots retain the HPZ fallback) and
choose a suitable art allocation before designing that act.
LZ act 4 selects the SBZ3 underwater character palette. Checkpoints retain
the existing saved water state and height behavior. Player physics and wave
sprites read the world water height. A full level VBlank sets the palette
split from that height and the foreground Y scroll it submits with the sprites.
A lag VBlank repeats the previous split. HBlank changes colors once the visible
line arrives, even if an earlier interrupt was pending.

GHZ4 loads a full four-line teal underwater palette, generated by
`python build_tools/build_ghz4_water_palette.py` from `SonicAndTails.bin`,
`GHZ.bin` and the waterfall cycle. It blends 25% RGB `(0,6,7)` in the MD
channel range, then quantizes to hardware colors. Its underwater waterfall
uses the matching four phases. SonLVL exposes this palette at the shifted height `$0600`.
The initial full palette and fade destination select the same descriptor.

Dry GHZ acts borrow water-surface VRAM for their smashable walls; relocate that
art before enabling their water, as described below.

## Mode 1 plane engine

Mode 1 uses independent foreground/background rectangles on the existing
128-pixel chunk grid. Each plane can be 1..256 chunks wide and 1..32 high;
the combined decoded file must fit 32 KiB. Chunk IDs are unsigned words,
with 1,024 physical chunks available in CD PRG RAM. Blocks remain a mutable
6-KiB RAM table; neither the renderer nor collision reads block definitions
from ROM during gameplay. Live block edits therefore retain their existing
storage and editing advantages.

`_inc/Level Plane Events.asm` contains one explicit six-long record per act:
FG initialization, BG initialization, FG event, BG event, CD FG source provider,
and CD BG source provider. Edit that act's record to select its behavior.
Camera/deformation events execute on MD; drawing providers execute on CD.
GHZ and SMZ1 retain their banded backgrounds, including GHZ's split hill/water
row (scrolling upper eight pixels, fixed lower eight). Other acts can independently
select or add providers. Art/blocks/chunks still use the ordinary per-act
headers. Shared/act-exclusive art banks and smooth act transitions are separate
resource choices, not prerequisites for this engine.

`level/layout/**/*.kosp` is the authoritative editable Mode 1 layout set,
including all four eras. SonLVL's `Common/LevelLayout.cs` reads and saves the
same format and supports resizing FG and BG independently. Saving generates
relative lookup offsets; it never embeds RAM addresses. The Python codec is
`build_tools/level_layout.py`, and the normal Lua build validates every file
before assembly. Each compressed archive is followed by `even`, keeping
subsequent word tables aligned. Foreground cells outside the authored rectangle select empty
chunk 0; background cells repeat using precomputed row/column tables, including
non-power-of-two dimensions. Runtime coordinates wrap at 256 by 32 chunks.

Old repeated strips and outer padding have been reduced to one complete
background span: GHZ is 64x2 chunks, CPZ 6x7 in Acts 1 and 2 and 6x6 in Acts 3 and 4, EHZ 4x2, and HPZ 8x9.
Unique HTZ background cells, including its distant draft arrangements, are
retained. `python build_tools/compact_level_backgrounds.py` reports further
reductions; add `--write` only when deliberately removing old workaround copies
and padding. Normal builds and SonLVL saves preserve authored dimensions and
empty margins. The SMZ importer retains its already compact backgrounds.

Decoded format, all words big-endian:

| Offset | Contents |
| --- | --- |
| `$0000` | Magic `$504C` (`PL`), version 2 |
| `$0004` | FG width/height, BG width/height, four words |
| `$000C` | FG lookup record: 32 row offsets, 256 column offsets |
| `$024C` | BG lookup record, same structure |
| `$048C` | Word chunk cells; FG rows include one empty column and a final empty row |

Offsets are relative to their own plane record. Row plus column lookup directly
addresses a cell; loading requires no relocation, multiplication or in-game
validation. External validation checks dimensions, capacity, IDs and every
precomputed offset. Layout scripts use `Layout_Read`/`Layout_Write` with
`d0.w = row<<8 | column`; reads return `d0.w`, writes take a word ID in `d1.w`.
After changing visible terrain, set `Screen_redraw_flag` to rebuild both planes.
CD drawing tracks rounded source positions per physical 16-pixel row, producing
only newly exposed rows/columns in Word RAM. A stationary scene emits no terrain
records. VBlank consumes the completed records; it does not construct terrain.

All acts and timezones use these word-based layouts. The level loader, CD
drawing path, validators and SonLVL definitions share this format.

## Terrain and tile animation

All ordinary levels share one 256-entry height/width/angle bank in
`collision/`. LZ and Scrap Madness use that bank too; there is no runtime S1
bank or zone-dependent bank selector. The two byte indices per block retain
the S3K collision-index format. SonLVL inherits the shared bank and uses each
act's corresponding collision-index file, matching runtime.

Profiles were consolidated under X/Y flips, retaining every shape referenced
by the committed block definitions, including unplaced editor blocks. A changed
profile orientation is cancelled in block art and chunk flags: displayed tiles
and both collision silhouettes are preserved. Both paths of a block must share
one compensating orientation across every act/timezone. The MMZ import filled
the sixteen vacant slots at `$CC-$D0`, `$D8-$DC` and `$F5-$FA`. Unreferenced
shapes from the original full-game banks are kept as source references.

Retained S2 profiles keep their data and angles. The four CPZ blocks
`$192/$196/$19D/$1A1` normalize their effective even angles by 6/6/2/2 units;
reused LZ/SMZ curves differ by at most 4 units (one unit is 1/256 turn).
Odd angles retain their generic-angle marker semantics. `$FB-$FE` retain their
full-solid geometry and distinct directional angles; `$FF` retains its generic
full solid. Matching silhouettes alone is not permission to discard these roles.

Source `.unc` blocks/chunks and uncompressed collision `.bin` files are editable
inputs. Recompress changed block/chunk sources with Kosinski+ alongside their
source edits. The Scrap Madness importer translates S1 source profiles into the
existing shared bank, updates all four acts/timezones, and writes matching raw
geometry sources. It rejects missing shapes rather than silently allocating a
new bank. Add a deliberate shared-bank definition before importing new terrain.

Collision references include S1, S2, CD and standalone S3; S3&K provides an
additional engine/table comparison. Identical silhouettes can carry different
angles even within one game, so compare the intended curve, both height/width
maps and angle-marker semantics before merging profiles. CD's floor probe also
has direction-dependent negative-height handling, while S3&K combines optional
foreground/background probes and gravity-aware response. Importing their
profiles does not install those engine behaviors.
CD's SSZ cylinders toggle global `stage_layer`; its block lookup substitutes
whole 256-pixel chunks for the alternate path. That mechanism is separate from
this engine's two collision indices per block.

Importing all desired tunnel/curve families remains future work. The complete
four-game table union contains 562 distinct height/width geometries
under X/Y flips, before preserving angle variants and shared-path orientation
constraints. It cannot fit the current byte-index format unchanged. Selective
imports can use the available slots; a complete union requires wider indices
and coordinated runtime/SonLVL support. No collision-index format change is
implemented by this consolidation.

`LoadZone` loads complete ordinary 16x16 block definitions. Animation blocks
already reference their final VRAM slots; there is no initialization patch
table. Raw animation pixels remain uncompressed in ROM. `Dynamic_Normal`
interprets frame/duration scripts and queues DMA; the dispatcher also supports
handwritten zone routines. No animation decompression runs in VBlank.

| Assets | Animated block IDs | Animated tile slots | Current block count |
| --- | --- | --- | ---: |
| GHZ / Twilight Hill | `$1AB-$1AE` sunflower, `$1AF-$1B4` purple flower and stalk, `$1A9-$1AA` and `$1B5-$1B6` waterfall | `$381-$390`, `$391-$39C`, `$39D-$3A0`, `$3A1-$3A4` | 439 |
| CPZ / Ancient Workbench | `$1B7` | `$319-$31A` | 727 |
| HPZ / Crystal Valley | `$2BC-$2D9` | `$2E8-$2FF` | 730 |

Source `.unc` and Kosinski Plus block files contain these definitions. SonLVL's
`animtiles` entries provide first-frame art at the same slots. Both collision
paths and upper chunk flags must be preserved when rebasing block references.

GHZ uses the two-pose sunflower (16 active updates per pose) and the purple
flower (0/1/2/1, lasting 128/8/128/8 updates). The four static stalk tiles
refresh every 256 updates. The flower sources derive from sonicretro/s1disasm
`89c0e0e06b51fd9ebac44d988e4a89bd643fd031`. In both sunflower poses,
the P1 center uses `$C/$B/$4/$A` from dark to light. Petals use `$D/$E/$F`
from light to dark with white highlights at `$6`. The purple flower retains
P3 and the stalk uses P2.

The waterfall crest spans 32×8 pixels. `GHZ Waterfall Top.unc` contains two
four-tile frames in left-to-right order. `AnimCue_GHZ` uploads one frame
every six active updates, matching the P2 water cycle (`$8-$B`). Foam uses
P2 white (`$2`). The bottom eight pixels of the two crest blocks reuse
`$270-$273` from the waterfall body. Both the low-priority pair in Acts 1/2
and the high-priority pair in Acts 3/4 share the four animated tiles.

The four cues fill the 36 tiles released by the retired Ballhog ground
explosion. No GHZ act places Ballhog. Pause freezes the counters and uploads.
SonLVL overlays the first frame of each cue in all four acts. Edit the heads
and crest in `art/uncompressed/`, the stalk in `art/nemesis/GHZ Flower Stalk.nem`,
and the blocks in `mappings/16x16/GHZ.unc`. Run
`python build_tools/build_ghz_flower_art.py` to check frame sizes and regenerate
the raw stalk and packed blocks. Ending flowers use separate reservations.

All terrain sets start with transparent tile `$000`, the 16 shared water-surface
slots `$001-$010`, then editable terrain at `$011` onward. No reservation cuts
through the middle of the sheet. Static relocation preserves block pixels,
palette and flips; ledges and platforms keep sharing terrain art. GHZ reclaims
ten unused interior slots into terrain, leaving ten more tiles of contiguous
capacity before its object bank at `$32B`. SMZ's former atlas-hosted terrain tile
is included in each act's compact terrain sheet; its sprite atlas still starts
at `$2B9`.

Dry acts may reuse the surface slots until water is enabled. GHZ intentionally
loads its smashable wall into `$001-$00C` through the Extra PLCs, using
`ArtTile_GHZ_SLZ_Smashable_Wall = $001`. Relocate that allocation when enabling
water in an affected act. The VRAM check permits this deliberate borrowing;
the boss regression executes the actual water-selection code for all four
GHZ acts to guard the contract.

## Emerald Hill flower palette

EHZ's final palette row groups the flower greens at hardware indices `$7-$9`
(`$080,$0A0,$0E8`), followed by six pink shades at `$A-$F`
(`$20A,$42C,$A2A,$64E,$C4C,$E6E`), ordered by increasing luminance.
The owner's annotated viewer labels opaque colors `0-E`; those labels are one
less than the hardware indices because transparent index zero is omitted.

| Annotated P3 columns | Role |
| --- | --- |
| `0-2` | Act 1 scenery; Act 2 cycling blues at hardware `1/3`, fixed `$E64` at `2` |
| `3-4` | Act 1 scenery; Act 2 fixed `$EC8/$E86` |
| `5` | Act 1 white; Act 2 cycling `$EEE` entry |
| `6-8` | Dark-to-bright flower greens |
| `9-E` | Dark-to-bright flower pinks |

Both static terrain banks, block tile references and all flower/pulse frames
use this arrangement. Act 1 retains every original color. Act 2's
`$06A/$024` cliff browns still color the vertical streaks on the PP background
rock spires (source panel Y `$E0-$157`), now on P2 hardware slots `5/3` alongside
the baked waterfall frames. Their former P3 slots supply fixed water blues.

The editable `art/uncompressed/EHZ flowers - 1.bin` through `4.bin` and
`EHZ Pulse Ball.bin` feed `AnimCue_EHZ`. HTZ retains the original shared-named
files and its separate `AnimCue_HTZ`; EHZ's regrouping does not recolor HTZ.
SonLVL's four EHZ act sections select the remapped animation sources too.
The animation destinations and timings remain unchanged. Edit the raw terrain
and animation sources together when changing palette indices. The EHZ2 PP
importer reads the grouped EHZ sources and retains both PP cliff browns.
EHZ palette cycling is enabled: Acts 1/3/4 address the actual four P1 cyan
slots `2-5`, ordered `$A86,$E86,$EA8,$ECA`, immediately before white at `6`.
P1's former fixed entries at `4/5` move to `A/B`; Act 2's fixed cloud shades
`$E86/$EC8` live at `A/B`, with the near-white PP highlight sharing fixed white.
Terrain, object art and PP generation use
the grouped indices. The foreground cycle runs in every act. Act 2 also runs
its separate three-phase PP water script on the existing second palette timer,
so neither cycle stops the other: foreground cyans advance every eight active
updates and PP water advances every nine.

Acts 1/3/4 retain the corrected four-frame reflection animation in the original
terrain slots `$1A7-$1A9` and `$1DE-$1EB`. The 12 background block definitions
select these slots; the redundant `$340-$350` copy and its preceding 18 blank
tiles are removed. The resident sheet ends at `$32D` again, reclaiming 35 tiles
(1,120 bytes) without renumbering any other terrain or object art.

The palette-cycle routine queues both inverse-index spans in the same update
as the four cyan writes. Palette DMA and tile DMA reach the same VBlank, so
reflection shading stays fixed while line-scroll deformation continues. The
544-byte payload is unchanged, split into 96- and 448-byte transfers every eight
active updates. It reserves queue room for both and one possible ROM-bank split;
insufficient room defers their palette phase together. Foreground waterfalls
keep using the cycling ramp normally. No palette entries or RAM counters are added.

Edit the first pose directly in `art/kosinski/level/8x8 - EHZ.unc` at those
original slots. `python build_tools/build_ehz_reflection_art.py` regenerates
the four inverse poses and packed terrain from that sheet; no separate editable
reflection-source copy remains. Foreground blocks and chunk/layout IDs stay fixed.

## Emerald Hill Act 2: Palmtree Panic experiment

Mode 1 EHZ2 has private `8x8 - EHZ2.unc`, `EHZ2.unc` blocks/chunks,
matching Kosinski+ archives, collision indices and `EHZ2 PP.bin` palette.
All four era headers select these assets; Acts 1/3/4 retain the original EHZ bank.
The BG is the upright 512x512 panel at source Y `$600` in Palmtree Panic Act 1
Present. Its mirrored ramp section is excluded. The new background is authored
once as 4x4 ordinary 128-pixel chunks.

Both acts retain the complete shared foreground art, including unplaced
S-tunnel, platform and breakable-wall pieces. The common sheet order after
the twisting path is explicit:

| Tile range, inclusive | Shared art |
| --- | --- |
| `$26E-$272` | Four window tiles and the inner-window closing filler |
| `$273-$2DD` | Complete 107-tile S-tunnel bank |
| `$2DE-$31D` | Platforms, 64 tiles |
| `$31E-$32D` | Breakable wall, 16 tiles |

Obj18's platform mappings and Obj3C's wall refer to these slots in both acts.
The wall is 32x64: two identical 32x32 checker blocks stacked vertically.
Each block uses all 16 tiles, in four 16x16 quarters (top left, top right,
bottom left, bottom right). All three EHZ wall frame IDs share this mapping.
The eight hardware pieces stay in left-column/right-column order for the
original fragment velocities. Debug and SonLVL use the same frame.

Act 2 retains all 228 shared chunk definitions, including unplaced foreground.
Its importer identifies the eight original EHZ background-only chunks across
all eras, then follows block/tile references before reusing their slots. The
54 exclusive blocks and 114 exclusive tiles are available to the PP scenery.
Shared blocks, editable unplaced blocks, platforms, walls and collision data
for foreground blocks keep their IDs. The 14 PP chunks use these holes first;
the act has 243 chunks and 926 terrain tiles, including the animation seeds.

Present Act 2 uses private chunk `$F2` at foreground column 38, rows 6 and 7
(zero based). It is `$8E` with only path A side/bottom solidity (`$2000`)
added in the first column of eight blocks. Knuckles can climb across Y `$400`
on the wall at X `$1300` on either path. Path B and the opposite face at
X `$1480` retain their distinct geometry. The PP importer reserves private
foreground IDs referenced by any era before allocating background chunks.
Check both paths separately before extending a wall, especially near loops
and hidden passages.

Act 1 transfers its own 814-tile sheet. The unused gap from
`ArtTile_EHZ_Common_End` to the first flower retains the preceding scene's
pixels, including PP scenery after an Act-2 visit. The optional diagnostic
VRAM clear removes these remnants before loading the new scene's art.
Act 2's P2 green merges (`$060` into `$064`, `$080` into `$0A0`) remain;
P2 `A/B` supply the fixed `$EEA/$CC6` background-waterfall shades.

Normal EHZ sprite loads follow the terrain: waterfall `$400`, bridge `$418`,
Buzzer `$420`, Snailbot `$43C`, Masher `$456`, seesaw `$46C`. The shared S1
fireball bank occupies `$4B0-$4DB` in all four EHZ and HTZ act lists, below
the common springs at `$4DD`. Its graphics remain unused by level objects.
The former EHZ/HTZ fireball sheets and their Nemesis loads are removed.
The seesaw constructor and Debug select EHZ's bank independently of HTZ's
`$420` allocation. The [boss banks](Importing-objects.md#arena-and-art-lifetime)
move together above the enlarged terrain bank. The private source sheets
remain editable; explicit PP regeneration rebuilds from shared EHZ and the
pinned CD source.

Further cross-act green consolidation remains a proposal. The earlier preview
rendered Act 1's background with Act 2's greens; it did not change Act 1's
palette or art. Continue the EHZ1/EHZ2 palette-space review with aligned free
slots in mind. The S1-pod preview now uses the selected
[boss-owned metal shade](Importing-objects.md#ehz-boss-palette) through a
masked row-two load; the earlier three-gray WIP remains separate.
The flower ramps, cycling cyans, PP waterfalls and fixed reflection poses above
are already implemented; the seven-emerald/results work was a separate detour.

The importer reserves shared HUD, life-text, points and ring colors in level
palette line 1, including shadow `$1` and digit highlights `$7/$8`; absence from
foreground tiles does not make these slots free. PP uses the remaining free
slots and the nearest available per-tile colors. Five near-matching
foreground shades are blended with PP's equivalents: each changes just one MD
channel by one hardware step. Their midpoint lies between representable colors,
so equal choices select the PP endpoint. This also aligns the wood/grass colors
used by bridges and platforms. All pixel indices remain fixed; other foreground
colors and the character palette stay unchanged apart from the two explicit
green merges above. A few imported edge shades
still use the nearest available color per tile. The sky backdrop becomes PP blue.
The importer checks protected palette uses and bounds each deliberate blend.

The background waterfalls use 11 resident animated tiles at `$380-$38A`, below
the flower bank. `EHZ2 Background Waterfall Source.unc` preserves their original
PP pixel indices. `build_ehz2_waterfall_art.py` applies the three original PP
palette phases to these pixels, producing `EHZ2 Background Waterfall.unc` and
`palette/EHZ2 PP Water.bin`. All 2,112 waterfall pixel colors across the three
poses exactly match the source. P2 provides fixed white/cyans, browns and greens;
no raster resampling or image quantization is used. Each pose uploads 352 bytes
every nine active updates through the normal DMA queue and sixth animation
counter. SonLVL overlays the same bank.

Water below panel Y `$180` uses the original three-phase palette cycle on P3
hardware slots `1/3/6`. Its `$E64/$EC8/$E86` blues stay fixed at `2/4/5`. The
408 source `$EEC` water-glint pixels share the animated `$EEA` role; every other
water pixel retains its original PP shade and cycle role. Cloud shading uses
fixed P1 `6/A/B` (`$EEE/$E86/$EC8`); source `$EEC` shares `$EEE`, differing by
one hardware red step. Static background tiles cannot select the foreground
cyan cycle or PP water cycle. The original dark foreground blue at P1 `C`
and the shared gray/HUD slots retain their colors.
Flower greens/pinks and pause behavior remain independent of the PP animation.

EHZ2's own initialization/event entries in `_inc/Level Plane Events.asm`
produce four moving cloud bands, 3/16-speed mountains, half-speed bushes and
perspective water. Mountain X uses a 32-bit multiply before the final divide,
retaining fractional progress until pixel output instead of jumping three pixels
at each 16-pixel camera boundary. Vertical movement follows at 1/8 speed within
the upright panel's viewing range. CD uses `Plane_SourceFixed`; MD writes horizontal scroll
values, while the shared buffered constructor supplies the fixed 512-pixel rows.
No ramp mirroring or extra RAM allocation is used.

```sh
python build_tools/import_ehz2_pp_background.py --source /path/to/scddisasm --output test-results/ehz2-pp/import.json
```

Use sonicretro/scddisasm `f8cf3f0af7bf419d18182ba98554f09307ad3cc6`.
The source checkout stays read-only. Do not regenerate after hand-editing the
private EHZ2 sheets unless intentionally replacing those edits.

## Labyrinth art

Act 3 uses camera limits `$FF00/$0800` on Y. The negative minimum enables
the engine's `$800` vertical wrap. The opening waterfall crosses the bottom
of the 16-row foreground and meets the return slope at the top.

In Act 3, `DynResize_LZ3` starts the [Labyrinth chase](Objects.md#labyrinth-chase)
once camera X reaches `$1CA0` with Y below `$0600`. It retries if a ship
slot or the complete `plcid_LZBoss` request is unavailable. The water event
sets its approach target to `$608` and raises it to `$128` from camera X
`$1E00`. The right limit starts at `$202F`. The original two-pixel escape
step takes it past `boss_lz_end` to `$2031` for both players.

The Act 3 object file includes the nine shaft harpoons and two capsule
records from Sonic 1's `objpos/lz3.bin` in all eras. The placements use MI harpoon ID `$C2`
and capsule ID `$3E` at X `$20D0`. The remaining stage placements,
including the shaft's gargoyles and stationary block, are still unported.
The capsule starts the regular tally and advances to Act 4.

All four acts and eras of Rustic Ruins/LZ use the Tidal Tempest Present
background. The editable bank starts with empty slot `$00`. Slots `$01-$114`
hold 69 foreground groups in Sonic 1 order, skipping the old background
`$32-$39` and keeping unplaced group `$07`. Each group uses the same quadrant
order as [Green Hill](#green-hill-chunk-groups). The groups use Mystic Island's
edited art and collision. A layout can replace just one quadrant. Two Tidal
Tempest groups at `$115-$11C` form the repeating 4×2 background. The previous
unplaced piece at `$FF` now occupies `$11D`.

Many tiles removed from the end of S1's original sheet belonged to the enormous
LZ4/SBZ3 lift. Restoring its original object would also need the missing art;
the current sheet is not a complete stock-S1 bank. The restored LZ1 conveyors
use their separate object-art bank and preserve this terrain/background work.

S1's ancient lift (`ScrapStomp`, object `$6B`, `.bigdoor` mapping) references
104 tile slots at offsets `$00-$67`, reused across 216 drawn tile positions in
14 sprite pieces. Its `$1F0` base places it at VRAM `$3E00-$4AFF`: the final
tile starts at `$4AE0`, and `$4B00` is the exclusive end. That is `$D00` bytes
(3.25 KiB), about 5.1% of all VRAM. These figures come from s1disasm
`15dfa3a6ee4c53aeb482233e493755c84b4f3479`, `_maps/SBZ Stomper and Door.asm`
and `_incObj/6B SBZ Stomper and Sliding Door.asm`; they count referenced slots,
not a claim that every tile's pixels are unique.

## Scrap Madness

Acts 1/2 retain S1 SBZ foreground, industrial backgrounds, collision and hazards.
The importer splits each 256×256 definition into four consecutive slots in
[Green Hill order](#green-hill-chunk-groups), including empty quadrants.
Each act has independent editable `8x8 - SMZ1/SMZ2.unc` tiles and
`SMZ1/SMZ2.unc` block/chunk sheets, with matching Kosinski+ archives. Act 1
contains its outside background and Act 2 its inside background. Both start
with empty slot `$00` and 59 foreground groups at `$01-$EC` (SBZ `$01-$33`
and `$44-$4B`, including unplaced `$23` and `$33`). The all-zero source padding
at `$4C-$52` is omitted. Act 1 adds ten background groups at `$ED-$114`
and Act 2 adds six at `$ED-$104`. Each bank keeps its existing block IDs,
tile art and collision indices. All four era headers and SonLVL select the
corresponding bank.
The source sheets are editable inputs. Recompress an edited `.unc` sheet
alongside the edit. A full S1 import deliberately rebuilds and splits them again.

| Act | Static tiles, including reserved prefix | Blocks | Chunks | Static upload saved versus the shared 697-tile bank |
| --- | ---: | ---: | ---: | ---: |
| 1 | 643 | 498 | 277 | 54 tiles / 1,728 bytes |
| 2 | 573 | 454 | 263 | 124 tiles / 3,968 bytes |

Tile zero and water slots `$001-$010` retain their fixed positions. External
smoke, junction and sprite banks do not move. Both banks fit below the resident `$2B9` atlas; object allocations are unchanged. Splitting duplicates
some shared foreground data in ROM, while reducing each act's decode/upload work
and resident terrain. Starter acts 3/4 use Act 1's tiles/blocks and retain their
separate `SMZ Blank.kosp` chunks and the remapped Act-1 collision tables.
Blocks 0..5 keep their IDs: block 0 is empty,
block 1 supplies the starter floor and block 5 supplies the Mecha arena floor.

Act 1 uses the REV01 cloud gradient and three building layers scrolling at
1/4, 3/8 and 1/2 foreground speed. All layers follow vertical movement at 1/8
speed; act 2 uses a uniform 1/4 horizontal and 1/8 vertical speed. Initial draws
and streamed strips share the original row-to-camera table, and checkpoint
reloads retain the saved background cameras. Act 2 uses the Mecha Sonic
trap/fight at its original signpost position
`$1EE0,$05A4` (subtype `$0002`). Camera X locks at `$1E40`, Y at `$0500`.
The trap sets the shared boss-lock flag, enforcing the on-screen right boundary
and keeping invincibility expiry from restoring act music. Its warning fades
the current song before Boss 3 starts. Both players' arena limits stay in sync;
the vertical boundary advances by at most two pixels per update from either
approach, including odd camera coordinates. Ordinary tracking may move faster
within the remaining bounds. Flight height uses the final arena Y.
`build_smz2_mecha_arena.py` keeps two edited stair pieces at `$105-$106`.
Inside `$1E40..$1F7F`, steel block 5 supplies the floor at `$05C0`. The last
quarter at `$1F00` uses existing slot `$CF` with full solidity on B. The
`$0A` perimeter at X `$1EC0..$20C0`, Y `$04C0..$06C0` selects that path.
Present also uses `$CF` on A at `$1E00` in place of the first stair piece.
The other three eras use both stair pieces. The importer reapplies the floor.
The last room's pipe backdrop contains high-priority tiles, so its actors,
tails and sign are drawn above that backdrop. After Mecha falls, the arena
stays locked for the time and ring tally. Once the results have slid away
and the exit objects are ready, controls, clock and act music resume. Both
players can move right to the SBZ2 switch room. The camera can scroll to
X `$2050` and its left limit advances with it from `$1EB0`.
[Eggman's trap](Objects.md#scrap-madness-act-2-exit) opens the floor
at `$2000..$20FF`. The lead's fall advances directly through the SMZ2 entry
in `LevelOrder`, currently Emerald Hill Act 1.

Imported families `$A0-$AF` cover the junction, disc,
belts, trapdoors, saws, stompers, vanishing platforms, flames, electricity,
conveyor groups, girders, transport pipes, barriers, floors, bombs and button.
Their IDs/subtypes/editor definitions are maintained in
[SonLVL](../SonLVL%20INI%20Files/README.md).

The shared [rider physics](Players-and-effects.md#upward-rider-clearance)
lets the existing terrain roofs crush riders over the moving girders and
stompers. Act 1 drops twelve invisible girder caps and six stomper caps.
Act 2 drops the cap at `$11E0,$01B0` above the stomper at `$11E0,$01E0`.
Act 1 also drops the twelve right-wall barriers beside those girders: the
shared carry response now stops standing or ducking riders at the terrain
wall. The importer omits these exact placements along with the ceiling caps.
Act 1 gives the ledge tops in SBZ groups `$03` and `$05` full solidity on
both paths at all twelve girders. This lets a rider walk off to the left
while the opening still allows a crush under the roof. Five surrounding
steel quarters also need solid tops beside the `$06A0` shaft at Y `$05F0`,
`$0670` and `$06F0`. Their B path is selected locally by the `$0A` perimeter
at X `$0560..$0760`, Y `$05B0..$0730`. They keep their usual sides and
undersides elsewhere. All four eras share the same corrections.

All twelve act-2 swinging spikeballs use `$76/$77`: family `$7x` hurts on every
side with no standing surface. Family `$5x` retains solid-top/harmful-underside
behavior for future levels. The wheel (`$B0`) has no SMZ placements, PLC or Debug
entry; its eight payload presets remain in LV0A. PP enemies `$B1-$B5`, missile
`$B6` and MM propeller `$B7` remain separate imports, also demonstrated in LV0A.

The live button uses only gray/blue up/down frames; its unused red tiles/mappings
are omitted by both importer and packer. The separate user-authored draft
`objects/W.I.P Objects/32 Button.asm`, standalone `art/nemesis/Button.nem`,
`Nem_Button` and `ArtTile_Button` placeholder are preserved. That draft is not
assembled into the running game.

SMZ flames use the shared [fire-art palette](Sprites-and-VRAM.md#fire-art),
including pale/white cores and the full warm ramp. Both pipe styles retain
their original hardware, mapping geometry, timing and harmful frames. The SMZ
importer preserves the editable flame sheet during a full stage re-import.

The stomper caps and lower moving-block panels follow the remapped stage
palette line 2. The stomper bodies, upper moving-block caps and vanishing
blocks use the original line 3 indices.

The static sprite atlas is reserved for level-exclusive machinery and shares
whole identical/overlapping rectangles. It occupies 282 tiles at `$2B9-$3D2`.
Reusable objects use independent banks at `$3D3-$47C`: Caterkiller, Ballhog,
button, collapsing floor, spinning platform, swinging spikeball and ordinary
industrial moving block. The red sliding floor stays in the atlas. Ten tiles
are free before Bomb's independent 41-tile module at `$487-$4AF`.
The junction's rotating edge streams 4-12 tiles into `$4B0-$4BB`; center/outer
ring stay resident. Its placements have disjoint load windows. Failed queue
reservation hides the rotating sprite and retries without displaying partial art.

`$4BC-$4C4` is the wheel bank used in LV0A. SMZ1's 643 terrain tiles end
at `$282`; its two 12-tile smoke strips follow at `$283-$28E` and `$28F-$29A`,
below the sprite atlas at `$2B9`. Both vents loop for the entire act,
independently of player position, signpost loading and giant-ring animation.
Their editable 16x16 block references and packed copies use the same bases.
The importer keeps S1's external smoke IDs during terrain compaction and
relocates them only when writing the final act blocks, so a new import cannot
mistake the dynamic destination for a retained source terrain tile.

Act 2 adds 22 Kemusi tiles at `$4C5-$4DA` and does not run smoke animation.
That allocation is independent of Act 1's relocated vents. Its enemies and
junction must retire before the finish ring replaces their banks. The
[finish block](Sprites-and-VRAM.md#shared-level-allocations) also replaces the
diagonal spring/support art, ending exactly before vertical springs; monitors
remain resident for future buried-monitor and seamless-act behavior.

## Sources and regeneration

| Source | Pinned revision | Use |
| --- | --- | --- |
| sonicretro/s1disasm | `2c51d46a0b0682133834db2093292d41da872ecf` (REV01) | SBZ geometry/art/objects and S1 arrangements |
| sonicretro/skdisasm | `73de97c6b55055bcb8089c1d55d006b02136f163` | S3/S3&K collision and player response, effects, springs, loading and menus |
| sonicretro/scddisasm | `f8cf3f0af7bf419d18182ba98554f09307ad3cc6` | Wheel and PP enemies |
| Ushupiuck/scddisasm | `791253ba1922d7c4142a40975860d1b3bb37b9f7` (test-1) | MM propeller, shared collision tables and SSZ path-swap reference |
| sonicretro/s2disasm | `15e9fd52a65318bec3d5e746ce48dba6db6910db` | EHZ boss and Tails HUD-name source |
| sonicretro/s1disasm | `15dfa3a6ee4c53aeb482233e493755c84b4f3479` | Collision-table and contact-routine reference |
| sonicretro/s2disasm | `4ef457c18fc4902396c43ab06fabc119ac6ecb64` | Collision-table and contact-routine reference |
| AlexField442/scddisasm | `eaf7424a61204fc5bd8592e7b23e7f2f3c43b936` | Collision tables, chunk lookup and floor/wall probes |

Use read-only source checkouts and a normal built ROM/listing. The full SMZ
import writes source-derived geometry and placements, overwriting editor changes;
run it only when deliberately regenerating those assets. The atlas packer follows
the importer. PP's converter validates rectangles and adapts opaque colors.

```sh
python build_tools/import_scrap_madness.py --source /path/to/s1disasm --rom s2built.bin --listing md-main.lst
python build_tools/pack_scrap_sprites.py --source /path/to/s1disasm --rom s2built.bin --listing md-main.lst
python build_tools/import_palmtree_enemies.py --source /path/to/scddisasm/src --rom s2built.bin --listing md-main.lst
python build_tools/import_propeller.py --source /path/to/scddisasm --rom s2built.bin --listing md-main.lst
python build_tools/build_card_art.py
python build_tools/build_signpost_art.py
```

Card/signpost generators own their art, mappings and DPLCs; do not edit generated
copies independently. Checks and their scope are in [Testing](Testing.md).

## Planned layout format

This is agreed future work, not the current format. SonLVL should allow mixed
128x128 and 256x256 editing on a 128-pixel grid. A 256-pixel definition stamps
four constituent cells, including at an odd starting cell on either axis;
individual 128-pixel placements can replace any quadrant. Saving bakes a uniform
128-pixel runtime layout while retaining reusable editor-side 256-pixel definitions.

Mode 1 already uses word chunk IDs, custom SonLVL layout support and two
collision paths. Mixed-size editor stamping is the remaining future feature;
the runtime still draws uniform 128-pixel chunks. The theoretical word-ID range
is not a promise that all 65,536 chunks fit RAM.

Mode 1 has already expanded physical chunk storage to 128 KiB, first after
the BIOS area. That fits 1,024 distinct 128-pixel chunks, equivalent to 256 complete
256-pixel definitions without reuse; 16-bit IDs do not mean all 65,536 chunks fit.
The plane engine addresses all 128 KiB on CD. Scene overlays retain their
separate 32-KiB view. See [Mega-CD](Mega-CD.md).

## Shared sprite colors in terrain

Terrain borrowing the first two rows follows the [sprite slot contract](Sprites-and-VRAM.md#palette-adaptation).
CPZ adds two tile encodings for mixed palette uses; MTZ recycles unused slots.
Block IDs, chunks and collision tables remain stable. EHZ2 reserves gray slot 9
and uses custom slots 4/5 for PP colors. EHZ's duplicate E86 shade uses slot A,
freeing slot 4 for EHZ2 without changing foreground colors.

CPZ's custom row had replaced its original red/brown terrain colors with blue.
Its custom colors now follow s2disasm `4ef457c18fc4902396c43ab06fabc119ac6ecb64`,
retaining this project's gray ramp and aligned D–F yellow ramp. The displaced
skin shade uses slot 3 and duplicate black pixels use slot 1. The column
gradient uses slots 9, 5, 8, 7 on P1. In order these are `$866`, `$A88`,
`$CAA`, `$ECC`. The pump shares the intermediate gray in slot 5.

CPZ tile `$020` uses solid index 5 for both the gray vents and loops (`$35`)
and pink background trim (`$25`). Index E would put the metal on the blue
cycle at `$3E`. The separate P1 encodings `$32B/$32C` use F/E for the two
darker yellows. Keep P1's dark yellow at F when adapting old terrain from
before the sprite palette conversion (see `63b343c1`, then tile `$010`).

CPZ terrain ends at `$380`. Keep the shared tilting platform and the
act-specific [object banks](Sprites-and-VRAM.md#chemical-plant-art) above it.
Labyrinth retains its separate flap door at `$328-$347`.

`build_underwater_palettes.py` rebuilds character rows from the live default:
25% violet RGB (2,0,7) for HPZ and pink (6,0,6) for LZ4, in 0–7 channel units.
The second sprite row uses the same tint of its current act palette; the lower
two rows keep their authored colors except for the LZ4 background slots below.
GHZ4 retains its separate
four-row teal generator. Regenerate these after editing character colors.

Rustic Ruins Acts 1–3 use a dedicated full `LZ Underwater.bin`; Act 4 retains
its SBZ3 selection. The generator transfers S1 LZ's per-color normal-to-water
changes to the current foreground and sprite rows, then enforces shared
gray/yellow roles. Tidal Tempest Present's background uses the separately
editable 16-color `palette/LZ Background Underwater.bin` at its existing final
row. Its blue/purple ramps retain distinct red/purple masonry shadows; do not
apply S1's unrelated final-row color deltas to this imported scenery.
Act 4 copies only slots `$B-$E` of that row. Its foreground shares the
highlight at `$F` and retains the SBZ3 value there.
Source binaries live in `palette/sources/`:
S1 Sonic blob 5135434b6ab82242a1b4daa19bbc00571f9a97dc,
LZ normal 0c09d23e36ae5dda5f8d11b4cbce5259e7e62edb, underwater
b4b9c1db02663e7ce82f7d9bc7f9d1ad3b212a0e (sonicretro/s1disasm AS).
SonLVL exposes each act's corresponding water palette.
