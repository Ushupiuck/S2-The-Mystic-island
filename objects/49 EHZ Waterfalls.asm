; ---------------------------------------------------------------------------
; Object 49 - EHZ waterfalls
; ---------------------------------------------------------------------------

Obj49:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Obj49_Index(pc,d0.w),d1
		jmp	Obj49_Index(pc,d1.w)
; ---------------------------------------------------------------------------
Obj49_Index:	dc.w Obj49_Init-Obj49_Index
		dc.w Obj49_Main-Obj49_Index
; ---------------------------------------------------------------------------

Obj49_Init:
		addq.b	#2,obRoutine(a0)
		move.l	#Map_Waterfall1,obMap(a0)
		move.b	#Map_Waterfall1_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Waterfall,1,0),obGfx(a0)
		move.b	#4,obRender(a0)
		clr.w	obPriority(a0)		; retain the foreground waterfall overlay
		move.b	#sprite_bound($20,Map_Waterfall1_width),obActWid(a0)
		move.w	obX(a0),objoff_34(a0)
		move.b	#$80,obHeight(a0)
		bset	#4,obRender(a0)

Obj49_Main:
		out_of_range2	UnloadObject
		move.w	obX(a0),d1
		move.w	d1,d2
		subi.w	#$40,d1
		addi.w	#$40,d2
		moveq	#0,d3
		move.b	obSubtype+1(a0),d3
		clr.w	obFrame(a0)
		move.w	(v_player+obX).w,d0
		cmp.w	d1,d0
		blo.s	loc_15728
		cmp.w	d2,d0
		bhs.s	loc_15728
		move.w	#1,obFrame(a0)
		add.w	d3,obFrame(a0)
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------

loc_15728:
		move.w	(v_player2+obX).w,d0
		cmp.w	d1,d0
		blo.s	loc_1573A
		cmp.w	d2,d0
		bhs.s	loc_1573A
		move.w	#1,obFrame(a0)

loc_1573A:
		add.w	d3,obFrame(a0)
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------
