; ---------------------------------------------------------------------------
; Object 7D - hidden points at the end of a level
; ---------------------------------------------------------------------------

Obj7D:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Obj7D_Index(pc,d0.w),d1
		jmp	Obj7D_Index(pc,d1.w)
; ---------------------------------------------------------------------------
Obj7D_Index:	dc.w Obj7D_Main-Obj7D_Index
		dc.w Obj7D_WaitArt-Obj7D_Index
		dc.w Obj7D_DelayDelete-Obj7D_Index
; ---------------------------------------------------------------------------

Obj7D_Main:
		tst.w	(Debug_placement_mode).w
		bne.w	loc_13804
		tst.b	(f_bigring).w
		bne.w	loc_13804
		moveq	#$10,d2
		move.w	d2,d3
		add.w	d3,d3
		lea	(v_player).w,a1
		moveq	#1,d6			; either live character may collect the shared award
.check_player:
		tst.l	code(a1)
		beq.s	.next_player
		cmpi.b	#6,obRoutine(a1)
		bhs.s	.next_player
		move.w	obX(a1),d0
		sub.w	obX(a0),d0
		add.w	d2,d0
		cmp.w	d3,d0
		bhs.s	.next_player
		move.w	obY(a1),d1
		sub.w	obY(a0),d1
		add.w	d2,d1
		cmp.w	d3,d1
		blo.s	.collected
.next_player:
		lea	object_size(a1),a1
		dbf	d6,.check_player
		bra.w	loc_13804
.collected:
		addq.b	#2,obRoutine(a0)
		move.l	#Map_Obj7D,obMap(a0)
		move.b	#Map_Obj7D_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_GHZ_Hidden_Points,0,1),d0
		cmpi.b	#id_SMZ,(Current_Zone).w
		bne.s	.art_ready
		move.w	#make_art_tile(ArtTile_SMZ_Hidden_Points,0,1),d0
.art_ready:
		move.w	d0,obGfx(a0)
		ori.b	#4,obRender(a0)
		move.b	#sprite_bound($10,Map_Obj7D_width),obActWid(a0)
		move.w	obSubtype(a0),d0
		move.b	d0,obFrame(a0)
		move.w	#(60*2)-1,objoff_34(a0)
		move.w	#SndID_Bonus,d0
		jsr	(PlaySound_Special).l
		moveq	#0,d0
		move.w	obSubtype(a0),d0
		add.w	d0,d0
		move.w	Obj7D_Points(pc,d0.w),d0
		jsr	(AddPoints).l

loc_13804:
		out_of_range2	UnloadObject
		rts
; ---------------------------------------------------------------------------
Obj7D_Points:	dc.w 0
		dc.w 1000
		dc.w 100
		dc.w 10
; ---------------------------------------------------------------------------

Obj7D_WaitArt:
		out_of_range2	UnloadObject
		bsr.s	HiddenBonus_LoadArt
		bcs.s	.return			; keep the complete visible lifetime while loading
		addq.b	#2,obRoutine(a0)		; normal popup updates no longer poll the loader
		bra.s	Obj7D_PopupTimer
.return:
		rts
Obj7D_DelayDelete:
		out_of_range2	UnloadObject
Obj7D_PopupTimer:
		subq.w	#1,objoff_34(a0)
		bmi.s	Obj7D_Delete
		jmp	(DisplaySprite).l
Obj7D_Delete:
		jmp	(DeleteObject).l

; Shared cold loader, used by the approaching sign and collected awards.
; Keep KosM+ compression; wait for an empty PLC queue before the one request.
; v_plc_buffer remains occupied until the module's DMA has passed VBlank.
; Preserve a0/d7. Carry set = art pending; clear = safe to display.
HiddenBonus_LoadArt:
		tst.b	(HiddenBonus_ArtState).l
		bmi.s	.ready
		tst.l	(v_plc_buffer).w
		bne.s	.wait			; neither overflow a full queue nor publish early
		tst.b	(HiddenBonus_ArtState).l
		bne.s	.resident
		moveq	#plcid_HiddenBonusGHZ,d0
		cmpi.b	#id_SMZ,(Current_Zone).w
		bne.s	.request
		moveq	#plcid_HiddenBonusSMZ,d0
.request:
		move.b	#1,(HiddenBonus_ArtState).l
		jsr	(LoadPLC).l
.wait:
		ori.b	#1,ccr
		rts
.resident:
		st	(HiddenBonus_ArtState).l
.ready:
		andi.b	#$FE,ccr
		rts
