; ---------------------------------------------------------------------------
; Object 3E - prison capsule
;----------------------------------------------------------------------------
pri_origY		= objoff_34	; original y-axis position
animal_release_signal	= objoff_36
pri_burst_start		= objoff_38	; press frame for the shared burst controller
Pri_BurstDuration	= 60
Pri_ReleaseDrop		= $20

PrisonCapsule:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Pri_Index(pc,d0.w),d1
		jmp	Pri_Index(pc,d1.w)

Pri_Draw:
		out_of_range2	UnloadObject
		jmp	(DisplaySprite).l
; ===========================================================================
Pri_Index:	dc.w Pri_Init-Pri_Index		; 0
		dc.w Pri_BodyMain-Pri_Index	; 2
		dc.w Pri_Switched-Pri_Index	; 4
		dc.w Pri_Explosion-Pri_Index	; 6
		dc.w Pri_Animals-Pri_Index	; 8
		dc.w Pri_EndAct-Pri_Index	; $A
; ===========================================================================
Pri_Var:	; routine, width, priority, frame
		dc.b   2,$20,  4,  1	; capsule body
		dc.b   4, $C,  5,  3	; capsule button
; ===========================================================================

Pri_Init:	; Routine 0
		move.l	#Map_Pri,obMap(a0)
		move.b	#Map_Pri_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Prison_Capsule,0,0),obGfx(a0)
		move.b	#4,obRender(a0)
		move.w	obY(a0),pri_origY(a0)
		moveq	#0,d0
		move.w	obSubtype(a0),d0
		add.w	d0,d0
		add.w	d0,d0
		lea	Pri_Var(pc,d0.w),a1
		move.b	(a1)+,obRoutine(a0)
		move.b	(a1)+,obActWid(a0)
		move.b	(a1)+,obPriority(a0)
		move.w	obPriority(a0),d1
		lsr.w	#1,d1
		andi.w	#$380,d1
		move.w	d1,obPriority(a0)
		moveq	#0,d0
		move.b	(a1)+,d0
		move.w	d0,obFrame(a0)
		bra.w	Pri_Draw
; ===========================================================================

Pri_BodyMain:	; Routine 2
		cmpi.b	#2,(Boss_defeated_flag).w
		beq.s	.opened
		moveq	#$2B,d1
		moveq	#$18,d2
		moveq	#$18,d3
		move.w	obX(a0),d4
		pea	Pri_Draw(pc)
		jmp	(SolidObject).l
; ---------------------------------------------------------------------------

.opened:
		cmpi.w	#2,obFrame(a0)	; frame 2 already?
		beq.s	.done		; then don't bother with all of this
		bsr.s	Pri_DropCharacters
		move.w	#2,obFrame(a0)	; use frame number 2 (destroyed prison)
.done:		bra.w	Pri_Draw
; ---------------------------------------------------------------------------
; Drop characters only when standing on the capsule. Object rider bits are
; 3/4, but the on-object bit in either player's own status is always bit 3.
; ---------------------------------------------------------------------------

Pri_DropCharacters:
		btst	#status.player.on_object,obStatus(a0)	; Sonic standing on this object?
		beq.s	.chkTails
		bclr	#status.player.on_object,obStatus(a0)	; no longer standing on object
		bclr	#status.player.on_object,(v_player+obStatus).w
		bset	#status.player.in_air,(v_player+obStatus).w	; airborne / falling

.chkTails:
		btst	#status.sidekick.on_object,obStatus(a0)	; Tails standing on this object?
		beq.s	.done
		bclr	#status.sidekick.on_object,obStatus(a0)	; no longer standing on object
		bclr	#status.player.on_object,(v_player2+obStatus).w
		bset	#status.player.in_air,(v_player2+obStatus).w	; airborne / falling
.done:		rts
; ---------------------------------------------------------------------------

Pri_Switched:	; Routine 4
		moveq	#$17,d1
		moveq	#8,d2
		moveq	#8,d3
		move.w	obX(a0),d4
		jsr	(SolidObject).l
		lea	Ani_Pri(pc),a1
		jsr	(AnimateSprite).l
		move.w	pri_origY(a0),obY(a0)
		move.b	obStatus(a0),d0
		andi.b	#$18,d0		; is the character touching/pressing the switch?
		beq.s	.opened2	; if not, quit
		bsr.s	Pri_DropCharacters
		addq.w	#8,obY(a0)
		move.b	#6,obRoutine(a0)
		move.b	#Pri_BurstDuration,obTimeFrame(a0)	; wait to release the animals
		clr.b	(f_timecount).w		; stop time counter
		clr.b	(f_lockscreen).w	; lock screen position
		move.w	(Timer_frames).w,d0
		move.w	d0,pri_burst_start(a0)
		pea	Pri_Draw(pc)
		jmp	(BossExplosion_StartCapsule).l
.opened2:	bra.w	Pri_Draw
; ---------------------------------------------------------------------------

Pri_Explosion:	; Routine 6
		move.w	pri_burst_start(a0),d0
		jsr	(BossExplosion_StartCapsule).l	; retry the emitter if the pool was full
		subq.b	#1,obTimeFrame(a0)
		bne.s	.fail
		move.b	#2,(Boss_defeated_flag).w
		move.b	#8,obRoutine(a0)	; replace explosions with animals
		clr.w	obFrame(a0)		; use frame 0 (empty)
		move.b	#150,obTimeFrame(a0)
		addi.w	#Pri_ReleaseDrop,obY(a0)
		moveq	#7,d6
		move.w	#$9A,d5
		moveq	#-$1C,d4

-		jsr	(FindFreeObj).l
		bne.s	.fail
		move.l	#Flicky,code(a1)	; load animal object
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		add.w	d4,obX(a1)
		addq.w	#7,d4
		move.w	d5,animal_release_signal(a1)
		subq.w	#8,d5
		dbf	d6,-	; repeat 7 more times
.fail:		bra.w	Pri_Draw
; ---------------------------------------------------------------------------

Pri_Animals:	; Routine 8
		moveq	#7,d0
		and.b	(Vint_runcount+3).w,d0
		bne.s	.noanimal
		jsr	(FindFreeObj).l
		bne.s	.noanimal
		move.l	#Flicky,code(a1)	; load animal object
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		jsr	(RandomNumber).l
		andi.w	#$1F,d0
		subq.w	#6,d0
		tst.w	d1
		bpl.s	.ispositive
		neg.w	d0

.ispositive:
		add.w	d0,obX(a1)
		move.w	#$C,animal_release_signal(a1)

.noanimal:
		subq.b	#1,obTimeFrame(a0)
		bne.s	.wait
		addq.b	#2,obRoutine(a0)
.wait:		bra.w	Pri_Draw
; ---------------------------------------------------------------------------

Pri_EndAct:	; Routine $A
		moveq	#(v_lvlobjend-v_lvlobjspace)/object_size-1,d0
		move.l	#Flicky,d1
		moveq	#object_size,d2
		lea	(v_lvlobjspace).w,a1
-		cmp.l	code(a1),d1		; is object $28 (animal) loaded?
		beq.s	Pri_Animals.wait	; if yes, branch
		adda.w	d2,a1			; next object RAM
		dbf	d0,-			; repeat $3E times

		jsr	(Load_EndOfAct).l
.delete:	jmp	(DeleteObject).l
; ---------------------------------------------------------------------------
Ani_Pri:	dc.w byte_19730-Ani_Pri
		dc.w byte_19730-Ani_Pri
byte_19730:	dc.b 2,  3,  4,afEnd
		even