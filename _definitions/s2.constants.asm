; ===========================================================================
; size variables - you'll get an informational error if you need to change these...
; they are all in units of bytes
Size_of_DAC_samples		= $2F00
Size_of_SEGA_sound		= $6978
Size_of_Snd_driver_guess	= $1140 ; ROM reservation for compressed Z80 driver (not its RAM limit)
; ---------------------------------------------------------------------------
; Mode 1 independent planes. Editable files contain relative lookups, never RAM addresses.
PlaneLayout_FG = 12
PlaneLayout_Rows = 32
PlaneLayout_Columns = 256
PlaneLayout_ColumnTable = PlaneLayout_Rows*2
PlaneLayout_PlaneSize = PlaneLayout_ColumnTable+PlaneLayout_Columns*2
PlaneLayout_BG = PlaneLayout_FG+PlaneLayout_PlaneSize
PlaneLayout_Data = PlaneLayout_BG+PlaneLayout_PlaneSize
PlaneLayout_Capacity = $8000
PlaneLayout_ChunkCount = MCD_ChunkTable_Size/$80
PlaneCache_Bytes = 16*4
PlaneDraw_MaxRecordBytes = 2*16*(32*8+4*6) ; both planes, full rows and wrap headers
LevelPlane_RecordSize = 6*4
; ---------------------------------------------------------------------------
; Monitor contents: ordinary byte IDs; the selected HUD portrait stays resident.
MonitorType_Eggman:	equ 0
MonitorType_Rings:	equ 1
MonitorType_Shield:	equ 2
MonitorType_Water:	equ 3
MonitorType_Fire:		equ 4
MonitorType_Electric:	equ 5
MonitorType_Shoes:	equ 6
MonitorType_Invincibility: equ 7
MonitorType_DoubleLife:	equ 8 ; Sonic/Knuckles portrait, two lives
MonitorType_ExtraLife:	equ 9 ; Tails portrait, one life
MonitorType_Count:	equ 10
RingStatus_Attracted:	equ $8000 ; reserved in-flight ring, never serialized as collected
MonitorArt_SlotCount:	equ 4
MonitorArt_IconTiles:	equ 4
; ---------------------------------------------------------------------------
; Shared checkpoint/time-pole word subtype
; ---------------------------------------------------------------------------
PoleType_Checkpoint:	equ $000
PoleType_Past:		equ $100
PoleType_Future:	equ $200
PoleType_Mask:		equ $300
Pole_Yellow:		equ $400 ; checkpoint portal flash starts on yellow
Object_SecondaryPath:	equ $800 ; word subtype: require the secondary path
Object_FilterPath:	equ $1000 ; word subtype: filter contact by the actor's collision path
; Ring Y flags in both the source layout and active entries.
RingPath_Primary:	equ $4000
RingPath_Secondary:	equ $8000
RingPath_Mask:		equ RingPath_Primary|RingPath_Secondary
; A negative first word is a group prefix or the end marker.
RingLayout_VerticalBit:	equ 8
RingLayout_Vertical:	equ 1<<RingLayout_VerticalBit
RingLayout_CountMask:	equ 7
RingLayout_End:		equ $FFFF
; ---------------------------------------------------------------------------
; Object placement record offsets
; ---------------------------------------------------------------------------
; Mystic Island placement: X/Y words, ID/time-mask bytes, subtype word.
omX:		equ	0
omY:		equ	2
omID:		equ	4
omTimeZones:	equ	5
omSubtype:	equ	6
omSize:		equ	8
; Sonic CD time-presence bits. Both future variants share the Future bit.
ObjectTime_Past:	equ	$20
ObjectTime_Present:	equ	$40
ObjectTime_Future:	equ	$80
ObjectTime_All:		equ	ObjectTime_Past|ObjectTime_Present|ObjectTime_Future
; ---------------------------------------------------------------------------
; Masks for the level-placement Y/flags word (omY), not record fields
; Bit 12 is platform-mount bit 5; 13/14 mirror X/Y; 15 bypasses the Y band.
ObjectLayout_YCoordinateMask:	equ	$0FFF	; omY bits 0-11: Y coordinate
ObjectLayout_MountHighMask:	equ	$1000	; mount bit 5, only interpreted by Obj17/18
ObjectLayout_MountLowMask:	equ	$1F	; remaining mount bits in omTimeZones
ObjectLayout_LoadAtAnyYMask:	equ	$8000	; omY bit 15: bypass vertical load band
; ---------------------------------------------------------------------------
; Debug placement record offsets
; Debug entries carry direct routine/mapping pointers; placement files do not.
DebugEntry_code:	equ	$00
DebugEntry_mappings:	equ	$04
DebugEntry_subtype:	equ	$08
DebugEntry_frame:	equ	$0A
DebugEntry_flags:	equ	$0B	; default placement Y-flip
DebugEntry_art_tile:	equ	$0C
DebugEntry_size:	equ	$0E
; ---------------------------------------------------------------------------
; Object loading distances
Object_Load_BandSize:	equ $80
Object_Load_CoarseMask:	equ -Object_Load_BandSize
Object_Load_XBehind:	equ Object_Load_BandSize
Object_Load_XAhead:	equ $280	; screen plus two preload bands
Object_Load_YAbove:	equ Object_Load_BandSize
Object_Load_YBelow:	equ $200	; screen plus vertical preload margin
Level_YWrapMask:	equ $7FF	; the existing camera wraps at $800 pixels
; ---------------------------------------------------------------------------
; Pattern load cue codec tags (index offsets and the staging source high byte)
; Source bits 0-23 remain the ROM address. The high byte is scheduler-owned.
PLCKos_IndexFlag:	equ 1
PLCKos_SourceBit:	equ 31
PLCKos_SubmittedBit:	equ 6
PLCKos_DrainBit:	equ 5
PLCKos_FrameMask:	equ $1F
PLCKos_DrainFlags:	equ $E0
; Raw PLC format: source bits 31-24 contain $40 | ((tile count-1)>>5).
; The VRAM destination's low 5 bits contain the rest of (tile count-1).
; Source bit 0 is set while a DMA batch is pending (ROM addresses are even).
PLCRaw_Tag:		equ $40
PLCRaw_TagBit:		equ 6
PLCRaw_Final:		equ $20	; final batch queued; retire after source bit 0 clears
; ---------------------------------------------------------------------------
; Object Status Table offsets (for everything between Object_RAM and Primary_Collision)
; ---------------------------------------------------------------------------
; Shared display/dispatch header, $00-$17. All normal object fields use
; these offsets; an object may overlay a field it does not use.
code:			equ $00	; long; routine address; zero = empty slot
obID =			code	; legacy spelling; longword, not a layout ID
obRender:		equ $04	; byte; rendering flags
obRoutine:		equ $05	; byte; main routine
height_pixels:		equ $06	; byte; display half-height
obActWid:		equ $07	; byte; display half-width
obPriority:		equ $08	; word; sprite queue offset, in units of $80
obGfx:			equ $0A	; word; base tile and VDP attributes
obMap:			equ $0C	; long; mappings address
obX:			equ $10	; word, or long including fractional position
obXSub:			equ $12	; word; X fractional position
obY:			equ $14	; word, or long including fractional position
obYSub:			equ $16	; word; Y fractional position
; S3&K spellings for imported objects.
render_flags =		obRender
width_pixels =          obActWid
priority =		obPriority
art_tile =		obGfx
mappings =		obMap
x_pos =			obX
y_pos =			obY
x_sub =			obXSub
y_sub =			obYSub
; ---------------------------------------------------------------------------
; Conventions followed by most objects, $18-$2D.
obVelX:			equ $18	; word; X velocity
obVelY:			equ $1A	; word; Y velocity
obHeight:		equ $1C	; byte; collision Y radius
obWidth:		equ $1D	; byte; collision X radius
obTimeFrame:		equ $1E	; byte; animation frame timer
obAniFrame:		equ $1F	; byte; position in animation script
obAnim:			equ $20	; byte; current animation
obPrevAni:		equ $21	; byte; previous animation
respawn_addr:		equ $22	; word; placement index+1 on CD; zero for dynamic/Debug objects
obFrame:		equ $24	; word; displayed mapping frame
mapping_frame =		obFrame
obAngle:		equ $26	; byte; angle about the Z axis (some objects treat this as word for extra precision)
obColType:		equ $28	; byte; NPC collision response type
obColProp:		equ $29	; byte; NPC collision property
obStatus:		equ $2A	; byte; meaning depends on object type
shield_reaction:	equ $2B	; harmful NPC: bit3 deflect, bits4/5/6 elemental immunity
obSubtype:		equ $2C	; word; complete placement subtype
; Shared ordinary/swinging platform interaction nibble, subtype bits 8-11.
platform_top = 0
platform_full = 1
platform_hurt_bottom = 2
platform_conveyor_top = 3
platform_conveyor_full = 4
platform_conveyor_hurt_bottom = 5
platform_hang_top = 6
platform_hang_full = 7
platform_conveyor_hang_top = 8
platform_conveyor_hang_full = 9
platform_hurt = 10
platform_hurt_full = 11
platform_profile_count = 12
; Animation delay counters remain local to the objects that need them.
; ---------------------------------------------------------------------------
; Player meanings. These bytes are private scratch in other object types.
flip_angle:		equ $27     ; byte; twist/tumble angle
obInertia:		equ $28     ; word; ground speed; overlays NPC collision type/property
scroll_delay_counter:	equ $2B     ; byte; camera look delay
air_left:		equ $2C     ; byte; companion Tails' independent air supply
flip_turned:		equ $2D     ; byte; tumble orientation
player_support_x:	equ respawn_addr ; word; position at the last supported contact
obControl:		equ $2E     ; byte; control override flags
obStatusSecondary:	equ $2F     ; byte; shield, invincibility, shoes and sliding
flips_remaining:	equ $30     ; byte
flip_speed:		equ $31     ; byte
move_lock:		equ $32     ; byte; horizontal control lock timer
flashtime:		equ $33     ; byte; post-hit invulnerability/blinking timer
invtime:		equ $34     ; byte; invincibility duration in 8-frame ticks
shoetime:		equ $35     ; byte; speed shoes duration in 8-frame ticks
next_tilt:		equ $36     ; byte; forward ground sensor angle
tilt:			equ $37     ; byte; ground sensor angle
stick_to_convex:	equ $38     ; byte; 0 off, running disc slot + 1 while attached
spindash_flag:		equ $39     ; byte; charging/forced rolling state
pinball_mode:		equ spindash_flag
spindash_counter:	equ $3A     ; word; 8.8 spindash charge
death_saved_clock:	equ spindash_counter	; byte, routine 6 only, for Debug recovery
jumping:		equ $3C     ; byte
standonobject:		equ $3D     ; byte; object-slot index
obTopSolidBit:		equ $3E     ; byte; top solidity bit
obLRBSolidBit:		equ $3F     ; byte; side/bottom solidity bit
tails_hidden:		equ $40     ; byte; body's damage-blink decision
player_unfolding:	equ $41     ; byte; compact pose requested standing this update
player_dust_ptr:	equ $42     ; word; validated dust-controller pointer
default_y_radius:	equ $44     ; byte; standing collision Y radius
default_x_radius:	equ $45     ; byte; standing collision X radius
character_id:		equ $46     ; byte; Sonic = 0, Tails = 1, Knuckles = 2
double_jump_flag:	equ $47     ; character-specific aerial ability state
knuckles_glide_flag:	equ double_jump_flag
tails_flight_flag:	equ double_jump_flag
tails_flight_energy:	equ $48     ; byte; half-frame flight budget
conveyor_applied:	equ $49     ; byte; prevents stacked belt pushes in one player update
knuckles_glide_turn:	equ tails_flight_energy	; angle, climb counter or ledge step
knuckles_wall_x:	equ $4A		; word, detach if an object displaces the climber
player_air_follow:	equ $4C		; move offered to the companion, bit 7 set once followed
			; $4D is free in the player SST
AirFollow_Boost:	equ 1		; upward impulse beyond a normal jump
AirFollow_Sustained:	equ 2		; glide, flight or swimming
AirFollow_Used:		equ 7		; one takeoff per maneuver
; ---------------------------------------------------------------------------
; Player identities in the SST, independent of the menu's team selection.
CharacterID_Sonic:	equ 0
CharacterID_Tails:	equ 1
CharacterID_Knuckles:	equ 2

; Knuckles uses Sonic's standing and rolling sizes.
Knuckles_JumpSpeed:		equ $600
Knuckles_WaterJumpSpeed:	equ $300
Knuckles_GlideRadius:		equ 10
Knuckles_GlideSpeed:		equ $400
Knuckles_GlideMaxSpeed:		equ $1800
Knuckles_Gliding:		equ 1
Knuckles_Dropping:		equ 2
Knuckles_Sliding:		equ 3
Knuckles_Climbing:		equ 4
Knuckles_Mantling:		equ 5
KnucklesAni_Glide:		equ $20
KnucklesAni_Drop:		equ $21
KnucklesAni_GetUp:		equ $22
KnucklesAni_Land:		equ $23
KnucklesFrame_Glide:		equ $52
KnucklesFrame_Carried:		equ $62		; original S&K carry frame $91, remapped
KnucklesFrame_CarrySideA:	equ $DE		; original $90
KnucklesFrame_CarrySideB:	equ $DF		; original $92
KnucklesFrame_MiniCarried:	equ $E8		; miniature sheet's existing overhead grip
KnucklesFrame_Slide:		equ $81
KnucklesFrame_TumbleFirst:	equ $8A

; Tails CPU flags and movement
tails_width:		equ 9
tails_roll_height:	equ 14
tails_roll_width:	equ 7
Tails_FlightBudget:	equ (8*60)/2
Tails_FlightGravity:	equ 8
Tails_FlapAcceleration:	equ $20
Tails_FlapRiseLimit:	equ $100
Tails_FlapStateLimit:	equ $20
Tails_ExtraFirstFrame:	equ $CF
TailsFrame_RollFirst:	equ $3D
TailsFrame_RollEnd:	equ $40	; exclusive
TailsFrame_PushFirst:	equ $43
TailsFrame_PushLast:	equ $46
TailsFrame_TumbleFirst:	equ $62
TailsTailFrame_DirectionFirst:	equ $06
TailsTailFrame_DirectionEnd:	equ $16	; exclusive
Tails_CPU_ManualTime:	equ 10*60
Tails_CPU_RespawnTime:	equ 5*60
Tails_CPU_ReachHeight:	equ 24
Tails_CPU_ReachWidth:	equ $80
Tails_CPU_FollowWidth:	equ $30	; ordinary recorded-position following distance
Tails_CPU_ReachStopWidth:	equ 8	; close the horizontal gap during a ledge jump
Tails_CPU_DirectJumpHeight:	equ 104	; dry jump rise plus Sonic/Tails standing radius difference
Tails_CPU_StepProbeRise:	equ 72	; sample the middle of the reachable step band
Tails_CPU_StepApproach:	equ 2	; jump towards the intermediate terrain ledge
Tails_CPU_StepReturn:	equ 3	; jump from that ledge back to Sonic
Tails_CPU_StepArrived:	equ 4	; settle near Sonic on the reached ledge
Tails_CPU_CrumbleFlight:	equ -1	; approach state becomes the collapse marker in CPU flight state 4
Tails_CPU_FollowFlight:	equ -2	; local, collidable flight in normal CPU state 6
Tails_CPU_FlySpacing:	equ 24	; leave room beside the leader
Tails_CPU_FlyHorizontalMax:	equ 6	; local pursuit, in pixels per update
Tails_CPU_FlyRiseMax:	equ 4
Tails_CPU_CatchUpVerticalMax:	equ 6	; respawn flight must keep up with a descending camera
Tails_FlightAttackMinAngle:	equ $20	; S3&K's upward contact sector
Tails_FlightAttackArc:	equ $40
Tails_CarryingP1:	equ 1	; companion carries the leader
Tails_CarryingP2:	equ 2	; lead Tails carries the companion
Tails_CarriedYOffset:	equ 28
Sonic_CarriedFrameDelay:	equ 11
SonicFrame_CarriedBase:	equ $D5		; five existing prototype carry/sway poses
SonicFrame_CarriedFirst:	equ SonicFrame_CarriedBase+2
; Reuse the existing CPU words and unused tail-object scratch bytes. The
; controller's owner remains in obParent; no SST or global RAM expansion.
v_jpadholdlogical2:	equ word_F700
v_jpadpresslogical2:	equ v_jpadholdlogical2+1
Tails_CPU_idle_timer:	equ Tails_control_counter
Tails_CPU_flight_timer:	equ Tails_respawn_counter
Tails_CPU_interact:	equ v_player2tails+objoff_2E	; long; remembered standing-object code
Tails_CPU_reach_state:	equ v_player2tails+objoff_32	; word; 0 normal, 1 ledge approach, or a named state above
Tails_CPU_target_X:	equ v_player2tails+objoff_44
Tails_CPU_target_Y:	equ v_player2tails+objoff_46
Tails_CPU_auto_jump_flag:	equ v_player2tails+objoff_39
Tails_CarryingPlayer_flag:	equ v_player2tails+objoff_3C	; 0 or the passenger number
Flying_carrying_Sonic_flag:	equ Tails_CarryingPlayer_flag
Tails_Carry_RegrabDelay:	equ v_player2tails+objoff_3D
Tails_Carry_SavedXSpeed:	equ v_player2tails+objoff_3E
Tails_Carry_SavedYSpeed:	equ v_player2tails+objoff_40
; ---------------------------------------------------------------------------
; Raw scratch aliases name their actual offsets. Their availability depends
; on the services used by an object; they do not reserve extra RAM.
objoff_26:		equ $26
objoff_27:		equ $27
objoff_28:		equ $28
objoff_29:		equ $29
objoff_2A:		equ $2A
objoff_2B:		equ $2B
objoff_2C:		equ $2C
objoff_2D:		equ $2D
objoff_2E:		equ $2E
objoff_2F:		equ $2F
objoff_30:		equ $30
objoff_31:		equ $31
objoff_32:		equ $32
objoff_33:		equ $33
objoff_34:		equ $34
objoff_35:		equ $35
objoff_36:		equ $36
objoff_37:		equ $37
objoff_38:		equ $38
objoff_39:		equ $39
objoff_3A:		equ $3A
objoff_3B:		equ $3B
objoff_3C:		equ $3C
objoff_3D:		equ $3D
objoff_3E:		equ $3E
objoff_3F:		equ $3F
objoff_40:		equ $40
objoff_41:		equ $41
objoff_42:		equ $42
objoff_43:		equ $43
objoff_44:		equ $44
objoff_45:		equ $45
objoff_46:		equ $46
objoff_47:		equ $47
objoff_48:		equ $48
objoff_49:		equ $49
objoff_4A:		equ $4A
objoff_4B:		equ $4B
objoff_4C:		equ $4C
objoff_4D:		equ $4D
objoff_4E:		equ $4E
objoff_4F:		equ $4F
; ---------------------------------------------------------------------------
; Screen-space and parent/child overlays.
obScreenX =		obX
obScreenY =		obXSub     ; retained S2 screen Y convention
obParent =		objoff_42  ; word
obParent2 =		objoff_44  ; word
obParent3 =		objoff_46  ; word
child_dx =		objoff_46  ; byte; alternative to obParent3
child_dy =		objoff_47  ; byte
object_size_bits:	equ 6      ; allocator lookup buckets, not SST stride
object_size:		equ $50    ; 80 bytes, 20 longwords; player fields end at $49
reserved_object_slots:	equ 24
dynamic_object_slots:	equ 89
MCD_ObjectSlotCount:	equ	dynamic_object_slots
MCD_ObjectSlotBytes:	equ	(MCD_ObjectSlotCount+7)/8
object_slot_count:	equ reserved_object_slots+dynamic_object_slots
object_ram_size:	equ object_size*object_slot_count ; $2350; keep all 113 slots
next_object =		object_size
	if	(object_size<(1<<object_size_bits))||((object_size&1)<>0)
		fatal	"SSTs must be even-sized and at least as large as an allocator lookup bucket."
	endif
	if	(dynamic_object_slots<1)||(object_slot_count>$80)
		fatal	"The object pool must fit its byte references and MOVEQ counter."
	endif
	if	(dynamic_object_slots*object_size)/(1<<object_size_bits)>$FF
		fatal	"The allocator lookup index must fit its loop-counter register."
	endif
; ---------------------------------------------------------------------------
; Automatic-path rider packet offsets. The owning object chooses the packet
; base; its state/phase bytes precede these shared movement fields.
autopath_time:		equ 2	; 8.8 travel timer; actor ticks decrement its integer byte
autopath_target_x:	equ 4	; absolute integer target X
autopath_target_y:	equ 6	; absolute integer target Y
; ---------------------------------------------------------------------------
; Optional boss aliases.
boss_subtype =              obXSub
boss_invulnerable_time =    obInertia
boss_sine_count =           obFrame
boss_routine =              obAngle
boss_defeated =             objoff_30
boss_hitcount2 =            objoff_36
boss_hurt_sonic =           objoff_3C
; ---------------------------------------------------------------------------
; Composite overlay. Y's fractional byte holds the child count;
; $18-$47 holds eight six-byte records.
next_subspr =           6
mainspr_mapframe =      obRoutine	; byte at $05; sub4_x_pos occupies the normal frame word
mainspr_width =         width_pixels
mainspr_childsprites =  obYSub
mainspr_height =        height_pixels
subspr_data =           $18
; Render bits 5+6 select one independent, same-origin attachment without
; the legacy child overlay. Ordinary motion/collision fields remain intact.
attached_map =          objoff_38 ; long
attached_gfx =          objoff_3C ; word
attached_frame =        objoff_3E ; byte, zero hides attachment
; A negative attachment frame selects two world-space smoke records.
BadnikSmoke_trail =     $80
BadnikSmoke_delay =     objoff_3F ; byte; movement updates until next emission
BadnikSmoke_puff1 =     objoff_40 ; x.w, y.w, remaining lifetime.b, render flips.b
BadnikSmoke_puff2 =     objoff_46 ; second six-byte record
BadnikSmoke_age =       4
BadnikSmoke_flip =      5
BadnikSmoke_age1 =      BadnikSmoke_puff1+BadnikSmoke_age
BadnikSmoke_age2 =      BadnikSmoke_puff2+BadnikSmoke_age
BadnikSmoke_interval =  16
BadnikSmoke_lifetime =  22
sub2_x_pos =          $18
sub2_y_pos =          $1A
sub2_mapframe =       $1D
sub3_x_pos =          $1E
sub3_y_pos =          $20
sub3_mapframe =       $23
sub4_x_pos =          $24
sub4_y_pos =          $26
sub4_mapframe =       $29
sub5_x_pos =          $2A
sub5_y_pos =          $2C
sub5_mapframe =       $2F
sub6_x_pos =          $30
sub6_y_pos =          $32
sub6_mapframe =       $35
sub7_x_pos =          $36
sub7_y_pos =          $38
sub7_mapframe =       $3B
sub8_x_pos =          $3C
sub8_y_pos =          $3E
sub8_mapframe =       $41
sub9_x_pos =          $42
sub9_y_pos =          $44
sub9_mapframe =       $47
; ---------------------------------------------------------------------------
; Animation flags
afEnd:		equ $FF	; return to beginning of animation
afBack:		equ $FE	; go back (specified number) bytes
afChange:	equ $FD	; run specified animation
afRoutine:	equ $FC	; increment routine counter
; ---------------------------------------------------------------------------
; Player collision sizes
tails_height:		equ 30/2	; Tails's standing radius
sonic_width:		equ 18/2	; Sonic's width
sonic_height:		equ 38/2	; Sonic's height
sonic_roll_width:	equ 14/2	; Sonic's width (rolling)
sonic_roll_height:	equ 28/2	; Sonic's height (rolling)
Player_MiniHeight:	equ 10
Player_MiniWidth:	equ 5
Player_MiniRollHeight:	equ 8
sonic_solid_width:	equ 22/2	; Sonic's width (solid object collision)
sonic_react_width:	equ 16/2	; Sonic's width (object collision)
sonic_duck_height:	equ 20/2	; Sonic's height (object collision, ducking)
sonic_quick_size:	equ 20/2	; Sonic's size (quick terrain find)
; ---------------------------------------------------------------------------
; status_secondary bitfield variables
;
; status_secondary variable bit numbers
obStatusSecondary_hasShield:		EQU	0
obStatusSecondary_isInvincible:		EQU	1
obStatusSecondary_hasSpeedShoes:	EQU	2
obStatusSecondary_hasFireShield:	EQU	4
obStatusSecondary_hasLightningShield:	EQU	5
obStatusSecondary_hasBubbleShield:	EQU	6
obStatusSecondary_isSliding:		EQU	7
; status_secondary variable masks (1 << x == pow(2, x))
obStatusSecondary_hasShield_mask:	EQU	1<<obStatusSecondary_hasShield		; $01
obStatusSecondary_isInvincible_mask:	EQU	1<<obStatusSecondary_isInvincible	; $02
obStatusSecondary_hasSpeedShoes_mask:	EQU	1<<obStatusSecondary_hasSpeedShoes	; $04
obStatusSecondary_isSliding_mask:	EQU	1<<obStatusSecondary_isSliding		; $80
PlayerShield_ElementMask:	equ (1<<obStatusSecondary_hasFireShield)|(1<<obStatusSecondary_hasLightningShield)|(1<<obStatusSecondary_hasBubbleShield)
PlayerShield_AllMask:		equ obStatusSecondary_hasShield_mask|PlayerShield_ElementMask
PlayerPowerup_Mask:		equ PlayerShield_AllMask|obStatusSecondary_isInvincible_mask|obStatusSecondary_hasSpeedShoes_mask
; ---------------------------------------------------------------------------
; obRender bitfield
obRender.x_flip			= 0 ; Sprite mirrored horizontally.
obRender.y_flip			= 1 ; Sprite mirrored vertically.
obRender.level_fg		= 2 ; Move with level foreground.
obRender.level_bg		= 3 ; Move with level background; leftover from Sonic 1.
obRender.explicit_height	= 4 ; Clip ordinary mapping pieces too; height is always height_pixels.
obRender.static_mappings	= 5 ; Mappings pointer points directly to a lone sprite piece instead of a list of sprites.
obRender.multi_sprite		= 6 ; Object SST holds metadata for multiple sprites.
obRender.on_screen		= 7 ; Object is on-screen and was rendered on the previous frame.
; ---------------------------------------------------------------------------
; (Sonic 2 github compatibility)
render_flags.x_flip		= obRender.x_flip
render_flags.y_flip		= obRender.y_flip
render_flags.level_fg		= obRender.level_fg
render_flags.level_bg		= obRender.level_bg
render_flags.explicit_height	= obRender.explicit_height
render_flags.static_mappings	= obRender.static_mappings
render_flags.multi_sprite	= obRender.multi_sprite
render_flags.on_screen		= obRender.on_screen
; ---------------------------------------------------------------------------
; status bitfield

status.player.x_flip			= render_flags.x_flip ; Facing left.
status.player.in_air			= 1 ; Airborne.
status.player.rolling			= 2 ; Spinning, i.e. jumping or rolling.
status.player.on_object			= 3 ; Stood on an object rather than the level.
status.sidekick.on_object		= 4 ; Stood on an object rather than the level.
status.player.rolljumping		= 4 ; Legacy bit, cleared on carry/flight; air steering stays enabled.
status.player.pushing			= 5 ; Pressing against an object.
status.player.underwater		= 6 ; Submersed.
status.player.prevent_tails_respawn	= 7 ; Prevents AI Tails from respawning.

status.player.ss.x_flip		= render_flags.x_flip ; Sprite mirrored horizontally.
status.player.ss.y_flip		= render_flags.y_flip ; Sprite mirrored vertically.
status.player.ss.jumping	= 2 ; Jumping.
status.player.ss.slowing	= 6 ; Coming to a stop after moving or landing.

status.npc.x_flip		= render_flags.x_flip ; Facing right.
status.npc.y_flip		= render_flags.y_flip ; Facing up.
status.npc.misc			= 2 ; Used for various purposes by bosses.
status.npc.p1_standing		= 3 ; Stood on by player 1.
status.npc.p2_standing		= 4 ; Stood on by player 2.
status.npc.p1_pushing		= 5 ; Pushed by player 1.
status.npc.p2_pushing		= 6 ; Pushed by player 2.
status.npc.no_balancing		= 7 ; Prevents player from performing their balancing animation whilst stood upon this object. Also set when the object is destroyed by the player.

; ---------------------------------------------------------------------------
; status_secondary bitfield

status_secondary.shield		= 0
status_secondary.invincible	= 1
status_secondary.speed_shoes	= 2
status_secondary.fire_shield	= obStatusSecondary_hasFireShield
status_secondary.lightning_shield = obStatusSecondary_hasLightningShield
status_secondary.bubble_shield	= obStatusSecondary_hasBubbleShield
status_secondary.sliding	= 7

; Ugly old constants, kept for backwards-compatibility.

; status_secondary variable bit numbers
status_sec_hasShield:		EQU	status_secondary.shield
status_sec_isInvincible:	EQU	status_secondary.invincible
status_sec_hasSpeedShoes:	EQU	status_secondary.speed_shoes
status_sec_isSliding:		EQU	status_secondary.sliding
; status_secondary variable masks (1 << x == pow(2, x))
status_sec_hasShield_mask:	EQU	1<<status_sec_hasShield		; $01
status_sec_isInvincible_mask:	EQU	1<<status_sec_isInvincible	; $02
status_sec_hasSpeedShoes_mask:	EQU	1<<status_sec_hasSpeedShoes	; $04
status_sec_isSliding_mask:	EQU	1<<status_sec_isSliding		; $80

; ---------------------------------------------------------------------------
; Controller Buttons
;
; Buttons bit numbers
button_up:			EQU	0
button_down:			EQU	1
button_left:			EQU	2
button_right:			EQU	3
button_B:			EQU	4
button_C:			EQU	5
button_A:			EQU	6
button_start:			EQU	7
; Buttons masks (1 << x == pow(2, x))
button_up_mask:			EQU	1<<button_up	; $01
button_down_mask:		EQU	1<<button_down	; $02
button_left_mask:		EQU	1<<button_left	; $04
button_right_mask:		EQU	1<<button_right	; $08
button_B_mask:			EQU	1<<button_B	; $10
button_C_mask:			EQU	1<<button_C	; $20
button_A_mask:			EQU	1<<button_A	; $40
button_start_mask:		EQU	1<<button_start	; $80

; ---------------------------------------------------------------------------
; Bits 3-6 of an object's status after a SolidObject call is a
; bitfield with the following meaning:
p1_standing_bit   = status.npc.p1_standing
p2_standing_bit   = p1_standing_bit + 1

p1_standing       = 1<<p1_standing_bit
p2_standing       = 1<<p2_standing_bit

pushing_bit_delta = status.npc.p1_pushing-status.npc.p1_standing
p1_pushing_bit    = p1_standing_bit + pushing_bit_delta
p2_pushing_bit    = p1_pushing_bit + 1

p1_pushing        = 1<<p1_pushing_bit
p2_pushing        = 1<<p2_pushing_bit


standing_mask     = p1_standing|p2_standing
pushing_mask      = p1_pushing|p2_pushing

; ---------------------------------------------------------------------------
; The high word of d6 after a SolidObject call is a bitfield
; with the following meaning:
p1_touch_side_bit   = 0
p2_touch_side_bit   = p1_touch_side_bit + 1

p1_touch_side       = 1<<p1_touch_side_bit
p2_touch_side       = 1<<p2_touch_side_bit

touch_side_mask     = p1_touch_side|p2_touch_side

p1_touch_bottom_bit = p1_touch_side_bit + pushing_bit_delta
p2_touch_bottom_bit = p1_touch_bottom_bit + 1

p1_touch_bottom     = 1<<p1_touch_bottom_bit
p2_touch_bottom     = 1<<p2_touch_bottom_bit

touch_bottom_mask   = p1_touch_bottom|p2_touch_bottom

p1_touch_top_bit   = p1_touch_bottom_bit + pushing_bit_delta
p2_touch_top_bit   = p1_touch_top_bit + 1

p1_touch_top       = 1<<p1_touch_top_bit
p2_touch_top       = 1<<p2_touch_top_bit

touch_top_mask     = p1_touch_top|p2_touch_top

; ---------------------------------------------------------------------------
; Level Select character modes
PlayerMode_SonicAndTails:	equ 0
PlayerMode_Sonic:		equ 1
PlayerMode_Tails:		equ 2
PlayerMode_Knuckles:		equ 3
PlayerMode_KnucklesAndTails:	equ 4
PlayerMode_TailsAndTails:	equ 5	; hidden party
PlayerControl_SkipWallCollision:	equ 6	; bit in f_playerctrl and obControl
PlayerInputLock_Automatic:	equ 1	; logical input is supplied by the level script
PlayerInputLock_Over:		equ $81	; also prohibit Debug while the over-screen owns input
PlayerInputLock_Drowning:	equ PlayerInputLock_Over	; no Debug resurrection once drowning begins

; Shared player movement settings. Speeds use 8.8 pixels/frame;
; acceleration and deceleration use 8.8 pixels/frame squared.
Player_DefaultTopSpeed:		equ $600
Player_DefaultAcceleration:	equ $C
Player_DefaultDeceleration:	equ $80
Player_ShoesTopSpeed:		equ $C00
Player_ShoesAcceleration:	equ $18

; Normal Sonic movement from S3&K. Velocities use 8.8 pixels/frame.
Sonic_RollStartSpeed:		equ $100
Sonic_RollStopSpeed:		equ $80
Sonic_RollBraking:		equ $20
Sonic_ForcedRollSpeed:		equ $400
Player_TunnelRollFlag:		equ $80	; retain moving tunnel rolls until the body clears a mouth
Sonic_RollMaxXSpeed:		equ $1000
Sonic_JumpSpeed:			equ $680
Sonic_WaterJumpSpeed:		equ $380
Sonic_JumpReleaseSpeed:		equ $400
Sonic_WaterJumpReleaseSpeed:	equ $200
Sonic_FireDashCameraDelay:	equ 32	; position history offset at launch, in frames
Sonic_UpwardSpeedLimit:		equ $FC0
Sonic_WaterExitSpeedLimit:	equ $1000
Sonic_DeathScreenMargin:		equ $100	; pixels below the frozen camera
Player_HurtFlashTime:		equ 2*60	; frames
Player_AirGravity:		equ $38
Player_WaterGravity:		equ $10
Sonic_SlopeStandingThreshold:	equ $D
Sonic_SlopeDetachSpeed:		equ $280
Sonic_SlopeLockTime:		equ 30	; frames
Sonic_SlopeSlipStep:		equ $80
Sonic_SpindashChargeStep:		equ $200
Sonic_SpindashMaxCharge:		equ $800
Sonic_SpindashDecayShift:		equ 5	; lose 1/32 of the accumulated charge per frame
Sonic_SpindashMinSpeed:		equ $800
Sonic_SpindashSpeedStep:		equ $80
Sonic_SpindashCameraDelayMax:	equ 32	; frames; reduced as launch speed increases

; Debug mode IDs occupy the low byte of the routine/type word.
DebugType_Placement:	equ 1
DebugType_FrameCycle:	equ 2

; Look camera: delays are frames; biases and steps are pixels.
Camera_LookDelay:		equ 120
Camera_LookCenter:		equ 96	; 16 pixels above the 224-pixel screen's centre
Camera_LookUpLimit:		equ 200
Camera_LookDownLimit:		equ 8
Camera_LookPanSpeed:		equ 2
Camera_LookReturnSpeed:		equ 2

HUD_TimeLimit:		equ (9<<16)|(59<<8)|59	; final playable minute, second and frame

; Scores are stored in 10-point units; the HUD appends a fixed trailing zero.
Score_Max:		equ 999999	; displayed cap: 9,999,990

; ---------------------------------------------------------------------------
; Levels
id_GHZ:		equ 0
id_LZ:		equ 1
id_MZ:		equ 2
id_CPZ:		equ 2
id_SLZ:		equ 3
id_EHZ:		equ 3
id_SYZ:		equ 4
id_HPZ:		equ 4
id_SBZ:		equ 5
id_HTZ:		equ 5
id_EndZ:	equ 6
id_SS:		equ 7

LevelCount: equ $10	; number of zones; valid IDs are $00-$0F
ActsPerZone: equ 4
LevelActCount: equ LevelCount*ActsPerZone
id_MTZ: equ $06
id_BLZ: equ $07 ; Shocking Blizzard (SBZ is a legacy Hill Top alias)
id_SMZ: equ $08
id_MMZ: equ $0F
id_DEZ: equ $09

; Colours
cBlack:		equ $000				; colour black
cWhite:		equ $EEE				; colour white
cBlue:		equ $E00				; colour blue
cGreen:		equ $0E0				; colour green
cRed:		equ $00E				; colour red
cYellow:	equ cGreen+cRed				; colour yellow
cAqua:		equ cGreen+cBlue			; colour aqua
cMagenta:	equ cBlue+cRed				; colour magenta
cCyan:		equ $880				; colour cyan
; ---------------------------------------------------------------------------
; Controller Buttons

; Buttons bit numbers
bitUp:	EQU	0
bitDn:	EQU	1
bitL:	EQU	2
bitR:	EQU	3
bitB:	EQU	4
bitC:	EQU	5
bitA:	EQU	6
bitStart:	EQU	7
; Buttons masks (1 << x == pow(2, x))
btnUp:	EQU	1<<bitUp		; $01
btnDn:	EQU	1<<bitDn		; $02
btnL:	EQU	1<<bitL			; $04
btnR:	EQU	1<<bitR			; $08
btnB:	EQU	1<<bitB			; $10
btnC:	EQU	1<<bitC			; $20
btnA:	EQU	1<<bitA			; $40
btnABC:	EQU	btnA|btnB|btnC		; $70
btnStart:	EQU	1<<bitStart	; $80
; ---------------------------------------------------------------------------
; Casino night bumpers (Imported from Sonic 2. MIGHT get used, might not.)
bumper_id           = 0
bumper_x            = 2
bumper_y            = 4
next_bumper         = 6
prev_bumper_x       = bumper_x-next_bumper
; ---------------------------------------------------------------------------
; Art tile stuff
flip_x              =      (1<<11)
flip_y              =      (1<<12)
palette_bit_0       =      5
palette_bit_1       =      6
palette_line_0      =      (0<<13)
palette_line_1      =      (1<<13)
palette_line_2      =      (2<<13)
palette_line_3      =      (3<<13)
high_priority_bit   =      7
high_priority       =      (1<<15)
palette_mask        =      $6000
tile_mask           =      $7FF
nontile_mask        =      $F800
drawing_mask        =      $7FFF

; Animation IDs
offset :=	SonicAniData
ptrsize :=	2
idstart :=	0

AniIDSonAni_Walk		= id(SonAni_Walk_ptr)		;  0 ;   0
AniIDSonAni_Run			= id(SonAni_Run_ptr)		;  1 ;   1
AniIDSonAni_Roll		= id(SonAni_Roll_ptr)		;  2 ;   2
AniIDSonAni_Roll2		= id(SonAni_Roll2_ptr)		;  3 ;   3
AniIDSonAni_Push		= id(SonAni_Push_ptr)		;  4 ;   4
AniIDSonAni_Wait		= id(SonAni_Wait_ptr)		;  5 ;   5
AniIDSonAni_Balance		= id(SonAni_Balance_ptr)	;  6 ;   6
AniIDSonAni_LookUp		= id(SonAni_LookUp_ptr)		;  7 ;   7
AniIDSonAni_Duck		= id(SonAni_Duck_ptr)		;  8 ;   8
AniIDSonAni_Spindash		= id(SonAni_Spindash_ptr)	;  9 ;   9
AniIDSonAni_Blink		= id(SonAni_Blink_ptr)		; 10 ;  $A ; Exclusive to Sonic
AniIDSonAni_GetUp		= id(SonAni_GetUp_ptr)		; 11 ;  $B ; Exclusive to Sonic
AniIDSonAni_Balance2		= id(SonAni_Balance2_ptr)	; 12 ;  $C ; Exclusive to Sonic
AniIDSonAni_Stop		= id(SonAni_Stop_ptr)		; 13 ;  $D
AniIDSonAni_Float		= id(SonAni_Float_ptr)		; 14 ;  $E
AniIDSonAni_Float2		= id(SonAni_Float2_ptr)		; 15 ;  $F
AniIDSonAni_Spring		= id(SonAni_Spring_ptr)		; 16 ; $10
AniIDSonAni_Hang		= id(SonAni_Hang_ptr)		; 17 ; $11
AniIDSonAni_Dash2		= id(SonAni_Dash2_ptr)		; 18 ; $12 ; Unused.
AniIDSonAni_Dash3		= id(SonAni_Dash3_ptr)		; 19 ; $13 ; Unused.
AniIDSonAni_Hang2		= id(SonAni_Hang2_ptr)		; 20 ; $14
AniIDSonAni_Bubble		= id(SonAni_Bubble_ptr)		; 21 ; $15
AniIDSonAni_DeathBW		= id(SonAni_DeathBW_ptr)	; 22 ; $16
AniIDSonAni_Drown		= id(SonAni_Drown_ptr)		; 23 ; $17
AniIDSonAni_Death		= id(SonAni_Death_ptr)		; 24 ; $18
AniIDSonAni_Hurt		= id(SonAni_Hurt_ptr)		; 25 ; $19
AniIDSonAni_Hurt2		= id(SonAni_Hurt2_ptr)		; 26 ; $1A
AniIDSonAni_Slide		= id(SonAni_Slide_ptr)		; 27 ; $1B
AniIDSonAni_Blank		= id(SonAni_Blank_ptr)		; 28 ; $1C
AniIDSonAni_Balance3		= id(SonAni_Balance3_ptr)	; 29 ; $1D ; Exclusive to Sonic
AniIDSonAni_Balance4		= id(SonAni_Balance4_ptr)	; 30 ; $1E ; Exclusive to Sonic
AniIDSupSonAni_Transform	= id(SupSonAni_Transform_ptr)	; 31 ; $1F ; Exclusive to Sonic
AniIDSonAni_Lying		= id(SonAni_Lying_ptr)		; 32 ; $20 ; Exclusive to Sonic
AniIDSonAni_LieDown		= id(SonAni_LieDown_ptr)	; 33 ; $21 ; Exclusive to Sonic
AniIDSonAni_Carried		= id(SonAni_Carried_ptr)	; 35 ; $23 ; Sonic carried by Tails


	; TODO -- will get to this as soon as I'm done with Sonic.
; offset :=	TailsAniData
; ptrsize :=	2
; idstart :=	0
; 
; AniIDTailsAni_Walk		= id(TailsAni_Walk_ptr)		;  0 ;   0
; AniIDTailsAni_Run		= id(TailsAni_Run_ptr)		;  1 ;   1
; AniIDTailsAni_Roll		= id(TailsAni_Roll_ptr)		;  2 ;   2
; AniIDTailsAni_Roll2		= id(TailsAni_Roll2_ptr)	;  3 ;   3
; AniIDTailsAni_Push		= id(TailsAni_Push_ptr)		;  4 ;   4
; AniIDTailsAni_Wait		= id(TailsAni_Wait_ptr)		;  5 ;   5
; AniIDTailsAni_Balance		= id(TailsAni_Balance_ptr)	;  6 ;   6
; AniIDTailsAni_LookUp		= id(TailsAni_LookUp_ptr)	;  7 ;   7
; AniIDTailsAni_Duck		= id(TailsAni_Duck_ptr)		;  8 ;   8
; AniIDTailsAni_Spindash	= id(TailsAni_Spindash_ptr)	;  9 ;   9
; AniIDTailsAni_Dummy1		= id(TailsAni_Dummy1_ptr)	; 10 ;  $A
; AniIDTailsAni_Dummy2		= id(TailsAni_Dummy2_ptr)	; 11 ;  $B
; AniIDTailsAni_Dummy3		= id(TailsAni_Dummy3_ptr)	; 12 ;  $C
; AniIDTailsAni_Stop		= id(TailsAni_Stop_ptr)		; 13 ;  $D
; AniIDTailsAni_Float		= id(TailsAni_Float_ptr)	; 14 ;  $E
; AniIDTailsAni_Float2		= id(TailsAni_Float2_ptr)	; 15 ;  $F
; AniIDTailsAni_Spring		= id(TailsAni_Spring_ptr)	; 16 ; $10
; AniIDTailsAni_Hang		= id(TailsAni_Hang_ptr)		; 17 ; $11
; AniIDTailsAni_Blink		= id(TailsAni_Blink_ptr)	; 18 ; $12
; AniIDTailsAni_Blink2		= id(TailsAni_Blink2_ptr)	; 19 ; $13
; AniIDTailsAni_Hang2		= id(TailsAni_Hang2_ptr)	; 20 ; $14
; AniIDTailsAni_Bubble		= id(TailsAni_Bubble_ptr)	; 21 ; $15
; AniIDTailsAni_DeathBW		= id(TailsAni_DeathBW_ptr)	; 22 ; $16
; AniIDTailsAni_Drown		= id(TailsAni_Drown_ptr)	; 23 ; $17
; AniIDTailsAni_Death		= id(TailsAni_Death_ptr)	; 24 ; $18
; AniIDTailsAni_Hurt		= id(TailsAni_Hurt_ptr)		; 25 ; $19
; AniIDTailsAni_Hurt2		= id(TailsAni_Hurt2_ptr)	; 26 ; $1A
; AniIDTailsAni_Slide		= id(TailsAni_Slide_ptr)	; 27 ; $1B
; AniIDTailsAni_Blank		= id(TailsAni_Blank_ptr)	; 28 ; $1C
; AniIDTailsAni_Dummy4		= id(TailsAni_Dummy4_ptr)	; 29 ; $1D
; AniIDTailsAni_Dummy5		= id(TailsAni_Dummy5_ptr)	; 30 ; $1E
; AniIDTailsAni_HaulAss		= id(TailsAni_HaulAss_ptr)	; 31 ; $1F
; AniIDTailsAni_Fly		= id(TailsAni_Fly_ptr)		; 32 ; $20

Size_of_SegaPCM:		equ $6978
Size_of_DAC_driver_guess:	equ $1760

; Clocks
Master_Clock:    equ 53693175
M68000_Clock:    equ Master_Clock/7
Z80_Clock:       equ Master_Clock/15
FM_Sample_Rate:  equ M68000_Clock/(6*6*4)
PSG_Sample_Rate: equ Z80_Clock/16

; Z80 addresses
Z80_RAM:		equ $A00000			; start of Z80 RAM
Z80_RAM_end:		equ $A02000			; end of non-reserved Z80 RAM
Z80_version:		equ $A10001
Z80_port_1_data:	equ $A10002
Z80_port_1_control:	equ $A10008
Z80_port_2_control:	equ $A1000A
Z80_expansion_control:	equ $A1000C
Z80_Bus_Request:	equ $A11100
Z80_Reset:		equ $A11200
ym2612_a0:		equ $A04000
ym2612_d0:		equ $A04001
ym2612_a1:		equ $A04002
ym2612_d1:		equ $A04003

security_addr:		equ $A14000

; VDP addressses
vdp_data_port:		equ $C00000
vdp_control_port:	equ $C00004
VDP_control_port = vdp_control_port
vdp_counter:		equ $C00008

psg_input:		equ $C00011

; VRAM data
vram_window:		equ $A000			; window namespace
vram_fg:		equ $C000			; foreground namespace
vram_bg:		equ $E000			; background namespace
vram_sprites:		equ $F800			; sprite table
HScroll_Plane		equ 0
HScroll_Cell		equ 2
HScroll_Line		equ 3
HScroll_PlaneBytes	equ 4
HScroll_CellBytes	equ (224-8)*4+4 ; last used entry at scanline 216
HScroll_LineBytes	equ 224*4
vram_hscroll:		equ $F000			; horizontal scroll table
tile_size:		equ 8*8/2
plane_size_64x32:	equ 64*32*2


; Other sizes
palette_line_size		= $10*2	; 16 word entries
palette_size:			equ $80

PLCKosPlusM_Count:	= 32

; ===========================================================================
; The following come from Sonic 2 -- For compatibility only.
; ---------------------------------------------------------------------------
; VRAM and tile art base addresses.
; VRAM Reserved regions.
VRAM_Plane_A_Name_Table                  = $C000	; Extends until $CFFF
VRAM_Plane_B_Name_Table                  = $E000	; Extends until $EFFF
VRAM_Plane_Table_Size                    = $1000	; 64 cells x 32 cells x 2 bytes per cell
VRAM_Sprite_Attribute_Table              = $F800	; Extends until $FA7F
VRAM_Sprite_Attribute_Table_Size         = $0280	; 640 bytes
VRAM_Horiz_Scroll_Table                  = $F000	; Extends until $F37F
VRAM_Horiz_Scroll_Table_Size             = 224*2*2	; 224 lines * 2 bytes per entry * 2 PNTs
; Level-mode tile $79C ($F380), up to the $F800 sprite table, is reserved
; for shared shield/invincibility art. A second shield bank at tile $56E
; ($ADC0) permits independent shield phases and mixed shield/star states.
; The S1 stage keeps its rings/sparkles after the emerald sheet.

; VRAM Reserved regions, Sega screen.
VRAM_SegaScr_Plane_A_Name_Table          = $C000	; Extends until $DFFF
VRAM_SegaScr_Plane_B_Name_Table          = $A000	; Extends until $BFFF
VRAM_SegaScr_Plane_Table_Size            = $2000	; 128 cells x 32 cells x 2 bytes per cell


; VRAM Reserved regions, Title screen.
VRAM_TtlScr_Plane_A_Name_Table           = $C000	; Extends until $CFFF
VRAM_TtlScr_Plane_B_Name_Table           = $E000	; Extends until $EFFF
VRAM_TtlScr_Plane_Table_Size             = $1000	; 64 cells x 32 cells x 2 bytes per cell

; VRAM Reserved regions, Ending sequence and credits.
VRAM_EndSeq_Plane_A_Name_Table           = $C000	; Extends until $DFFF
VRAM_EndSeq_Plane_B_Name_Table1          = $E000	; Extends until $EFFF (plane size is 64x32)
VRAM_EndSeq_Plane_B_Name_Table2          = $4000	; Extends until $5FFF
VRAM_EndSeq_Plane_Table_Size             = $2000	; 64 cells x 64 cells x 2 bytes per cell

; VRAM Reserved regions, menu screen.
VRAM_Menu_Plane_A_Name_Table             = $C000	; Extends until $CFFF
VRAM_Menu_Plane_B_Name_Table             = $E000	; Extends until $EFFF
VRAM_Menu_Plane_Table_Size               = $1000	; 64 cells x 32 cells x 2 bytes per cell
; ===========================================================================
; Sound and Music tables
SFXCatalogBase = $80
	include "sound/musicids.gen.asm"
	include "sound/sfxids.gen.asm"

; Sound command IDs
offset :=	zCommandIndex
ptrsize :=	2
idstart :=	$17A

CmdID__First = idstart
CmdID_Distortion =	id(CmdPtr_Distortion)	; 17A (toggle)
CmdID_StopSFX =		id(CmdPtr_StopSFX)	; 17B
CmdID_FadeOut =		id(CmdPtr_FadeOut)	; 17C
CmdID_SegaSound =	id(CmdPtr_SegaSound)	; 17D
CmdID_SpeedUp =		id(CmdPtr_SpeedUp)	; 17E
CmdID_SlowDown =	id(CmdPtr_SlowDown)	; 17F
CmdID_Stop =		id(CmdPtr_Stop)		; 180
CmdID__End =		id(CmdPtr__End)		; 181 (exclusive)

; Global requests carry a 12-bit ID; the upper word nibble is reserved.
SoundID_None = 0
SoundID_Mask = $0FFF
SoundFlags_Mask = $F000
SoundTest_MaxID = $180
SoundTest_IDCount = SoundTest_MaxID+1	; inclusive $000-$180
Music_LevelIDFirst = MusID__First
Music_LevelIDCount = LevelActCount
Music_LevelIDEnd = Music_LevelIDFirst+Music_LevelIDCount
	if (MOMPASS>1)&&(MusID_Title<>Music_LevelIDEnd)
		fatal "Reserve the first 64 music IDs for stage songs."
	endif
	if MOMPASS>1
		if MusID__End>SndID__First
			fatal "Music IDs overlap the fixed SFX base."
		endif
		if (CmdID__End<>SoundTest_IDCount)||(DACSFXID__End>SoundID_Mask+1)
			fatal "Sound commands must end at the sound-test limit; IDs must fit 12 bits."
		endif
		if (MusID__First<CmdID__End)&&(MusID__End>CmdID__First)
			fatal "Music IDs overlap the sound commands."
		endif
		if (SndID__First<CmdID__End)&&(SndID__End>CmdID__First)
			fatal "SFX IDs overlap the sound commands."
		endif
		if (DACSFXID__First<CmdID__End)&&(DACSFXID__End>CmdID__First)
			fatal "DAC SFX IDs overlap the sound commands."
		endif
	endif

; ===========================================================================
; ---------------------------------------------------------------------------
; Main RAM
; ---------------------------------------------------------------------------
		include "_definitions/Mega CD RAM.asm"
	phase	ramaddr($FFFE0000)
RAM_debug_start:		ds.b	$10000
RAM_debug_end:

v_start:
RAM_Start:
	dephase

; Keep the engine and short-addressed object globals packed against the
; upper end of MD RAM. The CD mailbox and decoded art live with the other
; lower-RAM allocations, immediately before the free region.
	phase	-(Main_RAM_End-Main_RAM_Start)
Main_RAM_Start:
v_128x128:=	Chunk_Table
v_128x128_end:=	Chunk_Table_End
; Level-load staging only. Live terrain layout and blocks are CD-owned.
Level_Layout:			equ	MCD_TerrainLayoutStage
Level_Layout_End:		equ	MCD_TerrainLayoutStage+$1000

v_lvllayout:=			Level_Layout
v_lvllayout_end:=		Level_Layout_End
v_lvllayoutbg:=			Level_Layout+$80
Kos_decomp_buffer:		equ	MCD_DecompOutput
Kos_decomp_buffer_End:		equ	MCD_DecompOutput+$1000
; ---------------------------------------------------------------------------
	if	object_size*object_slot_count > object_ram_size
	fatal "Object slots exceed the reserved object RAM growth area."
	endif
v_objspace:			ds.b	object_size*object_slot_count
v_objspace_end:
; ---------------------------------------------------------------------------
; Title screen objects
v_sonicteam	= v_objspace+object_size*1		; object variable space for the "SONIC TEAM PRESENTS" text (1 SST)
v_titlesonic	= v_objspace+object_size*2		; object variable space for Sonic in the title screen (1 SST)
v_titletails	= v_objspace+object_size*3		; object variable space for Tails in the title screen (1 SST)
v_titleemblem	= v_objspace+object_size*4		; Final title emblem upper rim (1 SST)
v_ttlsonichide	= v_titleemblem			; legacy alias
v_titleflashstar	= v_objspace+object_size*9
v_titlesonichand	= v_objspace+object_size*10
v_titletailshand	= v_objspace+object_size*11
v_titlemask	= v_objspace+object_size*12
v_titlefallstar	= v_objspace+object_size*13
v_titlepalette	= v_objspace+object_size*6		; title-only palette controller
v_pressstart	= v_objspace+object_size*5		; object variable space for the "PRESS START BUTTON" text (1 SST)
; ---------------------------------------------------------------------------
; Reserved object slots
v_player	= v_objspace+object_size*0		; object variable space for Sonic (1 SST)
v_player2	= v_objspace+object_size*1		; object variable space for Tails (1 SST)
	if (v_player<>v_objspace)||(v_player2<>v_player+object_size)
		fatal "Renderer slide dispatch requires the first two reserved object RAM slots to be the player slots."
	endif
v_player2tails	= v_objspace+object_size*6		; object variable space for Tails' Tails (1 SST)
v_shieldobj	= v_objspace+object_size*7		; object variable space for Sonic's shield (1 SST)
v_shieldobj2	= v_objspace+object_size*8		; object variable space for Tails's shield (1 SST)
v_starsobj	= v_objspace+object_size*9		; primary eight-star effect; partner uses one dynamic SST

v_splash	= v_objspace+object_size*10		; object variable space for Sonic's water splash (1 SST)
v_tsplash	= v_objspace+object_size*11		; object variable space for Tails's water splash (1 SST)
v_sonicbubbles	= v_objspace+object_size*12		; object variable space for the bubbles that come out of Sonic's mouth/drown countdown (1 SST)
v_tailsbubbles	= v_objspace+object_size*13		; object variable space for the bubbles that come out of Tails's mouth/drown countdown (1 SST)
v_watersurface1	= v_objspace+object_size*14		; object variable space for the water surface #1 (1 SST)
v_watersurface2	= v_objspace+object_size*15		; object variable space for the water surface #2 (1 SST)

v_gameovertext1	= v_objspace+object_size*2		; object variable space for the "GAME"/"TIME" in "GAME OVER"/"TIME OVER" text (1 SST)
v_restarttimer	= v_gameovertext1			; ordinary death uses the first card slot instead
v_gameovertext2	= v_objspace+object_size*3		; object variable space for the "OVER" in "GAME OVER"/"TIME OVER" text (1 SST)
; ---------------------------------------------------------------------------
; Start/End of level objects (Part of the above; used exclusively at the beginning/end of a level)
v_titlecard	= v_objspace+object_size*2		; object variable space for the title card (4 SSTs)
v_ttlcardname	= v_titlecard+object_size*0		; object variable space for the title card zone name text (1 SST)
v_ttlcardzone	= v_titlecard+object_size*1		; object variable space for the title card "ZONE" text (1 SST)
v_ttlcardact	= v_titlecard+object_size*2		; object variable space for the title card act text (1 SST)
v_ttlcardoval	= v_titlecard+object_size*3		; object variable space for the title card oval (1 SST)

v_endcard	= v_objspace+object_size*16		; object variable space for the level results card (7 SSTs)
v_endcardsonic	= v_endcard+object_size*0		; object variable space for the level results card "SONIC HAS" text (1 SST)
v_endcardpassed	= v_endcard+object_size*1		; object variable space for the level results card "PASSED" text (1 SST)
v_endcardact	= v_endcard+object_size*2		; object variable space for the level results card act text (1 SST)
v_endcardscore	= v_endcard+object_size*3		; object variable space for the level results card score tally (1 SST)
v_endcardtime	= v_endcard+object_size*4		; object variable space for the level results card time bonus tally (1 SST)
v_endcardring	= v_endcard+object_size*5		; object variable space for the level results card ring bonus tally (1 SST)
v_endcardoval	= v_endcard+object_size*6		; object variable space for the level results card oval (1 SST)
	if v_endcardoval+object_size>v_objspace+reserved_object_slots*object_size
		fatal "The level results card overlaps the dynamic object pool."
	endif
; ---------------------------------------------------------------------------
; Last reserved slot: primary Tails's tail in the dual-fox party.
; Leave the original tail at slot 6 (companion AI state lives in that SST).
v_player1tails	= v_objspace+object_size*23
	if v_player1tails+object_size<>v_objspace+object_size*reserved_object_slots
		fatal "The second tail must be the last reserved SST."
	endif
; Dynamic slots -- for all other objects
v_lvlobjspace	= v_objspace+object_size*reserved_object_slots	; 89 dynamic slots
v_lvlobjend	= v_objspace_end
v_objend	= v_lvlobjend

; Bonus Stage objects
v_bsrescard	= v_objspace+object_size*16		; object variable space for the Bonus Stage results card (6 SSTs)
v_bsrestext	= v_bsrescard+object_size*0		; object variable space for the Bonus Stage results card text (1 SST)
v_bsresscore	= v_bsrescard+object_size*1		; object variable space for the Bonus Stage results card score tally (1 SST)
v_bsresring	= v_bsrescard+object_size*2		; object variable space for the Bonus Stage results card ring bonus tally (1 SST)
v_bsresoval	= v_bsrescard+object_size*3		; object variable space for the Bonus Stage results card oval (1 SST)
v_ssrescontinue	= v_bsrescard+object_size*4		; object variable space for the Bonus Stage results card continue icon (1 SST)
v_bsresright	= v_bsrescard+object_size*5		; right half of the all-seven heading (1 SST)
	if v_bsresright+object_size>v_lvlobjspace
		fatal "The bonus results card overlaps the dynamic object pool."
	endif
v_ssresemeralds	= v_objspace+object_size*32		; object variable space for the emeralds in the Bonus Stage results (7 SSTs)

; Continue screen objects
v_continuetext	= v_objspace+object_size*1		; object variable space for the continue screen text (1 SST)
v_continuelight	= v_objspace+object_size*2		; object variable space for the continue screen light spot (1 SST)
v_continueicon	= v_objspace+object_size*3		; object variable space for the continue screen icon (1 SST)

; Ending objects
v_endemeralds	= v_objspace+object_size*16		; object variable space for the emeralds in the ending (6 SSTs)
v_endemeralds_end	= v_objspace+object_size*32
v_endlogo	= v_objspace+object_size*16		; object variable space for the logo in the ending (1 SST)

; Credits objects
v_credits	= v_objspace+object_size*2		; object variable space for the credits text (1 SST)
v_endeggman	= v_objspace+object_size*2		; object variable space for Eggman after the credits (1 SST)
v_tryagain	= v_objspace+object_size*3		; object variable space for the "TRY AGAIN" text (1 SST)
v_eggmanchaos	= v_objspace+object_size*32		; object variable space for the emeralds juggled by Eggman (6 SSTs)
; ---------------------------------------------------------------------------
v_16x16:			equ	MCD_TerrainBlockStage
v_16x16_End:			equ	MCD_TerrainBlockStage+$1800

TempArray_LayerDef:		ds.b	$200		; background scroll buffer
v_bgscroll_buffer:=		TempArray_LayerDef
v_hscrolltablebuffer:		ds.b	$380		; scrolling table data
v_hscrolltablebuffer_end:
				ds.b	$80		; would be unused, but data from v_hscrolltablebuffer can spill into here
v_hscrolltablebuffer_end_padded:
Sprite_Table_Max:		equ 80
Sprite_Table:			ds.b	Sprite_Table_Max*8		; Sprite attribute table buffer
Sprite_Table_end:
System_Stack_Start:		ds.b	$200		; stack grows down from v_systemstack
v_systemstack:
f_switch_count	=		v_ssbg_sines		; unused outside of special stages
v_ssbg_sines:			ds.l	10		; S1 stage background: sine offset/phase word pairs
v_ssbg_sines_end:

Error_Handler_Buffer:		ds.b	$45		; register/SP/error-type overlay below
				ds.b	1		; align the Debug snapshot after the error buffer
Debug_saved_mappings:		ds.l	1
Debug_saved_art_tile:		ds.w	1
Debug_saved_width:		ds.b	1
Debug_saved_height:		ds.b	1
Object_Display_Lists:		ds.b	$400		; sprite display queue, in order of priority
Object_Display_Lists_End:
v_spritequeue:=		Object_Display_Lists
v_spritequeue_end:=	Object_Display_Lists_End

Sonic_Stat_Record_Buf:		ds.b	$100
Sonic_Stat_Record_Buf_End:
Sonic_Pos_Record_Buf:		ds.b	$100
Sonic_Pos_Record_Buf_End:
Tails_Pos_Record_Buf:		ds.b	$100
Tails_Pos_Record_Buf_End:
Ring_Positions:			ds.b	(RingLayout_Capacity+2)*6	; includes both sentinels
Ring_Positions_End:
Ring_Positions_Active_End:	equ Ring_Positions_End-6	; final six-byte record is the sentinel

VDP_Command_Buffer:		ds.w	7*$12		; stores 18 ($12) VDP commands to issue the next time ProcessDMAQueue is called
VDP_Command_Buffer_Slot:	ds.w	1		; stores the address of the next open slot for a queued VDP command

Camera_RAM:
Camera_Positions:
Camera_X_pos:			ds.l	1
Camera_Y_pos:			ds.l	1
Camera_BG_X_pos:		ds.l	1	; only used sometimes as the layer deformation makes it sort of redundant
Camera_BG_Y_pos:		ds.l	1
Camera_BG2_X_pos:		ds.l	1	; secondary parallax camera
Camera_BG2_Y_pos:		ds.l	1
Camera_BG3_X_pos:		ds.l	1	; third parallax camera
Camera_BG3_Y_pos:		ds.l	1
Camera_Positions_End:

Block_Crossed_Flags:
Horiz_block_crossed_flag:	ds.b	1	; toggles between 0 and $10 when you cross a block boundary horizontally
Verti_block_crossed_flag:	ds.b	1	; toggles between 0 and $10 when you cross a block boundary vertically
Horiz_block_crossed_flag_BG:	ds.b	1	; toggles between 0 and $10 when background camera crosses a block boundary horizontally
Verti_block_crossed_flag_BG:	ds.b	1	; toggles between 0 and $10 when background camera crosses a block boundary vertically
Horiz_block_crossed_flag_BG2:	ds.b	1	; used in CPZ
Horiz_block_crossed_flag_BG3:	ds.b	1
Block_Crossed_Flags_End:

Scroll_Flags_All:
Scroll_flags:			ds.w	1	; bitfield ; bit 0 = redraw top row, bit 1 = redraw bottom row, bit 2 = redraw left-most column, bit 3 = redraw right-most column
Scroll_flags_BG:		ds.w	1	; bitfield ; bits 0-3 as above, bit 4 = redraw top row (except leftmost block), bit 5 = redraw bottom row (except leftmost block), bits 6-7 = as bits 0-1
Scroll_flags_BG2:		ds.w	1	; SMZ row-selected layers: bits 0/1 = Y; 2/3, 4/5, 6/7 = each layer's left/right
Scroll_flags_BG3:		ds.w	1	; bitfield ; for CPZ; bits 0-3 as Scroll_flags_BG but using Y-dependent BG camera; bits 4-5 = bits 2-3; bits 6-7 = bits 2-3
Scroll_Flags_All_End:

Camera_Difference:
Camera_X_pos_diff:		ds.w	1	; (new X pos - old X pos) * 256
Camera_Y_pos_diff:		ds.w	1	; (new Y pos - old Y pos) * 256
Camera_Difference_End:

Camera_BG_X_pos_diff:		ds.w	1	; Effective camera change used in WFZ ending and HTZ screen shake
Camera_BG_Y_pos_diff:		ds.w	1	; Effective camera change used in WFZ ending and HTZ screen shake

Camera_Difference_P2:		; These WILL be used for Tails respawning.
Camera_X_pos_diff_P2:		ds.w	1	; (new X pos - old X pos) * 256
Camera_Y_pos_diff_P2:		ds.w	1	; (new Y pos - old Y pos) * 256
Camera_Difference_P2_End:

Screen_Shaking_Flag_HTZ:	ds.b	1	; activates screen shaking code in HTZ's layer deformation routine
Screen_Shaking_Flag:		ds.b	1	; activates screen shaking code (if existent) in layer deformation routine
Scroll_lock:			ds.b	1	; set to 1 to stop all scrolling for P1 -- for now, unused
				even
Camera_Min_X_pos_target:	ds.w	1	; unused, except on write in LevelSizeLoad...
Camera_Max_X_pos_target:	ds.w	1	; unused
Camera_Min_Y_pos_target:	ds.w	1	; same as above. The write being a long also overwrites the address below
Camera_Max_Y_pos_target:	ds.w	1

Camera_Boundaries:
Camera_Min_X_pos:		ds.w	1
Camera_Max_X_pos:		ds.w	1
Camera_Min_Y_pos:		ds.w	1
Camera_Max_Y_pos:		ds.w	1
Camera_Boundaries_End:

Camera_Delay:
Horiz_scroll_delay_val:		ds.w	1	; if its value is a, where a != 0, X scrolling will be based on the player's X position a-1 frames ago
Sonic_Pos_Record_Index:		ds.w	1	; into Sonic_Pos_Record_Buf and Sonic_Stat_Record_Buf
Camera_Delay_End:
Tails_Pos_Record_Index:		ds.w	1	; into Tails_Pos_Record_Buf

Camera_Y_pos_bias:		ds.w	1	; look-up/down bias; Camera_LookCenter is the default
Camera_Y_pos_bias_End:

Deform_lock:			ds.b	1	; set to 1 to stop all deformation
HTZ_Terrain_Direction:		ds.b	1	; During HTZ screen shake, 0 if terrain/lava is rising, 1 if lowering
Camera_Max_Y_Pos_Changing:	ds.b	1
Dynamic_Resize_Routine:		ds.b	1
Camera_BG_X_offset:		ds.w	1	; Used to control background scrolling in X in WFZ ending and HTZ screen shake
Camera_BG_Y_offset:		ds.w	1	; Used to control background scrolling in Y in WFZ ending and HTZ screen shake
HTZ_Terrain_Delay:		ds.w	1	; During HTZ screen shake, this is a delay between rising and sinking terrain during which there is no shaking
Camera_X_pos_copy:		ds.l	1
Camera_Y_pos_copy:		ds.l	1

Camera_Boundaries_P2:
Tails_Min_X_pos:		ds.w	1
Tails_Max_X_pos:		ds.w	1
Tails_Min_Y_pos:		ds.w	1	; seems not actually implemented (only written to)
Tails_Max_Y_pos:		ds.w	1
Camera_Boundaries_P2_End:
Camera_RAM_End:
; ---------------------------------------------------------------------------


v_gamemode:		ds.w	1			; game mode - Pointer to the current Gamemode IN-ROM
Ctrl_1_Logical:
v_jpadholdlogical:	ds.b	1			; joypad input - held, duplicate
v_jpadpresslogical:	ds.b	1			; joypad input - pressed, duplicate
Ctrl_1:
v_jpadhold1:		ds.b	1			; joypad input - held
v_jpadpress1:		ds.b	1			; joypad input - pressed
Ctrl_2:
v_jpadhold2:		ds.b	1			; joypad input - held
v_jpadpress2:		ds.b	1			; joypad input - pressed

v_vdp_buffer1:		ds.w	1			; VDP instruction buffer
v_generictimer:		ds.w	1			; the length of a demo in frames
Vscroll_Factor:
v_scrposy_vdp:		ds.w	1			; screen position y (VDP)
v_bgscrposy_vdp:	ds.w	1			; background screen position y (VDP)
v_scrposx_vdp:		ds.w	1			; screen position x (VDP)
v_bgscrposx_vdp:	ds.w	1			; background screen position x (VDP)
v_bg3scrposy_vdp:	ds.w	1
v_bg3scrposx_vdp:	ds.w	1
v_hbla_hreg:		ds.w	1			; VDP H.interrupt register buffer (8Axx)
v_hbla_line 		= v_hbla_hreg+1			; screen line where water starts and palette is changed by HBlank
v_pfade_start:		ds.b	1			; palette fading - start position in bytes
v_pfade_size:		ds.b	1			; palette fading - number of colours

v_misc_variables:
Lag_frame_count:	ds.w	1			; more specifically, the number of times V-int routine 0 has run. Reset at the end of a normal frame
v_vbla_counter:		ds.b	1			; 0 = foreground, 1 = waiting, $FF = VBlank admitted
v_spritecount:		ds.b	1			; number of sprites on-screen
v_vbla_routine:		ds.w	1
f_doupdatesinhblank:	ds.b	1			; defers performing various tasks to the Horizontal Interrupt (H-Blank)
v_hbla_pal_line:	ds.b	1			; current frame water split, 223 = no split
v_dma_thunk:		ds.w	1			; Used as a RAM holder for the final DMA command word. Data will NOT be preserved across V-INTs, so consider this space reserved.
v_pcyc_num:		ds.w	1			; palette cycling - current reference number
v_pcyc_num2:		ds.w	1			; palette cycling - current reference number
v_pcyc_num3:		ds.w	1			; palette cycling - current reference number
v_pcyc_time:		ds.w	1			; palette cycling - time until the next change
v_pcyc_time2:		ds.w	1			; palette cycling - time until the next change
v_pcyc_time3:		ds.w	1			; palette cycling - time until the next change
v_pal_buffer:		ds.b	$30			; palette data buffer (used for palette cycling)
v_random:		ds.l	1			; pseudo random number buffer
f_pause:		ds.w	1			; flag set to pause the game
v_waterpos1:		ds.w	1			; water height, actual
v_waterpos2:		ds.w	1			; water height, ignoring sway
v_waterpos3:		ds.w	1			; water height, next target
v_wtr_routine:		ds.b	1			; water event - routine counter
f_wtr_state:		ds.b	1			; water palette state when water is above/below the screen (00 = partly/all dry; nonzero = all underwater)
v_misc_variables_end:

v_plc_buffer:			ds.b	6*16		; pattern load cues buffer (maximum $10 PLCs)
v_plc_buffer_only_end:
v_plc_patternsleft:		ds.w	1
v_plc_framepatternsleft:	ds.w	1
v_plc_buffer_end:

Kos_decomp_queue_count:		ds.w	1		; number of pending CD decompression requests
Kos_decomp_queue:		ds.l	2*4		; 2 longwords per entry, first is source location and second is decompression location
Kos_decomp_source =		Kos_decomp_queue	; long ; the compressed data location for the first entry in the queue
Kos_decomp_destination =	Kos_decomp_queue+4	; long ; the decompression location for the first entry in the queue
Kos_decomp_queue_End:
Kos_modules_left		ds.w	1		; the number of modules left to decompresses. Sign bit set indicates a module is being decompressed/has been decompressed
Kos_last_module_size		ds.w	1		; the uncompressed size of the last module in words. All other modules are $800 words
Kos_module_queue:		ds.w	3*16		; 16 entries, 6 bytes per entry, first longword is source location and next word is VRAM destination
Kos_module_source =		Kos_module_queue	; long ; the compressed data location for the first module in the queue
Kos_module_destination =	Kos_module_queue+4	; word ; the VRAM destination for the first module in the queue
Kos_module_queue_End:

v_levelvariables:					; variables that are reset between levels
word_F700:		ds.w	1			; Tails' logical controller (held/pressed)
Tails_control_counter:	ds.w	1
Tails_respawn_counter:	ds.w	1
Tails_CPU_routine:	ds.w	1

Rings_manager_routine:	ds.b	1
Level_started_flag:	ds.b	1
Ring_start_addr:	ds.w	1
Ring_end_addr:		ds.w	1
Ring_start_addr_P2:	ds.w	1
Ring_end_addr_P2:	ds.w	1

Screen_redraw_flag:	ds.b	1			; if whole screen needs to redraw, such as when you destroy the hatch before the boss in WFZ
Boss_defeated_flag:	ds.b	1			;

Sonic_top_speed:	ds.w	1
Sonic_acceleration:	ds.w	1
Sonic_deceleration:	ds.w	1
Tails_top_speed:	ds.w	1
Tails_acceleration:	ds.w	1
Tails_deceleration:	ds.w	1
; Both speed banks have the same three-word layout, based at top_speed.
PlayerSpeed_AccelerationOffset:	equ Sonic_acceleration-Sonic_top_speed
PlayerSpeed_DecelerationOffset:	equ Sonic_deceleration-Sonic_top_speed
Sonic_LastLoadedDPLC:	ds.b	1
Tails_LastLoadedDPLC:		ds.b	1
TailsTails_LastLoadedDPLC:	ds.b	1
Primary_Angle:		ds.b	1
Secondary_Angle:	ds.b	1
Obj_placement_routine:	ds.b	1

Camera_X_pos_coarse:	ds.w	1			; last processed camera X, rounded down to $80
Camera_X_pos_coarse_End:
Camera_X_pos_last_P2:	ds.w	1
Camera_X_pos_last_P2_End:
Camera_X_pos_coarse_back:	ds.w	1			; (Camera_X_pos - $80) & $FF80, for object deletion
Camera_X_pos_coarse_back_End:
Camera_X_pos_coarse_P2:	ds.w	1
Camera_X_pos_coarse_P2_End:

Object_Manager_Addresses_P2:
Obj_load_addr_right_P2:	ds.l	1
Obj_load_addr_left_P2:	ds.l	1
Object_Manager_Addresses_P2_End:

Demo_button_index:	ds.w	1			; index into button press demo data, for player 1
Demo_press_counter:	ds.b	1			; frames remaining until next button press, for player 1
Current_Timezone:	ds.b	1			; byte; Present (0), Past (1), Good Future (2), Bad Future (3); SCD swaps Past/Present
v_palchgspeed:
PalChangeSpeed:		ds.w	1
Collision_addr:		ds.l	1
v_colladdr1:		ds.l	1
v_colladdr2:		ds.l	1
v_palbs_num:		ds.w	1			; palette cycling in Bonus Stage - reference number
v_palbs_time:		ds.w	1			; palette cycling in Bonus Stage - time until next change
v_bsbganim:		ds.w	1			; bonus Stage background animation

v_gfxbigring:		ds.b	1			; settings for giant ring graphics loading
v_ssangleprev:		ds.b	1
f_lockscreen:		ds.b	1
f_wtunnelmode:		ds.b	1			; active current flags: bit 0 primary, bit 1 companion

f_playerctrl:		ds.b	1			; Player control override flags (object ineraction, control enable)
f_wtunnelallow:		ds.b	1			; shared current inhibit (00 = enabled, nonzero = disabled)
f_wtunnelallow_p2:	ds.b	1			; additional companion-only inhibit
f_slidemode:		ds.b	1			; LZ water slide mode

v_lz_deform:		ds.w	1			; LZ deformation offset, in units of $80
f_lockctrl:		ds.b	1
f_bigring:		ds.b	1			; flag set when Sonic collects the giant ring

v_itembonus:		ds.w	1			; item bonus from broken enemies, blocks etc.
v_timebonus:		ds.w	1			; time bonus at the end of an act
v_ringbonus:		ds.w	1			; ring bonus at the end of an act
f_endactbonus:		ds.b	1			; time/ring bonus update flag at the end of an act
Water_flag:		ds.b	1			; flag set for water

Switch_active_bit = 0			; effective channel: momentary hold or toggle latch
Switch_latched_bit = 5			; CD-style persistent toggle state
f_switch:		ds.b	$10			; shared switch channel flags
Anim_Counters:		ds.b	$10

v_levelvariables_end:

v_palette_water_fading: ds.b	palette_size		; duplicate underwater palette, used for transitions ($80 bytes)
v_palette_water_fading_line_2 =	v_palette_water_fading+$20
v_palette_water_fading_line_3 =	v_palette_water_fading+$40
v_palette_water_fading_line_4 =	v_palette_water_fading+$60
v_palette_water_fading_end:

v_palette_water:	ds.b	palette_size		; main underwater palette
v_palette_water_line_2 =	v_palette_water+$20
v_palette_water_line_3 =	v_palette_water+$40
v_palette_water_line_4 =	v_palette_water+$60
v_palette_water_end:

v_palette:		ds.b	palette_size		; main palette
v_palette_line_2 =	v_palette+$20
v_palette_line_3 =	v_palette+$40
v_palette_line_4 =	v_palette+$60
v_palette_end:

v_palette_fading:	ds.b	palette_size		; duplicate palette, used for transitions
v_palette_fading_line_2 =	v_palette_fading+$20
v_palette_fading_line_3 =	v_palette_fading+$40
v_palette_fading_line_4 =	v_palette_fading+$60
v_palette_fading_end:

v_crossresetram:					; RAM beyond this point is only cleared on a cold-boot
Level_Inactive_flag:	ds.w	1			; (2 bytes)
Level_frame_counter:	; For compatibility
v_framecount:		; For compatibility
Timer_frames:		ds.w	1			; the number of frames which have elapsed since the level started
Debug_object:		ds.b	1			; the current position in the debug mode object list
f_conveyrev:		ds.b	1			; reverse conveyor direction
Debug_placement_mode =	*			; routine/type word; nonzero while either mode is active
Debug_placement_routine:	ds.b	1			; placement init/main (0/2)
Debug_placement_type:	ds.b	1			; DebugType_*
Debug_Accel_Timer:	ds.b	1			; (1 byte)
Debug_Speed:		ds.b	1			; (1 byte)
v_vbla_byte =		*				; see next line
Vint_runcount:		ds.l	1			; v_vbla_byte in Sonic 1; the number of times V-int has run

Player_mode		ds.w	1			; PlayerMode_*
Player_option		ds.w	1			; title selection (-1 prompt), Options or code menu cursor
Current_ZoneAndAct =	*
v_zone:			; For compatibility
Current_Zone:		ds.b	1			; (1 byte)
Current_Act =		*
v_act:			ds.b	1			; (1 byte)
v_lives:		ds.b	1			; (1 byte)
HUD_LifeType:		ds.b	1			; resident monitor reward type selected by Load_LifeArtPLC; former padding
v_air:			ds.w	1			; air remaining while underwater
v_airbyte =		v_air+1				; low byte for air
v_lastbonus:		ds.b	1			; last bonus stage number
v_continues:		ds.b	1			; number of continues
f_timeover:		ds.b	1			; time over flag
v_lifecount:		ds.b	1			; lives counter value (for actual number, see "v_lives")
f_lifecount:		ds.b	1			; lives counter update flag
f_ringcount:		ds.b	1			; ring counter update flag
f_timecount:		ds.b	1			; time counter update flag
f_scorecount:		ds.b	1			; score counter update flag
v_rings:		ds.w	1			; rings
v_ringbyte		= v_rings+1			; low byte for rings
v_time:			ds.l	1			; time
v_timemin		= v_time+1			; time - minutes
v_timesec		= v_time+2			; time - seconds
v_timecent		= v_time+3			; time - frame within the second (0-59)
v_score:		ds.l	1			; score
MCD_status:		ds.b	1			; 0 absent, 1 ready, $FF failed
MCD_dma_pending:	ds.b	1			; queued Word-RAM transfer
Pit_death_disabled:	ds.b	1			; level event policy; zero enables bottomless-pit checks
Super_Sonic_flag:	ds.b	1

v_lastlamp:		ds.b	2			; number of the last lamppost you hit
v_lamp_xpos:		ds.w	1			; x-axis for Sonic to respawn at lamppost
v_lamp_ypos:		ds.w	1			; y-axis for Sonic to respawn at lamppost
v_lamp_rings:		ds.w	1			; rings stored at lamppost
v_lamp_time:		ds.l	1			; time stored at lamppost
v_lamp_mainchar:	ds.w	1
v_lamp_size_flags:	ds.b	1	; primary/companion miniature flags
			ds.b	1
v_lamp_solid:		ds.w	1
v_lamp_solid_sidekick:	ds.w	1
v_lamp_limitbtm:	ds.w	1			; level bottom boundary at lamppost
v_lamp_scrx:		ds.w	1			; x-axis screen at lamppost
v_lamp_scry:		ds.w	1			; y-axis screen at lamppost
v_lamp_bgscrx:		ds.w	1			; x-axis BG screen at lamppost
v_lamp_bgscry:		ds.w	1			; y-axis BG screen at lamppost
v_lamp_bg2scrx:		ds.w	1			; x-axis BG2 screen at lamppost
v_lamp_bg2scry:		ds.w	1			; y-axis BG2 screen at lamppost
v_lamp_bg3scrx:		ds.w	1			; x-axis BG3 screen at lamppost
v_lamp_bg3scry:		ds.w	1			; y-axis BG3 screen at lamppost
v_lamp_wtrpos:		ds.w	1			; water position at lamppost
v_lamp_wtrrout:		ds.b	1			; water routine at lamppost
v_lamp_wtrstat:		ds.b	1			; water state at lamppost
v_lamp_lives:		ds.b	1			; lives counter at lamppost
ChaosEmerald_Count	equ 7
v_emeralds:		ds.b	1			; number of collected chaos emeralds
v_emldlist:		ds.b	ChaosEmerald_Count	; collected emerald IDs, in pickup order
v_ss_emerald_collected:	ds.b	1		; this attempt awarded a new emerald
			even				; keep the following words aligned
v_bsph_select:		ds.b	1		; level select: Chaos 0-6, Super 7-13, procedural 14
v_bsph_entry:		ds.b	1		; 0 campaign, 1 standalone, 2 Level Select opening board
v_bsph_super_mask:	ds.b	1		; one bit per collected Super Emerald (reserved until Hidden Palace)
v_bsph_campaign_policy:	ds.b	1		; 0 procedural, 1 official; set by difficulty
v_oscillate:		ds.w	1			; oscillation bitfield


v_timingandscreenvariables:
v_timingvariables:
			ds.b	$40			; values which oscillate - for swinging platforms, et al
v_ani0_time:		ds.b	1			; synchronised sprite animation 0 - time until next frame (used for synchronised animations)
v_ani0_frame:		ds.b	1			; synchronised sprite animation 0 - current frame
v_ani1_time:		ds.b	1			; synchronised sprite animation 1 - time until next frame
v_ani1_frame:		ds.b	1			; synchronised sprite animation 1 - current frame
v_ani2_time:		ds.b	1			; synchronised sprite animation 2 - time until next frame
v_ani2_frame:		ds.b	1			; synchronised sprite animation 2 - current frame
v_ani3_time:		ds.b	1			; synchronised sprite animation 3 - time until next frame
v_ani3_frame:		ds.b	1			; synchronised sprite animation 3 - current frame
v_ani3_buf:		ds.w	1			; synchronised sprite animation 3 - info buffer
v_limittopdb:		ds.w	1			; level upper boundary, buffered for debug mode
v_limitbtmdb:		ds.w	1			; level bottom boundary, buffered for debug mode
v_timingvariables_end:

v_levseldelay:		ds.w	1			; level select - time until change when up/down is held
v_levselitem:		ds.w	1			; level select - remembered page (high byte) and item (low byte)
v_levselsound:		ds.w	1			; level select - sound selected
v_scorelife:		ds.l	1			; points required for an extra life (JP1 only)

f_levselcheat:		ds.b	1			; level select cheat flag
f_slomocheat:		ds.b	1			; slow motion & frame advance cheat flag
f_debugcheat:		ds.b	1			; debug mode cheat flag
v_debugcheat_count:	ds.b	1			; level-select Debug sound-code progress; former padding
Debug_mode_flag:	ds.b	1
v_megadrive:		ds.b	1			; Megadrive machine type
v_title_dcount:		ds.w	1			; number of times the d-pad is pressed on title screen
v_title_ccount:		ds.w	1			; number of times C is pressed on title screen

f_demo:			ds.w	1			; demo mode flag (0 = no; 1 = yes; $8001 = ending)
v_demonum:		ds.w	1			; demo level number (not the same as the level number)
v_creditsnum:		ds.w	1			; credits index number
Super_Sonic_frame_count:	ds.w	1
TimeWarp_Direction:	ds.b	1	; -1 PAST, +1 FUTURE, zero unarmed
TimeWarp_Frames:	ds.b	1	; consecutive updates at warp speed
MonitorArt_Tags:	ds.b	MonitorArt_SlotCount ; icon kind, $FF invalid
MonitorArt_Uses:	ds.w	MonitorArt_SlotCount ; last game pass using each slot
v_lcon_wheel_frame:	ds.b	1			; shared requested wheel frame
v_lcon_wheel_artframe:	ds.b	1			; cached DPLC frame; $FF invalid
v_lcon_wheel_updateframe:	ds.w	1			; last object-pass frame processed
v_lcon_wheel_updated:	ds.b	1			; updateframe is valid
TwinWalker_ArtFrame:	ds.b	1			; -1 cold, 0 queued
StarpostStars_ArtFrame:	ds.b	1	; one physical bank shared by all star groups
HScroll_Mode:		ds.b	1	; shadow of VDP register 11 horizontal mode (former padding)
v_ani1_prev:		ds.b	1			; synchronised sprite animation 1 - previous frame
v_ani2_prev:		ds.b	1			; synchronised sprite animation 2 - previous frame
v_ani3_prev:		ds.b	1			; synchronised sprite animation 3 - previous frame

; S3&K object-manager state.
Respawn_table_keep:	ds.b	1	; 0 reset; MCD_ObjectKeep_State/Suspended preserve the live layout
Camera_Y_pos_coarse:	ds.w	1	; last processed camera Y, rounded down to $80
Camera_Y_pos_coarse_back:	ds.w	1	; (Camera_Y_pos - $80) & $FF80
Object_load_retry:	ds.b	1	; an eligible placement could not get an SST this frame

f_vramclear:		ds.b	1	; retained scene-entry diagnostic; former alignment byte
Main_RAM_End:
	dephase

; Touch-response candidates live in previously free RAM. Keep every existing
; engine global/SST addresses fixed; queued pointers use long addressing.
Collision_response_capacity = (v_lvlobjend-v_lvlobjspace)/object_size
Collision_response_list_capacity = 64 ; 64 hit candidates and a count word occupy 130 bytes
Collision_response_bytes = Collision_response_list_capacity*2
Collision_response_probe_slots = 4 ; amortize the dense census across updates
	phase RAM_Start
Collision_response_list:	ds.w	1	; pointer bytes; -1 = dense-scene full scan
Collision_response_entries:	ds.w	Collision_response_list_capacity
Collision_response_list_end:
; The entries are dead in dense mode. Reuse their first two words for an
; advisory rolling census; a complete live rebuild validates any low count.
Collision_response_dense_cursor = Collision_response_entries
Collision_response_dense_count = Collision_response_entries+2
	dephase

	if (MOMPASS>1)&&((Main_RAM_Start&$FF8000)<>$FF8000)
		fatal "Short-addressed engine RAM exceeds the upper 32 KB."
	endif
	if (MOMPASS>1)&&(Main_RAM_Start<Collision_response_list_end)
		fatal "Live MD allocations exceed 64 KB."
	endif
; Whole decoded songs live in MD RAM. The slots cover the live song, the
; song saved for a 1-up return, and a song being prepared by the main thread.
Music_StageShift = 13
Music_StageCapacity = 1<<Music_StageShift
Music_StageCount = 3
Music_PageShift = 6
Music_PageSize = 1<<Music_PageShift
Music_PageCount = Music_StageCapacity/Music_PageSize
; Conservative cache reduction trial: 26 pages = $680 bytes.
Music_CacheSlots = 26
Music_VoicePageSlots = 4
Music_SongRequestSignal = $FE
Music_LookaheadSignal = $FF
Music_ScoreBase = $4000
	if (Music_StageCount*Music_StageCapacity)>$7FFF
		fatal "Music stage offsets must fit signed word addressing."
	endif

	phase	Collision_response_list_end
Music_StageData:	ds.b	Music_StageCapacity*Music_StageCount
Music_StageSongs:	ds.w	Music_StageCount
Music_PageTags:		ds.b	Music_CacheSlots
			even
Music_CacheSong:		ds.w	1
Music_NextPage:		ds.b	1
Music_FirstVoicePage:	ds.b	1	; first of the fixed slots for the shared voice table
Music_PendingSong:	ds.w	1
Music_LoadBusy:		ds.b	1
Music_ServiceReady:	ds.b	1
Music_BusSignal:		ds.b	1	; Z80 posts page and song requests here
			even
Music_RAM_End:
; State shared by the outgoing and incoming era loaders.
TimeWarp_RingBankBytes = ((Ring_Positions_Active_End-Ring_Positions)/6-1+7)/8
TimeWarp_Target:		ds.b	1	; destination era + 1, zero during ordinary play
TimeWarp_GoodFuture:	ds.b	1	; generator destroyed in the current act
TimeWarp_ResumeX:	ds.w	1
TimeWarp_ResumeY:	ds.w	1
TimeWarp_Motion:		ds.l	1	; X and Y speed
TimeWarp_Inertia:	ds.w	1
TimeWarp_Path:		ds.w	1	; destination collision sensor bits
TimeWarp_Status:		ds.b	1	; facing and airborne state
TimeWarp_SizeFlags:	ds.b	1	; primary/companion miniature flags
TimeWarp_RingFlags:	ds.b	4*TimeWarp_RingBankBytes
TimeWarp_RingFlags_End:
Starpost_BonusActive:	ds.b	1	; stage entered through a checkpoint; clear after returning
Starpost_BonusEra:	ds.b	1
Starpost_BonusZoneAct:	ds.w	1
Starpost_BonusRings:	ds.w	1
Starpost_BonusLifeFlags:	ds.b	1
Starpost_BonusSizeFlags:	ds.b	1
Starpost_BonusTime:	ds.l	1
TimeWarp_SwitchFlags:	ds.b	3*$10	; Present, Past, shared Future persistent channels
TimeWarp_SwitchFlags_End:
Starpost_PlayerStateSize = 4	; status byte, padding, invincibility/shoes bytes
Starpost_BonusPlayers:	ds.b	2*Starpost_PlayerStateSize
S1SS_EntryShield:	ds.b	1	; primary shield carried through any rotating-stage entrance
			ds.b	1
Starpost_BonusState_End:
HScroll_DMACommand:	ds.l	1	; persistent VDP registers $94/$93, long-addressed
; One optional opening board plus giant-ring transitions between acts.
BSph_CompletedCapacity equ LevelActCount
BSph_CompletedCount:	ds.w	1
BSph_CompletedIDs:	ds.l	BSph_CompletedCapacity
BSph_CompletedEnd:
; Settings and standalone Blue Spheres session survive all scene clears.
Game_difficulty:	ds.w	1
BSph_StandaloneLevel:	ds.l	1
BSph_StandaloneProgress:	ds.b	1
BSph_CodeCursor:	ds.b	1
BSph_CodeDigits:	ds.b	12
; MD-side Mega-CD coordination buffers; callers must use long addressing.
MCD_MainWorkStart:
MCD_RingEvents:		ds.w	MCD_RingSlots
MCD_RingEventCount:	ds.w	1
MCD_RingActiveCount:	ds.w	1
MCD_RingJobPending:	ds.w	1
MCD_TerrainReady:	ds.b	1
			ds.b	1
MCD_TerrainPending:	ds.w	1	; 0 idle, 1 CD frame, 2 MD strip stream, 3 CD art-only frame
MCD_TerrainStreamBytes:	ds.w	1
MCD_TerrainIndexBytes:	ds.w	1	; level-load index size derived from decoded blocks
MCD_ObjectReplyPending:	ds.w	1
MCD_DecompCachedStart:	ds.l	1
MCD_DecompCachedEnd:	ds.l	1
MCD_KosDMAWords:	ds.w	1
MCD_KosDMADest:		ds.w	1
MCD_PLCPrepared:	ds.w	1
MCD_MainWorkEnd:
; Uncompressed sources for the existing effect DPLCs and ring-frame uploads.
; Rebuild effects on level entry, and rings on either level or S1 stage entry.
Decompressed_Art_Start:
Player_Art_Buffer_Start:
Art_Shield:		ds.b	$360
Art_Shield_End:
Art_Invincibility:	ds.b	$400
Art_Invincibility_End:	ds.b	$40	; retain the rest of the effect scratch allocation
Art_Ring:		ds.b	$400
Art_Ring_End:
Art_StarpostStars:	ds.b	6*tile_size ; first star set, rebuilt on ordinary level entry
Art_StarpostStars_End:
Player_Art_Buffer_End:
; Cold boss-head art-cache state.
BossFace_ArtReady:	ds.b	1
			even
; Immutable DMA sources for the shared boss-head DPLCs. Each character's
; bank is decoded at first use, retained through the arena and reset on entry.
Art_EggmanFace:		ds.b	42*tile_size
Art_EggmanFace_End:
Art_EggRoboHead:		ds.b	32*tile_size
Art_EggRoboHead_End:
BossFace_RAM_End:
Decompressed_Art_End:
; Persistent executable main-CPU RAM; populated once after the boot clear.
Render_Sprites_RAM_Start:	ds.b	$A00
Render_Sprites_RAM_End:
; Cold-boot-cleared, persistent through ordinary scene transitions.
f_twintailscheat:	ds.b 1
v_twintailscheat_count:	ds.b 1
RingSoundToggle:	ds.b 1	; MD-owned stereo alternation, persistent across scenes
			even
; Last source cue per HUD cell. Placement overlaps the score in VRAM.
; HUD_Base invalidates the bonus and Debug entries, then seeds the counters.
HUD_Cue_TimeBonus:	ds.b	5
HUD_Cue_RingBonus:	ds.b	4
HUD_Cue_Debug:		ds.b	9
HUD_Cue_Score:		ds.b	7
HUD_Cue_Time:		ds.b	7
HUD_Cue_Rings:		ds.b	3
HUD_Cue_SpriteCount:	ds.b	1
HUD_Cue_End:
			even
Free_RAM_Start:		ds.b	Main_RAM_Start-Free_RAM_Start
Free_RAM_End:
	if (MOMPASS>1)&&((Music_BusSignal&$FF8000)<>$FF0000)
		fatal "The music mailbox must be in the lower half of MD RAM."
	endif
	if (MOMPASS>1)&&(Free_RAM_Start>Main_RAM_Start)
		fatal "Lower-RAM allocations overlap the upper engine allocations."
	endif
	if (MOMPASS>1)&&(HScroll_DMACommand&1)
		fatal "H-scroll DMA command must be word-aligned."
	endif
	if Free_RAM_End<>Main_RAM_Start
		fatal "Free RAM must end at the start of the upper engine allocations."
	endif
	dephase
	phase	0
v_end:

	dephase

; Sonic 1 camera variables

v_screenposx:=		Camera_X_pos
v_screenposy:=		Camera_Y_pos
v_bgscreenposx:=	Camera_BG_X_pos
v_bgscreenposy:=	Camera_BG_Y_pos
v_bg2screenposx:=	Camera_BG2_X_pos
v_bg2screenposy:=	Camera_BG2_Y_pos
v_bg3screenposx:=	Camera_BG3_X_pos
v_bg3screenposy:=	Camera_BG3_Y_pos
v_limitleft2:=		Camera_Min_X_pos
v_limitright2:=		Camera_Max_X_pos
v_limittop2:=		Camera_Min_Y_pos
v_limitbtm2:=		Camera_Max_Y_pos


; S1 bonus stage: background chunks, rotating playfield and plane buffers
; all share the normal chunk table. The normal block table stays at v_16x16.
SSBG_Chunk_RAM_Size	= $A00
S1SS_LayoutWidth		= $40
S1SS_LayoutHeight	= $40
S1SS_LayoutStride	= $80
S1SS_CellSize		= 24
S1SS_BodyRadius		= 10	; half-open 20x20 bounds, in logical stage pixels
S1SS_ContactCapacity	= 32	; maximum unique interactive cells per player update
S1SS_ControlLatchSize	= 8	; cell pointer followed by two centre coordinates
S1SS_ControlReach	= S1SS_BodyRadius+S1SS_CellSize/2+1 ; allow a pixel of landing clearance
S1SS_RingItem		= $3A
S1SS_MagnetRadius	= 70	; half-open square around the host player
S1SS_MagnetLowerBias	= S1SS_MagnetRadius-S1SS_CellSize/2+1
S1SS_MagnetIndexSpan	= 2*S1SS_MagnetRadius-S1SS_CellSize
S1SS_GhostItem		= $41
S1SS_SolidGhostItem	= $2C
S1SS_GhostSwitchItem	= $4A
S1SS_CyanItem		= $34	; recycled first ZONE block, decimal 52
S1SS_CyanEmerald		= 6
S1SS_StageCount		= (Bonus_LayoutIndex_End-Bonus_LayoutIndex)/4
v_ssbuffer1		= Chunk_Table+SSBG_Chunk_RAM_Size
v_ssblockbuffer		= v_ssbuffer1+$1020		; $1020 bytes -- layout padded from the top and sides
v_ssblockbuffer_end	= v_ssblockbuffer+$80*$40	; ($2000 bytes)
v_ssbuffer2		= v_ssblockbuffer_end
v_ssblocktypes		= v_ssbuffer2
v_ssitembuffer		= v_ssbuffer2+$400		; animation list ($100 bytes)
v_ssitembuffer_end	= v_ssitembuffer+$100
; The former padding before the rotated coordinate buffer holds transient contacts.
v_sscontact_count	= v_ssitembuffer_end	; word: occupied bytes, reset each player update
v_sscontacts		= v_sscontact_count+2	; long pointers, each points one byte past a cell
v_sscontacts_end	= v_sscontacts+S1SS_ContactCapacity*4
v_sscontrol_count	= v_sscontacts_end	; word: occupied bytes in the held switch list
v_sscontrols		= v_sscontrol_count+2
v_sscontrols_end	= v_sscontrols+S1SS_ContactCapacity*S1SS_ControlLatchSize
v_ssghost_solid		= v_sscontrols_end	; byte: use solid collision and art for ghost cells
v_ssring_angle		= v_ssghost_solid+2	; word: angle byte, bit 8 set when cached
v_ssring_sine		= v_ssring_angle+2	; words: sine, cosine and their sum
v_ssring_coeff_end	= v_ssring_sine+6
v_ssbuffer3		= v_ssitembuffer+$500
	if v_ssring_coeff_end>v_ssbuffer3
		fatal "Special-stage contact lists overlap the rotation grid."
	endif
v_ssscroll_buffer	= v_ssbuffer3+$400
v_ssangle		= v_ssscroll_buffer+$300
v_ssrotate		= v_ssangle+2
v_ssbg_fg_frame		= v_ssrotate+2		; frame prepared in RAM
v_ssbg_fg_uploaded	= v_ssbg_fg_frame+2	; frame displayed in VRAM
v_ssbg_bg_uploaded	= v_ssbg_fg_uploaded+2	; 0 = clouds, 1 = bubbles
v_ssbg_bg_wanted		= v_ssbg_bg_uploaded+2
v_ssbg_fg_build_row	= v_ssbg_bg_wanted+2	; next 16-pixel row to prepare
v_ssbg_bg_build_row	= v_ssbg_fg_build_row+2
v_ssbg_art_uploaded	= v_ssbg_bg_build_row+2	; animation 2,4,...12 in the shared tile bank
v_ssbg_anim_counter	= v_ssbg_art_uploaded+2	; private counter for Dynamic_Normal
v_ssbg_fg_buffer		= v_ssbg_anim_counter+2
v_ssbg_bg_buffer		= v_ssbg_fg_buffer+plane_size_64x32
v_ssbg_end		= v_ssbg_bg_buffer+plane_size_64x32

	if v_ssbg_end>Chunk_Table_End
		fatal "S1 special-stage RAM exceeds the chunk table."
	endif

; ---------------------------------------------------------------------------
	phase (v_palette_water_fading)
Underwater_target_palette:		ds.b palette_line_size	; This is used by the screen-fading subroutines.
Underwater_target_palette_line2:	ds.b palette_line_size	; While Underwater_palette contains the blacked-out palette caused by the fading,
Underwater_target_palette_line3:	ds.b palette_line_size	; Underwater_target_palette will contain the palette the screen will ultimately fade in to.
Underwater_target_palette_line4:	ds.b palette_line_size

Underwater_palette:			ds.b	palette_line_size	; main palette for underwater parts of the screen
Underwater_palette_line2:		ds.b	palette_line_size
Underwater_palette_line3:		ds.b	palette_line_size
Underwater_palette_line4:		ds.b	palette_line_size

Normal_palette:				ds.b	palette_line_size	; main palette for non-underwater parts of the screen
Normal_palette_line2:			ds.b	palette_line_size
Normal_palette_line3:			ds.b	palette_line_size
Normal_palette_line4:			ds.b	palette_line_size
Normal_palette_End:

Target_palette:				ds.b	palette_line_size	; This is used by the screen-fading subroutines.
Target_palette_line2:			ds.b	palette_line_size	; While Normal_palette contains the blacked-out palette caused by the fading,
Target_palette_line3:			ds.b	palette_line_size	; Target_palette will contain the palette the screen will ultimately fade in to.
Target_palette_line4:			ds.b	palette_line_size
Target_palette_End:
	dephase
; ---------------------------------------------------------------------------

; Error handler
	phase Error_Handler_Buffer
v_regbuffer:		ds.b	$40			; stores registers d0-a7 during an error event
v_spbuffer:		ds.l	1			; stores most recent sp address
v_errortype:		ds.b	1			; error type
	dephase
	!org 0
; ---------------------------------------------------------------------------
; I/O Area
HW_Version:			equ $A10001
HW_Port_1_Data:			equ $A10003
HW_Port_2_Data:			equ $A10005
HW_Expansion_Data:		equ $A10007
HW_Port_1_Control:		equ $A10009
HW_Port_2_Control:		equ $A1000B
HW_Expansion_Control:		equ $A1000D
HW_Port_1_TxData:		equ $A1000F
HW_Port_1_RxData:		equ $A10011
HW_Port_1_SCtrl:		equ $A10013
HW_Port_2_TxData:		equ $A10015
HW_Port_2_RxData:		equ $A10017
HW_Port_2_SCtrl:		equ $A10019
HW_Expansion_TxData:		equ $A1001B
HW_Expansion_RxData:		equ $A1001D
HW_Expansion_SCtrl:		equ $A1001F
; ---------------------------------------------------------------------------
; Boss locations
; The main values are based on where the camera boundaries mainly lie
; The end values are where the camera scrolls towards after defeat
boss_ghz_x:	equ $2960		; Green Hill Zone
boss_ghz_y:	equ $500
boss_ghz_end:	equ boss_ghz_x+$160

boss_lz_x:	equ $1DE0		; Labyrinth Zone
boss_lz_y:	equ $C0
boss_lz_end:	equ boss_lz_x+$250

boss_mz_x:	equ $1800		; Marble Zone
boss_mz_y:	equ $210
boss_mz_end:	equ boss_mz_x+$160

boss_slz_x:	equ $2000		; Star Light Zone
boss_slz_y:	equ $210
boss_slz_end:	equ boss_slz_x+$160

boss_syz_x:	equ $2C00		; Spring Yard Zone
boss_syz_y:	equ $4CC
boss_syz_end:	equ boss_syz_x+$140

boss_sbz2_x:	equ $2050		; Scrap Brain Zone Act 2 Cutscene
boss_sbz2_y:	equ $510

boss_fz_x:	equ $2450		; Final Zone
boss_fz_y:	equ $510
boss_fz_end:	equ boss_fz_x+$2B0
; ---------------------------------------------------------------------------
; Tile VRAM Locations

; Universal level sprites; zone/boss PLCs may replace inactive banks.
ArtTile_Fireball:		equ $4B0	; 44 S1 horizontal/vertical fireball tiles (EHZ/HTZ)
ArtTile_Springs:		equ $4DD
	if ArtTile_Fireball+$2C>ArtTile_Springs
		fatal "Fireballs overlap the common springs."
	endif
ArtTile_Spring_Diagonal:	equ ArtTile_Springs	; 18 tiles
ArtTile_Spring_Support:	equ ArtTile_Spring_Diagonal+18 ; 4 shared static tiles
ArtTile_Spring_Vertical:	equ ArtTile_Spring_Support+4 ; 12 tiles
ArtTile_Spring_Horizontal:	equ ArtTile_Spring_Vertical+12 ; 12 tiles
ArtTile_Springs_End:	equ ArtTile_Spring_Horizontal+12
ArtTile_Spikes:		equ ArtTile_Springs_End ; 16 tiles, immediately after horizontal springs
ArtTile_FireballMaker:	equ ArtTile_Spikes+$10 ; 14 SLZ launcher tiles, EHZ/HTZ only
ArtTile_FireballMaker_Count: equ 14
ArtTile_Monitor:		equ $529 ; 24 body tiles, four shared 4-tile content slots
ArtTile_Monitor_Icons:	equ ArtTile_Monitor+24
ArtTile_Monitor_End:	equ ArtTile_Monitor_Icons+MonitorArt_SlotCount*MonitorArt_IconTiles
ArtTile_Lamppost:	equ $551 ; six pole tiles, then the blue, red and yellow halves
	if ArtTile_Monitor_End<>ArtTile_Lamppost
		fatal "The checkpoint must follow the four monitor-content slots."
	endif
ArtTile_CheckpointStars:	equ ArtTile_Lamppost+12 ; four shared DPLC tiles
ArtTile_CheckpointStars_End: equ ArtTile_CheckpointStars+4
	if ArtTile_FireballMaker+ArtTile_FireballMaker_Count>ArtTile_Monitor
		fatal "Fireball maker overlaps monitors."
	endif
ArtTile_CheckpointYellow:	equ ArtTile_Lamppost+10


; GHZ's packed objects/badniks, after its $32B-tile terrain reservation.
ArtTile_GHZ_SLZ_Smashable_Wall	equ $001	; Temporary location; suits it well
ArtTile_GHZ_Bridge:		equ $32B	; $6560
ArtTile_GHZ_MZ_Swing:		equ ArtTile_GHZ_Bridge+$A
ArtTile_GHZ_Giant_Ball:		equ ArtTile_GHZ_MZ_Swing+$E
ArtTile_GHZ_Purple_Rock:	equ ArtTile_GHZ_Giant_Ball+$26
ArtTile_Ground_Explosion:	equ ArtTile_GHZ_Purple_Rock+$18
ArtTile_Buzz_Bomber:		equ ArtTile_Ground_Explosion+$24
ArtTile_Crabmeat:		equ ArtTile_Buzz_Bomber+$37
ArtTile_Moto_Bug:		equ ArtTile_Crabmeat+$44
ArtTile_BadnikSmoke:	equ ArtTile_Moto_Bug+$1A ; three independent raw tiles
ArtTile_Ball_HogV:		equ ArtTile_BadnikSmoke+3
ArtTile_Ball_HogH:		equ ArtTile_Ball_HogV+$18
ArtTile_Newtron:		equ ArtTile_Moto_Bug+$1D ; 85 tiles, including tail and exhaust
ArtTile_Chopper:		equ ArtTile_Newtron+$55 ; 32 tiles; clear of all spring orientations
ArtTile_Wheel:			equ $4BC ; LV0A carrier bank; absent from SMZ
ArtTile_SMZ_BallHog: equ $3E3
ArtTile_SMZ_Junction: equ ArtTile_SMZ_Atlas
ArtTile_SMZ_Disc: equ ArtTile_SMZ_Atlas
ArtTile_SMZ_Saw: equ ArtTile_SMZ_Atlas
ArtTile_SMZ_Spin: equ $41D
ArtTile_SMZ_VanP: equ ArtTile_SMZ_Atlas
ArtTile_SMZ_Button: equ $40D
ArtTile_GHZ_Edge_Wall:	equ $4CE	; eight tiles after the GHZ hidden bonuses; cap uses level art


; Shared
ArtTile_MZ_SYZ_Caterkiller:	equ $435	; 16 tiles after HPZ Splats
ArtTile_Bumper:			equ $380

; Green Hill Zone
ArtTile_GHZ_Flower_4:		equ ArtTile_Level+$340
; Retired Ballhog ground-explosion art frees $381-$3A4 (36 tiles),
; below the giant-ring/boss banks. Flowers use 32, waterfall crests use four.
ArtTile_GHZ_Big_Flower_1:	equ $381 ; 16 tiles
ArtTile_GHZ_Small_Flower:	equ $391 ; 12 tiles
ArtTile_GHZ_Flower_Stalk:	equ $39D ; four tiles, through $3A0
ArtTile_GHZ_Waterfall:		equ ArtTile_GHZ_Flower_Stalk+4 ; $3A1-$3A4
ArtTile_GHZ_Flower_3:		equ ArtTile_Level+$380
ArtTile_GHZ_Big_Flower_2:	equ ArtTile_Level+$390
ArtTile_GHZ_Spike_Pole:		equ $398

; Marble Zone
ArtTile_ArtUnc_CPZAnimBack	equ $319 ; $370 in S2

ArtTile_MZ_Block:		equ $2B8
ArtTile_MZ_Animated_Magma:	equ ArtTile_Level+$2D2
ArtTile_MZ_Animated_Lava:	equ ArtTile_Level+$2E2
ArtTile_MZ_Torch:		equ ArtTile_Level+$2F2
ArtTile_MZ_Spike_Stomper:	equ $300
ArtTile_MZ_Fireball:		equ $345
ArtTile_MZ_Glass_Pillar:	equ $38E
ArtTile_MZ_Lava:		equ $3A8

; Spring Yard Zone
ArtTile_SYZ_Big_Spikeball:	equ $396
ArtTile_SYZ_Spikeball_Chain:	equ $3BA

; Labyrinth Zone
ArtTile_LZ_Block_1:		equ $1E0
ArtTile_LZ_Block_2:		equ $1F0
ArtTile_LZ_Gargoyle:		equ $2E9
ArtTile_LZ_Water_Surface:	equ $300
ArtTile_LZ_Spikeball_Chain:	equ $310
ArtTile_LZ_Flapping_Door:	equ $328
ArtTile_LZ_Conveyor_Belt:	equ $348	; shared 16-tile wheel + two 8-tile platforms
ArtTile_LZ_Conveyor_Belt_End: equ ArtTile_LZ_Conveyor_Belt+$20
ArtTile_MorphingOrbs:		equ ArtTile_LZ_Conveyor_Belt_End ; $368-$36F
ArtTile_LZ_Harpoon:		equ ArtTile_MorphingOrbs+8 ; $370
ArtTile_LZ_Harpoon_Count:	equ $12 ; 18 resident tiles, through $381
; Unported S1 allocations below are reference values. The old $3BC-$3EF
; slots now belong to the resident bubbles in every Labyrinth act.
ArtTile_LZ_Moving_Block:	equ $3BC
ArtTile_LZ_Door:		equ $3C4
ArtTile_LZ_Pole:		equ $3DE
ArtTile_LZ_Push_Block:		equ $3DE
ArtTile_LZ_Blocks:		equ $3E6
ArtTile_LZ_Rising_Platform:	equ ArtTile_LZ_Blocks+$69
ArtTile_LZ_Orbinaut:		equ $467
ArtTile_LZ_Cork:		equ ArtTile_LZ_Blocks+$11A

; Star Light Zone
ArtTile_SLZ_Seesaw:		equ $374
ArtTile_SLZ_Fan:		equ $3A0
ArtTile_SLZ_Pylon:		equ $3CC
ArtTile_SLZ_Swing:		equ $3DC
ArtTile_SLZ_Orbinaut:		equ $429
ArtTile_SLZ_Fireball:		equ $480
ArtTile_SLZ_Fireball_Launcher:	equ $4D8
ArtTile_SLZ_Collapsing_Floor:	equ $4E0
ArtTile_SLZ_Spikeball:		equ $4F0

; Scrap Brain Zone
ArtTile_SBZ_Caterkiller:	equ $2B0
ArtTile_SBZ_Moving_Block_Short:	equ $2C0
ArtTile_SBZ_Door:		equ $2E8
ArtTile_SBZ_Girder:		equ $2F0
ArtTile_SBZ_Disc:		equ $344
ArtTile_SBZ_Junction:		equ $348
ArtTile_SBZ_Swing:		equ $391
ArtTile_SBZ_Saw:		equ $3B5
ArtTile_SBZ_Flamethrower:	equ $3D9
ArtTile_SBZ_Collapsing_Floor:	equ $3F5
ArtTile_SBZ_Orbinaut:		equ $429
ArtTile_SBZ_Smoke_Puff_1:	equ ArtTile_Level+$448
ArtTile_SBZ_Smoke_Puff_2:	equ ArtTile_Level+$454
ArtTile_SBZ_Moving_Block_Long:	equ $460
ArtTile_SBZ_Horizontal_Door:	equ $46F
ArtTile_SBZ_Electric_Orb:	equ $47E
ArtTile_SBZ_Trap_Door:		equ $492
ArtTile_SBZ_Vanishing_Block:	equ $4C3
ArtTile_SBZ_Spinning_Platform:	equ $4DF

; Final Zone
ArtTile_FZ_Boss:		equ $300
ArtTile_FZ_Eggman_Fleeing:	equ $3A0
ArtTile_FZ_Eggman_No_Vehicle:	equ $470

; GHZ badniks and ground explosion continue the packed bank after its scenery.
; Universal springs, spikes, monitors and checkpoint follow in fixed slots.
; General Level Art
ArtTile_Level:			equ $000
ArtTile_Bomb:			equ $487 ; complete 41-tile resident bank, before junction gap


ArtTile_Yadrin:			equ $47B ; 61 tiles, GHZ4 test bank ($47B-$4B7)
	if ArtTile_Yadrin+$3D>ArtTile_Springs
		fatal "Yadrin test art overlaps common springs."
	endif
ArtTile_Jaws:			equ $486
ArtTile_Burrobot:		equ $4A6
ArtTile_Basaran:		equ $385
ArtTile_Button:			equ $50F	; TO BE CHANGED
ArtTile_Shield:			equ $79C	; $F380; shared with primary invincibility
ArtTile_Shield_End:		equ ArtTile_Shield+$20 ; 32 tiles, exclusive end
ArtTile_Shield_2:			equ ArtTile_CheckpointStars_End ; $561 / $AC20
ArtTile_Shield_2_End:		equ ArtTile_Shield_2+$20 ; matching 32-tile bank, ends at $581
	if (ArtTile_Shield_End-ArtTile_Shield<>ArtTile_Shield_2_End-ArtTile_Shield_2)||(ArtTile_Shield_2_End<>$581)
		fatal "Both shield banks must reserve 32 tiles before the UI banks."
	endif
ArtTile_Invincibility:		equ ArtTile_Shield
ArtTile_Game_Over:		equ ArtTile_Shield ; replaces the dead primary player's effects, as in S3&K
ArtTile_Title_Card:	equ $581 ; per-card DPLCs; at most 84 tiles, preserving both shield banks
ArtTile_Zone_Title:	equ ArtTile_Title_Card
; Shared explosion/fiery art first, then both animals, ending at Plane A.
ArtTile_Explosion:		equ $582	; $B040; 94 tiles, shared by both explosion mappings
ArtTile_Animal_1:		equ ArtTile_Explosion+$5E ; $5E0 / $BC00; 18 tiles
ArtTile_Animal_2:		equ ArtTile_Animal_1+$12 ; $5F2 / $BE40; 14 tiles, ending at $BFFF

ArtTile_Sonic:			equ $680
ArtTile_Tails:			equ $6A0
ArtTile_TailsTails:		equ $6B0	; stock S3&K shares this area with larger body frames
Tails_PrimaryTailCache:	equ v_player1tails+objoff_48
ArtTile_Ring:			equ $6B9	; $D720; Tails body/tail uploads stop at $6B7/$6B8
ArtTile_RingLoss:		equ ArtTile_Ring+4
ArtTile_Sparkles:		equ ArtTile_Ring+8
ArtTile_HUD:			equ ArtTile_Sparkles+4 ; $6C5 / $D8A0; contiguous with rings/sparkles
ArtTile_HUD_Debug_Numbers:	equ ArtTile_HUD+10	; 16 coordinate tiles; final seven overlap the score
ArtTile_HUD_Numbers:		equ ArtTile_HUD_Debug_Numbers+9	; seven score tiles
ArtTile_HUD_Time:		equ ArtTile_HUD_Numbers+7	; M:SS.CC
ArtTile_HUD_Centiseconds:	equ ArtTile_HUD_Time+5
ArtTile_HUD_Rings:		equ ArtTile_HUD_Centiseconds+2
ArtTile_HUD_End:			equ ArtTile_HUD_Rings+3	; $6E9 / $DD20
; Mode 5 only. Anchor the primary tail's nine tiles immediately below Plane B.
ArtTile_PrimaryTailsTail_End:	equ vram_bg/tile_size
ArtTile_PrimaryTailsTail:	equ ArtTile_PrimaryTailsTail_End-9
	if ArtTile_HUD_End>ArtTile_PrimaryTailsTail
		fatal "HUD overlaps the primary tail bank."
	endif
ArtTile_Points:			equ $7BC	; two tiles for the primary player, shared with TIME OVER
ArtTile_Points_2:		equ ArtTile_Points+2 ; two tiles for the companion


ArtTile_Lives_Counter:		equ $7D4
LifeArt_NameTiles:		equ 8 ; name strip and placeholders for the live counter
ArtTile_Sonic_Dust:		equ $7E0
ArtTile_Tails_Dust:		equ $7F0
ArtTile_Water_Surface:		equ $001	; 16 DPLC tiles immediately after transparent terrain tile zero
ArtTile_PlatformButton:		equ $419	; optional act bank; GHZ4 reserves the absent Crabmeat area
ArtTile_Staircase:		equ ArtTile_PlatformButton+8 ; GHZ4: 16 DEZ block tiles, $421-$430
ArtTile_HangingSurface:		equ $434	; LZ and GHZ4, 12 tiles clear of the pod and pilot

; Eggman
; Shared GHZ/EHZ pilot and nozzle child fields and animation IDs.
BossChild_OffsetX = objoff_30
BossChild_OffsetY = objoff_32
BossFace_LoadedFrame = objoff_2E	; byte: last atomically queued head pose
BossFace_DesiredFrame = objoff_2F	; byte: animation pose retained while the queue is full
BossFace_Source = objoff_34	; long: immutable decoded character art
BossFace_Animation = objoff_40	; long: selected expression-script table
BossFace_VRAMTiles = 8
BossFace_FrameCount = 11
BossFace_Normal = 0
BossFace_Laugh = 1
BossFace_Hurt = 2
BossFace_Panic = 3
BossFace_Burnt = 4
BossExhaust_Off = 0
BossExhaust_Cruise = 1
BossExhaust_Escape = 2

; EHZ chassis borrows only row-two slot C while its arena is active.
; Existing slots 6-9 supply the other metal shades; slots 2-5 keep cycling.
EHZBoss_MetalPaletteOffset = $20+$C*2
EHZBoss_MetalColor = $A88

ArtTile_Eggman:			equ $3F0
ArtTile_Bubbles_Count:		equ $38
ArtTile_Bubbles:		equ ArtTile_Eggman-ArtTile_Bubbles_Count ; LZ, CPZ2 and HPZ, $3B8-$3EF
ArtTile_Eggman_Weapons:		equ $434	; 42 shared S1 boss-weapon tiles immediately after the head buffer
ArtTile_BossWeapons:		equ ArtTile_Eggman_Weapons ; alternative prepared S2 weapon banks share this start
ArtTile_CPZBossSmoke:		equ $4A1	; 16 tiles after the pump, before the capsule
ArtTile_Eggman_Button:		equ $4A4
ArtTile_Eggman_Spikeball:	equ $518
ArtTile_EggmanFace:		equ $42C	; 8 streamed head tiles immediately after the 60-tile pod; through $433
ArtTile_Eggman_Exhaust:		equ ArtTile_Monitor-25 ; $510-$528, immediately before monitor art

; End of Level - one contiguous finish overlay ending before vertical springs.
ArtTile_Hidden_Points:	equ ArtTile_Spring_Vertical-(28+26+64) ; $47D-$498
ArtTile_Signpost:		equ ArtTile_Hidden_Points+28 ; $499-$4B2, 26 streamed tiles
ArtTile_Giant_Ring:		equ ArtTile_Signpost+26 ; $4B3-$4F2, 64 shared ring/flash tiles
ArtTile_Giant_Ring_Flash:	equ ArtTile_Giant_Ring
	if ArtTile_Giant_Ring+64<>ArtTile_Spring_Vertical
		fatal "Finish art must end immediately before vertical springs."
	endif
ArtTile_Prison_Capsule:		equ ArtTile_Eggman_Exhaust-85 ; $4BB-$50F
	if ArtTile_Prison_Capsule+85<>ArtTile_Eggman_Exhaust
		fatal "Capsule must end immediately before the shared exhaust."
	endif
	if ArtTile_Eggman_Exhaust+25<>ArtTile_Monitor
		fatal "Boss/capsule art must end before monitor art."
	endif
ArtTile_Warp:			equ $541
ArtTile_Mini_Tails:		equ $535
ArtTile_Mini_Knuckles:		equ ArtTile_Mini_Tails ; only the leader needs these 12 tiles
ArtTile_Mini_Sonic:		equ $551
ArtTile_Bonuses:		equ ArtTile_Title_Card ; nine numeric tiles (five time, four ring), clear of both shields
ArtTile_Results_Card:	equ ArtTile_Bonuses+9 ; scene glyphs follow the bonus digits

; Sega Screen
ArtTile_Sega_Tiles:		equ $000

; Title Screen
ArtTile_Title_Foreground:	equ $000 ; emblem, rim, copyright and blank tile
ArtTile_Title_Sonic_And_Tails:	equ ArtTile_Title_Foreground+$10F
ArtTile_Title_Background:	equ ArtTile_Title_Sonic_And_Tails+$29B
MenuFont_TileCount:	equ $46 ; ASCII $20-$60, then five extra symbols
TitleBackground_PlaneTiles:	equ $EB
ArtTile_Title_Islands:	equ ArtTile_Title_Background+TitleBackground_PlaneTiles
TitleBackground_TileCount:	equ TitleBackground_PlaneTiles+$2E ; plane and sprite art, one compressed bank
ArtTile_Title_MenuFont:	equ ArtTile_Title_Background+TitleBackground_TileCount
ArtTile_Title_End:	equ ArtTile_Title_MenuFont+MenuFont_TileCount
ArtTile_LevelSelect_MenuFont:	equ $00B ; after the blank tile and ten animated background tiles
ArtTile_TitleMenu_Box:	equ ArtTile_LevelSelect_MenuFont+MenuFont_TileCount
TitleMenu_BoxTiles:	equ 4
	if ArtTile_TitleMenu_Box+TitleMenu_BoxTiles>vram_fg/tile_size
		fatal "Menu font and box art overlap the foreground plane"
	endif
	if ArtTile_Title_End>vram_fg/tile_size
		fatal "Title art overlaps the foreground plane"
	endif
ArtTile_SonicTeamPresents:	equ $19A
ArtTile_Level_Select_Font:	equ $680

; Continue Screen
ArtTile_Continue_Sonic:		equ $500
ArtTile_Continue_Number:	equ $6FC

; Ending
ArtTile_Ending_Flowers:		equ $3A0
ArtTile_Ending_Emeralds:	equ $3C5
ArtTile_Ending_Sonic:		equ $3E1
ArtTile_Ending_Eggman:		equ $524
ArtTile_Ending_Rabbit:		equ $553
ArtTile_Ending_Chicken:		equ $565
ArtTile_Ending_Penguin:		equ $573
ArtTile_Ending_Seal:		equ $585
ArtTile_Ending_Pig:		equ $593
ArtTile_Ending_Flicky:		equ $5A5
ArtTile_Ending_Squirrel:	equ $5B3
ArtTile_Ending_STH:		equ $5C5

; Try Again Screen
ArtTile_Try_Again_Emeralds:	equ $3C5
ArtTile_Try_Again_Eggman:	equ $3E1

; Special Stage
ArtTile_SS_Background_Clouds:	equ $000
ArtTile_SS_Background_Transition:	equ $051
ArtTile_SS_Background_Animated:	equ ArtTile_SS_Background_Transition+9	; one 64-tile animation bank
ArtTile_SS_Wall:		equ ArtTile_SS_Background_Animated+64
ArtTile_SS_Bumper:		equ ArtTile_SS_Wall+16
ArtTile_SS_Goal:		equ ArtTile_SS_Bumper+36
ArtTile_SS_Up_Down:		equ ArtTile_SS_Goal+18
; Fixed stage art is contiguous now that it no longer lives between BG maps.
ArtTile_SS_R_Block:		equ ArtTile_SS_Up_Down+27
ArtTile_SS_Extra_Life:		equ ArtTile_SS_R_Block+9
ArtTile_SS_Emerald_Sparkle:	equ ArtTile_SS_Extra_Life+9
ArtTile_SS_Red_White_Block:	equ ArtTile_SS_Emerald_Sparkle+9
ArtTile_SS_Ghost_Block:		equ ArtTile_SS_Red_White_Block+9
ArtTile_SS_W_Block:		equ ArtTile_SS_Ghost_Block+9
ArtTile_SS_Glass:		equ ArtTile_SS_W_Block+9
ArtTile_SS_Emerald:		equ ArtTile_SS_Glass+9	; away from the live BG plane
ArtTile_SS_Rings:		equ ArtTile_SS_Emerald+24 ; after the complete emerald sheet
ArtTile_SS_Sparkles:		equ ArtTile_SS_Rings+4

; Special Stage Results
ArtTile_SS_Results_Emeralds:	equ $500	; 28 private results tiles, below continue icons
ArtTile_BSTally_Font:		equ $001	; menu font for the Blue Spheres campaign tally
	if ArtTile_BSTally_Font+MenuFont_TileCount>ArtTile_SS_Results_Emeralds
		fatal "Blue Spheres tally font overlaps the results emeralds."
	endif

; Font
ArtTile_Credits_Font:		equ $5A0

; Error Handler
ArtTile_Error_Handler_Font:	equ $7C0

; EHZ, HTZ
ArtTile_Checkers:		equ ArtTile_Level+$7D
ArtTile_EHZ_Windows:		equ $26E	; five window/filler tiles after the twisting path
ArtTile_EHZ_STunnel:		equ $273	; 107 S-tunnel tiles
ArtTile_EHZ_Platform:		equ $2DE	; 64 platform tiles, shared positions in both acts
ArtTile_EHZ_Smashable_Wall:	equ $31E	; 16 wall tiles
ArtTile_EHZ_Common_End:		equ $32E
ArtTile_Art_Flowers1:		equ $394
ArtTile_Art_Flowers2:		equ $396
ArtTile_Art_Flowers3:		equ $398
ArtTile_Art_Flowers4:		equ $39A
ArtTile_EHZ2_BGWaterfall:		equ $380	; 11 PP tiles, below the EHZ flowers
ArtTile_EHZ2_BGWaterfall_Count:	equ $00B
ArtTile_EHZ_Reflection1:		equ $1A7	; corrected reflection, original three-tile span
ArtTile_EHZ_Reflection1_Count:	equ $003
ArtTile_EHZ_Reflection2:		equ $1DE	; corrected reflection, original fourteen-tile span
ArtTile_EHZ_Reflection2_Count:	equ $00E
ArtTile_EHZ_Reflection_Count:	equ ArtTile_EHZ_Reflection1_Count+ArtTile_EHZ_Reflection2_Count

; HPZ
ArtTile_Art_HPZPulseOrb_1:	equ $2E8
ArtTile_Art_HPZPulseOrb_2:	equ $2F0
ArtTile_Art_HPZPulseOrb_3:	equ $2F8
ArtTile_HPZ_Bridge:		equ $300
ArtTile_HPZ_Waterfall:		equ $315
ArtTile_HPZ_Platform:		equ $34A
ArtTile_HPZ_Orb:		equ $35A
ArtTile_HPZ_Emerald:		equ $392

; ---------------------------------------------------------------------------
; Level-specific objects and badniks.

; EHZ
ArtTile_Art_EHZPulseBall:	equ $39C
ArtTile_EHZ_Static_End:		equ $3F0	; foreground/background staging limit
ArtTile_Waterfall:		equ $400
ArtTile_EHZ_Bridge:		equ $418
ArtTile_Buzzer:			equ ArtTile_Moto_Bug+$1D ; 28 tiles after Moto Bug
ArtTile_Buzzer_Fireball:	equ $3BE	; Actually unused
ArtTile_Masher:			equ ArtTile_Buzzer+$1C ; 22 tiles
ArtTile_EHZ_Seesaw:		equ ArtTile_Masher+$16 ; 62 tiles; ends at $4AD, below fireball art
	if ArtTile_EHZ_Seesaw+$3E>ArtTile_Fireball
		fatal "EHZ badnik and seesaw art overlaps fireballs."
	endif
ArtTile_Art_EHZMountains:	equ $500

; EHZ boss
ArtTile_ArtNem_EHZBoss:		equ $434	; 128 chassis/drill/wheel tiles immediately after the shared head buffer
ArtTile_BossExplosion:	equ $581	; 100 S2 tiles; replaced by animals/normal explosions after escape
ArtTile_ExplosionWall_Small:	equ ArtTile_Eggman ; 94 normal/fiery tiles replace inactive ship art during the wall

; CPZ
; CPZ terrain ends at $380. The arena keeps its bridges below the bubbles.
ArtTile_CPZ_Tilt:		equ $381
ArtTile_BlueBalls:		equ ArtTile_CPZ_Tilt+$30
ArtTile_CPZ_Platform:		equ $400
ArtTile_CPZ_Flapping_Door:	equ $410	; prototype acts only
ArtTile_CPZ_Block:		equ $410	; CPZ Objects, Acts 1 and 2
ArtTile_CPZ_Gate:		equ ArtTile_CPZ_Block+$18
ArtTile_CPZ_Cap:		equ ArtTile_CPZ_Gate+8
ArtTile_CPZ_Booster:		equ ArtTile_CPZ_Cap+4
ArtTile_CPZ_Exit:		equ ArtTile_CPZ_Booster+4
ArtTile_CPZ_Lever:		equ ArtTile_CPZ_Exit+$20
ArtTile_Spiny:			equ ArtTile_CPZ_Lever+$1C
ArtTile_Grabber:		equ ArtTile_Spiny+$20
	if (ArtTile_BlueBalls+4>ArtTile_Bubbles)||(ArtTile_Grabber+$2D>ArtTile_Springs)||(ArtTile_CPZ_Flapping_Door+$20>ArtTile_MZ_SYZ_Caterkiller)
		fatal "CPZ object banks overlap"
	endif

; HPZ
ArtTile_Splats:			equ $418	; 29 tiles; independent of the streamed water surface
ArtTile_BBat:			equ $494 ; HPZ, 58 tiles below common level sprites

; HTZ
ArtTile_Rexon:			equ $37E
ArtTile_HTZ_AutomaticDoor:	equ $3BE
ArtTile_HTZ_Seesaw:		equ $420	; 62 tiles, after the shared bridge; ends at $45E
ArtTile_Sol:			equ $3DE
ArtTile_HtzZipline:		equ $3E6
ArtTile_HtzValveBarrier:	equ $426
ArtTile_HTZMountains:		equ $500
ArtTile_Spiker:			equ $520

; Unused
ArtTile_Gator:			equ $300
ArtTile_Rhinobot:		equ $3C4
ArtTile_Octus:			equ $38A
ArtTile_BFish:			equ $530
ArtTile_Aquis:			equ $570
ArtTile_Aquis_Child:		equ $4E0

; S1 Ending (leftover) (Original offsets temporarily overriden)
ArtTile_ArtNem_S1EndFlicky:	equ $580;$05A5
ArtTile_ArtNem_S1EndRabbit:	equ $592;$0553
ArtTile_ArtNem_S1EndPenguin:	equ $580;$0573
ArtTile_ArtNem_S1EndSeal:	equ $592;$0585
ArtTile_ArtNem_S1EndPig:	equ $580;$0593
ArtTile_ArtNem_S1EndChicken:	equ $592;$0565
ArtTile_ArtNem_S1EndSquirrel:	equ $580;$05B3

; MMZ resident object art follows the largest terrain bank ($26D tiles).
; This act-specific boundary can move with terrain and its object consumers.
ArtTile_MMZ_Atlas:		equ $26D
ArtTile_MMZ_Atlas_End:		equ $478
ArtTile_MMZ_CrusherFloor:	equ ArtTile_MMZ_Atlas+38
ArtTile_MMZ_MechaBu:		equ ArtTile_MMZ_Atlas+270
ArtTile_MMZ2_Button:		equ ArtTile_MMZ_Atlas+30
ArtTile_MMZ_Saw:			equ ArtTile_MMZ_Atlas+110
ArtTile_MMZ_Seesaw:		equ ArtTile_MMZ_Atlas+148
ArtTile_MMZ2_Goal:		equ ArtTile_MMZ_Atlas+420 ; 12 tiles after the door rails
ArtTile_TimePostHeads:		equ ArtTile_MMZ_Atlas+432
ArtTile_MMZ_Generator:		equ ArtTile_MMZ_Atlas+454
ArtTile_Bomb_MMZ:		equ ArtTile_MMZ_Atlas+477 ; 41 tiles before the morphing platform
ArtTile_MMZ_HVPlatform:		equ $478 ; existing shared eight-tile morphing platform
ArtTile_MMZ_Propeller:		equ $480 ; existing shared 49-tile propeller
ArtTile_MMZ2_TwinWalker:	equ ArtTile_MMZ_Propeller ; same window, MMZ2 only

; MMZ1 keeps CD terrain-animation slots, shifted past the reserved water tiles.
ArtTile_MMZ1_Present_Anim1:	equ $20D
ArtTile_MMZ1_Present_Anim2:	equ $215
ArtTile_MMZ1_Present_Anim3:	equ $21D
ArtTile_MMZ1_Present_Anim4:	equ $1FD
ArtTile_MMZ1_Present_Anim5:	equ $22D
ArtTile_MMZ1_GoodFuture_Anim1:	equ $226
ArtTile_MMZ1_GoodFuture_Anim2:	equ $22E
ArtTile_MMZ1_GoodFuture_Anim3:	equ $236
ArtTile_MMZ1_BadFuture_Anim1:	equ $238
ArtTile_MMZ1_BadFuture_Anim2:	equ $240
ArtTile_MMZ1_BadFuture_Anim3:	equ $248
ArtTile_MMZ1_BadFuture_Anim4:	equ $258

; MMZ2 keeps its complete terrain and original contiguous animation tail.
ArtTile_MMZ2_Present_Anim1:	equ $232
ArtTile_MMZ2_Present_Anim2:	equ $23A
ArtTile_MMZ2_Present_Anim3:	equ $242
ArtTile_MMZ2_Present_Anim4:	equ $252
ArtTile_MMZ2_Present_Anim5:	equ $256
ArtTile_MMZ2_Past_Anim1:		equ $24A
ArtTile_MMZ2_GoodFuture_Anim1:	equ $22E
ArtTile_MMZ2_GoodFuture_Anim2:	equ $236
ArtTile_MMZ2_GoodFuture_Anim3:	equ $23E
ArtTile_MMZ2_GoodFuture_Anim4:	equ $252
ArtTile_MMZ2_BadFuture_Anim1:	equ $245
ArtTile_MMZ2_BadFuture_Anim2:	equ $24D
ArtTile_MMZ2_BadFuture_Anim3:	equ $255
ArtTile_MMZ2_BadFuture_Anim4:	equ $265
ArtTile_MMZ2_BadFuture_Anim5:	equ $269

ArtTile_SMZ_Atlas:	equ $2B9 ; exclusive level machinery, 282 tiles
ArtTile_SMZ_Atlas_End:	equ $3D3
ArtTile_SMZ_ExitEggman:	equ ArtTile_SMZ_Atlas	; $90 tiles after the arena
ArtTile_SMZ_ExitButton:	equ ArtTile_SMZ_ExitEggman+$90
ArtTile_SMZ_ExitFloor:	equ ArtTile_SMZ_Atlas_End-16	; VanP frame 0
	if ArtTile_SMZ_ExitButton+8>ArtTile_SMZ_ExitFloor
		fatal "SMZ2 exit art overlaps the collapsing floor"
	endif
ArtTile_SMZ_Caterkiller:	equ $3D3 ; 16 tiles
; $3E3-$40C: horizontal Ballhog (42 tiles)
; $40D-$414: portable button (8 tiles)
ArtTile_SMZ_Floor:	equ $415 ; 8 tiles
; $41D-$442: shared MMZ spinner (38 tiles); $443-$44C free
ArtTile_SMZ_Swing:	equ $44D ; 36 tiles
ArtTile_SMZ_MovingBlock:	equ $471 ; 12 tiles, $47D-$486 free before Bomb
ArtTile_SMZ_Junction_Gap:	equ $4B0 ; twelve streamed tiles, below the wheel bank
ArtTile_SMZ_Smoke1:	equ $283 ; 12 streamed tiles immediately after SMZ1 terrain
ArtTile_SMZ_Smoke2:	equ ArtTile_SMZ_Smoke1+12 ; $28F-$29A
ArtTile_SMZ_Kemusi:	equ $4C5 ; 22 resident tiles; Act 2 has no smoke animation
; SMZ2 ambush/fight replaces the otherwise inactive atlas window here.
ArtTile_MechaSonic:	equ ArtTile_Eggman ; 39 streamed tiles; same boss workspace as the shared pod
ArtTile_MechaEffects:	equ ArtTile_MechaSonic+39 ; $417-$454, 62 resident jet/spark/laser tiles

; Resident LV0A enemy art; verified by import_palmtree_enemies.py.
; Pack the PP enemies so Anton ends at the shared Motobug smoke bank.
ArtTile_PP_Mosqui: equ ArtTile_BadnikSmoke-($46+$32+$2D+$3B+$15) ; 70 tiles
ArtTile_PP_PataBata: equ ArtTile_PP_Mosqui+$46 ; 50 tiles
ArtTile_PP_TagaTaga: equ ArtTile_PP_PataBata+$32 ; 45 tiles
ArtTile_PP_Tamabboh: equ ArtTile_PP_TagaTaga+$2D ; 59 tiles
ArtTile_Anton: equ ArtTile_PP_Tamabboh+$3B ; 21 body tiles
ArtTile_PP_End: equ ArtTile_Anton+$15
ArtTile_Propeller: equ ArtTile_BadnikSmoke+3 ; 49 tiles, after shared smoke
ArtTile_Propeller_End: equ ArtTile_Propeller+49
	if ArtTile_PP_Mosqui<$32B
		fatal "PP enemies overlap the level art reservation."
	endif
	if ArtTile_PP_End<>ArtTile_BadnikSmoke
		fatal "Anton must end at the shared smoke bank."
	endif
	if ArtTile_Propeller_End>ArtTile_Wheel
		fatal "PP propeller overlaps the wheel bank."
	endif
