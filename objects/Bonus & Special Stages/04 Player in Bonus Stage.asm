; ---------------------------------------------------------------------------
; Object 04 - Player in Bonus Stage
; ---------------------------------------------------------------------------

BonusPlayer:
		tst.w	(Debug_placement_mode).w	; is debug mode being used?
		beq.s	BonusPlayer_Normal			; if not, branch
		jsr	(DebugMode).l		; move before publishing this frame's camera
		bra.w	S1SS_FixCamera
; ===========================================================================

BonusPlayer_Normal:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	BonusPlayer_Index(pc,d0.w),d1
		jmp	BonusPlayer_Index(pc,d1.w)
; ===========================================================================
BonusPlayer_Index:
		dc.w BonusPlayer_Main-BonusPlayer_Index
		dc.w BonusPlayer_ChkDebug-BonusPlayer_Index
		dc.w BonusPlayer_ExitStage-BonusPlayer_Index
ost_ss_item		= objoff_38					; item id Sonic is touching
ost_ss_ghost		= objoff_39					; status of ghost blocks - 0 = ghost; 1 = passed; 2 = solid
ost_ss_item_address	= objoff_3A					; RAM address of item in layout Sonic is touching
ost_ss_updown_time	= objoff_3E					; time until UP/DOWN can be triggered again
ost_ss_r_time		= objoff_3F					; time until R can be triggered again
; ===========================================================================

BonusPlayer_Main:	; Routine 0
		addq.b	#2,obRoutine(a0)
		move.b	#$E,obHeight(a0)
		move.b	#7,obWidth(a0)
		move.l	#Map_Sonic,obMap(a0)
		move.b	#Map_Sonic_height,height_pixels(a0)
		move.b	#Map_Sonic_width,width_pixels(a0)
		move.w	#make_art_tile(ArtTile_Sonic,0,0),obGfx(a0)
		move.b	#4,obRender(a0)
		move.w	#$100,obPriority(a0)
		clr.b	(Sonic_LastLoadedDPLC).w
		clr.b	(Tails_LastLoadedDPLC).w
		clr.b	(TailsTails_LastLoadedDPLC).w
		cmpi.w	#PlayerMode_Tails,(Player_mode).w
		bne.s	.player_ready
		move.b	#CharacterID_Tails,character_id(a0)
		move.l	#Map_Tails,obMap(a0)
		move.b	#Map_Tails_height,height_pixels(a0)
		move.b	#Map_Tails_width,width_pixels(a0)
		move.w	#make_art_tile(ArtTile_Tails,1,0),obGfx(a0)	; line 2 shares the normal orange ramp
		move.l	#TailsTails,(v_player2tails).w
		move.w	a0,(v_player2tails+obParent).w
		move.b	#-1,(v_player2tails+objoff_38).w
.player_ready:
		move.b	(S1SS_EntryShield).l,obStatusSecondary(a0)
		btst	#obStatusSecondary_hasShield,obStatusSecondary(a0)
		beq.s	.no_shield
		movea.l	a0,a2
		jsr	(Shield_CreateEffect).l
.no_shield:
		move.b	#2,obAnim(a0)
		bset	#2,obStatus(a0)
		bset	#1,obStatus(a0)

BonusPlayer_ChkDebug:	; Routine 2
		tst.b	(Debug_mode_flag).w		; is debug mode	cheat enabled?
		beq.s	.no_debug			; if not, branch
		btst	#bitB,(v_jpadpress1).w		; is button B pressed?
		beq.s	.no_debug			; if not, branch
		clr.w	(v_sscontrol_count).l	; Debug can reposition the player without collision
		jmp	(Debug_Begin).l		; common placement/frame-cycle entry

.no_debug:
		sf.b	ost_ss_item(a0)
		clr.w	(v_sscontact_count).l	; new frame: no stale collision callbacks
		moveq	#0,d0
		move.b	obStatus(a0),d0
		andi.w	#2,d0				; read air bit of status (d0 = 0 or 2)
		move.w	BonusPlayer_Modes(pc,d0.w),d1
		jsr	BonusPlayer_Modes(pc,d1.w)
		bsr.w	S1SS_AttractRings
		bsr.w	LoadSpecialStagePlayerPLC
		lea	(v_spritequeue).w,a1
		adda.w	obPriority(a0),a1
		move.w	(a1),d0
		addq.b	#2,d0
		bmi.s	.return
		move.w	d0,(a1)
		move.w	a0,(a1,d0.w)
.return:	rts
; ===========================================================================
BonusPlayer_Modes:
		dc.w BonusPlayer_OnWall-BonusPlayer_Modes
		dc.w BonusPlayer_InAir-BonusPlayer_Modes
; ===========================================================================

BonusPlayer_OnWall:
		clr.b	double_jump_flag(a0)
		clr.b	jumping(a0)
		bclr	#7,obStatus(a0)		; clear "Sonic has jumped" flag
		bsr.w	BonusPlayer_Jump
		bsr.s	BonusPlayer_Move
		bsr.w	BonusPlayer_Fall
		clr.w	-(sp)				; no active aerial Insta-Shield
		bra.s	BonusPlayer_Display
; ===========================================================================

BonusPlayer_InAir:
		bsr.w	S1SS_ShieldMoves
		jsr	(Player_InstaShieldActive).l
		scs	d0
		move.b	d0,-(sp)			; preserve the active window across a landing
		bsr.w	BonusPlayer_JumpHeight
		bsr.s	BonusPlayer_Move
		bsr.w	BonusPlayer_Fall

BonusPlayer_Display:
		bsr.w	SSS_ChkItems
		move.l	obVelX(a0),-(sp)		; Fall already validated this velocity
		bsr.w	S1SS_DispatchContacts	; process all unique interactive body contacts
		tst.b	4(sp)
		beq.s	.no_insta
		bsr.w	S1SS_InstaInteract		; after ordinary contact, before validating a bounce
.no_insta:
		move.l	(sp)+,d0
		addq.l	#2,sp
		cmp.l	obVelX(a0),d0
		bne.w	SSS_MoveAfterBumper		; a new bounce must be checked before it moves Sonic
		; Update position
		movem.w	obVelX(a0),d0/d2			; load xy speed
		lsl.l	#8,d0					; shift velocity to line up with the middle 16 bits of the 32-bit position
		lsl.l	#8,d2					; shift velocity to line up with the middle 16 bits of the 32-bit position
		add.l	d0,obX(a0)				; add to x-axis position ; note this affects the subpixel position x_sub(a0) = 2+x_pos(a0)
		add.l	d2,obY(a0)				; add to y-axis position ; note this affects the subpixel position y_sub(a0) = 2+y_pos(a0)
.update_camera:
		move.w	(v_sscontrol_count).l,d0
		beq.s	.camera
		bsr.w	S1SS_ReleaseControlContacts
.camera:
		bsr.w	S1SS_FixCamera		; centre camera on Sonic
		move.w	(v_ssangle).l,d0
		add.w	(v_ssrotate).l,d0	; add rotation speed to angle
		move.w	d0,(v_ssangle).l	; update angle
		bra.w	SpecialStagePlayer_Animate

; ---------------------------------------------------------------------------
; Subroutine to move Sonic by pressing left/right
; ---------------------------------------------------------------------------

BonusPlayer_Move:
		btst	#bitL,(v_jpadholdlogical).w	; is left being pressed?
		beq.s	.not_left		; if not, branch
		bsr.w	BonusPlayer_MoveLeft

.not_left:
		btst	#bitR,(v_jpadholdlogical).w	; is right being pressed?
		beq.s	.not_right		; if not, branch
		bsr.w	BonusPlayer_MoveRight

.not_right:
		move.b	(v_jpadholdlogical).w,d0
		andi.b	#btnL+btnR,d0		; is left or right being pressed?
		bne.s	SSS_UpdatePos		; if yes, branch
		move.w	obInertia(a0),d0	; get inertia
		beq.s	SSS_UpdatePos		; branch if 0
		bmi.s	.inertia_neg		; branch if negative
		subi.w	#12,d0			; subtract 12
		bcc.s	.update_inertia		; branch if positive (after subtraction)
		clr.w	d0			; set to 0 if negative (after subtraction)

.update_inertia:
		move.w	d0,obInertia(a0)	; set new inertia
		bra.s	SSS_UpdatePos
; ===========================================================================

.inertia_neg:
		addi.w	#12,d0			; add 12 to inertia
		bcc.s	.update_inertia2	; branch if negative
		clr.w	d0			; set to 0 if positive (after addition)

.update_inertia2:
		move.w	d0,obInertia(a0)	; set new inertia

SSS_UpdatePos:
		move.b	(v_ssangle).l,d0	; get stage angle
		addi.b	#$20,d0			; rotate angle 45 degrees (for wall/floor/ceiling detection)
		andi.b	#$C0,d0			; read only bits 7 and 6
		neg.b	d0
		jsr	(CalcSine).l		; convert to sine/cosine
		muls.w	obInertia(a0),d1
		add.l	d1,obX(a0)		; add (inertia*cosine) to x pos
		muls.w	obInertia(a0),d0
		add.l	d0,obY(a0)		; add (inertia*sine) to y pos
		movem.l	d0-d1,-(sp)		; save values to stack
		move.l	obY(a0),d2
		move.l	obX(a0),d3
		bsr.w	SSS_FindWall		; detect nearby walls
		beq.s	.no_collide		; branch if none found
		movem.l	(sp)+,d0-d1		; restore values from stack
		sub.l	d1,obX(a0)		; cancel position updates
		sub.l	d0,obY(a0)
		clr.w	obInertia(a0)		; stop sonic
		rts
; ===========================================================================

.no_collide:
		movem.l	(sp)+,d0-d1		; restore values from stack
		rts
; End of function BonusPlayer_Move


; ||||||||||||||| S U B	R O U T	I N E |||||||||||||||||||||||||||||||||||||||


BonusPlayer_MoveLeft:
		bset	#0,obStatus(a0)
		move.w	obInertia(a0),d0	; get inertia
		beq.s	.inertia_0		; branch if 0
		bpl.s	.inertia_positive	; branch if positive (moving right)

.inertia_0:
		subi.w	#12,d0			; subtract 12 from inertia
		cmpi.w	#-$800,d0
		bgt.s	.update_inertia
		move.w	#-$800,d0		; set minimum inertia

.update_inertia:
		move.w	d0,obInertia(a0)
		rts
; ===========================================================================

.inertia_positive:
		subi.w	#$40,d0
		move.w	d0,obInertia(a0)
		rts
; End of function BonusPlayer_MoveLeft

; ||||||||||||||| S U B	R O U T	I N E |||||||||||||||||||||||||||||||||||||||


BonusPlayer_MoveRight:
		bclr	#0,obStatus(a0)
		move.w	obInertia(a0),d0	; get inertia
		bmi.s	.inertia_neg		; branch if negative (moving left)
		addi.w	#12,d0			; add 12 to inertia
		cmpi.w	#$800,d0
		blt.s	.update_inertia
		move.w	#$800,d0		; set maximum inertia

.update_inertia:
		move.w	d0,obInertia(a0)
		rts
; ===========================================================================

.inertia_neg:
		addi.w	#$40,d0
		move.w	d0,obInertia(a0)
.return:	rts
; End of function BonusPlayer_MoveRight

; ||||||||||||||| S U B	R O U T	I N E |||||||||||||||||||||||||||||||||||||||


BonusPlayer_Jump:
		move.b	(v_jpadpresslogical).w,d0
		andi.b	#btnABC,d0		; is A, B or C pressed?
		beq.s	BonusPlayer_MoveRight.return	; if not, branch
		move.b	(v_ssangle).l,d0
		neg.b	d0
		subi.b	#$40,d0
		jsr	(CalcSine).l
		muls.w	#$680,d1
		asr.l	#8,d1
		move.w	d1,obVelX(a0)
		muls.w	#$680,d0
		asr.l	#8,d0
		move.w	d0,obVelY(a0)
		bset	#1,obStatus(a0)
		bset	#7,obStatus(a0)		; set "Sonic has jumped" flag
		move.b	#1,jumping(a0)
		clr.b	double_jump_flag(a0)
		move.w	#SndID_Jump,d0
		jmp	(PlaySound_Special).l	; play jumping sound
; End of function BonusPlayer_Jump

; ===========================================================================
; ---------------------------------------------------------------------------
; Subroutine to limit Sonic's upward vertical speed
; ---------------------------------------------------------------------------

; ||||||||||||||| S U B	R O U T	I N E |||||||||||||||||||||||||||||||||||||||

BonusPlayer_JumpHeight:
		move.b	(v_jpadholdlogical).w,d0	; is the jump button up?
		andi.b	#btnABC,d0
		bne.s	.return			; if not, branch to return
		btst	#7,obStatus(a0)		; did Sonic jump or is he just falling or hit by a bumper?
		beq.s	.return			; if not, branch to return
		move.b	(v_ssangle).l,d0	; get SS angle
		neg.b	d0
		subi.b	#$40,d0
		jsr	(CalcSine).l
		move.w	obVelY(a0),d2		; get Y speed
		muls.w	d2,d0			; multiply Y speed by sin
		asr.l	#8,d0			; find the new Y speed
		move.w	obVelX(a0),d2		; get X speed
		muls.w	d2,d1			; multiply X speed by cos
		asr.l	#8,d1			; find the new X speed
		add.w	d0,d1			; combine the two speeds
		cmpi.w	#$400,d1		; compare the combined speed with the jump release speed
		ble.s	.return			; if it's less, branch to return
		move.b	(v_ssangle).l,d0
		neg.b	d0
		subi.b	#$40,d0
		jsr	(CalcSine).l
		muls.w	#$400,d1
		asr.l	#8,d1
		move.w	d1,obVelX(a0)
		muls.w	#$400,d0
		asr.l	#8,d0
		move.w	d0,obVelY(a0)		; set the speed to the jump release speed
		bclr	#7,obStatus(a0)		; clear "Sonic has jumped" flag
.return:	rts
; ---------------------------------------------------------------------------
; Subroutine to	fix the	camera on Sonic's position (special stage)
; ---------------------------------------------------------------------------

S1SS_FixCamera:
		move.w	obY(a0),d2
		move.w	obX(a0),d3
		move.w	(Camera_X_pos).w,d0
		subi.w	#160,d3
		bcs.s	.ignore_x		; branch if Sonic is within 160px of left edge
		sub.w	d3,d0
		sub.w	d0,(Camera_X_pos).w	; fix camera 160px (half screen) left of Sonic

.ignore_x:
		move.w	(Camera_Y_pos).w,d0
		subi.w	#112,d2
		bcs.s	.ignore_y		; branch if Sonic is within 112px of top edge
		sub.w	d2,d0
		sub.w	d0,(Camera_Y_pos).w	; fix camera 112px (half screen) above Sonic

.ignore_y:
		move.w	(Camera_X_pos).w,d0
		subi.w	#Object_Load_XBehind,d0
		andi.w	#Object_Load_CoarseMask,d0
		move.w	d0,(Camera_X_pos_coarse_back).w	; lifetime checks for Debug-placed SSTs
		move.w	(Camera_X_pos).w,(Camera_X_pos_copy).w
		move.w	(Camera_Y_pos).w,(Camera_Y_pos_copy).w
		rts
; End of function S1SS_FixCamera

; ===========================================================================

BonusPlayer_ExitStage:
		addi.w	#$40,(v_ssrotate).l		; increase stage rotation
		cmpi.w	#$1800,(v_ssrotate).l		; check if it's up to $1800
		blt.s	.not1800			; if not, branch
		move.w	#Level,(v_gamemode).w

.not1800:
		move.w	(v_ssangle).l,d0
		add.w	(v_ssrotate).l,d0
		move.w	d0,(v_ssangle).l
		bsr.w	SpecialStagePlayer_Animate
		bsr.w	LoadSpecialStagePlayerPLC
		bsr.s	S1SS_FixCamera
		lea	(v_spritequeue).w,a1
		adda.w	obPriority(a0),a1
		move.w	(a1),d0
		addq.b	#2,d0
		bmi.s	.return
		move.w	d0,(a1)
		move.w	a0,(a1,d0.w)
.return:	rts
; ===========================================================================

BonusPlayer_Fall:
		moveq	#0,d6				; bit8 marks contact; low byte is its outward normal
		move.l	obY(a0),d2
		move.l	obX(a0),d3
		move.b	(v_ssangle).l,d0
		jsr	(CalcSine).l
		move.w	obVelX(a0),d4
		ext.l	d4
		asl.l	#8,d4
		muls.w	#$2A,d0
		add.l	d4,d0
		move.w	obVelY(a0),d4
		ext.l	d4
		asl.l	#8,d4
		muls.w	#$2A,d1
		add.l	d4,d1
		; The final move uses 8.8 velocities. Test that exact rounded delta,
		; especially when a negative fractional step is beside a cell boundary.
		andi.l	#$FFFFFF00,d0
		andi.l	#$FFFFFF00,d1
		add.l	d0,d3
		bsr.w	SSS_FindWall
		beq.s	SSS_Fall_NoWall
		sub.l	d0,d3
		tst.l	d0
		beq.s	.x_normal
		bmi.s	.x_negative
		move.w	#$180,d6			; right-hand face: bounce left
		bra.s	.x_normal
.x_negative:
		move.w	#$100,d6			; left-hand face: bounce right
.x_normal:
		moveq	#0,d0
		bclr	#1,obStatus(a0)
		add.l	d1,d2
		bsr.w	SSS_FindWall
		beq.s	SSS_Fall_NoFloor
		bra.s	SSS_Fall_YContact
; ===========================================================================

SSS_Fall_NoWall:
		add.l	d1,d2
		bsr.w	SSS_FindWall
		beq.s	SSS_Fall_Air
SSS_Fall_YContact:
		sub.l	d1,d2
		tst.l	d1
		beq.s	.y_normal
		bmi.s	.y_negative
		move.w	#$1C0,d6			; lower face: bounce up
		bra.s	.y_normal
.y_negative:
		move.w	#$140,d6			; upper face: bounce down
.y_normal:
		moveq	#0,d1
		bclr	#1,obStatus(a0)

SSS_Fall_NoFloor:
		asr.l	#8,d0
		asr.l	#8,d1
		move.w	d0,obVelX(a0)
		move.w	d1,obVelY(a0)
		bra.w	S1SS_ShieldLanding
; ===========================================================================

SSS_Fall_Air:
		asr.l	#8,d0
		asr.l	#8,d1
		move.w	d0,obVelX(a0)
		move.w	d1,obVelY(a0)
		bset	#1,obStatus(a0)
		rts
; End of function BonusPlayer_Fall

; ---------------------------------------------------------------------------
; Precise solid-cell query for the rolling player. A 20x20 AABB can span
; at most two 24px cells on either axis; unlike the old unconditional 2x2
; probe, a player centered in a one-cell tunnel samples only that cell.
;
; d2/d3 = Y/X in 16.16; preserved, as are d0/d1/d6/d7/a0/a2.
; d5 = 0 / -1 and Z = clear / blocked; d4/a1 are scratch.
; Cell (c,r) is centered at (24*c-20,24*r-68). Add 32/80 to move
; from player coordinates to the grid's top-left origin.
; Upper bounds are exclusive: at an exact pixel use right-1, otherwise
; right. This retains subpixel precision without four DIVU/MULU operations.
; Solid walls never write the interaction record. Only eligible item cells
; are accumulated, in probe order, for a separate post-movement dispatch.
; ---------------------------------------------------------------------------

SSS_FindWall:
		movem.l	d6-d7/a2,-(sp)
		lea	(BS_ColLUT).l,a2
		swap	d3
		move.w	d3,d4
		swap	d3
		addi.w	#32-S1SS_BodyRadius,d4
		cmpi.w	#S1SS_LayoutStride*S1SS_CellSize-2*S1SS_BodyRadius,d4
		bhs.w	.outside
		move.w	d4,d5
		addi.w	#2*S1SS_BodyRadius-1,d5
		tst.w	d3			; fractional X extends the inclusive last pixel
		beq.s	.x_integer
		addq.w	#1,d5
.x_integer:
		moveq	#0,d6
		move.b	(a2,d4.w),d6		; first column
		cmp.b	(a2,d5.w),d6
		beq.s	.x_ready
		bset	#8,d6			; also spans the adjacent column
.x_ready:
		swap	d2
		move.w	d2,d4
		swap	d2
		addi.w	#80-S1SS_BodyRadius,d4
		; RAM holds 96 full padded rows; the remaining tail is not a row.
		cmpi.w	#96*S1SS_CellSize-2*S1SS_BodyRadius,d4
		bhs.s	.outside
		move.w	d4,d5
		addi.w	#2*S1SS_BodyRadius-1,d5
		tst.w	d2
		beq.s	.y_integer
		addq.w	#1,d5
.y_integer:
		moveq	#0,d7
		move.b	(a2,d4.w),d7		; first row
		cmp.b	(a2,d5.w),d7
		beq.s	.y_ready
		bset	#8,d7			; also spans the adjacent row
.y_ready:
		move.w	d7,d4
		andi.w	#$7F,d4
		lsl.w	#7,d4
		move.w	d6,d5
		andi.w	#$7F,d5
		add.w	d5,d4
		lea	(v_ssbuffer1+1).l,a1
		adda.w	d4,a1			; callbacks use the address AFTER the cell
		moveq	#0,d5
		bsr.s	.row
		btst	#8,d7
		beq.s	.done
		lea	S1SS_LayoutStride(a1),a1
		bsr.s	.row
.done:
		movem.l	(sp)+,d6-d7/a2
		tst.b	d5
		rts
.outside:
		moveq	#-1,d5			; never read beyond the padded layout
		bra.s	.done

.row:
		move.b	-1(a1),d4
		bsr.s	SSS_FindWall_Chk
		btst	#8,d6
		beq.s	.return
		addq.w	#1,a1
		move.b	-1(a1),d4
		bsr.s	SSS_FindWall_Chk
		subq.w	#1,a1			; retain the first column for the next row
.return:	rts

SSS_FindWall_Chk:
		beq.s	.pass			; blank
		cmpi.b	#S1SS_CyanItem,d4
		beq.s	.pass
		cmpi.b	#$28,d4			; 1UP
		beq.s	.pass
		cmpi.b	#S1SS_RingItem,d4
		bcs.s	.solid
		cmpi.b	#S1SS_GhostItem,d4
		beq.s	.ghost
		cmpi.b	#$4B,d4
		bcs.s	.pass			; rings, emeralds and sparkle cells
		cmpi.b	#-1,d4
		beq.s	.pass			; magnetic ring reservation
		moveq	#-1,d5			; glass flashes remain solid
		rts
.ghost:
		tst.b	(v_ssghost_solid).l
		beq.s	.pass
		moveq	#-1,d5
.pass:	rts
.solid:
		moveq	#-1,d5
		cmpi.b	#$25,d4
		beq.s	.record			; bumper
		cmpi.b	#$27,d4
		beq.s	.record			; GOAL: body only
		cmpi.b	#$29,d4
		blo.s	.return
		cmpi.b	#$2B,d4
		bls.s	.record			; UP/DOWN/R
		cmpi.b	#$2D,d4
		blo.s	.return
		cmpi.b	#$30,d4
		bhi.s	.return			; ordinary walls cannot displace contacts
.record:
		; No allocation, no callback and no register save on the wall fast
		; path. Only interactive cells enter this short deduplication loop.
		move.w	(v_sscontact_count).l,d4
		lea	(v_sscontacts).l,a2
		tst.w	d4
		beq.s	.append
.unique:
		cmpa.l	(a2)+,a1
		beq.s	.return
		subq.w	#4,d4
		bne.s	.unique
.append:
		cmpa.l	#v_sscontacts_end,a2
		bhs.s	.return
		move.l	a1,(a2)
		addq.w	#4,(v_sscontact_count).l
.return:	rts

; ===========================================================================
 
; A bumper replaces the velocity after Fall's checks. Validate its complete
; destination, then retain any unobstructed axis when the rebound hits a wall.
; Ordinary movement keeps the already-validated fast path above.
SSS_MoveAfterBumper:
		bsr.s	SSS_ValidateMove
		move.l	d3,obX(a0)
		move.l	d2,obY(a0)
		bra.w	BonusPlayer_Display.update_camera

SSS_ValidateMove:
		movem.w	obVelX(a0),d0-d1
		lsl.l	#8,d0
		lsl.l	#8,d1
		move.l	obY(a0),d2
		move.l	obX(a0),d3
		add.l	d0,d3
		add.l	d1,d2
		bsr.w	SSS_FindWall
		beq.s	.apply
		sub.l	d1,d2			; try X without the blocked diagonal move
		bsr.w	SSS_FindWall
		beq.s	.x_clear
		sub.l	d0,d3
		clr.w	obVelX(a0)
.x_clear:
		add.l	d1,d2
		bsr.w	SSS_FindWall
		beq.s	.apply
		sub.l	d1,d2
		clr.w	obVelY(a0)
.apply:
		rts

; ---------------------------------------------------------------------------
; Subroutine to check for collision with rings/1UPs/emerald/ghost blocks

; output:
;	d4 = -1 if item is a ghost block; 0 otherwise
; ---------------------------------------------------------------------------

SSS_ChkItems:
		lea	(v_ssbuffer1).l,a1		; get layout address
		move.w	obY(a0),d4			; d4 = Sonic's y pos
		addi.w	#$50,d4
		Div24Word d4
		lsl.w	#7,d4				; multiply by width of level ($80)
		ext.l	d4
	;	mulu.w	#$80,d4				; multiply by bytes per SS row ($80)
		adda.l	d4,a1				; jump to row in layout
		move.w	obX(a0),d4			; d4 = Sonic's x pos
		addi.w	#$20,d4
		Div24Word d4
		adda.w	d4,a1				; jump to exact position in layout
		move.b	(a1),d4				; get id of wall/item
		bne.s	SSS_ChkRing			; branch if not 0
		tst.b	ost_ss_ghost(a0)		; check ghost block status
		bne.w	SSS_MakeGhostSolid		; branch if passed/solid
		moveq	#0,d4
		rts
; ===========================================================================

SSS_ChkRing:
		cmpi.b	#$3A,d4			; is the item a	ring?
		bne.s	SSS_Chk1Up		; if not, branch
		bsr.w	SS_RemoveCollectedItem	; find free item update slot
		bne.s	.noslot
		move.b	#1,(a2)			; item sparkles and vanishes
		move.l	a1,4(a2)		; address within layout to be updated

.noslot:
		clr.b	(a1)				; also consume once when the animation pool is full
S1SS_GiveRing:
		jsr	(CollectRing).l		; ordinary and magnetic pickups share continue rewards
		cmpi.w	#50,(v_rings).w		; check if you have 50 rings
		bcs.s	.nocontinue		; if not, branch
		bset	#0,(v_lifecount).w	; set flag
		bne.s	.nocontinue		; branch if flag was already set
		addq.b	#1,(v_continues).w	; add 1 to the number of continues
		move.w	#SndID_ContinueJingle,d0
		jsr	(PlaySound).l		; play extra continue sound

.nocontinue:
		moveq	#0,d4
		rts
; ===========================================================================

SSS_Chk1Up:
		cmpi.b	#$28,d4			; is the item an extra life?
		bne.s	SSS_ChkEmerald
		bsr.w	SS_RemoveCollectedItem
		bne.s	.noslot
		move.b	#3,(a2)
		move.l	a1,4(a2)

.noslot:
		addq.b	#1,(v_lives).w		; add 1 to number of lives
		addq.b	#1,(f_lifecount).w	; update the lives counter
		moveq	#0,d4
		move.w	#MusID_ExtraLife,d0
		jmp	(PlaySound).l		; play extra life music
; ===========================================================================

SSS_ChkEmerald:
		cmpi.b	#S1SS_CyanItem,d4
		beq.s	.item
		cmpi.b	#$3B,d4			; is the item an emerald? (Emerald 1)
		bcs.s	SSS_ChkGhost
		cmpi.b	#$40,d4			; is the item an emerald? (Emerald 6)
		bhi.s	SSS_ChkGhost
.item:
		bsr.w	SS_RemoveCollectedItem
		bne.s	.noslot
		move.b	#5,(a2)
		move.l	a1,4(a2)

.noslot:
		cmpi.b	#S1SS_CyanItem,d4
		bne.s	.original
		moveq	#S1SS_CyanEmerald,d4
		bra.s	.owned
.original:
		subi.b	#$3B,d4
.owned:
		moveq	#0,d0
		move.b	(v_emeralds).w,d0
		cmpi.b	#ChaosEmerald_Count,d0
		bhs.s	.noemerald
		lea	(v_emldlist).w,a2
		move.w	d0,d1
		subq.w	#1,d1
		bmi.s	.award
.check_duplicate:
		cmp.b	(a2,d1.w),d4
		beq.s	.noemerald
		dbf	d1,.check_duplicate
.award:
		move.b	d4,(a2,d0.w)
		addq.b	#1,(v_emeralds).w
		move.b	#1,(v_ss_emerald_collected).w

.noemerald:
		moveq	#0,d4
		move.w	#MusID_Emerald,d0
		jmp	(PlaySound_Special).l	; play emerald music
; ===========================================================================

SSS_ChkGhost:
		tst.b	(v_ssghost_solid).l
		bne.s	SSS_ChkGhostTag.noghost
		cmpi.b	#S1SS_GhostItem,d4	; is the item a ghost block?
		bne.s	SSS_ChkGhostTag
		move.b	#1,ost_ss_ghost(a0)	; mark the ghost block as "passed"

SSS_ChkGhostTag:
		cmpi.b	#S1SS_GhostSwitchItem,d4	; is the item a switch for ghost blocks?
		bne.s	.noghost		; if not, branch
		cmpi.b	#1,ost_ss_ghost(a0)	; have the ghost blocks been passed?
		bne.s	.noghost		; if not, branch
		move.b	#2,ost_ss_ghost(a0)	; mark the ghost blocks as "solid"

.noghost:
		moveq	#-1,d4
		rts
; ===========================================================================

SSS_MakeGhostSolid:
		cmpi.b	#2,ost_ss_ghost(a0)
		bne.s	.notsolid
		; All ghost cells share a render record. Swap it once and let the
		; wall probe treat their original layout ID as solid for this attempt.
		st	(v_ssghost_solid).l
		lea	(v_ssblocktypes).l,a1
		move.l	S1SS_SolidGhostItem*8(a1),S1SS_GhostItem*8(a1)
		move.l	S1SS_SolidGhostItem*8+4(a1),S1SS_GhostItem*8+4(a1)

.notsolid:
		clr.b	ost_ss_ghost(a0)
		moveq	#0,d4
		rts

; ---------------------------------------------------------------------------
; Subroutine to check for collision with bumper/GOAL/UP/DOWN/R/glass blocks
; ---------------------------------------------------------------------------

; Dispatch after all inertia/gravity probes, not during speculative motion.
; Each cell is re-read in case an earlier callback changed it. Tick shared
; control cooldowns once per frame even when sliding along a plain wall.
; First physical bumper in probe order wins; defer its rebound until the
; other callbacks are done. GOAL terminates the dispatch immediately.
; ost_ss_item/address remain the legacy single-callback ABI, not collision
; state. Retain the chosen bumper there for the Insta-Shield's priority rule.
S1SS_DispatchContacts:
		clr.b	ost_ss_item(a0)
		bsr.w	SSS_ChkItems2		; update timers once
		move.w	(v_sscontact_count).l,d0
		beq.s	.return
		movem.l	d7/a3-a5,-(sp)
		lea	(v_sscontacts).l,a3
		lea	(a3,d0.w),a4
		suba.l	a5,a5			; deferred bumper
.loop:
		movea.l	(a3)+,a1
		moveq	#0,d0
		move.b	-1(a1),d0
		cmpi.b	#$25,d0
		bne.s	.not_bumper
		move.l	a5,d0
		bne.s	.next
		movea.l	a1,a5
		bra.s	.next
.not_bumper:
		move.b	d0,ost_ss_item(a0)
		move.l	a1,ost_ss_item_address(a0)
		movem.l	a3-a5,-(sp)
		bsr.w	SSS_ChkBumper		; direct callback: do not tick timers again
		movem.l	(sp)+,a3-a5
		cmpi.b	#2,obRoutine(a0)
		bne.s	.done			; GOAL has started the exit
.next:
		cmpa.l	a4,a3
		blo.s	.loop
		move.l	a5,d0
		beq.s	.done
		moveq	#$25,d0
		move.b	d0,ost_ss_item(a0)
		move.l	a5,ost_ss_item_address(a0)
		bsr.w	SSS_ChkBumper
.done:
		movem.l	(sp)+,d7/a3-a5
.return:	rts

SSS_ChkItems2:
		move.b	ost_ss_item(a0),d0		; get item id
		bne.s	SSS_ChkBumper			; branch if not 0
		subq.b	#1,ost_ss_updown_time(a0)	; decrement UP/DOWN cooldown timer
		bpl.s	.updown_off			; branch if positive
		sf.b	ost_ss_updown_time(a0)		; set to 0

.updown_off:
		subq.b	#1,ost_ss_r_time(a0)		; decrement R cooldown timer
		bpl.s	.r_off				; branch if positive
		sf.b	ost_ss_r_time(a0)		; set to 0

.r_off:
		rts
; ===========================================================================

SSS_ChkBumper:
		cmpi.b	#$25,d0			; is the item a bumper?
		bne.s	SSS_GOAL	; if not, branch
		move.l	ost_ss_item_address(a0),d1	; get address of bumper within layout
		subi.l	#v_ssbuffer1+1,d1
		move.w	d1,d2
		andi.w	#$7F,d1
		mulu.w	#$18,d1
		subi.w	#$14,d1			; d1 = x position of bumper
		lsr.w	#7,d2
		andi.w	#$7F,d2
		mulu.w	#$18,d2
		subi.w	#$44,d2			; d2 = y position of bumper
		sub.w	obX(a0),d1
		sub.w	obY(a0),d2
		jsr	(CalcAngle).l
		jsr	(CalcSine).l
		muls.w	#-$700,d1
		asr.l	#8,d1
		move.w	d1,obVelX(a0)		; bounce Sonic away from bumper
		muls.w	#-$700,d0
		asr.l	#8,d0
		move.w	d0,obVelY(a0)
		bset	#1,obStatus(a0)		; set Sonic's air flag
		bclr	#7,obStatus(a0)		; clear "Sonic has jumped" flag
		bsr.w	SS_RemoveCollectedItem
		bne.s	.noslot
		move.b	#2,(a2)			; set update type
		move.l	ost_ss_item_address(a0),d0
		subq.l	#1,d0
		move.l	d0,4(a2)		; set address within layout to update
		movea.l	d0,a1
		move.b	#$32,(a1)		; reserve hit until its animation completes

.noslot:
		move.w	#SndID_Bumper,d0
		jmp	(PlaySound).l		; queue bumper SFX with priority
; ===========================================================================

SSS_GOAL:
		cmpi.b	#$27,d0			; is the item a "GOAL"?
		bne.s	SSS_UPblock		; if not, branch
		addq.b	#2,obRoutine(a0)	; run routine "BonusPlayer_ExitStage"
		move.w	#SndID_Goal,d0
		jmp	(PlaySound_Special).l	; play "GOAL" sound
; ===========================================================================

SSS_UPblock:
		cmpi.b	#$29,d0			; is the item an "UP" block?
		bne.s	SSS_DOWNblock		; if not, branch
		tst.b	ost_ss_updown_time(a0)	; check UP/DOWN cooldown
		bne.w	SSS_ChkItems_End	; branch if time remains
		bsr.w	S1SS_LatchControlContact
		beq.w	SSS_ChkItems_End
		move.b	#30,ost_ss_updown_time(a0)	; set cooldown to half a second
		btst	#6,(v_ssrotate+1).l	; is SS rotation speed $40? (minimum)
		beq.s	.keepspeed		; if not, branch
		asl	(v_ssrotate).l		; increase stage rotation speed
		movea.l	ost_ss_item_address(a0),a1
		subq.l	#1,a1
		move.b	#$2A,(a1)		; change item to a "DOWN" block

.keepspeed:
		move.w	#SndID_Bwoop,d0
		jmp	(PlaySound_Special).l	; play up/down sound
; ===========================================================================

SSS_DOWNblock:
		cmpi.b	#$2A,d0			; is the item a "DOWN" block?
		bne.s	SSS_Rblock		; if not, branch
		tst.b	ost_ss_updown_time(a0)	; check UP/DOWN cooldown
		bne.w	SSS_ChkItems_End
		bsr.w	S1SS_LatchControlContact
		beq.w	SSS_ChkItems_End
		move.b	#30,ost_ss_updown_time(a0)
		btst	#6,(v_ssrotate+1).l	; is SS rotation speed $40? (minimum)
		bne.s	.keepspeed		; if so, branch
		asr	(v_ssrotate).l		; reduce stage rotation speed
		movea.l	ost_ss_item_address(a0),a1
		subq.l	#1,a1
		move.b	#$29,(a1)		; change item to an "UP" block

.keepspeed:
		move.w	#SndID_Bwoop,d0
		jmp	(PlaySound_Special).l	; play up/down sound
; ===========================================================================

SSS_Rblock:
		cmpi.b	#$2B,d0			; is the item an "R" block?
		bne.s	SSS_ChkGlass		; if not, branch
		tst.b	ost_ss_r_time(a0)	; check R cooldown
		bne.w	SSS_ChkItems_End
		bsr.w	S1SS_LatchControlContact
		beq.w	SSS_ChkItems_End
		move.b	#30,ost_ss_r_time(a0)
		bsr.w	SS_RemoveCollectedItem	; find free item update slot
		bne.s	.noslot			; branch if not found
		move.b	#4,(a2)
		move.l	ost_ss_item_address(a0),d0
		subq.l	#1,d0
		move.l	d0,4(a2)

.noslot:
		neg.w	(v_ssrotate).l		; reverse stage rotation
		move.w	#SndID_Bwoop,d0
		jmp	(PlaySound_Special).l	; play sound
; ===========================================================================

SSS_ChkGlass:
		cmpi.b	#$2D,d0			; is the item a glass block?
		beq.s	.glass			; if yes, branch
		cmpi.b	#$2E,d0
		beq.s	.glass
		cmpi.b	#$2F,d0
		beq.s	.glass
		cmpi.b	#$30,d0
		bne.s	SSS_ChkItems_End	; if not, branch

.glass:
		bsr.w	SS_RemoveCollectedItem
		bne.s	.noslot
		move.b	#6,(a2)
		movea.l	ost_ss_item_address(a0),a1
		subq.l	#1,a1
		move.l	a1,4(a2)
		move.b	(a1),d0
		addq.b	#1,d0			; change glass type when touched
		cmpi.b	#$30,d0
		bls.s	.update			; if glass is still there, branch
		clr.b	d0			; remove the glass block when it's destroyed

.update:
		move.b	d0,4(a2)		; next state (high byte of saved pointer)
		move.b	#$4B,(a1)		; reserve immediately; no duplicate queued hit

.noslot:
		move.w	#SndID_Glass,d0
		jmp	(PlaySound_Special).l	; play glass block sound
; ===========================================================================

SSS_ChkItems_End:
		rts
; End of function SSS_ChkItems2

; Rotation switches respond once until the player moves away. Latch the cell
; address so UP/DOWN changes and R's flash frames keep the same identity.
; Return Z set for a held contact, with d0/a0 and the callback address intact.
S1SS_LatchControlContact:
		movea.l	ost_ss_item_address(a0),a1
		lea	(v_sscontrols).l,a2
		move.w	(v_sscontrol_count).l,d1
		beq.s	.append
.find:
		cmpa.l	(a2),a1
		beq.s	.held
		addq.w	#S1SS_ControlLatchSize,a2
		subq.w	#S1SS_ControlLatchSize,d1
		bne.s	.find
.append:
		cmpa.l	#v_sscontrols_end,a2
		bhs.s	.held
		move.l	a1,(a2)+
		move.w	a1,d1
		subi.w	#(v_ssbuffer1+1)&$FFFF,d1
		move.w	d1,d2
		andi.w	#S1SS_LayoutStride-1,d1
		lsr.w	#7,d2
		mulu.w	#S1SS_CellSize,d1
		mulu.w	#S1SS_CellSize,d2
		subi.w	#20,d1
		subi.w	#68,d2
		move.w	d1,(a2)+
		move.w	d2,(a2)
		addq.w	#S1SS_ControlLatchSize,(v_sscontrol_count).l
		rts
.held:
		moveq	#0,d1
		rts

; Keep contacts by final position, with one pixel of slack for a rejected
; gravity step. A frame without an overlapping probe need not mean departure.
S1SS_ReleaseControlContacts:
		lea	(v_sscontrols).l,a1
		movea.l	a1,a2
		move.w	obX(a0),d2
		move.w	obY(a0),d3
.loop:
		move.w	4(a1),d4
		sub.w	d2,d4
		addi.w	#S1SS_ControlReach,d4
		cmpi.w	#2*S1SS_ControlReach+1,d4
		bhs.s	.next
		move.w	6(a1),d4
		sub.w	d3,d4
		addi.w	#S1SS_ControlReach,d4
		cmpi.w	#2*S1SS_ControlReach+1,d4
		bhs.s	.next
		move.l	(a1),(a2)+
		move.l	4(a1),(a2)+
.next:
		addq.w	#S1SS_ControlLatchSize,a1
		subq.w	#S1SS_ControlLatchSize,d0
		bne.s	.loop
		move.w	a2,d0
		subi.w	#v_sscontrols&$FFFF,d0
		move.w	d0,(v_sscontrol_count).l
		rts

; S3&K's rotating-slot player selects its animator/art by character too.
; ---------------------------------------------------------------------------
; Stage shield abilities. Logical layout coordinates rotate onto the screen;
; fire/lightning/bubble action vectors use the inverse rotation so left/right,
; up and down retain their visible meaning at every angle. Both players use
; elemental abilities here; only Sonic has the unshielded Insta-Shield.
; Level Sonic owns selection, one-use gating, animation and sound.
S1SS_ShieldMoves:
		tst.b	double_jump_flag(a0)
		bne.w	.return
		move.b	(v_jpadpresslogical).w,d0
		andi.b	#btnABC,d0
		beq.w	.return			; no saved velocity/call overhead between button edges
		tst.b	character_id(a0)
		beq.s	.action
		btst	#obStatusSecondary_hasShield,obStatusSecondary(a0)
		beq.w	.return			; Tails has no unshielded Insta-Shield
.action:
		move.l	obVelX(a0),-(sp)
		jsr	(Sonic_ShieldMoves).l
		movem.w	(sp)+,d2-d3		; velocity before a possible lightning jump
		tst.b	double_jump_flag(a0)
		beq.w	.return
		move.b	obStatusSecondary(a0),d0
		andi.b	#PlayerShield_ElementMask,d0
		beq.w	.return			; Insta-Shield leaves movement untouched
		move.b	(v_ssangle).l,d0
		jsr	(CalcSine).l
		btst	#obStatusSecondary_hasLightningShield,obStatusSecondary(a0)
		beq.s	.fire
		muls.w	d1,d2
		muls.w	d0,d3
		sub.l	d3,d2
		asr.l	#8,d2				; preserve existing screen-horizontal momentum
		move.w	#-$580,d3
		bclr	#7,obStatus(a0)			; release does not cancel a lightning jump
		bra.s	.rotate
.fire:
		btst	#obStatusSecondary_hasFireShield,obStatusSecondary(a0)
		beq.s	.bubble
		move.w	obVelX(a0),d2			; level action chose +/-$800 from facing
		moveq	#0,d3
		bra.s	.rotate
.bubble:
		moveq	#0,d2
		move.w	#$800,d3
.rotate:
		move.w	d2,d4
		move.w	d3,d5
		muls.w	d1,d4
		muls.w	d0,d5
		add.l	d5,d4
		asr.l	#8,d4
		move.w	d4,obVelX(a0)
		muls.w	d0,d2
		muls.w	d1,d3
		sub.l	d2,d3
		asr.l	#8,d3
		move.w	d3,obVelY(a0)
		clr.w	obInertia(a0)			; do not apply the fire dash a second time in Move
.return:	rts

; The Insta-Shield reaches interactive block bounds within a 24px radius.
; Rotation is irrelevant to a circle, so use the authored logical grid.
; Only a 3x3 neighborhood can overlap: cell half-width is 12px.
; Body contacts have already run. Never dispatch any of those cells twice;
; retain the legacy callback record for the normal bumper priority rule.
; R and UP/DOWN retain shared cooldowns; each glass cell gets its own update.
; Of simultaneous bumpers, normal contact wins, otherwise use the nearest.
S1SS_InstaInteract:
		cmpi.b	#2,obRoutine(a0)
		bne.w	.return
		movem.l	d7/a3-a5,-(sp)
		move.l	ost_ss_item_address(a0),-(sp)
		move.b	ost_ss_item(a0),-(sp)
		move.w	#$7FFF,-(sp)		; nearest bumper distance squared
		suba.l	a3,a3			; no candidate
		move.w	obX(a0),d0
		addi.w	#$20,d0
		Div24Word d0
		move.w	d0,d6
		subq.w	#1,d6			; first column
		move.w	obY(a0),d0
		addi.w	#$50,d0
		Div24Word d0
		move.w	d0,d4
		subq.w	#1,d4			; first row
		move.w	d0,d7
		addq.w	#1,d7			; last row
.row:
		move.w	d6,d5
.cell:
		move.w	d4,d0
		subi.w	#32,d0
		cmpi.w	#S1SS_LayoutHeight,d0
		bhs.w	.next
		move.w	d5,d0
		subi.w	#32,d0
		cmpi.w	#S1SS_LayoutWidth,d0
		bhs.w	.next
		move.w	d4,d0
		lsl.w	#7,d0
		add.w	d5,d0
		lea	(v_ssbuffer1+1).l,a5	; handlers expect address after cell
		adda.w	d0,a5
		moveq	#0,d0
		move.b	-1(a5),d0
		cmpi.b	#$25,d0			; bumper
		beq.s	.range
		cmpi.b	#$29,d0			; UP, DOWN, R
		blo.w	.next
		cmpi.b	#$2B,d0
		bls.s	.range
		cmpi.b	#$2D,d0			; four breakable glass states only
		blo.w	.next
		cmpi.b	#$30,d0
		bhi.w	.next
.range:
		tst.b	2(sp)
		beq.s	.body_list
		cmpa.l	4(sp),a5		; legacy direct callback / chosen bumper
		beq.w	.next
.body_list:
		move.w	(v_sscontact_count).l,d1
		beq.s	.distance
		lea	(v_sscontacts).l,a2
.body_contact:
		cmpa.l	(a2)+,a5
		beq.w	.next
		subq.w	#4,d1
		bne.s	.body_contact
.distance:
		move.w	d5,d1
		mulu.w	#S1SS_CellSize,d1
		subi.w	#20,d1
		sub.w	obX(a0),d1
		bpl.s	.absx
		neg.w	d1
.absx:
		move.w	d4,d2
		mulu.w	#S1SS_CellSize,d2
		subi.w	#68,d2
		sub.w	obY(a0),d2
		bpl.s	.absy
		neg.w	d2
.absy:
		move.w	d1,d3
		subi.w	#12,d3			; distance to nearest point of block
		bpl.s	.dx
		moveq	#0,d3
.dx:
		move.w	d2,d0
		subi.w	#12,d0
		bpl.s	.dy
		moveq	#0,d0
.dy:
		mulu.w	d3,d3
		mulu.w	d0,d0
		add.l	d0,d3
		cmpi.l	#24*24,d3
		bhs.s	.next
		move.b	-1(a5),d0
		cmpi.b	#$25,d0
		bne.s	.dispatch
		cmpi.b	#$25,2(sp)		; normal bumper contact takes priority
		beq.s	.next
		mulu.w	d1,d1
		mulu.w	d2,d2
		add.w	d2,d1
		cmp.w	(sp),d1
		bhs.s	.next
		move.w	d1,(sp)
		movea.l	a5,a3
		bra.s	.next
.dispatch:
		movem.l	d4-d7/a3-a5,-(sp)
		move.b	d0,ost_ss_item(a0)
		move.l	a5,ost_ss_item_address(a0)
		bsr.w	SSS_UPblock		; existing UP/DOWN/R/glass dispatcher
		movem.l	(sp)+,d4-d7/a3-a5
.next:
		addq.w	#1,d5
		move.w	d5,d0
		sub.w	d6,d0
		cmpi.w	#3,d0
		blo.w	.cell
		addq.w	#1,d4
		cmp.w	d7,d4
		bls.w	.row
		move.l	a3,d0
		beq.s	.restore
		move.b	#$25,d0
		move.b	d0,ost_ss_item(a0)
		move.l	a3,ost_ss_item_address(a0)
		bsr.w	SSS_ChkBumper		; one ordinary rebound, validated by Display
.restore:
		addq.l	#2,sp
		move.b	(sp)+,ost_ss_item(a0)
		move.l	(sp)+,ost_ss_item_address(a0)
		movem.l	(sp)+,d7/a3-a5
.return:	rts

; d6 = actual contacted face from the stage's X/Y wall probes. This cannot use
; a fixed "up" vector: floor, wall and ceiling change as the board rotates.
; At a two-axis corner the final Y contact wins deterministically.
S1SS_ShieldLanding:
		clr.b	jumping(a0)
		tst.w	d6
		beq.s	.land
		cmpi.b	#1,double_jump_flag(a0)
		bne.s	.land
		move.b	obStatusSecondary(a0),d0
		andi.b	#$41,d0
		cmpi.b	#$41,d0
		bne.s	.land
		clr.b	double_jump_flag(a0)
		move.w	d6,d0
		jsr	(CalcSine).l
		muls.w	#$780,d0
		muls.w	#$780,d1
		asr.l	#8,d0
		asr.l	#8,d1
		add.w	d1,obVelX(a0)
		add.w	d0,obVelY(a0)
		clr.w	obInertia(a0)
		bset	#1,obStatus(a0)
		bset	#7,obStatus(a0)
		move.b	#1,jumping(a0)
		move.b	#2,(v_shieldobj+obAnim).w
		; Rebound changed the velocity AFTER Fall checked its old destination.
		; Use the same bounded validator as bumpers before Display applies it.
		bsr.w	SSS_ValidateMove
		move.w	#SndID_BubbleAttack,d0
		jmp	(PlaySound_Special).l
.land:
		clr.b	double_jump_flag(a0)
		rts

; ---------------------------------------------------------------------------
; Lightning in the rotating stage. Rings stay in logical 24px grid space;
; their ordinary SST display positions are projected through the live angle.
; Only nearby 7x7 authored cells are tested. $FF reserves a moving ring's cell.
S1SS_ring_x = objoff_30		; long, logical 16.16 position
S1SS_ring_y = objoff_34
S1SS_ring_cell = objoff_44	; long, stage layout address; zero after award

; Keep the live shield authoritative if later stage gameplay consumes/changes it;
; the saved invincibility/shoes state and remaining durations stay suspended.
S1SS_SaveShield:
		tst.b	(Starpost_BonusActive).l
		beq.s	.return
		move.b	(v_player+obStatusSecondary).w,d0
		andi.b	#PlayerShield_AllMask,d0
		andi.b	#~PlayerShield_AllMask&$FF,(Starpost_BonusPlayers).l
		or.b	d0,(Starpost_BonusPlayers).l
.return:	rts

S1SS_AttractRings:
		move.b	obStatusSecondary(a0),d0
		andi.b	#$21,d0
		cmpi.b	#$21,d0
		bne.w	.return
		cmpi.b	#2,obRoutine(a0)
		bne.w	.return
		move.w	obX(a0),d0
		addi.w	#$20,d0
		move.w	obY(a0),d1
		addi.w	#$50,d1
		; Only padded coordinates near the authored 64x64 layout can claim rings.
		cmpi.w	#29*S1SS_CellSize,d0
		blo.w	.return
		cmpi.w	#99*S1SS_CellSize,d0
		bhs.w	.return
		cmpi.w	#29*S1SS_CellSize,d1
		blo.w	.return
		cmpi.w	#99*S1SS_CellSize,d1
		bhs.w	.return
		; For cell centres c*24+12, round the near edge up and the far
		; edge down. Every cell in these rows/columns is in pickup range.
		lea	(BS_ColLUT).l,a1
		subi.w	#S1SS_MagnetLowerBias,d0
		subi.w	#S1SS_MagnetLowerBias,d1
		moveq	#0,d2
		moveq	#0,d3
		move.b	S1SS_MagnetIndexSpan(a1,d0.w),d2
		move.b	S1SS_MagnetIndexSpan(a1,d1.w),d3
		move.b	(a1,d0.w),d0
		andi.w	#$FF,d0
		move.b	(a1,d1.w),d1
		andi.w	#$FF,d1
		cmpi.w	#32,d0
		bhs.s	.left
		moveq	#32,d0
.left:
		cmpi.w	#32,d1
		bhs.s	.top
		moveq	#32,d1
.top:
		cmpi.w	#95,d2
		bls.s	.right
		moveq	#95,d2
.right:
		cmpi.w	#95,d3
		bls.s	.bottom
		moveq	#95,d3
.bottom:
		sub.w	d0,d2			; last column minus first
		bmi.s	.return
		sub.w	d1,d3			; last row minus first
		bmi.s	.return
		movem.l	d7/a4-a5,-(sp)
		move.w	d1,d4
		lsl.w	#7,d4
		add.w	d0,d4
		lea	(v_ssbuffer1).l,a4
		adda.w	d4,a4
		mulu.w	#S1SS_CellSize,d0
		subi.w	#20,d0
		move.w	d0,d4			; first cell centre X
		mulu.w	#S1SS_CellSize,d1
		subi.w	#68,d1
		move.w	d1,d5			; first cell centre Y
		lea	(v_lvlobjspace).w,a2
		movea.w	#(v_lvlobjend-v_lvlobjspace)/object_size-1,a3
.row:
		movea.l	a4,a5
		move.w	d2,d6
		move.w	d4,d7
.cell:
		cmpi.b	#S1SS_RingItem,(a5)
		bne.s	.next
		movea.l	a2,a1
		move.w	a3,d0
		jsr	(FindFreeObj.loop).l
		bne.s	.done			; remaining cells stay collectible when full
		movea.l	a1,a2			; resume here for the next ring
		movea.w	d0,a3
		move.l	#S1SS_MagneticRing,code(a1)
		move.l	a5,S1SS_ring_cell(a1)
		move.w	d7,S1SS_ring_x(a1)
		move.w	d5,S1SS_ring_y(a1)
		move.b	#-1,(a5)			; reserve before another update can claim it
.next:
		addq.w	#1,a5
		addi.w	#S1SS_CellSize,d7
		dbf	d6,.cell
		lea	S1SS_LayoutStride(a4),a4
		addi.w	#S1SS_CellSize,d5
		dbf	d3,.row
.done:
		movem.l	(sp)+,d7/a4-a5
.return:	rts

S1SS_MagneticRing:
		move.l	#S1SS_MagneticRing_Move,code(a0)
		move.l	#Map_S1SSMagneticRing.ring+2,obMap(a0)	; single mapping piece
		move.w	#make_art_tile(ArtTile_SS_Rings,1,0),obGfx(a0)
		move.b	#(1<<obRender.level_fg)|(1<<obRender.static_mappings),obRender(a0)
		move.b	#8,obActWid(a0)
		move.b	#8,height_pixels(a0)
		move.w	#$100,obPriority(a0)
S1SS_MagneticRing_Move:
		lea	(v_player).w,a2
		move.b	obStatusSecondary(a2),d0
		andi.b	#$21,d0
		cmpi.b	#$21,d0
		bne.w	S1SS_MagneticRing_Release
		cmpi.b	#2,obRoutine(a2)
		bne.w	S1SS_MagneticRing_Release
		tst.w	(Debug_placement_mode).w
		bne.w	S1SS_MagneticRing_Release
		move.w	obX(a2),d0
		sub.w	S1SS_ring_x(a0),d0
		move.w	d0,d2
		lea	obVelX(a0),a1
		jsr	(AttractedRing_Accelerate).l
		move.w	obY(a2),d0
		sub.w	S1SS_ring_y(a0),d0
		move.w	d0,d3
		lea	obVelY(a0),a1
		jsr	(AttractedRing_Accelerate).l
		addi.w	#8,d2
		cmpi.w	#16,d2
		bhs.s	.move
		addi.w	#8,d3
		cmpi.w	#16,d3
		blo.s	.collect
.move:
		movem.w	obVelX(a0),d0/d2
		lsl.l	#8,d0
		lsl.l	#8,d2
		add.l	d0,S1SS_ring_x(a0)
		add.l	d2,S1SS_ring_y(a0)
		bsr.w	S1SS_ProjectRing
		jmp	(DisplaySprite).l
.collect:
		bsr.w	S1SS_ProjectRing
		movea.l	S1SS_ring_cell(a0),a1
		clr.b	(a1)
		clr.l	S1SS_ring_cell(a0)
		bsr.w	S1SS_GiveRing
		move.l	#S1SS_MagneticRing_Sparkle,code(a0)
		move.l	#Map_S1SSMagneticRing.spark1+2,obMap(a0)
		move.b	#1,obFrame(a0)
		move.b	#5,obTimeFrame(a0)
		jmp	(DisplaySprite).l
S1SS_MagneticRing_Sparkle:
		subq.b	#1,obTimeFrame(a0)
		bpl.s	.draw
		move.b	#5,obTimeFrame(a0)
		addq.b	#1,obFrame(a0)
		cmpi.b	#5,obFrame(a0)
		jeq	DeleteObject
		addq.l	#8,obMap(a0)		; next count word and six-byte piece
.draw:
		jmp	(DisplaySprite).l
S1SS_MagneticRing_Release:
		movea.l	S1SS_ring_cell(a0),a1
		cmpi.b	#-1,(a1)
		bne.s	.delete
		move.b	#S1SS_RingItem,(a1)	; preserve later Debug edits to any other cell value
.delete:
		jmp	(DeleteObject).l

; Same signed rotation and centre as BS_ShowLayout. The sprite renderer then
; applies the ordinary camera subtraction. Logical magnet physics stays separate.
S1SS_ProjectRing:
		move.w	#$100,d0		; cache validity lives above the angle byte
		move.b	(v_ssangle).l,d0
		cmp.w	(v_ssring_angle).l,d0
		beq.s	.cached
		move.w	d0,(v_ssring_angle).l
		jsr	(CalcSine).l
		move.w	d0,d4
		add.w	d1,d4
		movem.w	d0/d1/d4,(v_ssring_sine).l
		bra.s	.project
.cached:
		movem.w	(v_ssring_sine).l,d0/d1/d4
.project:
		move.w	S1SS_ring_x(a0),d2
		sub.w	(v_player+obX).w,d2
		move.w	S1SS_ring_y(a0),d3
		sub.w	(v_player+obY).w,d3
		; The padded layout is small enough for dx+dy to fit in a word.
		; p=dx*cos, q=dy*sin. X=p-q and Y=(dx+dy)*(sin+cos)-p-q.
		move.w	d2,d5
		add.w	d3,d5
		muls.w	d4,d5
		muls.w	d1,d2
		muls.w	d0,d3
		sub.l	d2,d5
		sub.l	d3,d5
		sub.l	d3,d2
		asr.l	#8,d2
		asr.l	#8,d5
		add.w	(v_player+obX).w,d2
		add.w	(v_player+obY).w,d5
		move.w	d2,obX(a0)
		move.w	d5,obY(a0)
		rts

; Use the same 16x16 ring and flipped four-tile pickup sparkle as the
; rotating grid, but in the ordinary six-byte-piece object mapping format.
Map_S1SSMagneticRing:
		dc.w .ring-Map_S1SSMagneticRing,.spark1-Map_S1SSMagneticRing,.spark2-Map_S1SSMagneticRing,.spark3-Map_S1SSMagneticRing,.spark4-Map_S1SSMagneticRing
.ring:		dc.w 1
		dc.b -8,5
		dc.w 0,-8
.spark1:	dc.w 1
		dc.b -8,5
		dc.w ArtTile_SS_Sparkles-ArtTile_SS_Rings,-8
.spark2:	dc.w 1
		dc.b -8,5
		dc.w $1800+(ArtTile_SS_Sparkles-ArtTile_SS_Rings),-8
.spark3:	dc.w 1
		dc.b -8,5
		dc.w $0800+(ArtTile_SS_Sparkles-ArtTile_SS_Rings),-8
.spark4:	dc.w 1
		dc.b -8,5
		dc.w $1000+(ArtTile_SS_Sparkles-ArtTile_SS_Rings),-8

; Sonic and Tails's separate tails still need stage-specific color indices.
; Tails's rolling body uses the normal DPLC/art with palette line 2.
SpecialStagePlayer_Animate:
		cmpi.b	#CharacterID_Tails,character_id(a0)
		bne.s	.sonic
		jmp	(Tails_Animate).l
.sonic:
		jmp	(Sonic_Animate).l

LoadSpecialStagePlayerPLC:
		cmpi.b	#CharacterID_Tails,character_id(a0)
		jeq	LoadTailsDynPLC
LoadSpecialStageSonicPLC:
		moveq	#0,d0
		move.b	obFrame(a0),d0
		lea	(DPLC_SpecialStageSonic).l,a2
		lea	(Sonic_LastLoadedDPLC).w,a3
		move.w	#ArtTile_Sonic*tile_size,d4
		move.l	#Art_SpecialStageSonic,d6
		jmp	(Load_DynamicPLC).l

LoadSpecialStageTailsTailPLC:
		moveq	#0,d0
		move.b	obFrame(a0),d0
		lea	(DPLC_SpecialStageTailsTail).l,a2
		lea	(TailsTails_LastLoadedDPLC).w,a3
		move.w	#ArtTile_TailsTails*tile_size,d4
		move.l	#Art_SpecialStageTailsTail,d6
		jmp	(Load_DynamicPLC).l
