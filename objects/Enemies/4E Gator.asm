;----------------------------------------------------------------------------
; Object 4E - Gator badnik from HPZ
;----------------------------------------------------------------------------

Obj4E:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	Obj4E_Index(pc,d0.w),d1
		jmp	Obj4E_Index(pc,d1.w)
; ---------------------------------------------------------------------------
Obj4E_Index:	dc.w Obj4E_Init-Obj4E_Index
		dc.w Obj4E_Main-Obj4E_Index
; ---------------------------------------------------------------------------

Obj4E_Init:
		move.l	#Map_Obj4E,obMap(a0)
		move.b	#Map_Obj4E_height,height_pixels(a0)
		move.w	#make_art_tile(ArtTile_Gator,1,0),obGfx(a0)
		ori.b	#4,obRender(a0)
		move.b	#$A,obColType(a0)
		move.w	#$200,obPriority(a0)
		move.b	#sprite_bound($10,Map_Obj4E_width),obActWid(a0)
		move.b	#$10,obHeight(a0)
		move.b	#8,obWidth(a0)
		jsr	(ObjectMoveAndFall).l
		jsr	(ObjHitFloor).l
		bpl.s	.return
		add.w	d1,obY(a0)
		clr.w	obVelY(a0)
		addq.b	#2,obRoutine(a0)
.return:	rts
; ---------------------------------------------------------------------------

Obj4E_Main:
		moveq	#0,d0
		move.b	ob2ndRout(a0),d0
		move.w	Obj4E_SubIndex(pc,d0.w),d1
		jsr	Obj4E_SubIndex(pc,d1.w)
		lea	Ani_Obj4E(pc),a1
		jsr	(AnimateSprite).l
		jmp	(MarkObjGone).l
; ---------------------------------------------------------------------------
Obj4E_SubIndex:
		dc.w loc_1725A-Obj4E_SubIndex
		dc.w loc_1727E-Obj4E_SubIndex
; ---------------------------------------------------------------------------

loc_1725A:
		subq.w	#1,objoff_34(a0)
		bpl.s	.return
		addq.b	#2,ob2ndRout(a0)
		move.w	#-$C0,obVelX(a0)
		clr.b	obAnim(a0)
		bchg	#0,obStatus(a0)
		bne.s	.return
		neg.w	obVelX(a0)
.return:	rts
; ---------------------------------------------------------------------------

loc_1727E:
		move.w	obX(a0),d0
		sub.w	(v_player+obX).w,d0
		bmi.s	loc_172D0
		cmpi.w	#$40,d0
		bgt.s	loc_172E6
		btst	#0,obStatus(a0)
		beq.s	loc_172DE
		jsr	(ObjectMove).l
		jsr	(ObjHitFloor).l
		cmpi.w	#-8,d1
		blt.s	loc_1729E
		cmpi.w	#$C,d1
		bge.s	loc_1729E
		add.w	d1,obY(a0)
		rts
; ---------------------------------------------------------------------------

loc_1729E:
		subq.b	#2,ob2ndRout(a0)
		move.w	#60-1,objoff_34(a0)
		clr.w	obVelX(a0)
		move.b	#1,obAnim(a0)
		rts

; ---------------------------------------------------------------------------

loc_172D0:
		cmpi.w	#-$40,d0
		blt.s	loc_172E6
		btst	#0,obStatus(a0)
		beq.s	loc_172E6

loc_172DE:
		move.b	#2,obAnim(a0)
		rts
; ---------------------------------------------------------------------------

loc_172E6:
		clr.b	obAnim(a0)
		rts
; End of function sub_172B6

; ---------------------------------------------------------------------------
Ani_Obj4E:	dc.w byte_172F4-Ani_Obj4E
		dc.w byte_172FC-Ani_Obj4E
		dc.w byte_172FF-Ani_Obj4E
byte_172F4:	dc.b   3,  0,  4,  2,  3,  1,  5,afEnd
byte_172FC:	dc.b  $F,  0,afEnd
byte_172FF:	dc.b   3,  6, $A,  8,  9,  7, $B,afEnd
		even

Map_Obj4E:	dc.w word_17320-Map_Obj4E
		dc.w word_17342-Map_Obj4E
		dc.w word_17364-Map_Obj4E
		dc.w word_17386-Map_Obj4E
		dc.w word_173A8-Map_Obj4E
		dc.w word_173CA-Map_Obj4E
		dc.w word_173EC-Map_Obj4E
		dc.w word_1740E-Map_Obj4E
		dc.w word_17430-Map_Obj4E
		dc.w word_17452-Map_Obj4E
		dc.w word_17474-Map_Obj4E
		dc.w word_17496-Map_Obj4E
word_17320:	dc.w 4
		dc.w $F80E, 0, $FFE4	; 0
		dc.w $F805, $18, 4	; 4
		dc.w	 1, $1C, 4	; 8
		dc.w	 5, $20, $C	; 12
word_17342:	dc.w 4
		dc.w $F80E, 0, $FFE4	; 0
		dc.w $F805, $18, 4	; 4
		dc.w	 1, $1C, 4	; 8
		dc.w	 5, $24, $C	; 12
word_17364:	dc.w 4
		dc.w $F80E, 0, $FFE4	; 0
		dc.w $F805, $18, 4	; 4
		dc.w	 1, $1C, 4	; 8
		dc.w	 5, $28, $C	; 12
word_17386:	dc.w 4
		dc.w $F80E, 0, $FFE4	; 0
		dc.w $F805, $18, 4	; 4
		dc.w	 1, $1E, 4	; 8
		dc.w	 5, $20, $C	; 12
word_173A8:	dc.w 4
		dc.w $F80E, 0, $FFE4	; 0
		dc.w $F805, $18, 4	; 4
		dc.w	 1, $1E, 4	; 8
		dc.w	 5, $24, $C	; 12
word_173CA:	dc.w 4
		dc.w $F80E, 0, $FFE4	; 0
		dc.w $F805, $18, 4	; 4
		dc.w	 1, $1E, 4	; 8
		dc.w	 5, $28, $C	; 12
word_173EC:	dc.w 4
		dc.w $F00B, $C, $FFEC	; 0
		dc.w $F805, $18, 4	; 4
		dc.w	 1, $1C, 4	; 8
		dc.w	 5, $20, $C	; 12
word_1740E:	dc.w 4
		dc.w $F00B, $C, $FFEC	; 0
		dc.w $F805, $18, 4	; 4
		dc.w	 1, $1C, 4	; 8
		dc.w	 5, $24, $C	; 12
word_17430:	dc.w 4
		dc.w $F00B, $C, $FFEC	; 0
		dc.w $F805, $18, 4	; 4
		dc.w	 1, $1C, 4	; 8
		dc.w	 5, $28, $C	; 12
word_17452:	dc.w 4
		dc.w $F00B, $C, $FFEC	; 0
		dc.w $F805, $18, 4	; 4
		dc.w	 1, $1E, 4	; 8
		dc.w	 5, $20, $C	; 12
word_17474:	dc.w 4
		dc.w $F00B, $C, $FFEC	; 0
		dc.w $F805, $18, 4	; 4
		dc.w	 1, $1E, 4	; 8
		dc.w	 5, $24, $C	; 12
word_17496:	dc.w 4
		dc.w $F00B, $C, $FFEC	; 0
		dc.w $F805, $18, 4	; 4
		dc.w	 1, $1E, 4	; 8
		dc.w	 5, $28, $C	; 12
		even
