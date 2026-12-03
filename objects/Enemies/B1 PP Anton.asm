; -------------------------------------------------------------------------
; Anton object
; -------------------------------------------------------------------------

PP_Anton:
	ori.b	#4,obRender(a0)
	move.w	#(Map_PP_Anton_height<<8)|sprite_bound($18,Map_PP_Anton_width),height_pixels(a0)
	move.l	#($200<<16)|ArtTile_PP_Anton,obPriority(a0)
	move.l	#Map_PP_Anton,obMap(a0)
	jsr	(BadnikSmoke_Init).l
	move.w	#$1318,obHeight(a0)	; collision height & width
	move.b	#$12,obColType(a0)
	move.l	#-$1000000,d0		; normal X velocity, zero Y velocity
	moveq	#0,d1
	tst.w	obSubtype(a0)
	beq.s	.SetInfo
	asr.l	#1,d0			; damaged: half speed
	moveq	#1,d1
.SetInfo:
	btst	#0,obStatus(a0)		; respect the placement's X flip
	beq.s	.StoreVelocity
	neg.l	d0
.StoreVelocity:
	move.l	d0,obVelX(a0)
	move.b	d1,obAnim(a0)
	move.l	#PP_Anton_Place,code(a0)

; Same gravity and fall-speed limit as Caterkiller, but vertical movement
; only: Anton's already initialized patrol velocity must not move it in air.
PP_Anton_Place:
	moveq	#0,d0
	move.w	obVelY(a0),d0
	cmpi.w	#$800,d0
	bls.s	.fall
	move.w	#$800,d0
	move.w	d0,obVelY(a0)
.fall:
	lsl.l	#8,d0
	add.l	d0,obY(a0)
	addi.w	#$38,obVelY(a0)		; gravity
	cmpi.w	#$7FF,obY(a0)		; do not wrap a fall through the bottom
	ble.s	.floor
	jmp	(UnloadObject).l
.floor:
	jsr	(ObjHitFloor).l
	bpl.w	PP_Anton_Display
	add.w	d1,obY(a0)
	clr.w	obYSub(a0)
	clr.w	obVelY(a0)
	move.l	#PP_Anton_Main,code(a0)
	bra.s	PP_Anton_Display

; -------------------------------------------------------------------------
PP_Anton_Main:
	move.w	obVelX(a0),d4
	ext.l	d4
	lsl.l	#8,d4
	add.l	obX(a0),d4		; proposed 16.16 X, not yet committed
	move.l	d4,d3
	swap	d3			; integer X for the floor check
	jsr	(ObjHitFloor2).l	; accepts d3.w and preserves d4
	moveq	#7,d0
	add.w	d1,d0
	cmpi.w	#14,d0
	bhi.s	.TurnAround		; accepted floor displacement: -7..7
	move.l	d4,obX(a0)		; commit only a valid movement
	add.w	d1,obY(a0)
	bra.s	.Animate

.TurnAround:
	neg.w	obVelX(a0)
	bchg	#0,obRender(a0)
	bchg	#0,obStatus(a0)

.Animate:
	lea	Ani_PP_Anton(pc),a1
	jsr	(AnimateSprite).l
	jsr	(BadnikSmoke_Update).l

PP_Anton_Display:
	jmp	(MarkObjGone).l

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