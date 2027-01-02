# Objects, loading and Debug

Placement constants live in `_definitions/s2.constants.asm`; shared execution
and rendering live in `md-main.asm`. Mode 1 uses `_inc/Objects Manager.asm`
for MD loading/application and `_inc/Mega CD Objects.asm` for CD placement
selection and working state. See [Mega-CD](Mega-CD.md#cpu-work-and-ring-jobs) for CPU ownership. The loader
is adapted from S3&K `Load_Sprites`, using skdisasm
`73de97c6b55055bcb8089c1d55d006b02136f163`. `ObjectsManager` and `Load_Sprites`
name the same entry. Execution continues after the primary character dies.

Object implementations live under `objects/` alongside their sprite animation
scripts for PC-relative lookup. `md-main.asm` groups code near the shared
rendering, movement, collision and allocation routines it calls. Keep sprite
mappings and DPLCs together at the end of `md-main.asm` in `Obj_Index` order,
including mappings for objects whose code lives in an include. Blue Spheres
uses private scene slots, so its mappings precede the numbered objects. SonLVL reads
the physical mapping source under `mappings/sprite/`.

The shared S1 pod constructor, hit flashes, pilot and exhaust logic live in
`objects/Common/Boss Children.asm`.
Ledge and floor breakup and its delay and slope tables live in
`objects/Common/Collapsing Fragments.asm`. Diagonal spring slope data belongs to
`objects/Common/14 Springs.asm`.

## Core object IDs

The byte IDs below resolve through `Obj_Index`; runtime states use descriptive
routine pointers. Placement files, Debug and SonLVL use the same assignments.
The table is zero-based ($00–$FF); $00 currently resolves to `ObjNull`.
An empty SST is represented separately by a zero code pointer.

| ID | Object |
| --- | --- |
| `$03` | Tails's separate tails |
| `$04` | Bonus-stage player |
| `$05` | Spindash/skid dust |
| `$06` | Splash |
| `$07` | Mouth bubbles and drowning countdown |
| `$08` | Bubble maker |
| `$09` | Water surface |
| `$0A` | Collision/priority switcher |
| `$0B` | EHZ twisting pathway / FBZ-MTZ wire cage |
| `$0C` | CPZ tilting platform |
| `$0D` | LZ flap door |
| `$0E` | Released animals and MMZ2 Good Future scenery |
| `$0F` | Individual ring |
| `$10` | Scattered rings |
| `$11` | Goddess ring spill |
| `$12` | Monitor, shell and reward |
| `$14` | Springs |
| `$15` | Spikes |
| `$19` | CPZ moving platform |
| `$24` | Blue Balls (CPZ chemical droplets) |
| `$2D` / `$32` | CPZ one-way gate / breakable tube cap |
| `$38` | Blue and elemental shields / Insta-Shield |
| `$54` | Typed invisible hurt region |
| `$5D` | Chemical Plant pump boss, spawned by the Act 2 event |
| `$6B` | CPZ square moving block |
| `$77` | Labyrinth chase, spawned by the Act 3 event |
| `$C0` / `$C1` | S1 fireball / visible launcher |
| `$C2` | Labyrinth harpoon |
| `$C3` | MMZ2 goal marker |
| `$C4` / `$C5` | CPZ speed booster / spin tube |
| `$C6` / `$C7` / `$C8` | Pressure spring / floating decks / tube exit lid |
| `$C9` / `$CA` / `$CB` | Spiny / wall Spiny / Grabber |

The old contents ID `$13` is empty along with `$26/$29/$41/$36`. The CPZ
platform is still a tilting platform; its old pointer comment called it an LZ
pole incorrectly. Generators/importers must write the current destination IDs,
while their upstream input IDs remain those of the source game.

## Chemical Plant objects

`objects/CPZ Machinery.asm` owns the Final lifts, blocks, one-way gates,
boosters, breakable caps, exit lids and floating platforms. The low nibble of
`$19` selects motion and bit 4 selects the narrow deck. Acts 3 and 4 still
dispatch `$19` to the prototype handler. The staircase uses the first 16 tiles
of the machinery sheet. The tilting platform releases each rider as it opens.

`$C5` uses two independent 16-byte rider records starting at `$30` and `$40`.
Bits 0–1 select the entry bend. Bits 2–5 select the absolute connection,
including its direction. Each bank in `misc/CPZ Tube Entry.bin` and
`misc/CPZ Tube Link.bin` starts with word offsets. Each route stores its
leg count and one more X,Y word pair than legs. Moving an entrance in SonLVL
also requires checking its link coordinates. `$C6` uses the two low bits to
select a launch speed of 4, 6, 8 or 10 pixels per update.

The CPZ2 event queues the arena art and creates `$5D` after a 90-update wait.
The shared Sonic 1 vehicle carries a pump, sliding tank, split shutter and
12 intake segments. Its upper mount is three pixels toward the nose and two
pixels down from Sonic 2's pivot. The intake follows the hull centre. The two
attack directions mirror the release point with the glass. The chemical uses
a centred 24×32 hitbox. Eight hits trigger the escape. The capsule body and
button use separate `$3E` records at `$2CD0,$04E0` and `$2CD0,$04BA`.
The encounter uses Mystic Island's hit flash, bursts and exit sequence.
The glass, rails and pump split into their own mapping pieces on defeat.
Exposed hose segments also fall. The smoke trail restarts at the exhaust
every 24 updates, using four six-update frames. The pump timing, breakup
delays, cap reward and badnik logic are adaptations.

## Blue Balls

Placement ID `$24` adapts Sonic 2 final Object 1D without displacing our
bridge at `$1D`. The low subtype nibble is the number of extra droplets
(0–15); a nonzero high nibble selects the straight/two-pipe variant instead
of the ballistic arc. X flip reverses the direction. Droplets start three
updates apart, use the original initial Y velocity `-$480`, gravity `$18`,
arc acceleration `$B`, and opposite-pipe displacement `$60`. Each owns
its own ordinary SST and uses the original placement X for unloading.
Allocation failure leaves the successfully initialized portion of the group
functional. Only the first droplet requests Gloop at movement events, so
staggered followers cannot repeatedly restart the ten-tick effect. The
arc waits 60 updates between launches; the straight variant loops and
requests sound at the original descent and return events. The sound is
local to on-screen objects. Ancient Workbench Debug includes both variants;
no level placements were changed.

## Scattered rings and goddess spill

`objects/0F & 10 Rings.asm` uses direct state pointers and a 128-byte ROM table
of the original 32 signed X/Y velocity pairs. A spill uses the first
`min(rings,32)` pairs and scans the dynamic pool once, preserving the original
lowest-free-slot allocation order even when the owner occupies a later slot.
The owner initializes the 16-byte display header once. Each additional slot
copies it and gets its own position, velocity, hitbox, timer and floor cache
stamp. Slots preceding the owner register for touch immediately. The normal
object pass handles later slots. With zero rings the controller deletes itself.
The spill needs no gameplay RAM buffer or trigonometry. The table preserves
the shared Sonic 2 final and S3&K launch velocities. Gravity stays at `$18`
above and below water.

Each ring retains its own 255-update lifetime at `$2E`, fixed-point motion,
quarter-rate on-screen descending floor probe, 3/4 bounce, wrapping and final
80-update flicker. Up to three eligible points in a contiguous moving-ring run
share one CD floor request. Signed fixed-point prediction leaves each future
SST untouched; distance/frame caches use `$30/$32`. Other object types end the
run so an intervening terrain-path change cannot invalidate a prediction.
The sparse touch list rejects distant `$47` items using the six-pixel
half-size from `Touch_Sizes`. Possible hits still use the full contact test.
Pickup restores the frame-indexed mapping before displaying its sparkle.
Item touch replaces only an actual ring's moving/wait entry with its
collection entry. Both players can flag one ring before the object
pass, but it awards once. Four sparkle poses last six updates each; the final
terminal display is followed by deletion, matching the former animation script.

`objects/11 Goddess Ring Spill.asm` is an invisible trigger with no runtime
sprite. Entering X `[-16,16)` and Y `[-32,32)` starts fifty successful emissions,
eleven updates apart, at `(X+24,Y-16)`. Y velocity is `-$200`; the eight original
random X velocities are retained. Full-pool attempts retry without consuming
rings. Timer/count use private `$2E/$2F`, not the shared status byte. Spawned
rings use `LostRing_Init` and keep independent lifetimes. Loose rings from either
source can be attracted in place by either live lightning-shield owner; see
[Players and effects](Players-and-effects.md#shields) for capture,
plane switching and pursuit/falling ownership. Ordinary falling/floor batching
remains unchanged when neither character has a lightning shield.

## Solid-object and platform collision

`_inc/Object Collision.asm` owns the MD-side solid, sloped and top-only
object collision routines, platform riding and rider release. Release
checks the actor's current standing object before clearing either owner's
rider state. The common live-character check is also used by enemy range
triggers. Terrain probes and chunk collision still run on the CD CPU.

## Vertical doors

`$30` uses the same two-panel motion in Scrap Madness and Metallic Madness.
The placement is the center of the closed doorway. Each 32-pixel panel
slides 33 pixels at 2 pixels per update. Both panels are solid only at zero
travel; the first opening step disables collision and the final closing step
restores it. Once either player trips the sensor, the door finishes opening.
The wider crossing sensor keeps the panels apart until both players clear it
and can reopen a closing door. Once an opening stroke starts, the panels
finish it before polling either player again.

Subtype bit 7 selects the resident MMZ2 art. `$80` is plain, `$81` has the
right lamp and approaches from the right, and `$82` has the left lamp.
X flip reverses the approach side. The default door approaches from the left.
The opening sensor spans 8–72 pixels on its approach side and 48 pixels above
or below the seam. The hold-open window extends 40 pixels across the seam.

Both panels use the act's resident art, with synchronized lamp frames in MMZ2.
The root owns the upper panel and unloads both together. Editor and Debug
previews show the full closed pair around the placement point.

Subtype bit 8 on `$30` selects a horizontal pipe cover. The MMZ2 atlas
supplies both fixed lips and the retracting center plates. Its low nibble
selects a shared momentary button channel. Either rising player can also
open it from underneath, and the cover stays open while either player
is nearby. The solid top opens under a rider as the gap widens.

The `$AF` momentary switch uses its placement coordinates for its sprite and
collision. Set its origin five pixels above a flat floor. Both animation frames
end on the row immediately above the floor. Debug and SonLVL use the same origin,
and platform mounts place the switch five pixels above the body top. The
pressed switch holds both actors at the same foot height used on landing.
Several pressed buttons can hold the same channel. In the loading window,
the last release clears the momentary bit. A standalone button that unloads
while pressed keeps its channel active for distant mechanisms. Mounted buttons
release their hold during carrier or child cleanup.

Subtype `$0100` (combined with the low-nibble channel) makes `$AF` a toggle
button: each new press flips the channel latch, holding does not repeat, and
release only rearms it. `f_switch` bit 5 holds the latch; bit 0 is the effective
OR of the latch and the existing momentary hold count. Either player can
press it. The channel latch survives object unload and bonus-stage return;
ordinary level reset clears it with the other switch flags. Platform mount
codes still create momentary buttons.

## Collision path switches and doors

`$0A` tracks which side of an invisible line each actor occupied last update.
Crossing the line inside its length applies the destination settings immediately,
even when a fast roll passes the whole line in a single update. Loading a gate,
returning from Debug placement or spawning a partner initializes that actor’s side.
Bits 0–1 give the invisible length (64, 128, 256 or 512 pixels).
Bit 2 selects a horizontal trigger crossed up/down. Bits 3 and 4 select
the secondary path on the right/down and left/up sides, and bits 5 and 6
select high sprite priority on the same sides. Bit 7 requires a grounded
actor at the crossing or when boarding a door. An X-flipped line changes sprite priority only. The current collision path
survives the crossing. Y flip does not alter the line test.

The same `$0A` object uses subtype `$00xx` for the invisible line and `$80xx`
for MMZ's revolving assembly. Bit 15 selects only the MMZ extension; the low
byte retains the shared settings. Both variants call the same actor existence,
axis/span and grounded-only checks, then the same per-side path/priority writer.
The former 16-update door-band implementation and its second selector bit are
removed. The ordinary no-crossing path adds no MMZ tests.

The MMZ extension measures the shared interval at the bottom plate. A rider
standing in its central 16 pixels starts a 32-update half-turn. An airborne
crossing, including a glide, leaves the path unchanged. Two riders can board
together. A late arrival waits for the next complete turn. Each rider must
leave the center to rearm. Losing support or control, taking damage or
entering Debug releases the affected rider.

The turn reverses facing. When the left and right settings select different
paths, each rider exits on the path opposite their incoming one, even if they
turned around while boarding. The exit side supplies its configured priority.
For the imported `$8030` preset this means secondary/low on the left and
primary/high on the right. If both sides select the same path, the new facing
chooses the priority. Horizontal triggers retain the up/down test at the base.

The [CD controller](https://github.com/Ushupiuck/scddisasm/blob/791253ba1922d7c4142a40975860d1b3bb37b9f7/src/objects/r8/revolve_door.asm)
uses a bottom plate, an upper plate and three poles. One composite mapping here
draws both plates 176 pixels apart. The three poles have independent queue
priorities so they can pass in front of or behind the player. The middle pole
starts in front. All three use a 24-pixel radius from spawn, avoiding the
original change of radius on first use. Only a change in angle requires new
positions and priorities. Both plates change their lamp pose every three updates.

The primary path turns the character away from the camera. The secondary
path turns them toward it. The five views last 4, 8, 8, 8 and 4 updates.
Sonic, Tails and Knuckles use their own frame tables. Miniature forms use
the supplied twirl views, holding one of the two rear views through the
midpoint. A full DMA queue stalls the turn at the pending pose. All three
pole slots allocate together and validate reciprocal ownership. Unloading
or recycling a helper releases the riders. Debug and SonLVL preview the
same assembly at rest.

## Twisting pathway and wire cage

`objects/0B Twisting Pathway.asm` retains the EHZ spiral with subtype bit 7
clear. Bit 7 selects the horizontal FBZ/MTZ cage, adapted from
`Obj_FBZWireCage` in skdisasm `73de97c6`. Bits 0-6 give half-width in eight-pixel
units; zero selects MTZ's original 192 pixels. `$0098` is the 192-pixel preset.
The upper subtype byte is reserved and preserved. Both forms use direct states.

The cage keeps each rider's phase at `$2E/$2F`, upper-entry cooldown at
`$30/$31`, and half-width at `$32`. Its 64 reachable phases use exact signed
`cos(angle)*$2800 >> 16` offsets from ROM, removing per-rider trigonometry and
multiplication. Existing Sonic/Tails tumble art handles the poses. Jump/edge
release and the upper-entry cooldown follow FBZ; this is the horizontal wire
cage, not its separate stationary/vertical variants.

## Automatic transport paths

`_inc/Automatic Paths.asm` now owns the live `AutoTunnel_GetPath` and
`AutoTunnel_CalcSpeed` helpers, adapted from the reserved S3&K routines.
`objects/Scrap Madness/AB Teleporter.asm` uses them for all eight SMZ2 routes.
The constructor installs `SMZ_Teleport_Main` directly, removing its per-update
initialization branch. The object retains its two independent ten-byte rider
packets, entry bounce,
50-ring gate, waypoint snapping, wrapped exit and cancellation when an actor
is dying. Metropolis's Sonic 2 object `$67` and S3&K's auto tunnels use the same
family of path calculations. Subtype bit 8 selects the direct MMZ2 profile
on `$AB`. It captures from a centered 32-pixel square, starts its first leg
immediately and preserves travel velocity at the exit. Low bits 0–5 index
`MMZ2 Tunnel Paths.bin`. Route zero waits for directional input and moves 16
pixels toward the chosen exit. Both actors can traverse independently. An
entry ends active hurt recoil and restores the byte-sized hurt-flash timer
without touching the adjacent invincibility timer. While Tails carries Sonic, the pipe honors Sonic's carry
lock. Sonic can enter once he jumps free or the pipe captures Tails and the
carry releases.

The caller supplies actor `a1`, rider packet `a3` and positive 8.8 major speed
`d2`; `AutoTunnel_GetPath` additionally loads a signed X/Y word pair from `a2`.
Shared packet offsets are timer `$02`, target X `$04` and target Y `$06`.
The timer remains 8.8, with its signed integer byte ticked by the object, so
individual legs must fit fewer than 128 ticks. A duplicate target yields zero
velocity/time rather than dividing by zero. Movement, release and locks remain
the caller's responsibility. At the normal `$1000` speed, a shift replaces the
first division; straight legs need no division. Other positive speeds retain
the generic calculation, including its fractional-timer rounding.

The unused stock S3&K route table is removed. Its absolute LBZ/LRZ positions
were invalid for this project's levels. SMZ's authored `SMZ_PipeData` remains
the directly editable route source; other reserved helpers remain available
until a caller needs them. Newly ported levels must supply their own routes.

## Log bridges

Object `$1D` owns its log positions and bend phase. Each rider's standing
index selects one bridge. Coincident copies claim the rider in pool order and
clear the preceding owner's rider bit, preventing its next bend update.

GHZ Act 2 has one 12-log bridge at `$05A8,$0318` and one 16-log bridge below
at `$05C8,$03A8`. The upper bridge's two duplicate placement records have been
removed. Both bridges can bend independently with one character on each.
The placement checker rejects identical bridge records.

## Rolling tunnel entrances

Object `$84` uses S3&K's AutoSpin line crossing as its starting point.
Each player gets an independent crossing history. Crossing toward the tunnel
curls the player and sets `Player_TunnelRollFlag` in the existing forced-roll
field, including when the player is already jumping or rolling. Crossing outward
through either mouth clears only that tunnel state once the trailing body edge
has cleared the line. A landing/resize that moves only the center back over the
entrance therefore cannot release the ball while it is still inside.
The gates face inward, so a player can spindash in from either end. An outward
airborne crossing can release a gate whose inward setting requires ground.

Inside, slope forces and ordinary friction continue. The final friction step
that would stop rolling is withheld, retaining the existing residual speed
without supplying a minimum speed or launch impulse. Landing keeps the ball
until exit, even where a shorter character could fit standing. Braking and
reversal inputs remain active. An actual zero-speed stop clears tunnel retention
and uses ordinary stand/duck clearance, allowing a fresh spindash under a roof.
This lets moving walk-ins reach the curved descent without stranding a stopped
player. Charging, other scripted roll states and control locks retain ownership.

| Setting | Effect |
| --- | --- |
| Subtype bits 0–1 | Line length of 64, 128, 256 or 512 pixels |
| Subtype bit 2 | Cross up/down instead of left/right |
| Subtype bit 5 | Require a grounded player |
| X flip | Enter left/up instead of right/down |

Place the line just outside the low roof. An accepted crossing keeps the
feet fixed while it changes the player's radii. Debug uses the shared ring
marker. SonLVL shows the full line and an arrow for its inward direction.

## Running discs

`$A1` controls the terrain wheels in Scrap Madness and Metallic Madness. The
level supplies the solid wheel and its art; the object supplies attachment,
surface-speed limits and an optional orbiting spot. Changing its dimensions
changes the capture ellipse and spot orbit. It does not resize the terrain.

The word subtype is `SSSS ---H XXXX YYYY`:

| Bits | Setting |
| --- | --- |
| 0–3 | Full capture height: `(value + 1) * 16` pixels |
| 4–7 | Full capture width: `(value + 1) * 16` pixels |
| 8 | Hide the spot when the terrain supplies all the art |
| 9–11 | Reserved, preserved |
| 12–15 | Signed spot speed, `-8..7`, in `$80` angular units per update |

Negative speed selects counterclockwise riding; zero or positive selects
clockwise. Each direction retains the original 4–15 pixels/update surface-speed
limits. `$4088` is the original 144×144 SMZ controller, `$C088` reverses it,
and `$0188` is the hidden MMZ preset. Each axis supports 16–256 pixels.
MMZ2 controller centers follow the actual collision cross-sections; its importer
retains those alignment corrections.

A rectangular reject precedes the exact ellipse test. Equal radii use a cheaper
circle test; the constructor caches the comparison limit and owner token.
Each actor has an independent attachment byte. Airborne/hurt actors and points
outside the ellipse cannot acquire its minimum speed. An overlapping controller
keeps the current owner, and releasing or unloading one clears only its own
token. Tails's existing shared-disc following continues to use that token.

Construction selects a visible or hidden routine pointer once. The live entries
have explicit rider passes, avoiding table dispatch, visibility tests and a
shared-helper call each update. Hidden controllers skip sprite/orbit work.
The visible entry checks unload before moving its spot. Its orbit radius on
each axis is `max(0, capture_radius / 2 - 12)`, preserving the original 24/16-pixel
orbits for 144/112-pixel controllers. Bounded signed-word sine products retain
the original negative rounding.

## Invisible walls and hurt regions

`objects/Common/54 & AC Invisible Blocks.asm` shares low-byte geometry and the
Debug mapping between two families. `$AC` remains a harmless solid wall. `$54`
is a pass-through hurt region, restoring the role of the older S1/S2 lava tag
with independently configurable dimensions rather than two/three preset sizes.

The full subtype is `TTSS`: `TT` is a byte, and `SS` holds the existing invisible
wall's width/height nibbles. Full width is `((SS >> 4) + 1) * 16`; height is
`((SS & $F) + 1) * 16`. Each spans 16-256 pixels, centered on the placement.

| TT | Damage kind | Matching shield |
| --- | --- | --- |
| `$00` | Legacy | None: every shield absorbs/pops |
| `$01` | Water | Bubble |
| `$02` | Fire | Fire |
| `$03` | Thunder | Lightning |
| `$04-$FF` | Reserved, legacy fallback | None |

Matching immunity requires the actor's active-shield bit as well as the type
bit. Every other shield absorbs the ordinary hit; without one, normal ring
loss/death applies. Each live actor is checked independently, using ordinary
miniature/duck touch bounds, damage flashing, invincibility and Insta-Shield
protection. Hurt/dead, absent or negatively locked actors are skipped. Debug
suppresses damage and displays the shared outline/icon. No solid physics or
collision-table size ID is attached to the region. GHZ4 Debug includes all four
32x32 presets; SonLVL exposes the full word and reserved-byte round trips.

## Shared checkpoint and time poles

`$79` is the single placement ID for checkpoints, PAST posts and FUTURE posts.
`objects/79 Lamppost.asm` selects a direct state once during construction; it
shares proximity, placement-state handling, lifetime and the Sonic 1 body.
Time poles never enter `Lamppost_StoreInfo` or change checkpoint ordering.

| Word subtype bits | Meaning |
| --- | --- |
| 0–6 | Checkpoint number, increasing along the route |
| 7 | Checkpoint camera lock on respawn, retained from the old object |
| 8–9 | 0 checkpoint, 1 PAST, 2 FUTURE; reserved 3 uses checkpoint behavior |
| 10 | First color of the checkpoint portal flash (0 red, 1 yellow) |
| 11 | Required path: 0 primary `$C`, 1 secondary `$E` |
| 12 | Enable the per-actor collision-path filter; used by MMZ2 time poles |
| 13–15 | Reserved, preserved |

Either live actor can activate a pole independently. Dead, missing or locked
actors, Debug placement and the global interaction override are rejected.
Checkpoint contact retains X `[-8,8)`, Y `[-64,40)`; time poles use X `[-22,22)`
with the same Y interval. The optional path filter examines the contacting
actor's own `obTopSolidBit`, so Sonic and Tails cannot borrow each other's path.

Checkpoints save the existing engine snapshot at the post's coordinates and
consume bit 0 of their own placement entry. The orb starts blue. Touching
the checkpoint turns it red, and its temporary ball uses a 32-step
radius-eight ROM orbit twice around the top cap. The ball starts and settles
at the seated position and draws in front of the cap. Both sides validate
reciprocal slot ownership. Consumed and earlier checkpoints reload red.
Scripted and Debug posts have no handle and never touch a real placement's
persistent state.

A newly activated checkpoint with at least 20 rings creates the S3&K bonus-entry
star ring. Four stars share one composite SST and copy the post's center at
Y minus `$30`. The portal drives the orb's red/yellow flash every four updates,
including during the opening orbit. The orb goes red when the stars expire,
are culled, or are entered. A reciprocal slot link keeps the color tied to
that portal. Their source motion is the S3&K
`sub_2D3C8` / `loc_2D47E` sequence at skdisasm commit
`5ce792968973cdf6a5b4858a01d28af9d9f151b7`: angle advances ten per update,
expansion lasts 128 updates, full size lasts through update 384, and contraction
ends at 512; leaving the normal object retention band retires the group early.
Touch becomes active at 128. Only the living main actor enters,
including solo Tails. Companion contact, Debug, input locks and act completion
cannot force entry. Allocation failure leaves the checkpoint functional; loaded
or consumed checkpoints do not reopen a used entrance.

The first star set enters the existing rotating S1 stage. The other two sets
and S3&K bonus rooms remain unimplemented. [Special stage](Special-stage.md#checkpoint-round-trip)
owns the entry/return snapshot, live-placement suspension and consumption lifetime; [Sprites and VRAM](Sprites-and-VRAM.md#checkpoint-and-time-pole-art)
owns the shared four-tile DPLC slot.

Time poles consume their own bit 0, arm `TimeWarp_Direction` (`-1` PAST, `+1`
FUTURE), spin through the original eight-pose sequence at two updates per pose
for 60 updates, then retain the reversed head. Reloading a consumed post never
rearms travel. The primary player charges at an absolute ground speed of
`$600` for 210 consecutive updates. The shared star trail shows the charge.
Slowing down resets progress. An interruption after 90 updates spends the
pole. The Past generator determines which Future loads.

An era change uses the ordinary level loader, skips the act card and carries
forward the ring count and play time. Its [act/effect art requests](Levels.md#per-act-art)
still run without the card. A clear destination preserves position
and momentum. If neither collision path has clearance, entry uses the act
start. The destination begins without the old era’s checkpoint. Ring
collection flags survive visits back to an era and reset on a normal restart.
[Sprites and VRAM](Sprites-and-VRAM.md#checkpoint-and-time-pole-art) owns the
body/head allocations. The act must load the sign-head bank.

## Staircase blocks

`$78`, `objects/Common/78 Staircase.asm`, combines the retained SLZ/CPZ/DEZ
staircase draft with DEZ's 32×32 metal block. GHZ Act 4 loads its artwork and
provides all eight Debug presets. Other acts need the staircase PLC added
before using a placement; SonLVL previews alone do not load game art.

Only subtype bits 0–2 select behavior; the rest of the word is preserved.

| Subtype | Activation | Motion |
| --- | --- | --- |
| `$0` / `$4` | Top contact, then 30 updates | Down / up |
| `$2` / `$6` | Underside contact, then 60 updates with a four-update jiggle | Down / up |
| `$1`, `$3` / `$5`, `$7` | Automatic | Down / up |

The origin is the leftmost block center. Four centers are spaced 32 pixels
apart; their completed displacements are 128, 96, 64 and 32 pixels. X flip
reverses that progression without moving the placement anchor. Y flip changes
the artwork, not the activation side or movement. The editor shows waiting
modes flat and automatic modes at their completed positions. Both characters
can activate any of the four full-solid blocks.

Construction follows S3&K's incremental allocation: initialize the root, then
create up to three children in later SSTs. Allocation failure keeps the blocks
already created; it does not rescan or retry when room becomes available later.
This preserves parent-before-children update order without a preflight pass.
All members use the root's original X for culling. Four reciprocal handles at `$44-$4B`, the root's code
and its initialized routine validate ownership before a member reads the offset
table. Orphans retire before display, including after reuse by another staircase.
The private fields are listed under [composites](#composites-and-other-records).

## MMZ object variants (experimental)

Six original families retain their placement IDs and add a CD variant in
zone `$0F`, or when subtype bit 8 is set elsewhere with compatible PLCs:

| ID | Low subtype bits | Behavior |
| --- | --- | --- |
| `$1B` | 0-6, 7 | 1-8 crumbling columns; bit 7 selects a static full-solid block |
| `$B0` | 0-3, 7 | Existing payload presets; bit 7 selects a 64px patrol instead of 80px |
| `$A5` | 0-1 | 0/2: small crusher; 1: tall launcher; reserved 3 safely uses small |
| `$A5` | 2-3 | Small: phase rates 4/8/16/32; tall: bit 2 selects 4/8, bit 3 selects 60/90 pause |
| `$A5` | 4-5, 6, 7 | Initial quarter phase; 32/48 amplitude; strong/weak launch |
| `$A6` | 0-7 | Initial delay in 30-update steps; one platform per placement |
| `$A9` | 0, 1 | Moving five-member curve; otherwise bit 1 selects a fixed pair |

Vanishing platforms, fixed flippers and both conveyor paths share member
setup and sprite updates. The flipper and conveyor formations use the allocator in
`objects/Common/Platform Groups.asm`. Preflight checks the full group before changing
any slot. The root owns the placement and up to seven reciprocal child links.
Children validate that link before running. Despawn releases each member's
actual riders. The rectangle still uses its original corner velocities and
fractional positions. The curve stores only the 223 signed XY pairs in its
first half and gives each member its own position on the first draw.

Every `$A6` placement uses one phase update for animation, top support and
release. The SBZ/SMZ subtype sets its level-clock phase and visible duration.
The MMZ variant sets its first delay from its own load and keeps a 120-update
solid hold. Adjacent placements can use separate delays to build a staircase.
The [spinning platforms](#scrap-madness-spinning-conveyor) share MMZ top
support in every configuration.

The stomper advances its pose before the single shared contact pass. Riders
and ceiling clearance use the same position as the displayed body. The
sinusoidal profile uses two 256-byte signed-height tables. The tall body
selects 60 or 90 updates at the extrema.
At phase `$210`, it launches each actual rider independently with `-$1000` or
`-$A00` velocity. The rider's standing index must still match the body.

Both bodies use the [shared upward rider clearance](Players-and-effects.md#upward-rider-clearance).

Obj20 retains the owner's existing morphing-platform rewrite, seven CD poses,
palette-adapted eight-tile CD art, phase table and standing helper. Its direct
running entry counts down the current pose and derives the wrap point from
the end of the table. The constructor's MMZ check
only selects the relocated `$478` bank: the original `$3C0` slot is occupied by
MMZ's resident enemy atlas. No alternate artwork is selected or imported.

Approach collision always includes the original sixteen-pixel character reach.
`SolidObject_MorphPlatform` already tests retained riders against `obActWid`,
so standing bounds stay at the visible radius. A global standing-mask check
incorrectly made one rider narrow the other character's new side contacts;
removing that check retains each actor's own standing-edge behavior. Propeller
blades inherit their parent’s act-selected art base. Their four phases last
4, 72, 4 and 72 updates. Entering the damaging phase restarts the six-frame spin.

The `$1B` floor shares the rider trigger, delay and top contact for slab and
column breakup. Both use the ledge's single-piece initializer and standard
object gravity. A slab breaks all at once and its first piece retains support
until its fall begins. Each column releases two 16px pieces and shrinks the
stationary surface. Both support relationships are checked against the new
extent. Invalid widths use one column. A full pool still consumes the column.

The `$B0` carrier uses one fall and roll loop for both terrain-following and
bounded patrols. Both use 1.5px/update, the same terrain/payload probes and
the eight ordinary payload presets. A bounded patrol centers on its landing
point, checks clearance before reversing and limits travel to 80px on each
side, or 64px with bit 7 set. The mount table owns payload subtype and facing.

The wheel keeps its child as a signed SST link at `$2E`. Its full expected
routine at `$30` doubles as the allocation history. Two zero fields allow a
retry. Losing the child clears the link and placement handle while retaining
the routine, so the payload stays spent. A spring may change its routine
once, to the orientation selected by the recipe. The placement handle and
live routine must still match before a wall probe, carry or deletion.

The wheel keeps the previous X/Y words at `$34/$36`, mount Y offset at `$38`,
and signed horizontal and vertical bounds at `$3A` and `$26` respectively.
Landing X, patrol range and the pending turn occupy `$3C–$3F`. The range
and rollback position must coexist on a blocked endpoint. `$40–$4F` are free.

### Shared saws

Scrap Madness and Metallic Madness Act 1 use the same `$A4` movement code.
Each act loads its own blade bank. The subtype word uses the following nibbles.

| Field | Setting |
| --- | --- |
| `000X` | Zero holds the blade in place. In continuous motion, `$1` through `$F` move at 0.25 through 3.75 pixels per update on each enabled axis. In timed motion, the value is the number of 10-update pauses at each endpoint. |
| `00X0` | Bit 4 enables timed motion. The blade travels at 1 pixel per update and pauses at both ends. Bit 7 starts at the far endpoint. Bits 5 and 6 are free. |
| `0X00` | `$0` horizontal, `$1` vertical, `$2` diagonal, `$3` stock clocked horizontal, `$4` stock clocked vertical, `$5` stock speeding from left, `$6` stock speeding from right. The four stock modes use their own timing when the value is nonzero. |
| `X000` | Free. |

X and Y flips choose travel signs independently for horizontal, vertical and
diagonal sweeps. The placement is the initial endpoint. A clip on the final
step keeps the endpoint exact even at a fractional speed. Bare blades span
80 pixels per enabled axis. The MMZ1 diagonal blade keeps its rail, 73-pixel
stroke, one-pixel birth displacement and distance-driven extension frames.
Bare MMZ frames reuse the resident blade tiles. The rail uses a reciprocal
child slot.

Existing SMZ placements were converted to `$0000`, `$0301`, `$0401`,
`$0501` or `$0601`. MMZ1 uses `$0216` or `$0296` to preserve the stock
60-update pause and starting endpoint. To update a layout saved before this
format change, run `python build_tools/object_layout.py --legacy-saws scrap FILE`
for an SMZ layout or use `metal` for an MMZ1 layout.

### Mecha-Bu

`$B8` selects Mecha-Bu in either MMZ act. Low subtype bit 0 selects an
alternating blade (61-update holds) or a fixed low blade; placement X flip
mirrors its reach. `objects/Enemies/B8 Mecha-Bu.asm` owns the named body
and blade fields and direct update entries. The body retains CD's 16.16
`$5000` steps and 410-update reversals, one-pixel initial fall, floor following,
and 32-visible-update buzzing cadence. Its normal hitbox is 16 by 14 half-size;
the separate harmful blade reuses the existing 12 by 16 hitbox.

The constructor allocates its sole child before exposing either part. A full
pool leaves the untouched constructor and placement handle ready to retry.
Only the body owns a placement; unload deletes a child only when both handles
agree. The blade accepts the body's full fall/walk entries and validates the
reciprocal child field, so a destroyed or recycled same-family parent cannot
adopt it. The blade caches its signed reach until its pose changes. The body
applies that offset after moving, including when the blade ran first. Both actors can
break the body and are hurt by the blade through ordinary touch response.

Good Future currently suppresses this enemy. CD's generator-dependent seed
replacement remains pending. The importer now supplies six Act-1 and five
Act-2 source placements, including facing and era masks. Both forms are
available in both MMZ Debug lists and SonLVL definitions; the existing shared
48-tile Mecha-Bu bank is reused without another art copy or PLC.

### Shared spike collision paths

All fourteen S1/S3&K spike arrangements on object `$15` use their ordinary
solid dimensions and directional contact damage. The high-byte path flags
`$1000` (filter) and `$0800` (secondary) apply independently of arrangement,
movement and placement flips. Collision and rider release are evaluated for
each player; primary-only objects draw in front of the path cover. The MMZ
layouts use stationary arrangement `$00` with their original path and era
flags. The former shallow `$E0` arrangement is no longer used.

### Size-changing lasers

`$BF` uses subtype 0 to shrink and subtype 1 to grow. The emitter sends a
pulse every 30 updates and retries if the object pool is full. Each pulse
travels four pixels per update and grows in 16-pixel sections. Its 112-pixel
limit leaves a visible gap between travelling pulses. On impact the
beam and spark meet the floor, then the beam loses sections as its tail
continues down. Both variants draw behind the nozzle and the players.

Each beam can change either player, including a controller-2 companion.
Contact causes a brief recoil and keeps rings and shields. Growth waits for
clearance on the actor’s current collision path. See
[Miniature players](Players-and-effects.md#miniature-players) for the shape
and persistence rules.

### MMZ2 animals and goal marker

`$0E` subtype zero retains the released-animal and score logic. MMZ pairs
the sheep with the Bear movement profile and the dove with Bird. The placed
versions use subtypes 1 (dove) and 2 (sheep). They share the Future layout
mask, so the constructor checks for Good Future before activating them.
They have no collision or score. The opening pair waits for level setup,
the title card and the pattern queue to finish. The running states need
no further art checks.

The dove travels a lower semicircle of radius 128, holds each endpoint
for one extra update and changes wing pose every four updates. Its center
controls unloading. The sheep hops at one pixel per update with initial
vertical speed `-$400` and gravity `$20`. It reverses on each landing.

`$C3` in `objects/7E Signpost.asm` acts once when the primary player
reaches its X with relative Y in `[-128, 127]`. It clears the time-pole
direction and charge and sets the left camera limit and target to the
current scroll X unless a stronger lock already applies. The timer, finish
spin and results stay with [the signpost](#signpost).

### MMZ2 spike crusher

The compound crusher (`$BD`) at `$1A80,$010C` remains overhead until
either actor reaches the shaft below it. The panels lower half a pixel per
update and each stops against the terrain on its own floor probe. The two
end panels retain their dedicated backing collision. Their
undersides have separate damage boxes that retire when their panel lands
or another group takes its slot.

The main placement releases four more groups at 300, 600, 840 and 1080
eligible updates, waiting when both players leave the shaft. Each group uses
a different arrangement from the same resident sheet and two-player
collision code. The full resting assembly is available in Debug and SonLVL.

### MMZ1 seesaw trap

Either player can activate the cap of `$BC`. As the cap lowers through five
poses, the trap launches a ball straight overhead. It becomes harmful at the
apex and settles back into the base. The cap, base and ball share an atomic
group allocation and unload together. The cap uses the common two-player
solid handling throughout its stroke.

The three all-era placements are at `$0C4A,$01C5`, `$0CBE,$01C5` and
`$1280,$06D3`. Debug and SonLVL show the resting group. Good Future swaps the
existing seesaw art overlay at the same tile indices.

### Poh Bee

Poh Bee (`$BE`) patrols and bobs at two rates. The fast variant carries two
pendulums and the slow variant carries one. Each spiked tip uses the shared
touch response for both players. The links are sprite composites, drawn from
the same resident atlas. Each link keeps its frame from construction. Only its
position changes with the tip’s angle. The five authored
placements retain their era masks. Good Future suppresses the enemy itself.

### Dango and Twin Walker

The Act-2 Dango (`$BA`) uses low subtype bit 0 for its fast or slow shell.
Either character can trigger its windup at a facing-relative horizontal distance
of 0–127 pixels and a vertical distance of -128–127 pixels, including vertical
wrapping. Missing, dead and negatively controlled scripted actors are excluded;
Debug placement and the 30-update post-uncurl cooldown also suppress detection.
The body uses the ordinary enemy touch response. A rolling character bounces
off the tucked shell and sends Dango in the opposite horizontal direction.

Moving and redirected shells share the looping animation for their variant.
Clear ground does not time out into uncurling: the original CD finite shell
script belongs to its stationary spin-up, not to sustained movement. This port
retains its existing shorter startup and starts moving directly after curling.
On a known slope, the horizontal step is the nominal speed times the absolute
cosine of the support angle. Flat floors and special angle markers use the
full horizontal step. Wall penetration or a candidate floor correction outside
-7 through +6 pixels rolls back the exact fixed-point step, then reverses a
walking Dango or uncurls a rolling one. Uphill angle alone does not reject an
otherwise valid step, matching CD's wall/floor acceptance rules. Losing current
support instead preserves momentum and enters the falling state. Good Future
suppresses the enemy, as for Mecha-Bu. Both shells use the existing Dango atlas
module and have Debug and SonLVL previews.

Twin Walker (`$BB`) uses two top-solid feet 64 pixels apart. Boarding the
moving end triggers one of twelve steps. The far end is its pivot until the
moving foot lands on terrain. The feet then exchange roles. Each end owns
its riders independently, and all seven links share one composite SST.
The constructor waits for both helper slots before writing either one.
The root owns the placement and releases its riders and owned helpers on unload.
All three slots share the [on-demand art](Sprites-and-VRAM.md#twin-walker).

### Bomb / Bigbom

`objects/Enemies/AE Bomb.asm` owns the single `$AE` placement family. Its word
subtype selects the body once; burning fuses, debris and flash effects have
direct internal entries and never interpret placement subtypes as routines.

| Subtype bits | Meaning |
| --- | --- |
| 4–7 | `$0`: Bomb; `$1`: Bigbom; reserved values use Bomb |
| 0–3 | Zero: original speed; 1–15: quarter-pixel steps, 0.25–3.75 px/update |
| 8–15 | Bigbom: 0 normal patrol, 1 short patrol, 2 scripted charge; other nonzero values use short patrol |

Zero-speed selection retains Bomb's 0.0625px patrol and Bigbom's 0.625px patrol
or 2.5px scripted charge. X flip selects facing; Y flip selects a ceiling walker.
Both sizes follow their surface and reverse at an unsupported edge or a rise
outside −7..7px. Rejected moves restore the complete fractional X coordinate.
Each actor is checked independently; dead actors and Debug placement are ignored.
The scripted Bigbom's trigger, body and debris use each actor's own primary path.

Bomb retains its 1536-update walk interval, 180-update pause and 144-update fuse,
with four original shrapnel velocities and `$18` gravity. Bigbom retains the
205/26-update patrols, 26/16/26/19 gait holds and 231-update charge. It arms for
30 updates, holds the lit fuse for 60, lowers it for 77 at 0.3125px/update, then
retires it on the next update. Its flash starts 30 updates later, seven original
fragments follow one update later with `$20` gravity, and the body disappears
on the next update. The common fiery explosion art loops twice in 40 updates;
this uses the engine's existing effect artwork rather than CD's explosion sheet.

The visible body also owns CD's former invisible controller state, saving one
SST per Bigbom. It owns its countdown even if a visual fuse cannot allocate.
Both sizes use body priority `$180` and fuse priority `$200`, placing the lit
fuse behind its body. Both sides validate reciprocal handles. The body places
the fuse once per update from the current timer, regardless of slot order.
Unloading the body also removes its fuse.
A full pool skips unavailable effects/fragments without invalid writes or a
stalled detonation. Debris and flash effects own no placement and outlive the body.

The importer supplies all twelve Act-2 Bigboms with original era masks and patrol
variants. Both sizes have shared SonLVL properties and appropriate Debug previews;
Bigbom requires its Act-2 bank. [Sprites and VRAM](Sprites-and-VRAM.md#mmz-enemy-art)
owns the resident banks; neither size uses DPLCs.

## SST and dispatch

Each object status table (SST) is `$50` bytes. The pool contains 23 reserved and
89 dynamic slots, bounded by `v_objspace`/`v_objspace_end`; dynamic slots start
at `v_lvlobjspace`. `TempArray_LayerDef` follows the pool in Mode 1; terrain blocks live
in CD PRG RAM, with Word-RAM load staging named `v_16x16`. Absolute addresses
depend on the packed RAM map; see [Mega-CD](Mega-CD.md#memory-and-ownership).
Use `object_size` for pointer arithmetic;
`object_size_bits` describes allocator buckets, not the actual slot stride.

| Offset | Bytes | Shared field |
| --- | ---: | --- |
| `$00` | 4 | `code` / `obID`: routine pointer, zero for an empty slot |
| `$04` | 1 | `obRender` / `render_flags` |
| `$05` | 1 | `obRoutine` |
| `$06` | 1 | `height_pixels`: display half-height |
| `$07` | 1 | `width_pixels` / `obActWid`: display half-width |
| `$08` | 2 | `obPriority`: queue tier in multiples of `$80` |
| `$0A` | 2 | `obGfx`: tile base and VDP attributes |
| `$0C` | 4 | `obMap`: mapping pointer |
| `$10` | 4 | `obX`: integer and fractional X words |
| `$14` | 4 | `obY`: integer and fractional Y words |
| `$18`, `$1A` | 2 each | `obVelX`, `obVelY` |
| `$1C`, `$1D` | 1 each | `obHeight`, `obWidth`: collision radii |
| `$1E`, `$1F` | 1 each | `obTimeFrame`, `obAniFrame` |
| `$20`, `$21` | 1 each | `obAnim`, `obPrevAni` |
| `$22` | 2 | `respawn_addr`: placement-state handle (index + 1), zero for dynamic objects |
| `$24–$25` | 2 | `obFrame` / `mapping_frame`, unsigned mapping index |
| `$26–$27` | 2 | `obAngle` uses the high byte or the full word for 8.8 precision |
| `$28`, `$29` | 1 each | `obColType`, `obColProp` for NPCs |
| `$2A` | 1 | `obStatus` |
| `$2B` | 1 | `shield_reaction` for harmful NPCs |
| `$2C` | 2 | `obSubtype`: complete word; no universal secondary-subtype byte |

Read and replace `obFrame` as a word. The 68000 stores the high byte at
`$24` and the low byte at `$25`. Zero-extend byte-sized script entries
before writing the word. Memory bit operations on the low eight bits use
`obFrame+1`. A word write at `obRoutine` would be unaligned.

Scenery stores the frame in the last word of each 12-byte `Scen_Conf` row.
The eight-byte `Springs_Config` row holds a code pointer, animation byte,
routine byte and frame word. The wheel carrier reads only the code pointer.

Screen-space Y uses `obScreenY` at `$12`. Display bounds are independent of
collision radii. Objects may overlay fields for services they do not use.
[Composite sprites](#composites-and-other-records) still pack coordinates
across this area, including the `sub4_x_pos` word at `$24–$25`. The overlap
only matters within a single SST. A platform and its composite chain have
separate base addresses, so each can use those offsets independently.

An object that needs a second state machine defines its own named byte in
`$2E–$4F`. Check its private words, pointers, embedded sprites and any helpers
that access it through a parent or child. For example, the Aquis body uses
`Aquis_phase` at `$3E` after its wing pointer, while its cling effect uses
`Aquis_clinging` at `$2F` between two timers. `AnimateSprite` handles
`$FC–$FF`. Its `afRoutine` command advances `obRoutine` by two. The title
intro uses it to step directly from animation to movement.

`ExecuteObjects` updates reserved slots 0-5, then 9-22 and the dynamic pool.
Shields in 7/8, star child construction and the separate tail in 6 follow the
finished movement pass. Every live object still updates once; see
[effect timing](Players-and-effects.md#water-and-shared-effects).

`ExecuteObjects` calls the longword `code` directly. Placement IDs remain bytes;
`Obj_Index` resolves them only when spawning. Internal `obRoutine` state machines
remain valid. Existence/deletion checks must access the full longword: the high
byte of a live ROM pointer is usually zero. Test helpers' `layout_id` is only a
reverse projection for fixtures.

Wanderers (`$40`) share direct fall/patrol code pointers: Anton (`$00`,
`$80` damaged), Motobug (`$01`), and Yadrin (`$02`). Initial fall uses a `$38`
gravity increment and Caterkiller's `$800` applied speed cap, without applying
horizontal patrol speed. First floor penetration snaps Y to the surface,
clears the Y fraction and speed, and starts patrol immediately for Anton or on
the following update for Motobug/Yadrin. Falling below the `$800` vertical
period unloads the object instead of wrapping it to the top. Ground movement
commits the proposed 16.16 X only if its floor distance is in `-8..8`.
Anton reverses immediately; Motobug and Yadrin share a 60-update pause before
reversing. Yadrin also uses a staggered wall check and has no smoke. Its red/blue art uses the shared player palette (line 0), not stage line 1. Anton's
normal/damaged speeds remain `$100`/`$80`. There is no spawn-relative patrol
limit: `MarkObjGone` uses current X and the placement manager's spawn-window check.

Snailbot's animation tails push `MarkObjGone(pc)` with `pea`,
then branch to `AnimateSprite`; animation returns into the lifetime/display service.
Both helpers consume ordinary return frames. Do not use that continuation form
with a helper that discards or rewrites its caller's frame.

Player meanings overlay the same SST. The complete player map is in the constants;
notable shared-service fields are:

| Offset | Bytes | Player meaning |
| --- | ---: | --- |
| `$28` | 2 | `obInertia`, replacing NPC collision type/property |
| `$2B` | 1 | `scroll_delay_counter` |
| `$2C` | 1 | `air_left` for companion Tails |
| `$2E`, `$2F` | 1 each | `obControl`, `obStatusSecondary` |
| `$32` | 1 | `move_lock` |
| `$33` | 1 | `flashtime` (post-hit invulnerability / blinking) |
| `$34`, `$35` | 1 each | `invtime`, `shoetime` (one tick per eight level frames) |
| `$36`, `$37` | 1 each | `next_tilt`, `tilt` |
| `$38`, `$39` | 1 each | `stick_to_convex`, `spindash_flag` |
| `$3A` | 2 | `spindash_counter` |
| `$3C`, `$3D` | 1 each | `jumping`, `standonobject` slot index |
| `$3E`, `$3F` | 1 each | `obTopSolidBit`, `obLRBSolidBit` |
| `$40`, `$41` | 1 each | `tails_hidden`, `player_unfolding` |
| `$42` | 2 | `player_dust_ptr` |
| `$44`, `$45` | 1 each | `default_y_radius`, `default_x_radius` |
| `$46` | 1 | `character_id` (Sonic 0, Tails 1, Knuckles 2) |
| `$47` | 1 | `double_jump_flag`, also `tails_flight_flag` or `knuckles_glide_flag` |
| `$48` | 1 | `tails_flight_energy` or `knuckles_glide_turn` (turn angle, climb timer or pull-up step) |
| `$49` | 1 | `conveyor_applied` |
| `$4A` | 2 | `knuckles_wall_x` for horizontal displacement while climbing |
| `$4C` | 1 | `player_air_follow`, [companion flight trigger](Players-and-effects.md#tails-and-companion-control) and used bit |
| `$4D` | 1 | Free in the player SST |

Word/long operands must be even and fit within `$00-$4F`. Object-private `objoff_XX`
aliases name actual offsets; check the services using them before adding state.
A full slot clear or copy covers 20 longwords.

All object subtype reads, writes, comparisons, updates and child copies use
words. The word occupies the former `$2C-$2D` pair without moving other fields
or changing the slot size. A handler may define primary/secondary settings
inside that word; its masks and shifts belong to that object. Existing packed
bit-7 flags are tested explicitly after a word load, rather than relying on
the word sign bit. An object that uses just the low subtype byte as a frame
must keep the high settings out of the mapping index. The W.I.P. button's external
override is also a word, at its private `$3C`; its `$38` validity and `$3A` used
flags retain their positions.

## Placement format and ownership

The `om*` offsets describe the eight-byte ROM placement record, not an SST.
They remain explicit `equ` offsets. Separately, `ObjectLayout_YCoordinateMask`
(`$0FFF`) extracts bits 0-11 of the word at `omY`;
`ObjectLayout_LoadAtAnyYMask` (`$8000`) selects its vertical-load-bypass bit 15.
These masks are neither offsets nor record sizes. Debug has its own record.

Top-level `level/objects/*.bin` files use the custom Mystic Island format:

| Offset | Bytes | Meaning |
| --- | ---: | --- |
| `$00` | 2 | X, sorted ascending |
| `$02` | 2 | Y in bits 0-11; platform mount bit 12, X flip bit 13, Y flip bit 14, any-Y loading bit 15 |
| `$04` | 1 | Full `$00-$FF` object ID, including the null constructor at `$00` |
| `$05` | 1 | Presence: Past `$20`, Present `$40`, Future `$80`; platform mount low five bits |
| `$06` | 2 | Big-endian subtype word |

End each file with `FFFF 0000 0000 0000`. `ObjectLayoutBoundary` adds a backward
boundary outside the editable data. Empty acts still require the end record.
Act selection uses four pointers per zone. All converted placements use `$E0`,
appearing in every era. Zero presence bits disable a placement. Good and Bad
Future share the Future bit, as in Sonic CD. Project `Current_Timezone` values
remain Present=0, Past=1, Good Future=2, Bad Future=3.
The mask and three-bank ownership follow scddisasm
[`CheckObjTimeZone` and `SpawnObject`](https://github.com/sonicretro/scddisasm/blob/f8cf3f0af7bf419d18182ba98554f09307ad3cc6/src/Level/Object%20Spawner.asm);
our full IDs and Y flags retain their S3&K meanings.

SonLVL uses `objectfmt=Custom` with `Common/ObjectLayout.cs`. It preserves
full-byte IDs, our Y flags, the complete subtype and timezone mask. Its raw
Subtype field is a 16-bit hex value; named object properties operate on their
own fields without discarding other bits. See the [editor guide](../SonLVL%20INI%20Files/README.md).
`build_tools/object_layout.py` owns the tools' binary codec and an explicit
`--from-s3k` conversion command. Original-game importers decode their original
source format and emit the new format; do not reinterpret original S1/S2 data
as already converted records. Debug's separate records are now 14 bytes and
also carry a word subtype, including the bonus-stage ring entry.

The camera is rounded into `$80`-pixel loading bands. The retained X interval
runs from one band behind to `$280` ahead; the Y range is `$80` above through
`$200` below. The X right edge is exclusive, Y edges inclusive. Any-Y objects
bypass the vertical test. Use this for origins far from their visible parts.
[Signposts](#signpost) always carry this flag in the layout.
The existing vertical wrap period is `$800`.

Horizontal/vertical movement and large camera jumps advance matching layout
and respawn pointers. A full pool schedules a stationary retry. Normal object
lifetime checks remain X-based: vertical filtering does not add automatic
Y-based deletion to every object.

Both build configurations use three state banks, one for
each era, with one byte per placement. Good and Bad Future share the third
bank. Mode 1 stores three `$300`-byte banks at `MCD_ObjectRespawn_Sub`;
cartridge mode stores three `$180`-byte banks at `Object_Respawn_Table`.
Bit 7 marks loaded/consumed, with seven local-state bits. `respawn_addr` stores
index + 1, and zero means dynamic/Debug-owned. Use `Object_RespawnRead`,
`Object_RespawnConsume`, `Object_RespawnRelease` and `Object_RespawnBump`;
`Object_PlacementX` retrieves the original placement X. Never reinterpret a
handle as an MD pointer. The Mode 1 `MCD_*` labels remain same-address aliases
for existing diagnostics. The [Mode 1 target](Mega-CD.md#build-target)
requires CD-owned storage and execution while preserving the object-facing contract.

- Preserve the handle on initialization and leave its loaded bit set.
- `UnloadObject` releases the loaded bit and deletes a reusable out-of-range SST.
- `DeleteObject` consumes a destroyed/collected placement until the table resets.
- Check for zero before using persistent state; Debug objects have no entry.
- Children do not share the parent's respawn ownership. Delete packed helper SSTs
  directly: their overlaid `$22` bytes are child data, not a placement handle.

Normal level entry clears all era banks. A time warp rebuilds the SST pool
and retains persistent placement bits, including consumed poles and monitors.
The loader releases the outgoing pool’s loaded bits and scans the destination
era. Enemies that use only the loaded bit can respawn on a return visit.
Constructors must handle helper-allocation failure without leaking
partial parents or loaded bits.

## Display queues and object lifetime

`DisplaySprite` queues an SST address. `Render_Sprites` reads that SST later in
the frame; it does not retain a copy of its mappings or flags. Deleting a queued
object and reusing its slot before rendering can therefore expose an initialized
code pointer with uninitialized mappings. The renderer's zero-code check cannot
make that sequence safe. A null mapping may take the ROM's initial `$FFFF` offset
and cause an odd-address word read.

Check the complete update and caller continuation against these six patterns:

| Pattern | Required lifetime order |
| --- | --- |
| Display followed by a range/delete test | Cull first; tail-call display only on the surviving path. |
| Display followed by a shared culling helper | Let the helper draw its surviving object; callers must not queue first. |
| Falling fragment display followed by a visibility/delete test | Test visibility before queuing the fragment. |
| Projectile display followed by a boundary/delete test | Test the boundary before queuing the projectile. |
| An earlier child displays before a later owner deletes it | Remove its queued headers before clearing or reusing the SST. |
| A called state deletes, then returns to an unconditional display tail | Make deletion terminal for the entire update, using tail dispatch or unwinding every intervening return frame. |

Ordinary self-deletion should remain `UnloadObject`/`DeleteObject` after the
range/state decision and before any display. Constructors that roll back helpers
which have never drawn can use `DeleteObject2` directly. Do not add a queue scan
to every ordinary delete or a new mapping check to every renderer iteration.

Use `DeleteQueuedObject` (`a0`) or `DeleteQueuedObject2` (`a1`) when an owner can
retire an SST that has already displayed. They remove every queued address inside
the full `object_size` range from all eight priority tiers, including duplicate
entries and embedded monitor headers, then clear the SST. They preserve
`d2-d3/a3-a4`; `d0-d1/a1` retain ordinary deletion's scratch contract. Release
riders and validate reciprocal ownership before calling them. Packed children
must not release the parent's placement handle.

This permits independent helpers on either side of their parent in the SST pool.
Allocating children only after the parent is sufficient only when that ordering
is a deliberate, maintained contract. Root-driven sprites that never independently
queue themselves and initialization rollbacks do not require queue retirement.

Retained W.I.P. objects are audited under the same rules, but remain unlinked from
the game. The former staircase draft is now the active [$78 staircase](#staircase-blocks),
with real art and a GHZ4 Debug entry. See [Testing](Testing.md#runtime-checks) for
the separate assembly fixture used by the remaining drafts and its artwork limits.

## Touch-collision candidates

The touch response iterator is adapted from skdisasm
[`73de97c6b55055bcb8089c1d55d006b02136f163`](https://github.com/sonicretro/skdisasm/blob/73de97c6b55055bcb8089c1d55d006b02136f163/sonic3k.asm#L20646),
`Touch_Process`, `Add_SpriteToCollisionResponseList` and
`Obj_ResetCollisionResponseList`. This replaces the ordinary per-player full
pool scan with a shared pointer queue in sparse scenes. It retains our
collision-size table, ducking rectangle, monitor rules, Tails flight attacks
and response callbacks. Terrain and full/top-solid collision remain separate.
Successful boss hits reverse the attacker's full X/Y velocity and ground speed,
matching S3&K's `Touch_Enemy`; repeated rebounds do not halve the velocity.

`ExecuteObjects` lets both player slots consume the previous object pass's
candidates before resetting the queue. `RunTouchObject` automatically registers
live dynamic hitboxes after their update; reserved SSTs and legacy composite
groups are excluded. Attachment mode (render bits 5+6) retains the body's ordinary
hitbox and remains eligible, including in the dense fallback and rolling census.
Visibility/display queuing does not control eligibility. Do not
add an explicit registration call to each imported object's ordinary update.
The dispatcher already supplies it. Its usual increasing-slot append is inline;
external insertion uses the sorted/unique helper. Each player rechecks live
collision flags/composite state, and actual contact checks the full code pointer.
Thus deletion, disabled hitboxes and composite overlays cannot become phantom
responses. Touch still processes the earliest overlapping eligible slot.

A constructor that directly initializes an already-passed child slot calls
`Touch_RegisterEarlierObject` with owner `a0`, child `a1`. It preserves the
constructor's registers and only queues earlier dynamic slots. Aquis, Skyhorse,
Octus and scattered-ring constructors need it; `FindNextFreeObj` constructors
always run later and need no hook. Mounted payloads use it after the parent's
behavior call, including enabling a formerly dormant monitor. This preserves
first-eligible-frame contact independently of child/parent slot order.

The queue occupies **50 bytes**: signed pointer-byte count plus 24 word
addresses. Source S3&K's 63-entry cap is not carried over as a collision limit.
A 25th unique candidate sets the count to `-1`, selecting a complete scan of all
89 dynamic slots. The rest of that object's dispatch pass uses the ordinary
loop without registration. Dense scenes sample four pool records per update
instead of periodically rebuilding an overflowing list in one burst. The
rolling count is advisory: a low count starts a complete live registration
pass before publishing any pointers. More than 24 observed hitboxes restart
the census early. Its cursor/count reuse the first two inactive queue entries;
no additional RAM is allocated. Neither overflow nor a full pool drops hits.
The two rectangle loops intentionally share the existing response handlers
rather than adding a mode branch to every rejected candidate.

`Collision_response_list` is allocated at `RAM_Start` in previously free MD
RAM. Existing engine globals, CD staging buffers and SST fields do not move.
The [MD RAM map](Mega-CD.md#memory-and-ownership) lists the persistent
allocations up to `Free_RAM_Start`. Queue accesses use long addressing.
Scene entry clears its count before either player can consume old data.
Capacity and probe interval are named constants in `s2.constants.asm`.

The list is a workload tradeoff, not a claim that every scene costs less.
The [touch-response checks](Testing.md#touch-response-checks) cover registration
and dense re-probes. Performance measurements must include queue construction
and both player passes, including dense-scene guard/probe overhead.

## Signpost

SonLVL and `object_layout.encode` set the [any-Y flag](#placement-format-and-ownership)
on every `$7E` placement when saving. When editing the binary directly, set
bit 15 of Y. X range, era masks and placement ownership still apply.
Flying or gliding across a single finish starts the spin before a giant
ring can remove the player. The ring needs no special handling.

| Subtype bit | SonLVL setting | Effect |
| --- | --- | --- |
| None (`$0000`) | Entry, placed | Crossing the sign's X at any height starts the finish. |
| 0 (`$0001`) | Entry, falling from sky | Drop into the arena from 32 pixels above the camera. |
| 1 (`$0002`) | Entry, SMZ2 Mecha trap | Trigger the ambush after the spin. |
| 2 (`$0004`) | Finish height, exclude lower paths | Ignore crossings at least 128 pixels below a single sign. All heights above it count. |
| 3 (`$0008`) | Multiple exits | Choose one of the alternate placed signs. This overrides bit 2. |

Enable **Multiple exits** on every alternative at the finish. Place the signs
at distinct Y positions within the same horizontal loading window. They can
share an X or be staggered. At each crossing, the sign closest to the lead
player's Y wins once the player reaches that sign's X. There is no maximum
distance. The upper sign wins an exact tie. Wrapping acts measure the shortest
distance across the seam. For three exits, the two midpoints divide the routes.

The winner removes only the other marked placed signs, including any sprites
already queued this frame. Their placement handles remain consumed. A late
slot retry also retires if a winner is active. Sky drops and unmarked signs
stay independent. Only marked signs scan for alternatives at initialization
and crossing. The first one queues the shared finish art.

A sky-drop locks horizontal scrolling at the camera's current X and stops
the act clock immediately; create it after any boss escape/arena cleanup.
This subtype does not perform boss-specific cleanup or act transitions.

For a placed signpost on a flat floor, set its layout Y 32 pixels above
the first solid row. The last opaque row of the post is at Y + 31.
A placed signpost retains the normal crossing and stationary spin.
Crossing it grounded with rightward inertia at least `$0800` (8 pixels per
update) instead launches it vertically at `-$0400`, with zero horizontal speed,
and enters the falling mode. Crossing detection also handles skipping the
old 32-pixel trigger window. Jumping past or moving slower keeps the stationary
spin. `Signpost_LaunchSpeed` and `Signpost_LaunchY` are the editable constants.
Both paths leave player controls free throughout the spin. Jumping into a
placed sign's ordinary stationary spin cannot uproot it; once launched by a
fast crossing or sky entry, it can be hit only while airborne (routine `$0A`).
Floor contact ends juggling permanently; the landing spin cannot be reset by
player hits. When the spin ends, both paths enter the same results routine
and automatically walk both characters right.
Results never wait for either character to leave the screen.
The threshold is above the ordinary `$0600` top speed; ordinary running keeps
the sign planted, while faster momentum can launch it.

The airborne path ports `Obj_EndSign` from skdisasm
[`73de97c6b55055bcb8089c1d55d006b02136f163`](https://github.com/sonicretro/skdisasm/blob/73de97c6b55055bcb8089c1d55d006b02136f163/sonic3k.asm#L176192):
gravity `$000C`, upward rolling hits from either live character, `-$0200`
vertical rebounds, horizontal rebound proportional to the hit offset, shared
32-update cooldown, 100 points and a popup owned by the hitter. Simultaneous
hits preserve both actors' awards. Allocation failure suppresses only the
popup/sparkle. Camera edges and terrain walls reflect horizontal movement.
Orbiting sparkles spawn every four VInts, use the resident ring art, alternate
depth and expire after 32 updates. Our existing signpost mappings already
include the post, so no separate stub/art allocation is needed.

Landing requires downward motion and Y at least camera Y + `$50`. The floor
sensor uses the last opaque row of the post and accepts zero distance so
the foot settles immediately above the solid terrain.
The sign keeps spinning for `$40` countdown updates (65 calls before
the negative-timer transition), then selects the primary character's portrait
and enters the shared finish routine. The finish proceeds
while the character is airborne, in Debug, or already removed by the giant ring.
The sign stays in place while the characters walk right. Both finish modes
support the giant-ring exit, including removal of a player in active Debug.
The stationary spin emits
non-collectible ring sparkles through `Ring_Sparkle` directly, with the first
sparkle frame and six-update timer initialized; it never calls the ring pickup
constructor with an obsolete routine byte.
Nearby signs share one `PLCKosM_Signpost` request. A waiting sign holds
the finish art while its X relative to the camera is in `[-$80,$200)`.
When the last owner leaves that range, it waits for both graphics queues
to drain and restores the full act lists. The primary list, time-zone
supplements and secondary list use `LoadPLC`. The separate act module list
uses `LoadKosPLC`, just as it does at level entry. A new approach waits
for both queues again. This can delay the portrait on a quick reversal.

Release also stops the uncollected giant ring's repeating DMA, forces a
fresh frame on return and leaves an active entry flash alone. The shared
Twin Walker cache becomes invalid so the next visible walker can upload
its own sheet. Check independent loaders whenever another object borrows
the [finish banks](Sprites-and-VRAM.md#shared-level-allocations).

SMZ2's trap spins from Eggman through its own mixed frames to Mecha's bust.
After it settles and the final portrait DPLC is queued, allow its first
DMA/VBlank and a half-second warning (30 NTSC / 25 PAL updates). The countdown
runs concurrently with camera travel, not after it. Mecha starts his entry
dash as soon as the warning has elapsed and the camera has settled, then
smashes the sign on contact. Players retain control; diagonal arrivals cannot
start the dash at an intermediate camera height.
The act clock resumes for the fight; the normal sign-art approach loader is
suppressed while the trap owns the arena, so it cannot repeatedly replace the
boss PLC queue. Mecha enters from the right, breaks the existing sign into
mapping-piece debris, and begins the complete standard Sky Sanctuary fight.
Entry probes the floor at the sign using frame 2's 27-pixel foot offset; the
standing states retain their original 31-pixel radius.
The trap bypasses both the high-speed launch and ordinary results handoff.

`objects/Mecha Sonic.asm` ports `Obj_SSZEndBoss` from the same pinned skdisasm
revision: the rolling sweep, both landing choices, accelerating ground dash,
eight-jump attack selection, air dash, high bounce and rebound/dash sequence.
It takes sixteen hits, retaining the 32-update hit flash, frame-specific body collision,
the invisible moving head/back-spike hitbox, paired jets, landing sound,
defeat bursts, collapse and electrical palette/sparks. The jets retain the original constructor's Roll sound on FM4. A maintained
pair shares one start sound, including a recovered allocation or changed jet
kind; ordinary per-frame maintenance does not retrigger it.
Original private state is mapped into the existing SST; the hitbox and jets
validate their owner.
The dispatcher registers the invisible collider, including an earlier child
slot updated after its own turn. Full-pool constructors, jets and the final
reward retry; reused slots are not deleted as children.

During the ordinary landing descent, either active player charging a stationary
spindash within 24 pixels of its X position triggers a committed rolling dive.
Detection starts within 256 vertical pixels and stops within 24 pixels of the
rolling body's floor height. The dive aims once at that player's floor position,
descends at eight pixels per update and keeps the harmful rolling collision until
touchdown. It then expands to the standing radius without moving its feet and
continues the selected ground sequence facing into the arena. The aimed X is
clamped to the attack boundaries, and either original landing choice resumes
its standing script independently of the old approach direction. Standing
art faces left without X flip; counter landings therefore set X flip on the
left half and clear it on the right, independently of either player's facing.
The counter's ground-dash callback travels in that inward direction; the
ordinary fight's original backwards dash keeps its original callback.
Released dashes, airborne rolls, dead
actors and an inactive companion do not trigger it. This borrows the super
rematch's aimed rolling dive without importing its transformation or AI.

The third consecutive damaging downward hit from above while Mecha is grounded
queues one released energy projectile straight upward at four pixels per update.
The shot originates at the exposed chest port: X -7 (mirrored with facing),
Y -2 (the rematch muzzle's -8 plus the standing chest's six-pixel shift).
Frame `$16` is the ordinary standing pose with only the chest port replaced.
It is displayed for seven updates without pausing movement or the original AI;
the saved underlying frame is restored before the next AI update. A queued
shot retries on the ground if allocation fails or Mecha takes off first.
It uses S&K's `byte_7D6A3` animation (including its blank frames), the original
laser collision `$86` and Boss Laser sound, rather than the charge sphere `$0A`
or radial projectile `$15`. Side/underneath
hits and takeoff reset the count; flashing contacts never count as hits. Both
actors contribute to the same streak. A full object pool retries the queued shot;
the final defeating hit cannot fire one. Balls validate the owner, retire above
the screen and disappear when the fight ends. These counters use the existing
SST's last two bytes, the free byte `$3D` and flag bits 0/1; no object/RAM allocation grows.

Defeat fades the boss music. Mecha stays collapsed and harmless until the
act unloads. His electrical effects stop sounding offscreen. The exit loader
can recycle his spark under slot pressure. The ambush sign is the only
sign here. `SMZ_ExitSetup` calls `Load_EndOfAct` once. SMZ2 uses the slide-out
states of the results card and deletes all seven pieces without advancing
the act. `SMZ_ExitWait` then loads the exit art and stages the trap before
releasing the camera and controls.

### Scrap Madness Act 2 exit

`objects/S1/Scrap Madness Exit.asm` adapts objects 82 and 83 from
`Ushupiuck/s1disasm` (AS, `05d86b9a`). When the lead gets within 128 pixels,
Eggman laughs for 180 updates, crouches for 15 and leaps onto the switch.
The switch base ends at Y `$5BF`, just above the floor at `$5C0`. His shoes
meet the raised cap at `$5B0` and follow it six pixels down to `$5B6` on the
next update. One solid object supports both players
across eight 32-pixel blocks. Each borrow from subtracting `$0E` from its
byte timer removes the leftmost block and spawns up to four fragments.
Debris allocation never gates the fall. Only player one can advance through
the open pit. Ordinary falls elsewhere still use normal death handling.

The separate `Obj_SSZ2_Boss` Master Emerald-powered Knuckles rematch and SSZ's
ending cinematics are different source sequences, not this encounter.
See [the arena](Levels.md#scrap-madness) and
[boss art](Sprites-and-VRAM.md#mecha-sonic-standard-fight).

S3&K's buried-monitor controller is a separate object and is not imported
here. Its signpost-triggered reveal and cleanup still need a separate port.
SOZ sand coordinates and
DEZ's disappearing-floor aftermath are also level-specific source code,
rather than generic signpost behavior.

### Hidden finish awards

`$7D` awards 100, 1,000 or 10,000 points to either live character. Its 28-tile
number bank loads through the signpost's ordinary finish PLC, never at level
entry. All acts use `ArtTile_Hidden_Points`, including Scrap Madness; no zone
branch, separate PLC or global cache state is required.

Collected awards grant their points once, then use their original two-second
popup timer and terminal culling/deletion. They do not queue art or poll load
completion. Place them in the finish area after the signpost's approach load;
a custom event using earlier awards must queue the same finish PLC beforehand.
[Sprites and VRAM](Sprites-and-VRAM.md#shared-level-allocations) owns the
physical ranges and their finish-phase lifetime.

## Composites and other records

A packed composite uses `mainspr_mapframe` in the routine byte at `$05`.
It dispatches through `code`. The fourth child's X occupies the ordinary
frame word. Group bounds are at `$06/$07` and child count at `$16`. Each
of the eight records at `$18–$47` has X and Y words, a pad and a frame byte.
An independent attachment (render bits 5 and 6 together) retains the
parent's ordinary frame word and its own `attached_frame` byte.
Bounds must cover moving children. `DisplaySprite3` takes explicit priority when
an object overlays `obPriority`. Child writers must preserve the padding byte.

Invincibility uses padding `$1C/$22/$28/$2E` for four orbit angles and
`$34/$3A/$40/$46` for four animation indexes. No ordinary state fields coexist
with those packed records. The separate tail's remembered interaction longword
at `$2E-$31`, approach word `$32-$33`, art cache and parent fields are independent.

Reserved shield SSTs hold physical effect-bank cache `$34`, points-frame cache
`$35`, and latest-popup word `$36-$37`. Reserved splash SSTs hold water-art kind
and frame at `$34/$35`. These are private layouts of different object types.
See [Sprites and VRAM](Sprites-and-VRAM.md) for bank ownership.

Other packed layouts require their own audit when changing fields:

| Owner | Private layout |
| --- | --- |
| Broken monitor | Static icon header `$28–$3F`. `Monitor_IconFrame` at header offset `$05` (box `$2D`) stores kind + 1. The icon points directly at a piece and has no full SST frame word. |
| Separate tail | Art cache `$38`, parent word `$42-$43`; remembered code/approach fields above |
| Shield | Kind `$30`, flash timer `$31`, descriptor/source longs `$38-$3F`, parent word `$42-$43`, disjoint from bank/popup caches |
| Caterkiller and Kemusi | Phase `$2E`, packed trail `$30–$37`, head's three child words `$38–$3D`, trail index `$3E`, landed count `$3F` |
| Platform group root | Up to seven child words `$40–$4D`, child count `$4E`. Poh Bee keeps its bob shift at `$3E`. |
| `$78` staircase | Timer `$30-$31`, slot/touch `$32-$33`, origins `$34-$37`, four offset words `$38-$3F`, parent `$40-$43`, four reciprocal member words `$44-$4B` |
| GHZ ship | Saved flash color `$2E-$2F`, weapon-ready byte `$30`, breakup clock `$31`, phase `$32`, base X/Y longs `$34/$3C`, timer `$40-$41`, flash/bob bytes `$42/$43` |
| GHZ chain root | Five word child pointers `$2E-$37`, ship long `$38`, drop/radius words `$3C/$3E`, acceleration/flicker bytes `$40/$41`, angular velocity `$42-$43`, piece index `$44` |
| GHZ chain children | Root word `$2E`, ship long `$38`, drop/radius words `$3C/$3E`, flicker byte `$41`, piece index `$44` |
| GHZ/EHZ face child | Loaded-head / desired-frame bytes `$2E/$2F`, attachment words `$30/$32`, immutable source long `$34`, parent long `$38`, animation-table long `$40`; pilot selector in subtype bit 0 |
| Boss burst controller | Parameter bytes `$2E-$31`, countdown/main-routine bytes `$32/$33`, expected parent code long `$34`, parent long `$38`, phase offset word `$46`. The parent reserves `$4C` during defeat. |

Caterkiller body segments use `$38–$3D` for the head pointer, gait limit and
preceding segment pointer. Word pointers rely on the object pool living in
the top 32 KiB of work RAM. On the ground, `obXSub` holds trail distance credit.

`Ring_Positions` reserves `$714` bytes for 300 placed rings and two
sentinels. Each six-byte entry holds a timer/frame word, an X word and a tagged
Y word. See [Levels](Levels.md#ring-layouts) for placed-ring records and
[Mega-CD](Mega-CD.md#cpu-work-and-ring-jobs) for animation ownership.
The S1 special stage uses its own eight-byte item/update records.

The retired state-buffer reservation has been reclaimed. `Error_Handler_Buffer`
follows the scroll scratch area (`v_ssbg_sines_end`); the Debug snapshot then
immediately precedes
`Object_Display_Lists`. Use the declared boundaries rather than old absolute
addresses. Test-only object-course coverage uses `Free_RAM_Start` with a capacity
check, and is absent from ordinary builds.

## Debug

Only the initialized primary player enters Debug; controller 2/companion AI
retain their ordinary precedence. In level select's SOUND TEST, play `01`, `03`,
`05`, `07` in order using B, C or START. Completing the code plays the ring
jingle and enables both `f_debugcheat` and `f_slomocheat`, unlocking placement
and the associated pause controls. Level select stays unlocked. Wrong sounds
reset the sequence; playing `01` starts another attempt. Moving the selector does not
count. Hold A while launching a normal level or the rotating S1 stage to enable
Debug there. The old title-screen Debug variant is retired; the title's
level-select and slow-motion cheats remain.

The unlock persists through level exits and the title screen. Holding A on
entry activates placement/frame-cycle Debug for that scene; the unlocked pause
controls also work without holding A on entry.
Level loading clears the old active Debug mode before constructing the new
player, so a transition cannot run the old cursor on an uninitialized actor.

| Pause input after unlocking | Action |
| --- | --- |
| Start | Pause or resume |
| Hold B while paused | Advance slowly; releasing B leaves the game paused |
| Press C while paused | Advance one game frame; holding C does not repeat |
| Press A while paused, or A+Start together | Exit the level to the title screen |

The rotating S1 stage uses the same pause/step controls and retains its normal
fade/results exit; see [its return controls](Special-stage.md#debug-and-movement).

Entry is checked before player state dispatch, including hurt/death, subject
to the input locks in [Players and effects](Players-and-effects.md#input-locks-and-stage-exits).

| Input | Action |
| --- | --- |
| B | Enter placement; B in either Debug mode resumes play |
| Hold C, press B | Enter mapping-frame cycling |
| Directions | Move placement cursor with acceleration and speed cap |
| A | Next object |
| Hold A, press C | Previous object |
| C | Place selected object |

In the rotating S1 stage, C writes to its own item grid. See the snapping and
free-cell search rules in [Special stage](Special-stage.md#debug-and-movement).
Normal levels continue spawning ordinary objects with word subtypes.
The spring constructor selects one of five direct manager handlers from
the placement direction and flips. The handlers share animation, culling
and drawing. The platform-mounted entry validates ownership while its parent
runs the vertical spring behavior. Wheeled carriers accept their recipe's
constructor-to-handler transition. Placement Debug bypasses spring contacts.
See [spring contacts](Players-and-effects.md#spring-contacts) for direction,
path and strength settings.

Enabling the cheat leaves the ordinary HUD and timer rules active. Only
placement replaces the score with player/camera coordinates and the seconds
with the sprite count. It hides the hundredths and advances the unpaused
clock even when the ordinary timer is stopped. At the limit, placement
wraps to 9:00 without Time Over.
Leaving placement redraws the current score, rings and time immediately,
preserving whether the clock was running or stopped. Frame cycling keeps the
ordinary HUD and timer rules.

Every ordinary act list explicitly offers ring, shield, invincibility and
speed-shoe monitors (subtypes `$01/$02/$07/$06`, icon frame subtype+1).
Rotating special-stage Debug continues to place its own grid items.

A Debug entry is 14 bytes: routine long, mappings long, subtype word, frame byte,
flags byte and art word. The preview separates the frame and flags before writing
the frame word. Lists have four pointers per zone. Acts may share a list. Placement
writes a routine pointer, saves/restores mappings/art/bounds, restores standing
radii, and clears stale motion/ride/carry/flight state while preserving powerups.
Frame cycling resumes the paused state. The stage-specific ring preview and
return shortcuts are covered in [Special stage](Special-stage.md).

Reverse-gravity Debug support is not implemented. For object imports, start
with [the worked example](Importing-objects.md); for checks, use [Testing](Testing.md).

## Scrap Madness spinning conveyor

The small `$A3` flipper and all `$A9` platforms use the same MMZ implementation
in `objects/Scrap Madness/A9 Spin Conveyor.asm`. `$A3` with bit 7 clear still
selects the wide red door with its own closure handling and full solidity.

| Placement | Result |
| --- | --- |
| `$A3`, bit 7 set | Synchronized fixed platform. Bits 4–6 select the clock mask and bits 0–3 delay the turn by six updates per step. |
| SMZ `$A9`, `$000–$007` | One moving platform at the selected rectangular phase. |
| SMZ `$A9`, `$080` | All eight platforms on the rectangular route. Use any-Y loading. |
| SMZ `$A9`, `$100 / $102` | One fixed platform or a pair spaced 32 px apart, with a local 120-update timer. |
| SMZ `$A9`, `$101` | Five platforms on the rounded MMZ route. |
| MMZ `$A9` | Use `$00` for one, `$02` for a pair or `$01` for the five-platform curve. |

The zone selects the [art bank](Sprites-and-VRAM.md), regardless of route.
All forms use `Map_MMZ_Spin` and `PlatformGroup_TopSupport` with a 16 px
half-width and 6 px standing offset. The flat artwork starts at Y−5. Both
players lose support when the turn starts. Passing through a visually flat
pose during a turn cannot catch them again. Fixed platforms play frames
`1–6, 1–5, 0`, holding each turning pose for two updates. The synchronized
form uses `(level clock − delay) & (((period field + 1) * 64) − 1)` and
resumes mid-turn on reload. Use period fields 0, 1, 3 or 7 for even intervals.

X and Y flips mirror the artwork and every route point about the placement.
X flip places the second fixed platform left of the first. The five moving
platforms start 89 samples apart on the 446-update curve. The rectangular loop
preserves the six SMZ1 origins and S1 motion. `f_conveyrev` selects the
initial travel direction independently of the placement flips.

`SMZ_SpinC_Placements` supplies signed X/Y offsets and initial targets.
When changing `SMZ_SpinC_Corners`, update `SMZ_SpinC_InitialMotion` and
`SMZ_SpinC_CornerMotion` for both directions. These tables store the signed
velocities and fractional remainders. A mirrored axis negates the velocity
and complements the fractional word so integer positions reflect exactly.
The rectangle uses all seven child links. Keep its spin accumulator in
`obTimeFrame`, outside the links. SonLVL reads the same corners, curve and
start positions for the group preview and travel overlay.

## Labyrinth conveyor

`objects/S1/1F LZ Conveyor.asm` implements placement `$1F` using S1 `$63`'s
six LZ shapes/wheel, S2 `$6C`'s relative origins, and S3&K Lava Reef's corner
movement and full solidity. Both actors can land, ride and jump off. X flip
reverses travel without mirroring the route. Switch `$E` reverses both normal
and spiked members once; its latch survives release and unload/reload, as in S1.
All decorative wheels share one DPLC-driven animation/bank; their number does
not multiply art uploads. The switch latch reverses this shared clock too.

| Subtype | Meaning |
| --- | --- |
| `$00-$7E` | Individual: high nibble = route, low nibble = initial corner |
| `$7F` | Decorative wheel, following the switch latch |
| `$80-$87` | Complete group 0-7 at the placement origin |
| `$C0-$C7` | The same groups, with safe tops and harmful spiked undersides |

`LCon_Data` is the editable relative route table: point-byte count, leftmost
and rightmost X, then signed X/Y pairs. `LCon_Placements` supplies a count minus
one and six-byte members: signed X, signed Y, settings/subtype word. Its low
byte selects route/corner; upper-byte bit 0 adds spikes to an individual member.
The parent passes settings to its children, following the W.I.P. button's
parent-supplied-settings approach. Groups 0-5 preserve S1 spacing; 6-7 are the
short/long rounded Lava Reef loops. Invalid corners use 0; invalid groups unload.

One placement owns a group. Allocation preflights all helpers and retries
unchanged when full. Children have no respawn handle; all members retain the
complete horizontal path, including wide LZ3 shapes. Use any-Y group loading.
LZ1 restores its two conveyor groups and eleven wheels, retaining unrelated
placements. Group Y values now name their true relative origins. Other LZ
object restoration remains separate.

Private fields: origin X/Y `$30/$32`, target X/Y `$34/$36`, corner/count bytes
`$38/$39`, signed step/reversal bytes `$3A/$3B`, path long `$3C`, rightmost X
and retention-width words `$40/$42`, member/settings bytes `$44/$45`.
Underside damage shares `Spike_HurtCharacter`, including both-player hit masks,
invincibility and the full-word flashing timer. Tops and sides stay harmless.
See [Sprites and VRAM](Sprites-and-VRAM.md) for its sheet and mapping sources.

Comparisons use s1disasm `15dfa3a6ee4c53aeb482233e493755c84b4f3479`, s2disasm
`4ef457c18fc4902396c43ab06fabc119ac6ecb64`, and skdisasm
`73de97c6b55055bcb8089c1d55d006b02136f163` (`Obj_LRZChainedPlatforms`). FBZ's
yellow orbs, `Obj_FBZSnakePlatform` (`$75`), use a separate delayed-train
waypoint runner, rather than this relative-path constructor.

## Shared platform interactions

Ordinary `$18` bodies use the interaction nibble in bits 8–11 (`$0F00`)
and the MD collision/surface routine `Platform_Interact`. Swing suspension `$17`
selects the same interaction through `Platform_SwingPresets`, independently of
its artwork variant; the twelve entries preserve the same menu. Movement, appearance and the other
options remain separate. Reserved interactions/presets C–F safely use entry 0
without changing the authored word.

| Interaction | Physical response | Damage / surface |
| --- | --- | --- |
| `$0` | Top solid | Safe |
| `$1` | Full solid | Safe |
| `$2` | Full solid | Harmful bottom; safe top and sides |
| `$3` | Top solid | Conveyor top, 2 px/update |
| `$4` | Full solid | Conveyor top, 2 px/update |
| `$5` | Full solid | Conveyor top and harmful bottom |
| `$6` | Top solid | Safe top and underside hanging grip |
| `$7` | Full solid | Safe top and underside hanging grip |
| `$8` | Top solid | Conveyor top and underside hanging grip |
| `$9` | Full solid | Conveyor top and underside hanging grip |
| `$A` | Non-solid | Harmful from every side |
| `$B` | Full solid | Harmful from every side |

`Platform_ProfileFlags` records full solidity, harmful undersides and conveyor
tops for this menu. `Platform_Interact` decodes it once and preserves those
flags across the collision/damage calls, which may clobber data registers.

Conveyor direction follows placement X flip. The per-player conveyor marker
prevents duplicate pushes, including overlapping terrain conveyors. All paths
handle both players. Full-solid damage stays physical under stars or damage
invulnerability, allowing standing while retaining normal solid-object crushing.
Bottom damage uses `Spike_HurtCharacter` and its full-word flashing timer.
Whole-body damage uses the collision box outside the NPC touch table. The
large spikeball further checks its 24-pixel radius against the closest point
of each player's box, so the empty corners of the sprite cannot deal damage.
`Spike_HurtCharacter` skips direct damage while either Debug mode is active,
before changing position, shields, rings or hurt state. This also protects
whole-body hazards such as the swinging spikeballs; normal damage resumes
when Debug ends.
Underside hanging and underside damage are separate profiles: a grip is not
silently combined with spikes. Art does not change the collision contract;
ordinary platforms keep their selected shape, including for hazards.

Profiles 6–9 own one invisible D9 child: either player can stand above while the
other hangs below. A swinging body keeps the same child when released; an
ordinary falling platform releases the child when its body
becomes intangible after the existing carry interval. Allocation failure leaves
the platform working and retries later. See [hanging surfaces](#hanging-surfaces).

## Swinging platforms: S1/S2 coverage and S3&K variants

`objects/Common/17 Swinging Platforms.asm` owns suspension `$17`: angular movement,
anchor, packed chain, release conditions and the placement handle. It spawns one
regular `$18` body, implemented in `objects/Common/18 Platforms.asm`, which owns its
art, dimensions, collision, conveyors, damage, grip and released physics.
An ordinary attached setup uses three SSTs (suspension, body, packed helper);
a hanging grip adds one. Links still require no individual object slots.
The `$50` SST, universal offsets and dynamic pool capacity are unchanged.
Optional carried objects belong to the body; see [mounted objects](#mounted-platform-objects).
Tidal Tempest multi-body arrangements remain future work.

The word is **`PPRD IIII SMMM LLLL`**:

| Bits | Field | Meaning |
| --- | --- | --- |
| 0–3 | Links | 0–8 inclusive; the radius is `16*links+8` pixels. Reserved 9–15 clamp to 8 before allocating/writing packed records. These values do not select a payload. |
| 4–6 | Movement | Eight movement modes below. |
| 7 | Material sound | Optional half-swing stop, lift activation and trap endpoint sound. `SwingingPtfm_Sounds` is the authoritative per-zone sound table; zero means silent. |
| 8–11 | Interaction | Index into `Platform_SwingPresets` in Obj18, using the twelve shared interaction profiles above; C–F use entry 0. Artwork is independent. |
| 12 | Detachable | Movement-specific release condition; independent of collision. |
| 13 | Impulse relay | Opt-in physical body contact exchanges a signed impulse. Both participants must enable it. |
| 14–15 | Orientation / phase | Rotate the complete movement by 0/90/180/270 degrees after placement X/Y mirroring. This also selects the rotator's initial quarter-phase. |

This replaces the former collision/detach families and rotation-exclusive full
upper-byte phase. Arbitrary 256-step phase is no longer an authored field;
quarter-phase and placement mirrors provide the independent orientation choices.

| Movement | Behavior |
| --- | --- |
| `$0` | Ordinary pendulum, preserving the existing shared oscillator timing. |
| `$1` | Unified Mystic Cave half-swing. X flip preserves the opposite active/waiting phase, using `128-max(128-angle,64)` for the former right half. |
| `$2` | Stationary hanging body. Relay participation forwards an incoming impulse without moving it. |
| `$3` | MGZ continuous rotation: one angle unit/update, 256 updates/revolution, configurable radius. X/Y mirrors reverse direction; orientation selects the initial quarter-phase. |
| `$4` | ICZ player-powered swing. Either character running into its side rail at speed at least `$200` supplies angular velocity. The initial impulse is half running speed, capped at `$400`; an already-standing rider contributes half that amount. Torque `$10` returns it to rest. The visible excursion caps at `$6E` angle units while the internal angular state continues, reproducing the pause near maximum reach. Walls can hold the outward motion while momentum dissipates. |
| `$5` | SOZ rider-triggered half-circle elevator. Original `$4000` initial angle, `$8000` midpoint and torque 8. Either rider can start it; the 30-update endpoint pause stays held while either remains. Orientation selects vertical/horizontal endpoints; mirrors select the curve. |
| `$6` | DEZ Lift Pad's rider-triggered quarter-circle. Original zero initial angle, `$2000` midpoint and torque 8, with the same either-rider 30-update held pause. Orientation and mirrors select the corner/curve. |
| `$7` | Retained S2 proximity trap, now triggered by either live player. It accelerates to each endpoint and waits 60 updates. |

SOZ/DEZ reuse our editable chain length and body geometry rather than importing
their fixed art-specific attachment offsets. They are movement ports, not raw
placement-format or artwork replacements. `Obj_DEZHangCarrier`, which carries
players below a grip and takes a straight vertical/horizontal route, remains a
separate object from the quarter-circle Lift Pad.

Solidity, conveyor and damage use the [shared interaction menu](#shared-platform-interactions).

The body constructor retains zone-specific GHZ/SLZ/SMZ art. Placement ID selects
artwork independently: `$17` swing body, `$DB` terrain frame 0, `$DC` terrain
frame 1, `$DD` rail body, `$DE` large ball. These are small entry points into the
same suspension; initialized roots normalize their code to `SwingingPtfm`. SonLVL
changes the ID through Artwork while preserving both subtype and mount settings.
Existing ball placements/Debug entries retain their appearance through `$DE`.
Select `$DD` for the physical ICZ side rail; momentum mode alone does not add it.
The rail uses existing link tiles, generated by
`python build_tools/build_swing_rails.py`; no additional art or VRAM bank is used.
The rail's direction follows X flip. Non-solid harmful bodies cannot supply
rider input; relay can impart their momentum instead. This is a physical railing, not the ICZ art
port. Unsupported raw editor values remain editable and preview the runtime's
safe length/movement fallback.

### Detachment, relay and lifetime

Detachment no longer monopolizes a movement family. Normal swings release
at the zero-angle endpoint under a rider; half-swings retain the shared
oscillator-zero release while waiting at the bottom; rotation releases at its zero angle;
stationary bodies wait 30 standing updates; SOZ/DEZ/traps release at an endpoint
pause. Relay-activated pendulums can also release without a rider. ICZ requires
at least `$4800` displacement and `$200` remaining angular speed, then launches
the body at X velocity `+/-$400`, Y velocity `-$600`. Other release styles use
X velocity `+/-$200`, Y zero. X flip selects launch direction.

Construction allocates the physical body before the packed decoration; missing
body/helper allocations retry independently. The suspension drives the attached
body once after computing its pose, even when the body occupies an earlier pool
slot. Its own movement is paused while attached; body-owned sag still applies.
Detachment needs no allocation: the same body SST, complete subtype, art,
standing indices and D9 grip remain in place. The body keeps a stable
`Platform_SuspendedBody` code pointer, including after release, so the grip
never needs reparenting. Only the suspension owns the placement respawn handle.
The suspension validates the body and helper before moving. It reuses the body
reference for collision and rail input, and initializes its dimensions when the
body is created. Independent child updates and cleanup validate ownership again.
Composite teardown removes queued addresses belonging to each deleted SST
before freeing it, including embedded sprite headers. The eight priority tiers
are unrolled, with a variable-length compaction loop only for nonempty tiers.
This preserves allocation
in earlier or later slots and avoids an additional check in the renderer.

Movement dispatch uses a signed word relative to the ICZ handler. Zero therefore
identifies an authored ICZ swing. Detach and relay read the original movement
from the subtype even when an ordinary pendulum temporarily uses ICZ physics.
The word-sized pose cache reserves `$100` for the first pose. A newly allocated
helper and a wall rollback both rebuild the pose directly. Packed-link positions
start from the pivot in 16.16, with integer coordinates extracted by `SWAP`.
With zero links, the body is eight pixels from the pivot.

Free and floating bodies share one collision/grip/display tail. S2-style release
retains the moving packed chain. ICZ turns the helper into 60-update chain debris
using its existing records and a fall velocity increased by `$18` each update.
The hanging placement owner becomes invisible. Unloading releases riders.

Released bodies execute their own free/floating controller in Obj18. Gravity is
`$18`; descending terrain
contact produces a quarter-speed vertical bounce, then friction `$10` and wall
stops. Crossing an enabled act's live water surface from above selects floating,
bobbing and directional drift. Bobbing reads the oscillator position at
`v_oscillate+$12`, divided by eight for a centred eight-pixel span; the adjacent
signed rate is not a displacement. A terrain surface above the water wins; the old
fixed `$0720` landing floor and zone-specific ARZ test are gone. Floating tracks
live water height and returns to falling if water is disabled. Bodies falling
below the act release their riders and delete instead of retaining an offscreen
owner indefinitely.

Relay tests opted-in bodies for contact in pool order and checks body
ownership after the bounds overlap. A stationary member forwards the impulse.
Normal, half-swing and ICZ bodies use a private momentum swing. SOZ, DEZ and
traps activate their existing movement, and an already-running rotator
continues its motion. Contact latching and an eight-update cooldown prevent
immediate feedback.

Lifetime covers the pivot plus full radius and any owned released body still
inside the loading window. All helper records stay inside their SST; zero links,
full pools and missing helpers are valid. `swing_max_links` is the supported
capacity, not the subsprite count byte's numeric maximum.

Existing placements were migrated once: old `$6n` becomes `$100n` (detachable
normal), and old `$7n` becomes `$0A0n` (harmful normal). GHZ2's detachable and
SMZ2's twelve hazards are converted; normal placements are unchanged. Debug
exposes the new motions and retains the intentional ball presets. SonLVL owns
separate movement, body-preset, sound, detachment, relay and orientation fields.

### Suspension SST

Only the body and chain draw. The root can therefore reuse its frame, velocity
and animation fields. Routine 4 and the original motion callback
distinguish a continuing chain from an ICZ release. A released root cannot send
a relay impulse when its position returns to the pivot.

| Root offset | Use |
| --- | --- |
| `$18/$1A` | Previous world X and signed angular velocity, both words. |
| `$1C–$1F` | Height, mount settings, body shape and activation state, one byte each. |
| `$20–$21` | Static uses the timer byte. Lifts and traps use timer and direction. ICZ and relay-driven pendulums use the word for the pre-step angle on a wall hit. |
| `$24` | `swing_transform` uses the high byte of the unused frame word. Bit 7 reverses the angle and bits 6–5 encode the phase after mirroring. |
| `$26/$2C` | 8.8 motion angle and the original placement word. |
| `$2E/$30` | Pivot Y and X, consecutive words. |
| `$32/$34` | Callback displacement and raw pose cache. |
| `$36/$38` | Body and packed helper addresses, sign-extended from words. Zero means absent. |
| `$3A/$3C/$3E` | Relay contact and signed impulse words, then cooldown byte. All can coexist with active motion. |
| `$3F` | Unsigned radius byte, `$08–$88`. |
| `$40–$4F` | Free in the suspension. |

The [physical body](#ordinary-platforms-and-flying-batterys-hovering-platform)
and chain helper each use a separate SST. The helper stores eight six-byte
links at `$18–$47`. Link seven occupies `$3C–$41` and link eight occupies
`$42–$47`. The first free word, `$48`, holds the reciprocal owner until
breakup, then a lifetime byte. The signed debris speed uses `$4A`.

### Choosing combinations

Each artwork constructor accepts 27,648 words with defined selectors. Of the
remaining 37,888, 21,504 have only a reserved length, 9,216 only a reserved
interaction, and 7,168 both. The editor keeps the raw word. The engine applies
both fallbacks independently. All eight motions allow relay and detachment
together. Check the source of activation separately.

| Selection | Activation or limitation |
| --- | --- |
| Interaction `A`, motion 4 | The non-solid hazard rejects rail input. Enable relay and supply a pulse to move it. A rider on a mount cannot substitute for rail input. |
| Interaction `A`, motions 5/6 | Use a standing rider on a supporting mount or an incoming relay pulse to start the lift. |
| Interaction `A`, motions 2/3 with detach | A mount must supply standing contact. A pulse passes through without starting rider-driven release. |
| Interaction `A`, motions 0/1 with detach | A supporting mount or an active relay swing can permit release at the endpoint. |
| Motion 7 | Proximity can activate a trap even without a solid body. |
| Sound bit | Only the half-swing, lifts and trap request material sounds. The zone table currently selects GHZ and SMZ. |

Interaction `B` retains solidity. The non-solid restrictions above apply to
`A` alone.

Examples: `$0045` is a five-link player-powered safe platform; `$1045` adds
breakaway; `$4A16` is a six-link half-swing, harmful everywhere, rotated 90
degrees; `$0155` is a five-link SOZ lift with safe full solidity. These are
ordinary subtype words, not carried-object or multi-body arrangement selectors.

Source comparisons use s1disasm `15dfa3a6ee4c53aeb482233e493755c84b4f3479`,
s2disasm `4ef457c18fc4902396c43ab06fabc119ac6ecb64`, and skdisasm
`73de97c6b55055bcb8089c1d55d006b02136f163`:
[MGZ](https://github.com/sonicretro/skdisasm/blob/73de97c6b55055bcb8089c1d55d006b02136f163/sonic3k.asm#L70499),
[SOZ](https://github.com/sonicretro/skdisasm/blob/73de97c6b55055bcb8089c1d55d006b02136f163/sonic3k.asm#L86365),
[DEZ](https://github.com/sonicretro/skdisasm/blob/73de97c6b55055bcb8089c1d55d006b02136f163/sonic3k.asm#L93132),
[ICZ](https://github.com/sonicretro/skdisasm/blob/73de97c6b55055bcb8089c1d55d006b02136f163/sonic3k.asm#L188968).
The native checker compares the unchanged assembled SOZ/DEZ state integrators;
full-frame tests cover both riders and real land/water responses. See
[Testing](Testing.md) for commands and validation limits.

## Ordinary platforms and Flying Battery's hovering platform

`objects/Common/18 Platforms.asm` combines S3&K's ordinary floating-platform movement
core with S1's centred vertical distances and switch rise, the shared S3&K LBZ
fall, and the shared platform interaction menu above. Existing GHZ/EHZ art and mappings
stay in use. `ExecuteObjects` calls the update pointer directly. Ordinary
platforms cache a signed word displacement from `Plat_Movements`. Falling
and switch-rise transitions change this displacement and preserve the word
from the layout.

| Movement nibble | Behavior | Origin / profile |
| --- | --- | --- |
| `$0` | Stationary | Placement position |
| `$1/$2` | Horizontal 64/128 px | S3&K endpoint origin and oscillator profiles |
| `$3/$4` | Vertical 64/128 px | S1 centre origin; S3&K oscillator profiles |
| `$5/$6` | Up/down diagonals, 128 by 64 px | S3&K endpoint conventions |
| `$7` | Rider-triggered ceiling trap | Either rider; no sag; S3&K acceleration/ceiling/entrapment behavior |
| `$8/$9/$A/$B` | Squares, 32/96/160/224 px sides | S3&K centre origin, edge stepping and reload phase |
| `$C` | Eased horizontal 256 px | S3&K local acceleration/braking, extended lifetime |
| `$D` | Vertical 96 px | S1 centre origin and the corresponding shared oscillator |
| `$E/$F` | Switch-triggered rise | Channels 8–15 / 0–7 respectively; 60-update delay, rise 512 px at 2 px/update, stop |

The complete subtype word is `CCCF IIII STTT MMMM`:

| Bits | Meaning |
| --- | --- |
| 0–3 | Movement above |
| 4–6 | Shape: 0/1 terrain frames, 2 swing body, 3 swing body with rail, 4 large spikeball; reserved 5–7 fall back to terrain frame 0 |
| 7 | Rider sag: either rider depresses the platform by up to 4 px. Ignored by the ceiling trap. |
| 8–11 | Shared platform interaction above, including solidity, conveyors, hanging and damage |
| 12 | Falling option: either standing rider arms it; complete the current trip before falling |
| 13–15 | Low three switch-channel bits for movement `$E/$F`; otherwise bits 13–14 select phase/corner and bit 15 is reserved |

Phase/corner XORs with placement X/Y flips. Oscillation and long horizontal motion
use its bit 0; squares use both bits. Switch rise does not use phase. Its channel
is `((subtype >> 13) & 7) + (movement == E ? 8 : 0)`: the two movement codes
preserve all sixteen channels without competing with the falling flag. SonLVL
shows one switch-rise movement and one 0–15 channel property. Full solid profiles retain S2's 48-pixel body
radius for terrain shapes 0/1 (and reserved fallbacks), with both-player
side/underside response. Body/rail shapes retain their zone collision radius
(8 px GHZ/SMZ, 16 px SLZ); the ball uses 24 px. These appearances are independent
of movement/interaction and require their act PLC to load the existing art bank.
`Plat_Top` and `Plat_Full` name the same shared update entry; dimensions/profile
select the response. The movement routine remains cached separately.

For example, `$419E` is switch-A rising, shape 1, full solidity and sag; `$519E`
adds falling after the rise. `$1981` is a sagging 64px horizontal conveyor with
full solidity and an underside grip, falling after its current trip. `$1880`
is its top-only stationary counterpart, with a 30-update delay.
Ordinary and suspended bodies share art, collision, sag and the final draw
path. The suspension supplies its own motion and lifetime, even after release.
The body keeps the same `$50`-byte slot through launch, bounce and drift.

| SST offset | Ordinary `$18` | Suspended or released body |
| --- | --- | --- |
| `$05` | Phase or corner | Attached, falling or floating routine |
| `$18/$1A` | Movement C uses 8.8 speed and position. Starting a fall clears Y velocity before gravity takes over. | Physical X/Y velocities |
| `$1E` | Fall endpoint selector | Previous rider flags for the ICZ rail |
| `$2E–$35` | Unsagged Y long, grip address at `$32`, sag and flags | Same |
| `$36/$38/$3A` | Retention width, culling X and origin Y | Suspension address, previous X for carrying and previous Y for water entry |
| `$3C/$3E` | Origin X and movement displacement | Free |
| `$40` | Trap or braking state, then a delay or countdown of up to 60 updates | Sliding state |
| `$41–$4F` | Free | Free |

The grip, [mount list](#mounted-platform-objects) and suspension address
remain independent. A body can carry a pair of springs while somebody hangs
underneath it.

Falling is bit 12, matching swinging-platform detachment, rather than a movement
subtype. Either standing rider permanently arms the request. Oscillating linear
and diagonal paths finish their current leg at zero oscillator rate; squares
finish the next corner; the long eased path finishes its turnaround. A ceiling
trap must reach actual ceiling contact, and switch rising must finish all 512 px.
Stationary platforms alone wait 30 updates. No rider means no armed fall.
Moving platforms retain their arrival position for that update, then begin the
shared gravity fall on the next update. Falling carries standing/hanging riders
for the existing 32-update interval, then releases them and becomes intangible.
Full solidity can crush a released hanging player against the floor before that
transition. The authored word and movement options are never rewritten.

The selected S3&K oscillator rows already exist in the shared engine table:
64 px uses `$0A`, 128 px uses `$1E`, 96 px uses `$0E`, and square movement uses
`$2A/$2E/$32/$36` relative to `v_oscillate`. Original faster 64/128 px timing
was deliberately replaced. Unrelated oscillator rows and their existing object
consumers are unchanged. Vertical distances and centred travel areas remain S1's.

All 72 original ordinary-platform placements, Debug entries and SonLVL settings
were migrated together. Horizontal placements move their authored origin 64 px
left to retain the same travel area under S3&K's endpoint convention; reversed
phases and formerly ignored placement flips are accounted for in the word.
Existing platforms keep sag enabled. New SonLVL picker presets are rigid until
the separate sag property is enabled. Its guides show endpoint horizontal and
diagonal paths, centred vertical/square paths and both long-path phases.
Falling platforms continue easing their sag back after detaching their riders;
becoming intangible does not snap the displayed height to the unsagged path.

S3&K's `$380` retention interval keeps the long path alive; its retained origin
also accounts for the reversed path's leftward reach. Unloading releases actual
placement ownership for a clean reload. Current shape indexing excludes bit 7,
the full path actually calls `SolidObject`, either player can trigger falling,
and the rider-detach helper returns without entering the switch handler.

The ceiling trap closely matches S1's separate `LabyrinthBlock` rising trap
(`$61`, subtype `$13` followed by `$14`), suggesting reused lineage. Its S3&K
profile activates without S1's 30-update delay and ceases acceleration after
128 px, then cruises. The platform's primary-path ceiling sensor stops its body.
Each rider uses the [shared upward rider clearance](Players-and-effects.md#upward-rider-clearance).

References: [S1 ordinary platforms](https://github.com/sonicretro/s1disasm/blob/15dfa3a6ee4c53aeb482233e493755c84b4f3479/_incObj/18%20Platforms.asm),
[S1 LZ blocks](https://github.com/sonicretro/s1disasm/blob/15dfa3a6ee4c53aeb482233e493755c84b4f3479/_incObj/61%20LZ%20Blocks.asm),
[S2 Final constructor/full solidity](https://github.com/sonicretro/s2disasm/blob/4ef457c18fc4902396c43ab06fabc119ac6ecb64/s2.asm#L23221),
and [S3&K shared movement tables/handlers](https://github.com/sonicretro/skdisasm/blob/73de97c6b55055bcb8089c1d55d006b02136f163/sonic3k.asm#L50198).

FBZ's jet-powered `Obj_FBZFloatingPlatform` (`$71`) has its own five-entry
movement table. Treat it as a specialized relative; it does not replace every
ordinary-platform mode:

| Behavior | Current `$18` platform | S3&K FBZ `$71` |
| --- | --- | --- |
| Resting motion | Rigid or configurable 4 px rider sag | Continuous eight-pixel sine bob above/below its saved Y |
| Repeating travel | Horizontal 64/128/256 px; vertical 64/96/128 px; diagonals and squares | Vertical 64/128 px; circle of radius 64 px with 16 initial phases |
| Activation | Either-player falling/trap; selected-switch delayed 512 px rise | Either player triggers one vertical trip, then bobbing at the destination |
| Solidity | Top-only or S2 full body for both players | `SolidObjectFull_Offset` for both players, with the solid deck offset above its origin |
| Damage/animation | No platform hurtbox; static mapping frame | Separate central 40-by-32-pixel hurtbox (`$8C`); three-frame engine animation |

FBZ's trigger waits for a bob zero crossing before starting the trip. Its
speed increases/decreases by four accumulator units per frame, producing
acceleration and braking rather than our fixed-speed switch rise. X flip
selects upward instead of downward travel. On arrival it saves the new Y and
switches permanently to ordinary bobbing until the object reloads. Leaving
the platform does not cancel or reverse that trip. Our prototype `$19` CPZ platform
already has either-player movement triggers, so rider activation itself is
not a missing engine capability.

FBZ decodes its subtype differently from our word settings above:

| FBZ subtype | Movement | Low nibble / X flip |
| --- | --- | --- |
| `$00-$0F` | Idle bob, 256-frame period | Low nibble unused |
| `$10-$1F` | Vertical, 64 px total travel | X flip reverses oscillator displacement |
| `$20-$2F` | Vertical, 128 px total travel | X flip reverses oscillator displacement |
| `$30-$3F` | Circle, 64 px radius | Low nibble selects phase in sixteenths; X flip reverses direction |
| `$40-$4F` | Rider-triggered vertical trip | Low nibble selects distance; X flip selects upward travel |

The sixteen actual trip distances are 315, 324, 342, 361, 380, 390, 410, 420,
441, 451, 473, 484, 506, 517, 540 and 552 pixels. These are integer-motion
results, also recorded by the reference SonLVL definition, rather than a
uniform distance step. Movement bits `$50-$70` index beyond the five-entry
table and are invalid. Runtime masks out subtype bit 7; the editor's `$B0`
clockwise choice is a property value that sets X flip, not a runtime bit-7
direction flag.

Useful reuse candidates are the circle and the eased, one-shot relocation,
with harmless/harmful engine behavior made explicit. Preserve our existing
sag, falling and switch modes when extending ordinary platforms. The generic
S3&K table now supplies our diagonal, square and longer horizontal motion.
No FBZ platform code
or assets have been imported.

Reference: skdisasm `73de97c6b55055bcb8089c1d55d006b02136f163`,
[`Obj_FloatingPlatform`, `FloatingPlatformIndex`, `Obj_FBZFloatingPlatform`
and collision helpers](https://github.com/sonicretro/skdisasm/blob/73de97c6b55055bcb8089c1d55d006b02136f163/sonic3k.asm),
plus its [FBZ SonLVL definition](https://github.com/sonicretro/skdisasm/blob/73de97c6b55055bcb8089c1d55d006b02136f163/SonLVL%20INI%20Files/FBZ/FloatingPlatform.cs).

## Mounted platform objects

Regular `$18` and the swinging artwork variants expose separate Movement,
Artwork, Interaction and Carries controls in SonLVL. The carried object belongs
to the physical `$18` body, so detaching preserves the same payload SSTs.
Neither the subtype word, placement stride, SST size nor universal offsets grow.

Six placement metadata bits select the mount: TT bits 0–4, plus Y-word bit 12
as mount bit 5. Presence still uses TT's upper three bits; coordinates, flips
and any-Y loading retain their masks. The CD packs the six bits above the
two flips in its twelve-byte spawn reply. The MD skips the mount decoder for
zero metadata and accepts nonzero settings only on platform constructors.

| Mount code | Carried object | Additional editor control |
| --- | --- | --- |
| 0 | Nothing | None |
| 1–16 | Momentary button | Channel 0–15 |
| 17–20 | Two adjacent upright springs, centres 32 pixels apart | Independent left/right red or yellow: RR, RY, YR, YY |
| 21 | S1 three-spike upward row | Ordinary spike damage/immunity |
| 22–31 | Monitor | Contents 0–9, including all three elemental shields |
| 32–63 | Reserved, no runtime payload | Preserved on editor round trips |

The body positions children relative to its physical top, carries either child
rider by its actual displacement, then invokes ordinary child behavior once.
Children have stable code pointers for reciprocal ownership checks. Springs
and monitors share the membership entry. Spikes and buttons reach it through
their own code. The body alone runs the child's behavior, so allocation
order cannot add lag or double updates. Payload riders also activate body sag,
falling, traps and suspension rider triggers. A full pool retries; a spring pair
can safely finish allocating on a later update. Reciprocal ownership and code
checks reject reused slots. Explicit cleanup and orphan cleanup release riders
and a button's momentary channel. Intangible falling removes payloads.
Ordinary platforms and released suspended bodies test their own cull range
before updating mounts or hanging children, so unloading cannot first enqueue
a child and then free its SST for another object in the same update. A swing
may already have queued its body or helper before teardown; its deletion path
compacts the affected display queues, preserving other entries and live retired
monitor rewards.

Only mounted monitors need a persistent-state read from the CD. A dynamic
ordinary platform has no placement handle. Check for a suspended body before
following its owner, since ordinary platforms keep their retention width at
that offset. Monitors have no independent placement handle. Breaking one
sets bit 1 on the actual placement owner (the suspension for a swinging
body) through `Object_RespawnMountConsume`. Bit 0 remains the platform's consumed flag and
bit 7 its loaded flag. Backtracking restores the platform with a broken box;
normal level entry resets that state. If the carrier unloads mid-reward, the
same SST finishes the floating icon and retires. Other payloads are recreated
on reload.
Mounts use the [shared momentary switch](#vertical-doors).

The body stores its mount code at `$1D`, list head at `$26–$27`, child count at
`$1F`, rider bits at `$20` and state flags at `$21`. A suspension uses only `$1D`.
Its independent body artwork byte occupies `$1E`.

In a child SST, the unused angle word at `$26` holds the kind. Parent and
sibling links at `$44/$46` follow the monitor's icon velocity and collector
and the spikes' push fields. Monitors use `$48` for the falling flag, then
reuse it for the icon hold timer after breaking. `$49–$4F` remain free.
`PlatformMount_Types` pairs
each manager entry with its local X and Y from the platform top. A lone
spring always starts on the left. Only the right spring links back to a
sibling, so it mirrors X even if its allocation succeeds on a later update.
Art/PLC requirements are in
[Sprites and VRAM](Sprites-and-VRAM.md#platform-mounted-button-art).

## Hanging surfaces

`objects/D9 Hanging Surface.asm` supplies placement `$D9`: one controller SST
with independent state for both player slots. Classic mode retains the grabbed
horizontal position; traversable mode uses FBZ's alternating four-pose steps,
32-pixel grip spacing and eight-update pose timers. The final pose immediately
allows the next step to begin. Classic mode is invisible. Traversable mode draws
one FBZ metal handhold per grip, or can remain invisible over existing terrain
or parent artwork. Neither mode adds solidity.

| Word mask | Setting |
| --- | --- |
| `$003F` | Traversable handhold count, 1–63 (zero means one), at 32-pixel spacing. Classic: full span in 32-pixel units, zero defaults to 56 pixels. |
| `$0040` | Traversable only: drop at the final grip and exclude that end from initial grabs. X flip selects the left end; otherwise the right. |
| `$0080` | Traversable mode; clear selects classic. |
| `$0100` | Disable automatic release onto terrain or an object's solid top. Clear enables both. |
| `$0200` | Silence grabbing/traversal. |
| `$0400` | Hide traversable handhold graphics; keep the complete interaction span. |
| `$F800` | Reserved; retained in the authored word. |

`$0081/$0082/$0088` draw one/two/eight handholds; `$0488` keeps the eight-grip
controller invisible. All rows share the same ten resident tiles. The act must
load `Nem_HangingSurface` at `ArtTile_HangingSurface`; current loads cover GHZ4
and all four LZ acts. See [the art allocation](Sprites-and-VRAM.md#hanging-animation).
Other acts need their own compatible PLC entry and free destination bank.

The visible row uses one display-only helper, regardless of count. The controller
keeps its physical origin/word-width span and selects the intersecting grip cells
before queueing the helper. At most eleven grips intersect a 320-pixel viewport;
the helper chooses a 1–11 mapping with byte-sized bounds. This prevents offscreen
pieces consuming SAT entries or wrapping by 512 pixels. The ordinary renderer is
unchanged. A full pool leaves interaction active and retries allocation later.
The controller queues its helper after positioning it, independent of slot order;
reciprocal pointers protect cleanup against slot reuse and external deletion.

Classic catches character origins 24–47 pixels below the placement and pins Y
at origin+36. Traversable catches 0–23 and pins Y at origin+18; it snaps X to
the nearest containing 32-pixel grip cell's centre, measured from the array's
left edge. These are local offsets, with no zone/world-coordinate dependence.
`$0000` is the default classic grip; `$0084` is four traversable grips over
128 pixels; `$00C4` also drops at the final grip. Placement Y flip has no effect.

An A/B/C press releases with Y velocity `-$380`; held left/right adds X velocity
`±$200`. Release sets jumping, airborne/rolling state and rolling radii. Regrab
delay is 18 updates for a neutral jump, 60 with directional input. Grabs reject
other object control, grounded players, hurt/death, offscreen players and Debug.
Hurt/death, lost control, Debug and unload retire the old hanging state without
clearing an unrelated controller's control flags.

Automatic support release uses the player's paired foot probes and selected
terrain path. Only contact/penetration (distance `-16..0`) releases; finding a
floor farther down the probe does not. Solid-object support comes from the
shared engine's actual top-landing boundary, with its normal landing tolerance.
It releases before `RideObject_SetRide` assigns the new standing owner, without
a jump impulse. Objects merely passing below never trigger it. Disabling the
option suppresses terrain release and top-landing takeover while still hanging.

The player's existing `standonobject` index identifies the hanging controller,
but the standing status bit stays clear. Ownership resolution validates the
controller code and that player's active record before releasing it. No player
field, universal offset or SST size grows. Private state: display-helper word
at `$18` (unused X velocity), parent word
`$2E`, half-width `$30`, parent-relative Y `$32`, previous origin `$34/$36`,
expected parent code long `$38`, reciprocal-link address word `$3C`, then two
eight-byte player records at `$3E/$46` (active, cooldown, step, timer, direction,
alternating hand, requested pose and padding).
Private byte `$1A` (unused Y velocity) lets a parent request a centred grab;
ordinary D9 placements and platform children preserve the grabbed X as before.

Ordinary platform `$18` uses shared interaction profiles 6–9 to spawn a
classic child. Its usable half-width is platform half-width minus 4; the child
origin is parent Y+max(visible frame bottom, collision half-height)−10.
`Plat_HangingBottoms` records the two GHZ/EHZ frame bottoms and is checked
against the mappings. Both players can independently
stand above/hang below, including the opposite arrangement. Movement/sag update
the child before its interaction pass. The parent drives that pass once, so an
earlier free slot cannot cause a frame of lag. Its child executor checks lifetime.
Allocation retries when full; the platform keeps functioning. Unload/intangible
falling deletes the child and releases hanging players. The parent is the sole
placement owner; the child's respawn handle is zero. Reciprocal pointers and the
expected parent code protect against slot reuse and externally deleted parents.

Swinging platform `$17` uses the same profiles. Its child points to the physical
Obj18 body, including after detachment. The suspension never owns the grip.
The grip follows the body each update and is released on explicit or external
deletion. Chain links remain packed subsprites; hanging adds one SST per body,
not one per link.

`Hanging_SpawnChild` is also available to other platform constructors: a0 is the
owner, a2 points to its child-pointer word, d0 is the complete hanging settings,
d1 the half-width and d2 the signed origin Y offset. The caller drives
`Hanging_Update` after moving the child and owns explicit cleanup. Traversable
widths should be multiples of 16 pixels (a whole number of 32-pixel grips).

Source reference: skdisasm `73de97c6b55055bcb8089c1d55d006b02136f163`,
`Obj_LBZUnusedBarPlatform`, `Obj_FBZChainLink` and `Obj_SOZLightSwitch`.
Lowering-chain movement belongs to the adjacent `$DA` object below; lighting
effects and FBZ chain/array handover are not implemented. Player-art adaptation is documented in
[Sprites and VRAM](Sprites-and-VRAM.md#hanging-animation).

## Pull-chain grapple

`objects/DA Pull Chain.asm` supplies placement `$DA`, adjacent to D9 in the
object pointer table. It uses LBZ's working reversible lowering-grapple motion,
FBZ's chain/handhold artwork, and one parent-driven D9 classic child for both
players. It needs two SSTs, independent of chain length; no SST or universal
field grows. The placement origin is the fixed ceiling anchor. Placement flips
are ignored, as in the source grapple.
Enable the placement's any-Y loading flag when a long chain can be visible
while its ceiling anchor lies outside the manager's vertical loading window.

| Word mask | Setting |
| --- | --- |
| `$007F` | Travel in 8-pixel units: 0–1016 pixels. Zero gives a stationary chain. |
| `$0080` | Start at the lower end and rise while occupied. Clear starts raised and lowers while occupied. |
| `$0F00` | Resting chain links, 0–15, each 16 pixels. The handhold follows this resting length. |
| `$1000` | Silence the grab sound. |
| `$2000` | Disable automatic terrain/solid-top support release. |
| `$C000` | Reserved, preserved in the authored word. |

For example, `$0410` has four resting links and 128 pixels of downward travel;
`$0490` starts lowered and pulls upward instead. Either player activates the
motion, at two pixels per update. It returns only after the final rider leaves.
The original update ordering is retained: a new grab/release affects movement
on the next object update. The D9 child centres the grabbed character on the
handle and supplies rolling jump release, cooldowns, actual foot support,
animation and hurt/Debug cleanup. Its origin is grip-top+24, pinning the player
at grip-top+60 (20 pixels below the artwork's bottom), as in FBZ.

The main object draws the viewport's visible chain links and handhold directly;
there is no per-link SST or separate display helper. Ordinary generated mappings
cover 0–14 visible links plus the handhold, or 1–15 links when the handhold is
below the viewport. The fixed anchor, travel limit/current extension and resting
length live at `$30/$32/$34/$36`, with the owned child word at `$2E`.
`obY` is only the current display centre; physical movement and child placement
always use the saved anchor. Full-pool spawning retries without deleting the
placement; unload releases both players and deletes the child. Reciprocal
ownership also retires an orphan if its parent is externally deleted.

The shared handhold/chain PLC is loaded in GHZ4 and all LZ acts; other acts must
reserve/load that bank before using DA. Its editor preview draws the complete
resting configuration, including the initially extended variant. GHZ4's own
Debug list exposes both directions beside the swing/platform tests.

Sources: s2disasm `15e9fd52a65318bec3d5e746ce48dba6db6910db` object `$80`
(MCZ moving vine and WFZ hook share `Obj80_Action`); skdisasm
`73de97c6b55055bcb8089c1d55d006b02136f163` `Obj_LBZLoweringGrapple`,
`Obj_FBZChainLink` and `Obj_SOZLightSwitch`. SOZ's darkness timer and LBZ's
separate `Obj_LBZRideGrapple` zip-line are not part of this generic object.

## Labyrinth chase

`objects/S1/77 Boss - Labyrinth.asm` adapts the flight path from
`_incObj/77 Boss - Labyrinth.asm` in s1disasm `05d86b9a`. The
[Act 3 event](Levels.md#labyrinth-art) owns the single spawn. Keep
the ship out of the placement file. Green Hill and Labyrinth reserve the
hull, cockpit and exhaust together. A failed child reservation retries.

P1 reaching X `$1DA0` launches the pod. After two diagonal legs it sways
16 pixels either side of X `$1E70`. At 72, 112 and 152 pixels above P1
it slows to half speed, quarter speed and a stop. Eight hits award
1,000 points once, double the climb and exit speeds, and trigger fiery
bursts every eight updates. A hit flashes both active palette rows for
32 updates and restores each saved color.

The undamaged or partially damaged pod waits for P1 at X `$1EC8` or
farther right and Y `$F0` or higher on screen, then turns for 50 updates.
The broken pod skips both waits. The chase releases the lock and restores
the act track unless the air warning is active or an early capsule press
already ended the fight. The latter keeps the capsule open through the tally.

## GHZ boss and boss explosions

`objects/S1/3D Boss - Green Hill.asm` retains the classic ship, faces, eight-hit
fight and escape. Flight follows S1's timed pattern: a 120-frame opening pause,
a quarter-pixel/frame first pass from the center, then one-pixel/frame return
passes separated by the original wait counter. The predecremented `$7F`/`$3F`
movement timers preserve S1's exact subpixel endpoints, rather than reversing
at invented coordinate bounds. Vertical bobbing continues through pauses.

Placement subtype bit 0 selects the shared pilot: clear for Eggman, set for
EggRobo. The EHZ boss uses the same setting; its constructor copies the selector
to the cockpit before reusing the parent's subtype for runtime state. Current
authored fights remain Eggman. Both pilots share one eight-tile VRAM reservation;
only one pilot can animate independently in an arena. See
[head streaming and source ownership](Sprites-and-VRAM.md#shared-eggman-heads-and-exhaust).
Eggman's defeat expressions retain their existing timing. EggRobo holds the
source broken-head pose throughout explosions, recovery and escape.

Each of the six weapon pieces drops two pixels/frame to its own stop, then the
root signals readiness. The mount ends 32 pixels below the ship and the ball's
radius remains 96 pixels. The pendulum waits for the first flight pass, then
keeps swinging during subsequent pauses. One sine call positions all links.
The ship and weapon constructors retry insufficient SST capacity; flight waits
at the anchor until the complete weapon is ready, without wrapping its timer.

Defeat immediately makes the attached weapon harmless. After the first boss
burst is created, a shared clock waits 64 boss updates before releasing the
mount, four links and ball together as independent debris. The clock occupies
the ship's previously unused private byte `$31`; no SST or global allocation
grows. If no burst slot becomes available during the defeat phase, recovery
still releases the pieces. Debris uses Sky Sanctuary's indexed launch velocities
and `$38` gravity every frame.
Alternating drawing never gates movement. Detached pieces stop reading their
parent; faces/exhaust validate the ship before following it. The common
[head/exhaust art](Sprites-and-VRAM.md#shared-eggman-heads-and-exhaust) keeps each
vehicle's own cockpit/torso and shares only the head pixels. Hit flashing saves
and restores the actual palette word, and escape uses `GetLevelMusic`.

Boss and capsule PLCs leave monitor bodies and every content slot resident.
The capsule/exhaust banks end immediately before monitors; no ownership flag
or delayed monitor reload is needed. Capsule release keeps ordinary explosion
art while animals are active. Its existing `Pri_EndAct` scan waits for the last
`Flicky` object before invoking `Load_EndOfAct`, which starts results.

`objects/FC, FD & FE Explosions.asm` owns the shared boss burst controller and
its visual object. GHZ, EHZ and Mecha Sonic call `BossExplosion_Start`
during defeat. The helper retries a full pool and creates one controller
per boss. Parent byte `$4C` records controller creation in bit 0 and the
first successful burst in bit 7. Mecha clears its hit counter there before
starting the controller. GHZ's breakup clock waits for the first burst.

Each boss profile gives a count (bit 7 means continuous), power-of-two X/Y
half-ranges, the defeat phase and a word locating that phase in the parent
SST. The offsets are `$32` for GHZ, `$43` for EHZ and `$4E` for Mecha.
The controller checks the parent's code, routine and phase before emitting
every three frames. Wall, capsule and generator controllers leave the phase
offset at zero and follow the parent's code and main routine alone.
Low/high RNG words independently place bursts in `[-range,range-1]` on each axis. Animation,
art and timing are described in [Sprites and VRAM](Sprites-and-VRAM.md#boss-explosions).

The MMZ generator uses the same allocator and follows the parent during its
break. Its `TimeGenerator_Bursts` table starts with the effect code pointer
and holds 21 increasing update numbers and signed X/Y offsets from CD. A
frame byte of `$FF` ends the table. The capsule uses the shared scatter
calculation for one fiery burst per eight VBlanks at X −32…31 and Y 0…31
relative to the pressed switch. Its release begins 60 updates after the press.
The generator shell and capsule continue their own timers when the pool fills.

The emitter supplies `obGfx` before the visual initializes. GHZ clears its VDP
priority bit, matching the pod, so its foreground-plane waterfall covers the
bursts. Their sprite queue tier remains zero, ahead of the hull and cockpit at
`$180`, so explosions still cover Eggman's head. EHZ, Mecha and explosion-wall
emitters retain high VDP priority. Plane priority does not change sprite order.

Deployment, breakup and burst cadence/RNG come from skdisasm
`73de97c6b55055bcb8089c1d55d006b02136f163`, `Obj_SSZGHZBoss`,
`Child_Draw_Sprite_FlickerMove`, `Set_IndexedVelocity` and
`Obj_CreateBossExplosion`. Ship flight and pendulum phase follow s1disasm
`15dfa3a6ee4c53aeb482233e493755c84b4f3479`,
[`3D, 48 Boss - GHZ Main and Wrecking Ball.asm`](https://github.com/sonicretro/s1disasm/blob/15dfa3a6ee4c53aeb482233e493755c84b4f3479/_incObj/3D%2C%2048%20Boss%20-%20GHZ%20Main%20and%20Wrecking%20Ball.asm)
and `15 Swinging Platforms.asm`, rather than Sky Sanctuary's flight logic.

The later breakup follows the HCZ, MGZ drill and CNZ end bosses' defeat sequence:
`BossDefeated` sets a `$3F` counter, `Wait_FadeToLevelMusic` waits 64 updates,
then the callback sets bit 4 of the parent's `$38` flags to release its parts.
CNZ's `sub_6ED4C` separately disables collision on the defeated bit and scatters
on that later flag. Mecha GHZ uses `Child_Draw_Sprite_FlickerMove`'s immediate
defeated-bit test instead. Our clock starts at the first burst allocation so
pool pressure cannot spend this delay before any explosion is created.

The same module includes the assembled, currently unplaced `BossExplosion_Wall`
entry point. Queue `plcid_ExplosionWall`, wait for the PLC queue to finish, then
allocate a normal SST and set its `code` to `BossExplosion_Wall`. The constructor
retries until four emitter slots are available. Its anchor starts at camera
X −128 / Y +128 and advances two pixels/frame until it passes camera X +128.
The two large and two normal emitters follow it, each emitting every three
frames within ±128 pixels. These retain DEZ3's `$16/$18` profiles: large emitters
run continuously; normal emitters count down to 127 bursts, or end with the wall
sooner. The wall deletes itself and its emitters stop; already spawned visuals
finish independently. The DEZ ending transition is left to the invoking level.
Art requirements are in [Sprites and VRAM](Sprites-and-VRAM.md#boss-explosions).

## Sonic 1 fireballs

`objects/C0 & C1 Fireballs.asm` adapts s1disasm `2c51d46a`'s objects 13/14.
Mystic Island placement `$14` is the visible Starlight maker; `$15` is an individual
fireball. The maker creates the same `S1Fireball` projectile used by `$15`,
passing its complete subtype word and X/Y placement flips. Shots start 16 pixels
out from the maker center along its nozzle. Emitted children
have no placement handle. Individual placements release theirs on deletion.

| Subtype field | Meaning |
| --- | --- |
| Bits 0-1 | Arc strength: initial Y speed `-$400`, `-$500`, `-$600`, `-$700` |
| Bit 2 | Straight flight: clear for an arc; set for flight until terrain impact |
| Bit 3 | Straight-shot axis: clear vertical, set horizontal; ignored by arcs |
| Bits 4-7 | Maker interval: 30, 60, 90, 120, 150, 180 updates; values above 5 clamp |
| Bits 8-15 | Reserved, preserved by maker and projectile |

Horizontal straight shots move right, or left with X flip. Vertical shots move up, or down with Y flip.
Y flip also mirrors arc velocity, gravity and the return-to-origin deletion
test. Straight speed is `$200`; direction is not
a separate subtype. Arcs apply `$18` gravity toward their launch surface each update and expire after returning
past their starting Y on the return leg. Their animation follows actual velocity.

The maker follows skdisasm `73de97c6b55055bcb8089c1d55d006b02136f163`
`Obj_LRZFireballLauncher`: a routine-pointer wait, visibility gate, mirrored muzzle
offset and allocation after the current SST. An earlier-slot fallback preserves
firing when only slots before the maker are free.

The maker advances its timer offscreen, but fires only while its origin is
visible. A full pool drops that shot and retries on the next interval. Straight
shots use the live CD floor/ceiling/wall probes, stop on impact, show the impact
pose and delete. Initialization installs the current routine directly in `code`;
motion and
impact states have no dispatch table. Only the impact animation uses `obRoutine`
as its completion signal. Original harmful 8px contact radii and launch sound remain.
`S1Fireball_FromBoss` optionally selects the original lower drawing tier; no
boss currently sets it.

EHZ/HTZ Debug lists offer six fireball presets: makers `$30`/`$34`/`$3C` and individual
fireballs `$00`/`$04`/`$0C` (arc/vertical/horizontal). Direction inherits the Debug
cursor's placement flips. SonLVL exposes both objects, independent straight-flight
and axis flags, arc strength and the maker interval. All four acts already load
the shared art; no layout placements are added. See [fire art](Sprites-and-VRAM.md#fire-art)
for its horizontal/rotated housing, palette and bank ownership.
