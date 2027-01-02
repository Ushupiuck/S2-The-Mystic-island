# Sprites, dynamic art and VRAM

`_definitions/s2.constants.asm` defines allocation symbols; the tables below use **end-exclusive**
byte ranges. A tile is 32 bytes. Object-specific act loads are selected through
[per-act PLCs](Levels.md#per-act-art); fixed addresses do not replace those loads.

## Compression and staging assets

Prefer Moduled Kosinski+ for ordinary object art. Retain Nemesis where it is
convenient or necessary, notably when it provides meaningfully better compression.
Compare actual packed sizes (including alignment) and loader requirements before
converting existing assets; do not remove the Nemesis decoder or convert art
indiscriminately. Player art remains uncompressed for direct DPLC DMA.
Small resident art can use `plreqRaw VRAM_tile,source,tile_count` in ordinary
indexed PLC lists; `plreqKosMixed` tags a KosM+ request in the same list.
Raw entries keep the six-byte ABI, encode 1–2048 tiles using the source tag
and destination alignment bits, and transfer directly from even ROM sources.
Large raw transfers use batches of at most `MCD_PLCTilesLevel` tiles. They
reserve two DMA slots to prevent partial 128 KiB-boundary transfers and retain
the queue head until the actual VBlank DMA drain. No CD staging RAM is used.
The shared `ProcessDMAQueue` tail clears the raw request's pending source bit
inline, after either ordinary or Word RAM transfers finish. The foreground
loader can then submit the next batch or retire the final `$20`-tagged request;
Nemesis and KosM+ entries retain their addresses and scheduler bits.
The legacy `QuickPLC`/`QuickKosPLC` paths remain codec-specific; raw queued
requests require a scene VBlank which actually drains the DMA queue.
Use complete resident Kosinski+ module banks for both Bomb and
Bigbom. Compression choice must follow measured data and the actual loader path.

The checkpoint pole and spike generators call `pack_moduled(raw, optimal=True)`
to minimize the encoded bit count per module. The shared encoder in
`convert_s1_ss_background.py` compares literals and all legal match lengths,
including overlapping runs. Other banks keep the default greedy encoder.

`art/nemesis/S1/` is temporary staging for unused assets, not an origin-based
permanent category. Move an adopted archive to its compression folder and update
its ASM, editor and generator consumers together. Active SBZ source archives
also leave staging when they feed the resident atlas. Keep unused references
in staging until needed; remove the folder once it is empty. Preserve byte
content on a move, and keep generators writing to the adopted destination.

Motobug and Anton have independent 26- and 21-tile KosM+ body banks. The shared
`art/uncompressed/Badnik Smoke.unc` is three tiles (96 bytes), with
`Badnik Smoke.bin` providing an empty frame and three 8x8 frames. Its raw
request is the first secondary act PLC entry in THZ1-3, EHZ1-4 and PP1-4,
using the same three VRAM tiles `$43A-$43C` in every act; THZ4 has no smoke request. The generic level
loader starts the secondary PLC before display. Motobug and Anton body banks both end immediately before the shared smoke tiles. PP packs Mosqui, Pata-Bata, Taga-Taga, Tamabboh and Anton at `$345-$439`, followed by smoke and the propeller at `$43D-$46D`. The attachment mode (render bits
5+6) retains ordinary same-origin attachments. Wanderers use frame bit 7
to select two six-byte world-space puff records in `$40-$4B`, sharing the
existing mapping and tile base. Motobug and Anton emit every 16 successful
patrol updates; puffs flicker through the original Motobug sequence and expire
after 22 updates, even while the parent is paused or turning. Their positions
and flips are fixed at emission. No child SST or new global RAM is required.
Puffs are clipped independently of the parent's bounds, but are discarded if
the parent is deleted or unloaded. SonLVL builds the Anton preview from two images.
The [touch-candidate filters](Objects.md#touch-collision-candidates) distinguish
this mode from legacy composites so the body can still hurt actors and be defeated.
The PP `.unc` sheets retain subsequent palette edits. Repack Anton's current
sheet with `build_end_art.pack_moduled`; the source importer rebuilds all five
enemies and recalculates their palette conversion. It uses the shared Python
Nemesis decoder because the runtime codec now executes on CD.

## Blue Balls art

### Chemical Plant art

The terrain bank ends at `$380`. The tilting bridge uses `$381-$3B0` in
every act. The two single-player sheets `CPZ Tilt.unc` and `CPZ Objects.unc`
under `art/uncompressed/` are the editable sources. Repack their moduled
Kosinski+ copies when editing. Keep the six-byte mappings relative to each
part's first tile. No split-screen tile interleaving is needed.

| Tile range | Acts 1 and 2 |
| --- | --- |
| `$3B1-$3B4` | Blue Balls |
| `$3B8-$3EF` | Bubbles in Act 2 |
| `$400-$40F` | Moving platform |
| `$410-$427` | Moving blocks, staircase and floating decks |
| `$428-$42F` | One-way gate |
| `$430-$433` | Tube cap |
| `$434-$437` | Booster |
| `$438-$457` | Exit lid |
| `$458-$473` | Pressure spring |
| `$474-$493` | Spiny and projectile |
| `$494-$4C0` | Grabber, claws and cable |

The Act 2 lock retires the upper machinery bank for the pod, pump,
capsule and exhaust. The tilting bridges and bubbles remain available.
Acts 3 and 4 use `$410-$42F` for the flap door and retain their own Debug list.

The original four-tile Sonic 2 CPZ droplet Nemesis archive
(`art/nemesis/CPZ worm enemy.nem` in sonicretro/s2disasm, blob
`4998c9cd888962a93d6ca28c9a932ef762da90c1`) is stored as
`art/nemesis/Blue Balls.nem`. The single 16×16 mapping uses the original
palette line 3. Ancient Workbench's four main PLCs load it at
`ArtTile_BlueBalls` (`$3B1-$3B4`), above its terrain and below the
shared boss region. The palette line matches the source CPZ palette's
fourth line. Other levels using the object must load this bank at the
same allocation (or move the allocation with its consumers) and supply
compatible palette colours. Act 1 places both droplet presets.

## Scene-entry pattern retention

The [Level Select VRAM CLEAR option](Levels.md) defaults ON for development.
Left/Right switches between clearing the scene's VRAM before fresh art loads
and retaining unused patterns. New terrain, PLCs and dynamic uploads overwrite
their declared ranges in either mode. Plane maps, sprite-table links and scroll
state still initialize for each scene; hardware startup also performs its
initial full VRAM clear.

The option applies to ordinary levels, same-act era reloads and rotating-stage
entry. `f_vramclear` occupies the former final Main-RAM alignment byte and
survives scene/title changes. Console reset restores ON; no additional RAM is
allocated.

The full diagnostic clear also erases the title-preloaded HUD and ring-sparkle
patterns. Level entry requeues `PLC_Main` when clearing is ON, including era
reloads; OFF retains that preload. Static labels and sparkles must be resident
before gameplay, since the HUD's number updates do not rebuild them. Normal
results reuse these HUD labels. The primary queue budget includes this reload.

## Mapping and rendering ABI

Ordinary mappings use a word piece count followed by six-byte pieces:
signed-byte Y, byte size, tile/attribute word, signed-word X. Frame tables contain
signed word offsets relative to the table base. Ordinary SSTs and independent
attachment parents supply an unsigned word index. Zero-extend it before
doubling in a long register, then use a long index to read the signed offset.
The offset still limits where a table's pieces can live. Packed composites
keep their [private byte indices](Objects.md#composites-and-other-records).
S1 imports need count/piece conversion. S2 imports must
remove their second tile word. This conversion is not done by the bounds pass.
The rotating S1 stage deliberately retains [its separate format](Special-stage.md).

For size byte `s`, width is `((s >> 2)+1)*8`, height is `((s & 3)+1)*8`.
`build.lua` invokes `build_tools/lua/sprite_bounds.lua`, which finds included
`Map*_height`, `Map*_width` and `Map*_frames` references, assembles an intermediate
image, and regenerates `_definitions/Sprite Bounds.asm`. Aliases, binary/shared frames and
backward frame references are supported. There is no manual mapping registry.
A failed bounds pass restores previous constants and leaves the playable ROM intact.
ROM readers of shared ASM mappings use the generated `Map_Name_frames` count;
the first frame offset can span other slot tables and cannot delimit the table.

Bounds are symmetric maxima of `abs(X)`, `abs(X+width)` and the corresponding
Y values across every piece/frame. Set them alongside mappings on the actual
SST being initialized. `sprite_bound(legacy_minimum,Map_Name_width)` emits the
larger assembly-time constant. Moving composites need group bounds covering
their child motion, not merely one child's geometry. See [Importing objects](Importing-objects.md).

`Render_Sprites` consumes initialized bounds and routine pointers, with ordinary
and composite paths plus inline HUD/ring drawing. It clips composite children
separately. Ordinary objects with render bit 4 also clip their mapping pieces,
using the same four flip paths and queue continuation. Tall waterfalls therefore
do not spend SAT entries on pieces outside the viewport. SAT links are initialized on clear; the renderer repairs the previous
terminator and writes a new hidden terminator, retaining the 80-sprite limit.
The S1 stage appends to the same link chain. There is no star-specific renderer path.

The [RAM renderer](Mega-CD.md#memory-and-ownership) patches two operands
during a pass. Queue setup writes `Camera_X_pos_copy` into the immediate
word at `Render_Sprites_WorldX+2` and keeps the Y copy in `a3`. Each visible
packed composite writes the displacement at `Render_Sprites_Composite.draw+2`
for its flip combination. Its main and all children share that branch.
Independent attachments and smoke still select flips per record. Keep the
displacement relative to the branch extension word and leave enough work
between each write and its use to clear the 68000 prefetch queue. Both
operands are refreshed before use, including after a change of scene.

The duck and spindash charge mappings use the standing origin. For these two
poses, `Render_Sprites_PlayerOrigin` subtracts the difference between the
standing and active Y radii from the sprite Y. Tails's separate tail applies
the same correction when copying its parent. The physics center and the
origin of the released rolling animation stay at the active radius.

Secondary-path players using low tile priority move to the rear sprite queue
after all object updates. Tails's separate rotor follows its parent's order.
The VDP selects the earliest opaque sprite pixel before applying tile
priority. Drawing covered players later prevents their masked pixels from
cutting holes in foreground sprites such as Bigbom.

Render bit 5 points directly at one six-byte mapping piece. Unflipped
foreground instances use a straight single-piece path, preserving their SST
bounds, Y wrapping, visible flag, art attributes, SAT capacity and X=0 avoidance.
Flipped, screen-space and explicitly clipped static pieces retain the generic
path. Consecutive `LostRing_Move` entries share camera offsets and draw
the fixed 16×16 first piece of `Map_Ring` directly in queue order. Each ring
keeps its own tile attributes, visibility and SAT capacity check. The native
scattered-ring test checks the piece size, offsets and tile index against
the mapping. Collection restores the ordinary mapping table and clears bit 5.

The VBlank wait latch has three states: `$00` while foreground code runs, `$01`
when `WaitForVint` requests work, and `$FF` once VBlank admits that request.
Only `$01` starts the full screen handler. A second VBlank arriving while the
first handler still runs must count lag and return without touching the VDP;
re-entering the handler can exhaust the stack and overwrite the end of the block
table. Ordinary foreground lag (`$00`) retains its water-palette refresh path.
The retired Twizzler investigation exposed this distinction. Current plane
and CD tests are listed under [runtime checks](Testing.md#runtime-checks).

In Mode 1, screen handlers return directly to the outer VBlank restore.
Timer tails use local short conditional exits, and the title-card handler tail-calls its final
PLC bookkeeping routine. Preserve the outer register restore and `rte` once.

Obj17's ICZ-style side rails reuse the platform and link tiles already loaded
for GHZ/SLZ/SMZ. `python build_tools/build_swing_rails.py` builds the three
`* rail.bin` mappings from their ordinary platform mapping files; those inputs
and the generator's explicit rail offsets are the editable source. Re-run the
generator after changing the source mappings. The normal bounds pass derives
all three rail bounds. No extra tile art, palette or VRAM allocation is added.

## Animal mappings

`Flicky_Properties` in `objects/0E Animals.asm` selects a movement speed and
one of five shared mapping families for each species. `md-main.asm` includes
each family once. Frames 0 and 1 are side poses, and frame 2 is the front release.

| Mapping | Species in `Flicky_Properties` | Front rectangle | Side rectangles |
| --- | --- | --- | --- |
| `Map_Animals1` | Chicken, Flicky, Eagle, Dove | 16x24, 6 tiles | 16x16, 4 tiles each |
| `Map_Animals2` | Pig, Squirrel, Mouse, Monkey, Bear, Sheep | 16x24, 6 tiles | 24x16, 6 tiles each |
| `Map_Animals3` | Turtle | 16x32, 8 tiles | 24x16, 6 tiles each |
| `Map_Animals4` | Seal | 16x24, 6 tiles | 16x16, 4 tiles each |
| `Map_Animals5` | Rabbit, Penguin | 16x24, 6 tiles | 16x24, 6 tiles each |

`Card_AnimalPLC` selects `PLC_MMZAnimals` for zone `$0F`. The regular
post-card load puts the sheep at `$5E0-$5F1` and the dove at `$5F2-$5FF`.
Cardless travel uses the same destinations and order.

Packed animal art places the front rectangle first. `Dove.nem` uses the
14-tile `Map_Animals1` layout, with the front at tile `$00` and side poses at
`$06` and `$0A`. `Sheep.nem` uses the 18-tile `Map_Animals2` layout, with the
front at `$00` and side poses at `$06` and `$0C`. Their sources and palette
conversions are recorded in
[Levels](Levels.md#metallic-madness-import-experimental).

## Dynamic art

`_inc/Dynamic Sprite Art.asm` implements `Load_DynamicPLC`: word run count, then
packed words containing a 12-bit source tile and a four-bit tile-count-minus-one.
Source art is uncompressed. The loader reserves enough DMA queue space for the
whole frame, including possible 128 KiB source-boundary splits. A full queue
returns carry and leaves the cached frame unchanged; callers retry and must not
display partially uploaded art. No decompression runs in VBlank.

`Load_DynamicPLC` takes a word frame in `d0`. Existing byte tags cache
`$00–$FE`. A successful upload at `$FF` or higher leaves the tag invalid
(`$FF`), so a later frame with the same low byte cannot hit stale art.
Such frames reload on each request. Animation scripts and individual art
banks still determine which poses an object can select.

Sonic/Tails/body/tail/dust use this service. Some dedicated UI loaders, including
the signpost, retain their own cue encoding; do not assume every DPLC file uses
one format. SonLVL's overrides are documented in [its guide](../SonLVL%20INI%20Files/README.md).

### Monitor contents

`build_monitor_art.py` owns monitor mappings, the body/life seed archives and
four-tile icon DPLCs. Edit `art/uncompressed/Monitor and contents.unc`, then run the
generator (or `--check`). The 60-tile editable/editor master keeps intact tiles
0-15, broken tiles 16-23, eight four-tile content images in type order, and the
Tails portrait at 56-59. The separate static icon is removed; the
intact box already contains that pattern. Regular-shield pixels come from
Sonic 2's frame-7 `$2C-$2F` icon (s2disasm commit
`4c5dc02b3eea186c3f80a020447b206343f30c0a`), with its interior adapted through
`PLAYER_FROM_S1`. Its 52 frame pixels use primary palette slot `$4`, matching
the orange frame of the other content icons. The three existing elemental
images remain separate. `build_signpost_art.py` delegates
monitor generation rather than modifying its layout independently.

| Type | Content | Reward |
| --- | --- | --- |
| `$0` | Eggman | Hurt the actual collector |
| `$1` | Rings | Ten rings |
| `$2` | Regular blue shield | Collector replaces; unshielded partner shares |
| `$3` | Bubble shield | Bubble attack, breathing and water immunity |
| `$4` | Fire shield | Fire dash and fire immunity |
| `$5` | Lightning shield | Double jump, ring attraction and thunder immunity |
| `$6` | Speed shoes | Existing shared speed-shoe behavior |
| `$7` | Invincibility | Existing shared star/invincibility behavior |
| `$8` | Sonic/Knuckles double life | Two lives |
| `$9` | Tails extra life | One life |

The selected character's portrait loads at `ArtTile_Lives_Counter` (`$7D4`):
Sonic for modes 0/1, Tails for solo Tails (2), and Knuckles for modes 3/4.
Both HUD mapping families use this same four-tile address; Knuckles uses Sonic's
label position. `Load_LifeArtPLC` records the resident reward type in
`HUD_LifeType` (former padding after `v_lives`): 8 for Sonic/Knuckles, 9 for Tails.
It survives level-entry clears. Monitors compare their type against this
recorded identity, independently of their collector and later `Player_mode`
changes. A matching portrait uses the HUD directly; the opposite portrait uses
the four shared content slots, just like a shield or rings. No portrait remains
reserved at `$561`; those four tiles are reclaimed. The life HUD's location has
not moved after the ring counter.

`build_monitor_art.py` appends corrected Sonic pixels from `build_life_art.py`
and the master Tails portrait to the single uncompressed icon bank, in type
order. The generator packs only the resident bodies as moduled Kosinski+.
Sonic and Tails HUD PLCs reuse their four portrait tiles directly from that raw icon
bank, then load their eight-tile name strips with `plreqRaw`. No extra portrait
copy or decompression job is needed. `build_life_art.py` converts Sonic's name
strip to `Sonic Life Text.unc` and Tails' to `Tails Life Text.unc` using the
original S&K HUD lettering. Its white highlight, gold face and dark underside map from
source slots 1/5/E to the common level HUD line's 6/D/1 without collapsing
any shades. The underside deliberately uses the dark common slot rather
than the original pale-blue palette color. The multiplication mark uses 6/F. All three characters use the
same text palette conversion and multiplication-mark geometry; existing Sonic/Tails portraits
remain unchanged. The older Tails source strip is retained as reference.
Tails's mappings place the label one pixel farther right, leaving a one-pixel
gap after the portrait. Knuckles loads the 12-tile `Knuckles Lives.unc` (four
portrait tiles and eight name/counter tiles) from pinned skdisasm `73de97c6b55055bcb8089c1d55d006b02136f163`,
regenerated with `build_life_art.py --skdisasm /path/to/skdisasm`. His portrait
is reused by subtype 8 directly from HUD VRAM; Tails' subtype 9 stays cacheable.
All three lists use two requests, with no new monitor subtype, duplicate
Knuckles portrait, RAM state or VRAM bank. Both Knuckles modes use this list.

Animated poses use the shared `Load_DynamicPLC` loader for the three players
and their miniature forms. It queues a whole frame atomically and updates its
cache only after admission. Raw PLCs instead serialize resident scene loads
through `v_plc_buffer`; they do not replace that frame-selection/cache contract.

The nine kinds other than the loaded HUD portrait share four physical 16x16
slots, including rising rewards and Debug previews. `MonitorArt_Select` reuses
a loaded kind and pins slots used in the current or previous object pass.
Offscreen loaded boxes do not occupy visible slots. Misses use the common atomic
DPLC loader; a full queue keeps the old tag and retries. Four tag bytes and four
timestamp words use twelve bytes of MD RAM; no object-pool scan or per-monitor
tile buffer is needed. The dedicated monitor footprint is 40 tiles: 24 body and
16 content tiles, down from the original 60. `ArtTile_Monitor_End` is `$551`;
the packed checkpoint now begins there. Its former gap supplies the four-tile
checkpoint-star DPLC slot and expands the auxiliary shield to 32 tiles.

Visible authored scenes must fit four distinct cached kinds, including their
moving payloads and the opposite life portrait. The demand check evaluates both
HUD character selections. Cache pressure keeps the baked static on a box and
defers a floating icon rather than replacing another displayed kind. The HUD
portrait always remains available, even with all four slots pinned.

The SonLVL monitor and wheel previews read the uncompressed master through
`Monitor.bin`. Runtime `Monitor.asm` contains four 12-entry cache-slot
tables plus a HUD table. Eleven
shared frame records cover the body, broken base, HUD portrait and repeated
content mappings. The 262-byte block retains one mapping file and the ordinary
renderer lookup. The single actual DPLC table is
`mappings/spriteDPLC/Monitor.bin` (60 bytes, ten cues). The usual frame convention
remains type+1, with zero for the bare box and 11 for its broken base. Finish
art ends before the vertical springs and preserves the complete monitor bank.

### Checkpoint and time-pole art

The shared `$79` family uses Sonic 1's actual six-tile cap/shaft plus its two
blue and two red ball tiles, from s1disasm commit
`2c51d46a0b0682133834db2093292d41da872ecf`, `artnem/Lamppost.nem` (blob
`4d8db3cb03aeb413bfa86a3de9977e0e56dfa8df`) and `_maps/Lamppost.asm`.
`art/uncompressed/Checkpoint.unc` is the editable 12-tile master: cap 0–1,
shaft 2–5, blue 6–7, red 8–9, yellow 10–11. Source geometry shifts
four pixels down so the existing placement foot remains at Y +24. Blue keeps
three separate tones at primary slots C/B/A. Red uses `PLAYER_FROM_S1`;
shaft C/D/E becomes the shared second-line D/E/F yellow ramp. The yellow ball
uses the red orb's indices on the second palette line. Its inner ring uses
light gray at index 7 in place of index 5.

`build_checkpoint_art.py` packs all twelve tiles into `Lamppost.kospm` for
the shared `PLC_Main2` list. The stem starts at `$551`. The blue, red and yellow orb halves
follow at `$557-$558`, `$559-$55A` and `$55B-$55C`. The four-tile star slot
occupies `$55D-$560`; the auxiliary shield follows at `$561-$580`.

`art/uncompressed/Starpost Stars 1.unc` is the editable six-tile first entrance
set, imported from the owner's KosM+ upload. Original S3&K palette indices
`6/7/8/9` become shared `D/E/4/3` through `PLAYER_FROM_SK`, retaining the original
red/orange shades. The checkpoint generator rebuilds `Starpost Stars 1.kospm`,
the three-pose mapping family and its DPLC table. Level entry decompresses the
single `$C0`-byte module to `Art_StarpostStars`; no decompression runs in the
entrance's object update. The second and third sets are not linked.

The large star streams four tiles; either small twinkle streams one tile to
the same start. All active entrances select their pose from `Timer_frames` and
share `StarpostStars_ArtFrame`. A whole-frame DMA refusal retains the old cache
and skips drawing until admission. Neighboring entrances cannot select different
pixels for the shared bank in one object pass. Four orbiting stars use the same
pose in a single composite SST, with no extra renderer dispatch.

The per-act MMZ atlas supplies only CD's PAST (8 tiles), FUTURE (8), thin-spin
(4) and edge-spin (2) heads at `$41D-$432`. All 22 tiles are distinct; the 28
removed tiles belonged to the duplicate CD stem and unneeded monitor/HUD parts.
`import_metallic_madness.py` owns the packed head section and its
`MMZ TimePost.bin` geometry. The shared body reduces MMZ1's atlas from 505 to
477 tiles, without duplicating a second pole bank. The editor archive combines
the common master and these heads solely for preview and is not linked in ROM.

Runtime `Checkpoint.bin` uses absolute VRAM tile words with `obGfx=0`, so
mirroring never carries a signed bank offset into flip/palette bits. Frames
0–2 are complete blue/red/yellow checkpoints, 3 is the body, 4–5 are orbiting
red/yellow balls, 6–9 the two sign faces, 10–11 the spin edges, and 12–13 the
head-only PAST/FUTURE views reserved for the time-travel indicator. SonLVL reads
`Checkpoint editor.bin`, whose tile words address the compact preview archive.
Run the checkpoint generator after editing the master or importing MMZ art.

### MMZ enemy art

Each era's compressed terrain must decode exactly to its editable `.unc` sheet,
including its length. The loader uploads the full decoded span after loading
primary object art, so trailing blank padding can erase resident sprites.
`ArtTile_MMZ_Atlas` is the terrain limit; MMZ2 Bad Future uses exactly 621 tiles
(`$4DA0` bytes), ending at that boundary. Check the linked archive as well as
the editable sheet when repacking it.

Bomb's editable complete sheet is `art/uncompressed/Enemy Bomb.unc` (41 tiles).
`build_end_art.py` packs its independent module. SMZ keeps Bomb at `$487-$4AF`;
MMZ loads the same module at `$44A-$472`. The retired Nemesis intermediary
is not required by the importer.

SMZ's exclusive machinery atlas occupies 282 tiles at `$2B9-$3D2`.
Its 2,961-byte moduled Kosinski+ archive replaces the 3,600-byte Nemesis
archive. All four acts load it via the existing module PLC; the three
modules decompress to 4,096, 4,096 and 832 bytes.
The reusable Caterkiller, horizontal Ballhog (42 deduplicated tiles), portable
button, collapsing floor, spinning platform, swinging spikeball and industrial
moving block use independent banks from `$3D3-$47C`. SMZ's `$A3` spinner and
every `$A9` form use the same 38-tile MMZ module at `$41D-$442`, including
the fixed pair and curved conveyor. All use `Map_MMZ_Spin` and the shared
`Kospm_MMZ1_Platforms` archive. MMZ loads this art at `ArtTile_MMZ_Atlas`
(`$26D`). Ten tiles at `$443-$44C` are now free,
along with the ten previously free tiles before Bomb. The red sliding floor
stays in the atlas, and Junction edge DPLC tiles remain at `$4B0-$4BB`.
The independent banks are eligible for reuse in other acts; only the SMZ-
specific atlas is tied to this level. The button retains Nemesis compression.

`pack_scrap_sprites.py` regenerates only the exclusive atlas and the original
Bomb/junction mappings. It does not overwrite the independent reusable
assets. The pixel comparison regression covers the full migration.

The MMZ Mecha-Bu body and blade use their existing 48-tile shared atlas span,
resident in both acts. Their mapping words already include atlas offsets;
constructors use `ArtTile_MMZ_Atlas`, not a second addition of the span offset.

Bigbom's complete 93-tile family remains resident and Kosinski+ module packed;
DPLCs are explicitly not selected for it. Its unchanged body/fuse components
and independently living burning fuse/debris remain together in the complete
editable art bank. Do not split its art into body/leg/component files. If partial
DPLCs are considered for another family, preserve a complete editable sheet
and prepare a stable decompressed source before streaming selected ranges.

The roller's two mapping variants currently share 78 resident tiles. Its largest
frame references 15 tiles. DPLCs are still a candidate, not implemented: sizing
must account for simultaneous independent frames and live object lifetime,
not just the number of authored origins in one camera-loading window.

### Twin Walker

`art/uncompressed/MMZ2 Twin Walker.unc` is the 17-tile editable sheet and
SonLVL source. The importer retains its indices on the first palette line.
Slots 2–5 select Mystic Island's four oranges and slots 6–9 supply the
grayscale metal. The level palette itself needs no change.

The uncompressed sheet is included directly in ROM. Its editable S3&K-format
cue is `mappings/spriteDPLC/MMZ TwinWalker.bin`. The first visible walker or
Debug preview queues that shared cue from ROM; no MD decompression buffer
is needed. Both feet, the seven links and additional walkers share that upload.
A full queue defers drawing until all runs fit. Regression tests validate the
cue's source ranges and actual VRAM footprint against the wheel bank.
A level or era reload invalidates the cache. So does releasing the finish
banks, since the hidden bonus upload replaces all 17 tiles.

MMZ2 uses tiles `$480-$490`, which MMZ1 uses for the propeller. Moving the
compound spike-crusher art immediately after Bigbom reduces the Act-2
resident module from 138 to 121 tiles, so it fits in a single decode module.

### MMZ doors and pressure switch

The revolving door uses 24 resident tiles in the MMZ2 Dango/doors module.
Its horizontal poses share the same tile indices; the upright rail occupies
four tiles, repeated along the sprite. The door uses the atlas-relative
mapping and requires no additional PLC or animation DMA.

The 32×24 goal face in `art/uncompressed/MMZ2 Goal.unc` fills the last
12 tiles before the time-post heads at `$41D`. `build_end_art.py` appends
it to the 102-tile Dango/doors master and places it at offset 420 in the
editor atlas. `build_checkpoint_art.py` maps the face at `$411` and reuses
the two mirrored halves of the checkpoint stem. The result fits in a single
114-tile module.

The portable pressure switch uses eight tiles and two pieces in either pose.
Separating the cap, neck and base gives the same pixels with six tiles,
four pieces pressed and six at rest. The resident switch keeps the
two-piece mapping for the 64-byte tradeoff.

### Staircase blocks

`$78` uses the original DEZ tilting-bridge block from `sonicretro/skdisasm`
revision `5ce792968973cdf6a5b4858a01d28af9d9f151b7`: sixteen tiles at source
indices `$133-$142` of `Levels/DEZ/Nemesis Art/Misc Art.nem`, and the unchanged
32×32 piece geometry from `Map_DEZTiltingBridge`. The mapping uses the ordinary
word-count/six-byte ABI. Source palette indices `0-F` map to primary-line
`0,6,D,D,E,5,1,A,B,C,7,8,9,9,1,1`, retaining gray metal, blue trim and red lights
without replacing a zone palette.

The editable master is `art/uncompressed/Staircase.unc` (512 bytes).
`python build_tools/build_staircase_art.py` packs its 324-byte KosM+ archive;
`--source /path/to/skdisasm` reimports and recolors the original source first.
GHZ4's main PLC loads `ArtTile_Staircase = $421`, sixteen tiles occupying
`$8420-$8620`, after the mounted-button bank. GHZ4 has no Crabmeat load at
that address. This is an act-specific test allocation, not a universal free bank.
Add an appropriate PLC when using the object elsewhere.

### Hanging animation

D9's traversable row reuses the original FBZ handhold: sixteen by forty pixels,
two mapping pieces and ten resident tiles for any number of grips. The editable
`art/uncompressed/Hanging surface.unc` keeps the first ten tiles of skdisasm's
`Levels/FBZ/Nemesis Art/Misc Art 1.nem`, revision
`73de97c6b55055bcb8089c1d55d006b02136f163`. Source indices `0,1,2,3,4,5,F`
map to shared palette-0 indices `0,6,7,8,9,9,1`; no zone palette change is needed.
Although flips reduce the source to two unique tiles, retaining its arrangement
avoids expanding each handhold into ten hardware sprites.

Run `python build_tools/build_hanging_surface_art.py` after editing that raw
source. It regenerates the Nemesis art and 1–11 visible-row mappings; `--check`
verifies all outputs. The controller clips its full 1–63-grip span before
selecting the mapping. Grips are 32 pixels apart and end at the controller's Y.

DA reuses this handhold and appends two 8×8 chain tiles, forming one 8×16 repeat.
The editable source is `art/uncompressed/Hanging chain.unc`: FBZ Misc Art 1
tiles `$EE-$EF`, with source indices `0,1,7,8,9,A,B` remapped to primary line
`0,6,F,D,4,B,1`. This is the approved orange/red chain and gray handhold preview;
neither image needs a level palette edit. The generator also builds DA's thirty
viewport mappings and the combined `art/uncompressed/Pull chain.unc` editor
atlas. Edit the separate handhold/chain sources, not that generated atlas.

`ArtTile_HangingSurface = $434` occupies twelve tiles at `$8680-$87FF`.
All four LZ Extra PLCs load it immediately after the shared pilot. GHZ4
uses the same bank above its staircase and below Yadrin. Other GHZ acts
retain their complete badnik loads. Reserve this art explicitly before using
visible rows elsewhere. Hide-art bit `$0400` requires no handhold bank. Classic/platform-spawned grips remain invisible.

D9 uses seven original FBZ hanging/traversal poses. Tails already has the S3&K
frames `$80-$85/$91`. Sonic's existing 251-frame table uses different IDs and
remains unchanged: while hanging he uses `Map_HangingSonic`, its seven-entry
DPLC table and the compact `art/uncompressed/Sonic hanging.unc` source. They
stream into the ordinary Sonic bank, with a maximum 21 tiles per pose. No new
resident level bank or PLC is required for the player poses. Bounds cover both mapping sets.

`python build_tools/import_hanging_art.py --source /path/to/skdisasm` reproduces
the imported raw art and the two `Sonic hanging.asm` files from skdisasm
`73de97c6b55055bcb8089c1d55d006b02136f163`. The importer selects only the seven
poses, compacts their DPLC runs and applies the common player palette mapping.
After import, the raw pixels and mapping ASM are directly editable sources.

Object control suppresses ordinary player animation while the controller
selects each pose and requests its complete DMA. A full queue keeps the previous
mapping/frame and retries. Entering/leaving the alternate Sonic mapping invalidates
the ordinary per-player art cache; release restores normal mappings and art.
Tails retains his original mapping and separate-tail animation throughout.

### Mode 1 RAM art

The blue shield, invincibility and normal/lost-ring art is
Nemesis-compressed in ROM. The CD CPU decodes it into Word RAM, then MD copies
the results into its packed work area; see [the decoder boundary](Mega-CD.md#asset-decompression-and-plcs).
`Art_Shield`, `Art_Invincibility` and `Art_Ring` name RAM source addresses.
The first checkpoint-star set uses KosM+ and a separate six-tile
`Art_StarpostStars` RAM source rebuilt by the same level-entry helper.
The editable source art remains available for regeneration. The existing shield
DPLCs, resident-star upload and eight-frame ring uploader use those
addresses without changing frame selection or VRAM banks.
The ordinary ring sheet is the five 16x16 Combine Ring poses from Knuckles'
Chaotix's 32X sprite 35 (frames 0-4), followed by horizontal mirrors of
frames 3, 2 and 1. Its four shades map from source indices D/C/B/A to player
slots 2/3/4/5 (`$006C/$008C/$00AC/$04CE`); source highlight 5 maps to white 6.
The first hardware palette row (index 0) serves ordinary rings, lost rings
their Debug previews and pickup sparkles. Sparkle shades use slots 2/3/5/6;
the rotating special stage reuses the same sparkle art on palette line 2.
The giant ring and its entry flash also share the player row, with their
original eight-frame, 64-tile animation banks preserved.
The original eight-frame, four-tile stride and both ring DMA destinations
remain unchanged. SonLVL reads the same raw ring art.

| RAM source | Size |
| --- | --- |
| `Art_Shield` (blue) | `$360` |
| `Art_Invincibility` | `$400` |
| Effect buffer padding | `$40` |
| `Art_Ring` | `$400` |
| `Art_StarpostStars` | `$C0` |

These are packed below `Main_RAM_Start`; use the current listing for absolute
addresses. `LoadPlayerEffectArt` rebuilds them after level clears/PLCs and before
`InitRingFrame`, including death restarts and scene returns. New shield sources
stream from raw ROM and allocate no additional level RAM. The rotating S1 stage
loads the shared ring RAM source with `LoadRingArt` and uses its private raw
shield atlas; no level effect decompression is needed there. Ring and sparkle
uploads retain the stage's existing VRAM banks and its S1 grid mappings,
with palette line 2 matching the normal orange/white ramp. Decompression runs
outside VBlank.

Keep the editable files in `art/uncompressed/`; SonLVL continues reading the
raw ring. After editing these sources, run
`python build_tools/build_player_effect_art.py`, then use `--check` to verify
the committed packed copies. The old `art/nemesis/Shield.nem` is unrelated
to this dynamic art and is preserved.

## Shared level allocations

These are runtime VRAM lifetimes, not a finalized cartridge-file placement
plan. ROM ordering/banking remains provisional. Add variants to the existing
editable art sheet and mapping family when they belong to the same object;
a new palette variant alone does not justify separate files and PLC entries.


These apply during ordinary level play. Zone-specific terrain/badnik and boss
phases can have different lifetimes; the [special-stage map](Special-stage.md#vram)
is not a source of free level VRAM.

| Bytes, end exclusive | Tile base | Use |
| --- | --- | --- |
| `$0020-$0220` | `$001` | Streamed water surface: 16 tiles immediately after transparent tile zero |
| `$9BA0-$9DE0` | `$4DD` | Diagonal springs, 18 tiles |
| `$9DE0-$9E60` | `$4EF` | Shared static spring support, four tiles |
| `$9E60-$9FE0` | `$4F3` | Vertical springs, 12 tiles |
| `$9FE0-$A160` | `$4FF` | Horizontal springs, 12 tiles |
| `$A160-$A360` | `$50B` | Floor/side spikes, 16 tiles |
| `$A360-$A520` | `$51B` | EHZ/HTZ launcher housing, 14 tiles; reusable in acts without that PLC |
| `$A520-$A820` | `$529` | Resident intact/broken monitor bodies, 24 tiles |
| `$A820-$AA20` | `$541` | Four shared monitor-content DPLC slots, 16 tiles |
| `$AA20-$ABA0` | `$551` | Checkpoint stem and three orbs, 12 tiles |
| `$ABA0-$AC20` | `$55D` | Shared checkpoint-star DPLC slot, four tiles |
| `$AC20-$B020` | `$561` | Auxiliary shield, 32 tiles |
| `$B040-$BC00` | `$582` | Normal/shared fiery explosion art, 94 tiles |
| `$BC00-$BE40` | `$5E0` | Animal bank 1, 18 tiles |
| `$BE40-$C000` | `$5F2` | Animal bank 2, 14 tiles |
| `$C000-$D000` | `$600` | Foreground plane, 64 by 32 entries |
| `$D000-$D400` | `$680` | Sonic body allocation |
| `$D400`, `$D600` | `$6A0`, `$6B0` | Tails body/tail upload bases; see overlap rule below |
| `$D720-$D8A0` | `$6B9` | Ring, lost ring and sparkles |
| `$D8A0-$DD20` | `$6C5` | HUD letters, Debug glyphs and counters, 36 tiles |
| `$DD20-$DEE0` | `$6E9` | Free after the HUD in all modes, 14 tiles |
| `$DEE0-$E000` | `$6F7` | Primary Tails tail DPLC, 9 tiles in mode 5 only, otherwise free |
| `$E000-$F000` | `$700` | Background plane, 64 by 32 entries |
| `$F000-$F380` | `$780` | HScroll table |
| `$F380-$F780` | `$79C` | Primary shield and shared invincibility stars |
| `$F780-$F7C0`, `$F7C0-$F800` | `$7BC`, `$7BE` | Per-player points, two tiles each |
| `$F800-$FA80` | `$7C0` | Hardware sprite table |
| `$FA80-$FC00` | `$7D4` | Life art |
| `$FC00-$FE00`, `$FE00-$10000` | `$7E0`, `$7F0` | Primary/companion dust, splash or countdown |

The finish art forms one contiguous block ending immediately before vertical
springs. This phase replaces retired act-object art and the diagonal spring's
18 tiles plus its four-tile support:

| Finish art | Tiles, inclusive | Count |
| --- | --- | --- |
| Hidden end awards | `$47D-$498` | 28 |
| Streamed signpost | `$499-$4B2` | 26 |
| Giant ring and entry flash | `$4B3-$4F2` | 64 |

Vertical springs begin at `$4F3`; horizontal springs, spikes, monitor bodies
and content slots, shields and HUD keep their ordinary allocations. In
particular, the finish does not suppress or replace monitor art, allowing
later buried-monitor and seamless-act work to retain it. The first nearby
sign queues `PLCKosM_Signpost` for the common `Kospm_Bonus` bank. The
editable master remains `art/uncompressed/Hidden bonus.unc`. Sign portraits
and giant ring/flash frames retain their existing raw streamers. On retreat
the act PLCs restore resident art, including enemy sheets that start below
`$47D` and extend into the bonus bank. Independently streamed sprites such
as [Twin Walker](#twin-walker) must reload their own graphics.

SMZ1's smoke is separate at `$283-$29A`, directly after its terrain. Its
junction art and Act 2's Kemusi bank must retire before the corresponding
finish banks replace them. Earlier/custom awards need their invoking event
to load the finish PLC. Normal act loading restores the full spring atlas.
The allocation image marks the finish ranges as phase overlays, including
the diagonal/support bank's shared use.

`$6E9-$6FF` is a 23-tile (736-byte) gap during ordinary play in modes 0–4.
In Tails & Tails (mode 5), the primary tail DPLC fills `$6F7-$6FF` immediately
before Plane B, leaving `$6E9-$6F6` free (14 tiles, 448 bytes). No common
PLC populates the tail bank.

The former
18-tile monitor gap is allocated to checkpoint stars and the larger auxiliary
shield. The rotating stage has its own allocation; its return reloads the common
level banks. Free space remains specific to each scene's art lifetimes. `$51B-$528` adds fourteen tiles
only in acts without the EHZ/HTZ launcher bank. Blank pixels do not establish
availability: dynamic art and optional resident banks retain ownership.

`build_tools/dump_level_vram.py` captures actual Genesis Plus GX VRAM, its CRAM,
the scene and a labelled atlas using the current listing's allocations.
Translucent filled regions and one exterior outline identify each bank, keeping
the tiles visible without a colored square around every individual tile. Its
manifest inventories phase PLCs which enter reclaimed banks, and it rejects
ordinary act PLCs entering either green gap. Plane/scroll/sprite table bytes
are reserved data and are masked in the atlas. Every other tile uses the selected
snapshot palette line, so terrain or enemy art may appear recolored. See
[Testing](Testing.md#source-and-asset-checks) for the capture command.

Tails body/tail bases are intentionally shared as in S3&K: a body upload can
extend into the tail area. The largest body/tail uploads are 24/nine tiles,
ending before ring tile `$6B9`; they are not independent full banks.

**Check the symbols before allocating around `$B000`.** `ArtTile_Shield_2_End`
is `$581` (`$B020`), not `$580`. Title cards and large boss explosions start at
`ArtTile_Title_Card` / `ArtTile_BossExplosion = $581`; the 84-tile maximum intro
fits before animal art. Do not reuse the former claim that two tiles at `$B000`
are free. Boss/capsule loading deliberately replaces general object art;
see [the EHZ example](Importing-objects.md#arena-and-art-lifetime).

GHZ packs its bridge/scenery/badnik art after its terrain. Newtron uses one
complete 85-tile bank at `$43D-$491`; Chopper follows at `$492-$4B1`. They
use the former Ballhog reservation, clear of the shared spring atlas. Wall caps reuse
terrain tile `$D1`. SMZ's atlas, junction and smoke lifetimes are in
[Levels](Levels.md#scrap-madness).

CPZ2 and every LZ and HPZ act keep the 56 water bubble tiles at `$3B8-$3EF`
(bytes `$7700-$7DFF`), ending immediately before the Eggmobile at `$3F0`.
Mouth bubbles, collectible bubbles and emitters retain the same mappings
through boss entry. Countdown numbers still stream into the owner's dust
bank. LZ3 queues only the hull, exhaust and capsule. The pilot uses its
usual DPLC. The chase uses ordinary fiery explosions, so the animal and
explosion tiles stay resident for the capsule.

HPZ's emerald ends at `$3B1`. Splats uses `$418-$434`, Caterkiller uses
`$435-$444` in HPZ and CPZ Acts 3 and 4, and BBat stays at `$494-$4CD` in HPZ.

LZ's conveyor uses 32 tiles at `$348-$367`, immediately after the flap door.
One 16-tile wheel precedes the normal and spiked platforms, eight tiles each.
Morphing orbs occupy `$368-$36F` and the harpoon uses `$370-$381`.
All wheels share one animation clock and DPLC cache. The first wheel
processed in a game frame services the bank. Animation advances
every four active frames; wheel count does not multiply uploads. Switch reversal
changes the shared clock's direction. The common atomic loader reserves both
possible DMA entries; a full queue preserves the cached art and retries on the
next frame. Level entry invalidates the cache. Its six global bytes replace
the obsolete six-byte conveyor group flags; no extra RAM is allocated.

Edit the four wheel frames in `art/uncompressed/LZ conveyor wheels.unc` and
the two platforms in tiles 16–31 of `art/moduled kosinski/LZ conveyor.unc`.
Run `python build_tools/build_end_art.py` to copy wheel frame zero into the
first 16 resident tiles and pack the 32-tile bank. The raw ROM source trades ROM space
and periodic DMA for reduced VRAM. It uses the ordinary DMA queue, with no
decoder or CD wait in an interrupt.
`mappings/sprite/LZ conveyor.asm` aliases wheel frames 0-3 to one mapping;
frames 4/5 are normal/spiked platforms. Normal builds derive their bounds.
LZ's per-act module lists load the resident bank; another zone must load it too.

## Effects and UI ownership

### Basaran and the Scrap Madness exit

Both compressed sheets are editable in their final player-palette indices.
The build packs them directly. For an S1 reimport start from `PLAYER_FROM_S1`
in `build_tools/sprite_palette.py`. The S2 table assigns different roles to
source slots `4/E/F`.

* `art/moduled kosinski/Enemy Basaran.kospm` maps wing shades `2/3/4/5` to
  `C/B/B/A`. Merging the middle pair keeps the light tip and dark outline.
* `art/nemesis/Boss - Eggman in SBZ2 & FZ.nem` keeps skin in `5/2`, reds in
  `D/E/F` and trim in `4`. Tile 3 uses the Eggpod's brighter profile lenses
  (`B/A`). The laughing frames retain all three lens blues.

### Shared Eggman heads and exhaust

Eggman uses this same complete Sonic 1 pod for every boss unless the owner
explicitly requests an exception. Imported weapon art must reuse the existing
pod, streamed pilot and exhaust instead of bringing a second Eggpod bank.

GHZ and EHZ share the complete Sonic 1
Eggpod: its hull, cockpit, seven head poses and full escape flame. EHZ keeps
Sonic 2's car/wheels/drill. Its pod/cockpit mappings draw the S1 pixels four
pixels higher, while the controller, chassis and collision anchors keep their
original positions. That hides the deeper S1 underside inside the chassis in
both directions; moving the whole boss upward would also move its children. EHZ
sets high VDP sprite priority on the pod, pilot, chassis, wheels, drill and
flame to keep them above foreground flowers. Their existing sprite-queue tiers
still control their order against one another.

The shared editable banks are `art/uncompressed/Old Eggpod.unc` (60 tiles),
`Eggman face.unc` (42 source tiles), `Egg Robo head.unc` (32 source tiles) and
`Boss exhaust.unc` (25). The pod starts at `$3F0`; the exhaust uses `$510-$528`, ending
immediately before monitor art at `$529`.
Both pilots stream into the same **eight-tile buffer at `$42C-$433`**, directly
after the pod. Compared with the former 40 resident Eggman tiles, this saves
**32 VRAM tiles (1 KiB)** and closes the old 19-tile gap before the head bank.
EHZ's 128-tile chassis/drill/wheel bank follows at `$434-$4B3`
(`$8680-$9680`, end exclusive). Its PLC and every child use
`ArtTile_ArtNem_EHZBoss`. Sonic 1's shared 42-tile boss-weapon bank uses the
same start through `ArtTile_Eggman_Weapons`: `$434-$45D`
(`$8680-$8BC0`, end exclusive). GHZ and EHZ load their respective alternative
banks for their arenas. GHZ's chain and ball retain the level's shared art.
The human source atlas grows by two tiles to permit the smaller per-pose
reservation; this is a VRAM saving, with a small increase in compressed ROM art.
The cockpit, face and flame use the primary sprite palette; metal
pieces select the existing second row. Profile lenses retain the selected
`C/B` to `B/A` blue remap. Exposed S1 seat padding uses `4/3/2` in place of
`A/B/C`; both the hull's backrest and cockpit rim change, with the original
shading and shapes preserved.

The front windshield is one independent, transparent 16x16 hardware sprite,
first in every cockpit frame, ahead of the streamed head and rear torso. It
reuses pod tiles `$23-$26` (`$413-$416` in VRAM), retaining every original blue
rim/reflection, white highlight and instrument pixel. Its existing color-zero
openings show the occupant behind it. The embedded glass copies are cropped
out of the rear torso mappings. Both pilots therefore sit behind
the same glass. This follows skdisasm's `Obj_RobotnikShip`/`Obj_RobotnikHead`
composition and `Map_RobotnikShip`, at revision
`73de97c6b55055bcb8089c1d55d006b02136f163`. The existing cockpit SST owns the
glass mapping piece: no extra object slot, DPLC, art bank or VRAM reservation
is needed. All complete pod poses remain within the 12-piece scanline budget.

`mappings/spriteDPLC/Boss heads.asm` is the single cue table: frames 0-6 are
Eggman, 7-10 EggRobo. Eggman's poses upload 5, 5, 6, 6, 8, 7 and 8 tiles;
EggRobo's four 32x16 poses each upload eight. Separate grids for the moustache
tips preserve every original face pixel. The burnt pose needs five head pieces,
but their staggered heights keep the complete pod within its existing
12-piece scanline allowance. Unchanged frames enqueue no art.

`BossFace_Init` decodes the selected character's compressed source through the
existing CD codec into its own persistent MD RAM bank on first use in a level.
The two sources occupy 2,368 bytes plus a ready byte and alignment; neither
source is overwritten while a DMA can reference it. `Load_DynamicPLC` reserves
the complete cue before queuing its runs. A full queue keeps the last complete
mapping and retries the desired pose. A separate desired-frame byte preserves
animation state while the displayed frame remains valid for the deferred
sprite-queue consumer; before the first accepted upload, the
cockpit child stays hidden. The eight VRAM tiles support one active boss pilot
per arena, as in the current layouts. Simultaneous independently animated pilots
would need separate VRAM reservations.

Placement subtype bit 0 selects Eggman (0) or EggRobo (1) for both GHZ and EHZ.
Existing encounters retain Eggman. EggRobo's head comes from skdisasm
`73de97c6b55055bcb8089c1d55d006b02136f163`,
`General/Sprites/Egg Robo/Egg Robo Head.kosm` and its matching head mappings.
The import applies `sprite_palette.PLAYER_FROM_SK`, retains the original
horizontal origin at `-16`, and lowers the head four pixels to `(-16,-24)`.
Every helmet and jaw remains source-exact through its black lower outline:
upper idle, hurt and defeated poses retain twelve rows; the lowered idle pose
retains thirteen. Only S3's shirt fragment below that contour is cleared, so
the existing S1 torso supplies the collar and its yellow triangle below the
jaw. The head therefore joins the torso inside the cockpit, leaving the orange
backrest behind it. EHZ applies its existing four-pixel upward mapping offset
to glass, head and torso together.

`python build_tools/build_end_art.py` packs the editable banks. It keeps an
existing archive when it decodes to the same bytes and is no larger than
the new encoding. The explicit
`build_boss_shared_art.py --rom PRE_DPLC_ROM --listing PRE_DPLC_LISTING --write`
migration accepts pre-sharing revision `21c233e` or the split-bank revision
`c13db77`, then emits both cockpit mappings and the shared DPLCs. Add
`--skdisasm PATH` to re-import EggRobo; otherwise it reads the editable local
head source. This explicit migration removes the source shirt fragment and
splits the glass.
Declared allocation boundaries are checked before writing. After editing the
shared `.unc` files, run `build_end_art.py` before rebuilding; normal builds do
not re-import old art.

The retired S2 cockpit/rotor files, their mappings and the old full S1 bank
have been removed. The migration emits only the shared S1 hull/head banks
and their mappings. EHZ's drawing offset references the same tiles as GHZ.
The original pre-split source remains available through Git history.
Final Zone keeps its separate piston assembly and damaged cockpit as moduled
Kosinski+ banks, `Kospm_FzBoss` and `Kospm_FzEggman`. They are reserved for the
planned fight and have no active load cue. The damaged cockpit archive is
already converted to the current player palette in tiles `$20-$39` for both
poses; its old `$3/$4/$F` indices became `$4/$F/$A`. The legs and lower metal
retain their existing line-two indices. The obsolete Nemesis source and
one-time conversion helper are retired; retain the authored Kosinski+ bank.

Both bosses share the expression selectors and exhaust scripts. Eggman retains
his existing scripts. EggRobo uses its two idle frames for normal/laugh, holds
its hurt frame during a hit and holds its broken head from defeat through escape.
In GHZ, S1's hit/normal
animation plays during explosions, the burnt frame during recovery, and the
panic animation during getaway. In EHZ, Eggman holds the burnt frame from
the final hit through the unpowered hop. Ignition starts his panic animation.
EHZ retains one exhaust
SST through approach, driving and escape; there is no rotor or reload
allocation. Its nozzle is at mirrored X=34, Y=-4. Entry uses the small flame
on a straight diagonal, which stops at docking. After defeat it detaches from
the chassis and rises 48 pixels with the flame off, leaving 16 pixels between
its visible underside and the chassis top. It then ignites S1's
startup flare and leaves at four pixels right and a quarter pixel up per
update. The large flare plays once before the small flame loop.

Child words `BossChild_OffsetX/Y` at `$30/$32` hold attachment offsets; X mirrors
with the parent. Face children additionally keep their last queued / desired
frame bytes at `$2E/$2F`, source long at `$34` and animation-table long at `$40`. These do not
overlap the parent long at `$38`. Each caller validates its parent's code and main routine.
The arena stays in level mode through escape and the real capsule. See
[the import guide](Importing-objects.md#arena-and-art-lifetime) for live ranges.

### Prepared Sonic 2 boss weapons

CPZ2 loads its weapon bank, pod, capsule and exhaust on arena entry.
ARZ, CNZ, MCZ and MTZ have prepared art and mappings only. The alternative
weapon banks start at `ArtTile_BossWeapons = $434` (`$8680`), immediately after
the shared head buffer. The capsule starts at `$4BB` (`$9760`) and ends
at `$50F`; shared exhaust follows at `$510-$528`. Monitor bodies and all four
content slots remain at `$529-$550` through the fight, capsule and results.

| Boss | Source tiles | Prepared resident tiles | Last tile / VRAM start | Capsule clearance, tiles |
| --- | ---: | ---: | --- | ---: |
| EHZ, current baseline | 128 | 128 | `$4B3 / $9660` | 7 |
| CPZ | 111 | 109 | `$4A0 / $9400` | 26 |
| ARZ | 166 | 147 | `$4C6 / $98C0` | -12 |
| CNZ | 133 | 119 | `$4AA / $9540` | 16 |
| MCZ | 204 | 105 | `$49C / $9380` | 30 |
| MTZ | 124 | 110 | `$4A1 / $9420` | 25 |

The last-tile column gives its starting byte, not the end-exclusive boundary.
Negative clearance means a phase overlap: ARZ extends twelve tiles into the
default capsule destination. Its future controller must retire that weapon
before loading the capsule, or choose its own arena allocation. All prepared
banks fit below the shared exhaust. Large/custom bosses may select other
layouts while retaining monitor art; these are default allocations.
The table counts weapons alone. CPZ2 also loads sixteen smoke tiles at
`$4A1-$4B0` during arena entry, leaving ten tiles free before the capsule.
MCZ's eight falling-rock tiles still need an allocation.

MCZ's 105-tile reservation is 47 static tiles plus **two independent 29-tile
drill buffers**: static `$434-$462`, drill A `$463-$47F`, drill B `$480-$49C`.
Its immutable 130-tile drill source uses plain Kosinski+ in
`art/kosinski/MCZ boss drills.kosp`; the other prepared banks use moduled
Kosinski+. The single `mappings/spriteDPLC/MCZ boss drills.asm` cue family uses
`Load_DynamicPLC`. A later controller must decode the source outside VBlank,
retain it while DMA is pending, and maintain a separate cached/displayed phase
for each drill. Queue rejection must retain the last complete mapping. No drill
runtime or new persistent RAM reservation is implemented here.

CNZ's intact party-mobile shell encloses the shared S1 Eggmobile below its
cockpit. The decorative top mast is removed completely, leaving the original
21-frame mapping family with no appended topper frame. Frame 1 contains the
opaque shell, including the complete neon band; no hull-shaped cutout is used.
The shell, both claw families and attached discharge frames have a baked
four-pixel upward mapping shift (`CNZBoss_BodyOffsetY = -4`). A future controller
must not apply that shift again to their SST positions. Projectile frames
18-20 retain their original centers.

Draw near claw, shell, shared cockpit/pilot, shared Eggmobile hull, then far
claw, from front to back. Mirror the complete group together. The opaque shell
covers every lower-hull pixel, while the pilot remains visible inside it.
The 119-tile bank fits one 4 KiB module without duplicate pod tiles or new
palette slots. Normal builds only repack the editable raw bank; the assembled
preview uses temporary sprite fixtures. The future controller must shatter the
party-mobile shell on defeat and let Eggman escape in the intact shared pod,
as in S3&K. That controller and defeat sequence remain unimplemented.

`build_tools/import_s2_boss_weapons.py --source S2_PATH --skdisasm SK_PATH --write` explicitly
reimports from sonicretro/s2disasm revision
`4c5dc02b3eea186c3f80a020447b206343f30c0a`; `--check` verifies reproduction.
After importing, the `.unc` banks and mapping ASM are editable. Ordinary builds
only repack art through `build_end_art.py`; they do not rerun the optimizer.
Packing reuses matching/flipped tile blocks and trims blank borders, allowing
at most two extra mapping pieces per frame, one extra sprite per scanline and
no increase in sprite width on any scanline. Remaining blank tiles can preserve
cheaper sprite arrangements. This is a bounded packing search, not a proof of
the smallest possible atlas.

Sky Sanctuary's alternative was checked against skdisasm revision
`73de97c6b55055bcb8089c1d55d006b02136f163`,
`Levels/SSZ/KosinskiM Art/MTZ Orbs.kosm` and its matching mappings. Its raw
117-tile sheet omits six tiles of S2's laser-cannon fittings; its orbs occupy
37 tiles instead of 40, while its changed balloon stages use 63 instead of
61. The prepared bank uses S&K's six egg/orb poses, while retaining S2's balloon
shapes, laser and cannon parts. S&K frames 0-5 replace S2 frame IDs 3-8 in
animation-role order; the distant pose becomes the S&K 16x24 egg. Only the
first 37 source tiles are eligible, so no S&K balloon or pod art is imported.
The hybrid bank uses 110 tiles, two more than the earlier S2-only packing,
with two fewer mapping pieces across its frame family. Cosmetic changes to
bring S2's balloons closer to the universal pod remain later artwork work.
With the same bounded packer, isolated S2/S&K component costs are 29/31 tiles
for orbs, 4/6 for lasers and 9/9 for bursts. S&K's laser is 48 rather than 64
pixels wide; two of its orb-deformation frames need one fewer mapping piece.
These component counts are separate packing comparisons, not additive bank
totals. The prepared S2 bank already uses symmetry and repeated-block reuse.

Primary-palette weapon pieces translate Sonic 2's color roles into the current
player palette, including its three-blue ramp. `palette/* Boss Weapons.bin`
stores prepared rows 1-3. Every prepared boss uses EHZ's human line 2 (hardware
palette 1) for metal, following the [shared slot contract](#palette-adaptation).
S2's extra gray moves A to C, yellows C/D/5 move to D/E/F, and displaced
source E/F colors move to A/5. Both pixels and palette entries are converted;
opaque source blacks reuse slot 1 (`$222`). MTZ's S&K egg shades
`$CAA/$A88/$866/$644` map to those same four gray slots; white and near-black
use 6/1. Their yellow/teal deformation colors use the shared D/E/F ramp.

CPZ weapons and smoke use the live level's P1 slot 5 for `$A88`. Slot C
is red in CPZ. `Pal_CPZBossWeapons` aliases `Pal_CPZ` and the old standalone
palette is only a reference. Chemical frames 4-9 and 16-27
use only indices 0/8, so their alternate line-4 palette and cycles stay intact.
CNZ's three cycle tables retain their source colors: cycle 1 keeps slots 2-4,
while cycles 2/3 move from E/F to A/5. `CNZBoss_Cycle2PaletteOffset` and
`CNZBoss_Cycle3PaletteOffset` expose those future destinations as byte offsets
from `v_palette`; the yellow ramp remains fixed. Arena-specific palette merging and
cycle code remain deferred; no active level palette is changed by this
preparation.

### Boss explosions

GHZ and EHZ share Sonic 2 final's seven-frame fiery boss explosion through
both boss PLCs at `ArtTile_BossExplosion = $581`. Its 100 tiles occupy
`$B020-$BCA0`, replacing ordinary explosion art and the first five tiles of
animal bank 1 during the fight. Keep that bank live until every burst finishes.
GHZ reloads ordinary explosions and animals during recovery. EHZ waits until
the pod ignites at the top of its rise, after the last burst has finished. GHZ's bursts use low VDP plane
priority, matching its pod, so opaque high-priority foreground waterfall pixels
cover them. Their earlier sprite queue tier keeps bursts over both the hull
and Eggman's head. Other emitters retain high VDP priority. The controller supplies
the visual's `obGfx`; plane priority and sprite queue order are separate. The parent SST
contract is in [Objects](Objects.md#ghz-boss-and-boss-explosions).

`art/uncompressed/Large explosion.unc` is the editable pixel source;
run `python build_tools/build_end_art.py` to regenerate its moduled Kosinski+
archive and the other resident end-of-act banks from their editable `.unc`
sources. Every ROM include retains `even`, including odd-length archives.
The art and `mappings/sprite/Boss Explosion.asm` retain the Sonic 2 final import
from s2disasm `15e9fd52a65318bec3d5e746ce48dba6db6910db`. The seven mapping
frames last 2, 2, 3, 3, 3, 4 and 4 game frames: S3&K's 21-tick lifetime fitted
to the S2 sequence. Ordinary bomb, enemy and capsule explosions retain their
separate art/timing.

The optional advancing wall loads `PLC_ExplosionWall`: the same large art plus
`Kospm_Explosion` relocated to `ArtTile_ExplosionWall_Small = ArtTile_Eggman`
(`$8000-$8BC0`, 94 tiles). This is an alias of inactive ship space, not a new
permanent reservation. Its normal bursts use `Map_Explosion` without animals,
with S3&K's short first frame and high-priority flag. This lets both sizes
coexist despite the ordinary default bank overlapping the large effect.
The invoking level must keep both wall banks free of other users until all
visuals finish, then restore any art it needs. No act currently invokes the wall.

### Player effects and UI

Both eight-star trails share 32 resident tiles at `$F380`. Their gray ramp
uses the shared palette, while each player owns independent animation/lifetime.
The primary has a reserved SST; companion stars allocate one dynamic SST and
retry while needed. [Objects](Objects.md#composites-and-other-records) defines
packed records and all physical-bank cache offsets.

All shield kinds share the same two 32-tile banks (`$79C-$7BB` and `$561-$580`).
Primary uses `$F380`, companion `$AC20`; during either player's invincibility,
the visible other shield uses auxiliary and the primary holds the shared stars.
The physical cache follows the bank, independent of which actor currently uses it.

S3&K's original fire-dash frame 11 uploads 33 tiles; the wide bubble rebound
frame 12 uses 36. The import compacts fire to 21 tiles with four original pieces,
and bubble to 32 tiles/five pieces by omitting transparent rectangles. Both use
two DMA runs. Offline pixel comparison proves the complete poses are identical.
The old unused 36-tile bubble source is removed. Lightning's five spark tiles
fit at local 27-31; ordinary lightning poses stay below that. A kind change
reserves the body and spark uploads together before admitting either.

| Physical cache byte | Meaning |
| --- | --- |
| `0` | Empty |
| `1-4` | Blue frame plus `PlayerEffects_ShieldFrameBias` |
| `$10-$27` | Fire kind plus frame |
| `$30-$47` | Lightning kind plus frame, including resident sparks |
| `$50-$5C` | Bubble kind plus frame |
| `$60-$67` | Insta-Shield kind plus frame |
| `$80` | Resident shared invincibility |
| `$FE` / `$FF` | Game Over reservation / invalid |

Retirement retains these caches and the points metadata sharing each SST.
Game/Time Over protects the primary bank. Source/frame changes and complete-frame
DMA refusal retry correctly; sparks do not draw from a bank awaiting a different
kind. Ordinary-level and stage entry clear SSTs before selecting their respective
source pixels. Act clear preserves the live shield banks.

`import_elemental_shields.py --source /path/to/skdisasm` imports from revision
`5ce792968973cdf6a5b4858a01d28af9d9f151b7`; `--check` compares without writing.
Editable sheets live in `art/uncompressed/`, mappings/DPLCs/animations in the
existing sprite folders. All four sheets and sparks apply `PLAYER_FROM_SK`.
They stream raw ROM like player art: no pickup-time decode, source eviction or
four extra RAM sheets. Measured raw / aligned KosM+ / aligned Nemesis sizes are:

| Kind | Raw | KosM+ | Nemesis |
| --- | ---: | ---: | ---: |
| Insta-Shield | 1664 | 854 | 696 |
| Fire | 8608 | 2860 | 2790 |
| Lightning including sparks | 4320 | 1904 | 1590 |
| Bubble, compact rebound | 4288 | 1220 | 1056 |

The seven original S3&K pickup/action SFX retain editable source files and append
to `sound/SFX/SFX.ini`; existing IDs stay stable. The rotating stage uses
`build_special_sonic_art.py`'s one private-palette shield atlas, sharing every
mapping/DPLC/animation. See [carried shields](Special-stage.md#carried-shields).

`art/nemesis/Game Over.nem` is the editable 34-tile GAME/TIME/OVER sheet.
It takes over the primary effect and points banks for the Over screen.
Both OVER mappings share the same V quartet (tiles 24-27). Its white/blue
lettering uses slots `6/A/B/C`; the edge uses dark blue `C`, never red `F`.

Each player has one visible points popup, with at most two uploaded tiles.
A new award replaces that player's predecessor only after the complete upload
fits. The predecessor gets an empty frame until retirement, preventing queued
sprites from reusing another award's SST. Primary Tails uses the primary bank.

The water surface shares one 16-tile bank/cache between its two reserved objects.
Gameplay uploads an eight-tile phase; paused display needs two phases (16 tiles).
A failed queue reservation retries the full phase. Dust, splash and countdown
share the separate per-player banks shown above and cache both art kind and frame.
A live splash takes precedence; numbers have their own screen-space draw path.
Resident bubble art is separate. See [player behavior](Players-and-effects.md#water-and-shared-effects).

Title cards stream scene glyphs at tile `$581`. Results begin at that same
tile with nine time/ring bonus digit tiles (`ArtTile_Bonuses`: five time,
four ring), then stream glyphs at `$58A` (`ArtTile_Results_Card`). Normal results
use at most 70 glyph tiles and stay below animal bank 1; special results use
at most 90 and
have no live level animals. Both shield banks remain disjoint from the complete
results allocation. The generator checks these lifetimes at assembly time.
Scene DPLCs avoid loading the whole raw font. `Pal_TitleCardYellow` must
immediately follow `Pal_SonicTails`: the title-card loader copies them as one
two-line palette. Assembly and the native palette-loader check guard that pair. `build_card_art.py` owns their mappings/DPLCs, including
act 4, V/W and the wide W metrics. Its `act_four()` draws the digit into the
existing six-tile (16x24) slot. Small results markers preserve the blue fill
and dark-blue edge from `Title Cards Base.unc`, with the outer black pixels
removed. Both screens share that treatment and the tightened final S in BONUS.
Special results use the aligned palette contract below. Every heading block
is centered on the regular oval at screen `(160,60)`. Single-line SPECIAL
STAGE and CHARACTER GOT THEM ALL start at Y=52; the partial-success and
Super-announcement two-line blocks start at Y=40/64, with eight clear pixels
between their 16-pixel rows. The oval's bottom stays clear of the emerald grid.
The all-seven heading has two independent groups: CHARACTER GOT enters from
the left, THEM ALL from the right. One offset brings both to their assembled
positions together.
The ring-bonus controller waits for the completed tally, then pauses for
120 updates. If a Continue was earned, it plays that celebration for 270
updates before starting the heading departure. This follows the S3&K
post-tally sequence in `sonic3k.asm` (`loc_2E4C4` through `loc_2E5E0`) at
`73de97c6b55055bcb8089c1d55d006b02136f163`. The groups leave towards their
respective sides. The shared displacement grows by one plus a quarter of its
current value per update, rounded down. The longer KNUCKLES GOT group requires
`$C0` pixels of clearance, the others `$A0`. CHARACTER CAN NOW BE enters from
the left and SUPER CHARACTER from the right. Both entries start `$120` pixels
from center and close by one plus an eighth of the remaining distance per update.
Their rows are Y=40/64, centering the complete two-line message on the same
stationary oval. The new announcement gets 240 updates from spawning before
the results can exit, matching S3&K. The extra right group uses reserved slot
21 (`v_bsresright`), shared with inactive normal results; the five existing
bonus-result slots keep
their roles. The left owner controls both groups' positions and mapping frames.
Both groups use piece clipping to prevent VDP X wrapping at the screen edges.
Both messages share the resident all-seven bank, so the change needs no upload.
This is the announcement UI; Super transformation gameplay remains unfinished.
CONTINUE pulls its INUE mapping pieces two pixels left, leaving one clear pixel
between T and I. The existing shared glyph art and 18-tile word bank stay in use.

Normal and special results share `Card_InitResultSprite`, an eight-byte-record
constructor adapted from S3&K's `sub_2E802`. Their editable configuration tables
and classic movement remain in the owning object files. Title cards already
use table-driven initialization and per-scene DPLCs; they keep those compact
scene banks rather than S2/S3's larger title-card artwork. The normal tally
already combines both bonus deltas into one score update, as S3&K does.

Finishing at any frame displaying exactly 9:59 awards 100,000 time-bonus
points, following `Obj_LevelResultsInit` in skdisasm
`73de97c6b55055bcb8089c1d55d006b02136f163`. Other finish times retain this
project's existing bonus table. The counter holds 10,000 ten-point units;
its fifth streamed digit plus the resident trailing zero display all six
figures. The ordinary tally awards the full amount, including score lives.
`build_signpost_art.py` owns the streamed signpost and delegates monitor
generation to `build_monitor_art.py`. Its 26-tile buffer at `$499-$4B2`
sits between the common hidden-award bank and the giant ring/flash buffer;
see the [finish allocation](#shared-level-allocations). The constructor queues
the finish PLC once on approach, while animation frames still use raw DPLCs.
The giant ring similarly streams its current raw frame at `$4B3-$4F2`.
Their full atlases are not resident PLC requests. The ring replaces diagonal
spring/support art; vertical/horizontal springs, monitors, SMZ smoke and HUD
remain independent. No global sign-art flag or monitor suppression exists.
The finish trigger locks the camera at the crossing. Normal level PLCs replace
the finish art and restore the diagonal springs on the next load.
HUD score uses ten-point units, with maximum display 9,999,990.

Signpost frame `$06` uses Mecha Sonic's original head and upper body in skdisasm
`73de97c6b55055bcb8089c1d55d006b02136f163`, main body frame `$00`.
`art/uncompressed/Mecha Sonic signpost.unc` is the editable 40×32 portrait.
The source crop is X `-12..27`, Y `-32..-5`, including the shoulders.
Place the crop three pixels below the canvas top,
then flip it horizontally to face right. The original pixels, dimensions
are preserved; palette indices follow the shared slot remap. The portrait sits four pixels left and
two pixels above the panel centre to balance the face against its back spines.
The body ends at panel Y `12`, immediately above the lower rim at Y `13`.
`palette/Mecha Sonic.bin` retains the original colors in remapped slots.
The generator fills the existing Eggman panel with Mecha palette slot `$5`
(`$004`) and reconstructs the metallic rim where his moustache cut into it,
then appends that
panel and the head to `Signpost extra.unc`, and rebuilds the packed/editor art,
mappings and DPLCs. Four portrait rectangles omit the five transparent tiles;
the board's inner columns share their lower three tiles. The frame uses
26 resident tiles and 13 hardware sprites, within the existing 26-tile
buffer; no VRAM allocation moves.

The portrait and red board select palette line two (attribute `$2000`);
only the post retains the primary line. The board's red uses Mecha's native
slot `$5`; its rim is adapted to his white/blue-gray metal ramp. No temporary
palette override or extra tiles are needed. Event code can load
`palid_MechaSonic` with `PalLoad2`, then select signpost animation 5 (`.mecha`).
The event owns that line's lifetime and any restoration; ordinary signposts
do not replace a level palette or select this portrait automatically.

The generator also rebuilds the checkerboard/compressed turning panels from
the current finished portraits and the original S3&K gray rim. Sonic uses
frames `$03/$05`; Tails has `$07/$08`; Mecha has `$09/$0A`. Tails's placed and
falling animations use his own pair, and the trap uses only Eggman/Mecha.
No Sonic face is sampled into either of those characters' intermediates.
Mecha's intermediate is 24 pixels wide, with a separate line-two overlay;
the other two keep the original 32-pixel turning silhouette. All eleven
signpost frames fit the existing 26-tile bank. `Signpost.kospm` is the packed
SonLVL archive; the live frame DPLCs read the raw sources directly. Compressing
those runtime sources would require stable decoded RAM across frame uploads.
The trap's thirteen debris
frames reference the same loaded bust tiles, retiring before the reward
sign reuses that bank.

### Tails player art order (Experimental)

The full-size body banks and live frame tables follow Sonic's standing-first
layout: `$00` is blank, `$01` stands, walk `$0D-$2C`, run `$2D-$3C`, roll
`$3D-$3F`, spindash `$40-$42`, push `$43-$46`, and duck `$47`. Tails has fewer
roll/spindash frames than Sonic; his tumble poses occupy `$62-$6D`.
`build_tools/reorder_tails_assets.py --skdisasm /path/to/skdisasm --write` uses
pinned skdisasm `73de97c6b55055bcb8089c1d55d006b02136f163` to reproduce both
body banks and the live cues. The redundant lowered slide aliases (old
`$CF/$D0`, upstream `$CB/$CC`) have been removed; the 249 live body frames
retain both airborne-aligned slide poses `$48/$49`. The extra bank begins at
`$CF` and miniature flight uses `$EC-$F3`. All 3,187 source tiles remain,
including art outside current DPLC references, for future source mappings.
The miniature converter applies the same compact body-frame permutation to
its packed tables. The separate tail bank also starts with its
idle swish: blank `$00`, swish `$01-$05`, directional roll `$06-$15`, spindash
`$16-$19`, skid `$1A-$1D`, push `$1E-$21`, flight `$22-$23`, hanging `$24-$27`.
All 45 entries and 139 source tiles remain. The sixteen rolling poses retain
four consecutive four-frame angle groups; the stage and miniature tables
use the same indices. Shared cues are stored once.
Animation IDs and commands retain their previous meaning. Tumble, pushing,
hanging and bonus-stage Debug consumers use the reordered frame IDs.

### Knuckles player assets (Experimental)

`build_tools/reorder_knuckles_assets.py --skdisasm /path/to/skdisasm --write`
reproduces Knuckles' art, mappings, DPLCs and `animations/Knuckles.asm` from
sonicretro/skdisasm at `73de97c6b55055bcb8089c1d55d006b02136f163`.
Frame `$00` is blank and `$01` is the standing pose (original `$56`), with
its tiles at source offset zero. Walk `$0D-$2C`, run `$2D-$3C`, roll
`$3D-$41`, spindash `$42-$47`, push `$48-$4B` and duck `$4C-$4D`
follow Sonic's corresponding frame groups. The remaining character-specific
poses follow the explicit source-ID ordering in the importer; `OLD_TO_NEW`
maps all 251 source poses to their display IDs. Identical mapping records
and DPLC runs share offsets. The art still contains all 4,092 source tiles
and the maximum upload is 29 tiles in the 32-tile primary bank.

Object 01 uses `$78–$7D` for left-facing climbs and `$89, $A1, $FB–$FE`
for right-facing climbs. The importer checks that the original `$89` and
`$A1` match `$88` and `$01` respectively before reusing those two slots.
The player writes the frame IDs directly. Keep `$FC–$FE` out of animation
scripts as frame operands and reserve `$FF` for DPLC cache invalidation.

Both directions share each pose's tiles. Full-size mappings shift right
by one pixel on the right wall. Miniature mappings shift by −2 on the
right wall and −3 before mirroring on the left wall. The VDP mirrors
a pixel at X to `-X-1`, so the latter moves the grip three pixels right.
The miniature overhead grips keep their separate mapping origins.

`LoadSonicDynPLC_Frame` selects the source using `character_id` and the current
mapping. The level, miniature and maze profiles all use the same pose IDs.
A size change invalidates the primary cache even if the next frame ID matches.
The overhead-surface grip starts at `$E8`; Tails carries full-size Knuckles
using the remapped S&K `$62/$DE/$DF` sequence (center first). The miniature
carry keeps its `$E8-$EA` fallback. The MMZ revolving door uses `$F1-$F3`
on the front turn and `$F9-$F7` in descending order on the back turn.
The [reference player](S3K-player-reference.md) retains native S3&K IDs.

### Mecha Sonic standard fight

`import_mecha_sonic.py --source /path/to/skdisasm --extra-raw /path/to/decoded/Mecha_Sonic_Extra.unc`
imports all 22 original body frames plus the open-core standing variant `$16`,
converts the original DPLCs to `Load_DynamicPLC`,
and retains the eight standard effect mapping entries plus the released laser
frames `$0D`, `$16`, `$0C`, `$19` (local frames 8-11, with shared blank frame 0).
The decoded extra source is the pinned `Mecha Sonic Extra Art.kosm`; its first
22 tiles serve jets/electric sparks. Original tiles `$5A-$6D` and `$77-$8A`
are appended as local tiles 22-61; `$19` mirrors `$0C` without duplicate art. Raw body/effect art
and mappings remain directly editable. Resident effects use moduled Kosinski+;
the body remains raw ROM data for frame-by-frame DPLC DMA. Frame `$16` uses
frame `$00`'s exact mappings and foot baseline, four patched tiles from the
open-port region of frame `$14` shifted down six pixels, and the original
standing tiles for all remaining pixels. It fits the same 39-tile buffer. The original
Main/Flash palettes retain source colors in remapped slots; hit/defeat offsets follow them. Mecha sounds retain their source data.

During the SMZ2 fight, Mecha reuses the shared boss workspace at `$3F0`:
`$3F0-$416` is its 39-tile streamed body, and `$417-$454` holds the 62 resident
effect tiles. This replaces an inactive
portion of the SMZ object atlas after the last hazards have left the window.
The boss-explosion PLC uses the existing `$581` bank; player/effect, signpost,
terrain, HUD and plane allocations are preserved. The body caches a frame
only after its complete DMA is queued and hides/retries on backpressure.
Palette line two stays with Mecha until the next level loads. After defeat
`PLC_EggmanSBZ2` reuses idle machinery slots for the existing Eggman art at
`$2B9-$348` and the switch at `$349-$350` on palette line zero. The original
button bank is under Mecha's body. The floor and fragments reuse the intact
32×32 vanishing platform tile set at `$3C3-$3D2` (VanP frame 0).
The entry dash uses floor radius `$1F`: frame 2 has the same 32-pixel foot
baseline as the standing frames, despite its shorter upper silhouette.

### HUD pattern cues

`HudUpdate` runs after `ProcessDMAQueue`. It writes the selected tiles directly
to the VDP during the same interrupt. In `mappings/spriteDPLC/HUD.asm`,
each one-byte cue selects an 8×8 pattern by its pointer's byte offset in
`DPLC_HUD_Glyphs`. `$80` clears a cell. `$FF` marks an invalid cache entry in RAM.
`DPLC_HUD_Pairs` contains two cues per value from 00 to 99, tens first.

`HUD_Base` seeds the score, clock and ring cells from `DPLC_HUD_Base`.
It invalidates both bonus fields, the Debug rows and the sprite count.
The 36-byte cache mirrors the shared layout. The last seven coordinate
cells overlap the score, so Debug exit runs `HUD_Base` before restoring
the live counters. Placement streams each coordinate row once and then
writes only changed nibbles. It hides the fraction and displays the sprite
count in place of seconds. See [Debug](Objects.md#debug) for the clock rules.

Score, rings and bonuses use named entries into `HUD_DrawDecimal`.
High digits select glyphs directly. The last two use `DPLC_HUD_Pairs`.
A changed cell gets one tile, including a blank when a counter shrinks.
A ring spill can therefore refill in the same update without clearing
the entire field first. The life counter displays at most 99 without
changing the life count in RAM.

`HUD_TickClock` advances one 60-tick game second on both NTSC and PAL.
`DPLC_HUD_Frames` converts frames 0–59 to `M:SS.CC` hundredths using
`floor(frame * 100 / 60)`. Only the final tick displays `9:59.99`.
`HUD_UpdateFraction` writes one tile on 50 ticks and two on nine ticks.
On rollover, `HUD_UpdateSecond` writes the two hundredths, the seconds
units and any changed higher digits. That gives 71 tiles (2,272 bytes)
in an ordinary second, 72 at a ten-second boundary and 73 at a new minute.
An explicit `HUD_Time` refresh redraws all five digits without advancing.

The HUD uses the level-select font in `art/kosinski/level/Menu Font.unc`.
Run `build_hud_art.py`, `build_card_art.py` and `build_special_results_art.py`
in that order after updating the raw and compressed menu font.
`Art_HUD` packs `0123456789ABCDEF:.` once for the timer, Debug, score, rings,
lives and result counters. The legacy error handler keeps its own `Art_Text`.
Counters retain gray slots `$6–$9`. Only the caption copies remap `$7–$9`
to `$D–$F`, preserving white highlights and dark outlines. Palette line 2
gives gold lettering and line 1 gives the red TIME warning.
HUD counters (including Debug and both life digits) select palette line 1
(hardware palette 0), independently of the gold labels. The life name strip
splits its two numeric cells into separate sprites so Mecha Sonic's line 2
palette replacement cannot recolor them.

SCORE, TIME and RINGS now use a common counter origin at screen X=64,
48 pixels from the labels. Placement keeps all five SCORE letters and
places both coordinate rows at that same X. The coordinate tiles overlay
the score bank. Exiting placement restores the regular counters.
Ten unique `SCORTIMENG` letters, nine Debug
tiles and seventeen counter cells occupy 36 tiles. The seven score cells
start at `$6D8`, the seven timer cells at `$6DF` and the three ring cells
at `$6E6`. The life portrait and name strip keep their original cells.
`build_hud_art.py` also owns `obj21.asm` and the four-tile BONU label in
`SS Results Labels.unc`. Both results
screens share the resident SCORE/TIME/RINGS letters, use the nine bonus digit
tiles described above, and select their own glyph/marker banks. Large title/result headings
retain their separate card font. The special-results ring copy and animation
are removed; rotating-stage rings reuse the normal ring and sparkle sources.

## Palette adaptation

Runtime player art uses `palette/SonicAndTails.bin`, also used by Flex and
SonLVL. Slots 2–5 are orange/skin, 6–9 white through
dark gray, A–C blue, D–F red. The second level row aligns its gray and D–F yellow
ramps; other slots are per-act enemy colors. S&K indices map to
`0 6 A B C F D E 4 3 5 2 7 8 9 1`. `sprite_palette.py` owns offline import
conversions; editable runtime art already uses the new slots. No runtime pixel
conversion is performed. Keep every compressed archive followed by `even`.

These zero-based positions are universal unless the owner explicitly approves
a level-specific exception. Red/yellow variants use the same D-F positions on
their selected palette line. Human line 2 (hardware palette 1) keeps:

| Slot | Fixed role / color |
| --- | --- |
| 1 | Black, `$222` |
| 6 | White, `$EEE` |
| 7, 8, 9 | Grays, `$ECC`, `$CAA`, `$866` |
| D, E, F | Yellows, `$0EE`, `$088`, `$044` |
| C, optional | Fourth gray, `EHZBoss_MetalColor` (`$A88`) |

Other colors and cycling effects must fit the remaining slots. Move their
pixels and cycle destinations together; do not displace a shared ramp.
The rotating stage results generator preserves its own blue and red player ramps
so changes to the level palette can be made independently.

### Miniature player art

`build_tools/build_mini_player_art.py` packs all three supplied character
crops into miniature mappings and DPLCs, including the separate tail poses.
The converter assigns the shared palette roles and reuses overlapping tile
runs. Each bank keeps the ordinary player frame IDs and reuses that player’s
VRAM destination. Miniature and full-size players can appear simultaneously.
Mini Knuckles reuses the full-size frame numbers for gliding, sliding, wall
movement, pull-ups, recoil and the revolving door. The supplied sheet lacks
a separate overhead grip, so those IDs use hands-up climbing poses.
The [revolving door](Objects.md#collision-path-switches-and-doors) uses
foot-aligned twirl poses. Mini Tails’s door cells are assigned before frame
reordering. Source IDs `$F6–$FA` become `$F4–$F8` at runtime, clear of flight.

Grounded poses carry an explicit foot radius in the converter: ten pixels for
the miniature standing/charging body and eight for the ball. It anchors the
opaque pixels before rotating slope poses; airborne poses retain their authored
center. Tails's five flight scripts use body frames `$EC-$F3`, including the
two rotor, two carrying and four tired poses. The separate tail's `$22/$23`
frames remain blank because these body poses already contain the rotor.
Normal animation IDs and the existing body/tail VRAM allocations are retained.

| Reference | PC sheet | Original crop, left/top/right/bottom (end exclusive) |
| --- | --- | --- |
| `Mania Mini Sonic.png` | [Sonic, sheet 95304](https://www.spriters-resource.com/pc_computer/sonicmania/asset/95304/) | `0,2057,1128,2304` |
| `Mania Mini Tails.png` | [Tails, sheet 95305](https://www.spriters-resource.com/pc_computer/sonicmania/asset/95305/) | `0,2139,1176,2443` |
| `Mania Mini Knuckles.png` | [Knuckles, sheet 95306](https://www.spriters-resource.com/pc_computer/sonicmania/asset/95306/) | `0,2553,1176,2861` |

The sheets are credited to AsuharaMoon (Sonic's current sheet) and Random
Talking Bush (Tails/Knuckles). Source pixels, labels and grid backgrounds are
preserved. The converter removes the cell backgrounds and remaps the
Mania fur shades to Mystic Island's player palette.

The EHZ boss's drill/wheels use a one-word masked row-two load; see the
[boss palette contract](Importing-objects.md#ehz-boss-palette). The former
three-gray WIP remains separate.

The EHZ waterfall object keeps its 24-tile bank at `$400-$417` and all six
mapping frames. Its editable `art/uncompressed/EHZ Waterfall.unc` uses P1
indices `2-5` for the four cyans and `6` for white. Run
`python build_tools/build_ehz_waterfall_art.py` to pack it. Waterfalls use
priority zero so the flow still overlays characters. Render bit 4 clips
offscreen pieces before they consume SAT entries. The mappings themselves remain intact.

Springs retain S3&K mechanisms/geometry, with Sonic CD straight caps from
scddisasm `f8cf3f0af7bf419d18182ba98554f09307ad3cc6` (normal spring tiles 0–3
and 18–21). Both colors share the cap tiles, selecting a palette per piece.
The editable `art/uncompressed/Springs.unc` is one contiguous atlas: 18 diagonal
tiles and four static support tiles, then 12 vertical and 12 horizontal tiles.
`build_spring_art.py` packs it as `Springs.nem`; all act PLCs load that single
archive at `ArtTile_Springs`. Runtime objects, Debug and SonLVL use the same
base, with orientation offsets in the existing mapping family. Spikes start
immediately after the horizontal springs. `build_end_art.py` reads the SonLVL
source `art/nemesis/Spikes.nem` and packs its 16 tiles into `Spikes.kospm`.
The shared `PLC_Main2` list loads that module and the monitor bodies at their
usual bases of `$50B` and `$529`.
All three cap shapes use the shared red/yellow ramp `D-F` with white at `6`:
`D` is brightest, `E` is the middle shade and `F` is darkest. Gray `7-9` belongs
to their metal mechanisms. The diagonal face now maps both original S3&K orange highlights to bright `D`;
the former conversion made the brighter orange darker than the neighboring
medium orange. Its 34 corrected pixels retain the existing silhouette and
white marker. The diagonal cap's local tile `7` remains the
empty lower-left corner of its final 16x16 sprite piece; deleting it would
require another hardware sprite for the three remaining quadrants.

The support adapts diagonal Sonic CD tiles `1,0,2` in one column-major 16x16
sprite. The formerly blank upper-right tile has an eleven-pixel shaded infill
to close the triangular opening beneath the recessed coil in every pose.
Its black/white/gray indices match the shared player
row. Every diagonal pose adds this independent, static VDP piece behind the
moving plate/coil. Its unflipped mapping is `(-20,0)`, centered on the existing
S3&K coil and recessed two pixels down/back from `(-18,-2)` so the mechanism
protrudes from its support. The plate and its collision surface retain their
existing coordinates. The down-facing pose mirrors the support position
vertically. Both colors and all flips reuse the same four resident tiles in
one hardware piece; the infill adds no tiles, mapping pieces or object slots.

The shared seesaw uses Sonic 1's full-height artwork from s1disasm
`2c51d46a0b0682133834db2093292d41da872ecf`: 44 plank tiles followed by both
nine-tile spikeball frames. `art/uncompressed/Seesaw.unc` is the editable
62-tile atlas; `build_seesaw_art.py` packs `Seesaw.nem`. Its optional `--source`
import also converts the two original S1 mapping families. Ordinary builds
do not overwrite the editable art/mappings. `--check` verifies the packed copy.
There are no interleaved two-player rows. The plank's original blue indices
`2-5` deliberately use the orange/skin ramp, including its central ball.
White/grays remain at `6-9`; the spikeball's skin/red pixels use the shared
skin and `D-F` red slots. All pieces use the primary player palette.

Plank mappings are translated down 16 pixels to retain the existing object's
collision origin and spikeball offsets. The physical slope remains 96 pixels
wide; its width is independent of the original art's three-pixel overhang.
The complete atlas occupies EHZ `$46C-$4A9` or HTZ `$420-$45D`, clear of terrain,
the HTZ lift and bridge, and the common spring bank. Every act PLC, Debug and
SonLVL consumer selects the corresponding bank and full-height mappings.

`build_special_results_art.py` builds the independent navy/white/gold results
palette, seven four-tile emeralds at tiles `$500-$51B` on lines three/four, and the
original two-frame 16x24 continue sprites at the existing mini-character banks.
The editable `art/uncompressed/Results emeralds.unc` is the canonical pixel
source; the generator produces its moduled Kosinski+ archive and preserves an
existing equivalent optimized encoding. The old Nemesis imports are retired.
Blue uses P2 slots `2/3/4` (`$822/$C42/$E66`) plus white `6`. Its former light
slot `5` and unused slots `1/7` provide cyan (`$A60/$EC4/$EEA`); cyan shares
blue’s dark outline `2` and white `6`. Both sprites select the same P2 row.
Frames `0-5` retain the original gem IDs and `6` is cyan. The seven-frame
results object skips drawing on its hidden blink phase; see the
[special-stage guide](Special-stage.md#emerald-items) for outcome and layout.
Stage emeralds remain in the existing `Bonus Stage Emeralds.nem` sheet and
its original mapping file; the results generator does not rebuild those
editable stage assets. See the [stage guide](Special-stage.md#emerald-items).
`Load_ResultsContinueArt` queues Sonic's sheet at `$551` for the shared 18-tile
CONTINUE lettering and two Sonic poses. Solo Tails loads a separate 12-tile
sheet at `$535`. Both Knuckles modes use those same 12 tiles for two 16×24
steps from `MiniKnucklesDynPLC` (frames `$0E` and `$12`). They stream directly
from `Art_MiniKnuckles` without changing the gameplay DPLC cache. Both callers
reset the DMA queue before setup. The two one-run frames require at most four
entries including possible 128 KiB source splits. The retained compressed
sources supply the Sonic and Tails poses, with lettering from the menu font.
The eight letters sit on an eight-pixel grid with a trailing blank column
to keep both pose offsets intact. Only the lettering selects line two's
gold ramp. The portraits keep their original player palette.
Mini Sonic is the unchanged S1 Continue Screen Stuff sheet. Its source slot E
is dark red and maps to shared slot F; it must not use Tails' S2 conversion,
where E/F are orange. `PLAYER_FROM_S1` owns that source contract. Both blue
ramps share the three available player blues. The packed results copy is
regenerated from the retained sources; both Sonic poses keep their third red.
Its ring
selects the second-line gold ramp. `build_card_art.py` generates matching labels
and blue markers. The rotating stage retains all four wall color schemes and
its private bumper art. Palette line 2 shares the normal orange/white ramp,
allowing the ordinary ring, sparkle and Tails rolling-body art to be reused.
`build_special_sonic_art.py` extracts five original-index Sonic rolling poses
(80 source tiles) and sixteen directional tail poses (96 source tiles) from
the editable player art/DPLCs. Tails's separate tails remain on palette line 1
and are adapted offline to its warm ramp. The compact Sonic/tail DPLCs retain
the current player frame indices, with empty rows outside those sets.
See the [stage allocations and palette limits](Special-stage.md).

### Fire art

`art/uncompressed/Fireballs.unc` contains S1's complete 44-tile fireball sheet.
`mappings/sprite/Fireballs.asm` retains its two flight poses and impact pose in
each direction. EHZ and HTZ load the shared Moduled Kosinski+ sheet at `$4B0`;
both the maker and individual fireballs are available in their Debug lists
and editor pickers.
SMZ does not load this bank. [Objects](Objects.md#sonic-1-fireballs) owns the
spawner/flight behavior; existing level layouts do not add new hazards.

`art/uncompressed/Fireball maker.unc` is the left-facing SLZ launcher master,
from s1disasm `2c51d46a`'s `SLZ Cannon.nem`. Its original greens use the shared
blue ramp and its trim uses the gray ramp on the first player line. The packer
rotates it for the vertical version and reuses mirrored corners: 14 unique tiles,
three mapping pieces per orientation. Mapping flips put the white lens on the
right/up emission edge; placement flips supply left/down facings. The housing's
own lens must face the projectile's spawn offset, including arcing shots.
The Moduled Kosinski+ bank occupies `$51B-$528`, between shared spikes and monitors,
and loads in every EHZ/HTZ act beside the fireball bank. It is decorative;
the emitted projectile owns harmful collision. Editing the master must preserve
the mirrored corners checked by the packer or require a revised allocation.

`art/uncompressed/Flaming Pipe.unc` owns its three flame rectangles and
two pipe ends. The first 20 tiles use the first player line. Slots `D/E/F`
supply the three reds, `2/3/4/5` the warm ramp and `6` white. Colors are baked
into the art; the player palette is unchanged. The eight hardware tiles retain
stage line three. All 22 packed SMZ frames retain their geometry and flips.

The shading reference is skdisasm `73de97c6b55055bcb8089c1d55d006b02136f163`:
LRZ's fireball, Act 2 flamethrower and Fireworm segment flames use a pale core
with warmer rings toward the edge. S1's silhouettes, shadow regions and
transparent pixels come from s1disasm `2c51d46a`'s Fireballs/Flamethrower art.
The four warm player slots expand the original yellow cores. Bright red remains
in broad outer tongues (two pixels for fireballs, three for the longer pipe
flame), dark/medium reds stay within the outer two pixels, and original interior
shadow pixels progress through bright red into the warm ramp. White stays
inside the hottest cores; deep shadow flecks must not puncture it.

Run `python build_tools/build_fire_art.py` after editing a fire/launcher sheet. It packs
the fireballs, rotated launcher and pipe, updates the mapped atlas rectangles and repacks the
atlas without moving its tiles. It rejects changes that would affect another
SMZ object's shared rectangle. `--import-s1 /path/to/s1disasm` resets the editable
sheets from the original silhouettes and the documented shading conversion.
The SMZ importer preserves the edited pipe sheet; a full atlas repack consumes
its editable UNC directly. `pack_scrap_sprites.py --check` verifies the
exclusive packed frames without replacing outputs. It decodes the legacy
Nemesis source sheets and writes the runtime atlas as moduled Kosinski+.

## Platform-mounted button art

Mounted buttons and SMZ switches share the same independent portable button
art and mappings. Outside SMZ, `ArtTile_PlatformButton = $419` is an optional eight-tile
bank (`$8320-$8420`, end exclusive), immediately after the twelve handhold tiles.
SMZ and GHZ4 load `Nem_PlatformButton`; other acts need an explicit PLC
entry and a compatible VRAM allocation before using carried buttons. This bank
is not globally free: some other acts use it for badnik art.

`python build_tools/build_platform_button.py` packs the authoritative
`art/uncompressed/Platform button.unc` without consulting the atlas. Springs, spikes and monitors keep their
existing common art banks. Swing artwork remains subject to each act's body-bank PLC.
