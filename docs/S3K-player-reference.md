# S3&K player reference and Object 01

The Experimental branch runs normal Knuckles in
[Object 01](../objects/Common/01%20Sonic.asm). See
[Players and effects](Players-and-effects.md#knuckles) for inputs, state values
and collision ownership. The unassembled `objects/W.I.P Objects/S3K Player.asm`
was the starting point. It retains upstream frame IDs and the unported
transformation and reverse-gravity paths. Keep it separate while those still
need review. The live animations use the [reordered frame IDs](Sprites-and-VRAM.md#knuckles-player-assets-experimental).

## Sources and comparison

Credit to Sega, Clownacy and the sonicretro disassembly contributors.

- [S3&K player and object code](https://github.com/sonicretro/skdisasm/blob/73de97c6b55055bcb8089c1d55d006b02136f163/sonic3k.asm)
- [Knuckles in Sonic 2](https://github.com/sonicretro/s2disasm/blob/c336fede00092017f48c9d7851e0d3728c4fae2b/s2.asm)
- [Common S2 ancestor](https://github.com/sonicretro/s2disasm/tree/24f8782d0c2a99e080df26c8c4e603b7fbda0f09)
- Mystic Island commit `3ca304a42c4c479468d52e03c2ffb27907ec4918` contains the earlier KiS2 extraction.

Compare the entire revision, including the conditional `gameRevision=3`
branches. Search for `KiS2 (Knuckles)`, `KiS2 (bugfix)` and `fixBugs` together.
Clownacy's fixes sometimes replace a retail workaround. For example,
`SolidObject_InsideBottom` must correct penetration even when a climber's
vertical velocity is zero. Clearing inertia alone leaves that overlap intact.

| Upstream site | Mystic Island treatment |
|---|---|
| `Knuckles_GlideControl`, four terrain distance helpers | The CD returns wall and floor contact in one pass. Object 01 tries the wall first, checks both grab sensors on the active path and restores the configured radii on exit. |
| `sfx_GroundSlide`, `sfx_GlideLand` | Match the [slide and drop timing](Players-and-effects.md#knuckles) with local SMPS effects. The slide uses PSG noise. The landing combines noise and the existing block-push FM patch. |
| `Knuckles_Climbing_Wall` | Keep S3&K's idle floor check. Separate the floor distance from the animation delta so waiting at a wall preserves the pose. Check headroom at the lip. |
| `SolidObject_ChkBounds`, `SolidObject_InsideBottom`, `SolidObject_Squash` | Route the four-pixel top allowance to the landing test. Preserve lateral squash escape. The existing underside correction and source pointer for a crush already cover stationary climbers. |
| `Touch_Rings`, `Check_CNZ_bumpers`, `TouchResponse` | Use the shared pose bounds for ducking. Mapping numbers differ for all three players. There is no separate CNZ bumper manager here. |
| `Touch_Monitor`, `Touch_Enemy`, `Touch_Enemy_Part2` | The solid and touch passes agree about attacking. Keep boss recoil and leave active glide. S3&K's marked projectile check shares the shield deflection code. |
| `Obj08_CheckSkid` | Object 05 recognizes the airborne slide and gives it a separate dust origin. |
| `Sonic_TurnLeft/Right`, `Tails_TurnLeft/Right`, boundary and hurt code | Preserve existing skid direction, overspeed steering and moving lower boundary handling. A wall stops forward motion even when the sprite faces away. Pushing requires the correct facing. |
| `Tails_ResetOnFloor_Part3` | Reset the score chain only for the leader, including solo Tails. |
| `Obj14_LaunchCharacter`, `Obj66_Main`, `Obj3F_Vertical`, `ObjB5_CheckPlayer` | Reset launch state for springs, see-saws and the stomper. Clear abilities when tunnels take control. The old vertical fans have no active counterpart here. |
| `Obj84_MainY`, `Obj7F_Action` | Forced rolls and hanging grips own their poses. A genuine jump from a grip may start a new glide. |
| S3&K breakable solids and CD-specific objects | The wall uses the contacting actor's side bit. The time generator, Dango shell, size lasers, revolving door and curtain paths have separate contact rules. |

The KiS2 branch changes object placements for 18 acts. Its foreground and
background layouts, 128-pixel chunks and collision files match the common
ancestor. In Emerald Hill the additions include path switches and invisible
solids. Compare locations after aligning the act's coordinate origin. Mystic
Island shares EHZ/HTZ definitions and has its own terrain numbering. The
[Act 2 wall](Levels.md) uses a local path A change at the reproduced seam.

## Remaining differences

- Super/Hyper movement, transformation timing, the Hyper wall attack and
  inverted gravity remain in the reference. The two glide cues use Mystic
  Island's own voicing.
- The original demo restriction, slot-machine art and Tornado cutscene timing
  apply to KiS2's own scenes. The S2 spindash camera patch would require its
  corresponding camera data format.
- The rotating maze has a dedicated Knuckles bank. Blue Spheres still draws
  Sonic for the leader in modes 3/4. Signpost and results art also use the
  Sonic fallback. The Master Emerald rematch is a separate encounter.
- Test additional climb routes per act, era and path. The
  [automated checks](Testing.md#knuckles-on-experimental) cover selected seams
  and object interactions.
