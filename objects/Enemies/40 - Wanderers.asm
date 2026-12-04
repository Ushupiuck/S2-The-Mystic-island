; ---------------------------------------------------------------------------
; Object 40 - Wanderers
; subtype $00 = Anton (PP), $80 = damaged Anton (half speed)
; subtype $01 = Motobug (GHZ/EHZ)
; subtype $02 = Yadrin (GHZ4 test bank; shared player palette line 0)
; Yadrin retains $CC contact response and has no smoke.
; It pauses on a rejected floor or wall; its wall probe is staggered over
; four updates. Keep the animation-only exit independent of smoke.
; ---------------------------------------------------------------------------

; Stat table: map(4), animation(4), display H/W(2), gfx(2),
; terrain H/W(2), collision type/property(2).
Wanderer_StatTable:
		dc.l Map_PP_Anton,Ani_PP_Anton
		dc.w (Map_PP_Anton_height<<8)|sprite_bound($18,Map_PP_Anton_width)
		dc.w make_art_tile(ArtTile_PP_Anton,0,0)
		dc.w $1318,$1200
		dc.l Map_obj40,Ani_MotoBug
		dc.w (Map_obj40_height<<8)|sprite_bound($18,Map_obj40_width)
		dc.w make_art_tile(ArtTile_Moto_Bug,0,0)
		dc.w $0E08,$0C00
		dc.l Map_Yad,Ani_Yad
		dc.w (Map_Yad_height<<8)|sprite_bound($14,Map_Yad_width)
		dc.w make_art_tile(ArtTile_Yadrin,0,0)
		dc.w $1108,$CC00
; ===========================================================================

Wanderer:
		move.w	obSubtype(a0),d0
		cmpi.w	#$80,d0
		bne.s	.kind
		moveq	#0,d0
.kind:
		cmpi.w	#2,d0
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
		move.w	#$200,obPriority(a0)
		btst	#1,obSubtype+1(a0)	; Yadrin has no attachment
		bne.s	.noSmoke
		bsr.w	BadnikSmoke_Init
		bra.s	.speed
.noSmoke:
		ori.b	#4,obRender(a0)
.speed:
		move.l	#-$1000000,d0		; packed 8.8 X velocity and zero Y velocity
		clr.b	obAnim(a0)
		btst	#7,obSubtype+1(a0)
		beq.s	.direction
		asr.l	#1,d0			; damaged Anton: half speed
		move.b	#1,obAnim(a0)
		move.b	#2,obFrame(a0)
.direction:
		btst	#0,obStatus(a0)		; respect the placement's X flip
		beq.s	.velocity
		neg.l	d0
.velocity:
		move.l	d0,obVelX(a0)
		move.l	#Wanderer_Place,code(a0)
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
		tst.b	obSubtype+1(a0)	; Anton ($00/$80) starts immediately
		bgt.s	.delayed
		move.l	#Wanderer_Patrol,code(a0)
		bra.w	Wanderer_Display
.delayed:
		move.l	#Wanderer_Start,code(a0)	; Motobug/Yadrin start on the next update
		bra.w	Wanderer_Display
; ===========================================================================
Wanderer_Pause:
		subq.w	#1,objoff_34(a0)		; is the wanderer still paused?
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
		btst	#obRender.multi_sprite,obRender(a0)
		beq.w	Wanderer_Animate	; Yadrin's first step does not emit smoke
		bra.w	Wanderer_AnimateSmoke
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
		bhi.s	Wanderer_InvalidTerrain	; Wanderers accept -8..+8 pixels
		move.l	d4,obX(a0)		; commit only a valid movement
		add.w	d1,obY(a0)
		btst	#obRender.multi_sprite,obRender(a0)
		beq.s	Wanderer_YadrinWall	; wall check only after a valid floor step

; Smoke-producing variants fall through; Yadrin skips attachment processing.
Wanderer_AnimateSmoke:
		bsr.w	BadnikSmoke_Update
Wanderer_Animate:
		movea.l	objoff_30(a0),a1
		bsr.w	AnimateSprite
Wanderer_Display:
		bra.w	MarkObjGone

Wanderer_YadrinWall:
		bsr.w	Obj_ChkWall		; existing staggered directional probe
		bmi.s	Wanderer_PauseSetup	; wall hit pauses, as in Sonic 1
		bra.s	Wanderer_Animate

Wanderer_TurnImmediately:
		neg.w	obVelX(a0)		; Anton turns immediately
		bchg	#0,obRender(a0)
		bchg	#0,obStatus(a0)
		bra.s	Wanderer_AnimateSmoke
; ===========================================================================
Wanderer_InvalidTerrain:
		cmpi.b	#1,obSubtype+1(a0)	; signed: Anton $80/$00 < Motobug $01 < Yadrin $02
		blt.s	Wanderer_TurnImmediately
		bgt.s	Wanderer_PauseSetup	; Yadrin has no smoke state
Wanderer_StopMoving:
		clr.w	attached_frame(a0)	; Motobug: hide smoke and reset phase
Wanderer_PauseSetup:
		move.l	#Wanderer_Pause,code(a0)
		move.w	#60-1,objoff_34(a0)	; set pause time to 1 second
		clr.w	obVelX(a0)
		clr.b	obAnim(a0)
		bra.w	Wanderer_Animate
; ===========================================================================
; Each word contains the displayed mapping frame and the next phase.
; Four updates per frame; phase 11 wraps to zero without a branch.
BadnikSmoke_Table:
		dc.w $0101,$0102,$0103,$0104
		dc.w $0205,$0206,$0207,$0208
		dc.w $0309,$030A,$030B,$0300

BadnikSmoke_Update:
		moveq	#0,d0
		move.b	BadnikSmoke_phase(a0),d0
		add.w	d0,d0
		move.w	BadnikSmoke_Table(pc,d0.w),attached_frame(a0)
		rts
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

; ---------------------------------------------------------------------------
; Animation script - Yadrin enemy
; ---------------------------------------------------------------------------
Ani_Yad:	dc.w .stand-Ani_Yad
		dc.w .walk-Ani_Yad

.stand:		dc.b 7,	0, afEnd
		even
.walk:		dc.b 7,	0, 3, 1, 4, 0, 3, 2, 5,	afEnd
		even

Map_Yad:
		binclude "mappings/sprite/Yadrin.bin"
		even

; Shared smoke: one independent mapping group, no extra object slot.
BadnikSmoke_Init:
		ori.b	#(1<<obRender.level_fg)|(1<<obRender.multi_sprite)|(1<<obRender.static_mappings),obRender(a0)
		move.l	#Map_BadnikSmoke,attached_map(a0)
		move.w	#ArtTile_BadnikSmoke,attached_gfx(a0)
		cmpi.b	#$A,(Current_Zone).w
		bne.s	.ready
		move.w	#ArtTile_PP_BadnikSmoke,attached_gfx(a0)
.ready:
		clr.w	attached_frame(a0)	; frame and private phase are adjacent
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
