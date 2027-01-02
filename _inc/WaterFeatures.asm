; ---------------------------------------------------------------------------

CheckLevelForWater:
		tst.b	(Water_flag).w
		bne.s	.init
		rts
.init:
		; Keep H-int disabled while the title card and initial tiles are loaded.
		; Vint_LevelLoad enables the water split during the first level VBlank.
		moveq	#0,d0
		move.w	(Current_ZoneAndAct).w,d0
		ror.b	#2,d0
		lsr.w	#5,d0			; (zone * ActsPerZone + act) * 2
		lea	WaterHeight(pc),a1
		move.w	(a1,d0.w),d1
		move.w	d1,(v_waterpos1).w
		move.w	d1,(v_waterpos2).w
		move.w	d1,(v_waterpos3).w
		lsr.w	#1,d0			; reuse word index for byte palette table
		move.b	WaterPaletteIDs(pc,d0.w),d0
		clr.w	(v_wtr_routine).w	; also clears adjacent f_wtr_state
		move.b	#1,(Water_flag).w
		move.w	#30,(v_air).w

.loadpalette:	move.b	(v_lamp_wtrstat).w,(f_wtr_state).w
		bra.w	PalLoad3_Water
; ---------------------------------------------------------------------------
GetWaterPaletteID:
		moveq	#0,d0
		move.w	(Current_ZoneAndAct).w,d0
		ror.b	#2,d0
		lsr.w	#6,d0			; zone * ActsPerZone + act
		move.b	WaterPaletteIDs(pc,d0.w),d0
		rts

; Keep this byte table within PC-indexed displacement range of both callers.
; Dry slots retain the previous HPZ fallback until explicitly configured.
WaterPaletteIDs:
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_GHZ4Water	; GHZ
		dc.b palid_LZWater, palid_LZWater, palid_LZWater, palid_SBZ3Water	; LZ
		dc.b palid_HPZWater, palid_CPZWater, palid_HPZWater, palid_HPZWater	; CPZ
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_HPZWater	; EHZ
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_HPZWater	; HPZ
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_HPZWater	; HTZ
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_HPZWater	; MTZ
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_HPZWater	; LV07
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_HPZWater	; SMZ
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_HPZWater	; LV09
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_HPZWater	; LV0A
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_HPZWater	; LV0B
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_HPZWater	; LV0C
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_HPZWater	; LV0D
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_HPZWater	; LV0E
		dc.b palid_HPZWater, palid_HPZWater, palid_HPZWater, palid_HPZWater	; LV0F
WaterPaletteIDs_End:
	if WaterPaletteIDs_End-WaterPaletteIDs<>LevelActCount
		fatal "Water palette IDs must cover every act"
	endif
		even
; ---------------------------------------------------------------------------
; Subroutine to move the water or oil surface sprites to where the screen is at
; (the closest match I could find to this subroutine in Sonic 1 is Obj1B_Action)
; ---------------------------------------------------------------------------

; =============== S U B	R O U T	I N E =======================================


ChangeWaterSurfacePos:
		tst.b	(Water_flag).w
		beq.s	.return
		move.w	(Camera_RAM).w,d1
		move.b	(v_jpadpress1).w,d0 ; is Start button pressed?
		or.b	(v_jpadpress2).w,d0 ; (either player)
		andi.b	#btnStart,d0
		bne.s	+
		btst	#0,(Timer_frames+1).w
		beq.s	+
		addi.w	#$20,d1
+		; match obj x-position to screen position
		move.w	d1,d0
		addi.w	#$60,d0
		move.w	d0,(v_watersurface1+obX).w
		addi.w	#$120,d1
		move.w	d1,(v_watersurface2+obX).w
.return:	rts
; End of function ChangeWaterSurfacePos


; =============== S U B	R O U T	I N E =======================================

; ---------------------------------------------------------------------------
; Subroutine to do special water effects
; ---------------------------------------------------------------------------
; LZWaterEffects:
WaterEffects:
		; No stale bits to clear in the usual (no active current) case.
		tst.b	(f_wtunnelmode).w
		beq.s	.water
		; Clear stale state for absent, hurt or dead players before the object pass.
		cmpi.b	#2,(v_player+obRoutine).w
		beq.s	+
		bclr	#0,(f_wtunnelmode).w
+
		cmpi.b	#2,(v_player2+obRoutine).w
		beq.s	+
		bclr	#1,(f_wtunnelmode).w
+
.water:
		tst.b	(Water_flag).w	; does level have water?
		beq.s	.return
		tst.b	(Deform_lock).w
		bne.s	.setheight
		cmpi.b	#6,(v_player+obRoutine).w	; is player dead?
		bcc.s	.setheight
		bsr.w	DynamicWaterHeight

.setheight:
		moveq	#0,d0
	;	cmpi.b	#aquatic_ruin_zone,(Current_Zone).w
	;	beq.s	+	; This is an example on how not to have oscillating water
		move.b	(v_oscillate+2).w,d0
		lsr.w	#1,d0
+
		add.w	(v_waterpos2).w,d0
		move.w	d0,(v_waterpos1).w
.return:	rts
; End of function WaterEffects

; =============== S U B R O U T I N E =======================================

; The level VBlank submits the camera, surface sprites and this split together.
; A lag VBlank keeps the previous split with the previous displayed frame.
WaterPalette_UpdateSplit:
		tst.b	(Water_flag).w
		beq.s	.return
		move.w	(v_waterpos1).w,d0
		sub.w	(v_scrposy_vdp).w,d0	; foreground scroll sent to the VDP
		sle	(f_wtr_state).w		; the whole screen is underwater
		ble.s	.no_split
		cmpi.w	#224-1,d0
		bcs.s	.store
.no_split:
		move.w	#224-1,d0
.store:
		move.b	d0,(v_hbla_line).w
		move.b	d0,(v_hbla_pal_line).w
.return:	rts
; End of function WaterPalette_UpdateSplit
; ===========================================================================
; ---------------------------------------------------------------------------
; Water settings cover every zone and act, including currently dry slots.
; Four entries per zone, in act 1-4 order. Enable flags before choosing heights.
; Nonzero enables water; initialization selects its usual 1-pixel/frame speed.
; ---------------------------------------------------------------------------
WaterFlags:
		dc.b 0, 0, 0, 1	; GHZ (act 4 platform/water test basin)
		dc.b 1, 1, 1, 1	; LZ
		dc.b 0, 1, 0, 0	; CPZ
		dc.b 0, 0, 0, 0	; EHZ
		dc.b 1, 1, 1, 1	; HPZ
		dc.b 0, 0, 0, 0	; HTZ
		dc.b 0, 0, 0, 0	; MTZ
		dc.b 0, 0, 0, 0	; LV07
		dc.b 0, 0, 0, 0	; SMZ
		dc.b 0, 0, 0, 0	; LV09
		dc.b 0, 0, 0, 0	; LV0A
		dc.b 0, 0, 0, 0	; LV0B
		dc.b 0, 0, 0, 0	; LV0C
		dc.b 0, 0, 0, 0	; LV0D
		dc.b 0, 0, 0, 0	; LV0E
		dc.b 0, 0, 0, 0	; LV0F
WaterFlags_End:
	if WaterFlags_End-WaterFlags<>LevelActCount
		fatal "Water flags must cover every act"
	endif
		even

WaterHeight:
		dc.w $600, $600, $600, $600	; GHZ (act 4 basin)
		dc.w $600, $328, $900, $228	; LZ
		dc.w $600, $710, $600, $600	; CPZ
		dc.w $600, $600, $600, $600	; EHZ
		dc.w $600, $328, $900, $228	; HPZ
		dc.w $600, $600, $600, $600	; HTZ
		dc.w $600, $600, $600, $600	; MTZ
		dc.w $600, $600, $600, $600	; LV07
		dc.w $600, $600, $600, $600	; SMZ
		dc.w $600, $600, $600, $600	; LV09
		dc.w $600, $600, $600, $600	; LV0A
		dc.w $600, $600, $600, $600	; LV0B
		dc.w $600, $600, $600, $600	; LV0C
		dc.w $600, $600, $600, $600	; LV0D
		dc.w $600, $600, $600, $600	; LV0E
		dc.w $600, $600, $600, $600	; LV0F
WaterHeight_End:
	if (WaterHeight_End-WaterHeight)/2<>LevelActCount
		fatal "Water heights must cover every act"
	endif
; ===========================================================================

; ---------------------------------------------------------------------------
; Per-level dynamic water routines
; ---------------------------------------------------------------------------

DynamicWaterHeight:
		move.w	(Current_ZoneAndAct).w,d0
		ror.b	#2,d0
		lsr.w	#5,d0
		lea	DynWater_Index(pc),a1
		move.w	(a1,d0.w),d0
		jsr	(a1,d0.w)
		moveq	#0,d1
		move.b	(Water_flag).w,d1
		move.w	(v_waterpos3).w,d0
		sub.w	(v_waterpos2).w,d0
		beq.s	.return
		bcc.s	.movewater
		neg.w	d1

.movewater:	add.w	d1,(v_waterpos2).w
.return:	rts
; End of function DynamicWaterHeight

; ---------------------------------------------------------------------------
; Four relative routine offsets per zone; dry slots can be enabled independently.
DynWater_Index:
		dc.w DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; GHZ
		dc.w DynWater_Debug-DynWater_Index, DynWater_LZ2-DynWater_Index, DynWater_LZ3-DynWater_Index, DynWater_LZ4-DynWater_Index	; LZ
		dc.w DynWater_Null-DynWater_Index, DynWater_CPZ2-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; CPZ
		dc.w DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; EHZ
		dc.w DynWater_Debug-DynWater_Index, DynWater_LZ2-DynWater_Index, DynWater_LZ3-DynWater_Index, DynWater_LZ4-DynWater_Index	; HPZ
		dc.w DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; HTZ
		dc.w DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; MTZ
		dc.w DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; LV07
		dc.w DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; SMZ
		dc.w DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; LV09
		dc.w DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; LV0A
		dc.w DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; LV0B
		dc.w DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; LV0C
		dc.w DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; LV0D
		dc.w DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; LV0E
		dc.w DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index, DynWater_Null-DynWater_Index	; LV0F
DynWater_Index_End:
	if (DynWater_Index_End-DynWater_Index)/2<>LevelActCount
		fatal "Dynamic water routines must cover every act"
	endif
; ---------------------------------------------------------------------------

DynWater_Null:
		rts

DynWater_Debug:						; This uses the 2nd controller to make the water level move up or down
		btst	#bitUp,(v_jpadhold2).w		; is UP being held by player 2?
		beq.s	.down				; no? check for down.
		tst.w	(v_waterpos3).w
		beq.s	.down
		subq.w	#1,(v_waterpos3).w

.down:
		btst	#bitDn,(v_jpadhold2).w		; is DOWN being held by player 2?
		beq.s	.return				; no? check for...
		cmpi.w	#$700,(v_waterpos3).w
		beq.s	.return				; we don't go any further down than this
		addq.w	#1,(v_waterpos3).w

.return:	rts	; ...Horizontal water? You wish lol
; ---------------------------------------------------------------------------

DynWater_CPZ2:
		cmpi.w	#$1DE0,(Camera_X_pos).w
		blo.s	.return
		move.w	#$510,(v_waterpos3).w
.return:
		rts

DynWater_LZ1:				; leftover from Sonic 1
		move.w	(Camera_RAM).w,d0
		move.b	(v_wtr_routine).w,d2
		bne.s	.routine2
		move.w	#$B8,d1			; water height
		cmpi.w	#$600,d0		; has screen reached next position?
		blo.s	.setwater		; if not, branch
		move.w	#$108,d1
		cmpi.w	#$200,(v_player+obY).w	; is Sonic above $200 y-axis?
		blo.s	.sonicishigh		; if yes, branch
		cmpi.w	#$C00,d0
		blo.s	.setwater
		move.w	#$318,d1
		cmpi.w	#$1080,d0
		blo.s	.setwater
		move.b	#$80,(f_switch+5).w
		move.w	#$5C8,d1
		cmpi.w	#$1380,d0
		blo.s	.setwater
		move.w	#$3A8,d1
		cmp.w	(v_waterpos2).w,d1	; has water reached last height?
		bne.s	.setwater		; if not, branch
		move.b	#1,(v_wtr_routine).w	; use second routine next

.setwater:	move.w	d1,(v_waterpos3).w
		rts
; ---------------------------------------------------------------------------

.sonicishigh:
		cmpi.w	#$C80,d0
		bcs.s	.setwater
		move.w	#$E8,d1
		cmpi.w	#$1500,d0
		bcs.s	.setwater
		move.w	#$108,d1
		move.w	d1,(v_waterpos3).w
		rts
; ---------------------------------------------------------------------------

.routine2:
		subq.b	#1,d2
		bne.s	.skip
		cmpi.w	#$2E0,(v_player+obY).w	; is Sonic above $2E0 y-axis?
		bcc.s	.skip			; if not, branch
		move.w	#$3A8,d1
		cmpi.w	#$1300,d0
		bcs.s	.setwater2
		move.w	#$108,d1
		move.b	#2,(v_wtr_routine).w

.setwater2:	move.w	d1,(v_waterpos3).w
.skip:		rts
; ---------------------------------------------------------------------------

DynWater_LZ2:
		move.w	(Camera_RAM).w,d0		; leftover from Sonic 1's LZ2
		move.w	#$328,d1
		cmpi.w	#$500,d0
		bcs.s	.setwater
		move.w	#$3C8,d1
		cmpi.w	#$B00,d0
		bcs.s	.setwater
		move.w	#$428,d1

.setwater:	move.w	d1,(v_waterpos3).w
		rts
; ---------------------------------------------------------------------------

DynWater_LZ3:	; Leftover from Sonic 1's LZ3
		move.w	(Camera_RAM).w,d0
		move.b	(v_wtr_routine).w,d2
		bne.s	.routine2

		move.w	#$900,d1
		cmpi.w	#$600,d0	; has screen reached position?
		bcs.s	.setwaterlz3	; if not, branch
		cmpi.w	#$3C0,(v_player+obY).w
		bcs.s	.setwaterlz3
		cmpi.w	#$600,(v_player+obY).w	; is Sonic in a y-axis range?
		bcc.s	.setwaterlz3		; if not, branch

		move.w	#$4C8,d1			; set new water height
	;	move.b	#$4B,(v_lvllayout+$80*2+6).w	; update level layout (leftover from Sonic 1. Functional, but Also... Invalid? If restored, we'd have to update a 2x2 grid of 4 chunks, not 1)
		move.b	#1,(v_wtr_routine).w
	;	move.w	#SndID_Rumbling,d0
	;	bsr.w	PlaySound_Special		; play sound $B7 (rumbling)

.setwaterlz3:	move.w	d1,(v_waterpos3).w
		move.w	d1,(v_waterpos2).w
		rts
; ---------------------------------------------------------------------------

.routine2:
		subq.b	#1,d2
		bne.s	.routine3
		move.w	#$4C8,d1
		cmpi.w	#$770,d0
		bcs.s	.setwater2
		move.w	#$308,d1
		cmpi.w	#$1400,d0
		bcs.s	.setwater2
		cmpi.w	#$508,(v_waterpos3).w
		beq.s	.sonicislow
		cmpi.w	#$600,(v_player+obY).w	; is Sonic below $600 y-axis?
		bcc.s	.sonicislow		; if yes, branch
		cmpi.w	#$280,(v_player+obY).w
		bcc.s	.setwater2

.sonicislow:
		move.w	#$508,d1
		move.w	d1,(v_waterpos2).w
		cmpi.w	#$1770,d0
		bcs.s	.setwater2
		move.b	#2,(v_wtr_routine).w

.setwater2:	move.w	d1,(v_waterpos3).w
		rts
; ---------------------------------------------------------------------------

.routine3:
		subq.b	#1,d2
		bne.s	.routine4
		move.w	#$508,d1
		cmpi.w	#$1860,d0
		bcs.s	.setwater3
		move.w	#$188,d1
		cmpi.w	#$1AF0,d0
		bcc.s	+
		cmp.w	(v_waterpos2).w,d1
		bne.s	.setwater3
+
		move.b	#3,(v_wtr_routine).w

.setwater3:	move.w	d1,(v_waterpos3).w
		rts
; ---------------------------------------------------------------------------

.routine4:
		subq.b	#1,d2
		bne.s	.routine5
		move.w	#$188,d1
		cmpi.w	#$1AF0,d0
		bcs.s	.setwater4
		move.w	#$900,d1
		cmpi.w	#$1BC0,d0
		bcs.s	.setwater4
		move.b	#4,(v_wtr_routine).w
		move.w	#$608,(v_waterpos3).w
		move.w	#$7C0,(v_waterpos2).w
		move.b	#1,(f_switch+8).w
		rts
; ---------------------------------------------------------------------------

.setwater4:
		move.w	d1,(v_waterpos3).w
		move.w	d1,(v_waterpos2).w
		rts
; ---------------------------------------------------------------------------

.routine5:
		cmpi.w	#$1E00,d0	; has screen passed final position?
		bcs.s	.dontset	; if not, branch
		move.w	#$128,(v_waterpos3).w
.dontset:	rts
; ---------------------------------------------------------------------------

DynWater_LZ4:
		move.w	#$228,d1			; Leftover from Sonic 1's SBZ3
		cmpi.w	#$F00,(Camera_RAM).w
		bcs.s	.setwater
		move.w	#$4C8,d1

.setwater:	move.w	d1,(v_waterpos3).w
		rts
; ---------------------------------------------------------------------------
; Wind tunnels subroutine
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


; Configurable environmental currents, based on the S1/S2 wind tunnels
; and S3&K HCZ_WaterTunnels. Data is shared by both actors, not the Water_flag:
; a dry level can use exactly the same mechanism for wind.
; The main player/sidekick calls this AFTER resolving logical input.
; a0 = player, d6.b = held logical input. Return d0.b = 1 if movement handled.
; d7/a4/a5/a6 are not used as local scratch (a4 is Tails' speed pointer).
; One position integration per frame; ordinary air collision and bounds still
; apply. Never steal a player owned by a scripted object.
wt_min_x = 0
wt_min_y = 2
wt_max_x = 4
wt_max_y = 6
wt_vel_x = 8
wt_vel_y = $A
wt_flags = $C
wt_size = $E
wt_steer_x = 0
wt_suction_down = 1
wt_suction_up = 2
wt_suction_right = wt_suction_down	; when Y is the dominant flow axis
wt_suction_left = wt_suction_up
wt_no_steer = 3
wt_switch_enable = 4	; require active channel
wt_switch_reverse = 5	; reverse vector while channel active
wt_switch_invert = 6	; active when channel bit 0 is clear
wt_steer_both = 7	; permit both axes (CD)
wt_switch_shift = 8	; bits 8-11 select one of 16 switch channels
wt_switch_mask = $F

WindTunnel_Player:
		moveq	#0,d5
		cmpa.w	#v_player,a0
		beq.s	.lookup
		moveq	#1,d5
.lookup:
		; Most levels have no regions. Bail before the interaction checks.
		bsr.w	WindTunnel_FindRegion	; moveq return already sets Z
		beq.w	.leave
		tst.b	d5
		beq.s	.primary
		tst.b	(f_wtunnelallow_p2).w
		bne.w	.leave
		bra.s	.check
.primary:
		tst.b	(f_playerctrl).w
		bne.w	.leave
.check:
		tst.w	(Debug_placement_mode).w
		bne.w	.leave
		tst.b	(f_lockctrl).w
		bne.w	.leave
		tst.b	obControl(a0)
		bne.w	.leave
		tst.b	stick_to_convex(a0)	; running disc or other attached movement
		bne.w	.leave
		tst.b	(f_wtunnelallow).w	; flapdoor is a shared physical gate
		bne.w	.leave
		cmpi.b	#CharacterID_Tails,character_id(a0)
		bne.s	.find
		tst.b	(Flying_carrying_Sonic_flag).w
		bne.w	.leave		; do not separate a carrying pair
.find:
		bset	d5,(f_wtunnelmode).w
		bclr	#status.player.on_object,obStatus(a0)
		beq.s	.detached
		jsr	(Player_GetStandingObject).l
		tst.l	code(a3)
		beq.s	.detached
		moveq	#status.npc.p1_standing,d0
		add.w	d5,d0
		bclr	d0,obStatus(a3)
		addq.w	#2,d0
		bclr	d0,obStatus(a3)
.detached:
		bset	#status.player.in_air,obStatus(a0)
		andi.b	#~((1<<status.player.pushing)|(1<<status.player.rolljumping))&$FF,obStatus(a0)
		bclr	#status_secondary.sliding,obStatusSecondary(a0)
		clr.b	double_jump_flag(a0)
		clr.b	jumping(a0)
		clr.b	flip_turned(a0)
		clr.b	flips_remaining(a0)
		clr.b	spindash_flag(a0)
		clr.w	spindash_counter(a0)
		clr.w	obAngle(a0)	; angle and adjacent player flip_angle
		clr.w	obInertia(a0)
		move.b	#AniIDSonAni_Float2,obAnim(a0)
		move.l	d4,obVelX(a0)	; resolved vector, including switch reversal
		move.w	wt_flags(a2),d3

		; S1-style suction acts across the dominant flow axis, within the
		; first 128 pixels from the upstream edge. Ties use the X axis.
		move.w	d3,d0
		andi.w	#(1<<wt_suction_down)|(1<<wt_suction_up),d0
		beq.w	.steer
		movem.w	obVelX(a0),d0-d1
		tst.w	d0
		bpl.s	+
		neg.w	d0
+
		tst.w	d1
		bpl.s	+
		neg.w	d1
+
		cmp.w	d1,d0		; unsigned magnitudes (also handles -$8000)
		blo.s	.vertical_suction
		tst.w	d0
		beq.s	.steer		; no upstream edge for zero flow
		move.w	obX(a0),d0
		tst.w	obVelX(a0)
		bmi.s	.from_right
		sub.w	wt_min_x(a2),d0
		bra.s	.horizontal_range
.from_right:
		neg.w	d0
		add.w	wt_max_x(a2),d0
		subq.w	#1,d0		; maximum bound is exclusive
.horizontal_range:
		cmpi.w	#$80,d0
		bhs.w	.steer
		btst	#wt_suction_up,d3
		bne.s	.suction_up
		addi.w	#$200,obVelY(a0)
		bra.w	.steer
.suction_up:
		subi.w	#$200,obVelY(a0)
		bra.w	.steer

.vertical_suction:
		move.w	obY(a0),d0
		tst.w	obVelY(a0)
		bmi.s	.from_bottom
		sub.w	wt_min_y(a2),d0
		bra.s	.vertical_range
.from_bottom:
		neg.w	d0
		add.w	wt_max_y(a2),d0
		subq.w	#1,d0
.vertical_range:
		cmpi.w	#$80,d0
		bhs.w	.steer
		btst	#wt_suction_left,d3
		bne.s	.suction_left
		addi.w	#$200,obVelX(a0)
		bra.w	.steer
.suction_left:
		subi.w	#$200,obVelX(a0)
.steer:
		btst	#wt_no_steer,d3
		bne.s	.move
		btst	#wt_steer_both,d3
		bne.s	.steer_y
		btst	#wt_steer_x,d3
		bne.s	.steer_x
.steer_y:
		btst	#bitUp,d6
		beq.s	+
		; Up cannot steer out through a tunnel roof. A vertical flow
		; or suction still owns its full authored exit velocity.
		move.w	obY(a0),d0
		cmp.w	wt_min_y(a2),d0
		bls.s	+
		subi.w	#$100,obVelY(a0)
+
		btst	#bitDn,d6
		beq.s	+
		addi.w	#$100,obVelY(a0)
+
		btst	#wt_steer_both,d3
		beq.s	.move
.steer_x:
		btst	#bitL,d6
		beq.s	+
		subi.w	#$100,obVelX(a0)
+
		btst	#bitR,d6
		beq.s	.move
		addi.w	#$100,obVelX(a0)
.move:
		jsr	(Player_LevelBound).l
		cmpi.b	#2,obRoutine(a0)
		bne.s	.interrupted
		; Face the actual horizontal movement after steering and bounds.
		; A purely vertical current preserves the previous facing.
		tst.w	obVelX(a0)
		beq.s	.integrate
		bmi.s	.face_left
		bclr	#status.player.x_flip,obStatus(a0)
		bra.s	.integrate
.face_left:
		bset	#status.player.x_flip,obStatus(a0)
.integrate:
		jsr	(ObjectMove).l	; integrate signed 8.8 into 16.16 exactly once
		cmpi.b	#CharacterID_Tails,character_id(a0)
		beq.s	.tails_collision
		jsr	(Sonic_DoLevelCollision).l
		moveq	#1,d0
		rts
.tails_collision:
		jsr	(Tails_DoLevelCollision).l
		moveq	#1,d0
		rts
.interrupted:
		; Level bounds can kill an actor. Do not resume ordinary movement.
		cmpa.w	#v_player,a0
		beq.s	+
		bclr	#1,(f_wtunnelmode).w
		moveq	#1,d0
		rts
+
		bclr	#0,(f_wtunnelmode).w
		moveq	#1,d0
		rts

.leave:
		bclr	d5,(f_wtunnelmode).w
		beq.s	.inactive
		tst.b	obControl(a0)
		bne.s	.inactive
		tst.b	d5
		bne.s	+
		tst.b	(f_playerctrl).w
		bne.s	.inactive
+
		tst.b	(f_lockctrl).w
		bne.s	.inactive
		tst.w	(Debug_placement_mode).w
		bne.s	.inactive
		cmpi.b	#AniIDSonAni_Float2,obAnim(a0)
		bne.s	.inactive
		move.b	#AniIDSonAni_Walk,obAnim(a0)
		btst	#status.player.rolling,obStatus(a0)
		beq.s	.inactive
		move.b	#AniIDSonAni_Roll,obAnim(a0)
.inactive:
		moveq	#0,d0
		rts

; a0 = actor (or bubble), a2 = matching record, d4.l = resolved XY
; velocity on success, d0.b = 1/0. First ENABLED matching region wins.
; Min inclusive / max exclusive. d5/d6 preserved for either player.
; Switches and bubbles share the same lookup; no writable region copies.
WindTunnel_FindRegion:
		move.w	(Current_ZoneAndAct).w,d0
		ror.b	#2,d0
		lsr.w	#5,d0
		cmpi.w	#LevelActCount*2,d0
		bhs.w	.none
		lea	WindTunnel_Index(pc),a2
		move.w	(a2,d0.w),d0
		adda.w	d0,a2
		move.w	(a2)+,d1
		beq.s	.none
		subq.w	#1,d1
		move.w	obX(a0),d2
		move.w	obY(a0),d3
.loop:
		cmp.w	wt_min_x(a2),d2
		blo.s	.next
		cmp.w	wt_max_x(a2),d2
		bhs.s	.next
		cmp.w	wt_min_y(a2),d3
		blo.s	.next
		cmp.w	wt_max_y(a2),d3
		bhs.s	.next
		; Ordinary currents never read the switch array.
		move.w	wt_flags(a2),d0
		move.w	d0,d4
		andi.w	#(1<<wt_switch_enable)|(1<<wt_switch_reverse),d4
		beq.s	.vector
		; Channel is already in the high byte of the big-endian flags word.
		moveq	#wt_switch_mask,d4
		and.b	wt_flags(a2),d4
		lea	(f_switch).w,a1
		move.b	(a1,d4.w),d4
		btst	#wt_switch_invert,d0
		beq.s	+
		not.b	d4
+
		btst	#0,d4		; engine's ordinary switch channel state
		beq.s	.inactive_switch
		btst	#wt_switch_reverse,d0
		bne.s	.reverse
.vector:
		move.l	wt_vel_x(a2),d4
		moveq	#1,d0
		rts
.inactive_switch:
		btst	#wt_switch_enable,d0
		beq.s	.vector		; reversal only: use the original vector
.next:
		lea	wt_size(a2),a2
		dbf	d1,.loop
.none:
		moveq	#0,d0
		rts
.reverse:
		move.l	wt_vel_x(a2),d4
		neg.w	d4
		swap	d4
		neg.w	d4
		swap	d4
		moveq	#1,d0
		rts


; Do not enable the historical S1 filler coordinates in a different layout.
; Enable either fixture while developing/validating a level, then replace
; its data with actual authored bounds. Defaults deliberately change no levels.
WindTunnel_TestBasin = 0
WindTunnel_LegacyLZ = 0
; Table covers every level/act, like WaterFlags and DynWater_Index.
WindTunnel_Index:
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index
	if WindTunnel_TestBasin
		dc.w WindTunnel_BasinTest-WindTunnel_Index
	else
		dc.w WindTunnel_Empty-WindTunnel_Index
	endif	; GHZ
	if WindTunnel_LegacyLZ
		dc.w WindTunnel_LZ1-WindTunnel_Index, WindTunnel_LZ2-WindTunnel_Index, WindTunnel_LZ3-WindTunnel_Index, WindTunnel_LZ4-WindTunnel_Index
	else
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index
	endif	; LZ
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; CPZ
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; EHZ
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; HPZ
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; HTZ
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; MTZ
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; LV07
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; SMZ
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; LV09
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; LV0A
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; LV0B
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; LV0C
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; LV0D
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; LV0E
		dc.w WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index, WindTunnel_Empty-WindTunnel_Index	; LV0F
WindTunnel_Index_End:
	if (WindTunnel_Index_End-WindTunnel_Index)/2<>LevelActCount
		fatal "Wind tunnel index must cover every act"
	endif
WindTunnel_Empty:
		dc.w 0
	; Region: min X, min Y, max X, max Y, signed 8.8 X/Y, flags.
	; GHZ4 development fixture at its $80,$5AE player start.
	; Test eastward flow then upward flow with fractional rightward drift and X steering.
	if WindTunnel_TestBasin
WindTunnel_BasinTest:
		dc.w 2
		dc.w $60,$560,$120,$600,$400,0,0
		dc.w $120,$4E0,$180,$600,$80,-$400,1<<wt_steer_x
	endif
	if WindTunnel_LegacyLZ
WindTunnel_LZ1:
		dc.w 2
		dc.w $A80,$300,$C10,$380,$400,0,1<<wt_suction_down
		dc.w $F80,$100,$1410,$180,$400,0,1<<wt_suction_down
WindTunnel_LZ2:
		dc.w 1
		dc.w $460,$400,$710,$480,$400,0,1<<wt_suction_up
WindTunnel_LZ3:
		dc.w 1
		dc.w $A20,$600,$1610,$6E0,$400,0,1<<wt_suction_down
WindTunnel_LZ4:
		dc.w 1
		dc.w $C80,$600,$13D0,$680,$400,0,1<<wt_suction_down
	endif
		even
; ---------------------------------------------------------------------------
; Labyrinth Zone water slide subroutine
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


WaterSlides:
		lea	(v_player).w,a1
		btst	#1,obStatus(a1)	; is Sonic jumping?
		bne.s	.character_in_air	; if not, branch
		move.w	obY(a1),d0
		andi.w	#$700,d0
		move.b	obX(a1),d1
		andi.w	#$7F,d1
		add.w	d1,d0
		jsr	(Layout_Read).l
		lea	Slide_Chunks_End(pc),a2
		moveq	#(Slide_Chunks_End-Slide_Chunks)/2-1,d1

.loop:
		cmp.w	-(a2),d0
		dbeq	d1,.loop
		beq.s	Slide_Move

.character_in_air:
		tst.b	(f_slidemode).w
		beq.s	.return
		move.b	#5,move_lock(a1)
		clr.b	(f_slidemode).w
.return:	rts
; ---------------------------------------------------------------------------

Slide_Move:
loc_441A:
		bclr	#0,obStatus(a1)
		move.b	Slide_Speeds(pc,d1.w),d0
		move.b	d0,obInertia(a1)
		bpl.s	loc_4430
		bset	#0,obStatus(a1)

loc_4430:
		clr.b	obInertia+1(a1)
		move.b	#$1B,obAnim(a1)		; use Sonic's "sliding" animation
		move.b	#1,(f_slidemode).w	; set water slide flag
		move.b	(Vint_runcount+3).w,d0
		andi.b	#$1F,d0
		bne.s	WaterSlides.return
		move.w	#SoundID_None,d0
		jmp	(PlaySound_Special).l	; play water sound
; End of function WaterSlides

; ---------------------------------------------------------------------------
Slide_Speeds:	dc.b 10, -11, 10, -10, -11, -12, 11
		even
Slide_Chunks:	dc.w 2, 7, 3, $4C, $4B, 8, 4
Slide_Chunks_End:
		even
