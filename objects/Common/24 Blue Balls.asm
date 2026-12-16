; ---------------------------------------------------------------------------
; Object $24 - Blue Balls / chemical droplets, Sonic 2 final Object $1D.
; Low subtype nibble = extra balls, high nibble != 0 = two-pipe variant.
; X flip reverses the arc or pipe displacement. Only the first ball sounds.
; ---------------------------------------------------------------------------
blue_origin_y = objoff_30
blue_wait = objoff_32
blue_accel_x = objoff_36
blue_origin_x = objoff_38
blue_pipe_dx = objoff_3A
blue_sound = objoff_2E

BlueBalls:
		moveq	#0,d6
		move.b	obSubtype+1(a0),d6
		move.w	d6,d5
		andi.w	#$F,d6
		andi.w	#$F0,d5
		moveq	#0,d3				; staggered start delay
		moveq	#1,d4				; lead droplet emits sound
		movea.l	a0,a1
.init:
		move.l	#BlueBalls_WaitArc,code(a1)
		tst.w	d5
		beq.s	.arc
		move.l	#BlueBalls_WaitStraight,code(a1)
.arc:
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		move.w	obX(a1),blue_origin_x(a1)
		move.w	obY(a1),blue_origin_y(a1)
		move.l	#Map_BlueBalls,obMap(a1)
		move.w	#make_art_tile(ArtTile_BlueBalls,3,0),obGfx(a1)
		move.b	#4,obRender(a1)
		move.w	#$180,obPriority(a1)
		move.b	#Map_BlueBalls_height,height_pixels(a1)
		move.b	#Map_BlueBalls_width,width_pixels(a1)
		move.b	#$8B,obColType(a1)		; 16x16 harmful object
		clr.w	obFrame(a1)
		move.w	#-$480,obVelY(a1)
		move.w	#$B,blue_accel_x(a1)
		move.w	#$60,blue_pipe_dx(a1)
		btst	#status.npc.x_flip,obStatus(a0)
		beq.s	.direction
		neg.w	blue_accel_x(a1)
		neg.w	blue_pipe_dx(a1)
.direction:
		move.w	d3,blue_wait(a1)
		move.b	d4,blue_sound(a1)
		addq.w	#3,d3
		moveq	#0,d4
		dbf	d6,.next
		rts
.next:
		jsr	(AllocateObjectAfterCurrent).l
		bne.s	.done
		bra.w	.init
.done:
		rts

BlueBalls_WaitArc:
		subq.w	#1,blue_wait(a0)
		bpl.w	BlueBalls_Display
		move.l	#BlueBalls_MoveArc,code(a0)
		move.w	#$3B,blue_wait(a0)
		bsr.w	BlueBalls_PlaySound
		bra.w	BlueBalls_Display

BlueBalls_WaitStraight:
		subq.w	#1,blue_wait(a0)
		bpl.w	BlueBalls_Display
		move.l	#BlueBalls_MoveStraight,code(a0)
		bsr.w	BlueBalls_PlaySound
		bra.w	BlueBalls_Display

BlueBalls_PlaySound:
		tst.b	blue_sound(a0)
		beq.s	.return
		move.w	#SndID_Gloop,d0
		jmp	(PlaySoundLocal).l
.return:
		rts

BlueBalls_MoveArc:
		jsr	(ObjectMove).l
		move.w	blue_accel_x(a0),d0
		add.w	d0,obVelX(a0)
		addi.w	#$18,obVelY(a0)
		bne.s	.descend
		neg.w	blue_accel_x(a0)
.descend:
		move.w	blue_origin_y(a0),d0
		cmp.w	obY(a0),d0
		bhi.w	BlueBalls_Display
		move.w	#-$480,obVelY(a0)
		clr.w	obVelX(a0)
		move.l	#BlueBalls_WaitArc,code(a0)
		bra.w	BlueBalls_Display

BlueBalls_MoveStraight:
		jsr	(ObjectMove).l
		addi.w	#$18,obVelY(a0)
		bne.s	.sound
		move.w	blue_origin_x(a0),d0
		add.w	blue_pipe_dx(a0),d0
		move.w	d0,obX(a0)
.sound:
		cmpi.w	#$180,obVelY(a0)
		bne.s	.checkReturn
		bsr.w	BlueBalls_PlaySound
.checkReturn:
		move.w	blue_origin_y(a0),d0
		cmp.w	obY(a0),d0
		bhi.w	BlueBalls_Display
		move.w	#-$480,obVelY(a0)
		move.w	blue_origin_x(a0),obX(a0)
		bsr.w	BlueBalls_PlaySound

BlueBalls_Display:
		out_of_range.w	UnloadObject,blue_origin_x(a0)
		jmp	(DisplaySprite).l
