; ---------------------------------------------------------------------------
; Object 1C - scenery (bridge stakes, HPZ decorations, HTZ lift parts)
; ---------------------------------------------------------------------------

Scenery:
		move.l	#Scen_Display,code(a0)	; stationary scenery by default
		moveq	#$F,d0
		and.w	obSubtype(a0),d0	; low nibble selects the configuration
		move.w	d0,d1
		add.w	d0,d0
		add.w	d1,d0
		add.w	d0,d0
		add.w	d0,d0			; 12 bytes per configuration
		lea	Scen_Conf(pc,d0.w),a1
		move.l	(a1)+,obMap(a0)
		move.l	(a1)+,obPriority(a0)	; priority and art are contiguous
		move.w	(a1)+,height_pixels(a0)	; height and width are contiguous
		ori.b	#4,obRender(a0)
		move.b	(a1),obFrame(a0)
		moveq	#-$10,d0
		and.b	obSubtype+1(a0),d0	; high nibble of low subtype byte
		beq.s	Scen_Display		; if 0, don't bother. Otherwise keep going, we gotta animate
		move.l	#Scen_Animate,code(a0)	; animated scenery updates directly
		lsr.b	#4,d0
		move.b	d0,obAnim(a0)	; keep the nonzero animation selector
		; fall through to the next subroutine
; ---------------------------------------------------------------------------
Scen_Animate:	lea	Ani_Scen-2(pc),a1	; animation 0 is stationary, never dispatched
		bsr.w	AnimateSprite
Scen_Display:	out_of_range.w	UnloadObject
		bra.w	DisplaySprite
; ---------------------------------------------------------------------------
Ani_Scen:	dc.w byte_9494-(Ani_Scen-2)	; animation 1
		dc.w byte_949C-(Ani_Scen-2)	; animation 2
byte_9494:	dc.b   8,  3,  3,  4,  5,  5,  4,afEnd
byte_949C:	dc.b   5,  0,  0,  0,  1,  2,  3,  3
		dc.b   2,  1,  2,  3,  3,  1,afEnd
		even
; ---------------------------------------------------------------------------
Scen_Conf:	; Organized in the following format:
	;	dc.l Mappings
	;	dc.l (priority<<16)|Art
	;	dc.w (height_pixels<<8)|width_pixels
	;	dc.b obFrame, padding
; ---------------------------------------------------------------------------
		; 0
		dc.l Map_HPZ_Bridge		; HPZ Pulsing Bridge
		dc.l ($80<<16)|make_art_tile(ArtTile_HPZ_Bridge,3,0)
		dc.w (Map_HPZ_Bridge_height<<8)|sprite_bound(4,Map_HPZ_Bridge_width)
		dc.b 3, 0
		; 1
		dc.l Map_HPZ_Orb		; HPZ Pulsing Orb
		dc.l ($80<<16)|make_art_tile(ArtTile_HPZ_Orb,3,1)
		dc.w (Map_HPZ_Orb_height<<8)|sprite_bound($10,Map_HPZ_Orb_width)
		dc.b 0, 0
		; 2
		dc.l Map_EHZ_Bridge			; EHZ Wooden Stake & Bridge
		dc.l ($80<<16)|make_art_tile(ArtTile_EHZ_Bridge,2,0)
		dc.w (Map_EHZ_Bridge_height<<8)|sprite_bound(4,Map_EHZ_Bridge_width)
		dc.b 1, 0
		; 3
		dc.l Map_GHZ_Bridge		; GHZ Wooden Bridge & Stake (Yes, really. They're inverted)
		dc.l ($80<<16)|make_art_tile(ArtTile_GHZ_Bridge,2,0)
		dc.w (Map_GHZ_Bridge_height<<8)|sprite_bound($10,Map_GHZ_Bridge_width)
		dc.b 1, 0
		; 4
		dc.l Map_Obj16			; HTZ cable support A (frame 3)
		dc.l ($200<<16)|make_art_tile(ArtTile_HtzZipline,2,0)
		dc.w (Map_Obj16_height<<8)|sprite_bound(8,Map_Obj16_width)
		dc.b 3, 0
		; 5
		dc.l Map_Obj16			; HTZ cable support B (frame 4)
		dc.l ($200<<16)|make_art_tile(ArtTile_HtzZipline,2,0)
		dc.w (Map_Obj16_height<<8)|sprite_bound(8,Map_Obj16_width)
		dc.b 4, 0
		; 6
		dc.l Map_Obj16			; HTZ detached suspension (frame 1)
		dc.l ($80<<16)|make_art_tile(ArtTile_HtzZipline,2,0)
		dc.w (Map_Obj16_height<<8)|sprite_bound($20,Map_Obj16_width)
		dc.b 1, 0
; ---------------------------------------------------------------------------