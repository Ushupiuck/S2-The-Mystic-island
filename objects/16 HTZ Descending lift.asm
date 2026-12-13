;--------------------------------------------------------------------------------
; Object 16 - HTZ diagonal lift
; Subtype bits 0-12: travel duration in units of 8 frames.
; Bit 15: stop at the end (Nick Arcade); clear: detach and fall (final).
; Bits 13-14 are ignored.
;--------------------------------------------------------------------------------

Obj16:
		move.l	#Obj16_Wait,code(a0)	; subsequent frames execute the current state directly
		move.l	#Map_Obj16,obMap(a0)
		move.b	#Map_Obj16_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_HtzZipline,2,0),obGfx(a0)
		ori.b	#4,obRender(a0)
		move.b	#sprite_bound($20,Map_Obj16_width),obActWid(a0)
		clr.w	obFrame(a0)
		move.w	#$80,obPriority(a0)
		move.b	#$40,obHeight(a0)
		bset	#4,obRender(a0)
		moveq	#0,d0
		move.w	obSubtype(a0),d0	; travel duration; shift discards bits 13-15
		lsl.w	#3,d0
		move.w	d0,objoff_30(a0)

Obj16_Wait:
		move.w	obX(a0),-(sp)
		moveq	#standing_mask,d0
		and.b	obStatus(a0),d0	; is either player standing on it?
		beq.s	Obj16_Main	; no rider: just handle collision
		move.l	#Obj16_Slide,code(a0)
		move.w	#$200,obVelX(a0)
		btst	#0,obStatus(a0)	; is the object flipped horizontally?
		beq.s	.facingright	; if not, branch
		neg.w	obVelX(a0)	; negate; we're going the other way
.facingright:
		move.w	#$100,obVelY(a0)
Obj16_Main:
		moveq	#0,d1
		move.b	obActWid(a0),d1
		moveq	#-$28,d3
		move.w	(sp)+,d4
		bsr.w	PlatformObject
		bra.w	MarkObjGone
; ---------------------------------------------------------------------------
Obj16_NoFall:	; stopped permanently; retain platform collision
		move.w	obX(a0),-(sp)
		bra.s	Obj16_Main
; ---------------------------------------------------------------------------

Obj16_Slide:
		move.w	obX(a0),-(sp)
		moveq	#$F,d0
		and.w	(Timer_frames).w,d0	; play the sound only every 16 frames
		bne.s	+
		move.w	#SndID_HTZLiftClick,d0
		jsr	(PlaySound).l
+
		bsr.w	ObjectMove
		subq.w	#1,objoff_30(a0)
		bne.s	Obj16_Main
		clr.l	obVelX(a0)	; stop both axes at the end of the cable
		tst.w	obSubtype(a0)
		bmi.s	.stop		; Nick Arcade: remain attached to the cable
		move.l	#Obj16_Fall,code(a0)
		move.w	#2,obFrame(a0)	; detached platform
		bsr.w	FindNextFreeObj
		bne.s	Obj16_Main
		move.l	#Scenery,code(a1) ; load Scenery
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		move.b	obRender(a0),obRender(a1)
		move.w	#6,obSubtype(a1)	; detached cable carriage scenery
		bra.s	Obj16_Main
.stop:
		move.l	#Obj16_NoFall,code(a0)	; Nick Arcade: stop permanently
		bra.s	Obj16_Main
; ---------------------------------------------------------------------------

Obj16_Fall:
		move.w	obX(a0),-(sp)
		bsr.w	ObjectMove
		addi.w	#$38,obVelY(a0)
		move.w	(Camera_Max_Y_pos).w,d0
		addi.w	#$E0,d0		; screen_height
		cmp.w	obY(a0),d0
		bhs.w	Obj16_Main
		moveq	#standing_mask,d0
		and.b	obStatus(a0),d0
		beq.s	++
		bclr	#3,obStatus(a0)	; p1_standing_bit
		beq.s	+
		bclr	#3,(v_player+obStatus).w	; status.player.on_object
		bset	#1,(v_player+obStatus).w	; status.player.in_air
+
		bclr	#4,obStatus(a0)	; p2_standing_bit
		beq.s	+
		bclr	#3,(v_player2+obStatus).w	; status.player.on_object
		bset	#1,(v_player2+obStatus).w	; status.player.in_air
+
		move.w	#$4000,obX(a0)
		bra.w	Obj16_Main
; ---------------------------------------------------------------------------