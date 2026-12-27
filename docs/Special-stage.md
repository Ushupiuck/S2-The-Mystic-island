# Bonus and special stages

The Sonic 2 half-pipe stage, its private RAM/VRAM definitions, VBlank path and
exclusive assets have been removed. The rotating Sonic 1 stage remains the
rotating bonus stage. Blue Spheres is the separate giant-ring special-stage mode.

This mode retains its own item/update records and byte-count, five-byte-piece
S1 mappings. Ordinary [SST objects](Objects.md) use a different ABI. Its rings,
background, overlays and free VRAM must not be treated as ordinary-level allocations.

## Blue Spheres

The perspective stage is separate from the rotating S1 bonus stage. The
first import preserves the seven Sonic 3 and seven Sonic & Knuckles layouts,
the 128 original procedural quadrants, per-stage palettes, perspective maps,
scalar table, player art and mappings, sphere/ring art and emerald art. Source:
[sonicretro/skdisasm, 5ce792968973](https://github.com/sonicretro/skdisasm/tree/5ce792968973cdf6a5b4858a01d28af9d9f151b7).
The original stage palette is private to this game mode; it need not use the
normal level palette remapping. The two emerald art banks are editable raw
sheets plus verified padding-free Kosinski+M streams; no legacy KosinskiM
runtime decoder is required.

Each fixed layout is 1024 cells followed by four words (angle, X, Y, target
ring count). The quadrant bank has 128 ring counts, 128 difficulty bytes,
then 128 256-byte grids. The original numbered-level generator selects four
quadrant IDs using residues modulo 128, 127, 126 and 125, then mirrors the
quadrants into a 32x32 board. It takes a zero-based 27-bit level number;
a random number in that range can select a procedural stage. No random
placement of individual spheres is needed. Original stage-number sequence:
[reference generator](https://github.com/Sazpaimon/bluesphere-generator/blob/master/bsgen.js).

### Starting a run in Blue Spheres

Level Select's Blue Spheres row starts a new campaign. Left and right select
C1–C7, S1–S7 or RANDOM. A, B or Start launches the chosen board with the
selected party. This shares the ordinary new-game reset and runs it once,
before the board. Both a clear and a miss pay the campaign tally and enter
Twilight Hill Act 1 with the score, lives, Continues and earned emerald intact.

C1–C7 and S1–S7 award the corresponding Chaos Emerald color on a clear.
The S layouts provide the second set of boards. Super Emerald progression
remains reserved for Hidden Palace. RANDOM starts with green. The opening
board choice expires as soon as the stage loads.

Later giant rings use the next act selected at the end of the current act.
They award the first missing Chaos Emerald in Blue Spheres order. Easy and
Normal use its official layout, or any of the fourteen fixed layouts once
all seven emeralds are owned. Hard picks a 27-bit procedural ID. A successful
procedural clear, including a RANDOM opener, retires that ID for this run.
A miss leaves it eligible. Checkpoint stars still enter the rotating bonus
stage. The separate Options password game keeps its own progression.

The private board/DFS/BFS state and nine floor tilemaps overlay the CD chunk
table while terrain is stopped. The decoded perspective records are ROM data:
15 frames, 240 six-byte records per frame. The renderer retains S3&K's
six-byte sprite mapping ABI and 80-entry SAT limit. V-int rotates the stage
palette, polls controllers, uploads CRAM/SAT, drains DMA and writes the
changed floor map and HUD numbers. The mode uses full-screen scrolling,
so the horizontal-scroll upload is four bytes (not the level's $380-byte
table); the original digit/shadow graphics occupy the rest of that VRAM.
The Sonic and Tails art banks follow the SAT, with the normal DPLC queue.
In Blue Spheres, modes 0 and 4 enable the delayed companion jump. Modes 3
and 4 still use Sonic's primary actor art in this separate scene.
The emerald art replaces the ring bank after the clear animation.

The original S3&K contact-response queue, sparkle frames, primary jump
timing, player projection/scalar math, companion input history, tail
animation, clear acceleration and emerald approach are now ported rather
than approximated. The actor records use the original local scratch offsets
and hand the projected coordinates and mapping frame to the local SAT/DPLC
bridge. The scene's background scrolling and HUD number arithmetic already
match the original. Engine-boundary differences include CD decompression,
word sound IDs, shared scroll upload, normal level return and emerald
ownership. The original two-part GET BLUE SPHERES / PERFECT message object
retains its independent state pointers, 180-frame waits, 16-pixel movement
and all four original mappings (including the arrows). Fixed private slots
replace the upstream allocator; the scene's SAT pass replaces Draw_Sprite.
Blue Spheres uses the original S3&K Special Stage song plus original
Blue Sphere, All Spheres Collected and Perfect effects; the previous S2
song and tally blip remain available for their own callers. Clearing a board
in the standalone password game opens its congratulations screen with the logo
background, heading, level number, Sonic's victory pose and seven orbiting
emeralds. It uses the shared Mystic Island results emerald maps, art and
palette lines 2 and 3. The standalone 12-digit password codec is ported
independently of the scene, including normal and progress flags, checksum and
digit conversion. Options opens the password menu. Progress codes advance
by one level on a clear or ten on a Perfect, wrapping at 27 bits.

`build_tools/check_blue_spheres.py` exercises assembled board generation,
original contact timing, projection, companion jumps, emerald clear timing,
intro/PERFECT message timing and arrow mappings, and DMA register output. It is a native 68000 fixture, not a VDP or Mega-CD
bus-timing test.

### Campaign results and debug exit

After a campaign clear or miss, the dedicated tally pays 100 points per ring
and 50,000 points for collecting every ring. It shows owned Chaos Emeralds in
the S3&K layout using Mystic Island's existing results art and palette.
The Continue celebration at 50 rings shows the Continue already earned
during the stage. The seventh Chaos Emerald has its own announcement before
the next act loads. The tally shares the card and menu fonts, and reloads the
resident HUD and sparkle graphics for the next act when VRAM Clear is off.

The silver campaign tally uses a compressed subset of the menu font.
`build_hud_art.py` generates `Blue Spheres Tally.kosp` with gray digits,
gold captions and blank unused ASCII slots. It shares the menu loader and
retains the plane's character offsets. The tally starts at X=64. Both BONUS words start at X=128
and the seven-digit field ends at X=255. SCORE, RING BONUS and PERFECT BONUS
start at Y=128, 144 and 160. CONTINUE starts at Y=184 so the 16x24 portrait
has at least eight clear lines below the final zero. Both poses center on
that digit at X=252. Knuckles uses a two-pixel downward offset to center the
visible part of his shorter poses on the text. These positions belong to
`_inc/Blue Spheres Tally.asm` and leave the rotating stage's results unchanged.

With debug unlocked, A+Start or A while paused requests the title and skips
scoring and emerald awards. All Blue Spheres exits keep the board and actors
moving for 60 frames. The fixed shadow sprites drop out during the exit
because they would still darken a white screen. The seven simultaneous RGB
steps run on frames 4, 13, 22, 31, 40, 49 and 58. V-int displays the final
white palette on frame 59. This matches the last S3&K palette update while
retaining Mystic Island's shared `Pal_ToWhite` routine.

[Testing](Testing.md#blue-spheres) lists the live emulator
fixtures for both paths. See the S3&K disassembly for the
[exit](https://github.com/sonicretro/skdisasm/blob/5ce792968973cdf6a5b4858a01d28af9d9f151b7/sonic3k.asm#L10774-L10842)
and [tally](https://github.com/sonicretro/skdisasm/blob/5ce792968973cdf6a5b4858a01d28af9d9f151b7/sonic3k.asm#L63355-L63470)
timing.

## Background pipeline

The background uses 163 ordinary `v_16x16` blocks (four tile words each) and
20 chunks in the first `$A00` bytes of `Chunk_Table`. Each chunk is an 8x8 array
of block-index words. Five 4x2 chunk layouts describe opaque foreground,
bird/fish checkers, clouds and bubbles. No runtime block-definition patch runs.

`S1SS_AnimateTiles` enters `Dynamic_Normal` with ordinary `zoneanimdecl` scripts
and a private counter. Birds/fish share one 64-tile bank; the original palette
clock determines frame timing and long holds. Foreground maps change only when
entering/leaving checker arrangements. New background maps and the next family's
first art frame are prepared under the opaque transition.

Entry drains the queued background modules and their final DMA while the
display is blank, before the white fade. `QuickPLC` only queues those modules;
enabling display immediately can expose incomplete black-filled clouds before
the opaque transition tiles arrive.

The main loop constructs four block rows per iteration; completed maps transfer
in VBlank. Background-map and animated-art uploads never share a frame. Pause
retains the displayed frame; exit fades use the frozen results VBlank.
In Mode 1, `v_ssbg_sines` holds the ten offset/phase word pairs used by
the sine scroll. It occupies 40 bytes of MD RAM, independently of the CD decoder
tables; the former 512-byte Nemesis scratch allocation is no longer needed.

## Grid rendering

`BS_ShowLayout` rotates the first cell of the 16x16 window using the
camera remainders. Each column adds `(cos, sin) * 24` and each row adds
`(-sin, cos) * 24`. The accumulators keep signed 16.16 precision until
each X/Y word pair is written, preserving the original rounding.

The grid appends visible pieces in row order after the ordinary sprites.
At the hardware sprite limit it terminates the last link immediately,
including when the limit falls inside a multi-piece mapping. The wall
and item animation updates run before the grid draw.

## VRAM

Ranges are **end exclusive**, during stage play before results PLCs load.

| Bytes | Use |
| --- | --- |
| `$0000-$0A20` | Clouds, 81 tiles |
| `$0A20-$0B40` | Opaque transition, nine tiles |
| `$0B40-$1340` | Shared bird/fish animation, 64 tiles |
| `$1340-$2A40` | Fixed stage art, including the complete emerald sheet |
| `$2A40-$2AC0` | Shared ring art in the stage's ring bank |
| `$2AC0-$2B40` | Shared ring sparkles in the stage's sparkle bank |
| `$2B40-$C000` | Free in this mode |
| `$C000-$D000` | Live foreground map, 64x32 tiles |
| `$D000-$D400` | Sonic or Knuckles, one rolling frame in the first `$200` bytes |
| `$D400-$D600` | Solo Tails rolling body, 16 tiles |
| `$D600-$D6C0` | Solo Tails directional tails, six tiles |
| `$D6C0-$E000` | Free in this mode |
| `$E000-$F000` | Live background map, 64x32 tiles |
| `$F000-$F380` | Horizontal scroll table |
| `$F380-$F780` | Carried shield, 32 tiles |
| `$F780-$F800` | Free in this mode |
| `$F800-$FA80` | Hardware sprite table |
| `$FA80-$10000` | Free in this mode; lives/dust inactive |

Stage PLCs, rotating-wall uploads and palette animation use `ArtTile_SS_*`.
Unused patterns retain the preceding scene's data unless the
[scene-entry diagnostic clear](Sprites-and-VRAM.md#scene-entry-pattern-retention)
is enabled. The live maps and sprite/scroll state still initialize normally.
Emerald art is separate from the live maps. Results use the shared HUD's
RINGS lettering; no results-only ring copy or ring-frame animation is loaded.

## Player collision and interaction

The rolling player uses a half-open 20x20 logical AABB (10px radius on each
axis), independent of board rotation. A one-cell (24px) passage has 4px of
clearance. The existing column quotient table is extended to 128 cells and
shared by both axes: two byte lookups determine each axis's inclusive cell
range, including fractional coordinates. At most four cells are read per
probe; solid walls remain grid data, not SST objects. Out-of-layout RAM is
never read.

Collision and interaction are separate. Inertia and gravity probes accumulate
only interactive cell pointers in a 32-entry deduplicated list in the unused
stage RAM overlay. Plain walls cannot overwrite a switch, bumper or crystal.
After movement probes, each unique cell is dispatched through the original
callbacks. Shared control cooldowns tick once per frame. The first physical
bumper in probe order supplies the rebound, and GOAL starts the ordinary exit.
R, UP and DOWN latch the cell address after activation. The latch survives
R's flash and UP/DOWN swapping and clears when the player leaves the cell's
contact range with one pixel of clearance. Another touch can activate the
switch when its cooldown has elapsed. Glass and bumper hits reserve their
animation cells immediately. The Insta-Shield skips cells already recorded
by the body so a callback runs at most once per update.

Collectibles and ghosts use the player's center cell. Passing a ghost,
touching its tag and reaching a blank cell makes all ghost cells solid for
the attempt. Collision consults the stage flag and rendering shares one
updated mapping record across the original ghost cells. That record follows
the solid ghost's animation. Stage entry resets this state after layout
decompression.

## Emerald items

The original six stages are followed by an independently editable Stage 7
placeholder: a copy of Stage 6 and its start position, with the gray emerald
replaced by cyan. Edit `Bonus & Special Stages/7.unc` and recompress it into
`7.kosp` with the existing `convert_s1_ss_background.kosinski_plus` encoder;
`startpos/bs7.bin` owns its start position. The former ZONE 1 item,
decimal 52 (`$34`), is now cyan; all six old ZONE IDs `$34-$39` were absent from
the existing layouts. Its collected ID is `6`; original `$3B-$40` items retain
IDs `0-5`. Cyan is passable and uses the ordinary pickup/sparkle/goal path.
Stage Debug offers ring, blue, yellow, purple, green, red, gray and cyan, with
the existing forward/backward selection and grid placement. Legacy external
editors may still show ZONE 1 at item 52; the stored layout byte selects cyan.

The existing `art/Bonus & Special Stage/Bonus Stage Emeralds.nem` is the
editable stage sheet: 24 tiles loaded by the single `Nem_SSEmerald` PLC entry.
Its original 16 tiles retain red, gray, the shared yellow/purple/green pose and
the shared flash pose. Dark blue and cyan occupy local tiles `$10-$13` and
`$14-$17`. Their two-frame tables extend the existing `SS Chaos Emeralds.asm`
mapping family and use that same flash pose and blink clock. No separate
blue/cyan asset, VRAM allocation or PLC entry exists. Rings and their sparkles
follow the enlarged sheet; the complete stage-art range still ends at `$2B40`.

Blue uses its darker existing P0 shades. Cyan uses P1 slots `7/8/9/F`, now
`$EEA/$EC4/$A60/$822`, plus white. F was an unused duplicate black; only the
cyan pose uses it. R blocks, walls, glass, ring/sparkle art and emerald stars
have no F pixels on this row, and background cycles write only P2/P3. Cyan's
darkest shade is therefore blue rather than black, matching its results ramp. The results-art producer leaves this
stage sheet and its palette alone; edit their existing files directly.

The collected-ID list holds seven entries. Its former alignment byte is now
`v_ss_emerald_collected`, cleared at stage entry and set only by a new pickup;
duplicates cannot increase the count. Failed attempts say SPECIAL STAGE even
when earlier emeralds are held. A successful attempt names the leader before
GOT A CHAOS EMERALD or GOT THEM ALL. The CONTINUE portrait follows that same
leader on both this screen and the Blue Spheres campaign tally. Modes 0/1
show Sonic, 2/5 show Tails and 3/4 show Knuckles. Giant rings stop appearing
at seven.

Selection uses all seven layout pointers, skips owned emeralds and advances on
failure too. Results reserve seven objects. Their positions depend on color,
not collection order: red/blue/yellow/green above purple/gray/cyan. Each uses
its real frame throughout; following S3&K, the hidden blink phase skips the
draw queue instead of mapping an empty frame. No blank results frame is needed.

Item IDs `$4B-$4E` (decimal 75-78) are temporary glass hit-flash poses, not
ordinary breakable crystals. A queued `SS_AniGlassBlock` update cycles them,
then restores the next `$2D-$30` crystal state or removes the final one. Direct
layout placements have no queued update and stay solid and indestructible.

## Checkpoint round trip

A fresh checkpoint touched with at least 20 rings opens the first star entrance,
using [S3&K's star motion/touch timing](Objects.md#shared-checkpoint-and-time-poles).
It enters this existing rotating stage without completing or advancing the act.
Giant-ring entry retains its existing end-of-act route. Only the first star set
is implemented; the two other sets and additional bonus rooms are future work.

`_inc/Starpost Bonus Stage.asm` owns the MD entry/return contract.
`Starpost_BonusActive` identifies this route until playable level execution
resumes. Entry first drains CD terrain/ring jobs, then stores the current act,
era, rings, ring-life flags, timer, miniature flags, both players' shield/status
and remaining invincibility/shoes timers, and switch channels/counts outside the
scene-cleared RAM. The existing checkpoint record remains untouched, so a later
death still restores that checkpoint's original time and clears rings normally.
Score, lives, continues, emerald ownership and generator/future progress already
live outside the cleared scene state and retain any rewards earned in the stage.

The CD object's three era-specific consumption banks stay resident. Return uses
`Respawn_table_keep = MCD_ObjectKeep_Suspended`. Entry first scans live placement
owners once and releases only their loaded bits, like S3&K's
`Clear_SpriteRingMem`. It skips full composites (their child records overlap the
handle field) and retired bodies displaying shared explosions. The suspended
load retains every remaining state bit, including bit 7 on destroyed Badniks
which no longer have an SST. Broken monitors, defeated enemies and other spent
placements therefore stay consumed. Ordinary era reloads retain their existing
`MCD_ObjectKeep_State` behavior. Collected
rings use the existing four per-era `TimeWarp_RingFlags` bitsets; the outgoing
ring job is completed before capture. Stage overlays do not replace these banks.
Return reloads the same act and era, displays the act's title card, and resumes
at the checkpoint. With invincibility on either active player, the card opens
with the invincibility theme. Otherwise it opens with the act's theme. Speed
shoes apply their normal tempo while active. The ordinary expiry path resumes
the act track after the last active invincibility ends. Both players' effects
restore through the ordinary helpers, and the level timer stays frozen through
loading and fades. Abandoning the stage through the title screen clears the
return flag.

Subsequent death uses the normal non-keep object load and clears the ring
bitsets. Monitor and ring consumption therefore persists through a stage visit,
but resets on death. Objects' transient motion and SSTs rebuild through the
ordinary constructors; this contract preserves level progress rather than a
whole-emulator memory snapshot.

## Carried shields

The primary shield remains visible and functional inside the stage for both
Sonic, solo Tails and Knuckles. `S1SS_EntryShield` captures its `$71` flags before scene
clears for checkpoint and giant-ring entry. `BonusPlayer_Main` restores them
and calls the ordinary shield constructor. The absent companion's own shield
and both timed powers remain in the checkpoint snapshot, paused until return. Stage exit updates the primary snapshot's
shield bits from live state while retaining those suspended timed powers.
The unshielded Insta-Shield tests interactive blocks within a 24-pixel radius
of Sonic, in logical grid space. Its bounded 3x3 scan uses the ordinary
UP/DOWN, R, bumper and glass callbacks, after the normal body contact. Glass
cells receive independent hits, while control blocks retain their cooldowns.
The physical bumper takes precedence; otherwise the nearest bumper rebounds
Sonic through the existing validated movement path. GOAL, ghost barriers,
collectibles, walls and in-progress glass flashes are not shield targets.
The active window is captured before movement so a landing cannot erase the
last attack frame. Tails does not acquire an unshielded Insta-Shield.

Ordinary jumping, gravity and bumpers retain their S1 physics. All three characters
can use the elemental second-press shield actions here. The maze disables
flight and gliding. Only Sonic has the unshielded Insta-Shield. Blue remains
without its planned homing action. The stage has no typed damage or water countdown.

`S1SS_ShieldMoves` reuses level Sonic's action selection, one-use gate, sound and
effect construction. It inverse-rotates fire/lightning/bubble velocities into
logical grid coordinates. Fire remains facing-direction horizontal on screen,
lightning rises on screen while retaining existing screen-horizontal momentum,
and bubble drops along screen gravity. Fire's level ground speed is cleared so
the stage's separate inertia step cannot apply its movement twice. Lightning
also cancels the ordinary jump-release cap. A genuine wall contact rearms the
next action; walking/falling without a player jump does not grant one.

Bubble rebound uses the outward normal of the X/Y face actually hit by
`BonusPlayer_Fall`, rather than a fixed up direction. Zero-motion probes cannot
supply a new normal; simultaneous nonzero contacts select Y deterministically.
The rebound retains unblocked tangential velocity and checks its new destination
through the same `SSS_ValidateMove` used after bumpers before committing movement.
Lightning sparks retain logical coordinates, project through the board's angle,
and apply the stage's rotated gravity.

All five shield effects share their ordinary mappings, DPLCs, animations and
32-tile primary bank at `$F380-$F780`. The shields still use the stage's first palette line;
`build_special_sonic_art.py` converts current editable shield pixels through
`PLAYER_TO_S1_STAGE_TAILS` into `Special stage Shields.unc`. This distinct scene
source follows the same lifetime as its compact Sonic/tail art, with no
runtime recoloring. The second-line orange ramp does not affect these shields.
The constructor retains the selected art source through the exit fade, even
after the next game mode is selected. The auxiliary bank and invincibility
trails are unused in this single-player
mode. Leaving/re-entering restores the ordinary palette sources through scene
initialization; physical caches cannot mistake the two palettes for a hit.

Lightning uses the column quotient table to find the authored cells within
the half-open attraction bounds of −70 through +69 pixels on each axis. This
covers up to six rows and six columns. The allocator resumes at its last
slot as it walks the cells in row order. Each successful claim changes the
ring cell (`$3A`) to `$FF` and creates an SST with logical 16.16 coordinates
and a separate long cell pointer.

Moving rings share rotation coefficients by angle. Three products give the
same player-centred position and integer rounding as the four-product
rotation. Motion remains in grid space. The flight ring and its four sparkle
poses each use one static sprite piece with the stage's existing art.

Reaching the player clears the reserved cell and calls `S1SS_GiveRing`, the
same ring/life/50-ring continue path as ordinary stage contact. No award occurs
on claim. Shield loss, Debug or stage exit restores an unawarded reservation
before deleting its body; a later non-reservation cell edit is preserved. Full
SST pools leave rings available for ordinary stage pickup. The original item
animation pool can also fill without making an ordinary ring award repeat.

## RAM and regeneration

The rotating-stage overlay begins at `Chunk_Table+$A00`, keeping item updates,
transform grid, layout and scroll state together. Two `$1000` plane buffers
follow the animation state. `v_ssbg_end` is `Chunk_Table+$6A34`:

`Chunk_Table` is the banked CD address `$426000`; the overlay ends at
`$42CA34` (exclusive).

Assembly guards the active `Chunk_Table_End`, which remains a 32 KiB working
range even though [CD physical storage](Mega-CD.md) is larger.

Run `python build_tools/convert_s1_ss_background.py` to regenerate compressed
blocks/chunks and layouts from the original Enigma maps. The existing raw
`S1 Special Stage BG Animation.bin` (six baked frames), compressed `Bonus BG
Transition.kospm` and cloud art are canonical editable assets. The converter
validates their sizes and transition opacity without recreating the retired
import archives. Keep the static tile-word attributes aligned with constants.

## Debug and movement

The rotating stage uses the selected leader without a companion AI. Knuckles
uses his own five rolling poses, `$3D-$41`. `build_special_sonic_art.py` packs
80 source tiles and their cues from the level art. Its palette conversion
moves reds `$D/$E/$F` to `$C/$D/$E` on the first maze palette line. The loader
queues each 16-tile pose at `ArtTile_Sonic`. No palette swap is needed.

Solo Tails selects his own body mappings and animation and spawns the separate
`TailsTails` tail, following S3&K's rotating slot-bonus player setup. Movement, collision radii and item
callbacks retain the S1 stage behavior. The tail follows velocity in all four
directional animation families and stays through the accelerating goal exit.
Placement and frame-cycle Debug hide it without deleting it. Stage frame-cycle
Debug stays within Sonic and Knuckles's `$3D-$41` or Tails's `$3D-$3F` rolling poses.
Debug movement finishes before `S1SS_FixCamera` publishes the live camera and
its renderer copies. The cursor and rotating grid therefore use the same final
position, including the first movement tick, stops and direction reversals.

Stage Debug selects its own list without replacing the return level's zone.
C places a real stage ring (`$3A`) in the layout, without allocating an ordinary
SST. The cursor snaps to the nearest 24-pixel cell using its full fixed-point
position; exact horizontal/vertical ties prefer left/up. If that cell is
occupied, a clockwise spiral starting to its right finds the next free cell.
Repeated presses continue filling the spiral without moving the cursor.

Placement is restricted to the authored 64x64 cells inside the padded layout.
Occupied cells and row padding are preserved; a full grid or a cursor outside
that grid makes placement a no-op. The bounded search needs no persistent RAM
and preserves the object dispatch counter. The list offers a ring and all
seven emeralds; other items need their own entries and matching previews. See [emerald items](#emerald-items).

Start+A follows the normal fade/results path. Results VBlank advances the fade
even with wall rotation stopped; clearing objects also clears Debug placement
state. Start+A on results retains the existing title shortcut. Normal movement's
quantization and bumper collision contracts are in
[Players and effects](Players-and-effects.md#input-locks-and-stage-exits).
Background cycles, pause, item callbacks and returns have dedicated checks in
[Testing](Testing.md); arbitrary Debug placement can still put the player in walls.

The rotating stage retains all four wall palettes. Line 2 (hardware palette
index 1) shares the ordinary player orange/white ramp at slots 2–6:
`$006C/$008C/$00AC/$04CE/$0EEE`. Only slots 2, 3 and 5 change from the
previous stage palette. This also warms the yellow walls, glass, R blocks
and yellow emerald; the other wall ramps and the cycling backgrounds are
unchanged.

Tails's body uses the ordinary rolling art and DPLCs on line 2. His separate
tails remain on line 1, using the existing offline recoloring (including the
white/gray fur and the warm B/F/A ramp). Sonic, Knuckles and the carried shields
keep their stage-specific art on line 1. No additional palette row is reserved.

The shared ring and pickup sparkle art now use line 2 in the rotating stage.
Their four-tile VRAM banks stay at `ArtTile_SS_Rings` and
`ArtTile_SS_Sparkles`; ordinary levels still use line 1 and their usual banks.
The rotating grid retains its original S1 mappings. Magnetic rings use the
equivalent six-byte-piece object mappings, including the same four flipped
sparkle poses. Emerald sparkles retain their separate art and colors.
Results retain their independent palette and emerald art; see
[ownership](Sprites-and-VRAM.md#palette-adaptation).

### Shared horizontal scroll modes

`setHScrollMode` sets VDP register $0B, retains the `HScroll_Mode` shadow and precomputes the two DMA length register words in `HScroll_DMACommand`. `writeHScroll` expands inline in V-int: the rotating stage and its exit use fixed line scrolling, and Blue Spheres uses fixed plane scrolling. The shared level/title-card/pause/fade/menu paths use the cached length command, with no runtime comparisons or subroutine calls. It transfers $004, $364 or $380 bytes for plane, cell-row or line scrolling respectively (224 visible lines). Cell-row data uses the original line-buffer stride, with a pair every 32 bytes; the intervening words are included in the DMA. Plane mode leaves the rest of the scroll-table span available to scene art. All current callers use whole-screen vertical scrolling. The shadow occupies a former alignment byte, and the four-byte command cache consumes previously free lower main RAM without relocating existing live allocations. The long-addressed cache adds eight nominal 68000 cycles compared with an immediate DMA length; fixed modes add none.

### Procedural congratulations screen

The first original `BlueSpheresResults` scene keeps the 300-frame initial
wait, the additional 300-frame PERFECT display, input handling and the
original alternating horizontal-scroll stripe. The source logo, large font,
small text, four Sonic victory frames and their DPLC sequence are imported
from S3&K (5ce792968973). The small text is decoded from original Kosinski
and re-encoded with the local padding-free Kosinski+M format. The existing
`Kospm_ResultEm`, `Map_SSRE` and the last two lines of `Pal_SSResult` are
shared, not duplicated. Sonic is the standalone presentation character;
Tails-only and future Knuckles-specific result poses need a separate
character/palette extension. Full emulator verification is outstanding.

Blue Spheres scene graphics and its standalone logo/text are moduled Kosinski+
archives, loaded through the shared $1000-byte module queue and drained with
DMA-only VBlank before rendering. The original Nemesis sources are retained
for comparison. Bulk asset loading uses the ordinary bounded CD mailbox wait.
