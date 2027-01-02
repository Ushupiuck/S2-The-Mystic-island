; ---------------------------------------------------------------------------
; Object 0D - flapping door (LZ, CPZ)
; ---------------------------------------------------------------------------

FlapDoor:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Flap_Index(pc,d0.w),d1
		jmp	Flap_Index(pc,d1.w)
; ===========================================================================
Flap_Index:	dc.w Flap_Main-Flap_Index
		dc.w Flap_OpenClose-Flap_Index

flap_time = objoff_36		; time between opening/closing
flap_wait = objoff_34		; time until change
; ===========================================================================

Flap_Main:	; Routine 0
		addq.b	#2,obRoutine(a0)
		move.l	#Map_Flap,obMap(a0)
		move.b	#Map_Flap_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_LZ_Flapping_Door,2,0),d0
		cmpi.b	#id_CPZ,(Current_Zone).w
		bne.s	.set_art
		move.w	#make_art_tile(ArtTile_CPZ_Flapping_Door,2,0),d0
.set_art:
		move.w	d0,obGfx(a0)
		ori.b	#4,obRender(a0)
		move.b	#sprite_bound($28,Map_Flap_width),obActWid(a0)
		moveq	#0,d0
		move.w	obSubtype(a0),d0						; move subtype to d0
		add.w	d0,d0								; multiply by 60 frames (1 second)
		add.w	d0,d0
		move.w	d0,d1
		lsl.w	#4,d0
		sub.w	d1,d0
		move.w	d0,flap_time(a0) ; set flap delay time

Flap_OpenClose:	; Routine 2
		subq.w	#1,flap_wait(a0) ; decrement time delay
		bpl.s	.wait		; if time remains, branch
		move.w	flap_time(a0),flap_wait(a0) ; reset time delay
		bchg	#0,obAnim(a0)	; open/close door
		tst.b	obRender(a0)
		bpl.s	.nosound
		move.w	#SndID_Trapdoor,d0
		jsr	(PlaySound_Special).l	; play door sound

.wait:
.nosound:
		lea	Ani_Flap(pc),a1
		bsr.w	AnimateSprite
		clr.b	(f_wtunnelallow).w ; enable wind tunnel
		tst.w	obFrame(a0)	; is the door open?
		bne.w	MarkObjGone	; if yes, branch
		move.b	#1,(f_wtunnelallow).w ; disable wind tunnel
		moveq	#$13,d1
		moveq	#$20,d2
		move.w	d2,d3
		addq.w	#1,d3
		move.w	obX(a0),d4
		bsr.w	SolidObject	; make the door solid
		bra.w	MarkObjGone
; ---------------------------------------------------------------------------
Ani_Flap:	dc.w .opening-Ani_Flap
		dc.w .closing-Ani_Flap
.opening:	dc.b 3,	0, 1, 2, afBack, 1
.closing:	dc.b 3,	2, 1, 0, afBack, 1
		even
