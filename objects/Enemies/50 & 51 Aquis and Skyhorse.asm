; ---------------------------------------------------------------------------
; Object 50 - Aquis badnik from HPZ
;----------------------------------------------------------------------------

Obj50:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Obj50_Index(pc,d0.w),d1
		jmp	Obj50_Index(pc,d1.w)
; ---------------------------------------------------------------------------
Obj50_Index:	dc.w Obj50_Init-Obj50_Index
		dc.w Obj50_Main-Obj50_Index
		dc.w Obj50_Wing-Obj50_Index
		dc.w Obj50_Bullet-Obj50_Index
		dc.w Obj50_Routine08-Obj50_Index
		dc.w Obj50_Routine0A-Obj50_Index
; ---------------------------------------------------------------------------

Obj50_Init:
		addq.b	#2,obRoutine(a0)
		move.l	#Map_Obj50,obMap(a0)
		move.b	#Map_Obj50_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Aquis,1,0),obGfx(a0)
		ori.b	#4,obRender(a0)
		move.b	#$A,obColType(a0)
		move.w	#$200,obPriority(a0)
		move.b	#sprite_bound($10,Map_Obj50_width),obActWid(a0)
		move.w	#-$100,obVelX(a0)
		move.w	obSubtype(a0),d0
		move.b	d0,d1
		andi.w	#$F0,d1
		lsl.w	#4,d1
		move.w	d1,objoff_32(a0)
		move.w	d1,objoff_34(a0)
		andi.w	#$F,d0
		lsl.w	#4,d0
		subq.w	#1,d0
		move.w	d0,objoff_36(a0)
		move.w	d0,objoff_38(a0)
		move.w	obY(a0),objoff_2E(a0)
		jsr	(FindFreeObj).l
		bne.w	Obj50_RetryInit
		move.l	#Obj50,code(a1)
		move.b	#4,obRoutine(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		addi.w	#$A,obX(a1)
		subq.w	#6,obY(a1)	; addi #-6 to subq #6
		move.l	#Map_Obj50,obMap(a1)
		move.b	#Map_Obj50_height,height_pixels(a1)
		move.b	#Map_Obj50_width,width_pixels(a1)
		move.w	#make_art_tile(ArtTile_Aquis_Child,1,0),obGfx(a1)
		ori.b	#4,obRender(a1)
		move.w	#$180,obPriority(a1)
		move.b	obStatus(a0),obStatus(a1)
		move.b	#3,obAnim(a1)
		move.l	a1,objoff_3A(a0)
		move.l	a0,objoff_3A(a1)
		bset	#6,obStatus(a0)

		bra.s	Obj50_Main
Obj50_RetryInit:
		clr.b	obRoutine(a0)
		rts

Obj50_Main:
		lea	Ani_Obj50(pc),a1
		jsr	(AnimateSprite).l
		move.w	#$39C,(v_waterpos1).w
		moveq	#0,d0
		move.b	ob2ndRout(a0),d0
		move.w	Obj50_SubIndex(pc,d0.w),d1
		jsr	Obj50_SubIndex(pc,d1.w)
		bsr.w	Obj50_ControlWing
		jmp	(MarkObjGone).l
; ---------------------------------------------------------------------------
Obj50_SubIndex:	dc.w loc_16046-Obj50_SubIndex
		dc.w loc_16058-Obj50_SubIndex
		dc.w loc_16066-Obj50_SubIndex
; ---------------------------------------------------------------------------

Obj50_Wing:
		movea.l	objoff_3A(a0),a1
		cmpi.l	#Obj50,code(a1)
		bne.w	loc_1639A
		btst	#7,obStatus(a1)
		bne.w	loc_1639A
		lea	Ani_Obj50(pc),a1
		jsr	(AnimateSprite).l
		jmp	(DisplaySprite).l
; ---------------------------------------------------------------------------

Obj50_Bullet:
		bsr.w	loc_162FC
		jsr	(ObjectMove).l
		lea	Ani_Obj50(pc),a1
		jsr	(AnimateSprite).l
		jmp	(MarkObjGone).l
; ---------------------------------------------------------------------------

loc_16046:
		jsr	(ObjectMove).l
		bsr.w	sub_162DE
		bsr.w	sub_16184
		tst.b	objoff_30(a0)
		beq.s	loc_16168.return
		move.w	(v_player+obX).w,d0
		move.w	(v_player+obY).w,d1
		sub.w	obY(a0),d1
		bpl.s	loc_16168.return
		cmpi.w	#-$30,d1
		blt.s	loc_16168.return
		sub.w	obX(a0),d0
		cmpi.w	#$48,d0
		bgt.s	loc_16168.return
		cmpi.w	#-$48,d0
		blt.s	loc_16168.return
		tst.w	d0
		bpl.s	loc_1615A
		cmpi.w	#-$28,d0
		bgt.s	loc_16168.return
		btst	#0,obStatus(a0)
		bne.s	loc_16168.return
		bra.s	loc_16168
; ---------------------------------------------------------------------------

loc_1615A:
		cmpi.w	#$28,d0
		blt.s	loc_16168.return
		btst	#0,obStatus(a0)
		beq.s	loc_16168.return

loc_16168:
		moveq	#$20,d0
		cmp.w	objoff_36(a0),d0
		bgt.s	.return
		move.b	#4,ob2ndRout(a0)
		move.b	#1,obAnim(a0)
		move.w	#-$400,obVelY(a0)
.return:	rts
; ---------------------------------------------------------------------------

loc_16058:
		jsr	(ObjectMove).l
		bsr.w	sub_162DE
		move.w	obY(a0),d0
		tst.b	objoff_30(a0)
		bne.s	loc_161C4
		cmp.w	(v_waterpos1).w,d0
		bgt.s	.return
		subq.b	#2,ob2ndRout(a0)
		st	objoff_30(a0)
		clr.w	obVelY(a0)
.return:	rts
; ---------------------------------------------------------------------------

loc_161C4:
		cmp.w	objoff_2E(a0),d0
		blt.s	loc_16058.return
		subq.b	#2,ob2ndRout(a0)
		sf	objoff_30(a0)
		clr.w	obVelY(a0)
		rts
; ---------------------------------------------------------------------------

loc_16066:
		jsr	(ObjectMoveAndFall).l
		bsr.w	sub_162DE
		bsr.w	sub_16078
		move.w	obY(a0),d0
		cmp.w	(v_waterpos1).w,d0
		blt.s	.return
		move.b	#2,ob2ndRout(a0)
		clr.b	obAnim(a0)
		move.w	objoff_34(a0),objoff_32(a0)
		move.w	#$40,obVelY(a0)
		sf	objoff_31(a0)
.return:	rts

; =============== S U B R O U T I N E =======================================


sub_16078:
		tst.b	objoff_31(a0)
		bne.s	.return
		tst.w	obVelY(a0)
		bpl.s	loc_16086
.return:	rts
; ---------------------------------------------------------------------------

loc_16086:
		st	objoff_31(a0)
		jsr	(FindFreeObj).l
		bne.s	locret_160F2
		move.l	#Obj50,code(a1)
		move.b	#6,obRoutine(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		move.l	#Map_Obj50,obMap(a1)
		move.b	#Map_Obj50_height,height_pixels(a1)
		move.b	#Map_Obj50_width,width_pixels(a1)
		move.w	#make_art_tile(ArtTile_Aquis_Child,1,0),obGfx(a1)
		ori.b	#4,obRender(a1)
		move.w	#$180,obPriority(a1)
		move.b	#$E5,obColType(a1)
		jsr	(Touch_RegisterEarlierObject).l
		move.b	#2,obAnim(a1)
		move.w	#$C,d0
		move.w	#$10,d1
		move.w	#-$300,d2
		btst	#0,obStatus(a0)
		beq.s	loc_160E6
		neg.w	d1
		neg.w	d2

loc_160E6:
		sub.w	d0,obY(a1)
		sub.w	d1,obX(a1)
		move.w	d2,obVelX(a1)

locret_160F2:
		rts
; End of function sub_16078


; =============== S U B R O U T I N E =======================================


sub_16184:
		subq.w	#1,objoff_32(a0)
		bne.s	.return
		move.w	objoff_34(a0),objoff_32(a0)
		addq.b	#2,ob2ndRout(a0)
		move.w	#-$40,d0
		tst.b	objoff_30(a0)
		beq.s	+
		neg.w	d0
+		move.w	d0,obVelY(a0)

.return:
		rts
; End of function sub_16184


; =============== S U B R O U T I N E =======================================


Obj50_ControlWing:
		moveq	#$A,d0
		moveq	#-6,d1
		movea.l	objoff_3A(a0),a1
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		move.b	obStatus(a0),obStatus(a1)
		move.b	obRender(a0),obRender(a1)
		btst	#0,obStatus(a1)
		beq.s	loc_16208
		neg.w	d0

loc_16208:
		add.w	d0,obX(a1)
		add.w	d1,obY(a1)
		rts
; End of function Obj50_ControlWing

; ---------------------------------------------------------------------------

Obj50_Routine08:
		jsr	(ObjectMoveAndFall).l
		bsr.w	sub_16228
		lea	Ani_Obj50(pc),a1
		jsr	(AnimateSprite).l
		jmp	(MarkObjGone).l

; =============== S U B R O U T I N E =======================================


sub_16228:
		jsr	(ObjHitFloor).l
		bpl.s	loc_16242
		add.w	d1,obY(a0)
		move.w	obVelY(a0),d0
		asr.w	#1,d0
		neg.w	d0
		move.w	d0,obVelY(a0)

loc_16242:
		subq.b	#1,obColProp(a0)
		beq.w	Aquis_DeleteFromHelper
		rts
; End of function sub_16228

; ---------------------------------------------------------------------------

Obj50_Routine0A:
		bsr.w	sub_1629E
		tst.b	ob2ndRout(a0)
		beq.s	.return
		subq.w	#1,objoff_30(a0)
		beq.w	loc_1639A
		move.w	(v_player+obX).w,obX(a0)
		move.w	(v_player+obY).w,obY(a0)
		addi.w	#$C,obY(a0)
		subq.b	#1,objoff_2E(a0)
		bne.s	loc_16290
		move.b	#3,objoff_2E(a0)
		bchg	#0,obStatus(a0)
		bchg	#0,obRender(a0)
.return:	rts
; ---------------------------------------------------------------------------

loc_16290:
		lea	Ani_Obj50(pc),a1
		jsr	(AnimateSprite).l
		jmp	(DisplaySprite).l

; =============== S U B R O U T I N E =======================================


sub_1629E:
		tst.b	ob2ndRout(a0)
		bne.s	.return
		move.b	(v_player+obRoutine).w,d0
		cmpi.b	#2,d0
		bne.s	.return
		move.w	(v_player+obX).w,obX(a0)
		move.w	(v_player+obY).w,obY(a0)
		ori.b	#4,obRender(a0)
		move.w	#$80,obPriority(a0)
		move.b	#5,obAnim(a0)
		st	ob2ndRout(a0)
		move.w	#$12C,objoff_30(a0)
		move.b	#3,objoff_2E(a0)
.return:	rts
; End of function sub_1629E


; =============== S U B R O U T I N E =======================================


sub_162DE:
		subq.w	#1,objoff_36(a0)
		bpl.s	.return
		move.w	objoff_38(a0),objoff_36(a0)
		neg.w	obVelX(a0)
		bchg	#0,obStatus(a0)
		move.b	#1,obPrevAni(a0)

.return:
		rts
; End of function sub_162DE

; ---------------------------------------------------------------------------

loc_162FC:
		tst.b	obColProp(a0)
		beq.w	sub_162DE.return
		moveq	#2,d3

loc_16306:
		jsr	(FindFreeObj).l
		bne.s	loc_16378
		move.l	code(a0),code(a1)
		move.b	#8,obRoutine(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		move.l	obMap(a0),obMap(a1)
		move.b	height_pixels(a0),height_pixels(a1)
		move.b	width_pixels(a0),width_pixels(a1)
		move.w	#make_art_tile(ArtTile_Aquis_Child,1,0),obGfx(a1)
		ori.b	#4,obRender(a1)
		move.w	#$180,obPriority(a1)
		move.w	#-$100,obVelY(a1)
		move.b	#4,obAnim(a1)
		move.b	#$78,obColProp(a1)
		cmpi.w	#1,d3
		beq.s	loc_16372
		blt.s	loc_16364
		move.w	#$C0,obVelX(a1)
		subi.w	#$C0,obVelY(a1)
		bra.s	loc_16378
; ---------------------------------------------------------------------------

loc_16364:
		move.w	#-$100,obVelX(a1)
		subi.w	#$40,obVelY(a1)
		bra.s	loc_16378
; ---------------------------------------------------------------------------

loc_16372:
		move.w	#$40,obVelX(a1)

loc_16378:
		dbf	d3,loc_16306
		jsr	(FindFreeObj).l
		bne.s	Aquis_DeleteFromHelper
		move.l	code(a0),code(a1)
		move.b	#$A,obRoutine(a1)
		move.l	obMap(a0),obMap(a1)
		move.b	height_pixels(a0),height_pixels(a1)
		move.b	width_pixels(a0),width_pixels(a1)
		move.w	#make_art_tile(ArtTile_Aquis_Child,1,0),obGfx(a1)

Aquis_DeleteFromHelper:
		addq.l	#4,sp		; hit/expired helpers must bypass movement and drawing
loc_1639A:
		jmp	(DeleteObject).l
; ---------------------------------------------------------------------------
Ani_Obj50:
		dc.w byte_163B0-Ani_Obj50
		dc.w byte_163B3-Ani_Obj50
		dc.w byte_163BB-Ani_Obj50
		dc.w byte_163C1-Ani_Obj50
		dc.w byte_163C5-Ani_Obj50
		dc.w byte_163C8-Ani_Obj50
		dc.w byte_163CB-Ani_Obj50
		dc.w byte_163CF-Ani_Obj50
byte_163B0:	dc.b  $E,  0,afEnd
byte_163B3:	dc.b   5,  3,  4,  3,  4,  3,  4,afEnd
byte_163BB:	dc.b   3,  5,  6,  7,  6,afEnd
byte_163C1:	dc.b   3,  1,  2,afEnd
byte_163C5:	dc.b   1,  5,afEnd
byte_163C8:	dc.b  $E,  8,afEnd
byte_163CB:	dc.b   1,  9, $A,afEnd
byte_163CF:	dc.b   5, $B, $C, $B, $C, $B, $C,afEnd
		even
Map_Obj50:
		dc.w word_163F2-Map_Obj50
		dc.w word_1640C-Map_Obj50
		dc.w word_16416-Map_Obj50
		dc.w word_16420-Map_Obj50
		dc.w word_16442-Map_Obj50
		dc.w word_16464-Map_Obj50
		dc.w word_1646E-Map_Obj50
		dc.w word_16478-Map_Obj50
		dc.w word_16482-Map_Obj50
		dc.w word_1648C-Map_Obj50
		dc.w word_164AE-Map_Obj50
		dc.w word_164D0-Map_Obj50
		dc.w word_164FA-Map_Obj50
word_163F2:	dc.w 3
		dc.w $E80D, 0, $FFF0	; 0
		dc.w $F809, $16, $FFF8	; 4
		dc.w  $805, $24, $FFF8	; 8
word_1640C:	dc.w 1
		dc.w $F805, $28, $FFF8	; 0
word_16416:	dc.w 1
		dc.w $F805, $2C, $FFF8	; 0
word_16420:	dc.w 4
		dc.w $E809, 8, $FFF0	; 0
		dc.w $E801, $E, 8	; 4
		dc.w $F809, $16, $FFF8	; 8
		dc.w  $805, $24, $FFF8	; 12
word_16442:	dc.w 4
		dc.w $E809, $10, $FFF0	; 0
		dc.w $E801, $E, 8	; 4
		dc.w $F809, $16, $FFF8	; 8
		dc.w  $805, $24, $FFF8	; 12
word_16464:	dc.w 1
		dc.w $F801, $30, $FFFC	; 0
word_1646E:	dc.w 1
		dc.w $F801, $32, $FFFC	; 0
word_16478:	dc.w 1
		dc.w $F801, $34, $FFFC	; 0
word_16482:	dc.w 1
		dc.w $F80D, $36, $FFF0	; 0
word_1648C:	dc.w 4
		dc.w $E80D, 0, $FFF0	; 0
		dc.w $F805, $1C, $FFF8	; 4
		dc.w $F801, $20, 8	; 8
		dc.w  $805, $24, $FFF8	; 12
word_164AE:	dc.w 4
		dc.w $E80D, 0, $FFF0	; 0
		dc.w $F805, $1C, $FFF8	; 4
		dc.w $F801, $22, 8	; 8
		dc.w  $805, $24, $FFF8	; 12
word_164D0:	dc.w 5
		dc.w $E809, 8, $FFF0	; 0
		dc.w $E801, $E, 8	; 4
		dc.w $F805, $1C, $FFF8	; 8
		dc.w $F801, $20, 8	; 12
		dc.w  $805, $24, $FFF8	; 16
word_164FA:	dc.w 5
		dc.w $E809, $10, $FFF0	; 0
		dc.w $E801, $E, 8	; 4
		dc.w $F805, $1C, $FFF8	; 8
		dc.w $F801, $22, 8	; 12
		dc.w  $805, $24, $FFF8	; 16
		even
; ---------------------------------------------------------------------------
; Object 51 - Skyhorse badnik from HPZ (shares Aquis effects and mappings)
; ---------------------------------------------------------------------------

Obj51:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	off_16532(pc,d0.w),d1
		jmp	off_16532(pc,d1.w)
; ---------------------------------------------------------------------------
off_16532:	dc.w loc_1653E-off_16532
		dc.w loc_1659C-off_16532
		dc.w loc_165C0-off_16532
		dc.w 0
		dc.w Obj50_Routine08-off_16532
		dc.w Obj50_Routine0A-off_16532
; ---------------------------------------------------------------------------

loc_1653E:
		addq.b	#2,obRoutine(a0)
		move.l	#Map_Obj50,obMap(a0)
		move.b	#Map_Obj50_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Aquis,1,0),obGfx(a0)
		ori.b	#4,obRender(a0)
		move.b	#$A,obColType(a0)
		move.w	#$200,obPriority(a0)
		move.b	#sprite_bound($10,Map_Obj50_width),obActWid(a0)
		move.b	#6,obAnim(a0)
		move.w	obSubtype(a0),d0
		andi.w	#$F,d0
		move.w	d0,d1
		lsl.w	#5,d1
		subq.w	#1,d1
		move.w	d1,objoff_36(a0)
		move.w	d1,objoff_38(a0)
		move.w	obY(a0),objoff_2E(a0)
		move.w	obY(a0),objoff_32(a0)
		addi.w	#$60,objoff_32(a0)
		move.w	#-$100,obVelX(a0)

loc_1659C:
		lea	Ani_Obj50(pc),a1
		jsr	(AnimateSprite).l
		move.w	#$39C,(v_waterpos1).w
		moveq	#0,d0
		move.b	ob2ndRout(a0),d0
		move.w	off_165BC(pc,d0.w),d1
		jsr	off_165BC(pc,d1.w)
		jmp	(MarkObjGone).l
; ---------------------------------------------------------------------------
off_165BC:	dc.w loc_165D4-off_165BC
		dc.w loc_165EA-off_165BC
; ---------------------------------------------------------------------------

loc_165C0:
		bsr.w	loc_162FC
		jsr	(ObjectMove).l
		lea	Ani_Obj50(pc),a1
		jsr	(AnimateSprite).l
		jmp	(MarkObjGone).l
; ---------------------------------------------------------------------------

loc_165D4:
		jsr	(ObjectMove).l
		bsr.w	sub_162DE
		bsr.w	loc_16626
		bsr.w	loc_16708
		bra.w	loc_16678
; ---------------------------------------------------------------------------

loc_165EA:
		jsr	(ObjectMove).l
		bsr.w	sub_162DE
		bsr.w	loc_16626
		bsr.w	loc_16708
		subq.w	#1,objoff_34(a0)
		beq.s	loc_16614
		move.w	objoff_34(a0),d0
		cmpi.w	#$12,d0
		beq.w	loc_1669E
		rts
; ---------------------------------------------------------------------------

loc_16614:
		subq.b	#2,ob2ndRout(a0)
		move.b	#6,obAnim(a0)
		move.w	#180,objoff_34(a0)
		rts
; ---------------------------------------------------------------------------

loc_16626:
		sf	objoff_31(a0)
		sf	objoff_30(a0)
		sf	objoff_3A(a0)
		move.w	(v_player+obX).w,d0
		sub.w	obX(a0),d0
		bpl.s	loc_16646
		btst	#0,obStatus(a0)
		bne.s	loc_1664E
		bra.s	loc_16652
; ---------------------------------------------------------------------------

loc_16646:
		btst	#0,obStatus(a0)
		bne.s	loc_16652

loc_1664E:
		st	objoff_30(a0)

loc_16652:
		move.w	(v_player+obY).w,d0
		sub.w	obY(a0),d0
		cmpi.w	#-4,d0
		blt.s	.return
		cmpi.w	#4,d0
		bgt.s	loc_16672
		st	objoff_31(a0)
		clr.w	obVelY(a0)
.return:	rts
; ---------------------------------------------------------------------------

loc_16672:
		st	objoff_3A(a0)
		rts
; ---------------------------------------------------------------------------

loc_16678:
		tst.b	objoff_30(a0)
		bne.s	.return
		subq.w	#1,objoff_34(a0)
		bgt.s	.return
		tst.b	objoff_31(a0)
		beq.s	.return
		move.b	#7,obAnim(a0)
		move.w	#$24,objoff_34(a0)
		addq.b	#2,ob2ndRout(a0)
.return:	rts
; ---------------------------------------------------------------------------

loc_1669E:
		jsr	(FindFreeObj).l
		bne.s	.return
		move.l	#Obj51,code(a1)
		move.b	#4,obRoutine(a1)
		move.w	obX(a0),obX(a1)
		move.w	obY(a0),obY(a1)
		move.l	#Map_Obj50,obMap(a1)
		move.b	#Map_Obj50_height,height_pixels(a1)
		move.b	#Map_Obj50_width,width_pixels(a1)
		move.w	#make_art_tile(ArtTile_Aquis_Child,1,0),obGfx(a1)
		ori.b	#4,obRender(a1)
		move.w	#$180,obPriority(a1)
		move.b	#2,obAnim(a1)
		move.b	#$E5,obColType(a1)
		jsr	(Touch_RegisterEarlierObject).l
		move.w	#$C,d0
		move.w	#$10,d1
		move.w	#-$300,d2
		btst	#0,obStatus(a0)
		beq.s	+
		neg.w	d1
		neg.w	d2
+		sub.w	d0,obY(a1)
		sub.w	d1,obX(a1)
		move.w	d2,obVelX(a1)
.return:	rts
; ---------------------------------------------------------------------------

loc_16708:
		tst.b	objoff_31(a0)
		bne.s	.return
		tst.b	objoff_3A(a0)
		beq.s	loc_16738
		move.w	objoff_32(a0),d0
		cmp.w	obY(a0),d0
		ble.s	loc_1675C
		tst.b	objoff_30(a0)
		beq.s	loc_16730
		move.w	objoff_2E(a0),d0
		cmp.w	obY(a0),d0
		bge.s	loc_1675C
.return:	rts
; ---------------------------------------------------------------------------

loc_16730:
		move.w	#$180,obVelY(a0)
		rts
; ---------------------------------------------------------------------------

loc_16738:
		move.w	objoff_2E(a0),d0
		cmp.w	obY(a0),d0
		bge.s	loc_1675C
		tst.b	objoff_30(a0)
		beq.s	loc_16754
		move.w	objoff_32(a0),d0
		cmp.w	obY(a0),d0
		ble.s	loc_1675C
		rts
; ---------------------------------------------------------------------------

loc_16754:
		move.w	#-$180,obVelY(a0)
		rts
; ---------------------------------------------------------------------------

loc_1675C:
		move.w	d0,obY(a0)
		clr.w	obVelY(a0)
		rts
