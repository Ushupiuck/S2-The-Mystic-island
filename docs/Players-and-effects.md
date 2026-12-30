# Players, solids and effects

Object 01 runs Sonic and Knuckles. Object 02 runs Tails as the leader or as
either character's companion. Use the actor's `character_id` for behavior,
the player slot for ownership and `Player_mode` for party selection. On Level
Select, C cycles Sonic & Tails (0), Sonic (1), Tails (2), Knuckles (3) and
Knuckles & Tails (4). Art and bank ownership are in
[Sprites and VRAM](Sprites-and-VRAM.md).

Sonic supports the S3&K Insta-Shield and the fire, lightning and bubble shields.
Super forms and the homing attack remain unfinished. The old sound-only homing
hook is retained in `objects/W.I.P Objects/Sonic Homing Attack.asm`; its future
regular-blue-shield action is not enabled. Rolling jumps retain air steering.

The three characters share jump setup, roll sizing, gravity, landing, timed
animation decoding and the terrain transport. The ordinary airborne paths push
a landing callback with PC-relative `pea`. The transport invokes it on landing
and discards it while airborne. Only the leader's landing clears the enemy
combo. `Player_ResetOnFloor` checks for Sonic's bubble rebound on terrain
and object tops. `Player_ResetOnFloor2` skips the shield check and goes straight
to the shared reset for Tails, Knuckles's glide and climb exits, and landings
from hanging surfaces.

## Knuckles

Object 01 uses standing radii 19/9 and ball radii 14/7 for both characters.
Tails stands at 15/9. Knuckles jumps at `$600` dry and `$300` underwater.
Press jump again during a real jump to glide. Hold to continue, steer left or
right to turn and release to drop. A forced roll, spring launch or walk off
a ledge cannot start a glide.

| `knuckles_glide_flag` | Response |
|---|---|
| 1, gliding | Accelerate from `$400` toward `$1800`. Try the wall first when the CD reports a wall and a landing together. |
| 2, dropping | Releasing jump quarters horizontal speed. A bumper or boss supplies its own rebound. A terrain landing locks motion for 15 ticks. |
| 3, sliding | Hold jump to skid, slowing by `$20` per tick. Release or stop to get up under a clear ceiling. Losing both feet causes a drop. |
| 4, climbing | Up and Down move along the current wall. Jump kicks away. An external horizontal displacement releases the grip. |
| 5, pulling up | Check the lip and standing clearance before committing to the ledge animation. Restore grounded control on top. |

The state aliases Sonic's shield action and Tails's flight flag. Read it only
for Knuckles. Terrain uses 10/10 radii during glide, slide and climb (5/5 for
miniature Knuckles). Ordinary object handlers see the configured standing
radii. A slide retains airborne control and emits skid dust at Y+6 every four
ticks while full size, dry, with sufficient air and a free dust bank.
On a supported slide, each moving update with `Level_frame_counter & 7 == 0`
queues `GroundSlide`. Touchdown, stopping and sliding off an edge are silent.
Landing from a glide drop queues `GlideLand` once. Running keeps its own skid.

When jump is released during a descending glide, `Knuckles_Release` probes
both standing foot positions at glide height. If the change in radius would
carry a foot through the floor, anchor it there before unfolding. This covers
gaps of 0–8 pixels at full size and 0–4 when miniature. A clear ceiling gives
the normal drop landing. A low ceiling keeps Knuckles in the compact skid.
Upward rebounds and floors already above the feet bypass this check.

While climbing, the first solid wall pixel lies 12 pixels from the center
(7 when miniature). Object 01 selects the [climb mappings](Sprites-and-VRAM.md#knuckles-player-assets-experimental)
for the wall face on grab and every fourth movement update. `obAniFrame`
indexes the six poses. Up and Down cycle in opposite directions and idle
keeps the current grip. The player, camera and wall sensors keep their
normal coordinates.

Gliding and sliding attack enemies, monitors and the time generator. Only
active gliding deflects projectiles marked for shield deflection. A curled
Dango rebounds the attacker as a ball. Springs, see-saws and the SMZ stomper
clear pending jump, charge and ability state before launch. Air-enabled
auto-roll gates take over a glide. Ground-only gates wait for ground contact.
See the [disassembly comparison](S3K-player-reference.md) for the original
sites, port decisions and work remaining.

## Shared terrain and movement

Terrain geometry uses each actor's active normal and tangent radii.
The CD executor retains them across the paired scans; ground attachment,
jump clearance and proposed growth share those same four directional pairs.
Side and forward probes reach the active width plus one contact pixel.
Near a cardinal surface, the forward probe's lower offset is the active height
minus width minus one, clamped at zero and directed toward that support.
No standing, rolling or miniature reach is selected inside the sensor paths.
Landing uses top solidity; walls and clearance use L/R/B solidity, including
clearance directed downward from a ceiling.

The reference is CD's [paired probes](https://github.com/sonicretro/scddisasm/blob/791253ba1922d7c4142a40975860d1b3bb37b9f7/src/common/object_block_collide.asm)
and [ground attachment](https://github.com/sonicretro/scddisasm/blob/791253ba1922d7c4142a40975860d1b3bb37b9f7/src/common/player_ground_collide.asm).
CD's fixed ten-pixel single probes and global miniature checks are not adopted.
S2/S3&K's speed-dependent attachment below is retained instead of CD's fixed reach.
Both ground probes and `Player_ResizePosition` round exact 45-degree ties to
the even cardinal quadrant: `(angle + 31 + ((angle >> 6) & 1)) & $C0`.
Rolling, growing and landing preserve the supported world point on floors,
both walls and ceilings, including those boundary angles.

Ground attachment follows S2/S3&K's speed-dependent reach: four pixels plus the
absolute signed integer tangential speed, capped at fourteen pixels. Floors and
ceilings use X speed; walls use Y speed. A slow character leaves an abrupt drop
instead of walking down it with a stale flat angle. Airborne contact then supplies
the landing angle for slope acceleration and sliding. Running discs retain their
explicit `stick_to_convex` override; this is shared character physics, not AI.
When an attached disc's pair finds empty space near a quadrant seam, the CD
executor tries the neighboring quadrant. It accepts real support within the
existing fourteen-pixel contact limit and with less than a 45-degree normal
change. Neither pair finding support releases the actor without translating
them by the empty scan's distance. Ground-pair phase uses the normal radius on
all four axes; airborne waist probes retain their distinct width-plus-one reach.

An uphill floor tangent reaching horizontal support can release before that
ordinary reach limit, in the existing discontinuous-angle branch (`$20` or more,
45 degrees). Smaller normal changes keep their ordinary attachment, including
smooth S-tunnel entries. If the feet are not penetrating and the existing upward
velocity still points away after one update of normal/water gravity, the actor
becomes airborne with the incoming angle and both velocities intact. This uses
the current collision normal and exact vertical speed, without an authored ramp
flag, fixed launch speed or added jump impulse. Continuing diagonal support
retains its normal attachment; running discs retain their explicit override.
A third probe one foot span ahead must confirm the same horizontal support
height. A transient flat normal within a continuing wave retains contact.

The CD angle table resolves all four 45-degree ties toward a floor or ceiling.
Attachment, forward probe bias and jump clearance use the same convention.
The forward probe returns the normal it actually checked. Ground response uses
that normal directly, including when wall art supplies a flat-angle fallback.

A projected forward miss also checks crossed terrain along its normal. This
prevents a fast grounded run or roll from skipping a thin wall, in addition to
the airborne sweeps below. The existing signed-distance response clips that
update's velocity; it does not add a launch speed or change the support radius.

Forward ground probes leave a nearby supporting slope to `AnglePos` rather than
setting pushing and clearing inertia at a quadrant seam. In the shared CD
landing pass, a descending player's side sensors likewise defer shallow-floor
contact to the paired floor sensors. This preserves horizontal speed when a
tight curve briefly releases the actor. Rising waist sensors defer a roof
normal to the paired head probes too; true side walls retain their blocking
response. All three characters use the
same terrain paths, including their miniature forms. A horizontal jump that
grazes a wall with one head sensor compares roof penetration with the trailing
waist sensor. It clears the shallower overlap and keeps outward velocity.
Two obstructed head sensors establish a roof directly. Lateral landings use
the same vertical-speed allowance as downward landings.

When an airborne probe misses after crossing a tile boundary, the CD executor
retries along the approached normal from one rounded-up motion step earlier.
Floor/head pairs and left/right waist probes inspect every crossed tile, nearest
first. A hit must be a real surface crossed from outside; the two-tile empty
scan distance is never accepted as terrain. Upward reach includes the gravity
already applied after movement. Ordinary contacts retain their first result.
This recovers thin floors, roofs and walls without changing the other velocity
component or adding a mailbox request. These are directional sensor sweeps,
not a continuous sweep of the whole body rectangle along a diagonal.
Only a real crossed surface can raise the landing flag. Empty misses retain
the airborne pose and both velocities regardless of the cached contact angle;
a previous wall/ceiling normal cannot unfold a falling ball or stop its motion.

Top-only landing and established riding use the same surface:
object Y minus stood-on height minus the actor's radius. Equal-height platforms
transfer support without a temporary Y correction or camera step.

Corkscrews and spring tumbles share angle/facing calculation, with each character
selecting its own mapping range: Sonic's S2 frames `$5F-$6A`, Tails's reordered frames
`$62-$6D` and Knuckles's `$8A-$95`. Pushing refreshes the upright facing before the animation timer can
return, so a held pushing frame cannot inherit the walker's slope flips.

All three enter their normal states directly. They write inertia to X
and clear Y on a zero-angle floor before the usual wall probe. Their body
DPLC routines check the cached frame before choosing a source. Tails uses the
same early check for his separate rotor and copies both flight velocities as
one pair while carrying a passenger.

## Miniature players

Each player tracks standing radii independently. The miniature body is
20 pixels high with a 5-pixel horizontal radius. The ball is 16 pixels
high. Terrain sensors, object contacts and ring pickup use the active
shape. Resizing preserves the support point and waits if the growth space
or the next complete sprite upload is unavailable. Checkpoints and time
warps retain each player's form. Entering a new act begins full-size.

Grounded art aligns its last opaque foot pixel with that pose's radius before
slope rotation. Miniature Tails's flight uses the supplied whole-body rotor
poses while retaining animation IDs `$20-$24`; the separate rotor stays blank.
Full-size spindash/skid dust is suppressed in miniature form, including particles
already emitted before shrinking. Charging dust follows the active foot point.
Skid particles still use the standing radius on the ground.

## Tails and companion control

Manual controller 2 input takes precedence over following AI for ten seconds.
Ordinary offscreen recovery retains its five-second timeout. Flight energy
uses the existing `(8*60)/2` half-frame budget. Sonic uses frames `$D5-$D9`
when carried and uploads the center pose first. Full-size Knuckles uses the
remapped S&K carry sequence `$62/$DE/$DF`; miniature Knuckles retains the
sheet's `$E8-$EA` grip fallback. A forced drop keeps the carrier's
pose until landing. Tails's hurt handler releases the passenger's control lock
before recoil, and object-controlled movement cancels active manual flight
before releasing any passenger. Neither path waits for Tails to land.
In Tails & Tails either fox can carry the other. Object 02 resolves the
grip once, after both actors move. `Tails_CarryingPlayer_flag` stores the
passenger number (1 or 2), with zero for no grip. The higher flying fox can
pick up the other. The passenger's controller owns jump-off and direction.
CPU pursuit cannot pick up the leader or issue a passenger jump.

The carrying offset is the sum of the standing radii minus six pixels.
Full-size Sonic or Knuckles hangs 28 pixels below Tails. Two full-size
foxes use 24 pixels. Mixed or miniature pairs use their own radii.
Jumping out of the grip uses the shared roll transition and preserves the
passenger's form. Pickup and sustained flight require the same collision path.
If a switch separates the pair, Tails lets go with the normal regrab delay.

Starting manual flight or swimming from a roll checks the shared terrain
headroom with Tails's standing radii. A low roof on his active collision path
keeps him curled. He can try again once there is room to expand, preserving his
foot position.

Initialization updates body/tail together and retains position history. Flying
attacks use the S3&K upward sector and angle rounding; swimming and other sectors
retain ordinary collision responses. Large bubbles refill the touching actor's
air; only primary-player recovery changes music.

Tail copying/animation runs after other objects, so transports and moving
solids cannot leave it one carrier update behind the body. Body and tail share
the player's `tails_hidden` decision. Roll/jump anchoring derives the radius
difference from the character's defaults: Tails's difference is one pixel.
The common camera compensation uses those radii too, avoiding rolling camera
bob in every level. Wrapped camera distances are signed 11-bit differences.
`TailsTails` also accepts a Tails `BonusPlayer` parent and selects the private stage
tail art. Reload the parent pointer after directional animation: `CalcAngle`
uses `a2` for its lookup tables. Stage-specific behavior is documented in
[Special stage](Special-stage.md#debug-and-movement).

Companion approach targets use the standing leader's live platform-relative X/Y,
including bridge sag. An established approach steers during the jump and stops
within eight horizontal pixels. Tails closes large gaps before jumping; within
the 64-pixel jump window, a grounded Tails can jump immediately toward a higher
object without waiting for the global jump clock. Terrain-only climbs retain
normal timing. A deliberate lead jump preserves an established approach;
falling cancels it. Airborne Sonic cannot create an approach from nothing.

Below a flat, dry terrain ledge higher than a full jump, Tails checks for a
reachable side step on the normal jump tick. He samples up to four terrain
columns, steers to the intermediate landing, then turns back toward Sonic with
an early brake for the upper ledge. After landing he stays near Sonic until
Sonic moves. With no reachable step he waits for a route.
An obstacle hop requires left or right input from the follow logic. A push
flag alone can come from standing against a button within following distance.
Object and terrain approach jumps still use the height checks above. Collapse
flight uses the separate trigger below. Grounded zero-momentum locks and real slope slips use
CPU spindash recovery. A moving spring landing on flat ground uses normal
steering. When sharing a carrier
with nearly stationary Sonic, the target is clamped inside it and stale
horizontal input is discarded, preventing Tails from chasing a toe off its edge.
When both are attached to the same running disc, Tails rides at the leader's pace
and suppresses ordinary positional steering and auto-jumps. The existing
`stick_to_convex` byte carries the disc slot plus one while attached. A jump
or disc release clears it and restores normal following. Controller 2 can
still jump off on demand.

The leader sets `player_air_follow` when a move starts. `AirFollow_Sustained`
allows flight or swimming alongside a gliding Knuckles or flying/swimming
Tails. Only the glide phase qualifies. `AirFollow_Boost` allows pursuit
during an upward impulse once the leader rises more than
`Tails_CPU_DirectJumpHeight` (104 pixels) above the companion. Lightning's
second jump and the upward bubble rebound supply that impulse. A new dive
ends it. Ordinary jumps, ramps, springs, see-saws and horizontal fire dashes
supply no trigger. Height alone leaves the step route intact.

Tails can take off toward a level or higher leader. He checks the live
signed Y gap, including the wrap seam. A successful takeoff sets bit 7 of
the move byte, so an interrupted flight cannot restart on the same move.
CPU state 6 uses `Tails_CPU_FollowFlight` in the reach word while steering.
The normal flight controller retains headroom checks, solid collisions,
underwater state, energy and manual takeover. Steering leaves 24 pixels of
horizontal space, caps horizontal speed at six pixels per update and rise
at four. If the target moves below Tails, gravity takes over.

Local collapse flight requires an actually fragmenting retained ledge/floor,
Sonic running or deliberately jumping away, horizontal separation within
128 pixels and Sonic at least 24 pixels above Tails. A descending deliberate
jump still qualifies; merely falling does not. A touch countdown alone does
not qualify. The code validates one retained object's full pointer/state,
without scanning the pool. Controller 2 still wins. Reaching grounded Sonic
resumes following; a lead fall ends the tagged flight.

Once a collapse rescue is airborne, Tails moves up to six pixels horizontally
and one pixel vertically per update. He can fly down to a lower landing when
both the recorded position and the live leader are below him. If only the
recorded position is lower, he stays level. This uses the same signed Y gap
across a wrap seam. A lower leader never starts a rescue.
Ordinary respawn flight uses its original horizontal pursuit and vertical
`min(abs(dy)/16+1,6)`, without overshoot.
In vertically wrapping acts, flight uses the shortest signed Y distance across
the `$800` seam. This keeps repeated near-zero respawns in SMZ2's 50-ring secret
route from circling the whole level while chasing a moving lead player.
Takeoff clears standing/rider state; negative `obControl` prevents catch-up flight becoming a platform rider.
Bridge landing uses the selected log's depressed height.

Lost rings normalize Y after movement when the top camera boundary enables
wrapping, before probing terrain. Their independent 255-update lifetime uses
object byte `$2E`, rather than the X fractional position; horizontal movement
cannot change the timer. Wrapping retains ordinary expiry and the final-80-update
blink. Non-wrapping acts retain deletion below the lower camera boundary.
Their existing slot-based four-phase floor cadence remains intact. Contiguous
moving-ring runs can prefetch up to three falling/visible points through one CD
request, caching each answer for that update. Non-ring slots break the run;
other ring queries do not change its collision path or terrain. This batches
transport without changing pickup bounds, launch velocity or bounce geometry.

Focused HPZ/SMZ and collapse fixtures exist in [Testing](Testing.md). Historical
full-route samples predate the revised AI; complete revised-AI low/normal/high
route outcomes remain unmeasured. Do not treat old death counts as current results.

## Shields

`obStatusSecondary` uses the S3&K shield bits: bit 0 means an active shield,
with bit 4 fire, bit 5 lightning or bit 6 bubble. Blue has bit 0 alone. Damage
and death clear `$71` together; invincibility (bit 1), shoes (bit 2) and sliding
(bit 7) remain separate. The checkpoint-stage snapshot keeps `$77` and both
remaining power-up timers. [Sprites and VRAM](Sprites-and-VRAM.md#player-effects-and-ui)
owns art, palette, bank sizes and physical cache tags.

A shield pickup always replaces the collector's current shield. It also gives
the same kind to an unshielded live partner; an already shielded partner keeps
their own kind. This applies in both directions. Invincibility remains shared,
hides either shield temporarily, and preserves both underlying kinds. Solo
Tails uses the same pickup/protection behavior with no nonexistent companion.
Monitor contents `$2/$3/$4/$5` grant blue/bubble/fire/lightning respectively;
Debug lists and the editor expose all four.

Sonic's second A/B/C press during a player jump uses `double_jump_flag` for one
ability until landing. Invincibility and Super state suppress these actions.
Tails keeps flight/swimming and receives elemental protection and attraction.

| Shield | Sonic's aerial action | Passive behavior |
| --- | --- | --- |
| None | Insta-Shield: S3&K's finite attack window and 48x48 touch bounds | Window blocks ordinary direct hurt; no permanent shield/status mutation |
| Blue | No aerial action yet | Absorbs one ordinary hit |
| Fire | Facing-direction dash, X/inertia `+/-$800`, Y zero | Fire-tagged hazards cannot hurt; dissolves in water |
| Lightning | Double jump, Y `-$580`, with four harmless sparks | Attracts nearby rings; thunder-tagged hazards cannot hurt; dissolves in water |
| Bubble | Downward attack, X/inertia zero, Y `$800` | Refills/suspends each owner's air timer; water-tagged hazards cannot hurt |

In levels, the Fire Shield ignores presses while Sonic rises faster than the
jump release speed (`-$400` in air, `-$200` underwater). The next fresh press
at or past that threshold launches him immediately. As in
[S3&K](https://github.com/sonicretro/skdisasm/blob/73de97c6b55055bcb8089c1d55d006b02136f163/sonic3k.asm#L23400-L23464),
the camera starts 32 samples behind. `ScrollHoriz` limits that lookback to
the last position before the dash, preserving the history Tails follows.
At eight pixels per update on open ground with the camera at the tracking
edge, it holds for 16 updates and catches up over the next 16. The rotating
bonus stage uses its own axes and camera and skips the rise check and camera delay.

Bubble attacks rebound from terrain and shared object tops at `$780`, or `$400`
underwater, along the supporting slope's normal. Rebound retains the current
rolling/miniature radii, releases object support and rearms the next aerial
ability. The shared solid handler must not reattach a rebounding player.
Insta-Shield reach does not apply a physical enemy rebound to Sonic.

Fire dissolves using the existing explosion pixels without spawning an animal,
awarding points or adding an explosion sound. Lightning flashes/restores the
underwater palette for four updates; replacing its effect during that flash
also restores the palette. Blue and bubble remain usable underwater.
Flagged projectiles use the S3&K 48x48 shield-deflection region; ordinary enemy
contact keeps its normal bounds. NPC `shield_reaction` at `$2B` overlays private
scratch: bit 3 marks a deflectable shot, bits 4/5/6 match elemental immunity.
Buzz Bomber/Newtron missiles, Crabmeat balls and Buzzer shots opt into deflection.
Fireballs/flamethrowers opt into fire immunity; the existing electrocuter
opts into lightning immunity. Untyped hazards retain legacy
behavior; [typed invisible regions](Objects.md#invisible-walls-and-hurt-regions)
provide explicit water/fire/thunder authoring.

Level lightning attraction reuses the visible ring/path scan and S3&K's per-axis
acceleration (`$30`, four times that while reversing). Each moving ring belongs
to its collector, reserves its source with `RingStatus_Attracted = $8000`, and
becomes consumed only on award. The initial scan respects authored paths. A
claimed ring follows its owner's path through a switcher, including curtain
priority; its owner can collect on the exact path-switch update before the ring
moves. Claimed rings use the shared player bounds to collect from a door-locked
owner even while the ordinary touch pass is suppressed; this never enables
enemy/hazard contact. Other characters' touches still require the ring's current
path. Shared layout rings remain shared. Losing the shield or outrunning the retained camera
X band changes the live body into a falling ring at its current position and
velocity, with its current path/priority. Only final unloading/expiration or stage
suspension releases an unawarded source record; switching planes never does.

Loose rings, including the goddess/statue's emissions and damage spills, check
both live lightning-shield owners within the same capture bounds as layout
rings (64 pixels plus the six-pixel ring edge per axis). Acquisition reuses the
same SST and velocity, needs no free slot and awards nothing until contact. A
loose ring retains its remaining lifetime during pursuit and resumes it on a
fall; the lost-ring art clock restarts to cover the resumed body. The primary
character wins a simultaneous claim. No shield means neither candidate is tested.
Full pools retain S3&K's immediate-award fallback for layout rings. Era snapshots
skip magnetic reservations; checkpoint departure releases in-flight source
records before capturing ring progress.
The [rotating stage](Special-stage.md#carried-shields) implements the same passive
attraction against its separate grid format. It also adapts Sonic's aerial
shield actions and bubble contact normals to the rotating board; ordinary stage
jumping and Tails controls retain their existing behavior.

## Monitors and shared solids

Monitors support either actor. Standing relationships are valid only when the
player's object index and the monitor's rider flag agree. Stale ownership must
not snap a player to a distant monitor. A held spindash remains solid. Rolling
hits from above or either side break the box for Sonic, solo Tails and companion
Tails, including rising side diagonals. Rising contact from below retains the
S1/S2/S3 bump: reverse the player's upward velocity and kick the intact monitor
into its falling state. This underside check runs before the rolling break
check; S&K's removal of ordinary underside drops is intentionally not adopted.
Both responses use the same contact geometry for full-size and miniature actors.
Breaking detaches both riders and remembers
the actual collector, including for harmful rewards.
The ten-ring monitor saturates the shared inventory at 999, matching ordinary
ring pickups and keeping the three-digit HUD within its numeric glyphs.

A standalone box installs its current update in the SST's code pointer.
A carried box keeps a stable entry for its owner and chooses the update from
its routine byte. Both prepare each actor's collision inputs at the point of
use. Established riders still use the shared standing handler.
All ten contents use the same six-pose blink pattern with their own icon frame.
A broken box plays two blank poses, then holds the broken base. Obj12 keeps
the floating icon's draw header in the spent collision fields. The icon rises
from the break position while the shell follows its carrier. The reward and
consumed state still apply when the pool is full. Only the explosion needs a
free slot.

The icon grants its reward once after 32 frames of ascent, or on the break
frame for a Y-flipped box. It draws on the award frame and for another 29
updates. A one-time table lookup selects the reward type. Invincibility awards
refresh the live players' stars during boss fights and low-air warnings while
preserving their music.

Object status rider bits 3/4 represent primary/companion; the on-object flag on
either player is bit 3. Capsule detachment clears bit 3 on both players and sets
their airborne state, preserving subsequent terrain following.

Smashable walls save each actor's horizontal speed before solidity stops it.
Use that actor's fresh side-contact flag and require the saved signed velocity
to point toward the wall. Exact-edge or overlapping contact while retreating
is not an impact; stale pushing flags cannot break it. Knuckles needs no
minimum speed or roll, and drops out of a glide with his momentum intact.
Landing on top or stationary contact leaves the wall standing. Sonic and
Tails need a roll at `$480` or faster, including airborne impacts. Either
actor can break the wall independently. Breaking it releases riders still
owned by that wall. The shared collision and writable CD terrain routines
remain unchanged.

Checkpoint bonus-stage returns and same-act time travel preserve persistent
switch channels in three banks (Present, Past and shared Good/Bad Future),
matching CD placement ownership. Momentary holder counts belong to live SSTs
and are cleared on reconstruction; an unlatched channel with former holders
loses its effective active bit. Ownerless triggers and toggle latches survive.
Death and normal act entry clear all three banks. SSTs are $50 bytes (20
longwords), with all 23 reserved and 90 dynamic slots retained.

Life monitors reuse the portrait actually loaded for the HUD; the opposite
portrait uses the shared monitor DPLC cache. The art selection and its recorded
identity are described in [Sprites and VRAM](Sprites-and-VRAM.md#monitor-contents).
Sonic's life/monitor art uses the corrected blue and two red shades. Both live
actors can collect hidden end bonuses, awarding the shared score once.

The rare solo-Tails/backtracking monitor failure was not fully reproduced in
its exact original route. Ownership/contact regressions cover specific cases;
they do not establish that every rare monitor failure is solved.

Ducking and charging a spindash use the rolling radii in the SST with the
rolling status bit clear. Full-size players use height/width radii 14/7,
miniatures 8/5. On flat ground, the center moves down five pixels for Sonic
and Knuckles, one for Tails, and two for miniatures. `Player_Resize` keeps
the foot point fixed. The camera and the
[body and tail sprites](Sprites-and-VRAM.md#mapping-and-rendering-abi) retain
their standing origins. The pit check sees the new center immediately.

`Player_TouchBounds` trims another two pixels at the top of a duck. This
gives a 16×20 touch rectangle for a full-size duck and 10×12 for a miniature.
Solids, terrain and platform carry use the actual radius pair directly.
A stationary landing with Down held can go straight from a ball to a duck.
Releasing Down under a low roof keeps the player tucked until the standing
shape fits. A player can aim, charge and release a spindash while tucked.
Growth sweeps from the current physical head to the proposed head, including
thin roofs that end inside the expanded body. The same sweep protects
miniature growth and expansion away from wall and ceiling supports.

A ball stopped beside a side wall may shift sideways by at most the increase
in width plus one contact pixel before standing. The engine checks the wall's
normal at the waist, then retries full headroom. A real roof or an opposite
wall still prevents growth; rejected trials restore the original X/width.
A stationary player holding Down on a flat surface keeps their current X and
can pan the camera down without a repeated standing-room probe. Releasing Down
or trying to walk can use the sideways correction to make room to stand.
Airborne and wall/ceiling-supported transitions do not use this sideways retry.
AutoSpin's tunnel retention is described under
[rolling tunnel entrances](Objects.md#rolling-tunnel-entrances).

Closed trapdoors try top landing before full solidity. Their first
closed frame resolves shallow foot overlap across the physical 24-pixel body;
closed sides and rising underside contacts remain solid.

### Spring contacts

Horizontal springs use 15 pixels for landing and 16 for standing, matching
their visible top.

Spring placements select vertical, horizontal or diagonal with subtype
`$00`, `$10` or `$30`. X-flip reverses the horizontal component. Y-flip
selects the underside launch for vertical and diagonal springs. Upright
springs use the shared flat or sloped top-only contact. Inverted springs
retain a passive top on their backing plate, with a one-way launch face
underneath. The inverted diagonal plate spans X=-20 through -5, mirrored
to +4 through +19 by X-flip, and its top is 16 pixels above the origin.

Each actor passes the input-path filter before contact. The subtype's Layer
setting selects the actor's path after launch. Each spring has a sound cooldown
of eight updates shared by its two actor checks. Straight red/yellow strengths
are `$1000`/`$A00` in 8.8 units. Diagonal components are `$B40`/`$740` and
retain the incoming transverse projection within the signed velocity range.
Initialization caches signed vectors for the placement flips and keeps the
indexed strength tables within the 68000's signed 8-bit PC-relative range.

### Upward rider clearance

Before placement, a flat/sloped support checks the physical body's leading
side on the rider's terrain path, using its head, waist and last body pixel
above the foot-contact row. A flush terrain seam at the contact row is floor,
not a lateral obstruction; a raised surface intersecting the body remains
solid. The sweep
starts at the last supported X, covering the player's own walk/roll plus the
support's carry. This also runs on a purely vertical lift when the rider
walks sideways. A duck or charge uses the compact body with its shifted
physical center. Thin walls and long steps retain the first crossed surface.
Only penetration caused by that combined movement is corrected; existing
overlap cannot eject a rider sideways from a real roof. Velocity, pose and
ride ownership remain intact. Flat/sloped supports, mounted payloads and
wheel-carried payloads use this shared response.

Any solid support that raises a rider checks the center and both shoulders
against side/bottom solidity on that rider's active terrain path. This includes
full-solid terrain. The test follows the actual position step, so platforms
that write coordinates directly also use it. For a slope or bridge, the last
supported X determines whether the surface itself rose beneath the player.
The check runs during a physical ride, with player and Debug control overrides
respected. Same-height and downward carries skip the ceiling check after
resolving their horizontal carry. The upward path sends the proposed hitbox
through the CD headroom packet and preserves the larger register set only
when the pose changes or the rider dies.

The rider keeps their feet on the support. If a rise blocks standing on the
same update the player unfolded from a duck or ball, the engine keeps them
tucked as long as that pose fits. A rider whose current pose overlaps the
ceiling during the lift is crushed.

CD puts its ceiling probe in shared `SolidObject` after the object's Y movement.
Its top-solid entry goes through the same path. CD checks the object's vertical
speed and uses one center probe. [Sonic CD solid-object routine](https://github.com/sonicretro/scddisasm/blob/791253ba1922d7c4142a40975860d1b3bb37b9f7/src/common/solid_object.asm#L279-L351).

Running discs use the configurable capture ellipse and ownership described
under [running discs](Objects.md#running-discs).
Terrain conveyors apply one push per player/frame using `conveyor_applied`.
The wheel is a separate carrier with independent ordinary payload objects;
its `WheelPayloads` table owns routine, vertical offset, subtype and facing.
Payload presets and object properties belong in the
[SonLVL guide](../SonLVL%20INI%20Files/README.md).

Spikes (`$15`) retain S3&K's floor/side/ceiling and movement behavior for both
actors. The damage path preserves simultaneous contact flags and checks the
player SST byte `flashtime`. High subtypes `$00-$70` select S3 sizes/orientations;
`$80-$D0` add S1 arrangements using the same resident art. Low `$0-$3` select
stationary, vertical, horizontal or pushable movement. Y flip selects ceiling
behavior. See SonLVL for arrangement dimensions; reverse gravity, competition
art and FBZ spikes are not implemented.

## Water and shared effects

Splash `$06` and dust `$05` remain separate objects. Each player has independent
air, mouth bubbles and countdown objects. Nine visible splash frames and ten
six-tile number frames stream through the common atomic art loader. The two
physical player banks cache both source kind and frame; matching frame numbers
from different sources are not a cache hit. Bank allocations/cache offsets
are defined in [Sprites and VRAM](Sprites-and-VRAM.md#effects-and-ui-ownership).

A live splash takes precedence over dust, including offscreen splashes. Skid
particles disappear when their bank changes. Spindash dust stays hidden while
airborne; held charge restarts its first frame on landing after any splash
finishes. Landing on an object counts as ground. Full DMA queues retry a whole
frame. Countdown numbers use screen-space rendering and disappear on air
refill or leaving water. Resident bubbles are separate from streamed numbers.

Both players' invincibility trails use the shared gray ramp. Their lifetime
and animation are independent; shield/star physical banks remain coordinated.
Shields update once after the dynamic object pass, so carriers and teleporters
can finish moving both owners first. Star lifetime, allocation, art and orbit
advancement stay in the ordinary object update; the late pass then constructs
and queues each composite once. Its leading pair uses the final owner position;
the other three pairs retain the original recorded-position trail. The dynamic
star scan runs only during invincibility and adds no RAM or reserved slots.
Points popups similarly use separate per-player banks, including primary Tails.

## Input locks and stage exits

Both [signpost finishes](Objects.md#signpost) leave controls free until their
spin ends. One shared routine starts results and supplies held-right input to
both players, overriding manual controller 2 and companion AI. Results do not
wait for the characters to leave the screen. The finished sign maintains this
input, so leaving Debug during results restores the same automatic walk.
Drowning and Game/Time Over retain precedence over the scripted walk.
Game/Time Over's high-bit `f_lockctrl` lock clears both
logical controls and blocks Debug, while retaining raw A/B/C for the card.
Sega/current Continue placeholder and level restart release it. Objects keep
updating after primary death.

The first lethal event stops the primary player's clock. A hit or air
expiry holds the displayed time immediately. The other HUD counters and
level objects keep updating. Time Over can start on the tick after
`9:59.99` only if the clock is still running. A later event cannot change
the cause or start a second fall.

During the normal fall (routine 6), Debug placement can still rescue the
player. Exiting placement restores the previous clock enable flag from
`death_saved_clock` in the unused spin dash charge field. Drowning locks
logical input and Debug immediately on air expiry, before its 120-tick
animation. Low air alone allows Debug. Companion drowning leaves the
primary clock and controls alone.

Once the primary passes 256 pixels below the camera, `Player_GameOver`
clears the player's code pointer as the giant ring does in `Flash_End`.
Routine 8 remains a marker for the camera and other objects. The object
loop skips the player, so Debug cannot revive them after the life deduction.
An empty counter stays at zero. The last life always gives Game Over.

With lives left, a timeout shows Time Over. An ordinary death instead runs
`Player_RestartCountdown` in the first Over card slot, `v_restarttimer`.
That slot executes later in the same pass, so it starts at 61 and has 60
ticks left at the end of the frame. Restart clears the input lock.

Scene entry clears both live and saved-jingle speed contexts, preventing shoes
tempo from leaking into the next scene. Act-specific song lookup and drowning
recovery are described in [Levels](Levels.md#per-act-music).

In the rotating stage, `BonusPlayer_Fall` quantizes the displacement before
collision so the tested and committed moves agree. If `SSS_ChkItems2` replaces
velocity with a bumper rebound, it validates the new destination, retaining an
unobstructed axis when possible. There is no wall-escape scan or Debug-based
correction. The stage's separate ABI is in [Special stage](Special-stage.md).
