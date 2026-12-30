; MD CPU: Scrap Madness 2, after Mecha Sonic. Adapted from s1disasm AS
; objects 82/83. The floor owns solidity for both actors and shrinks from
; the left. Four independent pieces per broken block are optional effects.
SMZ_ExitWalk	= 2	; Dynamic_Resize_Routine after the arena
SMZ_ExitPress	= 3	; Eggman's shoes meet the raised switch
SMZ_ExitBreak	= 4	; Eggman has landed, arm the pit transition
SMZ_ExitX	= $2050
SMZ_ExitY	= $510
SMZ_ExitGap	= SMZ_ExitX-$50
SMZ_ExitTimer	= objoff_30	; Eggman's word delay

SMZ_ExitGround	= SMZ_ExitY+$B0
SMZ_ButtonY	= SMZ_ExitGround-5	; last opaque row is at +4
SMZ_EggStandY	= SMZ_ExitGround-28	; shoes end at +27
SMZ_EggPressY	= SMZ_ButtonY-11-28	; raised button starts at -11
SMZ_EggLandY	= SMZ_ButtonY-5-28	; pressed button starts at -5

; Hold the arena through the normal results sequence. Only the later fall
; through the false floor can advance the act.
SMZ_ExitSetup:
		tst.l	(v_endcard+code).w
		bne.s	.return
		move.l	#SMZ_ExitWait,code(a0)
		move.b	#PlayerInputLock_Automatic,(f_lockctrl).w
		clr.w	(v_jpadholdlogical).w
		clr.w	(v_jpadholdlogical2).w
		jmp	(Load_EndOfAct).l
.return:	rts

; Wait for the last card piece to slide off before staging the exit.
; A full queue or object pool retries just the missing step.
SMZ_ExitWait:
		lea	(v_endcard).w,a1
		moveq	#(v_endcardoval-v_endcard)/object_size,d0
.wait:
		tst.l	code(a1)
		bne.s	.return
		lea	object_size(a1),a1
		dbf	d0,.wait
		moveq	#plcid_EggmanSBZ2,d0
		jsr	(LoadPLC).l
		tst.w	d0
		bne.s	.return
		move.l	#SMZ_ExitLoad,code(a0)
.return:	rts

SMZ_ExitLoad:
		tst.l	(v_plc_buffer).w
		bne.w	.return
		tst.b	obRoutine(a0)
		bne.s	.button
		jsr	(FindFreeObj).l
		bne.w	.return
		move.l	#SMZ_Eggman,code(a1)
		move.w	#SMZ_ExitX+$110,obX(a1)
		move.w	#SMZ_EggStandY,obY(a1)
		move.l	#Map_SMZEggman,obMap(a1)
		move.w	#make_art_tile(ArtTile_SMZ_ExitEggman,0,1),obGfx(a1)
		move.b	#Map_SMZEggman_width,width_pixels(a1)
		move.b	#Map_SMZEggman_height,height_pixels(a1)
		move.w	#$180,obPriority(a1)
		move.b	#4,obRender(a1)
		move.b	#1,obRoutine(a0)
.button:
		jsr	(FindFreeObj).l
		bne.w	.return
		move.l	#SMZ_ExitButton,code(a1)
		move.w	#SMZ_ExitX+$E0,obX(a1)
		move.w	#SMZ_ButtonY,obY(a1)
		move.l	#Map_PlatformButton,obMap(a1)
		move.w	#make_art_tile(ArtTile_SMZ_ExitButton,0,1),obGfx(a1)
		move.b	#Map_PlatformButton_width,width_pixels(a1)
		move.b	#Map_PlatformButton_height,height_pixels(a1)
		move.w	#$200,obPriority(a1)
		move.b	#4,obRender(a1)
		move.l	#SMZ_FalseFloor,code(a0)
		move.l	#Map_SMZFloor,obMap(a0)
		move.w	#make_art_tile(ArtTile_SMZ_ExitFloor,2,1),obGfx(a0)
		move.b	#Map_SMZFloor_width,width_pixels(a0)
		move.b	#Map_SMZFloor_height,height_pixels(a0)
		move.w	#$180,obPriority(a0)
		move.b	#4,obRender(a0)
		move.w	#SMZ_ExitY+$C0,obY(a0)
		move.b	#SMZ_ExitWalk,(Dynamic_Resize_Routine).w
		move.w	#SMZ_ExitX,(Camera_Max_X_pos).w
		move.w	#SMZ_ExitX,(Tails_Max_X_pos).w
		clr.b	(f_lockscreen).w
		clr.b	(f_lockctrl).w
		move.b	#1,(f_timecount).w
		jsr	(GetLevelMusic).l
		jmp	(PlayMusic).l
.return:	rts

SMZ_ExitButton:
		cmpi.b	#SMZ_ExitBreak,(Dynamic_Resize_Routine).w
		blo.s	.draw
		move.w	#1,obFrame(a0)
.draw:		jmp	(DisplaySprite).l

SMZ_Eggman:
		tst.b	obRoutine(a0)
		bne.s	.wait
		cmpi.w	#SMZ_ExitX+$90,(v_player+obX).w
		bls.w	.draw
		move.b	#1,obRoutine(a0)
		move.b	#1,obAnim(a0)
		move.w	#180,SMZ_ExitTimer(a0)
		bra.w	.draw
.wait:
		cmpi.b	#4,obRoutine(a0)
		beq.w	.draw
		subq.w	#1,SMZ_ExitTimer(a0)
		bgt.w	.draw
		bmi.s	.fly
		addq.b	#1,obRoutine(a0)
		cmpi.b	#2,obRoutine(a0)
		bne.s	.launch
		move.b	#2,obAnim(a0)
		addq.w	#4,obY(a0)
		move.w	#15,SMZ_ExitTimer(a0)
		bra.s	.draw
.launch:
		move.w	#-$FC,obVelX(a0)
		move.w	#-$3C0,obVelY(a0)
.fly:
		cmpi.b	#SMZ_ExitPress,(Dynamic_Resize_Routine).w
		beq.s	.land
		cmpi.w	#SMZ_ExitX+$E2,obX(a0)
		bgt.s	.gravity
		clr.w	obVelX(a0)
.gravity:
		addi.w	#$24,obVelY(a0)
		jsr	(ObjectMove).l
		tst.w	obVelY(a0)
		bmi.s	.draw
		cmpi.w	#SMZ_EggPressY,obY(a0)
		blo.s	.draw
		; Clamp on first contact. Follow the cap down six pixels next tick.
		move.w	#SMZ_EggPressY,obY(a0)
		move.b	#SMZ_ExitPress,(Dynamic_Resize_Routine).w
		bra.s	.draw
.land:
		move.w	#SMZ_EggLandY,obY(a0)
		clr.w	obVelY(a0)
		move.b	#SMZ_ExitBreak,(Dynamic_Resize_Routine).w
		move.b	#4,obRoutine(a0)
		move.b	#1,obAnim(a0)
.draw:
		lea	SMZ_EggAnimation(pc),a1
		jsr	(AnimateSprite).l
		jmp	(DisplaySprite).l

SMZ_EggAnimation:
		dc.w	.stand-SMZ_EggAnimation,.laugh-SMZ_EggAnimation,.jump-SMZ_EggAnimation
.stand:		dc.b	$7E,0,afEnd
.laugh:		dc.b	6,1,2,afEnd
.jump:		dc.b	$E,3,4,4,0,0,0,afEnd
		even

SMZ_FalseFloor:
		cmpi.b	#SMZ_ExitBreak,(Dynamic_Resize_Routine).w
		bne.s	.solid
		subi.b	#$E,obTimeFrame(a0)	; S1 fractional break cadence
		bcc.s	.solid
		bsr.s	SMZ_BreakBlock
		addq.w	#1,obFrame(a0)
		cmpi.w	#8,obFrame(a0)
		blo.s	.solid
		jsr	(ReleaseObjectRiders).l
		jmp	(DeleteObject).l
.solid:
		moveq	#8,d1
		sub.w	obFrame(a0),d1
		lsl.w	#4,d1
		move.w	#SMZ_ExitGap+$100,d4
		sub.w	d1,d4
		move.w	d4,obX(a0)		; fixed right edge, no rider translation
		addi.w	#$B,d1
		moveq	#$10,d2
		moveq	#$11,d3
		jsr	(SolidObject).l
		jmp	(DisplaySprite).l

SMZ_BreakBlock:
		move.w	obFrame(a0),d4
		lsl.w	#5,d4
		addi.w	#SMZ_ExitGap+16,d4
		lea	.pieces(pc),a2
		moveq	#0,d5
.next:
		jsr	(FindFreeObj).l
		bne.s	.sound
		move.l	#SMZ_FloorFragment,code(a1)
		move.l	#Map_SMZFragment,obMap(a1)
		move.w	obGfx(a0),obGfx(a1)
		move.b	#Map_SMZFragment_width,width_pixels(a1)
		move.b	#Map_SMZFragment_height,height_pixels(a1)
		move.w	#$180,obPriority(a1)
		move.b	#4,obRender(a1)
		move.w	d5,obFrame(a1)
		move.w	(a2)+,obVelY(a1)
		move.w	(a2)+,d0
		add.w	d4,d0
		move.w	d0,obX(a1)
		move.w	(a2)+,d0
		add.w	obY(a0),d0
		move.w	d0,obY(a1)
		addq.w	#1,d5
		cmpi.w	#4,d5
		blo.s	.next
.sound:
		move.w	#SndID_Smash,d0
		jmp	(PlaySound_Special).l
.pieces:
		dc.w	$80,-8,-8, 0,8,-8, $120,-8,8, $C0,8,8

SMZ_FloorFragment:
		jsr	(ObjectMoveAndFall).l
		cmpi.w	#SMZ_ExitY+224+8,obY(a0)
		blo.s	.draw
		jmp	(DeleteObject).l
.draw:		jmp	(DisplaySprite).l

; Player 1 alone can advance. Preserve the legacy HTZ2 boundary.
SMZ_CheckPitExit:
		cmpi.w	#(id_SMZ<<8)+1,(Current_ZoneAndAct).w
		bne.s	.legacy
		cmpi.b	#SMZ_ExitBreak,(Dynamic_Resize_Routine).w
		bne.s	.kill
		cmpi.w	#SMZ_ExitGap,obX(a0)
		blo.s	.kill
		jsr	(LevelOrder_Advance).l
		move.w	#1,(Level_Inactive_flag).w
		rts
.legacy:
		cmpi.w	#(id_SBZ<<8)+1,(Current_ZoneAndAct).w
		bne.s	.kill
		cmpi.w	#$2000,obX(a0)
		blo.s	.kill
		clr.b	(v_lastlamp).w
		move.w	#1,(Level_Inactive_flag).w
		move.w	#(id_LZ<<8)+3,(Current_ZoneAndAct).w
		rts
.kill:		jmp	(KillCharacter).l
