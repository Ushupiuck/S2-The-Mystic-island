# Wind / water currents

Normal player updates call WindTunnel_Player after resolving logical controls. The
same data-driven routine works for Sonic, standalone Tails and companion Tails
(AI or controller 2). It does not require water or an object slot. Each region
uses min-inclusive / max-exclusive bounds and the first enabled match wins.

## Authoring

Edit the four-entry-per-zone WindTunnel_Index in _inc/WaterFeatures.asm.
Point a level/act at a list whose first word is the number of records.
Each 14-byte record is seven words:

| Offset | Meaning |
| --- | --- |
| $00 | Minimum X |
| $02 | Minimum Y |
| $04 | Maximum X |
| $06 | Maximum Y |
| $08 | Signed horizontal velocity, 8.8 |
| $0A | Signed vertical velocity, 8.8 |
| $0C | Flags |

Flags are bit 0 = X steering instead of Y, bit 1 = positive transverse
entrance suction (down for horizontal flow, right for vertical flow),
bit 2 = negative transverse entrance suction (up or left), bit 3 = no
steering. Do not combine the two suction bits. Bit 7 enables both steering
axes; bit 3 takes precedence. The larger absolute component
of the effective current (after switch reversal) determines its upstream axis; equal magnitudes
choose X, and zero flow has no suction. The first 128 included pixels at
the upstream edge receive 2 px/frame along the perpendicular axis, in either
flow direction. Steering adds/subtracts 1 px/frame along the selected axis.
Facing follows the resulting horizontal velocity after steering and bounds;
zero horizontal velocity preserves facing. Use reasonable velocities within
the signed 8.8 range, including steering and suction. Movement integrates once and still runs level
bounds and air terrain collision; ordinary jump, gravity and spindash
acceleration are skipped while captured. No new SST or RAM bytes are allocated.

### Switch-controlled currents

The same 14-byte record supports CD-style switching without a separate object
or RAM allocation. Bits 4 and 5 independently select activation and reversal,
bit 6 inverts the channel condition, and bits 8–11 select channel 0–15 in
f_switch (bit 0). Bits 12–15 remain free. If neither activation nor reversal
is set, the channel and inversion fields are ignored.

- (1<<wt_switch_enable)|(6<<wt_switch_shift): active while channel 6 is set.
- (1<<wt_switch_reverse)|(6<<wt_switch_shift): normal direction when clear,
  reverse X and Y when set.
- (1<<wt_switch_enable)|(1<<wt_switch_invert)|(6<<wt_switch_shift): active
  while channel 6 is clear (complementary fan/jet).
- (1<<wt_steer_both): allow steering in X and Y simultaneously.

The first enabled overlapping region wins. Disabled regions are skipped, so
another current may take over at the same location. Switch reversal is applied
before entrance suction, player steering, facing and bubble drift. A momentary
button produces momentary switching. An AF button with subtype $0100 OR
channel ID toggles the latch on each fresh press; the effective bit 0 stays
set after release until the next press. A held momentary button on the same
channel also keeps it active. Visual fans can read the same bit, independently
of water or current physics. Avoid reversing the unrepresentable
opposite of -$8000; use normal gameplay speeds.

The default table intentionally contains no live region placements: the old LZ
bounds were explicitly filler. WindTunnel_LegacyLZ enables those historical
coordinates only for development. WindTunnel_TestBasin enables two test
regions around the GHZ4 start (not a verified navigable route). Neither switch
is on by default. Regions apply to all timezones of the chosen act; validate
terrain in each era before authoring live bounds.

## State and interactions

f_wtunnelmode bit 0 is primary, bit 1 is companion. f_wtunnelallow is a shared
physical inhibit (legacy Labyrinth flapdoor); f_wtunnelallow_p2 additionally
inhibits the companion. A scripted control lock, debug mode, a running disc
attachment or a Tails carrying pair takes precedence. Each player releases
any previous standing support on capture. The Mega CD air collision call
receives only the selected player's boolean. Mouth bubbles use the region's
horizontal vector at their own position with fractional drift.

Reference: Sonic 1 LZWaterFeatures.asm, Sonic 2 WindTunnel, Sonic CD
(test branch, src/r4/main.asm CheckWaterCurrents and water_currents_1a.asm,
water_currents_2c_2d.asm), Sonic 3 & Knuckles HCZ_WaterTunnels. The current table/flags and single integration are Mystic
Island's adaptation, not a byte-identical port.
