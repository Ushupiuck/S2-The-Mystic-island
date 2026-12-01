; Straight/diagonal springs: S3&K mappings, shared two-player contact dispatch.
; One packed V/H/diagonal bank; the static support is a separate shared piece.
; Cap pixels are shared: red uses line 1, yellow selects line 2 per piece.
; One contact dispatcher handles both characters in all five orientations.
; Upward and downward springs only collide with the face they launch from.
; animation scripts - Spring & Spring wheel
Ani_obj41:	dc.w byte_E978-Ani_obj41
		dc.w byte_E97B-Ani_obj41
		dc.w byte_E987-Ani_obj41
		dc.w byte_E98A-Ani_obj41
		dc.w byte_E996-Ani_obj41
		dc.w byte_E999-Ani_obj41
byte_E978:	dc.b  $F,  0,afEnd
byte_E97B:	dc.b   0,  1,  0,  0,  2,  2,  2,  2
		dc.b   2,  2,afChange,  0
byte_E987:	dc.b  $F,  3,afEnd
byte_E98A:	dc.b   0,  4,  3,  3,  5,  5,  5,  5
		dc.b   5,  5,afChange,  2
byte_E996:	dc.b  $F,  7,afEnd
byte_E999:	dc.b   0,  8,  7,  7,  9,  9,  9,  9
		dc.b   9,  9,afChange,  4
		even

Ani_MovSpring:	dc.w	.frame1-Ani_MovSpring
.frame1:	dc.b	8,0,1,afEnd
		even
; ---------------------------------------------------------------------------
; Object 14 - springs
; ---------------------------------------------------------------------------

; The manager executes the constructor once, then the selected orientation.
Springs:
		bsr.w	Springs_Init
		bra.s	Springs_Draw

Springs_AnimateAndDraw:
		lea	Ani_obj41(pc),a1
		jsr	(AnimateSprite).l
Springs_Draw:
		out_of_range2	PlatformMount_CullChild
		bra.w	DisplaySprite

; Platform mounts are parent-driven. Their manager turn only validates
; ownership; the parent initializes or runs the vertical spring once.
Springs_Mounted:
		jmp	(PlatformMount_Child).l
Springs_MountedBehavior:
		tst.b	obRoutine(a0)
		bne.w	Springs_Up
		bsr.w	Springs_Init
		move.l	#Springs_Mounted,code(a0)
		bra.s	Springs_Draw
; ============================================================================
Springs_Init:
		move.l	#Map_obj41,obMap(a0)
		move.w	#(Map_obj41_height<<8)|Map_obj41_width,height_pixels(a0)	; height & width
		move.l	#($200<<16)|make_art_tile(ArtTile_Springs,0,0),obPriority(a0)	; priority & art
		ori.b	#4,obRender(a0)
		moveq	#$70,d0
		and.b	obSubtype+1(a0),d0
		lsr.b	#3,d0
		addq.b	#2,d0
		move.b	d0,obRoutine(a0)
		move.w	Springs_Init_Subtypes-2(pc,d0.w),d0
		jmp	Springs_Init_Subtypes(pc,d0.w)
; ===========================================================================
Springs_Init_Subtypes:
		dc.w Springs_Init_Up-Springs_Init_Subtypes		; 0
		dc.w Springs_Init_Horizontal-Springs_Init_Subtypes	; 2
		dc.w Springs_Init_Down-Springs_Init_Subtypes		; 4
		dc.w Springs_Init_DiagUp-Springs_Init_Subtypes		; 6
		dc.w Springs_Init_DiagDown-Springs_Init_Subtypes	; 8
; ===========================================================================
Springs_Init_Up:
		move.l	#Springs_Up,code(a0)
		bra.s	Springs_Init_Common
; ===========================================================================
; loc_E258:
Springs_Init_Horizontal:
		move.l	#Springs_Horizontal,code(a0)
		move.b	#2,obAnim(a0)
		move.b	#3,obFrame(a0)
		bra.s	Springs_Init_Common
; ===========================================================================
; loc_E284:
Springs_Init_Down:
		move.l	#Springs_Down,code(a0)
		move.b	#6,obFrame(a0)
		bset	#1,obStatus(a0)
		bra.s	Springs_Init_Common
; ===========================================================================
; loc_E298:
Springs_Init_DiagUp:
		move.l	#Springs_DiagonallyUp,code(a0)
		move.b	#4,obAnim(a0)
		move.b	#7,obFrame(a0)
		bra.s	Springs_Init_Common
; ===========================================================================
; loc_E2B2:
Springs_Init_DiagDown:
		move.l	#Springs_DiagonallyDown,code(a0)
		move.b	#4,obAnim(a0)
		move.b	#$A,obFrame(a0)
		bset	#1,obStatus(a0)
; loc_E2D0:
Springs_Init_Common:
		moveq	#2,d0
		and.w	obSubtype(a0),d0
		add.w	d0,d0
		cmpi.b	#8,obRoutine(a0)	; Diagonal up/down use normalized components.
		blo.s	.loadStrength
		addq.w	#8,d0
.loadStrength:
		move.l	Springs_Strengths(pc,d0.w),objoff_34(a0)
		btst	#2,d0			; Color bit after scaling; ignore orientation offset.
		beq.s	.return
		move.l	#Map_obj41a,obMap(a0)
.return:	rts
; ===========================================================================
Springs_Strengths:
		dc.l $F000F000	; Red: -$1000, -$1000
		dc.l $F600F600	; Yellow: -$A00, -$A00
Springs_DiagonalStrengths:
		dc.l $F4B0F4B0	; Red: -$B50 per axis
		dc.l $F8EEF8EE	; Yellow: -$712 per axis
; ===========================================================================
; loc_E302:
Springs_Up:
		moveq	#0,d1
		move.b	obActWid(a0),d1
		moveq	#9,d3
		move.w	obX(a0),d4
		lea	.actor(pc),a5
		bsr.w	Springs_TestFaceBoth
		bra.w	Springs_AnimateAndDraw
.actor:
		jsr	(PlatformObject_SingleCharacter).l
		btst	d6,obStatus(a0)
		beq.s	Springs_Init_Common.return
		jsr	(ReleaseObjectRider).l
		bsr.w	Springs_ResetPlayer
		move.w	obYSub(a0),obYSub(a1)
		move.w	#$100,obAnim(a0)
		addq.w	#8,obY(a1)
		move.w	objoff_34(a0),obVelY(a1)
		bset	#1,obStatus(a1)
		bclr	#3,obStatus(a1)
		move.b	#$10,obAnim(a1)
		move.b	#2,obRoutine(a1)
		move.b	obSubtype+1(a0),d0
		moveq	#$D,d4
		and.b	d0,d4
		bne.s	Springs_LaunchSpecial

Springs_PlaySound:
		move.w	#SndID_Spring,d0
		jmp	(PlaySound_Special).l
; End of function Springs_Up
; ===========================================================================

Springs_LaunchSpecial:
		btst	#0,d0
		beq.s	Springs_FinishLaunch
		moveq	#1,d4
		move.w	d4,obInertia(a1)
		move.b	d4,flip_angle(a1)
		clr.b	obAnim(a1)
		moveq	#$50,d4
		and.b	d0,d4
		beq.s	.vertical
		move.w	#$0108,flips_remaining(a1)
		btst	#1,d0
		bne.s	.facing
		addq.b	#2,flips_remaining(a1)
		bra.s	.facing

.vertical:
		move.w	#$0004,flips_remaining(a1)
		btst	#1,d0
		bne.s	.facing
		addq.b	#1,flips_remaining(a1)

.facing:
		btst	#0,obStatus(a1)
		beq.s	Springs_FinishLaunch
		neg.b	flip_angle(a1)
		neg.w	obInertia(a1)
; ===========================================================================
Springs_FinishLaunch:
		andi.b	#$C,d0
		beq.s	Springs_PlaySound
		subq.b	#4,d0
		beq.s	.primary
		subq.b	#4,d0
		bne.s	Springs_PlaySound
		move.w	#$0E0F,obTopSolidBit(a1)
		bra.s	Springs_PlaySound

.primary:
		move.w	#$0C0D,obTopSolidBit(a1)
		bra.s	Springs_PlaySound
; ===========================================================================
; loc_E3F4:
Springs_Horizontal:
		moveq	#19,d1
		moveq	#15,d2
		moveq	#16,d3
		move.w	obX(a0),d4
		lea	.actor(pc),a5
		bsr.w	Springs_TestBoth
		bsr.w	sub_E54C
		bra.w	Springs_AnimateAndDraw
.actor:
		jsr	(SolidObject_Always_SingleCharacter).l
		subq.w	#1,d4 ; S3&K side-contact result, including airborne actors
		bne.s	.return
		move.b	obStatus(a0),d1
		move.w	obX(a0),d0
		cmp.w	obX(a1),d0
		scc	d0
		eor.b	d0,d1
		lsr.b	#1,d1
		bcc.s	sub_E474
.return:	rts

sub_E474:
		bsr.w	Springs_ResetPlayer
		move.w	#$300,obAnim(a0)
		move.w	objoff_34(a0),obVelX(a1)
		addq.w	#8,obX(a1)
		bset	#0,obStatus(a1)
		btst	#0,obStatus(a0)
		bne.s	loc_E4A2
		bclr	#0,obStatus(a1)
		subi.w	#$10,obX(a1)
		neg.w	obVelX(a1)

loc_E4A2:
		move.w	#$F,move_lock(a1)
		move.w	obVelX(a1),obInertia(a1)
		btst	#2,obStatus(a1)
		bne.s	loc_E4BC
		clr.b	obAnim(a1)

loc_E4BC:
		move.b	obSubtype+1(a0),d0
		andi.b	#$9F,obStatus(a0)
		bclr	#status.player.pushing,obStatus(a1)
		moveq	#$D,d4
		and.b	d0,d4
		beq.w	Springs_PlaySound
		bra.w	Springs_LaunchSpecial


; ||||||||||||||| S U B R O U T I N E |||||||||||||||||||||||||||||||||||||||


sub_E54C:
		; The proximity launch runs outside SolidObject. It must ignore the cursor.
		cmpi.b	#DebugType_Placement,(Debug_placement_type).w
		beq.w	Springs_Down.return
		cmpi.b	#3,obAnim(a0)
		beq.w	Springs_Down.return
		move.w	obX(a0),d0
		move.w	d0,d1
		addi.w	#$28,d1
		btst	#0,obStatus(a0)
		beq.s	+
		move.w	d0,d1
		subi.w	#$28,d0
+
		move.w	obY(a0),d2
		move.w	d2,d3
		moveq	#$18,d4
		sub.w	d4,d2
		add.w	d4,d3
		lea	(v_player).w,a1
		btst	#status.player.in_air,obStatus(a1)
		bne.s	.loc_E5C2
		move.w	obInertia(a1),d4
		btst	#0,obStatus(a0)
		beq.s	+
		neg.w	d4
+
		bmi.s	.loc_E5C2
		move.w	obX(a1),d4
		cmp.w	d0,d4
		bcs.s	.loc_E5C2
		cmp.w	d1,d4
		bcc.s	.loc_E5C2
		move.w	obY(a1),d4
		cmp.w	d2,d4
		bcs.s	.loc_E5C2
		cmp.w	d3,d4
		bcc.s	.loc_E5C2
		jsr	(Player_CanInteract).l
		bcc.s	.loc_E5C2
		move.w	d0,-(sp)
		bsr.w	sub_E474
		move.w	(sp)+,d0

.loc_E5C2:
		lea	(v_player2).w,a1
		btst	#status.player.in_air,obStatus(a1)
		bne.s	Springs_Down.return
		move.w	obInertia(a1),d4
		btst	#0,obStatus(a0)
		beq.s	+
		neg.w	d4
+
		bmi.s	Springs_Down.return
		move.w	obX(a1),d4
		cmp.w	d0,d4
		bcs.s	Springs_Down.return
		cmp.w	d1,d4
		bcc.s	Springs_Down.return
		move.w	obY(a1),d4
		cmp.w	d2,d4
		bcs.s	Springs_Down.return
		cmp.w	d3,d4
		bcc.s	Springs_Down.return
		jsr	(Player_CanInteract).l
		bcc.s	Springs_Down.return
		bra.w	sub_E474
; End of function sub_E54C

; ===========================================================================
; loc_E606:
Springs_Down:
		lea	.actor(pc),a5
		bsr.w	Springs_TestUndersideBoth
		bra.w	Springs_AnimateAndDraw
.actor:
		moveq	#0,d1
		move.b	obActWid(a0),d1
		move.l	obX(a1),d0
		sub.l	obX(a0),d0
		swap	d0
		add.w	d1,d0
		add.w	d1,d1
		cmp.w	d1,d0
		bcc.s	.return
		move.w	obY(a0),d0
		addq.w	#8,d0
		bsr.w	Springs_CheckUnderside
		bcs.s	sub_E64E
.return:	rts
sub_E64E:
		bsr.w	Springs_ResetPlayer
		move.w	#$100,obAnim(a0)
		subq.w	#8,obY(a1)
		move.w	objoff_34(a0),d0
		neg.w	d0
		move.w	d0,obVelY(a1)
		move.b	obSubtype+1(a0),d0
		bset	#status.player.in_air,obStatus(a1)
		bclr	#status.player.on_object,obStatus(a1)
		move.b	#2,obRoutine(a1)
		moveq	#$D,d4
		and.b	d0,d4
		beq.w	Springs_PlaySound
		bra.w	Springs_LaunchSpecial

; ===========================================================================
; loc_E6F2:
Springs_DiagonallyUp:
		moveq	#27,d1
		move.w	obX(a0),d4
		lea	.actor(pc),a5
		bsr.w	Springs_TestFaceBoth
		bra.w	Springs_AnimateAndDraw
.actor:
		move.l	obVelX(a1),-(sp)
		lea	Springs_SlopeData_DiagUp(pc),a2
		jsr	(SlopedPlatform_SingleCharacter).l
		btst	d6,obStatus(a0)
		beq.s	sub_E73E.return

sub_E73E:
		move.w	obX(a0),d0
		btst	#0,obStatus(a0)
		bne.s	loc_E754
		subq.w	#4,d0
		cmp.w	obX(a1),d0
		bcs.s	loc_E762
.return:
		addq.l	#4,sp
		rts
; ===========================================================================

loc_E754:
		addq.w	#4,d0
		cmp.w	obX(a1),d0
		bcs.s	sub_E73E.return
; ===========================================================================

loc_E762:
		jsr	(ReleaseObjectRider).l
		bsr.w	Springs_ResetPlayer
		move.w	obYSub(a0),obYSub(a1)
		addq.w	#6,obY(a1)
		move.b	#$10,obAnim(a1)
		move.l	objoff_34(a0),d0

Springs_DiagonalLaunch:
		move.w	#$500,obAnim(a0)
		addq.w	#6,obX(a1)
		bset	#0,obStatus(a1)
		btst	#0,obStatus(a0)
		bne.s	.velocity
		bclr	#0,obStatus(a1)
		subi.w	#$C,obX(a1)
		swap	d0
		neg.w	d0
		swap	d0
.velocity:	movem.w	(sp)+,d1-d2
		move.l	d0,d4
		swap	d4
		eor.w	d0,d4
		bmi.s	.opposite
		sub.l	d2,d1
		bra.s	.project

.opposite:	add.l	d2,d1
.project:	asr.l	#1,d1
		move.w	objoff_34(a0),d2	; Prevent signed 8.8 velocity overflow.
		addi.w	#$7FFF,d2
		cmp.w	d2,d1
		ble.s	.check_min
		move.w	d2,d1
		bra.s	.apply

.check_min:	neg.w	d2
		cmp.w	d2,d1
		bge.s	.apply
		move.w	d2,d1
.apply:		swap	d0
		add.w	d1,d0
		swap	d0
		tst.w	d4
		bmi.s	.apply_y
		neg.w	d1
.apply_y:	add.w	d1,d0
		move.l	d0,obVelX(a1)
		bset	#status.player.in_air,obStatus(a1)
		bclr	#status.player.on_object,obStatus(a1)
		move.b	#2,obRoutine(a1)
		move.b	obSubtype+1(a0),d0
		moveq	#$D,d4
		and.b	d0,d4
		beq.w	Springs_PlaySound
		bra.w	Springs_LaunchSpecial
; ===========================================================================
; loc_E828:
Springs_DiagonallyDown:
		lea	.actor(pc),a5
		bsr.w	Springs_TestUndersideBoth
		bra.w	Springs_AnimateAndDraw
.actor:
		moveq	#27,d1
		move.l	obX(a1),d0
		sub.l	obX(a0),d0
		swap	d0
		add.w	d1,d0
		add.w	d1,d1
		cmp.w	d1,d0
		bcc.s	.return
		btst	#0,obRender(a0)
		beq.s	.sample
		not.w	d0
		add.w	d1,d0
.sample:
		lsr.w	#1,d0
		lea	Springs_SlopeData_DiagDown(pc),a2
		move.b	(a2,d0.w),d2
		ext.w	d2
		move.w	obY(a0),d0
		addq.w	#4,d0			; ceiling surface from the slope's authored origin
		sub.w	d2,d0
		bsr.w	Springs_CheckUnderside
		bcs.s	sub_E870
.return:	rts

sub_E870:
		move.l	obVelX(a1),-(sp)
		bsr.w	Springs_ResetPlayer
		subq.w	#6,obY(a1)
		move.l	objoff_34(a0),d0
		neg.w	d0
		bra.w	Springs_DiagonalLaunch
; ===========================================================================
; d0.w is the ceiling surface. Mirror the platform's 4px approach allowance
; and 12px penetration allowance around it. Adjust Y only on a cap contact.
Springs_CheckUnderside:
		tst.w	obVelY(a1)
		bgt.s	.return
		moveq	#0,d1
		move.b	obHeight(a1),d1
		add.w	d1,d0
		; Cheap integer broad-phase rejection
		move.w	obY(a1),d2
		sub.w	d0,d2
		addi.w	#12,d2
		cmpi.w	#16,d2
		bhi.s	.return
		; Construct the exact 16.16 contact position
		swap	d0
		move.w	obYSub(a0),d0
		; Full-precision contact window
		move.l	obY(a1),d2
		sub.l	d0,d2
		addi.l	#$000C0000,d2
		cmpi.l	#$00100000,d2
		bhi.s	.return
		jsr	(Player_CanInteract).l
		bcc.s	.return
		move.l	d0,obY(a1)
		cmpi.l	#$00100001,d2
.return:	rts
; ===========================================================================
; Underside callbacks initialize their own geometry.
; Only the callback address must survive the primary actor.
Springs_TestUndersideBoth:
		tst.w	(Debug_placement_mode).w
		bne.s	Springs_CheckUnderside.return
		tst.b	(f_playerctrl).w
		bmi.s	Springs_CheckUnderside.return

		lea	(v_player).w,a1
		moveq	#3,d6
		tst.l	code(a1)
		beq.s	Springs_TestBoth.secondary
		move.l	a5,-(sp)
		jsr	(a5)
		movea.l	(sp)+,a5
		bra.s	Springs_TestBoth.secondary
; ===========================================================================
; Face contacts bypass the full-solid wall and crushing paths.
Springs_TestFaceBoth:
		tst.w	(Debug_placement_mode).w
		bne.s	Springs_CheckUnderside.return
		tst.b	(f_playerctrl).w
		bmi.s	Springs_CheckUnderside.return
; ===========================================================================
; Input d1-d4 is shared; a5 names one direction's actor callback.
Springs_TestBoth:
		lea	(v_player).w,a1
		moveq	#3,d6
		tst.l	code(a1)
		beq.s	.secondary
		movem.w	d1-d4,-(sp)
		move.l	a5,-(sp)
		jsr	(a5)
		movea.l	(sp)+,a5
		movem.w	(sp)+,d1-d4
.secondary:
		lea	(v_player2).w,a1
		tst.l	code(a1)
		beq.s	Springs_CheckUnderside.return
		moveq	#4,d6
		jmp	(a5)
; ===========================================================================
; Cancel incompatible movement abilities and release any active player grip.
; Input: a1 = launched player
; Clobbers: d0, CCR
; ===========================================================================

Springs_ResetPlayer:
		moveq	#0,d0
		move.b	d0,jumping(a1)
		move.b	d0,spindash_flag(a1)
		move.b	d0,double_jump_flag(a1)
		bclr	#status.player.rolljumping,obStatus(a1)

		tst.b	(Tails_CarryingPlayer_flag).w
		beq.s	.return
		jsr	(Tails_ReleaseCarry).l
		move.b	#$3C,(Tails_Carry_RegrabDelay).w
.return:	rts