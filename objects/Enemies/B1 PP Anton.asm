; -------------------------------------------------------------------------
; Anton object
; -------------------------------------------------------------------------

PP_Anton:
	ori.b	#4,obRender(a0)
	move.w	#$200,obPriority(a0)
	move.l	#Map_PP_Anton,obMap(a0)
	move.b	#Map_PP_Anton_height,height_pixels(a0)
	move.b	#$18,obWidth(a0)
	move.b	#sprite_bound($18,Map_PP_Anton_width),obActWid(a0)
	move.b	#$13,obHeight(a0)
	move.b	#$12,obColType(a0)
	move.w	obX(a0),objoff_34(a0)
	move.w	#ArtTile_PP_Anton,obGfx(a0)
	move.w	#-$100,d0		; normal: 1 pixel/frame
	moveq	#0,d1
	tst.w	obSubtype(a0)
	beq.s	.SetInfo
	asr.w	#1,d0			; damaged: half speed
	moveq	#1,d1
.SetInfo:
	move.w	d0,obVelX(a0)
	clr.w	obVelY(a0)
	move.b	d1,obAnim(a0)
	move.l	#PP_Anton_Place,code(a0)

; The original initializer fell through to the placement probe until it
; landed, then performed a second contact check before beginning the patrol.
; Keep both contacts and the constant one-pixel descent, without reinitializing.
PP_Anton_Place:
	bsr.s	PP_Anton_Drop
	bpl.w	PP_Anton_Display
	add.w	d1,obY(a0)
	move.l	#PP_Anton_Confirm,code(a0)
	bra.w	PP_Anton_Display

PP_Anton_Confirm:
	bsr.s	PP_Anton_Drop
	bpl.w	PP_Anton_Display
	add.w	d1,obY(a0)
	move.l	#PP_Anton_Main,code(a0)
	bra.w	PP_Anton_Display

PP_Anton_Drop:
	addq.w	#1,obY(a0)
	jmp	(ObjHitFloor).l

; -------------------------------------------------------------------------
PP_Anton_Main:
	jsr	(ObjectMove).l
	move.w	obX(a0),d0
	sub.w	objoff_34(a0),d0
	addi.w	#$7F,d0		; accepted signed displacement: -127..127
	cmpi.w	#$FE,d0
	bhi.s	.TurnAround
	jsr	(ObjHitFloor).l
	cmpi.w	#-7,d1
	blt.s	.TurnAround
	cmpi.w	#7,d1
	bgt.s	.TurnAround
	add.w	d1,obY(a0)
	bra.s	.Animate

.TurnAround:
	neg.w	obVelX(a0)
	jsr	(ObjectMove).l		; undo the rejected horizontal step
	bchg	#0,obRender(a0)
	bchg	#0,obStatus(a0)

.Animate:
	lea	Ani_PP_Anton(pc),a1
	jsr	(AnimateSprite).l

PP_Anton_Display:
	move.w	objoff_34(a0),d0
	jmp	(MarkObjGone3).l

; -------------------------------------------------------------------------
Ani_PP_Anton:
	dc.w	PP_Anim_20B3A2-Ani_PP_Anton
	dc.w	PP_Anim_20B3A6-Ani_PP_Anton
PP_Anim_20B3A2:	dc.b	3,	0, 1, $FF
PP_Anim_20B3A6:	dc.b	7,	2, 3, $FF
	even
Map_PP_Anton:
	binclude "mappings/sprite/PP Anton.bin"
	even
; -------------------------------------------------------------------------