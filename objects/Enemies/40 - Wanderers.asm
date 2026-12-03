; ---------------------------------------------------------------------------
; Object 40 - Wanderers
; subtype $00 = Motobug (GHZ/EHZ)
; subtype $01 = Anton (PP), $81 = damaged Anton (half speed)
; subtype $02 = reserved for Yadrin; not yet implemented
; Original draft: palette line 1, $CC contact response, separate wall check.
; Map_Yad and the prototype wall helper are not present in the live engine.
; ---------------------------------------------------------------------------

Wanderer:
		move.w	obSubtype(a0),d0
		cmpi.w	#$81,d0
		bne.s	.kind
		moveq	#1,d0
.kind:
		cmpi.w	#1,d0
		bhi.w	DeleteObject		; reject unsupported subtypes before table access
		lsl.w	#4,d0			; 16 bytes per entry
		lea	Wanderer_StatTable(pc,d0.w),a1
		move.l	(a1)+,obMap(a0)		; mappings
		move.l	(a1)+,objoff_30(a0)	; cached animation table
		move.w	(a1)+,height_pixels(a0)	; display height & action width
		move.w	(a1)+,obGfx(a0)		; art tile
		move.w	(a1)+,obHeight(a0)	; collision height & width
		move.w	(a1)+,obColType(a0)	; collision type & property
		andi.b	#3,obRender(a0)		; retain layout/Debug flips
		ori.b	#4,obRender(a0)
		move.w	#$200,obPriority(a0)
		bsr.w	BadnikSmoke_Init
		move.w	#-$100,d0		; normal speed
		clr.b	obAnim(a0)
		btst	#7,obSubtype+1(a0)
		beq.s	.direction
		asr.w	#1,d0			; damaged Anton: half speed
		move.b	#1,obAnim(a0)
		move.b	#2,obFrame(a0)
.direction:
		btst	#0,obStatus(a0)		; respect the placement's X flip
		beq.s	.velocity
		neg.w	d0
.velocity:
		move.w	d0,obVelX(a0)
		clr.w	obVelY(a0)
		move.l	#Wanderer_Place,code(a0)
		bra.s	Wanderer_Place
; ===========================================================================
; Stat table: map(4), animation(4), display H/W(2), gfx(2),
; terrain H/W(2), collision type/property(2).
Wanderer_StatTable:
		dc.l Map_obj40,Ani_MotoBug
		dc.w (Map_obj40_height<<8)|sprite_bound($18,Map_obj40_width)
		dc.w make_art_tile(ArtTile_Moto_Bug,0,0)
		dc.w $0E08,$0C00
		dc.l Map_PP_Anton,Ani_PP_Anton
		dc.w (Map_PP_Anton_height<<8)|sprite_bound($18,Map_PP_Anton_width)
		dc.w make_art_tile(ArtTile_PP_Anton,0,0)
		dc.w $1318,$1200
; ===========================================================================
; Same gravity and fall-speed limit as Caterkiller, but vertical movement
; only: already initialized patrol velocity must not move the enemy in air.
Wanderer_Place:
		moveq	#0,d0
		move.w	obVelY(a0),d0
		cmpi.w	#$800,d0
		bls.s	.fall
		move.w	#$800,d0
		move.w	d0,obVelY(a0)
.fall:
		lsl.l	#8,d0
		add.l	d0,obY(a0)
		addi.w	#Player_AirGravity,obVelY(a0)
		cmpi.w	#$7FF,obY(a0)		; do not wrap a fall through the bottom
		bgt.w	UnloadObject
		jsr	(ObjHitFloor).l
		bpl.w	Wanderer_Display
		add.w	d1,obY(a0)
		clr.w	obYSub(a0)
		clr.w	obVelY(a0)
		move.l	#Wanderer_Patrol,code(a0)
		tst.w	obSubtype(a0)
		bne.w	Wanderer_Display
		move.l	#Wanderer_Start,code(a0)	; Motobug starts on the next update
		bra.w	Wanderer_Display
; ===========================================================================
Wanderer_Pause:
		subq.w	#1,objoff_34(a0)		; is Motobug still?
		bpl.w	Wanderer_Animate		; if so, branch
		bchg	#0,obStatus(a0)
		bchg	#0,obRender(a0)

Wanderer_Start:
		move.l	#Wanderer_Patrol,code(a0)
		move.w	#-$100,obVelX(a0)
		move.b	#1,obAnim(a0)
		btst	#0,obStatus(a0)
		beq.s	.animate
		neg.w	obVelX(a0)
.animate:
		bra.s	Wanderer_AnimateSmoke
; ===========================================================================
Wanderer_Patrol:
		move.w	obVelX(a0),d4
		ext.l	d4
		lsl.l	#8,d4
		add.l	obX(a0),d4		; proposed 16.16 X, not yet committed
		move.l	d4,d3
		swap	d3			; integer X for the floor check
		jsr	(ObjHitFloor2).l	; accepts d3.w and preserves d4
		moveq	#8,d0
		add.w	d1,d0
		cmpi.w	#16,d0
		bhi.s	.invalid		; Wanderers accept -8..+8 pixels
		move.l	d4,obX(a0)		; commit only a valid movement
		add.w	d1,obY(a0)
		bra.s	Wanderer_AnimateSmoke
.invalid:
		tst.w	obSubtype(a0)
		beq.s	Wanderer_StopMoving
		neg.w	obVelX(a0)		; Anton turns immediately
		bchg	#0,obRender(a0)
		bchg	#0,obStatus(a0)

Wanderer_AnimateSmoke:
		movea.l	objoff_30(a0),a1
		bsr.w	AnimateSprite
		bsr.w	BadnikSmoke_Update
		bra.s	Wanderer_Display
; ===========================================================================
Wanderer_StopMoving:
		move.l	#Wanderer_Pause,code(a0)
		move.w	#60-1,objoff_34(a0)	; set pause time to 1 second
		clr.w	obVelX(a0)
		clr.b	obAnim(a0)
		clr.b	attached_frame(a0)
		clr.b	BadnikSmoke_phase(a0)
Wanderer_Animate:
		movea.l	objoff_30(a0),a1
		bsr.w	AnimateSprite
Wanderer_Display:
		bra.w	MarkObjGone
; ===========================================================================
Ani_MotoBug:	dc.w byte_F386-Ani_MotoBug
		dc.w byte_F389-Ani_MotoBug
byte_F386:	dc.b  $F,  2,afEnd
byte_F389:	dc.b   7,  0,  1,  0,  2,afEnd
		even


Ani_PP_Anton:
	dc.w	PP_Anim_20B3A2-Ani_PP_Anton
	dc.w	PP_Anim_20B3A6-Ani_PP_Anton
PP_Anim_20B3A2:	dc.b	3,	0, 1, $FF
PP_Anim_20B3A6:	dc.b	7,	2, 3, $FF
	even
Map_PP_Anton:
	binclude "mappings/sprite/PP Anton.bin"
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
