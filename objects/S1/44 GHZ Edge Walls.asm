; ---------------------------------------------------------------------------
; Object 44 - edge walls (GHZ)
; ---------------------------------------------------------------------------

Obj44:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Edge_Index(pc,d0.w),d1
		jmp	Edge_Index(pc,d1.w)
; ===========================================================================
Edge_Index:	dc.w Edge_Main-Edge_Index
		dc.w Edge_Solid-Edge_Index
		dc.w Edge_Display-Edge_Index
; ===========================================================================

Edge_Main:	; Routine 0
		addq.b	#2,obRoutine(a0)
		move.l	#Map_obj44,obMap(a0)
		move.b	#Map_obj44_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_GHZ_Edge_Wall,2,0),obGfx(a0)
		ori.b	#4,obRender(a0)
		move.b	#sprite_bound(8,Map_obj44_width),obActWid(a0)
		move.w	#$300,obPriority(a0)
		moveq	#0,d0
		move.b	obSubtype+1(a0),d0
		move.w	d0,obFrame(a0)	; copy object type number to frame number
		bclr	#4,obFrame+1(a0)		; clear	4th bit	(deduct	$10)
		beq.s	Edge_Solid		; make object solid if 4th bit = 0
		addq.b	#2,obRoutine(a0)
		bra.w	MarkObjGone		; don't make it solid if 4th bit = 1
; ===========================================================================

Edge_Solid:	; Routine 2
		moveq	#(16/2)+$B,d1		; width: $13
		moveq	#80/2,d2		; height: $28
		move.w	d2,d3
		addq.w	#1,d3
		move.w	obX(a0),d4
		bsr.w	SolidObject
Edge_Display:	; Routine 4
		bra.w	MarkObjGone