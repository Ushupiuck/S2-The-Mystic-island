; ---------------------------------------------------------------------------
; Object $77 - Labyrinth Zone, Act 3. Flight path and pacing from Sonic 1
; (_incObj/77 Boss - Labyrinth.asm). Catching up at the exit wins the chase.
; ---------------------------------------------------------------------------
BLZ_Broken = objoff_30		; eight hits scored, continue the climb
BLZ_Phase = objoff_32
BLZ_Timer = objoff_40
BLZ_Angle = objoff_43
BLZ_Escape = $E

BossLabyrinth:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	.index(pc,d0.w),d1
		jmp	.index(pc,d1.w)
.index:		dc.w BLZ_Init-.index, BLZ_Ship-.index, BLZ_Face-.index, BLZ_Exhaust-.index

BLZ_Init:
		move.w	#boss_lz_x+$30,obX(a0)
		move.w	#boss_lz_y+$500,obY(a0)
		bsr.w	BossPod_Init
		bne.s	BLZ_Return
BLZ_Ship:
		moveq	#0,d0
		move.b	BLZ_Phase(a0),d0
		move.w	.index(pc,d0.w),d1
		jmp	.index(pc,d1.w)
.index:		dc.w BLZ_Wait-.index, BLZ_Launch-.index, BLZ_EnterShaft-.index
		dc.w BLZ_Climb-.index, BLZ_ExitShaft-.index, BLZ_Hover-.index
		dc.w BLZ_Turn-.index, BLZ_Flee-.index
BLZ_Return:
		rts

BLZ_Wait:
		cmpi.w	#boss_lz_x-$40,(v_player+obX).w
		blo.w	BLZ_Draw
		move.w	#$60,obVelX(a0)
		move.w	#-$180,obVelY(a0)
		bra.s	BLZ_Next

BLZ_Launch:
		move.w	#boss_lz_x+$68,d0
		move.w	#boss_lz_y+$440,d1
		bsr.s	BLZ_Waypoint
		bne.w	BLZ_Move
		move.w	#$140,obVelX(a0)
		move.w	#-$200,obVelY(a0)
		bra.s	BLZ_Next

BLZ_EnterShaft:
		move.w	#boss_lz_x+$90,d0
		move.w	#boss_lz_y+$400,d1
		bsr.s	BLZ_Waypoint
		bne.w	BLZ_Move
		move.w	#-$180,obVelY(a0)
BLZ_Next:
		addq.b	#2,BLZ_Phase(a0)
		bra.w	BLZ_Move

; Stop each axis independently. Z set once both have reached the corner.
BLZ_Waypoint:
		cmp.w	BossPod_BaseX(a0),d0
		bhi.s	.check_y
		move.w	d0,BossPod_BaseX(a0)
		clr.w	obVelX(a0)
.check_y:
		cmp.w	BossPod_BaseY(a0),d1
		blt.s	.moving
		move.w	d1,BossPod_BaseY(a0)
		clr.w	obVelY(a0)
.moving:
		tst.l	obVelX(a0)
		rts

BLZ_Climb:
		cmpi.w	#boss_lz_y+$40,BossPod_BaseY(a0)
		bgt.s	.sway
		move.w	#boss_lz_y+$40,BossPod_BaseY(a0)
		move.w	#$140,obVelX(a0)
		move.w	#-$80,obVelY(a0)
		tst.b	BLZ_Broken(a0)
		beq.s	BLZ_Next
		asl.w	obVelX(a0)
		asl.w	obVelY(a0)
		bra.s	BLZ_Next
.sway:
		addq.b	#2,BLZ_Angle(a0)
		move.b	BLZ_Angle(a0),d0
		jsr	(CalcSine).l
		bset	#0,obStatus(a0)
		tst.w	d1
		bpl.s	.right
		bclr	#0,obStatus(a0)
.right:
		asr.w	#4,d0
		add.w	BossPod_BaseX(a0),d0
		move.w	d0,obX(a0)
		; Ease off at 72 and 112 pixels above P1. Wait at 152.
		move.w	obVelY(a0),d0
		move.w	(v_player+obY).w,d1
		sub.w	obY(a0),d1
		cmpi.w	#$48,d1
		blt.s	.rise
		asr.w	#1,d0
		cmpi.w	#$70,d1
		blo.s	.rise
		asr.w	#1,d0
		cmpi.w	#$98,d1
		blo.s	.rise
		moveq	#0,d0
.rise:
		tst.b	BLZ_Broken(a0)
		beq.s	.step
		add.w	d0,d0
.step:
		ext.l	d0
		asl.l	#8,d0
		add.l	d0,BossPod_BaseY(a0)
		move.w	BossPod_BaseY(a0),obY(a0)
		bra.w	BLZ_Draw

BLZ_ExitShaft:
		move.w	#boss_lz_x+$16C,d0
		move.w	#boss_lz_y,d1
		bsr.w	BLZ_Waypoint
		bne.w	BLZ_Move
		bclr	#0,obStatus(a0)
		bra.w	BLZ_Next

BLZ_Hover:
		tst.b	BLZ_Broken(a0)
		bne.s	.release
		cmpi.w	#boss_lz_x+$E8,(v_player+obX).w
		blt.w	BLZ_Draw
		cmpi.w	#boss_lz_y+$30,(v_player+obY).w
		bgt.w	BLZ_Draw
		move.b	#$32,BLZ_Timer(a0)
.release:
		; A fast player can press the capsule before the pod reaches the top.
		; The switch clears the lock and owns the open state and tally music.
		tst.b	(f_lockscreen).w
		beq.s	.turn
		clr.b	(f_lockscreen).w
		move.b	#1,(Boss_defeated_flag).w
		cmpi.w	#12,(v_air).w
		blo.s	.turn			; keep the air warning until surfacing
		jsr	(GetLevelMusic).l
		jsr	(PlayMusic).l
.turn:
		bset	#0,obStatus(a0)
		bra.w	BLZ_Next

BLZ_Turn:
		tst.b	BLZ_Broken(a0)
		bne.s	.leave
		subq.b	#1,BLZ_Timer(a0)
		bne.s	BLZ_Draw
.leave:
		bsr.w	BossPod_EndFlash
		clr.b	obColType(a0)
		move.w	#$400,obVelX(a0)
		move.w	#-$40,obVelY(a0)
		bra.w	BLZ_Next

BLZ_Flee:
		cmpi.w	#boss_lz_end,(Camera_Max_X_pos).w
		bhs.s	.visible
		addq.w	#2,(Camera_Max_X_pos).w
		move.w	(Camera_Max_X_pos).w,(Tails_Max_X_pos).w
		bra.s	BLZ_Move
.visible:
		tst.b	obRender(a0)
		bpl.w	BLZ_Delete
BLZ_Move:
		jsr	(ObjectMove_Reserved2).l
		move.w	BossPod_BaseX(a0),obX(a0)
		move.w	BossPod_BaseY(a0),obY(a0)
BLZ_Draw:
		cmpi.b	#BLZ_Escape,BLZ_Phase(a0)
		beq.s	.animate
		bsr.s	BLZ_CheckHits
.animate:
		lea	Ani_Eggman(pc),a1
		jmp	(BossChild_Animate).l

BLZ_CheckHits:
		tst.b	BLZ_Broken(a0)
		bne.s	.burst
		tst.b	obStatus(a0)
		bpl.w	BossPod_Flash
		bsr.w	BossPod_EndFlash
		clr.b	obColType(a0)
		st	BLZ_Broken(a0)
		moveq	#100,d0
		jmp	(AddPoints).l
.burst:
		; S1's eight-frame cadence, using the already resident fiery explosion.
		move.w	(Timer_frames).w,d0
		andi.w	#7,d0
		bne.s	.return
		jsr	(FindFreeObj).l
		bne.s	.return
		move.l	#FieryExplosion,code(a1)
		jsr	(RandomNumber).l
		andi.w	#$3F3F,d0
		moveq	#0,d1
		move.b	d0,d1
		subi.w	#$20,d1
		add.w	obX(a0),d1
		move.w	d1,obX(a1)
		lsr.w	#8,d0
		subi.w	#$20,d0
		add.w	obY(a0),d0
		move.w	d0,obY(a1)
.return:
		rts

BLZ_Face:
		movea.l	BossPod_Parent(a0),a1
		cmpi.l	#BossLabyrinth,code(a1)
		bne.s	BLZ_Delete
		cmpi.b	#2,obRoutine(a1)
		bne.s	BLZ_Delete
		moveq	#BossFace_Panic,d1
		cmpi.b	#BLZ_Escape,BLZ_Phase(a1)
		beq.s	.display
		moveq	#BossFace_Burnt,d1
		tst.b	BLZ_Broken(a1)
		bne.s	.display
		moveq	#BossFace_Hurt,d1
		tst.b	BossPod_FlashTimer(a1)
		bne.s	.display
		moveq	#BossFace_Normal,d1
		cmpi.b	#4,(v_player+obRoutine).w
		blo.s	.display
		moveq	#BossFace_Laugh,d1
.display:
		move.b	d1,obAnim(a0)
		jmp	(BossFace_Display).l

BLZ_Exhaust:
		movea.l	BossPod_Parent(a0),a1
		cmpi.l	#BossLabyrinth,code(a1)
		bne.s	BLZ_Delete
		cmpi.b	#2,obRoutine(a1)
		bne.s	BLZ_Delete
		move.b	#BossExhaust_Off,obAnim(a0)
		cmpi.b	#BLZ_Escape,BLZ_Phase(a1)
		bne.s	.display
		move.b	#BossExhaust_Escape,obAnim(a0)
.display:
		jmp	(BossExhaust_Display).l
BLZ_Delete:
		jmp	(DeleteObject).l
