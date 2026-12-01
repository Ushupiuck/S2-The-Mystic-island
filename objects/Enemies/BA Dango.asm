; ===========================================================================
; Object BA - Dango (Metallic Madness).
; The two shells share one state machine and use the existing Act 2
; atlas. Physics, animation and combat stay in the same SST.
; ===========================================================================

MMZ_dango_anim = objoff_30
MMZ_Dango_Rebounding = $16

; ---------------------------------------------------------------------------
; Initialize fast/slow variants from subtype bit 0; suppress in Good Future.
; ---------------------------------------------------------------------------
MMZ_Dango:
		cmpi.b	#2,(Current_Timezone).w
		bne.s	.setup
		jmp	(DeleteObject).l
.setup:
		move.l	#MMZ_Dango_Run,code(a0)
		move.b	#2,obRoutine(a0)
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
MMZ_Dango_Run:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	.states-2(pc,d0.w),d0
		jsr	.states(pc,d0.w)
		jmp	(MarkObjGone).l

.states:	dc.w MMZ_Dango_Fall-.states,MMZ_Dango_Patrol-.states
		dc.w MMZ_Dango_Animate-.states,MMZ_Dango_Curl-.states
		dc.w MMZ_Dango_Animate-.states,MMZ_Dango_BeginRoll-.states
		dc.w MMZ_Dango_Roll-.states,MMZ_Dango_Uncurl-.states
		dc.w MMZ_Dango_Animate-.states,MMZ_Dango_ResumeWalk-.states
		dc.w MMZ_Dango_Rebound-.states

; ---------------------------------------------------------------------------
; Settle onto the floor, then enter walking state.
; ---------------------------------------------------------------------------
MMZ_Dango_Fall:
		addq.w	#1,obY(a0)
		jsr	(ObjHitFloor).l
		bpl.s	.return
		add.w	d1,obY(a0)
		move.b	#4,obRoutine(a0)
		bra.s	MMZ_Dango_WalkSpeed
.return:	rts

; ---------------------------------------------------------------------------
; Restore standing geometry and speed after the uncurl animation.
; ---------------------------------------------------------------------------
MMZ_Dango_ResumeWalk:
		addq.w	#7,obY(a0)
		move.b	#9,obHeight(a0)
		move.b	#4,obRoutine(a0)
		clr.b	obAnim(a0)
MMZ_Dango_WalkSpeed:
		move.w	#$60,d0
		btst	#0,obSubtype+1(a0)
		beq.s	MMZ_Dango_SetSpeed
		moveq	#$10,d0
MMZ_Dango_SetSpeed:
		btst	#0,obStatus(a0)
		bne.s	.right
		neg.w	d0
.right:
		move.w	d0,obVelX(a0)
		bra.w	MMZ_Dango_Animate

; ---------------------------------------------------------------------------
; Check both players ahead; wind up when either is in the detection envelope.
; ---------------------------------------------------------------------------
MMZ_Dango_Patrol:
		bsr.w	MMZ_Dango_Step
		bmi.s	.reverse
		tst.w	(Debug_placement_mode).w
		bne.w	MMZ_Dango_Animate
		lea	(v_player).w,a1
		bsr.s	.target
		bcs.s	.windup
		lea	(v_player2).w,a1
		bsr.s	.target
		bcc.w	MMZ_Dango_Animate
.windup:
		move.b	#6,obRoutine(a0)
		move.b	#1,obAnim(a0)
		bra.w	MMZ_Dango_Animate
.reverse:
		bchg	#0,obStatus(a0)
		neg.w	obVelX(a0)
		bra.w	MMZ_Dango_Animate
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
MMZ_Dango_Curl:
		subq.w	#7,obY(a0)
		move.b	#16,obHeight(a0)
		move.b	#10,obRoutine(a0)
		move.b	#2,obAnim(a0)
		bra.s	MMZ_Dango_Animate

; ---------------------------------------------------------------------------
; Enable shell collision and select rolling speed for the variant.
; ---------------------------------------------------------------------------
MMZ_Dango_BeginRoll:
		addq.w	#3,obY(a0)
		move.b	#13,obHeight(a0)
		move.b	#Touch_Size_DangoShell_ID|$C0,obColType(a0)
		move.b	#14,obRoutine(a0)
		move.b	#3,obAnim(a0)
		move.w	#$400,d0
		btst	#0,obSubtype+1(a0)
		beq.w	MMZ_Dango_SetSpeed
		move.w	#$100,d0
		bra.w	MMZ_Dango_SetSpeed

; ---------------------------------------------------------------------------
; A shell rebound shares rolling movement until blocked or stopped.
; ---------------------------------------------------------------------------
MMZ_Dango_Rebound:
		tst.w	obVelX(a0)
		beq.s	MMZ_Dango_Uncurl
MMZ_Dango_Roll:
		bsr.s	MMZ_Dango_Step
		bpl.s	MMZ_Dango_Animate
; ---------------------------------------------------------------------------
; Restore ordinary enemy contact and start the uncurl sequence.
; ---------------------------------------------------------------------------
MMZ_Dango_Uncurl:
		subq.w	#3,obY(a0)
		move.b	#16,obHeight(a0)
		move.b	#Touch_Size_DangoBody_ID,obColType(a0)
		move.b	#18,obRoutine(a0)
		move.b	#5,obAnim(a0)
MMZ_Dango_Animate:
		movea.l	MMZ_dango_anim(a0),a1
		jmp	(AnimateSprite).l

; ---------------------------------------------------------------------------
; Grounded step, following CD's r7/r8 Dango movement routine.
; Apply only X velocity (8.8 -> 16.16); probe the leading collision radius,
; not the sprite bounds. Accept floor corrections from -7 through +6.
; On failure subtract the same displacement, including the fractional X.
; Returns d1 = 0 (clear) or -1 (blocked); callers test N.
; ---------------------------------------------------------------------------
MMZ_Dango_Step:
		move.w	obVelX(a0),d0
		ext.l	d0
		lsl.l	#8,d0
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
		add.w	d1,obY(a0)
		moveq	#0,d1
		rts
.blocked:
		move.w	obVelX(a0),d0
		ext.l	d0
		lsl.l	#8,d0
		sub.l	d0,obX(a0)
		moveq	#-1,d1
		rts

; The special touch type routes only a curled shell here. The ordinary
; enemy response still handles upright contact and Tails's flight attack.
MMZ_Dango_Touch:
		btst	#status.player.rolling,obStatus(a0)
		bne.s	.bounce
		jmp	(Touch_Enemy).l
.bounce:
		move.w	obX(a0),d1
		sub.w	obX(a1),d1
		move.w	obY(a0),d2
		sub.w	obY(a1),d2
		jsr	(CalcAngle).l
		jsr	(CalcSine).l
		muls.w	#$700,d1
		asr.l	#8,d1
		muls.w	#$700,d0
		asr.l	#8,d0
		move.w	d1,obVelX(a0)
		move.w	d0,obVelY(a0)
		neg.w	d1
		move.w	d1,obVelX(a1)
		bset	#status.player.in_air,obStatus(a0)
		bclr	#status.player.on_object,obStatus(a0)
		bclr	#status.player.pushing,obStatus(a0)
		clr.b	jumping(a0)
		move.b	#MMZ_Dango_Rebounding,obRoutine(a1)
		move.b	#4,obAnim(a1)
		rts

; ---------------------------------------------------------------------------
; Animation scripts for the normal and slow variants.
; ---------------------------------------------------------------------------
Ani_MMZ_Dango:
		dc.w .walk-*,.wait-Ani_MMZ_Dango,.curl-Ani_MMZ_Dango,.roll-Ani_MMZ_Dango
		dc.w .bounce-Ani_MMZ_Dango,.uncurl-Ani_MMZ_Dango
.walk:		dc.b 9,0,1,afEnd
.wait:		dc.b 0,0,afRoutine
.curl:		dc.b 3,4,4,5,afRoutine
.roll:		dc.b 4,2,3,2,3,2,3,afRoutine
.bounce:	dc.b 4,2,3,afEnd
.uncurl:	dc.b 4,5,4,4,afRoutine
		even

Ani_MMZ_DangoSlow:
		dc.w .walk-*,.wait-Ani_MMZ_DangoSlow,.curl-Ani_MMZ_DangoSlow,.roll-Ani_MMZ_DangoSlow
		dc.w .bounce-Ani_MMZ_DangoSlow,.uncurl-Ani_MMZ_DangoSlow
.walk:		dc.b 29,0,1,afEnd
.wait:		dc.b 59,0,afRoutine
.curl:		dc.b 9,4,4,5,afRoutine
.roll:		dc.b 9,2,3,2,3,2,3,2,3,2,3,2,3,afRoutine
.bounce:	dc.b 9,2,3,afEnd
.uncurl:	dc.b 9,5,4,4,afRoutine
		even

Map_MMZ_Dango:	binclude "mappings/sprite/MMZ Dango 1.bin"
		even
Map_MMZ_DangoSlow:	binclude "mappings/sprite/MMZ Dango 2.bin"
		even

