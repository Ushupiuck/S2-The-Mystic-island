; ===========================================================================
; Object B9 - Time Generator (Metallic Madness).
; Non-enemy time-travel objective; currently uses the resident MMZ atlas.
; ===========================================================================

; The working machine exists in the Past until the act's future is repaired.
; CD's contact envelope reaches past its solid body, including on top.
timegen_break_frame = objoff_30	; word: first update of the break
TimeGenerator_BodyHalfWidth = $22
TimeGenerator_BodyHalfHeight = $20
TimeGenerator_BurstEnd = $28+8

; ---------------------------------------------------------------------------
; Select the era-dependent pose and enable the working Past machine only.
; ---------------------------------------------------------------------------
TimeGenerator:
		move.l	#Map_TimeGenerator,obMap(a0)
		move.w	#ArtTile_MMZ_Atlas,obGfx(a0)
		move.w	#$200,obPriority(a0)
		move.b	#Map_TimeGenerator_height,height_pixels(a0)
		move.b	#Map_TimeGenerator_width,width_pixels(a0)
		ori.b	#4,obRender(a0)
		move.l	#TimeGenerator_Dormant,code(a0)
		cmpi.b	#1,(Current_Timezone).w
		beq.s	.past
		move.b	#2,obFrame(a0)
		cmpi.b	#2,(Current_Timezone).w
		beq.s	.restored
		tst.b	(TimeWarp_GoodFuture).l
		beq.s	TimeGenerator_Dormant
.restored:
		clr.b	obFrame(a0)
		bra.s	TimeGenerator_Dormant
.past:
		move.b	#1,obFrame(a0)
		tst.b	(TimeWarp_GoodFuture).l
		bne.s	TimeGenerator_Dormant
		move.l	#TimeGenerator_Active,code(a0)
		move.b	#2,obRoutine(a0)
		move.b	#3,obFrame(a0)
		move.b	#$C0|Touch_Size_TimeGenerator_ID,obColType(a0)
		subi.w	#16,obY(a0)
		bra.s	TimeGenerator_Active

; ---------------------------------------------------------------------------
; Decorative state: display and normal placement culling, no active collision.
; ---------------------------------------------------------------------------
TimeGenerator_Dormant:
		jmp	(MarkObjGone).l

; Standard rolling, spindash, invincibility and flight attacks break a
; working machine. Ordinary contact can safely stand on or push its body.
TimeGenerator_Touch:
		cmpi.b	#2,obRoutine(a1)
		bne.s	.return
		jsr	(Player_AttacksOnContact).l
		bcc.s	.return
		move.b	#4,obRoutine(a1)
.return:
		rts

; ---------------------------------------------------------------------------
; Process the break request before solid collision and running animation.
; ---------------------------------------------------------------------------
TimeGenerator_Active:
		cmpi.b	#4,obRoutine(a0)
		beq.s	TimeGenerator_Break
		moveq	#TimeGenerator_BodyHalfWidth+sonic_solid_width,d1
		moveq	#TimeGenerator_BodyHalfHeight,d2
		moveq	#TimeGenerator_BodyHalfHeight+1,d3
		move.w	obX(a0),d4
		jsr	(SolidObject_Always).l
		lea	Ani_TimeGenerator(pc),a1
		jsr	(AnimateSprite).l
		bra.s	TimeGenerator_Dormant

; ---------------------------------------------------------------------------
; Release riders, set the Good Future flag, and start the timed burst once.
; ---------------------------------------------------------------------------
TimeGenerator_Break:
		clr.b	obColType(a0)
		jsr	(ReleaseObjectRiders).l
		move.b	#1,(TimeWarp_GoodFuture).l
		move.l	#TimeGenerator_Explode,code(a0)
		move.b	#7,obFrame(a0)
		move.w	(Timer_frames).w,timegen_break_frame(a0)
		bsr.s	TimeGenerator_Explode
		moveq	#15,d0
		jmp	(AddPoints).l

; ---------------------------------------------------------------------------
; Use elapsed global frames to schedule bursts; restore the broken Past pose.
; ---------------------------------------------------------------------------
TimeGenerator_Explode:
		move.w	timegen_break_frame(a0),d0
		move.w	(Timer_frames).w,d1
		sub.w	d0,d1
		cmpi.w	#TimeGenerator_BurstEnd,d1
		bhs.s	.finished
		lea	TimeGenerator_Bursts(pc),a2
		jmp	(BossExplosion_StartPattern).l
.finished:
		move.l	#TimeGenerator_Dormant,code(a0)
		move.b	#1,obFrame(a0)
		addi.w	#16,obY(a0)
		bra.w	TimeGenerator_Dormant

; Frame and signed X/Y offsets from CD's Metallic Madness generator.
TimeGenerator_Bursts:
		dc.l FieryExplosion
		dc.b 1,0,0
		dc.b 2,-40,-20
		dc.b 3,28,10
		dc.b 4,18,-18
		dc.b 5,-18,-10
		dc.b 6,8,-8
		dc.b 8,-18,14
		dc.b $A,-10,10
		dc.b $C,30,-10
		dc.b $F,0,-18
		dc.b $12,20,-10
		dc.b $14,-10,18
		dc.b $16,8,23
		dc.b $19,13,-10
		dc.b $1A,23,-22
		dc.b $1C,-3,-25
		dc.b $1E,10,20
		dc.b $20,-10,2
		dc.b $22,30,-8
		dc.b $23,13,-10
		dc.b $28,-10,10
		dc.b $FF
		even

; ---------------------------------------------------------------------------
; Working-machine animation and sprite mappings.
; ---------------------------------------------------------------------------
Ani_TimeGenerator:
		dc.w .on-Ani_TimeGenerator
.on:		dc.b 3,3,4,5,6,$FF
		even

Map_TimeGenerator:
		binclude "mappings/sprite/MMZ Generator.bin"
		even
