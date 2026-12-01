; ===========================================================================
; Object C2 - Dango (TEST ONLY: cosine-projected grounded movement).
; Temporary A/B comparison against BA; BB is occupied by Twin Walker.
; Shares BA's SST constants, art, animation scripts and shell touch handler.
; Do not use in production level layouts. Remove after testing.
; ===========================================================================

MMZ_Dango_Test:
		cmpi.b	#2,(Current_Timezone).w
		bne.s	.setup
		jmp	(DeleteObject).l
.setup:
		move.l	#MMZ_Dango_Test_Run,code(a0)
		move.b	#2,obRoutine(a0)
		clr.b	MMZ_dango_roll_delay(a0)
		move.l	#Map_MMZ_Dango,obMap(a0)
		lea	Ani_MMZ_Dango(pc),a1
		btst	#0,obSubtype+1(a0)
		beq.s	.art
		move.l	#Map_MMZ_DangoSlow,obMap(a0)
		lea	Ani_MMZ_DangoSlow(pc),a1
.art:
		move.l	a1,MMZ_dango_anim(a0)
		move.w	#ArtTile_MMZ_Atlas,obGfx(a0)
		move.w	#$200,obPriority(a0)
		move.b	#sprite_bound(Map_MMZ_Dango_width,Map_MMZ_DangoSlow_width),width_pixels(a0)
		move.b	#sprite_bound(Map_MMZ_Dango_height,Map_MMZ_DangoSlow_height),height_pixels(a0)
		move.b	#14,obWidth(a0)
		move.b	#9,obHeight(a0)
		move.b	#Touch_Size_DangoBody_ID,obColType(a0)
		ori.b	#4,obRender(a0)
		st	obPrevAni(a0)

; ---------------------------------------------------------------------------
; Dispatch the even routine values; then perform normal placement culling.
; ---------------------------------------------------------------------------
MMZ_Dango_Test_Run:
		tst.b	MMZ_dango_roll_delay(a0)
		beq.s	.dispatch
		subq.b	#1,MMZ_dango_roll_delay(a0)
.dispatch:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	.states-2(pc,d0.w),d0
		jsr	.states(pc,d0.w)
		jmp	(MarkObjGone).l

.states:	dc.w MMZ_Dango_Test_Fall-.states,MMZ_Dango_Test_Patrol-.states
		dc.w MMZ_Dango_Test_Animate-.states,MMZ_Dango_Test_Curl-.states
		dc.w MMZ_Dango_Test_Animate-.states,MMZ_Dango_Test_BeginRoll-.states
		dc.w MMZ_Dango_Test_Roll-.states,MMZ_Dango_Test_Uncurl-.states
		dc.w MMZ_Dango_Test_Animate-.states,MMZ_Dango_Test_ResumeWalk-.states
		dc.w MMZ_Dango_Test_Rebound-.states
		dc.w MMZ_Dango_Test_FallWalk-.states,MMZ_Dango_Test_FallRoll-.states

; ---------------------------------------------------------------------------
; Settle onto the floor, then enter walking state.
; ---------------------------------------------------------------------------
MMZ_Dango_Test_Fall:
		bsr.w	MMZ_Dango_Test_AirStep
		bpl.s	.return
		move.b	#4,obRoutine(a0)
		bra.w	MMZ_Dango_Test_WalkSpeed
.return:	rts

; Lost current support (not merely a rejected forward step): retain horizontal
; momentum, use the engine gravity, and resume the appropriate body state.
MMZ_Dango_Test_FallWalk:
		bsr.s	MMZ_Dango_Test_AirStep
		bpl.w	MMZ_Dango_Test_Animate
		move.b	#4,obRoutine(a0)
		bra.w	MMZ_Dango_Test_Animate

MMZ_Dango_Test_FallRoll:
		bsr.s	MMZ_Dango_Test_AirStep
		bpl.w	MMZ_Dango_Test_Animate
		move.b	MMZ_dango_air_return(a0),obRoutine(a0)
		cmpi.b	#MMZ_Dango_Rebounding,obRoutine(a0)
		beq.w	MMZ_Dango_Test_Animate
		move.b	#3,obAnim(a0)
		bra.w	MMZ_Dango_Test_Animate

; Return N set on landing, clear while airborne. The floor probe uses the
; current SST height, including the different standing/curled geometries.
MMZ_Dango_Test_AirStep:
		jsr	(ObjectMoveAndFall).l
		tst.w	obVelY(a0)
		bmi.s	.airborne
		jsr	(ObjHitFloor).l
		bgt.s	.airborne
		add.w	d1,obY(a0)
		clr.w	obVelY(a0)
		moveq	#-1,d1
		rts
.airborne:
		moveq	#0,d1
		rts

; ---------------------------------------------------------------------------
; Restore standing geometry and speed after the uncurl animation.
; ---------------------------------------------------------------------------
MMZ_Dango_Test_ResumeWalk:
		move.b	#30,MMZ_dango_roll_delay(a0)
		addq.w	#7,obY(a0)
		move.b	#9,obHeight(a0)
		move.b	#4,obRoutine(a0)
		clr.b	obAnim(a0)
MMZ_Dango_Test_WalkSpeed:
		move.w	#$60,d0
		btst	#0,obSubtype+1(a0)
		beq.s	MMZ_Dango_Test_SetSpeed
		moveq	#$10,d0
MMZ_Dango_Test_SetSpeed:
		btst	#0,obStatus(a0)
		bne.s	.right
		neg.w	d0
.right:
		move.w	d0,obVelX(a0)
		bra.w	MMZ_Dango_Test_Animate

; ---------------------------------------------------------------------------
; Check both players ahead; wind up when either is in the detection envelope.
; ---------------------------------------------------------------------------
MMZ_Dango_Test_Patrol:
		jsr	(ObjHitFloor).l
		cmpi.w	#2,d1
		bgt.s	.fall
		bsr.w	MMZ_Dango_Test_Step
		bmi.s	.reverse
		tst.b	MMZ_dango_roll_delay(a0)
		bne.w	MMZ_Dango_Test_Animate
		tst.w	(Debug_placement_mode).w
		bne.w	MMZ_Dango_Test_Animate
		lea	(v_player).w,a1
		bsr.s	.target
		bcs.s	.windup
		lea	(v_player2).w,a1
		bsr.s	.target
		bcc.w	MMZ_Dango_Test_Animate
.windup:
		move.b	#6,obRoutine(a0)
		move.b	#1,obAnim(a0)
		bra.w	MMZ_Dango_Test_Animate
.fall:
		move.b	#MMZ_Dango_FallingWalk,obRoutine(a0)
		clr.w	obVelY(a0)
		bra.w	MMZ_Dango_Test_FallWalk
.reverse:
		bchg	#0,obStatus(a0)
		neg.w	obVelX(a0)
		bra.w	MMZ_Dango_Test_Animate
.target:
		tst.l	code(a1)
		beq.s	.miss
		cmpi.b	#6,obRoutine(a1)
		bhs.s	.miss
		tst.b	obControl(a1)
		bmi.s	.miss
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		btst	#0,obStatus(a0)
		bne.s	.x
		neg.w	d0
.x:
		cmpi.w	#128,d0
		bhs.s	.miss
		move.w	obY(a1),d0
		sub.w	obY(a0),d0
		addi.w	#128,d0
		tst.w	(Camera_Min_Y_pos).w
		bpl.s	.y
		andi.w	#Level_YWrapMask,d0
.y:
		cmpi.w	#256,d0
		rts
.miss:
		andi.b	#$FE,ccr
		rts

; ---------------------------------------------------------------------------
; Animation-driven transition into the curled body geometry.
; ---------------------------------------------------------------------------
MMZ_Dango_Test_Curl:
		subq.w	#7,obY(a0)
		move.b	#16,obHeight(a0)
		move.b	#10,obRoutine(a0)
		move.b	#2,obAnim(a0)
		bra.w	MMZ_Dango_Test_Animate

; ---------------------------------------------------------------------------
; Enable shell collision and select rolling speed for the variant.
; ---------------------------------------------------------------------------
MMZ_Dango_Test_BeginRoll:
		addq.w	#3,obY(a0)
		move.b	#13,obHeight(a0)
		move.b	#Touch_Size_DangoShell_ID|$C0,obColType(a0)
		move.b	#14,obRoutine(a0)
		move.b	#3,obAnim(a0)
		move.w	#$400,d0
		btst	#0,obSubtype+1(a0)
		beq.w	MMZ_Dango_Test_SetSpeed
		move.w	#$100,d0
		bra.w	MMZ_Dango_Test_SetSpeed

; ---------------------------------------------------------------------------
; A shell rebound shares rolling movement until blocked or stopped.
; ---------------------------------------------------------------------------
MMZ_Dango_Test_Rebound:
		tst.w	obVelX(a0)
		beq.s	MMZ_Dango_Test_Uncurl
MMZ_Dango_Test_Roll:
		jsr	(ObjHitFloor).l
		cmpi.w	#2,d1
		bgt.s	.fall
		bsr.w	MMZ_Dango_Test_Step
		bpl.s	MMZ_Dango_Test_Animate
		bra.s	MMZ_Dango_Test_Uncurl
.fall:
		move.b	obRoutine(a0),MMZ_dango_air_return(a0)
		move.b	#MMZ_Dango_FallingRoll,obRoutine(a0)
		move.b	#4,obAnim(a0)	; looping shell animation, no afRoutine
		clr.w	obVelY(a0)
		bra.w	MMZ_Dango_Test_FallRoll
; ---------------------------------------------------------------------------
; Restore ordinary enemy contact and start the uncurl sequence.
; ---------------------------------------------------------------------------
MMZ_Dango_Test_Uncurl:
		subq.w	#3,obY(a0)
		move.b	#16,obHeight(a0)
		move.b	#Touch_Size_DangoBody_ID,obColType(a0)
		move.b	#18,obRoutine(a0)
		move.b	#5,obAnim(a0)
MMZ_Dango_Test_Animate:
		movea.l	MMZ_dango_anim(a0),a1
		jmp	(AnimateSprite).l

; ---------------------------------------------------------------------------
; Grounded step, following CD's r7/r8 Dango movement routine.
; Apply only X velocity (8.8 -> 16.16); probe the leading collision radius,
; not the sprite bounds. Accept floor corrections from -7 through +6.
; On failure subtract the same displacement, including the fractional X.
; Reject steep uphill angles before committing Y (Mania). The existing
; floor request already returns Primary_Angle; odd values are special markers.
; TEST ONLY: project the nominal speed along the current support angle.
; Both callers have just probed the current floor; odd angle markers use
; the unprojected displacement. The nominal velocity is left unchanged.
; Keep the exact projected delta on the stack for collision rollback.
; Returns d1 = 0 (clear) or -1 (blocked); callers test N.
; ---------------------------------------------------------------------------
MMZ_Dango_Test_Step:
		moveq	#0,d0
		move.b	(Primary_Angle).w,d0
		beq.s	.flat
		btst	#0,d0
		bne.s	.flat
		jsr	(CalcSine).l		; d1 = 8.8 cosine
		tst.w	d1
		bpl.s	.project
		neg.w	d1			; preserve facing direction
.project:
		muls.w	obVelX(a0),d1		; 8.8 * 8.8 = 16.16
		move.l	d1,d0
		bra.s	.move
.flat:
		move.w	obVelX(a0),d0
		ext.l	d0
		lsl.l	#8,d0
.move:
		move.l	d0,-(sp)
		add.l	d0,obX(a0)
		moveq	#0,d3
		move.b	obWidth(a0),d3
		tst.w	obVelX(a0)
		bmi.s	.left
		jsr	(ObjHitWallRight).l
		bra.s	.floor
.left:
		neg.w	d3
		jsr	(ObjHitWallLeft).l
.floor:
		bmi.s	.blocked
		jsr	(ObjHitFloor).l
		move.w	d1,d0
		addq.w	#7,d0
		cmpi.w	#14,d0
		bhs.s	.blocked
		move.b	(Primary_Angle).w,d0
		btst	#0,d0
		bne.s	.commit
		tst.w	obVelX(a0)
		bmi.s	.uphillLeft
		cmpi.b	#$81,d0
		blo.s	.commit
		cmpi.b	#$EF,d0
		bls.s	.blocked
		bra.s	.commit
.uphillLeft:
		cmpi.b	#$10,d0
		bls.s	.commit
		cmpi.b	#$80,d0
		blo.s	.blocked
.commit:
		add.w	d1,obY(a0)
		addq.l	#4,sp
		moveq	#0,d1
		rts
.blocked:
		move.l	(sp)+,d0
		sub.l	d0,obX(a0)
		moveq	#-1,d1
		rts

