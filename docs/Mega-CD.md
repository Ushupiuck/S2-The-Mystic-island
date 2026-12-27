# Mega-CD Mode 1

Mega-CD Mode 1 is the sole target on the default **`Mystic-Island`**
branch; `Mystic-Island-(Experimental)` holds experimental development. The `JC`
header declares cartridge boot with required Mega-CD hardware. Startup uploads
the raw subprogram, verifies it and performs a fresh handshake.
Its chunk storage requires the add-on; absence/failure reaches `MEGA CD REQUIRED`
before CD RAM access. Detection and waits are bounded. `MCD_status` is zero for
absent, one for ready, `$FF` for failed initialization. ROM must fit below `$400000`.

The application initializes the Gate Array and owns the sub-CPU directly.
It calls no BIOS routines and needs no disc or MMD modules. The conventional
`$000000-$005FFF` BIOS area is reserved; the raw subprogram and its 64 vectors
occupy its beginning. This does not load Sega's BIOS. Stack top is `$7FFF0`, with a 16-byte bus-read guard below Word RAM;
PCM and sub-CPU interrupts start disabled. Disc, CDDA, backup RAM and graphics
jobs remain future work; Z80 sound remains on its existing storage.

## CPU source boundary

`md-main.asm` contains the Mega Drive vectors, entry point and game. It includes
`_inc/Mega CD.asm`, `_inc/Mega CD Ring Jobs.asm`,
`_inc/Mega CD Terrain Jobs.asm`, `_inc/Mega CD Decompression Jobs.asm` and
`_inc/Objects Manager.asm`: despite their CD-related
names, these are **main-CPU** loaders, bus/DMA helpers and mailbox callers.

`mcd-main.asm` contains the **sub-CPU** vectors, `MCD_SubEntry`, command service
and ring/terrain/object-loading/decompression executors. The MD entry point embeds it between `MCD_SubProgram` and
`MCD_SubProgramEnd`, using `phase 0` to assemble its CD execution addresses.
The existing bootstrap uploads those bytes to PRG RAM. This is one cartridge
build, not two separately linked ROMs. Shared hardware/RAM definitions remain
in `_definitions/`; subsystem includes inherit their entry point's CPU owner.
Normal-level terrain lookup, collision scans, ground attachment, airborne
collision resolution, tilemap construction, and Kosinski+/Nemesis/Enigma decoding
execute on CD. Camera motion,
object control, VDP output and sound still execute on MD.

## Build target

The normal build always produces a Mega-CD Mode 1 cartridge image. Main-CPU
loaders, the embedded CD subprogram, mailboxes, CD terrain/decoder services and
their RAM declarations are unconditional. There is no standalone Mega Drive
backend or target selector. Build from the repository root with the normal
`build.bat` / `build.lua` entry points.

Shared objects, art, palettes, mappings, sound and editor files keep their
usual paths. The independent-plane layouts in `level/layout/` are the only
live level-layout inputs; all acts and timezones use their word-based format.
The CD object manager has `$300` (768) persistent placement entries per era;
`ObjectLayoutFile` checks each placement list against that capacity. Objects use
index-plus-one handles through the [placement state API](Objects.md#placement-format-and-ownership).

The required-hardware guard stays active: absence or failed initialization
reaches `MEGA CD REQUIRED` before accessing CD RAM. The image still boots from
cartridge and requires no disc or BIOS calls. See the ownership table below
for the main-CPU and CD allocations.

## Memory and ownership

Ranges below are inclusive. `_definitions/Mega CD RAM.asm` declares physical
allocations with `phase`/`dephase` and typed `ds.*` fields. Hardware boundaries
and buffer capacities live in `_definitions/Mega CD Constants.asm`. Bank-window
aliases translate physical addresses; they do not allocate another copy.

| Resource | Main CPU | Sub-CPU / physical PRG RAM |
| --- | --- | --- |
| Cartridge | `$000000-$3FFFFF` | No direct cartridge mapping |
| BIOS window | `$400000` | No BIOS services used |
| 512 KiB PRG RAM | Banked 128 KiB window `$420000-$43FFFF`, while bus held | `$000000-$07FFFF` |
| Reserved BIOS area | `$420000-$425FFF`, bank 0 | `$000000-$005FFF` |
| Expanded chunk buffer | Crosses banks 0/1 | `$006000-$025FFF`, 128 KiB |
| Scene overlay / legacy chunk window | `$426000-$42DFFF`, bank 0 | `$006000-$00DFFF`, 32 KiB |
| Ring job storage | `$426000-$427093`, bank 1 | `$026000-$027093` |
| Resident terrain and work state | No normal-frame PRG access | `$027094-$033119` |
| Resident object placements and loader state | No normal-frame PRG access | `$03311A-$0352FB` |
| Decoder tables, resident PLC input and resumable state | No normal-frame PRG access | `$0352FC-$03D723` |
| 256 KiB Word RAM, 2M mode | `$600000-$63FFFF` while owned | `$080000-$0BFFFF` while owned |
| Communication registers | `$A12010-$A1202F` | `$FF8010-$FF802F` |

Chunks are the first allocation after the BIOS area. `Chunk_Table_End=$42E000`
is the 32 KiB end used by legacy aliases and scene overlays;
`MCD_ChunkTable_SubEnd=$26000` ends the entire physical buffer. The expanded
allocation is not a contiguous main-CPU pointer, and jobs cannot use its tail.
The Mode 1 [plane engine](Levels.md#mode-1-plane-engine) addresses the full
allocation with word IDs. Mixed-size editor stamping remains future work.

MD work RAM is packed against the top of its 64 KiB address space. The single
free allocation begins at `Free_RAM_Start` (`$FF6A4A`) and ends just before
`Free_RAM_End` (`$FFB070`), giving **`$4626` bytes (17,958)** in the
previous experimental RAM-map snapshot below. The 16-entry module queue
consumes 54 additional bytes from the free allocation; use the current build's
listing for exact addresses. Terrain, placement loading and decompression work
storage live with their CD executors. The persistent sprite renderer now reserves
`$A00` bytes immediately before `Free_RAM_Start`. `GameProgram` copies its entire
ROM image into MD work RAM after the RAM clear; `Init_SpriteTable` and
`Render_Sprites` execute there. The assembler checks the image fits. The
[renderer](Sprites-and-VRAM.md#mapping-and-rendering-abi) patches its camera
operand once per pass and the flip branch once per visible packed group. Player
initialization and successful size changes install three MOVEQ instructions
per active player slot with its slide origin and frame base. Disabled profiles
and scene resets install a six-byte absolute JMP that bypasses the offset path.
The first two reserved object RAM slots are assigned to the players, so
ordinary world-space objects fall through after one unsigned address comparison;
the renderer never
compares player mapping pointers to select the displacement. The table
below is historical and does not include this reservation.

| Allocation | MD address, inclusive | Size |
| --- | --- | --- |
| [Touch-collision candidates](Objects.md#touch-collision-candidates) | `$FF0000-$FF0031` | `$32` |
| Music staging and controls | `$FF0032-$FF605F` | `$602E` |
| [Boss-head sources and ready bits](Sprites-and-VRAM.md#shared-eggman-heads-and-exhaust) | `$FF6060-$FF69A1` | `$942` |
| Era state and ring flags | `$FF69A2-$FF6A49` | `$A8` |
| Ring/terrain events and CD job controls | `$FFB070-$FFB2E7` | `$278` |
| [Decompressed player art](Sprites-and-VRAM.md#mode-1-ram-art) | `$FFB2E8-$FFBE87` | `$BA0` |
| Engine variables and work buffers | `$FFBE88-$FFFFFF` | `$4178` |

`_definitions/s2.constants.asm` derives the engine's start from its own declared
size, then places CD work/art immediately below it. Allocation changes move the
boundary automatically. The touch-collision queue instead reserves its 50 bytes
from the bottom of RAM. Music staging follows it, then the two immutable
boss-head sources; these lower allocations do not move the upper engine ranges. Assembly
checks keep short-addressed engine storage in `$FF8000-$FFFFFF`. CD event/art
accesses use long addressing. In Mode 1, the old MD Kosinski module buffer, Nemesis code
table and decoder bookmarks are absent; queued requests and DMA controls remain.
The scroll spill area and `$200`-byte (512-byte) MD system stack are live
allocations. The stack has explicit `System_Stack_Start`/`v_systemstack` bounds;
its size is independent of the CD stack's `$3F0` bytes plus upper bus-read guard.
The rotating S1 stage uses its separate CD chunk-table overlay.

Active levels leave PRG RAM with CD. Terrain calls transfer compact mailbox
arguments, never stop CD for a chunk read. Ring updates briefly acquire bank 1,
copy sparse changes, restore bank 0 and release CD again. Loading and non-level
scenes explicitly acquire bank 0 for their existing scratch and PRG DMA paths.
Retain that bus/bank through PRG DMA consumption.

Word RAM has these disjoint regions; add `$80000-$600000` to translate an MD
address to the CD view:

| MD range, inclusive | Use |
| --- | --- |
| `$600000-$60004B` | Camera/provider snapshot, free object slots, PLC tile/time budgets |
| `$60004C-$60DFFF` | Terrain VDP records |
| `$60E000-$60E43B` | Object reply header and up to 90 spawn records |
| `$610000-$614EFF` | Level collision-bank staging / non-level overlays |
| `$618000-$61FFFF` | Compressed cartridge input cache |
| `$620000-$62FFFF` | General decoded output / Kosinski module DMA source |
| `$630000-$63FFFF` | PLC decoded output, retained until DMA consumption |

`v_16x16` and `Level_Layout` name staging aliases; gameplay uses resident CD
data. CD decodes blocks, layout and chunks directly into their PRG allocations.
`MCD_LoadTerrain` installs collision indices and the single shared
height/width/angle bank once on level entry. It copies the valid index words
and clears the unused tail, followed by a single transfer of the three
contiguous profile tables.
The CD load command compares the two interleaved shape-index columns in the
installed bank. When they match, it patches the first instruction of each
path selector to a short branch over index selection, including the selectors
for actor and explicit-coordinate probes. For distinct columns the loader
restores the original compare instruction. It does this for each act and era
load while the CD owns its program. The active index pointers and angle scratch
bytes sit beside that program below `$6000` for absolute-word access.
Each sensor still tests its requested solidity bit in the live chunk cell.

The load command's argument supplies the signed foreground top boundary. The CD
level-load setup folds foreground row offsets for wrapping acts, shared by
collision and drawing; see the [camera-seam rules](Levels.md#foreground-vertical-placement).
Sensor calls need no extra mask or branch. Layout reads and writes call the
terrain mailbox directly and restore the caller's status register on return.
The per-frame terrain snapshot evaluates placement demand and the PLC budget
once before handing off Word RAM.
Ground-attachment requests keep the twelve-byte object snapshot. For that command
only, the command high byte carries signed integer X speed and the MD communication
flag byte carries signed integer Y speed. Its final argument byte carries the
Y-speed fraction instead of the previous animation byte. CD reconstructs exact
8.8 vertical speed for uphill crest release and uses integer tangential speed
to limit contact reach. A detached-result flag asks MD to restart the player
animation; this command needs no previous
animation byte in either packet. Forward requests keep the input-angle high
byte and repurpose argument byte 7 for fractional Y speed, word 10 for exact
X speed, and `MainFlags` for signed integer Y speed. Other sensor commands retain
their original snapshot; airborne collision writes its wind-tunnel flag before
each request. These operation-specific
fields do not extend into the mailbox token or require a PRG-RAM transfer.
The CD player passes retain the normal/tangent radii in `a5/a6`; paired tile
scans preserve coordinates, step and solidity so the second sensor only moves
across the span. Ground attachment, jump clearance and growth share the four
paired implementations. Single-object floor/wall requests do not pay for this
player shape setup.
The running-disc convex override retries the neighboring ground quadrant only
after an empty scan, with nearby continuous support required. This stays inside
the existing `AnglePos` request. Its phase follows the ground pair's normal
radius, independently of the airborne waist-sweep geometry.
`MCD_TerrainRoomInFront` has its own executor, `MCD_SubTerrainForward`, reading
the existing packet in place. Ordinary hits and same-tile misses skip the
scratch-SST copy and second dispatch. A crossed-tile miss uses the directional
motion sweep with scalar forward geometry; empty scans and surfaces already
behind the earlier point are rejected. The continuation publishes the ordinary
distance/normal result, so MD applies the existing velocity correction. Misses
restore the original tile pointer and contact-angle outputs.
D2.b of the reply carries the probed cardinal normal, including flat-angle
fallbacks. The
packet fields are named in `_definitions/Mega CD Constants.asm`; no extra
mailbox bytes, persistent RAM or bus transfer are required.
The ground-attachment command calls its solver directly after unpacking and
publishes only the fields read by the MD attachment wrapper. The other
object sensors share the ordinary distance and angle result writer.
The rotating S1 stage retains its separate MD renderer and staging/PRG overlays.

After scrolling, CD constructs changed tile strips while MD renders sprites
and finishes other work. The frame snapshot includes zone/act, each plane
provider and the actual background VDP Y coordinate, which can differ from its
primary camera. The position caches and shared initial/streamed constructor
live in `_inc/Mega CD Plane Drawing.asm`. SMZ1 and GHZ use fixed-width cloud
bands plus independently scrolling building/mountain bands. The snapshot grows
by twelve bytes within the existing Word-RAM handoff; the reply stays at `$E000`.
Blocks occupy `$026E10-$02860F` and remain writable. The 32-KiB layout allocation
starts at `$028610`; collision indices/profiles follow at `$030610`.
Foreground `MCD_FinishTerrainJob` waits before requesting
a full VBlank. The VDP handler only drains stable, MD-owned records; it never
waits for the terrain executor. Each record is a VDP command long, a count word
of data longs, then those data. Word RAM remains MD-owned until consumption.
Restarts and scene changes drain jobs before clearing their controls.

Paired sensors and the complete airborne collision pass for all players execute
on CD. MD sends only the required coordinates, radii, velocity and flags, then
applies the result and any character-specific landing callback. Ground attachment
also executes on CD; object behavior and motion remain MD-owned. Small single
probes pay mailbox overhead: clock speed alone does not guarantee a gain.
The terrain runner measures complete calls, including waits.

`Player_AirContacts` captures `MCD_SubFlags` in `d0.b` before releasing the
mailbox. Bit 3 (`MCD_ServiceWall`) reports a clipped waist sensor independently
of bit 0 (`MCD_ServiceLanded`). A slope deferred to the floor or ceiling pair
does not set the wall bit. Object 01 tests wall first while gliding. The
ordinary `Player_AirCollision` wrapper dispatches only the landing callback.

The frequent six-byte enemy/ring floor request has a dedicated dispatch entry,
`MCD_SubTerrainObjectFloor`, which bypasses the generic object's command test,
extra argument cursor setup and scratch-X round trip. Its reply uses the same
result writer and distance/angle ABI. CD-local `$FF80xx` mailbox operands use
absolute-word addressing throughout the CD executors. MD `$A120xx` mailboxes
and relocatable work allocations retain their long operands.

`MCD_TerrainFloorBatch` (`$2F`) supplies one to three X/Y pairs in the twelve
argument bytes. The command's high byte is their shared signed height byte;
`MainFlags` is point count minus one. The CD retains the current terrain path
and returns signed floor distances in result words `+4/+6/+8`. Moving-ring
prefetch only crosses other moving rings, whose floor queries leave that path
and layout unchanged. It requires no Word-RAM handoff or new shared buffer.

MD distance-query wrappers return `d1.w` with N/Z describing that distance and
V/C cleared, including floor, ceiling and wall queries. Callers can branch on
those flags directly; a second `tst.w d1` is unnecessary on this branch.

## CPU work and ring jobs

The sub-CPU actually executes `MCD_SubRingTick`, owning resident animation
timers and a compact active list. The main CPU records unique pickups, submits
events after scrolling, and overlaps the job with tile animation, palette,
PLC/module and oscillator work. `MCD_FinishRingJob` waits/copies active status
words before rendering. Collision, rewards, sound and rendering stay on MD.
The main CPU submits jobs only for pickups or active animations.

Non-level VBlank may pause the job for bank 0; finishing releases it again before waiting.
Pause freezes animation, and restart drains/resets job state before level clears.
Normal sparse work benefits from offload; a synthetic case with 300 simultaneous animations
can cost more because of copying and waits. The runner measures the whole
post-scroll section, including overhead, rather than claiming a game-wide speedup.

`ObjectsManager`/`Load_Sprites` is now an MD transport/application boundary.
The actual placement manager and loader execute in `_inc/Mega CD Objects.asm`,
with resident placements, front/back cursors, loading bands and respawn state.
MD uploads each act's placement list unchanged. Both CD vertical filters use
the any-Y bit stored in the layout. On a band change or a full-pool retry,
MD supplies twelve free-slot bytes through the existing terrain frame job.
CD selects era-eligible placements and emits twelve-byte records: SST handle,
X, Y, packed flags byte, full-ID byte, subtype word, and placement handle.
Flags bits 0–1 carry flips; bits 2–7 carry the optional platform mount selection.
MD masks flips before writing render/status and applies mount metadata only to
platform constructors. The reply remains twelve bytes.
MD resolves its own routine
pointers and writes the SSTs after the reply. Idle frames do not scan/copy SSTs.

The CD executor specializes its writable PRG-RAM instructions. Era selection
patches the immediate bytes of the normal/wrapped timezone filters once;
each placement then uses `andi.b #mask,d1` (8 cycles) instead of an absolute-long
RAM `and.b` (16 cycles). The previous X and Y bands live in `cmpi.w` / `subi.w`
operands rather than duplicate RAM fields. Initialization invalidates X and
seeds Y before the starting scan; walks store the new X only after its direction
comparison, and the Y pass stores its completed band. Reloads and era changes
run that initialization again. All patch sites are below `$6000`, owned and
written by the serialized sub-CPU executor before their next use. No MD code
or cartridge bytes are modified.

During an active job the main walk reads each current camera coordinate once.
Register `d7` retains coarse Y in its low word and the current minimum-Y sign
in bit 31 through the X walk and placement helpers; this keeps dynamic wrap
permissions current without rereading the camera during the Y pass. The MD
request cache already rejects unchanged frames, so the CD's duplicate idle
check is removed. Two derived bounds that were written but never read are
removed too. These changes shrink the resident loader state by twelve bytes.
`check_cd_objects.py` compares real CD instruction execution against a previous
build, including spawn records, all era banks and patched operands. Its cycle
counts isolate the executor; they do not measure full frame or RPC performance.

`respawn_addr` now holds placement index + 1; zero still denotes a dynamic or
Debug object. Rare state changes and original-X lifetime queries use the
mailbox. There is no MD respawn-table mirror. The MD coarse-camera values are
request caches/lifetime inputs, not duplicate CD cursors.

`ExecuteObjects`, ordinary object state machines, player motion and companion
AI still execute on MD. This port moves the placement manager/loader, not all
object behavior. Future migrations must move working state and its executor
together.

## Commands and Word RAM

The sub-CPU service reads each command word once and selects its executor from
an explicit 256-entry table using the unsigned low byte. The full word reaches
the executor, including high-byte arguments. A single `jsr (a0)` returns into
one completion path. Only the in-flight token word is saved on the CD stack;
executors may clobber all data/address registers except SP, and return their
result in `d0`. Completion restores the token into the acknowledgement cache
and publishes the result before the acknowledgement. Result flags survive
until the next command. No per-command self-modifying call patch is needed.

The service loop addresses its fixed `$FF80xx` mailbox registers with absolute
short operands. Sign extension still reaches the same registers on the 24-bit
CD bus. MD-side `$A120xx` mailbox accesses retain their long addresses. These
address forms do not change token ordering or the dispatcher mechanism.

`MCD_Command`: command word in `d0`, argument in `d1`, result in `d0`; carry
signals absent/busy/failure, `d2-d3` are clobbered. A complemented token serializes
requests; request/result data precede token/ack publication. The low command
byte selects the handler; terrain operations use its high byte for compact
inputs. The sub-CPU flags byte carries ready/error and airborne-result flags.
Result word `$22` is available to terrain, rather than a permanent ready marker. Bootstrap publishes
its complete first request before starting the sub-CPU, avoiding warm-reset races.

| Command | Result |
| --- | --- |
| `0` | No-op, returns the command word (normally zero) |
| `MCD_CommandPing` (1) | Echo argument |
| `MCD_CommandReturnRAM` (2) | Return 2M Word RAM to MD, zero |
| `MCD_CommandRingTick` (3) | Active animation count |
| `MCD_CommandRingReset` (4) | Clear animation state, zero |
| `MCD_CommandTerrainLoad` (5) | Install resident level data, return Word RAM |
| `MCD_CommandTerrainDraw` (6) | Construct changed strips / initial planes |
| `MCD_CommandTerrainFloor/Wall` (7/8) | Complete explicit-coordinate sensor scan |
| `MCD_CommandLayoutRead/Write` (9/10) | Level-script byte access |
| `MCD_CommandTerrainAir` (11) | Whole airborne collision pass |
| `MCD_CommandObjectsLoad` (12) | Install an act placement list, return Word RAM |
| `MCD_CommandObjectState` (13) | Persistent state / original placement X |
| `MCD_CommandKosPlus` (14) | Decode Kosinski+ / one moduled archive member |
| `MCD_CommandNemesis` (15) | Decode Nemesis to RAM |
| `MCD_CommandEnigma` (16) | Decode Enigma with a base-tile argument |
| `MCD_CommandPLCInit` (17) | Install resident compressed PLC input and initialize its decoder |
| `MCD_CommandArtFrame` (18) | Decode a bounded PLC batch without a terrain scene |
| `$20-$2D` | Ground attachment and complete object/sensor operations; `$21` reads the forward packet directly |
| `MCD_TerrainHeadroom` (`$2E`) | Clearance in the proposed shape's outward direction |
| `MCD_TerrainFloorBatch` (`$2F`) | One to three common-height floor distances |
| Other | `$FFFF` |

Headroom supplies four words for proposed X/Y, normal/tangent radii and the
actor's two solidity bits. Byte eight is outward edge travel: pose growth
supplies twice the positive normal-radius increase, while a rider supplies
its total horizontal movement since the last support contact, including
walking/rolling and platform carry. `Player_ProbeShapeRoomTravel`
accepts an explicit unsigned byte travel in `d4.w`, preserving that register.
The command high byte specifies the outward cardinal direction.
Duck/charge origins use the compact
physical radius when calculating that travel. Byte nine selects the lateral
rider query (1) instead of ordinary clearance (0): its lower side sample is
one pixel above the foot-contact row, while head and center stay unchanged.
The ten-byte packet stays within the existing twelve argument bytes.
For an edge in motion, the CD CPU checks paired/center clearance from its old
position first. The sweep returns the first crossed surface, even when the
final edge is inside a thick wall or beyond a thin one. It can also project
an empty scan within the same tile. A miss after crossing a tile measures the
final edge directly. An already-embedded starting edge returns penetration
deeper than its travel, so carry cannot clear an existing roof.
It returns signed clearance directly. The MD probe does not change the actor's
SST or the shared contact angles. Airborne thin-contact retries also execute
inside their existing CD request, without an additional transfer.

`MCD_AcquireWordRAM` supports 2M mode, clobbers `d0-d3` and reports failure in
carry. Acquire before accessing/queuing Word RAM, outside VBlank; retain it until
`ProcessDMAQueue` consumes transfers. `MCD_ReleaseWordRAM` rejects a handoff with
CD DMA pending and masks interrupts across the check/handoff.

## Asset decompression and PLCs

`_inc/Mega CD Decompression.asm` owns the three CD codecs and resumable PLC
state. MD public wrappers preserve their documented register contracts. Direct
`NemDec` calls pass the VRAM byte destination in `d2`; selecting the VDP address with
`locVRAM` does not set the destination for this queued-DMA wrapper.
CD cannot read cartridge ROM: `build_tools/lua/compressed_assets.lua` derives
exact compressed spans from the include graph, generating
`_definitions/Compressed Assets.asm`. Adding a linked compressed `binclude`
requires no second hand-maintained asset list. A span must fit the 32 KiB input
cache. Interior Kosinski module pointers reuse that cache until another asset
replaces it. The compressed Z80 driver has its own explicit start/end span.

Terrain decodes straight into resident CD PRG RAM. General MD destinations use
the Word-RAM output bank followed by a result copy; Z80 destinations require
byte writes. On the KeH streaming branch, aligned input/result copies use
unrolled word transfers and check for pending Z80 score pages between
256-byte blocks. Those refills do not release Word RAM to CD or disturb a
caller-owned Z80 bus grant. The experiment also uses the CD codec to stage
complete scores in MD RAM. The Z80 sequences music from pages supplied by the
main CPU. See the [sound guide](../build_tools/sound/README.md#experimental-score-streaming).

`ArtLoadCues` index offsets use bit 0 to identify a KosM list. `LoadPLC` and
`NewPLC` strip that bit and tag each staged source's high byte; the low 24 bits
remain the ROM address. Mixed lists set the same source tag per KosM entry.
The Tails portrait uses a mixed list. The typed `plcid_Main2` index and the
direct level load share the same untagged `PLC_Main2` payload.

`NewPLC` clears staging first. `LoadPLC` appends only if the whole list fits.
Both return zero in `d0.w` on success and `-1` for an empty or oversized list.
The scan stops at the last starting slot that can hold the request.
`ClearPLC` clears every source and `ProcessDPLC_Pop` clears the vacated tail,
so slot 16 needs no trailing blank entry. The pattern counters and Kosinski
job count follow the buffer immediately.

`RunPLC_KosModule` submits one archive only when the module queue is idle, holds
the staging entry through decompression, then records the low five VInt bits
and waits for a later VInt before retiring it. This preserves ordering and the
existing `v_plc_buffer` completion waits. Repeated foreground calls in one
frame cannot release a DMA source. The CD codecs and DMA transport use this
same scheduler. The direct `QuickKosPLC` path retains its ordinary untagged
list format. Both MD PLC queues hold 16 six-byte entries (96 bytes each).
The Kosinski+ job queue has four entries. Module removal shifts complete
entries and clears the final slot. `Queue_Kos_Module` ignores an archive
when all 16 slots are occupied. Direct lists submit one archive at a time,
so budget the full list before submitting it. `Clear_Kos_Queue` cancels
the pending module DMA and clears both the job and archive arrays, including
any interrupted tail. See the [level loading order](Levels.md#per-act-art)
for the shared and act budgets.

PLCs keep a separate compressed archive and code table in PRG RAM, so general
decodes cannot damage a suspended PLC. Frame commands combine terrain, placement
loading and PLC work in one Word-RAM handoff. Non-level scenes use command 18.
The loader yields at a complete tile using the free-running CD stopwatch; it
does not reset that timer. Current limits are about 2 ms/48 tiles for gameplay
and about 8 ms/96 tiles for title/loading/fade/results handlers. Both limits
apply; one final tile can exceed the time allowance. Counts vary with asset
complexity, instead of inheriting the MD loader's fixed 3/9-tile limit.

`WaitForVint` finishes the CD job and publishes prepared art into the ordinary
DMA queue before requesting VBlank. A prepared or queued batch prevents the
next PLC write; a full queue retries without advancing the cue. VBlank only
consumes DMA and updates queue bookkeeping, with no decoder or CD wait.
`ProcessDPLC` and `ProcessDPLC2` share one bookkeeping entry; a consumed final
batch falls through to the queue-pop loop. `RunPLC_RAM` shares that loop's final
return without entering the VBlank bookkeeping path.
Kosinski modules use a separate stable output bank and the same publication
boundary. `Process_Kos_Queue` marks the completed module for DMA before returning
to foreground code. A later general decode therefore drains that upload before
reusing the output bank. Waiting until the end-of-frame module update leaves a
gap: before head streaming, GHZ's boss-song decode could replace the first
621 bytes of the resident pilot art, corrupting only the expressions that
referenced those tiles. Direct
scene loaders use a DMA-only VBlank before reusing output.

Boss-head DPLCs use a separate lifetime from that general output bank.
`BossFace_Init` invokes the existing CD Kosinski+ decoder on first use of a
character, copying the complete result into `Art_EggmanFace` or
`Art_EggRoboHead` in MD RAM before queuing head art. Each character has its own
immutable source, so loading the other pilot cannot replace an outstanding DMA
source. `Level_ClrRam` clears their ready flags; subsequent constructors in the
same level reuse the decoded bank. Normal frame updates only queue the selected
DPLC into the eight reserved VRAM tiles, without invoking the decoder again.

Active-level waits permit palette interrupts. Before handing Word RAM to CD,
the transport completes any previous deferred HBlank terrain writes; those
writes may not read the stream while CD owns it. Non-level callers retain their
explicit bank-0 PRG-bus contract after a decode. Scene teardown drains jobs and
DMA before clearing their controls.

## DMA

Direct macros and the queue recognize Word-RAM sources. For more than one word,
advance the DMA source one word and repair the first destination word by CPU.
Single-word transfers are CPU-only. Oversize transfers that overwrite the first
destination word themselves must not restore that word from the original source.
Direct macros handle CRAM/VSRAM too; the queue retains its VRAM interface.

Split actual 128 KiB source crossings; blanket asset alignment is unnecessary.
Sources/lengths must be even, lengths positive, VDP increment two, and the final
DMA command word must come from MD RAM. Queue lengths retain all 16 counter bits.
Ordinary queues keep the unrolled processor; only queues containing Word RAM use
the repair processor, preserving the existing `a1/a5` clobber contract.

## Validation and references

[Testing](Testing.md#mega-cd-checks) owns executable commands. Mode 1 tests create
a zero-filled `SEGA` identification fixture that enables Genesis Plus GX's CD
model; it contains/executes no Sega BIOS code. The cartridge must still perform
its own real upload/handshake. Checks cover both emulated CPUs, DMA negative
controls, chunk collision/streaming, freed-MD-RAM canaries and ring-job lifetimes,
pause/reset/bank ownership. Physical hardware and commercial BIOS revision
compatibility have not been tested.

Implementation references retained from the port:

- [Plutiedev's Mode 1 initialization](https://plutiedev.com/subcpu-in-mode1).
- [Genesis Plus GX source](https://github.com/ekeeke/Genesis-Plus-GX):
  `core/loadrom.c`, `core/mem68k.c`, `core/cd_hw/scd.c`, `core/vdp_ctrl.c`.
- [Word-RAM DMA discussion](https://gendev.spritesmind.net/forum/viewtopic.php?start=15&t=1645).
- [Sonic CD's PLC routines](https://github.com/AlexField442/scddisasm/blob/main/src/Level/Functions%20%28General%29.asm):
  `ProcessPLCs`, `DecompPLCFast` (18 tiles), and `DecompPLCSlow` (3, or 18 with
  scrolling locked). Those decode directly to the VDP on MD; our CD/RAM/DMA
  pipeline uses independent CPU-time and tile limits.
- [Sega's Mega-CD hardware manual](https://segaretro.org/images/5/51/Mega-CD_Hardware_Manual.pdf):
  the 12-bit stopwatch advances every 30.72 microseconds and wraps at 4096.
