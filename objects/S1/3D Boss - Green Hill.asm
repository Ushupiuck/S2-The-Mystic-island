; ---------------------------------------------------------------------------
; Object 3D - Eggman (GHZ)
; S1 timed flight, pendulum and escape; staged weapon deployment and breakup
; adapted from S3&K's Sky Sanctuary boss.
; ---------------------------------------------------------------------------
BGHZ_WeaponReady = objoff_30	; byte: set by the fully extended chain
BGHZ_BreakTimer = objoff_31	; byte: boss updates since the first explosion was created
BGHZ_Phase = objoff_32		; ship flight, defeat and escape
BGHZ_BaseX = BossPod_BaseX		; longs: ObjectMove_Reserved2's unbobbed position
BGHZ_Parent = BossPod_Parent		; long: face/exhaust -> ship
BGHZ_BaseY = BossPod_BaseY
BGHZ_Timer = objoff_40		; word: flight/wait/defeat/recovery timer
BGHZ_FlashTimer = BossPod_FlashTimer	; byte: remaining invulnerable frames
BGHZ_BobAngle = objoff_43		; byte: vertical sine phase

BGHZ_Approach = 2
BGHZ_Deploy = 4
BGHZ_Patrol = 6
BGHZ_Explode = 8
BGHZ_Recover = $A
BGHZ_Escape = $C
BGHZ_CenterX = boss_ghz_x+$A0
BGHZ_ChainBreakDelay = 64		; HCZ/MGZ/CNZ-style defeat wait before releasing attached parts

Obj3D:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	BGHZ_Index(pc,d0.w),d1
		jmp	BGHZ_Index(pc,d1.w)
; ===========================================================================
BGHZ_Index:	dc.w BGHZ_Main-BGHZ_Index
		dc.w BGHZ_ShipMain-BGHZ_Index
		dc.w BGHZ_FaceMain-BGHZ_Index
		dc.w BGHZ_FlameMain-BGHZ_Index

BGHZ_Main:	; Routine 0
		bsr.w	BossPod_Init
		beq.s	BGHZ_ShipMain
		rts

BGHZ_ShipMain:	; Routine 2
		moveq	#0,d0
		move.b	BGHZ_Phase(a0),d0
		move.w	BGHZ_ShipIndex(pc,d0.w),d1
		jsr	BGHZ_ShipIndex(pc,d1.w)
		tst.l	code(a0)		; the escape state may have deleted the ship
		beq.s	.return
		bsr.w	BGHZ_UpdatePosition
		bsr.w	BGHZ_CheckHits
		bra.w	BGHZ_Animate
.return:
		rts
; ===========================================================================
BGHZ_ShipIndex:	dc.w BGHZ_ShipStart-BGHZ_ShipIndex
		dc.w BGHZ_MakeBall-BGHZ_ShipIndex
		dc.w BGHZ_ShipWait-BGHZ_ShipIndex
		dc.w BGHZ_ShipMove-BGHZ_ShipIndex
		dc.w BGHZ_ShipExplode-BGHZ_ShipIndex
		dc.w BGHZ_ShipRecover-BGHZ_ShipIndex
		dc.w BGHZ_ShipEscape-BGHZ_ShipIndex
; ===========================================================================

BGHZ_ShipStart:
		move.w	#$100,obVelY(a0)
		jsr	(ObjectMove_Reserved2).l
		cmpi.w	#boss_ghz_y+$38,BGHZ_BaseY(a0)
		blo.s	.return
		clr.w	obVelY(a0)
		move.b	#BGHZ_Approach,BGHZ_Phase(a0)
.return:
		rts
; ---------------------------------------------------------------------------

BGHZ_MakeBall:
		cmpi.w	#BGHZ_CenterX,BGHZ_BaseX(a0)
		bls.s	.make_ball
		move.w	#-$100,obVelX(a0)
		move.w	#-$40,obVelY(a0)
		jsr	(ObjectMove_Reserved2).l
		cmpi.w	#BGHZ_CenterX,BGHZ_BaseX(a0)
		bhi.s	.return
.make_ball:
		move.w	#BGHZ_CenterX,BGHZ_BaseX(a0)
		clr.w	obVelX(a0)
		clr.w	obVelY(a0)
		jsr	(FindNextFreeObj).l
		bne.s	.return			; stay at the anchor and retry
		move.l	#Obj48,code(a1)
		move.w	BGHZ_BaseX(a0),obX(a1)
		move.w	BGHZ_BaseY(a0),obY(a1)
		move.l	a0,BGHZ_Parent(a1)
		move.b	#BGHZ_Deploy,BGHZ_Phase(a0)
		move.w	#120-1,BGHZ_Timer(a0)	; S1's opening pause includes weapon deployment
.return:
		rts
; ---------------------------------------------------------------------------

BGHZ_ShipWait:
		subq.w	#1,BGHZ_Timer(a0)
		bpl.s	.return
		tst.b	BGHZ_WeaponReady(a0)
		bne.s	.start_pass
		clr.w	BGHZ_Timer(a0)		; a full chain pool can retry indefinitely
		rts
.start_pass:
		move.b	#BGHZ_Patrol,BGHZ_Phase(a0)
		move.w	#64-1,BGHZ_Timer(a0)
		move.w	#$100,obVelX(a0)
		cmpi.w	#BGHZ_CenterX,BGHZ_BaseX(a0)
		bne.s	.face_direction
		move.w	#128-1,BGHZ_Timer(a0)	; first pass: quarter speed from the center
		move.w	#$40,obVelX(a0)
.face_direction:
		btst	#0,obStatus(a0)
		bne.s	.return
		neg.w	obVelX(a0)
.return:
		rts
; ---------------------------------------------------------------------------

BGHZ_ShipMove:
		subq.w	#1,BGHZ_Timer(a0)
		bmi.s	.turn
		jmp	(ObjectMove_Reserved2).l
.turn:
		bchg	#0,obStatus(a0)
		move.w	#64-1,BGHZ_Timer(a0)
		move.b	#BGHZ_Deploy,BGHZ_Phase(a0)
		clr.w	obVelX(a0)
		rts
; ---------------------------------------------------------------------------

BGHZ_UpdatePosition:
		move.b	BGHZ_BobAngle(a0),d0
		jsr	(CalcSine).l
		asr.w	#6,d0
		add.w	BGHZ_BaseY(a0),d0
		move.w	d0,obY(a0)
		move.w	BGHZ_BaseX(a0),obX(a0)
		addq.b	#2,BGHZ_BobAngle(a0)
		rts
; ---------------------------------------------------------------------------

BGHZ_CheckHits:
		cmpi.b	#BGHZ_Explode,BGHZ_Phase(a0)
		bhs.s	.return
		tst.b	obStatus(a0)
		bmi.s	BGHZ_Defeat
		bra.w	BossPod_Flash
.return:
		rts
; ---------------------------------------------------------------------------

BGHZ_Defeat:
		bsr.w	BossPod_EndFlash
		clr.b	obColType(a0)
		clr.b	BGHZ_BreakTimer(a0)
		clr.w	obVelX(a0)
		clr.w	obVelY(a0)
		moveq	#100,d0
		jsr	(AddPoints).l
		move.b	#BGHZ_Explode,BGHZ_Phase(a0)
		move.w	#$B3,BGHZ_Timer(a0)
		move.w	#CmdID_FadeOut,d0
		jmp	(PlayMusic).l
; ---------------------------------------------------------------------------

BGHZ_ShipExplode:
		tst.b	BossBurst_Started(a0)	; bit 7: a burst was actually created
		bpl.s	.explode
		cmpi.b	#BGHZ_ChainBreakDelay,BGHZ_BreakTimer(a0)
		bhs.s	.explode
		addq.b	#1,BGHZ_BreakTimer(a0)
.explode:
		subq.w	#1,BGHZ_Timer(a0)
		bmi.s	.recover
		moveq	#BossExplosion_GHZ,d0
		jmp	(BossExplosion_Start).l
.recover:
		bset	#0,obStatus(a0)
		bclr	#7,obStatus(a0)
		move.b	#BGHZ_Recover,BGHZ_Phase(a0)
		move.w	#-$26,BGHZ_Timer(a0)
		move.b	#1,(Boss_defeated_flag).w
		rts
; ---------------------------------------------------------------------------

BGHZ_ShipRecover:
		addq.w	#1,BGHZ_Timer(a0)
		beq.s	.stop
		bpl.s	.rise
		addi.w	#$18,obVelY(a0)
		jmp	(ObjectMove_Reserved2).l
.rise:
		cmpi.w	#$30,BGHZ_Timer(a0)
		blo.s	.accelerate
		beq.s	.music
		cmpi.w	#$38,BGHZ_Timer(a0)
		blo.s	.move
		move.b	#BGHZ_Escape,BGHZ_Phase(a0)
		bra.s	.move
.accelerate:
		subq.w	#8,obVelY(a0)
		bra.s	.move
.music:
		moveq	#plcid_Explode,d0
		jsr	(LoadPLC).l		; capsule explosions reuse the ordinary bank
		moveq	#plcid_GHZAnimals,d0
		jsr	(LoadPLC).l		; the large effect also overlaps animal bank 1
		clr.b	(f_lockscreen).w
		jsr	(GetLevelMusic).l
		jsr	(PlayMusic).l
.stop:
		clr.w	obVelY(a0)
.move:
		jmp	(ObjectMove_Reserved2).l
; ---------------------------------------------------------------------------

BGHZ_ShipEscape:
		move.w	#$400,obVelX(a0)
		move.w	#-$40,obVelY(a0)
		cmpi.w	#boss_ghz_end,(v_limitright2).w
		bhs.s	.check_visible
		addq.w	#2,(v_limitright2).w
		jmp	(ObjectMove_Reserved2).l
.check_visible:
		tst.b	obRender(a0)
		bpl.w	BGHZ_Delete
		jmp	(ObjectMove_Reserved2).l
; ===========================================================================

BGHZ_FaceMain:	; Routine 4
		movea.l	BGHZ_Parent(a0),a1
		cmpi.l	#Obj3D,code(a1)
		bne.w	BGHZ_Delete
		cmpi.b	#2,obRoutine(a1)
		bne.w	BGHZ_Delete
		moveq	#BossFace_Normal,d1
		cmpi.b	#BGHZ_Explode,BGHZ_Phase(a1)
		bhs.s	.defeated
		tst.b	BGHZ_FlashTimer(a1)
		bne.s	.hurt
		cmpi.b	#BGHZ_Deploy,BGHZ_Phase(a1)
		bne.s	.check_player
		cmpi.w	#BGHZ_CenterX,BGHZ_BaseX(a1)
		beq.s	.laugh
.check_player:
		cmpi.b	#4,(v_player+obRoutine).w
		bhs.s	.laugh
		tst.l	(v_player2+code).w
		beq.s	.animate
		cmpi.b	#4,(v_player2+obRoutine).w
		blo.s	.animate
.laugh:
		moveq	#BossFace_Laugh,d1
		bra.s	.animate
.hurt:
		moveq	#BossFace_Hurt,d1
		bra.s	.animate
.defeated:
		tst.w	obSubtype(a0)	; EggRobo holds its source defeated pose
		bne.s	.burnt
		moveq	#BossFace_Hurt,d1	; S1 alternates hit/normal during the explosions
		cmpi.b	#BGHZ_Recover,BGHZ_Phase(a1)
		blo.s	.animate
.burnt:
		moveq	#BossFace_Burnt,d1
		cmpi.b	#BGHZ_Escape,BGHZ_Phase(a1)
		blo.s	.animate
		moveq	#BossFace_Panic,d1
.animate:
		move.b	d1,obAnim(a0)
		jmp	(BossFace_Display).l
; ---------------------------------------------------------------------------

BGHZ_FlameMain:	; Routine 6
		movea.l	BGHZ_Parent(a0),a1
		cmpi.l	#Obj3D,code(a1)
		bne.w	BGHZ_Delete
		cmpi.b	#2,obRoutine(a1)
		bne.w	BGHZ_Delete
		move.b	#BossExhaust_Off,obAnim(a0)
		cmpi.b	#BGHZ_Escape,BGHZ_Phase(a1)
		beq.s	.escape
		tst.w	obVelX(a1)
		beq.s	.display
		move.b	#BossExhaust_Cruise,obAnim(a0)
		bra.s	.display
.escape:
		move.b	#BossExhaust_Escape,obAnim(a0)
.display:
		jmp	(BossExhaust_Display).l

BGHZ_Animate:
		lea	Ani_Eggman(pc),a1
		jmp	(BossChild_Animate).l
; ---------------------------------------------------------------------------

BGHZ_Delete:
		jmp	(DeleteObject).l
