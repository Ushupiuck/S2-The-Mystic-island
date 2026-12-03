; ---------------------------------------------------------------------------
; Object 40 - GHZ Motobug
; ---------------------------------------------------------------------------

MotoBug:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	MotoBug_Index(pc,d0.w),d1
		jmp	MotoBug_Index(pc,d1.w)
; ===========================================================================
MotoBug_Index:
		dc.w MotoBug_Init-MotoBug_Index		; 0
		dc.w MotoBug_Main-MotoBug_Index		; 2
; ===========================================================================

MotoBug_Init:
		move.l	#Map_obj40,obMap(a0)
		move.b	#Map_obj40_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Moto_Bug,0,0),obGfx(a0)
		move.b	#4,obRender(a0)
		bsr.w	BadnikSmoke_Init
		move.w	#$200,obPriority(a0)
		move.b	#sprite_bound($18,Map_obj40_width),obActWid(a0)
		move.b	#$E,obHeight(a0)
		move.b	#8,obWidth(a0)
		move.b	#$C,obColType(a0)
		bsr.w	ObjectMoveAndFall
		jsr	(ObjHitFloor).l
		bpl.s	.return
		add.w	d1,obY(a0)
		clr.w	obVelY(a0)
		addq.b	#2,obRoutine(a0)
		bchg	#0,obStatus(a0)
.return:	rts
; ===========================================================================

MotoBug_Main:
		moveq	#0,d0
		move.b	ob2ndRout(a0),d0
		move.w	.secondary_index(pc,d0.w),d1
		jsr	.secondary_index(pc,d1.w)
		lea	Ani_MotoBug(pc),a1
		bsr.w	AnimateSprite
		tst.b	obAnim(a0)
		beq.s	.no_smoke
		bsr.w	BadnikSmoke_Update
		bra.w	MarkObjGone
.no_smoke:
		clr.b	attached_frame(a0)
		clr.b	BadnikSmoke_phase(a0)
		bra.w	MarkObjGone
; ===========================================================================
.secondary_index:
		dc.w MotoBug_Move-.secondary_index	; 0
		dc.w MotoBug_Floor-.secondary_index	; 2
; ===========================================================================

MotoBug_Move:
		subq.w	#1,objoff_34(a0)		; is Motobug still?
		bpl.s	.return				; if so, branch
		addq.b	#2,ob2ndRout(a0)
		move.w	#-$100,obVelX(a0)
		move.b	#1,obAnim(a0)
		bchg	#0,obStatus(a0)
		bne.s	.return
		neg.w	obVelX(a0)
.return:	rts
; ===========================================================================

MotoBug_Floor:
		bsr.w	ObjectMove
		jsr	(ObjHitFloor).l
		cmpi.w	#-8,d1
		blt.s	MotoBug_StopMoving
		cmpi.w	#$C,d1
		bge.s	MotoBug_StopMoving
		add.w	d1,obY(a0)
		rts
; ===========================================================================

MotoBug_StopMoving:
		subq.b	#2,ob2ndRout(a0)
		move.w	#60-1,objoff_34(a0)	; set pause time to 1 second
		clr.w	obVelX(a0)
		clr.b	obAnim(a0)
		rts
; ===========================================================================

; MotoBug_Delete:
	;	bra.w	DeleteObject
; ===========================================================================
Ani_MotoBug:	dc.w byte_F386-Ani_MotoBug
		dc.w byte_F389-Ani_MotoBug
byte_F386:	dc.b  $F,  2,afEnd
byte_F389:	dc.b   7,  0,  1,  0,  2,afEnd
		even

; Shared smoke: one independent mapping group, no extra object slot.
BadnikSmoke_Init:
		ori.b	#(1<<obRender.multi_sprite)|(1<<obRender.static_mappings),obRender(a0)
		move.l	#Map_BadnikSmoke,attached_map(a0)
		move.w	#ArtTile_BadnikSmoke,attached_gfx(a0)
		cmpi.b	#$A,(Current_Zone).w
		bne.s	.ready
		move.w	#ArtTile_PP_BadnikSmoke,attached_gfx(a0)
.ready:
		clr.b	attached_frame(a0)
		clr.b	BadnikSmoke_phase(a0)
		rts

BadnikSmoke_Update:
		moveq	#0,d0
		move.b	BadnikSmoke_phase(a0),d0
		addq.b	#1,BadnikSmoke_phase(a0)
		cmpi.b	#12,BadnikSmoke_phase(a0)
		blo.s	.frame
		clr.b	BadnikSmoke_phase(a0)
.frame:
		lsr.b	#2,d0
		addq.b	#1,d0
		move.b	d0,attached_frame(a0)
		rts

; Raw resident bank, loaded only in acts that currently use either enemy.
Load_BadnikSmokeArt:
		move.w	#ArtTile_BadnikSmoke*32,d2
		cmpi.b	#id_EHZ,(Current_Zone).w
		beq.s	.load
		cmpi.b	#id_GHZ,(Current_Zone).w
		bne.s	.pp
		cmpi.b	#3,(Current_Act).w
		bne.s	.load
		rts
.pp:
		cmpi.b	#$A,(Current_Zone).w
		bne.s	.return
		move.w	#ArtTile_PP_BadnikSmoke*32,d2
.load:
		move.l	#Art_BadnikSmoke,d1
		moveq	#96/2,d3
		jmp	(QueueDMATransfer).l
.return:
		rts

Map_BadnikSmoke:
		binclude "mappings/sprite/Badnik Smoke.bin"
		even
