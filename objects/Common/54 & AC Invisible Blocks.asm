; Ported from sonicretro/s1disasm 2c51d46 (REV01).
; Six-byte mappings, full code pointers, S3&K placement ownership.
; ===========================================================================
; ---------------------------------------------------------------------------
; Objects $54 / $AC - Invisible damage regions and solid barriers
; ---------------------------------------------------------------------------

SMZ_Invisibarrier:
		moveq	#0,d0
		move.b	obRoutine(a0),d0
		move.w	SMZ_Invis_Index(pc,d0.w),d1
		jmp	SMZ_Invis_Index(pc,d1.w)
; ===========================================================================
SMZ_Invis_Index:	dc.w SMZ_Invis_Main-SMZ_Invis_Index
		dc.w SMZ_Invis_Solid-SMZ_Invis_Index
; ===========================================================================

SMZ_Invis_Main:	; Routine 0
		addq.b	#2,obRoutine(a0)		; advance to SMZ_Invis_Solid
		bsr.w	InvisibleBlock_Setup
; ---------------------------------------------------------------------------

SMZ_Invis_Solid:	; Routine 2
		moveq	#0,d1
		move.b	obActWid(a0),d1
		addi.w	#sonic_solid_width,d1
		moveq	#0,d2
		move.b	obHeight(a0),d2
		move.w	d2,d3
		addq.w	#1,d3
		move.w	obX(a0),d4
		jsr	(SolidObject_Always).l
		out_of_range2	UnloadObject
		tst.w	(Debug_placement_mode).w
		jne	DisplaySprite
		rts
; ---------------------------------------------------------------------------
; Object $54 - Invisible damage region. Players can pass through it.
; Word subtype: $TTWH (hexadecimal digits)
;   TT = damage type: $00 normal, $01 water, $02 fire, $03 lightning.
;        The matching elemental shield protects the player from the region.
;   W/H = width and height, respectively: (digit + 1) * 16 pixels.
; The object's coordinates are at the centre of the rectangle.
; Object $AC uses the same dimensions but is solid and does not hurt.
; Shield status bits follow S3&K (present: 0, fire: 4, lightning: 5, bubble: 6).
InvisibleHazard_ShieldMask:	equ objoff_30 ; byte, matching element; zero = legacy

InvisibleHazard:
		bsr.w	InvisibleBlock_Setup
		moveq	#0,d0
		move.b	obSubtype(a0),d0
		cmpi.w	#4,d0
		blo.s	.type
		moveq	#0,d0		; reserved high-byte types use legacy damage
.type:
		move.b	.immunity(pc,d0.w),InvisibleHazard_ShieldMask(a0)
		move.l	#InvisibleHazard_Update,code(a0)
		bra.s	InvisibleHazard_Update
.immunity:
		dc.b 0,1<<obStatusSecondary_hasBubbleShield,1<<obStatusSecondary_hasFireShield,1<<obStatusSecondary_hasLightningShield
		even

InvisibleHazard_Update:
		out_of_range2	UnloadObject
		tst.w	(Debug_placement_mode).w
		jne	DisplaySprite		; both Debug modes suppress direct damage
		lea	(v_player).w,a1
		bsr.s	InvisibleHazard_Touch
		lea	(v_player2).w,a1

; Check one player (a1) against the damage region (a0), using their normal
; touch bounds. These account for miniature and ducking players.
; Use the width, height and immunity mask calculated at initialization.
; This does not use the collision size table or push the player away.
InvisibleHazard_Touch:
		tst.l	code(a1)
		beq.w	.return
		cmpi.b	#4,obRoutine(a1)
		bhs.w	.return
		tst.b	obControl(a1)
		bmi.w	.return
		btst	#obStatusSecondary_hasShield,obStatusSecondary(a1)
		beq.s	.bounds
		move.b	InvisibleHazard_ShieldMask(a0),d0
		and.b	obStatusSecondary(a1),d0
		bne.w	.return
.bounds:
		exg	a0,a1
		jsr	(Player_TouchBounds).l
		exg	a0,a1
		moveq	#0,d0
		move.b	obActWid(a0),d0
		move.w	obX(a0),d1
		add.w	d0,d1
		sub.w	d2,d1
		add.w	d0,d0
		add.w	d4,d0
		cmp.w	d0,d1
		bhs.s	.return
		moveq	#0,d0
		move.b	obHeight(a0),d0
		move.w	obY(a0),d1
		add.w	d0,d1
		sub.w	d3,d1
		andi.w	#Level_YWrapMask,d1
		add.w	d0,d0
		add.w	d5,d0
		cmp.w	d0,d1
		bhs.s	.return
		move.l	a0,-(sp)
		exg	a0,a1			; Touch_Hurt expects actor a0, hazard a1
		jsr	(Touch_Hurt).l		; ordinary invincibility/flashing and ring/shield handling
		movea.l	(sp)+,a0
.return:	rts

; Shared initialization for both invisible block types. Decode the low byte
; of the subtype into half-width and half-height, and set debug-only artwork.
InvisibleBlock_Setup:
		move.l	#Map_SMZ_Invis,obMap(a0)
		move.b #Map_SMZ_Invis_height,height_pixels(a0)		; set mappings (debug mode only)
		move.w	#ArtTile_Monitor|$8000,obGfx(a0) ; set art tile and priority bit (debug mode only)
		ori.b	#4,obRender(a0)	; set to playfield-positioned mode

		move.w	obSubtype(a0),d0		; get width/height settings for block
		move.b	d0,d1				; copy for height
		andi.w	#$F0,d0				; isolate width (upper nibble of low byte)
		addi.w	#$10,d0				; settings are 0-based, actual sizes are 1-based
		lsr.w	#1,d0				; divide by 2 ($10px per digit, obActWid is halved)
		move.b	d0,obActWid(a0)			; set object width
		andi.w	#$F,d1				; isolate height (lower nibble of low byte)
		addq.w	#1,d1				; settings are 0-based, actual sizes are 1-based
		lsl.w	#3,d1				; multiply by 8 ($10px per setting, obHeight is halved)
		move.b	d1,obHeight(a0)			; set object height
		rts

Map_SMZ_Invis: binclude "mappings/sprite/SMZ Invis.bin"
